# 7A Isolator: running status log

**Purpose.** This is the reference body for new Claude sessions on the 7A vibration-isolation work. Read this file first instead of replaying old conversations. It records the current state, the history of what was considered and why, every idea that has been floated with its status, and the workflow traps found so far.

**How to keep it current.** Append a dated entry to *Session log* at the end of each session, and update *Current state* and the *Idea register* in place. Keep the numbers here in step with the logs; when a number changes, say which run produced it.

Last updated: **1 Dec 2026, afternoon**: supervisor meeting outcome, the cloud code review and independent physics review of the engine, and the engine fixes that followed. See *1 Dec: engine review and fixes* below. **Every travel, clearance, seating and damping result dated before 1 Dec 16:00 came from an under-driven chirp and is superseded or provisional.**

---

## 1. Current state (30 Nov 2026)

### What exists
- **Fusion design under study:** *7A Integration 01 - A - Raised Mounts*. The cloud document is at **v5**. The trim was present in v4, and Branchboard's MATLAB evidence still uses the recorded v2 export:
  - user parameter `brk_bot_Y = 34.32 mm - 4.5 mm`;
  - in each `ISO_Z*` component, a hidden `ISO_*_Bracket_Trim_Plane`, an `ISO_*_Bracket_Trim_Split` and a remove feature, grouped in the timeline as *Lower brackets: trim underside to crossbar -5 mm limit*;
  - bracket undersides at Fusion Y 29.82 mm (4.50 mm below the crossbar underside).
  - The earlier Option C script attempt on this fork was rolled back.
  - **Do not save any Fusion document unless Hayden says so** (standing instruction).
- **Option C fork:** *7A Integration 01 - C - Sliding Bow Springs*, a copy of the raised-mount fork v4. The cloud document is at **v2**. The analysis used an export of the v1 working draft:
  - component `OPTION_C_BOWS` under `BOX_MOVING`, in one timeline group;
  - two bow strips, four end clips and two crest contacts, driven by `optc_*` user parameters (see section 2);
  - a section analysis, *OPTC section through ZP bow*. The bows are boxed in by the tunnel roof, crossbar and tracks, so they can't be seen without it.
- **Option B fork.** *7A Integration 01 - B - Inboard Spring Pockets* is at **v2** in the cloud. The analysis used an export of the v1 working draft, with 35° mounts at ±107.5 mm fore-aft, rear axle-bolt reliefs and fixed brackets at the crossbar end faces. The CAD and export details are in [the Option B handover](HANDOVER_2026-11-30_optionB_engine_v2.md).
- **Original design:** *7A Integration 01 - Main - 7B Thermal Package*. The cloud document is at **v9**. The analysis reference is the v8 export (26 Nov 17:22) because the v9 exports were invalid (see history).
- **Branchboard CAD links.** The four cloud documents keep their original lineage IDs and version numbers after renaming. The Branchboard link opens the cloud document. Fusion may show the original name on a document tab even when the cloud document has the new name. The CAD baseline and mesh preview identify the export used in the analysis. The asymmetric layout and 2 kg payload study have no standalone Fusion documents.
- **Supergroup material** (in `studies/2026-11-28_raised_mount/`):
  - `supergroup_evaluation.html` is the master. It carries the verified comparisons for A, B and C, the 7B fit findings, the split-layout screen and the separate 2 kg payload result.
  - `7A_Isolation_Supergroup_Deck.pptx` has 18 slides with speaker notes. The 14 Hz pitch chart uses the raised-mount fork as A and compares it with the built B and C studies. The appendix retains the original Integration 01 comparison.
- **MATLAB.** The main engine accepts `extraSprings` and prints rotational transmissibility. The previous Option C shadow was removed from the MATLAB path. Set geometry and preload overrides through `localInputs.m` for new app runs (section 10).
- **Option C spec:** `studies/2026-11-28_raised_mount/OptionC_PDS.md` (short PDS, draft, 30 Nov).

### 1 Dec: supervisor meeting, engine review and fixes

**Supervisor meeting (Fred = Frederic Cegla, co-author of the MDV notes).** The model work was not accepted as presented because the engine was AI-built and Hayden couldn't yet explain or validate it from first principles. What Fred asked for:
- Build up step by step: SDOF, then the 2D box (MDV Tutorial L5 Q2), then 6-DOF. Check each step against hand calculations and test cases.
- Check mass and inertia against a simple box of average density.
- Show the design process: what each mode does, and what moving the mounts or changing stiffness does.
- Lead each concept with a PDS tick table. No "fancy pictures".

Hayden's plan is to audit the existing engine against the lecture notes and add validation tests, not to start again. Hayden does the derivations and tests himself; the Notion learning pages explain them.

**Reviews.** The engine-only diff went up as draft PR #1 (`review/engine` → `review/engine-base`, review only, do not merge) and had two reviews:
- **Cloud ultrareview.** It looked mostly at the geometry and clearance pipeline. Findings were posted to the PR as one comment.
- **Independent physics review (separate session).** It checked the core mechanics numerically at kA = kS = 1000 N/m, ζ = 0.10, live v8 CAD at 3.905 kg:
  - tangent stiffness against finite differences: agrees to 1e-10;
  - gravity-tilt term: 38.31 N/rad, matches an exact rotation;
  - −F/L strut softening: correct for pin-ended struts;
  - parallel-axis step, Fusion → sim tensor rotation, T formulation: correct.

  **The rigid-body mechanics are sound. The weaknesses were in the inputs and idealisations, and several pushed the design the same way: toward low damping and optimistic travel.**

**Findings and what was done (uncommitted work committed 1 Dec).**

