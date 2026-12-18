# DeepSeek — статус на 18–19.12.2026

База: `main` `867aef8`. Opus уже влил GUI-1, добавил лист иконок (включая `☀`, `🌙` и детали саней), общий стиль `Ui.skin` / `UiSkin`, `Config.DayNight` + `DayNightService`, новые этапы и `PartsShopHud`.

## Ветки и PR

| Задача | Ветка | PR | Файлы | Статус |
|---|---|---|---|---|
| GUI-2 | `deepseek/GUI-2` | #20 | `Menu.client.luau`, `handoff/deepseek/GUI-2/REPORT.md` | Перебазировано на `main` `7ca634c`. Синтаксис Luau OK. В Play на новой main не проверено. |
| GUI-3 | `deepseek/GUI-3` | #23 (base `deepseek/GUI-2`) | `ControlsWindow.client.luau`, `handoff/deepseek/GUI-3/REPORT.md` | Готово; строка V/camera view убрана под новую main (только первое лицо). В Play не проверено. |
| GUI-4 | `deepseek/GUI-4` | #24 (base `deepseek/GUI-2`) | `SettingsWindow.client.luau`, `handoff/deepseek/GUI-4/REPORT.md` | Готово; Hide HUD сохраняет прицел с `NoSkin` и меняющимся размером. В Play не проверено. |
| Этап 1: HUD дня/ночи | `deepseek/ST1-daynight` | #25 (base `main`) | `DayNightHud.client.luau`, `handoff/deepseek/ST1-daynight/REPORT.md` | Перебазировано на `7ca634c`, читает реальные `ClockBase/ClockAt/ClockRate` и `NightFrom/NightTo`; иконки `☀/🌙` уже есть. Нужен перенос и Play. |
| Этап 3: прокрутка деталей | `deepseek/ST3-parts-scroll` | #26 (base `main`) | `handoff/deepseek/ST3-parts-scroll/REPORT.md` | Точный патч для `PartsShopHud.client.luau` (файл Opus не менялся). Сейчас 9 платных деталей → старое окно 706 px, патч даёт 560 px со `ScrollingFrame`. |
| GUI-5 | `deepseek/GUI-5` | #28 (base `main`) | `TeamPanel.client.luau`, `handoff/deepseek/GUI-5/REPORT.md` | Панель команды под AltitudeHUD; нужна иконка 🚶 в листе Opus. В Play не проверено. |
| GUI-6 | `deepseek/GUI-6` | #29 (base `main`) | `PartsStatus.client.luau`, `handoff/deepseek/GUI-6/REPORT.md` | Плитки 34×34 деталей, износ/поломка, сдвиг при ICE; патч SledController в отчёте. В Play не проверено. |
| GUI-7 | `deepseek/GUI-7` | #30 (base `main`) | `ResultsScreen.client.luau`, `handoff/deepseek/GUI-7/REPORT.md` | Новый экран итогов с опциональными best/flight/ready. В Play не проверено. |
| GUI-8 | `deepseek/GUI-8` | #31 (base `main`) | `HeldItemCard.client.luau`, `handoff/deepseek/GUI-8/REPORT.md` | Карточка предмета в руках; патч PropClient в отчёте. В Play не проверено. |
| GUI-9 | `deepseek/GUI-9` | #32 (base `main`) | `StartWindow.client.luau`, `handoff/deepseek/GUI-9/REPORT.md` | Окно START POINT с серверными Remote; пока гейт, чтобы не конфликтовать с StartPicker. В Play не проверено. |
| Этап 2.3: вороны | `deepseek/ST2-crows` | #33 (base `main`) | `CrowService.server.luau`, `handoff/deepseek/ST2-crows/REPORT.md` | Сервис ворон-воришек; нужны Config.Enemies.Crows, RunState.CrowTake (патч в отчёте), иконка 🐦. В Play не проверено. |
| Этап 4: особые места | `deepseek/ST4-landmarks` | #34 (base `main`) | `LandmarkService.server.luau`, `handoff/deepseek/ST4-landmarks/REPORT.md` | Метеостанция, деревня, ледокол; нужны теги на моделях, патч WolfService для альфы и Forecast в EventService. В Play не проверено. |
| Этап 4: особые места | `deepseek/ST4-landmarks` | #34 (base `main`) | `LandmarkService.server.luau`, `handoff/deepseek/ST4-landmarks/REPORT.md` | Метеостанция, деревня, ледокол; нужны теги на моделях, патч WolfService для альфы и Forecast в EventService. В Play не проверено. |
| Сводка | `deepseek/handoff-17-12` | #27 | `handoff/deepseek/STATUS.md` | Этот файл. |

