--!strict
-- Опасности самой дороги: есть в любой местности (свои опасности местностей — в HazardGen, он же зовёт эти куски).
-- knife — гребень горы: полоса в полторы ширины саней, обрыв с двух сторон; torn — дорога порвана вдоль на полосы, полосы кончаются в разных местах;
-- rivers — через дорогу в пропасть сыплются снежные реки и сносят сани; tilt — полотно накренилось к обрыву, сани сползают;
-- cloud — гребень внутри чёрной тучи: видно недалеко, по краям дороги горят фонари — едут от огня к огню.
-- X.level: 1 — начало пути, 2 — середина, 3 — ближе к полюсу. На самом куске точек возврата нет: упал — начинаешь его сначала.
local ServerStorage = game:GetService("ServerStorage")
local Dress = require(ServerStorage.Dress)
local Relief = require(ServerStorage.Relief)

type X = any
local R: {[string]: (X) -> ()} = {}
local SAFE = { noObst = true }
local BARE = { noObst = true, noDecor = true }
local DEPTH = 130 -- глубина провала под рваной дорогой
local EDGE = require(game:GetService("ReplicatedStorage").Shared.Config).Difficulty.EdgeMin

local function coin(x: X): number return if x.rng:NextNumber() < 0.5 then -1 else 1 end
local function home(x: X): number return if x.relYaw(x.cur) > 0 then -1 else 1 end
local function env(x: X, more: {[string]: any}): any
	local e = table.clone(x.base)
	e.ice = false; e.density = 0; e.thin = true; e.cpTol = 60
	for k, v in more do e[k] = v end
	return e
end
local function by(x: X, list: {any}): any return list[x.level] end
-- ширина с поправкой режима (x.wide): Easy шире, Hard и Endless уже, но не уже EdgeMin. Что и так уже — не трогаем
local function wide(x: X, list: {number}): number
	local w, k = by(x, list), (x :: any).wide or 1
	return if k == 1 then w else math.max(math.min(w, EDGE), w * k)
end
-- точка возврата прямо перед опасным куском, на нём самом их нет
local function enter(x: X) x.cur.sinceCp = 250; x.piece(x.cur, 20, 4, x.base, SAFE); x.cur.sinceCp = -5000 end
local function leave(x: X) x.cur.sinceCp = 250 end

---------------------------------------------------------------- гребень горы
function R.knife(x: X)
	local c, rng = x.cur, x.rng
	local w = x.base.width
	local thin = wide(x, {13, 11.5, 10.5})
	x.straight(c, 50, 4, x.base, SAFE)
	enter(x)
	local e = env(x, { width = thin })
	x.taper(c, 70, w, 26, 4, x.base)
	c.cliff = 9
	x.taper(c, 50, 26, thin, 3, env(x, {}))
	local sign = home(x)
	for _ = 1, by(x, {2, 3, 4}) do
		x.piece(c, rng:NextNumber(30, 44), 3, e, BARE)
		x.turn(c, sign * rng:NextNumber(13, 24), rng:NextNumber(125, 165), 3, e, true)
		sign = -sign
	end
	x.piece(c, 34, 3, e, BARE)
	x.taper(c, 40, thin, 26, 3, env(x, {}))
	c.cliff = nil
	leave(x)
	x.taper(c, 60, 26, w, 4, x.base)
end

