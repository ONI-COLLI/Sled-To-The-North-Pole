--!strict
-- Уход за санями: топливо мотора и износ деталей от работы. Починки нет: детали меняют.
-- Тягу считает клиент водителя (SledController); здесь расход и атрибут EngineOn для всех.
-- Прочность хранит и меняет SledLook (Wear_<слот>), тут причины износа и предупреждения.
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

---------------------------------------------------------------- предупреждения
-- Починки нет: побитую деталь меняют на найденную. Здесь только предупреждение, что деталь скоро отлетит
local warned: {[string]: boolean} = {}
local function tickParts(sled: Model)
	for slot, id in SledLook.installed(sled) do
		local def = PARTS[id]
		if not def or not def.Icon then continue end
		local low = wearOf(sled, slot) < C.Warn
		if not low then
			warned[slot] = nil
		elseif not warned[slot] then
			warned[slot] = true
			notifyAll(("⚠ %s is badly bent: one more hit and it falls off"):format(def.Title), "warn")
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

RunState.RunReset.Event:Connect(function() table.clear(warned) end)

-- Shift у водителя занят мотором: на время поездки выключаем ему захват мыши (свойство меняет только сервер)
---------------------------------------------------------------- наледь на полозьях
-- В буран на полозья липнут снег и лёд (атрибут Ice, 0–100): сани едут всё медленнее, на 100 встают.
-- Сбивают лопатой (PropService). После бурана лёд сходит сам, но медленно; печка помогает.
local I = Config.Events.Ice
local iceTold = 0
local function iceLook(sled: Model, ice: number)
	local base = sled.PrimaryPart :: BasePart
	local step = math.floor(ice / 10 + 0.5)
	local old = sled:FindFirstChild("IceLook")
	if old and old:GetAttribute("Step") == step then return end
	if old then old:Destroy() end
	if step <= 0 then return end
	local f = Instance.new("Folder"); f.Name = "IceLook"; f:SetAttribute("Step", step)
	local k = step / 10
	local rng = Random.new(7)
	for _, x in {-2.6, 2.6} do
		for i = 0, 5 do
			local d = Instance.new("Part")
			d.Size = Vector3.new(1 + 0.9 * k, 0.35 + 1.1 * k * rng:NextNumber(0.6, 1), 3.4 + rng:NextNumber(0, 1))
			d.CFrame = base.CFrame * CFrame.new(x, -1.35 + d.Size.Y * 0.3, -8.5 + i * 3.6) * CFrame.Angles(0, rng:NextNumber(-0.25, 0.25), rng:NextNumber(-0.15, 0.15))
			d.Material = if i % 2 == 0 then Enum.Material.Ice else Enum.Material.Snow
			d.Color = if i % 2 == 0 then Color3.fromRGB(190, 225, 245) else Color3.fromRGB(240, 246, 252)
			d.Massless = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.CastShadow = false
			d.Parent = f
			local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = d; w.Parent = d
		end
	end
	f.Parent = sled
end
local function tickIce(sled: Model, dt: number)
	if not I.Enabled then return end
	local ice = (sled:GetAttribute("Ice") :: number?) or 0
	local was = ice
	local riding = RunState.get("State") == "Riding"
	if riding and RunState.get("Event") == "Blizzard" then
		ice += I.Rate * dt
	elseif ice > 0 then
		ice -= (if sled:GetAttribute("StoveBurning") then I.StoveMelt else I.Melt) * dt
	end
	if not riding and RunState.get("State") ~= "Camp" then ice = 0 end
	ice = math.clamp(ice, 0, 100)
	if ice ~= was then sled:SetAttribute("Ice", ice) end
	iceLook(sled, ice)
	local now = os.clock()
	if ice >= 100 and was < 100 then
		notifyAll("🧊 The runners are frozen solid! Get off and knock the ice off with a shovel", "warn")
	elseif ice >= 50 and was < 50 and now - iceTold > 20 then
		iceTold = now
		notifyAll("❄ Ice is building up on the runners: the sled is slowing down. Use a shovel", "warn")
	end
end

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
	tickIce(sled, dt)
end
