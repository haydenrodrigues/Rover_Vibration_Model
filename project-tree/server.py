"""Serve the rover tree and a same-origin interface to the local Git checkout."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Lock
from urllib.parse import parse_qs, unquote, urlsplit


ASSETS = Path(__file__).resolve().parent
STATIC = {"index.html", "app.js", "branches.js", "mesh.js", "style.css", "fusion-graph.json"}
CONTENT_TYPES = {".html": "text/html", ".js": "text/javascript", ".css": "text/css",
                 ".json": "application/json", ".log": "text/plain", ".md": "text/plain",
                 ".m": "text/plain", ".bin": "application/octet-stream",
                 ".pptx": "application/vnd.openxmlformats-officedocument.presentationml.presentation"}
STUDY_FILES = {".json", ".log", ".md", ".m", ".pptx", ".html"}
ROOT_FILES = {"cad-models.json", "STATUS_LOG.md", "README.md", "HANDOVER_2026-11-30_optionB_engine_v2.md"}
DESIGN_PARENTS = {"integration": "", "raised-mount": "integration", "option-b": "raised-mount",
                  "option-c": "raised-mount", "split-layout": "option-b", "payload": "raised-mount"}
LOCK = Lock()


class ActionError(Exception):
    pass


def run(command, root, check=True):
    env = {**os.environ, "GIT_TERMINAL_PROMPT": "0", "GH_PROMPT_DISABLED": "1"}
    result = subprocess.run(command, cwd=root, env=env, capture_output=True,
                            encoding="utf-8", errors="replace", timeout=90)
    output = "\n".join(part.strip() for part in (result.stdout, result.stderr) if part.strip())
    output = re.sub(r"(https?://)[^/@\s]+@", r"\1[redacted]@", output)
    if result.returncode and check:
        raise ActionError(output or "Git command failed.")
    return result, output


def git(root, *args, check=True):
    # Split every argument and disable pathspec magic for user-selected filenames.
    return run(["git", "--no-pager", "--literal-pathspecs", *args], root, check)


def fusion_local(root, stem):
    path = root / "project-tree" / f"fusion-{stem}.local.json"
    if path.parent.is_symlink() or path.is_symlink():
        raise ActionError("Fusion link files must be stored directly in this checkout.")
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def fusion_links(root):
    links = {}
    for branch, record in fusion_local(root, "links").items():
        if not isinstance(record, dict) or not all(isinstance(record.get(k), str) for k in ("id","name","url")):
            continue
        if not re.fullmatch(r"urn:adsk\.wipprod:dm\.lineage:[\w-]+", record["id"]):
            continue
        try:
            url = urlsplit(record["url"])
        except ValueError:
            continue
        if (url.scheme == "https" and url.hostname and url.hostname.endswith(".autodesk360.com")
                and not url.username and not url.password and url.path.startswith("/g/projects/")):
            links[branch] = record
    return links


def queue_fusion_request(root, action, branch, version):
    record = fusion_links(root).get(branch) if isinstance(branch, str) else None
    if action == "open-fusion" and not record:
        raise ActionError("No Fusion cloud model is linked to this branch.")
    if version is not None and (type(version) is not int or version < 1):
        raise ActionError("Select a valid saved Fusion version.")
    if action == "refresh-fusion" and not fusion_links(root):
        raise ActionError("No Fusion cloud models are linked in this checkout.")
    request = fusion_local(root, "open")
    result = fusion_local(root, "open-result")
    if request.get("job") != result.get("job") and time.time() - request.get("created", 0) < 90:
        raise ActionError("Fusion is still processing the previous request.")
    folder = root / "project-tree"
    try:
        bridge_running = time.time() - (folder / "fusion-ready.local").stat().st_mtime < 8
    except OSError:
        bridge_running = False
    if not bridge_running:
        raise ActionError("Start Fusion and run the BranchboardFusion add-in, or use Fusion web.")
    job = secrets.token_hex(16)
    with tempfile.NamedTemporaryFile("w", encoding="utf-8", dir=folder, delete=False) as f:
        pending = Path(f.name)
        try:
            json.dump({"job":job,"action":action,"branch":branch,"id":record["id"] if record else None,
                       "version":version,"created":time.time()}, f)
            f.close()
            os.replace(pending, folder / "fusion-open.local.json")
        finally:
            pending.unlink(missing_ok=True)
    if action == "open-fusion" and sys.platform == "darwin":
        run(["/usr/bin/open","-b","com.autodesk.fusion360"], root, check=False)
    return job


def design_path(root):
    path = root / "project-tree" / "design-overrides.json"
    if path.parent.is_symlink() or path.is_symlink():
        raise ActionError("The design record store must be a regular file in this checkout.")
    return path


def read_designs(root):
    path = design_path(root)
    if not path.exists():
        return {}
    try:
        designs = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(designs, dict):
            raise ValueError()
        for key, record in designs.items():
            validate_record(record)
            if record["id"] != key:
                raise ValueError()
        return designs
    except (OSError, ValueError, ActionError):
        raise ActionError("Correct the contents of project-tree/design-overrides.json and refresh.") from None


def validate_record(item):
    if not isinstance(item, dict):
        raise ActionError("Supply a design record.")
    for key, limit in {"id": 80, "name": 80, "type": 32, "parent": 80, "status": 20, "ref": 120,
                       "cad": 120, "summary": 500, "next": 500, "date": 10, "color": 10}.items():
        value = item.get(key)
        if not isinstance(value, str) or len(value) > limit or "\0" in value:
            raise ActionError(f"Invalid design {key}.")
    if not re.fullmatch(r"[a-z0-9-]+", item["id"]) or not item["name"].strip():
        raise ActionError("A design record needs a valid ID and name.")
    values = item.get("values")
    if not isinstance(values, dict) or any(
        key not in {"pitch14", "pitch12", "translation", "gap"} or not isinstance(pair, list) or
        len(pair) != 2 or any(type(value) not in (int, float, str) for value in pair)
        for key, pair in values.items()
    ):
        raise ActionError("Analysis results need Earth / Mars pairs.")
    parameters, links = item.get("parameters"), item.get("links")
    if not isinstance(parameters, list) or any(
        not isinstance(pair, list) or len(pair) != 2 or not all(isinstance(value, str) for value in pair)
        for pair in parameters
    ) or not isinstance(links, list) or any(
        not isinstance(link, dict) or any(not isinstance(link.get(key), str) for key in ("title", "path"))
        for link in links
    ):
        raise ActionError("Supply valid design parameters and references.")


def verify_lineage(designs):
    parents = {**DESIGN_PARENTS, **{key: value["parent"] for key, value in designs.items()}}
    for item in parents:
        visited = set()
        while item:
            if item in visited or item not in parents:
                raise ActionError("Choose an existing parent without introducing a cycle.")
            visited.add(item)
            item = parents[item]


def git_state(root):
    def out(*args):
        return git(root, *args)[0].stdout

    status = out("status", "--porcelain=v1", "-z", "--untracked-files=all")
    tokens = iter(status.rstrip("\0").split("\0") if status else [])
    changes = []
    for token in tokens:
        code, path = token[:2], token[3:]
        old = next(tokens) if "R" in code or "C" in code else None
        changes.append({"code": code, "path": path, "old": old})
    refs = out("for-each-ref", "--format=%(refname:short)%09%(upstream:short)%09%(objectname:short)%09%(worktreepath)%09%(subject)", "refs/heads")
    branches = []
    for line in refs.splitlines():
        name, upstream, rev, worktree, subject = line.split("\t", 4)
        branches.append({"name": name, "upstream": upstream, "rev": rev,
                         "otherWorktree": bool(worktree and Path(worktree).resolve() != root), "subject": subject})
    remotes = out("remote").splitlines()
    head = git(root, "symbolic-ref", "--quiet", "--short", "HEAD", check=False)[0].stdout.strip()
    merge = git(root, "rev-parse", "--quiet", "--verify", "MERGE_HEAD", check=False)[0].returncode == 0
    upstream = next((item["upstream"] for item in branches if item["name"] == head), "")
    divergence = git(root, "rev-list", "--left-right", "--count", "HEAD...@{upstream}", check=False)[0].stdout.split() if upstream else []
    logs = git(root, "log", "-8", "--date=short", "--format=%h%x09%ad%x09%s", check=False)[0].stdout
    try:
        designs, design_error = read_designs(root), ""
        verify_lineage(designs)
    except ActionError as err:
        designs, design_error = {}, str(err)
    return {"branch": head, "branches": branches, "remotes": remotes, "upstream": upstream,
            "ahead": int(divergence[0]) if len(divergence) == 2 else 0,
            "behind": int(divergence[1]) if len(divergence) == 2 else 0,
            "changes": changes, "merging": merge, "designs": designs, "designError": design_error,
            "forge": bool(shutil.which("gh")),
            "history": [{"rev": rev, "date": date, "subject": subject}
                        for rev, date, subject in (row.split("\t", 2) for row in logs.splitlines())]}


def perform(root, data):
    if data.get("action") in {"open-fusion", "refresh-fusion"}:
        return queue_fusion_request(root, data["action"], data.get("branch"), data.get("version"))
    state = git_state(root)
    action = data.get("action")
    current = state["branch"]
    names = {branch["name"] for branch in state["branches"]}
    if action in {"stage", "unstage", "commit", "merge", "abort", "pull", "push", "switch", "diff", "save-design"} and data.get("current") != current:
        raise ActionError("The checked-out branch changed. Refresh and review the action again.")

    def field(key):
        value = data.get(key)
        if not isinstance(value, str) or not value.strip() or "\0" in value or len(value) > 4000:
            raise ActionError(f"Supply a valid {key}.")
        return value.strip()

    def branch(key):
        name = field(key)
        if name not in names or name.startswith("-"):
            raise ActionError("Choose an existing local branch.")
        return name

    def remote():
        name = field("remote")
        if name not in state["remotes"] or name.startswith("-"):
            raise ActionError("Choose a configured Git remote.")
        return name

    def require_clean():
        if state["changes"] or state["merging"]:
            raise ActionError("Commit or resolve your current work before switching, merging or pulling.")

    def create_branch(name, base):
        if name.startswith("-") or name == "HEAD" or "@" == name or "@{" in name:
            raise ActionError("Choose a valid literal branch name.")
        git(root, "check-ref-format", "--branch", name)
        return git(root, "branch", "--", name, "refs/heads/" + base)[1] or f"Created {name} from {base}."

    if action == "branch":
        return create_branch(field("name"), branch("base"))
    if action == "save-design":
        if state["designError"]:
            raise ActionError(state["designError"])
        record = data.get("record")
        validate_record(record)
        designs = {**state["designs"], record["id"]: record}
        verify_lineage(designs)
        base = branch("base") if data.get("createBranch") else ""
        ref = record["ref"]
        if base and not ref:
            raise ActionError("Enter a Git branch name.")
        if not base and ref and ref not in names:
            raise ActionError("Choose an existing local branch.")
        store = design_path(root)
        store.parent.mkdir(exist_ok=True)
        with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=store.parent, delete=False) as file:
            temporary = Path(file.name)
            try:
                json.dump(designs, file, indent=2, ensure_ascii=False, allow_nan=False)
                file.write("\n")
                file.close()
                if base:
                    create_branch(ref, base)
                try:
                    os.replace(temporary, store)
                except OSError:
                    if base:
                        git(root, "branch", "-d", "--", ref, check=False)
                    raise
            finally:
                temporary.unlink(missing_ok=True)
        return f"Saved {record['name']} in the checkout" + (f" and created {ref}." if base else ".")
    if action == "switch":
        require_clean()
        return git(root, "switch", "--", branch("target"))[1]
    if action in {"stage", "unstage"}:
        requested = data.get("paths")
        if not isinstance(requested, list) or not requested or not all(isinstance(p, str) for p in requested):
            raise ActionError("Select at least one changed file.")
        available = {item["path"]: item for item in state["changes"]}
        if not all(path in available for path in requested):
            raise ActionError("Refresh the file list and select currently changed files.")
        paths = list(dict.fromkeys(p for path in requested for p in (path, available[path]["old"]) if p))
        if action == "stage":
            return git(root, "add", "--", *paths)[1] or f"Staged {len(requested)} file(s)."
        return git(root, "restore", "--staged", "--", *paths)[1] or f"Unstaged {len(requested)} file(s)."
    if action == "diff":
        path = data.get("path")
        item = next((entry for entry in state["changes"] if entry["path"] == path), None)
        if not item:
            raise ActionError("Choose a currently changed file.")
        flags = ("--no-ext-diff", "--no-textconv")
        if item["code"] == "??":
            result, output = git(root, "diff", *flags, "--no-index", "--", os.devnull, path, check=False)
            if result.returncode > 1:
                raise ActionError(output)
        else:
            paths = [value for value in (item["old"], path) if value]
            staged = git(root, "diff", *flags, "--cached", "--", *paths)[1]
            unstaged = git(root, "diff", *flags, "--", *paths)[1]
            output = "\n\n".join(title + "\n" + diff for title, diff in (("Staged", staged), ("Unstaged", unstaged)) if diff)
        return output[:80000] if output else "No line diff is available."
    if action == "commit":
        if not current:
            raise ActionError("Switch to a branch before committing.")
        if not state["merging"] and not any(item["code"][0] not in " ?!" for item in state["changes"]):
            raise ActionError("Stage the files you want to commit.")
        return git(root, "commit", "-m", field("message"))[1]
    if action == "merge":
        require_clean()
        target = branch("target")
        if not current or current == target:
            raise ActionError("Check out the destination branch and choose a different source.")
        return git(root, "merge", "--no-edit", "refs/heads/" + target)[1]
    if action == "abort":
        if not state["merging"]:
            raise ActionError("There is no merge to abort.")
        return git(root, "merge", "--abort")[1] or "Merge aborted."
    if action == "fetch":
        return git(root, "fetch", "--", remote())[1] or "Fetch complete."
    if action == "pull":
        require_clean()
        if not state["upstream"]:
            raise ActionError("The current branch has no upstream.")
        return git(root, "pull", "--ff-only")[1]
    if action == "push":
        if not current or state["merging"]:
            raise ActionError("Check out a branch and finish the merge before pushing.")
        name = remote()
        return git(root, "push", "--set-upstream", "--", name, f"refs/heads/{current}:refs/heads/{current}")[1]
    if action == "forge-fork":
        if not state["forge"]:
            raise ActionError("Install and authenticate GitHub CLI to create a GitHub fork.")
        url = git(root, "remote", "get-url", "--", remote())[0].stdout.strip()
        match = re.fullmatch(r"(?:https://github\.com/|ssh://git@github\.com/|git@github\.com:)([\w.-]+/[\w.-]+?)(?:\.git)?/?", url)
        if not match:
            raise ActionError("Choose a remote hosted at github.com.")
        return run(["gh", "repo", "fork", match[1], "--clone=false", "--remote=false"], root)[1]
    raise ActionError("Unknown Git action.")


def make_handler(root, port):
    authority = f"127.0.0.1:{port}"
    session_key = secrets.token_urlsafe(32)
    assets = {name: (ASSETS / name).read_bytes() for name in STATIC}
    workspace_id = hashlib.sha256(os.fsencode(root)).hexdigest()

    class Handler(BaseHTTPRequestHandler):
        def send_content(self, code, data, media, policy=None):
            self.send_response(code)
            self.send_header("Content-Type", media)
            self.send_header("Content-Length", str(len(data)))
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Referrer-Policy", "no-referrer")
            self.send_header("X-Frame-Options", "DENY")
            if policy:
                self.send_header("Content-Security-Policy", policy)
            self.end_headers()
            self.wfile.write(data)

        def send_json(self, code, data):
            self.send_content(code, json.dumps(data).encode(), "application/json")

        def permitted_host(self):
            if self.headers.get("Host") == authority:
                return True
            self.send_error(403)
            return False

        def do_GET(self):
            if not self.permitted_host():
                return
            path = unquote(urlsplit(self.path).path)
            if path == "/api/health":
                self.send_json(200, {"application": "rover-branchboard", "workspace": workspace_id})
                return
            if path == "/api/state":
                try:
                    with LOCK:
                        self.send_json(200, {**git_state(root), "fusionLinks":fusion_links(root),
                                             "fusionHistory":fusion_local(root, "history"), "token": session_key})
                except (ActionError, subprocess.TimeoutExpired) as err:
                    self.send_json(500, {"error": str(err)})
                return
            if path == "/api/fusion-open":
                job = parse_qs(urlsplit(self.path).query).get("job", [""])[0]
                result = fusion_local(root, "open-result")
                if job and result.get("job") == job:
                    self.send_json(200, result)
                elif job and fusion_local(root, "open").get("job") == job:
                    self.send_json(200, {"status":"pending"})
                else:
                    self.send_json(404, {"error":"Fusion request not found."})
                return
            name = path.strip("/") or "index.html"
            requested = Path(name)
            mesh = name.startswith("studies/") and requested.name == "moving_mesh.bin"
            if name in assets:
                content_type = CONTENT_TYPES[requested.suffix] + "; charset=utf-8"
                policy = "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; base-uri 'none'" if name == "index.html" else None
                self.send_content(200, assets[name], content_type, policy)
                return
            if name in ROOT_FILES or mesh or name.startswith("studies/") and requested.suffix in STUDY_FILES:
                parts = Path(name).parts
                file = (root / name).resolve()
                if any(part.startswith(".") for part in parts) or not file.is_relative_to(root) or name.startswith("studies/") and not file.is_relative_to(root / "studies"):
                    self.send_error(404)
                    return
            else:
                self.send_error(404)
                return
            if not file.is_file():
                self.send_error(404)
                return
            content_type = CONTENT_TYPES[file.suffix]
            if file.suffix != ".bin" and not content_type.startswith("application/vnd."):
                content_type += "; charset=utf-8"
            policy = None
            if file.suffix == ".html":
                policy = "sandbox; default-src 'none'; style-src 'unsafe-inline' https://fonts.googleapis.com; font-src https://fonts.gstatic.com"
            self.send_content(200, file.read_bytes(), content_type, policy)

        def do_POST(self):
            if not self.permitted_host():
                return
            if self.path != "/api/action" or self.headers.get("Origin") != f"http://{authority}" or not secrets.compare_digest(self.headers.get("X-Rover-Token", ""), session_key):
                self.send_error(403)
                return
            if self.headers.get_content_type() != "application/json":
                self.send_error(415)
                return
            try:
                size = int(self.headers.get("Content-Length", "0"))
                if not 1 <= size <= 262144:
                    raise ValueError()
                data = json.loads(self.rfile.read(size))
                if not isinstance(data, dict):
                    raise ValueError()
            except (ValueError, UnicodeError):
                self.send_json(400, {"error": "Invalid action request."})
                return
            try:
                with LOCK:
                    output = perform(root, data)
                self.send_json(200, {"output": output})
            except (ActionError, OSError, ValueError, subprocess.TimeoutExpired) as err:
                self.send_json(409, {"error": str(err)})

    return Handler


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--repo", type=Path, default=ASSETS.parent)
    args = parser.parse_args()
    root = Path(git(args.repo.resolve(), "rev-parse", "--show-toplevel")[0].stdout.strip()).resolve()
    with ThreadingHTTPServer(("127.0.0.1", args.port), make_handler(root, args.port)) as server:
        print(f"Rover project tree: http://127.0.0.1:{args.port}", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
