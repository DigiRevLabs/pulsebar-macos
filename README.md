# PulseBar — by [DigiRevLabs](https://digirevlabs.com)

> **Part of the [DigiRevLabs](https://digirevlabs.com) Open-Source Suite** — Explore more native apps, browser tools, and retro games at **[digirevlabs.com](https://digirevlabs.com)**.

A fast, lightweight, 100% open-source alternative to iStat Menus built in pure Swift 6 + SwiftUI by **DigiRevLabs**.

## Features
- **Live Menu Bar Telemetry:** Toggleable CPU %, RAM %, Network ↓, and Battery % right in your top macOS menu bar
- **Real Kernel Samplers (Zero 3rd-Party Deps):**
  - **CPU:** Total, User/System split, per-core load bars, and 48-point live sparkline (`host_processor_info`)
  - **Memory:** Used/Total, Active/Wired/Compressed breakdown, and sparkline (`host_statistics64`)
  - **Network:** Live Download & Upload throughput across active interfaces (`getifaddrs`)
  - **Disk & Power:** Free disk capacity, battery percentage & charging status (`IOKit.ps`)
  - **System:** Live uptime and 1m / 5m / 15m load averages
- **Historical Metrics (`Live` | `24H` | `7D` | `30D`):** Persists lightweight 1-minute telemetry snapshots locally (`~/Library/Application Support/DigiRevLabs/PulseBar/telemetry-history.jsonl`, auto-pruned to 30 days) and renders Avg/Peak historical bar charts
- **1-Click Log Export (CSV & JSON):** Export `24H`, `7D`, or full `30D` telemetry logs via native macOS Save dialog
- **Pin-on-Top Floating HUD:** Keep PulseBar floating quietly on your desktop or run it solely from the menu bar
- **Zero Telemetry, Zero Subscriptions, MIT Licensed**

## Compatibility
- **macOS 13.0 Ventura or later** — Universal Binary (**Apple Silicon & Intel Macs**)

## Build & Run
```bash
git clone https://github.com/DigiRevLabs/pulsebar-macos.git
cd pulsebar-macos
swift test
bash scripts/bundle-app.sh 0.2.1
open dist/PulseBar.app
```

> **Gatekeeper note for unsigned GitHub builds:** After moving `PulseBar.app` into `/Applications`, run `xattr -cr /Applications/PulseBar.app` once.

## License
MIT License — Copyright (c) 2026 [DigiRevLabs](https://digirevlabs.com).

