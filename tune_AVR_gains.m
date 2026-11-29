function T = tune_AVR_gains(gainSets)
%TUNE_AVR_GAINS  Compare PI gain sets on the load-increase scenario
%
%   Closed loop, bank 1 on, bank 2 switched in at t_load_step = 5 s, 8 s run.
%   For each [Kp Ki] the voltage dip, recovery time (+-1 % band), start-up
%   overshoot and the firing-angle swing are recorded.
%   Output: results/gain_tuning.md/.csv, results/F_gain_tuning.png

if nargin < 1, gainSets = [1 10; 2 30; 4 60; 8 120]; end
projDir = fileparts(mfilename('fullpath')); addpath(projDir);
resDir = fullfile(projDir,'results'); if ~exist(resDir,'dir'), mkdir(resDir); end
evalin('base','init_AVR_parameters');
Vref0 = evalin('base','Vref0'); tl = evalin('base','t_load_step');
mdl = 'AVR_Closed_Loop_Physical_Model'; load_system(fullfile(projDir,[mdl '.slx']));
rows = struct([]); D = struct([]);
for k = 1:size(gainSets,1)
    Kp = gainSets(k,1); Ki = gainSets(k,2);
    in = Simulink.SimulationInput(mdl);
    vars = {'Kp',Kp,'Ki',Ki,'AVR_ON',1,'load1_init',1,'load1_final',1,'load2_init',0,'load2_final',1,'T_stop',8};
    for j = 1:2:numel(vars), in = in.setVariable(vars{j}, vars{j+1}); end
    tic; out = sim(in); el = toc;
    [t, Vt] = avr_getlog(out,'log_Vt'); [~, Vr] = avr_getlog(out,'log_Vref'); [~, al] = avr_getlog(out,'log_alpha');
    pre = t >= tl-0.5 & t < tl;  post = t >= tl & t <= tl+2;
    e = abs(Vt - Vr); s = t >= tl; ts = t(s); es = e(s);
    lastOut = find(es > 0.01*Vref0, 1, 'last');
    if isempty(lastOut), rec = 0; elseif lastOut == numel(ts), rec = NaN; else, rec = ts(lastOut+1) - tl; end
    rows(k).Kp = Kp; rows(k).Ki = Ki;
    rows(k).Vt_before_V = mean(Vt(pre));
    rows(k).dip_V = min(Vt(post)) - mean(Vt(pre));
    rows(k).recovery_1pct_s = rec;
    rows(k).post_step_overshoot_V = max(Vt(t > tl+0.05)) - Vref0;
    rows(k).startup_overshoot_V = max(Vt(t < tl)) - Vref0;
    rows(k).Vt_final_V = mean(Vt(t >= t(end)-0.5));
    rows(k).alpha_before_deg = mean(al(pre)); rows(k).alpha_after_deg = mean(al(t >= t(end)-0.5));
    rows(k).alpha_min_after_step_deg = min(al(post));
    rows(k).wall_time_s = el;
    D(k).t = t; D(k).Vt = Vt; D(k).al = al; D(k).lbl = sprintf('K_p = %g, K_i = %g', Kp, Ki);
    fprintf('Kp=%g Ki=%g : dip %.2f V, recovery %.2f s, start-up overshoot %.2f V [%.0f s]\n', Kp, Ki, rows(k).dip_V, rec, rows(k).startup_overshoot_V, el);
end
T = struct2table(rows);
writetable(T, fullfile(resDir,'gain_tuning.csv'));
fid = fopen(fullfile(resDir,'gain_tuning.md'),'w');
fprintf(fid,'| Kp | Ki | Vt dip after load step (V) | Recovery to +-1 %% (s) | Overshoot after step (V) | Start-up overshoot (V) | Final Vt (V) | alpha before / min / after (deg) |\n|---|---|---|---|---|---|---|---|\n');
for k = 1:height(T)
    fprintf(fid,'| %g | %g | %.2f | %.2f | %.2f | %.2f | %.2f | %.1f / %.1f / %.1f |\n', T.Kp(k), T.Ki(k), T.dip_V(k), T.recovery_1pct_s(k), ...
        T.post_step_overshoot_V(k), T.startup_overshoot_V(k), T.Vt_final_V(k), T.alpha_before_deg(k), T.alpha_min_after_step_deg(k), T.alpha_after_deg(k));
end
fclose(fid);
fig = figure('Color','w','Position',[100 100 1100 700],'Visible','off');
subplot(2,1,1); hold on; for k = 1:numel(D), plot(D(k).t, D(k).Vt,'LineWidth',1.3); end
yline(Vref0,'k--'); grid on; xlim([tl-0.5 8]); ylabel('V_t (V rms L-N)'); legend({D.lbl},'Location','southeast');
title('PI gain comparison - load increase at 5 s (closed loop)');
subplot(2,1,2); hold on; for k = 1:numel(D), plot(D(k).t, D(k).al,'LineWidth',1.3); end
grid on; xlim([tl-0.5 8]); ylabel('\alpha (deg)'); xlabel('time (s)'); legend({D.lbl});
exportgraphics(fig, fullfile(resDir,'F_gain_tuning.png'),'Resolution',130); savefig(fig, fullfile(resDir,'F_gain_tuning.fig')); close(fig);
disp(T);
end
