#!/bin/bash
# Run backend RSpec tests in test environment
# Usage: bash scripts/test-backend.sh [rspec args]
# Example: bash scripts/test-backend.sh spec/models/donation_spec.rb

set -e

echo "🧪 Running backend tests in TEST environment..."
# The api container sets DATABASE_URL to the development database, and DATABASE_URL
# overrides database.yml. Point it at the test database, because specs truncate every table.
TEST_DATABASE_URL="postgresql://postgres:password@postgres:5432/donation_tracker_api_test"

docker-compose exec -T -e RAILS_ENV=test -e DATABASE_URL="$TEST_DATABASE_URL" api \
  bash -c "cd /app && bundle exec rspec $*"
