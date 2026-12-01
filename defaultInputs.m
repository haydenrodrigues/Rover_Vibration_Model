function in = defaultInputs()
% Spec block for computeDesign. These are the design inputs. Stiffness is an
% output when in.solveStiffness is true; damping ratio too when in.solveDamping is true.
% Every value tagged PLACEHOLDER must be confirmed before results go in the report.
%
%   in = defaultInputs;  in.excitations(2,2) = 0.25;  d = Rover_6DOF_STEP(in);

here = fileparts(mfilename('fullpath'));
% Geometry comes live from Fusion: the RoverVibrationLink add-in re-exports the
% assembly to cad_live/ every time it is saved (see fusion_link/README.md).
% Point this at a .mat to use a frozen snapshot instead.
in.geometryFile = fullfile(here,'cad_live');
in.fusionVersion = [];        % or struct('branch','option-b','number',2) from roverFusionHistory
in.cadModel = '';              % optional catalog ID from roverCadModels; takes precedence over geometryFile
in.snapshotFile = fullfile(here,'Rover_STEP_geometry.mat');  % fallback if cad_live/ is empty
in.includeAttached = true;    % include assemblies rigidly joined to BOX_MOVING in Fusion (7B package)

%% 1. Mass properties (CAD geometry x density)
% PDS: folded aluminium shell. 6082-T6 = 2700, 5052-H32 = 2680 kg/m^3.
in.density.default = 2700;                    % kg/m^3, confirm alloy from the BOM
in.density.gasket  = 1100;                    % kg/m^3, PLACEHOLDER seal density
in.density.groups  = {'UPPER_SEATS_PINS',7850}; % {group, rho, ...}. Steel seats and pins: PLACEHOLDER, confirm from BOM
% Rigid cuboid payloads, one row each, SI, installation frame:
% [mass, cgX, cgY, cgZ, sizeX, sizeY, sizeZ]
in.addedBodies = zeros(0,7);

%% 2. Characteristic excitations: one row each
% [f_exc (Hz), T_target (-), axis]
% axis 0 = all axes (worst translation at the sensor, and with gateRotationInput the
% sensor response to chassis roll/pitch/yaw too), 1..3 = x,y,z, 4..6 = rx,ry,rz
in.excitations = [10 1.00 0
                  14 0.30 0
                  25 1.00 0];                 % 7A PDS targets. Axis assignment PLACEHOLDER until measured data
in.margin = 0.8;                              % design f_n = margin x governing ceiling
% 'transmissibility': T at the sensor on target only (the PDS requirement itself).
% 'ceilings': every loaded mode below margin x ceiling AND T on target (1-DOF rule,
% conservative). With the current CAD no stiffness meets it at any zeta, so it is
% not the default.
in.isolationCriterion = 'transmissibility';
% Chassis rotation inputs act about the simulation-frame origin. true: an all-axes
% excitation (axis 0) also gates body rotation per chassis rotation (roll, pitch, yaw)
% against the same T target. false: reported, with a provisional note when it exceeds
% the target. Whether the PDS T applies to rotation is a requirements decision.
in.gateRotationInput = false;
in.participation = 0.10;                      % an axis-specific excitation loads a mode whose modal energy share on that axis is at least this

%% 3. Travel / clearance budget (hard gates)
in.minGap = 1e-3;                             % m, ROV-2
% 'mesh': exact separation of the posed moving and fixed CAD meshes (direction-aware).
% 'screen': old conservative bound, reference gap minus the largest displacement in any direction.
in.clearanceMethod = 'mesh';
in.travelBudget = 10e-3;                      % m, PLACEHOLDER: allowed dynamic compression or rebound from the loaded length
in.maxRotationDeg = 5;                        % small-angle validity
in.springReserve = 1e-3;                      % m, coil clearance reserve for spring sizing
% Coil realisability gate ([] = not checked). Free and solid length (m) of the coil;
% mean coil diameter (m) for buckling; endAlpha 0.5 both ends squared and ground on
% flat plates, 0.707 one end pivoted, 1 both pivoted (Shigley table 10-2).
in.spring = struct('freeLength',[],'solidLength',[],'meanDiameter',[],'endAlpha',0.5, ...
    'E',207e9,'G',79.3e9);

