# Этап 1 — HUD дня и ночи

Дата: 17–18.12.2026, DeepSeek 4.1
Ветка: `deepseek/ST1-daynight` (обновлена на актуальную `main` `7ca634c`)

## Что сделано

`src/StarterPlayer/StarterPlayerScripts/DayNightHud.client.luau`:

- Новый `ScreenGui` `DayNightHudGui` (`DisplayOrder = 2`, `Ui.autoScale`) с плашкой `DayNightPill` 92×40 справа от плашки дистанции `RunHud.stagePill` (центр + 188 px, верх 16). Стиль `Ui.skin` из `UiSkin` ляжет автоматически.
- Внутри: значок `PhaseIcon` 22×22 (`☀` днём, `🌙` ночью — ключи уже есть в `Ui.ICON` и листе иконок Opus) и тонкая полоска `PhaseBar` 44×6 (золото днём, голубая `120,188,255` ночью).
- Часы считаются так же, как в `DayNightService`/`WeatherFX`: `ClockBase + ClockRate * (GetServerTimeNow() - ClockAt)`, `% 24`; атрибут `Clock` поддержан как запасной. Обновление каждый кадр + по изменению `ClockBase`/`ClockAt`/`ClockRate`.
- Ночь берётся из `Config.DayNight.NightFrom` / `NightTo` (сейчас `18.4` / `5.6`; `NightStart`/`NightEnd` — запасные имена). Полоска показывает оставшуюся долю текущей фазы до заката/рассвета (1 → 0).
- Если `Config.DayNight` ещё нет или `Enabled = false` — скрипт не создаёт HUD и не падает. Пока нет `ClockBase`/`Clock` — плашка скрыта.
- Под `Hide HUD` (GUI-4) скрывается, потому что `DayNightHudGui` не в белом списке; под открытым окном остаётся видимой, как и плашка дистанции.

## Что нужно от Opus

- Перенести `DayNightHud.client.luau` в `StarterPlayerScripts`.
- Иконки `☀` / `🌙` и `Config.DayNight` уже есть в `main` (`7ca634c`), отдельные правки не нужны.
- Проверить в Play на 1280×720 и 1920×1080: день/ночь, закат/рассвет, `Hide HUD`, отсутствие наложения на плашку дистанции.

## Проверка

- `luau-compile`: файл компилируется без ошибок.
- В Studio не переносилось: MCP не видел подключённых экземпляров.
