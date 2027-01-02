# KyoTern for Tern

KyoTern is a Tern plugin that gives Tern a Herdr-style window. The terminal,
tabs, sessions, splits, and agent chats stay native Tern. The plugin
rearranges Tern's chrome and adds a sidebar panel with spaces and agents.

The plugin display name is `KyoTern`. The package id stays `herdr-layout`,
so existing links, installs, and plugin data keep working. It is separate
from the `herdr` bridge plugin, whose id is `herdr`. Tested with Tern 1.0.7
(plugin API schema 1).

## Requirements

- A Tern build with schema 1 plugin manifests, the `sidebar.panel` window
  mount slot, and `cx.agents:list()`.
- Plugins enabled in Tern: `plugins = true` in `settings.json` and
  `herdr-layout` not present in `plugins_disabled`, or enabled in
  Preferences > Plugins.

## Sidebar and window

The plugin mounts one UI bundle (`sidebar.luau` and `sidebar.css`) in the
`sidebar.panel` slot. The global sheet `herdr.css` styles the window only
while Tern uses the Studio layout with vertical tabs
(`html.lay-studio.tabs-v`).

```text
Sidebar panel (default 268 px wide, adjustable from 200 to 480 px)
├── Header
│   ├── KyoTern brand logo
│   ├── Active space name
│   ├── Files toggle: folder icon, calls Tern's `files` command, tooltip `⌃⌘E`
│   ├── Command palette button: `⌘K`
│   └── New tab button: `+`
├── SPACES (scrollable, fills the remaining height)
│   ├── Section head: `SPACES`, `+` new space button, space count, trailing `+` new tab in active space button (hover only)
│   └── Space rows, each expandable
│       ├── Drag grip on hover
│       ├── State mark: accent for active, green for working, amber for waiting, muted otherwise
│       ├── Chevron (`›`, rotated when expanded)
│       ├── Space name
│       ├── Agent status dot, shown only while working or waiting
│       ├── Tab count
│       └── Tab rows when expanded: active dot, name, subtitle
│           (`program · cwd basename`), position
├── AGENTS (top border, max height 48%)
│   ├── Section head: `AGENTS`, agent count (`N agents` or `none yet`)
│   ├── Agent rows: state dot, name, subtitle (command and model, or cwd),
│   │   state label (`working`, `needs you`, `idle`, `exited`)
│   └── Empty message when no agents are running
└── Footer
    ├── Status summary (`N needs you`, `N working`, `N idle`, or `No agents yet`)
    ├── Sidebar width controls: `-` shrink, current width label, `+` widen
    └── Settings button: opens Tern Preferences
```

Window chrome outside the panel:

- Top bar: 46 px at default zoom, full width. The sidebar carries the task
  tabs, new tab, Files, palette, and Settings, so the native top tab strip,
  session and host tabs, new tab button, and every tool button except Find
  stay hidden.
- Main sheet: Tern panes render as rounded 11 px cards with 8 px gaps on a
  chrome desk. Split gutters highlight with the accent color on hover and
  drag. Pip and glimpse panes stay native.
- Bottom: Tern's widget bar stays available and follows the same palette.

### Status indicators

- Space state mark: amber if any agent in the space is `waiting_input`,
  green if any agent is `working`, accent if the space is current, muted
  otherwise. Waiting takes priority over working, and working over current.
- Space agent dot: a pulsing dot on the space row while an agent in that
  space is working (green) or waiting for input (amber). It is hidden when
  all agents are idle or exited.
- Space tooltip: shows the space name, tab count, and agent summary
  (working, waiting, or idle).
- Tab row: active tab has the highlight background and accent dot. The
  subtitle shows the program and the cwd basename when available. The
  trailing number is the Tern tab position.
- Agent row: green dot and `working` for `working`; amber dot and
  `needs you` for `waiting_input`; blue dot and `idle` for `idle`; hollow
  dot and `exited` for `exited`. Rows sort by state priority
  (`waiting_input`, `working`, `idle`, `exited`), then focused pane first,
  then name.

### Agent sources

Agent rows come from two sources:

