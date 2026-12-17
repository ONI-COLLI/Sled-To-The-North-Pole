"""Builds a local mockup of game panels using the TZ_GUI pixel atlas.

Run from repo root: python3 handoff/deepseek/GUI-atlas-preview/build_preview.py
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3] / "ny_pixel_ui_atlas" / "dist"
CELLS = ROOT / "cells"
FONT = ROOT / "fonts" / "PixelifySans.ttf"
W, H = 1920, 1200
BG = (16, 24, 34)
PANEL = (30, 42, 56)
ROW = (44, 60, 78)
WHITE = (255, 255, 255)
GREY = (176, 190, 197)
GOLD = (255, 193, 7)
BLUE = (21, 101, 192)
GREEN = (67, 160, 71)
ORANGE = (255, 160, 0)
RED = (198, 40, 40)


def font(sz):
    return ImageFont.truetype(str(FONT), sz)


def cell(name):
    return Image.open(CELLS / name).convert("RGBA")


def nine(cell_img, w, h, L=20, T=12, R=20, B=12):
    sw, sh = cell_img.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    xs = [0, L, sw - R, sw]
    ys = [0, T, sh - B, sh]
    xd = [0, L, w - R, w]
    yd = [0, T, h - B, h]
    for j in range(3):
        for i in range(3):
            piece = cell_img.crop((xs[i], ys[j], xs[i + 1], ys[j + 1]))
            dw = xd[i + 1] - xd[i]
            dh = yd[j + 1] - yd[j]
            if dw > 0 and dh > 0:
                out.paste(piece.resize((dw, dh), Image.Resampling.NEAREST), (xd[i], yd[j]))
    return out


canvas = Image.new("RGBA", (W, H), BG)
draw = ImageDraw.Draw(canvas)


def panel(box, title, tw=26):
    x0, y0, x1, y1 = box
    draw.rounded_rectangle(box, radius=18, fill=PANEL, outline=(45, 64, 84), width=2)
    if title:
        draw.text(((x0 + x1) // 2, y0 + 30), title, font=font(tw), fill=WHITE, anchor="mm")
        canvas.alpha_composite(cell("icon_close_normal.png"), (x1 - 50, y0 + 10))


def atlas_btn(x, y, w, h, text, role="blue", state="normal", icon=None):
    canvas.alpha_composite(nine(cell(f"button_{role}_{state}.png"), w, h), (x, y))
    tx = x + w // 2
    anchor = "mm"
    if icon:
        canvas.alpha_composite(cell(f"icon_{icon}_{state}.png"), (x + 6, y + (h - 40) // 2))
        tx = x + 56
        anchor = "lm"
    col = WHITE
    if role in ("gilded", "ember") and state != "pressed":
        col = (42, 21, 53)
    elif role == "pine" and state == "pressed":
        col = (245, 255, 246)
    elif role == "pine":
        col = (14, 36, 20)
    d = ImageDraw.Draw(canvas)
    d.text((tx, y + h // 2), text, font=font(20), fill=col, anchor=anchor)


# MENU
panel((40, 40, 420, 420), "MENU")
y = 100
for txt, role, icon in [
    ("Resume", "pine", "play"),
    ("Controls", "ice", "gamepad"),
    ("Settings", "ice", "settings"),
    ("Invite friends", "gilded", "users"),
]:
    atlas_btn(80, y, 300, 52, txt, role, "normal", icon)
    y += 64

# CONTROLS
panel((450, 40, 1120, 460), "CONTROLS")
draw.text((480, 98), "ON THE SLED", font=font(20), fill=GOLD)
draw.text((760, 98), "ON FOOT", font=font(20), fill=GOLD)
sled = [
    "W / Stick Up — push off", "A D / Stick L R — steer", "S / Stick Down — brake",
    "Space / A — jump", "R / Y — reset sled", "Shift / R2 — boost", "H / D-Pad Down — horn",
]
foot = [
    "E / B — use, open, take", "LMB / X — grab, swing, shoot", "G / Y — drop",
    "F / X — attach, install", "T / L1 — reload", "H / D-Pad Down — repair", "V / L3 — camera view",
]
for i, t in enumerate(sled):
    draw.text((480, 136 + i * 38), t, font=font(17), fill=WHITE)
for i, t in enumerate(foot):
    draw.text((760, 136 + i * 38), t, font=font(17), fill=WHITE)
draw.text((785, 428), "Keyboard / Gamepad · M opens the menu", font=font(13), fill=GREY)

# SETTINGS
panel((1150, 40, 1880, 460), "SETTINGS")
rows = [("Sound", "100", True), ("Camera shake", "ON", False), ("Field of view", "70", True), ("Tips", "ON", False), ("Hide HUD", "OFF", False)]
for i, (name, val, slider) in enumerate(rows):
    y = 88 + i * 60
    draw.rounded_rectangle((1170, y, 1860, y + 50), radius=10, fill=ROW)
    draw.text((1188, y + 25), name, font=font(18), fill=WHITE, anchor="lm")
    if slider:
        draw.rounded_rectangle((1340, y + 19, 1640, y + 31), radius=7, fill=(58, 74, 92))
        frac = int(val) / 100
        draw.rounded_rectangle((1340, y + 19, 1340 + int(300 * frac), y + 31), radius=7, fill=BLUE)
        draw.text((1838, y + 25), val, font=font(17), fill=WHITE, anchor="rm")
    else:
        atlas_btn(1690, y + 6, 150, 38, val, "pine" if val == "ON" else "night")
atlas_btn(1250, 402, 500, 42, "Reset to default", "ice")

# START POINT
panel((40, 480, 450, 800), "START POINT")
for i, (txt, role, state) in enumerate([("Camp 1 · 0 km", "pine", "normal"), ("Camp 3 · 10 km", "ice", "normal"), ("Reach Camp 6", "night", "disabled")]):
    atlas_btn(70, 550 + i * 64, 350, 48, txt, role, state)
draw.text((245, 760), "server-backed choice window (GUI-9)", font=font(13), fill=GREY, anchor="mm")

# TEAM
panel((480, 480, 820, 700), "TEAM")
for i, (name, cls, warm, mode) in enumerate([("AlmazEPT", "MECH", 0.8, "SLED"), ("Sneg", "RANGER", 0.2, "FOOT"), ("Misha", "COOK", 0.0, "FOOT")]):
    y = 548 + i * 42
    draw.rounded_rectangle((500, y, 800, y + 34), radius=17, fill=ROW)
    draw.text((512, y + 17), cls, font=font(14), fill=WHITE, anchor="lm")
    draw.text((578, y + 17), name, font=font(14), fill=WHITE, anchor="lm")
    if warm == 0:
        draw.text((720, y + 17), "FROZEN", font=font(14), fill=(150, 215, 255), anchor="mm")
    else:
        draw.rounded_rectangle((678, y + 12, 762, y + 22), radius=5, fill=(58, 74, 92))
        draw.rounded_rectangle((678, y + 12, 678 + int(84 * warm), y + 22), radius=5, fill=(41, 182, 246) if warm < 0.25 else (255, 152, 0))
    draw.text((784, y + 17), mode, font=font(12), fill=WHITE, anchor="rm")

# PARTS / ITEMS
panel((850, 480, 1120, 700), "PARTS / ITEMS")
for i, (code, wear, broken) in enumerate([("PL", 0.8, False), ("WG", 0.25, False), ("CN", 0.0, True), ("ST", 0.9, False)]):
    x = 870 + i * 48
    y = 548
    draw.rounded_rectangle((x, y, x + 38, y + 38), radius=7, fill=RED if broken else ROW, outline=ORANGE if 0 < wear < 0.3 else None, width=2)
    draw.text((x + 19, y + 19), code, font=font(15), fill=WHITE, anchor="mm")
    draw.rounded_rectangle((x + 4, y + 32, x + 34, y + 36), radius=2, fill=(58, 74, 92))
    draw.rounded_rectangle((x + 4, y + 32, x + 4 + int(30 * wear), y + 36), radius=2, fill=GREEN if wear >= 0.3 else ORANGE)
    if broken:
        draw.text((x + 33, y + 13), "X", font=font(10), fill=WHITE, anchor="mm")
draw.rounded_rectangle((870, 606, 1100, 676), radius=16, fill=(44, 60, 78), outline=(58, 74, 92))
draw.text((890, 624), "Pistol", font=font(18), fill=WHITE, anchor="lm")
draw.text((890, 652), "5 / 6   Reloading...", font=font(18), fill=GOLD, anchor="lm")

# RESULTS
panel((1150, 480, 1880, 1080), "RUN OVER")
draw.text((1515, 540), "The sled broke down for good", font=font(16), fill=GREY, anchor="mm")
draw.rounded_rectangle((1190, 566, 1840, 580), radius=7, fill=(58, 74, 92))
draw.rounded_rectangle((1190, 566, 1520, 580), radius=7, fill=GOLD)
draw.text((1190, 606), "Distance: 41 200 m / 100 000 m\nCamps: 11\nGifts: 8\nTime: 14:32", font=font(19), fill=WHITE, spacing=8)
draw.text((1515, 770), "312 Snowflakes", font=font(34), fill=GOLD, anchor="mm")
draw.text((1515, 816), "NEW RECORD!", font=font(20), fill=GREEN, anchor="mm")
draw.text((1515, 846), "Longest flight: 84 m", font=font(16), fill=WHITE, anchor="mm")
atlas_btn(1200, 900, 290, 50, "x2 Snowflakes", "gilded", "normal", "gift")
atlas_btn(1530, 900, 300, 50, "Ready 1/3", "pine", "normal", "check")
draw.text((1515, 990), "New run in 12", font=font(18), fill=GOLD, anchor="mm")

# WORKBENCH / SHOP
panel((480, 720, 1120, 980), "SLED PARTS / WORKBENCH")
for i, (name, desc) in enumerate([("Snow plow", "Smashes log and rock piles at speed"), ("Wolf guard", "Wolves can't bite the sled"), ("Canopy", "Blizzards are half as cold")]):
    y = 790 + i * 54
    draw.rounded_rectangle((505, y, 1095, y + 44), radius=8, fill=ROW)
    draw.text((522, y + 14), name, font=font(16), fill=WHITE, anchor="lm")
    draw.text((522, y + 32), desc, font=font(11), fill=GREY, anchor="lm")
    atlas_btn(960, y + 5, 120, 34, "Buy", "gilded")

draw.text((40, 1170), "Game panels preview with Yuletide UI atlas  ·  TZ_GUI palette  ·  local mockup, not Roblox screenshot", font=font(15), fill=(125, 145, 189))

out = Path(__file__).with_name("preview_game_panels.png")
canvas.convert("RGB").save(out)
print(out, out.stat().st_size)
