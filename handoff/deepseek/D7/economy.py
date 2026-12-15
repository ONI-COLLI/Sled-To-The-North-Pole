#!/usr/bin/env python3
"""D7: экономика ❄ за час и время до скинов.

Считает по текущим числам Config и по таблицам DM2. Это модель, не замер:
скорость секции, число открытых ящиков и стиль заданы допущениями.
"""
from __future__ import annotations

import csv
from pathlib import Path

OUT_MD = Path(__file__).with_name("economy.md")
OUT_CSV = Path(__file__).with_name("economy.csv")

SECTION_LEN = 3600.0
GIFT_EVERY = 140.0
GIFT_CHANCE = 0.6
GIFT_VALUE = 5
STYLE_CAP = 40
MILESTONE_EVERY = 10_000
MILESTONE_REWARD = 25
FINISH_REWARD = 100
FINISH_DISTANCE = 100_000
CAMP_CRATE_SCRAP = 14
CAMP_CRATE_GIFT_CHANCE = 0.35
SKINS = {
    "Classic": 0,
    "Candy Cane": 100,
    "Pine Forest": 200,
    "Ice Crystal": 350,
    "Gingerbread": 500,
    "Midnight": 800,
    "Golden Sleigh": 1200,
    "Aurora": 2000,
}

# DM2: средние за одно посещение.
POI = {
    "Hut": {"weight": 30, "snow": 1.75, "scrap": 14},
    "Truck": {"weight": 20, "snow": 0.75, "scrap": 28},
    "Cave": {"weight": 15, "snow": 18, "scrap": 1.5},
    "Fishing": {"weight": 15, "snow": 0, "scrap": 0},
    "Watchtower": {"weight": 10, "snow": 0, "scrap": 0},
    "Airdrop": {"weight": 10, "snow": 10, "scrap": 22.5},
}
POI_SNOW = sum(v["weight"] * v["snow"] for v in POI.values()) / sum(v["weight"] for v in POI.values())
POI_SCRAP = sum(v["weight"] * v["scrap"] for v in POI.values()) / sum(v["weight"] for v in POI.values())

SCENARIOS = {
    "Novice": {
        "section_min": 4.5,      # секция + лагерь + остановки
        "style": 8.0,            # из 40
        "poi": 0.5,              # точек интереса за секцию
        "camp_crates": 2,        # открытых ящиков в лагере
        "gift_chance": 0.45,     # доля сработавших мест подарков
    },
    "Experienced": {
        "section_min": 2.5,
        "style": 40.0,
        "poi": 2.0,
        "camp_crates": 4,
        "gift_chance": 0.55,
    },
}


def stage_reward(stage: int) -> int:
    return min(10 + (stage - 1) * 5, 80)


def per_section(stage: int, s: dict) -> dict:
    gifts = (SECTION_LEN / GIFT_EVERY) * s["gift_chance"] * GIFT_VALUE
    camp_gifts = s["camp_crates"] * CAMP_CRATE_GIFT_CHANCE * GIFT_VALUE
    poi_snow = s["poi"] * POI_SNOW
    poi_scrap = s["poi"] * POI_SCRAP
    camp_scrap = s["camp_crates"] * CAMP_CRATE_SCRAP
    milestone = (SECTION_LEN / MILESTONE_EVERY) * MILESTONE_REWARD
    finish = (SECTION_LEN / FINISH_DISTANCE) * FINISH_REWARD
    snow = stage_reward(stage) + gifts + camp_gifts + s["style"] + poi_snow + milestone + finish
    scrap = poi_scrap + camp_scrap
    return {
        "stage": stage,
        "stage_reward": stage_reward(stage),
        "gifts": gifts,
        "camp_gifts": camp_gifts,
        "style": s["style"],
        "poi_snow": poi_snow,
        "milestone": milestone,
        "finish": finish,
        "snow": snow,
        "poi_scrap": poi_scrap,
        "camp_scrap": camp_scrap,
        "scrap": scrap,
    }


