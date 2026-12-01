# 7A rover isolator design model

This repository sizes the four spring–damper mounts that isolate the **7A enclosure and the 7B thermal package** from the rover chassis. It reads the CAD assembly from Fusion and takes the vibration targets from the 7A PDS. It then finds mount stiffness and damping that isolate the box on Earth and Mars while keeping the springs seated and the box clear of the chassis.

It also holds the design studies that shaped the current layout options. Two tools sit on top of the model: **Isolator Designer**, a MATLAB app, and **Rover Branchboard**, a local web board that tracks CAD versions and design options.

> **Starting a new session? Read [STATUS_LOG.md](STATUS_LOG.md) first.** It holds the current state, every number with the run that produced it, the decision history, the idea register and workflow traps. This README is the high-level guide. The status log is the detailed record.

---

## Where things stand (1 Dec 2026)

**The concept is settled.** We use coil spring + damper isolators: four mounts, leaning 35° inboard, with about 1.5 N/mm per mount. Off-the-shelf elastomer, wire-rope and pad mounts are too stiff at our mass (about 1 kg per mount) and amplify at 10–14 Hz. The group chose coils on 13 Nov.

**Translational isolation passes.** Every layout studied meets the 14 Hz target of T ≤ 0.30 on Earth and Mars. Mars sits on the limit, at about 0.30.

**The open question is pitch rocking, and it comes down to where the mounts sit.** Mounts at the corners (x ≈ ±135 mm) put the pitch mode near 10 Hz. At that spacing the box rocks *more* than the chassis at 10–14 Hz. Moving stiffness inboard lowers the pitch mode. Spring angle and leaf springs don't fix it. The supergroup has to decide whether rocking near 10–14 Hz matters for what 7B and 7C carry. Three layouts are built in CAD and run through the model:

| Option | What it is | Pitch T at 14 Hz (Earth / Mars) | Translation T at 14 Hz | Min. nominal gap | Main issue |
|---|---|---|---|---|---|
| **A** – raised-mount fork | Chamfered corners, mounts at the corners, raised to meet the 5 mm crossbar limit | 1.23 / 1.62 (amplifies) | 0.253 / 0.300 | 2.10 / 3.32 mm | Rocking. Strongly amplified at 10 Hz. |
| **B** – inboard spring pockets | Square corners, inclined coil pockets at x ±107.5 mm | 0.54 / 0.65 | 0.257 / 0.300 | 1.48 / 2.42 mm | The +Z pockets clash with the 7B valve and evaporator. Costs 25.4 cm³ of sealed volume. Mars pitch is still 1.13 at 12 Hz. |
| **C** – sliding bow springs | Keeps the chamfers. Adds one leaf bow per crossbar tunnel and softens the corner springs. | 0.65 / 0.74 | 0.274 / 0.294 | 2.94 / 4.01 mm | Halves the sideways support (lowest modes about 4.3 Hz). Friction at the crest. The 140 mm bow is 0.13 mm into the crossbar shoulder at full drop. Mars pitch is 1.35 at 12 Hz. |
| B variant – split layout | B's inboard pins at −Z, A's chamfers kept at +Z | 0.70 / 0.90 | about 0.260 / 0.300 | not checked | A frequency-only screen. Needs a CAD build for fit and clearance. |

The comparisons use the transmissibility criterion. Each row uses its own solved or study spring settings; see *Design history* for the sources. The original Integration 01 v8 layout gave pitch T of 1.03 / 1.35 with 4.2 mm gaps. Its mounts, however, hung 16.2 mm below the crossbar underside against a 5 mm limit, so Option A replaced it.

**Settled.** Coil + damper. The 30–40° lean (35° in CAD). The 25 mm pin/spring length. The isolated body is 7A + 7B (3.91 kg). Mounts raised to meet the 5 mm crossbar rule. The transmissibility criterion is used for verdicts.

**Open.** The corner layout (A / B / C). Damper design. Spring specification: the CAD coil's 1.5 mm wire gives about 8 N/mm. Use 1.0 mm wire with 2 active coils instead, about 1.46 N/mm. CAD materials: several 7A parts still default to steel, giving 4.67 kg in Fusion against 3.91 kg in the model. The 7C payload case. Travel stops for slopes. Measured chassis input.

The supergroup material is in `studies/2026-11-28_raised_mount/`: `supergroup_evaluation.html` is the master write-up, and `7A_Isolation_Supergroup_Deck.pptx` has 18 slides with speaker notes.

