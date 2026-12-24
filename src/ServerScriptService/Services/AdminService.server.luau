--!strict
-- Админка (окно — AdminUI, список — Shared.AdminList): показать любую местность, зверя, место, событие или кусок дороги.
-- Права проверяет только сервер: UserId из Config.Party.Admins. Забег админки не идёт в рекорды (RunManager.showing).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local List = require(ReplicatedStorage.Shared.AdminList)
local RunState = require(script.Parent.RunState)
local Remotes = ReplicatedStorage.Remotes
local STAGE = 3 -- участок показа: не первый (у старта всё спокойнее) и без лагеря в конце

local action = Instance.new("RemoteEvent"); action.Name = "AdminAction"; action.Parent = Remotes
local busy = false
local lastAt: {[Player]: number} = {}

local function isAdmin(p: Player): boolean return table.find(Config.Party.Admins, p.UserId) ~= nil end
local function tell(p: Player, text: string, kind: string?) Remotes.Notify:FireClient(p, text, kind or "info") end

local function seat(p: Player)
	local sled = RunState.sled()
	local s = sled and sled:FindFirstChild("DriverSeat", true) :: any
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if s and hum and hum.Health > 0 and not s.Occupant and not hum.SeatPart then
		(p.Character :: Model):PivotTo(s.CFrame * CFrame.new(0, 3, 0))
		task.wait(0.2)
		s:Sit(hum)
	end
end
-- поставить деталь конфетной долины сразу на сани (парную — обе половины)
local function candyPart(p: Player, id: string)
	local sled = RunState.sled()
	if not sled then tell(p, "No sled yet", "warn") return end
	local Look = require(script.Parent.SledLook) :: any
	local def = (Config.Parts :: any)[id]
	Look.setHalf(sled, def.Slot, nil)
	local ok, why = Look.install(sled, id, { Wear = 100 })
	tell(p, if ok then def.Title .. " installed" else why, if ok then "good" else "warn")
end
local function lookAt(p: Player, pos: Vector3?)
	if pos then action:FireClient(p, "look", pos) end
end

-- новая дорога по заказу: spec читают RunManager, TrackGen и PlaceGen
local function build(p: Player, spec: any): any
	if RunState.Kind == "Lobby" and #Players:GetPlayers() > 1 then
		tell(p, "Other players are in this lobby: start a run and open the panel there", "warn")
		return nil
	end
	tell(p, "Building the road, up to 40 seconds...", "info")
	spec.stage = STAGE
	local sec = RunState.admin.show(p, spec)
	if not sec then tell(p, "The road was not built, try again", "bad") end
	return sec
end
-- едем ли сейчас: звери и события живут только в пути
local function riding(p: Player, biomes: {string}?): boolean
	local sec = RunState.admin.section()
	local on = sec and RunState.get("State") == "Riding" and not p:GetAttribute("InLobby")
	if on and (not biomes or table.find(biomes, sec.biome.Id)) then return true end
	local made = build(p, { biome = if biomes then biomes[1] else "Forest", calm = true, len = 3000 })
	if not made then return false end
	task.wait(1)
	seat(p)
	task.wait(0.5)
	return true
end
local function go(p: Player, sec: any, spot: any, at: Vector3?)
	RunState.admin.jump(sec, spot)
	task.wait(1)
	seat(p)
	task.wait(0.4)
	lookAt(p, at or (spot.cf * CFrame.new(0, 0, -60)).Position)
end

