# portal-save-here.yazi

[Yazi](https://github.com/sxyazi/yazi) plugin for saving files with [xdg-desktop-portal-termfilechooser](https://github.com/hunkyburrito/xdg-desktop-portal-termfilechooser): paste the save placeholder into any directory with `p`, without cutting or copying it first.

When an application saves a file, the portal opens yazi on a placeholder file with the suggested name. Normally it has to be cut or copied before navigating to the destination. With this plugin, navigate to the destination and press `p`: the placeholder is moved there and hovered, ready to be opened to save.

- Works only while nothing is yanked; otherwise `p` pastes as usual.
- If the name is taken, `_1`, `_2`, ... is appended (`report.pdf` → `report_1.pdf`), the same as the portal does.
- Pressing `p` in the placeholder's own directory only hovers it.
- Moves only the portal's placeholder (recognised by its instructions text), never a real file opened with `--chooser-file` (e.g. by [yazi.nvim](https://github.com/mikavilpas/yazi.nvim)).
- Cleans up after itself: the portal only removes the placeholder from its original location when saving is cancelled, so a detached watcher removes a moved placeholder once yazi exits, unless it was chosen to save to. This also works when the terminal window is closed instead of quitting yazi.

## Requirements

- Yazi 26.9.1 or newer
- Linux with `setsid` (util-linux), X11 or Wayland
- [xdg-desktop-portal-termfilechooser](https://github.com/hunkyburrito/xdg-desktop-portal-termfilechooser) set up to use yazi, with the save placeholder enabled (`create_help_file`, the default)

## Installation

```sh
ya pkg add jonpas/portal-save-here
```

## Setup

Set up xdg-desktop-portal-termfilechooser to open yazi, using the wrapper script it ships with, in `~/.config/xdg-desktop-portal-termfilechooser/config`:

```ini
[filechooser]
cmd=yazi-wrapper.sh
```

Make it the file chooser portal in `~/.config/xdg-desktop-portal/portals.conf`:

```ini
[preferred]
org.freedesktop.impl.portal.FileChooser=termfilechooser
```

A desktop-specific file (`<desktop>-portals.conf`, e.g. `sway-portals.conf`) takes priority over `portals.conf`. If your desktop ships one, put the same lines in `~/.config/xdg-desktop-portal/<desktop>-portals.conf` instead. Then restart the portal:

```sh
systemctl --user restart xdg-desktop-portal
```

Some applications have to be told to use the portal, see the [termfilechooser README](https://github.com/hunkyburrito/xdg-desktop-portal-termfilechooser).

## Usage

Replace the default paste bindings in `~/.config/yazi/keymap.toml`:

```toml
[[mgr.prepend_keymap]]
on = "p"
run = "plugin portal-save-here"
desc = "Paste, or move save placeholder here"

[[mgr.prepend_keymap]]
on = "P"
run = "plugin portal-save-here -- --force"
desc = "Paste (overwrite), or move save placeholder here"
```

Arguments after `--` (`--force`, `--follow`) are passed to `paste` when pasting normally.

Outside of save dialogs, `p` and `P` behave exactly like yazi's own paste.

## How it works

The portal starts yazi with `--chooser-file` and the placeholder as the only entry. The plugin moves the placeholder with `mv -n` (never overwriting) and starts a detached watcher that waits for yazi to exit:

- The chooser file names the moved placeholder: it was chosen, keep it.
- The chooser file is empty or names another file: saving was cancelled or went elsewhere, remove the placeholder.
- The portal already consumed the chooser file: wait 30 seconds for the saving application to write the file, then remove the placeholder only if it still contains the instructions text.

A placeholder that was written to by an application is never removed.
