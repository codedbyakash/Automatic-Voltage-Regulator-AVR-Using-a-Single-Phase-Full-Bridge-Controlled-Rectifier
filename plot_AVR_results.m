function plot_AVR_results(what)
%PLOT_AVR_RESULTS  Create and save the result figures (PNG) in results/
%
%   plot_AVR_results('rectifier')  - Test A figures (from rectifier_results.mat)
%   plot_AVR_results('avr')        - Tests B-G figures (from AVR_test_*.mat)
%   plot_AVR_results               - both
%
%   Only data actually produced by the simulations are plotted.

if nargin < 1, what = 'all'; end
projDir = fileparts(mfilename('fullpath'));
resDir  = fullfile(projDir,'results');
if any(strcmp(what,{'rectifier','all'})), plotRectifier(resDir); end
if any(strcmp(what,{'avr','all'})),       plotAVR(resDir);       end
end

% =====================================================================
function plotRectifier(resDir)
f = fullfile(resDir,'rectifier_results.mat');
if ~exist(f,'file'), warning('No rectifier results - run run_rectifier_tests first.'); return; end
Z = load(f); R = Z.R; T = R.table; W = R.wave;

% --- R1: detailed waveforms at alpha = 30 deg (or first available)
k = find([W.alpha] == 30, 1); if isempty(k), k = 1; end
w = W(k); t0 = w.t(1);
fig = newFig(sprintf('Test A - four-SCR bridge waveforms, alpha = %g deg', w.alpha));
subplot(4,1,1); plot((w.ta-t0)*1e3, w.vac,'LineWidth',1.2); grid on; ylabel('v_{AB} (V)');
title(sprintf('AC supply voltage (230 V rms, 50 Hz), \\alpha = %g^\\circ', w.alpha));
subplot(4,1,2); hold on;
lbl = {'G1 (T1)','G2 (T2)','G3 (T3)','G4 (T4)'}; off = [6 4.5 3 1.5];
for j = 1:4, plot((w.tg-t0)*1e3, w.g(:,j) + off(j), 'LineWidth',1.2); end
set(gca,'YTick',fliplr(off),'YTickLabel',fliplr(lbl)); grid on; ylim([1 7.5]);
title('SCR gate commands (T1,T2 at \alpha; T3,T4 at \alpha + 180^\circ)');
subplot(4,1,3); plot((w.t-t0)*1e3, w.vdc,'LineWidth',1.2); hold on;
yline(T.Vdc_measured_V(k),'r--','LineWidth',1.5); yline(T.Vdc_theory_V(k),'k:','LineWidth',1.5);
grid on; ylabel('v_{dc} (V)'); legend('instantaneous v_{dc}', sprintf('measured average %.1f V', T.Vdc_measured_V(k)), ...
    sprintf('theory 0.9V_s cos\\alpha = %.1f V', T.Vdc_theory_V(k)),'Location','southeast');
title('Rectifier output voltage');
subplot(4,1,4); plot((w.t-t0)*1e3, w.idc,'LineWidth',1.2); grid on; ylabel('i_{dc} (A)'); xlabel('time within last two cycles (ms)');
title('Load current (R = 5 \Omega, L = 0.5 H)');
saveFig(fig, resDir, 'A1_bridge_waveforms_alpha30');

% --- R2: output voltage for all firing angles
fig = newFig('Test A - output voltage vs firing angle');
n = numel(W);
for j = 1:n
    subplot(ceil(n/2),2,j); plot((W(j).t-W(j).t(1))*1e3, W(j).vdc,'LineWidth',1.1); grid on;
    yline(T.Vdc_measured_V(j),'r--'); ylim([-350 350]);
    title(sprintf('\\alpha = %g^\\circ : V_{dc,avg} = %.1f V (theory %.1f V)', W(j).alpha, T.Vdc_measured_V(j), T.Vdc_theory_V(j)));
    ylabel('v_{dc} (V)'); if j >= n-1, xlabel('time (ms)'); end
end
saveFig(fig, resDir, 'A2_vdc_all_alpha');

% --- R3: theory vs measurement
fig = newFig('Test A - average DC voltage: theory vs simulation', false);
a = linspace(0,90,181);
plot(a, 2*R.params.Vs_pk/pi*cosd(a),'k-','LineWidth',1.5); hold on;
plot(T.alpha_deg, T.Vdc_theory_drops_V,'bs','MarkerSize',8);
plot(T.alpha_deg, T.Vdc_measured_V,'ro','MarkerFaceColor','r','MarkerSize',7);
grid on; xlabel('firing angle \alpha (deg)'); ylabel('average V_{dc} (V)');
legend('theory 0.9003 V_s cos\alpha (ideal, continuous)','theory minus 2 SCR drops','measured (simulated physical bridge)');
title({'Test A - average DC voltage: theory vs simulation', 'Single-phase four-SCR bridge, 230 V, R = 5 \Omega, L = 0.5 H'});
saveFig(fig, resDir, 'A3_theory_vs_measured');

