function M = run_AVR_tests(tests)
%RUN_AVR_TESTS  Tests B-G on AVR_Closed_Loop_Physical_Model.slx
%
%   M = run_AVR_tests            % runs all tests (several minutes each)
%   M = run_AVR_tests({'D','E'}) % runs a subset
%
%   B  : no load, rated speed, fixed alpha (open loop) - machine/field check
%   D  : closed loop, constant initial load (bank 1)
%   E  : closed loop, load INCREASE at t_load_step (bank 2 switched in)
%   C  : open loop (AVR_ON = 0), same load increase, alpha fixed at the
%        steady angle the AVR reached before the step in test E
%   E2 : closed loop, load REDUCTION at t_load_step (bank 2 switched out)
%   C2 : open loop, same load reduction, alpha from E2 pre-step
%   F  : closed loop, reference step +dVref at t = 8 s, constant load
%   G  : open- vs closed-loop comparison = plots of C/E and C2/E2
%
%   Each run is saved to results/AVR_test_<name>.mat; performance figures
%   are collected in results/AVR_metrics.csv and .md.

if nargin < 1 || isempty(tests), tests = {'B','D','E','C','E2','C2','F'}; end
projDir = fileparts(mfilename('fullpath'));
addpath(projDir);
resDir = fullfile(projDir,'results'); if ~exist(resDir,'dir'), mkdir(resDir); end
evalin('base','init_AVR_parameters');
base = @(n) evalin('base', n);

mdl = 'AVR_Closed_Loop_Physical_Model';
if ~exist(fullfile(projDir,[mdl '.slx']),'file'), build_AVR_Closed_Loop(); end
load_system(fullfile(projDir,[mdl '.slx']));

% ---- test definitions -------------------------------------------------
tl = base('t_load_step');
def.B  = {'Open loop, no load (field check)',     'AVR_ON',0,'alpha_fixed',base('alpha_fixed'),'load1_init',0,'load1_final',0,'load2_init',0,'load2_final',0,'T_stop',6};
def.D  = {'Closed loop, constant load',           'AVR_ON',1,'load1_init',1,'load1_final',1,'load2_init',0,'load2_final',0};
def.E  = {'Closed loop, load increase',           'AVR_ON',1,'load1_init',1,'load1_final',1,'load2_init',0,'load2_final',1};
def.C  = {'Open loop, load increase',             'AVR_ON',0,'load1_init',1,'load1_final',1,'load2_init',0,'load2_final',1};
def.E2 = {'Closed loop, load reduction',          'AVR_ON',1,'load1_init',1,'load1_final',1,'load2_init',1,'load2_final',0};
def.C2 = {'Open loop, load reduction',            'AVR_ON',0,'load1_init',1,'load1_final',1,'load2_init',1,'load2_final',0};
def.F  = {'Closed loop, reference step +10 V',    'AVR_ON',1,'load1_init',1,'load1_final',1,'load2_init',0,'load2_final',0,'t_ref_step',8};
openFrom.C = 'E';  openFrom.C2 = 'E2';     % open-loop alpha taken from these runs

M = struct([]);
for k = 1:numel(tests)
    name = tests{k};
    d = def.(name);
    in = Simulink.SimulationInput(mdl);
    for j = 2:2:numel(d)-1, in = in.setVariable(d{j}, d{j+1}); end
    if isfield(openFrom, name)
        src = fullfile(resDir, ['AVR_test_' openFrom.(name) '.mat']);
        if ~exist(src,'file'), error('Run test %s before %s.', openFrom.(name), name); end
        Z = load(src); s = Z.S.t >= tl-1 & Z.S.t < tl;
        a_fix = mean(Z.S.alpha(s));
        in = in.setVariable('alpha_fixed', a_fix);
        fprintf('Test %s: alpha_fixed = %.3f deg (steady AVR angle of test %s before the step)\n', name, a_fix, openFrom.(name));
    end
    fprintf('\n=== Test %s : %s ===\n', name, d{1});
    tic; out = sim(in); el = toc;
    if ~isempty(out.ErrorMessage), error('Test %s failed: %s', name, out.ErrorMessage); end
    S = collect(out);
    S.name = name; S.description = d{1}; S.settings = d(2:end); S.wall_time_s = el;
    S.metrics = avr_metrics(S, name, base);
    save(fullfile(resDir, ['AVR_test_' name '.mat']), 'S', '-v7.3');
    fprintf('Test %s finished in %.0f s\n', name, el);
    disp(S.metrics);
    m = S.metrics; m.test = name; m.description = d{1}; m.wall_time_s = el;
    M = [M; orderfields(m)]; %#ok<AGROW>
end

% ---- metrics table rebuilt from ALL saved test files (safe when tests are
%      run in several MATLAB sessions)
Mall = struct([]);
for nm = {'B','D','E','C','E2','C2','F'}
    f = fullfile(resDir, ['AVR_test_' nm{1} '.mat']);
    if ~exist(f,'file'), continue; end
    Z = load(f, 'S'); m = Z.S.metrics; m.test = Z.S.name; m.description = Z.S.description; m.wall_time_s = Z.S.wall_time_s;
    Mall = [Mall; orderfields(m)]; %#ok<AGROW>
end
save(fullfile(resDir,'AVR_metrics.mat'),'Mall');
T = struct2table(Mall, 'AsArray', true);
writetable(T, fullfile(resDir,'AVR_metrics.csv'));
writeMetricsMd(Mall, fullfile(resDir,'AVR_metrics.md'));
plot_AVR_results('avr');
end

