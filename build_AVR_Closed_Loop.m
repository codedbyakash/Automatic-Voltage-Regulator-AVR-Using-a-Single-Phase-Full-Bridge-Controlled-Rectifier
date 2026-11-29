function mdl = build_AVR_Closed_Loop()
%BUILD_AVR_CLOSED_LOOP  Programmatically build AVR_Closed_Loop_Physical_Model.slx
%
%   Reference -> Comparator/PI -> Firing-angle controller -> SCR gate-pulse
%   generator -> physical four-SCR bridge -> rotor field circuit (fd+/fd-
%   electrical ports of a Simscape Electrical Synchronous Machine Round
%   Rotor) -> three-phase stator -> switchable R-L load + RMS voltage
%   sensing -> feedback to the comparator.
%
%   Technology: Simscape Electrical foundation blocks only (ee_lib, fl_lib,
%   nesl_utility).  Specialized Power Systems blocks are NOT used, so no
%   cross-technology interfaces are needed.

projDir = fileparts(mfilename('fullpath'));
addpath(projDir);
evalin('base', 'init_AVR_parameters');
L = avr_lib();  L.loadLibs();

mdl = 'AVR_Closed_Loop_Physical_Model';
if strcmp(mdl, 'AVR_Automatic_Voltage_Regulator'), error('Refusing to overwrite the original model.'); end
if bdIsLoaded(mdl), close_system(mdl, 0); end
fslx = fullfile(projDir, [mdl '.slx']);
if exist(fslx, 'file'), delete(fslx); end
new_system(mdl);

C.ctrl = 'lightBlue'; C.pe = 'orange'; C.mach = 'green'; C.load = '[1 0.85 0.7]'; C.meas = '[0.85 0.8 1]'; C.mon = 'yellow';

% =====================================================================
% 1. REFERENCE VOLTAGE
s = L.newsub(mdl, 'Reference_Voltage', [30 130 140 190], C.ctrl);
L.add(s,'simulink/Sources/Clock','Clock',[20 40 40 60]);
L.add(s,'simulink/Math Operations/Gain','div_Tsoft',[80 35 130 65],'Gain','1/T_softstart');
L.add(s,'simulink/Discontinuities/Saturation','ramp_0_to_1',[160 35 200 65],'UpperLimit','1','LowerLimit','0');
L.add(s,'simulink/Sources/Constant','Vref0',[160 100 220 120],'Value','Vref0');
L.add(s,'simulink/Math Operations/Product','soft_start',[250 40 280 110]);
L.add(s,'simulink/Sources/Step','Vref_step',[250 150 290 180],'Time','t_ref_step','Before','0','After','dVref');
L.add(s,'simulink/Math Operations/Sum','Vref_sum',[330 70 350 130],'Inputs','++');
L.add(s,'simulink/Sinks/Out1','Vref',[400 93 430 107]);
L.add(s,'simulink/Signal Routing/Goto','Goto_Vref',[400 140 460 160],'GotoTag','Vref','TagVisibility','global');
wl(s,{'Clock/1','div_Tsoft/1'; 'div_Tsoft/1','ramp_0_to_1/1'; 'ramp_0_to_1/1','soft_start/1'; 'Vref0/1','soft_start/2'; ...
      'soft_start/1','Vref_sum/1'; 'Vref_step/1','Vref_sum/2'; 'Vref_sum/1','Vref/1'; 'Vref_sum/1','Goto_Vref/1'});
L.note(s, sprintf('Vref(t) = Vref0*min(t/T_softstart,1) + dVref*step(t - t_ref_step)\nVref0 = 230.94 V phase-to-neutral RMS'), [20 200 420 240]);

