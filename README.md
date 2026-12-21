# Notch

Notch puts playback, laptop controls and notifications under the Omarchy clock. Hover to expand the panel, adjust the volume or brightness, and move away to return to the compact strip.

![Notch for Omarchy feature gallery: corner controls, Now Playing with album art, the Focus timer ruler, synced lyrics, a Pomodoro countdown, and a quiet download-complete alert.](notch-feature-gallery.png)

[MIT license](LICENSE)

## Install

Run these commands in a terminal on Omarchy.

```bash
omarchy plugin add https://github.com/Simayon/notch.git --enable
omarchy-shell island page home
```

The first command installs the plugin and enables it. The second opens Home. If you already have `simayon.notch`, use the update instructions below. Run only one plugin that owns the `island` IPC target at a time.

## Set up Notch

Open **Notch Settings** from the terminal.

```bash
omarchy-shell island page settings
```

To add the settings window to your application launcher, run this once.

```bash
install -Dm644 ~/.config/omarchy/plugins/simayon.notch/island-settings.desktop ~/.local/share/applications/island-settings.desktop
```

1. In **Advanced → Bar**, enable **Status indicators** for the compact strip on a horizontal bar. Set the motion and glass in **Appearance**, and the lyrics placement in **Features → Music & Lyrics**.
2. In **Advanced → System**, enable the OSD to show volume and brightness feedback in Notch. Drag a control on Home or scroll over it. A slow wheel click moves one point. The brightness slider stops at 5%.
3. In **Features → Notifications**, enable Notch notifications. Open the bell to see Active and History. **Mark all read** removes active items without saving them; **Close all active** moves them to History if enabled; **Clear history** leaves Active alone. Under **Advanced → Opening**, choose Notifications for the clock click to open this list.
4. In **Features → Music & Lyrics**, optionally enable synced lyrics and the lyrics glance. This sends track metadata to LRCLIB. When lyrics are available the status strip moves beside them.
5. In **Features → World**, optionally enable weather. This asks wttr.in for conditions every 20 minutes and sends your location from Omarchy's weather setting, or your IP address. It is off by default.

## Layout and Focus

