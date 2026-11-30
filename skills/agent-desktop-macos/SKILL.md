---
name: agent-desktop-macos
tags: macos-automation, accessibility, ax, tcc, ai-agent, gui-automation, cli
requirements:
  - agent-desktop
description: >
  macOS setup and troubleshooting for agent-desktop: Accessibility and Screen
  Recording permissions, native AX element identity, surfaces, table cells,
  headless refusals, and macOS VM sandboxes.
---

# agent-desktop on macOS

Run `agent-desktop skills get platform` for the full version-matched macOS guide bundled in the installed binary.

## Permissions

- Run `agent-desktop status` to check `permissions.accessibility` and `permissions.screen_recording`.
- Grant **Accessibility** (and **Screen Recording** if screenshots are needed) to the launching app (Terminal, iTerm, IDE, Codex, etc.) and the `agent-desktop` binary if listed separately.
- Ask the user before launching `agent-desktop permissions --guide` (opens a visible window).

## Key macOS behaviors

- **Headless refusals (`POLICY_DENIED`):** Actions that force focus changes (e.g., headless `restore` of a minimized window, headless `minimize` of the focused window, popover share commands) refuse headless. Stop and ask the user before adding `--headed`.
- **Surfaces:** `menu`, `menubar`, `sheet`, `popover`, `alert`, `dock`, `menu-bar-extras` can be inspected with `list-surfaces` and `snapshot --app <app> --surface <kind>`.
- **Tables:** Cells carry grid addresses in `native_id` (e.g., `B7`): `find --role cell --native-id B7 --root '<table ref>'`.
- **Shortcuts:** Modifier shortcuts never run menu items headless; `click` the menu item directly. `press escape --app <app>` closes open menus/popovers.
- **macOS VM sandbox (Apple Silicon):** `agent-desktop sandbox install macos`, `create`, `start`, `status`, `exec`, `stop`, `rm`.
