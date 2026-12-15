#!/usr/bin/env python3
"""D1: свести Models/*/manifest.json в один import_plan.json.

Запуск из корня репозитория:
    python3 handoff/deepseek/D1/build_import_plan.py

План — рекомендация для импорта Opus. Он не меняет манифесты и не содержит
геометрии: только имена, размеры, материалы, коллизии, теги и точки для
SurfaceGui / света / ProximityPrompt.
"""
from __future__ import annotations

import json
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
MODELS = ROOT / "Models"
OUT = Path(__file__).with_name("import_plan.json")

# Модели, которые не импортируются в игру: только примеры сборки для просмотра.
PREVIEW_ONLY = {"SleighKitA", "SleighKitB", "SleighKitC", "SleighKitD", "SleighKitE"}

# Что нужно к запуску 28.12 (O3), остальное — обновление.
LAUNCH = {
    # Сани и пять простых запчастей (M9). Остальные запчасти — обновление.
    "SleighClassic", "SleighCandy", "SleighPine", "SleighIce", "SleighGinger",
    "SleighMidnight", "SleighGold", "SleighAurora", "SleighBroken",
    "PartPlow", "PartWolfGuard", "PartCanopy", "PartLanterns", "PartStove",
    # Стартовая зона.
    "StartLodge", "Fence", "Bunting", "StartSign", "Leaderboard",
    "ChristmasTree", "Snowman", "SnowdriftA", "SnowdriftB", "StartArch",
    # Лагерь.
    "CampCabin", "CampFire", "CampBench", "Workbench", "CampSign", "Tent",
    "Woodpile", "LampPost",
    # Стоянки.
    "StopHut", "AbandonedTruck", "FireBarrel", "LootSign",
    # Препятствия.
    "LogBarricade", "BoulderA", "BoulderB", "BoulderC", "SnowRamp", "Bridge",
    "FallenTree",
    # Природа, которая встречается в первых секциях.
    "PineS", "PineM", "PineL", "SpruceA", "SpruceB", "SpruceC", "PineRock",
    "PassBoulderA", "PassBoulderB", "Bush", "Stump", "SnowdriftLong",
    "IceBlockA", "IceBlockB", "PressureRidge", "BareTree",
    # Предметы в руках и лут.
    "LootCrate", "LootCrateOpen", "Gift", "Axe", "Pickaxe", "Soup", "Scrap",
    "Torch", "RepairKit",
}

# Модели без столкновения целиком.
NO_COLLISION = {
    # Декор и мелочь, сквозь которую можно пройти.
    "AvalancheWall", "Deer", "Hare", "Bird", "PassBoulderA", "PassBoulderB",
    "Bush", "SnowdriftA", "SnowdriftB", "SnowdriftLong", "IcicleRow", "Aurora",
    "CampFire", "Gift",
    # Волк — NPC: столкновение только мешает его движению по коду.
    "Wolf", "WolfLeader",
}

# Модели, которые импортируются как физические предметы (CanCollide = true,
# Anchored = false). Остальные статические.
PHYSICAL = {
    "SleighClassic", "SleighCandy", "SleighPine", "SleighIce", "SleighGinger",
    "SleighMidnight", "SleighGold", "SleighAurora", "SleighBroken",
    "PartPlow", "PartWolfGuard", "PartCanopy", "PartLanterns", "PartStove",
    "PartTrailer", "PartSail", "PartEngine", "PartTracks", "PartReindeer",
    "PartBoiler", "PartEMotor", "PartRockets", "PartRunnersSteel", "PartSkis",
    "PartSpikes", "PartHover",
    "Axe", "Pickaxe", "Soup", "Scrap", "Torch", "Thermos", "RepairKit",
    "SnowClumpS", "SnowClumpM", "SnowClumpL",
}

# Простая форма: Box. Всё остальное, что имеет коллизию, — Hull.
BOX = {
    "CampCabin", "CampBench", "Workbench", "CampSign", "Tent", "Woodpile",
    "LampPost", "StartLodge", "Fence", "Bunting", "StartSign", "Leaderboard",
    "StartArch", "NorthPoleArch", "SantaHouse", "StopHut", "AbandonedTruck",
    "LootSign", "LogBarricade", "FallenTree", "Bridge", "RoadBank",
    "CampFunnel", "LootCrate", "LootCrateOpen",
}

# Теги и атрибуты, которые уже читает код.
TAGS = {
    "SleighClassic": ("Sled", None, {}),
    "SleighCandy": ("Sled", None, {}),
    "SleighPine": ("Sled", None, {}),
    "SleighIce": ("Sled", None, {}),
    "SleighGinger": ("Sled", None, {}),
    "SleighMidnight": ("Sled", None, {}),
    "SleighGold": ("Sled", None, {}),
    "SleighAurora": ("Sled", None, {}),
    "LootCrate": ("LootCrate", "LootCrate_LightWood", {}),
    "CampFire": ("Campfire", "CampFire_Ember", {}),
    "FireBarrel": ("Campfire", "FireBarrel_Ember", {}),
    "Workbench": ("Workbench", "Workbench_DarkWood", {}),
    "LogBarricade": ("Barrier", None, {"Kind": "LogPile", "HP": 4}),
    "FallenTree": ("Barrier", None, {"Kind": "LogPile", "HP": 4}),
    "BoulderA": ("Barrier", None, {"Kind": "Boulder", "HP": 5}),
    "BoulderB": ("Barrier", None, {"Kind": "Boulder", "HP": 5}),
    "BoulderC": ("Barrier", None, {"Kind": "Boulder", "HP": 5}),
}

