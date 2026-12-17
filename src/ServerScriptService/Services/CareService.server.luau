--!strict
-- Уход за санями: топливо мотора, износ деталей и починка за металлолом.
-- Тягу считает клиент водителя (SledController); здесь расход и атрибут EngineOn для всех.
-- Износ хранит и меняет SledLook (Wear_<слот>, Broke_<слот>), тут причины, сообщения и подсказки.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local C, E = Config.Care, Config.Engine
local PARTS = Config.Parts :: {[string]: any}
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local input = Remotes:FindFirstChild("EngineInput") :: RemoteEvent?
if not input then
	input = Instance.new("RemoteEvent");(input :: RemoteEvent).Name = "EngineInput";(input :: RemoteEvent).Parent = Remotes
end

local function notifyAll(text: string, kind: string) Remotes.Notify:FireAllClients(text, kind) end
local function wearOf(sled: Model, slot: string): number return (sled:GetAttribute("Wear_" .. slot) :: number?) or 100 end

local function driverOf(sled: Model): Player?
	local seat = sled:FindFirstChild("DriverSeat")
	local hum = seat and seat:IsA("VehicleSeat") and seat.Occupant
	return if hum and hum.Parent then Players:GetPlayerFromCharacter(hum.Parent) else nil
end

---------------------------------------------------------------- мотор
local pressed: {[Player]: boolean} = {}
---------------------------------------------------------------- ракеты
local RK = Config.Rockets
local function rocketFlame(sled: Model, on: boolean)
	local m = sled:FindFirstChild("Part_Engine")
	if not m or not m:IsA("Model") then return end
	local holder = m:FindFirstChildWhichIsA("BasePart")
	if not holder then return end
	local a = holder:FindFirstChild("RocketFlame") :: Attachment?
	if not a then
		local att = Instance.new("Attachment"); att.Name = "RocketFlame"; att.Parent = holder
		local cf, size = m:GetBoundingBox()
		att.WorldPosition = cf.Position + (sled.PrimaryPart :: BasePart).CFrame.LookVector * -(size.Z / 2)
		local f = Instance.new("Fire"); f.Size = 4; f.Heat = 0; f.Color = Color3.fromRGB(255, 170, 60); f.SecondaryColor = Color3.fromRGB(255, 240, 120)
		f.Enabled = false; f.Parent = att
		a = att
	end
	local f = (a :: Attachment):FindFirstChildOfClass("Fire")
	if f then f.Enabled = on end
end

local function fireRocket(p: Player)
	local sled = RunState.sled()
	if not sled or sled:GetAttribute("Engine") ~= "Rockets" or sled:GetAttribute("Broken") or driverOf(sled) ~= p then return end
	local n = (sled:GetAttribute("RocketCharges") :: number?) or 0
	local now = workspace:GetServerTimeNow()
	if n <= 0 or now < ((sled:GetAttribute("RocketUntil") :: number?) or 0) then return end
	sled:SetAttribute("RocketCharges", n - 1)
	sled:SetAttribute("RocketUntil", now + RK.Time)
	rocketFlame(sled, true)
	task.delay(RK.Time, function() if sled.Parent then rocketFlame(sled, false) end end)
	if n - 1 == 0 then Remotes.Notify:FireClient(p, "🚀 Out of rockets! They recharge at the camp", "warn") end
end

;(input :: RemoteEvent).OnServerEvent:Connect(function(p: Player, on: any)
	if on == "rocket" then fireRocket(p) return end
	pressed[p] = on == true
end)
Players.PlayerRemoving:Connect(function(p) pressed[p] = nil end)

