# SmartLife Controller - Plasma 6 widget - X-Seti - Jan 2019, Dec 2026

Your Smart Life / Tuya **Tap-to-Run** buttons in the Plasma panel, laid out as they are on the phone,
and a second tab to switch, dim and colour each light and plug.

**Version 2.0.0** - [what's new](Changelog.md)

| Buttons | Devices | One lamp |
|---|---|---|
| ![Tap-to-Run buttons](docs/buttons.png) | ![Devices](docs/devices.png) | ![Brightness, colour and timer](docs/lamp.png) |

## Install

From the [releases page](https://github.com/X-Seti/plasma-smartlife/releases):

```bash
kpackagetool6 -t Plasma/Applet -i org.mooheda.smartlife-2.0.0.plasmoid      # -u to update
```

or from a clone of this repo: `bash update.sh` (run it again to update). It needs Python 3, and on Debian and
Ubuntu `python3-venv`.

Add **SmartLife Controller** to the panel and open it. The first time, it shows one command to run in
a terminal, with the Smart Life app to hand:

1. In the app: **Me > the cog > Account and Security > User Code**. Type it into the terminal.
2. Scan the QR code with the app's own scanner and confirm.

After adding a device: Settings > Devices and buttons > Look for new ones.

## Buttons

Press one to run it: a tick means it ran, a cross means it didn't (the reason shows below). Colours and
icons are worked out from the names - one colour per room, a sun for "Brighter", a moon for "Dimmer" - because
Tuya doesn't pass on the ones from the app. **Right-click** a button to change its name, colour or icon, or hide it.

## Devices

A switch for each one. **Right-click** it (or press its arrow) for everything it can do: brightness, warm to cool
white, colours or exact red, green and blue, a timer that turns it off or on later, and for plugs the power used,
child lock and what happens after a power cut. Weekly schedules are made in the app.

The **refresh** button asks everything again at once; otherwise it happens every few seconds while the widget is open.

## Settings

Icon size and style, text size, one or two lines for names, whether lamps that are off at the wall (and their
buttons) are dimmed, hidden or shown as usual, and which devices and buttons are in the widget.
**Look for new ones** fetches what you've added in the app, without the QR code.

## What goes where

- **Tap-to-Run buttons** run in Tuya's cloud, as they do from the phone, so they need the internet and a kept sign-in.
- **Devices** are switched straight over your own network where they answer, with no internet. The rest - behind a
  hub, or refusing direct commands - go through Tuya, like the phone.
- The sign-in uses Home Assistant's public Tuya registration. The sign-in and the devices' keys are kept in
  `~/.config/plasma-smartlife`, readable by you alone. `smartlife signout` ends the sign-in and removes it.
- If Tuya ever stops allowing that registration, signing in and Tap-to-Runs would stop; devices already set up that
  answer on your network would carry on.

## In a terminal

```
smartlife press "All Lights"                 run a Tap-to-Run
smartlife set "Desk lamp" switch_led on      switch one device
smartlife list                               what each device can do
```

Tests: `python3 tests/test_smartlife.py` (needs tinytuya; touches no real device).

## Remove it

`bash ~/.local/share/plasma/plasmoids/org.mooheda.smartlife/contents/code/setup.sh --remove` signs out and removes the
program, keys and settings; then uninstall the widget from Add Widgets.

Not made by, or connected with, Tuya or Smart Life. Licence: GPL-3.0-or-later.