---------------------------------------------------------------- рваная дорога
function R.torn(x: X)
	local c, rng = x.cur, x.rng
	local w = x.base.width
	local n = by(x, {2, 3, 3})
	local W = wide(x, {18, 15.5, 13.5})
	-- полоса длиннее двух стыков: в своём ряду она рвётся по-настоящему, прямо не проехать
	local touch, steps, seg = by(x, {95, 72, 64}), by(x, {2, 3, 4}), by(x, {240, 192, 176})
	local CRACK = 0.5
	local pitch = W + CRACK
	local total = n * pitch
	local e = env(x, { width = total })
	x.straight(c, 50, 4, x.base, SAFE)
	enter(x)
	x.taper(c, 60, w, total, 6, x.base)
	x.piece(c, 40, 6, e, BARE) -- с горки видно, где какая полоса кончается

	-- путь: полосы k, каждая держится от a до b; соседние идут рядом touch studs
	local bands: {{lane: number, a: number, b: number}} = {}
	local lane = rng:NextInteger(1, n)
	local a = 0
	for k = 1, steps + 1 do
		table.insert(bands, { lane = lane, a = a, b = a + seg })
		a += seg - touch
		local go = coin(x)
		if lane + go < 1 or lane + go > n then go = -go end
		lane += go
	end
	local L = bands[#bands].b
	-- обманки: у начала и у конца стоят и остальные полосы, но обрываются
	for l = 1, n do
		if l ~= bands[1].lane then
			local room = L
			for _, b in bands do if b.lane == l then room = math.min(room, b.a) end end
			local len = math.min(rng:NextNumber(36, 78), room - 34)
			if len > 12 then table.insert(bands, { lane = l, a = 0, b = len }) end
		end
		if l ~= bands[steps + 1].lane then
			local from = 0
			for _, b in bands do if b.lane == l then from = math.max(from, b.b) end end
			local len = math.min(rng:NextNumber(24, 60), L - from - 34)
			if len > 12 then table.insert(bands, { lane = l, a = L - len, b = L }) end
		end
	end

	local rows = math.ceil(L / 38)
	local step = L / rows
	local walls: {{cf: CFrame, w: number}} = {}
	for r = 1, rows do
		local z0, z1 = (r - 1) * step, r * step
		local cf = x.piece(c, step, 3, e, { gap = DEPTH, noObst = true, noDecor = true })
		for _, b in bands do
			local p, q = math.max(b.a, z0), math.min(b.b, z1)
			if q - p < 0.5 then continue end
			local lx = (b.lane - (n + 1) / 2) * pitch
			-- соседние куски одной полосы заходят друг на друга, у краёв провала полоса уходит под дорогу
			local back = if b.a < z0 - 0.1 or b.a == 0 then 5 else 0
			local ahead = if b.b > z1 + 0.1 or b.b == L then 5 else 0
			local len = q - p + back + ahead
			local mid = (p - back + q + ahead) / 2 - z0 - step / 2
			local at = cf * CFrame.new(lx, 0, -mid)
			local deck = x.part({ Name = "Road", Size = Vector3.new(W, 4, len), CFrame = at * CFrame.new(0, -2 - (if b.a == 0 and r == 1 then 0.06 else 0), 0), Color = x.color, Material = x.mat }, x.Road)
			local tx = Instance.new("Texture")
			tx.Texture = x.tex; tx.Color3 = x.texColor; tx.Face = Enum.NormalId.Top
			tx.StudsPerTileU = total; tx.StudsPerTileV = 48; tx.OffsetStudsU = (b.lane - 1) * pitch; tx.OffsetStudsV = p % 48
			tx.Parent = deck
			if b.a > 0 and b.a >= z0 then x.brink(cf * CFrame.new(lx, 0, step / 2 - (b.a - z0)) * CFrame.Angles(0, math.pi, 0), W, false) end
			if b.b < L and b.b <= z1 then x.brink(cf * CFrame.new(lx, 0, step / 2 - (b.b - z0)), W, false) end
			local m = math.max(1, math.round((q - p) / 9))
			for k = 1, m do table.insert(walls, { cf = cf * CFrame.new(lx, 0, step / 2 - (p + (q - p) * (k - 0.5) / m - z0)), w = (q - p) / m }) end
		end
		task.wait()
	end
	-- под полосами каменные стены: дорога порвалась вместе с горой
	table.insert(x.after, function()
		local T = workspace.Terrain
		for i, v in walls do
			local at = v.cf.Position
			local flat = x.flatCF(at, math.atan2(-v.cf.LookVector.X, -v.cf.LookVector.Z))
			for _, s in { { -5, 34, W - 6 }, { -32, 48, W - 2 }, { -72, 68, W + 5 } } do
				local j = 2.4 * math.noise(at.X / 11, at.Z / 11, s[1])
				T:FillBlock(flat * CFrame.new(j, s[1] - s[2] / 2, 0), Vector3.new(s[3] + 2 * j, s[2], v.w + 3), x.steep)
			end
			for _, k in { -W / 2 - 8, 0, W / 2 + 8 } do Relief.raise((flat * CFrame.new(k, 0, -v.w / 2 - 2)).Position, at.Y + 2); Relief.raise((flat * CFrame.new(k, 0, v.w / 2 + 2)).Position, at.Y + 2) end
			if i % 12 == 0 then task.wait() end
		end
	end)
	leave(x)
	x.piece(c, 34, 4, e, BARE)
	x.taper(c, 60, total, w, 4, x.base)
end

---------------------------------------------------------------- снежные реки
local function snowColor(x: X): Color3
	if x.rocky then return Color3.fromRGB(70, 56, 64) end
	if x.biome == "Candy" then return Color3.fromRGB(255, 214, 232) end
	if x.biome == "Burnt" then return Color3.fromRGB(128, 122, 122) end
	if x.biome == "Bones" then return Color3.fromRGB(236, 220, 188) end
	return Color3.fromRGB(250, 253, 255)
end
-- поток: лента по земле сверху через дорогу и вниз. Path — ломаная поперёк дороги (вбок, вверх), по ней RoadFlow.client гонит комья
local function river(x: X, cf: CFrame, w: number, len: number, side: number, speed: number)
	local tint = snowColor(x)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { workspace.Terrain }
	local F = CFrame.lookAt(cf.Position, cf.Position + cf.RightVector * side, cf.UpVector) -- вперёд — куда течёт
	local pts: {Vector3} = {}
	local last = 0
	for i = 9, 1, -1 do
		local d = -w / 2 - i * 4
		local hit = workspace:Raycast(F * Vector3.new(0, 130, -d), Vector3.yAxis * -190, rp)
		local y = if hit then F:PointToObjectSpace(hit.Position).Y + 0.7 else last
		if y > -6 and y < 100 then table.insert(pts, Vector3.new(0, y, -d)) end
		last = y
	end
	table.insert(pts, Vector3.new(0, 0.3, w / 2)); table.insert(pts, Vector3.new(0, 0.3, -w / 2 - 0.5))
	for i = 1, 6 do
		local d = w / 2 + 1 + i * 4
		local hit = workspace:Raycast(F * Vector3.new(0, 6, -d), Vector3.yAxis * -170, rp)
		local y = if hit then F:PointToObjectSpace(hit.Position).Y + 0.9 else -120
		table.insert(pts, Vector3.new(0, math.min(y, -4 * i), -d))
		if y < -110 then break end
	end
	local m = Instance.new("Model"); m.Name = "SnowRiver"; m.WorldPivot = F
	local path = {}
	for i, p in pts do
		table.insert(path, string.format("%.1f,%.1f", -p.Z, p.Y))
		local q = pts[i + 1]
		if not q then break end
		local v = q - p
		local n = v:Cross(Vector3.xAxis).Unit
		if n.Y < 0 then n = -n end
		local at = CFrame.fromMatrix((p + q) / 2, n:Cross(-v.Unit).Unit, n)
		local onRoad = p.Z == w / 2
		local slab = x.part({ Name = "Flow", Size = Vector3.new(len * (if onRoad then 1 else 1 + 0.1 * math.noise(i * 3.7, cf.X / 9)), 1.6, v.Magnitude + 1.4), CFrame = F * at * CFrame.new(0, -0.8, 0), Color = tint, Material = Enum.Material.Snow,
			CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }, m)
		local tx = Instance.new("Texture"); tx.Texture = "rbxassetid://74418933495348"; tx.Face = Enum.NormalId.Top; tx.Color3 = if x.rocky then Color3.fromRGB(150, 84, 62) elseif x.biome == "Burnt" or x.biome == "Bones" then tint else tint:Lerp(Color3.new(0.72, 0.8, 0.92), 0.35)
		tx.StudsPerTileU = 17; tx.StudsPerTileV = 34; tx.Parent = slab
		local s = Instance.new("ParticleEmitter"); s.Name = "Puff"
		s.Texture = "rbxasset://textures/particles/smoke_main.dds"; s.Color = ColorSequence.new(tint); s.LightEmission = 0.1
		s.EmissionDirection = Enum.NormalId.Front; s.SpreadAngle = Vector2.new(18, 18); s.Rotation = NumberRange.new(0, 360); s.RotSpeed = NumberRange.new(-50, 50)
		local down = p.Z < -w / 2
		s.Size = if down then NumberSequence.new(3, 9) elseif onRoad then NumberSequence.new(0.8, 2.6) else NumberSequence.new(1.6, 5)
		s.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(0.2, if onRoad then 0.55 else 0.35), NumberSequenceKeypoint.new(1, 1) })
		s.Speed = NumberRange.new(speed, speed * (if down then 2.6 else 1.6)); s.Lifetime = NumberRange.new(0.8, 1.6)
		s.Rate = if down then 14 elseif onRoad then 30 else 9
		s.Parent = slab
	end
	for i = 1, 6 do
		-- в жарких местах вместо снега сыплется пепел и песок с камнями
		local stones = x.rocky or x.biome == "Burnt" or x.biome == "Bones"
		local b = Dress.put(if stones then "RockChunk" else ({ "DriftA", "DriftB", "DriftC" })[(i - 1) % 3 + 1], F, m, if stones then x.rng:NextNumber(0.25, 0.45) else x.rng:NextNumber(0.35, 0.6))
		if not b then continue end
		b.Name = "Lump"; b:SetAttribute("Side", x.rng:NextNumber(-0.42, 0.42) * len); b:SetAttribute("At", (i - 1) / 6 + x.rng:NextNumber(0, 0.08))
		if not stones then for _, d in b:GetDescendants() do if d:IsA("BasePart") then d.Color = tint end end end
	end
	m:SetAttribute("Path", table.concat(path, ";")); m:SetAttribute("Speed", speed)
	m.Parent = x.Obst
	x.tag(m, "SnowRiver")