% =====================================================================
function S = collect(out)
map = {'t','log_Vt'; 'Vt','log_Vt'; 'Vref','log_Vref'; 'err','log_err'; 'errpu','log_errpu'; 'u','log_u'; ...
       'alpha','log_alpha'; 'vf','log_vf'; 'ifd','log_ifd'; 'vdc','log_vdc'; 'vdcavg','log_vdcavg'; ...
       'idc','log_idc'; 'vac','log_vac'; 'gates','log_gates'; 'vabc','log_vabc'; 'iabc','log_iabc'; ...
       'P','log_P'; 'Q','log_Q'; 'loadcmd','log_loadcmd'};
for k = 1:size(map,1)
    [t, v] = avr_getlog(out, map{k,2});
    if strcmp(map{k,1},'t'), S.t = t; else, S.(map{k,1}) = v; end
end
end

function m = avr_metrics(S, name, base)
Vref0 = base('Vref0');  tl = base('t_load_step');  band = 0.01*Vref0;   % +-1 % band
t = S.t; Vt = S.Vt; Vr = S.Vref;
m.Vref_final_V   = Vr(end);
m.Vt_final_V     = mean(Vt(t >= t(end)-1));
m.ss_error_V     = m.Vref_final_V - m.Vt_final_V;
m.ss_error_pct   = 100*m.ss_error_V/m.Vref_final_V;
m.alpha_final_deg= mean(S.alpha(t >= t(end)-1));
m.Ifd_final_A    = mean(S.ifd(t >= t(end)-1));
m.Vf_final_V     = mean(S.vf(t >= t(end)-1));
m.P_final_W      = mean(S.P(t >= t(end)-1));
m.Q_final_var    = mean(S.Q(t >= t(end)-1));
% start-up: first time Vt enters and stays in the +-1 % band of Vref,
% evaluated only before any disturbance (load step 5 s / reference step 8 s)
tEnd = t(end);
if any(strcmp(name,{'E','C','E2','C2'})), tEnd = tl; elseif strcmp(name,'F'), tEnd = 8; end
w = t < tEnd;
m.startup_settle_s = settleTime(t(w), Vt(w), Vr(w), band, 0);
m.event = 'none'; m.t_event_s = NaN; m.Vt_pre_V = NaN; m.peak_dev_V = NaN; m.peak_dev_pct = NaN;
m.recovery_s = NaN; m.overshoot_pct = NaN; m.rise_10_90_s = NaN; m.t_peak_s = NaN;
if any(strcmp(name, {'E','C','E2','C2'}))
    m.event = 'load step'; m.t_event_s = tl;
    pre = t >= tl-0.5 & t < tl;  post = t >= tl & t <= tl+3;
    m.Vt_pre_V = mean(Vt(pre));
    [~, i] = max(abs(Vt(post) - m.Vt_pre_V)); tp = t(post); vp = Vt(post);
    m.peak_dev_V = vp(i) - m.Vt_pre_V;  m.peak_dev_pct = 100*m.peak_dev_V/Vref0;
    m.recovery_s = settleTime(t, Vt, Vr, band, tl) - tl;
    m.t_peak_s = tp(i);
elseif strcmp(name,'F')
    tr = base('dVref'); te = 8; m.event = 'reference step'; m.t_event_s = te;
    pre = t >= te-0.5 & t < te; m.Vt_pre_V = mean(Vt(pre));
    post = t >= te; tp = t(post); vp = Vt(post); Vfin = m.Vt_final_V;
    m.overshoot_pct = max(0, 100*(max(vp) - Vr(end))/tr);
    i10 = find(vp >= m.Vt_pre_V + 0.1*(Vfin-m.Vt_pre_V), 1); i90 = find(vp >= m.Vt_pre_V + 0.9*(Vfin-m.Vt_pre_V), 1);
    if ~isempty(i10) && ~isempty(i90), m.rise_10_90_s = tp(i90) - tp(i10); end
    m.recovery_s = settleTime(t, Vt, Vr, 0.1*tr, te) - te;   % settling to +-10 % of the step (+-1 V)
end
end

function ts = settleTime(t, y, r, band, t0)
% First time >= t0 after which |y - r| stays within band until the end.
s = t >= t0;  tt = t(s);  e = abs(y(s) - r(s));
out = find(e > band, 1, 'last');
if isempty(out), ts = tt(1);
elseif out == numel(tt), ts = NaN;           % never settles
else, ts = tt(out+1);
end
end

function writeMetricsMd(M, f)
fid = fopen(f,'w');
fprintf(fid,'| Test | Description | Vref final (V) | Vt final (V) | SS error (V) | alpha final (deg) | If final (A) | Peak dev. (V) | Recovery / settling (s) | Overshoot (%%) | Start-up settling (s) |\n');
fprintf(fid,'|---|---|---|---|---|---|---|---|---|---|---|\n');
for k = 1:numel(M)
    m = M(k);
    fprintf(fid,'| %s | %s | %.2f | %.2f | %.2f | %.2f | %.3f | %s | %s | %s | %s |\n', m.test, m.description, ...
        m.Vref_final_V, m.Vt_final_V, m.ss_error_V, m.alpha_final_deg, m.Ifd_final_A, ...
        num(m.peak_dev_V,'%.2f'), num(m.recovery_s,'%.2f'), num(m.overshoot_pct,'%.1f'), num(m.startup_settle_s,'%.2f'));
end
fclose(fid);
end
function s = num(x, fmt)
if isempty(x) || isnan(x), s = '-'; else, s = sprintf(fmt, x); end
end
