#!/usr/bin/env python3
"""Generates the README illustrations in docs/images/ (SVG). Run: python3 scripts/make_images.py"""
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "docs", "images")
FONT = "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', Helvetica, Arial, sans-serif"
APP_COLORS = ["#0A84FF", "#30D158", "#FF9F0A", "#FF375F", "#BF5AF2", "#64D2FF", "#FFD60A", "#FF453A"]
ACCENT = "#0A84FF"


def defs():
    return f"""
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#0d1117"/><stop offset="1" stop-color="#161b2e"/>
    </linearGradient>
    <linearGradient id="wall" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#3a4fd8"/><stop offset="0.55" stop-color="#7b3fd1"/><stop offset="1" stop-color="#d1488f"/>
    </linearGradient>
    <linearGradient id="wall2" x1="1" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#1e8a9e"/><stop offset="0.6" stop-color="#2f5bd6"/><stop offset="1" stop-color="#5b3cc4"/>
    </linearGradient>
    <filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">
      <feDropShadow dx="0" dy="6" stdDeviation="8" flood-color="#000" flood-opacity="0.45"/>
    </filter>
    <pattern id="hatch" width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
      <rect width="8" height="8" fill="#FFD60A" fill-opacity="0.10"/>
      <line x1="0" y1="0" x2="0" y2="8" stroke="#FFD60A" stroke-opacity="0.55" stroke-width="3"/>
    </pattern>
  </defs>"""


def svg(w, h, body, bg=True):
    back = f'<rect width="{w}" height="{h}" rx="18" fill="url(#bg)"/>' if bg else ""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" '
            f'font-family="{FONT}">{defs()}\n  {back}\n{body}\n</svg>\n')


def text(x, y, s, size=16, fill="#e6edf3", weight=500, anchor="start", opacity=1):
    return (f'<text x="{x}" y="{y}" font-size="{size}" fill="{fill}" font-weight="{weight}" '
            f'text-anchor="{anchor}" fill-opacity="{opacity}">{s}</text>')


def monitor(x, y, w, h, wall="url(#wall)", stand=True):
    """Monitor with bezel + menu bar. Returns (svg, screen rect)."""
    b = 10
    out = [f'<g filter="url(#shadow)">']
    if stand:
        out.append(f'<rect x="{x + w/2 - 28}" y="{y + h}" width="56" height="34" fill="#3b4256"/>')
        out.append(f'<rect x="{x + w/2 - 70}" y="{y + h + 30}" width="140" height="9" rx="4" fill="#4a5168"/>')
    out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="14" fill="#1f2433" stroke="#3b4256" stroke-width="2"/>')
    sx, sy, sw, sh = x + b, y + b, w - 2 * b, h - 2 * b
    out.append(f'<rect x="{sx}" y="{sy}" width="{sw}" height="{sh}" rx="6" fill="{wall}"/>')
    out.append(f'<rect x="{sx}" y="{sy}" width="{sw}" height="14" rx="6" fill="#000" fill-opacity="0.28"/>')
    out.append(f'<rect x="{sx}" y="{sy + 8}" width="{sw}" height="6" fill="#000" fill-opacity="0.28"/>')
    out.append(f'<circle cx="{sx + 12}" cy="{sy + 7}" r="3" fill="#fff" fill-opacity="0.85"/>')
    for i, wd in enumerate([22, 18, 26, 16]):
        out.append(f'<rect x="{sx + 24 + i * 32}" y="{sy + 5}" width="{wd}" height="4" rx="2" fill="#fff" fill-opacity="0.55"/>')
    out.append("</g>")
    return "\n  ".join(out), (sx, sy + 14, sw, sh - 14)


