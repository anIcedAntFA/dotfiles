# RTK — tried and dropped

I used [RTK](https://github.com/rtk-ai/rtk) ("Rust Token Killer") for a while and
dropped it on 2026-12-09. This note keeps the reasoning, and the file name, so
old links and blog URLs still land somewhere.

## What it did

An AI coding agent pays for every byte a shell command prints. RTK is a CLI proxy
that runs the real command and prints a **shorter** version of its output —
grouped, de-duplicated, truncated. "Proxy" means between the agent and the
_command_, not the network: it filtered output locally and sent nothing out.

I ran it in two modes:

1. **Rewrite hook.** A Claude Code hook turned `git log` into `rtk git log` (and
   `find` into `rtk find`) behind the agent's back.
2. **Explicit only.** After the hook was removed, a rule allowed one use: the
   agent could type `rtk rg PATTERN PATH` for large search output, and nothing
   else.

## What it cost

- **History on disk.** `~/.local/share/rtk/history.db` kept raw command lines for
  90 days, and `recall.db` kept compressed command output for 30 days.
- **Plaintext tee logs.** Full outputs went to `~/.local/share/rtk/tee/`, shared
  between personal and work sessions.
- **Consent state.** `~/.config/rtk/config.toml` recorded a telemetry-consent
  timestamp and was rewritten by `rtk config`. Telemetry was off.
- **Silent narrowing.** `rtk grep` is real `grep` with shorter output, but
  `rtk find` is a reimplementation: it skips gitignored files and dotfiles, caps
  results at 50, and rejects `-perm`, `-newer`, `-exec`. The agent typed a tool
  that sees everything and got one that does not. This is why the
  [search guard hook](claude-code.md#search-rule-and-guard-hook) refuses `find`.
- **Lossy output.** Truncated output ends in `+N more`; abbreviated tokens can
  hide the exact text a diff or a search needs.

## The numbers at drop time

Between removing the rewrite hook (2026-11-27) and the drop (2026-12-09):

| Command               | Runs | Note                          |
| --------------------- | ---- | ----------------------------- |
| `rtk rg`              | 0    | the only use the rule allowed |
| `rtk proxy pnpm lint` | 2    | the rule forbade it           |
| `rg`                  | 1896 | plain, no wrapper             |
| `fd`                  | 300  | plain, no wrapper             |

Told to use it only on request, the agent never did. The rule cost a section in
every session's instructions and bought nothing.

## What stays

Explicit `rg` and `fd`, plus the search guard hook that refuses recursive `grep`
and `find` and says what to run instead. On a large repo `rg` took 14 ms against
1.3 s for `grep -r`, and `fd` 9 ms against 209 ms for `find`. Fast tools with
short, honest output need no compression layer.

- [ripgrep.md](ripgrep.md) · [fd.md](fd.md) — the tools
- [ADR 0026](adr/0026-multi-account-claude-code-via-config-dir.md) — the account
  split, with the amendment that records the drop
- [research/search-tools-and-rtk.md](research/search-tools-and-rtk.md) — the
  dated research record from when RTK was in use

## Removing it

```sh
rm ~/.local/bin/rtk
rm -r ~/.local/share/rtk ~/.config/rtk
# then delete any rtk hook from ~/.claude/settings.json
```
