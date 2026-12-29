#!/bin/bash
# Bash Validator Hook - Warns about dangerous commands
# Receives JSON via stdin, outputs warnings to stderr
# Exit 0 = Allow, Exit 2 = Block and warn

input=$(cat)
command=$(echo "$input" | jq -r '.tool_input.command // empty')

# If no command found, allow
if [ -z "$command" ]; then
    exit 0
fi

# Dangerous patterns to warn about
dangerous_patterns=(
    "rm -rf /\$"
    "rm -rf /\*"
    "rm -rf ~\$"
    "rm -rf ~/\*"
    "rm -rf /home\$"
    "rm -rf /etc"
    "rm -rf /usr"
    "rm -rf /var"
    "git reset --hard"
    "git push .* --force"
    "git push .* -f "
    "git clean -fd"
    "> /dev/sda"
    "mkfs\."
    "dd if=.* of=/dev"
)

for pattern in "${dangerous_patterns[@]}"; do
    if echo "$command" | grep -qE "$pattern"; then
        echo "⚠️  DANGEROUS COMMAND DETECTED" >&2
        echo "Command: $command" >&2
        echo "Pattern matched: $pattern" >&2
        echo "" >&2
        echo "This command could cause data loss or system damage." >&2
        echo "If you're sure, run it manually in terminal." >&2
        exit 2
    fi
done

# ── HOME-rooted recursive-delete guard ──────────────────────────────────────
# This hook is the ONLY guardrail when Claude runs via the `cc` alias, since
# --dangerously-skip-permissions bypasses the allow/deny/ask system entirely.
# Block `rm` with recursive AND force flags (any order) targeting important
# HOME paths, while still allowing build-artifact cleanup.
if echo "$command" | grep -qE '(^|[^[:alnum:]])rm([[:space:]]|$)'; then
    has_r=$(echo "$command" | grep -qE 'rm[^|;&]*([[:space:]]-[[:alpha:]]*r|[[:space:]]--recursive)' && echo 1)
    has_f=$(echo "$command" | grep -qE 'rm[^|;&]*([[:space:]]-[[:alpha:]]*f|[[:space:]]--force)' && echo 1)
    if [ "$has_r" = 1 ] && [ "$has_f" = 1 ]; then
        protected='(~|\$HOME|/home/[^/]+|/Users/[^/]+)/(dev|dotfiles|\.claude|\.config|\.ssh|\.gnupg|\.aws|\.local)([/[:space:]]|$)'
        safe_leaf='(node_modules|\.next|dist|build|out|\.cache|\.turbo|target|\.venv|venv|__pycache__|coverage|\.pytest_cache|\.parcel-cache)/?([[:space:]]|$)'
        if echo "$command" | grep -qE "$protected" && ! echo "$command" | grep -qE "$safe_leaf"; then
            echo "⛔ BLOCKED: recursive rm on a protected HOME path" >&2
            echo "Command: $command" >&2
            echo "Protected: ~/dev ~/dotfiles ~/.claude ~/.config ~/.ssh ~/.gnupg ~/.aws ~/.local (and subpaths)" >&2
            echo "Allowed: build-artifact leaves (node_modules, dist, build, .next, target, .venv, ...)." >&2
            echo "If intentional, run it manually in a terminal." >&2
            exit 2
        fi
    fi
fi

# ── chmod 777 guard (flag-order independent) ────────────────────────────────
# The flat pattern list above used to check the literal substring "chmod 777",
# which "chmod -R 777 file" slips past since a flag sits between the two
# words. Match the 777 mode token itself, with any number of flags before it.
if echo "$command" | grep -qE '(^|[^[:alnum:]])chmod([[:space:]]+-[[:alnum:]_-]+)*[[:space:]]+777([[:space:]]|$)'; then
    echo "⚠️  DANGEROUS COMMAND DETECTED" >&2
    echo "Command: $command" >&2
    echo "Pattern matched: chmod ... 777 (world-writable/readable/executable)" >&2
    echo "" >&2
    echo "This command could cause data loss or system damage." >&2
    echo "If you're sure, run it manually in terminal." >&2
    exit 2
fi

# ── Test-file writes must go through Write/Edit ─────────────────────────────
# test-guard.sh is registered on Write|Edit only, and it keys off
# `.tool_input.file_path` — which a Bash call does not have. So `cat > x.test.ts
# <<EOF`, `sed -i`, `tee`, `cp`/`mv` silently bypass the expect()-count check.
# (Observed 2026-08-26: a subagent hit the guard retiring a test file and
# rewrote it via heredoc instead of asking, exactly as the guard's own message
# tells you not to do.)
#
# Deliberately NOT parsing shell to work out what a command writes where — that
# is a rabbit hole. Instead: refuse the whole class and route it to the tools
# where the real check lives. Over-blocking is fine; the fallback is the tool
# you should have used. Reads (cat/grep/sed without -i) stay allowed.
if [ "${CCKIT_ALLOW_TEST_EDITS:-}" != "1" ]; then
    test_path='[^[:space:]]*(\.(test|spec)\.[a-z]+|(/|\b)__tests__/[^[:space:]]*)'
    writes_test=""
    # redirection straight into a test file: `> foo.test.ts`, `>> foo.test.ts`
    # (not `=>` or `->`, which show up in code and commit messages)
    echo "$command" | grep -qE "(^|[^=>-])>>?[[:space:]]*$test_path" && writes_test=1
    # sed -i / tee / truncate: every file argument is written
    echo "$command" | grep -qE "(sed[[:space:]]([^|;&]*[[:space:]])?(-i[^[:space:]]*|--in-place[^[:space:]]*)|tee|truncate)[[:space:]][^|;&]*$test_path" && writes_test=1
    # cp/mv/install: only the LAST argument is the destination, so `cp a.test.ts
    # /tmp/backup.ts` (copying a test OUT) stays allowed. Only at the start of a
    # command, so `npm install` and `git mv` (a rename that never overwrites) pass.
    echo "$command" | grep -qE "(^|[|;&(])[[:space:]]*(cp|mv|install)[[:space:]][^|;&]*$test_path[[:space:]]*(\||;|&|$)" && writes_test=1
    if [ -n "$writes_test" ]; then
        echo "⛔ BLOCKED: bash-validator — writing a test file from Bash bypasses test-guard." >&2
        echo "Command: $command" >&2
        echo "" >&2
        echo "Use the Write or Edit tool for test files (git mv to rename): test-guard.sh runs there and" >&2
        echo "checks that the expect() count does not drop and no .skip/.only/.todo" >&2
        echo "markers appear. A Bash write skips that check entirely." >&2
        echo "" >&2
        echo "If the weakening IS intentional, ASK THE USER FIRST, then re-run with" >&2
        echo "CCKIT_ALLOW_TEST_EDITS=1 (it bypasses this rule and test-guard alike)." >&2
        exit 2
    fi
fi

exit 0
