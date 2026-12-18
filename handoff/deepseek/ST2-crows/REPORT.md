# Этап 2.3 — вороны-воришки (`CrowService`)

Дата: 18.12.2026, DeepSeek 4.1
Ветка: `deepseek/ST2-crows` (от `origin/main` `7ca634c`)

## Что сделано

`src/ServerScriptService/Services/CrowService.server.luau` (новый Script, кладётся в `ServerScriptService.Services.CrowService`):

- Стая из 3 ворон (`Config.Enemies.Crows.Count`) налетает раз в 2–3 участка (`Every = {2, 3}`), только в `Riding` и когда в зоне багажника есть незакреплённый предмет. Если все вещи закреплены — налёт пропускается до следующего участка.
- Модель: `ServerStorage.Models.Enemies.Crow` (новый Opus-ассет с крыльями `WingL`/`WingR`), fallback — `Models.Creatures.Bird` с перекраской в чёрный, затем примитивная ворона. Ворона летит, крылья машут (поворот вокруг корня ±32°), модель лежит в `workspace.Wolves` — поэтому работает прицел/выстрел `PropClient`, `RunState.WolfShot` и `RunState.Blast`.
- Жертвы: только теги `Prop` с `Attached ~= true`, `Holder == nil`, `CrowCarried ~= true`, лежащие в зоне `Config.Cargo.AttachZone` саней или `Config.Trailer.AttachZone` прицепа (`TrailerBody`). Закреплённые предметы и предметы в руках не трогаются.
- Каждая ворона берёт один предмет: подлетает к багажнику, хватает, улетает от дороги на 80–120 studs в сторону (высота +26…), предмет висит под ней. Если предмет за время подлёта закрепили/подняли — ворона улетает без добычи.
- Попал в ворону (`RunState.WolfShot`, урон >= `HP = 1`) — она роняет предмет в точке попадания (предмет падает физически), ворона исчезает; стрелявшему уведомление `... shot a crow! It dropped the ... cargo`. Взрыв (`RunState.Blast`) убивает ворон в радиусе.
- Не попали: ворона улетает на 80–120 studs и исчезает, предмет падает на землю под точкой исчезновения (`groundBelow`), его можно подобрать пешком. Модель вороны удаляется, таблица чистится — память не растёт.
- `RunReset`: вороны удаляются, украденные предметы уничтожаются (новый забег начинается со своим стартовым грузом).
- Уведомление при налёте: `🐦 Crows! They steal loose cargo` (`warn`).
- Захват: если в `RunState` есть `CrowTake` (BindableFunction от PropService, см. патч ниже) — вызывается он; если ещё нет — серверный fallback: `CrowCarried = true`, все части предмета `Anchored = true`, при падении `Anchored = false` и физический импульс.
- Конфиг читается безопасно: если `Config.Enemies.Crows` ещё нет, используются значения `Enabled = true, Every = {2, 3}, Count = 3, HP = 1, FlyAway = {80, 120}`.

## Что нужно от Opus

1. Добавить в `Config.Enemies` (после `Deer`):
```lua
	Crows = { Enabled = true, Every = {2, 3}, Count = 3, HP = 1, FlyAway = {80, 120} },
```
2. Для захвата через событие `PropService` (по ТЗ): в `RunState.luau` добавить
```lua
RunState.CrowTake = Instance.new("BindableFunction") -- function(prop: Model): boolean
```
а в `PropService.server.luau` после определения `setLoose`/`release` (перед `makeProp` или в конце, где доступны `CollectionService`/`ITEMS`) добавить:
```lua
RunState.CrowTake.OnInvoke = function(prop: any): boolean
	if typeof(prop) ~= "Instance" or not prop:IsA("Model") or not CollectionService:HasTag(prop, "Prop") then return false end
	if prop:GetAttribute("Attached") == true or prop:GetAttribute("Holder") ~= nil or prop:GetAttribute("CrowCarried") then return false end
	if not prop.PrimaryPart then return false end
	prop:SetAttribute("CrowCarried", true)
	for _, d in prop:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = true end
	end
	return true
end
```
Без этого патча сервис работает на fallback; с ним захват идёт через событие PropService (сервер).
3. Добавить иконку вороны `"🐦"` в `assets/icons/build.py` и ключ `"🐦"` в `Ui.ICON` — сейчас в листе 8×5 её нет, текст сообщения останется без картинки.
4. Проверить в Play: налёт, кража из саней и прицепа, выстрел (пистолет/дробовик), падение предмета на землю, подбор, `RunReset`, 2–4 игрока, 20 минут без роста `workspace`.

## Проверка

- В Studio не переносилось и в Play не проверялось: MCP не видел подключённых экземпляров.
