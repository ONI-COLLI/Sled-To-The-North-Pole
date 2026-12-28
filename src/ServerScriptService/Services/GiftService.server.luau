--!strict
-- Новогодние подарки: маленькие коробки у дороги и у ящиков. Это обычный груз (PropService): их носят, кладут на сани,
-- при аварии они слетают, в пропасть падают. Сохраняет их только лагерь: там они исчезают и становятся колокольчиками
-- (Chimes, сколько — Gift у предмета) для каждого в поездке. Не довёз — пропали: в запись поездки подарки не идут (RunSave).
-- Дни праздника проверяет Season. Числа — Config.Gifts. Рисует GiftFX.
-- Для проверок: workspace.DebugDry = true — колокольчики не начислять.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Season = require(ReplicatedStorage.Shared.Season)
local DataService = require(script.Parent.DataService)
local RunState = require(script.Parent.RunState)
local G = Config.Gifts
local ITEMS = Config.Cargo.Items :: {[string]: any}
local Remotes = ReplicatedStorage.Remotes
local Fx = Instance.new("RemoteEvent"); Fx.Name = "GiftFx"; Fx.Parent = Remotes
local rng = Random.new()
local UP = Vector3.yAxis

if RunState.Kind == "Lobby" then return end

---------------------------------------------------------------- где лежат
local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.RespectCanCollide = true; op.MaxParts = 1
op.FilterDescendantsInstances = { workspace.Terrain }
-- ровное и пустое место под коробку
local function free(at: Vector3): Vector3?
	local ground = RunState.field.ground
	local y = ground(at)
	if not y then return nil end
	for k = 0, 3 do
		local a = k * math.pi / 2
		local h = ground(at + Vector3.new(math.cos(a) * 1.5, 0, math.sin(a) * 1.5))
		if not h or math.abs(h - y) > 1 then return nil end
	end
	if #workspace:GetPartBoundsInBox(CFrame.new(at.X, y + 1.6, at.Z), Vector3.new(2.4, 2.2, 2.4), op) > 0 then return nil end
	return Vector3.new(at.X, y, at.Z)
end
local function put(folder: Instance, at: Vector3)
	local spot = Instance.new("Model"); spot.Name = "GiftSpot"
	local g = Instance.new("Part"); g.Name = "PropSpawn"; g.Anchored = true; g.Transparency = 1; g.Size = Vector3.one
	g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
	g.CFrame = CFrame.new(at + UP * 0.3) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	g:SetAttribute("ItemId", if rng:NextNumber() < G.Gold then "GiftGold" elseif rng:NextNumber() < 0.5 then "GiftRed" else "GiftBlue")
	g.Parent = spot
	spot.Parent = folder
	CollectionService:AddTag(g, "PropSpawn") -- предмет делает PropService
	Debris:AddItem(spot, 10)
end
-- любой лагерь: участок начинается сразу за лагерем предыдущего
local function campNear(at: Vector3): boolean
	for _, sec in RunState.sections do
		if sec.campCF and (sec.campCF.Position - at).Magnitude < G.Camp then return true end
	end
	return false
end
-- остаток участка за развилкой ещё строится: где там лагерь, пока не известно
local function growing(sec: any): boolean return sec.fork ~= nil and sec.fork.chosen ~= nil end
-- поляны и развилки шире обычной дороги: на самой дороге подарок стал бы преградой
local down = RaycastParams.new(); down.FilterType = Enum.RaycastFilterType.Exclude; down.RespectCanCollide = true
local function onRoad(at: Vector3): boolean
	local hit = workspace:Raycast(at + UP * 2, UP * -5, down)
	return hit ~= nil and hit.Instance.Name == "Road"
end
-- рядом с опасностями дороги подарков нет: из-за них останавливались бы под ударом
local function danger(sec: any, d: number): boolean
	for _, q in sec.roadSpans or {} do if d > q[1] - 60 and d < q[2] + 30 then return true end end
	return false
end
local function roadside(sec: any, d: number)
	local half = ((sec.biome and sec.biome.width :: number?) or 60) / 2
	for _ = 1, 12 do
		local at = d + rng:NextNumber(-70, 70)
		local p, dir = RunState.field.roadPoint(sec, at)
		if not p or danger(sec, at) or campNear(p) then continue end
		local away = dir:Cross(UP).Unit * (if rng:NextNumber() < 0.5 then 1 else -1)
		local spot = free(p + away * (half + rng:NextNumber(G.Side[1], G.Side[2])))
		if not spot or math.abs(spot.Y - p.Y) > 6 or onRoad(spot) then continue end
		put(sec.folder, spot)
		if rng:NextNumber() < G.Pair then
			local two = free(spot + dir * 2.4 + away * rng:NextNumber(-0.8, 0.8))
			if two and math.abs(two.Y - spot.Y) < 1.5 and not onRoad(two) then put(sec.folder, two) end
		end
		return
	end
end
-- рядом с ящиком, на том же полу: и в доме, и на снегу
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
local function byCrate(sec: any, crate: BasePart)
	if rng:NextNumber() > G.Crate or campNear(crate.Position) then return end
	rp.FilterDescendantsInstances = { crate }
	local low = crate.Position.Y - crate.Size.Y / 2
	local turn = rng:NextNumber(0, 6.28)
	for k = 0, 7 do
		local a = turn + k * math.pi / 4
		local step = Vector3.new(math.cos(a), 0, math.sin(a)) * (math.max(crate.Size.X, crate.Size.Z) / 2 + 2)
		if workspace:Raycast(crate.Position, step, rp) then continue end -- за стеной
		local hit = workspace:Raycast(crate.Position + step, UP * -(crate.Size.Y / 2 + 2), rp)
		if not hit or math.abs(hit.Position.Y - low) > 1.2 then continue end
		if #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + UP * 1.4), Vector3.new(1.8, 1.8, 1.8), op) > 0 then continue end
		put(sec.folder, hit.Position)
		return
	end