| # | Finding | Effect | Fix |
|---|---|---|---|
| 1 | Live-export part boxes reshaped 3×8 instead of 8×3, so each "corner" mixed x, y and z (`loadCadGeometry.m`) | Wrong lever arms in the clearance screen and the limiting-part lookup; the screen could pass when it should fail | `reshape([P.box],8,3,n)`; checked identical to the `.mat` snapshot layout |
| 2 | Synthetic chirp under-drives the isolator modes: sin² envelope ≈ 0.2 at 5 Hz, sweep 1.64 Hz/s vs (ζ f_n)² ≈ 0.2 Hz² | Stroke 2–5× too low. Under-predicted travel, clearance and seating; k_min too soft; damping choice biased low | Flat envelope with 10% tapers, plus **steady resonance dwells** (frequency domain, same 0.5 mm / 0.1° amplitudes, worst input phasing per mount and per mode) in every travel, seating, rotation and clearance gate (`steadyStateDwell`) |
| 3 | Mesh-to-screen fallback comment claimed a skipped response would fail travel anyway; false (skip uses hull travel from the datum, travel gate uses pin stroke) | Silent fallback | Comment corrected; fallback flagged in `design.provisional`; slope check now has the same cap |
| 4 | Exporter took the first SENSOR point anywhere, chassis included | T at a chassis point | Sensor only from the moving side; chassis matches ignored and named; two on the box is an error |
| 5 | Root-component bodies left out of the fixed mesh; fixed-mesh cache keyed only on name and bounding box; low-quality tessellation (~0.24 mm chord on a 5 mm pin) not subtracted; joint could pull the chassis into the moving set | Clearance overstated | Root bodies included; cache key adds volume, area, face/edge counts, path and mesh settings; mesh chord tolerance 0.05 mm, 2× subtracted from mesh gaps; any ancestor holding a `_Pin_Lower` is never attached (joint skipped and logged) |
| 6 | Empty `attachedAssemblies` crashed `cellstr` | Crash | Fixed in the loader |
| 7 | Viscous damper model where PE foam is closer to hysteretic (ζ 0.213: T at 14 Hz 0.201 viscous vs 0.137 hysteretic) | Overstates the isolation cost of damping | `damping.model = 'hysteretic'` option (η = 2ζ). Default stays viscous (conservative on T) |
| 8 | −F/L softening (≈ 470 N/m per mount at auto preload, about half of kS) correct only if shearK is a separate guide | Counted twice if shearK is measured on the loaded coil | `mounts.shearKBasis = 'guide'` (default) or `'inSitu'`. **Measure shearK to match.** |
| 9 | Sensor T ignored chassis rotation input; pitch T above 1 at 10–14 Hz not gated | PDS check blind to rocking | Body rotation per chassis rotation and sensor T per chassis rotation now reported. A provisional note fires when either exceeds the target. `gateRotationInput` gates it (default off: requirements decision). Rotation inputs act about the sim origin |
| 10 | Spring realisability not gated (6.7–13.3 mm static compression on a 25 mm span; buckling) | Unbuildable springs could pass | `spring` gate: no going solid, Shigley buckling. Off until free/solid length and diameter are entered |
| 11 | `'ratio'` damping set per mount from m/4, so modal ζ was 0.09–0.23 at a nominal 0.10 | ζ didn't mean what was measured | `damping.ratioReference = 'bounce'` (default): ζ is the bounce-mode modal ratio at the preload gravity, as a hammer test measures |
| 12 | Default `'ceilings'` criterion finds no design | Bare `computeDesign()` errored | Default is now `'transmissibility'` |
| 13 | `slopeCheck` skipped the `meshTravelCap` guard | Possible stall or out-of-memory | Guard added, with screen fallback |

**Re-run after the fixes** (committed v8 export, all defaults, 820 s):

| ζ | Stiffest isolating kA (N/m) | Softest passing kA | Min gap | Peak stroke | Gates |
|---|---|---|---|---|---|
| 0.02 / 0.04 / 0.06 / 0.08 / 0.10 | 1740 / 1725 / 1515 / 1493 / 1464 | none | −26 / −12 / 0.0 / 0.71 / 1.58 mm | 14.2 / 8.4 / 8.0 / 6.4 / 5.4 mm | fail |
| 0.13 | 1409 | 553 | 2.37 mm | 4.45 mm | pass |
| **0.16 (chosen, widest window)** | **1341** | **522** | **2.86 mm** | **3.77 mm** | **pass** |
| 0.20 / 0.25 / 0.30 / 0.40 | 1236 / 1095 / 955 / 639 | 496 / 478 / 484 / 418 | 3.28 / 3.62 / 3.83 / 4.08 mm | 3.13 / 2.58 / 2.20 / 1.83 mm | pass |

- Design point: kA 1341, kS 1610 N/m per mount (ratio 1.20); window 522–1341 N/m (2.6:1). All gates pass on Earth and Mars.
- Body rotation per chassis rotation still exceeds the T target at 10 and 14 Hz: worst 1.79 Earth, 2.07 Mars. Reported, not gated.
- The solver now lands near the measured 9A hardware (ζ 0.213) instead of 0.04–0.08.
- **Superseded:** the "100–728 N/m, 7:1" Option C window in the 1 Dec deck, "Damper: model needs ζ 0.04–0.08", and every stroke, gap and window figure in section 2 and the study logs dated before this. All came from the old chirp.

Forward check at kA = kS = 1000 N/m, ζ = 0.10:
- Static gaps unchanged (4.894 / 5.036 mm), and translational T matches the old run.
- Peak stroke 0.85 → 4.11 / 4.46 mm.
- Minimum mesh gap 4.29 → 1.69 / 1.41 mm.

**Not yet verified.**
- The Fusion exporter changes. Fusion wasn't running; they are only compile-checked. Re-export `cad_live` from v8 or later to pick them up. Older exports have no mesh tolerance, so 0 is subtracted.
- The non-default options (hysteretic, `inSitu`, `gateRotationInput`, `spring`) run but have no hand-calc check yet.
- None of the fixes has been checked by Hayden against the notes. Per the supervisor meeting, Hayden should be able to explain each one (especially the dwell bound) before any number from it is presented.

**CI.** pre-commit.ci was installed on the repo with no config, so every run errored at "ci config". Added `.pre-commit-config.yaml` with check-only hooks: Python AST, JSON, YAML, merge conflicts, case conflicts, and large files ≤ 20 MB. It passes locally on all tracked files.

