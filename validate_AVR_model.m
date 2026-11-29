function ok = validate_AVR_model()
%VALIDATE_AVR_MODEL  Structural and functional checks of both models.
%
%   Checks (report -> results/validation_report.txt):
%    1  models load and compile (Simscape networks built)
%    2  no unresolved library links / missing blocks
%    3  no unconnected physical or signal ports
%    4  exactly one Solver Configuration per model, electrical references present
%    5  SCR anode/cathode node membership (T1..T4) traced from the wiring
%    6  gate chain G_k -> T_k and pair logic (G1,G2 = T1T2 ; G3,G4 = T3T4)
%    7  gate timing measured in a short simulation (alpha = 30 deg)
%    8  rectifier DC+/DC- -> field subsystem -> machine fd+/fd- (traced)
%    9  feedback units: Vref0 = Vph_n, RMS of phase-to-neutral voltage
%   10  PI sign / control direction (structure + recorded test data)
%   11  field resistance seen at the machine terminals (from test D data)

projDir = fileparts(mfilename('fullpath')); addpath(projDir);
resDir = fullfile(projDir,'results'); if ~exist(resDir,'dir'), mkdir(resDir); end
evalin('base','init_AVR_parameters');
L = avr_lib(); L.loadLibs();
rep = {}; nfail = 0;
    function chk(cond, msg, varargin)
        txt__ = sprintf(msg, varargin{:});     % (nested fn: avoid sharing names with the parent)
        if cond, rep{end+1} = ['[PASS] ' txt__]; else, rep{end+1} = ['[FAIL] ' txt__]; nfail = nfail + 1; end %#ok<SETNU>
        fprintf('%s\n', rep{end});
    end
    function info(msg, varargin), rep{end+1} = ['       ' sprintf(msg, varargin{:})]; fprintf('%s\n', rep{end}); end

