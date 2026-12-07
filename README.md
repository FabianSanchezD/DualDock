<div align="center">

<img src="docs/images/logo.svg?v=2" width="128" alt="DualDock logo">

# DualDock

**A different Dock position for each monitor, Rectangle-style window snapping, and a Dock that never covers your windows, in one small menu bar app.**

[![CI](https://github.com/FabianSanchezD/DualDock/actions/workflows/ci.yml/badge.svg)](https://github.com/FabianSanchezD/DualDock/actions/workflows/ci.yml)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-000?logo=apple&logoColor=white)
![Swift 5.9](https://img.shields.io/badge/Swift-5.9-F05138?logo=swift&logoColor=white)
![No dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

<img src="docs/images/hero.svg?v=2" alt="Two monitors: the left one with the Dock on the left, the right one with space reserved for the Dock at the bottom" width="100%">

</div>

---

## Contents

- [Why](#why)
- [Features](#features)
- [Install](#install)
- [Usage](#usage)
- [Keyboard shortcuts](#keyboard-shortcuts)
- [How it works](#how-it-works)
- [Architecture](#architecture)
- [Development](#development)
- [FAQ](#faq)
- [License](#license)

## Why

macOS gives you **one** Dock position for **all** of your displays. If you want the Dock on the left of your main monitor but at the bottom of your laptop screen, macOS has no setting for that. And whenever the Dock jumps to another screen, it covers windows that were sized for a screen without a Dock.

DualDock fixes both problems. It also has built-in window snapping, so you don't need a separate window manager.

## Features

### 🖥️ Dock position per monitor

<img src="docs/images/per-display-dock.svg?v=2" alt="The Dock moves to the left on monitor 1 and to the bottom on monitor 2" width="100%">

- Choose **Left**, **Bottom**, **Right** or **Don't Change** for each display.
- The Dock follows your **mouse pointer** or your **focused window** (you pick which).
- The Dock moves **live** through System Events, without restarting it and without a flicker.
- **No jumping:** DualDock waits ~0.3 s before moving the Dock, so brushing past a screen edge doesn't move it. It also never moves while you're dragging something.
- Displays are recognized by their **hardware UUID**, so your settings survive reconnects and reboots.

### 🪟 Rectangle-style window snapping

<img src="docs/images/snap-zones.svg?v=2" alt="Snap areas: edges for halves, top for maximize, corners for quarters, bottom for thirds" width="100%">

- **Drag to snap:** drag a window to an edge or corner. A preview shows where it will land, and it snaps when you let go.
- **Unsnap by dragging:** drag a snapped window away and it returns to its original size, staying under your pointer.
- **19 layouts** with the same shortcuts as Rectangle: halves, quarters, thirds, two-thirds, maximize, maximize height, center, restore, and next/previous display. See [Keyboard shortcuts](#keyboard-shortcuts).
- Thirds follow the long side of the display: columns on landscape screens, rows on portrait screens.

### 🚫 The Dock never covers your windows

<img src="docs/images/dock-guard.svg?v=2" alt="Without DualDock the Dock covers the window; with DualDock the window stops above the Dock" width="100%">

- Each display's Dock edge is **kept free, even while the Dock is on another monitor**. When you switch screens, the Dock appears in empty space instead of on top of your windows.
- This applies to **every** window, not just ones DualDock snapped. That includes windows you maximized yourself and windows apps sized on their own.
- Large windows shrink to fit. Small windows slide out of the way instead.
- The Dock's size is **measured live**, so changes to Dock size or auto-hide are picked up automatically.
- DualDock doesn't touch **full-screen windows**, **minimized windows**, or windows you **pushed partly off-screen on purpose**.

### 📐 Auto-resize across monitors

- Move a window to another display, by shortcut (`⌃⌥⌘ ←/→`) or by dragging, and it **scales to that display's size**.
- A maximized window stays maximized on the new display.

### ⚙️ Everything from the menu bar

<img src="docs/images/menu.svg?v=2" alt="DualDock's menu: per-display Dock settings, feature toggles, window snapping, launch at login" width="560">

Every feature can be turned on or off from the menu. DualDock has no settings window and no Dock icon.

## Install

**Requirements:** macOS 13 Ventura or later, plus the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/FabianSanchezD/DualDock.git
cd DualDock
./build.sh --install   # builds, copies to /Applications and launches
```

`./build.sh` alone builds `build/DualDock.app` without installing it.

### Permissions

On first use, DualDock asks for two permissions:

| Permission | Used for |
|---|---|
| **Accessibility** | Reading, moving and resizing windows: snapping, auto-resize, keeping windows clear of the Dock, and "Focused Window" mode |
| **Automation → System Events** | Moving the Dock live. Without it, DualDock falls back to `defaults write` + `killall Dock`, which works but makes the Dock flash |

> [!TIP]
> `build.sh` signs the app with your **Apple Development** certificate if you have one, so macOS keeps the Accessibility permission across rebuilds. Without a certificate the app is ad-hoc signed. In that case, after each rebuild, remove DualDock from **System Settings → Privacy & Security → Accessibility** and add it again.

## Usage

1. Click the DualDock icon in the menu bar.
2. Under **Dock position per display**, choose an edge for each monitor.
3. Optionally:
   - Set **Dock Follows** to **Mouse Pointer** (default) or **Focused Window**.
   - Turn on **Launch at Login**.

> [!IMPORTANT]
> If you use Rectangle, quit it. Both apps use the same shortcuts and both snap windows at the screen edges.

## Keyboard shortcuts

| Action | Shortcut |
|---|---|
| Left / Right half | `⌃⌥ ←` / `⌃⌥ →` |
| Top / Bottom half | `⌃⌥ ↑` / `⌃⌥ ↓` |
| Top-left / Top-right quarter | `⌃⌥ U` / `⌃⌥ I` |
| Bottom-left / Bottom-right quarter | `⌃⌥ J` / `⌃⌥ K` |
| First / Center / Last third | `⌃⌥ D` / `⌃⌥ F` / `⌃⌥ G` |
| First / Last two-thirds | `⌃⌥ E` / `⌃⌥ T` |
| Maximize | `⌃⌥ ↩` |
| Maximize height | `⌃⌥⇧ ↑` |
| Center | `⌃⌥ C` |
| Restore original size | `⌃⌥ ⌫` |
| Next / Previous display (auto-resized) | `⌃⌥⌘ →` / `⌃⌥⌘ ←` |

## How it works

macOS has only **one** Dock with **one** global position, so true per-monitor Docks aren't possible. DualDock watches which display you're using and changes the Dock's position as you move between them.

macOS still decides which monitor the Dock appears on:

- **Left / Right:** the Dock goes on the **outermost** left or right edge of your whole display arrangement. Use **Left** for your leftmost monitor and **Right** for your rightmost.
- **Bottom:** the Dock appears on the display where you last pushed the pointer to the bottom edge. Your **main display** is the most reliable choice for **Bottom**.

Edge snapping only works on the outer edges of your display arrangement. Where two monitors touch, the pointer crosses to the other screen instead of stopping at the edge, just like in Rectangle.

| Piece | How |
|---|---|
| Moving the Dock | System Events `dock preferences` → `screen edge` |
| Reading/moving windows | Accessibility API (`AXUIElement`) |
| Global shortcuts | Carbon `RegisterEventHotKey` (needs no extra permission) |
| Drag-to-snap | Global mouse monitors + a floating, click-through preview panel |
| Measuring the Dock | The difference between `NSScreen.frame` and `visibleFrame` |
| Scheduling | One 150 ms timer, simpler and sturdier than per-app observers |

## Architecture

DualDock is a Swift package with two targets. **`DualDockCore`** holds all the geometry as pure functions with no AppKit, so it's fully unit-tested. **`DualDock`** is the menu bar app that connects that logic to macOS.

```mermaid
flowchart LR
    subgraph App["DualDock (menu bar app)"]
        AD[AppDelegate<br/><sub>wiring + timer</sub>]
        SM[StatusMenu]
        DS[DockSwitcher] --> DC[DockController<br/><sub>System Events</sub>]
        WM[WindowManager<br/><sub>snap / restore</sub>]
        DSn[DragSnapper] --> SP[SnapPreview]
        AR[AutoResizer]
        DG[DockGuard]
        HK[HotKeys]
        AX[(Accessibility<br/>AX)]
    end
    subgraph Core["DualDockCore (pure, tested)"]
        L[Layout]
        SZ[SnapZones]
        DR[DockReservation]
    end
    AD --> DS & WM & AR & DG & DSn & HK & SM
    WM & AR --> L
    DSn --> SZ
    DG --> DR
    WM & AR & DG & DSn --> AX
```

```
Sources/
├── DualDockCore/            Pure geometry: no AppKit, unit-tested
│   ├── DockEdge.swift         left / bottom / right
│   ├── DockReservation.swift  Dock strip math: measure, reserve, fit windows out of it
│   ├── Layout.swift           halves, quarters, thirds, scaling between displays
│   ├── SnapZones.swift        which screen area maps to which layout
│   └── WindowAction.swift     every layout DualDock can apply
└── DualDock/                The menu bar app
    ├── App/                   AppDelegate (wiring), StatusMenu
    ├── Dock/                  DockController, DockSwitcher, DockMetrics
    ├── Windows/               WindowManager, AutoResizer, DockGuard, DragSnapper, SnapPreview, AX
    ├── Input/                 HotKeys, Shortcuts
    ├── Settings/              Settings (UserDefaults)
    └── System/                Permissions, LoginItem, ScreenGeometry
Tests/DualDockCoreTests/     Swift Testing suites for the core
Support/Info.plist           App bundle metadata
scripts/make_images.py       Generates the README illustrations
```

## Development

```sh
swift build          # debug build
swift test           # run the DualDockCore test suites
./build.sh           # release .app bundle in build/
python3 scripts/make_images.py   # regenerate docs/images/*.svg
```

Every push runs CI, which builds the app and runs the tests on macOS.

## FAQ

<details>
<summary><b>Can I have two Docks visible at the same time?</b></summary>

No. macOS has a single Dock process with one position. DualDock moves that one Dock to the right edge for the display you're using.
</details>

<details>
<summary><b>The Dock goes to the wrong monitor when set to Left/Right.</b></summary>

macOS always puts a left or right Dock on the outermost edge of the whole display arrangement. Use Left for the leftmost monitor and Right for the rightmost, or rearrange displays in System Settings → Displays.
</details>

<details>
<summary><b>Snapping or resizing stopped working after I rebuilt the app.</b></summary>

macOS ties the Accessibility permission to the app's code signature. Remove DualDock from System Settings → Privacy & Security → Accessibility and add it again. If you have an Apple Development certificate, `build.sh` uses it, and this won't happen again.
</details>

<details>
<summary><b>An app's window keeps getting resized.</b></summary>

DualDock only adjusts windows that reach into a Dock strip, and it gives up on a window for 5 s if the app refuses the new size. To turn the feature off, uncheck **Never Let the Dock Cover Windows** in the menu.
</details>

<details>
<summary><b>Does it work with a single monitor?</b></summary>

Yes. Window snapping, the shortcuts and keeping windows out from under the Dock all work on one display. Switching the Dock position only applies once a second display is connected.
</details>

## License

[MIT](LICENSE). Window snapping is inspired by [Rectangle](https://github.com/rxhanson/Rectangle). DualDock is an independent project and isn't affiliated with Rectangle.