def dock(edge, screen, n=7, icon=18, pad=6, ghost=False):
    """Dock on a screen edge. ghost=True draws a dashed outline (where the Dock will appear)."""
    sx, sy, sw, sh = screen
    length = n * icon + (n + 1) * pad
    thick = icon + 2 * pad
    if edge == "bottom":
        dx, dy, dw, dh = sx + (sw - length) / 2, sy + sh - thick - 5, length, thick
    elif edge == "left":
        dx, dy, dw, dh = sx + 5, sy + (sh - length) / 2, thick, length
    else:
        dx, dy, dw, dh = sx + sw - thick - 5, sy + (sh - length) / 2, thick, length
    if ghost:
        return (f'<rect x="{dx}" y="{dy}" width="{dw}" height="{dh}" rx="9" fill="#fff" fill-opacity="0.06" '
                f'stroke="#fff" stroke-opacity="0.7" stroke-width="1.6" stroke-dasharray="5 4"/>')
    out = [f'<rect x="{dx}" y="{dy}" width="{dw}" height="{dh}" rx="9" fill="#fff" fill-opacity="0.22" '
           f'stroke="#fff" stroke-opacity="0.35"/>']
    for i in range(n):
        c = APP_COLORS[i % len(APP_COLORS)]
        if edge == "bottom":
            ix, iy = dx + pad + i * (icon + pad), dy + pad
        else:
            ix, iy = dx + pad, dy + pad + i * (icon + pad)
        out.append(f'<rect x="{ix}" y="{iy}" width="{icon}" height="{icon}" rx="5" fill="{c}"/>')
    return "\n  ".join(out)


def window(x, y, w, h, title="", fill="#f5f6f8", opacity=1, stroke=None):
    s = f' stroke="{stroke}" stroke-width="2"' if stroke else ""
    out = [f'<g opacity="{opacity}">',
           f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="8" fill="{fill}"{s}/>',
           f'<rect x="{x}" y="{y}" width="{w}" height="18" rx="8" fill="#e3e5ea"/>',
           f'<rect x="{x}" y="{y + 10}" width="{w}" height="8" fill="#e3e5ea"/>']
    for i, c in enumerate(["#ff5f57", "#febc2e", "#28c840"]):
        out.append(f'<circle cx="{x + 11 + i * 12}" cy="{y + 9}" r="3.6" fill="{c}"/>')
    if title:
        out.append(f'<text x="{x + w/2}" y="{y + 13}" font-size="9" fill="#555" text-anchor="middle" font-weight="600">{title}</text>')
    for i in range(min(5, int((h - 30) / 16))):
        out.append(f'<rect x="{x + 12}" y="{y + 30 + i * 16}" width="{(w - 24) * (0.9 - 0.12 * (i % 3))}" height="6" rx="3" fill="#c9ced8"/>')
    out.append("</g>")
    return "\n  ".join(out)


def cursor(x, y, scale=1.0):
    return (f'<path transform="translate({x},{y}) scale({scale})" d="M0 0 L0 22 L6 16 L10 26 L14 24 L10 15 L18 15 Z" '
            f'fill="#fff" stroke="#000" stroke-width="1.4" stroke-linejoin="round"/>')


def pill(x, y, s, color=ACCENT, size=13):
    w = len(s) * size * 0.58 + 22
    return (f'<rect x="{x - w/2}" y="{y - size - 4}" width="{w}" height="{size + 12}" rx="{(size + 12)/2}" fill="{color}"/>'
            + text(x, y + 1, s, size, "#fff", 600, "middle"))


# ── 1. Hero ──────────────────────────────────────────────────────────────────────────────────────
def hero():
    W, H = 1200, 520
    b = []
    b.append(text(W / 2, 74, "DualDock", 46, "#fff", 800, "middle"))
    b.append(text(W / 2, 108, "A Dock position for every monitor · Rectangle-style snapping · the Dock never covers your windows",
                  17, "#9da7b8", 500, "middle"))
    m1, s1 = monitor(150, 150, 420, 270)
    m2, s2 = monitor(630, 150, 420, 270, "url(#wall2)")
    b += [m1, m2]
    # monitor 1: dock on the left (active), two windows tiled leftover area
    sx, sy, sw, sh = s1
    b.append(window(sx + 48, sy + 12, (sw - 60) / 2 - 4, sh - 24, "Editor"))
    b.append(window(sx + 48 + (sw - 60) / 2 + 4, sy + 12, (sw - 60) / 2 - 4, sh - 24, "Browser"))
    b.append(dock("left", s1))
    # monitor 2: dock will be at the bottom (ghost), maximized window stops above it
    sx, sy, sw, sh = s2
    b.append(f'<rect x="{sx}" y="{sy + sh - 40}" width="{sw}" height="40" fill="url(#hatch)"/>')
    b.append(window(sx + 8, sy + 8, sw - 16, sh - 52, "Terminal"))
    b.append(dock("bottom", s2, ghost=True))
    b.append(cursor(sx + 140, sy + 120))
    b.append(pill(360, 492, "Monitor 1 · Dock on the Left"))
    b.append(pill(840, 492, "Monitor 2 · Dock at the Bottom", "#5e5ce6"))
    return svg(W, H, "\n  ".join(b))


