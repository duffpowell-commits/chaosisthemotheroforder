extends RefCounted
## Controlled regression fixture for the test runner (Dec 1, 2026). Not a real test: tools/test_runner_selftest.sh
## runs it through tests/run_tests.gd -- --fixture and expects exactly 1 pass and 1 fail.
## test_hits_a_script_error never calls check(); it stops on a script error. The pre-Dec-1 runner counted that as passed.

var harness: Object


func bind(h: Object) -> void:
	harness = h


func test_clean_passes() -> void:
	harness.check(1 + 1 == 2, "arithmetic still works")


func test_hits_a_script_error() -> void:
	var missing = null
	harness.check(missing.value == 1, "unreachable: the line above is a script error")
