% Re-run every case in this study. Run make_variants.py first (python3 make_variants.py).
% Uses the patched computeDesign in model/ (adds optional in.extraSprings), so run from this folder.
addpath(fullfile(fileparts(mfilename('fullpath')),'model'));
try, runStudy, catch e, disp(e.message), end   % A-F: chamfer vs vertical, leaf springs
try, runShear, catch e, disp(e.message), end   % chamfer vs vertical at coil shear ratio 0.5/0.3/0.1
for r = [1.2 0.5], for a = [0 10 20 30 35 40 50 60 70], try, runAngle(a, r); catch e, fprintf('CRASH ang %d ratio %.1f: %s\n', a, r, e.message); end, end, end
for r = [1.2 0.5], for g = {'cad_chamfer','cad_x100','cad_x80'}, for p = [0 1], try, runLayout(g{1}, p, r); catch e, fprintf('CRASH %s payload %d ratio %.1f: %s\n', g{1}, p, r, e.message); end, end, end, end
