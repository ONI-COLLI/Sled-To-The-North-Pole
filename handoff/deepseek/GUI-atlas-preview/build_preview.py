"""P0 revised mockup: game panels with the TZ_GUI atlas, widgets and glyphs.

Outputs 1920x1080 gallery + 1280x720 downscale. Local mockup, not Roblox screenshot.
"""
from __future__ import annotations
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3] / "ny_pixel_ui_atlas" / "dist"
CELLS = ROOT / "cells"
GLYPHS = ROOT / "glyphs"
WIDGETS = ROOT / "widgets"
FONT = ROOT / "fonts" / "Handjet-Bold.ttf"
META = json.loads((ROOT / "new_year_ui_atlas.json").read_text(encoding="utf-8"))
ROLE_TEXT = {r["key"]: r["text"] for r in META["roles"]}
GUI_TO_KEY = {"red": "cranberry", "green": "pine", "blue": "ice", "gold": "gilded", "orange": "ember", "snow": "snowdrift", "purple": "sugarplum", "night": "night"}
W, H = 1920, 1080
BG = (13, 20, 29)

MARGINS = {
    "window": (16, 16, 16, 16), "row": (10, 8, 10, 8), "pill": (10, 8, 10, 8),
    "bar_track": (6, 4, 6, 4), "bar_gold": (6, 4, 6, 4), "bar_green": (6, 4, 6, 4),
    "bar_blue": (6, 4, 6, 4), "bar_orange": (6, 4, 6, 4), "bar_red": (6, 4, 6, 4),
}


def font(sz):
    return ImageFont.truetype(str(FONT), sz)


def hexrgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def cell(name):
    return Image.open(CELLS / name).convert("RGBA")


def glyph(name, state="normal", scale=2):
    im = Image.open(GLYPHS / f"{name}_{state}.png").convert("RGBA")
    return im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)


def widget(name):
    return Image.open(WIDGETS / f"{name}.png").convert("RGBA")


def nine(cell_img, w, h, L=20, T=12, R=20, B=12):
    sw, sh = cell_img.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    xs = [0, L, sw - R, sw]; ys = [0, T, sh - B, sh]
    xd = [0, L, w - R, w]; yd = [0, T, h - B, h]
    for j in range(3):
        for i in range(3):
            piece = cell_img.crop((xs[i], ys[j], xs[i + 1], ys[j + 1]))
            dw = xd[i + 1] - xd[i]; dh = yd[j + 1] - yd[j]
            if dw > 0 and dh > 0:
                out.paste(piece.resize((dw, dh), Image.Resampling.NEAREST), (xd[i], yd[j]))
    return out


def widget9(name, w, h):
    L, T, R, B = MARGINS[name]
    return nine(widget(name), w, h, L, T, R, B)


canvas = Image.new("RGBA", (W, H), BG + (255,))
d = ImageDraw.Draw(canvas)
# faint snow pixels in background
for i in range(140):
    x = (i * 173 + 37) % W; y = (i * 97 + 53) % H
    c = (45, 65, 88, 255) if i % 3 else (70, 95, 120, 255)
    d.point((x, y), fill=c)


def text(x, y, s, sz=18, col=(255, 255, 255), anchor="la"):
    ImageDraw.Draw(canvas).text((x, y), s, font=font(sz), fill=col, anchor=anchor)