# ── 2. Per-display Dock ──────────────────────────────────────────────────────────────────────────
def per_display():
    W, H = 1200, 600
    b = [text(W / 2, 52, "The Dock follows you from monitor to monitor", 26, "#fff", 700, "middle")]
    rows = [("1", "Pointer on Monitor 1", "left", True), ("2", "Pointer on Monitor 2", "bottom", False)]
    for r, (num, label, edge, on_first) in enumerate(rows):
        y = 100 + r * 250
        m1, s1 = monitor(250, y, 300, 180, stand=False)
        m2, s2 = monitor(580, y, 300, 180, "url(#wall2)", stand=False)
        b += [m1, m2]
        target = s1 if on_first else s2
        b.append(dock(edge, target, n=6, icon=14, pad=5))
        tx, ty, tw, th = target
        b.append(cursor(tx + tw / 2, ty + th / 2 - 20))
        b.append(f'<circle cx="150" cy="{y + 90}" r="26" fill="{ACCENT if on_first else "#5e5ce6"}"/>')
        b.append(text(150, y + 99, num, 24, "#fff", 800, "middle"))
        b.append(text(930, y + 80, label, 18, "#e6edf3", 700))
        b.append(text(930, y + 108, f"→ Dock moves to the {edge}", 16, "#9da7b8", 500))
        b.append(text(930, y + 132, "instantly, no Dock restart", 14, "#6e7891", 500))
    b.append(text(W / 2, 580, "Set it per display from the menu bar · follows the mouse pointer or the focused window",
                  14, "#6e7891", 500, "middle"))
    return svg(W, H, "\n  ".join(b))


# ── 3. Snap zones ────────────────────────────────────────────────────────────────────────────────
def snap_zones():
    W, H = 1200, 640
    b = [text(W / 2, 52, "Drag a window to an edge or corner to snap it", 26, "#fff", 700, "middle")]
    m, s = monitor(300, 90, 600, 400)
    b.append(m)
    sx, sy, sw, sh = s
    c = 70  # corner band
    z = 'fill="{0}" fill-opacity="0.30" stroke="{0}" stroke-opacity="0.9" stroke-width="1.5"'
    # edges
    b.append(f'<rect x="{sx}" y="{sy + c}" width="16" height="{sh - 2*c}" {z.format("#0A84FF")}/>')
    b.append(f'<rect x="{sx + sw - 16}" y="{sy + c}" width="16" height="{sh - 2*c}" {z.format("#0A84FF")}/>')
    b.append(f'<rect x="{sx + c}" y="{sy}" width="{sw - 2*c}" height="16" {z.format("#30D158")}/>')
    third = sw / 3
    for i, col in enumerate(["#FF9F0A", "#FFD60A", "#FF9F0A"]):
        x0 = max(sx + c, sx + i * third) if i == 0 else sx + i * third
        x1 = min(sx + sw - c, sx + (i + 1) * third) if i == 2 else sx + (i + 1) * third
        b.append(f'<rect x="{x0}" y="{sy + sh - 16}" width="{x1 - x0}" height="16" {z.format(col)}/>')
    for (cx, cy) in [(sx, sy), (sx + sw - c, sy), (sx, sy + sh - c), (sx + sw - c, sy + sh - c)]:
        b.append(f'<rect x="{cx}" y="{cy}" width="{c}" height="{c}" rx="4" {z.format("#BF5AF2")}/>')
    # snap preview: left half
    b.append(f'<rect x="{sx + 22}" y="{sy + 22}" width="{sw/2 - 30}" height="{sh - 44}" rx="10" fill="{ACCENT}" '
             f'fill-opacity="0.22" stroke="{ACCENT}" stroke-width="2.5"/>')
    b.append(window(sx + 50, sy + 110, 200, 130, "Notes", opacity=0.92))
    b.append(cursor(sx + 4, sy + sh / 2))
    b.append(text(sx + sw / 2 + 50, sy + 160, "Preview shows where", 15, "#fff", 600))
    b.append(text(sx + sw / 2 + 50, sy + 180, "the window will land", 15, "#fff", 600))
    # legend
    legend = [("#0A84FF", "Left / right edge", "Left / right half"),
              ("#30D158", "Top edge", "Maximize"),
              ("#BF5AF2", "Corners", "Quarters"),
              ("#FF9F0A", "Bottom edge", "Left · center · right third")]
    for i, (col, where, what) in enumerate(legend):
        x = 90 + i * 270
        b.append(f'<rect x="{x}" y="560" width="18" height="18" rx="4" fill="{col}" fill-opacity="0.5" stroke="{col}"/>')
        b.append(text(x + 28, 574, where, 15, "#e6edf3", 700))
        b.append(text(x + 28, 596, what, 14, "#9da7b8", 500))
    return svg(W, H, "\n  ".join(b))


