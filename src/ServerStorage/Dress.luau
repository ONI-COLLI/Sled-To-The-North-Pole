--!strict
-- Расстановка готовых моделей из ServerStorage.Models (трасса, лагеря, старт, финиш).
-- Модели только для вида: без столкновений. Столкновения остаются на старых простых деталях,
-- которые генератор делает невидимыми (Dress.hide). Если модели нет, остаётся старый вид.
local ServerStorage = game:GetService("ServerStorage")

local Dress = {}

-- высота моделей в studs (для подгонки масштаба)
Dress.H = { PineS = 15, PineM = 22, PineL = 30, SpruceA = 40, SpruceB = 46, SpruceC = 34, PillarA = 32, PillarB = 44, PillarC = 24, PillarD = 38,
	FirYoungA = 8, FirYoungB = 11, FirMidA = 20, FirMidB = 24, FirMidC = 22, FirTallA = 34, FirTallB = 38, FirTallC = 32, FirGiantA = 52, FirGiantB = 58,
	FirLean = 27, FirBent = 24, FirTwin = 31, FirDead = 29, FirBroken = 12, PineTallA = 44, PineTallB = 36, PineLow = 22,
	BirchA = 30, BirchB = 23, OakBare = 26, Larch = 34, BareTree = 18 } :: {[string]: number}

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

-- поставить модель: точка опоры в cf. solid — доля габарита для невидимой коробки-столкновения
function Dress.put(name: string, cf: CFrame, parent: Instance, scale: number?, solid: number?): Model?
	local src = find(name)
	if not src then return nil end
	local m = src:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end
	end
	if scale and math.abs(scale - 1) > 0.01 then m:ScaleTo(scale) end
	m:PivotTo(cf)
	if solid then
		local bcf, size = m:GetBoundingBox()
		local p = Instance.new("Part"); p.Name = "Solid"; p.Anchored = true; p.Transparency = 1; p.CastShadow = false
		p.Size = Vector3.new(size.X * solid, size.Y, size.Z * solid); p.CFrame = bcf; p.Parent = m
	end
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

local WHITE = Color3.new(1, 1, 1)
local LEFT = CFrame.Angles(0, math.pi / 2, 0)   -- перёд модели смотрит в -X
local RIGHT = CFrame.Angles(0, -math.pi / 2, 0) -- перёд модели смотрит в +X
local BACK = CFrame.Angles(0, math.pi, 0)

local function lamp(cf: CFrame, parent: Instance)
	local m = Dress.put("LampPost", cf, parent)
	local w = m and m:FindFirstChild("Window")
	if w then
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 190, 100); l.Range = 26; l.Brightness = 1.6; l.Parent = w
	end
end

-- старт: cf — начало трассы на поверхности площадки, вперёд -Z. Площадка: X ±45, Z от -10 до 110
function Dress.lobby(cf: CFrame, parent: Instance)
	local g = cf * CFrame.new(0, -2.1, 0) -- земля вокруг площадки
	local arch = Dress.put("StartArch", cf * CFrame.new(0, 0, 6), parent, 2.9)
	local board = arch and arch:FindFirstChild("Board")
	if board and board:IsA("BasePart") then
		Dress.text(board, "START", WHITE, Enum.NormalId.Front)
		Dress.text(board, "START", WHITE, Enum.NormalId.Back)
	end
	Dress.put("StartLodge", g * CFrame.new(-72, 0, 55) * RIGHT, parent, 1, 0.85)
	Dress.put("ChristmasTree", g * CFrame.new(72, 0, 70), parent, 1, 0.3)
	Dress.put("Snowman", g * CFrame.new(58, 0, 28) * LEFT, parent, 1, 0.6)
	Dress.put("Snowman", g * CFrame.new(-56, 0, 96) * RIGHT, parent, 0.8, 0.6)
	local sign = Dress.put("StartSign", g * CFrame.new(-56, 0, 18) * RIGHT, parent, 1.4)
	local sb = sign and sign:FindFirstChild("Board")
	if sb and sb:IsA("BasePart") then Dress.text(sb, "SLED TO THE\nNORTH POLE", WHITE, Enum.NormalId.Front) end
	for i = -7, 7 do Dress.put("Fence", g * CFrame.new(i * 12, 0, 124), parent) end
	Dress.put("Bunting", g * CFrame.new(-52, 0, 88) * LEFT, parent)
	Dress.put("Bunting", g * CFrame.new(54, 0, 52) * LEFT, parent)
	Dress.put("SnowdriftA", g * CFrame.new(56, -0.3, 6), parent)
	Dress.put("SnowdriftB", g * CFrame.new(-60, -0.3, 110), parent)
	Dress.put("SnowdriftA", g * CFrame.new(84, -0.3, 104), parent)
	lamp(g * CFrame.new(-54, 0, 40), parent)
	lamp(g * CFrame.new(54, 0, 92) * BACK, parent)
end

-- лагерь: c — центр лагеря на поверхности, вперёд -Z. Палатка, поленница, фонари по краям
function Dress.campExtras(c: CFrame, parent: Instance)
	Dress.put("Tent", c * CFrame.new(68, 0, 12) * BACK, parent)
	Dress.put("Woodpile", c * CFrame.new(64, 0, -26) * LEFT, parent)
	lamp(c * CFrame.new(-48, 0, 15) * BACK, parent)
	lamp(c * CFrame.new(50, 0, 44), parent)
end

return Dress
