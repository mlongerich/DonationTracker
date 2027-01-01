#!/usr/bin/env bash
# Saves a daily compressed backup of the production database on the server.
#
# Usage (from cron, see deployment/DEPLOYMENT-DOCKER.md):
#   deployment/scripts/db-backup.sh
#
# Settings (environment):
#   DB_BACKUP_DIR        Where backups go (default: ~/backups/daily)
#   DB_BACKUP_KEEP_DAYS  Days to keep them (default: 30)
#   DB_CONTAINER         Postgres container (default: donation-tracker-postgres)
#
# A backup only gets its final name once the dump is complete. Old backups are
# removed only after a new one succeeded, and only files named daily_*.sql.gz.
# Exits non-zero when the backup fails.

set -euo pipefail
umask 077

BACKUP_DIR="${DB_BACKUP_DIR:-$HOME/backups/daily}"
KEEP_DAYS="${DB_BACKUP_KEEP_DAYS:-30}"
CONTAINER="${DB_CONTAINER:-donation-tracker-postgres}"

log() {
  echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) db-backup: $1"
}

mkdir -p "$BACKUP_DIR"
backup="$BACKUP_DIR/daily_$(date -u +%Y%m%d_%H%M%S).sql.gz"
partial="$backup.partial"
trap 'rm -f "$partial"' EXIT

if ! docker exec "$CONTAINER" sh -c 'pg_dump --clean --if-exists -U "$POSTGRES_USER" "$POSTGRES_DB"' < /dev/null | gzip > "$partial"; then
  log "FAILED, pg_dump did not finish" >&2
  exit 1
fi

if ! gunzip -c "$partial" | tail -n 10 | grep "PostgreSQL database dump complete" > /dev/null; then
  log "FAILED, the dump is incomplete" >&2
  exit 1
fi

mv "$partial" "$backup"
find "$BACKUP_DIR" -maxdepth 1 -type f -name 'daily_*.sql.gz' -mtime "+$KEEP_DAYS" -delete
log "saved $backup ($(du -h "$backup" | cut -f1))"
