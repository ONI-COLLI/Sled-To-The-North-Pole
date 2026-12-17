"""Builds the final atlas, machine-readable metadata and per-cell PNG files."""
from __future__ import annotations

import json
import shutil
from pathlib import Path

import numpy as np
from PIL import Image

from kit import (
    ATLAS_H,
    ATLAS_W,
    CONTENT_PADDING,
    ICON_BLOCK_X,
    ICON_CELL,
    ICON_SPECS,
    NINE_SLICE,
    ROLES,
    ROLE_BY_KEY,
    SNOW_PALETTE,
    SNOW_PALETTE_DISABLED,
    SPARKLE,
    STATES,
    TEXT_CELL,
    FROST,
    INK,
    NIGHT,
    GLYPH_COLORS,
    GLYPH_DISABLED,
    ICON_GRIDS,
    atlas_frames,
    build_atlas,
    render_icon_button,
    render_text_button,
)

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
CELLS = DIST / "cells"
FONTS_OUT = DIST / "fonts"

ROLE_RU = {
    "cranberry": ("Красная", "Главное действие, подтверждение; цвет ТЗ 198,40,40"),
    "pine": ("Зелёная", "Позитивное действие, «Продолжить»; цвет ТЗ 67,160,71"),
    "ice": ("Синяя", "Информация, альтернатива; цвет ТЗ 21,101,192"),
    "gilded": ("Золото", "Награды, магазин, премиум; цвет ТЗ 255,193,7"),
    "snowdrift": ("Снег", "Нейтральное действие: «Назад», «Отмена»"),
    "ember": ("Оранжевая", "Предупреждение, сброс; цвет ТЗ 255,160,0"),
    "sugarplum": ("Фиолетовая", "Сезонное и особенное: бонусы, ивент"),
    "night": ("Ночь", "Тёмные панели и тихие кнопки; фон ТЗ 30,42,56"),
}

ROLE_GUI = {
    "cranberry": "red",
    "pine": "green",
    "ice": "blue",
    "gilded": "gold",
    "snowdrift": "snow",
    "ember": "orange",
    "sugarplum": "purple",
    "night": "night",
}

ICON_RU = {
    "play": ("Играть", "Запуск, старт"),
    "gamepad": ("Управление", "Окно управления, клавиатура/геймпад"),
    "back": ("Назад", "Навигация назад"),
    "close": ("Закрыть", "Закрыть окно, отменить"),
    "settings": ("Настройки", "Опции, конфигурация"),
    "users": ("Друзья", "Пригласить друзей, кооп"),
    "sound_on": ("Звук вкл.", "Звуковые эффекты включены"),
    "sound_off": ("Звук выкл.", "Звук выключен"),
    "music": ("Музыка", "Переключатель музыки, трек"),
    "info": ("Инфо", "Подсказка, правила, детали"),
    "check": ("Подтвердить", "Принять, готово, выполнено"),
    "plus": ("Плюс", "Увеличить, добавить"),
    "minus": ("Минус", "Уменьшить, убрать"),
    "gift": ("Подарок", "Награда, подарки, магазин"),
    "star": ("Звезда", "Рейтинг, избранное, достижения"),
    "lock": ("Замок", "Закрытый контент, премиум-доступ"),
}

PAIR_ROWS = [[ICON_SPECS[i].key, ICON_SPECS[i + 1].key] for i in range(0, len(ICON_SPECS), 2)]


def text_shadow_for(role: dict, state: str) -> str:
    if state == "disabled":
        return FROST["text_shadow"]
    t = role["text"]
    return t.get(f"shadow_{state}", t["shadow"])


