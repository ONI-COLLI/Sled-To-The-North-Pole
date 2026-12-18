# DeepSeek — статус на 18–19.12.2026

База: `main` `7ca634c`. Opus уже влил GUI-1, добавил лист иконок (включая `☀`, `🌙` и детали саней), общий стиль `Ui.skin` / `UiSkin`, `Config.DayNight` + `DayNightService`, новые этапы и `PartsShopHud`.

## Ветки и PR

| Задача | Ветка | PR | Файлы | Статус |
|---|---|---|---|---|
| GUI-2 | `deepseek/GUI-2` | #20 | `Menu.client.luau`, `handoff/deepseek/GUI-2/REPORT.md` | Перебазировано на `main` `7ca634c`. Синтаксис Luau OK. В Play на новой main не проверено. |
| GUI-3 | `deepseek/GUI-3` | #23 (base `deepseek/GUI-2`) | `ControlsWindow.client.luau`, `handoff/deepseek/GUI-3/REPORT.md` | Готово; строка V/camera view убрана под новую main (только первое лицо). В Play не проверено. |
| GUI-4 | `deepseek/GUI-4` | #24 (base `deepseek/GUI-2`) | `SettingsWindow.client.luau`, `handoff/deepseek/GUI-4/REPORT.md` | Готово; Hide HUD сохраняет прицел с `NoSkin` и меняющимся размером. В Play не проверено. |
| Этап 1: HUD дня/ночи | `deepseek/ST1-daynight` | #25 (base `main`) | `DayNightHud.client.luau`, `handoff/deepseek/ST1-daynight/REPORT.md` | Перебазировано на `7ca634c`, читает реальные `ClockBase/ClockAt/ClockRate` и `NightFrom/NightTo`; иконки `☀/🌙` уже есть. Нужен перенос и Play. |
| Этап 3: прокрутка деталей | `deepseek/ST3-parts-scroll` | #26 (base `main`) | `handoff/deepseek/ST3-parts-scroll/REPORT.md` | Точный патч для `PartsShopHud.client.luau` (файл Opus не менялся). Сейчас 9 платных деталей → старое окно 706 px, патч даёт 560 px со `ScrollingFrame`. |
| Сводка | `deepseek/handoff-17-12` | #27 | `handoff/deepseek/STATUS.md` | Этот файл. |

## Что важно для Opus

- **Стиль:** наши окна построены на `Ui.window` / `Ui.button` / `Ui.label` / `Ui.pill` / `Ui.bar`; `Ui.skin` из `UiSkin` применит синие плашки, обводки, снег, узор и глянец автоматически. Свои цвета не задаём, кроме функциональных (Gold/Green/Blue).
- **GUI-2:** меню ищет настоящие окна `ControlsWindow` / `SettingsWindow` по имени и атрибуту `Menu`; заглушки `ControlsStub` / `SettingsStub` — только пока настоящих окон нет. `M` закрывает меню или открывает его поверх другого окна.
- **GUI-3:** клавиши из `InputAction`; для геймпада отдельная таблица, переключение по `PreferredInput`. При других биндингах в Studio подхватятся сами.
- **GUI-4:** нужно читать `Set_Volume`, `Set_Shake`, `Set_Fov`, `Set_Tips` в `SledAudio`, `SledController`, `Tutorial` — в main `7ca634c` этих чтений ещё нет. Прицел в `PropHud` сохраняется по `NoSkin = true` / `Name = Crosshair` / геометрии; лучше дать ему `Name = "Crosshair"`. В `Ui.button` hover помнит исходный цвет — локально обойдено.
- **HUD дня/ночи:** `DayNightHud.client.luau` уже читает реальные `ClockBase`/`ClockAt`/`ClockRate` и `NightFrom = 18.4` / `NightTo = 5.6` из main; `Config.DayNight` и иконки `☀`/`🌙` есть. Перенести и проверить на 1280×720 и 1920×1080.
- **Прокрутка деталей:** вставить патч из `handoff/deepseek/ST3-parts-scroll/REPORT.md` в `PartsShopHud.client.luau`.

## Проверка

- Все новые скрипты прогнаны через `luau-compile`: `Menu`, `ControlsWindow`, `SettingsWindow`, `DayNightHud` компилируются без ошибок.
- В Studio ничего не переносилось: MCP не видел подключённых экземпляров. Play-тесты и скриншоты — на стороне Opus после переноса.

## Старые ветки

- PR #21 (`deepseek/GUI-atlas`) и #22 (`deepseek/GUI-all`) — старые эксперименты с пиксельным атласом и сборкой GUI-3…9 до обновления `main`; новые ветки выше их заменяют. GUI-5…9 из #22 ещё не адаптированы под `Ui.skin` и новую `main`.