% =====================================================================
% 2. VOLTAGE COMPARATOR AND PI CONTROLLER (clamping anti-windup)
s = L.newsub(mdl, 'Voltage_Comparator_PI_Controller', [200 120 340 200], C.ctrl);
L.add(s,'simulink/Sources/In1','Vref',[20 43 50 57]);
L.add(s,'simulink/Sources/In1','Vt_rms',[20 103 50 117],'Port','2');
L.add(s,'simulink/Math Operations/Sum','Comparator',[100 55 120 105],'Inputs','+-');
L.add(s,'simulink/Math Operations/Gain','per_unit',[160 65 210 95],'Gain','1/Vbase');
L.add(s,'simulink/Math Operations/Gain','Kp',[280 20 320 50],'Gain','Kp');
L.add(s,'simulink/Math Operations/Gain','Ki',[280 110 320 140],'Gain','Ki');
L.add(s,'simulink/Math Operations/Product','AntiWindup_gate',[360 105 390 150]);
L.add(s,'simulink/Continuous/Integrator','Integrator',[430 110 470 145],'InitialCondition','u0');
L.add(s,'simulink/Math Operations/Sum','PI_sum',[520 45 540 125],'Inputs','++');
L.add(s,'simulink/Discontinuities/Saturation','u_limits',[580 70 620 100],'UpperLimit','u_max','LowerLimit','u_min');
L.add(s,'simulink/Sinks/Out1','u',[680 78 710 92]);
L.add(s,'simulink/Logic and Bit Operations/Compare To Constant','u_above_max',[580 160 640 190],'relop','>','const','u_max');
L.add(s,'simulink/Logic and Bit Operations/Compare To Constant','u_below_min',[580 220 640 250],'relop','<','const','u_min');
L.add(s,'simulink/Logic and Bit Operations/Compare To Zero','e_pos',[160 160 210 190],'relop','>');
L.add(s,'simulink/Logic and Bit Operations/Compare To Zero','e_neg',[160 220 210 250],'relop','<');
L.add(s,'simulink/Logic and Bit Operations/Logical Operator','sat_hi_and_e_pos',[680 155 710 195],'Operator','AND');
L.add(s,'simulink/Logic and Bit Operations/Logical Operator','sat_lo_and_e_neg',[680 215 710 255],'Operator','AND');
L.add(s,'simulink/Logic and Bit Operations/Logical Operator','clamp',[740 185 770 225],'Operator','OR');
L.add(s,'simulink/Logic and Bit Operations/Logical Operator','integrate_enable',[800 190 830 220],'Operator','NOT');
L.add(s,'simulink/Signal Attributes/Data Type Conversion','en_double',[860 190 900 220],'OutDataTypeStr','double');
L.add(s,'simulink/Signal Routing/Goto','Goto_err',[160 10 220 30],'GotoTag','err','TagVisibility','global');
L.add(s,'simulink/Signal Routing/Goto','Goto_errpu',[240 70 250 90],'GotoTag','err_pu','TagVisibility','global','ShowName','off');
L.add(s,'simulink/Signal Routing/Goto','Goto_u',[680 110 740 130],'GotoTag','u','TagVisibility','global');
wl(s,{'Vref/1','Comparator/1'; 'Vt_rms/1','Comparator/2'; 'Comparator/1','per_unit/1'; 'Comparator/1','Goto_err/1'; ...
      'per_unit/1','Goto_errpu/1'; 'per_unit/1','Kp/1'; 'per_unit/1','Ki/1'; 'Ki/1','AntiWindup_gate/1'; ...
      'AntiWindup_gate/1','Integrator/1'; 'Kp/1','PI_sum/1'; 'Integrator/1','PI_sum/2'; 'PI_sum/1','u_limits/1'; ...
      'u_limits/1','u/1'; 'u_limits/1','Goto_u/1'; 'PI_sum/1','u_above_max/1'; 'PI_sum/1','u_below_min/1'; ...
      'per_unit/1','e_pos/1'; 'per_unit/1','e_neg/1'; 'u_above_max/1','sat_hi_and_e_pos/1'; 'e_pos/1','sat_hi_and_e_pos/2'; ...
      'u_below_min/1','sat_lo_and_e_neg/1'; 'e_neg/1','sat_lo_and_e_neg/2'; 'sat_hi_and_e_pos/1','clamp/1'; ...
      'sat_lo_and_e_neg/1','clamp/2'; 'clamp/1','integrate_enable/1'; 'integrate_enable/1','en_double/1'; ...
      'en_double/1','AntiWindup_gate/2'});
L.note(s, sprintf(['e = Vref - Vt_rms (V),  e_pu = e / Vbase\n' ...
    'u = Kp*e_pu + Ki*integral(e_pu dt),  limited to [cos(85 deg), cos(5 deg)]\n' ...
    'Anti-windup (clamping): integration stops while u is saturated and\n' ...
    'the error would drive it further into saturation.\n' ...
    'Vt below Vref -> e > 0 -> u increases -> alpha decreases -> Vdc, If, Vt increase.']), [20 280 620 360]);

% =====================================================================
% 3. FIRING ANGLE CONTROLLER  alpha = acos(u)*180/pi, AVR_ON selector
s = L.newsub(mdl, 'Firing_Angle_Controller', [390 120 510 200], C.ctrl);
L.add(s,'simulink/Sources/In1','u',[20 63 50 77]);
L.add(s,'simulink/Discontinuities/Saturation','u_limits',[90 55 130 85],'UpperLimit','u_max','LowerLimit','u_min');
L.add(s,'simulink/Math Operations/Trigonometric Function','acos',[170 55 210 85],'Operator','acos');
L.add(s,'simulink/Math Operations/Gain','rad2deg',[250 55 290 85],'Gain','180/pi');
L.add(s,'simulink/Sources/Constant','AVR_ON',[250 110 300 130],'Value','AVR_ON');
L.add(s,'simulink/Sources/Constant','alpha_fixed',[250 160 300 180],'Value','alpha_fixed');
L.add(s,'simulink/Signal Routing/Switch','AVR_ON_switch',[350 60 390 180],'Criteria','u2 >= Threshold','Threshold','0.5');
L.add(s,'simulink/Discontinuities/Saturation','alpha_5_to_85',[430 105 470 135],'UpperLimit','alpha_max','LowerLimit','alpha_min');
L.add(s,'simulink/Sinks/Out1','alpha_deg',[520 113 550 127]);
L.add(s,'simulink/Signal Routing/Goto','Goto_alpha',[520 150 580 170],'GotoTag','alpha','TagVisibility','global');
wl(s,{'u/1','u_limits/1'; 'u_limits/1','acos/1'; 'acos/1','rad2deg/1'; 'rad2deg/1','AVR_ON_switch/1'; ...
      'AVR_ON/1','AVR_ON_switch/2'; 'alpha_fixed/1','AVR_ON_switch/3'; 'AVR_ON_switch/1','alpha_5_to_85/1'; ...
      'alpha_5_to_85/1','alpha_deg/1'; 'alpha_5_to_85/1','Goto_alpha/1'});
