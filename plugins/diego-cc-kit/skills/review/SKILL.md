---
name: review
description: Use when Diego asks to review a diff, branch or PR ("review this", "revisá el PR", "is this ready to merge?"). One pass for bugs and one for code that can be deleted, in a single ranked report. Not for checking another agent's claims (verify) and not for applying fixes.
argument-hint: "[PR number or URL | branch | commit range]"
---

# Review: bugs and excess code in one report

Read-only. List findings, do not edit files, and do not post to GitHub unless asked.

## 1. Fix the target

Use the argument. Without one: the current branch against its merge-base with the default branch, plus uncommitted changes. State the target and its size in one line. If the diff is empty, say so and stop.

## 2. Bugs

Run the native `code-review` skill on that target, at the effort level Diego named or `medium`. Do not re-implement its search here. Keep every finding it returns, including low-confidence ones, and mark those as "unsure" instead of dropping them.

## 3. Excess code

Read the same diff again, only for code that should not exist. Go through every interface, class, option, helper and dependency the diff adds, one by one, and test each against the table. Open the callers before you call something unused.

| Tag | Meaning |
| --- | --- |
| `delete` | dead code, unused option, speculative feature |
| `stdlib` | hand-written version of something the language ships; name it |
| `native` | code or dependency doing what the platform already does; name it |
| `reuse` | the repo already has this helper; give its path |
| `yagni` | abstraction with one implementation or one caller, config nobody sets |
| `shrink` | same logic in fewer lines; show the shorter form |

Never flag as excess: validation of outside input, error handling that prevents data loss, security checks, accessibility, or a small test.

## 4. Report

Merge duplicates: when a cut also removes a bug, report it once, as the bug. Sort by severity.

- **Verdict** first: ready, ready after fixes, or not ready, with the reason in one sentence.
- **Bugs**: `file:line`, what breaks with a concrete input, the smallest fix, and a concept tag such as `[race condition]`.
- **Cuts**: `file:line`, tag, what to remove, what replaces it. End with `net: -N lines possible`.
- **Not checked**: anything you could not run or read. Omit it if empty.

An empty section is one line ("No bugs found"). Do not fill it with style remarks.
