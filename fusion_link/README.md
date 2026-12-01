# Fusion → MATLAB geometry link

The vibration engine no longer uses a hardcoded geometry file. It reads `../cad_live/`, which the **RoverVibrationLink** Fusion add-in rewrites every time the assembly is saved.

```
edit CAD in Fusion ──save──▶ add-in re-extracts geometry (~3 s) ──▶ cad_live/geometry.json + meshes
                                                                          │
                       d = Rover_6DOF_STEP;  /  computeDesign(in)  ◀──────┘  (read on every run)
```

## Setup (once)

1. The add-in folder is symlinked into Fusion's add-ins folder (`~/Library/Application Support/Autodesk/Autodesk Fusion 360/API/AddIns/RoverVibrationLink`). Edits in this repo take effect when the add-in restarts.
2. In Fusion: **Utilities → Add-Ins → Scripts and Add-Ins → Add-Ins tab → RoverVibrationLink → Run**. The manifest sets *Run on startup*, so later Fusion sessions start it automatically.

## What triggers an export

| Event | Result |
| --- | --- |
| Save the linked assembly (`link_config.json` → `document`) | Export |
| Save a document it references (e.g. the `BASE UNIT ASSEMBLY STEP 242` xref holding the 7A enclosure) | Out-of-date references are refreshed in the linked assembly, then export |
| Open the latest linked assembly, or start the add-in with it open | Export |
| **Utilities → Add-Ins → Export to MATLAB vibration model** | Export now, including unsaved edits (the report flags these) |

Messages go to the Text Commands palette (**View → Show Text Commands**).

## How the CAD is read (rules, not part lists)

| Role | Rule |
| --- | --- |
| Moving (7A box) | Every solid body under the occurrence `BOX_MOVING`. One part each, density from `in.density` in MATLAB. |
| Moving (joined assemblies) | Any occurrence **rigidly joined** (joint, as-built joint or rigid group) to `BOX_MOVING`, recursively. One part per sub-component, density from the Fusion material. Today this picks up `7B Thermal Package - split carrier` via the as-built joint "Thermal carrier to 7A moving shell". |
| Ignored | Bodies named `KO_*`, `IF_*`, `*_KO_*`, `*Envelope*`, `*keepout*`; components `KEEPOUTS*` and `DATUMS`; bodies whose **own** light bulb is off (reference geometry, e.g. the 9C `PositionDrawingv5` body). Hiding a whole component, as with LID, does not remove it. |
| Fixed | Every other solid body: chassis, 9C tracks, lower brackets and pins. |
| Mounts | `<TAG>_Pin_Upper` (moving) paired with `<TAG>_Pin_Lower` (fixed); pin centre = bounding-box centre. The engine needs exactly four pairs. |
| Sensor | A construction point named `SENSOR` or `ACCELEROMETER` anywhere in the design; otherwise the default lid point `[0.025, −0.001, 0.0823] m`. |
| Clearance | Exact minimum distance from each moving part to the nearest fixed body (`measureMinimumDistance`), with a bounding-box prune. |

Frame: simulation `[x y z]` = Fusion world `[Z X Y]`, metres (same as the old snapshot). The fixed-side mesh is cached and re-meshed only when a fixed body moves or changes.

**Validated 26 Nov 2026** against `Rover_STEP_geometry.mat`. With `in.includeAttached = false`, the live export gives the same mass (0.7722 kg), CG, inertia tensor and six modes, the same pin centres (0.000 mm) and the same 5.00 mm minimum reference gap. The sampled clearance bound is about 0.5 mm more conservative: Fusion models the chamfer plates as 4 bodies rather than 6, so the per-part boxes are larger.

## MATLAB options

```matlab
in = defaultInputs;
in.geometryFile    = fullfile(pwd,'cad_live');            % live (default)
in.geometryFile    = 'Rover_STEP_geometry.mat';           % frozen snapshot
in.includeAttached = false;                               % bare 7A box, without the 7B package
cad = loadCadGeometry('cad_live');                        % inspect what was exported
```

If `cad_live/` is empty, `computeDesign` warns and falls back to the snapshot. The report's first lines name the geometry source, the Fusion version number and the export time.
## Open Fusion cloud designs from Branchboard

In Fusion, open **Utilities → Add-Ins → Scripts and Add-Ins**, then use **Script or add-in from device** to select the `BranchboardFusion` folder in this checkout. Run the add-in and leave **Run on Startup** enabled. This add-in opens linked cloud documents when you click **Open in Fusion** in Branchboard.

The local file `project-tree/fusion-links.local.json` maps Branchboard IDs to Fusion lineage IDs, document names, cloud versions and Autodesk hub URLs. Keep this file local. Branchboard uses `Fusion web` when you want to view the document in the hub. The MATLAB geometry preview continues to use the analysis export.

Use **CAD history → Refresh from Fusion** to fetch saved versions, dates and notes. The ignored `project-tree/fusion-history.local.json` cache keeps the last history available while Fusion is closed. To switch versions of a document already open in Fusion, close its tab before opening the other version from Branchboard. Opening an older saved version skips the automatic live export.

## Analyse a saved Fusion version in MATLAB

In Isolator Designer, choose **Choose from Fusion history...** and select a node from the shared Branchboard graph. The first run of an uncached version opens the selected cloud state in Fusion and directly extracts mass properties, pins and meshes using the same extractor as the live link. It verifies the saved version and recorded assembly references. The result is stored under the ignored `project-tree/fusion-analysis.local/` folder and reused on subsequent runs. Main v8 and Option A v2 already have verified exports in this checkout. The Option B and C working-draft exports are available in **CAD model**.

A different open version of the same document can block a first extraction. Close its tab in Fusion and retry. Automatic live exports skip the analysis document, and the extraction leaves cloud save history untouched.