L.note(s, sprintf(['alpha = acos(u) x 180/pi   (Vdc,avg = 0.9 Vs cos(alpha) is then proportional to u)\n' ...
    'AVR_ON = 1 : closed loop (alpha from PI)      AVR_ON = 0 : fixed alpha = alpha_fixed\n' ...
    'Firing-angle range 5 ... 85 deg']), [20 200 560 250]);

% =====================================================================
% 4. SCR GATE PULSE GENERATOR
s = L.newsub(mdl, 'SCR_Gate_Pulse_Generator', [570 100 710 260], C.ctrl);
generate_SCR_gate_pulses(s);

% =====================================================================
% 5. FOUR-SCR FULL-BRIDGE RECTIFIER (with excitation supply + solver)
s = L.newsub(mdl, 'Four_SCR_Full_Bridge_Rectifier', [800 100 960 300], C.pe);
avr_add_scr_bridge(s, true);
set_param(s, 'Description', ['Separately-excited field supply: isolated 230 V / 50 Hz auxiliary ' ...
    'supply (1:1 isolation transformer assumed ideal) feeding a fully-controlled 4-SCR bridge.']);

% =====================================================================
% 6. ROTOR FIELD EXCITATION (field sensors; winding R and L are inside the machine)
s = L.newsub(mdl, 'Rotor_Field_Excitation', [1050 140 1170 260], C.pe);
L.add(s, L.cport, 'DC+', [20 40 50 60],  'Side','Left', 'Port','1');
L.add(s, L.cport, 'DC-', [20 200 50 220],'Side','Left', 'Port','2');
L.add(s, L.cport, 'F+',  [400 40 430 60], 'Side','Right','Port','3');
L.add(s, L.cport, 'F-',  [400 200 430 220],'Side','Right','Port','4');
L.add(s, L.isens, 'Field_Current_Sensor', [150 30 190 70]);
L.add(s, L.vsens, 'Field_Voltage_Sensor', [290 100 330 160]);
L.add(s, L.ps2s, 'PS2S_if', [150 100 190 120]);
L.add(s, L.ps2s, 'PS2S_vf', [350 170 390 190]);
L.add(s,'simulink/Signal Routing/Goto','Goto_ifd',[220 100 280 120],'GotoTag','ifd','TagVisibility','global');
L.add(s,'simulink/Signal Routing/Goto','Goto_vf',[420 170 480 190],'GotoTag','vf','TagVisibility','global');
b = @(n) [s '/' n];
L.wire(s, L.cp(b('DC+')), L.ph(b('Field_Current_Sensor'),'isens','p'));
L.wire(s, L.ph(b('Field_Current_Sensor'),'isens','n'), L.cp(b('F+')));
L.wire(s, L.ph(b('Field_Current_Sensor'),'isens','n'), L.ph(b('Field_Voltage_Sensor'),'vsens','p'));
L.wire(s, L.cp(b('DC-')), L.ph(b('Field_Voltage_Sensor'),'vsens','n'));
L.wire(s, L.ph(b('Field_Voltage_Sensor'),'vsens','n'), L.cp(b('F-')));
% Field discharge (protection) resistor across the rectifier output, on the
% rectifier side of the field-current sensor: gives the 62 H field
% inductance a path when the SCRs turn off (prevents L*di/dt over-voltage).
L.add(s, L.res, 'Field_Discharge_Resistor', [90 110 130 150], 'R','R_discharge', 'Orientation','down');
L.wire(s, L.ph(b('Field_Current_Sensor'),'isens','p'), L.ph(b('Field_Discharge_Resistor'),'res','p'));
L.wire(s, L.ph(b('Field_Voltage_Sensor'),'vsens','n'), L.ph(b('Field_Discharge_Resistor'),'res','n'));
L.wire(s, L.ph(b('Field_Current_Sensor'),'isens','I'), L.ph(b('PS2S_if'),'ps2s','in'));
L.wire(s, L.ph(b('Field_Voltage_Sensor'),'vsens','V'), L.ph(b('PS2S_vf'),'ps2s','in'));
wl(s,{'PS2S_if/1','Goto_ifd/1'; 'PS2S_vf/1','Goto_vf/1'});
L.note(s, sprintf(['Rectifier DC+ / DC- are wired (electrical conserving connection) to the\n' ...
    'machine field terminals fd+ / fd-.  The field winding resistance Rf and\n' ...
    'inductance Lf are part of the synchronous-machine model and are NOT\n' ...
    'modelled again here.  Added: field current/voltage sensors and a 1 kohm field\n' ...
    'discharge resistor (protection path for the inductive field when SCRs block).']), [20 250 470 330]);

% =====================================================================
% 7. PRIME MOVER (ideal speed-governed drive, 1500 rpm)
s = L.newsub(mdl, 'Prime_Mover_1500rpm', [1260 -20 1400 50], C.mach);
L.add(s,'simulink/Sources/Constant','Speed_ref_rad_s',[20 40 110 60],'Value','w_mech');
L.add(s, L.s2ps, 'S2PS_speed', [140 40 170 60], 'Unit','rad/s');
L.add(s, L.wsrc, 'Ideal_Speed_Source', [220 30 260 90]);
L.add(s, L.mref, 'Mech_Ref', [220 130 260 160]);
L.add(s, L.inertia, 'Shaft_Inertia', [320 100 360 130], 'inertia','SM_J', ...
      'w_specify','on','w_priority','High','w','w_mech','w_unit','rad/s');