---

## Quick start

**MATLAB** (no Optimisation Toolbox needed; the app runs solves on `backgroundPool`):

```matlab
d  = Rover_6DOF_STEP;                 % solve with defaults, print the report, draw figures and an animation
in = defaultInputs;                   % the spec block: edit fields, then
in.isolationCriterion = 'transmissibility';   % the criterion all current results use
d  = Rover_6DOF_STEP(in,false);       % report only, no figures
d  = computeDesign(in);               % engine only: returns the design struct, prints nothing
IsolatorDesigner                      % the GUI
```

Choose which CAD the run uses (see *Geometry and the Fusion link*):

```matlab
roverCadModels                         % list catalog IDs: live, main-v8, a-v2, b-draft, c-draft, ...
in.cadModel = 'b-draft';               % a catalog export
in.fusionVersion = struct('branch','raised-mount','number',4);   % or any saved Fusion version
```

To solve a mount design, leave `solveStiffness` and `solveDamping` on. To check a given design, turn them off and set `in.mounts.axialK`, `in.mounts.shearK` and `in.damping.zeta`. A full solve with mesh clearance takes 2–3 min; `in.clearanceMethod = 'screen'` takes about 30 s.

**Branchboard** (macOS; needs Python 3.10+ and Git). Double-click **Rover Branchboard.app** in Finder, or run `python3 project-tree/server.py` and open <http://127.0.0.1:8765>. If you downloaded the repo as a ZIP, macOS blocks the unsigned launcher the first time. Right-click it and choose **Open**.

---

## What's in the repo

| Path | What it is |
|---|---|
| **Model** | |
| `defaultInputs.m` | The spec block: densities, excitation targets, gravity cases, criterion, travel and clearance budget, mount settings, preload, optional load paths and slope cases. Values tagged PLACEHOLDER still need confirming. |
| `computeDesign.m` | The engine: geometry → mass properties → loaded equilibrium → modes, transmissibility and time response → stiffness and damping search → feasibility window. No UI code. |
| `Rover_6DOF_STEP.m` | Console front end: runs the engine, prints the report, draws the figures. |
| `printDesignReport.m` | The text report. The app reuses it for its Report tab. |
| `meshClearance.m` | Clearance gate: exact separation between the posed moving and fixed CAD meshes. |
| `loadCadGeometry.m` | Reads a Fusion export folder or a `.mat` snapshot. |
| `plotTransmissibility.m`, `plotModes.m`, `plotFeasibilityWindow.m`, `plotDesignSpace.m`, `animateResponse.m` | Plot helpers. Each takes an axes handle, so the console and the app share them. |
| `roverCadModels.m`, `cad-models.json` | The CAD catalog: named exports for Main, Options A/B/C and the snapshot. |
| `roverFusionHistory.m`, `roverFusionVersion.m`, `selectRoverFusionVersion.m` | Saved-version support: list Fusion history, extract and cache a saved version, and the app's picker. |
| `IsolatorDesigner.mlapp` | The App Designer GUI. Its original build plan is in `IsolatorDesigner-plan.md`. |
| **Geometry** | |
| `cad_live/` | Written by the Fusion add-in on every save of the Main assembly. It currently holds the v8 export (26 Nov 17:22). Don't edit it. |
| `Rover_STEP_geometry.mat` | A frozen snapshot of the 24 Nov STEP revision, without the 7B package. It is the fallback if `cad_live/` is empty. `baseline-run.txt` is the original bare-enclosure run. |
| **Fusion and tools** | |
| `fusion_link/RoverVibrationLink/` | Fusion add-in that exports the Main assembly to `cad_live/` on save. |
| `fusion_link/BranchboardFusion/` | Fusion add-in that opens cloud documents from Branchboard and extracts saved versions for analysis. |
| `fusion_link/README.md` | Setup and export rules for both add-ins. |
| `project-tree/`, `Rover Branchboard.app` | Branchboard: a local Python server, web UI and macOS launcher. |
| **Studies and records** | |
| `studies/2026-11-27_rocking/` | Spring angle, leaf spring, mount position and payload study on the v8 geometry. |
| `studies/2026-11-28_raised_mount/` | Option A/B/C exports and runs, the split-layout screen, `OptionC_PDS.md`, the supergroup page and deck. |
| `studies/2026-11-30_engine_v2/` | Verification of the engine's stops, contacts, slopes, sine dwell and payload solve. |
| `STATUS_LOG.md` | The running project record. Read this first. |
| `HANDOVER_2026-11-30_optionB_engine_v2.md` | Handover for the Option B build and engine v2: CAD details, the stall diagnosis, and Fusion scripting notes. |

