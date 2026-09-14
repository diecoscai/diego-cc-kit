#!/usr/bin/env bash
# Gate self-check: empty message blocks (max 2), a message with content passes.
set -uo pipefail
cd "$(dirname "$0")"
export TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT
g=./subagent-stop-gate.sh

run() { echo "$1" | bash "$g" >/dev/null 2>&1; echo $?; }

fail=0
check() { [ "$2" = "$3" ] || { echo "FAIL: $1 (got $2, want $3)"; fail=1; }; }

check "message with content passes" \
  "$(run '{"agent_id":"a1","last_assistant_message":"Final report: PASS with evidence."}')" 0
check "empty message blocks (1st attempt)" \
  "$(run '{"agent_id":"a2","last_assistant_message":""}')" 2
check "empty message blocks (2nd attempt)" \
  "$(run '{"agent_id":"a2","last_assistant_message":""}')" 2
check "3rd attempt lets it pass (retry cap)" \
  "$(run '{"agent_id":"a2","last_assistant_message":""}')" 0
check "missing field blocks" \
  "$(run '{"agent_id":"a3"}')" 2
check "whitespace-only blocks" \
  "$(run '{"agent_id":"a4","last_assistant_message":"  \n "}')" 2
check "invalid JSON passes (fail-open)" \
  "$(run 'not-json')" 0
check "degenerate agent_id sanitizes to empty, passes (1/3)" \
  "$(run '{"agent_id":"//..","last_assistant_message":""}')" 0
check "degenerate agent_id sanitizes to empty, passes (2/3)" \
  "$(run '{"agent_id":"//..","last_assistant_message":""}')" 0
check "degenerate agent_id sanitizes to empty, passes (3/3)" \
  "$(run '{"agent_id":"//..","last_assistant_message":""}')" 0

run '{"agent_id":"a9","last_assistant_message":""}' >/dev/null 2>&1
run '{"agent_id":"a9","last_assistant_message":"done"}' >/dev/null 2>&1
check "after reporting, a9's count file is removed" \
  "$([ -e "$TMPDIR/claude-subagent-gate/a9" ] && echo exists || echo gone)" gone

[ $fail -eq 0 ] && echo "OK: 9/9"
exit $fail
