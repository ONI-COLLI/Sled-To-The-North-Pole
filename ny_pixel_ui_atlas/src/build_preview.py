"""Renders preview.png (in-game mockup poster) and catalog.png (labeled atlas).

Everything is drawn on a 4x integer grid for preview.png: the background is
painted at native 520x320 and upscaled with nearest-neighbour, UI frames are
9-sliced at native resolution and upscaled by 4, labels use Handjet Bold.
"""
from __future__ import annotations

import math
import random
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from kit import (
    FROST,
    ICON_SPECS,
    NINE_SLICE,
    ROLES,
    ROLE_BY_KEY,
    SNOW_TEXT,
    STATES,
    TEXT_CELL,
    _draw_chassis,
    _draw_snow,
    hex_rgba,
    render_icon_button,
    render_text_button,
)

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
FONT_PATH = ROOT / "assets" / "fonts" / "Handjet-Bold.ttf"

S = 4
NW, NH = 520, 320  # native poster size -> 2080x1280


# ---------------------------------------------------------------------------
# 9-slice
# ---------------------------------------------------------------------------
def nine_slice(cell: Image.Image, tw: int, th: int, margins: dict) -> Image.Image:
    L, T, R, B = margins["left"], margins["top"], margins["right"], margins["bottom"]
    sw, sh = cell.size
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    xs_src = [0, L, sw - R, sw]
    ys_src = [0, T, sh - B, sh]
    xs_dst = [0, L, tw - R, tw]
    ys_dst = [0, T, th - B, th]
    for j in range(3):
        for i in range(3):
            piece = cell.crop((xs_src[i], ys_src[j], xs_src[i + 1], ys_src[j + 1]))
            dw = xs_dst[i + 1] - xs_dst[i]
            dh = ys_dst[j + 1] - ys_dst[j]
            out.paste(piece.resize((dw, dh), Image.Resampling.NEAREST), (xs_dst[i], ys_dst[j]))
    return out


# ---------------------------------------------------------------------------
# Text helpers (all coordinates in native units, glyphs rasterised at 4x)
# ---------------------------------------------------------------------------
@lru_cache(maxsize=None)
def get_font(size_native: float, weight: int = 700) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FONT_PATH), int(round(size_native * S)))
    try:
        f.set_variation_by_axes([weight])
    except OSError:
        pass
    return f


def draw_text(
    d: ImageDraw.ImageDraw,
    x: float,
    y: float,
    text: str,
    size: float = 10,
    weight: int = 700,
    fill: str = "#fff6e3",
    shadow: str | None = None,
    anchor: str = "mm",
    shadow_offset: tuple[float, float] = (1, 1),
    tracking: float = 0.0,
) -> None:
    """Draw text at native-unit coordinates on a 4x canvas."""
    font = get_font(size, weight)
    if tracking:
        # tracking is only used for vertically centred single-line headings
        widths = [font.getlength(ch) for ch in text]
        extra = tracking * S
        total = sum(widths) + extra * (len(text) - 1)
        px = x * S
        py = y * S
        if anchor[0] == "m":
            cur = px - total / 2
        elif anchor[0] == "r":
            cur = px - total
        else:
            cur = px
        if shadow:
            sx = cur + shadow_offset[0] * S
            sy = py + shadow_offset[1] * S
            for ch, w in zip(text, widths):
                d.text((sx, sy), ch, font=font, fill=shadow, anchor="lm")
                sx += w + extra
        for ch, w in zip(text, widths):
            d.text((cur, py), ch, font=font, fill=fill, anchor="lm")
            cur += w + extra
        return
    px, py = x * S, y * S
    if shadow:
        d.text((px + shadow_offset[0] * S, py + shadow_offset[1] * S), text, font=font, fill=shadow, anchor=anchor)
    d.text((px, py), text, font=font, fill=fill, anchor=anchor)


def role_label_colors(role_key: str, state: str) -> tuple[str, str]:
    if state == "disabled":
        return FROST["text"], FROST["text_shadow"]
    role = ROLE_BY_KEY[role_key]
    t = role["text"]
    return t[state], t.get(f"shadow_{state}", t["shadow"])