L.add(s, L.cport, 'Shaft', [420 20 450 40], 'Side','Right','Port','1');
b = @(n) [s '/' n];
add_line(s,'Speed_ref_rad_s/1','S2PS_speed/1');
L.wire(s, L.ph(b('S2PS_speed'),'s2ps','out'), L.ph(b('Ideal_Speed_Source'),'wsrc','S'));
L.wire(s, L.ph(b('Ideal_Speed_Source'),'wsrc','C'), L.ph(b('Mech_Ref'),'mref','p'));
L.wire(s, L.ph(b('Ideal_Speed_Source'),'wsrc','R'), L.cp(b('Shaft')));
L.wire(s, L.ph(b('Ideal_Speed_Source'),'wsrc','R'), L.ph(b('Shaft_Inertia'),'inertia','p'));
L.note(s, sprintf(['Prime mover with an ideal speed governor: shaft held at\n' ...
    'w = 2*pi*1500/60 = 157.08 rad/s (4 poles -> 50 Hz).  Frequency control is\n' ...
    'therefore separate from (and not affected by) the AVR.']), [20 180 420 230]);

% =====================================================================
% 8. THREE-PHASE SYNCHRONOUS ALTERNATOR
s = L.newsub(mdl, 'Three_Phase_Synchronous_Alternator', [1260 110 1400 290], C.mach);
L.add(s, L.cport, 'F+',    [20 40 50 60],  'Side','Left','Port','1');
L.add(s, L.cport, 'F-',    [20 100 50 120],'Side','Left','Port','2');
L.add(s, L.cport, 'Shaft', [20 180 50 200],'Side','Left','Port','3');
L.add(s, L.cport, 'ABC',   [420 90 450 110],'Side','Right','Port','4');
L.add(s, L.sm, 'Synchronous_Machine_5kVA_400V_4pole', [180 50 280 190], ...
    'SRated','Sn','VRated','VLL_n','FRated','fn','nPolePairs','pole_pairs', ...
    'param_option','ee.enum.sm.parameterization.standard', ...
    'fieldCircuitParameterization_option','ee.enum.sm.fieldparameterization.current','baseIfd','SM_Ifd0', ...
    'Ra','SM_Ra','Xl','SM_Xl','Xd','SM_Xd','Xq','SM_Xq','X0','SM_X0', ...
    'Xdd','SM_Xdp','Xqd','SM_Xqp','Xddd','SM_Xdpp','Xqdd','SM_Xqpp', ...
    'd_option','ee.enum.circuit.open','Td0d','SM_Td0p','Td0dd','SM_Td0pp', ...
    'q_option','ee.enum.circuit.open','Tq0d','SM_Tq0p','Tq0dd','SM_Tq0pp', ...
    'saturation_option','ee.enum.saturation.exclude', ...
    'initialization_option','ee.enum.sm.initialization.mechanical');
smb = [s '/Synchronous_Machine_5kVA_400V_4pole'];
for v = {'pu_psid','pu_psiq','pu_psifd','pu_psi1d','pu_psi1q','pu_psi2q'}  % de-energised start
    set_param(smb, [v{1} '_specify'],'on', [v{1} '_priority'],'High', v{1},'0');
end
L.add(s, L.mref, 'Case_Ref', [180 240 220 270]);
L.add(s, L.eref, 'Neutral_GND', [330 230 360 260]);
L.add(s, L.psterm, 'pu_meas_unused', [330 30 360 50]);
L.wire(s, L.cp([s '/F+']), L.ph(smb,'sm','fdp'));
L.wire(s, L.cp([s '/F-']), L.ph(smb,'sm','fdn'));
L.wire(s, L.cp([s '/Shaft']), L.ph(smb,'sm','R'));
L.wire(s, L.ph(smb,'sm','C'), L.ph([s '/Case_Ref'],'mref','p'));
L.wire(s, L.ph(smb,'sm','abc'), L.cp([s '/ABC']));
L.wire(s, L.ph(smb,'sm','n'), L.ph([s '/Neutral_GND'],'eref','p'));
L.wire(s, L.ph(smb,'sm','pu'), L.ph([s '/pu_meas_unused'],'psterm','p'));
L.note(s, sprintf(['Simscape Electrical "Synchronous Machine Round Rotor" (standard parameters)\n' ...
    '5 kVA, 400 V L-L, 50 Hz, 4 poles, 1500 rpm, wye with grounded neutral.\n' ...
    'Field terminals fd+/fd- are electrical conserving ports driven by the SCR bridge.\n' ...
    'Ifd0 = 0.5 A gives rated open-circuit voltage; machine starts de-energised (zero flux).']), [20 300 520 370]);

