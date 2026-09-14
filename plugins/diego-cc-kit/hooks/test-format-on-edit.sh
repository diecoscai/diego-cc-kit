#!/usr/bin/env bash
# Self-check for format-on-edit.sh: formats when prettier + a config exist,
# leaves the file alone otherwise.
set -uo pipefail
cd "$(dirname "$0")"
h=./format-on-edit.sh

fail=0
check() { [ "$2" = "$3" ] || { echo "FAIL: $1 (got $2, want $3)"; fail=1; }; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git -C "$tmp" init -q

fake_prettier() {
  mkdir -p "$tmp/node_modules/.bin"
  cat >"$tmp/node_modules/.bin/prettier" <<'EOS'
#!/usr/bin/env bash
file="${@: -1}"
echo "FORMATTED" >>"$file"
EOS
  chmod +x "$tmp/node_modules/.bin/prettier"
}

run() {
  local file="$1"
  printf '{"tool_input":{"file_path":"%s"}}' "$file" | bash "$h" >/dev/null 2>&1
  echo $?
}

# --- no prettier bin, no config: file untouched, exit 0 ---
f1="$tmp/a.js"; echo "const a = 1" >"$f1"
status="$(run "$f1")"
check "no prettier installed: exit 0" "$status" 0
check "no prettier installed: file untouched" "$(cat "$f1")" "const a = 1"

# --- prettier installed, no config: file untouched, exit 0 ---
fake_prettier
f2="$tmp/b.js"; echo "const b = 1" >"$f2"
status="$(run "$f2")"
check "prettier with no config: exit 0" "$status" 0
check "prettier with no config: file untouched" "$(cat "$f2")" "const b = 1"

# --- prettier installed + config: file gets formatted ---
: >"$tmp/.prettierrc"
f3="$tmp/c.js"; echo "const c = 1" >"$f3"
status="$(run "$f3")"
check "prettier with config: exit 0" "$status" 0
check "prettier with config: file was formatted" "$(tail -1 "$f3")" "FORMATTED"

[ $fail -eq 0 ] && echo "OK: 5/5"
exit $fail
