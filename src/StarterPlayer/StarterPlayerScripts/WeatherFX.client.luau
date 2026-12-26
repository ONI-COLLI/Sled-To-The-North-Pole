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
-- у каждой местности свой воздух: меняем только то, что указано, остальное как в BASE. Ключ — RunInfo.Biome (название)
local rgb = Color3.fromRGB
local AIR: {[string]: any} = {
	["Deep Taiga"] = { atmo = { Density = 0.42, Haze = 1.4, Color = rgb(168, 188, 200), Decay = rgb(104, 128, 146) }, cc = { Saturation = -0.08, TintColor = rgb(232, 242, 250) } },
	["Frozen River"] = { atmo = { Density = 0.36, Haze = 1.6, Color = rgb(205, 226, 246), Decay = rgb(160, 190, 225) }, cc = { Saturation = -0.05, TintColor = rgb(226, 240, 255) } },
	["Canyon"] = { atmo = { Density = 0.34, Haze = 1.7, Color = rgb(226, 200, 180), Decay = rgb(182, 140, 122) }, cc = { Saturation = 0.04, TintColor = rgb(255, 243, 230) } },
	["Rocky Pass"] = { atmo = { Density = 0.38, Haze = 1.3, Color = rgb(188, 198, 220), Decay = rgb(128, 138, 168) }, cc = { Saturation = -0.15, TintColor = rgb(238, 242, 255) } },
	["Crystal Glacier"] = { lighting = { OutdoorAmbient = rgb(140, 182, 222) }, atmo = { Density = 0.3, Haze = 1.1, Color = rgb(150, 215, 255), Decay = rgb(96, 140, 235), Glare = 0.4 }, cc = { Saturation = 0.16, TintColor = rgb(218, 240, 255) } },
	["Ash Volcano"] = { lighting = { OutdoorAmbient = rgb(150, 112, 104), Brightness = 1.7 }, atmo = { Density = 0.5, Haze = 2.8, Color = rgb(158, 104, 84), Decay = rgb(200, 166, 154), Glare = 0.2 }, cc = { Saturation = 0.08, TintColor = rgb(255, 224, 204) } },
	["Burnt Forest"] = { lighting = { OutdoorAmbient = rgb(148, 142, 140), Brightness = 1.8 }, atmo = { Density = 0.5, Haze = 2.4, Color = rgb(172, 160, 152), Decay = rgb(178, 158, 148) }, cc = { Saturation = -0.4, TintColor = rgb(244, 234, 226) } },
	["Mammoth Graveyard"] = { atmo = { Density = 0.36, Haze = 2.1, Color = rgb(230, 206, 166), Decay = rgb(226, 196, 150), Glare = 0.3 }, cc = { Saturation = -0.04, TintColor = rgb(255, 240, 214) } },
	["Hot Springs"] = { atmo = { Density = 0.4, Haze = 2, Color = rgb(238, 226, 214), Decay = rgb(226, 176, 160), Glare = 0.2 }, cc = { Saturation = 0.12, TintColor = rgb(255, 244, 234) } },
	["Glowcap Forest"] = { lighting = { OutdoorAmbient = rgb(120, 110, 170), Brightness = 1.3 }, atmo = { Density = 0.42, Haze = 1.8, Color = rgb(140, 120, 200), Decay = rgb(70, 160, 170), Glare = 0 }, cc = { Saturation = 0.2, TintColor = rgb(226, 220, 255) } },
	["Clockwork Works"] = { atmo = { Density = 0.4, Haze = 1.9, Color = rgb(214, 190, 164), Decay = rgb(160, 120, 96), Glare = 0.1 }, cc = { Saturation = 0.02, TintColor = rgb(255, 240, 222) } },
	["Candy Valley"] = { atmo = { Density = 0.27, Haze = 1.1, Color = rgb(255, 212, 234), Decay = rgb(196, 156, 255), Glare = 0.3 }, cc = { Saturation = 0.25, TintColor = rgb(255, 240, 248) } },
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
		lighting = { Brightness = 1.2, Ambient = Color3.fromRGB(100, 135, 160), OutdoorAmbient = Color3.fromRGB(110, 158, 180) }, -- мягкий зелёный отсвет на снегу
		atmo = { Density = 0.28, Haze = 0.6, Color = Color3.fromRGB(110, 100, 190), Decay = Color3.fromRGB(70, 200, 160), Glare = 0.4 },
		cc = { Saturation = 0.15, TintColor = Color3.fromRGB(225, 235, 255) },
	},
	Eruption = {
		lighting = { Brightness = 1.5, OutdoorAmbient = Color3.fromRGB(190, 130, 110) },
		atmo = { Density = 0.42, Haze = 1.8, Color = Color3.fromRGB(196, 130, 110), Decay = Color3.fromRGB(220, 130, 90), Glare = 0 },
		cc = { Saturation = 0.05, TintColor = Color3.fromRGB(255, 222, 206) },
	},
	Meteors = {
		lighting = { Brightness = 1.5, OutdoorAmbient = Color3.fromRGB(150, 140, 190) },
		atmo = { Density = 0.32, Haze = 0.9, Color = Color3.fromRGB(170, 150, 214), Decay = Color3.fromRGB(150, 120, 200), Glare = 0 },
		cc = { Saturation = 0.05, TintColor = Color3.fromRGB(238, 226, 255) },
	},
	Heatwave = {
		lighting = { Brightness = 3, OutdoorAmbient = Color3.fromRGB(226, 170, 120) },
		atmo = { Density = 0.36, Haze = 2.8, Color = Color3.fromRGB(255, 190, 120), Decay = Color3.fromRGB(255, 130, 70), Glare = 1.2 },
		cc = { Saturation = 0.2, TintColor = Color3.fromRGB(255, 216, 176) },
	},
	-- смерч и гроза: туча закрыла свет, у земли серо
	Tornado = {
		lighting = { Brightness = 1.1, OutdoorAmbient = Color3.fromRGB(126, 136, 156) },
		atmo = { Density = 0.4, Haze = 2.2, Color = Color3.fromRGB(150, 160, 178), Decay = Color3.fromRGB(104, 114, 136), Glare = 0 },
		cc = { Saturation = -0.22, TintColor = Color3.fromRGB(216, 224, 238) },
	},
	Thunder = {
		lighting = { Brightness = 0.7, OutdoorAmbient = Color3.fromRGB(92, 102, 138) },
		atmo = { Density = 0.42, Haze = 1.7, Color = Color3.fromRGB(96, 106, 142), Decay = Color3.fromRGB(56, 64, 100), Glare = 0 },
		cc = { Saturation = -0.12, TintColor = Color3.fromRGB(204, 214, 246) },
	},
	Quake = {
		lighting = { Brightness = 1.7, OutdoorAmbient = Color3.fromRGB(176, 170, 172) },
		atmo = { Density = 0.44, Haze = 2.4, Color = Color3.fromRGB(206, 198, 194), Decay = Color3.fromRGB(170, 158, 154), Glare = 0 },
		cc = { Saturation = -0.12, TintColor = Color3.fromRGB(246, 238, 230) },
	},
	DeepFreeze = {
		lighting = { Brightness = 1.5, OutdoorAmbient = Color3.fromRGB(140, 184, 226) },
		atmo = { Density = 0.48, Haze = 2.2, Color = Color3.fromRGB(170, 212, 248), Decay = Color3.fromRGB(120, 170, 230), Glare = 0.2 },
		cc = { Saturation = -0.1, TintColor = Color3.fromRGB(196, 226, 255) },
	},
	Gale = {
		lighting = { Brightness = 1.8, OutdoorAmbient = Color3.fromRGB(180, 194, 214) },
		atmo = { Density = 0.44, Haze = 1.6, Color = Color3.fromRGB(222, 230, 240), Decay = Color3.fromRGB(196, 208, 226), Glare = 0 },
		cc = { Saturation = -0.12, TintColor = Color3.fromRGB(230, 238, 252) },
	},
	-- гул перед лавиной: в воздухе уже висит снежная пыль (сама лавина — в refresh, густота от отрыва)
	AvalancheWarn = {
		lighting = { Brightness = 1.6, OutdoorAmbient = Color3.fromRGB(195, 205, 220) },
		atmo = { Density = 0.45, Haze = 1.8, Color = Color3.fromRGB(230, 236, 244), Decay = Color3.fromRGB(205, 214, 228), Glare = 0 },
		cc = { Saturation = -0.12, TintColor = Color3.fromRGB(232, 240, 255) },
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

-- воздух местности плавно меняется, когда въезжаем в следующую
local function airOf(title: string): any
	local out = {}
	for key, b in BASE :: any do
		out[key] = table.clone(b)
		local over = AIR[title] and AIR[title][key]
		if over then for prop, v in over do out[key][prop] = v end end
	end
	return out
end
local AIR_TIME = 9
local air, airFrom, airTo, airT = airOf(""), airOf(""), airOf(""), 1
local function airStep(dt: number)
	if airT >= 1 then return end
	airT = math.min(1, airT + dt / AIR_TIME)
	for key, b in airTo do
		for prop, v in b do air[key][prop] = mix(airFrom[key][prop], v, airT) end
	end
end
local function onBiome()
	airFrom, airTo, airT = {}, airOf((info:GetAttribute("Biome") :: string?) or ""), 0
	for key, b in air do airFrom[key] = table.clone(b) end
end
info:GetAttributeChangedSignal("Biome"):Connect(onBiome)
onBiome()

-- цель на этот кадр: смесь дня и ночи, поверх — вид ивента
local function goal(n: number): any
	local g = {}
	for key in INST do
		local b = air[key]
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

local lastNight = false

local lightAcc = 0
RunService.Heartbeat:Connect(function(dt)
	local c = clockNow()
	Lighting.ClockTime = c
	local n = nightFactor(c)
	local night = n > 0.5
	if night ~= lastNight then
		lastNight = night
	end
	lightAcc += dt
	if lightAcc < 0.05 then return end -- свет 20 раз в секунду хватает
	fadeT = math.min(1, fadeT + lightAcc / fadeDur)
	airStep(lightAcc)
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
snow.Texture = "rbxassetid://122147862596079"; snow.Rotation = NumberRange.new(0, 360) -- на картинке сразу горсть снежинок
snow.Size = NumberSequence.new(2.2); snow.Color = ColorSequence.new(Color3.new(1, 1, 1)); snow.LightEmission = 0
snow.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.6)})
snow.Parent = snowPart
snowPart.Parent = workspace.CurrentCamera