%% 4. Mounts
in.solveStiffness = true;                     % true: solve stiffness (inverse). false: analyse in.mounts (forward)
in.mounts.axialK = 2600;                      % N/m per mount, scalar or 4x1 (forward mode)
in.mounts.shearK = 2200;                      % N/m per mount per transverse direction (forward mode)
% What shearK means. 'guide': a separate guide element; the compressed pin-ended
% coil adds its own -F/L lateral softening. 'inSitu': shearK is measured on the
% loaded coil in place (already includes the softening, so it is not added again).
in.mounts.shearKBasis = 'guide';
in.damping.mode = 'ratio';                    % 'ratio': C from zeta and current stiffness. 'absolute': use axialC/shearC
% 'viscous' (force ~ velocity) or 'hysteretic' (loss factor eta = 2 zeta, force ~ displacement
% in quadrature; closer to a PE-foam damper). The time response uses an equivalent viscous rate.
in.damping.model = 'viscous';
% 'bounce': zeta is the modal ratio of the bounce mode at the preload gravity (what the
% hammer test measures). 'mount': each mount as an SDOF with a quarter of the mass (old).
in.damping.ratioReference = 'bounce';
in.solveDamping = true;                       % true: damping ratio is a design output, chosen from zetaGrid (needs solveStiffness)
in.damping.zetaGrid = [0.02 0.04 0.06 0.08 0.10 0.13 0.16 0.20 0.25 0.30 0.40]; % candidates. Reference: 9A spring + PE-foam damper measured 0.213 (hammer test)
in.damping.zeta = 0.10;                       % used only when solveDamping = false (PLACEHOLDER then)
in.damping.axialC = 25;                       % N s/m per mount ('absolute' mode)
in.damping.shearC = 10;                       % N s/m per mount per transverse direction ('absolute' mode)
in.preload = 'auto';                          % 'auto': equilibrium at preloadGravity sits at the CAD datum. Or a number (m) of precompression at the datum
in.preloadGravity = [];                       % m/s^2. [] = first gravity case. A value between Earth and Mars splits the sag shift either side of the datum
% Which weight the auto preload is set for. 'all': box + addedBodies (springs re-set for
% the payload, no extra sag). 'box': the empty box, so an added payload sags the springs.
in.preloadBasis = 'all';
in.ratioRange = [0.05 10];                    % search range for shearK/axialK
in.findWindow = true;                         % also locate the soft end of the feasibility window (time-domain bisection)

%% 5. Gravity cases (the first case sets the 'auto' preload)
in.caseNames = {'Earth','Mars'};
in.gravity = [9.81 3.71];

%% 6. Chassis excitation for the time-domain travel/clearance check
% [] = synthetic six-axis chirp. PLACEHOLDER: replace with the measured 30 mm
% step-test motion, a handle @(t) returning [pose, rate] (6x2), zero at t = 0.
in.chassisMotion = [];
in.duration = 18;                             % s
in.chirpHz = [0.5 30];                        % synthetic chirp band
% With the synthetic input, also apply steady resonance dwells (same amplitudes, worst
% phasing) for the travel, seating, rotation and clearance gates. A fast chirp never
% reaches steady state at lightly damped modes and under-predicts stroke 2-5x.
in.steadyStateDwell = true;
in.inputBandwidthHz = 30;                     % raise for faster measured inputs
in.sensor = [];                               % [] = CAD lid accelerometer point
in.freqGrid = linspace(0.5,40,400);           % Hz, transmissibility plot

%% 7. Extra load paths (all off by default). SI units, sim frame (x fore-aft, y lateral, z up), CAD datum.
% Linear springs/dampers in parallel with the mounts (leaves, inboard coils), one row each:
% [x y z kx ky kz cx cy cz], optionally [... f0x f0y f0z] = force on the box at the datum.
% Without f0 and with preload = 'auto', mounts and extra springs share the weight in
% proportion to their stiffness.
in.extraSprings = zeros(0,9);
% Compliant bump-stops: struct array with fields
%   pos (3, point on the box), dir (3, direction of box motion that closes the gap),
%   gap (m, at the CAD datum), k (N/m), c (N s/m, while engaged), name.
in.stops = [];
% Sliding contacts (Option C bow crests on the crossbars): struct array with fields
%   pos (3), normal (3, direction the contact pushes the box), kn (N/m), cn (N s/m),
%   preload ('auto' or N at the datum), mu (Coulomb), kt (N/m presliding stiffness), name.
% Normal force is one-sided (lift-off); friction uses the Dahl model.
in.contacts = [];
in.contactLinearization = 'slip';             % modes / frequency-domain T: 'slip' (ideal sliding) or 'stick'

%% 8. Static slopes (REQ-ROV-10) and nonlinear sine dwell
in.slopes = zeros(0,2);                       % [rollDeg pitchDeg] rows, e.g. [10 0; 0 10; 45 0]; adds a 'slope' gate
in.slopeMinGap = 0;                           % m, gap the box must keep at each slope (0: no hard contact)
% Sine dwell: struct with freqHz, accel (m/s^2 amplitudes), axes (1..3), optional cycles / keepCycles.
in.sineDwell = [];

%% 9. Clearance allowance and solver guards
% Taken off every measured gap before the clearance gate (the mesh check is nominal rigid CAD).
in.clearanceAllowance = struct('fabrication',0,'deflection',0, ...
    'alpha',23e-6,'deltaT',0,'length',0.15); % thermal: alpha*deltaT*length (aluminium box, half-length)
in.meshTravelCap = 15e-3;                     % m: larger sampled travel falls back to the screen bound (see meshClearance)
in.progressFcn = [];                          % e.g. @(s) fprintf('%s\n',s): progress messages from long solves

% Local, untracked overrides (geometry, extra springs ...) for the app or a study:
% put a function in = localInputs(in) on the path. See README.
if exist('localInputs','file') == 2
    in = localInputs(in);
end
end
