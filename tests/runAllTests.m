function results = runAllTests()
% runAllTests  Run the full special-measure test suite, print a summary,
%   and write a JSON report to tests/test_report.json.
%
% Usage:
%   cd tests                  % or put the tests folder on the path
%   results = runAllTests();
% The test classes add the src/ folders they need through
% smtest.SmchdataFixture, so no other addpath is required.
%
% The report shows which tSm*.m files ran. For each file it gives the
% number of tests, the name and outcome of every test, and the time taken.
% It also lists any tSm*.m file that ran no test (for example a file that
% failed to load) and any test class that ran without a tSm*.m file.
% Failed tests keep their diagnostics. Per-test times are not stored, to
% keep the report short.

import matlab.unittest.TestSuite;
import matlab.unittest.TestRunner;
import matlab.unittest.plugins.DiagnosticsRecordingPlugin;

testDir = fileparts(mfilename('fullpath'));
addpath(testDir);

suite = TestSuite.fromFolder(testDir, 'IncludingSubfolders', false);

runner = TestRunner.withTextOutput;
runner.addPlugin(DiagnosticsRecordingPlugin);
results = runner.run(suite);

fprintf('\n--- Summary ---\n');
fprintf('Passed:  %d\n', sum([results.Passed]));
fprintf('Failed:  %d\n', sum([results.Failed]));
fprintf('Skipped: %d\n', sum([results.Incomplete]));

% --- Which tSm*.m files ran ---
[fileEntries, filesNotRun, otherTestClasses] = summarizeTestFiles(testDir, results);
printFileSummary(fileEntries, filesNotRun, otherTestClasses);

% --- Generate report for agent consumption ---
reportPath = fullfile(testDir, 'test_report.json');
failures = results([results.Failed]);
report = struct();
report.timestamp = char(datetime('now', 'Format', 'yyyy-MM-dd''T''HH:mm:ss'));
report.matlabRelease = version('-release');
report.total = numel(results);
report.passed = sum([results.Passed]);
report.failed = sum([results.Failed]);
report.skipped = sum([results.Incomplete]);
report.durationSeconds = sum([results.Duration]);
report.filesFound = numel(fileEntries);
report.filesRun = report.filesFound - numel(filesNotRun);
report.filesNotRun = filesNotRun;
report.otherTestClasses = otherTestClasses;
report.files = fileEntries;
report.failures = cell(1, numel(failures));

for k = 1:numel(failures)
    entry = struct();
    entry.name = failures(k).Name;
    entry.duration = failures(k).Duration;

    diagInfo = {};

    % --- Source 1: DiagnosticRecord from the recording plugin ---
    try
        details = failures(k).Details;
        if isstruct(details) && isfield(details, 'DiagnosticRecord')
            recs = details.DiagnosticRecord;
            for r = 1:numel(recs)
                rec = recs(r);
                evtStr = char(string(rec.Event));
                if contains(evtStr, 'Failed', 'IgnoreCase', true)
                    d = struct();
                    d.event = evtStr;
                    d.report = char(string(rec.Report));
                    diagInfo{end+1} = d; %#ok<AGROW>
                end
            end
        end
    catch
        % Details/DiagnosticRecord not available — fall through
    end

    % --- Source 2: re-run the single failed test, capture text output ---
    if isempty(diagInfo)
        try
            % Reconstruct a suite element from the test name
            testName = failures(k).Name;
            parts = split(testName, '/');
            rerunSuite = matlab.unittest.TestSuite.fromClass( ... %#ok<NASGU>
                meta.class.fromName(parts{1}), ...
                'ProcedureName', parts{2});
            captureRunner = matlab.unittest.TestRunner.withTextOutput; %#ok<NASGU>
            str = evalc('captureRunner.run(rerunSuite);');
            if ~isempty(str)
                d = struct();
                d.event = 'capturedOutput';
                d.report = strtrim(str);
                diagInfo{end+1} = d; %#ok<AGROW>
            end
        catch me
            d = struct();
            d.event = 'rerunError';
            d.identifier = char(me.identifier);
            d.message = char(me.message);
            stackLines = {};
            for s = 1:numel(me.stack)
                stackLines{end+1} = sprintf('%s (line %d)', ...
                    me.stack(s).name, me.stack(s).line); %#ok<AGROW>
            end
            d.stack = strjoin(stackLines, ' -> ');
            diagInfo{end+1} = d; %#ok<AGROW>
        end
    end

    entry.diagnostics = diagInfo;
    report.failures{k} = entry;
end

json = jsonencode(report, 'PrettyPrint', true);
fid = fopen(reportPath, 'w');
fwrite(fid, json);
fclose(fid);
fprintf('Report written to %s\n', reportPath);
end

function [fileEntries, filesNotRun, otherTestClasses] = summarizeTestFiles(testDir, results)
% summarizeTestFiles returns one entry per tSm*.m file in testDir with the
% tests it ran, the names of tSm*.m files that ran no test, and the names
% of test classes that ran without a tSm*.m file.
listing = dir(fullfile(testDir, 'tSm*.m'));
testClassNames = cellfun(@(testName) strtok(testName, '/'), {results.Name}, ...
    'UniformOutput', false);

fileEntries = cell(1, numel(listing));
fileClassNames = cell(1, numel(listing));
filesNotRun = {};
for k = 1:numel(listing)
    [~, className] = fileparts(listing(k).name);
    fileClassNames{k} = className;
    fileResults = results(strcmp(testClassNames, className));

    entry = struct();
    entry.file = listing(k).name;
    entry.ran = ~isempty(fileResults);
    entry.total = numel(fileResults);
    entry.passed = sum([fileResults.Passed]);
    entry.failed = sum([fileResults.Failed]);
    entry.skipped = sum([fileResults.Incomplete]);
    entry.durationSeconds = sum([fileResults.Duration]);
    entry.tests = arrayfun(@describeTest, fileResults, 'UniformOutput', false);
    fileEntries{k} = entry;

    if ~entry.ran
        filesNotRun{end+1} = listing(k).name; %#ok<AGROW>
    end
end

otherTestClasses = setdiff(unique(testClassNames), fileClassNames);
end

function entry = describeTest(result)
% describeTest returns the name and outcome of one test.
entry = struct();
entry.name = result.Name;
if result.Failed
    entry.status = 'failed';
elseif result.Incomplete
    entry.status = 'skipped';
else
    entry.status = 'passed';
end
end

function printFileSummary(fileEntries, filesNotRun, otherTestClasses)
% printFileSummary prints one line per tSm*.m file and warns about files
% that ran no test and about tests from classes without a tSm*.m file.
filesRun = numel(fileEntries) - numel(filesNotRun);
fprintf('\n--- Test files (%d of %d ran) ---\n', filesRun, numel(fileEntries));
for k = 1:numel(fileEntries)
    entry = fileEntries{k};
    fprintf('%-26s %4d tests  %4d passed  %4d failed  %4d skipped  %8.2f s\n', ...
        entry.file, entry.total, entry.passed, entry.failed, entry.skipped, ...
        entry.durationSeconds);
end

if ~isempty(filesNotRun)
    warning('runAllTests:filesNotRun', ...
        'These tSm*.m files ran no test; check that they load: %s', ...
        strjoin(filesNotRun, ', '));
end
if ~isempty(otherTestClasses)
    warning('runAllTests:otherTestClasses', ...
        'Tests also ran from classes without a tSm*.m file: %s', ...
        strjoin(otherTestClasses, ', '));
end
end
