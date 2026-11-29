function show_AVR_results(out)
%SHOW_AVR_RESULTS  Plot the results of the LAST run of either model.
%
%   After pressing Run in Simulink, type in the Command Window:
%       show_AVR_results          % uses the variable 'out' in the workspace
%   or  show_AVR_results(out)
%
%   Works for AVR_Closed_Loop_Physical_Model.slx and SCR_Bridge_Test.slx.
%   (You can also click the "PLOT RESULTS" note on the model diagram.)

if nargin < 1
    if evalin('base','exist(''out'',''var'')')
        out = evalin('base','out');
    else
        error(['No variable ''out'' in the workspace. Run the model first (press Run ' ...
               'and wait until the status bar says it has finished), then call show_AVR_results.']);
    end
end
names = out.who;
if ismember('log_Vt', names)
    plotAVR(out);
elseif ismember('log_vdc', names)
    plotBridge(out);
else
    error('''out'' does not contain logged AVR or bridge signals.');
end
end

% =====================================================================
function plotAVR(out)
[t, Vt]  = avr_getlog(out,'log_Vt');   [~, Vr] = avr_getlog(out,'log_Vref');
[~, e]   = avr_getlog(out,'log_err');  [~, al] = avr_getlog(out,'log_alpha');
[~, vf]  = avr_getlog(out,'log_vf');   [~, ifd] = avr_getlog(out,'log_ifd');
[~, vda] = avr_getlog(out,'log_vdcavg');
[~, vabc]= avr_getlog(out,'log_vabc'); [~, iabc] = avr_getlog(out,'log_iabc');
[~, P]   = avr_getlog(out,'log_P');    [~, Q] = avr_getlog(out,'log_Q');
[~, vdc] = avr_getlog(out,'log_vdc');  [~, g] = avr_getlog(out,'log_gates'); [~, vac] = avr_getlog(out,'log_vac');

figure('Name','AVR - control loop','Color','w','Position',[60 60 1200 800]);
subplot(3,2,1); plot(t,Vt,'b','LineWidth',1.4); hold on; plot(t,Vr,'k--','LineWidth',1.1); grid on;
ylabel('V (rms, L-N)'); title('Terminal RMS voltage V_t vs reference'); legend('V_t','V_{ref}','Location','southeast');
subplot(3,2,2); plot(t,e,'LineWidth',1.2); grid on; ylabel('V'); title('Voltage error e = V_{ref} - V_t');
subplot(3,2,3); plot(t,al,'LineWidth',1.4); grid on; ylabel('deg'); ylim([0 90]); title('SCR firing angle \alpha');
subplot(3,2,4); h1 = plot(t,vf,'Color',[0.75 0.75 0.75]); hold on; h2 = plot(t,vda,'b','LineWidth',1.3); grid on;
ylabel('V'); ylim([-350 350]); title('Field voltage'); legend([h2 h1],'average (10 ms)','instantaneous','Location','southeast');
subplot(3,2,5); plot(t,ifd,'r','LineWidth',1.2); grid on; ylabel('A'); xlabel('time (s)'); title('Rotor field current I_f');
subplot(3,2,6); plot(t,P,'LineWidth',1.2); hold on; plot(t,Q,'LineWidth',1.2); grid on;
ylabel('W / var'); xlabel('time (s)'); title('Load active and reactive power'); legend('P','Q','Location','southeast');

% waveforms: last 60 ms of the run
z = t >= t(end) - 0.06;
figure('Name','AVR - waveforms (last 60 ms)','Color','w','Position',[90 40 1200 850]);
subplot(5,1,1); plot(t(z),vac(z),'LineWidth',1.2); grid on; ylabel('V'); title('Excitation supply v_{AB} (230 V, 50 Hz)');
subplot(5,1,2); hold on; off = [6 4.5 3 1.5];
for j = 1:4, plot(t(z), g(z,j)+off(j), 'LineWidth',1.2); end
set(gca,'YTick',fliplr(off),'YTickLabel',{'G4','G3','G2','G1'}); ylim([1 7.5]); grid on; title('Gate pulses T1..T4');
subplot(5,1,3); plot(t(z),vdc(z),'LineWidth',1.2); grid on; ylabel('V'); title('Rectifier output (field) voltage');
subplot(5,1,4); plot(t(z),vabc(z,:),'LineWidth',1.2); grid on; ylabel('V'); title('Alternator phase voltages'); legend('a','b','c');
subplot(5,1,5); plot(t(z),iabc(z,:),'LineWidth',1.2); grid on; ylabel('A'); xlabel('time (s)'); title('Load currents'); legend('a','b','c');

s = t >= t(end) - 1;
fprintf('\nLast second of the run:  Vt = %.2f V  (Vref = %.2f V)   alpha = %.1f deg   If = %.3f A   P = %.0f W   Q = %.0f var\n', ...
    mean(Vt(s)), mean(Vr(s)), mean(al(s)), mean(ifd(s)), mean(P(s)), mean(Q(s)));
end

% =====================================================================
function plotBridge(out)
[t, vdc] = avr_getlog(out,'log_vdc'); [~, idc] = avr_getlog(out,'log_idc');
[tg, g]  = avr_getlog(out,'log_gates'); [ta, vac] = avr_getlog(out,'log_vac'); [tv, va] = avr_getlog(out,'log_vdcavg');
T1 = t(end); T0 = T1 - 0.2;  s = t >= T0;
Vavg = trapz(t(s), vdc(s))/(t(find(s,1,'last')) - t(find(s,1)));
a = evalin('base','alpha_test');
z = @(x) x >= T1 - 0.04;
figure('Name','SCR bridge test','Color','w','Position',[60 60 1100 850]);
subplot(5,1,1); plot(ta(z(ta)),vac(z(ta)),'LineWidth',1.2); grid on; ylabel('V'); title(sprintf('AC supply, \\alpha = %g deg', a));
subplot(5,1,2); hold on; off = [6 4.5 3 1.5];
for j = 1:4, plot(tg(z(tg)), g(z(tg),j)+off(j),'LineWidth',1.2); end
set(gca,'YTick',fliplr(off),'YTickLabel',{'G4','G3','G2','G1'}); ylim([1 7.5]); grid on; title('Gate pulses');
subplot(5,1,3); plot(t(z(t)),vdc(z(t)),'LineWidth',1.2); hold on; yline(Vavg,'r--'); grid on; ylabel('V');
title(sprintf('Output voltage: average %.1f V  (theory 0.9 x 230 x cos\\alpha = %.1f V)', Vavg, 0.9003*230*cosd(a)));
subplot(5,1,4); plot(t(z(t)),idc(z(t)),'LineWidth',1.2); grid on; ylabel('A'); title('Load current');
subplot(5,1,5); plot(tv,va,'LineWidth',1.2); grid on; ylabel('V'); xlabel('time (s)'); title('Running average of v_{dc} (whole run)');
fprintf('\nalpha = %g deg : measured Vdc,avg = %.2f V, theory = %.2f V\n', a, Vavg, 0.9003*230*cosd(a));
end
