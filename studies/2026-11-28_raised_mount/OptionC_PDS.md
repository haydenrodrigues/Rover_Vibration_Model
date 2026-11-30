# MEMARO 2.0 · 7A isolation, Option C: product design specification (short)

Group 7A, vibration isolation · draft · 30 Nov 2026

## 1. Document control
| Item | Value |
|---|---|
| Scope | The isolation system for Option C: the four 35° coil mounts at the chamfered corners, kept but softened, plus two sliding bow leaf springs, one in each crossbar tunnel |
| Status | **Concept being floated, not adopted.** Every figure is a model prediction on the raised-mount fork (`cad_fork_iso`). Nothing has been built or tested. |
| Parent spec | 7A PDS v2 (11 Nov). Each line below names the parent line it serves. |
| Owner | Hayden |
| Evidence | `supergroup_evaluation.html#leaf-option`, `runHybrid.m`, `STATUS_LOG.md` sections 6–7 |

## 2. Concept in one paragraph
Pitch rocking amplifies at 14 Hz because all the vertical stiffness sits at the corners (±135 mm). Option C keeps the chamfers and their leaning coils, but softens those coils to carry only about half the weight. The other half goes to two thin spring-steel bows, one at each crossbar (±80 mm). Each bow spans its tunnel in the box floor and bears on the crossbar through a low-friction contact. The bows carry vertical load only. Total vertical stiffness, and so the vertical isolation, stays the same, but pitch stiffness drops by about a third. The corner coils remain the only sideways and fore-aft support.

## 3. Requirements
D = demand, W = wish. "Predicted" is the model result where one exists (Earth / Mars).

| ID | Requirement | Target | D/W | Parent | Predicted | Verification: method · pass criterion |
|---|---|---|---|---|---|---|
| C-1 | Pitch rocking shall not be amplified at the main track frequency | Pitch T at 14 Hz ≤ 0.7 (wish ≤ 0.5) | D | VIB-1, VIB-2 | 0.57 / 0.67 at a 50/50 split ✓ | Shaker or drive test with an accelerometer pair fore and aft · T ≤ 0.7 |
| C-2 | Translational isolation shall be kept on all three axes | T ≤ 0.30 at 14 Hz; T < 1 at 10 and 25 Hz | D | VIB-1, VIB-2 | worst 0.256 / 0.282 ✓ | As VIB-1 · all axes pass |
| C-3 | The bows shall take their designed share of the weight | Bows 50 % ± 10 % of the static load (≈ 9.6 N each on Earth) | D | VIB-2 | not modelled (the model has no preload) | Load cell under each bow on the assembled unit · within band |
| C-4 | The bow contact shall not lock horizontal motion | Breakaway at ≤ 0.01 g of sideways acceleration, so friction coefficient ≤ 0.02 at the contact (rolling contact, not PTFE) | D | VIB-1 | **fails with PTFE**: 0.035–0.07 g | Pull test with a force gauge on the loaded box · breakaway force ≤ 0.38 N in total |
| C-5 | Moving parts shall keep clearance in operation | ≥ 1.0 mm everywhere through full travel, including sway at the operating slope (TBC, A1) | D | REQ-ROV-2 | box reaches the 4.1 mm gap at ≈ 13° of slope ✗ if the operating slope is above that | Gap check on a tilt table at the operating slope plus a shaker run · ≥ 1.0 mm |
| C-6 | Extreme slopes shall not damage the box or its mounts | At 45° the box may rest on stops; contact through compliant stops only, no permanent set | D | REQ-ROV-10 | sway at 45° ≈ 13 mm at 50/50, more than the gap; **stops needed** (the current corner-only design also reaches ≈ 5 mm at 45°) | Tilt test to 45° each way · no metal-to-metal contact, no damage |
| C-7 | The bows shall stay in contact under vibration | No lift-off in the VIB-1 test; preload ≥ the largest upward stroke | D | VIB-3 | Mars static deflection 2.2 mm vs up to ≈ 3.4 mm stroke: **lift-off possible** | Contact check (feeler or contact sensor) during the Mars-load shaker run · no lift-off |
| C-8 | Bow, pad and clips shall fit in the tunnel | ≥ 1.0 mm clearance at full 8 mm drop (11.0 mm tunnel, 3.0 mm left at full drop) | D | REQ-ROV-2, VIB-3 | ≈ 2 mm of hardware height available | CAD interference check, then measure at full drop · ≥ 1.0 mm |
| C-9 | Nothing shall protrude more than 5 mm below the crossbar underside | ≤ 5 mm, static and dynamic | D | CUS-2 | brackets 4.5 mm, box 3.72 mm at full drop ✓; bows sit above the crossbar | CAD measurement · ≤ 5 mm |
| C-10 | The bows shall survive the duty cycle | Peak stress ≤ 0.5 × UTS; infinite fatigue life at the dynamic amplitude | D | DES-1 | 589 MPa peak in 0.7 mm hardened spring steel (UTS ≈ 1600 MPa) ✓ by hand calculation | Hand calculation, then 10⁶-cycle bench test · no crack, rate change ≤ 5 % |
| C-11 | The corner coils shall be re-specified for their reduced share | Axial ≈ 0.78 N/mm ± 10 % each; OD 16 mm; about 25 mm free length; shear ratio measured | D | VIB-2 | design value | Spring tester, axial and shear · within tolerance |
| C-12 | Fixing the bows shall not break the dust seal | No holes through the tunnel roof; clips on bonded or welded studs | D | REQ-ROV-6.1, FRM-1 | not designed | Dust test · no ingress |
| C-13 | Added mass shall be small | Bows, contacts and clips ≤ 60 g in total | W | MAS-1 | ≈ 26–36 g of strip, plus fittings | Weigh · ≤ 60 g |
| C-14 | Parts shall be makeable or bought in | Strip from stock 0.7 mm spring steel; rollers or pads bought in | D | MAN-1 | ✓ | STW review · signed off |
| C-15 | All the above shall hold with the 7C payload fitted | 2 kg on the lid | D | REQ-ROV-3.1 | **not evaluated** | Repeat C-1, C-2, C-5 and C-7 with the payload |

## 4. Key design values (50/50 split, Earth)
| Item | Value |
|---|---|
| Isolated mass | 3.91 kg (7A + 7B), no payload |
| Bow | 140 × 17 × 0.7 mm spring steel, simply supported, centre-loaded; 1.67 N/mm; static deflection 5.7 mm; free camber ≈ 16.7 mm |
| Corner coils | 4 at 35° lean, ≈ 0.78 N/mm axial |
| Modes | lowest ≈ 3.7 Hz (was 5.9 Hz with corners only); fore-aft stiffness 2134 N/m (was 5780) |
| Damping | ζ 0.04 assumed; damper not designed |

## 5. Open items before this can be adopted
1. Group: operating slope for C-5 (separate from the 45° stability case in C-6).
2. Model the coils at a shear ratio of 0.5. A realistic coil lowers horizontal stiffness further and makes sway worse.
3. Choose the low-friction contact for C-4: a roller or ball transfer on the bow crest.
4. Set the bow preload against Mars lift-off (C-7).
5. Bench-test one bow: rate, breakaway force, stick-slip on a shaker.
6. Run the payload case (C-15). The clearance-check crash with the payload has to be fixed first.
7. Design the stops for C-6. They are needed for every option, not just C.