# ── 4. Dock guard (before / after) ───────────────────────────────────────────────────────────────
def dock_guard():
    W, H = 1200, 560
    b = [text(W / 2, 52, "The Dock never covers your windows", 26, "#fff", 700, "middle")]
    panels = [(110, "Without DualDock", False), (650, "With DualDock", True)]
    for x, title, fixed in panels:
        m, s = monitor(x, 110, 440, 290)
        b.append(m)
        sx, sy, sw, sh = s
        strip = 40
        if fixed:
            b.append(f'<rect x="{sx}" y="{sy + sh - strip}" width="{sw}" height="{strip}" fill="url(#hatch)"/>')
            b.append(window(sx + 6, sy + 6, sw - 12, sh - strip - 10, "Your App"))
            b.append(dock("bottom", s, n=9))
            b.append(text(x + 220, 470, "✓", 30, "#30D158", 800, "middle"))
        else:
            b.append(window(sx + 6, sy + 6, sw - 12, sh - 12, "Your App"))
            b.append(dock("bottom", s, n=9))
            dx = sx + (sw - (9 * 18 + 10 * 6)) / 2
            b.append(f'<rect x="{dx - 6}" y="{sy + sh - 40}" width="{9*18 + 10*6 + 12}" height="38" rx="10" fill="none" '
                     f'stroke="#FF453A" stroke-width="3"/>')
            b.append(text(x + 220, 470, "✗", 30, "#FF453A", 800, "middle"))
        b.append(text(x + 220, 505, title, 18, "#e6edf3", 700, "middle"))
    b.append(text(330, 535, "Window ends up behind the Dock", 14, "#9da7b8", 500, "middle"))
    b.append(text(870, 535, "Space for the Dock is kept free, even before the Dock arrives", 14, "#9da7b8", 500, "middle"))
    return svg(W, H, "\n  ".join(b))


