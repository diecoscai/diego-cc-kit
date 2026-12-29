#!/usr/bin/env bash
# Lists the current project's recent subagents with signs of life,
# to decide between nudge / read the result from disk / re-dispatch.
# Usage: subagent-diag.sh [hours]   (default: 24)
set -euo pipefail

hours="${1:-24}"
# SUBAGENT_DIAG_PROJ: override for tests (avoids redirecting the real HOME).
proj="${SUBAGENT_DIAG_PROJ:-$HOME/.claude/projects/$(pwd | sed 's|[/._]|-|g')}"
[ -d "$proj" ] || { echo "no sessions for $(pwd)"; exit 0; }

found=0
while IFS= read -r f; do
  found=1
  id="$(basename "$f" .jsonl)"
  tools="$(grep -c '"type":"tool_use"' "$f" || true)"
  last_ts="$(tail -1 "$f" | jq -r '.timestamp // "?"' 2>/dev/null)" || true
  last_txt="$(jq -rs '[.[] | select(.type=="assistant") | .message.content[]? | select(.type=="text") | .text] | last // "" | .[0:120]' "$f" 2>/dev/null | tr '\n' ' ')" || true
  printf '%s\n  tools:%s  last:%s\n  msg: %s\n  file: %s\n\n' "$id" "$tools" "$last_ts" "${last_txt:-<no text>}" "$f"
done < <(find "$proj" -path '*/subagents/agent-*.jsonl' -newermt "-${hours} hours" 2>/dev/null | sort)

[ "$found" -eq 0 ] && echo "no subagents in the last ${hours}h"
exit 0
