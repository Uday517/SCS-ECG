function n = test_demo()
%TEST_DEMO The demo sequence behaves as the script promises (end to end).
%   If this test fails, the demonstration is not ready: the same engine and
%   the same scenarios run here.
n = 0;
ok = demo_sequence('quiet');
assert(ok, 'demo rehearsal failed: a scenario did not behave as specified');
n = n + 1;
end
