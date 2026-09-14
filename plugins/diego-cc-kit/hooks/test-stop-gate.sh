#!/usr/bin/env bash
# Self-check for stop-gate.sh: opt-out, explicit gate wins, lint on changed
# files only, and fail-open on timeout. STOP_GATE_TIMEOUT lets the timeout
# case run in ~1s instead of the real 90s default.
set -uo pipefail
cd "$(dirname "$0")"
h="$(pwd)/stop-gate.sh"

fail=0
check() { [ "$2" = "$3" ] || { echo "FAIL: $1 (got $2, want $3)"; fail=1; }; }

new_repo() {
  local dir; dir="$(mktemp -d)"
  git -C "$dir" init -q -b main
  git -C "$dir" config user.email t@t.local
  git -C "$dir" config user.name t
  git -C "$dir" commit -q --allow-empty -m init
  echo "$dir"
}

run() {
  local dir="$1"
  local out status
  out=$(printf '{"cwd":"%s"}' "$dir" | bash "$h" 2>&1)
  status=$?
  echo "$status"
}

fake_eslint() {
  local dir="$1"
  mkdir -p "$dir/node_modules/.bin"
  cat >"$dir/node_modules/.bin/eslint" <<'EOS'
#!/usr/bin/env bash
[ -n "${ESLINT_SLEEP:-}" ] && sleep "$ESLINT_SLEEP"
for arg in "$@"; do
  case "$arg" in *bad*) echo "error in $arg"; exit 1 ;; esac
done
exit 0
EOS
  chmod +x "$dir/node_modules/.bin/eslint"
  : >"$dir/eslint.config.js"
}

# --- opt-out: .claude/no-gate skips everything, even a failing explicit gate ---
d1="$(new_repo)"
mkdir -p "$d1/.claude"
echo -n >"$d1/.claude/no-gate"
cat >"$d1/.claude/gate" <<'EOS'
#!/usr/bin/env bash
exit 1
EOS
chmod +x "$d1/.claude/gate"
echo "x" >"$d1/dirty.txt"
status="$(run "$d1")"
check "no-gate opts out" "$status" 0
rm -rf "$d1"

# --- explicit gate wins, and blocks on its own exit code ---
d2="$(new_repo)"
mkdir -p "$d2/.claude"
cat >"$d2/.claude/gate" <<'EOS'
#!/usr/bin/env bash
exit 1
EOS
chmod +x "$d2/.claude/gate"
echo "x" >"$d2/dirty.txt"
status="$(run "$d2")"
check "explicit gate wins and blocks" "$status" 2
rm -rf "$d2"

# --- lint error in a changed (untracked) file blocks ---
d3="$(new_repo)"
fake_eslint "$d3"
echo "console.log('bad')" >"$d3/bad.js"
status="$(run "$d3")"
check "lint error in changed file blocks" "$status" 2
rm -rf "$d3"

# --- lint error in an untouched (already-committed) file does not block ---
d4="$(new_repo)"
fake_eslint "$d4"
echo "console.log('bad')" >"$d4/bad.js"
git -C "$d4" add bad.js eslint.config.js
git -C "$d4" commit -q -m "add bad.js, now untouched"
echo "console.log('ok')" >"$d4/ok.js"
status="$(run "$d4")"
check "lint error in unchanged file does not block" "$status" 0
rm -rf "$d4"

# --- timeout fails open ---
d5="$(new_repo)"
fake_eslint "$d5"
echo "console.log('slow')" >"$d5/slow.js"
status="$(STOP_GATE_TIMEOUT=1 ESLINT_SLEEP=3 run "$d5")"
check "timeout fails open" "$status" 0
rm -rf "$d5"

[ $fail -eq 0 ] && echo "OK: 5/5"
exit $fail
