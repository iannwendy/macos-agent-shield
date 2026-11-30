#!/usr/bin/env bash
# install.sh — Idempotent macOS installer for macos-agent-shield
# Installs binaries, hardened agent-browser configs, Keychain Auth Vault,
# PreToolUse guardrail hooks (Antigravity + Claude Code), skills, and 11:00 AM LaunchAgent.
set -euo pipefail
umask 077

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOME_DIR="${HOME}"
BIN_DIR="${HOME_DIR}/.local/bin"
AB_DIR="${HOME_DIR}/.agent-browser"
LAUNCH_DIR="${HOME_DIR}/Library/LaunchAgents"
PLIST_PATH="${LAUNCH_DIR}/local.mcp-autoupdate.plist"
KEY_FILE="${AB_DIR}/.encryption-key"
KEYCHAIN_SERVICE="agent-browser-vault"
KEYCHAIN_ACCOUNT="${USER:-$(id -un)}"

echo "==> Installing macos-agent-shield from ${REPO_DIR}"

# 1. Install CLI scripts
mkdir -p "${BIN_DIR}"
for f in agent-chrome agent-guardrail mac-snapshot mcp-autoupdate agy-sync-macmini-bg.sh; do
  install -m 755 "${REPO_DIR}/bin/${f}" "${BIN_DIR}/${f}"
done
echo "  [ok] Installed CLIs into ${BIN_DIR}"

# 2. Install hardened agent-browser configs & Keychain-backed Auth Vault key
mkdir -p "${AB_DIR}/auth"
chmod 700 "${AB_DIR}" "${AB_DIR}/auth"
install -m 600 "${REPO_DIR}/config/agent-browser/config.json" "${AB_DIR}/config.json"
install -m 600 "${REPO_DIR}/config/agent-browser/main-chrome.json" "${AB_DIR}/main-chrome.json"

if [ ! -f "${KEY_FILE}" ]; then
  if KC_VAL="$(/usr/bin/security find-generic-password -s "${KEYCHAIN_SERVICE}" -a "${KEYCHAIN_ACCOUNT}" -w 2>/dev/null | tr -d '[:space:]')" && [ "${#KC_VAL}" -eq 64 ]; then
    printf '%s' "${KC_VAL}" > "${KEY_FILE}"
    chmod 600 "${KEY_FILE}"
    unset KC_VAL
    echo "  [ok] Restored Auth Vault key from macOS Keychain"
  else
    KEY_HEX="$(openssl rand -hex 32)"
    printf '%s' "${KEY_HEX}" > "${KEY_FILE}"
    chmod 600 "${KEY_FILE}"
    /usr/bin/security add-generic-password -U -s "${KEYCHAIN_SERVICE}" -a "${KEYCHAIN_ACCOUNT}" -w "${KEY_HEX}" >/dev/null
    unset KEY_HEX
    echo "  [ok] Generated AES-256-GCM Auth Vault key + macOS Keychain backup"
  fi
else
  chmod 600 "${KEY_FILE}"
  echo "  [ok] Kept existing Auth Vault key (${KEY_FILE})"
fi

# 3. Install skills (agent-browser shared stub + agent-desktop in ~/agent-library/skills for mcproute)
mkdir -p "${HOME_DIR}/.agents/skills/agent-browser" \
         "${HOME_DIR}/agent-library/skills/agent-desktop" \
         "${HOME_DIR}/agent-library/skills/agent-desktop-macos"
cp "${REPO_DIR}/skills/agent-browser/SKILL.md" "${HOME_DIR}/.agents/skills/agent-browser/SKILL.md"
cp "${REPO_DIR}/skills/agent-desktop/SKILL.md" "${HOME_DIR}/agent-library/skills/agent-desktop/SKILL.md"
cp "${REPO_DIR}/skills/agent-desktop-macos/SKILL.md" "${HOME_DIR}/agent-library/skills/agent-desktop-macos/SKILL.md"
for target in "${HOME_DIR}/.claude/skills" "${HOME_DIR}/.codex/skills"; do
  if [ -d "${target}" ]; then
    ln -sfn "../../.agents/skills/agent-browser" "${target}/agent-browser"
  fi
done
echo "  [ok] Installed agent-browser & agent-desktop skills"

# 4. Merge PreToolUse guardrail hooks safely into Antigravity & Claude Code (preserving existing hooks/settings)
/usr/bin/python3 - "${REPO_DIR}" "${HOME_DIR}" <<'PY'
import json, os, sys

repo_dir, home_dir = sys.argv[1], sys.argv[2]
guard_cmd = os.path.join(home_dir, ".local", "bin", "agent-guardrail")

# Antigravity ~/.gemini/config/hooks.json
agy_hooks = os.path.join(home_dir, ".gemini", "config", "hooks.json")
if os.path.isdir(os.path.dirname(agy_hooks)):
    data = {}
    if os.path.isfile(agy_hooks):
        with open(agy_hooks, "r", encoding="utf-8") as f:
            data = json.load(f)
    with open(os.path.join(repo_dir, "config", "hooks", "antigravity-guardrail.json"), "r", encoding="utf-8") as f:
        snippet = json.loads(f.read().replace("__HOME__", home_dir))
    data.update(snippet)
    tmp = agy_hooks + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    os.replace(tmp, agy_hooks)
    print(f"  [ok] Registered godmode-guardrail in {agy_hooks}")

# Claude Code ~/.claude/settings.json
cs_path = os.path.join(home_dir, ".claude", "settings.json")
if os.path.isfile(cs_path):
    with open(cs_path, "r", encoding="utf-8") as f:
        cs = json.load(f)
    with open(os.path.join(repo_dir, "config", "hooks", "claude-guardrail.json"), "r", encoding="utf-8") as f:
        entry = json.loads(f.read().replace("__HOME__", home_dir))
    pre = cs.setdefault("hooks", {}).setdefault("PreToolUse", [])
    updated = False
    for i, grp in enumerate(pre):
        if isinstance(grp, dict) and any(
            isinstance(h, dict) and h.get("command") == guard_cmd for h in (grp.get("hooks") or [])
        ):
            pre[i] = entry
            updated = True
            break
    if not updated:
        pre.append(entry)
    tmp = cs_path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(cs, f, indent=2)
        f.write("\n")
    os.replace(tmp, cs_path)
    print(f"  [ok] Registered agent-guardrail in {cs_path}")
PY

# 5. Install & load 11:00 AM daily LaunchAgent
mkdir -p "${LAUNCH_DIR}" "${HOME_DIR}/Library/Logs"
sed "s|__HOME__|${HOME_DIR}|g" "${REPO_DIR}/launchd/local.mcp-autoupdate.plist.template" > "${PLIST_PATH}"
chmod 644 "${PLIST_PATH}"
plutil -lint "${PLIST_PATH}" >/dev/null
UID_NUM="$(id -u)"
launchctl bootout "gui/${UID_NUM}/local.mcp-autoupdate" 2>/dev/null || true
launchctl bootstrap "gui/${UID_NUM}" "${PLIST_PATH}"
echo "  [ok] Loaded LaunchAgent ${PLIST_PATH} (daily at 11:00 AM)"

echo ""
echo "Done! Next optional steps:"
echo "  1. Install CLIs if missing: brew install agent-browser agent-desktop && agent-browser install"
echo "  2. Enable main Chrome attach: agent-chrome setup"
echo "  3. Enable macOS Accessibility/Screen Recording: agent-desktop permissions --guide"
echo "  4. Preview daily auto-update: mcp-autoupdate --dry-run"
