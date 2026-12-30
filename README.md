# Herdr for Tern

A Tern plugin that gives Tern a Herdr-style window. The terminal, tabs,
sessions, splits and agent chats stay native Tern. The plugin only
rearranges the chrome and adds a Herdr-style sidebar.

## Layout

- Left sidebar (268 px): `SPACES` list (fills the sidebar height) and
  `AGENTS` list pinned at the bottom. A space expands to show its tabs;
  click a tab row to focus it, click the space row to collapse it.
- Drag a space up or down to reorder it. The order is saved in plugin data.
  The space context menu also has `Move up` and `Move down`.
- Each space shows a pulsing dot while an agent in it is `working`, and a
  blinking amber dot while one waits for input (`waiting_input`). Updates
  come from the `agent_state` event.
- Right-click a space, tab, or agent row for Open / Expand / Rename / Close
  actions. Close asks for confirmation first.
- Top bar (46 px): Tern tools only. Task tabs and the new-tab button live
  in the sidebar, so the top tab strip and top `+` stay hidden.
- Right-click a space, tab, or agent row for Open / Expand / Close actions.
  Close asks for confirmation first.
- Main sheet: Tern panes as rounded cards with 8 px gaps on a chrome desk.
- Bottom: Tern widget bar stays available.

| Herdr | Tern |
| --- | --- |
| Space | Session |
| Tab | Tab |
| Agent | Agent block or chat pane |
| Agent status `working` / `blocked` / `idle` / `done` | `working` / `waiting_input` / `idle` / `exited` from `cx.agents:list()` |
| Layout file | Studio layout + vertical tabs + plugin CSS |
| Mod panel | `sidebar.panel` UI bundle mount |

## Install

Link the folder for development. Tern reloads the plugin on file changes.

```sh
tern plugin link /Users/kyomel/Learning-Process/tern-plugin
tern plugin reload herdr-layout
```

Or copy the folder into `$(tern plugin dir)/herdr-layout`, then run
`tern plugin reload herdr-layout`.

On first load the plugin applies the layout (Studio + vertical tabs) and
saves your previous layout settings. Use the restore command to revert.

## Commands

- `Herdr: Apply layout` - apply Studio + vertical tabs again.
- `Herdr: Restore Tern layout` - restore the saved layout settings.
- `Herdr: New space` - create and switch to a new session.

Sidebar buttons: new tab (`+`), command palette (`⌘K`), new space (`+` in
the SPACES head), settings.

## Test

```sh
tern plugin test .
```

The scenario in `tests/herdr.txt` renders the layout offscreen and saves
PNG shots for light and dark.

## Notes

- There is no host half. Nothing replaces Tern pane rendering, ACP routing,
  or the session daemon.
- Agent rows come from Tern state (`cx.agents:list()`) and from shells
  running a known coding agent command (`claude`, `amp`, `pi`, `koma`,
  `prime-agent`, `devin`, `opencode`, `droid`, `agy`, `ocr`, and the other
  commands in `update-all-agents`). Click a row to switch space and focus
  the pane.
- If you switch Tern layout away from Studio + vertical tabs, run
  `Herdr: Apply layout` to bring the Herdr shell back.
