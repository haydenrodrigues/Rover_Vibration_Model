# Implementation plan: IsolatorDesigner (Tier 2 GUI)

**Architecture:** UIFigure app. **Serialization:** App Designer `.mlapp` (as the brief specifies). **Layout:** Explorer: inputs in a left sidebar, results on the right, with a fixed verdict strip above the result tabs.

## Structure

- **Left sidebar (380 px, scrolls)**, "Design inputs":
  - Excitation table `[f_exc, T target, axis]` with Add/Remove row buttons.
  - Added-body table `[m, cgX, cgY, cgZ, sX, sY, sZ]` with Add/Remove buttons.
  - Form fields:
    - isolation criterion, margin, min clearance, travel budget, max rotation, shell density;
    - gravity cases (Earth + Mars / Earth / Mars);
    - Solve stiffness and Solve damping checkboxes, with fixed axialK/shearK/ζ fields that are enabled only in forward mode;
    - Find window checkbox;
    - Load geometry (.mat).
  - Run / Cancel / Export buttons and a status line.
- **Verdict strip (right, top)**:
  - an overall PASS/FAIL lamp;
  - a summary: stiffness per mount, solved ζ and damper c, governing f_n, mass, sag, window;
  - six gate lamps: isolation, stable modes, seated, clearance, rotation, travel.
- **Result tabs (right, below)**:
  - Transmissibility (`plotTransmissibility`).
  - Modes: a table with cells coloured against their ceiling, plus `plotModes`.
  - Travel & clearance: bars for sag, stroke, rebound, gap and rotation against their limits; a bar turns red on violation.
  - Feasibility: `plotFeasibilityWindow` and the ζ–k design space (`plotDesignSpace`).
  - Animation: a case selector and Play/Stop buttons (`animateResponse` into a uiaxes).
  - Report: the full console report (`printDesignReport` via `evalc`).

## Key behaviours

- **Run** collects the inputs into a `defaultInputs` struct and starts `computeDesign` as a background task, so the UI stays responsive for the ~35 s solve and Cancel works. When it completes, every panel refreshes.
- **Export** writes the report (.txt), the design (.mat) and PNGs of each plot into a chosen folder (default `exports/`).
- The engine is untouched apart from two small changes:
  - the report moved to `printDesignReport.m`;
  - `animateResponse` takes an optional stop handle.

## References used

| Reference | Role |
| --- | --- |
| `app-designer/agent-guide-shared.md`, `agent-guide-mlapp.md` | Verbs, build order, save/finalize |
| `background-tasks.md`, `app-designer/background-tasks.md` | `addBackgroundTask` for the design solve |

## Files

`IsolatorDesigner.mlapp` (new), `printDesignReport.m` (split from `Rover_6DOF_STEP.m`), `animateResponse.m` (stop hook).
