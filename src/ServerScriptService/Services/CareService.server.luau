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
-- огонь из сопел: три струи вдоль задней кромки (часть Ember модели ракет), дым и отсвет
local FLAME_TEX = "rbxasset://textures/particles/fire_main.dds"
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local function nozzles(sled: Model): {Attachment}
	local m = sled:FindFirstChild("Part_Engine")
	local jet = m and m:FindFirstChild("JetCore", true)
	local ember = jet or (m and m:FindFirstChild("Ember", true))
	local base = sled.PrimaryPart
	if not ember or not ember:IsA("BasePart") or not base then return {} end
	local list = {}
	for _, a in ember:GetChildren() do if a:IsA("Attachment") and a.Name == "RocketFlame" then table.insert(list, a) end end
	if #list > 0 then return list end
	local back = -base.CFrame.LookVector
	for _, x in if jet then {0} else {-1.2, 0, 1.2} do
		local a = Instance.new("Attachment"); a.Name = "RocketFlame"; a.Parent = ember
		local pos = (ember.CFrame * CFrame.new(x, 0, 0)).Position + back * 0.3
		a.WorldCFrame = CFrame.lookAt(pos, pos + back) -- Front смотрит назад: туда и бьёт огонь
		local f = Instance.new("ParticleEmitter"); f.Name = "Flame"
		-- на белом снегу днём яркое светящееся пламя теряется: насыщенный оранжевый, крупно и плотно
		f.Texture = FLAME_TEX; f.LightEmission = 0.6; f.LightInfluence = 0
		f.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 225, 120)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 120, 20)), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 40, 10)) })
		f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(0.3, 2.2), NumberSequenceKeypoint.new(1, 0.6) })
		f.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.2), NumberSequenceKeypoint.new(1, 1) })
		f.Lifetime = NumberRange.new(0.4, 0.6); f.Rate = 160; f.Speed = NumberRange.new(22, 28)
		f.SpreadAngle = Vector2.new(6, 6); f.EmissionDirection = Enum.NormalId.Front; f.LockedToPart = false
		f.Enabled = false; f.Parent = a
		local sm = Instance.new("ParticleEmitter"); sm.Name = "Smoke"
		sm.Texture = SMOKE_TEX; sm.Color = ColorSequence.new(Color3.fromRGB(205, 205, 210))
		sm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 4) })
		sm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		sm.Lifetime = NumberRange.new(0.8, 1.4); sm.Rate = 25; sm.Speed = NumberRange.new(6, 10)
		sm.SpreadAngle = Vector2.new(15, 15); sm.EmissionDirection = Enum.NormalId.Front
		sm.Enabled = false; sm.Parent = a
		local core = Instance.new("ParticleEmitter"); core.Name = "Core" -- белое ядро у самого сопла
		core.Texture = FLAME_TEX; core.LightEmission = 1; core.LightInfluence = 0
		core.Color = ColorSequence.new(Color3.fromRGB(255, 245, 200))
		core.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.3) })
		core.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		core.Lifetime = NumberRange.new(0.08, 0.12); core.Rate = 120; core.Speed = NumberRange.new(20, 24)
		core.EmissionDirection = Enum.NormalId.Front; core.Enabled = false; core.Parent = a
		table.insert(list, a)
	end
	local light = Instance.new("PointLight"); light.Name = "RocketLight"
	light.Color = Color3.fromRGB(255, 160, 70); light.Range = 10; light.Brightness = 2 -- ярче — красит в оранжевый все сани; light.Enabled = false
	light.Parent = list[2] or list[1]
	return list
end
local function rocketFlame(sled: Model, on: boolean)
	for _, a in nozzles(sled) do
		for _, e in a:GetChildren() do
			if e:IsA("ParticleEmitter") then
				e.Enabled = on
				if on and e.Name == "Flame" then e:Emit(25) end -- вспышка при поджиге
			elseif e:IsA("PointLight") then
				e.Enabled = on
			end
		end
	end
end

