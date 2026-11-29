function R = run_rectifier_tests()
%RUN_RECTIFIER_TESTS  Test A - standalone physical four-SCR bridge
%
%   Simulates SCR_Bridge_Test.slx (230 V / 50 Hz, R = 5 ohm, L = 0.5 H) for
%   every firing angle in alpha_list, measures the cycle-averaged DC output
%   voltage over the last 10 supply cycles (0.8 ... 1.0 s, i.e. after
%   8 load time-constants) and compares it with
%       Vdc = (2*Vm/pi)*cos(alpha) = 0.9003*Vs*cos(alpha)   (ideal, continuous)
%   Results -> results/rectifier_results.mat, rectifier_comparison.csv/.md
%   Figures -> plot_AVR_results('rectifier')

projDir = fileparts(mfilename('fullpath'));
addpath(projDir);
resDir = fullfile(projDir, 'results'); if ~exist(resDir,'dir'), mkdir(resDir); end
evalin('base','init_AVR_parameters');
P = evalin('base','struct(''Vs_rms'',Vs_rms,''Vs_pk'',Vs_pk,''SCR_Vf'',SCR_Vf,''SCR_Ron'',SCR_Ron,''f_sys'',f_sys,''alpha_list'',alpha_list,''R_test'',R_test,''L_test'',L_test,''T_bridge'',T_bridge)');

mdl = 'SCR_Bridge_Test';
if ~exist(fullfile(projDir,[mdl '.slx']),'file'), build_SCR_Bridge_Test(); end
load_system(fullfile(projDir,[mdl '.slx']));

nA = numel(P.alpha_list);
rows = struct([]);
wave = struct([]);
for k = 1:nA
    a = P.alpha_list(k);
    in = Simulink.SimulationInput(mdl);
    in = in.setVariable('alpha_test', a);
    tic; out = sim(in); el = toc;
    if ~isempty(out.ErrorMessage), error('Simulation failed at alpha=%g: %s', a, out.ErrorMessage); end
    [t, vdc]  = avr_getlog(out,'log_vdc');
    [~, idc]  = avr_getlog(out,'log_idc');
    [tg, g]   = avr_getlog(out,'log_gates');
    [ta, vac] = avr_getlog(out,'log_vac');
    [tv, vav] = avr_getlog(out,'log_vdcavg');
    T0 = P.T_bridge - 10/P.f_sys;  T1 = P.T_bridge;             % last 10 cycles
    s  = t >= T0 & t <= T1;
    Vmeas = trapz(t(s), vdc(s)) / (t(find(s,1,'last')) - t(find(s,1)));
    Imeas = trapz(t(s), idc(s)) / (t(find(s,1,'last')) - t(find(s,1)));
    Imin  = min(idc(s));  Imax = max(idc(s));
    Vth   = 2*P.Vs_pk/pi*cosd(a);
    Vth_d = Vth - 2*(P.SCR_Vf + P.SCR_Ron*Imeas);              % incl. 2 conducting SCR drops
    if Imin > 0.05*max(abs(Imeas),1e-9) && Imin > 0.02, cond = 'continuous'; else, cond = 'discontinuous'; end
    rows(k).alpha_deg      = a;                                  %#ok<*AGROW>
    rows(k).Vdc_theory_V   = Vth;
    rows(k).Vdc_theory_drops_V = Vth_d;
    rows(k).Vdc_measured_V = Vmeas;
    rows(k).abs_error_V    = abs(Vmeas - Vth);
    if abs(Vth) > 1, rows(k).pct_error = 100*(Vmeas - Vth)/Vth; else, rows(k).pct_error = NaN; end
    rows(k).Idc_avg_A      = Imeas;
    rows(k).Idc_min_A      = Imin;
    rows(k).Idc_ripple_pp_A= Imax - Imin;
    rows(k).condition      = cond;
    rows(k).wall_time_s    = el;
    fprintf('alpha=%5.1f deg  Vth=%7.2f V  Vmeas=%7.2f V  err=%6.2f %%  Idc=%6.2f A (min %.2f)  %s  [%.1f s]\n', ...
        a, Vth, Vmeas, rows(k).pct_error, Imeas, Imin, cond, el);
    % keep the last two cycles of waveforms for plotting
    w = @(tt) tt >= P.T_bridge - 2/P.f_sys;
    wave(k).alpha = a;
    wave(k).t = t(w(t)); wave(k).vdc = vdc(w(t)); wave(k).idc = idc(w(t));
    wave(k).tg = tg(w(tg)); wave(k).g = g(w(tg),:);
    wave(k).ta = ta(w(ta)); wave(k).vac = vac(w(ta));
    wave(k).tv = tv; wave(k).vavg = vav;                 % full run (start-up)
    wave(k).tfull = t; wave(k).idcfull = idc;
end
R.table = struct2table(rows);
R.wave  = wave;
R.params = P;
R.note = ['Measured = cycle average of the simulated bridge output voltage over the last 10 cycles ' ...
          '(0.8-1.0 s).  Theory = 0.9003*Vs*cos(alpha) (ideal devices, continuous current).'];
save(fullfile(resDir,'rectifier_results.mat'),'R');
writetable(R.table, fullfile(resDir,'rectifier_comparison.csv'));
writeMarkdownTable(R.table, fullfile(resDir,'rectifier_comparison.md'));
disp(R.table(:,1:10));
plot_AVR_results('rectifier');
end

function writeMarkdownTable(T, f)
fid = fopen(f,'w');
fprintf(fid,'| Alpha (deg) | Theoretical Vdc (V) | Theory incl. 2 SCR drops (V) | Measured Vdc (V) | Abs. error (V) | Error (%%) | Idc avg (A) | Idc min (A) | Condition |\n');
fprintf(fid,'|---|---|---|---|---|---|---|---|---|\n');
for k = 1:height(T)
    if isnan(T.pct_error(k)), pe = 'n/a (theory = 0)'; else, pe = sprintf('%.2f', T.pct_error(k)); end
    fprintf(fid,'| %g | %.2f | %.2f | %.2f | %.2f | %s | %.2f | %.2f | %s |\n', T.alpha_deg(k), T.Vdc_theory_V(k), ...
        T.Vdc_theory_drops_V(k), T.Vdc_measured_V(k), T.abs_error_V(k), pe, T.Idc_avg_A(k), T.Idc_min_A(k), T.condition{k});
end
fclose(fid);
end
