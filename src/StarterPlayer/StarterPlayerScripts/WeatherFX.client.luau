--!strict
-- Эффекты погодных ивентов: метель (туман + снег), северное сияние (небо),
-- лавина (тряска камеры, отрыв в метрах). Данные — атрибуты RunInfo от EventService.
-- День и ночь: часы из RunInfo (ClockBase, ClockAt, ClockRate от DayNightService) двигают Lighting.ClockTime,
-- свет каждый кадр = смесь дня и ночи + поверх неё вид ивента (плавный переход за time секунд).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local O = Config.OffRoad
local DN = Config.DayNight
local CollectionService = game:GetService("CollectionService")
local player = Players.LocalPlayer
local info = ReplicatedStorage:WaitForChild("RunInfo")
local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")

-- исходная погода, чтобы вернуть после ивента
local BASE = {
	lighting = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness },
	atmo = atmo and { Density = atmo.Density, Haze = atmo.Haze, Color = atmo.Color, Decay = atmo.Decay, Glare = atmo.Glare } or nil,
	cc = cc and { Saturation = cc.Saturation, TintColor = cc.TintColor } or nil,
}
local LOOKS: {[string]: any} = {
	Blizzard = {
		lighting = { Brightness = 1.6, OutdoorAmbient = Color3.fromRGB(190, 200, 215) },
		atmo = { Density = 0.72, Haze = 3, Color = Color3.fromRGB(225, 232, 240), Decay = Color3.fromRGB(200, 210, 225), Glare = 0 },
		cc = { Saturation = -0.35, TintColor = Color3.fromRGB(225, 235, 255) },
	},
	-- та же метель, но рядом сани с фонарями: видно дальше
	BlizzardLit = {
		lighting = { Brightness = 1.6, OutdoorAmbient = Color3.fromRGB(190, 200, 215) },
		atmo = { Density = 0.5, Haze = 1.6, Color = Color3.fromRGB(235, 230, 215), Decay = Color3.fromRGB(215, 212, 210), Glare = 0 },
		cc = { Saturation = -0.25, TintColor = Color3.fromRGB(240, 238, 245) },
	},
	Aurora = {
		night = true, -- сияние бывает только ночью: его цвета ночью не притемняются
		lighting = { Brightness = 1.2, Ambient = Color3.fromRGB(110, 120, 170), OutdoorAmbient = Color3.fromRGB(120, 140, 190) },
		atmo = { Density = 0.28, Haze = 0.6, Color = Color3.fromRGB(110, 100, 190), Decay = Color3.fromRGB(70, 200, 160), Glare = 0.4 },
		cc = { Saturation = 0.15, TintColor = Color3.fromRGB(225, 235, 255) },
	},
}

-- ночь: свет и туман, к которым день плавно переходит в сумерках
local NIGHT = {
	lighting = { Brightness = 1.0, Ambient = Color3.fromRGB(48, 58, 88), OutdoorAmbient = Color3.fromRGB(66, 82, 124) },
	atmo = { Density = 0.4, Haze = 1.2, Color = Color3.fromRGB(64, 78, 122), Decay = Color3.fromRGB(36, 48, 92), Glare = 0 },
	cc = { Saturation = -0.1, TintColor = Color3.fromRGB(205, 218, 255) },
}
local NIGHT_LIT_DENSITY = 0.26 -- ночью рядом с фонарями (деталь Lanterns) туман реже

local function clockNow(): number
	local base = (info:GetAttribute("ClockBase") :: number?) or DN.StartClock
	local at = (info:GetAttribute("ClockAt") :: number?) or workspace:GetServerTimeNow()
	local rate = (info:GetAttribute("ClockRate") :: number?) or 0
	return (base + rate * (workspace:GetServerTimeNow() - at)) % 24
end
-- 0 днём, 1 ночью, плавно за DN.Fade часов вокруг заката и рассвета
local function nightFactor(c: number): number
	if not DN.Enabled then return 0 end
	local f = DN.Fade
	local len = (DN.NightTo - DN.NightFrom) % 24
	local h = (c - (DN.NightFrom - f / 2)) % 24
	local n
	if h < f then n = h / f
	elseif h < len then n = 1
	elseif h < len + f then n = 1 - (h - len) / f
	else n = 0 end
	return n * n * (3 - 2 * n)
