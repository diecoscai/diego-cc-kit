---
name: interview
description: Use when Diego wants an idea, plan or decision questioned before acting ("grill me", "interview me", "entrevistame", "haceme preguntas"), about code or anything else. Also the interview step of triage.
argument-hint: "[idea, plan or decision]"
---

# Interview

Ask Diego questions with `AskUserQuestion` until nothing important is assumed. Never put the questions in plain chat text.

## Before the first round

- Look up facts yourself: code, config, docs, git history. Ask only for decisions, preferences and facts nobody but Diego has.
- List the open decisions and which ones depend on others.

## Each round

1. Ask only what can be decided now. A question that depends on an open answer waits for a later round.
2. Send up to 4 questions in one call, the ones that change the result most first.
3. Each question stands on its own: say what you found and why it matters. Put the recommended option first, marked "(Recommended)", and give each option its trade-off.
4. Read the answers literally, "Other" text above all. An answer can reject the question, change the goal or add a new one. Update the list, then ask the next round.

Cover these before you finish, skipping any that do not apply: goal and who it is for, what is out of scope, edge cases, "how could this fail?", how to undo it, and how we will know it worked.

Challenge a weak answer once, with the concrete problem it causes. Then respect the decision.

## Finish

Stop when the open list is empty or Diego says to stop. Summarize the decisions, the rejected options and anything still open, in a few lines. Ask one last `AskUserQuestion`: "Agree", "Change something" or "Keep asking". Do not start the work before "Agree".

When `triage` runs this, return the answers to it and skip the last question: triage asks for agreement on the plan.
