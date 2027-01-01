#!/bin/bash
# Tests for deploy.sh, deploy-backend.sh and rollback.sh
#
# Runs copies of the scripts in a throwaway git repo with a fake docker
# command, so it never touches real containers, backups or servers.

SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPTS_DIR/test-runner.sh"

echo "Testing deploy.sh, deploy-backend.sh and rollback.sh"
echo "===================================================="

SANDBOX=$(mktemp -d)
trap 'rm -rf "$SANDBOX"' EXIT

# Creates a repo whose latest commit changes the given file.
setup_repo() {
    local changed_file=$1
    REPO=$(mktemp -d "$SANDBOX/repo.XXXXXX")
    mkdir -p "$REPO/scripts" "$REPO/bin" "$REPO/$(dirname "$changed_file")"
    cp "$SCRIPTS_DIR/deploy.sh" "$SCRIPTS_DIR/deploy-backend.sh" "$SCRIPTS_DIR/rollback.sh" "$REPO/scripts/"
    printf '#!/bin/bash\nexit 0\n' > "$REPO/scripts/health-check.sh"
    printf '#!/bin/bash\necho "FAKE FRONTEND DEPLOY"\n' > "$REPO/scripts/deploy-frontend.sh"
    printf 'services:\n  postgres:\n  api:\n' > "$REPO/docker-compose.prod.yml"

    # Like the real compose file, the fake only knows "postgres" and "api".
    cat > "$REPO/bin/docker" <<'FAKE'
#!/bin/bash
echo "docker $*" >> "$DOCKER_LOG"
case "$*" in
  images) [ -n "$PREVIOUS_IMAGE" ] && echo "donation-tracker-api $PREVIOUS_IMAGE" ;;
  *"exec -T postgres pg_dump"*) [ -n "$FAIL_DUMP" ] && exit 1; echo "-- fake dump" ;;
  *"exec -T db "*) echo 'service "db" is not running' >&2; exit 1 ;;
esac
exit 0
FAKE
    chmod +x "$REPO/bin/docker"

    export DOCKER_LOG="$REPO/docker.log"
    : > "$DOCKER_LOG"
    (
        cd "$REPO" || exit 1
        git init -q .
        printf 'bin/\nbackups/\ndocker.log\n' > .gitignore
        git add -A
        git -c user.name=t -c user.email=t@example.com commit -qm "first"
        echo "change" >> "$changed_file"
        git add -A
        git -c user.name=t -c user.email=t@example.com commit -qm "second"
    )
}

run_script() {
    local script=$1
    shift
    (cd "$REPO" && PATH="$REPO/bin:$PATH" BACKUP_DIR="$REPO/backups" bash "scripts/$script" "$@" 2>&1 < /dev/null)
}

run_rollback() {
    (cd "$REPO" && PATH="$REPO/bin:$PATH" bash scripts/rollback.sh backend 2>&1 <<< "y")
}

test_backend_change_deploys_backend() {
    setup_repo "donation_tracker_api/app/example.rb"
    assert_contains "DEPLOYING BACKEND" "$(run_script deploy.sh --dry-run)" "deploy.sh deploys the backend when backend files changed"
}

test_backend_change_skips_frontend() {
    setup_repo "donation_tracker_api/app/example.rb"
    assert_contains "Frontend will be skipped" "$(run_script deploy.sh --dry-run)" "deploy.sh skips the frontend when only backend files changed"
}

test_frontend_change_deploys_frontend() {
    setup_repo "donation_tracker_frontend/src/example.ts"
    assert_contains "FAKE FRONTEND DEPLOY" "$(run_script deploy.sh --dry-run)" "deploy.sh deploys the frontend when frontend files changed"
}

test_no_change_deploys_nothing() {
    setup_repo "docs/example.md"
    assert_contains "Nothing to deploy" "$(run_script deploy.sh --dry-run)" "deploy.sh stops when nothing deployable changed"
}

test_force_backend_deploys_backend() {
    setup_repo "docs/example.md"
    assert_contains "DEPLOYING BACKEND" "$(run_script deploy.sh --dry-run --force-backend)" "deploy.sh --force-backend deploys the backend"
}

test_backup_has_content() {
    setup_repo "donation_tracker_api/app/example.rb"
    run_script deploy-backend.sh > /dev/null || true
    assert_contains "fake dump" "$(cat "$REPO"/backups/db_backup_*.sql 2>/dev/null)" "deploy-backend.sh saves a database backup"
}

test_failed_backup_stops_deploy() {
    setup_repo "donation_tracker_api/app/example.rb"
    FAIL_DUMP=1 run_script deploy-backend.sh > /dev/null || true
    assert_equals "0" "$(grep -c 'build api' "$DOCKER_LOG")" "deploy-backend.sh does not build after a failed backup"
}

test_failed_backup_leaves_no_file() {
    setup_repo "donation_tracker_api/app/example.rb"
    FAIL_DUMP=1 run_script deploy-backend.sh > /dev/null || true
    assert_equals "0" "$(find "$REPO/backups" -name 'db_backup_*' 2>/dev/null | wc -l | tr -d ' ')" "deploy-backend.sh removes the empty file after a failed backup"
}

test_no_migrations_are_skipped() {
    setup_repo "donation_tracker_api/app/example.rb"
    run_script deploy-backend.sh > /dev/null || true
    assert_equals "0" "$(grep -c 'db:migrate' "$DOCKER_LOG")" "deploy-backend.sh skips migrations when there are none"
}

test_new_migrations_run() {
    setup_repo "donation_tracker_api/db/migrate/20260101000000_example.rb"
    run_script deploy-backend.sh > /dev/null || true
    assert_equals "1" "$(grep -c 'db:migrate' "$DOCKER_LOG")" "deploy-backend.sh runs new migrations"
}

test_waits_for_healthy_container() {
    setup_repo "donation_tracker_api/app/example.rb"
    run_script deploy-backend.sh > /dev/null || true
    assert_contains "--wait" "$(grep 'up -d' "$DOCKER_LOG")" "deploy-backend.sh waits for the API to become healthy"
}

test_backup_can_replace_existing_tables() {
    setup_repo "donation_tracker_api/app/example.rb"
    run_script deploy-backend.sh > /dev/null || true
    assert_contains "--clean --if-exists" "$(grep 'pg_dump' "$DOCKER_LOG")" "deploy-backend.sh makes a backup that can replace existing tables"
}

test_rollback_restore_uses_postgres_service() {
    setup_repo "donation_tracker_api/app/example.rb"
    local output
    output=$(PREVIOUS_IMAGE=$(git -C "$REPO" rev-parse --short HEAD~1) run_rollback) || true
    assert_contains "exec -T postgres psql" "$output" "rollback.sh shows a restore command for the postgres service"
}

test_manual_rollback_recreates_container() {
    setup_repo "donation_tracker_api/app/example.rb"
    local output
    output=$(run_rollback) || true
    assert_contains "up -d api" "$output" "rollback.sh manual steps recreate the container so the old image is used"
}

test_backend_change_deploys_backend
test_backend_change_skips_frontend
test_frontend_change_deploys_frontend
test_no_change_deploys_nothing
test_force_backend_deploys_backend
test_backup_has_content
test_failed_backup_stops_deploy
test_failed_backup_leaves_no_file
test_no_migrations_are_skipped
test_new_migrations_run
test_waits_for_healthy_container
test_backup_can_replace_existing_tables
test_rollback_restore_uses_postgres_service
test_manual_rollback_recreates_container

print_results
