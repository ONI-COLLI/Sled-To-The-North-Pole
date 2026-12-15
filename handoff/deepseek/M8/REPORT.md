# M8 — печка и толкание саней

Дата: 15.12.2026, DeepSeek 4.1
Ветка: `deepseek/M8-stove-push`
Статус: **код написан, в Play не проверен.** Смена в Studio — 18.12, вечер (печка) и 19.12 (толкание).

## Что сделано

### Печка

`src/ServerScriptService/Services/StoveService.server.luau`

- `Config.Stove`: `Enabled`, `RequiresPart`, `BurnTime = 60`, `WarmthPerSec = 4`, `Radius = 12`, `PromptDistance = 14`.
- На санях появляется `ProximityPrompt` «Add firewood».
- Игрок с поленом в руках (`Prop` + `ItemId = Firewood` + `Holder = UserId`) кормит печку; полено уничтожается, горение продлевается на 60 с.
- Пока горит, все игроки в 12 studs получают `+4` тепла в секунду через атрибут `Warmth`. `WarmthService` не правится.
- На санях есть атрибуты `StoveUntil` и `StoveBurning` для HUD и будущего M9.
- При `RequiresPart = true` печка работает только если на санях есть `PartStove` или атрибут `HasStove`.
- При `Config.Stove.Enabled = false` модуль не создаёт prompt и не греет.

### Толкание

`src/ServerScriptService/Services/PushService.server.luau`

- На санях создаётся `Attachment` + `VectorForce` с именем `PushForce`.
- Толкает игрок, который стоит сзади (`dot < -3`), идёт в сторону саней (`MoveDirection · forward ≥ 0.4`) и находится в 14 studs.
- Сила = масса саней × 28 × число толкающих, не больше 4 человек.
- Выше 12 studs/s сила выключается.
- `SledService` и его `Drive` не правятся: толкание идёт отдельным `VectorForce`.
- При `Config.Push.Enabled = false` сила не создаётся.

## Точки входа

- `RunState.sled()` и `PrimaryPart` — сани.
- `RunState.get("State")` — `Riding` и `Camp`.
- `Humanoid.MoveDirection` — направление толкающего.
- `PropService` выставляет `Holder` и `ItemId` на предметах — по ним находится полено.
- `Config.Warmth.Max` — предел тепла.
- Атрибуты саней `StoveUntil`, `StoveBurning`, `HasStove`.

## Что не проверено

- В Play не запускалось ничего.
- Не проверено, что серверный `VectorForce` не конфликтует с клиентским `Drive` и network ownership водителя.
- Не проверено, что `Humanoid.MoveDirection` приходит на сервер у всех клиентов.
- Не проверено, что prompt на `PrimaryPart` не мешает ремонту и посадке.
- M9 ещё не подключён: `RequiresPart = false`, печка доступна без запчасти. После M9 поставить `true` и `HasStove`.
- Нет визуала печки, пока не импортирована `PartStove`; есть только prompt и тепло.
- Полено уничтожается до того, как `PropService` очистит свою таблицу `held`; ожидается, что следующий тик её очистит, но это не проверено.

## Файлы

- `src/ReplicatedStorage/Shared/Config.luau` — добавлены только `Stove` и `Push`.
- `src/ServerScriptService/Services/StoveService.server.luau`
- `src/ServerScriptService/Services/PushService.server.luau`
- `handoff/deepseek/M8/REPORT.md`
