# 7A Isolator: running status log

**Purpose.** This is the reference body for new Claude sessions on the 7A vibration-isolation work. Read this file first instead of replaying old conversations. It records the current state, the history of what was considered and why, every idea that has been floated with its status, and the workflow traps found so far.

**How to keep it current.** Append a dated entry to *Session log* at the end of each session, and update *Current state* and the *Idea register* in place. Keep the numbers here in step with the logs; when a number changes, say which run produced it.

Last updated: **30 Nov 2026**.

---

## 1. Current state (30 Nov 2026)

### What exists
- **Fusion design under study:** *7A Integration 01 - FORK raised mounts (crossbar limit)*. Saved at **version 3**. Unsaved changes on top (as of 30 Nov):
  - user parameter `brk_bot_Y = 34.32 mm - 4.5 mm`;
  - in each `ISO_Z*` component, a hidden `ISO_*_Bracket_Trim_Plane`, an `ISO_*_Bracket_Trim_Split` and a remove feature, grouped in the timeline as *Lower brackets: trim underside to crossbar -5 mm limit*;
  - bracket undersides now at Fusion Y 29.82 mm (4.50 mm below the crossbar underside).
  - **Do not save unless Hayden says so** (standing instruction).
- **Original design:** *7A Base Unit with 7B Thermal Package – Integration 01*. v8 (26 Nov 17:22) is the reference export; v9 exports are invalid (see history).
- **Supergroup material** (in `studies/2026-11-28_raised_mount/`):
  - `supergroup_evaluation.html`: the evaluation page Hayden relies on. It includes the chopped-corner tradeoff, the payload scope note and the *Option C* (leaf) section. The published artifact copy (https://claude.ai/artifact/4H7BGM9i6pTcNoebpLKQyS, version 3) is out of date and Hayden doesn't care about it; **the HTML file is the master**.
  - `7A_Isolation_Supergroup_Deck.pptx`: 18 slides with speaker notes. Built by `build.js` in a scratchpad (not kept); edit the .pptx directly or rebuild from scratch.
- **MATLAB:** an `IsolatorDesigner` GUI run on the fork geometry was launched for a demo (see *Workflow traps* for how).

### Headline status
| Area | Status |
|---|---|
| Concept (coil spring + damper, 4 mounts, 35° lean) | Sound; group decision 13 Nov |
| Translational isolation, fork, 14 Hz | Passes: worst T 0.253 Earth / **0.300 Mars (on the limit)** |
| Pitch rocking at 14 Hz | **Fails** with corner mounts: fork 1.23 / 1.62; Integration 01 v8 (ζ 0.08) 1.03 / 1.35 |
| Crossbar protrusion ≤ 5 mm | Met in the fork after the (unsaved) bracket trim: brackets 4.5 mm, box at full drop 3.72 mm |
| Clearance (≥ 1 mm) | Fork 2.10 mm Earth / 3.32 mm Mars; v8 4.17 / 4.14 |
| Spring hardware | CAD coil wrong: 1.5 mm wire gives ≈ 8.2 N/mm vs 1.49 N/mm needed. Use 1.0 mm wire, 2 active coils (≈ 1.46 N/mm, ≈ 900 of ≈ 1000 MPa at full drop) |
| Damper | Not designed. Model needs ζ 0.04–0.08 |
| CAD materials | Several 7A parts default steel: Fusion 4.67 kg vs model 3.91 kg (aluminium) |
| 7C payload (2 kg) | **Not evaluated** on the fork. Hand estimate ≈ 13 mm Earth sag > 8 mm travel. Runs with payload crashed in `meshClearance` |
| Corner decision | **Open, for the supergroup.** See section 5 |

### Known inconsistencies to fix
- The deck (slides 2, 10, 13, 14) and the evaluation page's pitch chart and table quote **1.03 / 1.35**, which are the v8 figures at ζ 0.08. The fork at its own design point is **1.23 / 1.62**. Hayden was asked whether to update; no answer yet.
- The deck has no Option C (leaf) content yet.
- The evaluation page's Option C model table lacks the "leaves added on top" row (pitch 1.91–2.31 Earth / 2.39–2.86 Mars). It was offered and not yet added.

---

## 2. Key numbers (cheat sheet)

**Frames.** Fusion Y is up. Sim frame: x fore-aft, y lateral, z up. The exporter maps sim [x, y, z] → Fusion [Z, X, Y]. Ground (track grouser bottoms) is sim z = −18.5 mm.

**Mass.** Isolated body = 7A enclosure + 7B package = **3.91 kg** (model, aluminium shell 2700 kg/m³). Per mount: 9.6 N Earth, 3.6 N Mars. The chassis, tracks and drive stand on the ground and are a prescribed base in the model.

**Fork geometry (Fusion, mm).**
| Item | Value |
|---|---|
| Crossbar underside / top | 34.32 / 43.3 |
| Crossbeam extent | x −81…81, z ±66–94 (fore-aft), so crossbars sit at about ±80 fore-aft |
| Box floor at rest | 38.6; at full 8 mm drop 30.60 |
| Tunnel roof underside over crossbar | 54.3 (gap 11.0 at rest, 3.0 at full drop) |
| Tunnel roof thickness | 1.6; 7B carriers start 56.9 (2.6 mm above roof) |
| Tunnel wall to crossbar, fore-aft | 5.0 |
| Pins | fore-aft ±135.6 (body), ±146.6 (base); 11.1 mm higher than v8 |
| CG height | 65.5 |
| Box length | 349.6 (0.4 spare); side gap to tracks 8–9 |
| Tightest moving gap | fore-aft at the rear of the shell, about 4.1 mm (v8) |

**Fork design point** (`logs/forkiso_staged.log`): ζ 0.04, axialK 1568.4 N/m, shearK 1883.8 N/m, window 440–1568 N/m.
- Earth: gap 2.10 mm; modes 5.94 / 6.12 / 6.27 / 7.58 / 9.92 / 10.46 Hz (lateral, fore-aft, vertical, roll, pitch, yaw); Tworst 10/14/25 Hz = 0.679 / 0.253 / 0.070.
- Mars: gap 3.32 mm; Tworst 0.841 / 0.300 / 0.080.
- Per axis at 14 Hz (Earth / Mars): fore-aft 0.236 / 0.245, lateral 0.213 / 0.226, vertical 0.251 / 0.293. Lateral is the best-isolated direction; the lateral resonance near 6 Hz peaks at about 12× with ζ 0.04.
- ζ 0.02 fails (gap 0.90 mm). At ζ 0.08: window 480–1520, gap 3.25 mm.

**v8 design point** (`logs/v8_staged.log`): ζ 0.08, axialK 1487.7, shearK 1787.0, window 480–1488; gaps 4.17 / 4.14 mm; T(14 Hz) 0.252 / 0.300; every ζ passes.

**Spring.** OD 16 mm, about 25 mm long (pin length / envelope), same in every layout. Static squash ≈ 5 mm Earth, ≈ 2 mm Mars along the axis. Budget for the 1.0 mm-wire coil: ≈ 4 solid + 5 static + 8 travel ≈ 17 mm (fits 25); with the 2 kg payload ≈ 4 + 13 + 8 ≈ 25 mm (no margin).

**Isolator Fermi estimate.** Mass ≈ 0.13–0.15 kg in realistic materials (0.35 kg all steel). Cost ≈ £40–60 prototype, £200–450 outsourced.

**Chamfer accounting.** Chamfers remove ≈ 15 cm³ (+z corners) and ≈ 17 cm³ (−z, notched) each, ≈ 65 cm³ total (4% of 1.54 L), and ≈ 69 cm² of floor (16%, tapering to zero 28 mm up). Square corners would still need spring pockets (≈ 10 cm³, 8 cm² each, estimated), so the net gain is ≈ 25 cm³ (1.6%) and ≈ 35 cm² of floor (9%). 7B parts sit 0.86 (end-bay mount), 2.1 (valve), 4.3 (evaporator) and 5.2 mm (BMS tray) from the chamfer plates.

---

## 3. Files and where things live

| Path (relative to `Rover_Vibration_Model/`) | What |
|---|---|
| `README.md` | Main model documentation, executive summary (27 Nov), design Q&A, rocking study, outstanding tasks |
| `computeDesign.m`, `defaultInputs.m`, `loadCadGeometry.m`, `meshClearance.m` | Engine. `defaultInputs` field names: `in.mounts.axialK`, `in.mounts.shearK`, `in.damping.zeta`, `in.damping.zetaGrid`, `in.geometryFile`, `in.clearanceMethod` ('mesh' or 'screen'), `in.addedBodies` |
| `IsolatorDesigner.mlapp` | GUI. Geometry comes from `defaultInputs` at startup; its *Load geometry* button only takes `.mat` snapshots |
| `cad_live/` | Live Fusion export (Fusion add-in `fusion_link/RoverVibrationLink` writes it on every save of the assembly) |
| `studies/2026-11-27_rocking/` | Rocking study: frozen v8 `cad_chamfer`, `model/` (engine copy that accepts `in.extraSprings` rows `[x y z kx ky kz cx cy cz]`), `runLayout`, `runAngle`, logs |
| `studies/2026-11-28_raised_mount/` | Fork study: `cad_fork`, `cad_fork_iso` (fork with isolators, pre-trim), `cad_v8`, `cad_v9` (invalid); `runFork.m`, `runForkStaged.m`, `runHybrid.m`; `logs/`; the evaluation HTML and the deck |
| `studies/2026-11-28_raised_mount/logs/` | `forkiso_staged.log` (fork result), `v8_staged.log`, `v8_fwd12.log`, `v8_runs.log`, `forkiso_fwd12.log`, `forkiso_fwd05.log`; `*_INVALID_gap0.log` = v9, ignore; `forkiso_solve.log` empty (killed run) |
| `../04 Vibration & Isolators/Isolator Calcs/results.txt` | Off-the-shelf isolator comparison |
| `../01 Brief & Module Info/` | Brief, MEMAR requirements, 7A PDS |

---

## 4. History of considerations (chronological)

**≤ 13 Nov.** Group chose coil spring + damper. Off-the-shelf mounts run at 2–8% of rated load at about 1 kg per mount, so they are too stiff: elastomer 13–18 Hz (T 2.2–3.2), wire rope 45–63 Hz, viscoelastic 109–154 Hz, Paulstra 22 Hz. Coils give 4.4–6.2 Hz, T 0.15–0.29.

**26 Nov.** Model refactored to solve stiffness and damping. Geometry made live from Fusion via the add-in. 7B package rigidly joined to the moving shell: mass 0.77 → 3.91 kg. v8 passes every gate with the transmissibility criterion (the 'ceilings' criterion fails it).

**27 Nov (rocking study).**
- First answer to the PM: "commit to the 35° chamfer", because 35° meets Mars 0.300 where vertical springs give 0.318.
- Then the layout study showed pitch rocking is set by mount fore-aft spacing (pitch/bounce frequency ratio ≈ x_mount / ρ_y, with ρ_y ≈ 80 mm). With mounts at ±134 mm pitch sits at about 10 Hz. Moving mounts to ±100 mm gives 0.38 / 0.45 and ±80 mm gives 0.20 / 0.23, with every other gate passing, at either shear ratio and with the payload.
- Spring angle does not fix pitch (needs ≥ 50–70° with large sag; fails translation with a realistic coil). Keep 30–40° for roll.
- Fred's leaf springs (plane parallel to the side walls or horizontal) lock the body (T ≈ 1). Even an ideal lateral-only restraint fails. A leaf is only useful as a gapped bump-stop.
- CG-convergent axes need about 82° of lean; the elastic-centre version is a compound angle (about 35° lateral, 9° fore-aft) that reduces coupling but does not cure pitch.
- Rehaul options (silicone shear, wire rope, CG-height mounting, hanging, active) all rejected. Ranked rocking measures: mounts inboard (verified); dampers outboard with springs inboard; lower CG; rear bump-stops.
- README advice then: freeze shell, lean and 25 mm pin; hold corner dimensioning.

**28 Nov (raised-mount fork).**
- The original mounts broke the rule that nothing may hang more than 5 mm below the crossbar underside (measured 16.2 mm below). The fork raises the pins by 11.1 mm.
- Fork session fixes: found where "Body1" came from; fixed translucent bodies; built the isolators in the fork; deleted the old placeholders.
- v9 exports gave 0.00 mm gap, probably because 4 placeholder springs touched the enclosure. Those logs are renamed INVALID and v8 is used as the original.
- A full solve sat 72 minutes with an empty log, so it was killed and rerun as `runForkStaged` (one `computeDesign` per ζ with progress logging, about 10 minutes). Root cause unknown.

**29–30 Nov.**
- Fork vs original: same isolation; the fork loses clearance (Earth 4.17 → 2.10 mm) and its best ζ drops to 0.04.
- Fermi weight and cost done. Rocking not addressed by the fork. Manufacturability evaluated.
- Brackets trimmed to sit 4.5 mm below the crossbar (unsaved).
- **Chopped-corner pressure test** (the supergroup was unenthusiastic about the chamfers). Findings:
  - the chamfers give no vibration advantage of their own; the 35° lean does, and works in a pocket too;
  - "square corners lose no volume" is false, because the springs have nowhere to go outside the box (5 mm below, 8–9 mm to the tracks, 0.4 mm in length), so they need pockets;
  - the real cost of the chamfers is that they lock the mounts at ±135 mm, the worst place for pitch.
- Hayden asked the page to acknowledge that the chamfers are not uniquely bad: they are one way of paying a cost every isolated layout pays. The page and deck were reframed to "neither option is free".
- Hayden likes how the chamfers look. Purely cosmetic chamfers (or chamfering the top edges) were floated and rejected by Hayden: arbitrary volume loss can't be justified.
- Weight question answered: the isolators carry only 7A + 7B; the chassis is on the ground.
- Lateral vibration evaluated (best-isolated axis; risk is the 6 Hz resonance at low ζ and the unmeasured shear ratio).
- Slide deck built for the supergroup (non-specialist audience, high-level decisions).
- **Option C (keep chamfers + inboard springs) evaluated.** See the idea register and section 6.

---

## 5. Decisions

### Settled
- Coil spring + damper, four mounts (group, 13 Nov).
- Spring lean 30–40° (35° in CAD).
- 25 mm pin / spring length; isolated body = 7A + 7B.
- Raise mounts / trim brackets to meet the 5 mm crossbar limit (fork).
- Isolation criterion in use: 'transmissibility' (the 'ceilings' criterion is undecided at group level).

### Open, waiting on the supergroup
**Corner layout.** The question the deck puts to the group: *does pitch rocking near 14 Hz matter for what 7B and 7C carry?*
- **A. Keep the chamfers, mounts at the corners.** No rework; accepts pitch amplification (fork 1.23 / 1.62).
- **B. Square corners, mounts inboard at about ±100 mm in inclined pockets.** Fixes pitch (≈ 0.38 / 0.45 from the v8 study); net +25 cm³; needs new CAD and a model run.
- **C. Keep the chamfers + sliding bow leaves in the crossbar tunnels**, with the corner springs softened. A compromise; bench-test only if the chamfers must stay.

### Open, 7A internal
Damper design; spring re-specification; materials in CAD; payload case; whether to save the fork trim; updating the deck and page with fork-specific rocking figures.

---

## 6. Idea register (everything floated, with status)

| # | Idea | Who / when | Status | Key reason |
|---|---|---|---|---|
| 1 | Off-the-shelf elastomer / wire rope / viscoelastic / Paulstra mounts | Fred, ≤ 13 Nov | Rejected | 5–50× too stiff at this load; amplify at 10–14 Hz |
| 2 | Coil spring + damper | Group, 13 Nov | **Adopted** | 4.4–6.2 Hz, T 0.15–0.29 |
| 3 | Leaf springs parallel to side walls for lateral restraint | Fred / Hayden, 27 Nov | Rejected | In-plane stiffness locks the body, T ≈ 1 |
| 4 | Ideal lateral-only restraint | 27 Nov | Rejected | Ty 0.39 at 14 Hz, 10 Hz amplified 1.36× |
| 5 | Leaf as gapped rear bump-stop | 27 Nov | Open, not modelled | Only valid leaf role; non-linear |
| 6 | Steeper spring angle to fix rocking | Hayden, 27 Nov | Rejected | Needs ≥ 50–70° and 14–21 mm sag; fails translation with a realistic coil |
| 7 | Spring axes converging on the CG / elastic centre | Hayden, 27 Nov | Rejected as a pitch fix | 82° lean; compound angle reduces coupling only |
| 8 | Full rehaul (silicone shear, CG-height mount, hanging, active) | Hayden, 27 Nov | Rejected | Creep, payload CG shift, complexity |
| 9 | Move mounts inboard to ±80–100 mm | 27 Nov | **Verified in model** (v8 study); not built in CAD | Pitch 0.20–0.45 |
| 10 | Dampers outboard, springs inboard | 27 Nov | Open, not modelled | Rocking damping ∝ x² |
| 11 | Lower the CG (batteries on the floor) | 27 Nov | Open, not modelled | Weakens bounce–rocking coupling |
| 12 | Raise mounts / trim brackets for the 5 mm crossbar limit | 28–30 Nov | **Done in fork** (trim unsaved) | Costs clearance |
| 13 | Square corners with inclined spring pockets at ±100 mm (option B) | 30 Nov | Proposed; not built or run | Fixes pitch; +25 cm³ |
| 14 | Square corners, mounts at ±80 mm seated on crossbars inside the tunnels | 30 Nov | Effectively ruled out | Tunnel only 11 mm high; coil needs ≥ 17 mm |
| 15 | Keep chamfers purely for looks (smaller cosmetic chamfer, or chamfer the top edges) | 30 Nov | Rejected by Hayden | Arbitrary volume loss; top edges also take 7C footprint |
| 16 | Keep chamfers + add inboard coils on top | Hayden, 30 Nov | Rejected | Pitch 2.67 / 3.18, translation 0.77 / 0.81: adding springs stiffens pitch |
| 17 | Keep chamfers + inboard coils, same total stiffness (corners 30–50%) | 30 Nov | Works in model; **no space** | Pitch 0.39–0.55 / 0.44–0.65 |
| 18 | Option C: keep chamfers + sliding bow leaf per crossbar tunnel, corners softened | 30 Nov | **Compromise; bench test only if chamfers must stay** | See section 7 |
| 19 | Fix leaves at both ends instead of sliding | 30 Nov | Rejected | Same in-plane lock as idea 3 |
| 20 | Make corner springs steeper in option C to recover horizontal stiffness | 30 Nov (raised in reasoning only) | Untested idea | Would change the chamfer plate angle |
| 21 | 1.0 mm wire, 2 active coils spring | 29 Nov | Recommended spec | 1.46 N/mm, ≈ 900 MPa at full drop |

---

## 7. Thinking paths (the reasoning chains worth reusing)

**Why pitch rocks.** A mount isolates only above about √2 × its natural frequency. The fork's pitch mode is 9.9 Hz (Earth), and 9.9 × 1.41 ≈ 14 Hz, so 14 Hz sits right on the crossover (Mars pitch 10.6 Hz, worse). Pitch stiffness ≈ Σ k_v x². A corner spring at ±135 mm counts 0.018 per unit stiffness; one at ±80 mm counts 0.0064.

**Why adding springs fails but redistributing works.** Adding stiffness anywhere raises Σ k_v x², so pitch frequency rises (9.9 → 11.5–11.8 Hz with leaves added on top) and rocking worsens. Bounce also rises, so translation fails. Moving stiffness inboard at constant Σ k_v swaps 0.018 for 0.0064 per unit moved: pitch frequency falls, bounce frequency (and vertical isolation) is unchanged. Leaves and coils behave the same here; added-on-top leaves gave pitch 1.91–2.31 / 2.39–2.86.

**Where leaves and coils really differ.** A coil also gives horizontal stiffness (shear ratio ≈ 1.2 assumed, 0.5 more realistic). A leaf sliding on the crossbar gives none. In option C the softened corner springs become the only horizontal support:

| Corner share | Fore-aft stiffness | Lowest mode | Sway per 10° slope (Earth) |
|---|---|---|---|
| 100% | 5780 N/m | 5.9 Hz | 1.2 mm |
| 50% | 2134 N/m | 3.7 Hz | 3.1 mm |
| 30% | 677 N/m | 1.5 Hz | 9.8 mm |

The tightest gap is 4.1 mm, so the box reaches it at about 13° (50% share) or 4° (30% share).

**Option C bow sizing** (simply supported strip, centre load; k = 4Ebt³/L³, σ = 6Eδt/L², E = 200 GPa).
- One bow per crossbar on the centreline, ends in sliding clips, PTFE pad on the crossbar.
- 50/50 split: 1.67 N/mm per bow, strip 140 × 17 × 0.7 mm, 13 g.
- 30/70 split: 2.34 N/mm, strip 140 × 23 × 0.7 mm, 18 g.
- Static deflection 5.7 mm Earth / 2.2 mm Mars; 13.7 mm at full drop; free camber ≈ 16.7 mm.
- Stress 246 MPa static, 589 MPa at full drop (hardened spring steel is fine). Beyond small-deflection theory, so first estimates only.
- Friction: PTFE μ 0.05–0.10 means the bows stick below ≈ 0.035–0.07 g sideways (Earth), 0.013–0.026 g (Mars). Below that, horizontal isolation is lost; above, stick-slip.
- Lift-off if the box rises > 5.7 mm (Earth) / 2.2 mm (Mars) relative to the crossbar.
- About 2 mm of hardware height left at full drop. Six supports need shimming (0.5 mm error ≈ 9% of bow load). Clips on the sealed tunnel roof need bonded or welded studs.
- Corner springs re-specified to ≈ 0.78 N/mm (50%) or ≈ 0.47 N/mm (30%).

**Chamfer tradeoff framing (Hayden's position, adopted).** Every isolated layout spends volume, height or clearance on springs and travel. Chamfers are one valid way to pay. The deciding question is mount position (pitch) versus keeping the current CAD. Volume and looks are secondary.

**Load path.** The springs carry only 7A + 7B (3.91 kg). Cables crossing the gap are an unmodelled parallel path. The 7C payload adds up to 2 kg to the springs when fitted.

---

## 8. Open risks and caveats
1. Mars sits exactly on T = 0.30 at 14 Hz; 9A's dominant input is about 12 Hz, where Mars T is higher. Whether 14 Hz is the right target matters.
2. Shear ratio 1.2 is assumed; the lean benefit at Mars depends on it.
3. The chassis input is a synthetic sweep; no measured input-side data.
4. Clearance is nominal rigid geometry: no tolerance, thermal growth or deflection.
5. The payload case crashes `meshClearance>candidatePairs` (vertcat, line ~227) at large motions.
6. ζ 0.04 gives a lateral peak of about 12× near 6 Hz.
7. Slopes. The operating slope is unknown, and it's needed to judge option C. The 7A PDS v2 does have REQ-ROV-10: static stability at 45°. At 45° the box sways about 13 mm at a 50/50 split, and even with corners only it sways about 4.9 mm (27 N over 5780 N/m). Both exceed the 4.1 mm gap, so **every option needs compliant stops** (found 30 Nov while writing `OptionC_PDS.md`).

---

## 9. Next steps (as of 30 Nov)
1. Supergroup chooses A, B or C (C only with a bench test).
2. 7B / 7C: payload mass, CG, inertia, lid footprint, rocking sensitivity. 7C height ceiling is 149 mm above the lid.
3. Run the 2 kg payload case on the fork (fix the `meshClearance` crash first).
4. Specify the spring (1.0 mm wire) and design a damper.
5. Measure a real coil's sideways stiffness and damping.
6. Fix CAD materials to aluminium; decide whether to save the fork trim and re-export `cad_live`.
7. Update the deck and evaluation page with fork-specific rocking figures (1.23 / 1.62) and option C, if Hayden agrees.
8. If B is chosen: build it in Fusion, export, run `runForkStaged` on it.

---

## 10. Workflow traps and how-tos
- **Fusion MCP.** Call `fusion_mcp_execute` with `featureType: "script"` and `object: {script, readOnly}`; the script needs `def run(_context: str)`. A script that throws rolls back entirely. Use `readOnly: true` for inspection. Fusion's internal units are cm. Useful calls: `measureManager.measureMinimumDistance`, `analyzeInterference`, `rootComponent.findBRepUsingRay`. Output often ends with a stale block of chassis bounding boxes; ignore it. A split leaves the kept body named "(1)"; rename it.
- **Saving.** Never save a Fusion document unless Hayden says so.
- **MATLAB MCP runs in the desktop session** (`usejava('desktop')` is true). Long solves: use `runForkStaged(geo, logFile)` so progress goes to a log; a monolithic `runFork(...,true)` once hung for 72 minutes.
- **Current folder beats the path in MATLAB.** If `pwd` is the repo root, the repo's `computeDesign` / `defaultInputs` win over any `addpath`. To use the rocking-study engine (`extraSprings`), `cd` into `studies/2026-11-28_raised_mount` first, then `addpath` the `2026-11-27_rocking/model` folder, and `rmpath` it afterwards.
- **Launching IsolatorDesigner on a non-`cad_live` geometry.** The app reads `defaultInputs` at startup and its *Load geometry* button only takes `.mat` files (a `.mat` snapshot loses CAD densities, so don't use one). Instead:
  1. Write a shadow `defaultInputs.m` in a temp folder that calls a copy of the real one (renamed `defaultInputsBase`, with `here` hard-coded to the repo) and overrides `geometryFile`.
  2. `cd` away from the repo root, `addpath(shadow,'-begin')`, then run `app = IsolatorDesigner`.
  3. `rmpath` the shadow, then press Run, or call `app.RunButton.ButtonPushedFcn(app.RunButton, [])`.
- **Fork export vs Fusion state.** `cad_fork_iso` predates the bracket trim. The trim only removes chassis material, so results can't get worse.
- **Deck QA.** There is no LibreOffice on this Mac. Export a PDF with PowerPoint via `osascript` (`save active presentation ... as save as PDF`), writing next to the deck and then moving it out. PowerPoint's sandbox blocks its container tmp folder. pptxgenjs, sharp, react-icons and the Python checker tools are not installed globally; install them into a scratchpad.
- **Hayden's preferences.** The HTML files are the master copies (artifacts optional). Plain explanations for the supergroup. Confirm before saving CAD.

---

## Session log

### Session "Fusion MCP integration with model 01" (27 → 30 Nov 2026)
Full turn-by-turn record in section 11. In short: inspected Integration 01; built the raised-mount fork's isolators; ran the fork and v8 through the model; answered the Fermi, rocking and manufacturability questions; trimmed the brackets (unsaved); pressure-tested the chamfers; wrote `supergroup_evaluation.html` (corner tradeoff, payload scope, option C); built the 18-slide deck; evaluated lateral behaviour, spring length, and the inboard coil and leaf options (`runHybrid.m` plus inline two-bow runs); measured the crossbar tunnels in Fusion; wrote this log.

Still open with Hayden at the end:
- update the rocking figures in the deck and page to the fork's 1.23 / 1.62;
- add the "leaves on top" row to the page;
- whether to build a square-corner inboard variant;
- whether to save the fork trim.

---

## 11. Full chat history: session "Fusion MCP integration with model 01"

Transcripts (only needed for exact wording or code; they're large):
- `~/.claude/projects/-Users-hayden-Documents-Life-Professional-Academic-ME3-DMT/d68b3cdd-7ea3-4620-81d7-092faf1a2f15.jsonl` (27 Nov → 30 Nov 16:33)
- continued in `34425042-4a6d-4361-af5f-5487eef11c17.jsonl` (30 Nov 16:36 →)

The chat was compacted three times: 29 Nov 16:19 (by Hayden), 29 Nov 19:47 and 30 Nov 16:36. Each entry below gives Hayden's request (quoted or close paraphrase), then what was done or answered, then the key numbers.

**1. 27 Nov 13:27: "connect the fusion mcp and look at the integration 01 model"** (plus: how far below the crossbar, and the assembly mass)
- Crossbeams run from Y 34.3 (underside) to 43.3 (top). The original isolator lower seat brackets reached Y 18.15, **16.2 mm below the crossbar underside** (envelopes 13.8 mm). Shell floor 38.6, 7B lowest 40.2. Track bottoms Y −19.4.
- Fusion mass 27.76 kg, of which 14.39 kg is the `KEEPOUTS_7B_7C` volumes counted as steel. Without keepouts 13.36 kg: tracks 6.83, 7B 3.14, 7A 2.12, chassis 1.28. Still inflated, because most bodies have the default steel material.
- Found: the as-built joint "Thermal carrier to 7A moving shell" has broken references. No 7A↔7B clashes; 146 expected internal overlaps.

**2. 27 Nov 13:52: was 'Body1' in last year's chassis or added by Hayden?**
- Original. Version 1 of BASE UNIT ASSEMBLY STEP 242 is the STEP import (24 Nov 2026). Body1 in CHASSISFRONTL-1 comes from timeline item 17, "Base Feature1", inside the import block (items 0–547). Hayden's own work starts at item 548.
- Two limits: it can only be traced back to the STEP file, and an edit inside a Base Feature leaves no timeline entry.

**3. 29 Nov 15:56: "why am i still seeing so many translucent bodies… pls fix"**
- The cause was the whole BASE UNIT ASSEMBLY component set to 50% opacity, which affected 584 bodies. It is now set to 100%. The 11 keepouts stay at 35% on purpose. The fix was made in the **fork** (the active document); the original Integration 01 may need the same fix.

**4. 29 Nov 15:58: "i don't see any isolators in this one. build them"**
- The old `ISOLATORS_REP` springs were hidden and didn't fit the raised mounts (100–200 mm³ clashes, two hit the chamfer plates, two floated 5.8 mm off).
- Built new parts in each corner:
  - `ISO_*_Seat_Lower_Wedge`: Ø16, face square to the axis, 9 mm along the axis from the lower pin, on the bracket top at Y 38.7;
  - `ISO_*_Coil`: OD 16, wire 1.5, 4 coils, solid 6.0 mm, installed 13 mm;
  - `ISO_*_Seat_Upper_Ring_A/B`: 16/12 × 1.5 mm, with a 4.4 mm slot.
- Checks: no clashes. Coil clearances: 1.71 mm to the upper pin, 2.00 mm to the plate hole (equal to `box_trav_lat` 2 mm, so it could touch), ≥ 4.7 mm to the shell. At the full 8 mm drop the coil is at 6.45 mm, only 0.45 mm from solid.
- The parts are not parametric (not linked to `iso_D` or `coil_solid_H`).

**5. 29 Nov 16:14: "delete the old placeholders and save the fork. then re-run the vibration model on the fork"**
- Placeholders deleted; the fork was **saved as version 3** (the only save this session). Exported to `cad_fork_iso`, with the coils and rings left out of the export by a one-off tweak to the exclusion pattern (`cad_export.py` itself unchanged). Runs started headless (`matlab -batch`).

**6. 29 Nov 16:19: "matlab hasn't opened on my machine so how do i know they're actually running"**
- Explained that `-batch` runs headless, and how to check with `ps … | grep runFork` or Activity Monitor (`MATLAB_maca64`).
- Forward runs: ratio 1.2 worst T [0.762 0.292 0.086]; ratio 0.5 worst [0.559 0.229 0.071].

**7. 29 Nov 17:29: "status?"**
- The forward runs matched the old fork export exactly (mass 3.911 kg):

  | Shear ratio | Gap Earth / Mars (mm) | T at 14 Hz, Earth / Mars | Modes Earth / Mars (Hz) |
  |---|---|---|---|
  | 1.2 | 3.31 / 4.01 | 0.247 / 0.292 | 5.75–10.15 / 5.92–10.94 |
  | 0.5 | 3.80 / 4.29 | 0.191 / 0.229 | 2.83–8.85 / 3.92–9.76 |

- The solve had been at 100% CPU for 72 minutes with no output.

**8. 29 Nov 17:31: "Kill and rerun"**
- Killed it and wrote `runForkStaged.m` (one ζ at a time, logs as it goes). It took about 10 minutes. Per-ζ results (fork):

  | ζ | kA (N/m) | Window | Min gap |
  |---|---|---|---|
  | 0.02 | 1580.6 | fails gates | 0.90 mm |
  | **0.04 (best)** | 1568.4 | [440 1568] | 2.10 mm |
  | 0.06 | 1548.1 | [435 1548] | 2.78 mm |
  | 0.08 | 1519.7 | [480 1520] | 3.25 mm |
  | 0.10 | 1483.7 | [470 1484] | 3.60 mm |
  | 0.13 | 1227.5 | [358 1228] | 3.82 mm |
  | 0.16 | 1167.6 | [341 1168] | 3.97 mm |
  | 0.20 | 1072.1 | [353 1072] | 4.04 mm |
  | 0.25 | 937.8 | [351 938] | 4.09 mm |
  | 0.30 | 800.0 | [343 800] | 4.12 mm |
  | 0.40 | 492.8 | [286 493] | 4.12 mm |

- The result was identical to the old fork solve. The cause of the 72-minute stall is unknown.

**9. 29 Nov 17:44: "how do its vibration results compare to the original completely unforked integration 01?"**
- First pass at ratio 1.2 and ζ 0.08:

  | | Original v8 | Fork |
  |---|---|---|
  | Mass | 3.905 kg | 3.911 kg |
  | CG | 65.47 mm | 65.58 mm |
  | Earth gap / T | 4.18 mm / 0.252 | 3.31 mm / 0.247 |
  | Mars gap / T | 4.14 mm / 0.300 | 4.01 mm / 0.292 |
  | Lowest mode | 5.23 Hz, coupled with roll | 5.75 Hz, 92% lateral |
  | Roll mode | 7.92 Hz, 75% roll | 7.32 Hz, 90% roll |

**10. 29 Nov 18:19: "is it still running"**
- The v9 export of the original gave a 0.00 mm gap everywhere. It has 4 more fixed bodies than v8, probably the old placeholder springs touching the enclosure. Those logs were renamed `_INVALID_gap0` and the runs restarted on v8.
- To use v9: hide those bodies or prefix them `KO_`, then re-export.

**11. 29 Nov 18:26: final comparison (background run finished)**
- Solved designs: original ζ 0.08, kA 1488, window [480 1488] (3.1×), Earth gap 4.17 mm. Fork ζ 0.04, kA 1568, window [440 1568] (3.6×), Earth gap 2.10 mm. Earth modes: original 5.23–10.22 Hz, fork 5.94–10.46 Hz.
- Same-ζ comparison (gap / window ratio):

  | ζ | Original | Fork |
  |---|---|---|
  | 0.02 | 2.36 mm / 2.8× | 0.90 mm, fails gates |
  | 0.04 | 3.62 / 2.8× | 2.10 / 3.6× |
  | 0.08 | 4.14 / 3.1× | 3.25 / 3.2× |
  | 0.13 | 4.26 / 3.1× | 3.82 / 3.4× |
  | 0.20 | 4.31 / 2.7× | 4.04 / 3.0× |
  | 0.30 | 4.33 / 1.8× | 4.12 / 2.3× |

- Conclusion: the fork costs 0.2–1.5 mm of clearance, gains a slightly wider window and cleaner modes, and isolates the same. The suggestion was ζ 0.13 or more on the fork (≥ 3.8 mm gap, 3.4× window); 9A's spring with foam damper was measured at ζ 0.21.

**12. 29 Nov 18:38: pasted list (Fermi weight and cost, rocking, the 5 mm crossbar limit, manufacturability)**
- Fermi mass per corner: bracket 8.4–9.2 cm³, wedge 1.2 cm³, coil 0.32 cm³, rings 0.11 cm³, two pins 0.30 cm³. Total ≈ 43 cm³: ≈ 0.35 kg all steel, ≈ 0.13–0.15 kg in realistic materials.
- Cost ≈ £40–60 prototype, £200–450 outsourced. No damper included.
- Rocking not fixed. Pitch at ζ 0.08 and ratio 1.2:

  | | Original | Fork |
  |---|---|---|
  | Earth, 10 Hz / 14 Hz | 3.20 / 1.03 | 3.53 / 1.07 |
  | Mars, 14 Hz | 1.35 | 1.34 |
  | Pitch mode | 10.22 Hz | 10.15 Hz |

  The fix is moving the mounts inboard: ±100 mm gives 0.38 / 0.45, ±80 mm gives 0.20 / 0.23. The fork does help roll (the roll mode is 90% pure).
- Crossbar limit: the brackets were at **5.07 mm, 0.07 mm over**, probably placed against `barZP_under_Y` = 34.3 while the measured underside is 34.32.
- Manufacturability:
  - red: the coil is ≈ 5× too stiff; use 1.0 mm wire with 2 active coils (≈ 1.46 N/mm, solid ≈ 4 mm, about 900 of 1000 MPa); open the plate hole by 1–2 mm; the 0.45 mm coil-bind margin is too small;
  - amber: 4 unique brackets (aim for one mirrored pair); merge the wedge into the bracket; replace the fiddly split rings (8 × 53 mm³) with one slotted seat or a ground-end spring; the coil has to go in at a set rotation;
  - green: standard 4 mm pins, 3-axis milling or FDM only, bolts to the existing tabs.

**13. 29 Nov 18:45: "just trim the bracket thickness so they sit in the 5mm limit in all static and dynamic cases"**
- Each bracket's 4.35 mm base plate was trimmed by 0.57 mm to 3.78 mm, with user parameter `brk_bot_Y = 34.32 mm - 4.5 mm`. The brackets now sit **4.50 mm** below the crossbar underside.
- The box at full 8 mm drop reaches 3.72 mm. The worst modelled vibration stroke is ≈ 4.2 mm vertical, about 0.1 mm above the underside.
- Only expected pin overlaps remain (150.8 mm³). **Unsaved.** The model was not rerun (the trim only removes fixed material).

**14. 29 Nov 18:49: "evaluate the whole thing now. especially the chopped off corners choice…"**, plus mid-turn: "is the full static weight of the rover base unit… supported by the isolator mounts"
- Weight: no. The mounts carry only 7A + 7B (3.91 kg; 9.6 N Earth / 3.6 N Mars per mount). The chassis stands on its tracks, and the 7C payload adds up to 2 kg. Cables crossing the gap are an unmodelled parallel path.
- Corners:
  - the vibration benefit comes from the 35° lean, not the chamfer;
  - the springs need pockets in any square-cornered box, so the net gain is only ≈ 25 cm³ (1.6%) and 35 cm² of floor (9%);
  - the real cost is that the mounts are locked at ±135 mm, the worst position for pitch;
  - other costs: long cantilever brackets, compound-angle plates with ≈ 150 mm of sealed seam per corner and 2–4 plate shapes;
  - one plus: the spring sits outside the seal on a flat seat.
- Recommended at the time: square corners with mounts at ±100 mm in inclined pockets, lower seats on short brackets at the side-plate tabs (fixed pins at about ±111 mm, 17 mm clear of the crossbeams). That framing was later softened (entries 16–17).

**15. 30 Nov 14:24: "turn it into an evaluation page for the supergroup and add it to the folder"**
- Wrote `studies/2026-11-28_raised_mount/supergroup_evaluation.html` and published the artifact https://claude.ai/artifact/4H7BGM9i6pTcNoebpLKQyS (private).

**16. 30 Nov 14:27: start an IsolatorDesigner run, not headless, for the demo**
- The app was opened in the MATLAB desktop on `cad_fork_iso` using a temporary `defaultInputs` shadow (removed after start-up; no repo files changed), and a run started with the defaults. The bracket trim is not in this geometry. Recipe in section 10.

**17. 30 Nov 14:31 and 14:33: say on the page that the chamfers aren't uniquely harmful; "finish the acknowledgment in the html too"**
- Added the section "The chamfers are one answer to a tradeoff every layout faces", a verdict point, an intro saying "neither option is free", a conditional recommendation, the renamed "Costs and benefits of the corner layout", the alternative headed "to test against the chamfers", and a status row reading "Valid, with a tradeoff". The artifact was republished (its last update).

**18. 30 Nov 14:34: quick in-chat image of the square corners; Hayden likes the chamfers' look**
- Drew a side-by-side sketch: same 35° springs in shallow pockets about 35 mm further inboard. Offered two cosmetic compromises: a small chamfer with inboard mounts, or chamfering the top edges.

**19. 30 Nov 14:36: "wouldn't be able to justify an arbitrary volume loss just for its own sake"**
- Agreed. A top-edge chamfer also eats into the 7C lid footprint. So there are two coherent options: (1) chamfers carrying corner springs, accepting pitch ≈ 1.0–1.35× near 14 Hz; (2) square corners with mounts at ±100 mm. Which one depends on whether 14 Hz rocking matters to 7B and 7C.

**20. 30 Nov 14:37: "Do I have to say… it hasn't been evaluated properly with an attached payload?"**
- Yes. Suggested wording for the meeting: *"All the results so far are for the box without the 7C payload. The 2 kg payload case hasn't been run yet. A rough estimate puts Earth sag at about 13 mm, beyond our 8 mm travel, so the payload case could drive spring selection, and it's the next thing to check."*
- Effects of the payload: lower frequencies (good), more sag (bad), and worse rocking from the higher CG.

**21. 30 Nov 14:38: "yes. bear in mind i'll be relying on the html so i dont really care about the artifact"**
- Added the scope note under the verdict box and expanded the payload item in "Not checked yet". From here on the HTML is the master; the artifact is out of date.

**22. 30 Nov 14:39: "how does the latest model serve on lateral vibration"**
- Lateral is the best-isolated axis. T at 14 Hz: lateral 0.21 / 0.23, fore-aft 0.24 / 0.25, vertical 0.25 / 0.29 (Earth / Mars); at 10 Hz lateral is 0.54 / 0.65.
- The lowest mode is lateral sway at 5.9 / 6.1 Hz, about 90% lateral; roll is separate at 7.6 / 8.3 Hz.
- Weak spots: a ≈ 12× resonance peak near 6 Hz at ζ 0.04 (it roughly halves at 0.08); the assumed shear ratio of 1.2 (a real coil is nearer 0.5); the payload case.

**23. 30 Nov 14:46: build a slide deck for the presentation (high-level decisions, non-specialist audience)**
- `7A_Isolation_Supergroup_Deck.pptx`, 18 slides with plain-language speaker notes:
  1. title
  2. short version
  3. why isolate (frequency ruler)
  4. four terms
  5. what the springs hold up
  6–8. decisions: coil vs rubber, the 35° lean, raised mounts
  9. results chart
  10. rocking chart
  11. section divider
  12. side views
  13. comparison table
  14. decision, A vs B
  15. not checked yet
  16. next steps, with owners
  17. appendix: fork vs Int01
  18. appendix: sources
- Checked by exporting a PDF from PowerPoint; the PDF was deleted afterwards.

**24. 30 Nov 15:46: how long are the springs in the current and proposed inboard designs?**
- The same spring in both: about 25 mm free length, OD 16, static squash ≈ 5 mm Earth / 2 mm Mars, ≈ 20 mm loaded. Budget: 4 solid + 5 static + 8 travel ≈ 17 mm. With the payload, ≈ 13 + 8 + 4 ≈ 25 mm, at the limit.

**25. 30 Nov 15:49: evaluate keeping the chamfers and adding non-invasive inboard springs for pitch**
- `runHybrid.m` results (pitch T / worst translation T at 14 Hz, Earth / Mars):

  | Case | Pitch T | Worst translation T |
  |---|---|---|
  | Corners only | 1.23 / 1.62 | 0.25 / 0.30 |
  | + inboard coils, same rate | 2.67 / 3.18 | 0.77 / 0.81 ✗ |
  | + inboard coils, ⅓ rate | 1.57 / 1.98 | 0.38 / 0.43 ✗ |
  | Same total, 50/50 | 0.55 / 0.65 | 0.27 / 0.29 ✓ |
  | Same total, 30/70 | 0.39 / 0.44 | 0.27 / 0.28 ✓ |

- Space in Fusion: the tunnel roof is 11.0 mm above the crossbar (3.0 mm at full drop), the 7B carriers sit 2.6 mm above the roof, and a coil needs ≥ 17 mm. So there's no room for coils; only a sliding leaf or bow fits.
- **Correction issued:** the page and deck rocking figures (1.03 / 1.35) are v8 at ζ 0.08; the fork's own figures are 1.23 / 1.62. Asked whether to update them; not answered yet.

**26. 30 Nov 15:57: "add a detailed evaluation to the html for the leaf idea you mentioned"**
- Ran two vertical-only bows and added the section `#leaf-option`, "Option C", plus a sixth verdict bullet. Numbers are in sections 6 and 7 (50/50: pitch 0.57 / 0.67; sway and friction problems). The SVG diagram was not checked visually.

**27. 30 Nov 16:03: "why exactly does the additional leaves not amplify… where the additional inboard coils does"**
- They behave the same; it was the setup. The coils were added on top, the leaves were a swap. Leaves added on top: pitch 1.91–2.31 / 2.39–2.86, translation 0.45–0.54 / 0.49–0.58 ✗. Coil swap at 30/70 is 0.39 / 0.44; leaf swap is 0.41 / 0.47. The real difference between them is horizontal stiffness (section 7). Offered to add the "leaves on top" row to the page; not answered yet.

**28. 30 Nov 16:33: asked for this status log**
- The first attempt was cut off by a safety-classifier error (a false positive). It was redone after compaction: `STATUS_LOG.md` written and README pointed at it.

**29. 30 Nov 17:32: "make sure the whole history of this chat specifically is captured"**
- Added this section from both transcripts.

**30. 30 Nov: "looks like this corner springs + 2 leaves idea could really be quite promising?"**
- Answer: promising on pitch, but a compromise until two risks are cleared.
  - Friction: PTFE locks horizontal motion below 0.035–0.07 g, which at low amplitude is the same failure as Fred's fixed leaves.
  - Sway: a lowest mode of 3.7 Hz and limited slope tolerance, and a shear ratio of 0.5 would make it worse.
- What would make it a real rival to option B: a rolling contact (about a tenth of the friction), a model run at shear ratio 0.5, the slope requirement, and a one-bow bench test. The 0.5 run was offered; no answer yet.

**31. 30 Nov: posting the repo to GitHub**
- Found that `~` is an empty git repo (no commits). It was left untouched; deleting it (`rm -rf ~/.git`) was suggested for Hayden to decide.
- `Rover_Vibration_Model` got its own repo with a `.gitignore` (.DS_Store, *.backup), and its 82 files were pushed as the first commit.
- **Public** at https://github.com/haydenrodrigues/Rover_Vibration_Model, because teammates have no GitHub accounts. A private repo can't be shared without accounts; the alternative is a ZIP on a shared drive.

**32. 30 Nov: "write a short PDS for the latest iteration we have been floating"**
- Wrote `studies/2026-11-28_raised_mount/OptionC_PDS.md` in the 7A PDS v2 table style: 15 requirements (C-1 … C-15), each tracing to a parent line, with predicted values and verification.
- New finding: REQ-ROV-10 (45° stability) means the box sways past the 4.1 mm gap in every option, so stops are needed (risk 7).
- Requirements currently failing or open: C-4 friction (fails with PTFE), C-5/C-6 sway, C-7 Mars lift-off, C-12 sealing, C-15 payload.
