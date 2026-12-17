"""Builds a small pixel widget atlas (panels, rows, bars, toggles, slots) for TZ_GUI."""
from __future__ import annotations
import json
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
OUT = DIST / "widgets"
OUT.mkdir(exist_ok=True)

INK = "#150e24"
DARK = "#1e2a38"
ROW = "#2c3c4e"
METAL_T = "#8fa8c0"
METAL_B = "#3b4d63"
LINE = "#0b1118"
WHITE = "#f0f4f8"
GOLD = "#ffc107"
GREEN = "#43a047"
BLUE = "#1565c0"
ORANGE = "#ffa000"
RED = "#c62828"


def C(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def px(img, x, y, col):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), C(col))


def rect(img, x0, y0, x1, y1, col):
    ImageDraw.Draw(img).rectangle([x0, y0, x1, y1], fill=C(col))


def frame(w, h, fill, border_top, border_bottom, ink=INK, snow=False):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # ink outline 1px with cut corners
    for y in range(h):
        for x in range(w):
            edge = x in (0, w - 1) or y in (0, h - 1)
            cut = (x == 0 or x == w - 1) and (y == 0 or y == h - 1)
            if edge and not cut:
                img.putpixel((x, y), C(ink))
    # fill interior
    rect(img, 2, 2, w - 3, h - 3, fill)
    # metal trim top/bottom inside ink
    rect(img, 2, 1, w - 3, 1, border_top)
    rect(img, 2, h - 2, w - 3, h - 2, border_bottom)
    # inner seam
    rect(img, 2, 2, w - 3, 2, LINE)
    rect(img, 2, h - 3, w - 3, h - 3, LINE)
    rect(img, 2, 3, 2, h - 4, LINE)
    rect(img, w - 3, 3, w - 3, h - 4, LINE)
    # top highlight
    rect(img, 3, 3, w - 4, 3, border_top)
    if snow:
        for x, y in [(3, 4), (4, 4), (5, 4), (4, 3), (5, 3), (6, 3), (3, 5), (w - 4, 4), (w - 5, 4), (w - 6, 4), (w - 5, 3), (w - 6, 3), (w - 7, 3), (w - 4, 5)]:
            px(img, x, y, "#fffdf8")
            px(img, x, y + 1, "#9cc4ea") if y in (3, 4) else None
    return img


def bar_fill(w, h, col, light):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rect(img, 0, 0, w - 1, h - 1, INK)
    rect(img, 1, 1, w - 2, h - 2, col)
    rect(img, 1, 1, w - 2, 1, light)
    rect(img, 1, h - 2, w - 2, h - 2, col)
    return img


def toggle(on):
    w, h = 48, 24
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    body_on, body_off = GREEN, DARK
    col = body_on if on else body_off
    rect(img, 2, 5, w - 3, h - 6, INK)
    rect(img, 1, 7, w - 2, h - 8, INK)
    rect(img, 0, 8, w - 1, h - 9, INK)
    # fill
    rect(img, 2, 6, w - 3, h - 7, col)
    light = "#7ed087" if on else "#455a72"
    rect(img, 2, 6, w - 3, 6, light)
    # knob
    kx = 30 if on else 6
    rect(img, kx - 1, 3, kx + 15, 20, INK)
    rect(img, kx, 4, kx + 14, 19, WHITE)
    rect(img, kx + 2, 5, kx + 12, 5, "#ffffff")
    rect(img, kx, 18, kx + 14, 19, METAL_B)
    return img


def checkbox(on):
    w = h = 20
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rect(img, 0, 0, w - 1, h - 1, INK)
    rect(img, 1, 1, w - 2, h - 2, GREEN if on else DARK)
    rect(img, 2, 2, w - 3, h - 3, GREEN if on else ROW)
    if on:
        for x, y in [(4, 9), (5, 10), (6, 11), (7, 12), (8, 11), (9, 10), (10, 9), (11, 8), (12, 7), (13, 6), (14, 5), (15, 6), (16, 7)]:
            rect(img, x, y, x + 1, y + 1, "#ffffff")
    return img


def part_tile(state):
    w = h = 34
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fill = ROW if state == "normal" else (RED if state == "broken" else DARK)
    border = METAL_T if state == "normal" else (ORANGE if state == "warn" else "#ff8a80")
    rect(img, 0, 0, w - 1, h - 1, INK)
    rect(img, 1, 1, w - 2, h - 2, border)
    rect(img, 2, 2, w - 3, h - 3, fill)
    rect(img, 2, 2, w - 3, 2, "#ffffff55" if False else border)
    if state == "broken":
        for i in range(6):
            rect(img, 24 + i, 4 + i, 25 + i, 5 + i, "#ffffff")
            rect(img, 29 - i, 4 + i, 30 - i, 5 + i, "#ffffff")
    return img


WIDGETS = {}
def add(name, img, nine=None):
    WIDGETS[name] = (img, nine)

add("window", frame(64, 64, DARK, METAL_T, METAL_B, snow=True), {"left": 16, "top": 16, "right": 16, "bottom": 16})
add("row", frame(48, 32, ROW, "#455a72", "#17212c"), {"left": 10, "top": 8, "right": 10, "bottom": 8})
add("pill", frame(48, 24, DARK, METAL_T, METAL_B), {"left": 10, "top": 8, "right": 10, "bottom": 8})
add("bar_track", frame(48, 16, "#3a4a5c", "#586b82", "#17212c"), {"left": 6, "top": 4, "right": 6, "bottom": 4})
for key, col, light in [("bar_gold", GOLD, "#ffe082"), ("bar_green", GREEN, "#81c784"), ("bar_blue", BLUE, "#64b5f6"), ("bar_orange", ORANGE, "#ffd54f"), ("bar_red", RED, "#ef9a9a")]:
    add(key, bar_fill(48, 16, col, light), {"left": 6, "top": 4, "right": 6, "bottom": 4})
add("slider_knob", frame(16, 24, WHITE, "#ffffff", METAL_B), None)
add("toggle_on", toggle(True), None)
add("toggle_off", toggle(False), None)
add("check_on", checkbox(True), None)
add("check_off", checkbox(False), None)
add("part_normal", part_tile("normal"), None)
add("part_warn", part_tile("warn"), None)
add("part_broken", part_tile("broken"), None)

# pack manually at fixed positions
positions = {
    "window": (0, 0), "row": (64, 0), "pill": (112, 0),
    "bar_track": (160, 0), "bar_gold": (208, 0), "bar_green": (160, 16), "bar_blue": (208, 16),
    "bar_orange": (160, 32), "bar_red": (208, 32),
    "slider_knob": (0, 64), "toggle_on": (64, 64), "toggle_off": (112, 64),
    "check_on": (160, 64), "check_off": (184, 64),
    "part_normal": (0, 96), "part_warn": (38, 96), "part_broken": (76, 96),
}
W, H = 256, 144
atlas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
frames = []
for name, (img, nine) in WIDGETS.items():
    x, y = positions[name]
    atlas.alpha_composite(img, (x, y))
    img.save(OUT / f"{name}.png")
    frames.append({"name": name, "x": x, "y": y, "w": img.width, "h": img.height, "nineSlice": nine, "file": f"widgets/{name}.png"})
atlas.save(DIST / "widgets_atlas.png")
(DIST / "widgets_atlas.json").write_text(json.dumps({"size": {"w": W, "h": H}, "frames": frames}, indent=2) + "\n")
print("widgets atlas", atlas.size, "frames", len(frames))
