const raised = "studies/2026-11-28_raised_mount/";
const engine = "studies/2026-11-30_engine_v2/logs/";
const study = (title, file) => ({ title, path: raised + file });
const run = (title, file) => ({ title, path: engine + file });

export const metrics = [
  { key: "pitch14", label: "Pitch at 14 Hz", short: "Pitch · 14 Hz", limit: 1, places: 2 },
  { key: "pitch12", label: "Pitch at 12 Hz", short: "Pitch · 12 Hz", limit: 1, places: 2 },
  { key: "translation", label: "Translation at 14 Hz", short: "Translation · 14 Hz", limit: .30, places: 3 },
  { key: "gap", label: "Nominal clearance", short: "Nominal clearance", limit: 1, places: 2, unit: "mm" },
];

export const statuses = {
  reference: { label: "Reference", tone: "mint" },
  validated: { label: "Model verified", tone: "blue" },
  blocked: { label: "Fit blocked", tone: "amber" },
  screening: { label: "Screening", tone: "violet" },
  proposed: { label: "Proposed", tone: "gray" },
};

export const initial = [
  {
    id: "integration", name: "Integration 01", parent: "", type: "Main design", ref: "main",
    status: "reference", color: "mint", date: "2026-11-26", cad: "Fusion v8 · reference export",
    summary: "The original integrated 7A enclosure and 7B thermal package. This frozen reference preserves the geometry used for the first isolation study.",
    next: "Use the v8 export for historical comparisons. The v9 export reported zero clearance and was excluded.",
    parameters: [["Layout", "Four chamfered corner mounts"], ["Damping ratio", "0.08"], ["Axial / shear spring rate", "1488 / 1787 N/m"], ["Modeled moving mass", "3.91 kg"]],
    values: { pitch14: [1.03, 1.35], translation: [.252, .300], gap: [4.17, 4.14] },
    links: [study("Fusion export metadata", "cad_v8/geometry.json"), study("MATLAB damping study", "logs/v8_staged.log")],
  },
  {
    id: "raised-mount", name: "Raised-mount fork", parent: "integration", type: "Option A", ref: "",
    status: "validated", color: "blue", date: "2026-11-28", cad: "Fusion v2 · analysis export",
    summary: "The raised-mount baseline meets the crossbar protrusion requirement. Corner springs still amplify front-to-back rocking near the rover’s driving frequencies.",
    next: "Confirm how much 12–14 Hz pitch 7B and 7C can tolerate. Validate the real coil and damper with measured chassis motion.",
    parameters: [["Mount position", "±135.6 mm fore-aft"], ["Spring lean", "35°"], ["Axial / shear spring rate", "1568 / 1884 N/m"], ["Damping ratio", "0.04"], ["Bracket protrusion", "4.50 mm below crossbar"]],
    values: { pitch14: [1.2306, 1.6238], pitch12: [2.7919, 4.4538], translation: [.253, .300], gap: [2.10, 3.32] },
    links: [study("Fusion export metadata", "cad_fork_iso/geometry.json"), study("MATLAB staged result", "logs/forkiso_staged.log"), run("Pitch frequency cross-check", "linear_crosscheck.log")],
  },
  {
    id: "option-b", name: "Inboard spring pockets", parent: "raised-mount", type: "Option B", ref: "",
    status: "blocked", color: "amber", date: "2026-11-30", cad: "Fusion v1 · exported unsaved edits",
    summary: "Square corners and a pair of inboard springs at each end reduce 14 Hz pitch. The +Z pockets interfere with the 7B valve and evaporator.",
    next: "Agree which +Z parts, mounts and lines can move with 7B. At the example 0.71 mm allowance the Earth gap drops to 0.77 mm against a 1 mm requirement.",
    parameters: [["Mount position", "±107.5 mm fore-aft"], ["Spring lean", "35°"], ["Axial / shear spring rate", "1572 / 1889 N/m"], ["Damping ratio", "0.06"], ["Sealed volume", "1280.4 cm³ · 25.4 cm³ below A"], ["7B overlap volumes", "Valve 5.84 cm³ · evaporator 4.64 cm³"]],
    values: { pitch14: [.5366, .6493], pitch12: [.8887, 1.1311], translation: [.257, .300], gap: [1.48, 2.42] },
    links: [study("Fusion export metadata", "cad_optb/geometry.json"), study("MATLAB staged result", "logs/optb_staged.log"), study("Forward comparison", "logs/optb_forward.log"), {title: "CAD handover", path: "HANDOVER_2026-11-30_optionB_engine_v2.md"}],
  },
  {
    id: "option-c", name: "Sliding bow springs", parent: "raised-mount", type: "Option C", ref: "",
    status: "blocked", color: "violet", date: "2026-11-30", cad: "Fusion v1 · exported unsaved edits",
    summary: "Two inboard bows share preload with the corner springs and reduce 14 Hz pitch. The 140 mm bow fouls the crossbar shoulder at full drop.",
    next: "Check a shorter bow in CAD and bench-test stiffness and contact friction. Run this layout’s 45° slope and payload cases.",
    parameters: [["Bow span", "140 mm"], ["Stiffness per bow", "1672 N/m"], ["Shoulder interference", "0.13 mm at full drop"], ["Damping ratio", "0.04"], ["Mars contact force in chirp", "Minimum 2.96 / 2.73 N"]],
    values: { pitch14: [.6501, .7403], pitch12: [1.1314, 1.3524], translation: [.274, .294], gap: [2.94, 4.01] },
    links: [study("Fusion export metadata", "cad_optc/geometry.json"), run("Shared-preload model", "optc_springs.log"), run("Nonlinear contact study", "optc_contact.log"), study("Option C specification", "OptionC_PDS.md")],
  },
  {
    id: "split-layout", name: "Asymmetric pockets", parent: "option-b", type: "Option B variant", ref: "",
    status: "screening", color: "rose", date: "2026-11-30", cad: "Combined CAD pending · frequency screen",
    summary: "Keep the +Z chamfered mounts to preserve the thermal layout. Move only the −Z pair inboard. The model was retuned using two alternative mass models.",
    next: "Build and export a combined shell if 7B needs the +Z interfaces to stay. Check the complete travel envelope and nominal clearance.",
    parameters: [["+Z mount position", "Fork chamfers · +135.6 mm"], ["−Z mount position", "Inboard pockets · −107.5 mm"], ["Axial / shear spring rate", "1489–1505 / 1788–1807 N/m"], ["Damping ratio", "0.06"]],
    values: { pitch14: ["0.70–0.71", "0.89–0.90"], pitch12: ["1.23–1.25", "1.71–1.74"], translation: ["≈0.260", .300] },
    links: [study("MATLAB frequency screen", "logs/asymmetric_screen.log"), study("Reproduce the study", "runAsymmetricScreen.m")],
  },
  {
    id: "payload", name: "2 kg payload design", parent: "raised-mount", type: "7C study", ref: "",
    status: "validated", color: "teal", date: "2026-11-30", cad: "Raised-mount export · payload mass model",
    summary: "The same enclosure with a 2 kg inertial payload. The original spring settings leave 0.02 mm Earth clearance. A dedicated spring design clears the nominal gate.",
    next: "Check the physical 7C envelope, mount and centre of gravity in CAD. The model represents the added payload by mass and inertia.",
    parameters: [["Payload mass", "2.00 kg"], ["Damping ratio", "0.08"], ["Axial / shear spring rate", "2975 / 1614 N/m"], ["Earth static sag", "2.19 mm with dedicated springs"]],
    values: { pitch14: [.598, .831], translation: [.240, .300], gap: [1.66, 4.24] },
    links: [run("MATLAB payload inverse design", "fork_payload.log"), study("Base CAD export metadata", "cad_fork_iso/geometry.json")],
  },
];

export const projectLinks = [
  { title: "Status log", path: "STATUS_LOG.md" },
  study("Supergroup review", "supergroup_evaluation.html"),
];