models = {'SCR_Bridge_Test','AVR_Closed_Loop_Physical_Model'};
for m = 1:2
    mdl = models{m};
    f = fullfile(projDir,[mdl '.slx']);
    chk(isfile(f), '%s.slx exists', mdl);
    load_system(f);
    % 1 compile
    try
        set_param(mdl,'SimulationCommand','update'); chk(true,'%s compiles (update diagram)', mdl);
    catch e
        chk(false,'%s compiles: %s', mdl, e.message);
    end
    % 2 links
    blks = find_system(mdl,'LookUnderMasks','none','FollowLinks','off','Type','block');
    unres = blks(strcmp(get_param(blks,'LinkStatus'),'unresolved'));
    chk(isempty(unres),'%s: no unresolved library links (%d blocks checked)', mdl, numel(blks));
    % 3 unconnected ports
    nUn = 0; lst = {};
    for k = 1:numel(blks)
        if any(strcmp(get_param(blks{k},'BlockType'),{'SubSystem'})) && ~isempty(get_param(blks{k},'ReferenceBlock')), end
        ph = get_param(blks{k},'PortHandles');
        hs = [ph.Inport ph.Outport ph.LConn ph.RConn];
        for h = hs
            if get_param(h,'Line') == -1
                nUn = nUn + 1; lst{end+1} = sprintf('%s (%s %d)', strrep(blks{k},newline,' '), get_param(h,'PortType'), get_param(h,'PortNumber')); %#ok<AGROW>
            end
        end
    end
    chk(nUn==0,'%s: all block ports connected (%d unconnected)', mdl, nUn);
    for k = 1:min(numel(lst),10), info('unconnected: %s', lst{k}); end
    % 4 solver / references
    sc = find_system(mdl,'LookUnderMasks','all','FollowLinks','on','ReferenceBlock',L.solver);
    chk(numel(sc)==1,'%s: exactly one Solver Configuration (%d found)', mdl, numel(sc));
    ssb = find_system(mdl,'LookUnderMasks','all','FollowLinks','on','BlockType','SimscapeBlock');
    er  = ssb(strcmp(get_param(ssb,'ComponentPath'), get_param(L.eref,'ComponentPath')));
    chk(~isempty(er),'%s: electrical reference(s) present (%d)', mdl, numel(er));
    info('%s solver: %s, RelTol %s, MaxStep %s', mdl, get_param(mdl,'Solver'), get_param(mdl,'RelTol'), get_param(mdl,'MaxStep'));

    % 5 SCR orientation
    br = [mdl '/Four_SCR_Full_Bridge_Rectifier'];
    A  = node(L.ph([br '/Vs_230V_50Hz'],'acv','p'));
    B  = node(L.ph([br '/Vs_230V_50Hz'],'acv','n'));
    DP = node(L.ph([br '/CS_DC'],'isens','p'));
    DN = node(L.cp([br '/DC-']));
    T  = @(n,p) L.ph([br '/' n],'thy',p);
    chk(ismember(T('T1','A'),A) && ismember(T('T1','K'),DP), '%s: T1 anode = AC A, cathode = DC+', mdl);
    chk(ismember(T('T3','A'),B) && ismember(T('T3','K'),DP), '%s: T3 anode = AC B, cathode = DC+', mdl);
    chk(ismember(T('T4','A'),DN) && ismember(T('T4','K'),A), '%s: T4 anode = DC-, cathode = AC A', mdl);
    chk(ismember(T('T2','A'),DN) && ismember(T('T2','K'),B), '%s: T2 anode = DC-, cathode = AC B', mdl);
    chk(isempty(intersect(A,B)), '%s: AC terminals A and B are not shorted', mdl);
    chk(isempty(intersect(DP,DN)), '%s: DC+ and DC- are not shorted', mdl);
    % 6 gate chain and pair logic
    for k = 1:4
        g = node(L.ph([br sprintf('/S2PS_G%d',k)],'s2ps','out'));
        chk(ismember(L.ph([br sprintf('/T%d',k)],'thy','G'), g), '%s: gate driver %d drives T%d gate', mdl, k, k);
        pc = get_param([br sprintf('/GateDrv%d',k)],'PortConnectivity');
        chk(strcmp(get_param(pc(1).SrcBlock,'Name'), sprintf('G%d',k)), '%s: inport G%d feeds GateDrv%d', mdl, k, k);
    end
    gg = [mdl '/SCR_Gate_Pulse_Generator'];
    src = @(o) get_param(getfield(get_param([gg '/' o],'PortConnectivity'),'SrcBlock'),'Name'); %#ok<GFLD>
    chk(strcmp(src('G1'),'g12') && strcmp(src('G2'),'g12'), '%s: G1 and G2 come from (v>=0 AND theta>=alpha)', mdl);
    chk(strcmp(src('G3'),'g34') && strcmp(src('G4'),'g34'), '%s: G3 and G4 come from (v<0 AND theta>=alpha)', mdl);
    for k = 1:4
        pc = get_param(sprintf('%s/Four_SCR_Full_Bridge_Rectifier',mdl),'PortConnectivity');
        s = pc(k); chk(strcmp(get_param(s.SrcBlock,'Name'),'SCR_Gate_Pulse_Generator') && s.SrcPort == k-1, ...
            '%s: bridge input G%d <- gate generator output %d', mdl, k, k);
    end
end

% 7 gate timing (Model A, alpha = 30 deg, 60 ms)
in = Simulink.SimulationInput('SCR_Bridge_Test'); in = in.setVariable('alpha_test',30); in = in.setVariable('T_bridge',0.06);
out = sim(in);
[tg, g] = avr_getlog(out,'log_gates'); [ta, va] = avr_getlog(out,'log_vac');
zc = ta(find(va(1:end-1) < 0 & va(2:end) >= 0, 1));          % first positive-going zero crossing after 0
r12 = tg(find(g(1:end-1,1) < 0.5 & g(2:end,1) >= 0.5 & tg(2:end) > zc, 1) + 1);
r34 = tg(find(g(1:end-1,3) < 0.5 & g(2:end,3) >= 0.5 & tg(2:end) > zc, 1) + 1);
a12 = (r12 - zc)*360*50;  a34 = (r34 - zc)*360*50;
chk(abs(a12-30) < 1, 'gate timing: T1/T2 fire %.2f deg after positive zero crossing (alpha = 30)', a12);
chk(abs(a34-210) < 1, 'gate timing: T3/T4 fire %.2f deg after positive zero crossing (alpha + 180 = 210)', a34);
chk(isequal(g(:,1),g(:,2)) && isequal(g(:,3),g(:,4)) && ~any(g(:,1) & g(:,3)), 'gate pairs: G1=G2, G3=G4, pairs never on together');