---------------------------------------------------------------- сияние
-- Три занавеса вокруг камеры, каждый — лента из AUR_SEGS вертикальных лучей (Beam снизу вверх).
-- Цвет и прозрачность идут вдоль луча: у нижней кромки яркий зелёный, выше голубой, верх тает в фиолетовый.
-- Лента изгибается по синусам (фаза бежит со временем), яркость лучей мерцает волной.
-- Небо едет за камерой, но стороны света не меняются: занавесы не крутятся вместе со взглядом.
-- Всего 1 Part + 39 Beam + 78 Attachment, создаются один раз.
local AUR_SEGS = 13
local AUR_DEFS = { -- bearing и span в градусах, radius/base/height в studs (base — высота нижней кромки над камерой)
	{ bearing = 0, span = 130, radius = 230, base = 55, height = 120, phase = 0 },
	{ bearing = 130, span = 110, radius = 195, base = 70, height = 95, phase = 2.1 },
	{ bearing = 245, span = 110, radius = 250, base = 62, height = 135, phase = 4.4 },
}
type AuroraSeg = { beam: Beam, a0: Attachment, a1: Attachment, u: number, edge: number }
local AUR_GREEN, AUR_CYAN, AUR_VIOLET = Color3.fromRGB(70, 255, 150), Color3.fromRGB(60, 225, 255), Color3.fromRGB(175, 105, 255)
local auroraHost = Instance.new("Part")
auroraHost.Name = "AuroraSky"; auroraHost.Size = Vector3.new(1, 1, 1); auroraHost.Transparency = 1
auroraHost.Anchored = true; auroraHost.CanCollide = false; auroraHost.CanQuery = false; auroraHost.CanTouch = false; auroraHost.CastShadow = false
local auroraSegs: {{AuroraSeg}} = {}
for k, def in AUR_DEFS do
	local list: {AuroraSeg} = {}
	for i = 1, AUR_SEGS do
		local u = (i - 0.5) / AUR_SEGS
		local a0 = Instance.new("Attachment"); a0.Parent = auroraHost
		local a1 = Instance.new("Attachment"); a1.Parent = auroraHost
		local beam = Instance.new("Beam")
		beam.Name = "AuroraRay"; beam.Attachment0 = a0; beam.Attachment1 = a1
		beam.FaceCamera = true; beam.Segments = 10; -- цвет и прозрачность берутся по сегментам: с одним луч невидим (оба конца прозрачные)
		 beam.CurveSize0 = 0; beam.CurveSize1 = 0
		beam.LightEmission = 1; beam.LightInfluence = 0; beam.Brightness = 0; beam.Enabled = false
		-- цвет плывёт вдоль ленты: где-то зеленее, где-то голубее и фиолетовее
		local s = 0.5 + 0.5 * math.sin(u * 6 + k * 1.7)
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, AUR_GREEN:Lerp(AUR_CYAN, s * 0.35)),
			ColorSequenceKeypoint.new(0.4, AUR_GREEN:Lerp(AUR_CYAN, 0.35 + 0.65 * s)),
			ColorSequenceKeypoint.new(1, AUR_CYAN:Lerp(AUR_VIOLET, 0.45 + 0.55 * s)),
		})
		beam.Parent = auroraHost
		list[i] = { beam = beam, a0 = a0, a1 = a1, u = u, edge = math.sin(math.pi * u) ^ 0.6 } -- концы ленты тают
	end
	auroraSegs[k] = list
