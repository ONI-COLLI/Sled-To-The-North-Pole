--!strict
-- Ожидание в лобби: вошёл на площадку — сидишь в санях, камера показывает всю группу. Пошёл отсчёт — сани съезжают
-- со склона, камера уходит за спину, темнота сходится от углов к середине (Iris), и группа уезжает.
-- Места и отсчёт считает PartyService (атрибут зоны Slide — когда тронулись). Здесь каждый игрок сам двигает сани
-- по общей формуле (LobbyHill): у всех они в одном месте, а на сервере группа всё это время на площадке.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Hill = require(Shared:WaitForChild("LobbyHill"))
local Iris = require(Shared:WaitForChild("Iris"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local COUNT = Config.Party.Countdown
local DARK_FROM = math.min(2.8, COUNT * 0.56) -- с какой секунды спуска темнеет; к концу отсчёта темно совсем
local RIDE_TIPS = {
	"Stay close to the sled. The cold gets you faster alone",
	"Every camp saves your trip",
	"A torch in your hand keeps you warm on foot",
	"Hold RMB to push the sled out of the snow",
	"Weld the parts you don't want to lose",
}

type Pad = { zone: BasePart, model: Model, spot: CFrame, moved: boolean, s: number, spray: {ParticleEmitter}?, sprayAt: BasePart? }
local pads: {[BasePart]: Pad} = {}
local center: Vector3? = nil -- середина лобби: формула склона считает от неё

local function addPad(z: Instance)
	if not z:IsA("BasePart") or pads[z] then return end
	local model = z.Parent
	if not model or not model:IsA("Model") then return end
	local spot = model:WaitForChild("SledSpot", 20)
	local lobby = model.Parent
	if not spot or not spot:IsA("BasePart") or not lobby then return end
	local mid = lobby:GetAttribute("Center")
	if typeof(mid) == "Vector3" then center = mid end
	pads[z] = { zone = z, model = model, spot = spot.CFrame, moved = false, s = 0 }
end
CollectionService:GetInstanceAddedSignal("PartyPad"):Connect(addPad)
for _, z in CollectionService:GetTagged("PartyPad") do task.spawn(addPad, z) end
CollectionService:GetInstanceRemovedSignal("PartyPad"):Connect(function(z) pads[z :: any] = nil end)

---------------------------------------------------------------- сани по склону
local function spray(pad: Pad): {ParticleEmitter}
	local got = pad.spray
	if got then return got end
	local p = Instance.new("Part"); p.Name = "Spray"; p.Size = Vector3.new(7, 0.2, 16); p.Transparency = 1; p.Anchored = true
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Parent = workspace
	local list = {}
	for i = 1, 2 do
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.new(1, 1, 1)); e.LightEmission = 0.25; e.LightInfluence = 0.6
		e.Size = if i == 1 then NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 6) }) else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.15) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, if i == 1 then 0.45 else 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.5, if i == 1 then 1.2 else 0.8); e.Speed = NumberRange.new(4, 14); e.SpreadAngle = Vector2.new(70, 30)
		e.Acceleration = Vector3.new(0, if i == 1 then -4 else -26, 0); e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-60, 60)
		e.EmissionDirection = Enum.NormalId.Top; e.Rate = 0; e.Parent = p
		table.insert(list, e)
	end
	pad.spray = list; pad.sprayAt = p
	return list
end
local function place(pad: Pad, s: number, speed: number)
	local cf = if s > 0 and center then Hill.path(center, pad.spot, s) else pad.spot
	pad.s = s
	pad.moved = s > 0
	local sled = pad.model:FindFirstChild("DisplaySled")
	if sled and sled:IsA("Model") then sled:PivotTo(cf) end
	-- вместе с сиденьями едут и те, кто на них сидит
	local seats = pad.model:FindFirstChild("Seats")
	if seats and seats:IsA("Model") then seats:PivotTo(cf) end
	if s <= 0 and not pad.spray then return end
	local k = if s > 14 then math.clamp(speed / 50, 0, 1) else 0
	local list = spray(pad)
	list[1].Rate = k * 60; list[2].Rate = k * 160
	if pad.sprayAt then pad.sprayAt.CFrame = cf * CFrame.new(0, -1.5, 3) end
end

---------------------------------------------------------------- своя площадка: камера, темнота, звук
local mine: Pad? = nil
local since = 0        -- когда сел: камера плавно уходит на сцену
local from = CFrame.identity
local fov0 = 70
local slid = false     -- спуск начался
local gone = false     -- экран закрыт, ждём переезда
local turn = 0         -- 0 — камера спереди, 1 — за спиной
local wind: any = nil

local function jumping(on: boolean)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum:GetStateEnabled(Enum.HumanoidStateType.Jumping) ~= on then hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, on) end -- пробел не должен высаживать из саней: для этого есть кнопка
end
local function finish()
	if not mine then return end
	mine = nil
	slid, gone, turn = false, false, 0
	if wind then wind:stop(); wind = nil end
	jumping(true)
	camera.FieldOfView = fov0
	player:SetAttribute("SceneCam", nil)
end
local function start(pad: Pad)
	if mine == pad then return end
	if not mine then
		from = camera.CFrame
		fov0 = camera.FieldOfView
	end
	mine = pad
	since = os.clock()
	slid, gone, turn = false, false, 0
	player:SetAttribute("SceneCam", "pad")
	jumping(false)
	camera.CameraType = Enum.CameraType.Scriptable
