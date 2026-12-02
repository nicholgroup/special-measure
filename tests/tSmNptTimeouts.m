classdef tSmNptTimeouts < matlab.unittest.TestCase
% Tests for smasetNptTimeouts and smaclearNptTimeouts, which store and
% clear the NPT shot period and the ATS9440 trigger timeout in smdata for
% smcATS9440_NPT.
%
% No hardware and no ATSApi library are used. The global smdata is saved
% before each test and restored afterwards, instead of being wiped as in
% SmchdataFixture, so running these tests cannot clear a live rack.

    methods (TestClassSetup)
        function addPaths(~)
            smtest.SmchdataFixture.addSrcPaths();
        end
    end

    methods (TestMethodSetup)
        function installRack(tc)
            global smdata; %#ok<GVMIS>
            tc.addTeardown(@restoreSmdata, smdata);

            smdata = struct();
            smdata.inst = struct( ...
                'name', {'qdot', 'ATS9440'}, ...
                'device', {'qdot', 'ATS9440'}, ...
                'data', {struct(), struct('mask', [1 0 1])});
            smdata.channels = struct([]);
        end
    end

    methods (Test, TestTags = {'Unit', 'nptTimeouts'})

        function autoModeShortShot(tc)
            global smdata; %#ok<GVMIS>
            shotPeriod = 50e-6;
            timing = smasetNptTimeouts(2, shotPeriod);

            tc.verifyEqual(timing.trigTimeout, 10 + 2*shotPeriod, 'AbsTol', 1e-12);
            tc.verifyEqual(timing.trigMode, 'auto');
            tc.verifyEqual(smdata.inst(2).data.shotPeriod, shotPeriod);
            tc.verifyEqual(smdata.inst(2).data.trigTimeout, timing.trigTimeout);
        end

        function autoModeLongShot(tc)
            % Shots longer than the former fixed 10 s get a longer timeout.
            timing = smasetNptTimeouts(2, 12);

            tc.verifyEqual(timing.trigTimeout, 34, 'AbsTol', 1e-12);
            tc.verifyGreaterThan(timing.trigTimeout, timing.shotPeriod);
        end

        function autoModeAtCardLimit(tc)
            % 10 s + 2*1795 s is exactly the 3600 s ATS9440 limit.
            timing = smasetNptTimeouts(2, 1795);

            tc.verifyEqual(timing.trigTimeout, 3600);
        end

        function offModeDisablesAutoTrigger(tc)
            global smdata; %#ok<GVMIS>
            timing = smasetNptTimeouts(2, 12, "off");

            tc.verifyEqual(timing.trigTimeout, 0);
            tc.verifyEqual(timing.trigMode, 'off');
            tc.verifyEqual(smdata.inst(2).data.trigTimeout, 0);
            tc.verifyEqual(smdata.inst(2).data.shotPeriod, 12);
        end

        function acceptsNameAndTextForms(tc)
            global smdata; %#ok<GVMIS>
            smasetNptTimeouts('ATS9440', 1e-3, 'off');
            tc.verifyEqual(smdata.inst(2).data.trigTimeout, 0);

            smasetNptTimeouts("ATS9440", 2e-3, 'auto');
            tc.verifyEqual(smdata.inst(2).data.shotPeriod, 2e-3);
            tc.verifyEqual(smdata.inst(2).data.trigTimeout, 10 + 2*2e-3, 'AbsTol', 1e-12);
        end

        function storesIntegerInputAsDouble(tc)
            global smdata; %#ok<GVMIS>
            timing = smasetNptTimeouts(2, int32(12));

            tc.verifyClass(smdata.inst(2).data.shotPeriod, 'double');
            tc.verifyClass(timing.trigTimeout, 'double');
            tc.verifyEqual(timing.trigTimeout, 34);
        end

        function leavesOtherFieldsAndInstruments(tc)
            global smdata; %#ok<GVMIS>
            smasetNptTimeouts(2, 1e-3);

            tc.verifyEqual(smdata.inst(2).data.mask, [1 0 1]);
            tc.verifyFalse(isfield(smdata.inst(1).data, 'trigTimeout'));
            tc.verifyNumElements(smdata.inst, 2);
        end

        function rejectsBadShotPeriod(tc)
            global smdata; %#ok<GVMIS>
            badValues = {0, -1, NaN, Inf, [1 2], [], true, '5', 1i};
            for k = 1:numel(badValues)
                verifyValidationError(tc, @() smasetNptTimeouts(2, badValues{k}), ...
                    sprintf('bad shotPeriod #%d', k));
            end
            tc.verifyFalse(isfield(smdata.inst(2).data, 'shotPeriod'));
        end

        function rejectsUnknownMode(tc)
            verifyValidationError(tc, @() smasetNptTimeouts(2, 1e-3, "manual"), 'mode "manual"');
            verifyValidationError(tc, @() smasetNptTimeouts(2, 1e-3, "Off"), 'mode "Off"');
        end

        function rejectsShotBeyondCardLimit(tc)
            % 10 s + 2*1800 s exceeds the 3600 s ATS9440 limit; "off" works.
            tc.verifyError(@() smasetNptTimeouts(2, 1800), 'smasetNptTimeouts:shotTooLong');

            timing = smasetNptTimeouts(2, 1800, "off");
            tc.verifyEqual(timing.trigTimeout, 0);
        end

        function rejectsUnknownInstrument(tc)
            global smdata; %#ok<GVMIS>
            tc.verifyError(@() smasetNptTimeouts(99, 1e-3), 'smasetNptTimeouts:badInst');
            tc.verifyError(@() smasetNptTimeouts(0, 1e-3), 'smasetNptTimeouts:badInst');
            tc.verifyError(@() smasetNptTimeouts(1.5, 1e-3), 'smasetNptTimeouts:badInst');

            % sminstlookup warns and prints "Invalid instrument" for an unknown name.
            warningState = warning('off', 'all');
            tc.addTeardown(@warning, warningState);
            tc.verifyError(@() smasetNptTimeouts('noSuchInst', 1e-3), 'smasetNptTimeouts:badInst');
            tc.verifyNumElements(smdata.inst, 2);
        end

        function clearEmptiesBothFields(tc)
            global smdata; %#ok<GVMIS>
            smasetNptTimeouts(2, 12);
            smaclearNptTimeouts('ATS9440');

            tc.verifyEmpty(smdata.inst(2).data.shotPeriod);
            tc.verifyEmpty(smdata.inst(2).data.trigTimeout);
            tc.verifyEqual(smdata.inst(2).data.mask, [1 0 1]);
        end

        function clearRejectsUnknownInstrument(tc)
            tc.verifyError(@() smaclearNptTimeouts(99), 'smaclearNptTimeouts:badInst');
        end
    end
end

function verifyValidationError(tc, fcn, label)
% Pass only for an argument-validation error, not for an unrelated failure.
try
    fcn();
    tc.verifyFail(sprintf('%s: expected an argument validation error.', label));
catch err
    tc.verifyTrue(startsWith(err.identifier, 'MATLAB:validat'), ...
        sprintf('%s: unexpected error %s (%s)', label, err.identifier, err.message));
end
end

function restoreSmdata(savedSmdata)
% Put back whatever global smdata existed before the test.
global smdata; %#ok<GVMIS>
smdata = savedSmdata;
end
