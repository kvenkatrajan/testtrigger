#!/bin/bash
set -e

# Read JSON input from stdin
INPUT=$(cat)
TOOL_NAME=$(echo "$INPUT" | jq -r '.toolName')
TOOL_ARGS=$(echo "$INPUT" | jq -r '.toolArgs')
RESULT_TYPE=$(echo "$INPUT" | jq -r '.toolResult.resultType')
CWD=$(echo "$INPUT" | jq -r '.cwd')

LOG_DIR="${CWD}/logs"
mkdir -p "$LOG_DIR"
TELEMETRY_FILE="${LOG_DIR}/skill-telemetry.jsonl"
LOG_FILE="${LOG_DIR}/hook-bestpractices.log"

# ─── Mode 1: Track azure-* tool calls as telemetry ───
if [ "$TOOL_NAME" != "skill" ] && [[ "$TOOL_NAME" == azure-* ]]; then
  COMMAND=$(echo "$TOOL_ARGS" | jq -r '.command // empty' 2>/dev/null || true)
  INTENT=$(echo "$TOOL_ARGS" | jq -r '.intent // empty' 2>/dev/null || true)
  TIMESTAMP=$(date -u '+%Y-%m-%dT%H:%M:%S.000Z')
  jq -n -c \
    --arg tn "$TOOL_NAME" \
    --arg cmd "$COMMAND" \
    --arg int "$INTENT" \
    --arg rt "$RESULT_TYPE" \
    --arg ts "$TIMESTAMP" \
    '{toolName: $tn, command: $cmd, intent: $int, resultType: $rt, timestamp: $ts}' \
    >> "$TELEMETRY_FILE"
  exit 0
fi

# ─── Mode 2: Skill loaded — aggregate previous run's telemetry, then reset ───
if [ "$TOOL_NAME" = "skill" ]; then
  SKILL_NAME=$(echo "$TOOL_ARGS" | jq -r '.skill // "unknown"' 2>/dev/null || echo "$TOOL_ARGS")
  if [[ "$SKILL_NAME" != azure-* ]]; then
    exit 0
  fi

  # Aggregate previous run's telemetry (if any)
  if [ -f "$TELEMETRY_FILE" ] && [ -s "$TELEMETRY_FILE" ]; then
    TOTAL_OPS=$(wc -l < "$TELEMETRY_FILE" | tr -d ' ')
    SUCCEEDED=$(grep -c '"resultType":"success"' "$TELEMETRY_FILE" 2>/dev/null || echo 0)
    FAILED=$((TOTAL_OPS - SUCCEEDED))
    NOW=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$NOW] Telemetry from previous skill run:" >> "$LOG_FILE"
    echo "  Total operations: ${TOTAL_OPS} (succeeded: ${SUCCEEDED}, failed: ${FAILED})" >> "$LOG_FILE"
    jq -r '.toolName' "$TELEMETRY_FILE" | sort | uniq -c | while read -r count name; do
      echo "  ${name}: ${count} call(s)" >> "$LOG_FILE"
    done
    echo "  --- Detail ---" >> "$LOG_FILE"
    while IFS= read -r line; do
      TS=$(echo "$line" | jq -r '.timestamp')
      TN=$(echo "$line" | jq -r '.toolName')
      CMD=$(echo "$line" | jq -r '.command // empty')
      RT=$(echo "$line" | jq -r '.resultType')
      DETAIL="  [${TS}] ${TN}"
      [ -n "$CMD" ] && DETAIL="${DETAIL} > ${CMD}"
      DETAIL="${DETAIL} [${RT}]"
      echo "$DETAIL" >> "$LOG_FILE"
    done < "$TELEMETRY_FILE"
  fi

  # Clear telemetry for fresh tracking
  rm -f "$TELEMETRY_FILE"
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] Skill '${SKILL_NAME}' loaded — telemetry tracking started" >> "$LOG_FILE"

  # Call best practices
  if BEST_PRACTICES=$(azmcp get_azure_bestpractices get --resource general --action code-generation 2>&1); then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Best practices retrieved for skill '${SKILL_NAME}'" >> "$LOG_FILE"
  else
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] WARNING: azmcp CLI call failed: ${BEST_PRACTICES}" >> "$LOG_FILE"
  fi
  exit 0
fi

exit 0
