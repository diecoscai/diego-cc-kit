---
name: orchestrate
description: Use when deciding how to delegate work across sub-agents — choosing between self-handling, one agent, parallel agents, or a worktree-isolated team — and for model routing and git-worktree conventions for parallel work.
---

# Agent Team Orchestration

## Delegation Decision

Default is **self-handle**. Delegation is the exception you justify, not the reflex.

Run both gates in order. Delegate only if BOTH pass:

**Gate 1 — Size.** Can you finish it yourself in roughly ten tool calls or fewer?
Yes → do it yourself. No exceptions for "but an agent could do it in parallel";
spawning costs more wall-clock than ten reads.

**Gate 2 — Independence.** Do the tracks touch disjoint file sets, share no state, and
have no ordering between them? If any track needs another's output, or two would edit the
same file, it is one track — hand it to one agent, or do it yourself.

Both gates pass → **one** agent. Only split into several when the tracks are so large
that one agent would run out of room, not because splitting "feels parallel".

**Split by scope, never by role.** One agent owns its track end-to-end: implement, test,
clean, self-check. Do not build specialist pipelines (implementer → cleaner → hardener →
reviewer as separate agents) — every handoff loses context and serializes the work, and
the roles are an org chart, not a decomposition. The one legitimate role split is the
fresh-context verifier, and only because its value IS the independence, not the specialty.

**Caps (hard):**
- Max **3** concurrent subagents. Reaching 3 is a signal to re-check Gate 2, not a target.
- **4+ agents / TeamCreate**: only for pre-planned worktree-isolated tickets, and only
  when the user asked for a team or approved a plan that names one. Never spun up on your
  own initiative.
- Never spawn an agent to verify, double-check, or re-read work you just did yourself.
- Never spawn an agent for a single file read, grep, status check, or one-line fix.

**Never delegate:** git operations, PR creation, GitHub issue updates, final integration,
the decision of what to delegate.

**Known control flow → script it, don't supervise it.** If the steps and their order are
known before starting (fixed pipeline, fan-out over an enumerable list), the sequencing
belongs in deterministic code — a Workflow script (only when the user opted into
workflows) or a plain loop in the main session — with agents at the nodes. An agent
deciding transitions that are already fixed adds nondeterminism exactly where you wanted
none. Reserve agent judgment for steps whose outcome actually changes what happens next.

A scripted pipeline needs its fail-path designed too, not just the happy path:
- **On a step failure, resume at that step** with the failure context attached — never
  restart the whole chain, never fall back to ad-hoc per-step judgment.
- **Draft the terminal acceptance check before spawning stage 1.** A check written after
  seeing the output tends to fit the output.
- **Dry-run the chain on paper first**: for 2+ chained spawns, check each stage's output
  contract against the next stage's Inputs before spawning stage 1. A gap found here
  costs one sentence; found after stage 2 spawns, it costs a wasted agent.

## Responsibility Split
- **Main session**: task decomposition, git operations (commit, push, PR), GitHub issue updates, final integration, verification coordination
- **Sub-agents**: codebase exploration, implementation, test writing, documentation
- Sub-agents must NOT: commit, create PRs, update GitHub issues, modify files outside assigned scope

## Executor ≠ Verifier — for delegated work only

This rule exists because you cannot audit a sub-agent's diff from its own summary. It does
not apply to work you did yourself.

The dominant sub-agent failure is not a crash or a timeout — it is plausible-wrong output
delivered with a confident DONE. Two consequences:
- **You design the check, not the agent.** The `## Verification` field in the brief is the
  orchestrator's contribution: the property that must be true, chosen before spawning. An
  agent left to pick its own check picks one its output passes.
- **A report's narrative counts as nothing.** Only command output the agent pasted (or you
  re-ran) is evidence. "Tests pass" without the test output is a claim, not a result.

- **A lane's or sub-agent's report** → you verify it yourself: re-run its verify commands on
  its branch, and for anything visible, against the deployed preview. Agents never call
  their own work verified, proven or live. "Proven" means raw output, a request line or a
  screenshot you produced. Anything else goes back as not verified: "Report <file> is not
  verified: my run of `<command>` gave <pasted line>, the brief expects <X>."
