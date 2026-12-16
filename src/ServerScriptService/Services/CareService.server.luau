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
;(input :: RemoteEvent).OnServerEvent:Connect(function(p: Player, on: any) pressed[p] = on == true end)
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

---------------------------------------------------------------- износ
RunState.SledCrashed.Event:Connect(function(impact: number)
	local sled = RunState.sled()
	if not sled then return end
	local slots = {}
	for slot, id in SledLook.installed(sled) do
		if PARTS[id] and PARTS[id].Icon and not sled:GetAttribute("Broke_" .. slot) then table.insert(slots, slot) end
	end
	if #slots > 0 then SledLook.wear(sled, slots[math.random(1, #slots)], impact * C.CrashMul) end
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
	if ((RunState.get("ColdMul") :: number?) or 1) > 1 and sled:GetAttribute("BlizzardColdMul") then SledLook.wear(sled, "Top", C.CanopyBlizzard * dt) end
	tickParts(sled)
end
