# diego-cc-kit

A Claude Code marketplace bundling a reusable orchestration setup — sub-agents,
triage→implement→verify skills, and safety hooks — so it's portable across
machines and projects instead of living only in `~/.claude`.

## Contents (`plugins/diego-cc-kit/`)
- **agents/** — 6 sub-agents: implementer, researcher, tester, verifier, fullstack-integrator, ts-react-reviewer
- **skills/** — `triage` (issue → executable plan, with a `## Why` block and an agreement step), `implement` (plan → verified PR; hands over the human slice in learn mode, PR carries the author's three-sentence explanation), `orchestrate` (delegation + model routing + worktree rules), `verify` (fresh-context verification protocol, findings tagged by concept), `interview` (rounds of AskUserQuestion before a decision; triage uses it), `review` (one read-only report: bugs from the native `/code-review`, plus code that can be deleted), `codegraph-usage` (on-demand CodeGraph guidance), `drill` (`/diego-cc-kit:drill`, user-invoked: five recall questions from `docs/agent/til.md`)
- **hooks/** — bash-validator (blocks dangerous rm under HOME), style-check + format-on-edit (post Edit/Write/MultiEdit: style warnings, then `prettier --write` when the repo has it installed and configured), secret-guard + test-guard (pre Edit/Write), mcp-snapshot + session-context + config-drift (SessionStart: warns once when `~/.claude` has drifted from the dotfiles source), and **stop-gate** (Stop, global): `.claude/no-gate` opts a repo out; an executable `.claude/gate` always wins when present; otherwise it auto-detects and runs ESLint on the git-changed JS/TS files and a repo-wide typecheck (package script or bare `tsc`), each under a timeout that fails open. Scripts referenced via `${CLAUDE_PLUGIN_ROOT}`.
- **output-styles/** — `explain` (the global default: concise, but keeps everything a junior developer needs — set once in `~/.claude/settings.json`) and `learn`: set `"outputStyle": "diego-cc-kit:learn"` (plugin styles are namespaced) in a repo's `.claude/settings.local.json` and the main conversation debugs with hints (max three) before fixing, leaves one `TODO(human)` slice per task, and names the pattern it uses. The same field is what `triage`/`implement` read to enter learn mode; leave it unset in repos where you only deliver.

A second plugin, **evidence-kit**, ships PR/issue evidence tooling (Playwright capture + inline GitHub embed).

SEO work uses a separate, upstream plugin — [AgriciDaniel/claude-seo](https://github.com/AgriciDaniel/claude-seo) — registered as an extra marketplace rather than vendored here, since it ships its own. Install it per-project when SEO work comes up: `/plugin marketplace add AgriciDaniel/claude-seo` then `/plugin install claude-seo@agricidaniel-claude-seo`.

## Install
```bash
/plugin marketplace add diecoscai/diego-cc-kit
/plugin install diego-cc-kit@diego-cc-kit
```
Update later:
```bash
/plugin marketplace update diego-cc-kit
/plugin update diego-cc-kit@diego-cc-kit
```
Local dev/testing: `claude --plugin-dir <clone>/plugins/diego-cc-kit`

## License
MIT
