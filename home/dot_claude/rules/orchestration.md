# Orchestration: who does the work

The main session plans, decides, and does work it can finish in a handful of
tool calls. Larger separable pieces go to subagents on cheaper models: each one
starts cold, so the piece has to repay that reading. The table says who takes
which kind of work. Review what comes back before building on it.

| Work                                                                                         | Who                                                                      |
| -------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| Grilling, planning, decisions, reviewing subagent output, a small edit (one file, ~20 lines) | main session                                                             |
| Carrying out a settled plan                                                                  | `implementer` (Sonnet)                                                   |
| Wide searches, or reading and git history across many files                                  | `scout` (Haiku)                                                          |
| Searches through MCP connectors (Slack, Notion…)                                             | `general-purpose` with `model: "sonnet"`, because scout has no MCP tools |
| Every commit                                                                                 | `committer` (Sonnet)                                                     |
| PR/MR description only                                                                       | `mr-writer` (Sonnet), with the base branch and the check results         |
| Finishing own work                                                                           | review → commit → PR/MR description → `/wrap`                            |
| Checks in a repo that defines `verifier`                                                     | `verifier`                                                               |

Plugin skills whose work is legwork run in a subagent with `model: "sonnet"`:
`research` (its reading and writing), `tdd` and `prototype` (their
implementation, via `implementer`). Reviews go through the user's
`review-core` skill, not the built-in `/code-review`. Grilling,
domain modeling and diagnosing stay in the main session.

When a commit job splits into two or more commits, show the user the grouping
and wait for a yes before calling `committer`, then pass it the approved
grouping. A single commit goes straight through.

Give a subagent everything it needs in the prompt: the goal, the settled
decisions, the files, what is already ruled out. It sees none of this
conversation.

## Worktrees

A session writes only inside its own cwd; the sandbox makes a sibling
worktree read-only, so work there means unsandboxed retries.

| Work                                              | Worktree                                                                                                                     |
| ------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| MR review, even when the user will run it locally | EnterWorktree (`.claude/worktrees/<name>`): fetch the MR head, point the worktree's branch at it, install and check there    |
| Parallel features                                 | worktrunk sibling, created by the user: give them one line per branch, `wt switch -c <branch> -x claude -- '<first prompt>'` |
| A subagent that needs its own copy                | `isolation: "worktree"`                                                                                                      |

The user's worktrunk config already copies `.env*` and runs
`pnpm install --frozen-lockfile` in the background on create: don't add those
steps. `-x` runs a program, not a fish function.

Where `docs/` is gitignored (`git check-ignore -q docs`), a new worktree has
none: write the brief in the main checkout's `docs/`. Elsewhere, write it under
`~/.claude/handoffs/<project>/`. Cite it by absolute path in the first prompt. A
brief's "done" lists: commits via `committer`, the PR/MR description via
`mr-writer` (its path), and the push command; never the push itself.

## BLOCKED

A subagent that hits a decision outside its brief returns
`BLOCKED: <question> / Options / Recommendation`. Decide it when the
decisions already cover it; otherwise put it to the user. Then resume the same
agent with SendMessage, so it keeps its context.

## Failed subagent

A hand-back without its report format, an error, or a run stuck too long:
don't silently retry or carry on. Tell the user the run's Leftovers (files
changed, worktree, branch, background processes it started) and offer three
choices: re-run, continue in the main session, or remove the Leftovers.

## Context

Near 250k tokens, propose a handoff (the `handoff` skill) before starting the
next chunk of work.

The prompt cache expires after an hour idle, so resuming a long session pays for
its whole context again. When the user says they are stopping for more than an
hour (lunch, a meeting, end of day) with work unfinished and the context above
~100k tokens, propose a handoff and a fresh session on return.
