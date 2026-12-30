Plasma-SmartLife for KDE Plasma 6: your Smart Life / Tuya lights, plugs and **Tap-to-Run** buttons in the panel. A complete rewrite of the 2025 version.

### New in 2.0.1
The widget is now called **Plasma-SmartLife** in the widget list, the same as on the KDE Store (it was SmartLife Controller). Nothing else changed: updating keeps your sign-in, buttons and settings.

### Install
Download `org.mooheda.smartlife-2.0.1.plasmoid` below, then:
```
kpackagetool6 -t Plasma/Applet -i org.mooheda.smartlife-2.0.1.plasmoid
```
Updating from 2.0.0? Use `-u` instead of `-i`, then log out and in.

Add **Plasma-SmartLife** to the panel and open it. It shows one command to run in a terminal: type your User Code from the app, scan the QR code with the app, and your buttons and devices appear. Needs Python 3 (`python3-venv` on Debian and Ubuntu).

### What it does
- **Buttons:** your Tap-to-Runs, laid out as on the phone. Right-click one for its name, colour and icon.
- **Devices:** switches, brightness, warm to cool white, colours, on/off timers, plug power use, child lock.
- **Off at the wall:** lamps with no power are dimmed or hidden, and so are buttons that only switch those.
- **Local first:** devices that answer on your own network are switched directly, without the internet. The rest go through Tuya, like the phone.
- **Private:** the sign-in and device keys stay in `~/.config/plasma-smartlife`, readable by you alone.

### Good to know
- Tap-to-Runs run in Tuya's cloud, so they need the internet.
- The sign-in uses Home Assistant's public Tuya registration. If Tuya ever stops allowing that, signing in and Tap-to-Runs would stop working; devices already set up that answer on your network would carry on.
- Weekly schedules are made in the app.
- Not made by, or connected with, Tuya or Smart Life.
