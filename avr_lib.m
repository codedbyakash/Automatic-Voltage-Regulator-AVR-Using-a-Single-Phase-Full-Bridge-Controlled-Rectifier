function L = avr_lib()
%AVR_LIB  Verified Simscape / Simscape Electrical library paths, port maps
%         and small helper functions used by the model-building scripts.
%
%   L = avr_lib();
%
%   All paths and port indices below were established on MATLAB R2024b
%   (Simscape 24.2, Simscape Electrical 24.2) by
%     * querying get_param(...,'PortConnectivity') / 'DialogParameters',
%     * compiling probe circuits (domain checks), and
%     * a DC probe circuit that confirmed thyristor anode/cathode polarity
%       (10 V source, 10 ohm, gate on -> +0.92 A through RConn1 -> RConn2).
%
%   PORT MAPS (LConn = left-side physical ports, RConn = right-side)
%   ---------------------------------------------------------------
%   Thyristor (Piecewise Linear)      LConn1 = G  (physical-signal gate)
%                                     RConn1 = A  (anode)
%                                     RConn2 = K  (cathode)
%   Synchronous Machine Round Rotor   LConn1 = fd+ (field, electrical)
%                                     LConn2 = fd- (field, electrical)
%                                     LConn3 = R   (rotor shaft, mech.)
%                                     LConn4 = C   (case, mech.)
%                                     RConn1 = pu  (measurement, PS output)
%                                     RConn2 = ~   (abc composite stator)
%                                     RConn3 = n   (stator neutral)
%   Voltage Sensor (foundation)       LConn1 = +, RConn1 = V (PS), RConn2 = -
%   Current Sensor (foundation)       LConn1 = +, RConn1 = I (PS), RConn2 = -
%   AC Voltage Source (foundation)    LConn1 = +, RConn1 = -  v = amp*sin(wt+shift)
%   Ideal Angular Velocity Source     LConn1 = R, RConn1 = S (PS), RConn2 = C
%   Circuit Breaker (Three-Phase)     LConn1 = control (PS), LConn2 = ~1, RConn1 = ~2
%   Current Sensor (Three-Phase)      LConn1 = ~1, RConn1 = I (PS), RConn2 = ~2
%   Phase Voltage Sensor (3-Ph)       LConn1 = ~,  RConn1 = V (PS), RConn2 = reference ~
%   Power Sensor (Three-Phase)        LConn1 = ~1, LConn2 = P, LConn3 = Q, RConn1 = ~2
%   RLC (Three-Phase)                 LConn1 = ~1, RConn1 = ~2

% ---------------------------------------------------------------- paths
L.thy     = sprintf('ee_lib/Semiconductors &\nConverters/Thyristor\n(Piecewise\nLinear)');
L.sm      = sprintf('ee_lib/Electromechanical/Synchronous/Synchronous Machine\nRound Rotor');
L.acv     = 'fl_lib/Electrical/Electrical Sources/AC Voltage Source';
L.res     = 'fl_lib/Electrical/Electrical Elements/Resistor';
L.ind     = 'fl_lib/Electrical/Electrical Elements/Inductor';
L.vsens   = 'ee_lib/Sensors & Transducers/Voltage Sensor';
L.isens   = 'ee_lib/Sensors & Transducers/Current Sensor';
L.eref    = sprintf('ee_lib/Connectors &\nReferences/Electrical Reference');
L.solver  = sprintf('nesl_utility/Solver\nConfiguration');
L.s2ps    = sprintf('nesl_utility/Simulink-PS\nConverter');
L.ps2s    = sprintf('nesl_utility/PS-Simulink\nConverter');
L.cport   = 'nesl_utility/Connection Port';
L.wsrc    = sprintf('fl_lib/Mechanical/Mechanical Sources/Ideal Angular\nVelocity Source');
L.mref    = sprintf('fl_lib/Mechanical/Rotational\nElements/Mechanical Rotational\nReference');
L.inertia = 'fl_lib/Mechanical/Rotational Elements/Inertia';
L.psterm  = 'fl_lib/Physical Signals/Sinks/PS Terminator';
L.brk3    = sprintf('ee_lib/Switches & Breakers/Circuit Breaker\n(Three-Phase)');
L.rlc3    = 'ee_lib/Passive/RLC Assemblies/RLC (Three-Phase)';
L.gn3     = sprintf('ee_lib/Connectors &\nReferences/Grounded Neutral\n(Three-Phase)');
L.pvs3    = sprintf('ee_lib/Sensors &\nTransducers/Phase Voltage Sensor\n(Three-Phase)');
L.cs3     = sprintf('ee_lib/Sensors &\nTransducers/Current Sensor\n(Three-Phase)');
L.pw3     = sprintf('ee_lib/Sensors &\nTransducers/Power Sensor\n(Three-Phase)');