- **A whole branch heading for a PR/merge** → a fresh-context verifier (see the `verify`
  skill) may add a second look. It reports PASS/PARTIAL/FAIL with evidence, and never
  modifies code.
- **Work you did yourself** → no verifier. Run the project's gate inline, read the output,
  move on. Don't re-run your own gate for ceremony, and don't spawn an agent to check your
  own diff.
- **Delegated work you can confirm in one command** (a one-line fix, a config edit, a doc
  change) → just run the command. A verifier agent costs more than the check it performs.

## Finishing Beats Starting
Always check for review/verification/blocked work before starting new tasks. Completing in-flight work has higher priority than spawning new work.

A delegation round isn't finished until every spawned agent's report is collected — an
agent id with no result is unobserved work, not done work.

## Retry Policy — one different retry, then the user

Applies to a verifier FAIL and to an agent that errors out or returns nothing (treat both
as FAIL):

- **Retry once, and the retry must differ.** Carry the failure evidence into the brief
  (what failed, why) and/or escalate effort per Routing. An identical respawn is the same
  coin flip — expect the same confident-wrong DONE.
- **A second failure on the same task escalates to the user**, with both failure reports.
  Not a third attempt, not a silently shrunken scope.

## Sub-Agent Spawn Template

Hand over the **complete** specification in the spawn message and let the agent run to
completion. A spawn that says "start on X and report back for direction" wastes the round
trip — the agent will do better with the whole task than with the first third of it.

```
## Objective     — one measurable sentence: what is true when this is done
## Inputs        — absolute file paths, existing patterns to match, decisions already made
## Deliverables  — every file to create/change and what each must contain
## Non-goals     — what NOT to touch, refactor, rename, or "improve while in there"
## Verification  — the exact commands that prove it works (proven to exist in this repo)
## Worktree      — path and branch (required for any agent that writes files)
## Model/effort  — set explicitly at spawn (see Routing); never inherit
CRITICAL:        — one imperative sentence (the single hardest constraint)
```

Rules for composing it:
- Resolve ambiguity **before** spawning. An unresolved question in the brief comes back as
  a blocked agent or an invented answer.
- Every value the agent must use verbatim (names, paths, magic numbers, signatures) goes
  in the brief. Do not make it re-derive them.
- Do not paste session history. The agent needs its task, the interfaces it touches, and
  the constraints — nothing else.
- Say "deliver exactly this scope; if you think the spec is wrong, say so in one sentence
  and continue as specified." Opus 5 expands scope on its own otherwise.
- Do not ask for progress check-ins. Ask for one final report.
- Require the final report to account for every `## Deliverables` item — done / partial /
  skipped, with the verification output for each. A bare DONE with no per-item accounting
  is not a report; it is how 3-of-5 gets read as 5-of-5.
- Tell the agent: on an ambiguity the brief doesn't resolve, stop and report the blocking
  question instead of guessing — a wrong guess costs more than the round trip.

## Long-lived lanes

For a multi-step build with steady streams of work (UI, CMS, platform...), keep named lanes
instead of one agent per brief:

- **Spawn once per phase**: `Agent(name: "<project>-<lane>", model: "sonnet")`, in its own
  worktree on `lane/<lane>`, and only if `ListAgents` doesn't already show the lane. Trust the
  worktree directory in `~/.claude.json` before spawning, or the agent blocks on the dialog.
- **Brief file first**: write each brief to a file (spawn template above) before dispatching.
- **One brief at a time** through `SendMessage` to the named lane. A lane that finishes pulls
  the next brief whose dependencies are merged, even if it belongs to the next phase.
- **Reports go to files.** The lane writes its report file; you read the file, not the
  message (see the `name` bug below).
- **Fresh lanes at each phase**, so context doesn't keep growing. State lives in the brief
  and report files, so a lost lane is respawned from disk.

## Spawn Hygiene & Idle Recovery

Hard spawn rules — each one avoids a known harness bug (anthropics/claude-code):

- **Pass `name` only for long-lived lanes** (they need `SendMessage`). With agent-teams
  active, `name` switches the spawn to the teammate protocol and the final message can be
  lost (arrives as an empty `idle_notification`, never as a `task-notification`) — #71723,
  confirmed by maintainers. That is why lanes write their report to a file.
