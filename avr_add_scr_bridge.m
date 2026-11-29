function avr_add_scr_bridge(sub, includeSolver)
%AVR_ADD_SCR_BRIDGE  Build the physical single-phase fully-controlled
%   four-SCR bridge (with its 230 V / 50 Hz supply) inside the empty
%   subsystem SUB.
%
%   Simulink inputs   : G1..G4   gate commands (0/1) for T1..T4
%   Simulink outputs  : v_ac     supply voltage v_AB (V)  (synchronisation)
%                       v_dc     instantaneous bridge output voltage (V)
%                       i_dc     bridge output (load / field) current (A)
%   Physical ports    : DC+ , DC-  (Simscape electrical conserving ports)
%
%   Node relationships (exactly as specified):
%       T1: anode = AC terminal A,  cathode = DC+
%       T3: anode = AC terminal B,  cathode = DC+
%       T4: anode = DC-,            cathode = AC terminal A
%       T2: anode = DC-,            cathode = AC terminal B
%   Positive half-cycle (A > B): A -> T1 -> DC+ -> load -> DC- -> T2 -> B
%   Negative half-cycle (B > A): B -> T3 -> DC+ -> load -> DC- -> T4 -> A

if nargin < 2, includeSolver = true; end
L = avr_lib();

% ----------------------------------------------------------- AC supply
L.add(sub, L.acv, 'Vs_230V_50Hz', [200 270 240 330], 'amp','Vs_pk', 'frequency','f_sys', ...
      'shift','Vs_phase', 'Orientation','right');
L.add(sub, L.eref, 'GND', [205 430 235 455]);
L.add(sub, L.vsens, 'VS_AC', [90 270 130 330]);
L.add(sub, L.ps2s, 'PS2S_vac', [90 360 130 380]);
L.add(sub, 'simulink/Sinks/Out1', 'v_ac', [70 410 100 424]);
if includeSolver
    L.add(sub, L.solver, 'Solver_Configuration', [60 470 140 500]);
end

% ----------------------------------------------------------- thyristors
% Orientation 'left' (180 deg) draws the cathode on top so every device
% conducts upwards, as in the textbook bridge drawing.
thyArgs = {'Vf','SCR_Vf','Ron','SCR_Ron','Goff','SCR_Goff','Vgt','SCR_Vgt','Ih','SCR_Ih','Orientation','left'};
pos.T1 = [400 120 440 180];   pos.T3 = [620 120 660 180];
pos.T4 = [400 380 440 440];   pos.T2 = [620 380 660 440];
for n = {'T1','T2','T3','T4'}
    L.add(sub, L.thy, n{1}, pos.(n{1}), thyArgs{:});
end

% ----------------------------------------------------------- gate drivers
% Gk (0/1) -> x Vg_drive -> Simulink-PS (first-order filter tau_gate) -> G
gy.T1 = 140; gy.T4 = 400; gy.T3 = 140; gy.T2 = 400;
gx.T1 = 470; gx.T4 = 470; gx.T3 = 690; gx.T2 = 690;
num.T1 = 1; num.T2 = 2; num.T3 = 3; num.T4 = 4;
for n = {'T1','T2','T3','T4'}
    k = num.(n{1}); x = gx.(n{1}); y = gy.(n{1});
    L.add(sub, 'simulink/Sources/In1', sprintf('G%d',k), [x+150 y-7 x+180 y+7], 'Port', num2str(k));
    L.add(sub, 'simulink/Math Operations/Gain', sprintf('GateDrv%d',k), [x+90 y-12 x+125 y+12], ...
          'Gain','Vg_drive', 'Orientation','left');
    L.add(sub, L.s2ps, sprintf('S2PS_G%d',k), [x+30 y-10 x+60 y+10], 'Orientation','left', ...
          'FilteringAndDerivatives','filter', 'SimscapeFilterOrder','1', 'InputFilterTimeConstant','tau_gate');
    add_line(sub, sprintf('G%d/1',k), sprintf('GateDrv%d/1',k), 'autorouting','smart');
    add_line(sub, sprintf('GateDrv%d/1',k), sprintf('S2PS_G%d/1',k), 'autorouting','smart');
    L.wire(sub, L.ph([sub sprintf('/S2PS_G%d',k)],'s2ps','out'), L.ph([sub '/' n{1}],'thy','G'));
