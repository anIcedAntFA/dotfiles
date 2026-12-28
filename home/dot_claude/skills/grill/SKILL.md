---
name: grill
description: Interview me about a plan until every decision is settled, and write the decisions down as we go.
disable-model-invocation: true
argument-hint: "<plan, question or link>"
---

Interview the user relentlessly about `$ARGUMENTS` until you share one
understanding of it. Map it as a **design tree**: every decision branches into
the decisions that hang off it.

## 1. Facts

Finding facts is your job; decisions are the user's. Look up whatever the
environment can answer (code, docs, git, MCP sources) before asking, and
delegate the reading by the `rules/orchestration.md` table. A lookup still running
holds back only the questions that depend on it.

Find where this work records its decisions, the **record**:

- `docs/<work>/DECISIONS.md` exists: read it and the `GLOSSARY.md` beside it
  (or the repo's own). Its settled decisions stay settled; reopen one only by
  naming its number and what changed.
- None: add one question to round 1, "Where do I write this?", recommending a
  path: `docs/<work>/` in a repo whose `docs/` is gitignored, else
  `~/.claude/docs/<work>/`. "Don't write" is a valid answer: the session then
  leaves no files.

## 2. Rounds

The **frontier** is every decision whose prerequisites are settled. Ask the
whole frontier in one round, then wait. A question that depends on another one
still open belongs to a later round.

```
❓ **Q1** - **<title>**: <question, with choices when there are several>

➡️ <recommended answer, and why>

---

❓ **Q2** - …
```

- Word each question so "yes" accepts the recommendation.
- Number on across rounds (Q1–Q5, then Q6…), so an answer names one question.
- Open a round with the facts that shape it, including any that contradict
  what the user said or an earlier decision.
- Test a boundary with a concrete case ("the PR/MR merges while the review is
  still a draft: then what?").
- "The rest agree" settles every other question as recommended. An answer that
  is unclear, or that is itself a question, stays open: answer it and ask
  again.

After each answer, recompute the frontier.

## 3. Record

Write to the record after each round, so an interrupted session loses nothing:

- **Decision**: the next number in the file's own series (`D12.`), under a
  dated heading for this session: what was decided, why, and the alternative
  rejected when there was a real one. A decision that changes an earlier one
  says `Amends D7`; the old text stays.
- **Term**: when the user and the glossary use a word differently, or one word
  covers two things, settle on one and write it to `GLOSSARY.md`: one or two
  sentences on what it is, with the rejected words under `_Avoid_`. Project
  terms only, no implementation.
- **ADR**: offer one only in a repo that has `docs/adr/`, for a decision that is
  hard to reverse, surprising without its context, and a real trade-off.

## 4. Finish

The frontier is empty when every branch was visited and nothing is silently
assumed. Then list what will be done, in order, with who does each part and
anything the user must do by hand, and ask for the go-ahead. Work starts on
that yes.
