# GUI-6 — состояние деталей саней

Дата: 18.12.2026, DeepSeek 4.1
Ветка: `deepseek/GUI-6` (от `origin/main` `7ca634c`)

## Что сделано

`src/StarterPlayer/StarterPlayerScripts/PartsStatus.client.luau`:

- `ScreenGui` `PartsStatusGui` (`DisplayOrder = 2`, `Ui.autoScale`), корень `PartsStatus` 404×34 на `(16, 16)`; если видна шкала `ICE` из `SledController`, корень сдвигается на `(254, 16)`, как старая строка значков.
- По квадрату 34×34 (`Part_<id>`) на каждую установленную деталь из `Config.PartsLoot.LaunchSet` (проверка `Slot_<слот> == id`); пустые слоты скрыты.
- В квадрате:
  - `PartIcon` 24×24 — `Ui.icon` из `Config.Parts[id].Icon` (новые иконки Opus из листа 8×5: ⛸, 🦔, 🎿, 🚀, 🦌, 🔗 уже поддержаны; при смене детали в слоте иконка пересоздаётся);
  - `WearBar` / `WearFill` снизу — `Wear_<слот>` 0–100, по умолчанию 100; зелёная, ниже `Config.Care.Warn` — оранжевая;
  - оранжевая обводка `WarnStroke` 2 px при износе ниже `Care.Warn`;
  - при `Broke_<слот> = true` — красный фон (`Ui.Colors.Red`, прозрачность 0.05), красная полоска и иконка `❌` (`BrokenMark`) сверху справа.
- Обновление 0.15 с. На время, пока в `SledHud` ещё есть старый `PartsRow`, скрипт его скрывает (`hideOldRow`) — после патча Opus это перестанет быть нужно.

## Патч для Opus: убрать старую строку из `SledController.client.luau`

В `SledController` заменить блок `partsRow` / `showParts` / `partIcons` (строки ~76–111) и убрать вызовы в `PreSimulation`:

1. Удалить объявления `local partsRow = ...`, `local partsList = ...`, `local partsShown = ""`, функции `showParts` и `partIcons`.
2. В блоке обновления HUD (район строк 319–329) удалить:
```lua
		partsRow.Position = UDim2.fromOffset(if ice > 0.5 then 254 else 16, 16)
		showParts(partIcons(hs))
```
и в ветке `else`:
```lua
		showParts("")
```
3. Если Opus захочет оставить значки набора полозьев/сидений (Runners/Seats), их можно добавить в `PartsStatus` отдельными квадратами; в ТЗ GUI-6 их нет.

## Проверка

- В Studio не переносилось и в Play не проверялось (MCP без подключения). Нужно проверить установку, износ, поломку, смену детали в слоте, шкалу ICE и 1280×720 / 1920×1080.