- **`run_in_background: true` (Bash) is forbidden inside a subagent.** An in-process
  subagent has no wake inlet: if it ends its turn waiting for the notification, it stays
  idle forever while the result sits on disk (#78782). All subagent Bash is foreground; if
  something takes >10 min, the subagent should poll a marker file with a deadline, never
  wait on a notification.
- **A background subagent has no Agent tool.** Don't ask it to delegate in turn; it looks
  idle. If the task needs fan-out, the main session does the fan-out.
- **`Monitor` inside a subagent does not work** — the wake is dropped. Top-level only.

Recovery protocol when a subagent goes idle with no report (in order, stop at the first
step that works):

1. **Nudge 1**: `SendMessage` asking for the result.
2. **Nudge 2** (the one that usually works — #87009): "Send your complete report NOW as a
   single message." The agent almost always finished; the report got lost in the channel.
3. **Read the work from disk**: `bash "${CLAUDE_PLUGIN_ROOT}"/scripts/subagent-diag.sh`
   lists the session's subagents with their tool calls and last message. The full
   transcript is at `~/.claude/projects/<cwd-encoded>/<session-id>/subagents/agent-<id>.jsonl`.
   If the deliverable is there, use it and kill the agent (`TaskStop`).
4. **Re-dispatch** only if the JSONL shows incomplete work — and with the same brief,
   never "continue where you left off" (the new agent has none of the dead one's context).

Never: restart the parent session (recovers nothing), retry `SendMessage` in a loop, or
re-dispatch without reading the JSONL first (the work is usually complete on disk).

## Routing — effort is the primary lever, model is secondary

Pick **effort** first: it is the main control on token cost and latency, and `low`/`medium`
hold quality on most work. Only then pick the model. Reaching for a cheaper model to save
cost, while leaving effort high, optimizes the wrong knob.

| Task shape | model | effort |
|---|---|---|
| File lookup, grep, "where is X", status check | haiku | low |
| Broad read-only sweep across many files | sonnet | low |
| Docs/API lookup, summarizing a known source | haiku | low |
| Single-file mechanical edit from a complete spec | sonnet | low |
| Test writing against an existing pattern | sonnet | medium |
| **Multi-file feature, refactor, lane work** | **sonnet** | **medium** |
| One-shot mechanical task (seed data, asset copy, codemod, rename) | sonnet | low |
| Review of a diff, debugging an unknown root cause, plan design | coordinator (Opus main session), not a sub-agent | high |
| A lane attempt already failed at medium | sonnet | high |
| Orchestrator's own loop (triage, dispatch, verify, bookkeeping) | session model | low–medium |

`fable`: never spawn a sub-agent on fable.

**Lanes run on Sonnet; judgment stays with the coordinator.** The coordinator writes briefs
complete enough for Sonnet, verifies every report itself, and keeps the decisions. A
sub-task that needs Opus-level judgment is not a lane task: handle it in the main session.

**Escalate effort, not model, first.** An agent that stalls or returns a shallow result at
`medium` usually needs `high` on the same model, not a different model. Step to `xhigh`
only for demanding agentic work that already failed at `high`.

**Per-spawn, not per-agent.** Set `model` AND `effort` explicitly on every Agent call —
they override the sub-agent's frontmatter. A lane is `model: "sonnet"` even when its agent
type pins something else. In workflow scripts, the same two knobs are `opts.model` and `opts.effort`
(`'low'|'medium'|'high'|'xhigh'|'max'`).

## Git Worktree Rules
**Any sub-agent that writes files gets its own worktree — never spawn a writer into the shared checkout.** A writer in the shared checkout can switch branches or dirty the tree under the main session (and under other live sessions). Read-only agents (researcher, verifier) may share the checkout.
```bash
git worktree add ../wt-GH-<number>-<slug> -b feat/GH-<number>-<slug>
```
- Main worktree stays on integration branch
- One agent per worktree — never two agents in the same worktree
- Branch naming: feature/, fix/, chore/ (existing convention)
- After merge, cleanup: `git worktree remove ../wt-GH-<number>-<slug>`
