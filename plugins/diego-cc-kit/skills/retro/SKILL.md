---
name: retro
description: Look back at one working session and propose a few changes to the agent setup (CLAUDE.md, rules, skills, hooks, or something to remove). Proposes only, never applies. User-invoked as /diego-cc-kit:retro. For usage patterns across many sessions, use the built-in /insights.
argument-hint: "[session id or topic; default: this session]"
disable-model-invocation: true
---

# Retro: what to change in the setup after a session

Read-only. Do not edit, create or delete files, memory included, until Diego approves a specific proposal.

## 1. Collect facts

Use the current session, or the one named in the argument (transcripts are in `~/.claude/projects/`). If you cannot find it, say so and stop.

List only what happened and can be pointed to: a correction from Diego, a command that failed and why, a repeated search, a wrong assumption, an instruction that was ignored or got in the way. One slip with no lasting cause is not a finding.

## 2. Check what already exists

For each fact, read the CLAUDE.md, rules, skills, hooks and `LESSONS.md` that apply. If something already covers it, find out why it did not work. Fix or shorten that instead of adding a second one.

## 3. Pick the simplest mechanism

Take the first one that solves it:

1. **Remove or shorten** an instruction that is wrong, repeated or ignored.
2. **CLAUDE.md or `LESSONS.md` line**: a short fact needed in most sessions of that repo.
3. **Rule**: only matters for certain files or paths.
4. **Skill**: a procedure of several steps, used now and then.
5. **Hook**: must happen every time and a script can check it.

Use the narrowest scope: the repo before `~/.claude`. Propose a global change only if the problem is not specific to one project.

## 4. Report

At most three proposals, most valuable first. For each one:

- **What happened**: the fact, with the command, file or message that shows it.
- **Change**: mechanism, file path and the exact text to add or remove.
- **Cost**: what it adds to the context or to maintenance.

"Nothing to change" is a good result: say it in one line and stop. Otherwise, end by asking which proposals to apply.

## Privacy

Never quote secrets, tokens or personal data; write `<REDACTED>`. Never carry names, code or details from one project into another project's files or into global config. Describe the general pattern, or keep the proposal in its own repo.