end
auroraHost.Parent = workspace.CurrentCamera
-- прозрачность вдоль луча (0 — нижняя кромка, 1 — верх) при общей видимости a
local function auroraFade(a: number): NumberSequence
	local function tr(v: number): number return 1 - (1 - v) * a end
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.05, tr(0.2)), NumberSequenceKeypoint.new(0.3, tr(0.45)),
		NumberSequenceKeypoint.new(0.65, tr(0.78)), NumberSequenceKeypoint.new(1, 1),
	})
end
local auroraAlpha = 0
local auroraStep = 0 -- видимость по ступеням 1/20: NumberSequence пересоздаётся только при смене ступени

---------------------------------------------------------------- баннер
local gui = Instance.new("ScreenGui"); gui.Name = "WeatherFX"; gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local Ui = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui"))
local banner = Instance.new("TextLabel")
banner.Size = UDim2.fromOffset(330, 24); banner.Position = UDim2.new(0.5, 0, 0, 8); banner.AnchorPoint = Vector2.new(0.5, 0)
banner.BackgroundColor3 = Color3.fromRGB(30, 41, 54); banner.BackgroundTransparency = 0.15
banner.Font = Ui.Font; banner.TextSize = 14; banner.TextColor3 = Color3.new(1, 1, 1)
banner.Visible = false; banner.Parent = gui
local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 12); bc.Parent = banner
local stroke = Instance.new("UIStroke"); stroke.Thickness = 1; stroke.Transparency = 0.4; stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; stroke.Parent = banner