% --- R4: start-up of average voltage and current
fig = newFig('Test A - start-up of average voltage and load current');
subplot(2,1,1); hold on; for j = 1:n, plot(W(j).tv, W(j).vavg,'LineWidth',1.1); end
grid on; ylabel('V_{dc} (10 ms average) (V)'); title('Half-cycle running average of v_{dc}');
legend(arrayfun(@(x) sprintf('\\alpha=%g^\\circ',x),[W.alpha],'uni',0),'Location','eastoutside');
subplot(2,1,2); hold on; for j = 1:n, plot(W(j).tfull, W(j).idcfull,'LineWidth',1.1); end
grid on; ylabel('i_{dc} (A)'); xlabel('time (s)'); title('Load current build-up (\tau = L/R = 0.1 s)');
legend(arrayfun(@(x) sprintf('\\alpha=%g^\\circ',x),[W.alpha],'uni',0),'Location','eastoutside');
saveFig(fig, resDir, 'A4_startup_average_and_current');
end

% =====================================================================
function plotAVR(resDir)
names = {'B','D','E','C','E2','C2','F'};
S = struct();
for k = 1:numel(names)
    f = fullfile(resDir, ['AVR_test_' names{k} '.mat']);
    if exist(f,'file'), Z = load(f); S.(names{k}) = Z.S; end
end
if isempty(fieldnames(S)), warning('No AVR results - run run_AVR_tests first.'); return; end

% ---------- per-test overview figures
for k = 1:numel(names)
    if ~isfield(S, names{k}), continue; end
    X = S.(names{k});
    fig = newFig(sprintf('Test %s - %s', X.name, X.description));
    subplot(3,2,1); plot(X.t, X.Vt,'b','LineWidth',1.3); hold on; plot(X.t, X.Vref,'k--','LineWidth',1.1);
    grid on; ylabel('V (rms, L-N)'); legend('V_t measured','V_{ref}','Location','southeast'); title('Terminal RMS voltage vs reference');
    subplot(3,2,2); plot(X.t, X.err,'LineWidth',1.1); grid on; ylabel('e (V)'); title('Voltage error e = V_{ref} - V_t');
    subplot(3,2,3); plot(X.t, X.alpha,'LineWidth',1.3); grid on; ylabel('\alpha (deg)'); title('SCR firing angle'); ylim([0 90]);
    subplot(3,2,4); h1 = plot(X.t, X.vf,'Color',[0.75 0.75 0.75]); hold on; h2 = plot(X.t, X.vdcavg,'b','LineWidth',1.3);
    grid on; ylabel('V'); ylim([-350 350]);
    legend([h2 h1],'average V_{dc} (10 ms)','instantaneous field voltage','Location','southeast'); title('Rectifier / field voltage');
    subplot(3,2,5); plot(X.t, X.ifd,'r','LineWidth',1.3); grid on; ylabel('I_f (A)'); xlabel('time (s)'); title('Rotor field current');
    subplot(3,2,6); plot(X.t, X.P,'LineWidth',1.2); hold on; plot(X.t, X.Q,'LineWidth',1.2); grid on;
    ylabel('P (W), Q (var)'); xlabel('time (s)'); legend('P','Q','Location','southeast'); title('Load active / reactive power');
    saveFig(fig, resDir, sprintf('B_test_%s_overview', X.name));
end

