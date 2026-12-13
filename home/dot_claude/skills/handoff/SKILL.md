---
name: handoff
description: Write a HANDOFF.md so a fresh session can pick up this work, then point the memory at it. Use when the user asks for a handoff, or agrees to one after Claude proposes it near 250k tokens.
argument-hint: "[what the next session will do]"
---

Write the state of this work to a file a fresh session can start from. The
user runs `/clear` or opens the new session; you stop after step 4.

## 1. Where

- Repo with a gitignored `docs/` (`git check-ignore -q docs`):
  `docs/<topic>/HANDOFF.md`, next to the topic's `DECISIONS.md` / `TASKS.md`
  when they exist. Reuse the topic folder this work already uses.
- Anywhere else: `~/.claude/handoffs/<project>/<YYYY-MM-DD>-<topic>.md`.

An existing HANDOFF.md for the topic is updated in place: the "Next session"
section is rewritten, finished items move to Done.

## 2. Write

```md
# <Topic>: handoff

<one line: the goal>. Decisions: <path to DECISIONS.md or similar> | none.

## Done

<outcome per item; branch, commit range, pushed or not>

## Open

<decisions waiting on someone, known problems, unverified claims>

## Next session: start here

<numbered steps, the first one doable without reading anything else;
skills to load; files to read first>
```

Reference specs, decisions, plans, commits and artifacts by path, hash or URL
instead of restating them. Write what only this conversation knows: the
reasons, the dead ends, the user's stated preferences. Redact secrets and
tokens. When `$ARGUMENTS` names the next session's focus, shape "Next
session" around it.

Done when a reader with no access to this conversation could take step 1 of
"Next session" correctly.

## 3. Memory

If this project has an auto-memory entry for the topic, update its status
line and its "resume via <path>" pointer; otherwise add one. Use absolute
dates.

## 4. Tell the user

Print the path and the one line to start the next session with:
`Read <path> and continue from "Next session: start here".`
