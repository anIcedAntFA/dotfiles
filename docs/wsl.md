# WSL guest

How this setup runs inside an Arch Linux guest on WSL2, for anyone on Windows 11
who wants the terminal layer — fish, zellij, starship, git, mise, ghq, gopass —
without booting Linux.

- **Terms** (_Desktop host_, _WSL guest_, _Windows host_): [CONTEXT.md](../CONTEXT.md)

## Why a guest, not native Windows

fish has no native Windows build, so a native setup would need a PowerShell twin
for the shell, its functions and every `dot-*` script, kept in step forever. A
WSL2 guest reuses the same Arch userland, the same package names and the same
`home/` source: `.chezmoi.os` is still `linux`, so the change is one ignore block
and one branch in the package script. The Windows host only supplies the desktop
the guest lacks (terminal emulator, window management, input method, GUI apps),
which you set up on the Windows side yourself.

## What applies and what is skipped

| Layer                                            | Lives in          | Managed by                                    |
| ------------------------------------------------ | ----------------- | --------------------------------------------- |
| fish, zellij, starship, git, mise, ghq, gopass   | WSL guest         | chezmoi — the same `home/` source as on Linux |
| Repos (`ghqRoot`), Docker, Claude Code           | WSL guest         | —                                             |
| Terminal emulator, window management, IME        | Windows host      | by hand                                       |
| Editors, browsers, chat                          | Windows host      | its own installers                            |
| niri, Noctalia, darkman, fcitx5, greetd, Ghostty | Desktop host only | chezmoi — skipped on a WSL guest              |

chezmoi tells a WSL guest from a Desktop host by the kernel release string (WSL2
tags it `microsoft`); nothing is prompted. On a guest, `home/.chezmoiignore`
drops every desktop target and the package script switches to the terminal-only
lists (`packages/pacman-wsl.txt`, `packages/aur-wsl.txt`). The **machine
profile** does not change: a WSL guest on a `work` box is still `work`.

Some Desktop-host pieces have nothing to replace them on the guest:

- **darkman** — there is no dconf, so `auto-sync-theme` is a no-op and the guest
  keeps whichever theme was last chosen. Switch by hand.
- **gnome-keyring** — not needed; nothing in the guest asks for a Secret Service.
- **Zed** — runs on Windows and reaches the guest over its WSL remote; see
  [zed.md](zed.md#windows-host--wsl-guest).

## Install Arch

From an elevated PowerShell, then reboot if asked:

```powershell
wsl --install archlinux
wsl --set-default archlinux
```

The second line matters when another distro is already there: bare `wsl`, the VS
Code WSL extension and `\\wsl.localhost\` all follow the default. Drop an old
distro with `wsl --unregister <name>` only once you are sure — it deletes that
filesystem for good.

## Set up the guest

1. **User and sudo.** The Arch image boots as root with no user:

   ```sh
   pacman -Syu sudo
   useradd -m -G wheel <you> && passwd <you>
   EDITOR=nano visudo          # uncomment the %wheel line
   ```

   Then, back in PowerShell: `wsl --manage archlinux --set-default-user <you>`.

2. **Dotfiles:**

   ```sh
   sudo pacman -S --needed git chezmoi
   chezmoi init --apply <this repo>
   sudo cp "$(chezmoi source-path)/../etc/wsl.conf" /etc/wsl.conf
   ```

   `chezmoi init` prompts for your private values once and leaves its own clone in
   `~/.local/share/chezmoi`. Once the repo is also cloned under `ghqRoot`, replace
   that clone with the symlink from [chezmoi.md](chezmoi.md) — until then, edits
   in the working copy never reach `$HOME`.

3. **Packages:**

   ```sh
   cd "$(chezmoi source-path)/.."
   sudo pacman -S --needed - < <(grep -v '^#' packages/pacman-wsl.txt)
   chsh -s /usr/bin/fish
   ```

   `yay` is an EndeavourOS package, not an Arch one — build it from the AUR
   first if `packages/aur-wsl.txt` is wanted. `lefthook` is in neither list. The
   runtimes and this repo's dev tools (`just`, `dprint`, `lefthook`…) come from
   mise: `mise install` in `~`, then `mise trust && mise install` in the repo.

4. **Restart the guest** so `wsl.conf` and the new shell take effect:
   `wsl --shutdown` from PowerShell, then open the Arch distro again.

5. **Repos:** keep them in the guest's filesystem, never under `/mnt/c` —
   cross-OS file access is the slow path, and NTFS loses modes and case
   sensitivity.

6. **Docker:** the engine runs inside the guest — no Docker Desktop, so no
   licence question:

   ```sh
   sudo systemctl enable --now docker
   sudo usermod -aG docker "$USER"     # then restart the guest
   ```

   If Docker Desktop is already on the Windows host, keep it stopped and leave
   its WSL integration off for this distro, or two `docker` clients end up on
   `PATH`.

7. **CA certs:** a corporate proxy may need its CA in the guest's trust anchors —
   [certs.md](certs.md).

## Check it works

- `wsl --status` works and `wsl --install archlinux` is allowed by your policy.
- Networking inside the guest works with your VPN up. If it does not, try WSL's
  mirrored networking in `%USERPROFILE%\.wslconfig`.
- `ssh -T git@github.com` reaches GitHub, and `git commit -S` signs.
- `gopass ls` decrypts a secret, if you use [gopass](gopass.md).
- `wl-copy` / `wl-paste` reach the Windows clipboard through WSLg (used by
  `dot-clip-copy` / `dot-clip-paste`).
- Your editor opens a guest folder: `zed .` or `code .` typed in the guest opens
  it in the Windows editor, connected to the guest.
- `docker run --rm hello-world` runs.

## References

- [Arch Linux WSL image](https://gitlab.archlinux.org/archlinux/archlinux-wsl)
- [WSL configuration (`wsl.conf`, `.wslconfig`)](https://learn.microsoft.com/en-us/windows/wsl/wsl-config)
- [chezmoi: detect WSL](https://www.chezmoi.io/user-guide/machines/windows/#detect-windows-subsystem-for-linux-wsl)
