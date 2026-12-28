---
name: wrap
description: "Wrap up your own branch: review, commit, PR/MR description, then hand you the push command. Never pushes or creates the PR/MR."
disable-model-invocation: true
argument-hint: "[base branch]"
---

Take the working tree to a pushable branch in one chain. The user pushes and
creates the PR/MR; this ends at the push command. Any step that fails stops the
chain and reports what is left.

## 1. Review

Run the `review-core` skill over the working tree against `origin/<default>`
(`$ARGUMENTS` when given), with the stated goal from this conversation when
there is one. Local report only.

## 2. Stop

Show the report and wait. With any 🔴 or 🟠 Finding the chain halts here until
the user picks one of:

- fix: dispatch the `implementer` agent with those Findings as the plan, then
  run `review-core` again;
- override: the user names the Findings they override; keep that list for
  step 4.

With only 🟡/💬 Findings, or none, go on once the user says so.

## 3. Commit

When the changes split into two or more commits and the user has not given the
grouping, show it (each subject with its files) and wait for a yes. Then
dispatch the `committer` agent with the approved grouping. A single commit goes
straight to `committer`.

## 4. PR/MR description

1. Check results: reuse the ones this conversation has for the current HEAD (a
   `verifier` run, type-check, tests). Else run the repo's `verifier` agent when
   it defines one. Else go on; the description will say "not run".
2. Dispatch the `mr-writer` agent with: the base branch (`$ARGUMENTS`, or none
   to use the remote default), the check results verbatim, the override notes
   (which Findings were overridden and why), and anything from this
   conversation a reviewer needs (the reason for the change, decisions worth
   stating).
3. Relay its reply as it is: the title line, the saved path, and the fenced
   body.

## 5. Hand over

Finish with the push command for the branch, for the user to run:
`git push -u origin <branch>`, the saved PR/MR description path, and the report
path. Print the command and leave the pushing to the user.