end

local function mix(a: any, b: any, t: number): any
	if typeof(a) == "Color3" then return (a :: Color3):Lerp(b, t) end
	return a + (b - a) * t
end
local function dim(c: Color3): Color3 return Color3.new(c.R * 0.32, c.G * 0.36, c.B * 0.5) end

local INST = { lighting = Lighting, atmo = atmo, cc = cc }
local look: any = nil
local fromVals: any = nil
local fadeT, fadeDur = 1, 1
local nightLit = false -- рядом сани с фонарями (проверка раз в 0,5 с)

local function snapshot(): any
	local snap = {}
	for key, inst in INST do
		local b = (BASE :: any)[key]
		if inst and b then
			snap[key] = {}
			for prop in b do snap[key][prop] = (inst :: any)[prop] end
		end
	end
	return snap
end

-- цель на этот кадр: смесь дня и ночи, поверх — вид ивента
local function goal(n: number): any
	local g = {}
	for key in INST do
		local b = (BASE :: any)[key]
		if b then
			g[key] = {}
			for prop, v in b do
				local nv = NIGHT[key][prop]
				if key == "atmo" and prop == "Density" and nightLit then nv = NIGHT_LIT_DENSITY end
				g[key][prop] = if nv ~= nil then mix(v, nv, n) else v
				local over = look and look[key] and look[key][prop]
				if over ~= nil then
					if look.night then
						g[key][prop] = over
					elseif typeof(over) == "Color3" then
						g[key][prop] = mix(over, dim(over), n)
					elseif prop == "Brightness" then
						g[key][prop] = mix(over, NIGHT.lighting.Brightness, n)
					else
						g[key][prop] = over
					end
				end
			end
		end
	end
	return g
end

local function applyLook(l: any, time: number)
	fromVals = snapshot()
	look = l
	fadeT = 0
	fadeDur = math.max(time, 0.01)
end

-- подарки ночью светятся сильнее
local function giftLight(l: Instance, night: boolean)
	if l:IsA("PointLight") then
		l.Range = if night then DN.GiftLight.Range else 10
		l.Brightness = if night then DN.GiftLight.Brightness else 1.5
	end
end
local lastNight = false
CollectionService:GetInstanceAddedSignal("GiftLight"):Connect(function(l) giftLight(l, lastNight) end)

local lightAcc = 0
RunService.Heartbeat:Connect(function(dt)
	local c = clockNow()
	Lighting.ClockTime = c
	local n = nightFactor(c)
	local night = n > 0.5
	if night ~= lastNight then
		lastNight = night
		for _, l in CollectionService:GetTagged("GiftLight") do giftLight(l, night) end
	end
	lightAcc += dt
	if lightAcc < 0.05 then return end -- свет 20 раз в секунду хватает
	fadeT = math.min(1, fadeT + lightAcc / fadeDur)
	lightAcc = 0
	local g = goal(n)
	local t = fadeT * fadeT * (3 - 2 * fadeT)
	for key, inst in INST do
		if inst and g[key] then
			local target: any = inst
			for prop, v in g[key] do
				local from = fromVals and fromVals[key] and fromVals[key][prop]
				target[prop] = if from ~= nil and t < 1 then mix(from, v, t) else v
			end
		end
	end
end)

---------------------------------------------------------------- снег метели
local snowPart = Instance.new("Part")
snowPart.Name = "BlizzardSnow"; snowPart.Size = Vector3.new(70, 2, 70)
snowPart.Transparency = 1; snowPart.Anchored = true; snowPart.CanCollide = false; snowPart.CanQuery = false; snowPart.CanTouch = false
local snow = Instance.new("ParticleEmitter")
snow.Rate = 0; snow.Lifetime = NumberRange.new(0.8, 1.4); snow.Speed = NumberRange.new(30, 50)
snow.EmissionDirection = Enum.NormalId.Bottom; snow.SpreadAngle = Vector2.new(25, 25)
snow.Size = NumberSequence.new(0.4); snow.Color = ColorSequence.new(Color3.new(1, 1, 1)); snow.LightEmission = 0
snow.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.6)})
snow.Parent = snowPart
snowPart.Parent = workspace.CurrentCamera

