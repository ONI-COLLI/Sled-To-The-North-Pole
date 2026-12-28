--!strict
-- Расстановка готовых моделей из ServerStorage.Models (трасса, лагеря, старт, финиш).
-- Модели только для вида: без столкновений. Столкновения остаются на старых простых деталях,
-- которые генератор делает невидимыми (Dress.hide). Если модели нет, остаётся старый вид.
local ServerStorage = game:GetService("ServerStorage")

local Festive = require(script.Parent.Festive)

local Dress = {}

-- пропавшие наборы (Base, Supply) сервер сам загружает из ассетов, прежде чем кто-то возьмёт модель
require(script.Parent.ModelSets).ensure()

-- высота моделей в studs (для подгонки масштаба)
Dress.H = { PineS = 15, PineM = 22, PineL = 30, SpruceA = 40, SpruceB = 46, SpruceC = 34, PillarA = 32, PillarB = 44, PillarC = 24, PillarD = 38,
	FirYoungA = 8, FirYoungB = 11, FirMidA = 20, FirMidB = 24, FirMidC = 22, FirTallA = 34, FirTallB = 38, FirTallC = 32, FirGiantA = 52, FirGiantB = 58,
	FirLean = 27, FirBent = 24, FirTwin = 31, FirDead = 29, FirBroken = 12, PineTallA = 44, PineTallB = 36, PineLow = 22,
	BirchA = 30, BirchB = 23, OakBare = 26, Larch = 34, BareTree = 18,
	CharTreeA = 30, CharTreeB = 24, CharTreeC = 34, XmasTree = 24, CottonTree = 24, CandyCane = 22, Lollipop = 18,
	MushA = 26, MushC = 12, BlockTower = 13, Nutcracker = 19 } :: {[string]: number}

local index: {[string]: Model} = {}
local function find(name: string): Model?
	local m = index[name]
	if m then return m end
	local root = ServerStorage:FindFirstChild("Models")
	if not root then return nil end
	for _, f in root:GetChildren() do
		local x = f:FindFirstChild(name)
		if x and x:IsA("Model") then index[name] = x return x end
	end
	return nil
end

-- поставить модель: точка опоры в cf. solid — нужно столкновение. Форма берётся у самой модели: метка Mesh — по сетке,
-- детали Solid внутри — стены по поверхности. Если у модели нет ни того ни другого, solid — доля габарита для одной коробки,
-- а при solid < 0 модель остаётся без столкновения (его даст старая деталь). Точная форма помечена Exact
function Dress.put(name: string, cf: CFrame, parent: Instance, scale: number?, solid: number?): Model?
	local src = find(name)
	if not src then return nil end
	local m = src:Clone()
	local mesh = src:GetAttribute("Mesh") == true
	local exact = solid ~= nil and (mesh or src:FindFirstChild("Solid", true) ~= nil)
	for _, d in m:GetDescendants() do
		if not d:IsA("BasePart") then continue end
		local box = d.Name == "Solid"
		if box and not exact then d:Destroy() continue end
		local hit = exact and (box or mesh)
		d.Anchored = true; d.CanCollide = hit; d.CanQuery = hit; d.CanTouch = false
	end
	if scale and math.abs(scale - 1) > 0.01 then m:ScaleTo(scale) end
	m:PivotTo(cf)
	if exact then
		m:SetAttribute("Exact", true)
	elseif solid and solid > 0 then
		local bcf, size = m:GetBoundingBox()
		local p = Instance.new("Part"); p.Name = "Solid"; p.Anchored = true; p.Transparency = 1; p.CastShadow = false
		p.Size = Vector3.new(size.X * solid, size.Y, size.Z * solid); p.CFrame = bcf; p.Parent = m
	end
	m.Parent = parent
	return m
end