1. Tern's agent list (`cx.agents:list()`). The row name is the tab name,
   pane title, or command; the subtitle shows command and model when
   present, else the cwd.
2. Shell panes that run a known coding agent command. The plugin reads the
   pane's running command line or program basename, skips wrapper prefixes
   (`env`, `command`, `exec`, `nohup`, `sudo`, `time`) and `NAME=value`
   assignments, then matches these commands:

| Agent | Commands |
| --- | --- |
| Claude Code | `claude`, `claude-agent-acp` |
| Amp | `amp`, `amp-acp` |
| Pi | `pi`, `pi-acp` |
| Koma | `koma` |
| Prime Agent | `prime-agent` |
| Devin | `devin` |
| OpenCode | `opencode` |
| Droid | `droid` |
| Antigravity | `agy` |
| Open Code Review | `ocr`, `open-code-review` |
| omp | `omp` |
| Codex | `codex`, `codex-acp` |
| Copilot | `copilot` |
| Mistral Vibe | `vibe`, `vibe-acp` |
| Gemini | `gemini` |
| Cursor Agent | `cursor-agent` |
| Hermes | `hermes` |
| Aider | `aider` |
| Goose | `goose` |

Shell pane states map as follows: `pane.exited ~= nil` is `exited`,
`pane.alert == true` is `waiting_input`, `pane.busy == true` is `working`,
otherwise `idle`.

The panel refreshes on Tern window events: `focus`, `pane_created`,
`pane_closed`, `tab_created`, `tab_closed`, `agent_state`,
`agent_finished`, `command_started`, `command_finished`, `session_ended`,
`title`, and `cwd`.

### Herdr and Tern mapping

| Herdr | Tern |
| --- | --- |
| Space | Session |
| Tab | Tab |
| Agent | Agent block or chat pane |
| Agent status `working` / `blocked` / `idle` / `done` | `working` / `waiting_input` / `idle` / `exited` from `cx.agents:list()` |
| Layout file | Studio layout + vertical tabs + plugin CSS |
| Mod panel | `sidebar.panel` UI bundle mount |

## Interactions

| Area | Action | Result |
| --- | --- | --- |
| Space row | Click the current space | Toggle its tab list open or closed |
| Space row | Click another space | Switch to that space and expand its tab list |
| Space row | Drag | Reorder spaces; order is saved in plugin data |
| Space row | Right-click | `Open space`, `Collapse` / `Expand`, `Move up`, `Move down`, `Close space` |
| Tab row | Click | Switch to the tab's space if needed and focus the tab's pane |
| Tab row | Drag | Reorder tabs in the same space |
| Tab row | Right-click | `Open tab`, `Rename tab`, `Close tab` |
| Agent row | Click | Switch to the agent's space if needed and focus its pane |
| Agent row | Right-click | `Focus agent`, `Close agent pane` |
| Header | Click the folder icon | Toggle Tern's Files pane (`files` command) |
| Header | Click `⌘K` | Open Tern's command palette |
| Header | Click `+` | Open a new tab (`new_tab` command) |
| SPACES head | Click the `+` beside `SPACES` | Create a new space (`KyoTern: New space`) |
| SPACES head | Hover the head, then click the trailing `+` | Open a new tab in the active space (`new_tab` command) |
| Footer | Click `Settings` | Open Tern Preferences |
| Footer | Click `-` or `+` next to the width label | Shrink or widen the sidebar in 20 px steps (200-480 px); the width is saved in plugin data |

All close actions show a confirmation dialog first. The default choice is
cancel. `Rename tab` opens a prompt with the current name; submit an empty
name to clear the custom name and fall back to the tab title.

## Commands

| Palette command | Action |
| --- | --- |
| `KyoTern: Apply layout` | Switch Tern to `layout = "Studio"` and `tabs = "Vertical"`, saving the current settings into `saved_layout` when no snapshot exists. |
| `KyoTern: Restore Tern layout` | Restore the saved layout and tabs, clear the snapshot, and show `KyoTern layout restored`. Without a snapshot, show `No saved layout to restore`. |
| `KyoTern: New space` | Create and show a session named `Space N` (first unused number) with the focused pane's cwd. |