In **Notch Settings → Appearance → Theme**, choose **Follow System**, **Black**, **Glass**, or **Liquid Glass**. The clock notch, expanded panel, corner pill, and lyrics use that choice immediately. Glass has adjustable transparency. Liquid Glass starts clear, with a bright rim, a softer inner bevel, and a neutral tint behind expanded text. Use **Expanded panel tint** to reduce opacity without changing the closed pill. With backdrop blur on, expanded Liquid Glass lets more of the background color through. Turn blur off for a stronger readability tint, or lower transparency on bright backgrounds. Real desktop refraction is optional and needs a compatible [hyprliquid](https://github.com/zaregototsukai/hyprliquid) compositor plugin already loaded; otherwise Notch uses a clear surface and a simulated light-catching rim. It never captures the screen or changes Hyprland’s global blur variant.

To opt in, choose **Appearance → More options → Optional edge refraction → Show install steps** in Notch Settings. The guide links to the official [Hyprland plugin manager instructions](https://wiki.hypr.land/hyprland-plugins/using-plugins/) and the hyprliquid project. Notch does not install or enable compositor plugins itself. Once hyprliquid is loaded, choose **Check again**, then turn on **Use real refraction**. It uses the sharp backdrop for edge bending instead of layering ordinary blur on top. Turning it off reverts just Notch to its dependency-free surface.

In **Settings → Layout**, preview **Clock Notch** and **Corner Pill**, then select one to apply its settings together. **Undo layout change** restores the previous layout settings without touching other preferences. Use **Layout → Screen corner** to put the pill, its panel and its alerts in any corner. Bottom corners expand upward; left and right corners expand away from the nearest side. **Follow the bar** keeps the original placement. Pin Notch to a display by connector name, or keep **All displays**. If the selected display disconnects, Notch uses the first available connector by name and returns to the selected one when it reconnects.

**Default glance** chooses what the Rings face shows between alerts. Turn on **Features → Focus → Timer and music ring** to show song and timer cues in Rings; turning it off leaves unread counts and alerts visible. **Now Playing style** previews Album Sleeve and Compact without controlling playback. Turn off **Now playing** in **Features → Music & Lyrics** to hide media and lyrics across Notch without stopping playback. In the **Focus** panel, drag or scroll the ruler to choose the duration.

The main panel opens from the clock. The notification panel opened from the corner pill grows from that corner and keeps its notification content through the closing animation.

Notch’s World tab uses the installed Omarchy Elsewhen hero, daylight strips, and interactive globe when available (Elsewhen by Jason Fried, MIT). City and time settings still come from Notch or the existing Elsewhen bar widget. Older Omarchy builds use Notch’s own clock cards; no companion plugin is required.

## Download notifications

Apps can update one desktop notification with the same ID and an integer `value` hint from 0 to 100. For recognized downloads, Notch fills the meter and then replaces it with a completion notice. An explicit cancellation replaces the meter with a cancellation notice. Closing a notification alone does not imply cancellation. Separate result IDs require a unique matching sender and filename. Status detection currently recognizes English wording.

Try it with notifications enabled and Do Not Disturb off.

```bash
id=$(notify-send -p -a "Notch demo" -h int:value:0 "Downloading" "sample.zip")
for value in 25 50 75 100; do
  sleep 0.5
  notify-send -r "$id" -a "Notch demo" -h "int:value:$value" "Downloading" "sample.zip"
done
```

The Rings face shows a tray icon and active-download count. On completion it briefly shows a green check. Enable **Download completion label** in Corner settings for a small label beside the droplet. It stays quiet during Focus and Do Not Disturb.

The corner droplet shows a brief USB icon when a whole USB drive is connected or disconnected, plus its total capacity on connect. The label follows the menu layout: Sideways grows inward across the screen; Drop-down stacks vertically and places the label above the droplet when there is room. USB mice and keyboards get matching icons, with the same connect/disconnect motion. It stays quiet during Focus and Do Not Disturb. Filesystem unmounts alone do not count as a disconnect.

Notch only sees events an application sends. A download confined to a terminal or browser toolbar will not appear.

## Update

Your plugin ID stays `simayon.notch`. The shell command target remains `island` for compatibility. Settings live in `~/.config/omarchy/shell.json`.

```bash
omarchy plugin update simayon.notch
```

Omarchy fetches the latest default branch, shows the changes, asks for confirmation, fast-forwards the checkout, validates the plugin and reloads plugins. If the old interface stays cached, run `omarchy restart shell`. If you installed before the repository rename, you can point the checkout directly at the new address once.

```bash
git -C ~/.config/omarchy/plugins/simayon.notch remote set-url origin https://github.com/Simayon/notch.git
```

## Idle resource use

At idle, Notch adds about **22 MiB of RAM** and uses about **1.6% of one CPU core**.

## Requirements and troubleshooting

Use Omarchy with Hyprland and Quickshell. Audio uses PipeWire, media uses MPRIS, and device indicators use UPower and Bluetooth. Laptop brightness requires brightnessctl and a writable backlight. The plugin uses Omarchy commands, Bash, coreutils, findutils, jq, timedatectl and Nerd Fonts. Notifications and clipboard actions use libnotify and wl-clipboard. Lyrics and remote calendars use curl.

If the panel is missing, run `omarchy plugin list` and check for `simayon.notch`. Run `omarchy-shell island page home` to open it directly. If notifications are missing, check **Features → Notifications** and Do Not Disturb.

A clean reinstall starts with defaults, not your old preferences. To re-create a centered setup:

- In **Advanced → Opening**, set **Hang from** to **Center**. This also works with a third-party clock widget.
- In **Features → Notifications**, enable Notch notifications to bring back the notification page and corner bell. To open the page from the top bar, choose **Notifications** for the clock click in **Advanced → Opening**.
- In **Advanced → Bar**, leave `alerts` in **Indicator order** and remove `clock` if you don't want a second clock in the corner menu.

## Uninstall

Turn off notifications and the OSD in Notch Settings to return them to Omarchy. Then run the following commands. The second removes the optional launcher.

```bash
omarchy plugin remove simayon.notch
rm -f ~/.local/share/applications/island-settings.desktop
```

**Corner Wi-Fi:** Notch opens Omarchy’s own Wi-Fi panel. If Network is not already on your bar, keep it in the tray with `omarchy bar put omarchy.network --section tray`.

For documentation captures, `scripts/capture-docs.sh` uses synthetic notifications
and agenda entries in memory. It requires the updated Notch notification service
to be active and does not replace either personal data file. Use a clear workspace
and review the resulting full-screen media before sharing it.

## Development checks

Run `bash scripts/check.sh` from a checkout with Node.js and the Qt 6 tools (`qmltestrunner` and `qmlcachegen`). Use `QMLTESTRUNNER` and `QMLCACHEGEN` to override their paths. This runs the JavaScript and offscreen QML suites, compiles the runtime QML, checks shell syntax, and validates the plugin when Omarchy is available. The offscreen tests use small shell stand-ins; they do not exercise compositor blur or hardware.

For a live smoke test on Omarchy, hover the clock, open Notifications from the corner pill, and dismiss both. Check that the clock and corner each keep their own animation origin.
