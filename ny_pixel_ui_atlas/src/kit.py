"""Core pixel-art renderer for the Yuletide UI button atlas.

Native resolution, no anti-aliasing, hard pixels only.
All coordinates are in native pixels.
"""
from __future__ import annotations

from dataclasses import dataclass
from typing import Iterable

import numpy as np
from PIL import Image

# ---------------------------------------------------------------------------
# Global constants
# ---------------------------------------------------------------------------
INK = "#150e24"
SNOW_PALETTE = {
    "hi": "#fffdf8",
    "mid": "#e4f3ff",
    "sh": "#9cc4ea",
}
SNOW_PALETTE_DISABLED = {
    "hi": "#f0f3fa",
    "mid": "#d4daea",
    "sh": "#98a1bb",
}
SPARKLE = {"core": "#fffbe2", "arm": "#ffd76a"}

TEXT_CELL = (80, 40)      # 72x32 button body + 4px breathing room on every side
ICON_CELL = (40, 40)      # 32x32 button body + 4px breathing room on every side
BODY_INSET = 4

# Content inside each cell must stay inside the margins below so 9-slice
# stretching never touches decoration. Margins are relative to the 80x40 cell.
NINE_SLICE = {"left": 20, "top": 12, "right": 20, "bottom": 12}
CONTENT_PADDING = {"left": 14, "top": 12, "right": 14, "bottom": 12}

# ---------------------------------------------------------------------------
# Palettes
# ---------------------------------------------------------------------------
FROST = {
    "trim_top": "#c2c6d6",
    "trim_bottom": "#666b82",
    "inner": "#3b3f54",
    "spec": "#858aa2",
    "hi": "#70758c",
    "main": "#565b70",
    "lo": "#484c61",
    "deep": "#3b3f52",
    "text": "#dfe2ee",
    "text_hover": "#eef0f8",
    "text_pressed": "#d5d8e6",
    "text_shadow": "#282b3c",
    "snow": SNOW_PALETTE_DISABLED,
}


def _role(
    name: str,
    title: str,
    use: str,
    normal: dict,
    hover: dict,
    pressed: dict,
    text: dict,
) -> dict:
    return {
        "key": name,
        "title": title,
        "use": use,
        "states": {
            "normal": normal,
            "hover": hover,
            "pressed": pressed,
            "disabled": dict(FROST, snow=SNOW_PALETTE_DISABLED),
        },
        "text": text,
    }