% =====================================================================
% 9. THREE-PHASE LOAD (two switchable R-L banks)
s = L.newsub(mdl, 'Three_Phase_Load', [1520 110 1660 230], C.load);
L.add(s, L.cport, 'ABC', [20 90 50 110], 'Side','Left','Port','1');
L.add(s, L.cs3, 'Load_Current_Sensor', [100 80 140 120]);
L.add(s, L.pw3, 'Load_Power_Sensor', [200 80 240 140], 'f0','f_sys');
for k = 1:2
    y = 60 + 160*(k-1);
    L.add(s, L.brk3, sprintf('Breaker_Bank%d',k), [330 y 370 y+50], 'R_closed','Brk_Rclosed','G_open','Brk_Gopen','threshold','0.5');
    L.add(s, L.rlc3, sprintf('RL_Bank%d_50ohm_0p2H',k), [440 y 480 y+50], ...
        'component_structure','ee.enum.rlc.structure.SeriesRL','R','R_load','L','L_load');
    L.add(s, L.gn3, sprintf('Neutral%d',k), [530 y+10 560 y+40]);
    L.add(s,'simulink/Sources/Step', sprintf('Load%d_command',k), [200 y-40 240 y-10], ...
        'Time','t_load_step','Before',sprintf('load%d_init',k),'After',sprintf('load%d_final',k));
    % The Simscape Electrical Circuit Breaker OPENS when its control signal
    % exceeds the threshold (trip input) - verified in simulation - so the
    % close command (1 = closed) is converted to a trip signal 1 - cmd.
    L.add(s,'simulink/Sources/Constant', sprintf('One%d',k), [200 y-75 220 y-55], 'Value','1');
    L.add(s,'simulink/Math Operations/Sum', sprintf('Trip%d_eq_1_minus_cmd',k), [245 y-60 260 y-25], 'Inputs','+-');
    L.add(s, L.s2ps, sprintf('S2PS_brk%d',k), [280 y-40 305 y-10]);
    add_line(s, sprintf('One%d/1',k), sprintf('Trip%d_eq_1_minus_cmd/1',k), 'autorouting','smart');
    add_line(s, sprintf('Load%d_command/1',k), sprintf('Trip%d_eq_1_minus_cmd/2',k), 'autorouting','smart');
    add_line(s, sprintf('Trip%d_eq_1_minus_cmd/1',k), sprintf('S2PS_brk%d/1',k), 'autorouting','smart');
    bb = [s sprintf('/Breaker_Bank%d',k)];  rr = [s sprintf('/RL_Bank%d_50ohm_0p2H',k)];
    L.wire(s, L.ph([s sprintf('/S2PS_brk%d',k)],'s2ps','out'), L.ph(bb,'brk3','ctl'));
    L.wire(s, L.ph([s '/Load_Power_Sensor'],'pw3','b'), L.ph(bb,'brk3','a'));
    L.wire(s, L.ph(bb,'brk3','b'), L.ph(rr,'rlc3','a'));
    L.wire(s, L.ph(rr,'rlc3','b'), L.ph([s sprintf('/Neutral%d',k)],'gn3','p'));
end
L.wire(s, L.cp([s '/ABC']), L.ph([s '/Load_Current_Sensor'],'cs3','a'));
L.wire(s, L.ph([s '/Load_Current_Sensor'],'cs3','b'), L.ph([s '/Load_Power_Sensor'],'pw3','a'));
L.add(s, L.ps2s, 'PS2S_iabc', [100 160 140 180], 'VectorFormat','1-D array');
L.add(s, L.ps2s, 'PS2S_P', [100 220 140 240]);
L.add(s, L.ps2s, 'PS2S_Q', [100 260 140 280]);
L.wire(s, L.ph([s '/Load_Current_Sensor'],'cs3','I'), L.ph([s '/PS2S_iabc'],'ps2s','in'));
L.wire(s, L.ph([s '/Load_Power_Sensor'],'pw3','P'), L.ph([s '/PS2S_P'],'ps2s','in'));
L.wire(s, L.ph([s '/Load_Power_Sensor'],'pw3','Q'), L.ph([s '/PS2S_Q'],'ps2s','in'));
L.add(s,'simulink/Signal Routing/Goto','Goto_iabc',[170 160 230 180],'GotoTag','iabc','TagVisibility','global');
L.add(s,'simulink/Signal Routing/Goto','Goto_P',[170 220 230 240],'GotoTag','P_load','TagVisibility','global');
L.add(s,'simulink/Signal Routing/Goto','Goto_Q',[170 260 230 280],'GotoTag','Q_load','TagVisibility','global');
L.add(s,'simulink/Signal Routing/Mux','Mux_cmd',[620 20 625 60],'Inputs','2');
L.add(s,'simulink/Signal Routing/Goto','Goto_loadcmd',[650 30 720 50],'GotoTag','load_cmd','TagVisibility','global');
wl(s,{'PS2S_iabc/1','Goto_iabc/1'; 'PS2S_P/1','Goto_P/1'; 'PS2S_Q/1','Goto_Q/1'; ...
      'Load1_command/1','Mux_cmd/1'; 'Load2_command/1','Mux_cmd/2'; 'Mux_cmd/1','Goto_loadcmd/1'});
L.note(s, sprintf(['Balanced wye R-L load banks: R = 50 ohm, L = 0.2 H per phase each (~2 kVA, pf 0.62 lag\n' ...
    'at 400 V).  Breaker commands: 1 = closed (trip signal to the breaker = 1 - cmd).\n' ...
    'Bank switching changes the real stator\n' ...
    'current and therefore the machine terminal voltage (armature reaction + Xd drop).']), [20 360 620 420]);

