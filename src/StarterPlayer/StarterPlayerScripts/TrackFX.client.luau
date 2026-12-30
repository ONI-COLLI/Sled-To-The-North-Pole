--!strict
-- Гусеницы саней: зацепы ленты бегут по кругу со скоростью саней (в повороте внешняя сторона быстрее), у погнутой гусеницы — по погнутой ленте.
-- Зацепы модели (меш ClassicMetal) у себя прячем и рисуем вместо них отдельные. Форма ленты — part_tracks из blender/hq_sled_parts.py,
-- изгиб — deformer("PartTracks") из blender/bent_parts.py.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local COUNT, FAR = 26, 320 -- зацепов на стороне; дальше FAR от камеры не считаем
local SIDE, FRONT, REAR, Y, R = 3.75, -8.6, 11, -0.65, 0.985 -- ось ленты, центры звёздочки и ленивца, радиус по середине зацепа
local RUN, ARC = REAR - FRONT, math.pi * R
local LOOP = 2 * (RUN + ARC)
local STEPS = 180

-- вмятины: где, куда, радиус, глубина (координаты Blender: вбок, вдоль, вверх)
local DENTS: {{any}} = {
	{ Vector3.new(-3.3241, -4.7586, 1.99), Vector3.new(0.2233, -0.3057, -0.9256), 1.7767, 0.8393 },
	{ Vector3.new(0.1024, -9.5531, -0.0349), Vector3.new(-0.0631, 0.9877, -0.1427), 2.3752, 0.7167 },
	{ Vector3.new(3.2298, -5.8929, 1.99), Vector3.new(-0.2469, 0.2642, -0.9323), 2.5402, 0.8863 },
	{ Vector3.new(-4.43, -1.2513, 1.5665), Vector3.new(0.9847, 0.1743, -0.0018), 2.0352, 0.9108 },
}
local function bent(v: Vector3): Vector3
	local p = Vector3.new(-v.X, v.Z, v.Y + 1.6)
	local q = p
	local t = (p.Y - 1.2) / 10.7531
	for _, d in DENTS do
		local k = (p - d[1]).Magnitude / d[3]
		if k < 1 then q += d[2] * d[4] * (1 - k * k) ^ 2 end
	end
	local x, z = q.X - 0.9 * t * t, q.Z + 0.10376
	if t > 0 then z -= 0.6 * t ^ 1.6 end
	local a = -0.2515 * t + 0.1282
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(-(x * c - z * s), x * s + z * c - 0.10376 - 1.6, q.Y)
end
-- точка ленты: s — путь от низа звёздочки. Низ едет назад, верх вперёд
local function flat(s: number): (number, number, number, number) -- z, y и направление наружу
	if s < RUN then return FRONT + s, Y - R, 0, -1 end
	s -= RUN
	if s < ARC then local a = s / R; return REAR + math.sin(a) * R, Y - math.cos(a) * R, math.sin(a), -math.cos(a) end
	s -= ARC
	if s < RUN then return REAR - s, Y + R, 0, 1 end
	local a = (s - RUN) / R
	return FRONT - math.sin(a) * R, Y + math.cos(a) * R, -math.sin(a), math.cos(a)
end
-- готовые места по кругу: [погнута][сторона][шаг]
local ways: {[string]: {CFrame}} = {}
local function way(x: number, isBent: boolean): {CFrame}
	local key = (if isBent then "b" else "f") .. x
	local list = ways[key]
	if list then return list end
	list = table.create(STEPS)
	for i = 0, STEPS - 1 do
		local z, y, oz, oy = flat(LOOP * i / STEPS)
		local p, up, right = Vector3.new(x, y, z), Vector3.new(0, oy, oz), Vector3.xAxis
		if isBent then
			local q = bent(p)
			up = (bent(p + up * 0.1) - q).Unit
			right = (bent(p + right * 0.3) - bent(p - right * 0.3)).Unit
			p = q
		end
		list[i + 1] = CFrame.fromMatrix(p, right, (up - right * up:Dot(right)).Unit)
	end
	ways[key] = list
	return list
end

