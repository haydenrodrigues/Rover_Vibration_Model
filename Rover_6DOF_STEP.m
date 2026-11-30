function design = Rover_6DOF_STEP(varargin)
% 7A enclosure isolator design: console front-end for computeDesign.
%   d = Rover_6DOF_STEP;                 defaults: solve stiffness, report, figures, animation
%   d = Rover_6DOF_STEP(in);             in = defaultInputs, then edit fields
%   d = Rover_6DOF_STEP(in,false);       no figures
%   d = Rover_6DOF_STEP(false,addedBodies,chassisMotion)   previous call signature
%
% The engine (computeDesign) holds no UI code. Plot helpers take an axes handle,
% so a GUI can draw the same views into its own panels.
[in,show] = parseArgs(varargin{:});
design = computeDesign(in);
printDesignReport(design);
if show
    fig = figure('Color','w','Name','7A isolator design','Position',[60 80 1400 760]);
    tl = tiledlayout(fig,2,3,'TileSpacing','compact','Padding','compact');
    plotTransmissibility(nexttile(tl,[1 3]),design);
    plotModes(nexttile(tl),design);
    plotFeasibilityWindow(nexttile(tl),design);
    plotDesignSpace(nexttile(tl),design);
    anim = figure('Color','w','Name','STEP assembly response');
    animateResponse(axes(anim),design,1);
end
end

function [in,show] = parseArgs(varargin)
in = struct();
show = true;
if nargin >= 1 && isstruct(varargin{1})
    in = varargin{1};
    if nargin >= 2, show = logical(varargin{2}); end
    return
end
if nargin >= 1 && ~isempty(varargin{1}), show = logical(varargin{1}); end
if nargin >= 2 && ~isempty(varargin{2}), in.addedBodies = varargin{2}; end
if nargin >= 3 && ~isempty(varargin{3}), in.chassisMotion = varargin{3}; end
end