local function tickEngine(sled: Model, dt: number)
	local fuel = sled:GetAttribute("Fuel") :: number?
	local driver = driverOf(sled)
	local on = fuel ~= nil and fuel > 0 and sled:GetAttribute("Engine") == "Propeller" and not sled:GetAttribute("Broken")
		and driver ~= nil and pressed[driver] == true and not (sled.PrimaryPart :: BasePart).Anchored
	if (sled:GetAttribute("EngineOn") == true) ~= on then
		sled:SetAttribute("EngineOn", on)
		SledLook.setEngine(sled, on)
	end
	if not on then return end
	local left = math.max(0, (fuel :: number) - E.Burn * dt)
	sled:SetAttribute("Fuel", left)
	SledLook.wear(sled, "Engine", C.EngineRun * dt)
	if left <= 0 then notifyAll("⛽ The motor is out of fuel! Find a fuel can", "warn")
	elseif left < 20 and (fuel :: number) >= 20 then notifyAll("⛽ Low fuel: 20%", "warn") end
end

---------------------------------------------------------------- починка
local function fix(p: Player, sled: Model, slot: string)
	local id = sled:GetAttribute("Slot_" .. slot) :: string?
	if not id or wearOf(sled, slot) >= C.FixBelow then return end
	if driverOf(sled) == p then
		Remotes.Notify:FireClient(p, "You are driving! Let a passenger fix it, or stop and get out", "warn")
		return
	end
	local cost = if p:GetAttribute("Class") == "Mechanic" then math.ceil(C.FixCost / 2) else C.FixCost
	if not RunState.spendScrap(cost) then
		Remotes.Notify:FireClient(p, ("Need %d ⚙ scrap or a 🔧 repair kit"):format(cost), "warn")
		return
	end
	SledLook.fix(sled, slot)
	notifyAll(("%s fixed %s"):format(p.DisplayName, PARTS[id].Title), "good")
end

-- подсказка висит на самой детали и исчезает вместе с ней
local function promptFor(sled: Model, slot: string, m: Model, def: any): ProximityPrompt?
	local old = m:FindFirstChild("FixPrompt", true)
	if old then return old :: ProximityPrompt end
	local holder = m:FindFirstChildWhichIsA("BasePart")
	if not holder then return nil end
	local a = Instance.new("Attachment"); a.Name = "FixPoint"; a.Parent = holder
	a.WorldPosition = m:GetBoundingBox().Position
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "FixPrompt"; pr.KeyboardKeyCode = Enum.KeyCode.H; pr.GamepadKeyCode = Enum.KeyCode.ButtonL3
	pr.HoldDuration = C.FixTime; pr.MaxActivationDistance = C.FixRange; pr.RequiresLineOfSight = false
	pr.Enabled = false; pr.ObjectText = def.Title; pr.Parent = a
	pr.Triggered:Connect(function(p: Player) fix(p, sled, slot) end)
	local s = Instance.new("Smoke"); s.Name = "BrokeSmoke"; s.Color = Color3.fromRGB(60, 60, 64); s.Size = 1; s.RiseVelocity = 4; s.Opacity = 0.35
	s.Enabled = false; s.Parent = a
	return pr
end

local warned: {[string]: boolean} = {}
local function tickParts(sled: Model)
	for slot, id in SledLook.installed(sled) do
		local def = PARTS[id]
		local m = sled:FindFirstChild("Part_" .. slot)
		if not def or not def.Icon or not m or not m:IsA("Model") then continue end
		local pr = promptFor(sled, slot, m, def)
		if not pr then continue end
		local w = wearOf(sled, slot)
		local broke = sled:GetAttribute("Broke_" .. slot) == true
		pr.Enabled = w < C.FixBelow and not sled:GetAttribute("Broken")
		pr.ActionText = ("%s (%d ⚙)"):format(if broke then "Repair" else "Fix", C.FixCost)
		;((pr.Parent :: Instance):FindFirstChild("BrokeSmoke") :: Smoke).Enabled = broke
		local level = if broke then "broke" elseif w < C.Warn then "worn" else nil
		local key = slot .. (level or "")
		if not level then
			warned[slot .. "worn"] = nil; warned[slot .. "broke"] = nil
		elseif not warned[key] then
			warned[key] = true
			notifyAll(if broke then ("💥 %s broke! Fix it: %d ⚙ scrap or a 🔧 repair kit"):format(def.Title, C.FixCost) else ("⚠ %s is almost broken"):format(def.Title), "warn")
		end
	end
end

