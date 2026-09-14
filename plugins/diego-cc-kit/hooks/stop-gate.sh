#!/bin/bash
# Stop gate — deterministic "don't stop while the project gate is red".
# Order: .claude/no-gate (opt-out) > .claude/gate (explicit, always wins) >
# global auto-detected lint + typecheck on the changed files.
# Exit 0 = allow stop, exit 2 = block (Claude Code lifts the block after 8
# consecutive refusals). A timeout fails open — it warns, never blocks.
input=$(cat)
cwd=$(echo "$input" | jq -r '.cwd // empty' 2>/dev/null)
cwd=${cwd:-$PWD}

gate_timeout="${STOP_GATE_TIMEOUT:-90}"

root=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || exit 0

[ -f "$root/.claude/no-gate" ] && exit 0

gate="$root/.claude/gate"
if [ -x "$gate" ]; then
  [ -n "$(git -C "$root" status --porcelain -- . ':!.claude/gate' 2>/dev/null)" ] || exit 0
  out=$(cd "$root" && "$gate" 2>&1)
  status=$?
  [ "$status" -eq 0 ] && exit 0
  {
    echo "🚨 stop-gate: .claude/gate exited $status — fix it before finishing (or commit/stash if the failure is pre-existing)."
    echo "$out" | tail -20
  } >&2
  exit 2
fi

# Global auto-detected gate: changed JS/TS files only.
changed=$(
  { git -C "$root" diff --name-only HEAD 2>/dev/null; git -C "$root" ls-files --others --exclude-standard 2>/dev/null; } \
    | sort -u \
    | grep -E '\.(js|jsx|ts|tsx|mjs|cjs)$' \
    | while IFS= read -r f; do [ -f "$root/$f" ] && echo "$f"; done
)
[ -n "$changed" ] || exit 0

fail_out=""
fail=0

# Lint: only changed files.
if [ -x "$root/node_modules/.bin/eslint" ] \
   && { ls "$root"/eslint.config.* >/dev/null 2>&1 || ls -A "$root"/.eslintrc* >/dev/null 2>&1; }; then
  lint_out=$(cd "$root" && timeout "$gate_timeout" ./node_modules/.bin/eslint --no-warn-ignored $changed 2>&1)
  lint_status=$?
  if [ "$lint_status" -eq 124 ]; then
    echo "⚠️  stop-gate: eslint timed out after ${gate_timeout}s — allowing stop (fail open)." >&2
  elif [ "$lint_status" -ne 0 ]; then
    fail=1
    fail_out="${fail_out}=== eslint ===\n${lint_out}\n"
  fi
fi

# Typecheck: whole project, package script first, then bare tsc.
if [ -f "$root/package.json" ]; then
  script=""
  for name in typecheck type-check check-types types; do
    jq -e --arg n "$name" '.scripts[$n]' "$root/package.json" >/dev/null 2>&1 && { script="$name"; break; }
  done
  if [ -n "$script" ]; then
    if [ -f "$root/pnpm-lock.yaml" ]; then pm="pnpm run"
    elif [ -f "$root/yarn.lock" ]; then pm="yarn"
    elif [ -f "$root/bun.lock" ]; then pm="bun run"
    else pm="npm run"
    fi
    tc_out=$(cd "$root" && timeout "$gate_timeout" $pm "$script" 2>&1)
    tc_status=$?
    if [ "$tc_status" -eq 124 ]; then
      echo "⚠️  stop-gate: typecheck timed out after ${gate_timeout}s — allowing stop (fail open)." >&2
    elif [ "$tc_status" -ne 0 ]; then
      fail=1
      fail_out="${fail_out}=== typecheck ($pm $script) ===\n${tc_out}\n"
    fi
  elif [ -f "$root/tsconfig.json" ] && [ -x "$root/node_modules/.bin/tsc" ]; then
    tc_out=$(cd "$root" && timeout "$gate_timeout" ./node_modules/.bin/tsc --noEmit 2>&1)
    tc_status=$?
    if [ "$tc_status" -eq 124 ]; then
      echo "⚠️  stop-gate: tsc timed out after ${gate_timeout}s — allowing stop (fail open)." >&2
    elif [ "$tc_status" -ne 0 ]; then
      fail=1
      fail_out="${fail_out}=== tsc --noEmit ===\n${tc_out}\n"
    fi
  fi
fi

[ "$fail" -eq 0 ] && exit 0

{
  echo "🚨 stop-gate: checks failed — fix before finishing (add .claude/no-gate to opt this repo out)."
  echo -e "$fail_out" | tail -20
} >&2
exit 2
