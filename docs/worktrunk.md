# worktrunk — one worktree per branch

## Why

Two sessions cannot share one checkout: they would switch branches under each
other. [worktrunk](https://worktrunk.dev) (`wt`) gives each branch its own git
worktree in a sibling directory, so parallel sessions stay apart. It wraps
`git worktree` and runs hooks that set up and clean up the new directory.

It is in Arch `extra`, and listed in both
[`pacman-explicit.txt`](../packages/pacman-explicit.txt) and
[`pacman-wsl.txt`](../packages/pacman-wsl.txt).

## What the config does

[`config.toml`](../home/dot_config/worktrunk/config.toml) →
`~/.config/worktrunk/config.toml`. It is user config only: no repo commits a
`.config/wt.toml`.

| Setting         | What it does                                                                  |
| --------------- | ----------------------------------------------------------------------------- |
| `worktree-path` | puts the worktree beside the repo, as `../<repo>.<branch>`                    |
| `pre-start`     | copies the gitignored `.env*` files from the primary worktree, at any depth   |
| `post-start`    | runs `pnpm install --frozen-lockfile` in the background, if there is a lock   |
| `pre-remove`    | copies `docs/` back to the primary worktree, without overwriting a file there |

`pre-start` blocks, so the env files are there before anything starts in the
worktree.

The copy before remove exists because `docs/` is gitignored in many repos:
`wt remove` would delete whatever a session wrote there (MR descriptions, notes).
In a repo that tracks `docs/`, files that exist only on the branch are copied too,
and show up as untracked in the primary worktree.

The file is not a chezmoi template on purpose. It holds worktrunk's own
`{{ … }}` variables, which chezmoi would try to render.

## Everyday commands

```sh
wt switch -c <branch>   # create the branch and its worktree
wt switch <branch>      # go to an existing one
wt list                 # worktrees and their status
wt remove               # remove this worktree; delete the branch if merged
wt merge                # squash, rebase, fast-forward the default branch, remove
```

`wt merge` stages everything by default, untracked files included; check
`git status` first.

For `wt switch` to change the shell's directory, run `wt config shell install`
once. That is not tracked here.

## Related

- [git.md](git.md) — identities and the commit checks, which apply in every worktree
- [claude-code.md](claude-code.md) — the sessions that run in these worktrees