def place_button(
    canvas: Image.Image,
    d: ImageDraw.ImageDraw,
    role_key: str,
    state: str,
    frame_w: int,
    frame_h: int,
    x: int,
    y: int,
    label: str | None = None,
    label_size: float = 11.0,
    label_dy: float = 0.0,
) -> None:
    cell = render_text_button(role_key, state)
    comp = nine_slice(cell, frame_w, frame_h, NINE_SLICE).resize((frame_w * S, frame_h * S), Image.Resampling.NEAREST)
    canvas.alpha_composite(comp, (x * S, y * S))
    if label is not None:
        color, shadow = role_label_colors(role_key, state)
        cx = x + frame_w / 2
        cy = y + frame_h / 2 + label_dy + (1 if state == "pressed" else 0)
        draw_text(d, cx, cy, label, size=label_size, weight=700, fill=color, shadow=shadow, anchor="mm", shadow_offset=(1, 1))


def place_icon(canvas: Image.Image, icon_key: str, state: str, x: int, y: int) -> None:
    img = render_icon_button(icon_key, state).resize((40 * S, 40 * S), Image.Resampling.NEAREST)
    canvas.alpha_composite(img, (x * S, y * S))


# ---------------------------------------------------------------------------
# Native-resolution panels and chips
# ---------------------------------------------------------------------------
PANEL_STYLE = {
    "trim_top": "#b9d5f8",
    "trim_bottom": "#3e517f",
    "inner": "#0f0c24",
    "spec": "#3d2d6c",
    "hi": "#2c2153",
    "main": "#1b1536",
    "lo": "#17122e",
    "deep": "#120e26",
    "snow": {"hi": "#fffdf8", "mid": "#e4f3ff", "sh": "#9cc4ea"},
}


def snow_for_width(w: int) -> dict[str, list[tuple[int, int]]]:
    shift = w - 72
    out: dict[str, list[tuple[int, int]]] = {"hi": [], "mid": [], "sh": []}
    for key, pts in SNOW_TEXT.items():
        for x, y in pts:
            out[key].append((x + shift if x >= 56 else x, y))
    return out


@lru_cache(maxsize=None)
def make_panel(w: int, h: int) -> Image.Image:
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    _draw_chassis(arr, w, h, (0, 0), PANEL_STYLE, "normal", radius=4)
    _draw_snow(arr, snow_for_width(w), (0, 0), PANEL_STYLE["snow"])
    return Image.fromarray(arr, "RGBA")


def make_chip(role_key: str, w: int = 46, h: int = 16) -> Image.Image:
    st = ROLE_BY_KEY[role_key]["states"]["normal"]
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    ink = hex_rgba("#0c091c")
    # outer ink rounded rect (radius 2)
    def mask(inset: int, r: int) -> np.ndarray:
        m = np.zeros((h, w), dtype=bool)
        for yy in range(inset, h - inset):
            k = min(yy - inset, (h - inset - 1) - yy)
            off = inset + max(r - k, 0)
            if off * 2 < w - 2 * inset:
                m[yy, off : w - off] = True
        return m

    m0 = mask(0, 3)
    arr[m0] = ink
    m1 = mask(1, 2)
    for y, x in zip(*np.nonzero(m1)):
        if not m1[y - 1, x] or not m1[y, x - 1]:
            arr[y, x] = hex_rgba(st["trim_top"])
        else:
            arr[y, x] = hex_rgba(st["trim_bottom"])
    m2 = mask(2, 1)
    rows = [(2, 4, st["hi"]), (5, h - 5, st["main"]), (h - 4, h - 3, st["lo"])]
    for y0, y1, color in rows:
        r = slice(y0, y1 + 1)
        sub = arr[r, :]
        sub[m2[r, :]] = hex_rgba(color)
    # tiny snow dusting on the top-left corner of the swatch
    for x, y in ((4, 0), (5, 0), (6, 0), (3, 1), (4, 1), (5, 1)):
        arr[y, x] = hex_rgba("#fffdf8")
    arr[2, 5] = hex_rgba("#cfe6ff")
    return Image.fromarray(arr, "RGBA")


