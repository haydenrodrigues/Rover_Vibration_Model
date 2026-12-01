# 7A rover isolator design model (STEP geometry)

> **New session? Read [STATUS_LOG.md](STATUS_LOG.md) first.** It holds the current state, the decision history, every idea floated with its status, and workflow traps.

Refactored 26 Nov 2026 from `~/Downloads/7A-STEP-vibration` (original left untouched there; its bare-enclosure log is kept here as `baseline-run.txt`). The model now **solves for spring stiffness and damping ratio** from the excitation spec, rather than only reporting modes for a given stiffness and damping.

```matlab
d  = Rover_6DOF_STEP;                 % solve stiffness, print report, figures, animation
in = defaultInputs;                   % edit the spec block, then:
d  = Rover_6DOF_STEP(in);             % or Rover_6DOF_STEP(in,false) for no figures
d  = computeDesign(in);               % engine only: no printing, no figures
IsolatorDesigner                      % GUI (App Designer)
```

## Rover Branchboard

On macOS, double-click **Rover Branchboard.app** in Finder. Keep the app beside the `project-tree` folder. It starts the local server and opens your default browser. Double-click again to reopen the same checkout. If startup fails, the launcher opens its log in TextEdit.

Branchboard requires Python 3.10+ and Git. You can also run `python3 project-tree/server.py` and open [Branchboard](http://127.0.0.1:8765). Use `--port` to choose a different port.

- **Design tree** traces the Fusion layouts and MATLAB studies from left to right. Scroll inside the graph or use **Earlier** and **Later** to pan across the columns. Each record has CAD provenance, model results, parameters, source files and a next check. **Preview CAD** rotates the exported moving assembly mesh when a mesh is available. You can edit a record or use **New fork** to start one under the selected design. Edits write a reviewable `project-tree/design-overrides.json` in the checkout. Stage and commit that file to share the design updates. **Export design records** saves a JSON copy, and the shared starting data are in [branches.js](project-tree/branches.js).
- **CAD history** shows one connected row per design in the same scrollable graph. Solid fork lines connect known source versions, including Option A v4 to B v1 and C v1. Dashed lines show project lineage when the exact Fusion copy point is unavailable. Select a saved version for its notes, test exports and Fusion shortcut. **Refresh from Fusion** updates the locally cached history from the running add-in.
- **Open in Fusion** opens or activates the linked cloud document with the BranchboardFusion add-in running. **Fusion web** opens the Autodesk hub page. Cloud document IDs and links are stored in the local ignored `project-tree/fusion-links.local.json`. The CAD baseline in each record identifies the export used in its analysis. See [Fusion link setup](fusion_link/README.md#open-fusion-cloud-designs-from-branchboard).
- **Git workspace** shows the actual checkout, changed and staged files, local branches and recent commits. It supports creating or switching branches, staging or unstaging files, committing, merging, fetching, fast-forward pulling, and pushing to configured remotes. The GitHub fork action uses an authenticated GitHub CLI and creates the hosted fork without cloning it or changing your remotes.
- A design record can link to a local Git branch. Fusion versions and unsaved CAD are managed in Fusion. Resolve Git conflicts in your editor, then return to stage and commit the resolutions. The server listens only on the local loopback address.

## Executive summary (27 Nov 2026)

**Bottom line.** We are using coil spring + damper isolators, which is the right concept. The v8 design passes every model check on Earth and Mars. The one real weakness is pitch rocking, and it is fixed by moving the four mounts inboard from x ±134 mm to about ±80–100 mm. That move changes the chopped-corner geometry, so **the corners should not be dimensioned yet**. Everything else the super group needs can go ahead now.

### Addressing challenges

| Challenge | Answer | Detail |
| --- | --- | --- |
| Are we set on the chopped-off corners? We need to dimension them. | **Freeze the shell, the 30–40° spring lean and the 25 mm pin length. Hold the corners and the mount fore-aft position.** | Rocking is only fixed by mount spacing. The corner plates exist to carry corner mounts, and moving the mounts to about ±80–100 mm puts them on the side walls. Pitch T at 14 Hz goes from 1.03 / 1.35 (Earth / Mars, amplifying) to 0.20 / 0.23, with all other checks unchanged. *Design questions and answers*, *Rocking and mount-layout study* |
| Which isolator, and why were Fred's other options dropped? | **Coil spring + damper**, four mounts, about 1.5 N/mm each, ζ ≈ 0.08. Group decision, 13 Nov. | At about 1 kg per mount, off-the-shelf mounts run at 2–8% of rated load, so they are too stiff. Elastomer 13–18 Hz, T 2.2–3.2. Wire rope 45–63 Hz, T ≈ 1.1. Viscoelastic 109–154 Hz. Electronics-only Paulstra 22 Hz, T 1.65. Coils: 4.4–6.2 Hz, T 0.15–0.29. Still open: damper type, conical spring, travel stops. |
| Leaf springs (Fred), plane parallel to the sides, for lateral restraint? | **No.** At most a bump-stop with a gap at the rear. | A leaf is about 1000× stiffer in its own plane than through its thickness. Parallel to the side walls it gives no lateral restraint and locks the body vertically and fore-aft, so isolation is lost (T ≈ 1). Lateral is not the tight direction: 9 mm to the tracks, against 4.1 mm fore-aft at the rear. |
| Is there a better spring angle for rocking? | **No. Keep 30–40°.** | Steeper angles help Earth only at ≥ 50° (14–21 mm sag), don't help Mars, and fail the translation targets with realistic coils. Aiming the spring axes at the CG would need about 82°. The elastic-centre version is a compound angle, about 35° lateral and about 9° fore-aft. It reduces coupling but does not cure pitch amplification. |
| Zoom out: is this the best design, and would a rehaul help? | **No rehaul beats it.** The flaw was the layout, not the concept. | Silicone shear mounts creep, wire rope is too stiff, a CG-height mount can't serve both the empty and 2 kg payload cases, and hanging or active isolation adds complexity and clashes with the payload. Extra rocking measures, ranked: (1) mounts inboard, verified; (2) dampers outboard and springs inboard; (3) lower the CG, e.g. batteries on the floor; (4) bump-stops with a gap at the rear. |

### What unblocks the rest of the super group

| Who | Action | Why |
| --- | --- | --- |
| **7C (payload)** | Ceiling is **149 mm** above the lid, not 150. Send the payload's **mass, CG, inertia and lid fixing footprint** from SolidWorks *Mass Properties*. No STEP pipeline is needed. Say whether the payload is rigid or has its own soft mounts. | The 7A stack plus hp = 150 gives 250.8 mm against H ≤ 250. Payload runs will use a box sweep across the spec range (0 / 1 / 2 kg, low and high CG, distributed and lumped mass, ±10 mm offset, 300 mm long at full size), which covers any payload in the spec. |
| **PM / structure** | Dimension the outer shell now. Leave the corner chamfers and mount positions parametric until the inboard mounts are checked in Fusion. | See the first row above. |
| **Christoph (chassis)** | Three questions. (1) Width is **274 mm** against W ≤ 250: the rear drive-shaft hubs stick out about 12 mm past each track, and the shaft looks duplicated about 9 mm apart in the STEP. (2) Track/steering height is **102.3 mm** against hs ≤ 100. (3) Core width is **144 mm** against the brief's w ≥ 160 (his GEO-2 says ≤ 150). Also ask whether the **40 kg static load** goes through the isolators. | (1) and (2) are supplied chassis. (3) needs a written ruling. The load path could change the mount design. |
| **7A (us)** | Set the lid, wedge, chamfer plates and doublers to **aluminium** in Fusion: they are currently steel, which reads 4.67 kg where the model has 3.91 kg. Check that the ±80–100 mm mounts clear the crossbeams. Fix the `meshClearance` crash. Measure the coil's sideways stiffness and damping. | Mass drives spring sag. The crash blocks checking the current corner layout with a payload. |

### Status against the brief (v8)

- **Pass:** L 349.6 (0.4 mm spare), H 164.9, lc 50.0 (on the limit), hc,1 43.7, ground clearance 57.1, track gaps 9.0 / 9.1, static gap 5.0 mm. Body-only CG is in plan (+1.7, −0.8 mm) and about 84 mm above ground.
- **Fail (chassis):** W 274.1, hs 102.3.
- **Fail (brief vs PDS):** core width w 144.
- **Open:** the 12 kg total mass and the full-rover CG, because the chassis mass is not in the export.
- **Vibration (v8, transmissibility criterion):**
  - T at 14 Hz: 0.252 Earth, **0.300 Mars** (on the limit, about 0.00002 headroom; +10% stiffness raises it to about 0.34);
  - minimum moving gap 4.17 / 4.14 mm;
  - static sag 7.97 mm on Earth;
  - all gates pass.
- **With a 2 kg payload (mounts at ±80 mm):** all gates pass, with about 13 mm of total static spring compression on Earth. Check the coil's solid length or preload it.

### Biggest risks and caveats

1. Mars has no isolation margin at 14 Hz. At 12 Hz, the 9A-measured dominant frequency, Mars T is about 0.46, so whether 14 Hz is the right target frequency matters.
2. The sideways guide stiffness (1.2× axial) is assumed, and no hardware provides it yet. The ±80 mm rocking fix holds at 0.5× as well.
3. The chassis input is a synthetic sweep. The 30 mm obstacle test has not been modelled through the chassis.
4. Clearance is checked on nominal rigid geometry only, with no tolerance, thermal growth or deflection.
5. Which isolation criterion governs is still undecided. `'ceilings'` fails this design (it needs all modes ≤ 5.28 Hz); `'transmissibility'` passes it.

### One-paragraph version 

> We model the enclosure and the attached 7B thermal package as one rigid body on four inclined coil-spring/damper mounts. The model is driven live from the Fusion assembly. The v8 design meets all three transmissibility targets and keeps more than 4 mm of clearance on Earth and Mars, although Mars sits exactly on the 14 Hz limit. Off-the-shelf elastomer, wire-rope and pad isolators are too stiff at our mass, which is why the group chose coils. Neither the spring angle nor leaf springs fix the one weakness, pitch rocking. Moving the mounts inboard to about ±80–100 mm does fix it, at no cost elsewhere, so we should freeze the shell and the spring angle but hold the corner details until that move is checked in Fusion. Next we need measured mount stiffness and damping, a measured chassis input over the 30 mm step, and a clearance check through the real travel envelope.

## Files

| File | Role |
| --- | --- |
| `defaultInputs.m` | Spec block: densities, excitations `[f_exc, T_target, axis]`, margin, travel/clearance budget, damping, preload, gravity cases, chassis motion. Values tagged PLACEHOLDER must be confirmed. |
| `computeDesign.m` | Engine. Excitations → ceilings `f_n,max = f_exc/r(T, ζ)` → governing `f_n` per axis (× margin) → 1-DOF seed `k = m(2πf)²` → stiffness solve → forward model (modes, transmissibility, time-domain travel/clearance) → feasibility window. |
| `Rover_6DOF_STEP.m` | Console front-end: report + figures. Accepts the old `(showAnimation, addedBodies, chassisMotion)` call. |
| `printDesignReport.m` | The console report for a design struct. The GUI uses it for its Report tab. |
| `IsolatorDesigner.mlapp` | GUI (App Designer). See below. Build plan: `IsolatorDesigner-plan.md`. |
| `plotTransmissibility.m`, `plotModes.m`, `plotFeasibilityWindow.m`, `plotDesignSpace.m` (ζ vs stiffness), `animateResponse.m` | Plot helpers. Each takes an axes handle, so a GUI can reuse them. |
| `meshClearance.m` | Clearance gate. Exact triangle-to-triangle separation between the posed moving mesh and the fixed mesh at every sampled pose, so the direction of motion counts. Pure MATLAB, no compiler. |
| `loadCadGeometry.m` | Reads the geometry: the live Fusion export in `cad_live/` (default) or a `.mat` snapshot. |
| `fusion_link/` | **RoverVibrationLink** Fusion add-in. It re-exports the geometry to `cad_live/` on every save of the assembly. See `fusion_link/README.md`. |
| `cad_live/` | Generated by the add-in: `geometry.json` plus moving/fixed meshes. Do not edit. |
| `Rover_STEP_geometry.mat` | Frozen CAD snapshot (24 Nov STEP revision). Used as a fallback, or when `in.geometryFile` points at it. |
| `studies/2026-11-27_rocking/` | Mount angle, leaf-spring, mount-position and payload study (see *Rocking and mount-layout study*). |

## How the model works (codebase overview, 27 Nov 2026)

*This section was adapted from the "Codebase Summary" page in Notion (DMT / Vibrations Analysis / … / Vibration Model / PM Q&A). Line references point into the code as it stood on 27 Nov 2026.*

`Rover_Vibration_Model` is a **sizing tool for the four mounts that isolate the 7A enclosure and the attached 7B package from the chassis**. You give it the CAD assembly, the vibration targets and an assumed chassis motion. It predicts how the enclosure moves, then searches for mount stiffness and damping values that reduce vibration while keeping the springs seated and the enclosure clear of the chassis.

The current MATLAB model was rerun on the live Fusion v8 export with the `transmissibility` criterion. It reproduced the documented candidate and passed all six model checks on Earth and Mars. **The main result for the supervisor is that the layout has a viable nominal candidate worth testing.** The main qualification is that the Mars prediction sits almost exactly on the 14 Hz target, and the clearance and travel predictions use a synthetic input in place of the 30 mm obstacle test.

**Pipeline:** Fusion assembly → moving mass and mount geometry → gravity-loaded position → vibration response → mount selection.

### 1. Fusion defines what moves and what stays with the chassis

The model treats the 7A enclosure and anything rigidly attached to it as **one rigid body**. In the current export that includes the 7B thermal package. MATLAB combines the part masses, centres of gravity and rotational inertias:

| Part | Mass |
| --- | --- |
| Bare 7A enclosure | about 0.77 kg |
| Attached 7B parts | about 3.13 kg |
| **Moving body** | **3.91 kg** |

The distinction matters because adding 7B changes both the weight the mounts support and how easily the assembly pitches and rolls.

Fusion also supplies:
- the four upper and lower pin centres;
- the moving and fixed surface meshes;
- the sensor location. The current export uses a default lid sensor point.

The current pins define mounts **35° from vertical** at the CAD datum. The solver takes that angle and layout as inputs. To compare mount angles or corner geometries, change the geometry and compare runs, as `studies/2026-11-27_rocking/` does.

See `fusion_link/README.md` (export rules) and `cad_live/geometry.json` (live geometry metadata).

### 2. The four mounts determine how the body can move

**Six degrees of freedom** means one body can translate fore–aft, sideways and vertically, and rotate in roll, pitch and yaw. The motions are coupled: a vertical chassis input can make the body pitch, and pitching adds acceleration at a sensor away from the centre of gravity.

Each mount has:
- a **compression spring along the pin-to-pin line**;
- **guide stiffness across that line**;
- damping in both directions.

The inclined springs couple vertical and horizontal motion. The guides supply extra restraint, especially for modes that mostly move the pins sideways. Four axial springs supply at most four independent axial elastic constraints. The model also accounts for the sideways softening caused by compression.

**The inclination alone is not evidence that rocking is controlled.** The predicted stability depends on the lateral restraint the hardware actually provides. See the mount force and stiffness model in `computeDesign.m` (about line 740).

### 3. Gravity sets the position about which the body vibrates

The code first works out where the assembly settles under its own weight. With automatic preload, it chooses the effective unloaded pin spacing at each mount so that the Earth-loaded body sits close to the CAD position. The four mounts can therefore take different preloads to balance the centre of gravity.

It then applies Mars gravity with **the same mount settings**. With less weight compressing the springs, the body in this run rises **3.87 mm**. The changed spring compression and geometry also change the vibration modes.

After finding each loaded position, the code approximates the dynamics as **small motions around that position**. That is how the analysis captures gravity and preload while still using a linear vibration model for the response. It is also why the seating check matters: if a spring loses compression or a stop makes contact, the forces change and the linear response is no longer valid past that point.

See the preload calculation in `computeDesign.m` (about line 430), and the gravity equilibrium and modes (about line 480).

### 4. The frequency and time analyses answer different questions

| Analysis | Question it answers | What the code does |
| --- | --- | --- |
| **Modes** | How does the isolated body naturally vibrate? | Computes six natural frequencies and their motion patterns. The candidate's main vertical bounce mode is about **6.1 Hz on Earth** and **6.5 Hz on Mars**. The other modes mix translation and rotation in different ways. |
| **Transmissibility** | For sustained shaking at one frequency, how much acceleration reaches the lid? | Calculates lid acceleration divided by chassis acceleration. For example, T = 0.30 means 30% of the input acceleration amplitude at that frequency gets through. The default **all** setting checks the worst combination of the three translational input directions, including their relative phases. Rotational base excitation is a separate input case. |
| **Time response** | During a specified chassis movement, how far does the enclosure move, and how close does it get to contact? | Integrates the motion and checks compression, rebound, seating and rotation. It then moves the CAD surfaces through the predicted poses and finds the closest separation. The default input is an 18-second six-axis frequency sweep, with a 0.5 mm translation amplitude scale and a 0.1° rotation amplitude scale. |

The two response analyses complement each other. A good result at 14 Hz shows how the design handles sustained shaking at 14 Hz. An obstacle strike has a time history and a range of frequencies, so it can excite a mode that the three specified frequency checks barely exercise.

See the frequency and time response code in `computeDesign.m` (about line 522) and the default synthetic motion (about line 803).

### 5. The search balances isolation against motion

Softer mounts generally lower the natural frequencies and help isolate higher-frequency vibration, but they also let the body move more under its weight and during a disturbance. More damping can reduce motion near resonance, but it can also transmit more vibration above resonance. The model searches that trade-off:

1. For each candidate damping setting, it tries a grid of shear-to-axial stiffness ratios.
2. At each ratio, it finds the stiffest axial spring rate that passes the isolation checks.
3. It favours the ratio whose lowest mode is highest across the gravity cases.
4. It checks travel and clearance at that choice and estimates the softer end of the feasible range.
5. It picks the damping setting with the widest **relative** stiffness range.

The output is a set of **candidate effective mount properties** for the chosen geometry. A physical spring, guide and damper design is still needed to deliver those properties together. See the stiffness and damping search in `computeDesign.m` (about line 174).

### What the current run actually showed

The verified candidate has **1,487.7 N/m axial stiffness** and **1,787.0 N/m transverse stiffness per mount**, at damping setting **ζ = 0.08**. That damping corresponds to about **6.10 N·s/m axially** and **6.68 N·s/m transversely** per mount.

| Check | Earth | Mars | Model target |
| --- | --- | --- | --- |
| Worst translational T at 10 Hz | 0.633 | 0.778 | < 1 |
| Worst translational T at 14 Hz | 0.25248 | **0.29998** | ≤ 0.30 |
| Worst translational T at 25 Hz | 0.077 | 0.087 | < 1 |
| Minimum sampled nominal CAD clearance | 4.17 mm | 4.14 mm | ≥ 1 mm |
| Largest dynamic compression or rebound at any mount | 1.76 mm | 1.89 mm | ≤ 10 mm placeholder |

**The two criterion settings can give different verdicts, for sound reasons:**
- The GUI starts on `transmissibility`, which checks the actual response at the specified sensor and frequencies.
- The console defaults to `ceilings` (`defaultInputs.m`, about line 25), which adds a rule derived from a one-degree-of-freedom model. At ζ = 0.08, that rule requires every mode to be at or below **5.28 Hz** for the current all-axis settings. The verified candidate reaches **11.12 Hz** on Mars, so it fails that rule while passing the pointwise transmissibility checks.
- The draft PDS (`../03 PDS & Gateway/`, 7A PDS V2) states the pointwise targets. It lists the stronger 14 Hz target as a **wish**, with its frequency still to be confirmed.

Agree which criterion governs before presenting the verdict.

### Where the supervisor is most likely to probe

**1. "What actually gives you that much sideways stiffness?"**
This is the strongest mechanical challenge. The selected transverse stiffness is about **1.2 times the axial stiffness**, with damping assumed in both directions. Be ready to answer:
- which physical guide or compliant element supplies it;
- how it allows axial travel;
- what friction or binding it introduces.

The input ζ is just a convenient way to scale the damping coefficients. The modes have different damping ratios, and the ζ of a real mount assembly has to be measured under representative preload. Cables and thermal lines crossing the isolation boundary also count, because they can add a parallel stiffness path. See the mount parameterisation in `computeDesign.m` (about line 410) and the rover design review (`../06 Presentations & Reviews/7A-rover-design-review.pdf`).
*Update 27 Nov:* the rocking study shows that the ±80 mm mount layout isolates pitch at shear/axial 0.5 as well as at 1.2, so moving the mounts inboard reduces how much the design depends on this assumption.

**2. "Why 14 Hz, and whose acceleration are you measuring?"**
The current test points come from the draft PDS. Three things still need evidence: the dominant frequency, how it varies with rover speed, and which axes carry the excitation. An independent frequency-response check at the rounded candidate rates gave **T ≈ 0.46 at 12 Hz on Mars**, against about 0.30 at 14 Hz, so moving the target frequency changes the sizing question materially.

The lid sensor is also only a proxy for the components the requirement protects. A point elsewhere on the enclosure can respond differently because of rotation. A defensible test uses synchronised chassis and enclosure accelerometers at agreed locations, with measurements on or near the critical payload where appropriate. See the PDS frequency and test basis, and the sensor response calculation in `computeDesign.m` (about line 561).

**3. "Have you shown it won't bottom out over the 30 mm obstacle?"**
The 30 mm describes the **terrain step**. What drives this model is the **motion of the chassis at the mount supports** after the track and chassis respond to that step. The synthetic sweep only tests a sample input.

The current travel gate compares dynamic stroke from the loaded position against a placeholder. The real check needs:
- static plus dynamic compression against the available coil and stop travel;
- enough rebound travel to keep the spring seated.

The report already estimates the compression needed above solid height; checking it needs a chosen spring and stop geometry. The input function expects chassis **pose and velocity**, so using measured acceleration needs either a defensible reconstruction or a reformulation that accepts acceleration directly. See the travel and seating checks in `computeDesign.m` (about line 577) and the obstacle verification requirement in the PDS.

**4. "If the body rises nearly 4 mm on Mars, how can the gap still be 4.14 mm?"**
The rise is mostly **vertical**, while the limiting gap is at the rear and closes mainly **fore–aft**. The old clearance screen subtracted the largest movement in any direction from the reference gap. Its negative result only meant that the conservative bound could no longer guarantee clearance. The current method compares the posed moving and fixed meshes and finds the actual direction of closest approach.

The 4.14 mm result applies to the sampled synthetic trajectory on nominal, rigid geometry. The PDS asks for 1 mm through full isolator travel, including thermal expansion and deflection. That needs a check over the permitted travel envelope, with allowances for manufacturing, assembly and deformation. See the method and its limits at the top of `meshClearance.m`, and the full-travel clearance requirement in the PDS.

**5. "Does the 480–1,488 N/m window mean any spring in that range works?"**
No. It is an **estimated design range** at one selected shear-to-axial ratio and damping setting. The code recalculates preload and damping coefficients as stiffness changes, so the range represents a family of mount designs.
- In the verified run, the soft end was set by **stability or the search range**, so 480 N/m is not a precise physical lower bound.
- The algorithm assumes the time-domain checks improve steadily as stiffness rises, and it does not recheck isolation at every intermediate point.
- At the stiff end, Mars has about **0.00002** of transmissibility headroom at 14 Hz. In an illustrative sensitivity check, raising both stiffnesses by 10% (same damping coefficients and unloaded lengths) raised Mars T to about **0.34**.

The range is useful for sizing. Showing robustness means varying the actual rates, damping, preload, mass and geometry around a chosen build. See the feasibility-window logic in `computeDesign.m` (about line 293).

**6. "Are you sure the right mass and load paths are in the model?"**
Check the build against the CAD for the 7B assembly, the 7C payload and anything crossing the moving–fixed boundary. Mass, centre of gravity and inertia all affect the result, so the BOM matters.
- Several densities are provisional.
- Manually entered payloads add mass and inertia but no clearance geometry.
- The chassis is treated as one prescribed rigid moving base, so differential movement between crossbeams, and flexible lid or frame modes, are outside this analysis.

A separate interface decision is whether the **40 kg static load** goes through the isolators or through a structure or stop that bypasses them. The draft PDS flags this question, and the answer could change the mechanical design substantially. See the mass and added-body inputs in `defaultInputs.m` (about line 16) and the draft PDS load-path question.

### What to say in the meeting (original version, before the rocking study)

> We model the enclosure and attached thermal package as one rigid body on four inclined mounts. The CAD gives us the mass distribution and mount geometry. MATLAB finds the loaded position on Earth and Mars, then predicts the acceleration at the lid and the relative motion against the chassis. The current run gives us a candidate around 1.49 kN/m axially and 1.79 kN/m transversely per mount. It meets the three nominal transmissibility targets, with Mars right on the 14 Hz limit. The result is strong enough to guide mount development. The next evidence I need is measured mount stiffness and damping, a measured chassis input over the 30 mm step, and a clearance check through the real travel envelope.

The updated version, which includes the rocking result, is at the end of the *Executive summary*.

If you only remember one distinction, make it this: **the analytical model has been exercised on the current CAD assembly, and its predictions still need to be correlated with the physical mounts and the rover.** That lets you defend the work as an engineering sizing study while being precise about what would turn it into evidence of compliance.

## What changed from the original

- **Density**: 7850 → 2700 kg/m³ aluminium (PDS: folded aluminium shell). Upper seats/pins stay steel (7850). Moving mass drops from 2.16 kg to **0.77 kg**.
- **Stiffness is an output.** The design variables are `axialK` and `shearK`, uniform across the four mounts. For each shear/axial ratio the solver finds the stiffest `axialK` that meets isolation in every gravity case. It then picks the ratio that maximises the lowest mode: the stiffest, least-travel design that still isolates.
- **Isolation criterion** (`in.isolationCriterion`): `'ceilings'` (the brief's 1-DOF rule: every loaded mode ≤ margin × ceiling, **and** T on target) or `'transmissibility'` (T at the lid sensor on target, which is the PDS requirement itself).
- **Ceilings include damping**: with `damping.mode = 'ratio'`, r is solved on the damped curve. This reduces to `r = √(1+1/T)` at ζ = 0.
- **Damping is an output** (`in.solveDamping`, candidates in `in.damping.zetaGrid`). Damping trades resonant travel (it needs more) against isolation above resonance (it needs less, because T rises with ζ for r > √2). For each ζ the model recomputes the ceilings, solves the stiffest isolating stiffness k_max(ζ), runs the time-domain gates there and, if they pass, finds the soft end k_min(ζ). It chooses the ζ with the widest window k_max/k_min, which gives the most tolerance on spring rate and damper scatter. If no ζ has a window, it chooses the ζ with the largest worst-case clearance/travel margin. The report prints the ζ table and the damper coefficient per mount (c = 2ζ√(k·m/4)). For reference, 9A's spring + PE-foam damper measured ζ = 0.213. Set `solveDamping = false` to use a fixed `damping.zeta`.
- **Preload** `'auto'`: spring free lengths are set so the body sits at the CAD datum under `preloadGravity` (default Earth). Front/rear preloads differ to balance the CG offset.
- **Hard gates** on every candidate: stable six modes, no unseating, sampled clearance ≥ 1 mm, relative rotation < 5°, dynamic stroke ≤ travel budget, isolation.
- **Clearance is measured on the posed CAD meshes** (`in.clearanceMethod = 'mesh'`, default since 26 Nov 2026). At every sampled pose, `meshClearance` returns the exact surface separation between the moving and fixed meshes. A box rising under Mars gravity next to a vertical wall therefore loses no fore-aft gap. The old screen took each part's 5 mm reference gap and subtracted the largest displacement in *any* direction. That gave a conservative lower bound, and it made the Earth↔Mars sag look like a clearance failure. `'screen'` still runs it, and the report prints it alongside the mesh result for comparison. `staticGapLowerBound` / `sampledGapLowerBound` keep their names for the GUI, but with `'mesh'` they hold the measured separations. New case fields: `gapTime`, `gapHistory`, `gapTimeOfMinimum`, `gapWitness` (closest triangles, points and closing direction), `screenStaticGap`, `screenSampledGap`. The check is exact on the tessellation at the sampled poses. It is unsigned (it reports zero at a surface crossing, not penetration depth) and rigid-body only: no deflection, thermal growth or tolerance stack. It matches the standalone C++ BVH study (`Rover_clearance_study`) to 0.0001 mm.
- **Feasibility window**: soft end = lowest stiffness (same ratio) that still passes the time-domain gates, found by bisection. Stiff end = isolation limit.
- Optimisation Toolbox is not needed (grid + bisection).

### Engine v2 inputs

The optional inputs below use SI units and the simulation frame (x fore-aft, y lateral, z up), with attachment positions specified at the CAD datum.

| Input | What it controls |
|---|---|
| `preloadBasis` | With auto preload, `'all'` sets the preload for the box and its payload. `'box'` sets it for the empty box and lets the payload compress the springs in the equilibrium solve. |
| `extraSprings` | Each row is `[x y z kx ky kz cx cy cz]`, optionally followed by the datum force `[f0x f0y f0z]`. With auto preload and no specified force, the springs share the datum load with the corner mounts. |
| `stops` | Compliant bump stops. Give each stop `pos`, the closing direction `dir`, `gap`, stiffness `k`, and optional damping `c` and `name`. |
| `contacts` | Sliding contacts. Give each contact `pos`, the force direction `normal`, normal stiffness `kn`, and optional `cn`, `preload` (newtons or `'auto'`), `mu`, `kt`, and `name`. The time response models lift-off and Dahl friction. `contactLinearization` selects `'slip'` or `'stick'` for modes and frequency-domain transmissibility. |
| `slopes`, `slopeMinGap` | Static tilt cases as `[rollDeg pitchDeg]` rows and the required gap at tilt. The report gives equilibrium shifts, gap, seating and stop forces for each slope. |
| `sineDwell` | Set `freqHz`, `accel` (m/s²), and `axes` (1–3) to measure the lid response at the drive frequency. `cycles` and `keepCycles` control the run and measurement lengths. |
| `clearanceAllowance` | The clearance gate subtracts `fabrication + deflection + abs(alpha*deltaT*length)` from the nominal gap. |
| `meshTravelCap`, `progressFcn` | If sampled travel exceeds the cap (15 mm by default), clearance uses the conservative screen bound. Set `progressFcn` to a callback such as `@(s) disp(s)` for progress during a long solve. |

`cases.Trot` and `cases.TrotCurve` report roll, pitch and yaw transmissibility as the magnitude of the body rotation response to unit chassis rotation about each axis. The nonlinear time-domain response uses unilateral stops and contacts, while the frequency response uses their linearisation at equilibrium.

For a local app configuration, put a function `function in = localInputs(in)` on the MATLAB path. Assign `in.geometryFile` to a CAD export folder and set any other overrides, such as `in.extraSprings`, in that function. The app calls `defaultInputs` at startup and on every run. Keep the local function on the path for any overrides the app needs when it runs.

## Geometry is live from Fusion (26 Nov 2026)

`computeDesign` reads the Fusion assembly *7A Base Unit with 7B Thermal Package – Integration 01* through `cad_live/`. A CAD change shows up in the next MATLAB run once the assembly is saved. The live CAD has the **7B thermal package rigidly joined to the moving shell**. The moving mass is now **3.91 kg** (it was 0.77 kg) and the CG is centred (x = +1.7 mm, was −20.4 mm). The bare-box table below is for the snapshot (`in.includeAttached = false` reproduces it exactly).

With the 7B package and `'transmissibility'`, the solve now gives **ζ = 0.08, axialK 1488 N/m and shearK 1787 N/m per mount**, with T(14 Hz) = 0.25 / 0.30 (Earth / Mars). **Both cases pass every gate, and the feasibility window is open: axialK 480–1488 N/m.** The minimum mesh clearance is 4.17 mm on Earth and 4.14 mm on Mars, against the 1 mm gate. The closest point is a fore-aft (−x) gap at the rear of the shell, around [−61, −73, 40] mm. The Mars rise of 3.9 mm is vertical, so it hardly changes that gap. Every ζ in the grid passes, with worst-case gaps from 2.37 mm (ζ 0.02) to 4.33 mm. The run takes about 140 s (about 20 s with `'screen'`).

Before the mesh check (old screen, 26 Nov), the same solve chose ζ = 0.16 and axialK 1317 / shearK 1582. Mars then failed clearance at −1.0 mm and no ζ opened a window. That failure came from the screen, not the geometry. `'ceilings'` still finds no stable isolating stiffness at this mass.

## Current result (placeholders still in, stiffness and damping both solved) — bare 7A box, snapshot geometry

| Case | ζ chosen | Stiffness (N/m per mount) | Result |
| --- | --- | --- | --- |
| Default: all-axis excitations, `'ceilings'` | 0.04 | axialK 88, shearK 138 | Modes fit under the ceiling only near geometric instability. Gates fail by about 11 mm. No ζ opens a window. |
| `'transmissibility'` | **0.13** | axialK 269, shearK 247 | T at 14 Hz = 0.26 / 0.30 (Earth / Mars). Earth passes every gate. **Mars clearance −1.2 mm.** No ζ opens a window. |

The ζ sweep (`'transmissibility'`) has an interior optimum. Below about 0.1, resonant overshoot eats clearance. Above about 0.16, isolation forces softer springs, so there is more sag and a larger Earth→Mars rise. At ζ = 0.13 the Mars **static** gap is already −0.32 mm before any vibration, so no damping value can close this alone.

The binding constraint is the **Earth ↔ Mars sag shift** against the 5 mm CAD gap. Springs soft enough to isolate at 14 Hz sag about 7–9 mm at 1 g, so at Mars g the box rises about 4.5 mm. Setting `preloadGravity` midway between Earth and Mars did not open the window (Earth clearance 0.69 mm). *(Superseded for the live 7B geometry: the posed-mesh clearance check shows that the sag shift does not close the limiting gap. See above.)*

## Integration 01 v8 check against the brief (27 Nov 2026)

Source: `cad_live/` export of *7A Base Unit with 7B Thermal Package – Integration 01*, version 8, saved 26 Nov 17:22. Spec: MEMAR 2.0 Requirements and Specifications v1.1 (`../01 Brief & Module Info/`), plus the 7A PDS V2 codes. Dimensions come from the exported meshes, so they are accurate to the tessellation (well under 0.5 mm). Ground is the bottom of the track grousers (z = −18.5 mm in the simulation frame). "Body" means the moving 7A shell with the 7B package joined to it. "Chassis" means the fixed base unit.

### Dimensions (mm)

| Req | Spec | Integration 01 | Margin | Result |
| --- | --- | --- | --- | --- |
| ROV-1 Length L | ≤ 350 | 349.6 | 0.4 | Pass, very tight |
| ROV-1 Width W | ≤ 250 | **274.1** | −24.1 | **Fail** (chassis) |
| ROV-1 Height H, no payload | ≤ 250 | 164.9 | 85.1 | Pass |
| ROV-1 H with a full-height payload | ≤ 250 | lid top 100.8 + hp 150 = **250.8** | −0.8 | **Fail if 7C uses the full 150 mm** |
| ROV-1 lc (control/comms wedge) | ≤ 50 | 50.0 | 0 | Pass, on the limit |
| ROV-1 hc,1 (body bottom to lid top) | ≤ 50 | 43.7 | 6.3 | Pass |
| ROV-1 core width w | 160–250 | **144** | −16 | **Fail against the brief**, pass against GEO-2 |
| GEO-2 body between the tracks | ≤ 150, ≥ 5 each side | 144; 9.0 / 9.1 to the track inner faces | 4 | Pass |
| ROV-1 / GEO-3 ground clearance | 50 | body underside 57.1 above ground | 7.1 | Pass (assuming ≥ 50) |
| ROV-8.2 steering height hs | ≤ 100 | **102.3** (grouser bottom −18.5 to track top 83.8) | −2.3 | **Fail** (chassis) |
| ROV-2 static gap, body to chassis | ≥ 1.0 | 5.0 (Fusion measured) | 4.0 | Pass |

What drives the failures:
- **Width.** The tracks are 247 mm outside to outside, which passes. The excess comes from the rear drive shafts and hubs at x ≈ −133 mm, which reach y ±136–138 mm, about 12 mm past each track. The base-unit STEP also has **two shaft copies on each side, offset ~9 mm** (+y side: y 76.7→134.9 and 67.7→125.9). That looks like a duplicated or mis-placed component, so check it in Fusion before reporting the width as a real violation.
- **Steering height.** This is set by the supplied track, not by 7A geometry.
- **Core width.** This is the open conflict between the brief's 160 mm minimum and GEO-2 (≤ 150 mm, from Christoph). It needs a written ruling.
- **Stacked height.** Give 7C a payload ceiling of **149 mm** above the lid, or take 1 mm off the 7A stack.

### Mass and CG (body only)

| Req | Spec | Integration 01 | Result |
| --- | --- | --- | --- |
| ROV-10.1 CG in plan | ±10 mm | x +1.7, y −0.8 mm | Pass (provisional) |
| ROV-10.3 CG height | ≤ 112.5 mm | ≈ 84 mm above ground | Pass (provisional) |
| ROV-1 / MAS-1 mass | rover ≤ 12 kg | body 3.91 kg; chassis mass not in the export | Open |

The model's 3.91 kg uses aluminium (2700 kg/m³) for the 7A parts. In Fusion, the lid, control/comms wedge, chamfer plates and doublers are still set to **Steel**, which gives 4.67 kg from the CAD materials. Set them to aluminium in Fusion. If the lid and wedge are really going to be steel, re-run this check: the mass rises about 20% and the static spring compression goes from about 8 to about 9.5 mm. The full-rover CG and the 12 kg limit stay open until the export includes the chassis mass and CG.

### Vibration and clearance (`'transmissibility'`, default inputs, 227 s run)

ζ = 0.08, axialK 1487.7 N/m and shearK 1787.0 N/m per mount. The feasibility window is axialK 480–1488 N/m.

| Gravity case | T at 14 Hz (target 0.30) | Minimum gap while moving (≥ 1.0 mm) | Static spring compression | Gates |
| --- | --- | --- | --- | --- |
| Earth | 0.252 | 4.17 mm | 7.97 mm | All pass |
| Mars | 0.300 (on the limit) | 4.14 mm | 4.65 mm | All pass |

The limiting gap is fore-aft (−x) at the rear of the shell, around [−61, −73, 40] mm. Spring sizing: minimum loaded coil = solid length + 2.89 mm, minimum free coil = solid length + 10.70 mm. Mars has no isolation margin at 14 Hz. The chirp, travel budget and density placeholders under *Still provisional* still apply.

## Design questions and answers (27 Nov 2026)

These record the design questions raised by Hayden and the PM, with the answers as they now stand. The supporting numbers are in the study section below. Where a later result overturned an earlier answer, the earlier answer is noted.

**Q (PM): Are we set on the chopped-off-corners (chamfer) design? We need to dimension it ASAP.**
**Not yet. Hold the corner dimensioning.**
- The first answer (27 Nov) was "commit to the 35° chamfer". With the same springs, 35° mounts meet the Mars 14 Hz target exactly (0.30) where vertical mounts miss it (0.318).
- The mount-layout study then showed that pitch rocking is only fixed by moving the mounts inboard from x ±134 mm to about ±80–100 mm.
- The chamfer plates exist to carry corner mounts. If the mounts move onto the side walls, the corner geometry changes.
- What can be frozen now: the 30–40° spring lean (good for roll), the outer shell, and the 25 mm pin length.
- What must stay open: the mount fore-aft position, which is a parameter, and therefore the corners.
- v8 corner dimensions, for reference:
  - pin 25 mm at 35° from vertical, leaning inboard 40° off the fore-aft axis
  - plates about 51 mm long × 28–33 mm tall
  - pin centres at x ±135.6 mm, z 45.6 mm

**Q (PM): Fred listed many isolation options. Which one are we using, and why were the rest dropped?**
We are using a coil spring + damper, four mounts, each about 1.5 N/mm with ζ ≈ 0.08. It passes every gate on Earth and Mars (see *Integration 01 v8 check*). The off-the-shelf options are all rated for much heavier loads. At our roughly 1 kg per mount they run at 2–8% of their rating, so they are too stiff and amplify at 10–14 Hz. Figures are from `04 Vibration & Isolators/Isolator Calcs/results.txt`:

| Option | f_n | T at 14 Hz | Verdict |
| --- | --- | --- | --- |
| Elastomer (Taica MN-5) | 13–18 Hz | 2.2–3.2 | Amplifies |
| Wire rope (RS) | 45–63 Hz | 1.05–1.1 | No isolation |
| Viscoelastic pad | 109–154 Hz | ≈ 1 | No isolation |
| Electronics-only, inside the box (Paulstra) | 22 Hz | 1.65 | Amplifies, and protects only about 1.5 kg |
| **Coil spring + damper** | 4.4–6.2 Hz | 0.15–0.29 | **Chosen (group decision, 13 Nov)** |

These remain open for group discussion: the damper type, a conical spring (to save height), and travel stops.

**Q (Hayden): Could flat leaf cantilever springs, with their plane parallel to the box sides, prevent lateral motion?**
No. A leaf is soft only through its thickness: for 0.3×10×30 mm spring steel that is about 0.5 N/mm, against about 560 N/mm in-plane.
- With its plane parallel to the side wall, a leaf is soft laterally, so it does not restrain lateral motion. Its in-plane stiffness locks the body vertically and fore-aft, and isolation is lost (T ≈ 1).
- Horizontal leaves also fail.
- Even an ideal lateral-only restraint (2 N/mm) fails.

Lateral motion is also not the tight direction: there is 9 mm to the tracks, and the tight gap is 4.1 mm fore-aft at the rear. The only role for a leaf is a bump-stop with a gap at the rear, for obstacle strikes. That is non-linear and not modelled yet.

**Q (Hayden): Is there a different spring mount angle that gives significantly better rocking isolation?**
No. With vertical stiffness held constant, steeper angles cut Earth pitch T below 1 only at ≥ 50°, and only at 14–21 mm static compression. Mars needs about 70°. With a realistic coil (shear/axial ≈ 0.5), the angle does nothing for Mars pitch, and steep angles fail the translational target. Keep 30–40°. The pitch mode is set by vertical stiffness × (mount fore-aft spacing)², so spacing is the lever, not angle.

*Wording correction raised by Hayden:* "1.34× → 1.04×" is an improvement, but 1.04 is still above 1, so it is still amplification. Neither 0° nor 35° isolates pitch at ±134 mm. The 0.30 vs 0.318 figure is translational T, which does read as a pass or fail against ≤ 0.30.

**Q (Hayden): Is there any benefit to orienting the diagonal mounts so that their axes converge on the CG?**
In principle there is, but not as literal geometric convergence.
- The CG is only about 20 mm above the pin plane while the pins are about 145 mm out, so making the axes meet at the CG needs about 82° of lean. That is unbuildable.
- The right target is the elastic centre: the height at which a sideways force causes no rocking. For an inclined pair at ±r with q = shear/axial stiffness:

  a = r(1 − q) sinθ cosθ / (sin²θ + q cos²θ)

- The target is reachable only if q < 1. At q = 0.5:
  - roll is best at about 35° sideways lean (a ≈ 18 mm vs 20 mm needed);
  - pitch needs about 9° (or 73°) fore-aft.
- So the focal version is a compound angle: about 35° lateral and about 9° fore-aft.
- This stops translation exciting rocking, but it does not cure pitch-input amplification. Only a lower pitch frequency does that, which means mounts inboard. Not modelled yet.

**Q (Hayden): Zoom out. Is this whole isolation mechanism the best design, would a complete rehaul be better, and if we keep it, what else reduces rocking transmission?**
- **Concept:** keep coil spring + damper. A body of about 4–6 kg with 10–25 Hz input needs f_n of about 5 Hz, which means 8–13 mm of static deflection. Coils deliver that, and no rehaul beats them:
  - custom silicone shear mounts: large blocks, and creep at 10 mm deflection;
  - custom miniature wire rope: still too stiff;
  - mounting at CG height: the CG moves 65 → 92 mm with the payload, so it cannot hold for both cases;
  - hanging the body, quasi-zero-stiffness mechanisms, active isolation: complexity, and conflict with the payload on the lid.
- **The actual flaw:** mount layout. The mounts at ±134 mm are far outboard of ρ_y ≈ 80 mm, which puts pitch at about 10 Hz.
- **Mitigations, ranked:**
  1. Move the mounts to x ≈ ±80–100 mm. This is verified: pitch T at 14 Hz goes 1.03/1.35 → 0.20/0.23 (Earth/Mars) at ±80 mm, all gates pass, and it holds at both shear ratios and with the 2 kg payload.
  2. Dampers outboard, springs inboard, so rocking damping scales with x².
  3. Lower the CG, e.g. batteries on the floor.
  4. Bump-stops with a gap at the rear.
  5. Keep the 30–40° lean.

  Items 2–4 are not modelled yet.

## Rocking and mount-layout study (27 Nov 2026)

Scripts, the frozen v8 geometry, logs and a run-all script are in `studies/2026-11-27_rocking/`. See *Reproducing* at the end of this section.

These are forward runs on the v8 geometry at the solved design: axialK 1487.7 N/m, ζ 0.08, transmissibility criterion. "Shear ratio" means the coil's sideways stiffness divided by its axial stiffness. That ratio is an assumption until the coil is measured; 1.2 is the solved value and 0.5 is a more realistic coil. Pitch and roll T are rotational transmissibility. T < 1 isolates.

### Finding

The rocking problem comes from where the mounts sit, not from the spring type. The ratio of pitch frequency to bounce frequency is about x_mount / ρ_y. The pitch radius of gyration is ρ_y ≈ 80 mm. With the mounts at ±134 mm, pitch sits at about 10 Hz, which is inside the 10–14 Hz input. Moving the mounts to about ±80 mm drops the pitch mode to the bounce frequency and fixes it, with no penalty elsewhere.

### Mount fore-aft position (35° lean, shear ratio 1.2)

| Mounts at x = | Payload | Pitch T at 14 Hz, Earth / Mars | Roll T at 14 Hz, Earth / Mars | Worst T at 14 Hz, Earth / Mars | Modes, Earth (Hz) | Static compression, Earth | Min gap | Gates |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ±134 mm (v8) | none | **1.03 / 1.35** | 0.23 / 0.27 | 0.252 / 0.300 | 5.2–10.2 | 7.97 mm | 4.14 mm | pass |
| ±134 mm (v8) | 2 kg | model crash (see tasks) | | | | | | |
| ±100 mm | none | 0.38 / 0.45 | 0.23 / 0.27 | 0.251 / 0.294 | 5.2–8.1 | 8.00 mm | 4.08 mm | pass |
| ±100 mm | 2 kg | 0.14 / 0.19 | 0.00 / 0.01 | 0.149 / 0.188 | 2.7–5.9 | 12.85 mm | 3.76 mm | pass |
| **±80 mm** | none | **0.20 / 0.23** | 0.23 / 0.27 | 0.250 / 0.293 | 5.2–8.1 | 8.07 mm | 3.99 mm | pass |
| **±80 mm** | 2 kg | **0.07 / 0.09** | 0.00 / 0.01 | 0.149 / 0.188 | 2.7–5.9 | 13.14 mm | 3.64 mm | pass |

At shear ratio 0.5, the ±80 mm layout gives pitch 0.18 / 0.22, against 0.70 / 0.96 at ±134 mm. The result holds whichever coil sideways stiffness turns out to be real.

The 2 kg payload is placed as [2.0 kg, CG (25, −1, 142) mm, 250×144×120 mm], which raises the CG to 91.5 mm. It softens every mode and improves isolation. The cost is Earth static compression of about 13 mm, so check the coil's solid length or preload the coil.

The ±80 / ±100 runs only shift the pins in the exported geometry. Their fit against the chassis crossbeams and drive has not been checked in Fusion.

### Spring angle (mounts at ±134 mm, pitch T at 14 Hz, Earth / Mars)

| Lean angle | Shear ratio 1.2 | Notes |
| --- | --- | --- |
| 0° (vertical) | 1.34 / 1.33 | Mars worst T 0.318 fails the 0.30 target |
| 35° (v8) | 1.04 / 1.35 | |
| 50° | 0.78 / 1.20 | |
| 60° | 0.56 / 1.00 | 14 mm static compression |
| 70° | 0.30 / 0.74 | 21 mm static compression |

At shear ratio 0.5, Mars pitch is about 1.36–1.47 at every angle, and the translational gates fail at ≥ 40° (Mars) and ≥ 60° (Earth).

Roll is fine at every angle (about 0.25). Steering the spring axes so they converge on the CG cannot work either. That needs a shear ratio well below 1, and about 82° of geometric lean. Keep 30–40° for roll and fix pitch with the mount position.

### Leaf (flat cantilever) springs, added to the v8 layout

| Option | Result |
| --- | --- |
| Leaf plane parallel to the side wall (0.3×10×30 mm spring steel) | In-plane stiffness locks the body: modes 73–151 Hz, T ≈ 1. Fails |
| Leaf plane horizontal | Lateral and fore-aft T ≈ 1. Fails |
| Ideal lateral-only restraint, 2 kN/m | Ty at 14 Hz 0.39, and 10 Hz amplified 1.36×. Fails |

A leaf spring is only useful as a bump-stop with a gap, for example at the rear fore-aft gap, where it does not touch in normal running.

### Concept check

Off-the-shelf elastomer, wire-rope and viscoelastic mounts run at 2–8% of their rated load at this mass, which leaves them at 13–150 Hz with T > 1 (`04 Vibration & Isolators/Isolator Calcs/results.txt`). Custom silicone shear mounts, mounting at CG height (the CG moves 65 → 92 mm with the payload), hanging mounts and active isolation were all considered and none beats coils. The coil spring-damper stays.

### Other rocking measures (not yet modelled)

- Dampers outboard and springs inboard: rocking damping scales with x², so the rocking modes get damping without extra stiffness.
- Lower the CG, for example by putting the 1.67 kg of batteries on the floor. This brings the CG nearer pin height and weakens the bounce–rocking coupling.
- Bump-stops with a gap at the rear for shock.

### Reproducing (`studies/2026-11-27_rocking/`)

| Path | Contents |
| --- | --- |
| `cad_chamfer/` | Frozen copy of the v8 `cad_live` export (26 Nov 17:22). The study does not follow later Fusion saves. |
| `make_variants.py` | Rebuilds `cad_vertical`, `cad_ang00`–`cad_ang70` and `cad_x80`/`cad_x100` from `cad_chamfer` by editing only the pin coordinates in `geometry.json`. Checked identical to the geometry used in the runs. |
| `model/` | Self-contained copy of the engine. `computeDesign.m` is patched to accept optional `in.extraSprings` rows `[x y z kx ky kz cx cy cz]` (used for the leaf-spring cases). It is otherwise identical to the main model. |
| `model/runStudy.m` | Chamfer vs vertical, leaf springs (cases A–F) |
| `model/runShear.m` | Chamfer vs vertical at shear ratio 0.5 / 0.3 / 0.1 |
| `model/runAngle.m` | `runAngle(angleDeg, ratio)`: angle sweep at constant vertical stiffness |
| `model/runLayout.m` | `runLayout(geoName, payload, ratio)`: mount position and payload |
| `runAll.m` | Runs every case and prints any crash instead of stopping |
| `logs/` | `angle.log` and `layout.log` from these runs |
| `tools/measure.py`, `tools/probe.py` | Mesh envelope and component scripts used for the dimension check. Usage: `python3 tools/measure.py <cad folder>` |

To re-run: `python3 make_variants.py`, then in MATLAB `cd` into the study folder and run `runAll`. Separate `matlab -batch` processes per case are more robust than one long session. The variant folders are about 6.4 MB each, so delete them after use.

## Still provisional

The synthetic chirp stands in for the measured 30 mm step-test input. Excitation axes are all set to "all", the 10 mm travel budget is a placeholder, and the gasket and pin densities are unconfirmed. The report prints these as `PROVISIONAL` lines.

## GUI: `IsolatorDesigner`

The left sidebar holds the inputs:
- excitation table `[f_exc, T, axis]` and added-body table, each with add/remove buttons;
- criterion, margin, minimum clearance, travel budget, max rotation, shell density and gravity cases;
- Solve stiffness / Solve damping / Find window checkboxes; with solving off, the fixed axialK, shearK and ζ are used;
- **CAD model** chooses the live export, the Main reference, the available Option A/B/C study exports or the frozen snapshot. **Browse snapshot...** loads a custom .mat snapshot.
- **Choose from Fusion history...** opens the shared branch and version graph. Click a saved version, choose **Use this version**, and run the design. The app reuses a verified export or asks Fusion to extract the selected saved state directly into its local analysis cache. Cached versions run with Fusion closed. The report names the historical version and geometry source, and flags draft exports that captured unsaved edits.

The same catalog works from the MATLAB command line. Use `roverCadModels` to list the IDs. The CAD selection sets geometry and mount locations. Configure spring rates, added bodies and other load paths separately. Option C's bow mechanics, for example, use `extraSprings` or `contacts` in the model.

```matlab
in = defaultInputs;
in.cadModel = 'b-draft';
d = Rover_6DOF_STEP(in,false);
```

For a historical version from the command line, use the Branchboard branch ID and saved version number.

```matlab
in = defaultInputs;
in.fusionVersion = struct('branch','raised-mount','number',4);
d = Rover_6DOF_STEP(in,false);
```

Use **Refresh from Fusion** in Branchboard to bring in new saves. A first extraction requires the current BranchboardFusion add-in and a saved assembly that meets the engine's geometry rules, including four mount pairs. If Fusion already has a different version of that document open, close its tab before the first extraction.

**Run design** calls `computeDesign` as a background task, so the window stays responsive and **Cancel** works. A run takes about 2–3 min with the damping sweep and the mesh clearance check (about 30 s with `clearanceMethod = 'screen'`).

The right side has a verdict strip (overall lamp, the solved stiffness, ζ and damper c, and six gate lamps) and these tabs:

| Tab | Shows |
| --- | --- |
| Transmissibility | T against frequency |
| Modes | Colour-coded table plus bar plot |
| Travel & clearance | Bars against their limits |
| Feasibility | Window number line and the ζ–k design space |
| Animation | Gravity-case selector with Play/Stop |
| Report | The full console report |

**Export...** writes the report (.txt), the design (.mat), PNGs of every plot and a vector PDF of the transmissibility plot into a chosen folder (default `exports/`).

To edit the app, open it in App Designer. The engine and plot helpers are plain `.m` files, so model changes need no GUI edits.

## Outstanding tasks

- [x] ~~Earth ↔ Mars sag shift breaks Mars clearance.~~ Resolved 26 Nov 2026 by the posed-mesh clearance check (`meshClearance.m`). The old norm screen subtracted the vertical Mars rise from a fore-aft gap. Measured on the meshes, Mars keeps 4.14 mm minimum at the solved design.
- [ ] Re-check clearance under the measured chassis input, including the 30 mm obstacle. The limiting gap is fore-aft (−x at the rear of the shell), the direction an obstacle strike loads hardest. The chosen ζ 0.08 is low, and the gap falls to 2.4 mm at ζ 0.02, so the margin depends on the real input and the real damper.
- [ ] Add a tolerance/thermal allowance to the clearance gate (the mesh check is rigid-body, nominal CAD).
- [ ] Replace the synthetic chirp with measured crossbeam (input-side) acceleration from our own step/drive test. The 9A report has no input-side data.
- [ ] Assign excitation axes and confirm frequencies. 9A measured about 12 Hz dominant, 9.3 Hz obstacle, 18.9 Hz reverse. Decide whether the 0.30 target belongs at 14 Hz or about 12 Hz.
- [ ] Confirm the travel budget (10 mm placeholder), gasket density, seat/pin material and shell alloy from the BOM.
- [ ] Set the lid, wedge, chamfer plates and doublers to aluminium in Fusion, or re-run with the steel mass if steel is intended.
- [ ] Tell 7C their payload height ceiling is 149 mm above the lid (stack is 0.8 mm over with hp = 150).
- [ ] Ask Christoph about the chassis width (274 mm, possible duplicated drive shaft), the track height (102.3 mm against hs ≤ 100) and the core width (144 mm against w ≥ 160).
- [ ] Add the chassis mass and CG to the export to close ROV-1 mass and the full-rover ROV-10 checks.
- [ ] Specify and test a damper that delivers the solved ζ, then feed the measured ζ back with `solveDamping = false` to verify.
- [ ] Move the mounts inboard to x ≈ ±80–100 mm. Check the fit against the chassis in Fusion, then re-export and re-solve. Tell the PM first, because the chamfered corners currently carry the mounts and the corner dimensioning depends on it.
- [ ] Fix the `meshClearance>candidatePairs` vertcat crash (line 227). It throws at large motions: v8 + 2 kg payload, ±100/±80 mm + payload at shear ratio 0.5, 70° lean at ratio 0.5.
- [ ] Measure the coil's sideways (shear) stiffness to replace the assumed shear ratio.
- [ ] Check the coil's solid length against the about 13 mm Earth static compression with the 2 kg payload, or add preload.