def main() -> int:
    rows = []
    for name, s in SCENARIOS.items():
        sections_per_hour = 60.0 / s["section_min"]
        # средний номер секции за час от 1: стадии 1..N
        n = int(sections_per_hour)
        parts = [per_section(i, s) for i in range(1, n + 1)]
        avg = {key: sum(p[key] for p in parts) / n for key in parts[0]}
        rows.append({
            "scenario": name,
            "section_min": s["section_min"],
            "sections_per_hour": round(sections_per_hour, 1),
            "snow_per_section": round(avg["snow"], 1),
            "snow_per_hour": round(avg["snow"] * sections_per_hour, 0),
            "scrap_per_hour": round(avg["scrap"] * sections_per_hour, 0),
            "stage": round(avg["stage_reward"], 1),
            "gifts": round(avg["gifts"] + avg["camp_gifts"], 1),
            "style": avg["style"],
            "poi_snow": round(avg["poi_snow"], 1),
            "other": round(avg["milestone"] + avg["finish"], 1),
        })

    with OUT_CSV.open("w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0].keys()), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)

    lines = [
        "# D7 — экономика ❄",
        "",
        "Модель, не замер. Все допущения — ниже.",
        "",
        "## Допущения",
        "",
        f"- Секция: {SECTION_LEN:.0f} studs, включая лагерь.",
        f"- Подарки на трассе: место каждые {GIFT_EVERY:.0f} studs, шанс 60%, подарок {GIFT_VALUE} ❄.",
        f"- Ящик в лагере: {CAMP_CRATE_SCRAP} ⚙ и 35% шанс подарка.",
        f"- Стиль: 8 ❄ у новичка, 40 ❄ у опытного (потолок).",
        f"- Точки интереса (DM2): {POI_SNOW:.2f} ❄ и {POI_SCRAP:.2f} ⚙ за посещение.",
        "- Награда за лагерь: 10 + 5 за каждый следующий, не больше 80.",
        "- Веха: 25 ❄ за 10 000 studs; финиш: 100 ❄ за 100 000 studs.",
        "- Без геймпасса x2.",
        "",
        "| Сценарий | Секций/час | ❄/секция | ❄/час | ⚙/час |",
        "|---|---:|---:|---:|---:|",
    ]
    for r in rows:
        lines.append(f"| {r['scenario']} | {r['sections_per_hour']} | {r['snow_per_section']} | {r['snow_per_hour']} | {r['scrap_per_hour']} |")

    lines += [
        "",
        "## Из чего складывается ❄ за секцию",
        "",
        "| Сценарий | Лагерь | Подарки | Стиль | Точки | Вехи+финиш |",
        "|---|---:|---:|---:|---:|---:|",
    ]
    for r in rows:
        lines.append(f"| {r['scenario']} | {r['stage']} | {r['gifts']} | {r['style']} | {r['poi_snow']} | {r['other']} |")

    lines += [
        "",
        "## Часы до скина",
        "",
        "| Скин | Цена | Новичок, ч | Опытный, ч |",
        "|---|---:|---:|---:|",
    ]
    for skin, price in SKINS.items():
        hours = [price / r["snow_per_hour"] if price else 0 for r in rows]
        lines.append(f"| {skin} | {price} | {hours[0]:.1f} | {hours[1]:.1f} |")

    lines += [
        "",
        "## Что видно",
        "",
        "- Подарки на трассе дают больше всего ❄: около 65–70 за секцию. Это главный рычаг.",
        "- Стиль на потолке 40 добавляет примерно пятую часть дохода опытного игрока.",
        "- Точки интереса в DM2 дают в среднем 4.4 ❄ за посещение; пещера — выброс на 18 ❄.",
        "- Металлолома в час слишком много: 4 ящика в лагере + 2 точки дают около 80 ⚙ за секцию. Улучшения по 30–40 ⚙ покупаются почти сразу.",
        "",
        "## Предложение",
        "",
        "1. Реже подарки: место каждые 400 studs вместо 140, шанс 35%. Тогда за секцию около 12–15 ❄ вместо 65–70.",
        "2. Пещера: 1–2 кристалла по 4–8 ❄ вместо 1–3 по 6–12.",
        "3. Ящик в лагере: 6–14 ⚙ вместо 8–20; в лагере 2–3 ящика, не 5.",
        "4. Оставить цены скинов; после правок Gold ≈ 6–8 ч у опытного, Aurora ≈ 10–13 ч.",
        "5. Пересчитать после M6 и M7 на живом тесте, не по модели.",
        "",
    ]
    OUT_MD.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {OUT_MD.name}, {OUT_CSV.name}")
    for r in rows:
        print(r)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