local box: Folder? = nil
local cleats: {BasePart} = {}
local function cleat(i: number): BasePart
	local p = cleats[i]
	if p and p.Parent then return p end
	if not box or not box.Parent then box = Instance.new("Folder"); (box :: Folder).Name = "TrackCleats"; (box :: Folder).Parent = workspace end
	local n = Instance.new("Part"); n.Name = "Cleat"; n.Size = Vector3.new(1.3, 0.17, 0.3); n.Material = Enum.Material.SmoothPlastic
	n.Anchored = true; n.CanCollide = false; n.CanQuery = false; n.CanTouch = false; n.CastShadow = false
	n.Parent = box
	cleats[i] = n
	return n
end

local gone: {[number]: number} = { [SIDE] = 0, [-SIDE] = 0 } -- сколько проехала каждая сторона
local hid: {[BasePart]: boolean} = {}
local parts: {BasePart}, spots: {CFrame} = {}, {}
local shown = 0
local AWAY = CFrame.new(0, -5000, 0)

local function track(sled: Model, base: BasePart, m: Instance?, dt: number, n: number): number
	local metal = m and m:FindFirstChild("ClassicMetal")
	if not metal or not metal:IsA("BasePart") then return n end
	local folder = (m :: Instance):FindFirstChild("Bent")
	local other = folder and folder:FindFirstChild("ClassicMetal")
	local isBent = (m :: Instance):GetAttribute("Bent") == true and other ~= nil and other:IsA("BasePart")
	local seen = (if isBent then other else metal) :: BasePart
	hid[metal] = true; metal.LocalTransparencyModifier = 1
	if other and other:IsA("BasePart") then hid[other] = true; other.LocalTransparencyModifier = 1 end
	if seen.Transparency > 0.9 then return n end
	local x0 = base.CFrame:PointToObjectSpace(metal.Position).X
	local v = -base.CFrame:VectorToObjectSpace(base.AssemblyLinearVelocity).Z
	local w = base.CFrame:VectorToObjectSpace(base.AssemblyAngularVelocity).Y
	for _, x in if math.abs(x0) < 1 then { SIDE, -SIDE } elseif x0 > 0 then { SIDE } else { -SIDE } do
		local step = (v + w * x) * dt
		-- за кадр не больше 0,4 шага между зацепами: иначе глазу кажется, что лента едет назад. NaN сюда не попадёт
		if math.abs(step) < 60 then gone[x] = (gone[x] + math.clamp(step, -0.4 * LOOP / COUNT, 0.4 * LOOP / COUNT)) % LOOP end
		local list = way(x, isBent)
		for i = 0, COUNT - 1 do
			local s = (gone[x] / LOOP + i / COUNT) % 1 * STEPS
			local k = math.floor(s)
			n += 1
			local p = cleat(n)
			if p.Color ~= seen.Color then p.Color = seen.Color end
			parts[n] = p
			spots[n] = base.CFrame * list[k % STEPS + 1]:Lerp(list[(k + 1) % STEPS + 1], s - k)
		end
	end
	return n
end

RunService.PreRender:Connect(function(dt: number)
	local sled = workspace:FindFirstChild("Sled")
	local base = sled and sled:IsA("Model") and sled.PrimaryPart
	local n = 0
	local cam = workspace.CurrentCamera
	if sled and base and cam and player:GetAttribute("SceneCam") ~= "cut" and (cam.CFrame.Position - base.Position).Magnitude < FAR then
		if sled:GetAttribute("Slot_Runners") == "Tracks" then n = track(sled :: Model, base, sled:FindFirstChild("Part_Runners"), dt, n) end
		if sled:GetAttribute("HalfId_Runners") == "Tracks" then n = track(sled :: Model, base, sled:FindFirstChild("Half_Runners"), dt, n) end
	end
	if n == 0 and shown == 0 then return end
	for i = n + 1, math.max(shown, n) do parts[i] = cleat(i); spots[i] = AWAY end
	workspace:BulkMoveTo(parts, spots, Enum.BulkMoveMode.FireCFrameChanged)
	for i = #parts, n + 1, -1 do parts[i] = nil; spots[i] = nil end
	shown = n
	if n == 0 then
		for p in hid do p.LocalTransparencyModifier = 0 end
		table.clear(hid)
	end
end)