# Точечные теги для мелких предметов: текущий PropService ищет Prop + ItemId.
PROP_ITEMS = {
    "Axe": "Axe", "Pickaxe": "Pickaxe", "Soup": "Food", "Scrap": "Scrap",
    "Torch": "Torch", "Thermos": "Thermos", "RepairKit": "Kit",
}

# SurfaceGui: деталь и лицо. Текст — в signs.csv (D4).
SURFACE_GUI = {
    "CampCabin": ("CampCabin_SignBoard", "Front"),
    "Workbench": ("Workbench_SignBoard", "Front"),
    "CampSign": ("CampSign_SignBoard", "Front"),
    "StartSign": ("StartSign_Board", "Front"),
    "Leaderboard": ("Leaderboard_Board", "Front"),
    "StartArch": ("StartArch_Board", "Front"),
    "SnowRamp": ("SnowRamp_SignBoard", "Front"),
    "StopHut": ("StopHut_SignBoard", "Front"),
    "LootSign": ("LootSign_SignYellow", "Front"),
    "NorthPoleArch": ("NorthPoleArch_Board", "Front"),
    "NorthPole": ("NorthPole_SignBoard", "Front"),
}

# Свет и огонь: деталь -> список эффектов.
LIGHTS = {
    "CampFire": ("CampFire_Ember", ["Fire", "PointLight"]),
    "FireBarrel": ("FireBarrel_Ember", ["Fire", "PointLight"]),
    "LampPost": ("LampPost_Window", ["PointLight"]),
    "CampCabin": ("CampCabin_Window", ["PointLight"]),
    "StartLodge": ("StartLodge_Window", ["PointLight"]),
    "StopHut": ("StopHut_Window", ["PointLight"]),
    "PartLanterns": ("PartLanterns_Lamp", ["SpotLight"]),
    "PartStove": ("PartStove_Ember", ["Fire", "PointLight"]),
    "PartBoiler": ("PartBoiler_Ember", ["Fire", "PointLight"]),
}

# Что нельзя сталкивать внутри модели, даже если модель в целом сталкивается.
NON_COLLIDING_SUFFIXES = (
    "_Snow", "_Needles", "_Bulb", "_Window", "_Lamp", "_Ember", "_Soup",
    "_Glass", "_Rope", "_SignBoard", "_Board", "_SignYellow", "_EyeGlow",
)

# Части, которые точно несут коллизию в составных моделях.
TREE_TRUNKS = {"PineS", "PineM", "PineL", "SpruceA", "SpruceB", "SpruceC", "BareTree"}

# Заметки по установке, которые нужны импорту, но не выводятся из манифеста.
INSTALL_NOTES = {
    "SleighClassic": "Собрать как SledTemplate: Base, DriverSeat, 3 Seat, Drive (VectorForce), Turn (Torque). Тег Sled — на модель.",
    "SleighCandy": "То же, что SleighClassic; отличается только мешами скина.",
    "SleighPine": "То же, что SleighClassic; венок и шары — декор без коллизии.",
    "SleighIce": "То же, что SleighClassic; Ice и IceLamp — полупрозрачные/Neon.",
    "SleighGinger": "То же, что SleighClassic.",
    "SleighMidnight": "То же, что SleighClassic; полосы Neon.",
    "SleighGold": "То же, что SleighClassic; звезда с рубином — декор.",
    "SleighAurora": "То же, что SleighClassic; кристалл и полосы Neon.",
    "SleighBroken": "То же, что SleighClassic, плюс сломанные детали; использовать при HP = 0.",
    "CampFire": "Fire и PointLight — на CampFire_Ember; тег Campfire — на этой же детали.",
    "Workbench": "Тег Workbench — на Workbench_DarkWood; столешница на высоте 3.5.",
    "LootCrate": "ProximityPrompt Open — на LootCrate_LightWood; тег LootCrate — на этой детали.",
    "LootSign": "SurfaceGui на LootSign_SignYellow, лицом в -Y.",
    "StopHut": "Вход 6 studs смотрит к дороге (-Y); свет — на StopHut_Window.",
    "AbandonedTruck": "Генератор ставит боком к дороге и наклоняет; кузов — CorrodedMetal.",
    "SnowRamp": "Разгон в +Y; CollisionFidelity = PreciseConvexDecomposition.",
    "PressureRidge": "Допустимо выключить коллизию, если стоит в декоре.",
    "RockLedge": "Для дальнего плана (M2) — без коллизии; для близкого декора — Hull.",
    "AvalancheWall": "Без коллизии; урон по Touched/зоне. Сзади — ParticleEmitter.",
}

