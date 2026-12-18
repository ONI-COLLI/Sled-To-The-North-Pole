# GUI-3 — окно управления

Дата: 17.12.2026, DeepSeek 4.1
Ветка: `deepseek/GUI-3` (поверх обновлённой `deepseek/GUI-2`, актуальная `main` `7ca634c`; стиль `Ui.skin` применяется автоматически)

## Что сделано

`src/StarterPlayer/StarterPlayerScripts/ControlsWindow.client.luau`:

- `ScreenGui` `ControlsGui`, окно `CONTROLS` (`ControlsWindow`, 800×480), через `Shared.Ui`; `Menu = true`, `Ui.autoScale`; открывается из меню `Controls` (GUI-2 ищет окно по имени).
- Две колонки: `ON THE SLED` и `ON FOOT`; по 7 и 6 строк (строка `V — camera view` убрана: в актуальной `main` `ViewCamera` оставил только первое лицо, `ToggleView` никем не слушается).
- Две версии таблицы: клавиатура/мышь и геймпад. Версия выбирается по `UserInputService.PreferredInput` и перестраивается при смене ввода. В заголовке колонки стоит `KEYBOARD` или `GAMEPAD`.
- Названия клавиш читаются из `InputAction` (`ResetSled` в `SledContext`; `EngineBoost`, `SledHorn`, `GrabUse`, `DropItem`, `AttachItem`, `ReloadGun`, `ToggleView` в `PlayerContext`), если действия и биндинга ещё нет — берётся запасная подпись из ТЗ. Для геймпада `KeyCode` переводится в короткие имена `A/B/X/Y/L1/L3/D-Pad ↓/L-Stick ↑`.
- Клавиатура: `W`, `A / D`, `S`, `Space`, `R`, `Shift`, `H`; на ногах `E`, `LMB`, `G`, `F`, `T`, `H`.
- Геймпад: `L-Stick ↑`, `L-Stick ←/→`, `L-Stick ↓`, `A`, `Y`, `L1`, `D-Pad ↓`; на ногах `B`, `X`, `Y`, `X`, `L1`, `D-Pad ↓` (реальные биндинги читаются из `InputAction`, fallback — по таблицам ТЗ и `SledController`/`OnFootHUD`).
- Все элементы с именами (`ControlsWindow`, `SledColumn`, `FootColumn`, `KeyPill`, `KeyLabel`, `ActionLabel`, `ControlsFooter`), кнопка закрытия `CloseButton` из `Ui.window`.
- Нижняя строка меняется по вводу: `M opens the menu` для клавиатуры, `D-Pad → opens the menu` для геймпада.

## Проверка

- В Studio не переносилось и в Play не проверялось: на момент работы MCP не видел подключённых экземпляров Studio. Логика ввода/вывода проверена по коду; в Play нужно сверить каждую строку с игрой (ТЗ GUI-3) на клавиатуре и геймпаде.

## Что нужно от Opus

- Перенести `ControlsWindow.client.luau` в `StarterPlayerScripts` (или принять ветку после GUI-2).
- Проверить в Play на клавиатуре и геймпаде; если у `ReloadGun`/`AttachItem` в Studio другие биндинги — окно покажет их автоматически.