local STYLE = {
	Blizzard = { color = Color3.fromRGB(170, 215, 255), text = "❄ BLIZZARD  ·  cold x2  ·  %ds" },
	Aurora = { color = Color3.fromRGB(120, 255, 190), text = "✨ NORTHERN LIGHTS  ·  crates x2  ·  %ds" },
	Rockfall = { color = Color3.fromRGB(255, 170, 90), text = "⚠ ROCKFALL  ·  watch the shadows  ·  %ds" },
	Meteors = { color = Color3.fromRGB(206, 150, 255), text = "⚠ METEORS  ·  watch the shadows  ·  %ds" },
	Eruption = { color = Color3.fromRGB(255, 120, 60), text = "⚠ ERUPTION  ·  watch the shadows  ·  %ds" },
	TreeFall = { color = Color3.fromRGB(255, 196, 0), text = "⚠ FALLING TREES  ·  %ds" },
	ThinIce = { color = Color3.fromRGB(130, 220, 255), text = "⚠ THIN ICE  ·  don't stop  ·  %ds" },
	Heatwave = { color = Color3.fromRGB(255, 150, 60), text = "🔥 HEATWAVE  ·  heat x2  ·  %ds" },
	Gale = { color = Color3.fromRGB(190, 220, 240), text = "⚠ SIDE WIND  ·  steer against it  ·  %ds" },
	Tornado = { color = Color3.fromRGB(176, 190, 214), text = "⚠ TORNADO  ·  keep away from it  ·  %ds" },
	Thunder = { color = Color3.fromRGB(150, 180, 255), text = "⚡ THUNDERSTORM  ·  dodge the circle  ·  %ds" },
	Quake = { color = Color3.fromRGB(236, 170, 120), text = "⚠ EARTHQUAKE  ·  jump with Ctrl  ·  %ds" },
	DeepFreeze = { color = Color3.fromRGB(130, 210, 255), text = "❄ DEEP FREEZE  ·  stay by a fire  ·  %ds" },
	GiftDrop = { color = Color3.fromRGB(255, 130, 150), text = "SANTA'S MAIL  ·  catch the gifts  ·  %ds" },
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
-- лавина: белая мгла по краям экрана (сверху и с боков гуще, снизу слабее — дорогу перед санями видно)
local avaEdges: {{frame: Frame, mul: number}} = {}
for _, d in {
	{ size = UDim2.fromScale(1, 0.42), pos = UDim2.fromScale(0, 0), rot = 90, mul = 1 },
	{ size = UDim2.fromScale(1, 0.2), pos = UDim2.fromScale(0, 0.8), rot = -90, mul = 0.45 },
	{ size = UDim2.fromScale(0.3, 1), pos = UDim2.fromScale(0, 0), rot = 0, mul = 0.9 },
	{ size = UDim2.fromScale(0.3, 1), pos = UDim2.fromScale(0.7, 0), rot = 180, mul = 0.9 },
} do
	local f = Instance.new("Frame")
	f.Name = "AvalancheEdge"; f.Size = d.size; f.Position = d.pos; f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.fromRGB(232, 240, 250); f.BackgroundTransparency = 1
	local g = Instance.new("UIGradient"); g.Rotation = d.rot
	g.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.55), NumberSequenceKeypoint.new(1, 1)})
	g.Parent = f
	f.Parent = whiteGui
	table.insert(avaEdges, { frame = f, mul = d.mul })
