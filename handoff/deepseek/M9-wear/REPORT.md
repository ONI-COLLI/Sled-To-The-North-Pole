# M9 — износ и починка запчастей

Дата: 16.12.2026, DeepSeek 4.1
Ветка: `deepseek/M9-wear`
Статус: **код написан, в Play не проверен.**

## Что сделано

- `Config.PartsLoot.Durability`: `Max = 100`, `DamagePerImpact = 1.2`, `MinImpact = 15`, `RepairCost = 10`.
- `PartsWearService.server.luau`:
  - при сильной аварии снимает прочность со всех установленных запчастей (`PartHP_<slot>`);
  - купленные стальные полозья (`RunnersSteel` при `Up_Runners`) не изнашиваются, как и при отлёте;
  - на нуле: `SledLook.remove` снимает эффекты и модель, затем монтируется визуал `BrokenPart_<slot>` без эффектов и с `RepairPrompt` «Repair»;
  - починка: 10 ⚙, слот должен быть свободен, `SledLook.install` возвращает запчасть и эффекты, прочность = 100;
  - если в сломанный слот поставили новую запчасть, сломанный визуал удаляется.
- Атрибуты на санях: `PartHP_<slot>`, `Broken_<slot>`.

## Что не проверено

- В Play не запускалось.
- Не проверено, что `RepairPrompt` на невидимой (`CanQuery = false`) модели срабатывает.
- Не проверено, что `SledLook.remove` при поломке не оставляет визуал и не портит множители.
- Не проверено, что износ не конфликтует с отлётом запчасти при аварии в `PartsService` (оба слушают `SledCrashed`).
- Не проверено, что сломанный визуал переживает `Refresh` скина и конец забега.

## Файлы

- `src/ReplicatedStorage/Shared/Config.luau` — только `PartsLoot.Durability`.
- `src/ServerScriptService/Services/PartsWearService.server.luau`
- `handoff/deepseek/M9-wear/REPORT.md`
