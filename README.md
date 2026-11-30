# macOS Agent Shield

Production-grade **automation, main-Chrome CDP bridge, PreToolUse guardrails, APFS instant rollback snapshots, and daily supply-chain-safe auto-updater** for autonomous AI coding agents on macOS (Antigravity, Claude Code, Codex, Cursor).

## Architecture Overview

| Component | Path | Purpose |
|---|---|---|
| **Main Chrome Bridge** | `bin/agent-chrome`, `config/agent-browser/*.json` | Connects `agent-browser` to your running logged-in Google Chrome (`--auto-connect`, `--pin-tab`, CSPRNG `contentBoundaries`, exact RPC `confirmActions` gates on `upload`, `state_save`/`state_load`, `cookies_*`, `storage_*`, `evaluate`, `download`) + AES-256-GCM Auth Vault backed up in macOS Keychain. |
| **Dual-Protocol Guardrail Hook** | `bin/agent-guardrail`, `config/hooks/*.json` | Fast (<25ms) `PreToolUse` safety gate for both **Antigravity** and **Claude Code** (fail-closed on errors/malformed payloads, self-protection against disabling hooks, 3-tier `deny` / `force_ask` / `allow` policy, flock-safe redacted audit log). |
| **Instant APFS Rollback Manager** | `bin/mac-snapshot` | Zero-`sudo` `<1s` copy-on-write APFS local snapshots (`tmutil localsnapshot`) with throttling, history tracking, low-disk warnings, and safe pruning of only tool-tracked snapshots. |
| **Daily Auto-Discovery Updater v2.2** | `bin/mcp-autoupdate`, `launchd/local.mcp-autoupdate.plist.template` | Runs daily at **11:00 AM** under `caffeinate -i` with real HTTPS `HEAD` wake probes, log rotation (`0600`), **Phase 0 APFS snapshot**, **48h supply-chain cooldown + major/0.x-minor bump guard** (`npm`, `npx`, `pnpm`, `bun`, `uv`, `uvx`, `pipx`), Homebrew formulae + CLI casks, native agent CLIs (`claude`, `agy`, `cursor-agent`, `orca`), `skills.sh`, symlink-safe Git plugins across all clients, Claude Code `--json` plugins, and `mcproute sync`. |
| **Skills & Priority Rules** | `skills/*`, `rules/*` | Configures agents to prioritize Vercel Labs `agent-browser`, `agent-chrome`, and `agent-desktop` (headless-first), plus Touch ID `sudo` + APFS snapshot hygiene. |

---

## Quick Start (macOS Apple Silicon)

### 1. Prerequisites
```bash
brew install agent-browser agent-desktop
agent-browser install
```

### 2. Install Everything
```bash
chmod +x ./install.sh
./install.sh
```

The installer is idempotent and **never overwrites existing secrets or unrelated hooks**:
- Installs CLIs into `~/.local/bin/`
- Installs `~/.agent-browser/config.json` & `main-chrome.json` and initializes/restores your AES-256-GCM Auth Vault key in macOS Keychain (`service=agent-browser-vault`)
- Registers `agent-guardrail` alongside existing hooks in `~/.gemini/config/hooks.json` and `~/.claude/settings.json`
- Installs `agent-browser` discovery stub (`~/.agents/skills/`) and `agent-desktop` lazy-load runbooks (`~/agent-library/skills/`)
- Loads the 11:00 AM LaunchAgent (`~/Library/LaunchAgents/local.mcp-autoupdate.plist`)

### 3. Enable Main Chrome Bridge (1-time toggle)
```bash
agent-chrome setup    # opens chrome://inspect/#remote-debugging in Google Chrome
agent-chrome status   # verify portReachable=true & vaultKeyMatch=true
```
> **Security Note:** Chrome's remote debugging toggle exposes all profiles currently open in Google Chrome. Always run `agent-chrome close` when finished.

### 4. Grant macOS Permissions for `agent-desktop`
```bash
agent-desktop permissions --guide
```

---

## Everyday Commands

```bash
# Main logged-in Chrome (pinned tab, prompt-injection boundaries, confirm gates)
agent-chrome status --json
agent-chrome open https://github.com/notifications
agent-chrome snapshot -i
agent-chrome close

# Instant APFS rollback point before major system changes
mac-snapshot create --reason "pre-cleanup"
mac-snapshot list
mac-snapshot guide

# Preview or run daily auto-updater
mcp-autoupdate --dry-run
AUTOUPDATE_ALLOW_MAJOR=1 mcp-autoupdate    # opt-in to breaking major upgrades
AUTOUPDATE_COOLDOWN_DAYS=0 mcp-autoupdate  # bypass 48h release cooldown
```

---

## Verification & Tests

Run the full automated regression & red-team suite (106 guardrail red-team/DX/ReDoS/redaction cases + synthetic `HOME` auto-discovery & concurrency lock tests):

```bash
python3 tests/test_guardrail.py
python3 tests/test_autoupdate_and_tools.py
```

## Security Notes & Known Upstream Limits
- **Zero secrets in repo:** `.encryption-key`, Keychain items, `.env`, and runtime audit logs are excluded by `.gitignore`.
- **APFS local snapshots:** Rollback reverts the entire macOS Data volume and snapshots auto-expire after ~24h or under disk pressure; always keep Git/cloud backups.
- **LaunchAgent calendar behavior:** `StartCalendarInterval` coalesces across *sleep → wake*, but does not fire retroactively if the Mac was powered completely off past 11:00 AM.
- **Guardrail self-protection:** `agent-guardrail` denies agents from modifying `~/.local/bin/agent-guardrail`, `~/.gemini/config/hooks.json`, or `~/.claude/settings.json`. To upgrade `agent-guardrail` itself, run `./install.sh` directly from your terminal (e.g., Ghostty).

## License
MIT
