--!strict
-- Снежные реки и чёрная туча (RoadGen). Реки: картинка снега бежит по ленте, по ней катятся комья.
-- Туча: внутри видно на несколько десятков шагов, раз в пару секунд мягкая вспышка на миг открывает дорогу. Фонари на санях помогают.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Sfx = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sfx"))
local FAR = 480

---------------------------------------------------------------- реки
type River = { m: Model, cf: CFrame, speed: number, pts: {Vector3}, at: {number}, len: number, tex: {Texture}, lumps: {Model}, bed: any }
local rivers: {[Model]: River} = {}
local function addRiver(m: Instance)
	if not m:IsA("Model") or rivers[m] then return end
	local pts, at, len = {}, {}, 0
	for a, b in string.gmatch((m:GetAttribute("Path") :: string?) or "", "([%-%d%.]+),([%-%d%.]+)") do
		local p = Vector3.new(0, tonumber(b) :: number, -(tonumber(a) :: number))
		if #pts > 0 then len += (p - pts[#pts]).Magnitude end
		table.insert(pts, p); table.insert(at, len)
	end
	if #pts > 1 then rivers[m] = { m = m, cf = m.WorldPivot, speed = (m:GetAttribute("Speed") :: number?) or 12, pts = pts, at = at, len = len, tex = {}, lumps = {}, bed = nil } end
end
local function dropRiver(m: Instance)
	local r = rivers[m :: Model]
	if r and r.bed then r.bed:stop() end
	rivers[m :: Model] = nil
end
CollectionService:GetInstanceAddedSignal("SnowRiver"):Connect(addRiver)
CollectionService:GetInstanceRemovedSignal("SnowRiver"):Connect(dropRiver)
for _, m in CollectionService:GetTagged("SnowRiver") do addRiver(m) end
local function collect(r: River)
	table.clear(r.tex); table.clear(r.lumps)
	for _, d in r.m:GetChildren() do
		if d.Name == "Lump" and d:IsA("Model") then table.insert(r.lumps, d) end
		local t = if d.Name == "Flow" then d:FindFirstChildOfClass("Texture") else nil
		if t then table.insert(r.tex, t) end
	end
end
local function along(r: River, s: number): (Vector3, Vector3)
	for i = 2, #r.pts do
		if s <= r.at[i] then
			local d = r.pts[i] - r.pts[i - 1]
			return r.pts[i - 1] + d * ((s - r.at[i - 1]) / math.max(r.at[i] - r.at[i - 1], 0.01)), d
		end
	end
	return r.pts[#r.pts], -Vector3.zAxis
end

---------------------------------------------------------------- туча
local clouds: {[BasePart]: ParticleEmitter} = {}
local lights: {[BasePart]: PointLight} = {}
local function addCloud(p: Instance)
	if not p:IsA("BasePart") or clouds[p] then return end
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"; e.Color = ColorSequence.new(Color3.fromRGB(34, 36, 48), Color3.fromRGB(16, 17, 24)); e.LightInfluence = 0.4
	e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Size = NumberSequence.new(24, 38); e.Speed = NumberRange.new(0.5, 2); e.Lifetime = NumberRange.new(6, 9); e.Rate = 7; e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-8, 8)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.12), NumberSequenceKeypoint.new(0.8, 0.12), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = p; e:Emit(24)
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(190, 210, 255); l.Range = 60; l.Brightness = 0; l.Parent = p
	clouds[p] = e; lights[p] = l
end
CollectionService:GetInstanceAddedSignal("BlackCloud"):Connect(addCloud)
CollectionService:GetInstanceRemovedSignal("BlackCloud"):Connect(function(p) clouds[p :: BasePart] = nil; lights[p :: BasePart] = nil end)
for _, p in CollectionService:GetTagged("BlackCloud") do addCloud(p) end

local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
local mine: Atmosphere? = nil
-- комната из шести тёмных стен вокруг камеры: туман закрывает землю, а небо закрывают они
local room = Instance.new("Folder"); room.Name = "CloudRoom"
local SIDE = 300
local WALLS = { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }
for _ = 1, 6 do
	local w = Instance.new("Part"); w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CanTouch = false; w.CastShadow = false
	w.Size = Vector3.new(SIDE * 2 + 4, SIDE * 2 + 4, 2); w.Material = Enum.Material.SmoothPlastic; w.Parent = room
end
local gloom = Instance.new("ColorCorrectionEffect"); gloom.Name = "CloudGloom"; gloom.Enabled = false; gloom.Parent = Lighting
local DARK, FLASH = Color3.fromRGB(40, 43, 58), Color3.fromRGB(104, 116, 150)
local fog0 = { s = Lighting.FogStart, e = Lighting.FogEnd, c = Lighting.FogColor }
local inside = false
local boomed = -1

