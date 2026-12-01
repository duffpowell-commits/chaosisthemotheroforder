#!/usr/bin/env bash
# Proves tests/run_tests.gd fails a test that hits a script error (it used to count it as passed).
# Runs tests/fixtures/false_green_fixture.gd: expects "1 passed, 1 failed", exit 1, and the FAIL line.
set -u
cd "$(dirname "$0")/.."
out=$(godot --headless --path . --script tests/run_tests.gd -- --fixture res://tests/fixtures/false_green_fixture.gd 2>&1)
code=$?
ok=1
echo "$out" | grep -q "^1 passed, 1 failed$" || { echo "expected '1 passed, 1 failed'"; ok=0; }
echo "$out" | grep -q "^FAIL test_hits_a_script_error$" || { echo "expected the script-error test to FAIL"; ok=0; }
echo "$out" | grep -q "^FAIL test_clean_passes$" && { echo "the clean test must pass"; ok=0; }
[ "$code" -eq 1 ] || { echo "expected exit 1, got $code"; ok=0; }
if [ $ok -eq 1 ]; then echo "RUNNER SELFTEST PASS"; else echo "$out" | tail -15; echo "RUNNER SELFTEST FAIL"; exit 1; fi
