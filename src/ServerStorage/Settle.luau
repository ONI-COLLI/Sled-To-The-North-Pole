--!strict
-- Куда положить предмет, чтобы он лежал НА снегу и декорациях, а не под ними.
-- Луч сначала вверх (до потолка, если предмет в доме), потом вниз — первая видимая поверхность сверху:
-- сугроб, ветки, пол, рельеф. Если точку накрывает что-то высокое (ствол, камень, стена) — ищем рядом свободную.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Settle = {}

local UP = 12      -- насколько выше точки ищем поверхность
local COVER = 4    -- поверхность выше точки больше чем на столько — точку что-то накрывает

local function skipList(extra: {Instance}?): {Instance}
	local list: {Instance} = {}
	if extra then for _, x in extra do table.insert(list, x) end end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(list, p.Character) end end
	for _, tag in {"Sled", "SledPartLoose", "Prop"} do
		for _, x in CollectionService:GetTagged(tag) do table.insert(list, x) end
	end
	return list
end

-- первая непрозрачная поверхность по лучу (метки и невидимые коробки пропускаем;
-- коробки с атрибутом Surface — столкновения больших мест, на них лежат полы и столы)
local function cast(from: Vector3, dir: Vector3, skip: {Instance}, terrain: boolean): RaycastResult?
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = false
	local ex = table.clone(skip)
	if not terrain then table.insert(ex, workspace.Terrain) end
	for _ = 1, 10 do
		rp.FilterDescendantsInstances = ex
		local hit = workspace:Raycast(from, dir, rp)
		if not hit then return nil end
		local p = hit.Instance
		if p == workspace.Terrain or (p:IsA("BasePart") and (p.Transparency < 0.9 or p:GetAttribute("Surface"))) then return hit end
		table.insert(ex, p)
	end
	return nil
end

-- верх поверхности над/под точкой pos (или nil, если под ней ничего нет)
local function topAt(pos: Vector3, skip: {Instance}): Vector3?
	local ceil = cast(pos + Vector3.yAxis * 0.3, Vector3.yAxis * UP, skip, false) -- рельеф не потолок
	local top = if ceil then ceil.Position.Y - 0.2 else pos.Y + UP
	local hit = cast(Vector3.new(pos.X, top, pos.Z), Vector3.new(0, pos.Y - top - 12, 0), skip, true)
	return hit and hit.Position
end

-- точка на поверхности рядом с pos; skip — что не считать опорой (сам предмет, метка)
function Settle.spot(pos: Vector3, skip: {Instance}?): Vector3
	local list = skipList(skip)
	local first = topAt(pos, list)
	if first and first.Y - pos.Y <= COVER then return first end
	-- накрыто: ищем ближайшее свободное место кольцами 3, 6, 9 studs
	for r = 3, 9, 3 do
		for k = 0, 7 do
			local a = k * math.pi / 4 + r
			local p = pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local t = topAt(p, list)
			if t and t.Y - pos.Y <= COVER and t.Y - pos.Y >= -6 then return t end
		end
	end
	return first or pos
end

-- высота опоры под предметом размера size: самая высокая из точек под его днищем
function Settle.height(cf: CFrame, size: Vector3, skip: {Instance}?): number
	local list = skipList(skip)
	local y = -math.huge
	for x = -1, 1 do
		for z = -1, 1 do
			local p = cf * Vector3.new(x * size.X * 0.4, 0, z * size.Z * 0.4)
			local t = topAt(p, list)
			if t and t.Y - p.Y <= COVER then y = math.max(y, t.Y) end
		end
	end
	return if y == -math.huge then cf.Position.Y else y
end

return Settle
