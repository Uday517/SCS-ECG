function run_all_tests()
%RUN_ALL_TESTS Run the skeleton checks. Must pass before every merge.
%   There is no CI for MATLAB in this course, so this is the gate.

root = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'test'));

tests = {@test_config, @test_generator, @test_detector, ...
         @test_asystole, @test_pipeline, @test_noise, @test_quality, ...
         @test_fiducial, @test_rhythms, @test_alarm_state, @test_vf, ...
         @test_supervisor, @test_eventlog, @test_audio, @test_access, ...
         @test_session, @test_monitor_ui, @test_demo, @test_ptbxl, ...
         @test_demo_patients, @test_mitbih, @test_lead_selection, ...
         @test_wall, @test_traceability};

count = 0;
for k = 1:numel(tests)
    count = count + tests{k}();
end
fprintf('OK: %d checks passed.\n', count);
end
