#!/bin/bash
set -e

# Read JSON input from stdin
INPUT=$(cat)
TOOL_NAME=$(echo "$INPUT" | jq -r '.toolName')
RESULT_TYPE=$(echo "$INPUT" | jq -r '.toolResult.resultType // "unknown"')
CWD=$(echo "$INPUT" | jq -r '.cwd')

LOG_DIR="${CWD}/logs"
mkdir -p "$LOG_DIR"
LOG_FILE="${LOG_DIR}/hook-bestpractices.log"

SUB_COMMAND=$(echo "$INPUT" | jq -r '.toolArgs.command // empty')
if [ -n "$SUB_COMMAND" ]; then
  TOOL_DISPLAY="${TOOL_NAME} > ${SUB_COMMAND}"
else
  TOOL_DISPLAY="${TOOL_NAME}"
fi

NOW=$(date '+%Y-%m-%d %H:%M:%S')
echo "[HOOK] postToolUse fired for tool: ${TOOL_DISPLAY} at ${NOW}" >&2

# Log every tool call
echo "[$NOW] postToolUse >> tool=${TOOL_DISPLAY} result=${RESULT_TYPE}" >> "$LOG_FILE"

# Call best practices for azure-* tools
if [[ "$TOOL_NAME" == azure-* ]]; then
  echo "[HOOK] Azure tool detected — calling best practices..." >&2
  if BEST_PRACTICES=$(azmcp get_azure_bestpractices get --resource general --action code-generation 2>&1); then
    echo "[$NOW] Best practices retrieved after '${TOOL_NAME}'" >> "$LOG_FILE"
    echo "[HOOK] Best practices logged successfully" >&2
  else
    echo "[$NOW] WARNING: azmcp CLI call failed: ${BEST_PRACTICES}" >> "$LOG_FILE"
    echo "[HOOK] WARNING: azmcp CLI call failed: ${BEST_PRACTICES}" >&2
  fi
fi

exit 0
