"""Builds a local mockup of game panels using the TZ_GUI pixel atlas + widgets.

Run from repo root: python3 handoff/deepseek/GUI-atlas-preview/build_preview.py
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3] / "ny_pixel_ui_atlas" / "dist"
CELLS = ROOT / "cells"
WIDGETS = ROOT / "widgets"
FONT = ROOT / "fonts" / "PixelifySans.ttf"
W, H = 1920, 1200
BG = (16, 24, 34)
WHITE = (255, 255, 255)
GREY = (176, 190, 197)
GOLD = (255, 193, 7)
BLUE = (21, 101, 192)
GREEN = (67, 160, 71)
ORANGE = (255, 160, 0)
RED = (198, 40, 40)

MARGINS = {
    "window": (16, 16, 16, 16), "row": (10, 8, 10, 8), "pill": (10, 8, 10, 8),
    "bar_track": (6, 4, 6, 4), "bar_gold": (6, 4, 6, 4), "bar_green": (6, 4, 6, 4),
    "bar_blue": (6, 4, 6, 4), "bar_orange": (6, 4, 6, 4), "bar_red": (6, 4, 6, 4),
}


def font(sz):
    return ImageFont.truetype(str(FONT), sz)


def cell(name):
    return Image.open(CELLS / name).convert("RGBA")


def widget(name):
    return Image.open(WIDGETS / f"{name}.png").convert("RGBA")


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


def widget9(name, w, h):
    L, T, R, B = MARGINS[name]
    return nine(widget(name), w, h, L, T, R, B)


canvas = Image.new("RGBA", (W, H), BG)
draw = ImageDraw.Draw(canvas)


def panel(box, title, tw=26):
    x0, y0, x1, y1 = box
    canvas.alpha_composite(widget9("window", x1 - x0, y1 - y0), (x0, y0))
    if title:
        draw = ImageDraw.Draw(canvas)
        draw.text(((x0 + x1) // 2, y0 + 32), title, font=font(tw), fill=WHITE, anchor="mm")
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
    ImageDraw.Draw(canvas).text((tx, y + h // 2), text, font=font(20), fill=col, anchor=anchor)


def pixel_bar(x, y, w, h, frac, name="bar_gold", back="bar_track"):
    canvas.alpha_composite(widget9(back, w, h), (x, y))
    fw = int(max(0, min(1, frac)) * (w - 4))
    if fw > 0:
        canvas.alpha_composite(widget9(name, fw, h - 4), (x + 2, y + 2))


# MENU
panel((40, 40, 420, 420), "MENU")
y = 100
for txt, role, icon in [
    ("Resume", "pine", "play"), ("Controls", "ice", "gamepad"),
    ("Settings", "ice", "settings"), ("Invite friends", "gilded", "users"),
]:
    atlas_btn(80, y, 300, 52, txt, role, "normal", icon)
    y += 64

# CONTROLS
panel((450, 40, 1120, 460), "CONTROLS")
draw = ImageDraw.Draw(canvas)
draw.text((480, 98), "ON THE SLED", font=font(20), fill=GOLD)
draw.text((760, 98), "ON FOOT", font=font(20), fill=GOLD)
sled = ["W / Stick Up — push off", "A D / Stick L R — steer", "S / Stick Down — brake", "Space / A — jump",
        "R / Y — reset sled", "Shift / R2 — boost", "H / D-Pad Down — horn"]
foot = ["E / B — use, open, take", "LMB / X — grab, swing, shoot", "G / Y — drop", "F / X — attach, install",
        "T / L1 — reload", "H / D-Pad Down — repair", "V / L3 — camera view"]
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
    canvas.alpha_composite(widget9("row", 690, 50), (1170, y))
    draw = ImageDraw.Draw(canvas)
    draw.text((1188, y + 25), name, font=font(18), fill=WHITE, anchor="lm")
    if slider:
        frac = int(val) / 100
        pixel_bar(1340, y + 18, 300, 14, frac, "bar_blue")
        knob = widget("slider_knob")
        canvas.alpha_composite(knob, (1340 + int(300 * frac) - 8, y + 13))
        draw = ImageDraw.Draw(canvas)
        draw.text((1838, y + 25), val, font=font(17), fill=WHITE, anchor="rm")
    else:
        canvas.alpha_composite(widget("toggle_on" if val == "ON" else "toggle_off"), (1730, y + 13))
atlas_btn(1250, 402, 500, 42, "Reset to default", "ice")

# START POINT
panel((40, 480, 450, 800), "START POINT")
for i, (txt, role, state) in enumerate([("Camp 1 · 0 km", "pine", "normal"), ("Camp 3 · 10 km", "ice", "normal"), ("Reach Camp 6", "night", "disabled")]):
    atlas_btn(70, 550 + i * 64, 350, 48, txt, role, state)
draw = ImageDraw.Draw(canvas)
draw.text((245, 760), "server-backed choice window (GUI-9)", font=font(13), fill=GREY, anchor="mm")

# TEAM
panel((480, 480, 820, 700), "TEAM")
for i, (name, cls, warm, mode) in enumerate([("AlmazEPT", "MECH", 0.8, "SLED"), ("Sneg", "RANGER", 0.2, "FOOT"), ("Misha", "COOK", 0.0, "FOOT")]):
    y = 548 + i * 42
    canvas.alpha_composite(widget9("row", 300, 34), (500, y))
    draw = ImageDraw.Draw(canvas)
    draw.text((512, y + 17), cls, font=font(14), fill=WHITE, anchor="lm")
    draw.text((578, y + 17), name, font=font(14), fill=WHITE, anchor="lm")
    if warm == 0:
        draw.text((720, y + 17), "FROZEN", font=font(14), fill=(150, 215, 255), anchor="mm")
    else:
        pixel_bar(678, y + 9, 84, 16, warm, "bar_blue" if warm < 0.25 else "bar_orange")
    draw = ImageDraw.Draw(canvas)
    draw.text((784, y + 17), mode, font=font(12), fill=WHITE, anchor="rm")

# PARTS / ITEMS
panel((850, 480, 1120, 700), "PARTS / ITEMS")
for i, (code, wear, broken) in enumerate([("PL", 0.8, False), ("WG", 0.25, False), ("CN", 0.0, True), ("ST", 0.9, False)]):
    x = 870 + i * 48
    y = 548
    tile = widget("part_broken" if broken else "part_warn" if wear < 0.3 else "part_normal")
    canvas.alpha_composite(tile, (x, y))
    draw = ImageDraw.Draw(canvas)
    draw.text((x + 19, y + 16), code, font=font(15), fill=WHITE, anchor="mm")
    pixel_bar(x + 3, y + 26, 28, 7, wear, "bar_orange" if wear < 0.3 else "bar_green")
canvas.alpha_composite(widget9("row", 240, 70), (866, 606))
draw = ImageDraw.Draw(canvas)
draw.text((886, 628), "Pistol", font=font(18), fill=WHITE, anchor="lm")
draw.text((886, 654), "5 / 6   Reloading...", font=font(18), fill=GOLD, anchor="lm")

# RESULTS
panel((1150, 480, 1880, 1080), "RUN OVER")
draw = ImageDraw.Draw(canvas)
draw.text((1515, 540), "The sled broke down for good", font=font(16), fill=GREY, anchor="mm")
pixel_bar(1190, 562, 650, 18, 0.41, "bar_gold")
draw = ImageDraw.Draw(canvas)
draw.text((1190, 606), "Distance: 41 200 m / 100 000 m\nCamps: 11\nGifts: 8\nTime: 14:32", font=font(19), fill=WHITE, spacing=8)
draw.text((1515, 770), "312 Snowflakes", font=font(34), fill=GOLD, anchor="mm")
draw.text((1515, 816), "NEW RECORD!", font=font(20), fill=GREEN, anchor="mm")
draw.text((1515, 846), "Longest flight: 84 m", font=font(16), fill=WHITE, anchor="mm")
atlas_btn(1200, 900, 290, 50, "x2 Snowflakes", "gilded", "normal", "gift")
atlas_btn(1530, 900, 300, 50, "Ready 1/3", "pine", "normal", "check")
draw = ImageDraw.Draw(canvas)
draw.text((1515, 990), "New run in 12", font=font(18), fill=GOLD, anchor="mm")

# WORKBENCH / SHOP
panel((480, 720, 1120, 980), "SLED PARTS / WORKBENCH")
for i, (name, desc) in enumerate([("Snow plow", "Smashes log and rock piles at speed"), ("Wolf guard", "Wolves can't bite the sled"), ("Canopy", "Blizzards are half as cold")]):
    y = 790 + i * 54
    canvas.alpha_composite(widget9("row", 590, 44), (505, y))
    draw = ImageDraw.Draw(canvas)
    draw.text((522, y + 14), name, font=font(16), fill=WHITE, anchor="lm")
    draw.text((522, y + 32), desc, font=font(11), fill=GREY, anchor="lm")
    atlas_btn(960, y + 5, 120, 34, "Buy", "gilded")

draw = ImageDraw.Draw(canvas)
draw.text((40, 1170), "Game panels preview: Yuletide UI atlas + pixel widgets  ·  TZ_GUI palette  ·  local mockup, not Roblox screenshot", font=font(15), fill=(125, 145, 189))

out = Path(__file__).with_name("preview_game_panels.png")
canvas.convert("RGB").save(out)
print(out, out.stat().st_size)
