--!strict
-- Новогодняя ёлка: в лобби, на старте, в лагерях (Dress.campExtras) и у дороги с подарками (GiftService). Ставится только в праздник (Season).
-- Огоньки, вихрь и мигание лампочек рисует GiftFX по метке NewYearTree и атрибутам At (низ) и Tall (высота).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Season = require(ReplicatedStorage.Shared.Season)

local Festive = {}
local BOXES = {"GiftRed", "GiftBlue", "GiftGold"}

local function quiet(m: Model)
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false end
	end
end
local function source(): Model?
	local models = ServerStorage:FindFirstChild("Models")
	local own = models and models:FindFirstChild("NewYear") and models.NewYear:FindFirstChild("NewYearTree")
	-- своей нет: ёлка из лобби
	return own or (models and models:FindFirstChild("Lobby") and models.Lobby:FindFirstChild("ChristmasTree"))
end
-- cf — точка на земле, звезда смотрит в -Z (она плоская: сбоку её не видно). boxes — сколько коробок положить под неё для вида: их не берут
function Festive.tree(cf: CFrame, parent: Instance, tall: number?, boxes: number?): Model?
	local src = if Season.newYear() then source() else nil
	if not src then return nil end
	local high = tall or 15
	local m = src:Clone(); m.Name = "NewYearTree"
	quiet(m)
	m:ScaleTo(m:GetScale() * high / math.max(1, m:GetExtentsSize().Y))
	-- в модели звезда стоит под 45°: доворачиваем её лицом в -Z
	m:PivotTo(if src.Name == "NewYearTree" then cf * CFrame.Angles(0, math.pi / 4, 0) else cf)
	-- держит только ствол: к подаркам подходят вплотную
	local k = high / 15
	local trunk = Instance.new("Part"); trunk.Name = "Trunk"; trunk.Shape = Enum.PartType.Cylinder; trunk.Size = Vector3.new(12, 2, 2) * k
	trunk.CFrame = cf * CFrame.new(0, 5 * k, 0) * CFrame.Angles(0, 0, math.pi / 2); trunk.Anchored = true; trunk.Transparency = 1; trunk.CastShadow = false; trunk.CanTouch = false
	trunk.Parent = m
	local set = ServerStorage:FindFirstChild("Models") and ServerStorage.Models:FindFirstChild("NewYear")
	for i = 1, boxes or 0 do
		local box = set and set:FindFirstChild(BOXES[i % #BOXES + 1])
		if not box or not box:IsA("Model") then continue end
		local b = box:Clone(); b.Name = "Box"
		quiet(b)
		b:ScaleTo(b:GetScale() * (1.5 + (i % 3) * 0.35))
		local mid, size = b:GetBoundingBox()
		local a = i / (boxes :: number) * 2 * math.pi
		local at = cf * CFrame.Angles(0, a, 0) * CFrame.new(0, size.Y / 2, (3.4 + (i % 2) * 1.1) * k) * CFrame.Angles(0, i * 1.7, 0)
		b:PivotTo(at * b:GetPivot():ToObjectSpace(mid):Inverse())
		b.Parent = m
	end
	m:SetAttribute("At", cf.Position); m:SetAttribute("Tall", high); m:SetAttribute("Own", src.Name == "NewYearTree")
	m.Parent = parent
	CollectionService:AddTag(m, "NewYearTree")
	return m
end

return Festive
