function timing = smasetNptTimeouts(inst, shotPeriod, trigMode)
% smasetNptTimeouts  Store the NPT shot period and trigger timeout in smdata.
%
% Syntax:
%   timing = smasetNptTimeouts(inst, shotPeriod)
%   timing = smasetNptTimeouts(inst, shotPeriod, trigMode)
%
% Writes two fields of smdata.inst(inst).data that smcATS9440_NPT reads:
%   shotPeriod   [s] one shot: the longest AWG time from one readout
%                trigger to the next, e.g. prepare + operation (with its
%                pg.nrep repeats) + readout. Do not multiply by nloop:
%                arming (operation 4) multiplies by the record count to
%                size the DMA buffer wait.
%   trigTimeout  [s] hardware auto-trigger timeout, applied when the card
%                is configured (operation 5). It must also cover the delay
%                from arming to the first trigger (mask and pulse-line
%                start), so a value just above shotPeriod is not enough.
%
% Inputs:
%   inst        ATS9440 instrument index or name (see sminstlookup).
%   shotPeriod  Positive scalar time in seconds, for the longest shot of
%               the scan.
%   trigMode    "auto" (default): trigTimeout = 10 s + 2*shotPeriod. Short
%               shots keep the former 10 s, and long shots never
%               auto-trigger.
%               "off": trigTimeout = 0. The card waits for every trigger,
%               and a missing trigger ends the scan with a buffer timeout
%               instead of an auto-triggered record. AlazarTech recommends
%               0 once triggering is stable.
%               Both names are lower case.
%
% Outputs:
%   timing      Struct with fields shotPeriod, trigTimeout and trigMode,
%               to save with the scan configuration.
%
% Call it before fConfSeq2_NPT, which configures the card immediately, or
% at least before smrun, which configures it again. The fields persist in
% smdata like data.mask: call this for every scan, and call
% smaclearNptTimeouts to return to the driver's legacy behavior.
% The buffer wait assumes that the AWG delivers every requested record and
% that the first trigger follows the pulse-line start within 10 s.

arguments
    inst
    shotPeriod (1, 1) {mustBeNumeric, mustBeReal, mustBeFinite, mustBePositive}
    trigMode (1, 1) string {mustBeMember(trigMode, ["auto", "off"])} = "auto"
end

global smdata; %#ok<GVMIS> Special Measure keeps the rack in a global.

% The 3600 s limit is also checked in smcATS9440_NPT (getTrigTimeout).
armAllowance = 10;      % [s] arm to first trigger: mask, PulseLine start
shotMargin = 2;         % headroom on the nominal shot period
maxTrigTimeout = 3600;  % [s] ATS9440 limit (datasheet v1.4P)

shotPeriod = double(shotPeriod);
if trigMode == "auto"
    trigTimeout = armAllowance + shotMargin*shotPeriod;
else
    trigTimeout = 0;
end

if trigTimeout > maxTrigTimeout
    error('smasetNptTimeouts:shotTooLong', ...
        ['The automatic trigger timeout (%g s) exceeds the ATS9440 limit ' ...
         'of %d s. Use trigMode "off".'], trigTimeout, maxTrigTimeout);
end

% sminstlookup only warns about an unknown name, so check its result here.
if isstring(inst)
    inst = char(inst);
end
instIndex = sminstlookup(inst);
isValidIndex = isscalar(instIndex) && instIndex == round(instIndex) ...
    && instIndex >= 1 && instIndex <= numel(smdata.inst);
if ~isValidIndex
    error('smasetNptTimeouts:badInst', ...
        'Pass exactly one existing ATS9440 instrument index or name.');
end

smdata.inst(instIndex).data.shotPeriod = shotPeriod;
smdata.inst(instIndex).data.trigTimeout = trigTimeout;

timing = struct('shotPeriod', shotPeriod, 'trigTimeout', trigTimeout, ...
    'trigMode', char(trigMode));
end
