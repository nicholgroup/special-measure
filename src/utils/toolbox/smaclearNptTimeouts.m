function smaclearNptTimeouts(inst)
% smaclearNptTimeouts  Empty the NPT timing fields set by smasetNptTimeouts.
%
% Syntax:
%   smaclearNptTimeouts(inst)
%
% Sets smdata.inst(inst).data.shotPeriod and .trigTimeout to []. The
% smcATS9440_NPT driver then uses its legacy behavior again: a 10 s
% trigger timeout at the next configure and the legacy buffer estimate at
% the next arm. Use it in a notebook cleanup, or before a scan that does
% not call smasetNptTimeouts, so values from an earlier scan cannot carry
% over.
%
% Inputs:
%   inst  ATS9440 instrument index or name (see sminstlookup).

global smdata; %#ok<GVMIS> Special Measure keeps the rack in a global.

% sminstlookup only warns about an unknown name, so check its result here.
if isstring(inst)
    inst = char(inst);
end
instIndex = sminstlookup(inst);
isValidIndex = isscalar(instIndex) && instIndex == round(instIndex) ...
    && instIndex >= 1 && instIndex <= numel(smdata.inst);
if ~isValidIndex
    error('smaclearNptTimeouts:badInst', ...
        'Pass exactly one existing ATS9440 instrument index or name.');
end

smdata.inst(instIndex).data.shotPeriod = [];
smdata.inst(instIndex).data.trigTimeout = [];
end
