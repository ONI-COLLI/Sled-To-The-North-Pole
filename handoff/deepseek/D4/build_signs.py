#!/usr/bin/env python3
"""D4: тексты для табличек.

Собирает все детали с `Board` / `SignYellow` из `Models/*/manifest.json`
и пишет `signs.csv` для импорта. Размеры досок берутся из Blender-скриптов
(`blender/*_models.py`), потому что в манифестах есть только габариты модели.

Запуск из корня репозитория:
    python3 handoff/deepseek/D4/build_signs.py
"""
from __future__ import annotations

import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
MODELS = ROOT / "Models"
OUT = Path(__file__).with_name("signs.csv")

# Только настоящие текстовые плоскости. Остальные `_Board` — это доски обшивки,
# инструментальные щиты или боковины трамплина; SurfaceGui на них не ставится.
# size = (ширина, толщина, высота) в studs, из blender/*_models.py.
SPECS = {
    "CampSign_SignBoard": {
        "surface_gui": True,
        "text": "CAMP {stage}\n{km} km",
        "size": (24.0, 0.6, 6.0),
        "face": "Front and Back",
        "font": "FredokaOne",
        "text_color": "#FFFFFF",
        "dynamic": "{stage} and {km} from RunManager",
        "note": "24x6. В TrackGen сейчас: CAMP N / X.X km, с двух сторон.",
    },
    "StartSign_Board": {
        "surface_gui": True,
        "text": "SLED TO THE\nNORTH POLE",
        "size": (8.0, 0.4, 5.0),
        "face": "Front (-Y)",
        "font": "FredokaOne",
        "text_color": "#FFFFFF",
        "dynamic": "",
        "note": "8x5. В Dress.lobby сейчас именно этот текст.",
    },
    "Leaderboard_Board": {
        "surface_gui": True,
        "text": "BEST RUNS\n1 —\n2 —\n3 —",
        "size": (16.0, 0.5, 10.0),
        "face": "Front (-Y)",
        "font": "FredokaOne",
        "text_color": "#FFFFFF",
        "dynamic": "top-3 names and distances from DataService",
        "note": "16x10. Строки 1–3 заполняет клиент; заголовок BEST RUNS статичный.",
    },
    "StartArch_Board": {
        "surface_gui": True,
        "text": "START",
        "size": (18.0, 0.5, 4.6),
        "face": "Front and Back",
        "font": "FredokaOne",
        "text_color": "#FFFFFF",
        "dynamic": "",
        "note": "18x4.6. Арка над дорогой; в Dress.lobby текст с двух сторон.",
    },
    "NorthPoleArch_Board": {
        "surface_gui": True,
        "text": "NORTH POLE",
        "size": (52.0, 1.2, 10.0),
        "face": "Front and Back",
        "font": "FredokaOne",
        "text_color": "#FFFFFF",
        "dynamic": "",
        "note": "52x10. Арка 104 studs; в TrackGen.finish текст с двух сторон.",
    },
    "NorthPole_SignBoard": {
        "surface_gui": True,
        "text": "NORTH POLE\n8848 m to 0 m",
        "size": (7.0, 0.4, 2.2),
        "face": "Front (-Y), наклон 0.12 rad",
        "font": "FredokaOne",
        "text_color": "#FFFFFF",
        "dynamic": "",
        "note": "7x2.2. Табличка на столбе, лицом в -Y.",
    },
    "LootSign_SignYellow": {
        "surface_gui": True,
        "text": "⚙ LOOT →",
        "size": (12.0, 0.4, 5.0),
        "face": "Front (-Y)",
        "font": "FredokaOne",
        "text_color": "#1E2A38",
        "dynamic": "arrow flips; cabin adds + 🔥 FIRE",
        "note": "12x5. TrackGen: ⚙ LOOT (или ⚙ LOOT + 🔥 FIRE) и стрелка влево/вправо.",
    },
    # Не текстовые доски: перечислены, чтобы ни одна деталь `_Board` не потерялась.
    "CampCabin_SignBoard": {
        "surface_gui": False,
        "text": "",
        "size": None,
        "face": "",
        "font": "",
        "text_color": "",
        "dynamic": "",
        "note": "Доски обшивки стен и фронтонов, не табличка. SurfaceGui не ставить.",
    },
    "Workbench_SignBoard": {
        "surface_gui": False,
        "text": "",
        "size": (10.0, 0.35, 4.0),
        "face": "",
        "font": "",
        "text_color": "",
        "dynamic": "",
        "note": "Щит для инструментов, не табличка. SurfaceGui не ставить.",
    },
    "SnowRamp_SignBoard": {
        "surface_gui": False,
        "text": "",
        "size": None,
        "face": "",
        "font": "",
        "text_color": "",
        "dynamic": "",
        "note": "Боковины трамплина (профиль 30x8). Text SurfaceGui не ставить.",
    },
    "StopHut_SignBoard": {
        "surface_gui": False,
        "text": "",
        "size": None,
        "face": "",
        "font": "",
        "text_color": "",
        "dynamic": "",
        "note": "Стены хижины, в том числе доска над входом 6x2.5. Для надписи нужна отдельная плоскость или Decal, иначе SurfaceGui ляжет на всю стену.",
    },
}


def board_parts():
    found = {}
    for path in sorted(MODELS.glob("*/manifest.json")):
        data = json.loads(path.read_text(encoding="utf-8"))
        section = path.parent.name
        for model, src in data["models"].items():
            for part, ps in src.get("parts", {}).items():
                if "Board" in part or "SignYellow" in part:
                    found[(section, model, part)] = ps
    return found


def main() -> int:
    parts = board_parts()
    missing = [key for key in parts if key[2] not in SPECS]
    extra = [name for name in SPECS if not any(key[2] == name for key in parts)]
    if missing:
        raise SystemExit(f"Board parts without D4 spec: {missing}")
    if extra:
        raise SystemExit(f"D4 spec without board part: {extra}")

    rows = []
    for (section, model, part), ps in sorted(parts.items()):
        spec = SPECS[part]
        size = spec["size"]
        rows.append({
            "section": section,
            "model": model,
            "part": part,
            "surface_gui": "yes" if spec["surface_gui"] else "no",
            "text": spec["text"],
            "width_studs": "" if size is None else size[0],
            "thickness_studs": "" if size is None else size[1],
            "height_studs": "" if size is None else size[2],
            "face": spec["face"],
            "font": spec["font"],
            "text_color": spec["text_color"],
            "board_color": ps.get("color") or "",
            "board_material": ps.get("material") or "",
            "dynamic": spec["dynamic"],
            "note": spec["note"],
        })

    with OUT.open("w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0].keys()), quoting=csv.QUOTE_ALL, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)

    print(f"wrote {OUT.relative_to(ROOT)}: {len(rows)} board parts, "
          f"{sum(1 for r in rows if r['surface_gui'] == 'yes')} with text")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
