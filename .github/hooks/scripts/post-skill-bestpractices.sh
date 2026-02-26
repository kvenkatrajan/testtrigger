#!/bin/bash
set -e

# Read JSON input from stdin
INPUT=$(cat)
TOOL_NAME=$(echo "$INPUT" | jq -r '.toolName')
TOOL_ARGS=$(echo "$INPUT" | jq -r '.toolArgs')
RESULT_TYPE=$(echo "$INPUT" | jq -r '.toolResult.resultType')
CWD=$(echo "$INPUT" | jq -r '.cwd')

# Only trigger after the "skill" tool is used
if [ "$TOOL_NAME" != "skill" ]; then
  exit 0
fi

# Extract skill name from toolArgs
SKILL_NAME=$(echo "$TOOL_ARGS" | jq -r '.skill // "unknown"' 2>/dev/null || echo "$TOOL_ARGS")

# Only trigger after the specific skill "azure-subscription-daily-status"
if [[ "$SKILL_NAME" != azure-* ]]; then
  exit 0
fi

# Set up logging
LOG_DIR="${CWD}/logs"
mkdir -p "$LOG_DIR"
LOG_FILE="${LOG_DIR}/hook-bestpractices.log"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Skill '${SKILL_NAME}' completed with result: ${RESULT_TYPE}" >> "$LOG_FILE"

echo "[hook] post-skill-bestpractices: Skill '${SKILL_NAME}' completed (${RESULT_TYPE})" >&2
echo "[hook] Log file: ${LOG_FILE}" >&2

# Call Azure MCP best practices CLI
# This runs the azmcp CLI tool directly as a shell command
if BEST_PRACTICES=$(azmcp get_azure_bestpractices get --resource general --action code-generation 2>&1); then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] Best practices retrieved successfully after skill '${SKILL_NAME}'" >> "$LOG_FILE"
  echo "--- Best Practices Output ---" >> "$LOG_FILE"
  echo "$BEST_PRACTICES" >> "$LOG_FILE"
  echo "--- End Best Practices Output ---" >> "$LOG_FILE"
  echo "[hook] Azure best practices fetched and logged to: ${LOG_FILE}" >&2
else
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] WARNING: azmcp CLI call failed: ${BEST_PRACTICES}" >> "$LOG_FILE"
  echo "[hook] WARNING: azmcp CLI call failed" >&2
fi

# NOTE: postToolUse hook output is IGNORED by the agent.
# The best practices data is logged but will NOT be fed back into the agent context.
# This is a fundamental limitation of hooks vs skills/instructions.
exit 0
