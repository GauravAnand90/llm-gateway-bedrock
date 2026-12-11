#!/usr/bin/env bash
# Shows spend (USD) and budget per team.
# Usage: ./scripts/spend_report.sh <team_id> [<team_id> ...]
set -euo pipefail

source "$(dirname "$0")/../.env"
GW="${GATEWAY_URL:-http://localhost:4000}"

for team in "$@"; do
  curl -s "$GW/team/info?team_id=$team" -H "Authorization: Bearer ${LITELLM_MASTER_KEY}" \
    | python3 -c "$(cat <<'PY'
import sys, json
t = json.load(sys.stdin)["team_info"]
print(f"{t.get('team_alias')}: spend=${t.get('spend') or 0:.4f} budget=${t.get('max_budget')}")
PY
)"
done
