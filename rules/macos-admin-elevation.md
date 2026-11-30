---
trigger: model_decision
description: Activate when running macOS commands that require root/sudo privileges, managing LaunchDaemons/LaunchAgents or root-owned apps, or installing/replacing macOS desktop utilities on this Mac.
---

# macOS Admin Elevation & Utility Conventions

## Running Root / Elevated Commands on macOS
- **Pre-change APFS safety rollback point:** Before running bulk SSD cleanups, destructive `sudo` system changes, or major macOS utility replacements, run `mac-snapshot create --reason "<short-task>"` (<1s, zero `sudo`). Note: APFS local snapshots revert the entire Data volume on rollback and are auto-purged by macOS after ~24h or under disk pressure (not a substitute for Git/cloud backups).
- **Never ask for, accept, echo, or persist plaintext admin passwords** in files, rules, scripts, or shell commands.
- **Default path for root operations (Touch ID via direct `sudo`):**
  - This Mac has Touch ID for `sudo` enabled in `/etc/pam.d/sudo_local` (`auth sufficient pam_tid.so`), and `run_command` runs in the `Aqua` GUI session with a PTY.
  - Run **`sudo` directly** via `run_command` (prefer `sudo /bin/bash <scratch_script>` for multi-line root tasks, with `NotificationTimeoutSeconds: 60`–`120`) so macOS pops up the native **Touch ID** prompt directly on screen.
  - **Do NOT prefer `osascript ... with administrator privileges`** over direct `sudo`, because `osascript` invokes legacy `system.privilege.admin` (password-only, ignores `pam_tid.so`).
  - Run any user-domain `launchctl bootout "gui/$(id -u)" ...` commands **before** elevating (`id -u` becomes `0` inside `sudo`).
- **Exception — TCC-protected system paths:**
  - If `sudo` from the agent shell fails with `Operation not permitted` on TCC-protected system paths (such as `/etc/pam.d/`), do not attempt workarounds; immediately provide a concise 1-line `sudo` command for the user to run in **Ghostty** (Touch ID also works directly there).

## Local macOS Environment Preferences
- Preferred terminal for interactive commands: **Ghostty** (`~/.config/ghostty/config`).
- When recommending or replacing macOS utilities, prioritize **free / open-source**, **Apple Silicon native (`arm64` / Universal)**, **Apple-notarized** apps installable via Homebrew Cask.
