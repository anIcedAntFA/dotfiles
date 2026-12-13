# Personal config here, company config in a separate agent kit

**Status:** accepted

On 2026-11-17 Bitdefender Labs published a public report of malware that targets
AI-agent configuration. A coding agent runs with your user's rights and obeys the
rules, hooks and settings it loads, so what it can read, it can leak. This repo is public and
feeds a blog, so it also has to stay free of anything that names an employer.

## Decision

This repo holds **personal and generic** config that any reader can learn from.
Company-specific config (hosts, registries, tokens, company rules and skills) lives
in a **separate agent kit** or is done by hand. It is never written, or even named,
here ([ADR 0002](0002-private-data-via-templates.md)). Two checks back that up:
`gitleaks`, and a lefthook allowlist that rejects any author or committer email
that is not the personal address or a GitHub noreply address, so no company domain
has to be listed ([docs/git.md](../git.md#commit-email-allowlist)).

The gate is the chezmoi var `machine`. On `machine = "work"` the agent kit owns
Claude Code's settings, rules, subagents, skills, hooks and statusline, and
`.chezmoiignore` stops this repo from writing them. On any other machine this repo
supplies a personal equivalent. The two copies overlap; that is accepted, and they
are synced by hand in both directions.

Safety layers on a non-work machine:

- **Permission deny rules** on secret files (all of `~/.ssh`, `.npmrc`, gopass store,
  GPG home, fish secrets, Claude credentials) and on `gopass show/cat/otp`.
- **Sandbox** with `failIfUnavailable`, so a missing sandbox stops the session
  instead of running unprotected, a domain allowlist for network, and `denyRead`
  on the same secret paths.
- **`run-untrusted`** for code from a repo you do not trust: a throwaway docker
  container with `--network none`, a read-only root, all capabilities dropped,
  running as your uid, with only the current directory mounted.
- **`git commit`, `git fetch`, `git pull`, `git push` and `git rebase` are
  excluded from the sandbox.**
  They need SSH signing and ssh. Accepted risk: git hooks run unsandboxed on
  those commands.
- **Settings are merged, not owned.** Claude Code rewrites `settings.json`
  (plugins, model, theme), so a `modify_` script merges a readable baseline into
  the live file and leaves every other key alone
  ([`modify_private_settings.json.tmpl`](../../home/dot_claude/modify_private_settings.json.tmpl)).
- **Plugins are installed by hand.** `claude plugin` writes them, so chezmoi does
  not track them ([docs/claude-code.md](../claude-code.md#plugins-install-by-hand)).
- **The gopass store stays local**, with an off-machine backup. It is not synced to
  anywhere an agent session runs.

## Considered options

- **Export tokens from fish config** — rejected. Every child process, including an
  agent's, would inherit them. Secrets stay in the store and are read on demand.
- **`npx skills add`** — rejected. It pulls unpinned third-party skills into the
  agent's instructions, the exact surface this ADR protects. Skills are vendored
  here or installed from named marketplaces by hand.
- **Passing the ssh-agent socket into the sandbox** — rejected. On Linux that needs
  `allowAllUnixSockets`, which also exposes `docker.sock`, a root-equivalent door.
  Excluding the three git commands is the smaller hole.

## Consequences

- A reader of this repo sees a complete personal setup with no employer in it.
- Rules, subagents and hooks exist in two places and can drift. Syncing is manual
  and goes both ways.
- Because the baseline replaces `sandbox` and `hooks` outright, anything a user
  adds to those keys by hand is lost on the next apply. Put it in the baseline.
- On the work machine none of the Claude files above are applied from here; the
  work Account layout is in [ADR 0026](0026-multi-account-claude-code-via-config-dir.md).