% =====================================================================
% 10. RMS VOLTAGE SENSING (phase-to-neutral RMS)
s = L.newsub(mdl, 'RMS_Voltage_Sensing', [1260 380 1400 460], C.meas);
L.add(s, L.cport, 'ABC', [20 40 50 60], 'Side','Left','Port','1');
L.add(s, L.pvs3, 'Phase_Voltage_Sensor', [90 30 130 90]);
L.add(s, L.gn3, 'Sensor_Neutral', [100 130 130 160]);
L.add(s, L.ps2s, 'PS2S_vabc', [170 40 210 60], 'VectorFormat','1-D array');
L.add(s,'simulink/Math Operations/Math Function','square',[250 35 290 65],'Operator','square');
L.add(s,'simulink/Math Operations/Sum of Elements','sum_abc',[320 35 360 65]);
L.add(s,'simulink/Math Operations/Gain','div3',[390 35 430 65],'Gain','1/3');
L.add(s,'simulink/Math Operations/Sqrt','sqrt',[460 35 500 65]);
L.add(s,'simulink/Continuous/Transfer Fcn','Sensor_filter',[530 30 600 70],'Numerator','1','Denominator','[Tf_rms 1]');
L.add(s,'simulink/Sinks/Out1','Vt_rms',[650 43 680 57]);
L.add(s,'simulink/Signal Routing/Goto','Goto_vabc',[250 90 310 110],'GotoTag','vabc','TagVisibility','global');
L.add(s,'simulink/Signal Routing/Goto','Goto_Vt',[650 90 710 110],'GotoTag','Vt','TagVisibility','global');
L.wire(s, L.cp([s '/ABC']), L.ph([s '/Phase_Voltage_Sensor'],'pvs3','abc'));
L.wire(s, L.ph([s '/Phase_Voltage_Sensor'],'pvs3','ref'), L.ph([s '/Sensor_Neutral'],'gn3','p'));
L.wire(s, L.ph([s '/Phase_Voltage_Sensor'],'pvs3','V'), L.ph([s '/PS2S_vabc'],'ps2s','in'));
wl(s,{'PS2S_vabc/1','square/1'; 'square/1','sum_abc/1'; 'sum_abc/1','div3/1'; 'div3/1','sqrt/1'; ...
      'sqrt/1','Sensor_filter/1'; 'Sensor_filter/1','Vt_rms/1'; 'Sensor_filter/1','Goto_Vt/1'; 'PS2S_vabc/1','Goto_vabc/1'});
L.note(s, sprintf(['Vt_rms = sqrt((va^2 + vb^2 + vc^2)/3)  -> phase-to-neutral RMS (V)\n' ...
    '(exact and ripple-free for a balanced sinusoidal set), followed by a\n' ...
    'first-order transducer filter Tf_rms = 10 ms.  Same unit/convention as Vref.']), [20 180 560 240]);

% Controller blocks: zero-crossing detection OFF.  The continuous PI with
% clamping anti-windup otherwise chatters on the saturation boundary
% (thousands of bracketed events).  Exact event timing is only needed in
% the gate-pulse generator, which keeps zero-crossing detection ON.
zcOff = {'Reference_Voltage/ramp_0_to_1', ...
    'Voltage_Comparator_PI_Controller/u_limits','Voltage_Comparator_PI_Controller/u_above_max', ...
    'Voltage_Comparator_PI_Controller/u_below_min','Voltage_Comparator_PI_Controller/e_pos', ...
    'Voltage_Comparator_PI_Controller/e_neg','Firing_Angle_Controller/u_limits', ...
    'Firing_Angle_Controller/AVR_ON_switch','Firing_Angle_Controller/alpha_5_to_85'};
for k = 1:numel(zcOff), set_param([mdl '/' zcOff{k}], 'ZeroCross','off'); end

% =====================================================================
% TOP-LEVEL WIRING
wl(mdl,{'Reference_Voltage/1','Voltage_Comparator_PI_Controller/1'; ...
        'Voltage_Comparator_PI_Controller/1','Firing_Angle_Controller/1'; ...
        'Firing_Angle_Controller/1','SCR_Gate_Pulse_Generator/1'});
for k = 1:4
    add_line(mdl, sprintf('SCR_Gate_Pulse_Generator/%d',k), sprintf('Four_SCR_Full_Bridge_Rectifier/%d',k), 'autorouting','smart');
end
add_line(mdl, 'Four_SCR_Full_Bridge_Rectifier/1', 'SCR_Gate_Pulse_Generator/2', 'autorouting','smart');
add_line(mdl, 'RMS_Voltage_Sensing/1', 'Voltage_Comparator_PI_Controller/2', 'autorouting','smart');  % feedback
L.add(mdl,'simulink/Signal Routing/Goto','Goto_vac',[990 40 1040 60],'GotoTag','vac','TagVisibility','global');
L.add(mdl,'simulink/Signal Routing/Goto','Goto_vdc',[990 310 1040 330],'GotoTag','vdc','TagVisibility','global');
L.add(mdl,'simulink/Signal Routing/Goto','Goto_idc',[990 350 1040 370],'GotoTag','idc','TagVisibility','global');
wl(mdl,{'Four_SCR_Full_Bridge_Rectifier/1','Goto_vac/1'; 'Four_SCR_Full_Bridge_Rectifier/2','Goto_vdc/1'; ...
        'Four_SCR_Full_Bridge_Rectifier/3','Goto_idc/1'});
