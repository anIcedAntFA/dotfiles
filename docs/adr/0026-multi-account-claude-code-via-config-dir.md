# Multiple Claude Code accounts via `CLAUDE_CONFIG_DIR`, keyed on the git company root

**Status:** accepted

We run a personal Claude subscription and a company **Teams** account on the same
machine. The Teams account carries the company's data-retention/privacy policy, so
company work must not run under the personal login. Claude Code has no account
switcher, but `CLAUDE_CONFIG_DIR` relocates an account's entire state — credential,
`projects/` history, skills, plugins, settings — so two dirs give two isolated
accounts.

## Decision

Drive `CLAUDE_CONFIG_DIR` from a directory boundary with three autoloaded fish
wrappers. `claude` auto-selects: inside the company ghq root it exports
`~/.claude.work`, elsewhere it uses the personal default `~/.claude`; `claude-work`
and `claude-personal` force a choice. The boundary is the **same**
`{{ .ghqCompanyRoot }}` template variable git's `includeIf` uses — one definition of
"this path is work" for both tools.

Choices worth recording:

- **Asymmetric dirs.** Personal stays the stock `~/.claude` (already logged in,
  no migration); only `~/.claude.work` is added. The symmetric alternative
  (`~/.claude.personal` + `~/.claude.work`, with an empty `~/.claude` as a
  "you forgot to pick" tripwire) was rejected as needless re-login + history
  migration for a fail-safe that a terminal-only launch path doesn't need.
- **fish wrapper, not direnv.** A wrapper needs zero per-repo files and covers the
  real launch path (the terminal). direnv would be editor-proof but wants a
  `.envrc` + `direnv allow` under the company root; recorded as the upgrade for if
  Claude ever gets launched from an editor.
- **Porous boundary, deliberately.** Skills and the statusline are shared across
  both accounts; `CLAUDE.md` (`@RTK.md`), `memory/`, history, credentials, and the
  RTK hook stay personal-only. `settings.json` is therefore _not_ shared — it
  carries the RTK command-rewrite hook — so the work dir gets its own hook-free
  `settings.json`, keeping RTK off every company session by construction.

## Consequences

- The company path never enters the public repo: `claude.fish.tmpl` renders
  `{{ .ghqCompanyRoot }}` per machine, and both config dirs (with plaintext
  `.credentials.json`) live untracked in `$HOME` — consistent with
  [ADR 0002](0002-private-data-via-templates.md).
- Only terminal launches auto-switch; an editor-launched session falls back to
  personal. Acceptable until something launches Claude outside fish, at which point
  add a company-root `.envrc`.
- The account signal depends on the statusline inheriting `CLAUDE_CONFIG_DIR` from
  the wrapper; if a future build stops passing it through, export a dedicated
  `CLAUDE_ACCOUNT` instead.
- **Amended (search rule + guard hook).** The shared set grew by two:
  `SEARCH.md` (the `rg`/`fd` rule, `@`-imported by a work-only `CLAUDE.md`) and
  the search guard hook. The boundary's reason is untouched — they proxy nothing
  and send nothing off the machine — so RTK, `memory/`, history and credentials
  stay personal-only, and the work `settings.json` is now "statusline + guard, no
  RTK" rather than hook-free.
- **Amended (RTK crosses; shared set managed by chezmoi).** RTK is no longer
  personal-only. The original rule over-read "proxy": RTK filters command output
  locally with telemetry off, so it sends nothing the Teams policy covers. Both
  accounts now run the RTK hook and import `RTK.md`. Accepted cost: company
  command output shares RTK's local history and plaintext tee logs with personal
  sessions, on a par with shell history. `settings.json` stays per-account, now
  only because Claude Code rewrites it (plugins, model, theme). The first work
  machine also showed the manual bootstrap does not hold — it had the RTK hook
  but no guard, no `skills` link and no `CLAUDE.md` — so the work `CLAUDE.md` and
  the `skills` symlink are chezmoi-managed (`home/dot_claude.work/`) on every
  machine. What the boundary still isolates: the login, `projects/` history and
  `memory/`.
- **Amended (agent kit).** On the `work` machine a separate agent kit installs
  the shared rules, subagents, skills, hooks and statusline into both Accounts.
  On other machines this repo installs them into the personal Account
  (`~/.claude`). The work Account directory is no longer chezmoi-managed: its
  `CLAUDE.md` and `skills` link were removed, superseding the earlier amendment's
  "chezmoi-managed on every machine". `RTK.md` is gone too. See
  [ADR 0028](0028-personal-dotfiles-company-config-in-agent-kit.md).
- **Amended (rtk dropped 2026-12-09).** RTK is gone. After its rewrite hook was
  removed (2026-11-27 to 2026-12-09), agents ran 0 `rtk rg` — the only use the
  rule allowed — and 2 `rtk proxy pnpm lint`, which the rule forbade. `rg` and
  `fd` stayed in use: 1896 `rg` and 300 `fd` commands in the same window (on a
  large repo `rg` took 14 ms against 1.3 s for `grep -r`, `fd` 9 ms against 209 ms
  for `find`). `RTK.md`, the RTK hook and the RTK config are gone from both
  Accounts and from this repo; the search rule (`rg`/`fd` plus the guard hook)
  stays. See [docs/rtk.md](../rtk.md).
- Full guide: [docs/claude-code.md](../claude-code.md).