end
-- снежная пыль, которую гонит волна: летит сзади (от лавины) и обгоняет камеру
local dustPart = Instance.new("Part")
dustPart.Name = "AvalancheDust"; dustPart.Size = Vector3.new(90, 26, 2)
dustPart.Transparency = 1; dustPart.Anchored = true; dustPart.CanCollide = false; dustPart.CanQuery = false; dustPart.CanTouch = false; dustPart.CastShadow = false
local dust = Instance.new("ParticleEmitter")
dust.Rate = 0; dust.Lifetime = NumberRange.new(0.9, 1.5); dust.Speed = NumberRange.new(60, 120)
dust.EmissionDirection = Enum.NormalId.Front; dust.SpreadAngle = Vector2.new(9, 9)
dust.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1.2)})
dust.Color = ColorSequence.new(Color3.new(1, 1, 1)); dust.LightEmission = 0
dust.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.7)})
dust.Parent = dustPart
dustPart.Parent = workspace.CurrentCamera
-- близость лавины 0..1: отрыв 200 и больше — 0, отрыв 25 — 1
local function avaStrength(): number
	local gap = (info:GetAttribute("AvalancheGap") :: number?) or 200
	return math.clamp(1 - (gap - 25) / 175, 0, 1)
end
local avaK = 0 -- та же близость ступенями по 1/8: туман перестраивается только при смене ступени
-- в жаркой местности вместо снега летит пепел, у горячих источников — пар
local ASH, STEAM = Color3.fromRGB(150, 128, 116), Color3.fromRGB(238, 228, 218)
local function refresh(time: number)
	local dry = info:GetAttribute("Hot") ~= nil
	local dust = if info:GetAttribute("Biome") == "Hot Springs" then STEAM else ASH
	snow.Color = ColorSequence.new(if dry then dust else Color3.new(1, 1, 1))
	lit = current == "Blizzard" and nearLanterns()
	if wild > 0 then
		local function mix(a: number, b: number): number return a + (b - a) * wild end
		applyLook({
			lighting = { Brightness = 1.6, OutdoorAmbient = Color3.fromRGB(190, 200, 215) },
			atmo = { Density = mix(0.45, 0.96), Haze = mix(1.4, 10), Color = if dry then dust else Color3.fromRGB(225, 232, 240), Decay = if dry then Color3.fromRGB(190, 120, 84) else Color3.fromRGB(200, 210, 225), Glare = 0 },
			cc = { Saturation = if dry then 0 else mix(-0.1, -0.5), TintColor = if dry then Color3.fromRGB(255, 224, 186) else Color3.fromRGB(225, 235, 255) },
		}, time)
	elseif current == "Avalanche" then
		-- снежная пыль лавины: далеко — как лёгкая метель, вплотную — гуще метели (видно примерно на 120–180 studs)
		applyLook({
			lighting = { Brightness = 1.6, OutdoorAmbient = Color3.fromRGB(195, 205, 220) },
			atmo = { Density = 0.56 + 0.26 * avaK, Haze = 2.4 + 5 * avaK, Color = Color3.fromRGB(230, 236, 244), Decay = Color3.fromRGB(205, 214, 228), Glare = 0 },
			cc = { Saturation = -0.2 - 0.2 * avaK, TintColor = Color3.fromRGB(230, 238, 255) },
		}, time)
	else
		applyLook(LOOKS[if lit then "BlizzardLit" else current], time)
	end
	local avaWhite = if current == "Avalanche" then 0.08 + 0.2 * avaK elseif current == "AvalancheWarn" then 0.04 else 0
	snow.Rate = math.max(if current == "Blizzard" then 420 elseif current == "Gale" then 240 elseif current == "Tornado" then 160 elseif current == "DeepFreeze" then 130 else 0, 1500 * wild)
	snow.Size = NumberSequence.new(2.2 + 1.4 * wild)
	TweenService:Create(white, TweenInfo.new(time), {BackgroundTransparency = 1 - math.max(0.65 * wild ^ 1.5, avaWhite),
		BackgroundColor3 = if dry then (if lastNight then Color3.fromRGB(84, 70, 62) else dust) elseif lastNight then Color3.fromRGB(70, 84, 112) else Color3.fromRGB(232, 240, 250)}):Play()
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
	avaK = if ev == "Avalanche" then math.floor(avaStrength() * 8 + 0.5) / 8 else 0
	refresh(if ev == "" then 4 elseif ev == "Avalanche" then 1.5 else 3)