On first window start, the plugin applies Studio + Vertical automatically
when Tern uses another layout, saves the previous layout and tabs, and sets
`layout_applied = true` in plugin data. Later window starts do not re-apply
it, so switching Tern's layout away keeps your choice. If Tern was already
on Studio + Vertical on first load, the plugin does not save a snapshot.
After `KyoTern: Restore Tern layout`, the plugin stays on the restored layout;
run `KyoTern: Apply layout` to bring the KyoTern shell back. The restore step
consumes the saved snapshot.

## Install

Install a copy from GitHub:

```sh
tern plugin install github.com/kyomel/kyo-tern
```

Install from a local checkout:

```sh
tern plugin install /path/to/tern-plugin
```

Link a checkout for development. Tern watches a linked package and
reloads it when files change:

```sh
cd /path/to/tern-plugin
tern plugin link .
```

`tern plugin install` and `tern plugin link` reload the plugin
automatically. To reload manually:

```sh
tern plugin reload herdr-layout
```

Verify the plugin is loaded. `tern plugin list` must show
`herdr-layout 0.2.1 KyoTern` with status `ready`.

### Uninstall

```sh
tern plugin remove herdr-layout   # installed copy
tern plugin unlink herdr-layout   # linked checkout
```

Run `KyoTern: Restore Tern layout` before uninstalling if you want Tern's
previous layout back. Uninstalling keeps plugin data in
`<state>/plugin-data/herdr-layout/`. Delete that folder to reset the
plugin data.

## Plugin data

The plugin stores state in Tern's plugin data folder
`<state>/plugin-data/herdr-layout/kv.json`:

| Key | Contents |
| --- | --- |
| `saved_layout` | Previous `{ layout, tabs }` snapshot for `KyoTern: Restore Tern layout` |
| `layout_applied` | Set to `true` after the first automatic layout apply; stops later automatic applies |
| `expanded_spaces` | IDs of spaces whose tab lists are expanded |
| `space_order` | Space ID order saved by drag and Move up / Move down |
| `sidebar_width` | Sidebar width in px (200-480, default 268) |

Deleting the plugin data folder resets the layout snapshot, expanded
spaces, space order, and sidebar width. It does not change Tern's current
layout settings.

## Test

```sh
tern plugin test .
tern plugin test . --out ../shots
```

`tests/herdr.txt` loads the package in a headless window, sets the Studio
layout and vertical tabs, runs the plugin's `apply`, and captures a shot.
The runner executes the scenario as `herdr` (light) and `herdr-dark`
(dark) at 1440x900@2 and writes PNG shots to a temporary directory.
`--out DIR` writes shots to a chosen directory; keep it outside this
package because a linked window reloads the plugin when package files
change. The test run uses its own plugin data and does not touch the
installed plugins or the session daemon.

## Troubleshooting

- The sidebar is missing or looks like plain Tern: Tern is not on Studio
  + Vertical. Run `KyoTern: Apply layout` from the palette. The `herdr.css` sheet
  applies only to `html.lay-studio.tabs-v`.
- `No saved layout to restore`: the plugin never wrote `saved_layout`,
  for example because Tern was already on Studio + Vertical on first
  load.
- The plugin does not appear in `tern plugin list`: run
  `tern plugin reload herdr-layout`, then check Preferences > Plugins and
  confirm `plugins` is not `false` in `settings.json` and
  `herdr-layout` is not in `plugins_disabled`.
- An agent is missing from AGENTS: shell detection only matches the
  commands in the table above. A wrapper script or another command does
  not appear. Focus the pane or run a command to trigger a refresh.
- The top bar looks empty: this is intentional. Only Find stays in the
  top bar; task tabs and tools are in the sidebar panel.
- After removing the plugin, Tern keeps Studio + Vertical: uninstall does
  not change Tern's layout settings. Change the layout in Tern
  Preferences, or run `KyoTern: Restore Tern layout` before removing.

## Notes

- There is no host half. Tern pane rendering, ACP routing, the session
  daemon, and block and lens host behavior stay native.
- Space order is stored in plugin data (`space_order`), separate from
  Tern's own session order.