% 8 field circuit tracing (Model B)
mdl = 'AVR_Closed_Loop_Physical_Model';
fs = [mdl '/Rotor_Field_Excitation']; al = [mdl '/Three_Phase_Synchronous_Alternator']; br = [mdl '/Four_SCR_Full_Bridge_Rectifier'];
smb = [al '/Synchronous_Machine_5kVA_400V_4pole'];
chk(ismember(L.sp(fs,'DC+'), node(L.sp(br,'DC+'))) && ismember(L.sp(fs,'DC-'), node(L.sp(br,'DC-'))), 'rectifier DC+/DC- -> field subsystem DC+/DC-');
chk(ismember(L.sp(al,'F+'), node(L.sp(fs,'F+'))) && ismember(L.sp(al,'F-'), node(L.sp(fs,'F-'))), 'field subsystem F+/F- -> alternator F+/F-');
chk(ismember(L.ph(smb,'sm','fdp'), node(L.cp([al '/F+']))) && ismember(L.ph(smb,'sm','fdn'), node(L.cp([al '/F-']))), 'alternator F+/F- -> machine fd+/fd- (electrical conserving ports)');
chk(ismember(L.cp([fs '/F+']), node(L.ph([fs '/Field_Current_Sensor'],'isens','n'))), 'field current sensor in series with fd+ (measures winding current)');
chk(strcmp(get_param(smb,'initialization_option'),'ee.enum.sm.initialization.mechanical'), 'machine starts de-energised (flux states specified = 0)');
ssb = find_system(mdl,'LookUnderMasks','all','FollowLinks','on','BlockType','SimscapeBlock');
ind = ssb(strcmp(get_param(ssb,'ComponentPath'), get_param(L.ind,'ComponentPath')));
chk(isempty(ind), 'no external field inductor (field L only inside machine model): %d inductor blocks', numel(ind));

% 9 feedback units
P = evalin('base','struct(''Vref0'',Vref0,''Vph_n'',Vph_n,''Vbase'',Vbase,''Kp'',Kp,''Ki'',Ki)');
chk(abs(P.Vref0 - P.Vph_n) < 1e-9 && abs(P.Vbase - P.Vph_n) < 1e-9, 'Vref0 = Vbase = rated phase-to-neutral RMS = %.2f V', P.Vph_n);
chk(strcmp(get_param([mdl '/RMS_Voltage_Sensing/div3'],'Gain'),'1/3'), 'RMS sensing uses sqrt((va^2+vb^2+vc^2)/3) (phase-to-neutral)');
% 10 PI sign
pic = [mdl '/Voltage_Comparator_PI_Controller'];
chk(strcmp(get_param([pic '/Comparator'],'Inputs'),'+-'), 'comparator: e = Vref (+) - Vt (-)');
chk(P.Kp > 0 && P.Ki > 0, 'Kp = %.3g > 0, Ki = %.3g > 0 (positive error raises u)', P.Kp, P.Ki);
chk(strcmp(get_param([mdl '/Firing_Angle_Controller/acos'],'Operator'),'acos'), 'alpha = acos(u): larger u -> smaller alpha -> larger Vdc');

% data-based checks (only if the tests were run)
fD = fullfile(resDir,'AVR_test_D.mat');
if exist(fD,'file')
    Z = load(fD); S = Z.S; s = S.t >= S.t(end)-1;
    vr = sqrt(mean(S.vabc(s,:).^2));      % true RMS over the last second
    chk(abs(mean(vr) - mean(S.Vt(s))) < 0.005*P.Vph_n, 'Vt_rms feedback (%.2f V) = true per-phase RMS (%s V)', mean(S.Vt(s)), mat2str(vr,5));
    Rf = mean(S.vf(s))/mean(S.ifd(s));
    info('field resistance seen at fd+/fd- (test D steady state): Rf = Vf/If = %.1f ohm, If = %.3f A, Vf = %.1f V', Rf, mean(S.ifd(s)), mean(S.vf(s)));
else
    info('test D results not found - data-based feedback checks skipped');
