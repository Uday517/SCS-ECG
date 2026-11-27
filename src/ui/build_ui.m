function fig = build_ui(cfg)
%BUILD_UI Placeholder for the role-based monitor interface (FR-12).
%   TODO (owner: UI): implement the screen regions of Design Specification
%   section 9 - banner, waveform, HR, status line, alarm list, controls,
%   physician / nurse / paramedic / patient / relative views.
%
%   Keep the UI programmatic (uifigure + uiaxes) rather than a binary
%   .mlapp file, so that it can be reviewed and merged like code.

if nargin < 1 || isempty(cfg), cfg = config(); end %#ok<NASGU>

fig = uifigure('Name', 'ECG Monitor (placeholder)', 'Position', [100 100 900 500]);
uilabel(fig, 'Text', 'SIMULATION - NOT FOR CLINICAL USE', ...
    'Position', [20 460 420 22], 'FontWeight', 'bold');
uilabel(fig, 'Text', 'Waveform / HR / alarms: see Design Specification section 9', ...
    'Position', [20 430 600 22]);
end
