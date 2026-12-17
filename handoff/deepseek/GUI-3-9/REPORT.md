# GUI-3…GUI-9 — локальная сборка окон

Дата: 17.12.2026, DeepSeek 4.1
Ветка: `deepseek/GUI-all` (стек: GUI-atlas + GUI-1 + GUI-2 + новые окна)
Статус: **код и тексты подготовлены локально; в Studio не переносилось и в Play не проверялось.**

## Что подготовлено

| Задача | Файл | Что делает |
|---|---|---|
| GUI-3 | `ControlsWindow.client.luau` | Окно `CONTROLS`: две колонки «On the sled» / «On foot», клавиатура и геймпад; названия клавиш берутся из `InputAction`, где есть действие. |
| GUI-4 | `SettingsWindow.client.luau` | Окно `SETTINGS`: Sound 0–100, Camera shake, Field of view 60–90, Tips, Hide HUD, Reset to default; атрибуты `Set_Volume`, `Set_Shake`, `Set_Fov`, `Set_Tips`, `Set_HideHud`; Hide HUD прячет все ScreenGui кроме меню/окон и прицела. |
| GUI-5 | `TeamPanel.client.luau` | Панель команды под панелью высоты: только другие игроки; класс, имя до 14, тепло, `🛷/🚶`, `FROZEN`, мигание ниже 25; 4 раза в секунду. |
| GUI-6 | `PartsStatus.client.luau` | Квадраты 34×34 справа от SLED: установленные детали из `Config.PartsLoot.LaunchSet`, иконка, полоска износа, оранжевая рамка ниже `Config.Care.Warn`, красный фон и ❌ при `Broke_<slot>`. Старые текстовые значки удалены из `SledController`. |
| GUI-7 | `ResultsScreen.client.luau` | Новое окно итогов на `Remotes.RunResult`: заголовок, причина, полоса пути, Distance/Camps/Gifts/Time, счётчик ❄ за 1 с, `NEW RECORD!` при `best`, `Longest flight` при `flight`, `x2 Snowflakes` при ID пасса, `Ready` (нужен сервер), таймер. Старый экран `RunHud` скрыт. |
| GUI-8 | `HeldItemCard.client.luau` | Карточка предмета в руках справа внизу: иконка, название, патроны/`Reloading...`, число патронов/время горения, подсказки клавиш. Строка над предметом в `PropClient` не тронута. |
| GUI-9 | `StartWindow.client.luau` | Окно `START POINT`: список лагерей, выбранный зелёный, закрытые серые `Reach Camp N`; пока тестовые данные, есть хуки `GetStartOptions` / `SetStartStage`. |

## Подготовленные спрайты

`ny_pixel_ui_atlas/` (PR #21): 640×320, 96 кадров, 8 ролей × 4 состояния + 16 иконок × 4 состояния; палитра сведена к `TZ_GUI.md`, роли `red/green/blue/gold/snow/orange/purple/night`, иконки `play/gamepad/back/close/settings/users/...`. В `ny_pixel_ui_atlas/README.md` добавлена инструкция для Roblox: `ImageLabel.ScaleType=Slice`, `SliceCenter=Rect.new(20,12,60,28)`, отдельные `cells/*.png`, загрузка через Creator Dashboard / Open Cloud.

**Шрифт:** решением владельца интерфейс переводится на пиксельный шрифт. `FredokaOne` из `TZ_GUI.md` не пиксельный; `PixelifySans` отклонён из-за кривой кириллицы. Выбран **Handjet Bold** (OFL 1.1), полная кириллица/латиница/стрелки; подробности — `handoff/deepseek/GUI-FONT/REPORT.md`.

## Нужно от Opus

- **GUI-3/4:** ничего обязательного, кроме переноса; для `Set_Volume`, `Set_Shake`, `Set_Fov`, `Set_Tips` нужно чтение атрибутов в `SledAudio`, `SledController`, `Tutorial` (сейчас атрибуты только выставляются).
- **GUI-7:** поля `best`, `flight`, `ready` в `RunResult`; `Remotes.RunReady` для раннего старта; `x2 Snowflakes` уже читает `Config.Monetization`.
- **GUI-9:** `RemoteFunction Remotes.GetStartOptions` → `{options={{stage,label,unlocked}}, selected}`; `RemoteEvent Remotes.SetStartStage`; на `StartPicker` атрибут `OpensUI = "StartWindow"` и убрать циклическое переключение по E.
- **GUI-8:** перенести старую строку о предмете в руках из `PropClient` (оставить только строку над предметом на который смотрит игрок).
- **GUI-6:** старые `partsLabel`/`partIcons` удалены в `SledController` в этой ветке.
- **GUI-1:** `RunHud`/`SledController` правки уже в ветке; при слиянии GUI-1 перепроверить на актуальной Studio-версии.
- Загрузить `ny_pixel_ui_atlas/dist/cells/*.png` в Roblox (нужен `asset:write` или ручная загрузка), затем подключить `Ui.button`/иконки.

## Что не проверено

- В Studio не переносилось; скриншоты GUI-3…GUI-9 не сняты.
- Не проверялись клики, драг ползунков, скрытие HUD, панель команды на 2 игроках, итоги с реальным событием, карточка предмета, выбор старта.
- `ResultsScreen` ожидает поля `best`/`flight`/`ready`; без них строки скрыты и ошибок быть не должно.
- `StartWindow` без серверных Remote показывает тестовые данные и подпись об этом.

## Файлы

- `src/StarterPlayer/StarterPlayerScripts/ControlsWindow.client.luau`
- `src/StarterPlayer/StarterPlayerScripts/SettingsWindow.client.luau`
- `src/StarterPlayer/StarterPlayerScripts/TeamPanel.client.luau`
- `src/StarterPlayer/StarterPlayerScripts/PartsStatus.client.luau`
- `src/StarterPlayer/StarterPlayerScripts/ResultsScreen.client.luau`
- `src/StarterPlayer/StarterPlayerScripts/HeldItemCard.client.luau`
- `src/StarterPlayer/StarterPlayerScripts/StartWindow.client.luau`
- `src/StarterPlayer/StarterPlayerScripts/Menu.client.luau` (Controls/Settings теперь ищут окна по имени)
- `src/StarterPlayer/StarterPlayerScripts/SledController.client.luau` (удалён старый partsLabel)
- `src/StarterPlayer/StarterPlayerScripts/RunHud.client.luau` (старый результат скрыт)