-- замёрзший водитель мотором не управляет
local function iced(p: Player): boolean return p.Character ~= nil and p.Character:GetAttribute("Frozen") == true end
local function fireRocket(p: Player)
	local sled = RunState.sled()
	if not sled or iced(p) or sled:GetAttribute("Engine") ~= "Rockets" or sled:GetAttribute("Broken") or driverOf(sled) ~= p then return end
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
	local id = (sled:GetAttribute("Engine") :: string?) or ""
	local M = Config.Motors[id]
	local on = fuel ~= nil and fuel > 0 and M ~= nil and not sled:GetAttribute("Broken")
		and driver ~= nil and pressed[driver] == true and not iced(driver) and not (sled.PrimaryPart :: BasePart).Anchored
		and ((sled:GetAttribute("StallUntil") :: number?) or 0) < workspace:GetServerTimeNow() -- заглох от молнии (DisasterService)
	if (sled:GetAttribute("EngineOn") == true) ~= on then
		sled:SetAttribute("EngineOn", on)
		SledLook.setEngine(sled, on)
		if id == "Jet" then rocketFlame(sled, on) end
	end
	if not on then
		return
	end
	if M.Warm then
		for _, seat in sled:GetChildren() do
			local hum = (seat:IsA("Seat") or seat:IsA("VehicleSeat")) and seat.Occupant
			local p = hum and hum.Parent and Players:GetPlayerFromCharacter(hum.Parent)
			if p then p:SetAttribute("Warmth", math.min(Config.Warmth.Max, ((p:GetAttribute("Warmth") :: number?) or 100) + M.Warm * dt)) end
		end
	end
	local left = math.max(0, (fuel :: number) - M.Burn * dt)
	sled:SetAttribute("Fuel", left)
	SledLook.wear(sled, "Engine", C.EngineRun * dt)
	if left <= 0 then notifyAll(if M.Item == "Battery" then "🔋 The battery is empty! Put in a new one" elseif M.Item == "Firewood" then "♨ The boiler is cold! Throw in firewood" else "⛽ The motor is out of fuel! Find a fuel can", "warn")
	elseif left < 20 and (fuel :: number) >= 20 then notifyAll("⛽ Low fuel: 20%", "warn") end
end

---------------------------------------------------------------- предупреждения
-- Починки нет: побитую деталь меняют на найденную. Здесь только предупреждение, что деталь скоро сломается
local warned: {[string]: boolean} = {}
local function warnPart(key: string, hp: number, title: string)
	if hp >= C.Warn then warned[key] = nil return end
	if warned[key] then return end
	warned[key] = true
	notifyAll(("⚠ %s is about to break! Avoid crashes"):format(title), "warn")
end
local function tickParts(sled: Model)
	for slot, id in SledLook.installed(sled) do
		local def = PARTS[id]
		if def and def.Icon then warnPart(slot, wearOf(sled, slot), def.Title) end
	end
	-- одна штука из пары, свои полозья и сиденья: раньше о них не предупреждали
	for _, slot in {"Runners", "Lights", "Sides"} do
		local id, h = SledLook.half(sled, slot)
		if id then warnPart("Half" .. slot, h.Wear or 100, PARTS[id].Pair) end
	end
	for kind, it in Config.Kit.Items :: {[string]: any} do
		warnPart(kind, if sled:GetAttribute("KitIn_" .. kind) then (sled:GetAttribute("KitHP_" .. kind) :: number?) or 100 else 100, it.Title)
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
-- лёд и снег нарастают поверх тех полозьев, что сейчас стоят (траки, лыжи, полозья скина):
-- копия каждой их части чуть крупнее, в снегу и льду, тем плотнее, чем больше наледь
local ICE_C, SNOW_C = Color3.fromRGB(190, 225, 245), Color3.fromRGB(240, 246, 252)
local function iceLook(sled: Model, ice: number)
	local base = sled.PrimaryPart :: BasePart
	local step = math.floor(ice / 10 + 0.5)
	local src = if step > 0 then SledLook.runnerParts(sled) else {}
	-- зацепы гусениц едут по кругу у каждого игрока сами (TrackFX): неподвижной копии во льду у них нет
	for i = #src, 1, -1 do
		local m = src[i].Name == "ClassicMetal" and src[i]:FindFirstAncestorOfClass("Model")
		if m and ((m.Name == "Part_Runners" and sled:GetAttribute("Slot_Runners") == "Tracks") or (m.Name == "Half_Runners" and sled:GetAttribute("HalfId_Runners") == "Tracks")) then table.remove(src, i) end
	end
	local key = step .. ":" .. #src
	for _, d in src do key ..= ":" .. d.Name .. string.format("%.1f", base.CFrame:PointToObjectSpace(d.Position).X) end
	local old = sled:FindFirstChild("IceLook")
	if old and old:GetAttribute("Key") == key then return end
	if old then old:Destroy() end
	if step <= 0 or #src == 0 then return end
	local f = Instance.new("Folder"); f.Name = "IceLook"; f:SetAttribute("Key", key)
	local k = step / 10
	local grow = 1.03 + 0.07 * k
	for i, d in src do
		local c = d:Clone()
		for _, x in c:GetChildren() do if not x:IsA("SpecialMesh") then x:Destroy() end end
		local sm = c:FindFirstChildOfClass("SpecialMesh")
		if sm then
			sm.TextureId = ""
			sm.Scale *= grow
		end
		if c:IsA("MeshPart") then c.TextureID = "" end
		c.Size *= grow
		-- снег ложится сверху: копия чуть приподнята
		c.CFrame = d.CFrame + base.CFrame.UpVector * (0.04 + 0.12 * k)
		c.Material = if i % 3 == 0 then Enum.Material.Ice else Enum.Material.Snow
		c.Color = if i % 3 == 0 then ICE_C else SNOW_C
		c.Transparency = 0.75 - 0.65 * k
		c.Anchored = false; c.Massless = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false
		c.Parent = f
		local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = c; w.Parent = c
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
		notifyAll("🧊 Ice is building up on the runners: the sled is slowing down. Use a shovel", "warn")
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
