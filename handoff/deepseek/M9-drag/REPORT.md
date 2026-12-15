# M9 — волок тяжёлых запчастей

Дата: 16.12.2026, DeepSeek 4.1
Ветка: `deepseek/M9-drag`
Статус: **код написан, в Play не проверен.**

## Что сделано

- `Config.PartsLoot`: `Heavy = { Plow, WolfGuard, Canopy, Stove }`, `DragOffset = Vector3.new(0, 1.2, 3.5)`, `DragSpeedMul = 0.55`.
- `PartsService.takePart`: тяжёлая запчасть тащится за спиной на `DragOffset`; игроку ставится атрибут `Dragging = true`.
- `OnFootService`: при `Dragging` скорость пешком умножается на 0.55.
- `dropCarried`, `installPart`, `Destroying` снимают `Dragging`.
- Фонари остаются лёгкими: переносятся на `CarryOffset` без замедления.

## Чего нет

- Перенос тяжести вдвоём: пока только волок одним игроком (ТЗ: «двое или волоком»).
- Отдельной анимации/звука волочения нет.

## Что не проверено

- В Play не запускалось.
- Не проверено, что замедление видно с `OnFootService` (атрибут реплицируется, но частота обновления 0.25 с).
- Не проверено, что тяжёлая запчасть не цепляется за снежные борта.
- Не проверено, что после аварии/выхода игрока `Dragging` снимается.

## Файлы

- `src/ReplicatedStorage/Shared/Config.luau` — только поля `PartsLoot`.
- `src/ServerScriptService/Services/PartsService.server.luau`
- `src/ServerScriptService/Services/OnFootService.server.luau`
- `handoff/deepseek/M9-drag/REPORT.md`
