# ResSwap

Switch an X11 display between named resolution profiles — from a desktop icon, a
picker window, or one word in a terminal.

```
resswap ipad     # 1552x1072, matches the tablet streaming in
resswap pc       # 2560x1080, back to the ultrawide monitor
```

![profile picker](#) <!-- screenshot goes here -->

## Why this exists

If you stream a Linux desktop to a client with a different aspect ratio — a
tablet over Moonlight, a laptop over VNC — the host has to be running at a
resolution that matches, or you get letterboxing, blurry scaling, or a desktop
that pans around under the mouse.

The usual answer is to edit `/etc/X11/xorg.conf.d/` and restart X. On a headless
box you reach only over the network, that is a bad trade: a config X refuses to
parse means X does not come back, and neither does your only way in.

ResSwap changes the mode at runtime with `xrandr` instead. Nothing it does
survives a reboot, so the worst outcome of a wrong profile is a reboot back to
your Xorg default. It also handles the parts of `xrandr` that are easy to get
wrong:

- **Registers modes X does not know.** Modes added with `xrandr --newmode` are
  forgotten on every X restart, so ResSwap re-adds them from the config each time
  it needs one, and skips it when the mode is already there.
- **Always sets `--fb`.** Without it the framebuffer keeps its old size and the
  desktop pans instead of fitting. This bites in both directions, growing and
  shrinking.
- **Remembers the last profile,** so the desktop can come back up in it —
  `resswap restore` after X starts.
- **Puts itself back if you do not confirm.** See below.

Written for a headless NVIDIA host with a virtual display
([sunshine-headless-vram-no-dummy](https://github.com/chunnytechmate/sunshine-headless-vram-no-dummy)),
but there is nothing NVIDIA-specific in it. Any X11 output works.

## Requirements

X11 with `xrandr`. `zenity` for the picker window, `notify-send` for the
"switched" toast — both optional, both degrade to the terminal front end.

Wayland is not supported: it has no `xrandr` equivalent, and each compositor
does output management its own way.

## Install

```bash
git clone https://github.com/chunnytechmate/ResSwap.git
cd ResSwap
./install.sh
```

That symlinks `resswap`, `resswap-gui` and `resswap-menu` into `~/.local/bin`,
adds a **Display Resolution** entry to the application menu and an icon on the
desktop, and writes a starter config from the display you are currently on.

Symlinks, not copies — `git pull` here updates the installed commands too.

Then open `~/.config/resswap/profiles.conf` and cut the generated list down to
the profiles you actually want.

`./install.sh --no-desktop-icon` skips the desktop icon.
`./uninstall.sh` removes all of it; add `--purge` to drop the config as well.

## The safety net

Switching resolution is the one desktop setting that can take away your ability
to undo it. If the new mode is one the display cannot show, or the streaming
client will not follow, there is nothing left to click.

So after every switch ResSwap asks whether to keep it, and **goes back on its
own if nobody answers within 15 seconds**:

```
                  Keep 1552x1072?

    Going back to pc in 15 seconds if you do not answer.

         [ Go back now ]        [ Keep it ]
```

Only an explicit *Keep it* keeps the change. The countdown expiring, the dialog
failing to appear, the session dying — all revert, because those are exactly the
cases where you cannot see or click anything.

The terminal front end does the same thing with a keypress. Set
`confirm_seconds = 0` to switch with no confirmation at all.

## Configuration

Everything machine-specific lives in `~/.config/resswap/profiles.conf`. Nothing
is hardcoded in the scripts.

```ini
output = DVI-D-0

#       key      mode         framebuffer   label
profile ipad = 1552x1072  | 1552x1072 | iPad 10th gen over Moonlight
profile pc   = 2560x1080R | 2560x1080 | Ultrawide desktop monitor

modeline 2560x1080R = 181.25 2560 2608 2640 2720 1080 1083 1093 1111 +hsync -vsync
```

| Field | |
|---|---|
| `output` | xrandr output to drive. Omit it to use the first connected one. |
| `state` | where the last profile is remembered. Optional. |
| `confirm_seconds` | how long to wait for confirmation before reverting. `0` disables it. Default `15`. |
| `font_scale` | how big the picker is, as a multiplier — scales the text and grows the window to match. Default `1.0`. |
| `dialog_width` / `dialog_height` | picker size in pixels, if you would rather set it yourself. Omit both and it is sized from the screen, the profile count and `font_scale`. |
| `mode` | the xrandr mode name, exactly as `xrandr` prints it. |
| `framebuffer` | desktop size. Optional — defaults to the mode name without a trailing `R`. |
| `label` | shown in the picker. Say what the profile is *for*, not how big it is. |
| `modeline` | timings for a mode X does not already advertise. |

A mode your output does not list needs a `modeline`. Generate one with `cvt`:

```bash
cvt -r 2560 1080 60
# Modeline "2560x1080R"  181.25  2560 2608 2640 2720  1080 1083 1093 1111 +hsync -vsync
```

and copy everything after the mode name. `resswap doctor` tells you which
profiles are missing one.

See [`share/profiles.example.conf`](share/profiles.example.conf) for the
annotated version.

## Commands

| | |
|---|---|
| `resswap <profile>` | apply a profile and remember it |
| `resswap status` | what is active now, and what is available |
| `resswap list` | profiles, tab-separated — for scripts |
| `resswap current` | framebuffer geometry in use, e.g. `2560x1080` |
| `resswap current-key` | profile key matching what is on screen right now |
| `resswap saved` | key of the last profile applied |
| `resswap get <name>` | read a config setting |
| `resswap restore` | re-apply the saved profile, after X restarts |
| `resswap init` | write a starter config from the current display |
| `resswap doctor` | check the setup and report what is wrong |

`resswap-gui` is the picker window, `resswap-menu` the terminal equivalent.

Point `RESSWAP_CONFIG` at another file to use a different set of profiles.

### Restoring the profile after X restarts

Xorg always starts at its own configured default, so re-apply the saved profile
once the session is up:

```bash
resswap restore
```

## Troubleshooting

Run `resswap doctor` first — it checks these in the order they usually break.

**The client still shows the old resolution.** The host switched, the client did
not renegotiate. Reconnect it. For Sunshine, restarting the Sunshine service is
enough; Xorg and the desktop can stay up.

**`output ... will not take mode ...`** The driver rejected the mode. If the mode
is not in `xrandr`'s list, add a `modeline` for it. If it is, the driver is
validating it away — on NVIDIA that means relaxing `ModeValidation` in your
`xorg.conf` device section.

**The desktop pans around under the mouse.** The framebuffer is bigger than the
mode. That is what the `framebuffer` field prevents; check it matches the mode.

**The picker is too small.** Raise `font_scale` — it scales the text and grows
the window with it, so it is the only number you need to touch. `1.8` roughly
fills a comfortable half of the screen. Sizes are capped at 62% of the screen
width and 60% of its height, because a dialog larger than that stops being
placeable; set `dialog_width` and `dialog_height` explicitly to override.

**The picker window never appears.** GTK needs a working GL/DRI stack. On an
NVIDIA host with only the compute-only driver userspace installed, zenity dies on
the DRI3 extension — install the matching `libnvidia-gl-<version>` package. Until
then, point the desktop icon at `resswap-menu` instead.

**Xorg is not running.** ResSwap only talks to a running X server. Start the
desktop session first. If X is on a display other than `:0`, set `DISPLAY`.

## License

MIT
