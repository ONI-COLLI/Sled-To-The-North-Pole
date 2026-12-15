# M7 — игра пешком, ядро правил

Дата: 15.12.2026, DeepSeek 4.1
Ветка: `deepseek/M7-onfoot`
Статус: **частично, в Play не проверено.** Смена в Studio — 21.12, вечер.

## Что сделано

`src/ServerScriptService/Services/OnFootService.server.luau`

- `Config.OnFoot`: скорость, обочина ×0.7, дистанции 60/400, возврат через 20 с, тепло 30, множители 1.5/3, факел +50%.
- Пешком по дороге — 16, по обочине — 11.2, на льду — 16 (скольжение не сделано).
- Тепло: сервер добавляет расход сверх `WarmthService`, чтобы пешком выходило ×1.5 от езды, в глуши ×3; факел делит на 1.5. У костра добавка выключается.
- Отставший: если сани дальше 400 studs и игрок не приближается 20 с — возврат на свободное место, `Warmth = 30`, затемнение.
- `RunManager` не правится: его возврат на 600 studs остаётся как страховка.
- `RunReset` снимает таймеры и возвращает `WalkSpeed`.
- При `Config.OnFoot.Enabled = false` модуль ничего не делает.

`src/StarterPlayer/StarterPlayerScripts/OnFootHUD.client.luau`

- «Waiting for <name>» всем, если кто-то дальше 60 studs.
- Пешему — строка «Sled N m» со стрелкой к саням.
- Затемнение при возврате.

`ReplicatedStorage.Remotes.OnFootReturn` создаётся сервером при старте.

## Добавлено 16.12

- `ChopService.server.luau`: деревья `Pine` у обочины получают `ChopPrompt`; с топором в руках (`Prop` + `ItemId = Axe`) 4–6 ударов; после последнего дерево удаляется, рядом падает физическое полено `Firewood` (тег `Prop`).
- Гудок: клиент создаёт действие `CallSled` (H) в `Inputs.PlayerContext`; сервер рассылает `SledHorn`; всем показывается «HORN! The sled is here» на 1.5 с.
- Хижина: существующий `Stop_Cabin` с `StopHut` и костром показывается подсказкой «Hunter's Hut — warm up, search the crates» в радиусе 60 studs.
- `Config.OnFoot`: `ChopHits = {4,6}`, `ChopRange = 9`, `TreeNames = {"Pine"}`.
- Подсказка глуши: сервер ставит атрибут `InWild`; клиент показывает «Too cold out here — head back to the road».

## Чего ещё нет

- Скольжение на льду.
- Разбор камней и льда киркой.
- Точки интереса и их частота 2–3 на секцию: хижина пока одна из существующих стоянок `TrackGen`, отдельного спавна POI нет.
- Волки/холод в глуши проверяются только косвенно через тепло; отдельной подсказки «Too cold out here» нет.
- Звук гудка: нет ID ассета.

Это значит, что половина M7 к запуску ещё не готова: есть правила и HUD, но нет хижины и рубки.

## Что не проверено

- В Play не запускалось.
- Не проверено, что `RunState.section.spine` доступен и не меняется под игроком.
- Не проверено, что `Seat:Sit` возвращает игрока именно на свободное место, а не на водительское.
- Не проверено, что дополнительный расход тепла не спорит с `WarmthService` и костром.
- Не проверено, что `WalkSpeed` не сбрасывается другими скриптами.
- `OnFootReturn` может не создать клиент, если `Enabled` включён не у всех.

## Файлы

- `src/ReplicatedStorage/Shared/Config.luau` — только `OnFoot`.
- `src/ServerScriptService/Services/OnFootService.server.luau`
- `src/StarterPlayer/StarterPlayerScripts/OnFootHUD.client.luau`
- `handoff/deepseek/M7/REPORT.md`
