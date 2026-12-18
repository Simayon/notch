# Notch for Omarchy

I started by trying to add a few features to [Island](https://github.com/thealejandro/island). As I used it every day, my design philosophy became more opinionated. I wanted the music to have room to breathe, quick adjustments to stay close to the clock, and settings to live in their own window. That became Notch.

[Watch the 14-second QML demo with sample data](demo.mp4)

![Now Playing preview with sample data](preview.png)

## Requirements

Designed for Omarchy with Hyprland, Quickshell, PipeWire, UPower, Bluetooth and MPRIS support. Uses Omarchy shell commands, Bash, coreutils, findutils, jq, timedatectl and Nerd Fonts. Laptop brightness needs brightnessctl and a writable backlight. Notification actions use libnotify and wl-clipboard. Optional lyrics and remote calendar feeds use curl. Agent hooks use jq and timeout.

## Install

Use one Island service at a time. If you're switching from the original, back up your settings and remove it first. Both share the same shell commands.

```sh
omarchy plugin add https://github.com/Simayon/omarchy-notch.git --enable
omarchy-shell island page home
```

Hover over the clock to expand. Drag or scroll the speaker and display controls. The brightness slider targets the laptop backlight and has a 5% floor. Now Playing wraps long titles and moves the calendar down when space is tight.

Run `omarchy-shell island page settings` to open preferences. To add the launcher, run `install -Dm644 ~/.config/omarchy/plugins/simayon.notch/island-settings.desktop ~/.local/share/applications/island-settings.desktop`.

- While synced lyrics are visible, the status strip floats beside the notch. Choose **Look → Lyrics indicator side** to switch between right and left. On narrow screens the strip moves to the side with room or below the lyrics.
- Under Look, choose Liquid, Soft or Minimal and enable the optional status strip.
- Under System, enable the OSD for brightness and volume glances. Enabling notifications replaces Omarchy’s notification server. Download and install progress follows the integer `value` hint (0–100). Apps should reuse the same notification ID for each update. Terminal commands without notifications won't appear.
- Synced lyrics are optional. Enabling them sends track metadata to LRCLIB. Notification history is stored locally by default.

## Remove

Turn off the OSD and notifications in Settings to return them to Omarchy. Run `omarchy plugin remove simayon.notch` and remove the optional launcher if installed.

## Credits

Based on Island by thealejandro, under the [MIT license](LICENSE). This is an independent Omarchy plugin.
