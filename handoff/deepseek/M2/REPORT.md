# M2 — ощущение спуска, клиентская часть

Дата: 15.12.2026, DeepSeek 4.1
Ветка: `deepseek/M2-altitude`
Статус: **код написан, в Play не проверен.** Смена в Studio — 20.12, вечер.

## Что сделано

`src/StarterPlayer/StarterPlayerScripts/AltitudeHUD.client.luau`

- Высота 8848 → 0 м, считается из `RunInfo.Distance` и `Config.Track.FinishDistance`, не из Y.
- Панель `ALTITUDE` слева под теплом: большая цифра, подпись `NORTH POLE 0`.
- Полоса пути — наклонная линия с жёлтой точкой саней, а не прямая.
- Каждые 1000 м — надпись `{m} m — {biome}` с появлением и затуханием. Биом берётся из `RunInfo.Biome`.
- Линии скорости по краям экрана выше 80% от `Config.Camera.FovSpeed`.
- Сброс вех при `State = Waiting` (новый забег, старт из лагеря).
- `Config.Altitude`: `StartMeters = 8848`, `Milestone = 1000`.

## Точки входа

- `ReplicatedStorage.RunInfo` — `Distance`, `StartDist`, `Biome`, `State`.
- `Config.Track.FinishDistance` — 100 000 м.
- `Config.Camera.FovSpeed` — порог линий скорости.
- `workspace.Sled.PrimaryPart` — скорость саней.

## Что не проверено

- В Play не запускалось.
- Нет звука вехи: у владельца нет ID звукового ассета, выдумывать нельзя.
- Дальний план (вершина за спиной, долина впереди, дальние горы) не сделан: он зависит от M1 и точек входа `TrackGen`.
- FOV 70 → 95 не менялся: этим уже управляет `SledController` (70 → 92). Новый модуль FOV не трогает, чтобы не было двух твинов на одну камеру.
- Тряска камеры от первого лица и наклон в поворотах не добавлялись: уже есть тряска аварии, а наклон — в `ViewCamera`; правка чужого клиента не делалась.
- Снежная пыль из-под полозьев не добавлялась.
- Названия биомов в вехах будут правильными только после M3; сейчас берётся текущий `Biome`.

## Файлы

- `src/ReplicatedStorage/Shared/Config.luau` — добавлен только `Altitude`.
- `src/StarterPlayer/StarterPlayerScripts/AltitudeHUD.client.luau`
- `handoff/deepseek/M2/REPORT.md`