end
local function onPad()
	local index = player:GetAttribute("PartyPad")
	if index then
		for z, pad in pads do
			if z:GetAttribute("Index") == index then start(pad) return end
		end
		return
	end
	-- в Studio группа переносится к саням на этом же сервере: до переноса держим тёмный экран
	if gone and player:GetAttribute("InLobby") == true then
		local pad = mine
		task.delay(8, function()
			if mine == pad and gone and player:GetAttribute("PartyPad") == nil then finish(); Iris.open(0.8) end
		end)
		return
	end
	if Iris.value() < 1 and not player:GetAttribute("Leaving") then Iris.open(0.5) end -- Leaving: уезжает по карточке (RejoinHud), темнота её
	finish()
end
player:GetAttributeChangedSignal("PartyPad"):Connect(onPad)
player:GetAttributeChangedSignal("InLobby"):Connect(function()
	if player:GetAttribute("InLobby") == true then return end
	finish()
	if Iris.value() < 1 then task.delay(0.9, Iris.open, 1) end -- тело уже у саней, снег вокруг загружен
end)
player.CharacterAdded:Connect(function() if mine and not gone then finish() end end)

local function smooth(t: number): number t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
RunService:BindToRenderStep("LobbyScene", Enum.RenderPriority.Camera.Value + 3, function(dt)
	local now = workspace:GetServerTimeNow()
	for _, pad in pads do
		if not pad.model.Parent then continue end
		local t0 = pad.zone:GetAttribute("Slide") :: number?
		if t0 then
			local t = math.max(0, now - t0)
			local s = Hill.travel(t)
			place(pad, s, (Hill.travel(t + 0.05) - s) / 0.05)
		elseif pad.moved then
			-- отменили: недалеко — откатываются назад, далеко — сразу на месте (экран в это время тёмный)
			place(pad, if pad.s > 60 then 0 else math.max(0, pad.s - math.max(6, pad.s * 3) * dt), 0)
		end
	end

	if mine then jumping(false) end -- посадка сама включает прыжок обратно (SledController)
	local pad = mine
	if not pad then
		if player:GetAttribute("PartyPad") ~= nil then onPad() end
		return
	end
	local t0 = pad.zone:GetAttribute("Slide") :: number?
	local t = if t0 then now - t0 else 0
	if t0 and not slid then
		slid = true
		Sfx.play("SleighBells", nil, 0.7)
		wind = Sfx.bed("WindCold")
		Iris.say(if pad.zone:GetAttribute("RunMode") == "Endless" then "Off on the endless road" else "Off to the North Pole", RIDE_TIPS[math.random(#RIDE_TIPS)])
		Iris.carry()
	elseif not t0 and slid and player:GetAttribute("PartyPad") ~= nil then
		slid, gone = false, false -- отменили или уехать не вышло
		if wind then wind:stop(); wind = nil end
		Iris.open(0.6)
	end
	if slid and t0 then
		local k = math.clamp((t - DARK_FROM) / (COUNT - 0.15 - DARK_FROM), 0, 1)
		if not gone and not player:GetAttribute("Leaving") then Iris.set(1 - k ^ 0.8) end
		if k >= 1 then gone = true end
	end

	-- камера: ждём — спереди сбоку, лица группы и огни лобби за ними; поехали — облетает сани и встаёт за спиной
	turn = math.clamp(turn + (if slid then dt / 1.7 else -dt / 0.8), 0, 1)
	local e = smooth(turn)
	local s = pad.s
	local base = if s > 0 and center then Hill.path(center, pad.spot, s) else pad.spot
	local flat = CFrame.lookAt(base.Position, base.Position + base.LookVector * Vector3.new(1, 0, 1))
	local speed = if t0 then (Hill.travel(t + 0.05) - Hill.travel(t)) / 0.05 else 0
	local rush = math.clamp(speed / 70, 0, 1)
	local sway = os.clock() * 0.35
	local a = math.rad(-34 + math.sin(sway) * 3) * (1 - e) + math.rad(-172) * e
	local r = 21 * (1 - e) + (25 + rush * 3) * e -- дальше 21 в кадр лезут столбы вывески
	local h = 7 + math.sin(sway * 0.8) * 0.4
	local eye = flat * Vector3.new(math.sin(a) * r, h, -math.cos(a) * r)
	-- на склоне земля за санями выше самих саней: держимся над ней, тогда виден весь спуск
	if center then eye = Vector3.new(eye.X, math.max(eye.Y, Hill.height(center, eye.X, eye.Z) + 8.6), eye.Z) end
	local look = base * Vector3.new(0, 2.6 - e * 0.6, 1.5 * (1 - e) - 14 * e)
	-- окно группы справа: сани показываем левее середины
	local want = CFrame.lookAt(eye, look) * CFrame.Angles(0, math.rad(-7) * (1 - e), 0)
	if rush > 0.05 then
		local q = os.clock() * 31
		want *= CFrame.Angles(math.sin(q) * 0.006 * rush, math.sin(q * 1.3) * 0.006 * rush, math.sin(q * 0.7) * 0.012 * rush)
	end
	local go = smooth((os.clock() - since) / 0.9)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = from:Lerp(want, go)
	camera.FieldOfView = fov0 + (65 - fov0) * go * (1 - e) + (84 - fov0) * rush * e
	camera.Focus = base
	if wind then wind:set(math.clamp(rush * 1.1 + 0.15, 0, 1), 0.9 + rush * 0.35) end
end)
task.defer(onPad)
