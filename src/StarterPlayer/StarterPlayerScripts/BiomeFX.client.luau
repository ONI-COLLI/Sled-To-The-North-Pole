--!strict
-- Что летает в воздухе местности: пепел и искры у вулкана, ледяная пыль на леднике, гарь в сгоревшем лесу,
-- песок среди костей, разноцветный снег в рождественской долине. В обычном лесу — редкий снег.
-- Частицы живут вокруг камеры; под крышей их нет.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local info = ReplicatedStorage:WaitForChild("RunInfo")
local rgb = Color3.fromRGB

type Air = { rate: number, color: {Color3}, size: number, fall: {number}, life: number, glow: number?, wind: number?, embers: number?, spin: number?, clear: number? }
local AIR: {[string]: Air} = {
	["Pine Forest"] = { rate = 60, color = {rgb(255, 255, 255)}, size = 0.2, fall = {5, 9}, life = 5 },
	["Deep Taiga"] = { rate = 110, color = {rgb(255, 255, 255)}, size = 0.24, fall = {5, 8}, life = 5.5 },
	["Frozen River"] = { rate = 90, color = {rgb(235, 246, 255)}, size = 0.16, fall = {4, 8}, life = 5, wind = 14 },
	["Canyon"] = { rate = 50, color = {rgb(250, 240, 228)}, size = 0.16, fall = {3, 6}, life = 5, wind = 18 },
	["Rocky Pass"] = { rate = 80, color = {rgb(255, 255, 255)}, size = 0.18, fall = {6, 11}, life = 4.5, wind = 10 },
	["Crystal Glacier"] = { rate = 130, color = {rgb(190, 238, 255), rgb(150, 210, 255)}, size = 0.13, fall = {1, 3}, life = 6, glow = 1, spin = 120 },
	["Ash Volcano"] = { rate = 170, color = {rgb(74, 68, 70), rgb(120, 112, 112)}, size = 0.27, fall = {4, 8}, life = 6, spin = 60, embers = 46, clear = 0.15 },
	["Burnt Forest"] = { rate = 90, color = {rgb(66, 62, 62), rgb(168, 164, 162)}, size = 0.22, fall = {3, 6}, life = 6.5, spin = 60, embers = 10, clear = 0.2 },
	["Mammoth Graveyard"] = { rate = 90, color = {rgb(236, 214, 176)}, size = 0.15, fall = {1, 3}, life = 5, wind = 24 },
	["Hot Springs"] = { rate = 26, color = {rgb(255, 255, 255)}, size = 2.6, fall = {-3, -1}, life = 6, wind = 3, spin = 20, clear = 0.93 },
	["Glowcap Forest"] = { rate = 90, color = {rgb(96, 255, 224), rgb(206, 130, 255)}, size = 0.2, fall = {-1.5, 1.5}, life = 7, glow = 1, spin = 40 },
	["Clockwork Works"] = { rate = 90, color = {rgb(240, 240, 244), rgb(120, 112, 108)}, size = 0.2, fall = {4, 7}, life = 5.5, spin = 60, embers = 8 },
	["Christmas Valley"] = { rate = 110, color = {rgb(255, 255, 255), rgb(255, 150, 190), rgb(150, 230, 190), rgb(255, 220, 130)}, size = 0.24, fall = {3, 6}, life = 6.5, glow = 0.4, spin = 40 },
}

local host = Instance.new("Part"); host.Name = "BiomeAir"; host.Size = Vector3.new(110, 1, 110); host.Transparency = 1
host.Anchored = true; host.CanCollide = false; host.CanQuery = false; host.CanTouch = false; host.CastShadow = false
local low = host:Clone(); low.Name = "BiomeEmbers"; low.Size = Vector3.new(100, 1, 100)
local emitters: {ParticleEmitter} = {}
local ember = Instance.new("ParticleEmitter")
ember.Rate = 0; ember.Lifetime = NumberRange.new(2.5, 4.5); ember.Speed = NumberRange.new(5, 11); ember.EmissionDirection = Enum.NormalId.Top
ember.SpreadAngle = Vector2.new(35, 35); ember.LightEmission = 1; ember.LightInfluence = 0; ember.Brightness = 3
ember.Color = ColorSequence.new(rgb(255, 170, 60), rgb(255, 60, 20)); ember.Acceleration = Vector3.new(3, 1, 0)
ember.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0)})
ember.Parent = low
host.Parent = workspace.CurrentCamera; low.Parent = workspace.CurrentCamera

local now: Air? = nil
local function apply()
	now = AIR[(info:GetAttribute("Biome") :: string?) or ""]
	for _, e in emitters do e.Enabled = false; task.delay(8, function() e:Destroy() end) end -- старые хлопья долетают
	table.clear(emitters)
	local a = now
	ember.Rate = a and a.embers or 0
	if not a then return end
	for _, c in a.color do
		local e = Instance.new("ParticleEmitter")
		e.Rate = a.rate / #a.color; e.Color = ColorSequence.new(c); e.Size = NumberSequence.new(a.size, a.size * 0.7)
		e.Lifetime = NumberRange.new(a.life * 0.7, a.life); e.Speed = NumberRange.new(a.fall[1], a.fall[2]); e.EmissionDirection = Enum.NormalId.Bottom
		e.SpreadAngle = Vector2.new(30, 30); e.LightEmission = a.glow or 0; e.LightInfluence = if a.glow then 0.3 else 1
		e.Acceleration = Vector3.new(a.wind or 2, 0, (a.wind or 2) * 0.4)
		if a.spin then e.RotSpeed = NumberRange.new(-a.spin, a.spin) end
		local clear = a.clear or 0.1
		e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, clear), NumberSequenceKeypoint.new(0.8, clear), NumberSequenceKeypoint.new(1, 1)})
		e.Parent = host
		table.insert(emitters, e)
	end
end
info:GetAttributeChangedSignal("Biome"):Connect(apply)
apply()

local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
local roofAt, last = 0, Vector3.zero
RunService.PreRender:Connect(function(dt)
	if not now then return end
	local cam = workspace.CurrentCamera
	local p = cam.CFrame.Position
	-- быстро едем — частицы ставим впереди, чтобы не оставались за спиной
	local v = (p - last) / math.max(dt, 1e-3); last = p
	local lead = if v.Magnitude < 250 then v * Vector3.new(1, 0, 1) * 1.1 else Vector3.zero
	host.CFrame = CFrame.new(p + lead + Vector3.yAxis * 20)
	low.CFrame = CFrame.new(p + lead - Vector3.yAxis * 7)
	if os.clock() > roofAt then
		roofAt = os.clock() + 0.4
		rp.FilterDescendantsInstances = { workspace.Terrain, (game:GetService("Players").LocalPlayer.Character or cam) :: Instance }
		local open = workspace:Raycast(p, Vector3.yAxis * 34, rp) == nil
		for _, e in emitters do e.Enabled = open end
		ember.Enabled = open
	end
end)
