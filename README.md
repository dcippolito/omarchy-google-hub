# Google Hub for Omarchy (`omarchy-google-hub`)

![Google Hub floating overlay popup](preview.png)

Google offers dozens of separate tools and web apps, and it's hard to sort them all out or remember where to find each one. Google Hub puts all of your Google services in one organized floating popup inside **Omarchy Quattro** (`omarchy-shell`), ready behind a single hotkey. Search and launch 70+ services across AI, Creative & Labs, Workspace, Cloud & Dev, Media, Comms, and Account as Omarchy web apps or regular browser tabs, with pinned favorites, custom entries, undo/redo, live Omarchy theme colors, and optional plan-aware labels.

## Features

- **Native Omarchy floating popup:** Runs directly inside `omarchy-shell` as a centered overlay (`OverlayWindow`) with dimmed backdrop, click-outside dismissal, and instant toggle.
- **Live Omarchy theme support:** Automatically follows your active Omarchy theme colors (`colors.toml`), accent contrast, and corner rounding without restarting.
- **Plan-aware labels (zero account access):** Defaults to a clean **Standard (Free)** layout with no subscription badges. Click the plan selector under **Google Hub** in the sidebar to match your subscription (**Standard**, **Google One**, **Google AI Pro**, or **Google AI Ultra**) and dynamically enable matching filter views, badges, and perk labels. The plugin never reads browser cookies or asks for Google sign-in.
- **Web App & Browser Tab launching:** Launches web services via `omarchy-launch-webapp` by default (reusing your signed-in browser profile) or in a regular tab with `Shift+Enter` (`omarchy-launch-browser`). Local desktop/CLI entries only appear when the executable is detected on `PATH`.
- **Customizable with Undo/Redo:** Pin favorites, add custom URLs or commands, hide unused services, copy URLs/commands, and undo/redo changes (`Ctrl+Z` / `Ctrl+Shift+Z`). User preferences save atomically to `~/.config/ghub/state.json`.

### Clean Standard (Free) Default View

![Google Hub Standard view without subscription badges](docs/preview-standard.png)

## Installation

No administrator or elevated privileges are required.

```bash
omarchy plugin add https://github.com/dcippolito/omarchy-google-hub --enable
```

Add a Hyprland keybinding in `~/.config/hypr/bindings.lua` (for example `Super + Ctrl + G`):

```lua
o.bind("SUPER + CTRL + G", "Google Hub", { panel = "omarchy-google-hub" })
```

Then reload Hyprland:

```bash
hyprctl reload
```

## Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| `Space` / `Enter` | Launch selected service and close popup |
| `Shift + Enter` | Open web service in a browser tab (or vice versa) |
| `/` or `Ctrl + F` | Focus search |
| `Arrows` or `H` `J` `K` `L` | Move selection across the grid |
| `1`–`9` or `Tab` / `Shift + Tab` | Switch views and categories |
| `P` | Pin or unpin selected service |
| `U` | Toggle active paid-plan filter |
| `M` | Toggle default launch mode (Web App / Tab) |
| `N` or `Ctrl + N` | Add custom service |
| `C` | Copy URL or command to clipboard |
| `Delete` | Hide built-in service or remove custom service |
| `Ctrl + Z` / `Ctrl + Shift + Z` | Undo / redo changes |
| `?` | Toggle keyboard shortcuts overlay |
| `Esc` / `Q` | Clear search or close popup |

## External Dependencies

Uses standard Omarchy desktop tools already included in Omarchy Quattro:

- `omarchy-launch-webapp` — open web services as desktop web apps
- `omarchy-launch-browser` — open web services in a browser tab
- `omarchy-launch-terminal` — launch terminal CLI entries
- `uwsm-app` — launch local desktop apps
- `wl-copy` — copy URLs or commands to clipboard (`C` shortcut / context menu)

## Removal

Remove the plugin and its configuration entry:

```bash
omarchy plugin remove omarchy-google-hub
```

Then remove the `o.bind(...)` line you added to `~/.config/hypr/bindings.lua` and run `hyprctl reload`. Optional user state saved in `~/.config/ghub/state.json` can be deleted manually if no longer needed.

## License

MIT. See [LICENSE](LICENSE).
