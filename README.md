# DualDock

**A different Dock position for each monitor, plus Rectangle-style window snapping, in one small macOS menu bar app.**

Put the Dock on the **left** of one monitor and at the **bottom** of the other. DualDock moves the Dock as you go from screen to screen. It also snaps and resizes windows like [Rectangle](https://rectangleapp.com), and it keeps windows from being covered by the Dock, including on a monitor the Dock hasn't moved to yet.

- One Swift file, no dependencies, no Xcode project
- Runs in the menu bar and doesn't appear in the Dock
- macOS 13 Ventura or later, on Apple Silicon or Intel

---

## Features

### 🖥️ Dock position per monitor
- Choose **Left**, **Bottom**, **Right** or **Don't Change** for each display.
- The Dock follows your **mouse pointer** or your **focused window** (you pick which).
- The Dock moves live through System Events, so it doesn't restart or flicker.
- DualDock waits briefly before moving the Dock, so brushing past a screen edge doesn't make it jump. It also never moves while you're dragging something.
- Displays are recognized by their hardware UUID, so your settings survive reconnects and reboots.

### 🪟 Window snapping (Rectangle features, built in)
- **Drag to snap:** drag a window to a screen edge. A preview shows where it will land.

  | Drag to | Result |
  |---|---|
  | Left / right edge | Left / right half |
  | Top edge | Maximize |
  | Corners | Quarters |
  | Bottom edge (left, middle, right) | First, center or last third |

- **Unsnap by dragging:** drag a snapped window away and it returns to its original size.
- **Keyboard shortcuts:** the same as Rectangle's defaults.

  | Action | Shortcut |
  |---|---|
  | Left / Right / Top / Bottom half | `⌃⌥ ←` `⌃⌥ →` `⌃⌥ ↑` `⌃⌥ ↓` |
  | Top-left / Top-right / Bottom-left / Bottom-right quarter | `⌃⌥ U` `⌃⌥ I` `⌃⌥ J` `⌃⌥ K` |
  | First / Center / Last third | `⌃⌥ D` `⌃⌥ F` `⌃⌥ G` |
  | First / Last two-thirds | `⌃⌥ E` `⌃⌥ T` |
  | Maximize | `⌃⌥ ↩` |
  | Maximize height | `⌃⌥⇧ ↑` |
  | Center | `⌃⌥ C` |
  | Restore original size | `⌃⌥ ⌫` |
  | Move to next / previous display | `⌃⌥⌘ →` `⌃⌥⌘ ←` |

### 📐 Auto-resize across monitors
- When you move a window to another display, by shortcut or by dragging, it scales to that display's size.
- A maximized window stays maximized on the new display.

### 🚫 The Dock never covers windows
- Each monitor's Dock edge is kept clear, **even when the Dock is currently on a different monitor**. When you switch screens and the Dock appears, it lands in empty space instead of on top of your windows.
- This applies to every window, not just ones DualDock snapped. That includes windows you maximized yourself and windows apps sized on their own.
- The Dock's size is measured live, so changes to Dock size or auto-hide are picked up automatically.
- DualDock doesn't touch full-screen windows, minimized windows, or windows you pushed partly off-screen on purpose.

---

## Install

Requires the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/FabianSanchezD/DualDock.git
cd DualDock
./build.sh --install   # builds, copies to /Applications, launches
```

`./build.sh` alone builds `build/DualDock.app` without installing it.

### Permissions

DualDock asks for two permissions on first use:

| Permission | Why |
|---|---|
| **Accessibility** | Snapping, resizing and moving windows, and reading the focused window |
| **Automation → System Events** | Moving the Dock live. Without it, DualDock falls back to `defaults write` + `killall Dock`, which works but makes the Dock flash |

> **Tip:** `build.sh` signs the app with your Apple Development certificate if you have one, so macOS keeps the Accessibility permission across rebuilds. Without a certificate the app is ad-hoc signed. In that case, after each rebuild, remove DualDock from **System Settings → Privacy & Security → Accessibility** and add it again.

## Usage

1. Click the DualDock icon in the menu bar.
2. Under **Dock position per display**, set an edge for each monitor.
3. Optionally choose what the Dock follows (**Mouse Pointer** or **Focused Window**) and turn on **Launch at Login**.

Every feature can be turned on or off from the menu.

> If you also use Rectangle, quit it. Both apps use the same shortcuts and both snap windows at the screen edges.

## How it works

macOS has only **one** Dock with **one** global position, so true per-monitor Docks aren't possible. DualDock watches which display you're using and changes the Dock's position as you move between them.

macOS still decides which monitor the Dock appears on:
- **Left / Right:** the Dock goes on the outermost left or right edge of your whole display arrangement. Use **Left** for your leftmost monitor and **Right** for your rightmost.
- **Bottom:** the Dock appears on the display where you last pushed the pointer to the bottom edge. Your main display is the most reliable choice for **Bottom**.

Edge snapping only works on the outer edges of your display arrangement. Where two monitors touch, the pointer crosses to the other screen instead of stopping at the edge.

### Under the hood
- **Dock:** System Events `dock preferences` sets the Dock's screen edge.
- **Windows:** the Accessibility API (`AXUIElement`) reads and changes window frames.
- **Shortcuts:** Carbon `RegisterEventHotKey`, which needs no extra permission.
- **Drag to snap:** global mouse event monitors plus a floating preview panel.
- **Polling:** a light 150 ms timer, simpler and sturdier than per-app observers.

## Project layout

```
Sources/main.swift   # the whole app
build.sh             # compiles, bundles, signs (and optionally installs) DualDock.app
```

## License

[MIT](LICENSE)
