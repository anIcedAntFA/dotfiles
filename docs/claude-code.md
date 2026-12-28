# Claude Code — one machine, two accounts

Run a **personal** Claude subscription and a **company Teams** account on the same
box without them ever colliding — the same "one machine, two identities" idea as
[git.md](git.md), applied to Claude Code.

## Why

The company Teams account has its own data-retention and privacy policy, so
company work must run under it — not under the personal login. But there is no
`/switch` command and no profile picker in Claude Code. What it does have is one
environment variable, `CLAUDE_CONFIG_DIR`, that relocates **everything** for an
account: the OAuth credential (`.credentials.json`), the full session history
(`projects/`), skills, plugins, and settings. Point two shells at two dirs and
you get two fully isolated accounts.

We drive that variable from a directory boundary — the **same** `ghqCompanyRoot`
that git's `includeIf` already uses — so the account follows where the repo lives,
with zero manual switching. No third-party tool; the wrappers are ~10 lines of fish.

## The layout — asymmetric on purpose

| Account      | Config dir            | How it's reached                                    |
| ------------ | --------------------- | --------------------------------------------------- |
| **personal** | `~/.claude` (default) | anything outside the company root; `command claude` |
| **work**     | `~/.claude.work`      | inside the company root; `claude-work`              |

Personal stays as the stock `~/.claude` — already logged in, nothing to migrate.
Only `~/.claude.work` is new. Neither dir is tracked by chezmoi; both live in
`$HOME` and hold a **plaintext** `.credentials.json` (mode 0600) — they must never
enter this public repo.

## The wrappers

Three autoloaded fish functions (`home/dot_config/fish/functions/`):

- **`claude`** — auto. If `$PWD` is inside `{{ .ghqCompanyRoot }}` it exports
  `CLAUDE_CONFIG_DIR=~/.claude.work`; otherwise it runs the personal default.
  `claude.fish.tmpl` is templated so the company path never lands in the repo.
- **`claude-work`** — force the work account from anywhere.
- **`claude-personal`** — force personal even inside a work dir (`env -u
  CLAUDE_CONFIG_DIR`).

Fish has no `VAR=val cmd` prefix syntax, so the wrappers use `set -lx` (local +
exported, function-scoped) and `env -u`. Each forwards `$argv` verbatim, so every
Claude flag and subcommand passes straight through.