### Headline status
| Area | Status |
|---|---|
| Concept (coil spring + damper, 4 mounts, 35° lean) | Sound; group decision 13 Nov |
| Translational isolation, fork, 14 Hz | Passes: worst T 0.253 Earth / **0.300 Mars (on the limit)** |
| Pitch rocking at 14 Hz | Corner-mounted fork T 1.23 / 1.62 and Integration 01 v8 T 1.03 / 1.35. The v2 Option C spring model gives 0.650 / 0.740 at 14 Hz and still amplifies pitch at 12 Hz (1.131 / 1.352). |
| Option C (model) | Shared-preload spring model passes the gates with 14 Hz translational T 0.274 / 0.294 and clearance 2.94 / 4.01 mm. Its first Earth modes are 4.26 and 4.44 Hz. In CAD, the 140 mm bow is 0.13 mm into the crossbar shoulder at full drop (fails C-8). |
| Crossbar protrusion ≤ 5 mm | Met in the fork (bracket trim saved in v4): brackets 4.5 mm, box at full drop 3.72 mm |
| Clearance (≥ 1 mm) | Fork 2.10 mm Earth / 3.32 mm Mars; v8 4.17 / 4.14 |
| Spring hardware | CAD coil wrong: 1.5 mm wire gives ≈ 8.2 N/mm vs 1.49 N/mm needed. Use 1.0 mm wire, 2 active coils (≈ 1.46 N/mm, ≈ 900 of ≈ 1000 MPa at full drop) |
| Damper | Not designed. After the 1 Dec fixes the solve picks ζ 0.16 (passes from 0.13 up; the measured 9A spring + PE foam is 0.213). The old "ζ 0.04–0.08" came from the under-driven chirp |
| Engine results dated before 1 Dec 16:00 | **Provisional/superseded.** Stroke under-predicted 2–5×, clearance overstated. Re-run any study before quoting it (section 1, *1 Dec*) |
| CAD materials | Several 7A parts default steel: Fusion 4.67 kg vs model 3.91 kg (aluminium) |
| 7C payload (2 kg) | At the empty-box fork stiffness and preload, the load adds 3.55 mm of Earth sag and leaves only 0.02 mm minimum clearance. A dedicated inverse design at ζ 0.08 and 2974.7 / 1613.9 N/m passes with nominal gaps of 1.66 / 4.24 mm. |
| Option B (CAD) | Sealed volume 1280.4 cm³ vs 1305.8 cm³ for the chamfered fork. The two +Z pockets clash with the 7B valve (5.84 cm³) and evaporator (4.64 cm³). The −Z pockets clear 7B. |
| Option B (fork spring settings) | Earth / Mars minimum clearance 0.92 / 2.09 mm. Pitch T at 14 Hz 0.527 / 0.640. The Earth clearance gate fails. |
| Option B (staged solve) | Widest stiffness window at ζ 0.06, 492.7–1572.4 N/m axial. At its stiff end, Earth / Mars minimum clearance 1.48 / 2.42 mm and pitch T at 14 Hz 0.537 / 0.649. Model gates pass with nominal mesh clearance. |
| Corner decision | **Open, for the supergroup.** See section 5 |

### Remaining design checks
- Option B needs a +Z layout decision with 7B. The −Z pockets clear the thermal package. A split layout preserves the +Z chamfers and has a frequency-only screen, with CAD fit and clearance still open.
- `OptionC_PDS.md` still needs reconciliation with the CAD and the latest preload model if Option C proceeds.

---

## 2. Key numbers (cheat sheet)

**Frames.** Fusion Y is up. Sim frame: x fore-aft, y lateral, z up. The exporter maps sim [x, y, z] → Fusion [Z, X, Y]. Ground (track grouser bottoms) is sim z = −18.5 mm.

**Mass.** Isolated body = 7A enclosure + 7B package = **3.91 kg** (model, aluminium shell 2700 kg/m³). Per mount: 9.6 N Earth, 3.6 N Mars. The chassis, tracks and drive stand on the ground and are a prescribed base in the model.

**Fork geometry (Fusion, mm).**
| Item | Value |
|---|---|
| Crossbar underside / top | 34.32 / 43.32 at the ends. **The top is stepped**: 39.32 for \|x\| ≤ 49, ramping to 43.32 at \|x\| ≥ 53 (ramp 39.45 / 39.86 / 40.67 at x 50 / 51 / 52). ISO bracket notch at \|x\| 63–66 |
| Crossbeam extent | x −81…81, z ±66–94 (fore-aft), so crossbars sit at about ±80 fore-aft |
| Box floor at rest | 38.6; at full 8 mm drop 30.60 |
| Tunnel roof underside over crossbar | 54.32 (`tun_void_top_Y`). Gap to the bar ends 11.0 at rest / 3.0 at full drop; to the middle section 15.0 / 7.0 |
| Tunnel walls (fore-aft) | z 61–99 (38 wide, 1.6 thick). The roof spans the full box width, open at the side walls |
| `BOX_MOVING` frame | Fusion world x − 1 mm (box centred at world x = −1) |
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

**Option B forward pass** (`logs/optb_forward.log`), at the fork's ζ 0.04 and 1568.4 / 1883.8 N/m per mount.

| Frequency | Pitch T Earth / Mars | Roll T Earth / Mars |
|---|---:|---:|
| 10 Hz | 2.072 / 3.208 | 0.834 / 1.027 |
| 11 Hz | 1.262 / 1.719 | 0.594 / 0.683 |
| 12 Hz | 0.883 / 1.133 | 0.454 / 0.504 |
| 14 Hz | 0.527 / 0.640 | 0.297 / 0.320 |

- Earth modes 5.98 / 5.98 / 6.24 / 7.23 / 8.28 / 8.39 Hz. Mars modes 5.85 / 6.44 / 6.64 / 7.91 / 8.60 / 8.94 Hz.
- Translational T at 14 Hz is 0.251 / 0.294. Minimum clearance is 0.92 / 2.09 mm, with the Earth minimum at the +Z doubler. The clearance check measures moving parts against the chassis. The separate CAD check found the internal clashes with 7B.

**Option B staged solve** (`logs/optb_staged.log`). The widest window is at ζ 0.06, axialK 492.7–1572.4 N/m and shearK 591.8–1888.7 N/m. At the stiff end:

