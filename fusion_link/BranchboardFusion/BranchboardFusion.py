"""Read and open saved Fusion versions on Fusion's main thread."""
import importlib.util
import json
import os
import re
import tempfile
from pathlib import Path
import threading
import time
import traceback

import adsk.core

EVENT = "rover.branchboard.openCloudDocument"
PROJECT_TREE = Path(__file__).resolve().parents[2] / "project-tree"
REQUEST = PROJECT_TREE / "fusion-open.local.json"
RESULT = PROJECT_TREE / "fusion-open-result.local.json"
LINKS = PROJECT_TREE / "fusion-links.local.json"
HISTORY = PROJECT_TREE / "fusion-history.local.json"
READY = PROJECT_TREE / "fusion-ready.local"
ANALYSIS_READY = PROJECT_TREE / "fusion-analysis-ready.local"
ANALYSIS = PROJECT_TREE / "fusion-analysis.local"
JOBS = ANALYSIS / "jobs"
JOB_NAME = re.compile(r"[A-Za-z0-9_-]+")
LINEAGE_ID = re.compile(r"urn:adsk\.wipprod:dm\.lineage:([A-Za-z0-9_-]+)")
_app = _event = _handler = _worker = _stop = None


def read(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def watch():
    seen = None
    next_heartbeat = 0
    analysis_request = None
    while not _stop.wait(0.4):
        try:
            if time.monotonic() >= next_heartbeat:
                READY.touch()
                ANALYSIS_READY.touch()
                next_heartbeat = time.monotonic() + 3
            request = read(REQUEST)
            job = request.get("job")
            if (job and job != seen and time.time() - request.get("created", 0) < 90
                    and read(RESULT).get("job") != job
                    and _app.fireCustomEvent(EVENT, job)):
                seen = job
            if analysis_request:
                stem = analysis_request.name.removesuffix(".request.json")
                if not analysis_request.exists() or (JOBS / (stem + ".result.json")).exists():
                    analysis_request = None
            if not analysis_request:
                for pending in sorted(JOBS.glob("*.request.json")):
                    stem = pending.name.removesuffix(".request.json")
                    if not JOB_NAME.fullmatch(stem) or (JOBS / (stem + ".result.json")).exists():
                        continue
                    if _app.fireCustomEvent(EVENT, "analysis:" + stem):
                        analysis_request = pending
                    break
        except (OSError, RuntimeError):
            (PROJECT_TREE / "fusion-diagnostics.local").write_text(traceback.format_exc(), encoding="utf-8")


def write(path, data):
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps(data), encoding="utf-8")
    os.replace(temporary, path)


def linked_file(document_id):
    data_file = _app.data.findFileById(document_id)
    if not data_file:
        raise ValueError("Fusion could not find the linked cloud document.")
    return data_file.latestVersion


def versions(data_file):
    items = {item.versionNumber: item for item in data_file.versions}
    items[data_file.versionNumber] = data_file
    return items


def refresh_history():
    result = read(HISTORY)
    links = read(LINKS)
    result = {branch: result[branch] for branch in links if branch in result}
    failures = []
    for branch, link in links.items():
        try:
            latest = linked_file(link["id"])
            result[branch] = {
                "id": link["id"],
                "branch": branch,
                "updated": int(time.time()),
                "versions": [
                    {"number": number, "created": item.dateCreated, "description": item.description,
                     "versionId": item.versionId}
                    for number, item in sorted(versions(latest).items())
                ],
            }
        except (RuntimeError, ValueError) as error:
            failures.append(f'{link["name"]}: {error}')
    write(HISTORY, result)
    if failures:
        raise ValueError("Could not refresh all Fusion histories. " + "; ".join(failures))
    return "Fusion history refreshed."


def open_document(request):
    link = read(LINKS).get(request.get("branch"), {})
    document_id = link.get("id")
    if not document_id or document_id != request.get("id"):
        raise ValueError("The Fusion link for this branch changed.")
    number = request.get("version")
    for doc in _app.documents:
        data = doc.dataFile
        if not data or data.id != document_id:
            continue
        requested_number = number if number is not None else data.latestVersionNumber
        if data.versionNumber == requested_number:
            doc.activate()
            return f"Opened {link['name']} v{requested_number} in Fusion."
        # Fusion can block in Documents.open when another version is already open.
        raise ValueError(f"{link['name']} v{data.versionNumber} is already open. "
                         f"Close that tab in Fusion before opening v{requested_number}.")
    latest = linked_file(document_id)
    number = number if number is not None else latest.versionNumber
    requested = latest if number == latest.versionNumber else versions(latest).get(number)
    if not requested:
        raise ValueError(f"Fusion could not find saved version v{number}.")
    doc = _app.documents.open(requested)
    if not doc or not doc.dataFile or doc.dataFile.versionNumber != number or doc.dataFile.id != document_id:
        raise ValueError(f"Fusion did not open the requested version v{number}.")
    return f"Opened {link['name']} v{number} in Fusion."


def geometry_exporter():
    path = Path(__file__).resolve().parents[1] / "RoverVibrationLink" / "cad_export.py"
    spec = importlib.util.spec_from_file_location("branchboard_cad_export", path)
    exporter = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(exporter)
    return exporter


