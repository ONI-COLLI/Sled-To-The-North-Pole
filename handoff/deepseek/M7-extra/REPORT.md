# M7 — дополнение после слияния: рубка, гудок, хижина, глушь

Дата: 16.12.2026, DeepSeek 4.1
Ветка: `deepseek/M7-extra`

## Что сделано

Портировано на новый `main` (после развилок и правок Opus):

- `ChopService.server.luau`: деревья `Pine` у обочины получают `ChopPrompt`; с топором в руках (`Prop` + `ItemId = Axe`) 4–6 ударов; после последнего дерево удаляется, рядом падает физическое `Firewood` (тег `Prop`).
- Расстояние до дороги в `ChopService` считается до отрезков основной оси и веток развилки (`sideRoads`), как в исправленном `OnFootService`.
- `Config.OnFoot`: `ChopHits = {4,6}`, `ChopRange = 9`, `TreeNames = {"Pine"}`.
- Гудок `H`: клиент создаёт `InputAction` `CallSled` в `Inputs.PlayerContext`; сервер рассылает `SledHorn`; всем показывается «HORN! The sled is here» на 1.5 с.
- Подсказка хижины: `Stop_Cabin` показывает «Hunter's Hut — warm up, search the crates» в радиусе 60 studs.
- Подсказка глуши: сервер ставит `InWild`; клиент показывает «Too cold out here — head back to the road».
- `MineService.server.luau`: камни `Rock` и льдины `IceBlockA/B` у обочины; кирка в руках, 4–6 ударов; 70% — металлолом 2–6 ⚙, 30% — кристалл +2 ❄ всем.
- Лёд пешком: `Config.OnFoot.IceWalkSpeed = 17`; полноценное скольжение с инерцией не сделано, только скорость.

## Что не проверено

- В Play не запускалось: ни рубка, ни гудок, ни подсказки.
- Не проверено, что `Pine`-модели после `Dress` имеют деталь `Bark` и что prompt на неё ставится.
- Не проверено, что созданное полено подхватывается `PropService` (тег `Prop`, `ItemId = Firewood`, `PrimaryPart`).
- Не проверено, что `InputAction`, созданный из клиента, срабатывает по H.
- Не проверено, что подсказка хижины не конфликтует с `Waiting for` и `HORN`.

## Файлы

- `src/ReplicatedStorage/Shared/Config.luau` — только три поля в `OnFoot`.
- `src/ServerScriptService/Services/ChopService.server.luau`
- `src/ServerScriptService/Services/OnFootService.server.luau`
- `src/StarterPlayer/StarterPlayerScripts/OnFootHUD.client.luau`
- `handoff/deepseek/M7-extra/REPORT.md`
