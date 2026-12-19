# Физика катания: аркадный Stick / Carve / Slide + кооп-вес, наклон и подскок

Дата: 19.12.2026, DeepSeek 4.1
Ветка: `deepseek/ride-physics` (от `origin/main` `867aef8`)

## Что изменено

- `src/ReplicatedStorage/Shared/Config.luau` — новая таблица **`Config.Ride`** (~50 констант, сгруппированы и подписаны):
  - 4 точки контакта полозьев (`SampleX`, `SampleFront`, `SampleBack`, `SampleLift`, `SampleReach`, `GroundMinHits`);
  - толчок и ритм (`PushHoldMul`, `PushKickVel`, `PushKickFade`, `PushKickCooldown`, `PushCadenceMin/Max`, `PushRhythmBonus`, `PushRhythmMax`);
  - стояние (`StaticSlope`, `StickSpeed`, `StickDamp`);
  - сопротивление/склоны (`SnowResistMul`, `IceResistMul`, `DeepSnowDragMul`, `DeepSnowResistMul`, `DownhillResistReduce`, `UphillResistAdd`, `SideSlopeSlide`);
  - сцепление и срыв (`GripMul`, `IceGripMul`, `DeepSnowGripMul`, `SlipStart`, `IceSlipMul`, `DeepSlipMul`, `SlipRecover`, `SlideGripMul`, `SlideSteerMul`, `CounterSteerGrip`, `CarveGripBonus`, `CarveResistReduce`, `DriftExitBoost`, `WornGripLoss`);
  - руль (`SteerGain`, `SteerFullSpeed`, `SteerMinFactor`, `SteerHighFalloff`, `LowSpeedSteerAssist`);
  - вес/баланс (`PassengerLoad`, `PassengerBrakeLoad`, `PassengerGripBonus`, `PassengerTurnPenalty`, `RearGripBonus`, `FrontGripBonus`, `RearTurnPenalty`, `BalanceRange`, `TrailerAccelLoad`, `TrailerGripMul`);
  - кооп (`CoopLeanSteer`, `CoopLeanRoll`, `CoopHopWindow`, `CoopHopBonus`, `PassengerHopWobble`);
  - воздух/кочки/посадка (`AirSteerMul`, `DragMul`, `BumpHeight`, `BumpKick`, `BumpCooldown`, `LandingSpeed`, `LandingSlow`, `LandingWobble`).
- `src/StarterPlayer/StarterPlayerScripts/SledController.client.luau` — новая модель движения в `PreSimulation`:
  - **Stick:** статическое трение на склоне до `StaticSlope` (sin ≈ 0.16, ~9°); `StickDamp` гасит остаток; W даёт импульс-«клевок» (`PushKickVel`), повторные нажатия в окне `PushCadenceMin..Max` набирают `rhythm` до `PushRhythmMax` и усиливают следующий толчок; удержание W слабее (`PushHoldMul`); импульс гаснет к `PushMaxSpeed`.
  - **Carve:** поворот руля даёт твёрдое сцепление и бонус `CarveGripBonus` / меньшее сопротивление; на снегу боковой снос держится.
  - **Slide:** при боковой скорости выше `SlipStart` (на льду ×`IceSlipMul`, в целине ×`DeepSlipMul`) включается скольжение: сцепление ×`SlideGripMul`, руль слабее ×`SlideSteerMul`, контрруль в сторону сноса возвращает сцепление (`CounterSteerGrip`), выход из скольжения даёт `DriftExitBoost`.
  - **Земля:** 4 луча (перед/зад × лево/право) дают среднюю нормаль и покрытие (лёд / целина / снег); перепад высот > `BumpHeight` подбрасывает (`BumpKick`), приземление с ударом > `LandingSpeed` гасит часть хода и даёт крен; износ полозьев (`Wear_Runners < 30`) отнимает часть сцепления.
  - **Кооп:** вес пассажиров снижает разгон/торможение и повышает сцепление; кормовой баланс (`Balance` по Z сидений) даёт заднее сцепление и чуть хуже руль; наклон пассажиров A/D (`CoopLeanSteer`) докручивает руль и кренит сани (`CoopLeanRoll`); синхронный Space в окне `CoopHopWindow` добавляет импульс прыжка (`CoopHopBonus` за каждого), запоздавший подскок пассажира даёт крен (`PassengerHopWobble`).
  - **Ввод:** добавлены `InputAction` в `PlayerContext`: `RideThrottleUp` (W), `RideThrottleDown` (S), `RideLeanLeft` (A), `RideLeanRight` (D), `RideHop` (Space). Если `VehicleSeat.ThrottleFloat/SteerFloat` не приходят (как в тестовом Studio), берётся клавишный fallback; геймпад/тач по-прежнему через `VehicleSeat`.
  - Существующие мотор, ракеты, олени, наледь, `SpeedMul`/`SteerMul`, прицеп и `RunHud`/HUD сохранены; силы привода и прицеп учитывают `loadMul`/`trailerHitched`.
  - **Отладка:** `_G.RideDebug` (`fwd`, `lateral`, `sliding`, `grounded`, `onIce`, `offRoad`, `slope`, `sideSlope`, `heightSpread`, `throttle`, `steer`, `rhythm`, `passengers`, `lean`, `balance`); серверные атрибуты `workspace:SetAttribute("DebugRide", true)`, `DebugRideThrottle`, `DebugRideSteer`, `DebugRidePassengers`, `DebugRideLean`, `DebugRideBalance` для тюнинга в Studio без правки кода.
- `src/ServerScriptService/Services/SledService.server.luau` — RemoteEvent `Remotes.RideInput`: пассажир шлёт `(lean, hopSeq)`; сервер проверяет, что это `Seat` (не `VehicleSeat`) на `Sled`, и пересылает клиенту водителя `(userId, lean, hop)`; водитель применяет вес/наклон/синхронный подскок.

## Проверено в Play (solo, Studio, один игрок)

- Статическое трение: после установки на лёд/снег под уклоном сани стоят (`v ≈ 0.0003`), не сползают.
- Толчок: `DebugRideThrottle=1` разгоняет; серия нажатий `1/0` набирает `rhythm 0..3` и даёт импульсы сильнее удержания.
- Руль: на снегу поворот держит сцепление (`sliding=false`, боковой снос ~2–3), на льду срыв в `Slide` (боковой снос 12+ при скорости ~30).
- Торможение: 18.4 → 9.9 → 1.6 за 0.6 с; задний ход включается при `fwd < 2`.
- Кооп-вес/наклон через debug-атрибуты: `passengers=2, lean=1, balance=1` дают поворот вправо без руля (yaw −0.5, x +2.9), разгон ниже из-за `PassengerLoad`.
- Прыжок: Space при скорости 13.7 подбрасывает до +4 studs, приземление гасит часть скорости (23.3 → 15.4).
- `RideInput` RemoteEvent создаётся; ошибок в логах клиента/сервера нет.
- **Не проверено:** реальный `multiplayer_playtest` на 2 клиентах (владелец попросил не открывать — мало RAM), синхронный подскок, прицеп с пассажирами, заезд по всем биомам, телефон/геймпад. Тестовые скрипты и значения в Studio могут отличаться от финальных — скрипты перенесены в Studio, но место не сохранялось (сохранение — Opus/владелец).

## Как крутить дальше

- Все числа — в `Config.Ride`; в Studio можно менять `require(ReplicatedStorage.Shared.Config).Ride.<имя>` в клиентском рантайме и смотреть `_G.RideDebug`.
- После подбора зафиксировать значения в `Config.luau` и перенести в Studio.
