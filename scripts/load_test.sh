#!/usr/bin/env bash
# Sends N quick requests to show rate limiting (HTTP 429) kicking in.
# Usage: ./scripts/load_test.sh <team-key> <model> [count]
set -uo pipefail

KEY="$1"; MODEL="$2"; COUNT="${3:-15}"
GW="${GATEWAY_URL:-http://localhost:4000}"

for i in $(seq 1 "$COUNT"); do
  code=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$GW/chat/completions" \
    -H "Authorization: Bearer $KEY" -H "Content-Type: application/json" \
    -d "{\"model\": \"$MODEL\", \"max_tokens\": 5, \"messages\": [{\"role\": \"user\", \"content\": \"hi\"}]}")
  echo "request $i -> HTTP $code"
done
