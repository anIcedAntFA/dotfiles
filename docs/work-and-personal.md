# Work and personal on one machine

One box, two worlds: your own projects and an employer's. The pattern here keeps
them apart with **one company root** (a single directory under which all company
repos live) and a handful of config files that key off it. Nothing about the
employer enters this public repo.

## The one boundary

The chezmoi var `ghqCompanyRoot` (say `~/workspace/<company>`) is the one
definition of "this path is work". Everything below reads it, so moving the root
moves all of them. Where it comes from: [ghq.md](ghq.md).

## What switches on it

| Concern             | How                                                                                                  | Guide                                             |
| ------------------- | ---------------------------------------------------------------------------------------------------- | ------------------------------------------------- |
| Git identity        | `includeIf "gitdir:{{ .ghqCompanyRoot }}/"` pulls in `config-work` (work email, signing key)         | [git.md](git.md)                                  |
| SSH                 | A second `Host` entry for the work git host, with its own key and `IdentitiesOnly`                   | [ssh.md](ssh.md)                                  |
| Commit verification | A `run_onchange_` script builds `~/.ssh/allowed_signers` from whichever public keys exist on the box | [git.md](git.md#signing-commits-with-ssh-not-gpg) |
| Claude Code account | The `claude` fish function sets `CLAUDE_CONFIG_DIR=~/.claude.work` inside the root                   | [claude-code.md](claude-code.md)                  |
| VPN                 | `vpn-connect` reads the portal host from a template var                                              | [vpn.md](vpn.md)                                  |

The work `config-work` file is always named `config-work`, whatever the company
is called: chezmoi cannot template a file's name, only its contents
([chezmoi.md](chezmoi.md)).

## What never enters the repo

The repo is public. Company names, hosts, emails, paths and tokens are template
variables (`{{ .workEmail }}`, `{{ .workGitHost }}`, `{{ .workVpnPortal }}`,
`{{ .ghqCompanyRoot }}`) filled from `~/.config/chezmoi/chezmoi.toml`, which is
gitignored. Secrets live in
the gopass store, not in files here.

Three guards catch a slip:

- **gitleaks** scans staged changes on commit and the full history on push.
- **The email allowlist** rejects any commit whose author or committer email is not
  the personal address or a GitHub noreply address. It lists no company domain, so
  it works without naming the employer ([git.md](git.md#commit-email-allowlist)).
- **The company-term check** rejects staged lines, file names, commit messages and
  pushes that contain a word from a private list kept outside the repo
  ([git.md](git.md#company-term-check)).

## Company tooling lives elsewhere

Company-specific Claude rules, skills, hooks and registry settings belong to a
separate agent kit, or are done by hand. On a machine with `machine = "work"` the
kit owns Claude Code's settings and this repo steps aside; on other machines this
repo supplies a personal set.

## Related

- [git.md](git.md) · [ssh.md](ssh.md) · [ghq.md](ghq.md) · [vpn.md](vpn.md)
- [claude-code.md](claude-code.md) — the two Claude Accounts