---------------------------------------------------------------- сияние
local auroraParts: {BasePart} = {}
local AURORA_COLORS = { Color3.fromRGB(80, 255, 170), Color3.fromRGB(60, 220, 255), Color3.fromRGB(170, 110, 255), Color3.fromRGB(100, 255, 140), Color3.fromRGB(220, 120, 255) }
for i, col in AURORA_COLORS do
	local p = Instance.new("Part")
	p.Name = "AuroraBand"; p.Size = Vector3.new(300, 10, 0.5); p.Material = Enum.Material.Neon; p.Color = col
	p.Transparency = 1; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = workspace.CurrentCamera
	auroraParts[i] = p
end
local auroraAlpha = 0

---------------------------------------------------------------- баннер
local gui = Instance.new("ScreenGui"); gui.Name = "WeatherFX"; gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local Ui = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui"))
local banner = Instance.new("TextLabel")
banner.Size = UDim2.fromOffset(420, 32); banner.Position = UDim2.new(0.5, 0, 0, 66); banner.AnchorPoint = Vector2.new(0.5, 0)
banner.BackgroundColor3 = Color3.fromRGB(30, 41, 54); banner.BackgroundTransparency = 0.15
banner.Font = Enum.Font.FredokaOne; banner.TextSize = 18; banner.TextColor3 = Color3.new(1, 1, 1)
banner.Visible = false; banner.Parent = gui
local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 12); bc.Parent = banner
local stroke = Instance.new("UIStroke"); stroke.Thickness = 2; stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; stroke.Parent = banner

local STYLE = {
	Blizzard = { color = Color3.fromRGB(170, 215, 255), text = "❄ BLIZZARD  ·  cold x2  ·  %ds" },
	Aurora = { color = Color3.fromRGB(120, 255, 190), text = "✨ NORTHERN LIGHTS  ·  gifts x2  ·  %ds" },
	AvalancheWarn = { color = Color3.fromRGB(255, 196, 0), text = "⚠ The ground is rumbling..." },
	Avalanche = { color = Color3.fromRGB(255, 80, 80), text = "⚠ AVALANCHE  ·  %s  ·  %ds" },
}

---------------------------------------------------------------- смена ивента
local current = ""
local lit = false
local function nearLanterns(): boolean
	local sled = workspace:FindFirstChild("Sled")
	if not sled or not sled:IsA("Model") or not sled:GetAttribute("LightRange") then return false end
	return (sled:GetPivot().Position - workspace.CurrentCamera.CFrame.Position).Magnitude < 80
end
-- вдали от дороги (RoadDist от OffRoadService) метель только у этого игрока: нарастает от подсказки до белой мглы
local wild = 0
local white = Instance.new("Frame")
white.Size = UDim2.fromScale(1, 1); white.BackgroundColor3 = Color3.fromRGB(232, 240, 250); white.BackgroundTransparency = 1; white.BorderSizePixel = 0
local whiteGui = Instance.new("ScreenGui"); whiteGui.Name = "WhiteOut"; whiteGui.ResetOnSpawn = false; whiteGui.IgnoreGuiInset = true; whiteGui.DisplayOrder = -5
white.Parent = whiteGui; whiteGui.Parent = player:WaitForChild("PlayerGui")
local function refresh(time: number)
	lit = current == "Blizzard" and nearLanterns()
	if wild > 0 then
		local function mix(a: number, b: number): number return a + (b - a) * wild end
		applyLook({
			lighting = { Brightness = 1.6, OutdoorAmbient = Color3.fromRGB(190, 200, 215) },
			atmo = { Density = mix(0.45, 0.96), Haze = mix(1.4, 10), Color = Color3.fromRGB(225, 232, 240), Decay = Color3.fromRGB(200, 210, 225), Glare = 0 },
			cc = { Saturation = mix(-0.1, -0.5), TintColor = Color3.fromRGB(225, 235, 255) },
		}, time)
	else
		applyLook(LOOKS[if lit then "BlizzardLit" else current], time)
	end
	snow.Rate = math.max(if current == "Blizzard" then 1100 else 0, 4000 * wild)
	snow.Size = NumberSequence.new(0.4 + 0.5 * wild)
	TweenService:Create(white, TweenInfo.new(time), {BackgroundTransparency = 1 - 0.65 * wild ^ 1.5,
		BackgroundColor3 = if lastNight then Color3.fromRGB(70, 84, 112) else Color3.fromRGB(232, 240, 250)}):Play()
