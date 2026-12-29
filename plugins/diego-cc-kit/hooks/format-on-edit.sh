#!/bin/bash
# Format-on-edit — runs prettier on the file just written, only when the repo
# has prettier installed and configured. Informational effort only: always
# exits 0, never blocks.
input=$(cat)
file_path=$(echo "$input" | jq -r '.tool_input.file_path // empty')
[ -z "$file_path" ] && exit 0
[ -f "$file_path" ] || exit 0

repo_root=$(git -C "$(dirname "$file_path")" rev-parse --show-toplevel 2>/dev/null)
[ -n "$repo_root" ] || exit 0

prettier_bin="$repo_root/node_modules/.bin/prettier"
[ -x "$prettier_bin" ] || exit 0

has_config=0
for cfg in .prettierrc .prettierrc.json .prettierrc.yml .prettierrc.yaml .prettierrc.js .prettierrc.cjs .prettierrc.mjs prettier.config.js prettier.config.cjs prettier.config.mjs; do
  [ -f "$repo_root/$cfg" ] && { has_config=1; break; }
done
if [ "$has_config" -eq 0 ] && [ -f "$repo_root/package.json" ]; then
  jq -e '.prettier' "$repo_root/package.json" >/dev/null 2>&1 && has_config=1
fi
[ "$has_config" -eq 1 ] || exit 0

timeout 10 "$prettier_bin" --write "$file_path" >/dev/null 2>&1

exit 0