% physical connections
R = [mdl '/Four_SCR_Full_Bridge_Rectifier']; F = [mdl '/Rotor_Field_Excitation'];
A = [mdl '/Three_Phase_Synchronous_Alternator']; PM = [mdl '/Prime_Mover_1500rpm'];
LD = [mdl '/Three_Phase_Load']; RM = [mdl '/RMS_Voltage_Sensing'];
L.wire(mdl, L.sp(R,'DC+'), L.sp(F,'DC+'));
L.wire(mdl, L.sp(R,'DC-'), L.sp(F,'DC-'));
L.wire(mdl, L.sp(F,'F+'), L.sp(A,'F+'));
L.wire(mdl, L.sp(F,'F-'), L.sp(A,'F-'));
L.wire(mdl, L.sp(PM,'Shaft'), L.sp(A,'Shaft'));
L.wire(mdl, L.sp(A,'ABC'), L.sp(LD,'ABC'));
L.wire(mdl, L.sp(A,'ABC'), L.sp(RM,'ABC'));

% =====================================================================
% 11. OUTPUT MONITORING
s = L.newsub(mdl, 'Output_Monitoring', [570 400 730 500], C.mon);
tags = {'vac','log_vac'; 'gates','log_gates'; 'vdc','log_vdc'; 'idc','log_idc'; 'vf','log_vf'; ...
        'ifd','log_ifd'; 'vabc','log_vabc'; 'iabc','log_iabc'; 'P_load','log_P'; 'Q_load','log_Q'; ...
        'Vt','log_Vt'; 'Vref','log_Vref'; 'err','log_err'; 'err_pu','log_errpu'; 'u','log_u'; ...
        'alpha','log_alpha'; 'load_cmd','log_loadcmd'};
for k = 1:size(tags,1)
    y = 20 + 45*(k-1);
    L.add(s,'simulink/Signal Routing/From',['From_' tags{k,1}],[20 y 90 y+20],'GotoTag',tags{k,1});
    L.add(s,'simulink/Sinks/To Workspace',['TW_' tags{k,2}],[200 y 280 y+20], ...
        'VariableName',tags{k,2},'SaveFormat','Structure With Time','SampleTime','Ts_log');
    add_line(s, ['From_' tags{k,1} '/1'], ['TW_' tags{k,2} '/1']);
end
y = 20 + 45*size(tags,1);
addMovingAverage(s, 'Vdc_avg_half_cycle', [110 y 180 y+30], '1/(2*f_sys)');
add_line(s, 'From_vdc/1', 'Vdc_avg_half_cycle/1', 'autorouting','smart');
L.add(s,'simulink/Sinks/To Workspace','TW_log_vdcavg',[200 y 280 y+20], ...
    'VariableName','log_vdcavg','SaveFormat','Structure With Time','SampleTime','Ts_log');
add_line(s,'Vdc_avg_half_cycle/1','TW_log_vdcavg/1');
L.add(s,'simulink/Signal Routing/Mux','Mux_Vt_Vref',[110 480 115 520],'Inputs','2');
add_line(s,'From_Vt/1','Mux_Vt_Vref/1','autorouting','smart'); add_line(s,'From_Vref/1','Mux_Vt_Vref/2','autorouting','smart');
addScope(s,'Scope1_Supply_and_Gates',[400 20 440 80],{'From_vac','From_gates'}, ...
    {'Excitation supply v_{AB} (V)','Gate commands G1..G4'});
addScope(s,'Scope2_Rectifier_Output',[400 120 440 200],{'From_vdc','Vdc_avg_half_cycle','From_idc'}, ...
    {'Rectifier output v_{dc} (V)','Average V_{dc} (V)','Rectifier current i_{dc} (A)'});
addScope(s,'Scope3_Rotor_Field',[400 240 440 300],{'From_vf','From_ifd'}, ...
    {'Field voltage V_f (V)','Field current I_f (A)'});
addScope(s,'Scope4_Stator_Voltage_Current',[400 340 440 400],{'From_vabc','From_iabc'}, ...
    {'Stator phase voltages v_{abc} (V)','Load currents i_{abc} (A)'});
addScope(s,'Scope5_AVR_Loop',[400 440 440 540],{'Mux_Vt_Vref','From_err','From_alpha','From_u'}, ...
    {'V_t RMS and V_{ref} (V)','Error e (V)','Firing angle \alpha (deg)','Excitation command u'});
addScope(s,'Scope6_Load_Power',[400 580 440 640],{'From_P_load','From_Q_load'}, ...
    {'Active power P (W)','Reactive power Q (var)'});

% =====================================================================
% ANNOTATIONS (top level)
L.note(mdl, sprintf(['CLOSED-LOOP AUTOMATIC VOLTAGE REGULATOR - FOUR-SCR SINGLE-PHASE FULL-BRIDGE FIELD EXCITER\n' ...
    'Vref -> Comparator -> PI -> alpha = acos(u) -> synchronised gate pulses -> 4-SCR bridge -> rotor field (fd+/fd-)\n' ...
    '-> 3-phase synchronous alternator -> R-L load;  stator phase-to-neutral RMS voltage is fed back to the comparator.']), ...
    [30 -130 1100 -70], 'FontSize', 12);
