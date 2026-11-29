function generate_SCR_gate_pulses(sub)
%GENERATE_SCR_GATE_PULSES  Build the synchronised four-SCR firing circuit
%   inside the (empty) Simulink subsystem SUB.
%
%   Inputs  : 1 alpha_deg  - firing angle in electrical degrees
%             2 v_sync     - measured supply voltage v_AB (V) from the
%                            rectifier's AC-side voltage sensor
%   Outputs : 1..4 G1..G4  - gate commands (0/1) for T1..T4
%
%   Synchronisation principle (zero-crossing detector + angle counter):
%     pos      = (v_sync >= 0)                 A positive w.r.t. B
%     theta    = integral(2*pi*f_sys) dt, reset at every zero crossing of
%                v_sync (rising OR falling edge of 'pos')
%                -> electrical angle elapsed in the present half-cycle
%     window   = theta >= alpha
%     G1 = G2  = pos  AND window   (T1,T2 fired at alpha)
%     G3 = G4  = ~pos AND window   (T3,T4 fired at alpha + 180 deg)
%
%   Each gate is held high from alpha to the end of its half-cycle
%   ("wide-pulse" firing, width 180 - alpha deg).  A wide pulse makes the
%   SCR latch even when its anode current rises slowly in the highly
%   inductive field winding, and re-fires it if the current ever falls
%   below the holding current inside the conduction window.  The gate is
%   removed at the zero crossing so the outgoing pair is commutated by the
%   incoming pair at alpha + 180 deg.

L = avr_lib();
bg = 'lightBlue';

% ---- ports
L.add(sub,'simulink/Sources/In1','alpha_deg',[30 48 60 62]);
L.add(sub,'simulink/Sources/In1','v_sync',   [30 168 60 182],'Port','2');

% ---- sync input RC filter (as in a real ZCD front end).  It is also the
%      dynamic element that breaks the algebraic loop
%      network -> v_sync -> gate logic -> thyristor gates -> network.
%      Phase lag = atan(2*pi*50*tau_sync) = 0.18 deg for tau_sync = 10 us.
L.add(sub,'simulink/Continuous/Transfer Fcn','Sync_RC_filter',[75 160 105 190], ...
      'Numerator','1','Denominator','[tau_sync 1]');
% ---- zero-crossing detector
L.add(sub,'simulink/Logic and Bit Operations/Compare To Zero','ZCD_v_ge_0',[130 160 165 190], ...
      'relop','>=','OutDataTypeStr','boolean','BackgroundColor',bg);
L.add(sub,'simulink/Signal Attributes/Data Type Conversion','pos_to_double',[200 160 250 190], ...
      'OutDataTypeStr','double');
% ---- angle counter (reset at every zero crossing)
L.add(sub,'simulink/Sources/Constant','omega_sync',[120 240 200 260],'Value','2*pi*f_sys');
L.add(sub,'simulink/Continuous/Integrator','theta_since_ZC',[300 230 340 270], ...
      'ExternalReset','either','InitialCondition','0','BackgroundColor',bg);
L.add(sub,'simulink/Math Operations/Gain','rad2deg',[380 235 420 265],'Gain','180/pi');
L.add(sub,'simulink/Discontinuities/Saturation','alpha_limit',[120 40 160 70], ...
      'UpperLimit','179','LowerLimit','0');
L.add(sub,'simulink/Logic and Bit Operations/Relational Operator','firing_window',[480 40 520 270], ...
      'Operator','>=','BackgroundColor',bg);
% ---- pair logic
L.add(sub,'simulink/Logic and Bit Operations/Logical Operator','NOT_pos',[480 300 520 330],'Operator','NOT');
L.add(sub,'simulink/Logic and Bit Operations/Logical Operator','AND_T1T2',[580 100 620 170],'Operator','AND','BackgroundColor','green');
L.add(sub,'simulink/Logic and Bit Operations/Logical Operator','AND_T3T4',[580 260 620 330],'Operator','AND','BackgroundColor','orange');
L.add(sub,'simulink/Signal Attributes/Data Type Conversion','g12',[660 120 710 150],'OutDataTypeStr','double');
L.add(sub,'simulink/Signal Attributes/Data Type Conversion','g34',[660 280 710 310],'OutDataTypeStr','double');
% ---- outputs
L.add(sub,'simulink/Sinks/Out1','G1',[800 73 830 87]);
L.add(sub,'simulink/Sinks/Out1','G2',[800 153 830 167],'Port','2');
L.add(sub,'simulink/Sinks/Out1','G3',[800 233 830 247],'Port','3');
L.add(sub,'simulink/Sinks/Out1','G4',[800 313 830 327],'Port','4');
% ---- monitoring bus [G1 G2 G3 G4]
L.add(sub,'simulink/Signal Routing/Mux','Mux_gates',[880 370 885 450],'Inputs','4');
L.add(sub,'simulink/Signal Routing/Goto','Goto_gates',[920 395 990 425],'GotoTag','gates','TagVisibility','global');

% ---- wiring
w = @(a,b) add_line(sub,a,b,'autorouting','smart');
w('alpha_deg/1','alpha_limit/1');
w('alpha_limit/1','firing_window/2');
w('v_sync/1','Sync_RC_filter/1');
w('Sync_RC_filter/1','ZCD_v_ge_0/1');
w('ZCD_v_ge_0/1','pos_to_double/1');
w('omega_sync/1','theta_since_ZC/1');
w('pos_to_double/1','theta_since_ZC/2');          % reset input
w('theta_since_ZC/1','rad2deg/1');
w('rad2deg/1','firing_window/1');
w('ZCD_v_ge_0/1','AND_T1T2/1');
w('firing_window/1','AND_T1T2/2');
w('ZCD_v_ge_0/1','NOT_pos/1');
w('NOT_pos/1','AND_T3T4/1');
w('firing_window/1','AND_T3T4/2');
w('AND_T1T2/1','g12/1');
w('AND_T3T4/1','g34/1');
w('g12/1','G1/1');  w('g12/1','G2/1');
w('g34/1','G3/1');  w('g34/1','G4/1');
w('g12/1','Mux_gates/1'); w('g12/1','Mux_gates/2');
w('g34/1','Mux_gates/3'); w('g34/1','Mux_gates/4');
w('Mux_gates/1','Goto_gates/1');

% ---- documentation inside the subsystem
note = sprintf(['SCR FIRING LOGIC (synchronised to the measured supply v_AB)\n' ...
 'G1 = G2 = (v_AB >= 0) AND (theta >= alpha)   -> T1, T2 fired at alpha\n' ...
 'G3 = G4 = (v_AB < 0)  AND (theta >= alpha)   -> T3, T4 fired at alpha + 180 deg\n' ...
 'theta = 2*pi*f*t reset at each zero crossing (angle elapsed in the half-cycle).\n' ...
 'Wide pulses (alpha ... 180 deg) guarantee latching into the inductive load.']);
L.note(sub, note, [30 380 520 470]);
end
