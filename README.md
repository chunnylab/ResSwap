# ResSwap

Switch an X11 display between named resolution profiles from a desktop icon, a picker window, or one word in a terminal.

```
resswap ipad     # 1552x1072, matches the tablet streaming in
resswap pc       # 2560x1080, back to the ultrawide monitor
```

![profile picker](#) <!-- screenshot goes here -->

## Why this exists

If you stream a Linux desktop to a client with a different aspect ratio (such as a tablet over Moonlight or a laptop over VNC), the host has to run at a matching resolution, or you get letterboxing, blurry scaling, or a desktop that pans around under the mouse.

The usual fix is to edit `/etc/X11/xorg.conf.d/` and restart X. On a headless machine you only reach over the network, that is risky: if X refuses to parse the config, X does not come back, and neither does your access.

ResSwap changes the mode at runtime with `xrandr` instead. Nothing it does survives a reboot, so the worst outcome of a bad profile is a reboot back to your Xorg default. It also handles the parts of `xrandr` that are easy to get wrong:

- Registers modes X does not know yet. Modes added with `xrandr --newmode` disappear on every X restart, so ResSwap re-adds them from your config when needed and skips them when already present.
- Always sets `--fb`. Without it, the framebuffer keeps its old size and the desktop pans instead of fitting, both when growing and when shrinking.
- Remembers the last profile so you can run `resswap restore` after X starts.
- Reverts automatically if you do not confirm the change.

Written for a headless NVIDIA host with a virtual display ([sunshine-headless-vram-no-dummy](https://github.com/chunnytechmate/sunshine-headless-vram-no-dummy)), though nothing in it is NVIDIA-specific. Any X11 output works.

## Requirements

X11 with `xrandr`. `zenity` (for the picker window) and `notify-send` (for the switched notification) are optional; both fall back to the terminal front end.

Wayland is not supported because it has no `xrandr` equivalent and each compositor manages outputs differently.

## Install

```bash
git clone https://github.com/chunnytechmate/ResSwap.git
cd ResSwap
./install.sh
```

This symlinks `resswap`, `resswap-gui`, and `resswap-menu` into `~/.local/bin`, adds a Display Resolution entry to the application menu and an icon on the desktop, and writes a starter config from your current display. Because they are symlinks rather than copies, `git pull` updates the installed commands too.

Open `~/.config/resswap/profiles.conf` and trim the generated list down to the profiles you actually want.

Use `./install.sh --no-desktop-icon` to skip the desktop icon. Run `./uninstall.sh` to remove the installation, or add `--purge` to delete your config as well.

## The safety net

Switching resolution can take away your ability to undo it. If the display cannot show the new mode or the streaming client does not follow, there is nothing left to click.

After every switch, ResSwap asks whether to keep the change and reverts automatically if nobody answers within 15 seconds:

```
                  Keep 1552x1072?

    Going back to pc in 15 seconds if you do not answer.

         [ Go back now ]        [ Keep it ]
```

Only an explicit Keep it confirms the change. If the countdown expires, the dialog fails to appear, or the session drops, ResSwap reverts automatically.

The terminal front end uses the same behavior with a keypress. Set `confirm_seconds = 0` to switch without confirmation.

## Configuration

Everything machine-specific lives in `~/.config/resswap/profiles.conf`. Nothing is hardcoded in the scripts.

```ini
output = DVI-D-0

#       key      mode         framebuffer   label
profile ipad = 1552x1072  | 1552x1072 | iPad 10th gen over Moonlight
profile pc   = 2560x1080R | 2560x1080 | Ultrawide desktop monitor

modeline 2560x1080R = 181.25 2560 2608 2640 2720 1080 1083 1093 1111 +hsync -vsync
```

| Field | Description |
| :--- | :--- |
| `output` | xrandr output to drive. Omit it to use the first connected output. |
| `state` | Where the last profile is remembered. Optional. |
| `confirm_seconds` | Seconds to wait for confirmation before reverting. `0` disables it. Default `15`. |
| `font_scale` | Picker size multiplier. Scales the text and grows the window to match. Default `1.0`. |
| `dialog_width` / `dialog_height` | Picker size in pixels if you want to set it manually. Omit both to size from the screen, profile count, and `font_scale`. |
| `mode` | The xrandr mode name, exactly as `xrandr` prints it. |
| `framebuffer` | Desktop size. Optional; defaults to the mode name without a trailing `R`. |
| `label` | Shown in the picker. Describe what the profile is for rather than repeating its dimensions. |
| `modeline` | Timings for a mode X does not already advertise. |

A mode your output does not list needs a `modeline`. Generate one with `cvt`:

```bash
cvt -r 2560 1080 60
# Modeline "2560x1080R"  181.25  2560 2608 2640 2720  1080 1083 1093 1111 +hsync -vsync
```

Copy everything after the mode name. `resswap doctor` reports which profiles are missing a modeline.

See [`share/profiles.example.conf`](share/profiles.example.conf) for an annotated example.

## Commands

| Command | Description |
| :--- | :--- |
| `resswap <profile>` | Apply a profile and remember it |
| `resswap status` | Show what is active now and what is available |
| `resswap list` | List profiles, tab-separated (for scripts) |
| `resswap current` | Print active framebuffer geometry, e.g. `2560x1080` |
| `resswap current-key` | Print profile key matching the current screen |
| `resswap saved` | Print key of the last applied profile |
| `resswap get <name>` | Read a config setting |
| `resswap restore` | Re-apply the saved profile after X restarts |
| `resswap init` | Write a starter config from the current display |
| `resswap doctor` | Check the setup and report problems |

`resswap-gui` opens the picker window, and `resswap-menu` is the terminal equivalent. Point `RESSWAP_CONFIG` at another file to use a different set of profiles.

### Restoring the profile after X restarts

Xorg always starts at its own configured default, so re-apply the saved profile once the session is up:

```bash
resswap restore
```

## Troubleshooting

Run `resswap doctor` first. It checks these in the order they usually break.

### The client still shows the old resolution

The host switched, but the client did not renegotiate. Reconnect the client. For Sunshine, restarting the Sunshine service is enough; Xorg and the desktop can stay up.

### `output ... will not take mode ...`

The driver rejected the mode. If the mode is not in `xrandr`'s list, add a `modeline` for it. If it is listed, the driver is filtering it out; on NVIDIA, relax `ModeValidation` in your `xorg.conf` device section.

### The desktop pans around under the mouse

The framebuffer is larger than the mode. Check that the `framebuffer` field matches the mode.

### The picker is too small

Raise `font_scale`. It scales the text and grows the window with it, so it is the only value you usually need to change (`1.8` fills roughly half the screen). Automatic sizing caps at 62% of screen width and 60% of screen height so the dialog remains placeable; set `dialog_width` and `dialog_height` explicitly to override.

### The picker window never appears

GTK needs a working GL/DRI stack. On an NVIDIA host with only the compute-only userspace driver installed, `zenity` crashes on the DRI3 extension. Install the matching `libnvidia-gl-<version>` package, or point the desktop icon at `resswap-menu` in the meantime.

### Xorg is not running

ResSwap only talks to a running X server. Start the desktop session first. If X is on a display other than `:0`, set `DISPLAY`.

## License

MIT
