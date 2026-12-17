# Charger Check — macOS charger & battery-health menu-bar widget

[![License: MIT](https://img.shields.io/github/license/umer-jahangier/mac-charger-check?color=brightgreen)](LICENSE)
[![Platform: macOS 14+](https://img.shields.io/badge/platform-macOS%2014%2B-black?logo=apple&logoColor=white)](https://github.com/umer-jahangier/mac-charger-check)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-M1--M4-555?logo=apple&logoColor=white)](https://github.com/umer-jahangier/mac-charger-check)
[![Swift 6](https://img.shields.io/badge/Swift-6-orange?logo=swift&logoColor=white)](https://swift.org)
[![Last commit](https://img.shields.io/github/last-commit/umer-jahangier/mac-charger-check)](https://github.com/umer-jahangier/mac-charger-check/commits/main)

A lightweight **macOS menu-bar widget for Apple Silicon** that answers one question at a glance:
**is my MacBook charger good enough?** It shows live charger **wattage, voltage and current**, how
many watts flow into the battery vs. the system, full **battery health** (maximum capacity,
condition, cycle count, temperature), and a one-click shortcut to the native **85% charge limit**.

A free, open-source alternative to tools like **coconutBattery** and **AlDente** — no background
daemon, no admin rights, all read-only.

Built and tested on: **MacBook Pro (Mac16,8), Apple M4 Pro, macOS 26.5.2**.

## Demo

Plug in a weak charger and it says so; swap to a proper one and the verdict flips to **Good charger**
as the battery climbs:

<img src="demo.gif" width="320" alt="Charger Check demo: an underpowered 45 W charger flagged, then a 94 W charger charging toward the 85% limit">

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
- `preview/Preview.swift` — renders the screenshots, menu-bar icon, social card and `demo.gif` offscreen
- `install.sh` — one-line clone + build + install + Login Item
- `Info.plist`, `build.sh`

## FAQ

**Is my MacBook charger good enough?**
Charger Check reads the adapter's negotiated USB-C Power Delivery wattage and grades it. An
Apple-silicon MacBook Pro wants 70–96 W; anything lower still charges but slowly and can't
fast-charge. If the Mac ever draws more power than the adapter supplies, it flags that the
battery is draining on AC.

**How do I check battery health on a Mac?**
The widget surfaces macOS's own "Maximum Capacity %" and battery condition, plus cycle count
(against the 1000-cycle rating), temperature and voltage — the same numbers as System Settings,
live in your menu bar.

**How do I limit battery charging to 80% or 85% on macOS?**
macOS 26.4+ has a built-in Charge Limit (80–100% in 5% steps). Charger Check links straight to it
so you can cap charging at 85% to slow battery wear. Arbitrary limits (e.g. 83%) require a
privileged background daemon, which this app deliberately avoids.

**Does it work on M1, M2, M3 and M4?**
Yes. It's built for Apple Silicon and reads the standard `AppleSmartBattery` registry present on
all M-series Macs. Developed and tested on an M4 Pro.

**Does it need admin rights, a kernel extension, or a background daemon?**
No. Everything is read-only via `ioreg` and `system_profiler`. The only thing it changes is
opening the Battery settings pane when you click the charge-limit button.

**Is it a free alternative to AlDente or coconutBattery?**
It answers the same "is my charger good / how healthy is my battery" questions, free and
open-source. For arbitrary hardware charge-limiting (custom thresholds below 80%) AlDente's daemon
is still needed; Charger Check sticks to Apple's native, safer limit.

## License

[MIT](LICENSE) © Umer Jahangier