def validate_saved_state(doc, saved):
    data = doc.dataFile
    if not data or data.id != saved.id or data.versionId != saved.versionId:
        raise ValueError("Fusion opened a different version from the requested saved model.")
    if doc.isModified:
        raise ValueError("The open Fusion document has unsaved changes. Close it or reopen the saved version before extracting.")
    # Verify that the assembly is using the references recorded at this version.
    actual = {ref.dataFile.versionId for ref in doc.documentReferences if ref.dataFile}
    expected = {ref.versionId for ref in saved.childReferences}
    if actual != expected:
        raise ValueError("Fusion loaded external references that differ from this saved version.")
    for ref in doc.documentReferences:
        if ref.referencedDocument and ref.referencedDocument.isModified:
            raise ValueError("A referenced Fusion document has unsaved changes. Use its saved state before extracting.")


def extract_version(request):
    link = read(LINKS).get(request.get("branch"), {})
    lineage = link.get("id")
    match = LINEAGE_ID.fullmatch(lineage or "")
    number = request.get("version")
    if not match or lineage != request.get("id") or type(number) is not int or number < 1:
        raise ValueError("This request does not match a linked Fusion branch and saved version.")
    record = read(HISTORY).get(request["branch"], {})
    entry = next((item for item in record.get("versions", []) if item.get("number") == number), None)
    if record.get("id") != lineage or not entry:
        raise ValueError("Refresh Fusion history before extracting this version.")
    expected = entry.get("versionId") or request.get("versionId")
    if expected and request.get("versionId") not in ("", expected):
        raise ValueError("The recorded Fusion version ID changed. Select the saved version again.")
    target = ANALYSIS / match[1] / f"v{number}"
    source = read(target / "geometry.json").get("source", {})
    if (source.get("lineage") == lineage and source.get("version") == number
            and source.get("versionId") and (not expected or expected == source["versionId"])
            and not source.get("isModified") and (target / "moving_mesh.bin").is_file()
            and (target / "fixed_mesh.bin").is_file()):
        return "Exact version is already cached."

    latest = linked_file(lineage)
    saved = latest if number == latest.versionNumber else versions(latest).get(number)
    if not saved or (expected and saved.versionId != expected):
        raise ValueError(f"Fusion could not find the recorded state for v{number}.")
    documents = list(_app.documents)
    matches = [doc for doc in documents if doc.dataFile and doc.dataFile.id == lineage]
    doc = next((doc for doc in matches if doc.dataFile.versionId == saved.versionId), None)
    if doc is None and matches:
        raise ValueError(f"Another version of {link['name']} is open in Fusion. Close that tab before extracting v{number}.")

    opened = doc is None
    if opened:
        doc = _app.documents.open(saved, False)
    if not doc:
        raise ValueError(f"Fusion could not open saved v{number} for extraction.")
    try:
        validate_saved_state(doc, saved)
        target.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=target.parent) as temp:
            stage = Path(temp) / "geometry"
            exporter = geometry_exporter()
            exporter.export(doc, str(stage), log=_app.log,
                            source_extra={"lineage": lineage, "versionId": saved.versionId})
            validate_saved_state(doc, saved)
            if target.exists():
                os.replace(target, Path(temp) / "previous")
            os.replace(stage, target)
    finally:
        # Only close a document opened here, and only when it is still invisible.
        if opened and doc.isValid and not doc.isVisible:
            doc.close(False)
    return f"Extracted {link['name']} v{number}."


def handle_analysis(stem):
    if not JOB_NAME.fullmatch(stem):
        return
    path = JOBS / (stem + ".request.json")
    request = read(path)
    if not request:
        return
    try:
        if time.time() - request.get("created", 0) >= 240:
            raise ValueError("The Fusion analysis request expired.")
        result = {"ok": True, "message": extract_version(request)}
    except Exception as error:
        result = {"ok": False, "message": str(error)}
    if path.is_file():
        write(JOBS / (stem + ".result.json"), result)


class OpenDocument(adsk.core.CustomEventHandler):
    def notify(self, args):
        job = args.additionalInfo
        if job.startswith("analysis:"):
            handle_analysis(job.removeprefix("analysis:"))
            return
        request = read(REQUEST)
        if job != request.get("job") or time.time() - request.get("created", 0) >= 90:
            return
        result = {"job": job}
        try:
            if request.get("action") == "refresh-fusion":
                message = refresh_history()
                result.update(status="refreshed", message=message)
            else:
                result.update(status="opened", message=open_document(request))
        except Exception as error:
            result.update(status="failed", message=str(error))
        write(RESULT, result)


def run(context):
    global _app, _event, _handler, _worker, _stop
    try:
        _app = adsk.core.Application.get()
        _event = _app.registerCustomEvent(EVENT)
        if not _event:
            raise RuntimeError("Branchboard's Fusion event is already registered.")
        _handler = OpenDocument()
        _event.add(_handler)
        _stop = threading.Event()
        READY.touch()
        ANALYSIS_READY.touch()
        _worker = threading.Thread(target=watch)
        _worker.start()
    except Exception:
        _app.log(traceback.format_exc())
        (PROJECT_TREE / "fusion-diagnostics.local").write_text(traceback.format_exc(), encoding="utf-8")
        if _event:
            _event.remove(_handler)
            _app.unregisterCustomEvent(EVENT)
        _event = _handler = _worker = None
        raise


def stop(context):
    global _event, _handler, _worker
    if _worker:
        _stop.set()
        _worker.join(timeout=1)
    if _event:
        _event.remove(_handler)
        _app.unregisterCustomEvent(EVENT)
    READY.unlink(missing_ok=True)
    ANALYSIS_READY.unlink(missing_ok=True)
    _event = _handler = _worker = None