# ---------------------------------------------------------------------------
# Background winter night scene (native 520x320)
# ---------------------------------------------------------------------------
def draw_plus(d: ImageDraw.ImageDraw, x: int, y: int, arm: int, color: str) -> None:
    d.point([(x, y)], fill=color)
    for k in range(1, arm + 1):
        for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)):
            d.point((x + dx, y + dy), fill=color)


def draw_pine(d: ImageDraw.ImageDraw, cx: int, top: int, height: int, half_w: int, tiers: int = 5) -> None:
    # trunk first
    trunk_top = top + int(height * 0.78)
    trunk_bottom = top + height + 14
    d.rectangle([cx - 2, trunk_top, cx + 2, trunk_bottom], fill="#2f1e2c")
    d.rectangle([cx - 2, trunk_top, cx - 1, trunk_bottom], fill="#3c2635")
    bodies = ["#0a2629", "#0c2d2d", "#0e3431", "#103b36", "#13433b"]
    for t in range(tiers):
        tier_top = top + int(height * (0.19 * t))
        tier_bottom = top + int(height * (0.42 + 0.16 * t))
        hw = int(half_w * (0.34 + 0.66 * (t + 1) / tiers))
        th = max(tier_bottom - tier_top, 1)
        col = bodies[t]
        for yy in range(tier_top, tier_bottom + 1):
            frac = (yy - tier_top) / th
            wcur = int(round(hw * frac))
            d.line([(cx - wcur, yy), (cx + wcur, yy)], fill=col)
        # snow on top-left slope and a lighter fringe on the right
        snow_rows = max(2, int(th * 0.42))
        for k in range(snow_rows):
            yy = tier_top + k
            frac = k / th
            wcur = int(round(hw * frac))
            left = cx - wcur
            right = cx + wcur
            if k == 0:
                d.line([(left + 1, yy), (right - 1, yy)], fill="#eaf4ff")
            elif k == 1:
                d.line([(left + 1, yy), (min(right - 1, left + max(3, int(wcur * 0.75))), yy)], fill="#e3f1ff")
            else:
                if wcur >= 2:
                    d.point((left + 1, yy), fill="#cfe4fb")
                    d.point((left + 2, yy), fill="#a9c6ea")
                if wcur >= 3 and k % 2 == 0:
                    d.point((right - 1, yy), fill="#9cbce2")
        # shadow under tier
        for xx in range(cx - max(hw // 2, 1), cx + max(hw // 2, 1) + 1, 2):
            d.point((xx, tier_bottom), fill="#071c21")


def build_background() -> Image.Image:
    rng = random.Random(20261231)
    arr = np.zeros((NH, NW, 3), dtype=np.uint8)
    sky = ["#0c0920", "#130e2c", "#1b1438", "#261a47", "#342258", "#452e69", "#583a7d", "#6c488e"]
    bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    horizon = 238
    for y in range(horizon):
        t = y / (horizon - 1) * (len(sky) - 1)
        i = min(int(t), len(sky) - 2)
        frac = t - i
        c1 = np.array(hex_rgba(sky[i])[:3], dtype=np.uint8)
        c2 = np.array(hex_rgba(sky[i + 1])[:3], dtype=np.uint8)
        for x in range(NW):
            idx = i + (1 if frac > (bayer[y & 3][x & 3] + 0.5) / 16 else 0)
            arr[y, x] = hex_rgba(sky[min(idx, len(sky) - 1)])[:3]
    arr[horizon:, :, :] = hex_rgba("#6f88bd")[:3]
    bg = Image.fromarray(arr, "RGB").convert("RGBA")
    d = ImageDraw.Draw(bg)

    # stars: mostly tiny, some brighter
    star_cols = ["#f7f2ff", "#a9ccff", "#ffe8ad", "#ffffff", "#8fb4ee"]
    for _ in range(125):
        x = rng.randrange(0, NW)
        y = rng.randrange(0, 205)
        if (x - 460) ** 2 + (y - 37) ** 2 < 24**2:
            continue
        col = rng.choice(star_cols)
        d.point((x, y), fill=col)
        if rng.random() < 0.16:
            d.point((x + 1, y), fill=col)
            d.point((x, y + 1), fill=col)
    for x, y, arm, col in [(318, 12, 1, "#fff2c2"), (386, 22, 1, "#fff8de"), (312, 58, 1, "#cfe6ff"), (430, 13, 0, "#ffffff"), (498, 72, 1, "#fff2c2")]:
        draw_plus(d, x, y, arm, col)

    # moon
    mx, my, mr = 462, 37, 16
    for y in range(my - mr - 4, my + mr + 5):
        for x in range(mx - mr - 4, mx + mr + 5):
            if not (0 <= x < NW and 0 <= y < NH):
                continue
            dist2 = (x - mx) ** 2 + (y - my) ** 2
            if mr**2 < dist2 <= (mr + 3) ** 2 and (x + y) % 3 == 0:
                bg.putpixel((x, y), hex_rgba("#3a2f6e")[:3] + (255,))
            if dist2 <= mr**2:
                col = "#fff3c2"
                if dist2 > (mr - 2) ** 2 and (x - mx) + (y - my) > 0:
                    col = "#d4b980"
                if (x - (mx - 3)) ** 2 + (y - (my - 4)) ** 2 <= 9**2:
                    col = "#fffbe6"
                d.point((x, y), fill=col)
    # craters
    for cx, cy, r, col in [(mx + 4, my - 2, 3, "#ecd8a4"), (mx - 4, my + 5, 2, "#ecd8a4"), (mx + 2, my + 8, 2, "#ead59f"), (mx - 7, my - 2, 1, "#f3e2b6")]:
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    d.point((x, y), fill=col)

    # snow hills (three depth layers)
    def hill(y_func, fill, hi, shade=None):
        for x in range(NW):
            yy = int(round(y_func(x)))
            d.line([(x, yy), (x, NH - 1)], fill=fill)
            d.point((x, yy), fill=hi)
            d.point((x, yy + 1), fill=hi)
            if shade:
                for k in range(3):
                    if (x + k) % 2 == 0:
                        d.point((x, yy + 4 + k), fill=shade)

    hill(lambda x: 232 + 7 * math.sin(x / 39 + 0.4) + 4 * math.sin(x / 17 + 2.1), "#6f88bd", "#9ab4de", "#5f79af")
    hill(lambda x: 247 + 8 * math.sin(x / 46 + 2.3) + 3 * math.sin(x / 19 + 0.5), "#8faad6", "#c3d8f1", "#7e99c7")
    hill(lambda x: 266 + 7 * math.sin(x / 38 + 4.1) + 3 * math.sin(x / 14 + 1.2), "#bfd4ee", "#eef6ff", "#a7bfe0")

    # foreground pines framing the poster
    draw_pine(d, 5, 108, 196, 18, tiers=5)
    draw_pine(d, 515, 98, 204, 19, tiers=5)
    # little gold star toppers
    draw_plus(d, 515, 92, 2, "#ffe38f")
    draw_plus(d, 5, 102, 2, "#ffe38f")

    # snowflakes (bigger plus-shaped ones in open sky / margins)
    plus_flakes = [(12, 72, 2), (306, 36, 1), (338, 78, 1), (420, 62, 2), (506, 118, 1), (250, 12, 1), (194, 28, 1), (508, 250, 1), (10, 262, 1), (256, 276, 0)]
    for x, y, arm in plus_flakes:
        draw_plus(d, x, y, arm, "#f2f8ff")
    for _ in range(46):
        x = rng.randrange(0, NW)
        y = rng.randrange(0, 300)
        col = rng.choice(["#ffffff", "#dbeeff", "#bcd8f8"])
        d.point((x, y), fill=col)
        if rng.random() < 0.25:
            d.point((x + 1, y), fill=col)
    return bg


# ---------------------------------------------------------------------------
# Poster
# ---------------------------------------------------------------------------
def render_preview() -> Image.Image:
    bg = build_background()
    canvas = bg.resize((NW * S, NH * S), Image.Resampling.NEAREST)
    d = ImageDraw.Draw(canvas)

    # -- panels (native pixel art upscaled 4x) -----------------------------
    panels = [(24, 66, 228, 232), (262, 66, 234, 130), (262, 204, 234, 94)]
    for px, py, pw, ph in panels:
        p = make_panel(pw, ph).resize((pw * S, ph * S), Image.Resampling.NEAREST)
        canvas.alpha_composite(p, (px * S, py * S))

    # -- header ------------------------------------------------------------
    draw_text(d, 24, 16, "YULETIDE UI  ·  PIXEL BUTTON ATLAS", size=7, weight=700, fill="#ffd166", shadow="#150e24", anchor="lm", tracking=0.9)
    draw_text(d, 24, 34, "НОВОГОДНИЙ UI-АТЛАС", size=21, weight=700, fill="#fff6e3", shadow="#120a27", anchor="lm", shadow_offset=(1, 1))
    draw_text(d, 24.5, 53, "8 ролей  ·  4 состояния  ·  16 иконок  ·  9-slice", size=8, weight=600, fill="#c4e1ff", shadow="#120a27", anchor="lm", tracking=0.15)

    # -- left panel: in-game mockup ---------------------------------------
    lx = 138  # centre x of left panel
    draw_text(d, 36, 78.5, "ПРИМЕР ЭКРАНА", size=7, weight=700, fill="#ffd166", shadow="#150e24", anchor="lm", tracking=0.7)
    draw_text(d, 241, 78.5, "in-game", size=6.5, weight=600, fill="#8fa8d6", anchor="rm")

    draw_text(d, lx, 95, "Снежная ночь", size=15, weight=700, fill="#fff8ea", shadow="#120a27", anchor="mm")
    draw_plus(d, 74, 95, 1, "#ffe38f")
    draw_plus(d, 202, 95, 1, "#ffe38f")
    draw_text(d, lx, 107.5, "новогоднее приключение", size=7, weight=600, fill="#a9c7ef", anchor="mm")

    place_button(canvas, d, "cranberry", "hover", 150, 44, 63, 113, "Играть", label_size=12)
    place_button(canvas, d, "pine", "normal", 128, 40, 74, 162, "Продолжить", label_size=11)
    place_button(canvas, d, "snowdrift", "normal", 114, 40, 81, 206, "Настройки", label_size=11)
    for x, ikey, istate in [(46, "sound_on", "normal"), (94, "music", "normal"), (142, "gift", "hover"), (190, "info", "normal")]:
        place_icon(canvas, ikey, istate, x, 252)

    # -- right top panel: 9-slice adaptation ------------------------------
    draw_text(d, 274, 77, "9-SLICE  ·  АДАПТАЦИЯ", size=7, weight=700, fill="#ffd166", shadow="#150e24", anchor="lm", tracking=0.7)
    place_button(canvas, d, "cranberry", "normal", 62, 40, 279, 86, "ОК", label_size=10)
    place_button(canvas, d, "ice", "hover", 132, 40, 347, 86, "Магазин", label_size=10)
    place_button(canvas, d, "gilded", "normal", 188, 44, 285, 132, "Получить подарок", label_size=11)
    draw_text(d, 379, 185, "Углы 1:1  ·  центр тянется", size=7, weight=600, fill="#a9c0e6", anchor="mm")

    # -- right bottom panel: 8 roles --------------------------------------
    draw_text(d, 274, 214.5, "8 РОЛЕЙ  ·  8 ЦВЕТОВ", size=7, weight=700, fill="#ffd166", shadow="#150e24", anchor="lm", tracking=0.7)
    chip_specs = [
        ("cranberry", "Красная"),
        ("pine", "Зелёная"),
        ("ice", "Синяя"),
        ("gilded", "Золото"),
        ("snowdrift", "Снег"),
        ("ember", "Оранжевая"),
        ("sugarplum", "Фиолетовая"),
        ("night", "Ночь"),
    ]
    for i, (rkey, name) in enumerate(chip_specs):
        col = i % 4
        row = i // 4
        cx = 274 + col * 54
        cy = 225 + row * 32
        chip = make_chip(rkey).resize((46 * S, 16 * S), Image.Resampling.NEAREST)
        canvas.alpha_composite(chip, (cx * S, cy * S))
        draw_text(d, cx + 23, cy + 22.5, name, size=7, weight=600, fill="#e7eefb", anchor="mm")
    draw_text(d, 379, 292, "normal  ·  hover  ·  pressed  ·  disabled", size=6.8, weight=500, fill="#97acd8", anchor="mm")

    # -- footer ------------------------------------------------------------
    d.rectangle([0, 304 * S, NW * S, NH * S], fill="#120d24")
    d.rectangle([0, 304 * S, NW * S, 304 * S + S - 1], fill="#3b2c62")
    draw_text(d, 24, 312, "640×320  ·  96 спрайтов  ·  8 ролей × 4 состояния  ·  16 иконок × 4 состояния", size=7, weight=600, fill="#dbe6fb", anchor="lm")
    draw_text(d, 496, 312, "native 1×  ·  nearest", size=7, weight=700, fill="#ffd166", anchor="rm")

    return canvas


# ---------------------------------------------------------------------------
# Catalog poster (labeled atlas at 2x)
# ---------------------------------------------------------------------------
def pixel_card(d: ImageDraw.ImageDraw, x0: int, y0: int, x1: int, y1: int, fill: str, border: str, r: int = 6) -> None:
    pts = [(x0 + r, y0), (x1 - r, y0), (x1, y0 + r), (x1, y1 - r), (x1 - r, y1), (x0 + r, y1), (x0, y1 - r), (x0, y0 + r)]
    d.polygon(pts, fill=fill)
    d.line(pts + [pts[0]], fill=border, width=1)


def render_catalog() -> Image.Image:
    from build_atlas import PAIR_ROWS, ROLE_RU
    from kit import build_atlas

    CW, CH = 1720, 990
    canvas = Image.new("RGBA", (CW, CH), hex_rgba("#130f28"))
    d = ImageDraw.Draw(canvas)

    def ct(x, y, text, size, weight=600, fill="#fff", shadow=None, anchor="lm", tracking=0.0, sdx=2.0, sdy=2.0):
        draw_text(
            d,
            x / S,
            y / S,
            text,
            size=size / S,
            weight=weight,
            fill=fill,
            shadow=shadow,
            anchor=anchor,
            shadow_offset=(sdx / S, sdy / S),
            tracking=tracking / S,
        )

    # header
    ct(44, 27, "YULETIDE UI  ·  ATLAS CATALOG", 17, 700, "#ffd166", "#0b0719", tracking=2.2)
    ct(44, 57, "АТЛАС КНОПОК  ·  640×320  ·  96 СПРАЙТОВ", 31, 700, "#fff6e3", "#0b0719", sdx=2, sdy=2)
    ct(44, 89, "8 ролей × 4 состояния  +  16 иконок × 4 состояния  ·  native 1×, показано в 2×", 16, 500, "#a9c7ef")
    ct(1676, 31, "RGBA8888  ·  nearest-neighbor", 15, 500, "#8fa6d4", anchor="rm")
    ct(1676, 53, "снег · эмаль · металл · пиксели", 15, 500, "#8fa6d4", anchor="rm")

    # atlas section
    AX, AY, SC = 194, 142, 2
    ROW_H = 80
    for i in range(len(ROLES)):
        band = "#16112f" if i % 2 == 0 else "#1a1434"
        d.rectangle([AX, AY + i * ROW_H, AX + 1280 - 1, AY + (i + 1) * ROW_H - 1], fill=band)
    d.line([(AX + 640, AY), (AX + 640, AY + 640 - 1)], fill="#2c2252", width=1)

    # column headers
    col_centers = [AX + s * 160 + 80 for s in range(4)]
    col_colors = ["#d9e8ff", "#ffd166", "#ffb58c", "#8e95ad"]
    for s, state in enumerate(STATES):
        ct(col_centers[s], 127, state.upper(), 15, 700, col_colors[s], anchor="mm", tracking=1.3)
    ct(AX + 640 + 320, 127, "ICON BUTTONS  ·  16 ICONS × 4 STATES  (N / H / P / D ×2)", 15, 700, "#d9e8ff", anchor="mm", tracking=0.9)

    atlas = build_atlas()
    atlas2 = atlas.resize((1280, 640), Image.Resampling.NEAREST)
    canvas.alpha_composite(atlas2, (AX, AY))

    # row labels (left) and icon pairs (right)
    short_use = {
        "cranberry": "red · CTA",
        "pine": "green · positive",
        "ice": "blue · info",
        "gilded": "gold · reward",
        "snowdrift": "snow · neutral",
        "ember": "orange · warning",
        "sugarplum": "purple · special",
        "night": "night · panels",
    }
    for i, role in enumerate(ROLES):
        key = role["key"]
        yc = AY + i * ROW_H + ROW_H // 2
        st = role["states"]["normal"]
        # swatch bar
        sx0, sy0 = 44, yc - 22
        d.rectangle([sx0 - 1, sy0 - 1, sx0 + 8, sy0 + 21], fill="#0b0719")
        d.rectangle([sx0, sy0, sx0 + 7, sy0 + 4], fill=st["hi"])
        d.rectangle([sx0, sy0 + 5, sx0 + 7, sy0 + 15], fill=st["main"])
        d.rectangle([sx0, sy0 + 16, sx0 + 7, sy0 + 20], fill=st["lo"])
        d.rectangle([sx0, sy0, sx0 + 7, sy0 + 20], outline=st["trim_top"], width=1)
        ct(60, yc - 10, ROLE_RU[key][0].upper(), 19, 700, "#fff6e3", anchor="lm")
        ct(60, yc + 10, short_use[key], 13.5, 500, "#90a7d5", anchor="lm")

        keys = PAIR_ROWS[i]
        ct(1492, 127, "ICONS  ·  2 PER ROW", 14, 700, "#ffd166", anchor="lm", tracking=0.9)
        ct(1492, yc, f"{keys[0]}  ·  {keys[1]}", 15, 600, "#dbe6fb", anchor="lm")

    # info cards
    card_y0, card_y1 = 806, 922
    card_w, gap = 528, 24
    cards = [
        (
            "9-SLICE  ·  АДАПТАЦИЯ",
            [
                "Кадр 80×40 · тело 72×32 · поля L20 T12 R20 B12",
                "Тянется только центр; углы и снег остаются 1:1",
                "Контент: padding 14 / 12 / 14 / 12; pressed: +1 px вниз",
            ],
        ),
        (
            "СОСТОЯНИЯ  ·  4 ШТУКИ",
            [
                "normal -> hover: ярче + искры в верхнем правом углу",
                "pressed: фаска инвертирована, подпись/иконка +1 px вниз",
                "disabled: палитра Frost, искр нет; иконки 32×32 без 9-slice",
            ],
        ),
        (
            "ФАЙЛЫ И ФОРМАТ",
            [
                "new_year_ui_atlas.png · @4x.png · new_year_ui_atlas.json",
                "cells/ — 96 отдельных кадров · preview.png · demo.html",
                "8 ролей × 4 состояния + 16 иконок × 4 состояния = 96 кадров",
            ],
        ),
    ]
    for ci, (title, lines) in enumerate(cards):
        x0 = 44 + ci * (card_w + gap)
        pixel_card(d, x0, card_y0, x0 + card_w - 1, card_y1, "#17122f", "#3a2f68", r=7)
        d.line([(x0 + 14, card_y0), (x0 + card_w - 15, card_y0)], fill="#ffd166", width=2)
        ct(x0 + 20, card_y0 + 23, title, 16, 700, "#ffd166", anchor="lm", tracking=1.0)
        for li, line in enumerate(lines):
            ct(x0 + 20, card_y0 + 52 + li * 22, line, 14.2, 500, "#c9d6ee", anchor="lm")

    # footer
    ct(44, 958, "Yuletide UI · v1.0 · шрифт подписей: Handjet Bold (OFL 1.1) · спрайты: оригинальная процедурная графика", 13.5, 500, "#7d91bd", anchor="lm")
    ct(1676, 958, "640×320 native  ·  96 frames  ·  +1 px pressed offset", 13.5, 500, "#7d91bd", anchor="rm")

    return canvas


if __name__ == "__main__":
    img = render_preview()
    img.save(DIST / "preview.png", optimize=True)
    print("preview saved", img.size)
    cat = render_catalog()
    cat.save(DIST / "catalog.png", optimize=True)
    print("catalog saved", cat.size)