% ------------------------------------------------------------ port maps
P.thy   = struct('G',{{'LConn',1}},'A',{{'RConn',1}},'K',{{'RConn',2}});
P.sm    = struct('fdp',{{'LConn',1}},'fdn',{{'LConn',2}},'R',{{'LConn',3}},'C',{{'LConn',4}}, ...
                 'pu',{{'RConn',1}},'abc',{{'RConn',2}},'n',{{'RConn',3}});
P.vsens = struct('p',{{'LConn',1}},'V',{{'RConn',1}},'n',{{'RConn',2}});
P.isens = struct('p',{{'LConn',1}},'I',{{'RConn',1}},'n',{{'RConn',2}});
P.acv   = struct('p',{{'LConn',1}},'n',{{'RConn',1}});
P.res   = struct('p',{{'LConn',1}},'n',{{'RConn',1}});
P.ind   = struct('p',{{'LConn',1}},'n',{{'RConn',1}});
P.eref  = struct('p',{{'LConn',1}});
P.solver= struct('p',{{'RConn',1}});
P.s2ps  = struct('in',{{'Inport',1}},'out',{{'RConn',1}});
P.ps2s  = struct('in',{{'LConn',1}},'out',{{'Outport',1}});
P.wsrc  = struct('R',{{'LConn',1}},'S',{{'RConn',1}},'C',{{'RConn',2}});
P.mref  = struct('p',{{'LConn',1}});
P.inertia = struct('p',{{'LConn',1}});
P.psterm= struct('p',{{'LConn',1}});
P.brk3  = struct('ctl',{{'LConn',1}},'a',{{'LConn',2}},'b',{{'RConn',1}});
P.rlc3  = struct('a',{{'LConn',1}},'b',{{'RConn',1}});
P.gn3   = struct('p',{{'LConn',1}});
P.pvs3  = struct('abc',{{'LConn',1}},'V',{{'RConn',1}},'ref',{{'RConn',2}});
P.cs3   = struct('a',{{'LConn',1}},'I',{{'RConn',1}},'b',{{'RConn',2}});
P.pw3   = struct('a',{{'LConn',1}},'P',{{'LConn',2}},'Q',{{'LConn',3}},'b',{{'RConn',1}});
L.P = P;

% -------------------------------------------------------------- helpers
L.add    = @addBlk;
L.ph     = @(blk,kind,name) portHandle(blk, P.(kind).(name));
L.sp     = @subPort;
L.wire   = @wire;
L.newsub = @newSub;
L.loadLibs = @loadLibs;
L.note   = @addNote;
L.cp     = @connPortInner;
end

function h = connPortInner(blk)
% The single conserving port of a Connection Port block (used for wiring
% INSIDE the subsystem that owns it).
ph = get_param(blk, 'PortHandles');
h  = [ph.LConn ph.RConn];
h  = h(1);
end

function addNote(sys, txt, pos, varargin)
% Text annotation; optional name/value pairs (e.g. 'FontSize',12).
a = Simulink.Annotation(sys, txt);
a.Position = pos;
a.HorizontalAlignment = 'left';
for k = 1:2:numel(varargin), a.(varargin{k}) = varargin{k+1}; end
end

% =====================================================================
function loadLibs()
libs = {'simulink','ee_lib','fl_lib','nesl_utility'};
for k = 1:numel(libs), load_system(libs{k}); end
end

function p = addBlk(sys, src, name, pos, varargin)
p = [sys '/' name];
add_block(src, p, 'Position', pos, varargin{:});
end

function h = portHandle(blk, spec)
ph = get_param(blk, 'PortHandles');
h  = ph.(spec{1})(spec{2});
end

function h = subPort(sub, portName)
% Handle of the subsystem port that corresponds to the inner port block
% named portName (Inport, Outport or Simscape Connection Port).
blk = [sub '/' portName];
bt  = get_param(blk, 'BlockType');
ph  = get_param(sub, 'PortHandles');
switch bt
    case 'Inport'
        h = ph.Inport(str2double(get_param(blk,'Port')));
    case 'Outport'
        h = ph.Outport(str2double(get_param(blk,'Port')));
    case 'PMIOPort'
        side = get_param(blk, 'Side');
        cps  = find_system(sub, 'SearchDepth', 1, 'BlockType', 'PMIOPort');
        cps  = cps(strcmp(get_param(cps,'Side'), side));
        num  = cellfun(@(c) str2double(get_param(c,'Port')), cps);
        [~, order] = sort(num);
        idx  = find(strcmp(cps(order), blk));
        if strcmpi(side,'Left'), h = ph.LConn(idx); else, h = ph.RConn(idx); end
    otherwise
        error('avr_lib:subPort','Block %s is not a port block.', blk);
end
end

function wire(sys, h1, h2)
% Physical (or signal) connection between two port handles.  Note: a line
% joining two Connection Port blocks directly cannot be branched later,
% so callers always route such nodes through a component port first.
add_line(sys, h1, h2, 'autorouting', 'smart');
end

function p = newSub(sys, name, pos, color)
p = [sys '/' name];
add_block('built-in/Subsystem', p, 'Position', pos);
if nargin > 3 && ~isempty(color), set_param(p, 'BackgroundColor', color); end
end