end
function R.rivers(x: X)
	local c, rng = x.cur, x.rng
	local w = x.base.width
	local W, len, speed = wide(x, {42, 37, 31}), by(x, {28, 33, 40}), by(x, {11, 13, 14})
	x.straight(c, 50, 4, x.base, SAFE)
	enter(x)
	local e = env(x, { width = W })
	x.taper(c, 60, w, W, 4, x.base)
	local side = coin(x)
	c.cliff = 6 * side
	x.piece(c, 46, 4, e, BARE)
	for k = 1, by(x, {2, 3, 4}) do
		local cf = x.piece(c, len, 4, e, BARE)
		local road = c.road
		if road then
			local flow = cf.RightVector * side * speed
			road:SetAttribute("Flow", flow); road.AssemblyLinearVelocity = flow -- пеших и вещи несёт само полотно
		end
		table.insert(x.after, function() river(x, cf, W, len, side, speed) end)
		x.piece(c, rng:NextNumber(62, 80), 4, e, BARE)
	end
	c.cliff = nil
	leave(x)
	x.taper(c, 60, W, w, 4, x.base)
end

---------------------------------------------------------------- косая дорога
function R.tilt(x: X)
	local c, rng = x.cur, x.rng
	local w = x.base.width
	local W, ang = wide(x, {33, 29, 26}), math.rad(by(x, {8, 10, 11.5}))
	x.straight(c, 50, 4, x.base, SAFE)
	enter(x)
	local e = env(x, { width = W })
	x.taper(c, 60, w, W, 4, x.base)
	local side = coin(x)
	for k = 1, by(x, {1, 2, 2}) do
		c.cliff = 6 * side -- внизу пропасть, вверху скала
		local bank = -side * math.sin(ang)
		local turnBy = home(x) * rng:NextNumber(10, 20)
		local n = 24
		for i = 1, n do
			-- наклон растёт и уходит плавно
			local want = if i > n - 9 then 0 else bank
			c.yaw += math.rad(turnBy / n)
			x.piece(c, 9, 4, e, { noObst = true, noDecor = true, bank = want })
			if math.abs(c.planeUp.X * c.planeUp.X + c.planeUp.Z * c.planeUp.Z) > 0.006 and c.road then c.road:SetAttribute("Surface", "Tilt") end
		end
		task.wait()
		x.piece(c, 40, 4, e, BARE)
		side = -side
	end
	c.cliff = nil
	leave(x)
	x.taper(c, 60, W, w, 4, x.base)