-- модель, растянутая по осям (края дороги, мостики): size — множители, tint — оттенок рисованной картинки
function Dress.fit(name: string, cf: CFrame, parent: Instance, size: Vector3, tint: Color3?): Model?
	local src = find(name)
	if not src then return nil end
	local m = src:Clone()
	local base = src:GetPivot()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = base:ToObjectSpace(d.CFrame)
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
			d.Size *= size
			d.CFrame = cf * CFrame.new(rel.Position * size) * rel.Rotation
		elseif tint and d:IsA("SurfaceAppearance") then
			d.Color = tint
		end
	end
	m.WorldPivot = cf
	m.Parent = parent
	return m
end

-- исходная модель (не менять, только клонировать)
function Dress.source(name: string): Model? return find(name) end

-- место, в которое можно войти: столкновения остаются такими, как настроены у модели в Models.Places
function Dress.place(name: string, cf: CFrame, parent: Instance): Model?
	local src = find(name)
	if not src then return nil end
	local m = src:Clone()
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- спрятать старые детали (сама деталь и её прямые дети-детали; names — только с этими именами)
function Dress.hide(inst: Instance, names: {string}?)
	if inst:IsA("BasePart") then inst.Transparency = 1; inst.CastShadow = false end
	for _, d in inst:GetChildren() do
		if d:IsA("BasePart") and (not names or table.find(names, d.Name)) then d.Transparency = 1; d.CastShadow = false end
	end
end

-- у модели своя точная форма: старые детали остаются для скриптов, но больше не держат
function Dress.swap(k: Model?, inst: Instance, names: {string}?)
	if not k or not k:GetAttribute("Exact") then return end
	if inst:IsA("BasePart") then inst.CanCollide = false end
	for _, d in inst:GetChildren() do
		if d:IsA("BasePart") and (not names or table.find(names, d.Name)) then d.CanCollide = false end
	end
end

-- удалить старые детали, если столкновение не нужно
function Dress.strip(inst: Instance)
	for _, d in inst:GetChildren() do
		if d:IsA("BasePart") then d:Destroy() end
	end
end

-- детали вложенных моделей становятся прямыми детьми (завал разлетается целиком)
function Dress.flatten(m: Model)
	for _, ch in m:GetChildren() do
		if ch:IsA("Model") then
			for _, d in ch:GetChildren() do d.Parent = m end
			ch:Destroy()
		end
	end
end

function Dress.text(board: BasePart, text: string, color: Color3, face: Enum.NormalId)
	local sg = Instance.new("SurfaceGui"); sg.Face = face; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = math.min(24, 120 / math.max(board.Size.Y, 1)); sg.LightInfluence = 0; sg.Parent = board
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Enum.Font.FredokaOne
	t.TextScaled = true; t.TextColor3 = color; t.Text = text; t.Parent = sg
end

local LEFT = CFrame.Angles(0, math.pi / 2, 0)   -- перёд модели смотрит в -X
local BACK = CFrame.Angles(0, math.pi, 0)

local function lamp(cf: CFrame, parent: Instance)
	local m = Dress.put("LampPost", cf, parent)
	local w = m and m:FindFirstChild("Window")
	if w then
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 190, 100); l.Range = 26; l.Brightness = 1.6; l.Parent = w
	end
end

-- лагерь: c — центр лагеря на поверхности, вперёд -Z. Палатка, поленница, фонари по краям
function Dress.campExtras(c: CFrame, parent: Instance)
	Dress.put("Tent", c * CFrame.new(68, 0, 12) * BACK, parent, 1, -1)
	Dress.put("Woodpile", c * CFrame.new(64, 0, -26) * LEFT, parent, 1, -1)
	lamp(c * CFrame.new(-48, 0, 15) * BACK, parent)
	lamp(c * CFrame.new(50, 0, 44), parent)
	Festive.tree(c * CFrame.new(-38, 0, -14) * BACK, parent, 17) -- только в праздник; лицом к тем, кто въезжает
end

return Dress