% ---------- detailed waveforms around the load step (test E)
if isfield(S,'E')
    X = S.E; tl = X.metrics.t_event_s;
    zoom = X.t >= tl-0.06 & X.t <= tl+0.10;
    fig = newFig('Test E - waveforms around the load increase');
    subplot(4,1,1); plot(X.t(zoom), X.vabc(zoom,:),'LineWidth',1.1); grid on; ylabel('v_{abc} (V)');
    xline(tl,'k--'); legend('v_a','v_b','v_c','Location','eastoutside'); title('Alternator phase voltages');
    subplot(4,1,2); plot(X.t(zoom), X.iabc(zoom,:),'LineWidth',1.1); grid on; ylabel('i_{abc} (A)');
    xline(tl,'k--'); legend('i_a','i_b','i_c','Location','eastoutside'); title('Three-phase load currents');
    subplot(4,1,3); plot(X.t(zoom), X.vdc(zoom),'LineWidth',1.1); hold on; plot(X.t(zoom), X.vdcavg(zoom),'r','LineWidth',1.4);
    grid on; ylabel('v_{dc} (V)'); xline(tl,'k--'); legend('instantaneous','10 ms average','Location','eastoutside');
    title('Four-SCR bridge output voltage');
    subplot(4,1,4); plot(X.t(zoom), X.idc(zoom),'LineWidth',1.1); hold on; plot(X.t(zoom), X.ifd(zoom),'r--','LineWidth',1.1);
    grid on; ylabel('A'); xlabel('time (s)'); xline(tl,'k--'); legend('rectifier current','field current','Location','eastoutside');
    title('Rectifier and field-winding current');
    saveFig(fig, resDir, 'C_testE_waveforms_load_step');

    zoom = X.t >= tl-0.10 & X.t <= tl-0.06;
    fig = newFig('Test E - excitation supply and gate pulses (steady state)');
    subplot(3,1,1); plot(X.t(zoom)*1e3, X.vac(zoom),'LineWidth',1.2); grid on; ylabel('v_{AB} (V)'); title('Excitation supply voltage');
    subplot(3,1,2); hold on; off = [6 4.5 3 1.5];
    for j = 1:4, plot(X.t(zoom)*1e3, X.gates(zoom,j)+off(j),'LineWidth',1.2); end
    set(gca,'YTick',fliplr(off),'YTickLabel',{'G4 (T4)','G3 (T3)','G2 (T2)','G1 (T1)'}); grid on; ylim([1 7.5]);
    title(sprintf('Gate commands, \\alpha = %.1f^\\circ', mean(X.alpha(zoom))));
    subplot(3,1,3); plot(X.t(zoom)*1e3, X.vdc(zoom),'LineWidth',1.2); grid on; ylabel('v_{dc} (V)'); xlabel('time (ms)');
    title('Bridge output voltage applied to the rotor field');
    saveFig(fig, resDir, 'C_testE_supply_and_gates');
end

% ---------- open loop vs closed loop (test G)
pairs = {'C','E','load increase'; 'C2','E2','load reduction'};
for p = 1:size(pairs,1)
    if ~(isfield(S,pairs{p,1}) && isfield(S,pairs{p,2})), continue; end
    O = S.(pairs{p,1}); Cl = S.(pairs{p,2});
    fig = newFig(sprintf('Test G - open loop vs closed loop, %s', pairs{p,3}));
    subplot(3,1,1); plot(O.t, O.Vt,'r','LineWidth',1.3); hold on; plot(Cl.t, Cl.Vt,'b','LineWidth',1.3);
    plot(Cl.t, Cl.Vref,'k--'); grid on; ylabel('V_t (V rms L-N)'); legend('open loop (fixed \alpha)','closed loop (AVR)','V_{ref}','Location','southwest');
    title(sprintf('Terminal voltage, %s at t = %g s', pairs{p,3}, Cl.metrics.t_event_s));
    subplot(3,1,2); plot(O.t, O.alpha,'r','LineWidth',1.3); hold on; plot(Cl.t, Cl.alpha,'b','LineWidth',1.3);
    grid on; ylabel('\alpha (deg)'); legend('open loop','closed loop'); title('Firing angle');
    subplot(3,1,3); plot(O.t, O.ifd,'r','LineWidth',1.3); hold on; plot(Cl.t, Cl.ifd,'b','LineWidth',1.3);
    grid on; ylabel('I_f (A)'); xlabel('time (s)'); legend('open loop','closed loop'); title('Field current');
    saveFig(fig, resDir, sprintf('D_testG_open_vs_closed_%s', strrep(pairs{p,3},' ','_')));
end

% ---------- reference step detail (test F)
if isfield(S,'F')
    X = S.F; z = X.t >= 7 & X.t <= X.t(end);
    fig = newFig('Test F - reference step response');
    subplot(3,1,1); plot(X.t(z), X.Vt(z),'b','LineWidth',1.4); hold on; plot(X.t(z), X.Vref(z),'k--','LineWidth',1.2);
    grid on; ylabel('V (rms L-N)'); legend('V_t','V_{ref}','Location','southeast');
    title(sprintf('Reference step +10 V at 8 s: overshoot %.1f %%, settling (\\pm1 V) %.2f s', X.metrics.overshoot_pct, X.metrics.recovery_s));
    subplot(3,1,2); plot(X.t(z), X.alpha(z),'LineWidth',1.3); grid on; ylabel('\alpha (deg)'); title('Firing angle');
    subplot(3,1,3); plot(X.t(z), X.ifd(z),'r','LineWidth',1.3); grid on; ylabel('I_f (A)'); xlabel('time (s)'); title('Field current');
    saveFig(fig, resDir, 'E_testF_reference_step');
end
end

% =====================================================================
function fig = newFig(name, useSgTitle)
if nargin < 2, useSgTitle = true; end
fig = figure('Name', name, 'Color','w', 'Position',[100 60 1200 850], 'Visible','off');
if useSgTitle, sgtitle(name, 'FontWeight','bold', 'Interpreter','none'); end
end

function saveFig(fig, resDir, fname)
exportgraphics(fig, fullfile(resDir,[fname '.png']), 'Resolution', 130);
savefig(fig, fullfile(resDir,[fname '.fig']));
close(fig);
fprintf('  saved results/%s.png\n', fname);
end