# Для этих моделей физика не нужна, но они и не декор: не трогаем коллизию
# у самой модели, оставляем решение Opus.
UNKNOWN = set()


def load_manifests():
    result = []
    for path in sorted(MODELS.glob("*/manifest.json")):
        data = json.loads(path.read_text(encoding="utf-8"))
        section = path.parent.name
        result.append((section, data))
    if not result:
        raise SystemExit("No Models/*/manifest.json found")
    return result


def collision_for(name: str) -> str:
    if name in NO_COLLISION:
        return "none"
    if name in BOX:
        return "Box"
    return "Hull"


def part_should_collide(model: str, part: str) -> bool:
    if model in NO_COLLISION:
        return False
    if model in TREE_TRUNKS:
        return part.endswith("_Bark") or part.endswith("_Wood")
    if model in PREVIEW_ONLY:
        return False
    if part.endswith(NON_COLLIDING_SUFFIXES):
        return False
    if model in {"Deer", "Hare", "Bird", "AvalancheWall"}:
        return False
    return True


def main() -> int:
    sections = load_manifests()
    plan_sections = []
    total_models = 0
    total_tris = 0

    for section, data in sections:
        models = []
        for name, src in data["models"].items():
            total_models += 1
            total_tris += int(src.get("tris", 0))
            stage = "preview" if name in PREVIEW_ONLY else ("launch" if name in LAUNCH else "update")
            tag, tag_part, attrs = TAGS.get(name, (None, None, {}))
            if name in PROP_ITEMS:
                tag, tag_part = "Prop", None
                attrs = dict(attrs)
                attrs["ItemId"] = PROP_ITEMS[name]
            sg = SURFACE_GUI.get(name)
            light = LIGHTS.get(name)
            parts = []
            for part_name, part_src in src.get("parts", {}).items():
                item = {
                    "name": part_name,
                    "color": part_src.get("color"),
                    "material": part_src.get("material"),
                    "canCollide": part_should_collide(name, part_name),
                }
                for key in ("colorMap", "normalMap"):
                    if part_src.get(key):
                        item[key] = part_src[key]
                parts.append(item)

            model = {
                "section": section,
                "name": name,
                "stage": stage,
                "import": name not in PREVIEW_ONLY,
                "tris": int(src.get("tris", 0)),
                "size_studs": src.get("size_studs"),
                "collision": collision_for(name),
                "canCollide": collision_for(name) != "none",
                "anchored": name not in PHYSICAL,
                "tag": tag,
                "tagPart": tag_part,
                "attributes": attrs,
                "surfaceGui": ({"part": sg[0], "face": sg[1]} if sg else None),
                "light": ({"part": light[0], "effects": light[1]} if light else None),
                "prompt": None,
                "parts": parts,
            }
            if name == "LootCrate":
                model["prompt"] = {
                    "part": "LootCrate_LightWood",
                    "name": "OpenPrompt",
                    "actionText": "Open",
                    "objectText": "Crate",
                    "holdDuration": 1,
                }
            if name in INSTALL_NOTES:
                model["install"] = INSTALL_NOTES[name]
            if src.get("note"):
                model["note"] = src["note"]
            if src.get("rig"):
                model["rig"] = src["rig"]
            if src.get("animations"):
                model["animations"] = src["animations"]
            models.append(model)

        plan_sections.append({
            "section": section,
            "source": f"Models/{section}/manifest.json",
            "units": data.get("units"),
            "models": models,
        })

    # Приёмка D1: суммы должны совпасть с манифестами.
    manifest_models = 0
    manifest_tris = 0
    for _, data in sections:
        manifest_models += len(data["models"])
        manifest_tris += sum(int(m.get("tris", 0)) for m in data["models"].values())
    if total_models != manifest_models or total_tris != manifest_tris:
        raise SystemExit(f"Manifest totals differ: {total_models}/{total_tris} != {manifest_models}/{manifest_tris}")
    names = [m["name"] for s in plan_sections for m in s["models"]]
    if len(names) != len(set(names)):
        raise SystemExit("Duplicate model names across sections")

    plan = {
        "version": 1,
        "generated": date.today().isoformat(),
        "task": "D1",
        "source": "Models/*/manifest.json",
        "units": "1 Blender unit = 1 stud; front faces -Y in Blender",
        "summary": {
            "sections": len(plan_sections),
            "models": total_models,
            "tris": total_tris,
            "import": sum(1 for s in plan_sections for m in s["models"] if m["import"]),
            "launch": sum(1 for s in plan_sections for m in s["models"] if m["stage"] == "launch"),
            "update": sum(1 for s in plan_sections for m in s["models"] if m["stage"] == "update"),
            "preview": sum(1 for s in plan_sections for m in s["models"] if m["stage"] == "preview"),
        },
        "collisionValues": {
            "none": "не ставить коллизию",
            "Box": "простая коробка по габаритам",
            "Hull": "выпуклая оболочка, для сложной формы",
        },
        "sections": plan_sections,
    }
    OUT.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)}: {total_models} models, {total_tris} tris")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
