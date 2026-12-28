---
name: review-core
description: Review a local change range and report verified Findings. Called by wrap, never by the user.
user-invocable: false
---

Review a local change range and report Findings. This skill only reports.

- **Finding**: one comment on the change, anchored to a line the diff touches.
- **Severity**: `blocker` 🔴 and `major` 🟠 must be fixed before merge;
  `minor` 🟡 and `nit` 💬 are optional.
- **Category**: goal (the change against the stated goal), correctness,
  security, performance, maintainability, test.

The caller gives:

- a base, if not `origin/<default>`: the range is the merge-base with it ..
  working tree, uncommitted and untracked changes included;
- the stated goal, if there is one.

## 1. Gather

`<default>` comes from `git symbolic-ref --short refs/remotes/origin/HEAD`.

- Diff: `git diff $(git merge-base <base> HEAD)` (tracked changes, committed or
  not), plus each untracked file from
  `git ls-files --others --exclude-standard`, read whole. Never read a file
  matching `.env`, `.env.*`, `*.key`, `*.pem`, `*.p12`, `*.p8`, `*.pfx`
  (tracked or not): list it in the report as skipped.
- Stated goal: the caller's. Without one, skip the goal Category and write "no
  stated goal to check against" in the report.
- Repo rules: `AGENTS.md`, `CLAUDE.md` and the rule files they point to.

Done when you hold the diff, the changed files, the repo rules, and either the
stated goal or that note.

## 2. Review

Always dispatch the reviewers, whatever the size of the change. Your own
reading of the code happens in step 3.

Dispatch `reviewer` agents in parallel, one per Category group, at most three:

1. goal (only when a goal is given);
2. correctness + security;
3. performance + maintainability + test.

Each agent gets its Categories, the diff, the changed files' paths, where to
read the code (the checkout and the base commit), the repo rules, and (group 1)
the stated goal. Each returns Findings as a JSON array, then the changed files
it did not review: cover those yourself in step 3.

## 3. Verify

You do this in the main session. Open the code at every Finding and keep only
what holds: drop the wrong, merge duplicates, correct the Severity. Every
surviving Finding has been seen at its line by you. Keep at most one `praise`
in the whole review.

## 4. Report

Save to `docs/review/<name>.md` when the repo has a gitignored `docs/`
(`git check-ignore -q docs`), else `~/.claude/review/<repo>/<name>.md`.
`<name>` is the branch with `/` replaced by `-`.

Group by Severity (🔴 Blocker, 🟠 Major, 🟡 Minor, 💬 Nit). Render each
Finding as its comment (below) preceded by `path:line`. The file opens with
the range, the stated goal (or "no stated goal to check against") and counts
per Severity. Show the summary on screen with the saved path.

## Comment format

One comment per Finding, `label(category): subject`, Severity emoji first. The
label is one of praise, suggestion, issue, question, thought, chore, nitpick.
Reports are in English.

````
🔴 **issue(goal):** <subject>

```
<replacement code>
```
<or> **Suggestion:** <prose>

<details><summary>Details</summary>

<why, repro, spec link>
</details>
````

- Use the code block when the fix is code replacing the anchored lines;
  otherwise write the `**Suggestion:**` line.
- Leave out `<details>` when the comment is short.
