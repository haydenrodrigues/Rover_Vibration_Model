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
% axis 0 = all axes (worst translation at the sensor), 1..3 = x,y,z, 4..6 = rx,ry,rz
in.excitations = [10 1.00 0
                  14 0.30 0
                  25 1.00 0];                 % 7A PDS targets. Axis assignment PLACEHOLDER until measured data
in.margin = 0.8;                              % design f_n = margin x governing ceiling
% 'ceilings': every loaded mode below margin x ceiling AND T on target (1-DOF rule, conservative).
% 'transmissibility': T at the sensor on target only (the PDS requirement itself).
in.isolationCriterion = 'ceilings';
in.participation = 0.10;                      % an axis-specific excitation loads a mode whose modal energy share on that axis is at least this

%% 3. Travel / clearance budget (hard gates)
in.minGap = 1e-3;                             % m, ROV-2
% 'mesh': exact separation of the posed moving and fixed CAD meshes (direction-aware).
% 'screen': old conservative bound, reference gap minus the largest displacement in any direction.
in.clearanceMethod = 'mesh';
in.travelBudget = 10e-3;                      % m, PLACEHOLDER: allowed dynamic compression or rebound from the loaded length
in.maxRotationDeg = 5;                        % small-angle validity
in.springReserve = 1e-3;                      % m, coil clearance reserve for spring sizing

%% 4. Mounts
in.solveStiffness = true;                     % true: solve stiffness (inverse). false: analyse in.mounts (forward)
in.mounts.axialK = 2600;                      % N/m per mount, scalar or 4x1 (forward mode)
in.mounts.shearK = 2200;                      % N/m per mount per transverse direction (forward mode)
in.damping.mode = 'ratio';                    % 'ratio': C from zeta and current stiffness. 'absolute': use axialC/shearC
in.solveDamping = true;                       % true: damping ratio is a design output, chosen from zetaGrid (needs solveStiffness)
in.damping.zetaGrid = [0.02 0.04 0.06 0.08 0.10 0.13 0.16 0.20 0.25 0.30 0.40]; % candidates. Reference: 9A spring + PE-foam damper measured 0.213 (hammer test)
in.damping.zeta = 0.10;                       % used only when solveDamping = false (PLACEHOLDER then)
in.damping.axialC = 25;                       % N s/m per mount ('absolute' mode)
in.damping.shearC = 10;                       % N s/m per mount per transverse direction ('absolute' mode)
in.preload = 'auto';                          % 'auto': equilibrium at preloadGravity sits at the CAD datum. Or a number (m) of precompression at the datum
in.preloadGravity = [];                       % m/s^2. [] = first gravity case. A value between Earth and Mars splits the sag shift either side of the datum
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
in.inputBandwidthHz = 30;                     % raise for faster measured inputs
in.sensor = [];                               % [] = CAD lid accelerometer point
in.freqGrid = linspace(0.5,40,400);           % Hz, transmissibility plot
end