---

## How the model works

The model is a **sizing tool**. Given the CAD, the vibration targets and an assumed chassis motion, it predicts how the isolated body moves. It then searches for mount stiffness and damping values that cut vibration while keeping the springs seated and the box clear of the chassis.

**Pipeline:** Fusion assembly → moving mass and mount geometry → gravity-loaded position → vibration response → mount selection.

### 1. Fusion defines what moves

Everything rigidly joined to the 7A shell is treated as **one rigid body**. In the current CAD that includes the 7B thermal package, which makes up about 3.1 of the 3.91 kg. The chassis, tracks and drive stand on the ground, so they are a prescribed moving base. From the export, MATLAB takes:
- part masses, CGs and inertias;
- the four upper and lower mount pin centres;
- the moving and fixed surface meshes;
- a lid accelerometer point.

Densities are set in `defaultInputs` rather than read from the CAD materials, with aluminium at 2700 kg/m³. The mount layout and angle come from the pins, so layouts are compared by changing the CAD and re-running.

### 2. Four mounts, six degrees of freedom

The body can translate fore-aft, sideways and vertically, and can roll, pitch and yaw. Each mount has:
- a spring along its pin-to-pin line;
- **guide (shear) stiffness** across that line;
- damping in both directions.

The inclined springs couple vertical and horizontal motion. The sideways stiffness is an assumption: 1.2× axial in the solved designs, with 0.5× as a more realistic coil. It has to be measured.

### 3. Gravity sets the operating point

With `preload = 'auto'`, the model picks each spring's unloaded length so that the body sits at the CAD position under Earth gravity. Front and rear preloads can differ to balance the CG. Mars then uses the **same springs**, so the box rises a few millimetres. The dynamics are linearised about each loaded position, which is why the seating check matters: if a spring unloads, the linear model no longer applies.

### 4. Three analyses

| Analysis | Question it answers |
|---|---|
| **Modes** | How does the body naturally vibrate? Six frequencies and mode shapes per gravity case. |
| **Transmissibility** | Under steady shaking at one frequency, what fraction of chassis acceleration reaches the lid? The `all` axis setting takes the worst combination of the three input directions. Roll, pitch and yaw transmissibility are reported too. |
| **Time response** | Over a chassis motion (by default an 18 s, 0.5–30 Hz six-axis chirp with a flat envelope), how far do the springs compress and rebound? How close does the box come to the chassis? The posed CAD meshes are checked for actual separation. A sweep this fast never builds a lightly damped mode up to steady state, so with the synthetic input the gates also use **steady resonance dwells** at the same amplitudes and the worst input phasing (`steadyStateDwell`). These raise the predicted stroke 2–5× over the old chirp. |

### 5. The search

Softer mounts isolate better but sag and move more. Damping controls resonance but transmits more above it. The solver works through that trade-off:
1. For each damping ratio in `zetaGrid`, it tries a range of shear/axial ratios.
2. At each ratio, it finds the **stiffest** axial rate that still meets the isolation targets in every gravity case.
3. It checks travel, seating, rotation and clearance there, then bisects down to the **softest** rate that still passes. That range is the feasibility window.
4. It keeps the damping ratio with the widest relative window, which gives the most tolerance on spring and damper scatter.

The output is a set of **effective mount properties** (axial and shear stiffness, ζ and damper coefficient per mount) plus a spring sizing summary. A physical spring, guide and damper still have to deliver them.

**Hard gates** on every candidate: stable modes, isolation, springs stay seated, clearance ≥ 1 mm, rotation < 5° and dynamic stroke within the travel budget. Slope and contact gates are added when those cases are set.

### Isolation criterion

`in.isolationCriterion` chooses how isolation is judged:
- `'transmissibility'` checks T at the lid sensor against the targets. This is the PDS requirement and the setting all current results use. The app starts on it.
- `'ceilings'` additionally requires every mode below a 1-DOF ceiling, which is more conservative. It finds no isolating stiffness for the coil designs checked at this mass, so it is no longer the default.