end
info:GetAttributeChangedSignal("Event"):Connect(onEvent)
info:GetAttributeChangedSignal("AvalancheGap"):Connect(function()
	if current ~= "Avalanche" then return end
	local k = math.floor(avaStrength() * 8 + 0.5) / 8
	if k == avaK then return end
	avaK = k
	if wild == 0 then refresh(0.8) end
end)
onEvent()

task.spawn(function()
	while true do
		task.wait(0.5)
		if wild == 0 and current == "Blizzard" and nearLanterns() ~= lit then refresh(1.5) end
		nightLit = nearLanterns()
	end
end)

local shakeT = 0
local avaVis = 0 -- сила белой мглы по краям, плавно
local avaShown = false
local lastCam = workspace.CurrentCamera.CFrame.Position
RunService:BindToRenderStep("WeatherFX", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local cam = workspace.CurrentCamera
	local cpos = cam.CFrame.Position
	local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	-- снег вокруг камеры, с ветром навстречу
	if snow.Rate > 0 then
		snowPart.CFrame = CFrame.new(cpos + Vector3.new(0, 18, 0) + look * 20)
		local wind = info:GetAttribute("Wind") :: Vector3?
		snow.Acceleration = if wind then wind * 7 else -look * 55 + cam.CFrame.RightVector * 20
	end
	-- ленты сияния в небе
	local target = if current == "Aurora" then 1 else 0
	auroraAlpha += (target - auroraAlpha) * math.min(1, dt * 0.8)
	if auroraAlpha > 0.01 then
		local t = os.clock()
		local step = math.ceil(auroraAlpha * 20)
		if step ~= auroraStep then
			auroraStep = step
			local seq = auroraFade(step / 20)
			for _, list in auroraSegs do
				for _, seg in list do seg.beam.Transparency = seq; seg.beam.Enabled = true end
			end
		end
		auroraHost.CFrame = CFrame.new(cpos) -- только позиция: поворот неба мировой
		for k, def in AUR_DEFS do
			local list = auroraSegs[k]
			local ph = def.phase
			local prev: Vector3? = nil
			for i = 0, AUR_SEGS do
				-- точка на изогнутой ленте (в координатах неба)
				local u = i / AUR_SEGS
				local ang = math.rad(def.bearing + (u - 0.5) * def.span)
				local r = def.radius + math.sin(u * 7 + t * 0.22 + ph) * 26 + math.sin(u * 17 - t * 0.31 + ph) * 9
				local p = Vector3.new(math.sin(ang) * r, def.base + math.sin(u * 4 + t * 0.18 + ph) * 10, math.cos(ang) * r)
				if prev then
					local seg = list[i]
					local flat = Vector3.new(p.X - prev.X, 0, p.Z - prev.Z)
					local w = flat.Magnitude
					local tan = if w > 0.01 then flat / w else Vector3.xAxis
					-- луч идёт вверх (ось X крепления), плоскость луча смотрит поперёк ленты (ось Y), ширина — вдоль ленты (ось Z)
					local cf = CFrame.fromMatrix((prev + p) / 2, Vector3.yAxis, Vector3.new(-tan.Z, 0, tan.X), tan)
					local h = def.height * (0.72 + 0.28 * math.sin(seg.u * 11 + t * 0.37 + ph))
					seg.a0.CFrame = cf
					seg.a1.CFrame = cf + Vector3.new(0, h, 0)
					seg.beam.Width0 = w * 1.12; seg.beam.Width1 = w * 1.12
					local shimmer = 0.6 + 0.28 * math.sin(seg.u * 13 - t * 0.9 + ph) + 0.12 * math.sin(seg.u * 37 + t * 2.3)
					seg.beam.Brightness = auroraAlpha * seg.edge * math.max(0.12, shimmer) * 2.6
				end
				prev = p
			end
		end
	elseif auroraStep ~= 0 then
		auroraStep = 0
		for _, list in auroraSegs do
			for _, seg in list do seg.beam.Enabled = false end
		end
	end
	-- лавина: снежная пыль сзади и белая мгла по краям экрана — тем гуще, чем ближе волна
	local avaTarget, dustRate = 0, 0
	if current == "AvalancheWarn" then
		avaTarget, dustRate = 0.2, 120
	elseif current == "Avalanche" then
		local k = avaStrength()
		avaTarget, dustRate = 0.4 + 0.6 * k, 300 + 900 * k
	end
	avaVis += (avaTarget - avaVis) * math.min(1, dt * 2)
	if dust.Rate ~= dustRate then dust.Rate = dustRate end
	local camVel = if dt > 0 then (cpos - lastCam) / dt else Vector3.zero
	lastCam = cpos
	if dustRate > 0 then
		-- направление «от волны к камере»; пока волны нет (гул) — по взгляду
		local dir = look
		local w = workspace:FindFirstChild("AvalancheWave")
		local body = w and w:FindFirstChild("Body")
		if body and body:IsA("BasePart") then
			local d = (cpos - body.Position) * Vector3.new(1, 0, 1)
			if d.Magnitude > 1 then dir = d.Unit end
		end
		-- скорость пыли = скорость камеры + запас, чтобы пыль обгоняла сани на любой скорости
		local along = math.clamp(camVel:Dot(dir), 0, 200)
		dust.Speed = NumberRange.new(along + 35, along + 95)
		local from = cpos - dir * 30 + Vector3.new(0, 5, 0)
		dustPart.CFrame = CFrame.lookAt(from, from + dir)
	end
	if avaVis > 0.01 then
		local a = math.min(0.9, avaVis * (0.85 + 0.3 * math.noise(os.clock() * 0.9, 7.3))) -- порывы
		local col = if lastNight then Color3.fromRGB(70, 84, 112) else Color3.fromRGB(232, 240, 250)
		for _, e in avaEdges do
			e.frame.BackgroundTransparency = 1 - a * e.mul
			e.frame.BackgroundColor3 = col
		end
		avaShown = true
	elseif avaShown then
		avaShown = false
		for _, e in avaEdges do e.frame.BackgroundTransparency = 1 end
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