def build_metadata() -> dict:
    roles_meta = []
    for role in ROLES:
        key = role["key"]
        name_ru, use_ru = ROLE_RU[key]
        text_by_state = {}
        for state in STATES:
            if state == "disabled":
                color = FROST["text"]
                shadow = FROST["text_shadow"]
            else:
                color = role["text"][state]
                shadow = text_shadow_for(role, state)
            text_by_state[state] = {"color": color, "shadow": shadow}
        roles_meta.append(
            {
                "key": key,
                "guiRole": ROLE_GUI[key],
                "title": role["title"],
                "titleRu": name_ru,
                "use": role["use"],
                "useRu": use_ru,
                "text": text_by_state,
                "palette": {state: {k: v for k, v in st.items() if k != "snow"} for state, st in role["states"].items()},
            }
        )

    icons_meta = []
    for spec in ICON_SPECS:
        name_ru, use_ru = ICON_RU[spec.key]
        icons_meta.append(
            {
                "key": spec.key,
                "title": spec.title,
                "titleRu": name_ru,
                "use": spec.use,
                "useRu": use_ru,
                "glyphColor": spec.color,
                "glyphPalette": GLYPH_COLORS[spec.color],
                "hasAccent": spec.key == "gift",
            }
        )

    frames = atlas_frames()
    for frame in frames:
        frame["file"] = f"cells/{frame['name']}.png"
        frame["rotated"] = False
        frame["trimmed"] = False
        frame["sourceSize"] = {"w": frame["w"], "h": frame["h"]}
        frame["spriteSourceSize"] = {"x": 0, "y": 0, "w": frame["w"], "h": frame["h"]}
        frame["pivot"] = {"x": 0.5, "y": 0.5}

    meta = {
        "name": "Yuletide UI — New Year Pixel Button Atlas",
        "version": "1.0.0",
        "image": "new_year_ui_atlas.png",
        "image4x": "new_year_ui_atlas@4x.png",
        "size": {"w": ATLAS_W, "h": ATLAS_H},
        "nativeScale": 1,
        "recommendedIntegerScales": [2, 3, 4],
        "format": "RGBA8888",
        "filtering": "nearest",
        "style": "Yuletide enamel: ink outline, metal trim ring, dark inner seam, banded enamel fill, snow caps on top corners, hover twinkles.",
        "states": STATES,
        "counts": {
            "frames": len(frames),
            "textButtons": len(ROLES) * len(STATES),
            "iconButtons": len(ICON_SPECS) * len(STATES),
            "roles": len(ROLES),
            "icons": len(ICON_SPECS),
        },
        "textButton": {
            "cell": {"w": TEXT_CELL[0], "h": TEXT_CELL[1]},
            "body": {"w": 72, "h": 32},
            "bodyInset": 4,
            "nineSlice": dict(NINE_SLICE),
            "nineSliceMode": "stretch centre, keep corners 1:1",
            "recommendedMinFrame": {"w": 64, "h": 40},
            "contentPadding": dict(CONTENT_PADDING),
            "contentSizeAtNative": {
                "w": TEXT_CELL[0] - CONTENT_PADDING["left"] - CONTENT_PADDING["right"],
                "h": TEXT_CELL[1] - CONTENT_PADDING["top"] - CONTENT_PADDING["bottom"],
            },
            "labelShiftPressed": {"x": 0, "y": 1},
            "labelFontNativePx": 12,
            "note": "Scale border-image/9-slice margins by the same factor as the frame. Stretch only the centre slice. Place the label in the padded content box and shift it down by 1 native pixel when state is pressed.",
        },
        "iconButton": {
            "cell": {"w": ICON_CELL[0], "h": ICON_CELL[1]},
            "body": {"w": 32, "h": 32},
            "bodyInset": 4,
            "nineSlice": None,
            "iconCanvas": {"w": 16, "h": 16},
            "iconOffsetInCell": {"x": 12, "y": 12},
            "contentOffsetPressed": {"x": 0, "y": 1},
            "note": "Do not 9-slice icons. Draw the square cell at an integer scale. Baked glyph shifts down 1 native pixel in pressed state.",
        },
        "sheetLayout": {
            "textBlock": {
                "x": 0,
                "y": 0,
                "w": 320,
                "h": 320,
                "cell": {"w": 80, "h": 40},
                "columns": STATES,
                "rows": [r["key"] for r in ROLES],
            },
            "iconBlock": {
                "x": ICON_BLOCK_X,
                "y": 0,
                "w": 320,
                "h": 320,
                "cell": {"w": 40, "h": 40},
                "columnsPerIcon": 4,
                "pairsPerRow": 2,
                "stateOrder": STATES,
                "pairs": PAIR_ROWS,
            },
        },
        "shared": {
            "ink": INK,
            "snow": SNOW_PALETTE,
            "snowDisabled": SNOW_PALETTE_DISABLED,
            "sparkle": SPARKLE,
            "frostDisabled": {k: v for k, v in FROST.items() if k != "snow"},
            "iconButtonBase": "night",
            "glyphDisabled": {"main": GLYPH_DISABLED[0], "highlight": GLYPH_DISABLED[1]},
            "iconAccents": {"normal": "#ff7f6e", "hover": "#ff9a88", "pressed": "#ea6f5f", "disabled": "#b4b9cb"},
        },
    }
    return {"meta": meta, "roles": roles_meta, "icons": icons_meta, "frames": frames}


def main() -> None:
    DIST.mkdir(exist_ok=True)
    if CELLS.exists():
        shutil.rmtree(CELLS)
    CELLS.mkdir(parents=True, exist_ok=True)
    FONTS_OUT.mkdir(exist_ok=True)

    atlas = build_atlas()
    atlas.save(DIST / "new_year_ui_atlas.png", optimize=True)
    atlas.resize((ATLAS_W * 4, ATLAS_H * 4), Image.Resampling.NEAREST).save(DIST / "new_year_ui_atlas@4x.png", optimize=True)

    # individual frames (same rectangles as atlas.json / cells in metadata)
    for role in ROLES:
        for state in STATES:
            img = render_text_button(role["key"], state)
            img.save(CELLS / f"button_{role['key']}_{state}.png", optimize=True)
    for spec in ICON_SPECS:
        for state in STATES:
            img = render_icon_button(spec.key, state)
            img.save(CELLS / f"icon_{spec.key}_{state}.png", optimize=True)

    metadata = build_metadata()
    (DIST / "new_year_ui_atlas.json").write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    # ship the preview font with its license so demo.html / preview stay portable
    font_src = ROOT / "assets" / "fonts" / "PixelifySans.ttf"
    shutil.copy2(font_src, FONTS_OUT / "PixelifySans.ttf")
    ofl = ROOT / "assets" / "fonts" / "OFL.txt"
    if ofl.exists():
        shutil.copy2(ofl, FONTS_OUT / "OFL.txt")

    # small palette dump for README / checks
    colors = {}
    rgba = np.asarray(atlas).reshape(-1, 4)
    for r, g, b, a in rgba:
        if a == 0:
            continue
        hx = "#%02x%02x%02x" % (int(r), int(g), int(b))
        colors[hx] = colors.get(hx, 0) + 1
    payload = {
        "uniqueOpaqueColors": len(colors),
        "colors": [f"{k} ({v}px)" for k, v in sorted(colors.items())],
    }
    (DIST / "palette.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print("atlas:", atlas.size, "frames:", len(metadata["frames"]), "opaque colors:", len(colors))


if __name__ == "__main__":
    main()
