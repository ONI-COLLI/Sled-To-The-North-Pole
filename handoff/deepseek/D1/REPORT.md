# D1 — план импорта моделей

Дата: 15.12.2026, DeepSeek 4.1
Ветка: `deepseek/D1-import-plan`

## Что сделано

`import_plan.json` — один план импорта из девяти `Models/*/manifest.json`.

Источник: `Models/{Camp,Creatures,Items,Lobby,Nature,North,Obstacles,Sled,Stops}/manifest.json`.

Итог:

| Показатель | Значение |
|---|---:|
| Разделов | 9 |
| Моделей | 108 |
| Треугольников | 223 144 |
| К запуску (`launch`) | 68 |
| В обновление (`update`) | 35 |
| Только просмотр (`preview`) | 5 |

`preview` — `SleighKitA–E`: примеры сборки, в игру не импортируются.

Для каждой модели в плане есть:

- раздел, имя, треугольники, `size_studs`, заметка из манифеста;
- этап: `launch`, `update` или `preview`;
- рекомендация коллизии: `none`, `Box` или `Hull`, флаги `canCollide` и `anchored`;
- тег и деталь-носитель тега, атрибуты;
- `SurfaceGui` (деталь и лицо) и источник света/огня, если нужны;
- `ProximityPrompt`, если он нужен (`LootCrate`);
- детали с цветом, материалом, картами цвета и нормалей, флагом коллизии.

Теги и атрибуты совпадают с тем, что уже читает код:

- `Sled` — модель саней;
- `LootCrate` — на `LootCrate_LightWood`, плюс `OpenPrompt`;
- `Campfire` — на `CampFire_Ember` и `FireBarrel_Ember`;
- `Workbench` — на `Workbench_DarkWood`;
- `Barrier` — завалы и валуны, `Kind = LogPile` / `Boulder`, `HP = 4` / `5`;
- `Prop` + `ItemId` — мелкие предметы: топор, кирка, суп, металлолом, факел, термос, ремкомплект.

`SurfaceGui` предусмотрен для: `CampCabin_SignBoard`, `Workbench_SignBoard`, `CampSign_SignBoard`, `StartSign_Board`, `Leaderboard_Board`, `StartArch_Board`, `SnowRamp_SignBoard`, `StopHut_SignBoard`, `LootSign_SignYellow`, `NorthPoleArch_Board`, `NorthPole_SignBoard`. Тексты — задача D4.

## Как проверено

- `python3 handoff/deepseek/D1/build_import_plan.py` строит файл заново.
- Число моделей и сумма треугольников совпадают с манифестами по каждому разделу и всего: 108 / 223 144.
- Имена моделей уникальны между разделами.
- Каждая деталь в плане существует в своём манифесте, число деталей совпадает.
- JSON читается стандартным парсером.

## Что не проверено

- Геометрия FBX: в репозитории нет самих моделей. Размеры деталей и форма коллизии проверяются только после импорта в Studio.
- Коллизии не тестировались в Play: это рекомендация, а не факт.
- Теги, атрибуты, `SurfaceGui` и prompt не проверялись на импортированных моделях.
- Точные размеры деталей для D4 в манифестах отсутствуют; их нужно брать из Blender-скриптов или измерять после импорта.

## Файлы

- `handoff/deepseek/D1/build_import_plan.py` — генератор.
- `handoff/deepseek/D1/import_plan.json` — план для Opus.
- `handoff/deepseek/D1/REPORT.md` — этот отчёт.