| Frequency | Pitch T Earth / Mars | Roll T Earth / Mars |
|---|---:|---:|
| 10 Hz | 2.000 / 2.923 | 0.830 / 0.995 |
| 11 Hz | 1.256 / 1.682 | 0.599 / 0.682 |
| 12 Hz | 0.889 / 1.131 | 0.460 / 0.509 |
| 14 Hz | 0.537 / 0.649 | 0.303 / 0.327 |

- Earth modes 5.99 / 5.99 / 6.25 / 7.24 / 8.29 / 8.40 Hz. Mars modes 5.86 / 6.45 / 6.65 / 7.92 / 8.61 / 8.95 Hz.
- Translational T at 14 Hz is 0.257 / 0.300, and minimum mesh clearance is 1.48 / 2.42 mm. Applying the stop study's example 0.707 mm allowance would leave 0.77 mm on Earth, below the 1 mm gate.
- At 14 Hz, Option B's pitch T is lower than the corner fork's 1.23 / 1.62, the historical Option C run's 0.57 / 0.67, and the shared-preload Option C run's 0.650 / 0.740. Mars still amplifies pitch at 12 Hz, even with the inboard mounts.

**Split-layout screen** (`runAsymmetricScreen.m`, `logs/asymmetric_screen.log`). Keep the raised-mount fork’s +Z chamfers and use Option B’s inboard pins at −Z. At the original fork settings, Mars 14 Hz translation T is 0.312–0.317 against 0.300 required. Retuning at ζ 0.06 gives axialK 1489–1505 N/m, shearK 1788–1807 N/m, and 14 Hz translation T about 0.260 / 0.300. Pitch T is 0.70–0.71 / 0.89–0.90 at 14 Hz and 1.71–1.74 on Mars at 12 Hz. The ranges use the existing fork and Option B mass properties in separate runs. The screen assesses the pin layout. A combined shell, spring travel envelope, and clearance with tolerances require a new CAD export.

