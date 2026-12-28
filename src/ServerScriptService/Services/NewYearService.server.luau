--!strict
-- Новогодний ивент «Полночь» (дни — Config.NewYear, проверяет Season). На дороге событие Midnight: небо темнеет, впереди одно за другим
-- висят 12 ворот-часов. Проехал сквозь ворота — удар курантов и толчок саням. В конце салют (NewYearFX), снежинки и тепло всей группе.
-- Куранты копятся у каждого, кто был в поездке; за Goal штук — праздничная раскраска саней.
-- Для проверок: workspace.DebugDry = true — ничего не выдавать и не записывать.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Season = require(ReplicatedStorage.Shared.Season)
local DataService = require(script.Parent.DataService)
local RunState = require(script.Parent.RunState)
local NY, M = Config.NewYear, Config.Events.Midnight
local Remotes = ReplicatedStorage.Remotes
local Fx = Instance.new("RemoteEvent"); Fx.Name = "NewYearFx"; Fx.Parent = Remotes
local rng = Random.new()

type Ring = { cf: CFrame, dist: number, z: number?, done: boolean }
local rings: {Ring} = {}
local running = false
local hits = 0

local function base(): BasePart?
	local s = RunState.sled()
	return s and s.PrimaryPart
end
local function tell() RunState.set("Chimes", if running then ("%d / %d"):format(hits, #rings) else nil) end

local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
local function begin()
	table.clear(rings); hits = 0
	local sec, b = RunState.section, base()
	if not sec or not b then return end
	rp.FilterDescendantsInstances = { workspace.Track }
	local half = ((sec.biome and sec.biome.width) or 60) / 2
	local speed = (b.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local d = ((RunState.get("Distance") :: number?) or 0) + math.max(M.First, speed * 2.6)
	local phase, turn = rng:NextNumber(0, 6.28), rng:NextNumber(0.7, 1)
	for i = 1, M.Count do
		local q = RunState.roadAhead(d, 30)
		if q then d = q[2] + 50 end -- на узкой и рваной дороге ворот нет
		if d > sec.endDist - 30 then break end
		local p, dir = RunState.field.roadPoint(sec, d)
		if not p then break end
		local right = dir:Cross(Vector3.yAxis)
		local at = p + right * math.sin(phase + i * turn) * half * 0.5
		-- над мостом и провалом ворота висят посередине
		local hit = workspace:Raycast(at + Vector3.yAxis * 10, Vector3.yAxis * -22, rp)
		if not hit then at = p end
		table.insert(rings, { cf = CFrame.lookAlong(Vector3.new(at.X, (if hit then hit.Position.Y else p.Y) + M.Up, at.Z), dir), dist = d, z = nil, done = false })
		d += M.Gap
	end
	-- участок кончается: ворот вышло бы совсем мало
	if #rings < 4 then table.clear(rings); RunState.EndEvent:Fire("Midnight") return end
	running = true
	tell()
	local list = {}
	for i, r in rings do list[i] = r.cf end
	Fx:FireAllClients("rings", list)
end
local function crew(): {Player}
	local list = {}
	for _, p in Players:GetPlayers() do if p:GetAttribute("InLobby") ~= true then table.insert(list, p) end end
	return list
end
-- раскраска тем, кто набрал; у кого сохранение прочиталось позже — когда прочитается
local function reward(p: Player)
	if ((p:GetAttribute("Chimes") :: number?) or 0) < NY.Goal or p:GetAttribute("DataLoaded") ~= true then return end
	if DataService.giveSkin(p, NY.Skin) then Remotes.Notify:FireClient(p, "🎁 The New Year sled is yours! Put it on in the lobby workshop", "good") end
end
local function finish(success: boolean)
	if not running then return end
	running = false
	local got, total = hits, #rings
	tell()
	table.clear(rings)
	Fx:FireAllClients("end", if success then got else 0, total)
	if not success or RunState.get("State") == "Waiting" then return end
	if got == 0 then Remotes.Notify:FireAllClients("Midnight passed quietly", "info") return end
	local dry = workspace:GetAttribute("DebugDry") == true
	local flakes = math.floor(got / 2) + (if got == total then M.Full else 0)
	if dry then Remotes.Notify:FireAllClients(("Happy New Year! %d of %d chimes, +%d snowflakes (test)"):format(got, total, flakes), "good")
	elseif flakes > 0 then RunState.giveAll(("Happy New Year! %d of %d chimes, +{n} snowflakes"):format(got, total), flakes, "good")
	else Remotes.Notify:FireAllClients(("Happy New Year! %d of %d chimes"):format(got, total), "good") end
	for _, p in crew() do
		-- почти все куранты поймали — праздник согрел (а в жару остудил)
		if got >= total * 0.75 and not dry then
			p:SetAttribute("Warmth", Config.Warmth.Max)
			p:SetAttribute("Heat", math.min((p:GetAttribute("Heat") :: number?) or 0, 20))
		end
		if RunState.tainted or dry or not Season.newYear() then continue end
		local had = string.find("," .. ((p:GetAttribute("OwnedSkins") :: string?) or "") .. ",", "," .. NY.Skin .. ",", 1, true) ~= nil
		local n = DataService.addChimes(p, got)
		if had then continue end
		if n < NY.Goal then Remotes.Notify:FireClient(p, ("🔔 New Year sled: %d / %d chimes"):format(n, NY.Goal), "info") else reward(p) end
	end
end

ReplicatedStorage.RunInfo:GetAttributeChangedSignal("Event"):Connect(function()
	if RunState.get("Event") == "Midnight" then begin() end
end)
RunState.EventEnded.Event:Connect(function(kind: string, success: boolean) if kind == "Midnight" then finish(success) end end)

RunService.Heartbeat:Connect(function()
	if not running then return end
	local b = base()
	if not b then return end
	local dist = (RunState.get("Distance") :: number?) or 0
	local left = 0
	for i, r in rings do
		if r.done then continue end
		local l = r.cf:PointToObjectSpace(b.Position)
		local was = r.z
		r.z = l.Z
		-- нос смотрит в -Z ворот: пересекли плоскость — z сменил знак
		-- только рядом: за крутым поворотом плоскость дальних ворот пересекаешь издалека
		if was and was > 0 and l.Z <= 0 and was - l.Z < 40 and l.Magnitude < 60 then
			r.done = true
			if math.abs(l.X) < M.R - 0.5 and l.Y > -M.R - 3 and l.Y < M.R + 4 then
				hits += 1
				tell()
				Fx:FireAllClients("hit", i, hits, #rings)
			else Fx:FireAllClients("miss", i) end
		elseif dist > r.dist + 45 then
			r.done = true
			Fx:FireAllClients("miss", i)
		end
		if not r.done then left += 1 end
	end
	if left == 0 then RunState.EndEvent:Fire("Midnight") end
end)

local function join(p: Player)
	-- пришёл посреди курантов: показать оставшиеся ворота
	if running then
		local list, done = {}, {}
		for i, r in rings do list[i] = r.cf; done[i] = r.done end
		Fx:FireClient(p, "rings", list, done)
	end
	p:GetAttributeChangedSignal("DataLoaded"):Connect(function() reward(p) end)
	reward(p)
end
Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do join(p) end