-- место на дороге напротив модели, метров за back до неё
local function roadSpot(sec: any, pos: Vector3, back: number): any
	local best, bestD = 1, math.huge
	for k, s in sec.spine do
		local d = ((s.pos - pos) * Vector3.new(1, 0, 1)).Magnitude
		if d < bestD then best, bestD = k, d end
	end
	local k = best
	while k > 1 and sec.spine[best].dist - sec.spine[k].dist < back do k -= 1 end
	local a, b = sec.spine[k], sec.spine[math.min(k + 1, #sec.spine)]
	local dir = (b.pos - a.pos) * Vector3.new(1, 0, 1)
	if dir.Magnitude < 0.1 then return nil end
	return { cf = CFrame.lookAt(a.pos, a.pos + dir), dist = a.dist }
end
local function findPlace(sec: any, kind: string): Model?
	local m = sec.folder:FindFirstChild("Place_" .. kind, true)
	return if m and m:IsA("Model") then m else nil
end

local DO: {[string]: (Player, any, any) -> ()} = {}
function DO.Biome(p, item)
	local sec = build(p, { biome = item.Arg, segs = item.Segs, len = 3000 })
	if sec then task.wait(1); seat(p) end
end
function DO.Seg(p, item, tab)
	local sec = RunState.admin.section()
	local spot = sec and sec.biome.Id == item.Biome and sec.shows and sec.shows[item.Arg]
	if not spot or p:GetAttribute("InLobby") then
		-- вся вкладка этой местности строится сразу: следующий щелчок только переставит сани
		local segs, fork = {}, false
		for _, it in tab.Items do
			if it.Do == "Seg" and it.Biome == item.Biome then
				if it.Arg == "fork" then fork = true else table.insert(segs, it.Arg) end
			end
		end
		if fork then table.insert(segs, "fork") end -- за развилкой участок кончается
		sec = build(p, { biome = item.Biome, segs = segs, calm = true, len = 1200 })
		if not sec then return end
		spot = sec.shows[item.Arg]
	end
	if spot then go(p, sec, spot) else tell(p, item.Name .. " did not fit on this road, try again", "warn") end
end
function DO.Place(p, item, tab)
	local sec = RunState.admin.section()
	local m = sec and not p:GetAttribute("InLobby") and findPlace(sec, item.Arg)
	if not m then
		local ids = { item.Arg }
		-- постройка местности стоит только в своей местности, обычные места строятся все сразу в лесу
		if not item.Biome then
			for _, it in tab.Items do if it.Do == "Place" and not it.Biome and it.Arg ~= item.Arg then table.insert(ids, it.Arg) end end
		end
		sec = build(p, { biome = item.Biome or "Forest", places = table.concat(ids, ","), calm = true, len = if item.Biome then 1400 else 4600 })
		if not sec then return end
		m = findPlace(sec, item.Arg)
	end
	local spot = m and roadSpot(sec, m:GetPivot().Position, 30)
	if m and spot then
		local pad = m:FindFirstChild("Pad") :: BasePart?
		go(p, sec, spot, if pad then pad.Position + Vector3.new(0, 8, 0) else m:GetPivot().Position)
	else tell(p, item.Name .. " did not fit on this road, try again", "warn") end
end
local function whole(p: Player, item: any, spec: any)
	local sec = RunState.admin.section()
	local spot = sec and not p:GetAttribute("InLobby") and sec.shows and sec.shows[item.Arg]
	if not spot then
		sec = build(p, spec)
		spot = sec and sec.shows[item.Arg]
	end
	if spot then go(p, sec, spot) elseif sec then tell(p, item.Name .. " did not fit on this road, try again", "warn") end
end
function DO.Mark(p, item) whole(p, item, { biome = "Forest", landmark = item.Arg, calm = true, len = 2600 }) end
function DO.Camp(p, item) whole(p, item, { biome = "Forest", camp = true, calm = true, len = 900 }) end
function DO.Pole(p, item) whole(p, item, { biome = "Candy", final = true, calm = true }) end

-- зверь появляется впереди; DebugSpot — где он встал
local function spawned(p: Player, item: any, attr: string)
	if not riding(p) then return end
	if attr == "DebugBeast" then
		-- мясо от прошлой стаи: зверь съел бы его и сразу ушёл
		for _, m in CollectionService:GetTagged("Prop") do
			if m:GetAttribute("ItemId") == "Meat" and not m:GetAttribute("Holder") and not m:GetAttribute("Attached") and m:IsDescendantOf(workspace) then m:Destroy() end
		end
	end
	workspace:SetAttribute("DebugSpot", nil)
	workspace:SetAttribute(attr, item.Arg)
	task.wait(0.5)
	local at = workspace:GetAttribute("DebugSpot") :: Vector3?
	if at then
		lookAt(p, at)
		local sled = RunState.sled()
		if sled then tell(p, ("%s: %d m ahead"):format(item.Name, (sled:GetPivot().Position - at).Magnitude), "good") end
	else tell(p, "No room for it here, ride on and try again", "warn") end
end
function DO.Beast(p, item) spawned(p, item, "DebugBeast") end
function DO.Wolves(p, item) spawned(p, item, "DebugWolves") end
function DO.Deer(p, item) spawned(p, item, "DebugDeer") end
function DO.Crows(p) if riding(p) then workspace:SetAttribute("DebugCrows", os.clock()) end end
function DO.Event(p, item) if riding(p, item.Biomes) then workspace:SetAttribute("DebugEvent", item.Arg) end end

---------------------------------------------------------------- помощь
local function setGod(p: Player, on: boolean)
	p:SetAttribute("AdminGod", if on then true else nil)
	local c = p.Character
	local ff = c and c:FindFirstChild("AdminShield")
	if ff and not on then ff:Destroy() end
end
task.spawn(function()
	while true do
		task.wait(0.5)
		for _, p in Players:GetPlayers() do
			local c = p.Character
			if not p:GetAttribute("AdminGod") or not c then continue end
			p:SetAttribute("Warmth", Config.Warmth.Max); p:SetAttribute("Heat", 0)
			local hum = c:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then hum.Health = hum.MaxHealth end
			if not c:FindFirstChild("AdminShield") then
				local ff = Instance.new("ForceField"); ff.Name = "AdminShield"; ff.Visible = false; ff.Parent = c
			end
		end
	end
end)
local TOOL: {[string]: (Player) -> ()} = {
	god = function(p)
		local on = not p:GetAttribute("AdminGod")
		setGod(p, on)
		tell(p, if on then "God mode is on" else "God mode is off", "good")
	end,
	build = function(p) workspace:SetAttribute("DebugSled", "build"); tell(p, "The sled is built", "good") end,
	DonutWheels = function(p) candyPart(p, "DonutWheels") end,
	RunWheel = function(p) candyPart(p, "RunWheel") end,
	SodaGeyser = function(p) candyPart(p, "SodaGeyser") end,
	GumTurret = function(p) candyPart(p, "GumTurret") end,
	CandyMagnet = function(p) candyPart(p, "CandyMagnet") end,
	sled = function(p)
		if p:GetAttribute("InLobby") then tell(p, "Pick something to show first", "warn") return end
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.Sit = false; task.wait(0.7) end
		RunState.admin.near(p, 1)
	end,
	clear = function()
		workspace:SetAttribute("DebugBeast", "clear"); workspace:SetAttribute("DebugWolves", "clear")
		workspace:SetAttribute("DebugDeer", "clear"); workspace:SetAttribute("DebugCrows", "clear")
	end,
	calm = function() workspace:SetAttribute("DebugEvent", "stop") end,
	day = function() workspace:SetAttribute("DebugClock", 12) end,
	night = function() workspace:SetAttribute("DebugClock", 22) end,
	restart = function(p)
		if RunState.Kind == "Lobby" and #Players:GetPlayers() > 1 then tell(p, "Other players are in this lobby", "warn") return end
		RunState.admin.restart()
	end,
}
function DO.Tool(p, item) TOOL[item.Arg](p) end

action.OnServerEvent:Connect(function(p: Player, tabId: any, id: any)
	if not isAdmin(p) or type(tabId) ~= "string" or type(id) ~= "string" then return end
	if os.clock() - (lastAt[p] or 0) < 0.3 then return end
	lastAt[p] = os.clock()
	for _, tab in List do
		if tab.Id ~= tabId then continue end
		for _, item in tab.Items do
			if item.Id ~= id then continue end
			if item.Do == "Tool" and id ~= "restart" and id ~= "build" then DO.Tool(p, item) return end
			if busy then tell(p, "Wait, the last command is still running", "warn") return end
			busy = true
			local ok, err = xpcall(DO[item.Do], debug.traceback, p, item, tab)
			busy = false
			if not ok then warn("[Admin] " .. id .. ": " .. tostring(err)); tell(p, "Error, see the console (F9)", "bad") end
			return
		end
	end
end)
Players.PlayerRemoving:Connect(function(p) lastAt[p] = nil end)
