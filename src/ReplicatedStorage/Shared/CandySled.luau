--!strict
-- Детали конфетной долины: общий счёт для сервера (CandySledService) и клиентов (SledController, CandySledFX).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local W = require(script.Parent.Config).CandyParts.Wheels

local CandySled = {}

CandySled.PIVOT = Vector3.new(0, 3.4, 16.35) -- на чём поворачивается турель, в осях Base

---------------------------------------------------------------- колёса-пончики
type Block = { m: Model, cf: CFrame, size: Vector3 }
local blocks: {Block} = {}
local listedAt = -99
local off: {[Model]: { parts: {BasePart}, at: number }} = {}

-- камни и завалы рядом с санями; список обновляем раз в полсекунды
local function refresh(pos: Vector3)
	if os.clock() - listedAt < 0.5 then return end
	listedAt = os.clock()
	table.clear(blocks)
	for _, tag in { "MineRock", "Barrier" } do
		for _, m in CollectionService:GetTagged(tag) do
			if m:IsA("Model") and m:IsDescendantOf(workspace) and (m:GetPivot().Position - pos).Magnitude < 160 then
				local cf, size = m:GetBoundingBox()
				table.insert(blocks, { m = m, cf = cf, size = size })
			end
		end
	end
	for m, o in off do
		if os.clock() - o.at > 1.5 and (not m.Parent or (m:GetPivot().Position - pos).Magnitude > 45) then
			for _, d in o.parts do if d.Parent then d.CanCollide = true end end
			off[m] = nil
		end
	end
end

-- низкие препятствия перед санями становятся проезжими (только у водителя: физику саней считает он).
-- Возвращает, на сколько подпрыгнуть, чтобы пройти верхом
function CandySled.roll(sled: Model): number?
	local base = sled.PrimaryPart
	if not base or base.Anchored then return nil end
	refresh(base.Position)
	local v = base.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if v.Magnitude < W.MinSpeed or v:Dot(base.CFrame.LookVector) < 0 then return nil end
	local ground = base.Position.Y - 1.6
	local nose = base.CFrame * Vector3.new(0, 0, -12)
	local rise: number? = nil
	for _, b in blocks do
		if off[b.m] or not b.m.Parent then continue end
		local top = b.cf.Position.Y + b.size.Y / 2 - ground
		if top < 0.4 or top > W.MaxTop then continue end
		for k = 0, 6 do
			local lp = b.cf:PointToObjectSpace(nose + v * (k * 0.05))
			if math.abs(lp.X) < b.size.X / 2 + 3.4 and math.abs(lp.Z) < b.size.Z / 2 + 3.4 then
				local parts = {}
				for _, d in b.m:GetDescendants() do
					if d:IsA("BasePart") and d.CanCollide then d.CanCollide = false; table.insert(parts, d) end
				end
				off[b.m] = { parts = parts, at = os.clock() }
				rise = math.max(rise or 0, top + 0.8)
				break
			end
		end
	end
	return rise
end

---------------------------------------------------------------- турель
-- зверь — коробка вокруг тела, с запасом grow: у сервера он чуть позади того, что видит стрелок
local WOLF_C, WOLF_H = Vector3.new(0, -0.1, -0.7), Vector3.new(1.3, 2.2, 3.5)
local function beast(origin: Vector3, dir: Vector3, maxDist: number, grow: number): (Model?, number)
	local folder = workspace:FindFirstChild("Wolves")
	local best: Model?, bestD = nil, maxDist
	if not folder then return nil, maxDist end
	for _, w in folder:GetChildren() do
		local body = w:IsA("Model") and w.PrimaryPart
		if not body or w:GetAttribute("Dead") then continue end
		local k = body.Size.Z / 4
		local o = body.CFrame:PointToObjectSpace(origin) - WOLF_C * k
		local d = body.CFrame:VectorToObjectSpace(dir)
		local t0, t1 = 0, bestD
		for _, a in { "X", "Y", "Z" } do
			local oa, da, ha = (o :: any)[a], (d :: any)[a], (WOLF_H :: any)[a] * k * grow
			if math.abs(da) < 1e-6 then
				if math.abs(oa) > ha then t1 = -1 end
			else
				local a0, a1 = (-ha - oa) / da, (ha - oa) / da
				t0 = math.max(t0, math.min(a0, a1)); t1 = math.min(t1, math.max(a0, a1))
			end
		end
		if t0 <= t1 then best, bestD = w :: Model, t0 end
	end
	return best, bestD
end

-- куда попадёт выстрел: сани, люди, вещи и невидимые части не мешают
function CandySled.aim(origin: Vector3, dir: Vector3, range: number, grow: number): (Vector3, Model?)
	local skip: {Instance} = {}
	for _, n in { "Sled", "Wolves" } do local x = workspace:FindFirstChild(n); if x then table.insert(skip, x) end end
	if workspace.CurrentCamera then table.insert(skip, workspace.CurrentCamera) end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local wall = range
	for _ = 1, 6 do
		rp.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(origin, dir * range, rp)
		if not hit then break end
		if hit.Instance:IsA("Terrain") or hit.Instance.Transparency < 0.95 then wall = hit.Distance break end
		table.insert(skip, hit.Instance)
	end
	local w, d = beast(origin, dir, wall, grow)
	return origin + dir * d, w
end

return CandySled