end

---------------------------------------------------------------- чёрная туча
function R.cloud(x: X)
	local c, rng = x.cur, x.rng
	local w = x.base.width
	local W = wide(x, {38, 33, 28})
	x.straight(c, 70, 4, x.base, SAFE)
	enter(x)
	x.taper(c, 60, w, W, 4, x.base)
	local e = env(x, { width = W })
	c.cliff = 9
	local function puff()
		local z = x.part({ Name = "BlackCloud", Size = Vector3.new(96, 52, 50), CFrame = x.flatCF(c.P + Vector3.yAxis * 14, c.yaw), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }, x.Obst)
		z:SetAttribute("Radius", 66); z:SetAttribute("Beat", by(x, {5, 6, 7.5})); z:SetAttribute("See", by(x, {92, 80, 70}))
		x.tag(z, "BlackCloud")
	end
	local from = #x.Road:GetChildren() + 1
	x.piece(c, 40, 3, e, BARE)
	local sign = home(x)
	for _ = 1, by(x, {2, 3, 4}) do
		puff()
		x.piece(c, rng:NextNumber(40, 60), 3, e, BARE)
		puff()
		x.turn(c, sign * rng:NextNumber(28, 44), rng:NextNumber(105, 140), 3, e, true)
		sign = -sign
	end
	puff()
	x.piece(c, 46, 3, e, BARE)
	-- фонари парами по краям: их огонь виден сквозь тучу дальше самой дороги (RoadFlow)
	local gap = by(x, {30, 36, 44})
	local built, last = x.Road:GetChildren(), nil :: Vector3?
	for i = from, #built do
		local d = built[i]
		if not d:IsA("BasePart") or d.Name ~= "Road" or (last and (d.Position - last).Magnitude < gap) then continue end
		last = d.Position
		for _, side in { -1, 1 } do
			local cf = d.CFrame * CFrame.new(side * (d.Size.X / 2 - 1.4), d.Size.Y / 2 - 0.1, 0)
			Dress.put("LampPost", cf * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), x.Obst, 0.62)
			x.tag(x.part({ Name = "CloudLamp", Size = Vector3.one, CFrame = cf * CFrame.new(-side * 1.2, 4.8, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }, x.Obst), "CloudLamp")
		end
	end
	c.cliff = nil
	leave(x)
	x.taper(c, 60, W, w, 4, x.base)
end

return R
