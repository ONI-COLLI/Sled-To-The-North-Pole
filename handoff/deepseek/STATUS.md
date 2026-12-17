# DeepSeek — статус на 17.12.2026 (вечер)

База: `main` `f61887c` (Opus уже влил GUI-1, добавил лист 30 иконок `assets/icons/icons.png` с `Ui.icon` / `Ui.setText` и файл `TZ_Stages.md`).

## Ветки и PR

| Задача | Ветка | PR | Файлы | Статус |
|---|---|---|---|---|
| GUI-2 | `deepseek/GUI-2` | #20 | `Menu.client.luau`, `handoff/deepseek/GUI-2/REPORT.md` | Перебазировано на `main`. Синтаксис Luau OK. В Play на новой main не проверено. |
| GUI-3 | `deepseek/GUI-3` | #23 (base `deepseek/GUI-2`) | `ControlsWindow.client.luau`, `handoff/deepseek/GUI-3/REPORT.md` | Готово, Luau OK. В Play не проверено. |
| GUI-4 | `deepseek/GUI-4` | #24 (base `deepseek/GUI-2`) | `SettingsWindow.client.luau`, `handoff/deepseek/GUI-4/REPORT.md` | Готово, Luau OK. В Play не проверено. |
| Этап 1: HUD дня/ночи | `deepseek/ST1-daynight` | #25 (base `main`) | `DayNightHud.client.luau`, `handoff/deepseek/ST1-daynight/REPORT.md` | Готово, Luau OK. Ждёт `Config.DayNight`, `RunInfo.Clock` и иконки `☀`/`🌙`. |
| Этап 3: прокрутка деталей | `deepseek/ST3-parts-scroll` | #26 (base `main`) | `handoff/deepseek/ST3-parts-scroll/REPORT.md` | Точный патч для `PartsShopHud.client.luau` (файл Opus не менялся). В Play не проверено. |

## Что важно для Opus

- **GUI-2:** меню ищет настоящие окна `ControlsWindow` / `SettingsWindow` по имени и атрибуту `Menu` в `PlayerGui`; заглушки `ControlsStub` / `SettingsStub` — только пока настоящих окон нет. `M` закрывает меню или открывает его поверх другого окна.
- **GUI-3:** клавиши читаются из `InputAction`; для геймпада отдельная таблица, переключение по `PreferredInput`. Если в Studio другие биндинги `ReloadGun` / `AttachItem` — подхватятся сами.
- **GUI-4:** нужно читать `Set_Volume`, `Set_Shake`, `Set_Fov`, `Set_Tips` в `SledAudio`, `SledController`, `Tutorial`. Для надёжного `Hide HUD` с прицелом: назвать `dot` в `PropClient` именем `Crosshair` (сейчас ищется ещё и по размеру 6×6 в центре `PropHud`). В `Ui.button` hover помнит исходный цвет — локально обойдено.
- **HUD дня/ночи:** добавить `Config.DayNight` (таблица в отчёте), `RunInfo.Clock`; в `assets/icons/build.py` и `Ui.ICON` добавить `"☀"` и `"🌙"` (индексы 30, 31). Если границы ночи не 20:24–03:36, задать `NightStart` / `NightEnd`.
- **Прокрутка деталей:** вставить патч из `handoff/deepseek/ST3-parts-scroll/REPORT.md` в `PartsShopHud.client.luau`; 5 деталей — окно 442 px без прокрутки, 9 — 560 px со `ScrollingFrame`.

## Проверка

- Все новые скрипты прогнаны через `luau-compile` (скачанный Luau CLI): `Menu`, `ControlsWindow`, `SettingsWindow`, `DayNightHud` компилируются без ошибок.
- В Studio ничего не переносилось: MCP не видел подключённых экземпляров. Play-тесты и скриншоты — на стороне Opus после переноса.

## Старые ветки

- PR #21 (`deepseek/GUI-atlas`) и #22 (`deepseek/GUI-all`) — старые эксперименты с пиксельным атласом и сборкой GUI-3…9 до обновления `main`; новые ветки выше их заменяют (GUI-5…9 из #22 ещё не адаптированы под `Ui.icon` и новую `main`).