ROLES: list[dict] = [
    _role(
        "cranberry",
        "Red",
        "Primary action / confirm (TZ_GUI red 198,40,40)",
        normal=dict(trim_top="#ffd6c9", trim_bottom="#a86626", inner="#4d142b", spec="#ff8d84", hi="#e53935", main="#c62828", lo="#9c1d37", deep="#71142e", snow=SNOW_PALETTE),
        hover=dict(trim_top="#ffe9df", trim_bottom="#cf8a36", inner="#571731", spec="#ffb3a6", hi="#ef5350", main="#d32f2f", lo="#ad2525", deep="#821919", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#b1722d", trim_bottom="#ffd6c9", inner="#4d142b", p1="#5f1020", p2="#7f1720", p_main="#9f1c1c", p_lip="#bb2b2b", p_lip_hi="#d84242", snow=SNOW_PALETTE),
        text=dict(normal="#fff5f5", hover="#ffffff", pressed="#ffe3e3", disabled="#dfe2ee", shadow="#4a1010"),
    ),
    _role(
        "pine",
        "Green",
        "Secondary / positive action (TZ_GUI green 67,160,71)",
        normal=dict(trim_top="#f9e08d", trim_bottom="#966a2d", inner="#0d3528", spec="#a5d6a7", hi="#66bb6a", main="#43a047", lo="#2e7d32", deep="#1b5e20", snow=SNOW_PALETTE),
        hover=dict(trim_top="#fff1b0", trim_bottom="#b9853a", inner="#124031", spec="#c8e6c9", hi="#81c784", main="#4caf50", lo="#388e3c", deep="#2e7d32", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#a7722f", trim_bottom="#f9e08d", inner="#0d3528", p1="#173d22", p2="#1f4d2a", p_main="#2e7d32", p_lip="#3f9142", p_lip_hi="#5bb85e", snow=SNOW_PALETTE),
        text=dict(normal="#0e2414", hover="#08180c", pressed="#f5fff6", disabled="#dfe2ee", shadow="#a5d6a7", shadow_pressed="#103a18"),
    ),
    _role(
        "ice",
        "Blue",
        "Info / alternative / cool accent (TZ_GUI blue 21,101,192)",
        normal=dict(trim_top="#f6fcff", trim_bottom="#5f8fbf", inner="#0d2b52", spec="#9fe7ff", hi="#42a5f5", main="#1565c0", lo="#0d47a1", deep="#0a3578", snow=SNOW_PALETTE),
        hover=dict(trim_top="#ffffff", trim_bottom="#82b4e0", inner="#10335f", spec="#c4f2ff", hi="#64b5f6", main="#1976d2", lo="#1565c0", deep="#0d47a1", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#6d9dcb", trim_bottom="#f6fcff", inner="#0d2b52", p1="#082447", p2="#0b2e5a", p_main="#0d47a1", p_lip="#1565c0", p_lip_hi="#42a5f5", snow=SNOW_PALETTE),
        text=dict(normal="#f5faff", hover="#ffffff", pressed="#e3f2fd", disabled="#dfe2ee", shadow="#082447"),
    ),
    _role(
        "gilded",
        "Gold",
        "Rewards / shop / premium (TZ_GUI gold 255,193,7)",
        normal=dict(trim_top="#fff7d6", trim_bottom="#b98532", inner="#6a3c15", spec="#fff2a8", hi="#ffd54f", main="#ffc107", lo="#e0a800", deep="#b88600", snow=SNOW_PALETTE),
        hover=dict(trim_top="#fffdf0", trim_bottom="#d6a24a", inner="#7a471a", spec="#fffbd0", hi="#ffe082", main="#ffca28", lo="#ffb300", deep="#cc8f00", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#b07a2d", trim_bottom="#fff7d6", inner="#6a3c15", p1="#8a6500", p2="#a67a00", p_main="#c79100", p_lip="#e0a800", p_lip_hi="#ffd54f", snow=SNOW_PALETTE),
        text=dict(normal="#2a1535", hover="#1c0d26", pressed="#1c0d26", disabled="#dfe2ee", shadow="#fff3c4"),
    ),
    _role(
        "snowdrift",
        "Snow",
        "Neutral / cancel / back / navigation",
        normal=dict(trim_top="#bcd2ef", trim_bottom="#51658c", inner="#2a3657", spec="#ffffff", hi="#f4f9ff", main="#e8f0fa", lo="#b2c4de", deep="#8da3c4", snow=SNOW_PALETTE),
        hover=dict(trim_top="#e1efff", trim_bottom="#6f86b0", inner="#31406a", spec="#ffffff", hi="#ffffff", main="#f5f9ff", lo="#c4d6ed", deep="#9fb4d2", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#5d7198", trim_bottom="#c9dcf3", inner="#2a3657", p1="#748cb0", p2="#859dbd", p_main="#c4d4ea", p_lip="#d4e2f4", p_lip_hi="#eef5ff", snow=SNOW_PALETTE),
        text=dict(normal="#1b2442", hover="#111830", pressed="#1b2442", disabled="#dfe2ee", shadow="#9bb2d2", shadow_hover="#b3c8e4", shadow_pressed="#7f97b9"),
    ),
    _role(
        "ember",
        "Orange",
        "Warning / reset / destructive action (TZ_GUI orange 255,160,0)",
        normal=dict(trim_top="#fff0c2", trim_bottom="#a86a1a", inner="#4a2c0a", spec="#fff3c4", hi="#ffd54f", main="#ffa000", lo="#d48800", deep="#a86800", snow=SNOW_PALETTE),
        hover=dict(trim_top="#fff8d9", trim_bottom="#c58a2a", inner="#5a360c", spec="#fffbe0", hi="#ffe082", main="#ffb300", lo="#e89a00", deep="#b87400", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#b87a1a", trim_bottom="#fff0c2", inner="#4a2c0a", p1="#8a5900", p2="#a36a00", p_main="#cc8000", p_lip="#e69500", p_lip_hi="#ffc04d", snow=SNOW_PALETTE),
        text=dict(normal="#2a1535", hover="#1c0d26", pressed="#1c0d26", disabled="#dfe2ee", shadow="#ffe8a8"),
    ),
    _role(
        "sugarplum",
        "Purple",
        "Special / seasonal / magic / bonus",
        normal=dict(trim_top="#ffd6f5", trim_bottom="#8d4a86", inner="#2f124d", spec="#e59cff", hi="#c073f0", main="#8a3ed2", lo="#682bad", deep="#4a1d83", snow=SNOW_PALETTE),
        hover=dict(trim_top="#ffe7fa", trim_bottom="#a862a0", inner="#371659", spec="#f2b8ff", hi="#d18ff7", main="#964bdf", lo="#7634bc", deep="#572393", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#985293", trim_bottom="#ffd6f5", inner="#2f124d", p1="#270c3f", p2="#37145c", p_main="#5d279b", p_lip="#7736b7", p_lip_hi="#984de0", snow=SNOW_PALETTE),
        text=dict(normal="#fff5fb", hover="#ffffff", pressed="#ffe7f8", disabled="#dfe2ee", shadow="#2c0f46"),
    ),
    _role(
        "night",
        "Night",
        "Dark panels / quiet actions (TZ_GUI background 30,42,56)",
        normal=dict(trim_top="#8fa8c0", trim_bottom="#3b4d63", inner="#0b1118", spec="#6f8aa6", hi="#455a72", main="#1e2a38", lo="#17212c", deep="#101820", snow=SNOW_PALETTE),
        hover=dict(trim_top="#b3c9de", trim_bottom="#526a84", inner="#0f1720", spec="#90aac4", hi="#5c7894", main="#2a3a4d", lo="#223142", deep="#192530", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#3b4d63", trim_bottom="#8fa8c0", inner="#0b1118", p1="#0a1016", p2="#121b24", p_main="#151f2b", p_lip="#1e2a38", p_lip_hi="#34465b", snow=SNOW_PALETTE),
        text=dict(normal="#f0f4f8", hover="#ffffff", pressed="#e8eef5", disabled="#dfe2ee", shadow="#060a0e"),
    ),
]

ROLE_BY_KEY = {r["key"]: r for r in ROLES}
NIGHT = ROLE_BY_KEY["night"]
STATES = ["normal", "hover", "pressed", "disabled"]

# ---------------------------------------------------------------------------
# Snow caps (local body coordinates)
# ---------------------------------------------------------------------------
# Text button body is 72x32. Snow lives strictly inside the left 16px / right
# 16px margins so horizontal 9-slice stretching never touches it.
SNOW_TEXT: dict[str, list[tuple[int, int, str]]] = {
    "hi": [
        # left drift top
        (6, 0), (7, 0), (8, 0), (9, 0), (10, 0), (11, 0),
        (4, 1), (5, 1), (6, 1), (7, 1), (8, 1), (9, 1), (10, 1), (11, 1), (12, 1),
        (5, 2), (6, 2), (7, 2), (8, 2),
        # right drift top
        (60, 0), (61, 0), (62, 0), (63, 0), (64, 0),
        (58, 1), (59, 1), (60, 1), (61, 1), (62, 1), (63, 1), (64, 1),
        (59, 2), (60, 2), (61, 2),
    ],
    "mid": [
        (9, 2), (10, 2), (11, 2), (12, 2), (13, 2), (14, 2),
        (12, 1), (13, 1), (14, 1),
        (62, 2), (63, 2),
        (65, 1), (66, 1),
    ],
    "sh": [
        (8, 3), (9, 3), (10, 3), (11, 3), (12, 3), (13, 3),
        (15, 2), (14, 3),
        (10, 4), (11, 4),
        (64, 2), (65, 2), (66, 2),
        (62, 3), (63, 3), (64, 3), (65, 3),
    ],
}

SNOW_ICON: dict[str, list[tuple[int, int, str]]] = {
    "hi": [
        (4, 0), (5, 0), (6, 0), (7, 0), (8, 0),
        (2, 1), (3, 1), (4, 1), (5, 1), (6, 1), (7, 1),
        (3, 2), (4, 2), (5, 2), (6, 2),
        (24, 0), (25, 0), (26, 0), (27, 0),
        (23, 1), (24, 1), (25, 1), (26, 1), (27, 1), (28, 1),
        (24, 2), (25, 2), (26, 2),
    ],
    "mid": [
        (8, 1), (9, 1),
        (7, 2), (8, 2), (9, 2),
        (28, 1),
    ],
    "sh": [
        (3, 3), (4, 3), (5, 3), (6, 3), (7, 3), (8, 3),
        (9, 2),
        (25, 3), (26, 3), (27, 3), (28, 3), (28, 2),
    ],
}

# ---------------------------------------------------------------------------
# Primitive masks and drawing helpers
# ---------------------------------------------------------------------------
def hex_rgba(color: str, alpha: int = 255) -> tuple[int, int, int, int]:
    c = color.lstrip("#")
    return int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), alpha


def rrect_mask(w: int, h: int, inset: int, radius: int) -> np.ndarray:
    """Concentric pixel rounded rectangle with diagonal staircase corners."""
    mask = np.zeros((h, w), dtype=bool)
    for y in range(inset, h - inset):
        k = min(y - inset, (h - inset - 1) - y)
        off = inset + (max(radius - k, 0))
        if off * 2 < w - 2 * inset:
            mask[y, off : w - off] = True
    return mask


def _paint(img: np.ndarray, x: int, y: int, color: str) -> None:
    if 0 <= x < img.shape[1] and 0 <= y < img.shape[0]:
        img[y, x] = hex_rgba(color)


def _fill_mask(img: np.ndarray, mask: np.ndarray, color: str) -> None:
    img[mask] = hex_rgba(color)


def _draw_chassis(img: np.ndarray, w: int, h: int, offset: tuple[int, int], st: dict, state: str, radius: int = 4) -> None:
    """Draw ink outline, metal trim ring, inner dark ring and banded enamel fill."""
    ox, oy = offset
    sub = np.zeros((h, w, 4), dtype=np.uint8)

    # Layer 0: ink outline
    m0 = rrect_mask(w, h, 0, radius)
    _fill_mask(sub, m0, INK)

    # Layer 1: metal trim ring, lit from top-left
    r1 = max(radius - 1, 0)
    m1 = rrect_mask(w, h, 1, r1)
    trim_top = st["trim_top"]
    trim_bottom = st["trim_bottom"]
    ys, xs = np.nonzero(m1)
    for y, x in zip(ys, xs):
        if not m1[y - 1, x]:
            c = trim_top
        elif not m1[y, x - 1]:
            c = trim_top
        elif not m1[y + 1, x]:
            c = trim_bottom
        elif not m1[y, x + 1]:
            c = trim_bottom
        else:
            c = trim_bottom
        sub[y, x] = hex_rgba(c)

    # Layer 2: dark inner ring
    r2 = max(radius - 2, 0)
    m2 = rrect_mask(w, h, 2, r2)
    _fill_mask(sub, m2, st["inner"])

    # Layer 3: enamel fill, horizontal lighting bands
    r3 = max(radius - 3, 0)
    m3 = rrect_mask(w, h, 3, r3)
    if state == "pressed":
        bands = [
            (3, 3, st["p1"]),
            (4, 4, st["p2"]),
            (5, h - 8, st["p_main"]),
            (h - 7, h - 5, st["p_lip"]),
            (h - 4, h - 4, st["p_lip_hi"]),
        ]
    else:
        bands = [
            (3, 3, st["spec"]),
            (4, 4, st["hi"]),
            (5, h - 7, st["main"]),
            (h - 6, h - 5, st["lo"]),
            (h -4, h - 4, st["deep"]),
        ]
    for y0, y1, color in bands:
        rows = slice(y0, y1 + 1)
        sub[rows, :][m3[rows, :]] = hex_rgba(color)

    img[oy : oy + h, ox : ox + w] = sub


def _draw_snow(img: np.ndarray, snow_map: dict[str, list[tuple[int, int]]], offset: tuple[int, int], palette: dict[str, str]) -> None:
    ox, oy = offset
    for key in ("sh", "mid", "hi"):
        for x, y in snow_map[key]:
            _paint(img, ox + x, oy + y, palette[key])


def _draw_sparkles(img: np.ndarray, cells: Iterable[tuple[int, int]], kind: str = "big") -> None:
    """Tiny four-point twinkle drawn in the cell padding (outside the body)."""
    for cx, cy in cells:
        if kind == "big":
            _paint(img, cx, cy, SPARKLE["core"])
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                _paint(img, cx + dx, cy + dy, SPARKLE["arm"])
        else:
            _paint(img, cx, cy, SPARKLE["core"])


# ---------------------------------------------------------------------------
# Text buttons: 72x32 body centered in an 80x40 frame
# ---------------------------------------------------------------------------
def render_text_button(role_key: str, state: str) -> Image.Image:
    role = ROLE_BY_KEY[role_key]
    st = role["states"][state]
    cw, ch = TEXT_CELL
    img = np.zeros((ch, cw, 4), dtype=np.uint8)
    offset = (BODY_INSET, BODY_INSET)
    _draw_chassis(img, 72, 32, offset, st, state, radius=4)
    _draw_snow(img, SNOW_TEXT, offset, st["snow"])
    if state == "hover":
        # twinkles live in the cell padding, never in the 9-slice centre
        _draw_sparkles(img, [(77, 2)], "big")
        _draw_sparkles(img, [(74, 0)], "small")
    return Image.fromarray(img, "RGBA")


# ---------------------------------------------------------------------------
# Icon buttons: 32x32 body centered in a 40x40 frame
# ---------------------------------------------------------------------------
GLYPH_COLORS = {
    "cream": {"normal": ("#fff1d6", "#fffdf5"), "hover": ("#fff8e8", "#ffffff"), "pressed": ("#f2dfc0", "#fff3dc")},
    "gold": {"normal": ("#ffd166", "#fff4b8"), "hover": ("#ffde85", "#fffbe0"), "pressed": ("#eab64e", "#ffd978")},
    "coral": {"normal": ("#ff8a78", "#ffd0c6"), "hover": ("#ffa392", "#ffe3dc"), "pressed": ("#ed7564", "#ffb3a6")},
    "mint": {"normal": ("#8cebb8", "#dcffec"), "hover": ("#a9f4cb", "#effff6"), "pressed": ("#74d3a1", "#c1f5d9")},
    "ice": {"normal": ("#9fdcff", "#e2f6ff"), "hover": ("#bce9ff", "#f4fcff"), "pressed": ("#86c3e8", "#c9edff")},
    "pink": {"normal": ("#f3b0ff", "#ffe3ff"), "hover": ("#f9c8ff", "#fff2ff"), "pressed": ("#d996e8", "#f7ceff")},
}
GLYPH_DISABLED = ("#c9cdde", "#e6e8f2")
ACCENT_DISABLED = "#b4b9cb"
ACCENTS = {
    "normal": "#ff7f6e",
    "hover": "#ff9a88",
    "pressed": "#ea6f5f",
    "disabled": ACCENT_DISABLED,
}

# 16x16 glyphs. '#' = main glyph colour, 'o' = accent (ribbon), '.' = transparent.
ICON_GRIDS: dict[str, list[str]] = {
    "play": [
        "................",
        "................",
        "..##............",
        "..####..........",
        "..######........",
        "..########......",
        "..##########....",
        "..############..",
        "..############..",
        "..##########....",
        "..########......",
        "..######........",
        "..####..........",
        "..##............",
        "................",
        "................",
    ],
    "gamepad": [
        "................",
        "................",
        "..####....####..",
        ".######..######.",
        "################",
        "##..o.##.oo...##",
        "##.ooo##.oo...##",
        "##..o.##......##",
        "################",
        ".##############.",
        "..############..",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "back": [
        "................",
        ".......##.......",
        "......##........",
        ".....##.........",
        "....##..........",
        "...##...........",
        "..#############.",
        ".##############.",
        ".##############.",
        "..#############.",
        "...##...........",
        "....##..........",
        ".....##.........",
        "......##........",
        ".......##.......",
        "................",
    ],
    "close": [
        "................",
        "................",
        "..##........##..",
        "..###......###..",
        "...###....###...",
        "....###..###....",
        ".....######.....",
        "......####......",
        "......####......",
        ".....######.....",
        "....###..###....",
        "...###....###...",
        "..###......###..",
        "..##........##..",
        "................",
        "................",
    ],
    "settings": [
        "................",
        ".......##.......",
        ".......##.......",
        "...#..####..#...",
        "..############..",
        "...##########...",
        "...##########...",
        "..####....####..",
        ".#####....#####.",
        ".#####....#####.",
        "..####....####..",
        "...##########...",
        "...##########...",
        "..############..",
        "...#..####..#...",
        ".......##.......",
    ],
    "users": [
        "................",
        "...###....###...",
        "..#####..#####..",
        "..#####..#####..",
        "...###....###...",
        "..#####..#####..",
        ".######..######.",
        ".######..######.",
        "..#####..#####..",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "sound_on": [
        "................",
        "................",
        "................",
        "......##..##....",
        ".....###..###...",
        "....####.##.##..",
        ".#######.##..##.",
        ".#######.##..##.",
        ".#######.##..##.",
        ".#######.##..##.",
        "....####.##..##.",
        ".....###..###...",
        "......##..##....",
        "................",
        "................",
        "................",
    ],
    "sound_off": [
        "................",
        "................",
        "................",
        "......##........",
        ".....###........",
        "....####.##..##.",
        ".#######.##..##.",
        ".#######..####..",
        ".#######..####..",
        ".#######.##..##.",
        "....####.##..##.",
        ".....###........",
        "......##........",
        "................",
        "................",
        "................",
    ],
    "music": [
        "................",
        "................",
        ".....#########..",
        ".....#########..",
        ".....##......##.",
        ".....##......##.",
        ".....##......##.",
        ".....##......##.",
        ".....##...####..",
        ".....##..#####..",
        "...####..#####..",
        "..#####..####...",
        "..#####.........",
        "..####..........",
        "................",
        "................",
    ],
    "info": [
        "................",
        ".....######.....",
        "...##......##...",
        "..##........##..",
        ".##....##....##.",
        ".##....##....##.",
        ".##..........##.",
        ".##....##....##.",
        ".##....##....##.",
        ".##....##....##.",
        ".##.....##...##.",
        "..##........##..",
        "...##......##...",
        ".....######.....",
        "................",
        "................",
    ],
    "check": [
        "................",
        "................",
        "................",
        "............###.",
        "............###.",
        "...........####.",
        "..........####..",
        ".###.....####...",
        ".####...####....",
        ".#####.####.....",
        "..########......",
        "...######.......",
        "....#####.......",
        ".....###........",
        "................",
        "................",
    ],
    "plus": [
        "................",
        "................",
        "......####......",
        "......####......",
        "......####......",
        "......####......",
        "..############..",
        ".##############.",
        ".##############.",
        "..############..",
        "......####......",
        "......####......",
        "......####......",
        "......####......",
        "................",
        "................",
    ],
    "minus": [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "..############..",
        ".##############.",
        ".##############.",
        "..############..",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
    "gift": [
        "................",
        "..oooo....oooo..",
        ".oooooo..oooooo.",
        ".oooooo..oooooo.",
        "..oooo.oo.oooo..",
        ".###############",
        ".######oo######.",
        "..#####oo#####..",
        "..#####oo#####..",
        "..#####oo#####..",
        "..#####oo#####..",
        "..#####oo#####..",
        "..#####oo#####..",
        "..#####oo#####..",
        "...####oo####...",
        "................",
    ],
    "star": [
        "................",
        ".......##.......",
        ".......##.......",
        "......####......",
        "......####......",
        ".....######.....",
        ".##############.",
        "################",
        ".##############.",
        "..############..",
        "...##########...",
        "...####..####...",
        "..####....####..",
        "..###......###..",
        ".###........###.",
        "................",
    ],
    "lock": [
        "................",
        ".....######.....",
        "....##....##....",
        "....##....##....",
        "....##....##....",
        "....##....##....",
        "..############..",
        "..############..",
        "..#####..#####..",
        "..####....####..",
        "..####....####..",
        "..#####..#####..",
        "..#####..#####..",
        "..############..",
        "...##########...",
        "................",
    ],
}
ICON_GRID_ACCENTS = {"gift"}


@dataclass(frozen=True)
class IconSpec:
    key: str
    title: str
    color: str
    use: str


ICON_SPECS: list[IconSpec] = [
    IconSpec("play", "Play / Start", "gold", "Primary media / start action"),
    IconSpec("gamepad", "Controls", "cream", "Controls window, keyboard/gamepad"),
    IconSpec("back", "Back / Previous", "cream", "Navigation"),
    IconSpec("close", "Close / Cancel", "coral", "Window close, dismiss"),
    IconSpec("settings", "Settings", "ice", "Options, configuration"),
    IconSpec("users", "Invite friends", "cream", "Invite friends / co-op"),
    IconSpec("sound_on", "Sound On", "mint", "SFX enabled"),
    IconSpec("sound_off", "Sound Off", "coral", "SFX muted"),
    IconSpec("music", "Music", "pink", "Music toggle / track"),
    IconSpec("info", "Info / Help", "ice", "Tooltip, details, rules"),
    IconSpec("check", "Confirm / Check", "mint", "Accept, complete, done"),
    IconSpec("plus", "Plus / Add", "mint", "Increment, add item"),
    IconSpec("minus", "Minus / Remove", "cream", "Decrement, remove item"),
    IconSpec("gift", "Gift / Rewards", "gold", "Daily reward, presents, shop"),
    IconSpec("star", "Star / Favorite", "gold", "Rating, favorites, achievements"),
    IconSpec("lock", "Lock", "cream", "Locked content, premium gate"),
]


def _render_glyph(icon_key: str, state: str) -> np.ndarray | None:
    """Return 16x16 RGBA glyph array, or None for blank cells."""
    grid = ICON_GRIDS[icon_key]
    spec = next(s for s in ICON_SPECS if s.key == icon_key)
    if state == "disabled":
        main, hi = GLYPH_DISABLED
    else:
        main, hi = GLYPH_COLORS[spec.color][state]
    accent = ACCENTS[state]

    g = np.zeros((16, 16, 4), dtype=np.uint8)
    filled = [[ch != "." for ch in row] for row in grid]
    for y in range(16):
        for x in range(16):
            ch = grid[y][x]
            if ch == ".":
                continue
            if ch == "o":
                g[y, x] = hex_rgba(accent)
                continue
            above = y > 0 and filled[y - 1][x]
            g[y, x] = hex_rgba(hi if not above else main)
    return g


def render_icon_button(icon_key: str, state: str) -> Image.Image:
    cw, ch = ICON_CELL
    img = np.zeros((ch, cw, 4), dtype=np.uint8)
    offset = (BODY_INSET, BODY_INSET)
    st = NIGHT["states"][state]
    _draw_chassis(img, 32, 32, offset, st, state, radius=3)
    _draw_snow(img, SNOW_ICON, offset, st["snow"])
    glyph = _render_glyph(icon_key, state)
    dx, dy = offset[0] + 8, offset[1] + 8
    if state == "pressed":
        dy += 1
    # paste glyph over the button face (transparent glyph pixels are skipped)
    alpha = glyph[:, :, 3] > 0
    region = img[dy : dy + 16, dx : dx + 16]
    region[alpha] = glyph[alpha]
    if state == "hover":
        _draw_sparkles(img, [(38, 2)], "big")
        _draw_sparkles(img, [(36, 0)], "small")
    return Image.fromarray(img, "RGBA")


# ---------------------------------------------------------------------------
# Atlas layout
# ---------------------------------------------------------------------------
ATLAS_W, ATLAS_H = 640, 320
TEXT_BLOCK_W = 320
ICON_BLOCK_X = 320


def atlas_frames() -> list[dict]:
    frames: list[dict] = []
    for r_idx, role in enumerate(ROLES):
        for s_idx, state in enumerate(STATES):
            frames.append(
                {
                    "name": f"button_{role['key']}_{state}",
                    "group": "text_button",
                    "role": role["key"],
                    "state": state,
                    "x": s_idx * TEXT_CELL[0],
                    "y": r_idx * TEXT_CELL[1],
                    "w": TEXT_CELL[0],
                    "h": TEXT_CELL[1],
                    "nineSlice": dict(NINE_SLICE),
                    "contentOffset": {"x": 0, "y": 1} if state == "pressed" else {"x": 0, "y": 0},
                }
            )
    for i_idx, spec in enumerate(ICON_SPECS):
        pair_row, pair_pos = divmod(i_idx, 2)
        for s_idx, state in enumerate(STATES):
            col = pair_pos * 4 + s_idx
            frames.append(
                {
                    "name": f"icon_{spec.key}_{state}",
                    "group": "icon_button",
                    "icon": spec.key,
                    "state": state,
                    "x": ICON_BLOCK_X + col * ICON_CELL[0],
                    "y": pair_row * ICON_CELL[1],
                    "w": ICON_CELL[0],
                    "h": ICON_CELL[1],
                    "nineSlice": None,
                    "contentOffset": {"x": 0, "y": 0},  # pressed glyph is already shifted inside the cell
                }
            )
    return frames


def build_atlas() -> Image.Image:
    atlas = Image.new("RGBA", (ATLAS_W, ATLAS_H), (0, 0, 0, 0))
    for r_idx, role in enumerate(ROLES):
        for s_idx, state in enumerate(STATES):
            atlas.alpha_composite(render_text_button(role["key"], state), (s_idx * TEXT_CELL[0], r_idx * TEXT_CELL[1]))
    for i_idx, spec in enumerate(ICON_SPECS):
        pair_row, pair_pos = divmod(i_idx, 2)
        for s_idx, state in enumerate(STATES):
            col = pair_pos * 4 + s_idx
            atlas.alpha_composite(render_icon_button(spec.key, state), (ICON_BLOCK_X + col * ICON_CELL[0], pair_row * ICON_CELL[1]))
    return atlas


if __name__ == "__main__":
    atlas = build_atlas()
    atlas.save("dist/_preview_atlas_check.png")
    print("atlas check saved", atlas.size)
