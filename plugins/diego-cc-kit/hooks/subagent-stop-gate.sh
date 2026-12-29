#!/usr/bin/env bash
# SubagentStop gate: if the subagent tries to finish with no final message,
# exit 2 forces it to continue and emit its report (upstream bug #47936:
# premature stops with stop_reason None reported as completed).
# Hard cap of 2 retries per agent_id — never blocks forever.
set -uo pipefail

input="$(cat)" || exit 0
agent_id="$(jq -r '.agent_id // empty' <<<"$input" 2>/dev/null)" || exit 0
[ -z "$agent_id" ] && exit 0   # fail-open: no valid JSON, block nothing

msg="$(jq -r '.last_assistant_message // ""' <<<"$input" 2>/dev/null | tr -d '[:space:]')"

dir="${TMPDIR:-/tmp}/claude-subagent-gate"
safe_id="${agent_id//[^a-zA-Z0-9_-]/}"
[ -z "$safe_id" ] && exit 0    # fail-open: agent_id sanitizes to empty, never block
count_file="$dir/$safe_id"

if [ -n "$msg" ]; then
  rm -f "$count_file"
  exit 0                        # there is a report: let it stop
fi

mkdir -p "$dir"
count=$(( $(cat "$count_file" 2>/dev/null || echo 0) + 1 ))
echo "$count" >"$count_file"

# ponytail: fixed cap of 2; if the channel is really broken, blocking more just burns tokens
[ "$count" -gt 2 ] && exit 0

echo "Your turn ended with no final report. Emit your complete result NOW as a single message (attempt $count/2)." >&2
exit 2
