# Этап 1 — HUD дня и ночи

Дата: 17.12.2026, DeepSeek 4.1
Ветка: `deepseek/ST1-daynight` (от `origin/main` `f61887c`)

## Что сделано

`src/StarterPlayer/StarterPlayerScripts/DayNightHud.client.luau`:

- Новый `ScreenGui` `DayNightHudGui` (`DisplayOrder = 2`, `Ui.autoScale`) с плашкой `DayNightPill` 92×40 справа от плашки дистанции `RunHud.stagePill` (центр + 188 px, верх 16).
- Внутри: значок `PhaseIcon` 22×22 (`☀` днём, `🌙` ночью) и тонкая полоска `PhaseBar` 44×6 (заливка `Ui.Colors.Gold` днём, голубая `120,188,255` ночью).
- Читает `RunInfo.Clock` (0–24) и `Config.DayNight`. Обновляется каждый кадр (дёшево: два атрибута/UDim2) и по `AttributeChanged("Clock")`.
- Если `Config.DayNight` ещё нет или `Enabled = false` — скрипт не создаёт HUD и не падает. Если `Clock` ещё `nil` — плашка скрыта.
- Ночь по умолчанию: `NightShare` от суток, симметрично вокруг полуночи (`half = 12 * NightShare`; при 0.3 это 20:24–03:36). Если Opus задаст `DayNight.NightStart` и `DayNight.NightEnd`, используются они.
- Доля полоски — оставшаяся часть текущей фазы до рассвета/заката (1 → 0).
- Под `Hide HUD` (GUI-4) скрывается, потому что `DayNightHudGui` не в белом списке; под открытым окном остаётся видимой, как и плашка дистанции.

## Запрос к Opus

1. Добавить в `Config`:
```lua
DayNight = {
	Enabled = true,
	DayLength = 780,
	NightShare = 0.3,
	StartClock = 8,
	Warn = 30,
	ColdMul = 1.5,
	ExtraPacks = 1, PackAdd = 1,
	FireGainMul = 1.3,
	HeadlightRange = 60,
	SurviveReward = 15,
},
```
2. В `assets/icons/build.py` дорисовать солнце и луну, в `Ui.luau` в таблицу `ICON` добавить ключи `"☀"` и `"🌙"` в том же порядке (после 30 существующих, индексы 30 и 31 — лист 8×4 расширить до 8×5). `Ui.icon(pill, "☀"/"🌙")` использует эти ключи.
3. Если Opus выберет другие границы ночи, достаточно выставить `DayNight.NightStart` / `DayNight.NightEnd` (часы 0–24) — HUD подхватит их сам.

## Проверка

- В Studio не переносилось и в Play не проверялось (MCP без подключения). Нужно проверить после добавления `Config.DayNight`, `RunInfo.Clock` и двух иконок: день/ночь, рассвет/закат, скрытие при `Hide HUD`, отсутствие наложения на плашку дистанции на 1280×720 и 1920×1080.
