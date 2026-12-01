"""Fusion add-in: keep the MATLAB vibration model's geometry in step with the CAD.

Every time the linked assembly (or any document it references, such as the
BASE UNIT xref that holds the 7A enclosure) is saved, the add-in refreshes
out-of-date references and re-exports the geometry to Rover_6DOF_STEP/cad_live/.
computeDesign reads that folder on every run, so the next MATLAB run uses the
saved CAD. An "Export to MATLAB vibration model" button (Utilities > Add-Ins)
forces an export, including unsaved edits.

Settings: link_config.json next to this file.
"""
import adsk.core, adsk.fusion
import os, sys, json, traceback, importlib

HERE = os.path.dirname(os.path.realpath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import cad_export

CMD_ID = 'RoverVibrationLink_Export'
PANEL_ID = 'SolidScriptsAddinsPanel'
_handlers = []


def _config():
    with open(os.path.join(HERE, 'link_config.json')) as f:
        cfg = json.load(f)
    cfg['exportDir'] = os.path.normpath(os.path.join(HERE, cfg.get('exportDir', '../../cad_live')))
    return cfg


def _log(msg):
    app = adsk.core.Application.get()
    app.log(msg)
    try:
        palette = app.userInterface.palettes.itemById('TextCommands')
        if palette:
            palette.writeText(msg)
    except Exception:
        pass


def _is_historical(doc):
    data = doc.dataFile if doc else None
    return data is not None and data.versionNumber < data.latestVersionNumber


def _is_target(doc, cfg):
    if doc is None or doc.objectType != adsk.fusion.FusionDocument.classType():
        return False
    if not doc.isVisible or _is_historical(doc):
        return False
    name = cfg.get('document') or ''
    return doc.name in (name, *cfg.get('documentAliases', [])) if name else True


def _references(doc, other):
    """True if doc references other (directly or via nested xrefs)."""
    if other.dataFile is None:
        return False
    oid = other.dataFile.id
    for r in cad_export.document_references(doc):
        if r.dataFile and r.dataFile.id == oid:
            return True
    return False


def _export(doc, reason):
    cfg = _config()
    importlib.reload(cad_export)
    if any(r.isOutOfDate for r in cad_export.document_references(doc)) and cfg.get('autoUpdateReferences', True):
        doc.updateAllReferences()
    meta = cad_export.export(doc, cfg['exportDir'], log=_log)
    _log('Rover vibration link (%s): MATLAB geometry updated from "%s".' % (reason, doc.name))
    return meta


def _on_saved_or_opened(doc, reason):
    if reason == 'open' and (not doc.isVisible or _is_historical(doc)):
        return
    cfg = _config()
    app = adsk.core.Application.get()
    for target in list(app.documents):
        if not _is_target(target, cfg):
            continue
        if target == doc or _references(target, doc):
            try:
                _export(target, reason)
            except Exception:
                _log('Rover vibration link: export failed\n' + traceback.format_exc())


class _DocEventHandler(adsk.core.DocumentEventHandler):
    def __init__(self, reason):
        super().__init__()
        self.reason = reason

    def notify(self, args):
        try:
            _on_saved_or_opened(args.document, self.reason)
        except Exception:
            _log('Rover vibration link: ' + traceback.format_exc())


class _ExecuteHandler(adsk.core.CommandEventHandler):
    def notify(self, args):
        app = adsk.core.Application.get()
        try:
            meta = _export(app.activeDocument, 'manual')
            gaps = [p['referenceGap'] for p in meta['parts']]
            app.userInterface.messageBox(
                'Exported %d moving parts (%d kg in CAD materials), %d fixed bodies.\n'
                'Minimum reference gap %.2f mm.\n\n%s' % (
                    len(meta['parts']), round(sum(p['cadMass'] for p in meta['parts']), 2),
                    meta['nFixedBodies'], 1000 * min(gaps), _config()['exportDir']),
                'Rover vibration link')
        except Exception:
            app.userInterface.messageBox('Export failed:\n' + traceback.format_exc(), 'Rover vibration link')


class _CreatedHandler(adsk.core.CommandCreatedEventHandler):
    def notify(self, args):
        h = _ExecuteHandler()
        args.command.execute.add(h)
        _handlers.append(h)


def run(context):
    app = adsk.core.Application.get()
    ui = app.userInterface
    for event, reason in ((app.documentSaved, 'save'), (app.documentOpened, 'open')):
        h = _DocEventHandler(reason)
        event.add(h)
        _handlers.append((event, h))
    cmd = ui.commandDefinitions.itemById(CMD_ID) or ui.commandDefinitions.addButtonDefinition(
        CMD_ID, 'Export to MATLAB vibration model',
        'Re-extract mass properties, mount pins, clearances and meshes for Rover_6DOF_STEP.')
    created = _CreatedHandler()
    cmd.commandCreated.add(created)
    _handlers.append(created)
    panel = ui.allToolbarPanels.itemById(PANEL_ID)
    if panel and not panel.controls.itemById(CMD_ID):
        panel.controls.addCommand(cmd)
    # Sync once at start-up if the linked assembly is already open.
    cfg = _config()
    for doc in list(app.documents):
        if _is_target(doc, cfg):
            try:
                _export(doc, 'start-up')
            except Exception:
                _log('Rover vibration link: start-up export failed\n' + traceback.format_exc())
    _log('Rover vibration link running: saves of "%s" update %s' % (cfg.get('document') or 'any enclosure assembly', cfg['exportDir']))


def stop(context):
    app = adsk.core.Application.get()
    ui = app.userInterface
    for item in _handlers:
        if isinstance(item, tuple):
            item[0].remove(item[1])
    _handlers.clear()
    panel = ui.allToolbarPanels.itemById(PANEL_ID)
    ctl = panel.controls.itemById(CMD_ID) if panel else None
    if ctl:
        ctl.deleteMe()
    cmd = ui.commandDefinitions.itemById(CMD_ID)
    if cmd:
        cmd.deleteMe()