Body rotation per chassis rotation (roll, pitch, yaw) is reported for every excitation. It exceeds the T target at 10–14 Hz on current layouts, which the report flags. `gateRotationInput = true` makes the all-axes excitation gate it too. Whether the PDS T applies to rotation is a requirements decision. Chassis rotation inputs act about the simulation-frame origin, so a measured rotation input has to be given about the same point.

### Extra load paths and checks (engine v2, 30 Nov)

All of these are off by default, so older runs are unchanged. Inputs use SI units in the simulation frame: x fore-aft, y lateral, z up.

| Input | What it adds |
|---|---|
| `extraSprings` | Linear springs and dampers in parallel with the mounts, such as Option C's bows or inboard coils. Each row is `[x y z kx ky kz cx cy cz]`, optionally with a datum force. With auto preload, they share the weight with the mounts. |
| `stops` | Gapped compliant bump stops, given as position, closing direction, gap and stiffness. |
| `contacts` | One-sided sliding contacts with lift-off and Dahl friction, used for Option C's crests. `contactLinearization` picks slip or stick for the linear analyses. |
| `slopes`, `slopeMinGap` | Static tilt cases, e.g. the 45° stability requirement (REQ-ROV-10), with a gap gate. |
| `sineDwell` | A nonlinear sine dwell at a set frequency and amplitude. Use it to check transmissibility with stops or friction. |
| `clearanceAllowance` | Fabrication, deflection and thermal allowances subtracted from the nominal gap. |
| `preloadBasis` | `'all'` sets the springs for box + payload. `'box'` sets them for the empty box, so a payload sags them. |
| `meshTravelCap` | Above 15 mm of sampled travel, clearance falls back to the conservative screen. This stops large-motion candidates from stalling or exhausting memory. |
| `progressFcn` | A progress callback for long solves. |
| `damping.model` | `'viscous'` (default) or `'hysteretic'`: loss factor η = 2ζ, closer to a PE-foam damper. A viscous model overstates how much damping costs in isolation above resonance. |
| `damping.ratioReference` | `'bounce'` (default): ζ is the modal damping ratio of the bounce mode at the preload gravity, the mode a hammer test measures. `'mount'`: the old per-mount ratio from m/4, which gives modal ratios of 0.09–0.23 at a nominal 0.10. |
| `mounts.shearKBasis` | `'guide'` (default): shearK is a separate guide, and the compressed pin-ended coil adds its own −F/L lateral softening. `'inSitu'`: shearK was measured on the loaded coil in place, which already includes the softening, so it is not counted twice. Match this to how shearK is measured. |
| `spring` | Coil free and solid length, mean diameter and end condition. When set, a `spring` gate checks that the coil never goes solid and does not buckle (Shigley). It is off until the coil is chosen. |
| `steadyStateDwell` | Adds the resonance dwells to the synthetic input (default on). |

For machine-specific overrides, put a `function in = localInputs(in)` on the MATLAB path. `defaultInputs` calls it on every run, including runs from the app.

---

## Geometry and the Fusion link

The CAD lives in four Fusion cloud documents:

| Document | Cloud version | What the analysis uses |
|---|---|---|
| *7A Integration 01 - Main - 7B Thermal Package* | v9 | v8 export (`cad_live`, `cad_v8`). The v9 exports are invalid: 0 mm gap from placeholder springs. |
| *7A Integration 01 - A - Raised Mounts* | v5 | v2 export (`cad_fork_iso`), before the bracket trim. The trim only removes chassis material. |
| *7A Integration 01 - B - Inboard Spring Pockets* | v2 | Export of the v1 working draft (`cad_optb`) |
| *7A Integration 01 - C - Sliding Bow Springs* | v2 | Export of the v1 working draft (`cad_optc`) |

B and C were both forked from A v4. Standing rule: **no Fusion document is saved unless Hayden says so.**

A run can take its geometry from three sources:
1. **Live export.** RoverVibrationLink rewrites `cad_live/` on every save of the Main assembly. It also refreshes stale references and can export on demand, including unsaved edits, which the report flags.
2. **Catalog.** `in.cadModel` picks a named export from `cad-models.json`, such as `main-v8`, `a-v2`, `b-draft` or `c-draft`.
3. **Any saved version.** `in.fusionVersion` names a Branchboard branch and a version number. If no verified export exists, the BranchboardFusion add-in extracts that saved state into the ignored `project-tree/fusion-analysis.local/` cache. Later runs reuse it with Fusion closed. The engine checks that the geometry matches the requested version.

