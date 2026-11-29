function mdl = build_SCR_Bridge_Test()
%BUILD_SCR_BRIDGE_TEST  Programmatically build SCR_Bridge_Test.slx (Model A)
%
%   Standalone physical single-phase fully-controlled four-SCR bridge
%   (Simscape Electrical, Thyristor (Piecewise Linear) blocks) supplied
%   from 230 V / 50 Hz and feeding a series R-L load (5 ohm, 0.5 H).
%   The firing angle is the workspace variable alpha_test (deg).

projDir = fileparts(mfilename('fullpath'));
addpath(projDir);
evalin('base', 'init_AVR_parameters');
L = avr_lib();  L.loadLibs();

mdl = 'SCR_Bridge_Test';
if bdIsLoaded(mdl), close_system(mdl, 0); end
f = fullfile(projDir, [mdl '.slx']);
if exist(f, 'file'), delete(f); end
new_system(mdl);

% ------------------------------------------------------------ subsystems
gate = L.newsub(mdl, 'SCR_Gate_Pulse_Generator', [200 80 360 260], 'lightBlue');
generate_SCR_gate_pulses(gate);
br = L.newsub(mdl, 'Four_SCR_Full_Bridge_Rectifier', [470 80 650 300], 'orange');
avr_add_scr_bridge(br, true);

L.add(mdl, 'simulink/Sources/Constant', 'Firing_Angle_alpha_deg', [40 95 130 125], 'Value','alpha_test');

% ------------------------------------------------------------ R-L load
L.add(mdl, L.res, 'R_load', [760 60 800 100], 'R','R_test');
L.add(mdl, L.ind, 'L_load', [860 160 900 220], 'l','L_test', 'i_L_specify','on', ...
      'i_L_priority','High', 'i_L','0', 'Orientation','down');

% ------------------------------------------------------------ wiring
add_line(mdl, 'Firing_Angle_alpha_deg/1', 'SCR_Gate_Pulse_Generator/1', 'autorouting','smart');
for k = 1:4
    add_line(mdl, sprintf('SCR_Gate_Pulse_Generator/%d',k), sprintf('Four_SCR_Full_Bridge_Rectifier/%d',k), 'autorouting','smart');
end
add_line(mdl, 'Four_SCR_Full_Bridge_Rectifier/1', 'SCR_Gate_Pulse_Generator/2', 'autorouting','smart'); % sync
L.wire(mdl, L.sp(br,'DC+'), L.ph([mdl '/R_load'],'res','p'));
L.wire(mdl, L.ph([mdl '/R_load'],'res','n'), L.ph([mdl '/L_load'],'ind','p'));
L.wire(mdl, L.ph([mdl '/L_load'],'ind','n'), L.sp(br,'DC-'));

% ------------------------------------------------------------ monitoring
mon = L.newsub(mdl, 'Output_Monitoring', [470 380 650 480], 'yellow');
L.add(mon, 'simulink/Sources/In1', 'v_ac', [30 40 60 54]);
L.add(mon, 'simulink/Sources/In1', 'v_dc', [30 120 60 134], 'Port','2');
L.add(mon, 'simulink/Sources/In1', 'i_dc', [30 200 60 214], 'Port','3');
L.add(mon, 'simulink/Signal Routing/From', 'From_gates', [20 280 80 300], 'GotoTag','gates');
addMovingAverage(mon, 'Vdc_avg_half_cycle', [140 150 230 190], '1/(2*f_sys)');
add_line(mon, 'v_dc/1', 'Vdc_avg_half_cycle/1', 'autorouting','smart');
tw = {'v_ac','log_vac'; 'v_dc','log_vdc'; 'i_dc','log_idc'; 'From_gates','log_gates'; 'Vdc_avg_half_cycle','log_vdcavg'};
for k = 1:size(tw,1)
    y = 30 + 70*(k-1);
    L.add(mon, 'simulink/Sinks/To Workspace', ['TW_' tw{k,2}], [420 y 500 y+25], ...
        'VariableName', tw{k,2}, 'SaveFormat','Structure With Time', 'SampleTime','-1');
    add_line(mon, [tw{k,1} '/1'], ['TW_' tw{k,2} '/1'], 'autorouting','smart');
end
addScope(mon, 'Scope_AC_and_Gates', [300 380 340 440], 2, {'v_ac','From_gates'}, ...
    {'AC supply voltage v_{AB} (V)','Gate commands G1..G4'});
addScope(mon, 'Scope_DC_Output', [300 470 340 550], 3, {'v_dc','Vdc_avg_half_cycle','i_dc'}, ...
    {'Rectifier output voltage v_{dc} (V)','Average V_{dc} (V)','Load current i_{dc} (A)'});
