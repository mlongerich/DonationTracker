#!/usr/bin/env bash
# Runs the Stripe donation sync on the production server.
#
# Calls the running API container on the server's loopback port, so no extra
# Rails process starts (the API container has little spare memory).
#
# Usage (from cron, see docs/stripe-sync.md):
#   deployment/scripts/stripe-sync.sh [path/to/.env]
#
# Reads STRIPE_SYNC_TOKEN from the environment, or from the .env file that
# docker-compose.prod.yml uses (default: the repo root's .env).
# Exits non-zero when the sync fails, so cron mails or logs the failure.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${1:-$SCRIPT_DIR/../../.env}"
API_URL="${STRIPE_SYNC_URL:-http://127.0.0.1:3001/internal/stripe/sync}"

if [ -z "${STRIPE_SYNC_TOKEN:-}" ] && [ -r "$ENV_FILE" ]; then
  STRIPE_SYNC_TOKEN="$(grep -E '^STRIPE_SYNC_TOKEN=' "$ENV_FILE" | tail -n 1 | cut -d= -f2- | tr -d '"'"'"'')"
fi

if [ -z "${STRIPE_SYNC_TOKEN:-}" ]; then
  echo "$(date -Is) stripe-sync: STRIPE_SYNC_TOKEN not set (looked in $ENV_FILE)" >&2
  exit 1
fi

echo "$(date -Is) stripe-sync: starting"
curl --fail-with-body --silent --show-error --max-time 300 --noproxy 127.0.0.1,localhost \
  -X POST \
  -H "Authorization: Bearer ${STRIPE_SYNC_TOKEN}" \
  "$API_URL"
echo
echo "$(date -Is) stripe-sync: done"
