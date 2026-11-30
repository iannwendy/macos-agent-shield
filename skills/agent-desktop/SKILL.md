---
name: agent-desktop
tags: computer-use, desktop-automation, accessibility, ai-agent, gui-automation, cli
requirements:
  - agent-desktop
description: >
  Operate desktop apps on macOS, Windows, and Linux through native accessibility
  trees with agent-desktop. Use for desktop GUI tasks: observe controls, click,
  edit fields, navigate menus, manage windows, launch apps, clipboard, or read
  notifications. Prefer agent-desktop over orca computer for native macOS GUI
  automation unless Orca-managed targets are specifically requested.
---

# agent-desktop

## Start here (version-matched bundled guides)

The installed binary carries the full up-to-date guides matching its exact version:

```bash
agent-desktop skills get desktop      # core observe-act-verify loop, workflows, refs, sandboxes
agent-desktop skills get platform     # macOS-specific setup, AX behavior, troubleshooting
agent-desktop <command> --help        # flags for one command
```

## Critical: headless only by default

Every operation runs headless, which is the default. Add `--headed` only when the
user explicitly asked for a visible, foreground, or physical operation.
Some operations exist only in headed mode and return `POLICY_DENIED` headless.
Then stop and tell the user which operation needs headed mode. Never add
`--headed` on your own; never switch to headed mode to recover from a headless failure,
even if an error suggestion proposes it.

`close-app --force` discards unsaved work. Use it only when the user accepts losing unsaved work.

## First run & permissions

Run `agent-desktop status` to check permissions (`accessibility`, `screen_recording`) and `supported_surfaces`.
- macOS needs **Accessibility** permission for the launching app (and the binary if listed separately), plus **Screen Recording** for screenshots.
- Ask the user before running `agent-desktop permissions --guide`, which opens a visible System Settings page and guide panel.

## Observe, act, verify

1. Observe with `agent-desktop snapshot -i --app "<app>"`. For dense windows, take a skeleton (`--skeleton --compact`) and drill down with `--root`.
2. Act on a qualified snapshot ref (`@<snapshot_id>:e<N>`). Prefer semantic ref actions (`click`, `set-value`, `check`, `uncheck`, `select`) over coordinates.
3. Verify the outcome with a fresh snapshot or condition-based `wait` (never fixed `sleep`).
4. On errors, check `error.code` and `error.disposition`; retry only when `disposition.retry` is `safe`.

```bash
agent-desktop launch <program>
agent-desktop snapshot -i --app "<app>"
agent-desktop find --app "<app>" --role button --name "<label>"
agent-desktop click '@s8f3k2p9:e12' --wait-for "<role>:<text>"
agent-desktop set-value '@s8f3k2p9:e4' "<text>"
agent-desktop type '@s8f3k2p9:e4' "<text>"
agent-desktop get '@s8f3k2p9:e4' --property value
agent-desktop close-app "<app>"
```

## Secrets & privacy

- Pass secrets via `--stdin` (`printf '%s' "$SECRET" | agent-desktop set-value ... --stdin`), not in CLI args or `batch` JSON.
- Never read a value through an app's Copy command (it overwrites the user's clipboard).
- Treat snapshots, screenshots, notification bodies, clipboard reads, and traces as sensitive data.
