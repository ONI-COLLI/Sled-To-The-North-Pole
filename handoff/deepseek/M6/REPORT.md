# M6 — награда за стиль

Дата: 15.12.2026, DeepSeek 4.1
Ветка: `deepseek/M6-style`
Статус: **код написан, в Play не проверен.** Смена в Studio — 17.12, вечер.

## Что сделано

Сервер:

- `src/ServerScriptService/Services/StyleService.server.luau`
- `Config.Style` — все числа и флаг `Enabled`.
- Считает четыре награды:
  - **Air time:** сани выше 6 studs над дорогой дольше 2 с; +1 ❄ за каждые 20 studs полёта.
  - **Near miss:** край препятствия с тегом `Obstacle` или `Barrier` ближе 4 studs на скорости от 30; +2 ❄, не чаще раза в 2 с и один раз на препятствие.
  - **Clean run:** 1000 м без аварии; +10 ❄.
  - **Drift:** боковая скорость от 8 на льду дольше 1,5 с; +3 ❄, не чаще раза в 4 с.
- Сервер сам начисляет ❄ через `RunState.give`, потолок 40 ❄ за секцию.
- Награды получают все игроки с живым персонажем; при `Enabled = false` модуль не создаёт remote и соединений.
- `RunState.SledCrashed` сбрасывает счётчик чистого заезда.
- `RunState.StageCompleted` сбрасывает потолок и счётчики секции.
- `RunState.RunReset` сбрасывает всё; старт с базового лагеря не даёт награду за пропущенные километры.

Клиент:

- `src/StarterPlayer/StarterPlayerScripts/StyleHud.client.luau`
- Крупная надпись по центру, всплывает и гаснет; показывает только текст с сервера.
- `StyleReward` — новый `RemoteEvent`, создаётся сервером в `ReplicatedStorage.Remotes` при старте.

## Точки входа

- `RunState.get("State") == "Riding"` — считать только в пути.
- `RunState.get("Distance")` — чистый заезд и старт с лагеря.
- `RunState.sled()` и `PrimaryPart` — позиция и скорость саней.
- `RunState.SledCrashed` — сброс чистого заезда.
- `RunState.StageCompleted`, `RunState.RunReset` — сброс секции.
- `Surface = "Ice"` на дороге — занос.
- Теги `Obstacle` и `Barrier` — близкий проезд.

## Что не проверено

- В Play не запускалось: ни один сценарий M6.
- Не проверено, что серверный луч вниз не считает полётом трамплин, мост и перегиб.
- `Obstacle` в текущем коде нигде не ставится; near miss пока работает только на `Barrier` (завалы и валуны). После импорта Opus должен сохранить тег `Obstacle` или добавить его.
- Не проверено, что `FredokaOne` рисует `❄`.
- Потолок 40 ❄ за секцию и цены наград не проверены на экономике.
- События `SledAirborne` / `SledLanded` у Opus запрошены в журнале; код пока считает полёт сам.

## Файлы

- `src/ReplicatedStorage/Shared/Config.luau` — добавлен только блок `Style`.
- `src/ServerScriptService/Services/StyleService.server.luau`
- `src/StarterPlayer/StarterPlayerScripts/StyleHud.client.luau`
- `handoff/deepseek/M6/REPORT.md`
