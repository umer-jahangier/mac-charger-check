# Charger Check

A macOS menu-bar widget for Apple Silicon that answers **"is my charger good?"** and shows
every live power/battery stat macOS exposes — plus a one-click jump to the native 85% charge limit.

Built and tested on: **MacBook Pro (Mac16,8), Apple M4 Pro, macOS 26.5.2**.

## Install

One line — clones the source, builds it, installs the app to `~/Applications`, adds a
Login Item, and launches it:

```bash
curl -fsSL https://raw.githubusercontent.com/umer-jahangier/mac-charger-check/main/install.sh | bash
```

Prefer not to pipe to `bash`? Clone and run the same script yourself:

```bash
git clone https://github.com/umer-jahangier/mac-charger-check.git
cd mac-charger-check && ./install.sh
```

Requires the Swift toolchain (`xcode-select --install`). Apple Silicon, macOS 14+.
Re-running the installer updates an existing install in place.

## Screenshots

In the menu bar (shows a battery/⚡ glyph and the current charge):

<img src="menubar-icon.png" width="420" alt="Charger Check in the macOS menu bar">

The popover, in light and dark mode (rendered with live readings):

| Light | Dark |
|:---:|:---:|
| <img src="preview-light.png" width="300" alt="Charger Check popover — light mode"> | <img src="preview-dark.png" width="300" alt="Charger Check popover — dark mode"> |

## What it shows

| Section | Data |
|---|---|
| **Header** | Charge %, charging/paused/discharging state, time to full / time left |
| **Verdict** | Good / underpowered / too-weak charger, with the reason. Also flags "adapter can't keep up" when the machine draws more than the adapter supplies. |
| **Charger** | Wattage, voltage, current, USB-PD power tier, wireless |
| **Live power** | Watts from the wall, watts into the battery, system load, conversion loss |
| **Battery health** | Maximum capacity %, condition, cycle count (/1000), temperature, battery voltage, mAh capacity vs design |
| **Charge limit** | Explains the native limit + button to open Battery settings |

The menu-bar title shows a battery/bolt glyph and the current %.

## Charger verdict logic

An M4 Pro expects a **70–96 W** adapter. Charger Check grades the connected adapter:

- **≥ 67 W** → Good (full-speed; ≥ 70 W also fast-charges)
- **30–66 W** → Underpowered (charges slowly, no fast-charge)
- **< 30 W** → Too weak
- Any wattage where **system load > adapter watts** → "Adapter can't keep up" (battery drains on AC)

## Charge limit — why it's a button, not a slider

On macOS 15+ the old SMC/BCLM tricks are blocked by the kernel, and arbitrary limits
(e.g. 83 %) require a privileged background daemon. **macOS 26.4+ added a native Charge Limit**
(80–100 % in 5 % steps), so **85 % is natively supported** — safer than any third-party tool,
Apple-managed, survives reboots and updates. The widget opens that setting for you.
There is no public CLI to set it, so it can't be toggled from inside the app.

## Data sources (all read-only, no root)

- `ioreg -a -r -n AppleSmartBattery` → `AdapterDetails`, `PowerTelemetryData`, `ChargerData`, capacities, cycle count, temperature (parsed as XML plist)
- `system_profiler SPPowerDataType` → Apple's "Maximum Capacity %" and "Condition" (polled every ~2 min)

## Build & run

```bash
./build.sh
open "Charger Check.app"
```

Requires the Swift toolchain (ships with Xcode / Command Line Tools). The app is ad-hoc
signed and runs as a menu-bar accessory (`LSUIElement`), so it has no Dock icon.
Quit from the widget's footer. To launch at login, add `Charger Check.app` in
**System Settings → General → Login Items**.

### Files

- `Sources/Core.swift` — model, data reader, SwiftUI views
- `Sources/App.swift` — `@main` menu-bar entry point
- `preview/Preview.swift` — renders `preview-light.png` / `preview-dark.png` / `menubar-icon.png` offscreen
- `install.sh` — one-line clone + build + install + Login Item
- `Info.plist`, `build.sh`

## License

[MIT](LICENSE) © Umer Jahangier