def panel(box, title, title_sz=30, close=True):
    x0, y0, x1, y1 = box
    canvas.alpha_composite(widget9("window", x1 - x0, y1 - y0), (x0, y0))
    if title:
        text((x0 + x1) // 2, y0 + 32, title, title_sz, anchor="mm")
    if close:
        close_button(x1 - 56, y0 + 10)


def close_button(x, y):
    canvas.alpha_composite(nine(cell("button_cranberry_normal.png"), 44, 44), (x, y))
    g = glyph("close", "normal", 2)
    canvas.alpha_composite(g, (x + (44 - g.width) // 2, y + (44 - g.height) // 2))


def atlas_btn(x, y, w, h, txt, role="ice", state="normal", icon=None, sz=22):
    # role uses GUI names -> atlas key (red/green/blue/gold/orange/snow/purple/night)
    key = GUI_TO_KEY.get(role, role)
    canvas.alpha_composite(nine(cell(f"button_{key}_{state}.png"), w, h), (x, y))
    col = hexrgb(ROLE_TEXT[key][state]["color"])
    if icon and state != "disabled":
        g = glyph(icon, state, 2)
        canvas.alpha_composite(g, (x + 10, y + (h - g.height) // 2))
        tx = x + 48 + (w - 58) // 2
        anchor = "mm"
    elif icon:
        g = glyph(icon, state, 2)
        canvas.alpha_composite(g, (x + 10, y + (h - g.height) // 2))
        tx = x + 48 + (w - 58) // 2
        anchor = "mm"
    else:
        tx = x + w // 2; anchor = "mm"
    text(tx, y + h // 2 + (1 if state == "pressed" else 0), txt, sz, col, anchor)


def pixel_bar(x, y, w, h, frac, fill="bar_gold", back="bar_track"):
    canvas.alpha_composite(widget9(back, w, h), (x, y))
    fw = int(max(0, min(1, frac)) * (w - 4))
    if fw > 0:
        canvas.alpha_composite(widget9(fill, fw, h - 4), (x + 2, y + 2))


def row(x, y, w, h):
    canvas.alpha_composite(widget9("row", w, h), (x, y))


# ---------------- MENU (GUI-2) ----------------
panel((30, 30, 390, 430), "MENU")
atlas_btn(60, 86, 300, 56, "Resume", "green", "normal", "play", 24)
atlas_btn(60, 154, 300, 48, "Controls", "blue", "normal", "gamepad")
atlas_btn(60, 212, 300, 48, "Settings", "blue", "normal", "settings")
atlas_btn(60, 270, 300, 48, "Invite friends", "gold", "normal", "users")
text(210, 378, "M · D-Pad → Menu", 15, (176, 190, 197), "mm")

# ---------------- CONTROLS (GUI-3) ----------------
panel((416, 30, 1024, 430), "CONTROLS")
text(446, 86, "ON THE SLED", 20, (255, 193, 7))
text(738, 86, "ON FOOT", 20, (255, 193, 7))
sled = ["W / Stick Up — push off", "A D / Stick L R — steer", "S / Stick Down — brake", "Space / A — jump",
        "R / Y — reset sled", "Shift / R2 — boost", "H / D-Pad Down — horn"]
foot = ["E / B — use, open, take", "LMB / X — grab, swing, shoot", "G / Y — drop", "F / X — attach, install",
        "T / L1 — reload", "H / D-Pad Down — repair", "V / L3 — camera view"]
for i, t in enumerate(sled):
    text(446, 124 + i * 38, t, 18)
for i, t in enumerate(foot):
    text(738, 124 + i * 38, t, 18)
text(720, 394, "Keyboard / Gamepad · M opens the menu", 14, (176, 190, 197), "mm")

# ---------------- SETTINGS (GUI-4) ----------------
panel((1040, 30, 1890, 430), "SETTINGS")
settings = [("Sound", 100, 0, 100), ("Camera shake", None, None, None), ("Field of view", 70, 60, 90), ("Tips", None, None, None), ("Hide HUD", None, None, None)]
for i, (name, val, lo, hi) in enumerate(settings):
    y = 82 + i * 58
    row(1060, y, 810, 50)
    text(1078, y + 25, name, 19, anchor="lm")
    if val is not None:
        frac = (val - lo) / (hi - lo)
        pixel_bar(1320, y + 18, 360, 14, frac, "bar_blue")
        kn = widget("slider_knob")
        canvas.alpha_composite(kn, (1320 + int(360 * frac) - 8, y + 13))
        text(1858, y + 25, str(val), 18, anchor="rm")
    else:
        on = name in ("Camera shake", "Tips")
        canvas.alpha_composite(widget("toggle_on" if on else "toggle_off"), (1800, y + 13))
atlas_btn(1060, 376, 810, 44, "Reset to default", "blue", "normal", None, 19)

# ---------------- START POINT (GUI-9) ----------------
panel((30, 450, 390, 780), "START POINT")
atlas_btn(60, 514, 300, 48, "Camp 1 · 0 km", "green", "normal", "check")
atlas_btn(60, 576, 300, 48, "Camp 3 · 10 km", "blue", "normal", "play")
atlas_btn(60, 638, 300, 48, "Reach Camp 6", "night", "disabled", "lock")
text(210, 738, "Server-backed choice window (GUI-9)", 14, (176, 190, 197), "mm")

# ---------------- TEAM HUD (GUI-5) ----------------
panel((30, 792, 390, 1050), "TEAM", 26, close=False)
for i, (name, cls, warm, mode) in enumerate([("AlmazEPT", "MECH", 0.8, "sled"), ("Sneg", "RANGER", 0.2, "foot"), ("Misha", "COOK", 0.0, "foot")]):
    y = 852 + i * 44
    row(48, y, 324, 34)
    text(58, y + 17, cls, 14, anchor="lm")
    text(118, y + 17, name[:14], 15, anchor="lm")
    if warm == 0:
        text(280, y + 17, "FROZEN", 14, (150, 215, 255), "mm")
    else:
        pixel_bar(214, y + 9, 88, 16, warm, "bar_blue" if warm < 0.25 else "bar_orange")
    text(354, y + 17, mode, 13, anchor="rm")

# ---------------- WORKBENCH (GUI-6/UI) ----------------
panel((416, 450, 1024, 780), "WORKBENCH")
for i, (name, desc) in enumerate([("Snow plow", "Smashes log and rock piles at speed"), ("Wolf guard", "Wolves can't bite the sled"), ("Canopy", "Blizzards are half as cold")]):
    y = 512 + i * 66
    row(436, y, 580, 54)
    text(454, y + 17, name, 17, anchor="lm")
    text(454, y + 38, desc, 13, (176, 190, 197), "lm")
    atlas_btn(884, y + 5, 116, 44, "Buy", "gold", "normal", None, 17)
text(720, 746, "Buy is neutral; primary action is Ready / Resume", 13, (176, 190, 197), "mm")

# ---------------- PARTS + HELD HUD (GUI-6/8) ----------------
panel((416, 792, 1024, 1050), "PARTS / ITEMS", 26, close=False)
for i, (code, wear, broken) in enumerate([("PL", 0.8, False), ("WG", 0.25, False), ("CN", 0.0, True), ("ST", 0.9, False)]):
    x = 436 + i * 46; y = 852
    tile = widget("part_broken" if broken else "part_warn" if wear < 0.3 else "part_normal")
    canvas.alpha_composite(tile, (x, y))
    text(x + 17, y + 16, code, 14, anchor="mm")
    pixel_bar(x + 4, y + 27, 26, 6, wear, "bar_orange" if wear < 0.3 else "bar_green")
row(620, 846, 250, 74)
text(640, 868, "Pistol", 19, anchor="lm")
text(640, 895, "5 / 6   Reloading...", 18, (255, 193, 7), "lm")
text(640, 930, "E shoot · G drop · F attach", 12, (176, 190, 197), "lm")

# ---------------- RUN OVER (GUI-7) ----------------
panel((1040, 450, 1890, 1050), "RUN OVER")
text(1465, 512, "The sled broke down for good", 17, (176, 190, 197), "mm")
pixel_bar(1060, 536, 810, 18, 0.41, "bar_gold")
text(1060, 578, "Distance: 41 200 m / 100 000 m", 20)
text(1060, 606, "Camps: 11", 20)
text(1060, 634, "Gifts: 8", 20)
text(1060, 662, "Time: 14:32", 20)
# snowflake reward with atlas glyph/asterisk alternative: use Handjet ❄ supported
text(1465, 748, "❄ 312 Snowflakes", 34, (255, 193, 7), "mm")
text(1465, 792, "NEW RECORD!", 20, (67, 160, 71), "mm")
text(1465, 822, "Longest flight: 84 m", 17, anchor="mm")
atlas_btn(1080, 894, 300, 52, "Ready 1/3", "green", "normal", "check", 22)
atlas_btn(1400, 894, 320, 52, "x2 Snowflakes", "gold", "normal", "gift", 22)
text(1465, 996, "New run in 12", 19, (255, 193, 7), "mm")

# footer
text(30, 1060, "Gallery: one window per screen (GUI-2,3,4,7,9); HUD strips TEAM / PARTS+HELD shown separately  ·  TZ_GUI palette  ·  mockup with Handjet Bold + atlas sprites", 14, (125, 145, 189))

out = Path(__file__).with_name("preview_game_panels.png")
canvas.convert("RGB").save(out)
canvas.convert("RGB").resize((1280, 720), Image.Resampling.LANCZOS).save(Path(__file__).with_name("preview_game_panels_1280x720.png"))
print(out, out.stat().st_size)