The CAD choice sets geometry and mount locations only. Spring rates, payloads and extra load paths are set separately. The report always names the geometry source, version and export time. Setup details are in [fusion_link/README.md](fusion_link/README.md).

**Export rules (fixed 1 Dec).** The sensor point is taken only from the moving box or an assembly joined to it. A SENSOR point on the chassis is ignored and named in the report, and two on the box is an error. Bodies placed directly in the root component count as fixed geometry. A rigid joint never pulls a chassis sub-assembly (anything holding a `_Pin_Lower`) into the moving set; such a joint is skipped and listed. The fixed-mesh cache is keyed on each body's volume, area and topology as well as its bounding box, so edits inside the box re-mesh. Meshes are tessellated to a 0.05 mm chord tolerance, and twice that is taken off every mesh gap. Exports made before these fixes need re-exporting to pick them up.

**Frames.** Fusion Y is up. The simulation frame is x fore-aft, y lateral, z up, mapped from Fusion [Z, X, Y]. Ground (the track grouser bottoms) is at sim z = −18.5 mm.

---

## Tools

### Isolator Designer (MATLAB app)

The left sidebar holds:
- the inputs: excitation and added-body tables, criterion, margin, clearance, travel, rotation, density and gravity cases;
- the solve switches, with fixed stiffness and ζ fields for forward runs;
- the CAD choice: the catalog dropdown, **Browse snapshot...**, or **Choose from Fusion history...**, which opens the same version graph as Branchboard.

**Run design** runs the engine in the background, so **Cancel** works. The right side has a verdict strip with the overall verdict, solved values and gate lamps, plus these tabs:
- Transmissibility
- Modes
- Travel & clearance
- Feasibility
- Animation
- Report

**Export...** writes the report, the design `.mat`, plot PNGs and a vector PDF. The engine and plots are plain `.m` files, so model changes need no GUI edits.

### Rover Branchboard (local web board)

Branchboard is a local board that links the CAD, the studies and Git. It listens only on 127.0.0.1.
- **Design tree.** Main → A → B / C → variants, plus the payload study. Each record holds its CAD provenance, results against the limits (pitch at 12 and 14 Hz, translation, clearance), parameters, source files and a next check. Records can be edited or forked. Edits go to `project-tree/design-overrides.json`; commit that file to share them. The mesh preview rotates the exported moving assembly.
- **CAD history.** All 18 saved Fusion versions across the four documents, with the A v4 → B / C fork points. It also offers **Open in Fusion**, **Fusion web** and **Refresh from Fusion**.
- **Git workspace.** Status, staging, commits, branches, merge, fetch, pull and push for this checkout.

Document IDs, hub links and the cached history are stored in ignored `project-tree/fusion-*.local*` files, so they never reach the public repo.

---

## Design history and key findings

The full chronology and every idea considered are in `STATUS_LOG.md`, sections 4 and 6.

**Concept (≤ 13 Nov).** At about 1 kg per mount, off-the-shelf mounts run at 2–8% of their rated load:

| Mount type | Natural frequency | T at 14 Hz |
|---|---|---|
| Elastomer | 13–18 Hz | 2.2–3.2 |
| Wire rope | 45–63 Hz | about 1.1 |
| Viscoelastic | 109–154 Hz | about 1 |
| Coils | 4.4–6.2 Hz | 0.15–0.29 |

Coil spring + damper chosen. Source: `../04 Vibration & Isolators/Isolator Calcs/results.txt`.

**Model and live CAD (26 Nov).**
- The model was changed to solve for stiffness and damping.
- Geometry became live from Fusion.
- Adding the 7B package raised the moving mass from 0.77 to 3.91 kg.
- Posed-mesh clearance replaced the old screen, which had wrongly failed Mars by treating the vertical rise as closing a fore-aft gap.
- v8 result: ζ 0.08, 1488 / 1787 N/m per mount, T(14 Hz) 0.252 / 0.300 and gaps of 4.17 / 4.14 mm. Every gate passes.