add_line(mdl, 'Four_SCR_Full_Bridge_Rectifier/1', 'Output_Monitoring/1', 'autorouting','smart');
add_line(mdl, 'Four_SCR_Full_Bridge_Rectifier/2', 'Output_Monitoring/2', 'autorouting','smart');
add_line(mdl, 'Four_SCR_Full_Bridge_Rectifier/3', 'Output_Monitoring/3', 'autorouting','smart');

% ------------------------------------------------------------ annotations
L.note(mdl, sprintf(['MODEL A - STANDALONE FOUR-SCR SINGLE-PHASE FULL-BRIDGE CONTROLLED RECTIFIER\n' ...
    '230 V / 50 Hz supply, R = 5 ohm, L = 0.5 H series load.  Firing angle = alpha_test (deg).\n' ...
    'Run run_rectifier_tests.m to sweep alpha and compare with Vdc = 0.9003 Vs cos(alpha).']), ...
    [40 -60 700 0], 'FontSize', 12);
L.note(mdl, sprintf(['>>  PLOT RESULTS  <<   (click here after the run,\n' ...
    'or type  show_AVR_results  in the Command Window)']), [700 440 1050 480], ...
    'FontSize', 12, 'ForegroundColor', 'blue', 'ClickFcn', 'show_AVR_results');
L.note(mdl, sprintf(['Physical (Simscape) connections: plain lines, no arrows.\n' ...
    'Simulink control/measurement signals: arrowed lines.']), [700 380 1050 420]);

% ------------------------------------------------------------ settings
set_param(mdl, 'StopTime','T_bridge', 'Solver','daessc', 'MaxStep','MaxStep_bridge', ...
    'RelTol','1e-4', 'ReturnWorkspaceOutputs','on', 'SignalLogging','off', ...
    'SaveOutput','off', 'SaveTime','off', 'SimscapeLogType','none');
set_param(mdl, 'PreLoadFcn', sprintf(['avr_dir__ = fileparts(which(''SCR_Bridge_Test''));\n' ...
    'if ~isempty(avr_dir__), addpath(avr_dir__); end\n' ...
    'if exist(''init_AVR_parameters'',''file''), init_AVR_parameters; end\nclear avr_dir__']));
set_param(mdl, 'InitFcn', 'if ~exist(''Vs_pk'',''var''), init_AVR_parameters; end');
set_param(mdl, 'Description', 'Model A: physical four-SCR single-phase fully-controlled bridge test (Simscape Electrical).');

save_system(mdl, f);
fprintf('Saved %s\n', f);
end

% =====================================================================
function addMovingAverage(sys, name, pos, Twin)
% y(t) = (1/T) * integral_{t-T}^{t} u dt   (running average over window T)
sub = [sys '/' name];
add_block('built-in/Subsystem', sub, 'Position', pos);
add_block('simulink/Sources/In1', [sub '/u'], 'Position', [20 50 50 64]);
add_block('simulink/Continuous/Integrator', [sub '/Int'], 'Position', [90 40 130 75]);
add_block('simulink/Continuous/Transport Delay', [sub '/Delay_T'], 'Position', [170 100 220 130], ...
    'DelayTime', Twin, 'InitialOutput','0', 'BufferSize','4096');
add_block('simulink/Math Operations/Sum', [sub '/Diff'], 'Position', [260 45 280 85], 'Inputs','+-');
add_block('simulink/Math Operations/Gain', [sub '/div_T'], 'Position', [310 50 350 80], 'Gain', ['1/(' Twin ')']);
add_block('simulink/Sinks/Out1', [sub '/y'], 'Position', [390 58 420 72]);
add_line(sub,'u/1','Int/1'); add_line(sub,'Int/1','Diff/1');
add_line(sub,'Int/1','Delay_T/1','autorouting','smart'); add_line(sub,'Delay_T/1','Diff/2','autorouting','smart');
add_line(sub,'Diff/1','div_T/1'); add_line(sub,'div_T/1','y/1');
end

function addScope(sys, name, pos, n, srcs, titles)
p = [sys '/' name];
add_block('simulink/Sinks/Scope', p, 'Position', pos, 'NumInputPorts', num2str(n));
for k = 1:n
    add_line(sys, [srcs{k} '/1'], sprintf('%s/%d', name, k), 'autorouting','smart');
end
try
    cfg = get_param(p, 'ScopeConfiguration');
    cfg.LayoutDimensions = [n 1];
    for k = 1:n
        cfg.ActiveDisplay = k; cfg.Title = titles{k}; cfg.ShowGrid = true;
    end
    cfg.ShowLegend = true;
    cfg.OpenAtSimulationStart = true;      % scope windows pop up when Run is pressed
catch err
    warning('Scope configuration not applied for %s: %s', name, err.message);
end
end