end

local upto: {[any]: number} = setmetatable({}, { __mode = "k" }) :: any -- докуда участок уже просмотрен
local seen: {[Instance]: boolean} = setmetatable({}, { __mode = "k" }) :: any
local function scatter()
	if not Season.newYear() or not RunState.field.roadPoint then return end
	local start = (RunState.get("StartDist") :: number?) or 0
	local here = math.max((RunState.get("Distance") :: number?) or 0, start)
	for _, sec in table.clone(RunState.sections) do
		local sp = sec.spine
		if not sp or #sp < 2 or not sec.folder.Parent or growing(sec) then continue end
		-- за развилкой дорога дописывается, когда её выберут: продолжаем с того же места
		local at = upto[sec] or (math.max(sp[1].dist, start + G.First) + rng:NextNumber(0, G.Step[1]))
		local last = sp[#sp].dist - 80
		while at < last do
			if at > here + G.Ahead then roadside(sec, at) end
			at += rng:NextNumber(G.Step[1], G.Step[2])
			task.wait()
			if not sec.folder.Parent then break end
		end
		upto[sec] = at
		if growing(sec) then continue end -- дорогу могли выбрать, пока мы ждали
		for _, crate in CollectionService:GetTagged("LootCrate") do
			if seen[crate] or not crate:IsA("BasePart") or not crate:IsDescendantOf(sec.folder) then continue end
			seen[crate] = true
			byCrate(sec, crate)
		end
	end
end
task.spawn(function()
	while true do
		task.wait(3)
		local st = RunState.get("State")
		if st == "Waiting" or st == "Riding" or st == "Camp" then scatter() end
	end
end)

---------------------------------------------------------------- лагерь
local function inCamp(pos: Vector3): boolean
	for _, sec in RunState.sections do
		local c = sec.campCF :: CFrame?
		if not c then continue end
		local l = c:PointToObjectSpace(pos)
		if math.abs(l.X) < 92 and math.abs(l.Z) < 100 and math.abs(l.Y) < 30 then return true end
	end
	return false
end
local function base(): BasePart?
	local s = RunState.sled()
	return s and s.PrimaryPart
end
-- лежит на прицепе, который отцепился: сани уедут без него
local function leftBehind(m: Instance): boolean
	local s = RunState.sled()
	return m:GetAttribute("OnTrailer") == true and not (s and s:GetAttribute("TrailerHitched") == true)
end
local function deliver(list: {Model}, where: string)
	local took: {Model}, bells = {}, 0
	for _, m in list do
		local def = ITEMS[(m:GetAttribute("ItemId") :: string?) or ""]
		if not def or not def.Gift or not RunState.TakeProp:Invoke(m) then continue end
		table.insert(took, m)
		bells += def.Gift
		Debris:AddItem(m, 0.6) -- пока игроки снимают с него копию для вспышки
	end
	if #took == 0 then return end
	Fx:FireAllClients(took)
	local what = if #took == 1 then "🎁 A gift is safe " .. where else ("🎁 %d gifts are safe %s"):format(#took, where)
	local dry = RunState.tainted or workspace:GetAttribute("DebugDry") == true
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") == true then continue end
		if dry then Remotes.Notify:FireClient(p, ("%s: +%d bells (test)"):format(what, bells), "good") continue end
		local n = DataService.addChimes(p, bells, "Gifts")
		Remotes.Notify:FireClient(p, ("%s: +%d bells, you have %d"):format(what, bells, n), "good")
	end
end

-- первый подарок в руках: зачем он
local told: {[Player]: boolean} = {}
Players.PlayerRemoving:Connect(function(p) told[p] = nil end)
local function watch(m: Instance)
	local function held()
		local id = m:GetAttribute("Holder")
		local p = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
		if not p or told[p] then return end
		told[p] = true
		Remotes.Notify:FireClient(p, "🎁 Bring gifts to a camp on the sled: they turn into New Year bells", "good")
	end
	m:GetAttributeChangedSignal("Holder"):Connect(held)
	held()
end
CollectionService:GetInstanceAddedSignal("Gift"):Connect(watch)
for _, m in CollectionService:GetTagged("Gift") do watch(m) end

-- полюс: сани остановились у финиша, лагеря там нет
RunState.StageCompleted.Event:Connect(function(stage: number)
	local sec = RunState.sections[stage]
	local b = base()
	if not sec or not sec.final or not b then return end
	local list = {}
	for _, m in CollectionService:GetTagged("Gift") do
		if m:IsA("Model") and m:IsDescendantOf(workspace) and ((m:GetAttribute("Attached") and not leftBehind(m)) or m:GetAttribute("Holder")
			or (m:GetPivot().Position - b.Position).Magnitude < 90) then table.insert(list, m) end
	end
	deliver(list, "at the North Pole")
end)
while true do
	task.wait(0.4)
	local b = base()
	local st = RunState.get("State")
	local n = 0
	local list = {}
	local here = b ~= nil and inCamp(b.Position)
	for _, m in CollectionService:GetTagged("Gift") do
		if not m:IsA("Model") or not m:IsDescendantOf(workspace) then continue end
		local on = m:GetAttribute("Attached") == true and not leftBehind(m)
		if on then n += 1 end
		if (st == "Riding" or st == "Camp") and (if on then here else inCamp(m:GetPivot().Position)) then table.insert(list, m) end
	end
	local show = if n > 0 then n else nil
	if RunState.get("Gifts") ~= show then RunState.set("Gifts", show) end
	if #list > 0 then deliver(list, "in the camp") end
end
