# Этап 4 — `LandmarkService`: метеостанция, деревня, ледокол

Дата: 18.12.2026, DeepSeek 4.1
Ветка: `deepseek/ST4-landmarks` (от `origin/main` `867aef8`)

## Что сделано

`src/ServerScriptService/Services/LandmarkService.server.luau` (новый Script в `ServerScriptService.Services.LandmarkService`):

- **`LandmarkGenerator` (метеостанция):**
  - на детали создаётся `ProximityPrompt` `GeneratorPrompt` «Repair generator / Weather station» (`HoldDuration = 2`, E держать; `Interact` показывает иконку 🔧 и полоску удержания);
  - при срабатывании ищет рядом (26 studs) предметы `Prop` с `ItemId = FuelCan` (нужно 2) или `Firewood` (нужно 1). Если нет — `The generator needs 2 fuel cans or 1 firewood nearby`; если есть — уничтожает 2 канистры или полено, помечает генератор `Done = true`, выключает prompt, добавляет `PointLight`.
  - награда: `LootCrate`-ящик `WeatherStationCrate` с `ScrapMin/Max = Landmarks.StationScrap` (30–40) и `Gifts = 0` (LootService сам добавляет `OpenPrompt`) + `PropSpawn`-маркер инструмента (`Pickaxe` / `Axe` / `Shovel` → PropService). Всё созданное привязано к модели станции и отслеживается до `RunReset`.
  - `forecastLeft = 2`: на следующих двух участках при смене `Stage` рассылает `📡 Weather station forecast: ...`; если Opus выставит `RunInfo.Forecast` (`Blizzard` / `Avalanche` / `Aurora` / `Clear`), текст будет реальным прогнозом.
- **`LandmarkTrader` (деревня оленеводов):**
  - 3 промпта на `TraderCounter`: `Trade gift for scrap` — 1 подарок из `RunInfo.Gifts` → +`Landmarks.TradeGiftScrap` (10) ⚙; `Cook fish for everyone` — съедает лежащую/несомую `Fish`-пропу в 22 studs и даёт всем игрокам +`Config.Cargo.Items.Fish.Warmth` (35) тепла; `Buy reindeer team` — за `Landmarks.ReindeerCost` (60) ⚙ проверяет `RunState.spendScrap`, вызывает `PartsService.MountPart:Invoke(p, "Reindeer")`, при ошибке возвращает лом; повторно не продаёт (`ReindeerSold`).
  - Кулдаун 0.6 с на игрока; без денег/подарка/рыбы — понятное уведомление.
- **`LandmarkHold` (ледокол):**
  - при появлении тега вокруг детали (радиус 6–12 studs) ставит 3–4 `LootCrate`-ящика (`IcebreakerCrate1…`, LootService даёт стандартный лом/шанс подарка) и `PartSpawn`-маркер с `Prefer = Propeller` или `Rockets` (PartsService кладёт деталь двигателя).
  - Повторная настройка после `RunReset` очищает старые ящики/маркеры и создаёт заново; при уничтожении модели участка ссылки забываются.
- `FrozenFalls` отдельного кода не требует: кристаллы — `CrystalNode` (PropService), их теги ставит Opus; `CrystalNode` уже обрабатывается в `PropService.hitCrystal`.
- Своих табличек, меток и подсказок о местах сервис не создаёт. Конфиг читается безопасно: без `Config.Landmarks` используются значения из ТЗ.

## Что нужно от Opus

1. Добавить в `Config` таблицу (если ещё нет) и теги при расстановке моделей:
```lua
Landmarks = {
	Enabled = true,
	List = {
		{ Id = "WeatherStation", Km = 15, Model = "WeatherStation" },
		{ Id = "FrozenFalls",    Km = 35, Model = "FrozenFalls" },
		{ Id = "HerdersVillage", Km = 55, Model = "HerdersVillage" },
		{ Id = "Icebreaker",     Km = 75, Model = "Icebreaker" },
	},
	Flat = 500,
	StationScrap = {30, 40},
	TradeGiftScrap = 10, ReindeerCost = 60,
	HoldCrates = {3, 4},
},
```
   - WeatherStation: `CollectionService:AddTag(look:FindFirstChild("WeatherStation_Generator"), "LandmarkGenerator")`.
   - HerdersVillage: тег `LandmarkTrader` на `HerdersVillage_TraderCounter` (или подходящую деталь прилавка).
   - Icebreaker: невидимая деталь-маркер `LandmarkHold` в центре разлома/трюма (например, `Part` 2×2×2, `Transparency = 1`, `CanCollide = false` у `(64, 0)` в осях модели), тег `LandmarkHold`; плюс `LandmarkBeacon`/мигание маяка — на стороне TrackGen, если нужно.
   - FrozenFalls: у 6 гнёзд `Crystal` — тег `CrystalNode` и `HP = Config.Places.CrystalHits` (как у пещеры), как указано в `Models/Landmarks/manifest.json`.
2. **Логово волков на ледоколе (альфа всегда):** `WolfService` сейчас спавнит стаю только по `WolfTrigger` и ночью/по кубику. Нужен отдельный патч Opus: у `DenDark` ледокола (около `(52, -70)` в осях модели) добавить `WolfTrigger` или тег `WolfDen`, а в `spawnPack` разрешить `forceAlpha = true` и вызывать `spawnPack(trigger, true)` для этого триггера. Пример патча:
```lua
-- в spawnPack(trigger: BasePart, forceAlpha: boolean?)
local withAlpha = forceAlpha == true or (A.Enabled and st >= A.From and (RunState.get("Night") == true or math.random() < A.DayChance))
```
и в месте установки ледокола повесить на `DenDark` тег `WolfTrigger` с `Fired = false` (или отдельный `WolfDen`, который `WolfService` слушает рядом с `DenDark`). Если Opus сделает это в `TrackGen`/`WolfService` — сервис не вмешивается.
3. **Прогноз погоды:** в `EventService` при выборе `plannedKind` на новом участке выставлять `RunState.info:SetAttribute("Forecast", plannedKind or "Clear")` (и сбрасывать на `RunReset`); тогда `LandmarkService` на следующих двух участках покажет реальный прогноз вместо `radio signal clear`.
4. Проверить в Play: генератор (обе ветки топлива: 2 канистры / полено; удержание E; ящик и инструмент), обмен в деревне (подарок, рыба, покупка оленей; возврат лома при ошибке), ящики и деталь двигателя на ледоколе, `RunReset`, 2–4 игрока, 1280×720 / 1920×1080.

## Проверка

- В Studio не переносилось и в Play не проверялось: MCP не видел подключённых экземпляров.
