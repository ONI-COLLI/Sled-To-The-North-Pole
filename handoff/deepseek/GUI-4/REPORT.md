# GUI-4 — окно настроек

Дата: 17.12.2026, DeepSeek 4.1
Ветка: `deepseek/GUI-4` (от обновлённой `deepseek/GUI-2`, актуальная `main` `7ca634c`; стиль `Ui.skin` применяется автоматически)

## Что сделано

`src/StarterPlayer/StarterPlayerScripts/SettingsWindow.client.luau`:

- `ScreenGui` `SettingsGui`, окно `SETTINGS` (`SettingsWindow`, 500×510), через `Shared.Ui`; `Menu = true`, `Ui.autoScale`; меню GUI-2 находит его по имени и открывает в его `ScreenGui`.
- Строки: `Sound` (0–100, `Set_Volume`), `Camera shake` (`Set_Shake`), `Field of view` (60–90, `Set_Fov`), `Tips` (`Set_Tips`), `Hide HUD` (`Set_HideHud`).
- Ползунки: трек 160×14, заливка, круглый бегунок 26×26; тянутся мышью и касанием, значение округляется до целого; при изменении атрибута извне UI обновляется.
- Переключатели: кнопка 104×44, `ON` зелёная / `OFF` тёмная; `MouseEnter`/`MouseLeave` перекрашивают после встроенного hover `Ui.button` (он помнит исходный цвет).
- `Reset to default` (48 px) возвращает 100 / ON / 70 / ON / OFF и обновляет все элементы.
- `Hide HUD`: отключает все `ScreenGui`, кроме `MenuGui`, `ControlsGui`, `SettingsGui`, `ResultsGui`, `StartGui`; в `PropHud` (Opus) прячет только подсказки/прочие `GuiObject`, оставляя прицел (квадрат 6×6 в центре или имя `Crosshair`). При снятии флажка всё восстанавливается. Если Opus переименует прицел в `Crosshair`, код подхватит имя. В новой `main` прицел в `PropHud` помечен `NoSkin = true` и меняет размер (6 → 9 при наведении) — поэтому `isCrosshair` теперь проверяет `Name = "Crosshair"` или `NoSkin = true`, затем геометрию 6×6. Лучше всё же дать ему `Name = "Crosshair"`.
- Атрибуты по умолчанию выставляются, только если их ещё нет; после смерти не сбрасываются (клиентские атрибуты игрока).

## Проверка

- В Studio не переносилось и в Play не проверялось: MCP не видел подключённых экземпляров Studio. Нужно проверить клики/перетаскивание, `Hide HUD` при открытых окнах и возврат HUD, а также чтение атрибутов в `SledAudio`/`SledController`/`Tutorial` (Opus).

## Нужно от Opus

- Читать `Set_Volume`, `Set_Shake`, `Set_Fov`, `Set_Tips` в `SledAudio`, `SledController`, `Tutorial` (сейчас атрибуты только выставляются; `Hide HUD` уже работает на клиенте).
- Для надёжного сохранения прицела при `Hide HUD`: дать `dot` в `PropClient` имя `Crosshair` (сейчас ловится по геометрии 6×6).
- В `Ui.button` hover запоминает `base` при создании; для динамически перекрашиваемых кнопок это надо чинить в `Ui` или не перекрашивать их. В `SettingsWindow` обойдено локально.
