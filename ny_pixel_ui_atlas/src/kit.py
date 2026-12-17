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
        "Cranberry",
        "Primary CTA: Play, Start, Confirm",
        normal=dict(trim_top="#ffe48c", trim_bottom="#a86626", inner="#4d142b", spec="#ff8d84", hi="#f1595f", main="#c92c43", lo="#9c1d37", deep="#71142e", snow=SNOW_PALETTE),
        hover=dict(trim_top="#fff3b5", trim_bottom="#cf8a36", inner="#571731", spec="#ffb3a6", hi="#ff8178", main="#d03349", lo="#ad2541", deep="#821935", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#b1722d", trim_bottom="#ffe48c", inner="#4d142b", p1="#5f1028", p2="#7f1732", p_main="#991c38", p_lip="#bb2b45", p_lip_hi="#d84255", snow=SNOW_PALETTE),
        text=dict(normal="#fff6e3", hover="#fffaf2", pressed="#ffe9d6", disabled="#dfe2ee", shadow="#4a1026"),
    ),
    _role(
        "pine",
        "Pine",
        "Secondary / confirm / positive action",
        normal=dict(trim_top="#f9e08d", trim_bottom="#966a2d", inner="#0d3528", spec="#6fe3a6", hi="#3fbd7e", main="#18774d", lo="#10593f", deep="#0b422f", snow=SNOW_PALETTE),
        hover=dict(trim_top="#fff1b0", trim_bottom="#b9853a", inner="#124031", spec="#95f2c0", hi="#5ad198", main="#1b7c51", lo="#146348", deep="#0e4b36", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#a7722f", trim_bottom="#f9e08d", inner="#0d3528", p1="#082b20", p2="#0c382a", p_main="#10543c", p_lip="#176a49", p_lip_hi="#22875c", snow=SNOW_PALETTE),
        text=dict(normal="#fff6e3", hover="#fffaf2", pressed="#ffeede", disabled="#dfe2ee", shadow="#08291f"),
    ),
    _role(
        "ice",
        "Ice",
        "Info / alternative / cool accent",
        normal=dict(trim_top="#f6fcff", trim_bottom="#5f8fbf", inner="#102b52", spec="#9fe7ff", hi="#63c5f3", main="#2170bb", lo="#175696", deep="#113f74", snow=SNOW_PALETTE),
        hover=dict(trim_top="#ffffff", trim_bottom="#82b4e0", inner="#14335f", spec="#c4f2ff", hi="#83d6fa", main="#2475c0", lo="#1b66aa", deep="#154a86", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#6d9dcb", trim_bottom="#f6fcff", inner="#102b52", p1="#0d2b4f", p2="#123a66", p_main="#175696", p_lip="#1f69ad", p_lip_hi="#2c86cf", snow=SNOW_PALETTE),
        text=dict(normal="#fffaf0", hover="#ffffff", pressed="#eff8ff", disabled="#dfe2ee", shadow="#0c2749"),
    ),
    _role(
        "gilded",
        "Gilded",
        "Rewards / shop / premium / event",
        normal=dict(trim_top="#fff7d6", trim_bottom="#b98532", inner="#6a3c15", spec="#fff2a8", hi="#ffdc6a", main="#ecb23a", lo="#bd7c20", deep="#8a5618", snow=SNOW_PALETTE),
        hover=dict(trim_top="#fffdf0", trim_bottom="#d6a24a", inner="#7a471a", spec="#fffbd0", hi="#ffe98a", main="#f4bf46", lo="#c98827", deep="#99601c", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#b07a2d", trim_bottom="#fff7d6", inner="#6a3c15", p1="#54300f", p2="#6f4016", p_main="#b4781f", p_lip="#cf9028", p_lip_hi="#e7ad3c", snow=SNOW_PALETTE),
        text=dict(normal="#2a1535", hover="#1c0d26", pressed="#1c0d26", disabled="#dfe2ee", shadow="#ffec9e"),
    ),
    _role(
        "snowdrift",
        "Snowdrift",
        "Neutral / cancel / back / navigation",
        normal=dict(trim_top="#bcd2ef", trim_bottom="#51658c", inner="#2a3657", spec="#ffffff", hi="#f4f9ff", main="#dbe7f6", lo="#b2c4de", deep="#8da3c4", snow=SNOW_PALETTE),
        hover=dict(trim_top="#e1efff", trim_bottom="#6f86b0", inner="#31406a", spec="#ffffff", hi="#ffffff", main="#e9f2fe", lo="#c4d6ed", deep="#9fb4d2", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#5d7198", trim_bottom="#c9dcf3", inner="#2a3657", p1="#748cb0", p2="#859dbd", p_main="#a9bdd9", p_lip="#c4d6ea", p_lip_hi="#e0ecfa", snow=SNOW_PALETTE),
        text=dict(normal="#1b2442", hover="#111830", pressed="#1b2442", disabled="#dfe2ee", shadow="#9bb2d2", shadow_hover="#b3c8e4", shadow_pressed="#7f97b9"),
    ),
    _role(
        "ember",
        "Ember",
        "Danger / destructive / quit without saving",
        normal=dict(trim_top="#ffd08a", trim_bottom="#8f3a1c", inner="#250b1b", spec="#b35572", hi="#853652", main="#5e233b", lo="#42162b", deep="#2c0d1d", snow=SNOW_PALETTE),
        hover=dict(trim_top="#ffe0ad", trim_bottom="#b54d23", inner="#310d22", spec="#cf6e88", hi="#a04462", main="#7a2d4a", lo="#571c37", deep="#3b1127", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#9e4420", trim_bottom="#ffd08a", inner="#250b1b", p1="#1c0713", p2="#2a0c1c", p_main="#3f1429", p_lip="#561d36", p_lip_hi="#742c49", snow=SNOW_PALETTE),
        text=dict(normal="#ffeedf", hover="#ffffff", pressed="#ffe3d0", disabled="#dfe2ee", shadow="#1c0712"),
    ),
    _role(
        "sugarplum",
        "Sugarplum",
        "Special / seasonal / magic / bonus",
        normal=dict(trim_top="#ffd6f5", trim_bottom="#8d4a86", inner="#2f124d", spec="#e59cff", hi="#c073f0", main="#8a3ed2", lo="#682bad", deep="#4a1d83", snow=SNOW_PALETTE),
        hover=dict(trim_top="#ffe7fa", trim_bottom="#a862a0", inner="#371659", spec="#f2b8ff", hi="#d18ff7", main="#964bdf", lo="#7634bc", deep="#572393", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#985293", trim_bottom="#ffd6f5", inner="#2f124d", p1="#270c3f", p2="#37145c", p_main="#5d279b", p_lip="#7736b7", p_lip_hi="#984de0", snow=SNOW_PALETTE),
        text=dict(normal="#fff5fb", hover="#ffffff", pressed="#ffe7f8", disabled="#dfe2ee", shadow="#2c0f46"),
    ),
    _role(
        "night",
        "Night",
        "Tertiary / dark UI / quiet actions (matches icon buttons)",
        normal=dict(trim_top="#cfe6ff", trim_bottom="#3d5687", inner="#0f0c24", spec="#6f6bbd", hi="#4d4a97", main="#2f2b60", lo="#211d48", deep="#161334", snow=SNOW_PALETTE),
        hover=dict(trim_top="#eef8ff", trim_bottom="#5877ad", inner="#151130", spec="#8f8bdb", hi="#6460b8", main="#3d3878", lo="#2a2559", deep="#1c1840", snow=SNOW_PALETTE),
        pressed=dict(trim_top="#486494", trim_bottom="#cfe6ff", inner="#0f0c24", p1="#0a0819", p2="#12102b", p_main="#211d48", p_lip="#2d2860", p_lip_hi="#423c80", snow=SNOW_PALETTE),
        text=dict(normal="#fff4dc", hover="#ffffff", pressed="#ffebd0", disabled="#dfe2ee", shadow="#0a081a"),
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
    "pause": [
        "................",
        "................",
        "...####..####...",
        "...####..####...",
        "...####..####...",
        "...####..####...",
        "...####..####...",
        "...####..####...",
        "...####..####...",
        "...####..####...",
        "...####..####...",
        "...####..####...",
        "...####..####...",
        "...####..####...",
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
    "home": [
        "................",
        ".......##.......",
        "......####......",
        ".....######.....",
        "....########....",
        "...##########...",
        "..############..",
        ".##############.",
        "..############..",
        "...##########...",
        "...###....###...",
        "...###....###...",
        "...###....###...",
        "...###....###...",
        "...###....###...",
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
        "................",
        "......####......",
        "....########....",
        "...###.##.###...",
        "...##..##..##...",
        "..##........##..",
        "..##...##...##..",
        "..##...##...##..",
        "..##...##...##..",
        "..##...##...##..",
        "...##.####.##...",
        "....########....",
        "......####......",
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
    IconSpec("pause", "Pause", "cream", "Pause game or timer"),
    IconSpec("back", "Back / Previous", "cream", "Navigation"),
    IconSpec("close", "Close / Cancel", "coral", "Window close, dismiss"),
    IconSpec("settings", "Settings", "ice", "Options, configuration"),
    IconSpec("home", "Home / Menu", "cream", "Return to main menu"),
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
                    "contentOffset": {"x": 0, "y": 1} if state == "pressed" else {"x": 0, "y": 0},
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