> **Terminal only.** A fish function shadows `claude` only in an interactive
> shell. If you ever launch Claude Code from an editor (Zed's agent, say), the
> wrapper is bypassed and you get the default `~/.claude` (personal). To make the
> boundary editor-proof, drop a `.envrc` under the company root that exports
> `CLAUDE_CONFIG_DIR` — see [direnv.md](direnv.md). Not needed today: nothing
> launches Claude outside the terminal.

## What each machine gets

The gate is the chezmoi var `machine`.

- **`machine = "work"`** — a separate agent kit owns Claude Code's settings, rules,
  subagents, skills, hooks and statusline for both Accounts. `home/.chezmoiignore`
  stops this repo from writing them. The work Account directory is not
  chezmoi-managed at all: the old `CLAUDE.md` and `skills` symlink under
  `home/dot_claude.work/` are gone. Files already in `$HOME`
  are left as they are.
- **Any other machine** — this repo installs a personal equivalent into `~/.claude`:

| Target                                                              | What it is                                                  |
| ------------------------------------------------------------------- | ----------------------------------------------------------- |
| `rules/search.md`, `rules/shell.md`, `rules/orchestration.md`       | `rg`/`fd` rule, trustworthy shell output, who does the work |
| `agents/committer.md`, `implementer.md`, `scout.md`, `mr-writer.md` | the subagents the orchestration rule delegates to           |
| `agents/reviewer.md`                                                | reads one change for `review-core` and returns findings     |
| `skills/git-workflow`, `skills/handoff`                             | commit workflow, session handoff                            |
| `skills/grill`                                                      | interviews you about a plan and records the decisions       |
| `skills/wrap`                                                       | review → commit → PR/MR description, ends at push command   |
| `skills/review-core`                                                | reviews a local change range; only `wrap` calls it          |
| `hooks/search-guard.sh`, `precompact.sh`, `after-compact.sh`        | search guard, compaction hooks                              |
| `statusline-command.sh`                                             | statusline with the Account tag                             |
| `settings.json`                                                     | a safety baseline **merged** into the live file             |

The overlap with the kit is accepted; the two copies are synced by hand both ways.

What stays per-Account whatever the machine: `.credentials.json` (the login),
`projects/` history and `memory/`. That is what the Teams data policy is about.

## Safety baseline (`settings.json`)

Claude Code rewrites `settings.json` itself (plugins, model, theme, the allow-list
it grows as you approve commands), so a tracked copy would drift. Instead
[`modify_private_settings.json.tmpl`](../home/dot_claude/modify_private_settings.json.tmpl) is a
chezmoi `modify_` script: chezmoi feeds it the current file on stdin and writes
its stdout back. The baseline is a readable JSON heredoc inside it.

| Key                                                                  | Rule                                                                |
| -------------------------------------------------------------------- | ------------------------------------------------------------------- |
| `permissions`, `env`                                                 | shallow merge; baseline keys win, e.g. a live `allow` list survives |
| `sandbox`, `hooks`, `statusLine`, `attribution`, `cleanupPeriodDays` | replaced by the baseline                                            |
| everything else                                                      | untouched                                                           |

The baseline denies reading and editing secret files. All of `~/.ssh` is denied
rather than key by key, so the Read tool sees what the sandbox lets Bash see, and
a new key is covered without a new rule; `config` and `allowed_signers` hold
private hostnames and emails too. Read the rendered SSH config with
`chezmoi cat ~/.ssh/config`.

It asks before `docker`, `podman` and `git push`, turns the sandbox on with
`failIfUnavailable` and a network allowlist, and excludes `git commit`,
`git fetch`, `git pull`, `git push` and `git rebase` from the sandbox (they need
SSH, and the sandbox hides `~/.ssh`). `git push` still asks first: the `ask` rule
applies whether or not the sandbox does. Only a plain `git commit …` matches the
exemption: wrapped in `$(…)` or a pipe it runs sandboxed, cannot read the
signing key under `~/.ssh`, and fails (commit with a plain `git commit` and one
`-m` each for subject, body and footer). Running it twice gives the same file.

`env` sets `CLAUDE_CODE_DISABLE_SHIP=1`, which turns Claude Ship off: the cloud
code review and PR features.

It denies `gh pr merge`, approving with `gh pr review` (`--approve`, `-a`) and the
`gh api` form of merge. Merging and approving are yours to decide, not the
agent's. These rules match the command text, so they stop accidents, not an
attacker. Known gaps: a script that calls `gh`, a GraphQL call, approving through
`gh api`, a bundled flag such as `gh pr review 12 -ab ok`, the `-R` flag placed
before the subcommand, and a path hidden in a variable.

The sandbox may write to the Go build and module caches and to `just`'s script
dir under `/run/user/<uid>`, so `just check` runs inside it. It also blocks
paths that do not exist yet, such as `.mcp.json` and `.claude/skills`, with
unreadable placeholders; `dprint.json` excludes `.mcp.json` and `.editorconfig`
tells `shfmt` to skip `.claude/`, so neither tool trips over them.

The sandbox needs `bubblewrap` and `socat` on Linux. With `failIfUnavailable`, a
machine missing either one refuses every Bash call, so both are listed in
`packages/pacman-explicit.txt` and `pacman-wsl.txt`.

Test it without applying:

```sh
chezmoi execute-template < home/dot_claude/modify_private_settings.json.tmpl > "$TMPDIR/m.sh"
bash "$TMPDIR/m.sh" < ~/.claude/settings.json | jq .
```

For code you do not trust, use `run-untrusted` (`~/.local/bin/run-untrusted`): a
docker container with no network, a read-only root, no capabilities, your uid, and
only the current directory mounted.

## Bootstrap (new machine)

```sh
chezmoi apply          # fish wrappers, plus the non-work set above
claude                 # log in; claude-work for the company Account
```

On a work machine, the agent kit does the Claude side; see its own docs.

## Plugins (install by hand)

`claude plugin` and `claude mcp` write the plugin state into `settings.json` and
`~/.claude.json`, so chezmoi does not track them. Run once per machine:

```sh
# marketplaces
claude plugin marketplace add sveltejs/ai-tools

# plugins from the built-in official marketplace (install also enables;
# `claude plugin enable <name>` re-enables one you disabled)
claude plugin install mattpocock-skills@claude-plugins-official
claude plugin install gopls-lsp@claude-plugins-official

# Playwright MCP, pinned, user scope
claude mcp add --scope user playwright -- npx @playwright/mcp@0.0.85
```

Skills are not installed with `npx skills add`: it pulls unpinned third-party
instructions into the agent.

Stack-specific skills go in the project that uses that stack, not on the
machine. The Cloudflare set is installed with project scope inside the
Workers repo, so it lands in that repo's committed `.claude/settings.json`
and stays out of every other project's skill list:

```sh
claude plugin marketplace add cloudflare/skills
claude plugin install cloudflare@cloudflare --scope project
```

## Search rule and guard hook

Agents search through the shell, and left alone they type `grep -r` and `find`.
Two pieces move them to [`rg`](ripgrep.md) and
[`fd`](fd.md):

- **The rule** — [`rules/search.md`](../home/dot_claude/rules/search.md), loaded
  from `~/.claude/rules/`. It names the tools, and it sets the **escalation
  ladder**: `rg` → `rg -uu`, `fd -H` → `fd -HI -E .git`, and no "it does not
  exist" until the unrestricted step comes back empty. `rg` and `fd` skip
  gitignored files without saying so; the ladder is what makes that safe.
- **The guard hook** —
  [`search-guard.sh`](../home/dot_claude/hooks/executable_search-guard.sh), a
  `PreToolUse` hook on Bash. A rule is advice; the hook is the part that holds.

The guard **refuses** and explains; it never rewrites. Translating `grep` to `rg`
or `find` to `fd` mechanically is not safe (different regex dialects, no 1:1 for
`find` expressions), and a refusal leaves the agent knowing which tool it is
running and what that tool cannot see.

| Command                                         | Guard   | Why                                            |
| ----------------------------------------------- | ------- | ---------------------------------------------- |
| `grep -rn foo docs` (`-r`, `-R`, `--recursive`) | refused | that is `rg`'s job                             |
| `find . -name '*.md'`                           | refused | that is `fd`'s job                             |
| `cmd \| grep foo`                               | allowed | filtering a stream — nothing is skipped        |
| `grep foo file.txt`                             | allowed | one named file — nothing is skipped            |
| `git grep foo`                                  | allowed | different tool, explicit scope (tracked files) |
| `command find …` · `command grep -r …`          | allowed | the escape hatch                               |

`command …` is for what `fd` and `rg` cannot express (`find -perm`, `-newer`,
`-delete`; POSIX BRE). It runs the real tool and sees every file.

The guard once sat next to a command-rewrite hook (RTK) that turned `find` into a
reimplementation which skipped ignored files; that tool is dropped
([rtk.md](rtk.md)), and the guard now stands alone.

Test the guard without Claude:

```sh
echo '{"tool_input":{"command":"find . -name x"}}' | bash ~/.claude/hooks/search-guard.sh
```

It fails open: no `jq`, or input it cannot parse, lets the command through. It is
a nudge for a cooperative agent, not a security boundary — a heredoc body or a
`bash -c '…'` string is not inspected.

## Knowing which account you're in

The statusline (`~/.claude/statusline-command.sh`, shared by both dirs) reads
`$CLAUDE_CONFIG_DIR` and leads with a colored tag — green **personal**, red
**work** — so every session, auto or forced, shows its account. That variable is
exported by the wrapper and inherited by the statusline subprocess.

> Verify inheritance once: run `claude-work`, and check the tag is red. If your
> Claude build doesn't pass `CLAUDE_CONFIG_DIR` through to the statusline, have
> the wrappers also export a plain `CLAUDE_ACCOUNT` and read that instead.

## What's tracked (and what isn't)

**Tracked** (public repo, no secrets), all under `home/dot_claude/` and skipped on
`machine = "work"`:

- `rules/`, `agents/` (including `reviewer.md`), `skills/git-workflow`,
  `skills/handoff`, `skills/grill`, `skills/wrap`, `skills/review-core`, `hooks/`,
  `statusline-command.sh` — hand-authored, generic, no per-machine value. The
  statusline only reads `$CLAUDE_CONFIG_DIR` and matches a generic `*/.claude.work`;
- `modify_private_settings.json.tmpl` — the [baseline merge](#safety-baseline-settingsjson);
- the fish functions in `home/dot_config/fish/functions/` — `claude.fish.tmpl`
  renders `{{ .ghqCompanyRoot }}` per machine, so the company path stays out of the
  source (same pattern as [git.md](git.md) and [vpn.md](vpn.md)).

**Never tracked**: both `.credentials.json`, `projects/` history, `memory/`, the
installed `plugins/` ([install by hand](#plugins-install-by-hand)), and any
company-specific rule or skill. Those belong to the agent kit or to you.

## Related

- [git.md](git.md) — the same personal/work identity split for git (`includeIf`)
- [ghq.md](ghq.md) — where the company root (`ghqCompanyRoot`) comes from
- [direnv.md](direnv.md) — path-based env, the editor-proof upgrade
- [worktrunk.md](worktrunk.md) — one worktree per branch, for parallel sessions
- [rtk.md](rtk.md) — why the output filter was dropped
- [work-and-personal.md](work-and-personal.md) — the wider work/personal split
- [ripgrep.md](ripgrep.md) · [fd.md](fd.md) — the tools the search rule points at

## References

- Claude Code — [`CLAUDE_CONFIG_DIR` / settings](https://docs.claude.com/en/docs/claude-code/settings)