end

% ----------------------------------------------------------- DC side
L.add(sub, L.isens, 'CS_DC', [790 50 830 90]);
L.add(sub, L.vsens, 'VS_DC', [900 230 940 290]);
L.add(sub, L.ps2s, 'PS2S_idc', [790 120 830 140]);
L.add(sub, L.ps2s, 'PS2S_vdc', [960 300 1000 320]);
L.add(sub, 'simulink/Sinks/Out1', 'v_dc', [1040 303 1070 317], 'Port','2');
L.add(sub, 'simulink/Sinks/Out1', 'i_dc', [860 123 890 137], 'Port','3');
L.add(sub, L.cport, 'DC+', [1040 60 1070 80],  'Side','Right','Port','1');
L.add(sub, L.cport, 'DC-', [1040 480 1070 500],'Side','Right','Port','2');

% ----------------------------------------------------------- wiring
b  = @(name) [sub '/' name];
T  = @(n,p) L.ph(b(n),'thy',p);
srcP = L.ph(b('Vs_230V_50Hz'),'acv','p');   % terminal A
srcN = L.ph(b('Vs_230V_50Hz'),'acv','n');   % terminal B
dcp  = L.cp(b('DC+'));  dcn = L.cp(b('DC-'));
% node A
L.wire(sub, srcP, T('T1','A'));
L.wire(sub, srcP, T('T4','K'));
L.wire(sub, L.ph(b('VS_AC'),'vsens','p'), srcP);
% node B
L.wire(sub, srcN, T('T3','A'));
L.wire(sub, srcN, T('T2','K'));
L.wire(sub, L.ph(b('VS_AC'),'vsens','n'), srcN);
L.wire(sub, L.ph(b('GND'),'eref','p'), srcN);
if includeSolver, L.wire(sub, L.ph(b('Solver_Configuration'),'solver','p'), srcN); end
% DC+ rail : T1.K, T3.K -> current sensor -> DC+ port
L.wire(sub, T('T1','K'), L.ph(b('CS_DC'),'isens','p'));
L.wire(sub, T('T3','K'), L.ph(b('CS_DC'),'isens','p'));
L.wire(sub, L.ph(b('CS_DC'),'isens','n'), dcp);
% DC- rail : T4.A, T2.A -> DC- port
L.wire(sub, T('T4','A'), dcn);
L.wire(sub, T('T2','A'), dcn);
% DC voltage sensor
L.wire(sub, L.ph(b('VS_DC'),'vsens','p'), dcp);
L.wire(sub, L.ph(b('VS_DC'),'vsens','n'), dcn);
% measurements -> Simulink
L.wire(sub, L.ph(b('VS_AC'),'vsens','V'), L.ph(b('PS2S_vac'),'ps2s','in'));
add_line(sub,'PS2S_vac/1','v_ac/1','autorouting','smart');
L.wire(sub, L.ph(b('CS_DC'),'isens','I'), L.ph(b('PS2S_idc'),'ps2s','in'));
add_line(sub,'PS2S_idc/1','i_dc/1','autorouting','smart');
L.wire(sub, L.ph(b('VS_DC'),'vsens','V'), L.ph(b('PS2S_vdc'),'ps2s','in'));
add_line(sub,'PS2S_vdc/1','v_dc/1','autorouting','smart');

% ----------------------------------------------------------- notes
L.note(sub, sprintf(['FOUR-SCR SINGLE-PHASE FULLY-CONTROLLED BRIDGE\n' ...
  'T1: A->DC+   T3: B->DC+   T4: DC- ->A   T2: DC- ->B   (anode -> cathode)\n' ...
  'Positive half-cycle (A>B): A -> T1 -> DC+ -> load -> DC- -> T2 -> B\n' ...
  'Negative half-cycle (B>A): B -> T3 -> DC+ -> load -> DC- -> T4 -> A\n' ...
  'Vdc,avg = (2Vm/pi)cos(alpha) = 0.9003 Vs cos(alpha)  (continuous current)']), ...
  [200 540 760 620]);
L.note(sub, sprintf(['Lines without arrows = Simscape physical (electrical) connections.\n' ...
  'Arrowed lines = Simulink control signals.  Gate signals enter the\n' ...
  'thyristor G ports through Simulink-PS converters (gate drivers).']), [790 540 1150 600]);
end