L.note(mdl, sprintf(['LEGEND\n' ...
    'Arrowed lines  : Simulink control / measurement signals\n' ...
    'Plain lines    : Simscape physical connections (electrical DC field circuit, 3-phase stator bus,\n' ...
    '                 mechanical shaft).  Physical and signal domains meet only in Simulink-PS /\n' ...
    '                 PS-Simulink converters and sensors.\n' ...
    'Colours: blue = control, orange = power electronics & field, green = machine & prime mover,\n' ...
    '         peach = load, violet = measurement, yellow = monitoring.']), [800 400 1250 520]);
L.note(mdl, sprintf(['>>  PLOT RESULTS  <<   (click here after the run has finished,\n' ...
    'or type  show_AVR_results  in the Command Window).\n' ...
    'Scopes: double-click Output_Monitoring.  Data: variable ''out'' (e.g. out.log_Vt).']), ...
    [30 -50 600 -5], 'FontSize', 12, 'ForegroundColor', 'blue', 'ClickFcn', 'show_AVR_results');
L.note(mdl, sprintf(['TEST SWITCHES (base workspace, see init_AVR_parameters.m)\n' ...
    'AVR_ON = 1 closed loop / 0 fixed alpha_fixed\n' ...
    'load1_init/final, load2_init/final, t_load_step : load bank switching\n' ...
    'dVref, t_ref_step : reference step;  T_stop : stop time']), [30 400 520 470]);

% =====================================================================
% SETTINGS
% ode23t / RelTol 1e-3: benchmarked against daessc (RelTol 1e-3 and 1e-4);
% identical results to 4 significant digits, 1.3-20x faster.  A fixed-step
% Simscape local solver was rejected: it did not reproduce the
% variable-step results (firing-instant resolution / loop behaviour).
set_param(mdl, 'StopTime','T_stop', 'Solver','ode23t', 'MaxStep','MaxStep_avr', 'RelTol','1e-3', ...
    'ReturnWorkspaceOutputs','on', 'SignalLogging','off', 'SaveOutput','off', 'SaveTime','off', ...
    'SimscapeLogType','none', 'AlgebraicLoopMsg','error');
set_param(mdl, 'PreLoadFcn', sprintf(['avr_dir__ = fileparts(which(''AVR_Closed_Loop_Physical_Model''));\n' ...
    'if ~isempty(avr_dir__), addpath(avr_dir__); end\n' ...
    'if exist(''init_AVR_parameters'',''file''), init_AVR_parameters; end\nclear avr_dir__']));
set_param(mdl, 'InitFcn', 'if ~exist(''Vs_pk'',''var''), init_AVR_parameters; end');
set_param(mdl, 'Description', ['Closed-loop AVR: physical 4-SCR single-phase bridge exciting the field ' ...
    'winding of a 5 kVA 400 V synchronous alternator (Simscape Electrical).']);
save_system(mdl, fslx);
fprintf('Saved %s\n', fslx);
end

% =====================================================================
function wl(sys, pairs)
for k = 1:size(pairs,1)
    add_line(sys, pairs{k,1}, pairs{k,2}, 'autorouting','smart');
end
end

function addMovingAverage(sys, name, pos, Twin)
sub = [sys '/' name];
add_block('built-in/Subsystem', sub, 'Position', pos);
add_block('simulink/Sources/In1', [sub '/u'], 'Position', [20 50 50 64]);
add_block('simulink/Continuous/Integrator', [sub '/Int'], 'Position', [90 40 130 75]);
add_block('simulink/Continuous/Transport Delay', [sub '/Delay_T'], 'Position', [170 100 220 130], ...
    'DelayTime', Twin, 'InitialOutput','0', 'BufferSize','8192');
add_block('simulink/Math Operations/Sum', [sub '/Diff'], 'Position', [260 45 280 85], 'Inputs','+-');
add_block('simulink/Math Operations/Gain', [sub '/div_T'], 'Position', [310 50 350 80], 'Gain', ['1/(' Twin ')']);
add_block('simulink/Sinks/Out1', [sub '/y'], 'Position', [390 58 420 72]);
add_line(sub,'u/1','Int/1'); add_line(sub,'Int/1','Diff/1');
add_line(sub,'Int/1','Delay_T/1','autorouting','smart'); add_line(sub,'Delay_T/1','Diff/2','autorouting','smart');
add_line(sub,'Diff/1','div_T/1'); add_line(sub,'div_T/1','y/1');
end

function addScope(sys, name, pos, srcs, titles)
n = numel(srcs);
p = [sys '/' name];
add_block('simulink/Sinks/Scope', p, 'Position', pos, 'NumInputPorts', num2str(n));
for k = 1:n
    add_line(sys, [srcs{k} '/1'], sprintf('%s/%d', name, k), 'autorouting','smart');
end
try
    cfg = get_param(p, 'ScopeConfiguration');
    cfg.LayoutDimensions = [n 1];
    for k = 1:n, cfg.ActiveDisplay = k; cfg.Title = titles{k}; cfg.ShowGrid = true; end
    cfg.ShowLegend = true;
    cfg.OpenAtSimulationStart = true;      % scope windows pop up when Run is pressed
catch err
    warning('Scope configuration not applied for %s: %s', name, err.message);
end
end