**Option C 50/50 design point** (`logs/optc_5050_app.log`; forward run, ζ 0.04, rocking-study engine).
- Corners: axialK 784.2 / shearK 941.9 N/m (half the fork's).
- Two bows: kz 1672.2 N/m each, kx = ky = 0, cz 3.2 N s/m, at sim [±0.080, −0.001, 0.04132] m.
- Earth: modes 3.65 / 3.69 / 4.61 / 5.62 / 6.27 (vertical) / 8.26 (pitch) Hz. Tworst 0.640 / 0.254 / 0.072. Pitch T at 6/10/12/14/25 Hz = 2.21 / 2.11 / 0.94 / 0.57 / 0.14. Gap 4.88 static, 3.21 minimum.
- Mars: modes 3.90 to 8.85 Hz. Tworst 0.729 / 0.280 / 0.078. Pitch T 1.82 / 3.05 / 1.17 / 0.67 / 0.16. Gap 4.27 mm.
- Peak T per axis: about 9–11 for fore-aft and lateral at 3.7–4 Hz; vertical 9.9 at 6.2–6.5 Hz.
- In this older run, the bows had no preload and the corners carried the static weight. Engine v2 shares the datum load and reports 5.83 mm peak static corner compression. Pitch T at 14 Hz is 0.650 / 0.740 with the shared-preload springs; see `studies/2026-11-30_engine_v2/logs/optc_springs.log`.

**Option C CAD parameters** (Option C fork; PDS values):
- `optc_bow_L` 140, `optc_bow_w` 17, `optc_bow_t` 0.7.
- `optc_bow_free_camber` 16.7, `optc_bow_static_defl` 5.7, so `optc_bow_camber` = 11.0.
- `optc_clip_h` 1.3, `optc_clip_L` 12, `optc_clip_gap` 2, `optc_clip_lip` 2, `optc_contact_D` 8.
- Derived: `optc_contact_h` = roof − clip − camber − t − bar middle = 2.0; `optc_full_drop_camber` = 3.0.
- Bodies: `IF_OPTC_*_Bow_Strip` (13.3 g each) and `IF_OPTC_*_Crest_Contact` are ignored by the exporter. `OPTC_*_Clip_L/R` (0.9 g each) export as moving parts.

**v8 design point** (`logs/v8_staged.log`): ζ 0.08, axialK 1487.7, shearK 1787.0, window 480–1488; gaps 4.17 / 4.14 mm; T(14 Hz) 0.252 / 0.300; every ζ passes.

**Spring.** OD 16 mm, about 25 mm long (pin length / envelope), same in every layout. Static squash ≈ 5 mm Earth, ≈ 2 mm Mars along the axis. Budget for the 1.0 mm-wire coil: ≈ 4 solid + 5 static + 8 travel ≈ 17 mm (fits 25); with the 2 kg payload ≈ 4 + 13 + 8 ≈ 25 mm (no margin).

**Isolator Fermi estimate.** Mass ≈ 0.13–0.15 kg in realistic materials (0.35 kg all steel). Cost ≈ £40–60 prototype, £200–450 outsourced.

**Chamfer accounting.** Chamfers remove ≈ 15 cm³ (+Z corners) and ≈ 17 cm³ (−Z, notched) each. The built Option B pockets each occupy 19.4 cm³ including walls to allow 8 mm drop, 3 mm rebound and ±2 mm sideways travel. The measured sealed volume drops by 25.4 cm³ (1.9%), and the end bays offer about 78 cm² of floor versus 81 cm² in the chamfered fork. In the chamfered fork, 7B parts sit 0.86 mm (end-bay mount), 2.1 mm (valve), 4.3 mm (evaporator) and 5.2 mm (BMS tray) from the chamfer plates.

---

## 3. Files and where things live

| Path (relative to `Rover_Vibration_Model/`) | What |
|---|---|
| `README.md` | High-level guide (rewritten 1 Dec): current state and A/B/C comparison, quick start, repo map, how the model works, Fusion link, tools, condensed design history, limits and outstanding tasks. The full 27 Nov Q&A and rocking tables are in git history (commit 779d18f and earlier) |
| `computeDesign.m`, `defaultInputs.m`, `loadCadGeometry.m`, `meshClearance.m` | Engine. `defaultInputs` field names: `in.mounts.axialK`, `in.mounts.shearK`, `in.mounts.shearKBasis`, `in.damping.zeta`, `in.damping.zetaGrid`, `in.damping.model`, `in.damping.ratioReference`, `in.geometryFile`, `in.clearanceMethod` ('mesh' or 'screen'), `in.addedBodies`, `in.steadyStateDwell`, `in.gateRotationInput`, `in.spring` (1 Dec) |
| `.pre-commit-config.yaml` | pre-commit.ci checks (check-only; added 1 Dec) |
| `IsolatorDesigner.mlapp` | GUI. Geometry comes from `defaultInputs` at startup; its *Load geometry* button only takes `.mat` snapshots |
| `cad_live/` | Live Fusion export (Fusion add-in `fusion_link/RoverVibrationLink` writes it on every save of the assembly) |
| `studies/2026-11-27_rocking/` | Rocking study: frozen v8 `cad_chamfer`, `model/` (engine copy that accepts `in.extraSprings` rows `[x y z kx ky kz cx cy cz]`), `runLayout`, `runAngle`, logs |
| `studies/2026-11-28_raised_mount/` | Fork study: `cad_fork`, `cad_fork_iso` (fork with isolators, pre-trim), `cad_optb` (inboard pockets), `cad_optc` (bow layout with four moving clips), `cad_v8`, `cad_v9` (invalid); model runners, `OptionC_PDS.md`, logs, evaluation HTML and deck |
| `studies/2026-11-30_engine_v2/` | `checkEngineV2.m` and the MATLAB verification logs for shared preload, nonlinear contacts, stops and slopes, and the payload solve |
| `studies/2026-11-28_raised_mount/logs/` | `forkiso_staged.log` (fork result), `optc_5050_app.log` (Option C app run), `v8_staged.log`, `v8_fwd12.log`, `v8_runs.log`, `forkiso_fwd12.log`, `forkiso_fwd05.log`; `*_INVALID_gap0.log` = v9, ignore; `forkiso_solve.log` empty (killed run) |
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
- A full solve sat 72 minutes with an empty log. The later reproduction traced the stall and the payload crash to the candidate triangle-pair list growing with large motion. For five poses, about 3.8k pairs at 2 mm grew to 6 million at 24 mm. Engine v2 uses the conservative clearance screen if sampled travel exceeds 15 mm and skips time integration for unstable modes.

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

**30 Nov evening (Option C build and run).**
- Hayden wrote `OptionC_PDS.md`. Option C was built in CAD in **its own fork** (Hayden: "build it as a fork, not in the same assembly").
- Measuring the tunnel showed the crossbar top is stepped. The crest has 15 mm of room, but the bow ends pass over the 43.32 shoulders.
- At rest nothing clashes. At full drop, the 140 mm PDS bow (camber 3 mm) is 0.13 mm into the shoulder near world x = −53 (hand calculation on the elastic curve). A 98 mm bow with ends over the low section would clear by 2.0 mm, but needs a 21.6 × 0.45 strip at 770 MPa. Not adopted.
- IsolatorDesigner on the Option C geometry at 50/50 passes every gate and reproduces the PDS pitch 0.57 / 0.67.
- High-level reading, given to Hayden:
  - Option C fixes pitch *at 14 Hz* only. The pitch mode falls from 9.9 to 8.3 Hz, so 10–12 Hz is still amplified, and 12 Hz is near 9A's dominant input.
  - It halves the only sideways support (sway 5.9 → 3.7 Hz).
  - The model is a best case: frictionless sliding, no preload, shear ratio 1.2.
  - B reaches better pitch (0.38 / 0.45) with ordinary coils. C stays "only if the chamfers must stay, with a bench test".
  - The deciding inputs are the frequency 7B/7C care about, the operating slope, and bow friction.

---

## 5. Decisions

### Settled
- Coil spring + damper, four mounts (group, 13 Nov).
- Spring lean 30–40° (35° in CAD).
- 25 mm pin / spring length; isolated body = 7A + 7B.
- Raise mounts / trim brackets to meet the 5 mm crossbar limit (fork).
- Isolation criterion in use: 'transmissibility' (the 'ceilings' criterion is undecided at group level). It is the `defaultInputs` default from 1 Dec.
- Damping ratio means the bounce-mode modal ratio at the preload gravity (`ratioReference = 'bounce'`, 1 Dec).

### Open, waiting on the supergroup
**Corner layout.** The question the deck puts to the group: *does pitch rocking near 14 Hz matter for what 7B and 7C carry?*
- **A. Keep the chamfers, mounts at the corners.** No rework; accepts pitch amplification (fork 1.23 / 1.62).
- **B. Square corners, mounts inboard at ±107.5 mm.** The Option B fork is built and exported. It gives up 25.4 cm³ of sealed volume and needs to resolve the +Z interference with the 7B valve and evaporator. At ζ 0.06 it gives 14 Hz pitch T of 0.537 / 0.649 and nominal gaps of 1.48 / 2.42 mm. Mars pitch T is 1.131 at 12 Hz.
- **C. Keep the chamfers + sliding bow leaves in the crossbar tunnels**, with the corner springs softened. Built in its own fork and run at 50/50.
  - Pitch is 0.57 / 0.67 at 14 Hz but 0.94 / 1.17 at 12 Hz.
  - Sway modes drop to 3.7 Hz.
  - The 140 mm bow clashes at full drop.
  - Still a compromise: bench-test only if the chamfers must stay.

### Open, 7A internal
- Damper design.
- Spring re-specification.
- Materials in CAD.
- Payload case.
- Option C: bow length (140 vs 98 mm), whether to save the Option C fork, and choosing the rolling contact.
- Does the PDS T target apply to chassis rotation (roll, pitch, yaw)? If yes, set `gateRotationInput = true`. Current layouts then fail at 10–14 Hz (1 Dec run: 1.79 / 2.07).
- How shearK will be measured: on a separate guide (`'guide'`) or on the loaded coil in place (`'inSitu'`).
- Damper model: viscous (default) or hysteretic for the PE-foam damper.
- Coil geometry (free length, solid length, mean diameter, end condition) to switch on the spring gate.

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
| 12 | Raise mounts / trim brackets for the 5 mm crossbar limit | 28–30 Nov | **Done in fork** (trim saved in v4) | Costs clearance |
| 13 | Square corners with inclined spring pockets at ±107.5 mm (Option B) | 30 Nov | Built in its own fork, exported unsaved, run in MATLAB | Reduces pitch at 14 Hz. Sealed volume −25.4 cm³ and two +Z clashes with 7B. |
| 14 | Square corners, mounts at ±80 mm seated on crossbars inside the tunnels | 30 Nov | Effectively ruled out | Tunnel 11 mm high over the bar ends, 15 mm over the middle section; a coil needs ≥ 17 mm plus 8 mm travel |
| 15 | Keep chamfers purely for looks (smaller cosmetic chamfer, or chamfer the top edges) | 30 Nov | Rejected by Hayden | Arbitrary volume loss; top edges also take 7C footprint |
| 16 | Keep chamfers + add inboard coils on top | Hayden, 30 Nov | Rejected | Pitch 2.67 / 3.18, translation 0.77 / 0.81: adding springs stiffens pitch |
| 17 | Keep chamfers + inboard coils, same total stiffness (corners 30–50%) | 30 Nov | Works in model; **no space** | Pitch 0.39–0.55 / 0.44–0.65 |
| 18 | Option C: keep chamfers + sliding bow leaf per crossbar tunnel, corners softened | 30 Nov | **Built in its own fork (unsaved) and passes in IsolatorDesigner at 50/50.** Compromise; bench test only if chamfers must stay | Pitch 0.57 / 0.67 at 14 Hz, but 1.17 at 12 Hz on Mars; sway 3.7 Hz; 140 mm bow clashes at full drop. See sections 2 and 7 |
| 19 | Fix leaves at both ends instead of sliding | 30 Nov | Rejected | Same in-plane lock as idea 3 |
| 20 | Make corner springs steeper in option C to recover horizontal stiffness | 30 Nov (raised in reasoning only) | Untested idea | Would change the chamfer plate angle |
| 21 | 1.0 mm wire, 2 active coils spring | 29 Nov | Recommended spec | 1.46 N/mm, ≈ 900 MPa at full drop |
| 22 | Option C bow shortened to 98 mm, ends over the low crossbar section, strip 21.6 × 0.45 | 30 Nov | Proposed, not adopted (waiting on Hayden) | Clears the shoulder by 2.0 mm at full drop; same 1.67 N/mm; 770 MPa vs the 800 MPa C-10 limit; 7.5 g |
| 23 | Rolling crest contact (caged ball or roller) instead of PTFE | PDS C-4, 30 Nov | Open; 2 mm-high Ø8 placeholder in CAD | PTFE sticks below 0.035–0.07 g; C-4 needs μ ≤ 0.02 |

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
- **CAD check (30 Nov evening).** The clips leave 1.3 mm under the roof, so at full drop the bow ends sit 1.0 mm above the 43.32 bar ends and the strip sags 3 mm along the elastic curve. Near the shoulder (world x ≈ −53), 0.4 × 3 mm of sag puts the strip 0.13 mm into the bar. Bow ends have to land over the low section, or the shoulder region needs relief.

**Why Option C only just works at 14 Hz.** Moving half the vertical stiffness to ±80 mm lowers the pitch mode from 9.9 to 8.3 Hz (Earth); 8.3 × √2 ≈ 11.7 Hz. Above about 12–13 Hz pitch is isolated, and below that it is amplified (Mars 3.05 at 10 Hz). Option B at ±100 mm drops pitch further with ordinary coils. If 7B/7C care about 10–12 Hz, C's advantage largely disappears.

**Chamfer tradeoff framing (Hayden's position, adopted).** Every isolated layout spends volume, height or clearance on springs and travel. Chamfers are one valid way to pay. The deciding question is mount position (pitch) versus keeping the current CAD. Volume and looks are secondary.

**Load path.** The springs carry only 7A + 7B (3.91 kg). Cables crossing the gap are an unmodelled parallel path. The 7C payload adds up to 2 kg to the springs when fitted.

---

## 8. Open risks and caveats
1. Mars sits exactly on T = 0.30 at 14 Hz; 9A's dominant input is about 12 Hz, where Mars T is higher. Whether 14 Hz is the right target matters.
2. Shear ratio 1.2 is assumed; the lean benefit at Mars depends on it.
3. The chassis input is synthetic: 0.5 mm and 0.1° per axis, as a flat-envelope chirp plus steady resonance dwells (1 Dec). There is no measured input-side data. The amplitudes are a placeholder, and travel and clearance scale with them.
4. Clearance is nominal rigid geometry: no tolerance, thermal growth or deflection.
5. The large-motion payload crash was traced to the triangle-pair search. Engine v2 limits that search with a travel cap. The model treats the payload as mass and inertia, so the payload's own envelope needs a CAD check.
6. ζ 0.04 gives a lateral peak of about 12× near 6 Hz.
7. Slopes. REQ-ROV-10 in 7A PDS v2 calls for static stability at 45°. The fork without stops leaves 0.30 mm of nominal clearance in Earth roll and 0.52 mm in Earth pitch. Both are below the 0.707 mm allowance used in the stop study. The 3 mm stops open the respective gaps to 1.53 and 1.78 mm before allowance. Option C still needs a slope check with its own corner stiffness and contact geometry.
8. Option C is modelled as a best case:
   - frictionless bows (a real contact sticks or stick-slips);
   - no bow preload, so Mars lift-off (C-7) and the static loads aren't checked;
   - shear ratio 1.2 on coils that are now the only sideways support.
   The 3.7 Hz sway modes peak at about 9–11× at ζ 0.04.
9. The Option C fork's crest contact is a placeholder: a 2 mm-high Ø8 puck. Real rolling hardware in that height is unproven.
10. **(1 Dec)** All study results (fork, Options A/B/C, payload, 7A deck) predate the chirp fix and the partBox fix. Their travel, clearance and soft-end window figures are optimistic until re-run.
11. **(1 Dec)** Rocking: body rotation per chassis rotation exceeds the T target at 10–14 Hz on the current layout. It is reported, not gated.
12. **(1 Dec)** The −F/L lateral softening is about half of kS at the design point. It is right only if shearK is a separate pin-ended guide.

---

## 9. Next steps (as of 1 Dec)
0. **(1 Dec, first)**
   - Hayden audits the engine fixes against the MDV and Vibration notes: dwell bound, bounce-mode ζ, hysteretic T, −F/L.
   - Build the SDOF → 2D box → 6-DOF validation ladder with hand calculations (supervisor request).
   - Re-export `cad_live` from Fusion with the fixed exporter.
   - Re-run the A, B, C and payload studies before quoting any travel or clearance numbers.
   - Decide the rotation-gate and shearK-basis questions (section 5).
   - Close PR #1 and delete the review branches once the review is no longer needed.
1. Supergroup chooses A, B or C (C only with a bench test).
2. 7B / 7C: payload mass, CG, inertia, lid footprint, rocking sensitivity. 7C height ceiling is 149 mm above the lid.
3. Confirm the 7C payload footprint and centre of gravity before applying the 2 kg inverse design to hardware.
4. Specify the spring (1.0 mm wire) and design a damper.
5. Measure a real coil's sideways stiffness and damping.
6. Fix CAD materials to aluminium and re-export `cad_live` (the fork trim is now saved in v4).
7. Review the updated deck and evaluation page with the supergroup.
8. Agree with 7B which +Z parts, mounts and lines can move. The pockets overlap the valve by 5.84 cm³ and the evaporator by 4.64 cm³, with smaller overlaps at the end-bay mounts and formed lines. The split-layout screen gives the pitch tradeoff for keeping the +Z chamfers. Check the spring envelopes for 8 mm drop, 3 mm rebound and ±2 mm sway in CAD before selecting a layout. Obtain Hayden’s decision on saving the Option B fork.
9. Option C, if it stays on the table:
   - decide whether to save the Option C fork;
   - pick the bow length (140 vs 98 mm) and update the PDS;
   - choose the rolling contact;
   - model bow preload and Mars lift-off;
   - re-run at shear ratio 0.5 and with the payload.

---

## 10. Workflow traps and how-tos
- **Fusion MCP.** Call `fusion_mcp_execute` with `featureType: "script"` and `object: {script, readOnly}`; the script needs `def run(_context: str)`. A script that throws rolls back entirely. Use `readOnly: true` for inspection. Fusion's internal units are cm. Useful calls: `measureManager.measureMinimumDistance`, `analyzeInterference`, `rootComponent.findBRepUsingRay`. Output often ends with a stale block of chassis bounding boxes; ignore it. A split leaves the kept body named "(1)"; rename it.
- **Saving.** Never save a Fusion document unless Hayden says so.
- **Long MATLAB solves.** Use MATLAB `-batch` in the study directory and give `runForkStaged(geo, logFile)` or `checkEngineV2(which, logFile)` a log path. The runner writes damping progress as each candidate finishes. MATLAB needed normal access to CPU feature detection on this host.
- **MATLAB path.** Check `which computeDesign -all` and `which defaultInputs -all` before running a study. The current folder takes precedence, and the rocking study still contains a historical engine copy. The main repo engine now supports the additional elements.
- **Launching IsolatorDesigner on a CAD export.** Put a `function in = localInputs(in)` on the MATLAB path and point `in.geometryFile` at the export folder. Use that same function to supply `in.extraSprings` for the Option C bows. The app reads the geometry at startup and re-reads the other defaults on every Run. Set the app's axial and shear fields to the study values in forward mode. The solve runs on `backgroundPool`, and the app report includes the rotational table.
- **Exporting a fork without saving.** In a Fusion MCP script, `sys.path.insert` the `fusion_link/RoverVibrationLink` folder, `import cad_export`, then call `cad_export.export(app.activeDocument, <dir>)`. It works with `readOnly: true`. To leave the CAD coils and split rings out, as `cad_fork_iso` did, set `cad_export.IGNORE_BODY` to the default pattern plus `_Coil$|_Seat_Upper_Ring` first. Name compliant parts `IF_*` so the rigid clearance check ignores them; otherwise they show as a 0 mm gap.
- **Fusion API gotchas found 30 Nov.**
  - `OffsetConstraint.childCurves` is a vector: use `[0]`, not `.item(0)`.
  - A second `addTwoPointRectangle` level with an earlier one can be inferred as aligned, which over-constrains a later dimension; sketch it slightly off and let the dimensions pull it in.
  - A new occurrence inside `BOX_MOVING` inherits its −1 mm x offset.
  - `design.analyses.sectionAnalyses` makes section views (not timeline features); a nested-component plane needs `createForAssemblyContext`.
  - `DataFile.copy(folder)` forks a saved version without opening it.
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

### Session "Option C build" (30 Nov 2026, evening)
Transcript: `~/.claude/projects/-Users-hayden-Documents-Life-Professional-Academic-ME3-DMT/b50580d0-3ad6-4d2e-bbcf-e06dc955b954.jsonl`.
1. **"read optionc_pds.md and start building the model using the fusion mcp"**, then mid-task: **"build it as a fork not in the same assembly!"**
   - The first build attempt in the raised-mount fork errored and rolled back, so that document is unchanged (still flagged modified; don't save).
   - Saved v4 was copied to *7A Integration 01 - FORK Option C (sliding bow leaves)* and the build went there (unsaved). Contents and parameters are in section 2.
   - Measured the stepped crossbar top and the tunnel (section 2).
   - Checks: no interference at rest; clips 1.70 mm above the bar ends at full drop; the resize to L = 98 and back rebuilds cleanly.
   - **Finding:** the 140 mm bow is 0.13 mm into the crossbar shoulder at full drop (fails C-8 by 1.13 mm). The 98 mm alternative is idea 22.
2. **"the leaves aren't visible at all"**
   - They were on, just enclosed by the tunnel roof, crossbar and tracks. Added the section analysis *OPTC section through ZP bow* and pointed the camera at it.
3. **"run the isolatordesigner app on this model, using the 50/50 leaves/coils stiffness split"**
   - Exported `cad_optc` without saving (recipe in section 10).
   - Launched the app on a shadow `defaultInputs` plus the patched engine, and ran it forward.
   - **PASS**; pitch 0.57 / 0.67 at 14 Hz. Full numbers are in section 2 and `logs/optc_5050_app.log`.
4. **"discuss the results at a high level"**
   - C fixes pitch at 14 Hz only (1.17 at 12 Hz on Mars).
   - Sideways support is halved (sway at 3.7 Hz).
   - The model is a best case.
   - B is cleaner. C stays conditional on the chamfers having to stay, plus a bench test.
5. **"update status md"**: this update.

Still open with Hayden: save the Option C fork? 140 vs 98 mm bow? Update the PDS, page and deck with the Option C results? Plus the items from the previous session.

### Session “Option B and engine v2 verification” (30 Nov 2026, evening)

- Exercised the main engine with the Option B export. Fixed a roundoff issue that could discard the closest triangle pair and leave the clearance witness without an index. IsolatorDesigner also ran on Option B through a temporary `localInputs` override and displayed the direct run's clearance verdict and rotational output.
- Fixed the stop and contact storage to use 3-by-6 point Jacobians. On the raised-mount fork, the four 3 mm stops passed all tested 10°, 20° and 45° roll and pitch cases with a 0.707 mm clearance allowance. At 45° on Earth, the stops limited lateral and fore-aft shifts to 3.43 and 3.31 mm and took 7.5 N each in the corresponding case. The 45° comparison without stops gave 4.67 and 4.57 mm shifts and left 0.30 and 0.52 mm gaps before allowance.
- Checked linear sine dwell against the frequency-response axis norm at 10 and 14 Hz on all three axes. The agreement was better than 0.000001 in both gravity cases. The fork mesh gaps remained 2.0961 / 3.3213 mm, and the mesh guard returned before testing any pairs on a 20 mm translation.
- The Option C contacts stayed seated during the default chirp, with minimum Mars normal forces of 2.96 and 2.73 N. In the 14 Hz Mars fore-aft dwell, transmissibility ranged from 1.098 at 0.2 m/s² to 0.141 at 5 m/s². A separate driven check activated a bump stop and confirmed that an unloading Mars contact trips the contact gate.
- The four-point 2 kg payload sweep completed. The mesh fix changed some soft-end window estimates on rerun and kept ζ 0.08 as the widest window. The verified axial window is 2224.2–2974.7 N/m. At the stiff end, Earth sag is 2.19 mm and nominal Earth / Mars minimum gaps are 1.66 / 4.24 mm. See `studies/2026-11-30_engine_v2/logs/fork_payload.log`.
- The corrected Option B sweep completed all 11 damping candidates and selected ζ 0.06. See the forward and staged results in section 2. Updated the local evaluation page and deck using the raised-mount fork as the comparison baseline. Screened the asymmetric mount layout. The open CAD decision is whether 7B can move the +Z valve and evaporator or whether to build the split layout for fit and clearance testing.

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

**33. 30 Nov: standardized Fusion names and added CAD opening to Branchboard**
- Renamed Main and the A, B and C forks in Fusion. Verified the four names, document IDs and versions after restarting Fusion.
- Installed the Branchboard Fusion add-in and verified that **Open in Fusion** opened Option B v2. The original tab title remained visible in Fusion.

**34. 30 Nov: connected CAD history and added model selection to Isolator Designer**
- Branchboard fetched 18 saved versions across Main and Options A, B and C. The graph marks the verified A v4 copy points into B v1 and C v1 and the local exports available for analysis. Option B v1 opened from the graph.
- MATLAB loaded all seven catalog entries. Engine runs exercised Main v8 and the B and C exports. Two quick forward runs through the app selector confirmed that the Option B and C exports reached the solver and were named in the report.

**1 Dec follow-up.** Fusion showed a required update prompt during the final cloud recheck. Branchboard retained all 18 previously fetched versions in its local cache. The CAD selector runs from the local geometry exports.

**1 Dec.** Isolator Designer now reads the same Fusion branch graph and saved revision IDs as Branchboard. A history selection uses a verified export or asks the running Fusion add-in to extract and cache the saved assembly directly. The catalog, live export and snapshot choices are still available in the same app. Verified first extraction and cache reuse for Option A v4 and Option B v2. A run from the graph selected A v4 and a subsequent run from the catalog used the B working draft. Branchboard refreshed all 18 revision IDs after the earlier Fusion update prompt.

### Session "Notion notes, supervisor meeting and engine review" (1 Dec 2026)
Transcript: `~/.claude/projects/-Users-hayden-Documents-Life-Professional-Academic-ME3-DMT/83dd7bb3-4ac8-4f7c-af20-66de943ef01d.jsonl`.
1. **Notion learning pages.** Every page in the vibration-model Notion tree (M8–M11, V, F, P, 00, 01 and the hub) was reworked in the language of the two course notes, with LaTeX and detailed references:
   - V = ME2 Vibration notes, cited [ch.page];
   - MDV = MECH60001 notes by Cegla & Renson, cited by printed page.

   Added a notation crosswalk, the notes oracles N1–N11 and the build-up ladder SDOF → 2-DOF → 2D box (Tut L5 Q2) → 6-DOF (Tut L5 Q3) → box. The pages explain; Hayden does the derivations and tests.
2. **Supervisor meeting.** Outcome is recorded in section 1 (*1 Dec*). Fred is Frederic Cegla, so MDV notation and methods are his vocabulary.
3. **Repo.** README rewritten as a high-level guide (commit 4345077, docs only). The v9 `cad_live` export (gaps ≈ 0 against the placeholder `ISO_*_Spring` bodies) was left uncommitted and still is.
4. **Reviews.**
   - Draft PR #1 put the engine-only diff up for an ultrareview. Its findings were posted as one PR comment.
   - A separate session did a numerical physics review (check scripts in that session's scratchpad).
   - All findings were fixed or made into explicit options, and the full solve was re-run (section 1, *1 Dec*).
5. **CI.** pre-commit.ci config added (check-only hooks), passes locally.

Still open with Hayden:
- audit the fixes himself;
- push to GitHub (main, and the PR branch if CI on PR #1 should go green);
- re-export `cad_live`;
- the rotation-gate and shearK-basis decisions;
- re-run the A/B/C studies.
