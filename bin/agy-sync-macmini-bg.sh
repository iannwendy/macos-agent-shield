#!/usr/bin/env bash
set -uo pipefail
LOG="$HOME/Library/Logs/agy-sync-macmini.log"
LOCK_FILE="$HOME/Library/Caches/mcp-autoupdate.lock"

# Defer briefly if 11am mcp-autoupdate is actively mutating ~/.agents, ~/.gemini, or ~/.claude
if [ -f "$LOCK_FILE" ]; then
  /usr/bin/python3 - "$LOCK_FILE" <<'PY' || exit 0
import fcntl, sys, time
lock_path = sys.argv[1]
with open(lock_path, "a+") as fh:
    deadline = time.monotonic() + 300
    while True:
        try:
            fcntl.flock(fh.fileno(), fcntl.LOCK_SH | fcntl.LOCK_NB)
            fcntl.flock(fh.fileno(), fcntl.LOCK_UN)
            sys.exit(0)
        except OSError:
            if time.monotonic() >= deadline:
                sys.exit(1)
            time.sleep(5)
PY
fi

"$HOME/.local/bin/agy-sync-macmini" push auto --no-project --skip-secrets --quiet-if-offline >> "$LOG" 2>&1
if [ -f "$LOG" ] && [ "$(wc -l < "$LOG")" -gt 500 ]; then
  tail -n 500 "$LOG" > "${LOG}.tmp" && mv "${LOG}.tmp" "$LOG"
fi
