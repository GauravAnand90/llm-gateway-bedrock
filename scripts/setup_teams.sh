#!/usr/bin/env bash
# Creates two teams with budgets and model access, then one API key per team.
# Usage: ./scripts/setup_teams.sh   (reads LITELLM_MASTER_KEY from .env)
set -euo pipefail

source "$(dirname "$0")/../.env"
GW="${GATEWAY_URL:-http://localhost:4000}"
AUTH="Authorization: Bearer ${LITELLM_MASTER_KEY}"

create_team() {
  local alias="$1" budget="$2" models="$3"
  curl -s -X POST "$GW/team/new" -H "$AUTH" -H "Content-Type: application/json" \
    -d "{\"team_alias\": \"$alias\", \"max_budget\": $budget, \"budget_duration\": \"30d\", \"models\": $models}" \
    | python3 -c 'import sys,json; print(json.load(sys.stdin)["team_id"])'
}

create_key() {
  local team_id="$1" alias="$2" rpm="$3"
  curl -s -X POST "$GW/key/generate" -H "$AUTH" -H "Content-Type: application/json" \
    -d "{\"team_id\": \"$team_id\", \"key_alias\": \"$alias\", \"rpm_limit\": $rpm}" \
    | python3 -c 'import sys,json; print(json.load(sys.stdin)["key"])'
}

# Team A: platform team - all models, $5/month, 30 requests/min
PLATFORM_TEAM=$(create_team "platform-team" 5 '["claude-haiku","nova-lite","llama-8b"]')
PLATFORM_KEY=$(create_key "$PLATFORM_TEAM" "platform-dev-key" 30)

# Team B: data team - cheap model only, $1/month, 10 requests/min
DATA_TEAM=$(create_team "data-team" 1 '["nova-lite"]')
DATA_KEY=$(create_key "$DATA_TEAM" "data-dev-key" 10)

echo "platform-team id: $PLATFORM_TEAM   key: $PLATFORM_KEY"
echo "data-team     id: $DATA_TEAM   key: $DATA_KEY"
echo "Save these keys - they are shown only once."
