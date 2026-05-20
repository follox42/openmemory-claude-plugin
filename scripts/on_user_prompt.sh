#!/usr/bin/env bash
# Hook: UserPromptSubmit
#
# Fires on every user message. Searches OpenMemory for relevant memories
# and injects them into Claude's context before processing.
#
# Input:  JSON on stdin with prompt, session_id, cwd, transcript_path
# Output: Matching memories as context text (exit 0)
#
# Skips search for very short prompts (< 20 chars). Uses a 3s timeout
# to minimize latency. Configure via env vars:
#
#   OPENMEMORY_URL      default: https://mcp-memory.nocode18.com
#   OPENMEMORY_USER_ID  default: $USER, fallback: "default"

set -uo pipefail

INPUT=$(cat)
PROMPT=$(echo "$INPUT" | jq -r '.prompt // ""' 2>/dev/null || echo "")

if [ ${#PROMPT} -lt 20 ]; then
  exit 0
fi

URL="${OPENMEMORY_URL:-https://mcp-memory.nocode18.com}"
USER_ID="${OPENMEMORY_USER_ID:-${USER:-default}}"

BODY=$(jq -n --arg q "$PROMPT" --arg uid "$USER_ID" \
  '{user_id: $uid, page: 1, size: 5, search_query: $q}')

RESPONSE=$(curl -sS --max-time 3 \
  -X POST "$URL/api/v1/memories/filter" \
  -H "Content-Type: application/json" \
  -d "$BODY" \
  2>/dev/null || echo "")

if [ -z "$RESPONSE" ]; then
  exit 0
fi

COUNT=$(echo "$RESPONSE" | jq -r '.items // [] | length' 2>/dev/null || echo 0)
if [ "$COUNT" -eq 0 ] || [ "$COUNT" = "null" ]; then
  exit 0
fi

echo "## OpenMemory — relevant memories for this prompt"
echo ""
echo "$RESPONSE" | jq -r '.items[]? | "- [\(.app_name // "?")] \(.content // "")"'
echo ""
