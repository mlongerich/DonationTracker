#!/bin/bash
# Tests for deployment/scripts/db-backup.sh
#
# Uses a fake docker command and a temp folder, so it never touches a real
# database or real backups.

SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPTS_DIR/test-runner.sh"

echo "Testing db-backup.sh"
echo "===================="

SANDBOX=$(mktemp -d)
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/bin"
cat > "$SANDBOX/bin/docker" <<'FAKE'
#!/bin/bash
[ -n "$FAIL_DUMP" ] && exit 1
echo "-- fake dump"
[ -n "$CUT_DUMP" ] || echo "-- PostgreSQL database dump complete"
FAKE
chmod +x "$SANDBOX/bin/docker"

setup() {
    BACKUPS=$(mktemp -d "$SANDBOX/backups.XXXXXX")
}

run_backup() {
    PATH="$SANDBOX/bin:$PATH" DB_BACKUP_DIR="$BACKUPS" bash "$SCRIPTS_DIR/../deployment/scripts/db-backup.sh" 2>&1
}

count_files() {
    find "$BACKUPS" -type f | wc -l | tr -d ' '
}

test_saves_the_dump() {
    setup
    run_backup > /dev/null || true
    assert_contains "fake dump" "$(gunzip -c "$BACKUPS"/daily_*.sql.gz 2>/dev/null)" "saves a compressed dump"
}

test_failed_dump_leaves_no_file() {
    setup
    FAIL_DUMP=1 run_backup > /dev/null || true
    assert_equals "0" "$(count_files)" "leaves no file when the dump fails"
}

test_failed_dump_exits_non_zero() {
    setup
    local status=0
    FAIL_DUMP=1 run_backup > /dev/null || status=$?
    assert_equals "1" "$status" "exits with an error when the dump fails"
}

test_incomplete_dump_is_rejected() {
    setup
    CUT_DUMP=1 run_backup > /dev/null || true
    assert_equals "0" "$(count_files)" "rejects a dump that was cut short"
}

test_old_backups_are_removed() {
    setup
    touch -t 202001010000 "$BACKUPS/daily_20200101_000000.sql.gz"
    run_backup > /dev/null || true
    assert_equals "1" "$(count_files)" "removes daily backups past the keep limit"
}

test_other_files_are_kept() {
    setup
    touch -t 202001010000 "$BACKUPS/db_backup_20200101-pre-change.sql"
    run_backup > /dev/null || true
    assert_equals "2" "$(count_files)" "never removes files it did not make"
}

test_failed_dump_keeps_old_backups() {
    setup
    touch -t 202001010000 "$BACKUPS/daily_20200101_000000.sql.gz"
    FAIL_DUMP=1 run_backup > /dev/null || true
    assert_equals "1" "$(count_files)" "keeps old backups when the new one fails"
}

test_saves_the_dump
test_failed_dump_leaves_no_file
test_failed_dump_exits_non_zero
test_incomplete_dump_is_rejected
test_old_backups_are_removed
test_other_files_are_kept
test_failed_dump_keeps_old_backups

print_results