---------------------------------------------------------------- полозья: износ по льду и камню
local runnerRay = RaycastParams.new()
runnerRay.FilterType = Enum.RaycastFilterType.Exclude
local ROCK = { [Enum.Material.Rock] = true, [Enum.Material.Basalt] = true, [Enum.Material.Slate] = true, [Enum.Material.Glacier] = true, [Enum.Material.Ice] = true }
local lastPos: Vector3? = nil
local function tickRunners(sled: Model)
	local base = sled.PrimaryPart :: BasePart
	local id = sled:GetAttribute("Slot_Runners") :: string?
	local pos = base.Position
	local prev = lastPos
	lastPos = pos
	if not id or not prev or sled:GetAttribute("Broke_Runners") then return end
	local d = ((pos - prev) * Vector3.new(1, 0, 1)).Magnitude
	if d < 0.5 or d > 80 then return end
	runnerRay.FilterDescendantsInstances = {sled}
	local hit = workspace:Raycast(pos, Vector3.new(0, -6, 0), runnerRay)
	if not hit then return end
	local hard = hit.Instance:GetAttribute("Surface") == "Ice" or (hit.Instance:IsA("Terrain") and ROCK[hit.Material] == true)
	if hard then SledLook.wear(sled, "Runners", d / 100 * (if id == "RunnersSteel" then C.RunnersSteelIce else C.RunnersIce)) end
end

---------------------------------------------------------------- износ
-- удар достаётся детали с той стороны, куда врезались (как в The Long Drive), а не случайной
RunState.SledCrashed.Event:Connect(function(impact: number, preVel: Vector3?)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not sled or not base then return end
	local hitAt = if preVel and preVel.Magnitude > 1 then base.Position + preVel.Unit * 10 else nil
	local best: string?, bestD = nil, math.huge
	local slots = {}
	for slot, id in SledLook.installed(sled) do
		local m = sled:FindFirstChild("Part_" .. slot)
		if PARTS[id] and PARTS[id].Icon and not sled:GetAttribute("Broke_" .. slot) and m and m:IsA("Model") then
			table.insert(slots, slot)
			if hitAt then
				local d = (m:GetBoundingBox().Position - hitAt).Magnitude
				if d < bestD then best, bestD = slot, d end
			end
		end
	end
	if #slots == 0 then return end
	-- далеко от точки удара деталей нет — износ не задет (удар принял корпус)
	if hitAt and best and bestD > 9 then return end
	SledLook.wear(sled, best or slots[math.random(1, #slots)], impact * C.CrashMul)
end)
RunState.RunReset.Event:Connect(function() table.clear(warned) end)

-- Shift у водителя занят мотором: на время поездки выключаем ему захват мыши (свойство меняет только сервер)
local MOUSE_LOCK = game:GetService("StarterPlayer").EnableMouseLockOption
local lastDriver: Player? = nil

while true do
	local dt = task.wait(0.25)
	local sled = RunState.sled()
	local driver = if sled and sled:GetAttribute("Engine") then driverOf(sled) else nil
	if driver ~= lastDriver then
		if lastDriver and lastDriver.Parent then lastDriver.DevEnableMouseLock = MOUSE_LOCK end
		if driver then driver.DevEnableMouseLock = false end
		lastDriver = driver
	end
	if not sled or not sled.PrimaryPart then continue end
	tickEngine(sled, dt)
	-- ракеты: новые заряды в лагере; только что поставленные приходят заряженными
	if sled:GetAttribute("Engine") == "Rockets" then
		if sled:GetAttribute("RocketCharges") == nil or RunState.get("State") == "Camp" then
			if sled:GetAttribute("RocketCharges") ~= RK.Charges then sled:SetAttribute("RocketCharges", RK.Charges) end
		end
	elseif sled:GetAttribute("RocketCharges") ~= nil then
		sled:SetAttribute("RocketCharges", nil)
	end
	tickRunners(sled)
	if ((RunState.get("ColdMul") :: number?) or 1) > 1 and sled:GetAttribute("BlizzardColdMul") then SledLook.wear(sled, "Top", C.CanopyBlizzard * dt) end
	tickParts(sled)
end
