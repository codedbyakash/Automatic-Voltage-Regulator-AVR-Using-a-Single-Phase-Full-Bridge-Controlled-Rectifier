%INIT_AVR_PARAMETERS  Parameters for SCR_Bridge_Test.slx and
%                     AVR_Closed_Loop_Physical_Model.slx
%
% Run this script (or open either model - its PreLoadFcn calls it) before
% simulating.  All quantities are SI unless stated.  Values marked
% ASSUMPTION are educational design choices, not manufacturer data.
%
% Test scripts override individual variables through
% Simulink.SimulationInput/setVariable, so this file only holds defaults.

%% ===================== 1. Single-phase excitation supply =====================
f_sys     = 50;                    % Hz, system / supply frequency
Vs_rms    = 230;                   % V,  single-phase supply RMS (A-B)
Vs_pk     = sqrt(2)*Vs_rms;        % V,  peak = 325.27 V
Vs_phase  = 0;                     % deg, v_AB = Vs_pk*sin(2*pi*f*t + phase)

%% ===================== 2. Thyristors (Thyristor (Piecewise Linear)) ==========
% ASSUMPTION: small 25 A / 600 V phase-control SCR class
SCR_Vf    = 0.8;      % V,    forward (threshold) voltage
SCR_Ron   = 0.01;     % ohm,  on-state slope resistance
SCR_Goff  = 1e-6;     % S,    off-state conductance (1 Mohm leakage path)
SCR_Vgt   = 2;        % V,    gate trigger threshold of the PS gate input
SCR_Ih    = 0.02;     % A,    holding current (20 mA)
Vg_drive  = 10;       % V,    gate-driver output level (> SCR_Vgt)
tau_gate  = 10e-6;    % s,    gate-driver rise time (first-order S-PS filter)
tau_sync  = 10e-6;    % s,    sync (zero-crossing detector) RC input filter, 0.18 deg lag
% No RC snubbers: the PWL thyristor model has no dv/dt-triggering and
% the ideal supply has no source inductance (no commutation overshoot),
% so snubbers would only add numerical stiffness.

%% ===================== 3. Standalone rectifier test (Model A) ================
R_test     = 5;       % ohm  load resistance
L_test     = 0.5;     % H    load inductance  (tau = L/R = 0.1 s)
alpha_test = 30;      % deg  firing angle used when the model is opened
T_bridge   = 1.0;     % s    stop time (10 load time constants)
alpha_list = [0 10 30 45 60 80 90];   % deg, angles swept by run_rectifier_tests

%% ===================== 4. Synchronous alternator ============================
% ASSUMPTION: 5 kVA, 400 V (L-L), 50 Hz, 4-pole round-rotor educational machine
Sn        = 5e3;                  % VA
VLL_n     = 400;                  % V  rated line-to-line RMS
Vph_n     = VLL_n/sqrt(3);        % V  rated phase-to-neutral RMS = 230.94 V
fn        = 50;                   % Hz
pole_pairs= 2;                    % 4 poles
N_sync    = 120*fn/(2*pole_pairs);% rpm = 1500
w_mech    = 2*pi*N_sync/60;       % rad/s = 157.08
Zbase     = VLL_n^2/Sn;           % ohm = 32
% Standard (per-unit) parameters - typical small round-rotor values
SM_Ra   = 0.03;  SM_Xl  = 0.10;
SM_Xd   = 1.60;  SM_Xq  = 1.50;  SM_X0 = 0.10;
SM_Xdp  = 0.25;  SM_Xqp = 0.50;
SM_Xdpp = 0.18;  SM_Xqpp= 0.20;
SM_Td0p = 0.50;  SM_Td0pp = 0.020;   % s, d-axis open-circuit time constants
SM_Tq0p = 0.25;  SM_Tq0pp = 0.030;   % s, q-axis open-circuit time constants
% Field circuit: field current that gives rated open-circuit voltage
SM_Ifd0 = 0.5;                       % A  (air-gap line, no saturation)
% Resulting field-winding values (derived by the block from the per-unit
% data, measured by validate_AVR_model with a DC field test):
%   Rf ~ 123.5 ohm, no-load field voltage Vf0 = Rf*Ifd0 ~ 62 V,
%   field self-inductance Lf ~ Rf*Td0' ~ 62 H.
SM_Rf_est = 123.5;                   % ohm (for feed-forward estimates only)
R_discharge = 1000;                  % ohm field discharge resistor across rectifier output (~8*Rf)
SM_J      = 0.10;                  % kg*m^2 shaft inertia (speed imposed by prime mover)

%% ===================== 5. Three-phase load (two switchable banks) ============
R_load   = 50;      % ohm per phase, each bank (wye, grounded neutral)
L_load   = 0.2;     % H   per phase, each bank   (X = 62.8 ohm, pf = 0.62 lag)
% Bank 1 = initial load (~2.0 kVA), Bank 2 = added/removed load (~2.0 kVA)
load1_init = 1;  load1_final = 1;   % breaker commands (1 = closed)
load2_init = 0;  load2_final = 1;
t_load_step = 5;                    % s
Brk_Rclosed = 1e-3; Brk_Gopen = 1e-6;

%% ===================== 6. AVR controller ====================================
Vbase      = Vph_n;          % V   normalisation base (phase-to-neutral RMS)
Vref0      = Vph_n;          % V   initial reference 230.94 V (phase-to-neutral RMS)
dVref      = 10;             % V   reference step size
t_ref_step = 1e6;            % s   reference-step time (1e6 = disabled)
T_softstart= 1.0;            % s   reference soft-start ramp 0 -> Vref0
% PI gains.  Initial design (project block diagram): Kp = 2, Ki = 30.
% tune_AVR_gains compared [1 10; 2 30; 4 60] on the load-increase test:
% Kp = 4, Ki = 60 gave the smallest dip (-13.5 V vs -15.9 V), the fastest
% recovery to +-1 % (0.19 s vs 0.33 s) and the smallest start-up overshoot,
% all well damped -> adopted (results/gain_tuning.md).
Kp         = 4.0;            % PI proportional gain  (per-unit error -> u)
Ki         = 60.0;           % PI integral gain      (1/s)
alpha_min  = 5;              % deg
alpha_max  = 85;             % deg
u_max      = cosd(alpha_min);% normalised excitation command limits
u_min      = cosd(alpha_max);
Tf_rms     = 0.01;           % s   RMS-sensor first-order filter
AVR_ON     = 1;              % 1 = closed loop, 0 = fixed firing angle
% Feed-forward estimate of the no-load operating point (used as the PI
% integrator initial value and as the default open-loop firing angle):
Vdc0_ideal = 2*Vs_pk/pi;                              % 207.1 V
u0         = min(max((SM_Rf_est*SM_Ifd0 + 2*SCR_Vf)/Vdc0_ideal, u_min), u_max);
alpha_fixed= acosd(u0);                               % deg (~72.5 deg at no load)

%% ===================== 7. Simulation ========================================
T_stop  = 12;        % s   AVR test duration
Ts_log  = 2e-4;      % s   logging sample time (100 samples per 50 Hz cycle)
MaxStep_bridge = 2e-5;
MaxStep_avr    = 1e-4;
