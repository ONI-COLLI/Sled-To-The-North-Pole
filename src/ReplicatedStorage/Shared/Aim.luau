--!strict
-- Что под точкой прицела и не за стеной ли оно. Груз и детали саней выбираются вместе: обводка, подсказка и ЛКМ всегда об одной
-- вещи. Выбирает PropClient раз за кадр, читает Interact. Стену той же Aim.clear проверяет и сервер.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Aim = {}
Aim.target = nil :: Model? -- вещь или деталь, которую возьмёт ЛКМ
Aim.at = Vector3.zero -- место на ней, куда смотрят
Aim.exact = false -- прицел ровно на ней, а не рядом

local RADIUS = 0.6 -- мимо мелкой вещи можно промахнуться на столько studs

---------------------------------------------------------------- стены
-- через это берут как раньше; сани, люди, звери и груз отсеиваются по группе столкновений
local NOT_WALL = { "SledPartLoose", "LootCrate", "ChopTree", "MineRock" }
local function wall(p: BasePart): boolean
	if p.CollisionGroup ~= "Default" or math.max(p.Size.X, p.Size.Y, p.Size.Z) < 4 then return false end
	local a: Instance? = p
	while a and a ~= workspace do
		for _, tag in NOT_WALL do if CollectionService:HasTag(a, tag) then return false end end
		a = a.Parent
	end
	return true
end

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
wallParams.IgnoreWater = true
local function open(from: Vector3, eye: Vector3, skip: {Instance}): boolean
	local list = table.clone(skip)
	for _ = 1, 8 do
		wallParams.FilterDescendantsInstances = list
		local hit = workspace:Raycast(from, eye - from, wallParams)
		if not hit then return true end
		if wall(hit.Instance) then return false end
		table.insert(list, hit.Instance)
	end
	return true
end

-- середина, верх, бока и верхние углы: видно хоть одно место — берут
local SPOTS = { Vector3.zero, Vector3.yAxis, Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis,
	Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, -1) }
-- Луч идёт от вещи к голове, а не наоборот: полка или сугроб, внутри которых лежит вещь, ему не мешают
function Aim.clear(char: Model?, what: Instance): boolean
	local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
	if not char or not head or not head:IsA("BasePart") then return false end
	local cf, size
	if what:IsA("Model") then cf, size = what:GetBoundingBox()
	elseif what:IsA("BasePart") then cf, size = what.CFrame, what.Size
	else return false end
	local skip: {Instance} = { workspace.Terrain, char, what }
	for _, s in CollectionService:GetTagged("Sled") do table.insert(skip, s) end
	local eyes = { head.Position }
	-- на сервере бегущий виден с опозданием: в дверь он уже вошёл, а здесь ещё за стеной
	if RunService:IsServer() then
		local run = head.AssemblyLinearVelocity * 0.25
		if run.Magnitude > 1 then table.insert(eyes, head.Position + run.Unit * math.min(run.Magnitude, 7)) end
	end
	for _, eye in eyes do
		for _, v in SPOTS do
			if open(cf * (v * size * 0.45), eye, skip) then return true end
		end
	end
	return false
end

---------------------------------------------------------------- прицел (только клиент)
local known: {[Model]: { t: number, ok: boolean }} = setmetatable({}, { __mode = "k" }) :: any
local function clearSoon(char: Model?, m: Model): boolean
	local k = known[m]
	if not k or os.clock() - k.t > 0.1 then
		k = { t = os.clock(), ok = Aim.clear(char, m) }
		known[m] = k
	end
	return k.ok
end

-- на сколько луч прошёл мимо коробки детали, на каком расстоянии и какое место к нему ближе
local function miss(p: BasePart, o: Vector3, d: Vector3, far: number): (number, number, Vector3)
	local cf, h = p.CFrame, p.Size / 2
	local at, t = cf.Position, 0
	for _ = 1, 10 do
		t = math.clamp((at - o):Dot(d), 0, far)
		at = cf * cf:PointToObjectSpace(o + d * t):Max(-h):Min(h)
	end
	return (at - (o + d * t)).Magnitude, t, at
end

local lookParams = RaycastParams.new()
lookParams.FilterType = Enum.RaycastFilterType.Include
lookParams.CollisionGroup = "Loose" -- груз на санях в группе Cargo: луч обычной группы его не видит

local last: Model? = nil -- прошлый выбор
type Found = { m: Model, score: number, at: Vector3, exact: boolean }
-- Сначала то, во что луч попал ровно; если ни во что — ближайшее к точке прицела по углу, а не к игроку
-- slack — на сколько можно промахнуться (у пальца больше)
function Aim.pick(ray: Ray, root: BasePart, range: number, slack: number?): Model?
	local radius = slack or RADIUS
	local o, d = ray.Origin, ray.Direction.Unit
	local far = range + (o - root.Position).Magnitude
	Aim.target = nil
	local owner: {[Instance]: Model}, look: {Instance} = {}, {}
	local found: {Found} = {}
	local function near(m: Model): boolean
		local main = m.PrimaryPart
		return main ~= nil and (main.Position - root.Position).Magnitude <= range + 10
	end
	local function add(m: Model, big: boolean)
		local best: Found? = nil
		-- у границы выбор не мигает: прошлой вещи небольшая поблажка
		local function rate(off: number, t: number, at: Vector3)
			local score = off / math.max(t, 1) + t * 1e-4 - (if m == last then 0.01 else 0)
			if not best or score < best.score then best = { m = m, score = score, at = at, exact = off < 0.02 } end
		end
		for _, p in m:GetDescendants() do
			if not p:IsA("BasePart") then continue end
			if p.Transparency < 0.95 then owner[p] = m; table.insert(look, p) end
			if big then continue end
			local v = p.Position - o
			if (v - d * v:Dot(d)).Magnitude > p.Size.Magnitude / 2 + radius then continue end
			local off, t, at = miss(p, o, d, far)
			if off <= radius then rate(off, t, at) end
		end
		if big then
			-- коробка полоза или навеса почти вся пустая: меряем по самой форме
			lookParams.FilterDescendantsInstances = { m }
			local hit = workspace:Spherecast(o, radius, d * far, lookParams)
			if hit then
				local t = (hit.Position - o):Dot(d)
				rate((hit.Position - (o + d * t)).Magnitude, t, hit.Position)
			end
		end
		if best then table.insert(found, best) end
	end
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and not m:GetAttribute("Holder") and near(m) then add(m, false) end
	end
	for _, m in CollectionService:GetTagged("SledPartLoose") do
		if not m:IsA("Model") or not near(m) then continue end
		local take = m:FindFirstChild("TakePrompt", true)
		if take and take:IsA("ProximityPrompt") and take.Enabled then add(m, true) end
	end
	if #look > 0 then
		lookParams.FilterDescendantsInstances = look
		local hit = workspace:Raycast(o, d * far, lookParams)
		local m = hit and owner[hit.Instance]
		if hit and m then table.insert(found, { m = m, score = -1, at = hit.Position, exact = true }) end
	end
	table.sort(found, function(a, b) return a.score < b.score end)
	for _, f in found do
		if (f.at - root.Position).Magnitude <= range and clearSoon(root.Parent :: Model, f.m) then
			Aim.target, Aim.at, Aim.exact, last = f.m, f.at, f.exact, f.m
			return f.m
		end
	end
	last = nil
	return nil
end

return Aim
