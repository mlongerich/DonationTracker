#!/bin/bash
# Tests for pre-commit-frontend.sh script

# Source the test framework
source "$(dirname "$0")/test-runner.sh"

echo "Testing pre-commit-frontend.sh script"
echo "======================================"

# Test 1: Script should exist and be executable
test_script_exists() {
    local script_path="$(dirname "$0")/pre-commit-frontend.sh"

    if [[ -f "$script_path" && -x "$script_path" ]]; then
        assert_equals "true" "true" "Script exists and is executable"
    else
        assert_equals "true" "false" "Script exists and is executable"
    fi
}

# Test 2: Script should run ESLint
test_runs_eslint() {
    local script_path="$(dirname "$0")/pre-commit-frontend.sh"
    local output=$(bash "$script_path" 2>&1)

    assert_contains "ESLint" "$output" "Script runs ESLint"
}

# Test 3: Script should run Prettier
test_runs_prettier() {
    local script_path="$(dirname "$0")/pre-commit-frontend.sh"
    local output=$(bash "$script_path" 2>&1)

    assert_contains "Prettier" "$output" "Script runs Prettier"
}

# Test 4: Script should run TypeScript checks
test_runs_typescript() {
    local script_path="$(dirname "$0")/pre-commit-frontend.sh"
    local output=$(bash "$script_path" 2>&1)

    assert_contains "TypeScript" "$output" "Script runs TypeScript checks"
}

# Test 5: Script should run in the correct directory
test_runs_in_frontend_directory() {
    local script_path="$(dirname "$0")/pre-commit-frontend.sh"
    local output=$(bash "$script_path" 2>&1)

    assert_contains "donation_tracker_frontend" "$output" "Script runs in frontend directory"
}

# Runs the script with fake npm and npx commands and prints its exit code.
# The fakes fail when their arguments contain $1. They also print 200 lines, because
# truncated output must not change the result.
exit_code_when_failing() {
    local fake_bin=$(mktemp -d)
    local script_path="$(dirname "$0")/pre-commit-frontend.sh"

    cat > "$fake_bin/npm" <<'FAKE'
#!/bin/bash
seq 200
[[ -n "$FAIL_ON" && "$*" == *"$FAIL_ON"* ]] && exit 1
# Prettier only finds src/ when it runs inside the frontend directory
[[ "$*" == *prettier* && ! -d src ]] && exit 2
exit 0
FAKE
    cp "$fake_bin/npm" "$fake_bin/npx"
    chmod +x "$fake_bin/npm" "$fake_bin/npx"

    FAIL_ON="$1" PATH="$fake_bin:$PATH" bash "$script_path" > /dev/null 2>&1
    echo $?
    rm -rf "$fake_bin"
}

# Test 6: Script should pass when every check passes
test_passes_when_all_checks_pass() {
    assert_equals "0" "$(exit_code_when_failing "")" "Script passes when all checks pass"
}

# Tests 7 to 10: Script should fail when any single check fails
test_fails_when_eslint_fails() {
    assert_equals "1" "$(exit_code_when_failing "lint")" "Script fails when ESLint fails"
}

test_fails_when_prettier_fails() {
    assert_equals "1" "$(exit_code_when_failing "prettier")" "Script fails when Prettier fails"
}

test_fails_when_typescript_fails() {
    assert_equals "1" "$(exit_code_when_failing "tsc")" "Script fails when TypeScript fails"
}

test_fails_when_jest_fails() {
    assert_equals "1" "$(exit_code_when_failing "test:ci")" "Script fails when Jest fails"
}

# Run tests one at a time (following single test TDD rule)
test_script_exists
test_runs_eslint
test_runs_prettier
test_runs_typescript
test_runs_in_frontend_directory
test_passes_when_all_checks_pass
test_fails_when_eslint_fails
test_fails_when_prettier_fails
test_fails_when_typescript_fails
test_fails_when_jest_fails

# Show results
print_results