end
player:GetAttributeChangedSignal("RoadDist"):Connect(function()
	local d = (player:GetAttribute("RoadDist") :: number?) or 0
	local w = if d > 0 then math.clamp((d - O.HintAt) / (O.FullAt - O.HintAt), 0.05, 1) else 0
	if w == wild or (w > 0 and w < 1 and wild > 0 and math.abs(w - wild) < 0.03) then return end
	wild = w
	refresh(if w == 0 then 2.5 else 0.6)
end)
local function onEvent()
	local ev = (info:GetAttribute("Event") :: string?) or ""
	if ev == current then return end
	current = ev
	refresh(if ev == "" then 4 else 3)
end
info:GetAttributeChangedSignal("Event"):Connect(onEvent)
onEvent()

task.spawn(function()
	while true do
		task.wait(0.5)
		if wild == 0 and current == "Blizzard" and nearLanterns() ~= lit then refresh(1.5) end
		nightLit = nearLanterns()
	end
end)

local shakeT = 0
RunService:BindToRenderStep("WeatherFX", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local cam = workspace.CurrentCamera
	local cpos = cam.CFrame.Position
	local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	-- снег вокруг камеры, с ветром навстречу
	if snow.Rate > 0 then
		snowPart.CFrame = CFrame.new(cpos + Vector3.new(0, 18, 0) + look * 20)
		snow.Acceleration = -look * 55 + cam.CFrame.RightVector * 20
	end
	-- ленты сияния в небе
	local target = if current == "Aurora" then 1 else 0
	auroraAlpha += (target - auroraAlpha) * math.min(1, dt * 0.8)
	if auroraAlpha > 0.01 then
		local t = os.clock()
		-- ленты в верхней части кадра: на 22–30° выше взгляда камеры
		local pitch = math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1))
		local right = Vector3.new(-look.Z, 0, look.X)
		for i, p in auroraParts do
			local wave = math.sin(t * 0.35 + i * 1.3)
			local dist = 210 + i * 18
			local elev = math.max(pitch + math.rad(27 + i * 1.6 + wave * 1.5), math.rad(6))
			local pos = cpos + look * dist + Vector3.new(0, math.tan(elev) * dist, 0) + right * (wave * 40 + (i - 3) * 38)
			p.CFrame = CFrame.lookAt(pos, pos - look) * CFrame.Angles(math.rad(-15), 0, math.rad(wave * 5))
			p.Transparency = 1 - auroraAlpha * (0.32 + 0.15 * math.sin(t * 0.8 + i))
		end
	elseif auroraParts[1].Transparency < 1 then
		for _, p in auroraParts do p.Transparency = 1 end
	end
	-- тряска камеры, чем ближе лавина — тем сильнее
	local shake = 0
	if current == "AvalancheWarn" then shake = 0.25
	elseif current == "Avalanche" then
		local gap = (info:GetAttribute("AvalancheGap") :: number?) or 300
		shake = math.clamp(1 - gap / 250, 0.15, 1) * 0.8
	end
	if shake > 0 then
		shakeT += dt * 30
		cam.CFrame *= CFrame.Angles(math.noise(shakeT, 0) * shake * 0.03, math.noise(0, shakeT) * shake * 0.03, 0)
	end
	-- баннер
	local st = STYLE[current]
	banner.Visible = st ~= nil
	if st then
		local left = math.max(0, math.ceil(((info:GetAttribute("EventEnd") :: number?) or 0) - workspace:GetServerTimeNow()))
		if current == "Avalanche" then
			local gap = (info:GetAttribute("AvalancheGap") :: number?) or 0
			Ui.setText(banner, st.text:format(if gap > 0 then ("%d m behind"):format(gap) else "HERE!", left))
		elseif st.text:find("%%d") then
			Ui.setText(banner, st.text:format(left))
		else
			Ui.setText(banner, st.text)
		end
		stroke.Color = st.color
		banner.TextColor3 = st.color
	end
end)