**v8 against the brief (27 Nov).**
- Length is 349.6 mm (0.4 mm spare).
- lc is 50.0, on the limit.
- Ground clearance is 57.1 mm.
- Body CG is within ±2 mm in plan and about 84 mm above ground.
- Failures, all on the chassis or brief side:
  - **width 274 mm** against ≤ 250. The rear drive-shaft hubs protrude, and the shaft looks duplicated in the STEP.
  - **steering height 102.3 mm** against ≤ 100;
  - **core width 144 mm** against the brief's ≥ 160 (GEO-2 says ≤ 150).
- A full-height 7C payload would make the stack 250.8 mm against ≤ 250, so 7C's ceiling is 149 mm above the lid.

**Rocking study (27 Nov, `studies/2026-11-27_rocking/`).**
- The pitch/bounce frequency ratio is about x_mount / ρ_y, with ρ_y ≈ 80 mm, so corner mounts put pitch near 10 Hz.
- Moving the mounts to ±80–100 mm brings 14 Hz pitch T down to 0.20–0.45, with no penalty elsewhere, at either shear ratio and with a payload.
- Steeper spring angles help only at ≥ 50–70° with 14–21 mm of sag, and fail translation with a realistic coil.
- Leaf springs parallel to the walls lock the body, giving T ≈ 1.
- Aiming the spring axes at the CG would need about 82° of lean.
- Conclusion: keep the 30–40° lean and fix pitch through mount position.

**Raised-mount fork, Option A (28–30 Nov).**
- The v8 mounts hung 16.2 mm below the crossbar against a 5 mm rule.
- The fork raises the pins by 11.1 mm and trims the brackets to 4.5 mm.
- Isolation is unchanged. Clearance falls to 2.10 / 3.32 mm, and the best ζ becomes 0.04.
- Pitch T is 1.23 / 1.62 at 14 Hz and 6.05 / 3.77 at 10 Hz.

**The corner question (29–30 Nov).**
- The chamfers give no vibration benefit of their own; the lean does, and works in a pocket too.
- Square corners still need spring pockets, because there's no room outside the box.
- The real cost of the chamfers is that they lock the mounts at the worst place for pitch.
- Adding inboard springs on top makes pitch worse. Moving stiffness inboard at the same total fixes it.
- A coil doesn't fit in the crossbar tunnel: 11 mm of headroom against ≥ 17 mm needed.
- That led to Option B (pockets) and Option C (thin bows that fit the tunnel).

**Option B (30 Nov).**
- Built with 35° pockets at ±107.5 mm.
- At ζ 0.06 the window is 493–1572 N/m axial, and the stiff end passes all gates.
- The two −Z pockets clear 7B. The two +Z pockets overlap the valve by 5.84 cm³ and the evaporator by 4.64 cm³.
- The split-layout screen shows what keeping the +Z chamfers costs in pitch.

**Option C (30 Nov).**
- Two 140 × 17 × 0.7 mm bows, each sharing the load 50/50 with softened corner springs. `OptionC_PDS.md` holds its 15 requirements.
- With engine v2's shared preload it passes the model gates.
- It fixes pitch at 14 Hz only, because the pitch mode drops to about 8 Hz.
- Its weaknesses:
  - sideways support is halved;
  - PTFE friction locks horizontal motion below about 0.035–0.07 g;
  - the bow clashes with the crossbar shoulder at full drop.

**Engine v2 checks (30 Nov, `studies/2026-11-30_engine_v2/`).**
- **Stall and crash fixed.** The 72-minute stall and the payload crash came from the triangle-pair search growing with travel, from 3.8k pairs at 2 mm to 6M at 24 mm. The travel cap fixes both.
- **45° slopes.** Without stops, the fork keeps only 0.30 / 0.52 mm (roll / pitch, Earth). Four 3 mm stops pass every 10°, 20° and 45° case with a 0.707 mm allowance. So stops are needed in every option.
- **2 kg payload.** With the springs set for the empty box, the payload leaves 0.02 mm of gap. A dedicated design (ζ 0.08, 2975 / 1614 N/m) passes with 1.66 / 4.24 mm.
- **Option C contacts.** They stay seated through the chirp. A Mars 14 Hz dwell shows the friction effect: T is 1.10 at 0.2 m/s² and 0.14 at 5 m/s².
- **Linear check.** A linear sine dwell matches the frequency response to better than 10⁻⁶.

---

## Limits of the model, and what would turn it into evidence

