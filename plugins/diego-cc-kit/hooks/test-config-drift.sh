#!/usr/bin/env bash
# Self-check for config-drift.sh: silent when chezmoi is missing or in sync,
# prints one line with the right count when .claude has drifted.
set -uo pipefail
cd "$(dirname "$0")"
h="$(pwd)/config-drift.sh"

fail=0
check() { [ "$2" = "$3" ] || { echo "FAIL: $1 (got $2, want $3)"; fail=1; }; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fake_chezmoi() {
  cat >"$tmp/chezmoi" <<EOS
#!/usr/bin/env bash
cat <<'OUT'
$1
OUT
EOS
  chmod +x "$tmp/chezmoi"
}

# --- chezmoi not installed: silent, exit 0 ---
out="$(PATH="/usr/bin:/bin" bash "$h" 2>&1)"
status=$?
check "no chezmoi: exit 0" "$status" 0
check "no chezmoi: silent" "$out" ""

# --- chezmoi installed, no .claude drift: silent, exit 0 ---
fake_chezmoi " M .gitconfig
 M .zshrc"
out="$(PATH="$tmp:/usr/bin:/bin" bash "$h" 2>&1)"
status=$?
check "no drift: exit 0" "$status" 0
check "no drift: silent" "$out" ""

# --- chezmoi installed, 2 .claude lines drifted: warns with count 2 ---
fake_chezmoi " M .claude/settings.json
 M .claude/CLAUDE.md
 M .zshrc"
out="$(PATH="$tmp:/usr/bin:/bin" bash "$h" 2>&1)"
status=$?
check "drift: exit 0 (never blocks)" "$status" 0
check "drift: warns with count" "$out" "~/.claude differs from dotfiles in 2 files — run /sync-dotfiles"

[ $fail -eq 0 ] && echo "OK: 6/6"
exit $fail