## Что важно для Opus

- **Стиль:** наши окна построены на `Ui.window` / `Ui.button` / `Ui.label` / `Ui.pill` / `Ui.bar`; `Ui.skin` из `UiSkin` применит синие плашки, обводки, снег, узор и глянец автоматически. Свои цвета не задаём, кроме функциональных (Gold/Green/Blue).
- **GUI-2:** меню ищет настоящие окна `ControlsWindow` / `SettingsWindow` по имени и атрибуту `Menu`; заглушки `ControlsStub` / `SettingsStub` — только пока настоящих окон нет. `M` закрывает меню или открывает его поверх другого окна.
- **GUI-3:** клавиши из `InputAction`; для геймпада отдельная таблица, переключение по `PreferredInput`. При других биндингах в Studio подхватятся сами.
- **GUI-4:** нужно читать `Set_Volume`, `Set_Shake`, `Set_Fov`, `Set_Tips` в `SledAudio`, `SledController`, `Tutorial` — в main `7ca634c` этих чтений ещё нет. Прицел в `PropHud` сохраняется по `NoSkin = true` / `Name = Crosshair` / геометрии; лучше дать ему `Name = "Crosshair"`. В `Ui.button` hover помнит исходный цвет — локально обойдено.
- **HUD дня/ночи:** `DayNightHud.client.luau` уже читает реальные `ClockBase`/`ClockAt`/`ClockRate` и `NightFrom = 18.4` / `NightTo = 5.6` из main; `Config.DayNight` и иконки `☀`/`🌙` есть. Перенести и проверить на 1280×720 и 1920×1080.
- **Прокрутка деталей:** вставить патч из `handoff/deepseek/ST3-parts-scroll/REPORT.md` в `PartsShopHud.client.luau`.

## Что нужно от Opus по новым веткам

- **GUI-5:** иконка 🚶 в лист; до неё пеший режим показывает `FOOT`.
- **GUI-6:** удалить старую `partsRow`/`showParts`/`partIcons` из `SledController` (точный патч в отчёте).
- **GUI-7:** `Remotes.RunReady`, поля `ready`/`best`/`flight` в `RunResult` по желанию; старый результат скрывается через `Ui.openWindow`.
- **GUI-8:** убрать старую строку предмета в руках из `PropClient` (патч в отчёте), оставить строку над предметом под прицелом.
- **GUI-9:** `Remotes.GetStartOptions` / `Remotes.SetStartStage`, `OpensUI = "StartWindow"` на `StartPicker`, убрать циклическое переключение по `Triggered`.
- **CrowService:** `Config.Enemies.Crows`, `RunState.CrowTake` + обработчик в `PropService`, иконка `🐦`.
- **LandmarkService:** `Config.Landmarks`, теги `LandmarkGenerator` / `LandmarkTrader` / `LandmarkHold` на моделях (и `CrystalNode` у водопада), патч `WolfService.spawnPack(forceAlpha)` для логова ледокола, `RunInfo.Forecast` из `EventService`.

## Решение владельца 19.12

- В `main` (`867aef8`) Opus убрал `DayNightHud` и прокрутку `PartsShopHud`: «gui не надо, только физику». `CrowService` оставлен и принят.
- Ветки **GUI-2…GUI-9 не вливать**, пока владелец не попросит. Они остаются открытыми PR; актуальные для механик ветки — только `ST4-landmarks` (этап 4) и уже принятые `ST2-crows`.
- Все задачи DeepSeek по `TZ_Stages` и `TZ_GUI` (кроме GUI-10 «после запуска» и правок по приёмке Opus) сделаны в ветках.

## Проверка

- Все новые скрипты прогнаны через `luau-compile`: `Menu`, `ControlsWindow`, `SettingsWindow`, `DayNightHud` компилируются без ошибок.
- В Studio ничего не переносилось: MCP не видел подключённых экземпляров. Play-тесты и скриншоты — на стороне Opus после переноса.

## Старые ветки

- PR #21 (`deepseek/GUI-atlas`) и #22 (`deepseek/GUI-all`) — старые эксперименты с пиксельным атласом и сборкой GUI-3…9 до обновления `main`; новые ветки выше их заменяют. GUI-5…9 из #22 ещё не адаптированы под `Ui.skin` и новую `main`.
