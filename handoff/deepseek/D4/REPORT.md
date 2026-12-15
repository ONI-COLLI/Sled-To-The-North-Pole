# D4 — тексты для табличек

Дата: 15.12.2026, DeepSeek 4.1
Ветка: `deepseek/D4-signs`

## Что сделано

`signs.csv` — все 11 деталей с `Board` / `SignYellow` из манифестов.

Из них 7 — настоящие текстовые плоскости:

| Модель | Деталь | Размер, studs | Текст |
|---|---|---|---|
| CampSign | `CampSign_SignBoard` | 24 × 0.6 × 6 | `CAMP {stage}` / `{km} km` |
| StartSign | `StartSign_Board` | 8 × 0.4 × 5 | `SLED TO THE` / `NORTH POLE` |
| Leaderboard | `Leaderboard_Board` | 16 × 0.5 × 10 | `BEST RUNS` + три строки |
| StartArch | `StartArch_Board` | 18 × 0.5 × 4.6 | `START` |
| NorthPoleArch | `NorthPoleArch_Board` | 52 × 1.2 × 10 | `NORTH POLE` |
| NorthPole | `NorthPole_SignBoard` | 7 × 0.4 × 2.2 | `NORTH POLE` / `8848 m to 0 m` |
| LootSign | `LootSign_SignYellow` | 12 × 0.4 × 5 | `⚙ LOOT →` |

Четыре детали с `_Board` — не таблички, `SurfaceGui` на них ставить нельзя:

- `CampCabin_SignBoard` — доски обшивки стен и фронтонов;
- `Workbench_SignBoard` — щит для инструментов;
- `SnowRamp_SignBoard` — боковины трамплина;
- `StopHut_SignBoard` — стены хижины, включая доску над входом 6 × 2.5. Для надписи нужна отдельная плоскость или Decal.

Для каждой строки есть: раздел, модель, деталь, флаг `surface_gui`, текст, ширина/толщина/высота, лицо, шрифт, цвет текста, цвет и материал доски, признак динамического текста и заметка.

Шрифт — `FredokaOne`, как в текущем HUD. Цвет текста: белый на тёмных досках, `#1E2A38` на жёлтом указателе.

16.12 сверено с `main`: `StartSign` в `Dress.lobby` — `SLED TO THE / NORTH POLE`, `CampSign` в `TrackGen` — `CAMP N / X.X km`, `StartArch` — `START` с двух сторон, `NorthPoleArch` — `NORTH POLE` с двух сторон, `LootSign` — `⚙ LOOT` плюс стрелка, у хижины добавляется `🔥 FIRE`.

## Как проверено

- Генератор `build_signs.py` собирает CSV из манифестов и падает, если появилась деталь `_Board` без описания.
- Все 11 деталей покрыты, 7 с текстом.
- Цвета и материалы взяты из манифестов, размеры — из `blender/camp_models.py`, `lobby_models.py`, `north_models.py`, `stop_models.py`.
- CSV читается стандартным `csv`-парсером.

## Что не проверено

- В Roblox не проверено, что `FredokaOne` рисует `⚙` и `·`; если нет — заменить на текст без символов.
- `SurfaceGui` на реальных мешах не выставлялся: модели ещё не импортированы.
- Размер доски над входом `StopHut` (6 × 2.5) не вынесен в CSV как отдельная строка: это часть общего меша стен.

## Файлы

- `handoff/deepseek/D4/build_signs.py`
- `handoff/deepseek/D4/signs.csv`
- `handoff/deepseek/D4/REPORT.md`