# ── 5. Menu mockup ───────────────────────────────────────────────────────────────────────────────
def menu():
    W, H = 820, 400
    b = []
    # menu bar strip
    b.append(f'<rect x="0" y="0" width="{W}" height="34" fill="#1c1f2a"/>')
    b.append(text(W - 24, 22, "Sun 10:40", 14, "#e6edf3", 600, "end"))
    ix = W - 470
    b.append(f'<rect x="{ix - 10}" y="4" width="32" height="26" rx="6" fill="#fff" fill-opacity="0.18"/>')
    b.append(f'<rect x="{ix - 2}" y="10" width="16" height="13" rx="2.5" fill="none" stroke="#fff" stroke-width="1.6"/>'
             f'<rect x="{ix + 1}" y="18" width="10" height="3" rx="1" fill="#fff"/>')
    # menu panel
    mx, my, mw = ix - 20, 40, 440
    items = [
        ("dis", "Dock: Left"), ("sep",),
        ("chk", "Per-display Dock Enabled"), ("sub", "Dock Follows"), ("sep",),
        ("dis", "Dock position per display"),
        ("sub", "1. Built-in Retina Display (main)  —  Bottom"),
        ("sub", "2. External Display  —  Left"), ("sep",),
        ("chk", "Auto-resize Windows Moved to Another Display"),
        ("chk", "Snap Windows by Dragging to Screen Edges"),
        ("chk", "Never Let the Dock Cover Windows"),
        ("sub", "Window Snapping"), ("sep",),
        ("chk", "Launch at Login"), ("key", "Quit DualDock", "⌘Q"),
    ]
    rows = []
    y = my + 10
    for it in items:
        if it[0] == "sep":
            rows.append(f'<line x1="{mx + 12}" x2="{mx + mw - 12}" y1="{y + 5}" y2="{y + 5}" stroke="#fff" stroke-opacity="0.12"/>')
            y += 11
            continue
        kind, label = it[0], it[1]
        if label.startswith("2. External"):
            rows.append(f'<rect x="{mx + 6}" y="{y}" width="{mw - 12}" height="24" rx="5" fill="{ACCENT}"/>')
        color = "#7d8597" if kind == "dis" else "#f0f3f6"
        if kind == "chk":
            rows.append(text(mx + 16, y + 17, "✓", 13, "#f0f3f6", 700))
        rows.append(text(mx + 34, y + 17, label, 13.5, color, 500))
        if kind == "sub":
            rows.append(text(mx + mw - 18, y + 17, "›", 16, "#f0f3f6", 600, "end"))
        if kind == "key":
            rows.append(text(mx + mw - 18, y + 17, it[2], 13, "#9da7b8", 500, "end"))
        y += 24
    mh = y - my + 8
    b.append(f'<rect x="{mx}" y="{my}" width="{mw}" height="{mh}" rx="10" fill="#2a2d38" fill-opacity="0.97" '
             f'stroke="#fff" stroke-opacity="0.12" filter="url(#shadow)"/>')
    b += rows
    # submenu for the highlighted display
    sy = my + 10 + 24 + 11 + 24 * 2 + 11 + 24 * 2
    smx = mx - 160
    sub = [("Left", True), ("Bottom", False), ("Right", False), ("sep", None), ("Don't Change", False)]
    sh = 24 * 4 + 11 + 16
    b.append(f'<rect x="{smx}" y="{sy - 6}" width="150" height="{sh}" rx="10" fill="#2a2d38" fill-opacity="0.97" '
             f'stroke="#fff" stroke-opacity="0.12" filter="url(#shadow)"/>')
    yy = sy + 2
    for label, checked in sub:
        if label == "sep":
            b.append(f'<line x1="{smx + 10}" x2="{smx + 140}" y1="{yy + 5}" y2="{yy + 5}" stroke="#fff" stroke-opacity="0.12"/>')
            yy += 11
            continue
        if checked:
            b.append(text(smx + 14, yy + 17, "✓", 13, "#f0f3f6", 700))
        b.append(text(smx + 32, yy + 17, label, 13.5, "#f0f3f6", 500))
        yy += 24
    return svg(W, max(H, my + mh + 30), "\n  ".join(b))


# ── 6. Logo ──────────────────────────────────────────────────────────────────────────────────────
def logo():
    s = 256
    b = [f'<rect width="{s}" height="{s}" rx="56" fill="url(#bg)"/>',
         f'<rect x="22" y="58" width="100" height="74" rx="10" fill="url(#wall)" stroke="#fff" stroke-opacity="0.3" stroke-width="3"/>',
         f'<rect x="134" y="58" width="100" height="74" rx="10" fill="url(#wall2)" stroke="#fff" stroke-opacity="0.3" stroke-width="3"/>',
         f'<rect x="30" y="68" width="14" height="54" rx="4" fill="#fff" fill-opacity="0.85"/>',
         f'<rect x="156" y="116" width="56" height="10" rx="4" fill="#fff" fill-opacity="0.85"/>',
         text(s / 2, 200, "DualDock", 34, "#fff", 800, "middle")]
    return svg(s, s, "\n  ".join(b), bg=False)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in [("hero", hero), ("per-display-dock", per_display), ("snap-zones", snap_zones),
                     ("dock-guard", dock_guard), ("menu", menu), ("logo", logo)]:
        with open(os.path.join(OUT, f"{name}.svg"), "w") as f:
            f.write(fn())
        print("wrote", name)