end
fB = fullfile(resDir,'AVR_test_B.mat');
if exist(fB,'file') && exist(fD,'file')
    Z = load(fB); SB = Z.S; sB = SB.t >= SB.t(end)-1;
    ib = sqrt(mean(SB.iabc(sB,:).^2));
    chk(all(ib < 0.05), 'breaker sense: both banks commanded open -> load current %s A (test B)', mat2str(ib,3));
    Z = load(fD); SD = Z.S; sD = SD.t >= SD.t(end)-1;
    Pexp = 3*mean(SD.Vt(sD))^2 * 50/(50^2 + (2*pi*50*0.2)^2);
    chk(abs(mean(SD.P(sD)) - Pexp) < 0.03*Pexp, 'breaker sense: one bank commanded closed -> P = %.0f W (expected %.0f W)', mean(SD.P(sD)), Pexp);
end
fE = fullfile(resDir,'AVR_test_E.mat');
if exist(fE,'file')
    Z = load(fE); S = Z.S; tl = S.metrics.t_event_s;
    pre = S.t > tl-0.5 & S.t < tl; post = S.t > S.t(end)-1;
    dV = min(S.Vt(S.t>tl & S.t<tl+1)) - mean(S.Vt(pre)); da = mean(S.alpha(post)) - mean(S.alpha(pre)); dI = mean(S.ifd(post)) - mean(S.ifd(pre));
    chk(dV < 0 && da < 0 && dI > 0, 'control direction on load increase: Vt dip %.2f V -> alpha %+.2f deg -> If %+.3f A', dV, da, dI);
else
    info('test E results not found - control-direction check skipped');
end

fid = fopen(fullfile(resDir,'validation_report.txt'),'w');
fprintf(fid,'Validation report  %s   MATLAB %s\n\n', datestr(now), version); %#ok<TNOW1,DATST>
fprintf(fid,'%s\n', rep{:});
fprintf(fid,'\n%d check(s) failed.\n', nfail);
fclose(fid);
ok = nfail == 0;
fprintf('\n%d check(s) failed. Report: results/validation_report.txt\n', nfail);
end

% =====================================================================
function ports = node(h)
% All port handles joined to port h by wiring (one electrical node).
% Branched Simscape lines report their ports only on some segments, so
% the line tree is rebuilt from 'LineChildren' and every block port in
% the same system whose position coincides with a vertex of the tree is
% taken as part of the node.  Repeated until no new ports are found
% (a port may carry several separate line trees).
sys = get_param(get_param(h,'Parent'),'Parent');
lines = find_system(sys,'SearchDepth',1,'FindAll','on','Type','line');
parentOf = containers.Map('KeyType','double','ValueType','double');
for l = lines(:)'
    ch = get_param(l,'LineChildren');
    for c = ch(:)', parentOf(c) = l; end
end
blks = find_system(sys,'SearchDepth',1,'Type','block');
blks = blks(~strcmp(blks, sys));
allP = []; allPos = zeros(0,2);
for k = 1:numel(blks)
    ph = get_param(blks{k},'PortHandles');
    for p = [ph.LConn ph.RConn]
        allP(end+1) = p; allPos(end+1,:) = get_param(p,'Position'); %#ok<AGROW>
    end
end
ports = h; done = [];
todo = h;
while ~isempty(todo)
    p = todo(1); todo(1) = []; done(end+1) = p; %#ok<AGROW>
    ln = get_param(p,'Line'); if ln == -1, continue; end
    up = ln;
    while isKey(parentOf, ln) && ~ismember(parentOf(ln), up)   % root of the tree (cycle-safe)
        ln = parentOf(ln); up(end+1) = ln; %#ok<AGROW>
    end
    stack = ln; ends = zeros(0,2); seenL = [];
    while ~isempty(stack)
        l = stack(end); stack(end) = [];
        if ismember(l, seenL), continue; end
        seenL(end+1) = l; %#ok<AGROW>
        q = get_param(l,'Points');
        ends = [ends; q(1,:); q(end,:)]; %#ok<AGROW>   % segment end points
        ch = get_param(l,'LineChildren'); stack = [stack; ch(:)]; %#ok<AGROW>
    end
    % a line terminates at the port tip, ~10 px from the port 'Position'
    % (port centre): take the nearest port within 15 px of each end point
    for e = 1:size(ends,1)
        dd = hypot(allPos(:,1)-ends(e,1), allPos(:,2)-ends(e,2));
        [dmin, k] = min(dd);
        if dmin <= 15 && ~ismember(allP(k), ports)
            ports(end+1) = allP(k); todo(end+1) = allP(k); %#ok<AGROW>
        end
    end
end
ports = unique(ports);
end