1. **Target frequency.** Mars has no margin at 14 Hz, and 9A measured about 12 Hz as the dominant input. Every layout still amplifies pitch somewhere in 10–12 Hz, so whether 7B and 7C care about that band drives the corner decision.
2. **Sideways stiffness is assumed.** The solved shear ratio is 1.2, and a real coil is nearer 0.5. It matters most for Option C, where the corner coils are the only sideways support.
3. **The chassis input is synthetic.** The 30 mm obstacle test hasn't been run through the chassis. The engine expects chassis pose and velocity, not acceleration.
4. **Clearance is nominal rigid geometry.** The allowance input exists, but the real tolerance, thermal and deflection values haven't been set. The full travel envelope isn't swept.
5. **The window isn't a guarantee.** The feasibility window is a family of designs at one shear ratio and ζ. Robustness needs a sweep around the chosen build. On v8, a +10% stiffness change took Mars T from 0.300 to about 0.34.
6. **Load paths.** Cables and lines crossing the gap are unmodelled parallel springs. A payload added in MATLAB brings mass and inertia but no clearance geometry. The 40 kg static load path is still a question for the chassis team.
7. **Damping is a modelling input.** ζ scales the damper coefficients; the real mount ζ must be measured under preload. A ζ of 0.04 gives a lateral peak of about 12× near 6 Hz.

The model has been exercised on the real CAD. Its predictions still need correlating with physical mounts and the rover: measured mount stiffness and damping, a measured chassis input, and a clearance check through the full travel envelope.

---

## Provisional inputs

These are flagged as `PROVISIONAL` in the report:
- the synthetic chassis input (chirp plus resonance dwells, 0.5 mm and 0.1° per axis), which stands in for the measured step input;
- the coil fit and buckling gate, until the spring geometry is set;
- excitation axes set to "all";
- the 10 mm travel budget;
- the gasket and pin densities;
- the shell alloy.

---

## Outstanding tasks

**Decisions (supergroup and 7B/7C)**
- [ ] Choose corner layout A, B or C. C only with a bench test of one bow.
- [ ] Agree with 7B which +Z parts can move for Option B, or build the split layout in CAD and check its fit and clearance.
- [ ] Get the 7C payload's mass, CG, inertia and lid footprint, and whether the payload is rigid. Confirm the 149 mm height ceiling.
- [ ] Ask the chassis team about the width (274 mm), track height (102.3 mm), core width (144 mm) and the 40 kg load path.
- [ ] Agree which frequency band matters (12 vs 14 Hz) and assign excitation axes.

**7A design**
- [ ] Specify the spring (1.0 mm wire, 2 active coils), check its solid length against the payload case, and design a damper that delivers the solved ζ.
- [ ] Measure a real coil's shear stiffness and damping, and feed them back with `solveDamping = false`.
- [ ] Design travel stops for the 45° slope case (3 mm stops pass in the model).
- [ ] Set the lid, wedge, chamfer plates and doublers to aluminium in Fusion and re-export.
- [ ] Option C, if kept: choose a bow length (140 vs 98 mm), a rolling crest contact, run at shear ratio 0.5 and with the payload, and reconcile the PDS.
- [ ] Decide whether to save the Option B and C working drafts in Fusion.

**Model and verification**
- [ ] Replace the synthetic chirp with measured crossbeam motion from a step or drive test.
- [ ] Set real clearance allowances and sweep the full travel envelope.
- [ ] Re-run the chosen layout with the payload envelope in the CAD, not just its mass.
- [x] ~~Earth ↔ Mars sag shift breaks Mars clearance.~~ Fixed 26 Nov by the posed-mesh check.
- [x] ~~`meshClearance` stall and vertcat crash at large motion.~~ Fixed 30 Nov by the travel cap.
- [x] ~~`extraSprings` only in the rocking-study engine copy.~~ Merged into the main engine 30 Nov.

---

## Workflow notes

- **Long solves.** Run them headless with `matlab -batch` from the study folder, and give the runner a log path. For example, from `studies/2026-11-28_raised_mount/`, run `runForkStaged('cad_optb','logs/optb_staged.log')`.
- **MATLAB path.** Check `which computeDesign -all` before a study. The rocking study keeps a historical engine copy in `studies/2026-11-27_rocking/model/` that can shadow the main one.
- **Compliant parts.** Name compliant parts `IF_*` in Fusion so the rigid clearance check ignores them. Otherwise they read as a 0 mm gap.
- **More traps.** Further Fusion scripting traps are in `STATUS_LOG.md` section 10 and the handover file.
