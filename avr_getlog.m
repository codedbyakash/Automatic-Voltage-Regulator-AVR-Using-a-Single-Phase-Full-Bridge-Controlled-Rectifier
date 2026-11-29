function [t, v] = avr_getlog(out, name)
%AVR_GETLOG  Return time vector and N-by-k value matrix of a To Workspace
%            ('Structure With Time') log stored in a SimulationOutput.
s = out.(name);
t = s.time(:);
v = s.signals.values;
if ndims(v) == 3                       % k-by-1-by-N  ->  N-by-k
    v = permute(v, [3 1 2]);
end
v = reshape(v, numel(t), []);
end