local function lanterns(): boolean
	local sled = workspace:FindFirstChild("Sled")
	return sled ~= nil and sled:IsA("Model") and sled:GetAttribute("LightRange") ~= nil and (sled:GetPivot().Position - workspace.CurrentCamera.CFrame.Position).Magnitude < 80
end
local function outside()
	if not inside and not mine then return end
	inside = false
	if mine then mine:Destroy(); mine = nil end
	if atmo then atmo.Parent = Lighting end
	room.Parent = nil; gloom.Enabled = false
	Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = fog0.s, fog0.e, fog0.c
end
local function cloud(eye: Vector3, t: number)
	local depth, beat = -1e9, 3
	for p in clouds do
		local d = ((p:GetAttribute("Radius") :: number?) or 60) - (p.Position - eye).Magnitude
		if d > depth then depth = d; beat = (p:GetAttribute("Beat") :: number?) or 3 end
	end
	-- вспышка: быстро загорается, полсекунды видно, мягко гаснет
	local n = math.floor(t / beat)
	local s = t - n * beat
	local glow = if s < 0.12 then s / 0.12 elseif s < 0.6 then 1 elseif s < 1.15 then 1 - (s - 0.6) / 0.55 else 0
	glow = glow * glow * (3 - 2 * glow)
	if depth > -420 then for _, l in lights do l.Brightness = 2.5 * glow end end
	if n ~= boomed then
		boomed = n
		if depth > -120 then Sfx.play("ThunderFar", nil, if depth > 0 then 0.4 else 0.2) end
	end
	if depth < -60 then
		if mine or inside then outside() end
		for _, e in clouds do e.Enabled = depth > -420 end
		return
	end
	if atmo then atmo.Parent = nil end
	if depth < 0 then
		-- подъезжаем: воздух темнеет
		for e in inside and lights or {} do clouds[e]:Emit(24) end -- выехали или вернулись к началу: дым снова стоит
		for _, e in clouds do e.Enabled = true end
		inside = false
		room.Parent = nil; Lighting.FogEnd = fog0.e
		local k = 1 + depth / 60
		local a = mine
		if not a then a = Instance.new("Atmosphere"); (a :: Atmosphere).Name = "CloudAir"; (a :: Atmosphere).Parent = Lighting; mine = a end
		if a and atmo then
			a.Density = atmo.Density + (0.9 - atmo.Density) * k; a.Haze = atmo.Haze + (8 - atmo.Haze) * k; a.Glare = 0; a.Offset = atmo.Offset
			a.Color = atmo.Color:Lerp(DARK, k); a.Decay = atmo.Decay:Lerp(DARK, k)
		end
		gloom.Enabled = true; gloom.Brightness = 0; gloom.Saturation = -0.3 * k
		return
	end
	inside = true
	if mine then mine:Destroy(); mine = nil end
	-- с камерой позади саней видно вперёд столько же, сколько от первого лица
	local me = game:GetService("Players").LocalPlayer.Character
	local back = if me then math.min((me:GetPivot().Position - eye).Magnitude, 45) else 0
	local near = 160 + ((if lanterns() then 78 else 52) + back - 160) * math.clamp(depth / 26, 0, 1)
	local col = DARK:Lerp(FLASH, glow)
	Lighting.FogColor = col; Lighting.FogStart = 4 + 40 * glow; Lighting.FogEnd = near + (260 - near) * glow
	gloom.Enabled = true; gloom.Brightness = 0; gloom.Saturation = -0.3
	room.Parent = workspace.CurrentCamera
	for i, w in room:GetChildren() do
		if w:IsA("BasePart") then
			w.Color = col
			w.CFrame = CFrame.lookAt(eye + WALLS[i] * SIDE, eye, if math.abs(WALLS[i].Y) > 0.5 then Vector3.xAxis else Vector3.yAxis)
		end
	end
	for _, e in clouds do e.Enabled = false; e:Clear() end
end

RunService.PreRender:Connect(function(dt: number)
	local t = workspace:GetServerTimeNow()
	local eye = workspace.CurrentCamera.CFrame.Position
	for m, r in rivers do
		if (r.cf.Position - eye).Magnitude > FAR then
			if r.bed then r.bed:stop(); r.bed = nil end
			continue
		end
		if #r.tex == 0 or #r.lumps == 0 then collect(r) end
		for _, tx in r.tex do tx.OffsetStudsV = (t * r.speed) % 34 end
		for _, b in r.lumps do
			local s = (t * r.speed / r.len + ((b:GetAttribute("At") :: number?) or 0)) % 1
			local p, d = along(r, s * r.len)
			b:PivotTo(r.cf * CFrame.lookAt(p, p + d) * CFrame.new((b:GetAttribute("Side") :: number?) or 0, 0, 0))
		end
		if not r.bed then
			local host = m:FindFirstChild("Flow")
			if host then r.bed = Sfx.bed("WindCold", host, 150); r.bed:set(0.9, 1.5) end
		end
	end
	if next(clouds) then cloud(eye, t) elseif mine or inside then outside() end
end)
