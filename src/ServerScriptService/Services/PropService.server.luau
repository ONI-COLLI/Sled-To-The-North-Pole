--!strict
-- Физические предметы (как в The Long Drive): кирка, топор, суп, дрова, ремкомплект,
-- пистолет, дробовик, коробка патронов, факел, динамит.
-- Патроны физические: пока коробка рядом (хоть в багажнике), оружие перезаряжается из неё.
-- Их можно схватить (предмет висит в руках перед камерой), использовать, бросить
-- или прикрепить к саням в любом месте. При сильной аварии прикреплённое отрывается.
-- Предмет в руках двигает клиент держащего (он владеет физикой предмета) через AlignPosition/AlignOrientation.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Heft = require(ReplicatedStorage.Shared.Heft)
local Plow = require(ReplicatedStorage.Shared.Plow)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Trees = require(ReplicatedStorage.Shared.Trees)
local RunState = require(script.Parent.RunState)
local Ragdoll = require(script.Parent.RagdollService)
local SledLook = require(script.Parent.SledLook)
local Dress = require(game:GetService("ServerStorage").Dress)
local Settle = require(game:GetService("ServerStorage").Settle)
local C = Config.Cargo
local ITEMS = C.Items :: {[string]: any}
local Remotes = ReplicatedStorage.Remotes
local rng = Random.new()
-- эффекты стрельбы для остальных игроков (стрелок рисует их сам)
local gunFx = Remotes:FindFirstChild("GunFx") :: RemoteEvent?
if not gunFx then
	gunFx = Instance.new("RemoteEvent");(gunFx :: RemoteEvent).Name = "GunFx";(gunFx :: RemoteEvent).Parent = Remotes
end
local GunFx = gunFx :: RemoteEvent

-- где лежат стартовые вещи в багажнике (относительно Base саней)
local START_POS = {
	Vector3.new(-1.4, 0.4, 10.0), Vector3.new(1.4, 0.4, 10.0),
	Vector3.new(-1.4, 0.4, 11.8), Vector3.new(1.4, 0.4, 11.8),
	Vector3.new(-1.4, 0.4, 13.4), Vector3.new(1.4, 0.4, 13.4),
	Vector3.new(0, 0.4, 11.8),
}

local held: {[Player]: Model} = {}

---------------------------------------------------------------- группы столкновений: предмет в руках упирается в сани
-- Carried — предмет в руках: сталкивается с миром и видимыми деталями саней, но не с людьми (не толкает игрока).
-- SledLook — видимые детали саней: твёрдые только для предмета в руках, сани и люди их по-прежнему не чувствуют.
local PhysicsService = game:GetService("PhysicsService")
for _, g in {"Carried", "SledLook", "Characters"} do
	if not PhysicsService:IsCollisionGroupRegistered(g) then PhysicsService:RegisterCollisionGroup(g) end
end
PhysicsService:CollisionGroupSetCollidable("Carried", "Characters", false)
PhysicsService:CollisionGroupSetCollidable("SledLook", "Default", false)
PhysicsService:CollisionGroupSetCollidable("SledLook", "Characters", false)
PhysicsService:CollisionGroupSetCollidable("SledLook", "SledLook", false)
pcall(function() PhysicsService:CollisionGroupSetCollidable("SledLook", "Ragdoll", false) end)
-- упавший (ragdoll) тоже не стоит на вещи в руках и не подбрасывается ею
pcall(function() PhysicsService:CollisionGroupSetCollidable("Carried", "Ragdoll", false) end)
PhysicsService:CollisionGroupSetCollidable("SledLook", "Carried", true)
-- Held — вещь в руках или в полёте для всех, кроме того, кто её держит. Её двигает компьютер игрока, и для сервера она
-- неодолимая: коснулась саней — вытолкнула их, сколько бы они ни весили. Поэтому с санями (SledHull — их твёрдый каркас,
-- SledLook — вид) Held не сталкивается, а у себя держащий меняет группу на Carried (PartsCarry, атрибут SolidFor):
-- вещь упирается в сани, но сдвинуть их не может
for _, g in {"Held", "SledHull"} do
	if not PhysicsService:IsCollisionGroupRegistered(g) then PhysicsService:RegisterCollisionGroup(g) end
end
for _, g in {"SledHull", "SledLook", "Characters", "Ragdoll"} do
	pcall(function() PhysicsService:CollisionGroupSetCollidable("Held", g, false) end)
end
PhysicsService:CollisionGroupSetCollidable("SledHull", "SledLook", false)
-- Thrown — брошенная вещь у бросившего: каркас саней для неё твёрдый, а видимые детали нет. Их форма столкновений грубая и
-- накрывает кузов «крышкой»: вещь ложилась на неё в воздухе, не долетала до сидений и не закреплялась
if not PhysicsService:IsCollisionGroupRegistered("Thrown") then PhysicsService:RegisterCollisionGroup("Thrown") end
for _, g in {"SledLook", "Characters", "Ragdoll"} do
	pcall(function() PhysicsService:CollisionGroupSetCollidable("Thrown", g, false) end)
end
-- С телом игрока то же самое: шёл мимо и задел сани — они уезжали. Для сервера тела (Characters) саней не касаются,
-- а каждый игрок у себя переводит своё тело в группу Walker (PartsCarry): стоит на санях и упирается в борт, но не сдвигает.
-- Толкают сани только руками, по ПКМ (PushService)
if not PhysicsService:IsCollisionGroupRegistered("Walker") then PhysicsService:RegisterCollisionGroup("Walker") end
PhysicsService:CollisionGroupSetCollidable("SledHull", "Characters", false)
for _, g in {"Carried", "Held", "Thrown", "SledLook"} do PhysicsService:CollisionGroupSetCollidable("Walker", g, false) end
-- Lifting — только что взятая вещь, пока летит к руке (полсекунды): ни с чем не сталкивается.
-- Иначе вещь из багажа или кузова, став твёрдой внутри саней, выстреливает наружу и застревает за санями
if not PhysicsService:IsCollisionGroupRegistered("Lifting") then PhysicsService:RegisterCollisionGroup("Lifting") end
for _, g in PhysicsService:GetRegisteredCollisionGroups() do
	PhysicsService:CollisionGroupSetCollidable("Lifting", g.name, false)
end

local function lookPart(d: Instance, sled: Instance)
	if not d:IsA("BasePart") or d.CollisionGroup ~= "Default" or not d:IsDescendantOf(sled) then return end
	local prop = d:FindFirstAncestorOfClass("Model")
	if prop and prop ~= sled and CollectionService:HasTag(prop, "Prop") then return end -- закреплённый груз
	if d.CanCollide or d.Transparency >= 0.95 then d.CollisionGroup = "SledHull" return end
	d.CollisionGroup = "SledLook"; d.CanCollide = true
end
local function watchSled(sled: Instance)
	if not sled:IsA("Model") or not sled:IsDescendantOf(workspace) then return end
	for _, d in sled:GetDescendants() do lookPart(d, sled) end
	sled.DescendantAdded:Connect(function(d) task.defer(lookPart, d, sled) end)
end
CollectionService:GetInstanceAddedSignal("Sled"):Connect(watchSled)
for _, x in CollectionService:GetTagged("Sled") do task.spawn(watchSled, x) end
local function charGroup(char: Model)
	local function set(d: Instance) if d:IsA("BasePart") and d.CollisionGroup == "Default" then d.CollisionGroup = "Characters" end end
	for _, d in char:GetDescendants() do set(d) end
	char.DescendantAdded:Connect(set)
end
Players.PlayerAdded:Connect(function(p) p.CharacterAdded:Connect(charGroup) end)
for _, p in Players:GetPlayers() do
	if p.Character then charGroup(p.Character) end
	p.CharacterAdded:Connect(charGroup)
end
local function setCarried(m: Model, on: boolean)
	for _, part in m:GetChildren() do
		if part:IsA("BasePart") then
			part.CollisionGroup = if on then "Held" else "Default"
			-- сталкивается только невидимая коробка Handle: тонкие детали модели (морковка, ручка, крышка)
			-- иначе цепляются за снег и сани, и вещь в руке дёргается
			-- лёгкая вещь в руке (HeldLight) вовсе не сталкивается: держится жёстко, и вдавить её во что-то,
			-- чтобы физика её выстрелила, нельзя. Отпустили — снова твёрдая
			part.CanCollide = part == m.PrimaryPart and not (on and m:GetAttribute("HeldLight") == true)
		end
	end
end

---------------------------------------------------------------- модели
-- Предмет = невидимая коробка Handle (физика и захват) и приваренные к ней детали модели из ServerStorage.Models.
-- Size — коробка, стоит на земле; At — где внутри неё модель (её точка опоры на земле); вперёд -Z
local LIE = CFrame.Angles(-math.pi / 2, 0, 0) -- стоячий инструмент ложится головой вперёд
-- Auto = true: коробка и место модели считаются по её габариту (новые предметы из Models.Supply)
-- Spare — чем рисовать, пока своей модели нет: {имя, размер}
local LOOK: {[string]: {Model: string, Scale: number, Size: Vector3?, At: CFrame?, Auto: boolean?, Spare: {any}?}} = {
	GiftRed  = { Model = "GiftRed", Scale = 1, Auto = true, Spare = {"Gift", 0.45} },
	GiftBlue = { Model = "GiftBlue", Scale = 1, Auto = true, Spare = {"Gift", 0.4} },
	GiftGold = { Model = "GiftGold", Scale = 1, Auto = true, Spare = {"Gift", 0.55} },
	GiftBig  = { Model = "GiftBig", Scale = 1, Auto = true, Spare = {"Gift", 0.95} },
	GiftHop  = { Model = "GiftHop", Scale = 1, Auto = true, Spare = {"Gift", 0.4} },
	GiftCozy = { Model = "GiftCozy", Scale = 1, Auto = true, Spare = {"Gift", 0.45} },
	GiftBoom = { Model = "GiftBoom", Scale = 1, Auto = true, Spare = {"Gift", 0.45} },
	Medkit   = { Model = "Medkit", Scale = 1, Auto = true, Spare = {"AmmoBox", 0.8} },
	Pickaxe  = { Model = "Pickaxe", Scale = 0.75, Size = Vector3.new(0.5, 0.5, 3.2), At = CFrame.new(0, 0.25, 1.6) * LIE },
	Axe      = { Model = "Axe", Scale = 0.75, Size = Vector3.new(0.5, 0.5, 3.2), At = CFrame.new(0, 0.25, 1.6) * LIE },
	Food     = { Model = "Soup", Scale = 0.65, Size = Vector3.new(1.4, 0.75, 1.3), At = CFrame.new() },
	Fish     = { Model = "Fish", Scale = 0.85, Size = Vector3.new(0.6, 0.9, 2.1), At = CFrame.new(0, 0.05, -0.2) },
	Firewood = { Model = "Firewood", Scale = 0.7, Size = Vector3.new(1.6, 1.4, 1.9), At = CFrame.new(0, 0.05, 0) },
	Beans    = { Model = "Beans", Scale = 1, Size = Vector3.new(0.78, 0.9, 0.78), At = CFrame.new() },
	Cocoa    = { Model = "Cocoa", Scale = 1, Size = Vector3.new(0.72, 1.62, 0.72), At = CFrame.new() },
	Chocolate = { Model = "Chocolate", Scale = 1, Size = Vector3.new(0.95, 0.24, 1.45), At = CFrame.new() },
	Revolver = { Model = "Revolver", Scale = 1, Size = Vector3.new(0.45, 1.15, 1.8), At = CFrame.new() },
	Rifle    = { Model = "Rifle", Scale = 1, Size = Vector3.new(0.5, 1.15, 4.7), At = CFrame.new(0, 0.25, 0) },
	Pistol   = { Model = "Pistol", Scale = 0.9, Size = Vector3.new(0.45, 1.3, 2), At = CFrame.new(0, 0.03, 0.05) },
	Shotgun  = { Model = "Shotgun", Scale = 0.8, Size = Vector3.new(0.6, 0.9, 4.4), At = CFrame.new(0, 0, -0.2) },
	Ammo     = { Model = "AmmoBox", Scale = 0.75, Size = Vector3.new(1.5, 0.95, 0.95), At = CFrame.new() },
	Torch    = { Model = "Torch", Scale = 0.75, Size = Vector3.new(0.4, 2.6, 0.4), At = CFrame.new() },
	Dynamite = { Model = "Dynamite", Scale = 0.8, Size = Vector3.new(1.2, 0.8, 1.5), At = CFrame.new(0, 0.05, 0) },
	FuelCan  = { Model = "FuelCan", Scale = 0.8, Size = Vector3.new(1.45, 2.05, 0.7), At = CFrame.new() },
	Battery  = { Model = "Battery", Scale = 0.75, Auto = true },
	Meat     = { Model = "Meat", Scale = 1, Auto = true },
	Stone    = { Model = "StoneA", Scale = 0.2, Auto = true },
	Planks   = { Model = "PlankPile", Scale = 0.62, Auto = true },
	Shovel   = { Model = "Shovel", Scale = 0.75, Size = Vector3.new(0.5, 0.5, 3.2), At = CFrame.new(0, 0.25, 1.6) * LIE },
	Coffee   = { Model = "Coffee", Scale = 0.8, Auto = true },
	Tea      = { Model = "Thermos", Scale = 0.65, Auto = true },
	Bread    = { Model = "Bread", Scale = 0.8, Auto = true },
	CanStew  = { Model = "CanStew", Scale = 0.85, Auto = true },
	CanFish  = { Model = "CanFish", Scale = 0.85, Auto = true },
	CanPeas  = { Model = "CanPeas", Scale = 0.85, Auto = true },
	CanPeach = { Model = "CanPeach", Scale = 0.85, Auto = true },
	Sausages = { Model = "Sausages", Scale = 0.9, Auto = true },
	Apple    = { Model = "Apple", Scale = 1, Auto = true },
	Honey    = { Model = "Honey", Scale = 0.8, Auto = true },
	EnergyBar = { Model = "EnergyBar", Scale = 1, Auto = true },
	ColdWater = { Model = "ColdWater", Scale = 0.8, Auto = true },
	IcePop   = { Model = "IcePop", Scale = 0.75, Auto = true },
	Watermelon = { Model = "Watermelon", Scale = 0.75, Auto = true },
	Canteen  = { Model = "Canteen", Scale = 0.8, Auto = true },
	SMG      = { Model = "SMG", Scale = 0.85, Auto = true },
	Marksman = { Model = "Marksman", Scale = 0.85, Auto = true },
	LeverRifle = { Model = "LeverRifle", Scale = 0.95, Auto = true },
	Crossbow = { Model = "Crossbow", Scale = 0.85, Auto = true },
	FlareGun = { Model = "FlareGun", Scale = 0.9, Auto = true },
	GingerMan = { Model = "GingerMan", Scale = 0.9, Auto = true },
	Donut    = { Model = "Donut", Scale = 0.9, Auto = true },
	SweetCupcake = { Model = "SweetCupcake", Scale = 0.85, Auto = true },
	CottonCandy = { Model = "CottonCandy", Scale = 0.85, Auto = true },
	HotChoco = { Model = "HotChoco", Scale = 0.8, Auto = true },
	StickyGum = { Model = "StickyGum", Scale = 1, Auto = true },
	FizzBottle = { Model = "FizzBottle", Scale = 0.95, Auto = true },
	GumBomb  = { Model = "GumBomb", Scale = 0.95, Auto = true },
	GumBlaster = { Model = "GumBlaster", Scale = 0.9, Auto = true },
}
local RAG_OFF, RAG_ON = Color3.fromRGB(70, 48, 34), Color3.fromRGB(255, 140, 40)

-- модель стоит на (0,0,0)
local function buildItem(id: string, parent: Instance): BasePart
	local def = LOOK[id]
	local src, scale = Dress.source(def.Model), def.Scale
	if not src and def.Spare then src, scale = Dress.source(def.Spare[1]), def.Spare[2] end
	local look = src and src:Clone()
	local size = def.Size or Vector3.one
	if look then
		look:ScaleTo(scale)
		if def.Auto then
			-- коробка по габариту модели, модель по центру коробки, низ на земле
			local bcf, bsize = look:GetBoundingBox()
			size = bsize * Vector3.new(0.92, 0.96, 0.92)
			look:PivotTo(look:GetPivot() + (Vector3.new(0, bsize.Y / 2, 0) - bcf.Position))
		else
			look:PivotTo(def.At or CFrame.new())
		end
	end
	local h = Instance.new("Part"); h.Name = "Handle"; h.Size = size; h.CFrame = CFrame.new(0, size.Y / 2, 0)
	h.Transparency = 1; h.CanTouch = false; h.CanCollide = true; h.Parent = parent
	if not look then h.Transparency = 0 warn("[PropService] no model " .. def.Model) return h end
	for _, p in look:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false; p.CanCollide = false; p.CanTouch = false; p.CanQuery = true; p.Massless = true
			local w = Instance.new("WeldConstraint"); w.Part0 = h; w.Part1 = p; w.Parent = p
			p.Parent = parent
		end
	end
	look:Destroy()
	local ember = parent:FindFirstChild("Ember")
	if ember and id == "Dynamite" then ember.Name = "Fuse"
	elseif ember and ember:IsA("BasePart") and id == "Torch" then
		ember.Name = "Rag"; ember.Material = Enum.Material.Fabric; ember.Color = RAG_OFF
		local f = Instance.new("Fire"); f.Name = "Flame"; f.Size = 3; f.Heat = 6; f.Enabled = false; f.Parent = ember
		local l = Instance.new("PointLight"); l.Name = "Glow"; l.Color = Color3.fromRGB(255, 170, 80); l.Range = 34; l.Brightness = 2; l.Enabled = false; l.Parent = ember
	end
	return h
end

local function sectionFolder(): Instance
	local f = workspace.Track:FindFirstChild("Section_" .. tostring(RunState.get("Stage")))
	return f or workspace
end

local function partsOf(m: Model): {BasePart}
	local list = {}
	for _, p in m:GetChildren() do if p:IsA("BasePart") then table.insert(list, p) end end
	return list
end

local function setLoose(m: Model, loose: boolean)
	-- на земле предмет видно издалека (оранжевая метка)
	local bb = (m.PrimaryPart :: BasePart):FindFirstChild("Marker") :: BillboardGui?
	if bb then bb.Enabled = loose end
end

local function makeProp(id: string, cf: CFrame): Model
	local m = Instance.new("Model"); m.Name = "Prop_" .. id
	local h = buildItem(id, m)
	m.PrimaryPart = h
	m:PivotTo(cf)
	-- меток над предметами нет: лут ищут глазами
	m:SetAttribute("ItemId", id)
	local def = ITEMS[id]
	if def.Gun then m:SetAttribute("Ammo", def.Mag) end
	if def.Rounds then m:SetAttribute("Rounds", def.Rounds) end
	if def.Sips then m:SetAttribute("Sips", def.Sips) end
	if id == "Axe" then m:SetAttribute("Chops", Config.Trees.AxeTrees) end
	if id == "Torch" then
		-- факел горит только в руках
		m:SetAttribute("Burn", def.BurnTime)
		m:GetAttributeChangedSignal("Holder"):Connect(function()
			local lit = m:GetAttribute("Holder") ~= nil
			local rag = m:FindFirstChild("Rag")
			if rag and rag:IsA("BasePart") then
				(rag :: any).Flame.Enabled = lit; (rag :: any).Glow.Enabled = lit
				rag.Material = if lit then Enum.Material.Neon else Enum.Material.Fabric
				rag.Color = if lit then RAG_ON else RAG_OFF
			end
		end)
	end
	CollectionService:AddTag(m, "Prop")
	if def.Gift then CollectionService:AddTag(m, "Gift") end
	return m
end

---------------------------------------------------------------- крепление к саням
local function weldTo(m: Model, base: BasePart)
	local h = m.PrimaryPart :: BasePart
	-- брошенной вещью владеет игрок; приваренная так, она отдавала ему физику всех саней (см. SledService)
	pcall(function() h:SetNetworkOwner(nil) end)
	for _, p in partsOf(m) do p.Massless = true; p.CanCollide = false end
	local w = Instance.new("WeldConstraint"); w.Name = "PropWeld"; w.Part0 = base; w.Part1 = h; w.Parent = h
	m:SetAttribute("Attached", true)
	m:SetAttribute("SolidFor", nil)
	for _, p in partsOf(m) do p.CollisionGroup = "Default" end
	setLoose(m, false)
end

local function unweld(m: Model)
	local h = m.PrimaryPart :: BasePart
	local w = h:FindFirstChild("PropWeld"); if w then w:Destroy() end
	for _, p in partsOf(m) do p.Massless = false end
	h.CanCollide = true
	m:SetAttribute("Attached", false)
	m.Parent = sectionFolder()
end

local function inAttachZone(base: BasePart, pos: Vector3): boolean
	local lp = base.CFrame:PointToObjectSpace(pos)
	local z = C.AttachZone
	return lp.X >= z.Min.X and lp.X <= z.Max.X and lp.Y >= z.Min.Y and lp.Y <= z.Max.Y and lp.Z >= z.Min.Z and lp.Z <= z.Max.Z
end

local function sledBase(): BasePart?
	local s = RunState.sled()
	return s and s.PrimaryPart
end

---------------------------------------------------------------- в руках
local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function notify(p: Player, text: string, kind: string?) Remotes.Notify:FireClient(p, text, kind or "info") end

local function release(p: Player): Model?
	local m = held[p]
	held[p] = nil
	p:SetAttribute("PropSlow", nil)
	if not m or not m.Parent then return nil end
	local h = m.PrimaryPart :: BasePart
	for _, n in {"HoldPos", "HoldRot", "HoldAtt", "HoldDamp"} do
		local x = h:FindFirstChild(n); if x then x:Destroy() end
	end
	m:SetAttribute("Holder", nil)
	m:SetAttribute("HeldLight", nil)
	m:SetAttribute("SolidFor", nil)
	setCarried(m, false)
	return m
end

local function grab(p: Player, m: Model)
	local h = m.PrimaryPart
	local root = rootOf(p)
	local char = p.Character
	if not h or not root or not char or not m:IsDescendantOf(workspace) then return end
	if m:GetAttribute("Holder") or m:GetAttribute("CrowCarried") or Ragdoll.isRagdolled(char) or char:GetAttribute("Frozen") then return end
	-- с деталью саней в руках предмет не взять: ЛКМ в это время ставит деталь
	for _, c in char:GetChildren() do
		if c:IsA("Model") and (c:GetAttribute("KitPart") or c:GetAttribute("PartId")) and not c:GetAttribute("Flying") then return end
	end
	if (h.Position - root.Position).Magnitude > C.GrabRange + 4 then return end
	if held[p] then release(p) end
	local fromSled = m:GetAttribute("Attached") == true
	if fromSled then unweld(m) end
	h.Anchored = false
	for _, part in partsOf(m) do part.Massless = false end
	setCarried(m, true) -- твёрдый: упирается в сани и стены, сквозь людей проходит
	-- взятый из саней, пока летит к руке, ни с чем не сталкивается (группа Lifting), потом снова твёрдый.
	-- С земли — сразу твёрдый, иначе провалится сквозь снег
	if fromSled then
		for _, part in partsOf(m) do part.CollisionGroup = "Lifting" end
		task.delay(0.5, function()
			if held[p] == m and m.Parent then setCarried(m, true) end
		end)
	end
	local id = m:GetAttribute("ItemId") :: string
	local def = ITEMS[id]
	-- у каждого предмета свой вес (Cargo.Kg): тяжёлое отстаёт от руки, качается сильнее и замедляет шаг
	local kg = (C.Kg :: {[string]: number})[id] or 1
	Heft.apply(partsOf(m), kg)
	m:SetAttribute("Kg", kg)
	local mass = h.AssemblyMass
	-- оружие, инструменты и мелочь держат твёрдо (целиться, рубить); тяжёлое висит в руке там, где взяли, и качается
	-- мелочь (до 2 кг: еда, банки, фляга) тоже держат твёрдо: в кулаке она не болтается
	local rigid = def.Gun or def.Breaks or def.Clear or def.WolfFear or kg <= 2
	-- дрова и ящик несут перед собой в двух руках за бока, канистру — за ручку сверху
	local two = not rigid and not def.Handle
	local att = Instance.new("Attachment"); att.Name = "HoldAtt"; att.Parent = h
	if not rigid and not two then att.Position = Vector3.new(0, h.Size.Y / 2 - 0.12, 0) end
	m:SetAttribute("TwoHands", if two then true else nil)
	-- сила руки ограничена (Heft): держит вес предмета и немного сверх, сани и себя ею не поднять
	local ap = Instance.new("AlignPosition"); ap.Name = "HoldPos"; ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = att; ap.Responsiveness = if rigid then math.clamp(60 - kg * 3, 30, 60) else Heft.resp(kg)
	ap.MaxForce = Heft.force(kg) * (if rigid then 2 else 1); ap.MaxVelocity = Heft.MAX_SPEED
	ap.Position = att.WorldPosition; ap.Parent = h
	p:SetAttribute("PropSlow", if kg >= 3 then math.floor(Heft.walk(kg) * 100 + 0.5) / 100 else nil)
	if rigid then
		local ao = Instance.new("AlignOrientation"); ao.Name = "HoldRot"; ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
		ao.Attachment0 = att; ao.Responsiveness = math.clamp(55 - kg * 4, 22, 50); ao.MaxTorque = math.max(mass * 4000, 20000); ao.CFrame = h.CFrame; ao.Parent = h
		-- лёгкая вещь в кулаке не отстаёт и не болтается: держится жёстко там, где рука.
		-- В руке она не сталкивается ни с чем (HeldLight в setCarried): ни во что не вдавится и не выстрелит, на ней не взлететь
		if kg <= 2 then
			ap.RigidityEnabled = true; ao.RigidityEnabled = true
			m:SetAttribute("HeldLight", true)
			setCarried(m, true)
		end
	elseif two then
		-- держат ровно, но не жёстко: о стену провернётся
		local ao = Instance.new("AlignOrientation"); ao.Name = "HoldRot"; ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
		ao.Attachment0 = att; ao.Responsiveness = 25; ao.MaxTorque = mass * 600; ao.CFrame = h.CFrame; ao.Parent = h
	else
		ap.ApplyAtCenterOfMass = false
		local av = Instance.new("AngularVelocity"); av.Name = "HoldDamp"; av.Attachment0 = att; av.RelativeTo = Enum.ActuatorRelativeTo.World
		av.AngularVelocity = Vector3.zero; av.MaxTorque = mass * 8; av.Parent = h
	end
	m.Parent = sectionFolder()
	m:SetAttribute("Holder", p.UserId)
	m:SetAttribute("SolidFor", p.UserId)
	setLoose(m, false)
	held[p] = m
	pcall(function() h:SetNetworkOwner(p) end)
end

-- как в The Long Drive: брошенный или уроненный предмет, который улёгся на сани (или прицеп), там и остаётся —
-- прилипает в том месте и повороте, где лёг, и едет с санями. Следим несколько секунд после броска
local function settleOnSled(m: Model)
	task.spawn(function()
		local h = m.PrimaryPart
		if not h then return end
		local t0, still = os.clock(), 0
		while os.clock() - t0 < 6 do
			local dt = task.wait(0.1)
			if not m.Parent or m:GetAttribute("Holder") or m:GetAttribute("Attached") then return end
			local base = sledBase()
			if not base then return end
			local sled = base.Parent :: Instance
			local tb = sled:FindFirstChild("TrailerBody", true) :: BasePart?
			-- под предметом (луч вниз) — пол, сиденье или груз саней: значит лежит на них, а не прислонён к борту
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Include
			rp.FilterDescendantsInstances = if tb and tb:IsA("BasePart") and tb.Parent then { sled, tb.Parent :: Instance } else { sled }
			local cf, size = m:GetBoundingBox()
			local hit = workspace:Raycast(cf.Position, Vector3.new(0, -(size.Y / 2 + 0.8), 0), rp)
			local touch: BasePart? = if hit and hit.Instance.Name ~= "PushWall" and (hit.Instance.CanCollide or hit.Instance.Name == "Handle")
				and not hit.Instance:IsDescendantOf(m) then hit.Instance else nil
			local to = if touch and tb and touch:IsDescendantOf(tb.Parent :: Instance) and (tb.Parent :: Instance) ~= sled then tb :: BasePart else base
			-- лежит на санях и почти не движется относительно них
			if touch and (h.AssemblyLinearVelocity - to.AssemblyLinearVelocity).Magnitude < 2.5 then still += dt else still = 0 end
			if still >= 0.3 then
				weldTo(m, to)
				m:SetAttribute("OnTrailer", if to ~= base then true else nil)
				m.Parent = sled
				return
			end
		end
	end)
end

-- скорость броска задаёт бросивший у себя (PropClient, throwHeld): вещью в полёте владеет он. Запись той же скорости с сервера
-- обрывала полёт — через четверть секунды вещь падала камнем. Сервер пишет её, только если роняет сам (byServer) или вещь не у игрока
local function drop(p: Player, vel: Vector3?, byServer: boolean?)
	local m = release(p)
	if not m then return end
	local h = m.PrimaryPart :: BasePart
	-- в полёте вещь всё ещё у бросившего: саней она не толкает, пока не уляжется (группа Held)
	local thrown = os.clock()
	m:SetAttribute("Thrown", thrown)
	m:SetAttribute("SolidFor", p.UserId)
	for _, part in partsOf(m) do part.CollisionGroup = "Held" end
	local okOwner, owner = pcall(function() return h:GetNetworkOwner() end)
	if vel and (byServer or not okOwner or owner ~= p) then
		local v = if vel.Magnitude > C.ThrowSpeed + 90 then vel.Unit * (C.ThrowSpeed + 90) else vel
		h.AssemblyLinearVelocity = v
	end
	setLoose(m, true)
	settleOnSled(m)
	task.delay(4, function()
		if h.Parent and m:GetAttribute("Thrown") == thrown and not m:GetAttribute("Holder") and not m:GetAttribute("Attached") then
			m:SetAttribute("SolidFor", nil)
			for _, part in partsOf(m) do part.CollisionGroup = "Default" end
			pcall(function() h:SetNetworkOwnershipAuto() end)
		end
	end)
end

-- куда ляжет предмет: луч сверху вниз по саням до первой твёрдой пологой поверхности.
-- Видимые меши саней лучом не ловятся, твёрдый у них невидимый каркас (Base, Hood, Rail, сиденья); у груза — Handle
local function restOn(m: Model, to: BasePart, sled: Instance, topY: number): CFrame?
	local h = m.PrimaryPart :: BasePart
	local up = to.CFrame.UpVector
	local lp = to.CFrame:PointToObjectSpace(h.Position)
	local from = to.CFrame * Vector3.new(lp.X, topY, lp.Z)
	local stop = from - up * (topY + 4)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { sled }
	for _ = 1, 12 do
		local hit = workspace:Raycast(from, stop - from, rp)
		if not hit then return nil end
		local part = hit.Instance
		if (part.CanCollide or part.Name == "Handle") and hit.Normal:Dot(up) > 0.5 then
			local look = to.CFrame:VectorToObjectSpace(h.CFrame.LookVector)
			return CFrame.new(hit.Position + up * (h.Size.Y / 2 + 0.03)) * to.CFrame.Rotation * CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
		end
		from = hit.Position - up * 0.05
		if (stop - from):Dot(up) >= 0 then return nil end
	end
	return nil
end

local function attach(p: Player)
	local m = held[p]
	local base = sledBase()
	if not m or not m.PrimaryPart or not base then return end
	-- в кузове прицепа (TrailerService) — крепим к нему: едет вместе с прицепом
	local tb = (base.Parent :: Instance):FindFirstChild("TrailerBody", true) :: BasePart?
	local onTrailer = false
	if tb and tb:IsA("BasePart") and tb.Parent then
		local lp = tb.CFrame:PointToObjectSpace(m.PrimaryPart.Position)
		local z = Config.Trailer.AttachZone
		onTrailer = lp.X >= z.Min.X and lp.X <= z.Max.X and lp.Y >= z.Min.Y and lp.Y <= z.Max.Y and lp.Z >= z.Min.Z and lp.Z <= z.Max.Z
	end
	-- касается саней или прицепа — крепим как есть, в том месте и том повороте, где предмет упёрся
	local sled = base.Parent :: Instance
	local h0 = m.PrimaryPart :: BasePart
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { sled }
	local cf, size = m:GetBoundingBox()
	local touch: BasePart? = nil
	for _, d in workspace:GetPartBoundsInBox(cf, size + Vector3.one * 0.8, op) do
		if d.Name ~= "PushWall" and (d.Transparency < 0.95 or d.CanCollide) and not d:FindFirstAncestorWhichIsA("Model"):GetAttribute("ItemId") then touch = d break end
	end
	if touch then
		local toTrailer = tb ~= nil and (touch == tb or touch:IsDescendantOf(tb.Parent :: Instance)) and (tb.Parent :: Instance) ~= sled
		local to = if toTrailer then tb :: BasePart else base
		release(p)
		h0.AssemblyLinearVelocity = to.AssemblyLinearVelocity
		weldTo(m, to)
		m:SetAttribute("OnTrailer", if toTrailer then true else nil)
		m.Parent = sled
		return
	end
	if not onTrailer and not inAttachZone(base, m.PrimaryPart.Position) then
		notify(p, "Touch the sled with it to attach it", "warn")
		return
	end
	local to = if onTrailer then tb :: BasePart else base
	-- предмет не висит в воздухе и не уходит в кузов: ложится на то, что под ним (пол, сиденье, другой груз)
	local cf = restOn(m, to, base.Parent :: Instance, (if onTrailer then Config.Trailer.AttachZone else C.AttachZone).Max.Y)
	if not cf then
		notify(p, "Hold it over the sled to put it down there", "warn")
		return
	end
	release(p)
	m:PivotTo(cf)
	m.PrimaryPart.AssemblyLinearVelocity = to.AssemblyLinearVelocity
	weldTo(m, to)
	m:SetAttribute("OnTrailer", if onTrailer then true else nil)
	m.Parent = base.Parent
end

---------------------------------------------------------------- завалы
-- магнит на санях (CandySledService): предмет с обочины сам ложится в кузов. В Studio место подбирает CargoFit
RunState.StowProp.OnInvoke = function(m: Model): boolean
	local base, h = sledBase(), m.PrimaryPart
	if not base or not h or m:GetAttribute("Holder") or m:GetAttribute("Attached") then return false end
	local was = m:GetPivot()
	m:PivotTo(base.CFrame * CFrame.new(rng:NextNumber(-1.2, 1.2), 3, rng:NextNumber(4, 7)))
	local cf = restOn(m, base, base.Parent :: Instance, C.AttachZone.Max.Y)
	if not cf then m:PivotTo(was) return false end
	for _, d in partsOf(m) do d.Anchored = false end
	m:PivotTo(cf)
	weldTo(m, base)
	m.Parent = base.Parent
	return true
end

local function nearestBarrier(pos: Vector3, range: number): Model?
	local best, bestD = nil, range
	for _, b in CollectionService:GetTagged("Barrier") do
		if b:IsA("Model") and b.Parent then
			local cf, size = b:GetBoundingBox()
			local lp = cf:PointToObjectSpace(pos)
			local clamped = Vector3.new(math.clamp(lp.X, -size.X / 2, size.X / 2), math.clamp(lp.Y, -size.Y / 2, size.Y / 2), math.clamp(lp.Z, -size.Z / 2, size.Z / 2))
			local d = (lp - clamped).Magnitude
			if d < bestD then best, bestD = b, d end
		end
	end
	return best
end

local function breakBarrier(b: Model, who: string)
	CollectionService:RemoveTag(b, "Barrier")
	local hint = b:FindFirstChild("Hint"); if hint then hint:Destroy() end
	for _, p in b:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-20, 20), rng:NextNumber(25, 45), rng:NextNumber(-20, 20))
			p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(-5, 5), rng:NextNumber(-5, 5))
		end
	end
	Debris:AddItem(b, 2.5)
	-- брёвна гнилые: дров с завала нет, иначе топор на дороге — вечное тепло
	local scrap = rng:NextInteger(C.BoulderScrap[1], C.BoulderScrap[2])
	RunState.addScrap(scrap)
	Remotes.Notify:FireAllClients((if b:GetAttribute("Kind") == "Boulder" then "%s smashed the rocks! +%d ⚙ scrap" else "%s cleared the rotten logs! +%d ⚙ scrap"):format(who, scrap), "good")
end

-- отвал на санях сносит завал на ходу
RunService.Heartbeat:Connect(function()
	local sled = RunState.sled()
	local b = sled and Plow.target(sled)
	if not sled or not b then return end
	Remotes.WolfAlert:FireAllClients("hit", b:GetPivot().Position)
	breakBarrier(b, "The plow")
	SledLook.plowHit(sled)
end)

---------------------------------------------------------------- места у дороги
-- предметы лежат в местах с самого начала (неподвижно, пока не взяли); Pop — выпрыгивает (рыба)
-- как предмет лежит: оружие и рыба на боку, факел вдоль земли, длинное — по наклону снега, остальное стоит
local function lying(at: Vector3, cf: CFrame, s: Vector3, marker: Instance): CFrame
	local turn, size = CFrame.identity, s
	if cf.UpVector.Y > 0.95 then
		if s.X < s.Y * 0.7 and s.Z > s.Y * 1.2 then turn, size = CFrame.Angles(0, 0, math.pi / 2), Vector3.new(s.Y, s.X, s.Z)
		elseif s.Y > math.max(s.X, s.Z) * 4 then turn, size = CFrame.Angles(math.pi / 2, 0, 0), Vector3.new(s.X, s.Z, s.Y) end
	end
	local base = CFrame.new(at) * cf.Rotation
	if size.Z > 2 and cf.UpVector.Y > 0.95 then
		local look = cf.LookVector
		local r = Settle.rest(at, math.atan2(-look.X, -look.Z), size, {marker})
		if r.UpVector.Y > 0.9 and math.abs(r.Position.Y - at.Y) < 1 then base = r end -- край стола — не наклон
	end
	return base * CFrame.new(0, size.Y / 2 + 0.05, 0) * turn
end

local function onPropSpawn(g: Instance)
	if not g:IsA("BasePart") or g:GetAttribute("Used") or not g:IsDescendantOf(workspace) then return end
	local id = g:GetAttribute("ItemId") :: string
	if not ITEMS[id] then return end
	g:SetAttribute("Used", true)
	local place = g.Parent :: Instance
	local m = makeProp(id, CFrame.new())
	local h = m.PrimaryPart :: BasePart
	-- на поверхность сверху: не в сугробе, не под рельефом и не внутри декорации (Settle)
	local at = if g:GetAttribute("Pop") then g.Position else Settle.spot(g.Position, {g})
	m:PivotTo(if g:GetAttribute("Pop") then CFrame.new(at) * g.CFrame.Rotation * CFrame.new(0, h.Size.Y / 2 + 0.05, 0) else lying(at, g.CFrame, h.Size, g))
	local pop = g:GetAttribute("Pop")
	h.Anchored = not pop
	m.Parent = place.Parent -- папка участка: предмет исчезнет вместе с ним
	setLoose(m, true)
	if pop then h.AssemblyLinearVelocity = g.CFrame.LookVector * 10 + Vector3.new(0, 26, 0) end
	g:Destroy()
end
CollectionService:GetInstanceAddedSignal("PropSpawn"):Connect(onPropSpawn)
for _, g in CollectionService:GetTagged("PropSpawn") do onPropSpawn(g) end

-- кристалл в ледяной пещере: бьют киркой
local function hitCrystal(p: Player, pos: Vector3): boolean
	local best: Model?, bestD = nil, 9
	for _, k in CollectionService:GetTagged("CrystalNode") do
		if k:IsA("Model") and k:IsDescendantOf(workspace) then
			local d = (k:GetPivot().Position - pos).Magnitude
			if d < bestD then best, bestD = k, d end
		end
	end
	if not best then return false end
	local hp = ((best:GetAttribute("HP") :: number?) or 1) - (if p:GetAttribute("Class") == "Lumberjack" then Config.ClassBonus.LumberjackHits else 1)
	best:SetAttribute("HP", hp)
	Remotes.WolfAlert:FireAllClients("hit", pos)
	if hp > 0 then notify(p, (if hp == 1 then "⛏ 1 more hit" else ("⛏ %d more hits"):format(hp))) return true end
	best:Destroy()
	local n = rng:NextInteger(Config.Places.CrystalFlakes[1], Config.Places.CrystalFlakes[2])
	RunState.giveAll(("%s mined an ice crystal! +{n} snowflakes"):format(p.DisplayName), n, "good")
	return true
end

-- полено в руках у саней с паровым котлом идёт в топку, а не на костёр
local function feedBoiler(p: Player, root: BasePart): boolean
	local s = RunState.sled()
	local base = s and s.PrimaryPart
	if not s or not base or s:GetAttribute("Engine") ~= "Boiler" or (base.Position - root.Position).Magnitude > 14 then return false end
	local tank, fuel = Config.Engine.Tank, (s:GetAttribute("Fuel") :: number?) or 0
	if fuel > tank - 10 then return false end
	fuel = math.min(tank, fuel + Config.Motors.Boiler.Refill)
	s:SetAttribute("Fuel", fuel)
	Remotes.Notify:FireAllClients(("%s stoked the boiler 🔥 %d%%"):format(p.DisplayName, fuel / tank * 100), "good")
	return true
end

---------------------------------------------------------------- деревья
-- дерево падает от того, кто рубит: сбивает с ног людей под ним и бьёт сани, потом остаются пень и дрова
local function fellTree(p: Player, t: Model, dir: Vector3)
	CollectionService:RemoveTag(t, "ChopTree")
	for _, d in t:GetDescendants() do
		if d:IsA("BasePart") then d.CanCollide = false; d.CanQuery = false end
	end
	local T = Config.Trees
	local base = t:GetPivot().Position
	local h = (t:GetAttribute("H") :: number?) or 20
	local logs = T.Logs[Trees.size(t)] + (if p:GetAttribute("Class") == "Lumberjack" then Config.ClassBonus.LumberjackLogs else 0)
	local skip: {Instance} = {}
	local s = RunState.sled(); if s then table.insert(skip, s) end
	for _, q in Players:GetPlayers() do if q.Character then table.insert(skip, q.Character) end end
	local params = RaycastParams.new(); params.FilterDescendantsInstances = skip
	local function ground(d: number): number
		local hit = workspace:Raycast(base + dir * d + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), params)
		return if hit then hit.Position.Y else base.Y
	end
	local tip = h * 0.7
	local angle = math.pi / 2 - math.clamp(math.atan2(ground(tip) + 1.5 - base.Y, tip), -0.6, 0.6)
	GunFx:FireAllClients("fall", t, dir, angle)
	Remotes.Notify:FireAllClients(("🌲 Timber! %s cut down a tree: 🔥 x%d firewood"):format(p.DisplayName, logs), "good")
	task.wait(T.FallTime)
	if not t.Parent then return end

	local function under(pos: Vector3, r: number): boolean
		local off = (pos - base) * Vector3.new(1, 0, 1)
		local along = off:Dot(dir)
		return along > 1 and along < h * 0.95 and (off - dir * along).Magnitude < r and math.abs(pos.Y - ground(along)) < 12
	end
	for _, q in Players:GetPlayers() do
		local char, r = q.Character, rootOf(q)
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if char and r and hum and not hum.SeatPart and not char:GetAttribute("Frozen") and not Ragdoll.isRagdolled(char) and under(r.Position, 4) then
			Ragdoll.enable(char, dir * 15 + Vector3.yAxis * 15)
			Ragdoll.recover(char, 1.5, 5)
		end
	end
	local sb = sledBase()
	if s and sb and not s:GetAttribute("Broken") and under(sb.Position, 8) then
		SledLook.damage(s, T.SledDamage, nil)
		Remotes.Notify:FireAllClients("🌲 The tree hit the sled!", "warn")
	end

	task.wait(0.5)
	local parent = t.Parent
	if not parent then return end
	t:Destroy()
	Dress.put("Stump", CFrame.new(base + Vector3.new(0, 0.2, 0)), parent, math.clamp(h / 34, 0.45, 1.1))
	for i = 1, logs do
		local d = math.min(h * 0.6, 3 + i * 3.5)
		local m = makeProp("Firewood", CFrame.new(base.X + dir.X * d, ground(d) + 2, base.Z + dir.Z * d))
		m.Parent = sectionFolder()
		setLoose(m, true)
	end
end

-- лесоруб бьёт за двоих
local function hitPower(p: Player): number
	return if p:GetAttribute("Class") == "Lumberjack" then Config.ClassBonus.LumberjackHits else 1
end

-- рядом живой волк: удар достаётся ему (WolfService), дерево цело и топор не тупится
local function wolfNear(root: BasePart): boolean
	local pack = workspace:FindFirstChild("Wolves")
	if not pack then return false end
	for _, w in pack:GetChildren() do
		if w:IsA("Model") and w.PrimaryPart and string.find(w.Name, "Wolf") and not w:GetAttribute("Dead") and (w.PrimaryPart.Position - root.Position).Magnitude < 10 then return true end
	end
	return false
end

local bluntAt: {[Player]: number} = {} -- когда снова можно напомнить про тупой топор
local function chopTree(p: Player, root: BasePart, axe: Model): boolean
	if wolfNear(root) then return true end
	local t = Trees.target(root.Position, root.CFrame.LookVector)
	if not t then return false end
	local left = (axe:GetAttribute("Chops") :: number?) or Config.Trees.AxeTrees
	if left <= 0 then
		if os.clock() > (bluntAt[p] or 0) then
			bluntAt[p] = os.clock() + 6
			notify(p, "This axe is too blunt for trees. Look for a new one in huts and crates", "warn")
		end
		return true
	end
	local dir = (t:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
	dir = if dir.Magnitude > 0.5 then dir.Unit else (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local hp = ((t:GetAttribute("HP") :: number?) or Config.Trees.Hits[Trees.size(t)]) - hitPower(p)
	t:SetAttribute("HP", hp)
	Remotes.WolfAlert:FireAllClients("hit", root.Position)
	if hp > 0 then
		GunFx:FireAllClients("chop", t, dir)
		notify(p, if hp == 1 then "🪓 1 more hit" else ("🪓 %d more hits"):format(hp))
	else
		axe:SetAttribute("Chops", left - 1)
		notify(p, if left > 1 then ("🪓 The axe is getting blunt: trees left %d"):format(left - 1) else "🪓 The axe is blunt now. It still works on log piles and wolves", if left > 1 then "info" else "warn")
		task.spawn(fellTree, p, t, dir)
	end
	return true
end

-- камень или льдина у дороги: лом команде, иногда кристалл
local function mineRock(p: Player, root: BasePart): boolean
	local t = Trees.target(root.Position, root.CFrame.LookVector, "MineRock")
	if not t then return false end
	local M = Config.Mining
	local r = (t:GetAttribute("R") :: number?) or 4
	local hits = M.Hits[if r < M.Sizes[1] then 1 elseif r < M.Sizes[2] then 2 else 3]
	local hp = ((t:GetAttribute("HP") :: number?) or hits) - hitPower(p)
	t:SetAttribute("HP", hp)
	Remotes.WolfAlert:FireAllClients("hit", root.Position)
	GunFx:FireAllClients("mine", t:GetPivot().Position, r, hp <= 0)
	if hp > 0 then
		notify(p, if hp == 1 then "⛏ 1 more hit" else ("⛏ %d more hits"):format(hp))
		return true
	end
	local what = if t:GetAttribute("Ice") then "the ice" else "a rock"
	t:Destroy()
	if rng:NextNumber() < M.CrystalChance then
		RunState.giveAll(("%s found a crystal in %s! +{n} ❄"):format(p.DisplayName, what), M.CrystalFlakes, "good")
	else
		local scrap = rng:NextInteger(M.Scrap[1], M.Scrap[2])
		RunState.addScrap(scrap)
		Remotes.Notify:FireAllClients(("%s broke %s: +%d ⚙ scrap"):format(p.DisplayName, what, scrap), "good")
	end
	return true
end

---------------------------------------------------------------- использование
local lastUse: {[Player]: number} = {}
local fires: {[any]: Model} = {}

local function placeFire(p: any, pos: Vector3, seconds: number?)
	local old = fires[p]; if old then old:Destroy() end
	local m = Instance.new("Model"); m.Name = "PlacedFire"
	local e = Instance.new("Part"); e.Name = "Ember"; e.Size = Vector3.new(1.6, 0.5, 1.6); e.CFrame = CFrame.new(pos + Vector3.new(0, 0.7, 0))
	e.Color = Color3.fromRGB(255, 140, 40); e.Material = Enum.Material.Neon; e.Transparency = 1; e.Anchored = true; e.CanCollide = false; e.CanQuery = false; e.Parent = m
	if not Dress.put("CampFire", CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), m, 0.72) then e.Transparency = 0 end
	local f = Instance.new("Fire"); f.Size = 6; f.Heat = 9; f.Parent = e
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 170, 80); l.Range = 26; l.Brightness = 2; l.Parent = e
	CollectionService:AddTag(e, "Campfire")
	m.Parent = sectionFolder()
	fires[p] = m
	task.delay(seconds or ITEMS.Firewood.FireTime, function()
		if m.Parent then
			CollectionService:RemoveTag(e, "Campfire")
			f.Enabled = false
			l.Enabled = false
			Debris:AddItem(m, 3)
		end
	end)
end

-- повар делится: друзьям рядом достаётся часть того, что получил он сам. Замёрзшего так не отогреть
local function cookShare(p: Player, pos: Vector3, what: string, amount: number)
	if p:GetAttribute("Class") ~= "Cook" then return end
	local part = math.floor(math.abs(amount) * Config.ClassBonus.CookShare + 0.5)
	for _, q in Players:GetPlayers() do
		local r = rootOf(q)
		if q == p or not r or (r.Position - pos).Magnitude > Config.ClassBonus.CookRange or (q.Character :: Model):GetAttribute("Frozen") then continue end
		local was = (q:GetAttribute(what) :: number?) or 0
		local now = math.clamp(was + (if amount < 0 then -part else part), 0, 100)
		if math.abs(now - was) < 1 then continue end
		q:SetAttribute(what, now)
		notify(q, if what == "Heat" then ("🍲 %s shares a cold drink: -%d heat"):format(p.DisplayName, was - now) else ("🍲 %s shares a meal: +%d warmth"):format(p.DisplayName, now - was), "good")
	end
end

RunState.LightFire.Event:Connect(function(pos: Vector3, seconds: number) placeFire("LastFire", pos, seconds) end)

local function consume(p: Player)
	local m = release(p)
	if m then m:Destroy() end
end

---------------------------------------------------------------- оружие
local function goodVector(v: any, max: number): boolean
	return typeof(v) == "Vector3" and v.Magnitude == v.Magnitude and v.Magnitude <= max
end

local function nearestAmmo(pos: Vector3): Model?
	local best, bestD = nil, C.AmmoRange
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("ItemId") == "Ammo" and m.PrimaryPart and m:IsDescendantOf(workspace) then
			local d = (m.PrimaryPart.Position - pos).Magnitude
			if d < bestD then best, bestD = m, d end
		end
	end
	return best
end

local function reload(p: Player)
	local m = held[p]
	local root = rootOf(p)
	if not m or not root or m:GetAttribute("Reloading") then return end
	local def = ITEMS[m:GetAttribute("ItemId") :: string]
	if not def.Gun or (m:GetAttribute("Ammo") :: number) >= def.Mag then return end
	if not nearestAmmo(root.Position) then
		notify(p, "No 📦 Ammo Box nearby! Look for ammo in crates", "warn")
		return
	end
	m:SetAttribute("Reloading", true)
	GunFx:FireAllClients("reload", p, root.Position, def.Reload)
	task.delay(def.Reload, function()
		if not m.Parent then return end
		m:SetAttribute("Reloading", nil)
		local r = rootOf(p)
		local box = r and held[p] == m and nearestAmmo(r.Position)
		if not box then return end
		local rounds = box:GetAttribute("Rounds") :: number
		local ammo = m:GetAttribute("Ammo") :: number
		-- последняя неполная порция тоже заряжает один выстрел
		local n = math.min(def.Mag - ammo, math.ceil(rounds / def.RoundCost))
		m:SetAttribute("Ammo", ammo + n)
		rounds -= n * def.RoundCost
		box:SetAttribute("Rounds", math.max(0, rounds))
		if rounds <= 0 then
			for q, hm in held do if hm == box then release(q) end end
			box:Destroy()
			notify(p, "The 📦 Ammo Box is empty", "warn")
		end
	end)
end

-- arg = { Dir, Ends = {точки попадания}, Hits = {волки} }: попадания считает клиент стрелка (у него волки там, где он их видит),
-- сервер проверяет дальность, направление и число дробинок
local function shoot(p: Player, m: Model, def: any, root: BasePart, arg: any)
	if m:GetAttribute("Reloading") then return end
	local ammo = m:GetAttribute("Ammo") :: number
	if ammo <= 0 then reload(p) return end
	if typeof(arg) ~= "table" or not goodVector(arg.Dir, 2) or arg.Dir.Magnitude < 0.5 then return end
	m:SetAttribute("Ammo", ammo - 1)
	RunState.Loud:Fire(root.Position)
	local dir = arg.Dir.Unit
	local ends = {}
	if typeof(arg.Ends) == "table" then
		for i = 1, def.Pellets do
			local e = arg.Ends[i]
			if goodVector(e, 1e6) and (e - root.Position).Magnitude < def.Range + 40 then table.insert(ends, e) end
		end
	end
	-- линию выстрела считаем от стрелка, как он её видел: с едущих саней место на сервере уже другое
	local from = root.Position
	if goodVector(arg.From, 1e6) and (arg.From - from).Magnitude < 40 then from = arg.From end
	RunState.Shot:Fire(p, from, dir, def.Range, ends)
	for _, q in Players:GetPlayers() do
		if q ~= p then GunFx:FireClient(q, "shot", m:GetAttribute("ItemId"), (m.PrimaryPart :: BasePart).Position, ends) end
	end
	if typeof(arg.Hits) ~= "table" then return end
	local damage: {[Model]: number} = {}
	for i = 1, def.Pellets do
		local w = arg.Hits[i]
		if typeof(w) == "Instance" and w:IsA("Model") and w.PrimaryPart and w.Parent == workspace:FindFirstChild("Wolves") then
			local d = w.PrimaryPart.Position - root.Position
			if d.Magnitude < def.Range + 25 and (d.Magnitude < 20 or d.Unit:Dot(dir) > 0.85) then
				damage[w] = (damage[w] or 0) + def.Damage
			end
		end
	end
	local k = if p:GetAttribute("Class") == "Hunter" then Config.ClassBonus.HunterDamage else 1
	for w, n in damage do RunState.WolfShot:Fire(p, w, n * k, dir) end
end

local function explode(m: Model, by: Player, def: any)
	local h = m.PrimaryPart
	if not m.Parent or not h then return end
	local pos = h.Position
	m:Destroy()
	GunFx:FireAllClients("boom", pos, def.Soft)
	for _ = 1, 3 do
		local b = nearestBarrier(pos, def.Radius)
		if not b then break end
		breakBarrier(b, by.DisplayName)
	end
	RunState.Blast:Fire(by, pos, def.Radius, def.Damage)
	local s = RunState.sled()
	if not def.Soft and s and s.PrimaryPart and not s:GetAttribute("Broken") and (s.PrimaryPart.Position - pos).Magnitude < def.Radius then
		SledLook.damage(s, def.SledDamage, pos)
	end
	-- людям достаётся тем больше, чем ближе. Насмерть — только тому, кто бросил: друзей чужая шашка роняет и ранит, но не убивает
	for _, q in if def.Soft then {} else Players:GetPlayers() do
		local char = q.Character
		local r = rootOf(q)
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not char or not r or not hum or hum.Health <= 0 or char:GetAttribute("Frozen") or q:GetAttribute("InLobby") or q:GetAttribute("InScene") then continue end
		local far = (r.Position - pos).Magnitude
		if far >= def.Radius then continue end
		local hurt = def.Hurt * (1 - math.max(0, far - def.Kill) / (def.Radius - def.Kill))
		local dead = q == by and (far < def.Kill or hurt >= hum.Health) and not q:GetAttribute("AdminGod")
		if dead then hum.Sit = false end
		if dead or not hum.SeatPart then
			local away = (r.Position - pos) * Vector3.new(1, 0, 1)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			Ragdoll.enable(char, away * 50 + Vector3.yAxis * 45, "Blast")
			if not dead then Ragdoll.recover(char, 2, 5) end
		end
		if dead then
			char:SetAttribute("DeathCause", "blown up by dynamite")
			hum.Health = 0
			Remotes.Notify:FireAllClients(("☠ %s blew themselves up"):format(q.DisplayName), "bad")
		else
			hum:TakeDamage(math.max(0, math.min(hurt, hum.Health - 1)))
			if hurt > 8 then notify(q, "The blast hit you! Keep away from lit dynamite", "bad") end
		end
	end
	for _, o in CollectionService:GetTagged("Prop") do
		local oh = o:IsA("Model") and o.PrimaryPart
		if oh and not o:GetAttribute("Attached") and not o:GetAttribute("Holder") and (oh.Position - pos).Magnitude < def.Radius then
			oh.AssemblyLinearVelocity = (oh.Position - pos + Vector3.yAxis * 4).Unit * 45
		end
	end
end

local function lightDynamite(p: Player, m: Model, def: any, vel: any)
	drop(p, if goodVector(vel, 1000) then vel else nil)
	setLoose(m, false)
	CollectionService:RemoveTag(m, "Prop") -- зажжённый уже не поднять
	local fuse = m:FindFirstChild("Fuse") or m.PrimaryPart
	if fuse then
		local s = Instance.new("Sparkles"); s.SparkleColor = Color3.fromRGB(255, 190, 80); s.Parent = fuse
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 160, 60); l.Range = 12; l.Parent = fuse
	end
	task.delay(def.Fuse, explode, m, p, def)
end

-- самая разбитая деталь саней становится целой; вернёт её название или nil, если чинить нечего.
-- Wear_ и KitHP_: 100 — новая, 0 — сломана
local function patchWorst(s: Model): string?
	local worst, low, title = nil, 95, ""
	for slot, id in SledLook.installed(s) do
		local hp = (s:GetAttribute("Wear_" .. slot) :: number?) or 100
		if hp < low then worst, low, title = "Wear_" .. slot, hp, ((Config.Parts :: any)[id] or { Title = slot }).Title end
	end
	for kind, k in Config.Kit.Items :: {[string]: any} do
		local hp = if s:GetAttribute("KitIn_" .. kind) then (s:GetAttribute("KitHP_" .. kind) :: number?) or 100 else 100
		if hp < low then worst, low, title = "KitHP_" .. kind, hp, k.Title or kind end
	end
	if not worst then return nil end
	local slot = string.match(worst, "^Wear_(.+)$")
	if slot then SledLook.fix(s, slot) end
	s:SetAttribute(worst, 100)
	SledLook.bendAll(s)
	return title
end

local function use(p: Player, arg: any)
	local now = os.clock()
	local m = held[p]
	local gun = m and ITEMS[m:GetAttribute("ItemId") :: string]
	-- очередь: пакеты приходят пачками, поэтому выстрел может обогнать своё время на 0,3 секунды. В среднем быстрее положенного не выйдет
	if (lastUse[p] or 0) > now + (if gun and gun.Auto then 0.3 else 0) then return end
	-- у остальных запас 20%: пакеты приходят неровно, честный выстрел не должен пропасть
	lastUse[p] = math.max(now, lastUse[p] or 0) + (if gun and gun.Cooldown then gun.Cooldown * (if gun.Auto then 1 else 0.8) else 0.45)
	local char = p.Character
	local root = rootOf(p)
	if not m or not char or not root or char:GetAttribute("Frozen") then return end
	local id = m:GetAttribute("ItemId") :: string
	local def = ITEMS[id]
	if def.Gun then
		shoot(p, m, def, root, arg)
	elseif def.Fuse then
		lightDynamite(p, m, def, arg)
	elseif def.Patch then
		local s = RunState.sled()
		local base = s and s.PrimaryPart
		if not s or not base or (base.Position - root.Position).Magnitude > 18 then notify(p, "Bring the gum to the sled", "warn") return end
		local what = patchWorst(s)
		if not what then notify(p, "Every part of the sled is fine. Save the gum") return end
		consume(p)
		Remotes.WolfAlert:FireAllClients("hit", base.Position)
		Remotes.Notify:FireAllClients(("%s glued it with gum: %s is like new"):format(p.DisplayName, what), "good")
	elseif def.AnyMotor then
		local s = RunState.sled()
		local base = s and s.PrimaryPart
		if not s or not base or (base.Position - root.Position).Magnitude > 18 then notify(p, "Bring the bottle to the sled", "warn") return end
		local fuel = s:GetAttribute("Fuel") :: number?
		if not fuel then notify(p, "The sled has no motor that needs fuel", "warn") return end
		local tank = Config.Engine.Tank
		if fuel > tank - 5 then notify(p, "The tank is full") return end
		fuel = math.min(tank, fuel + def.Fuel)
		s:SetAttribute("Fuel", fuel)
		consume(p)
		Remotes.Notify:FireAllClients(("%s poured fizz into the motor: %d%%"):format(p.DisplayName, fuel / tank * 100), "good")
	elseif id == "Ammo" then
		notify(p, "📦 Keep it on the sled. Guns reload from it when it is near")
	elseif id == "Torch" then
		notify(p, "🕯 Wolves keep away while you hold it")
	elseif id == "Pickaxe" and hitCrystal(p, root.Position) then
		return
	elseif def.Breaks then
		local b = nearestBarrier(root.Position, 9)
		if id == "Axe" and not (b and b:GetAttribute("Kind") == def.Breaks) and chopTree(p, root, m) then return end
		if id == "Pickaxe" and not (b and b:GetAttribute("Kind") == def.Breaks) and mineRock(p, root) then return end
		if not b then
			notify(p, ("%s Walk up to a %s and click to hit it"):format(def.Icon, if def.Breaks == "Boulder" then "rock, ice block or rock pile" elseif ((m:GetAttribute("Chops") :: number?) or 1) <= 0 then "log pile" else "tree or log pile"))
			return
		end
		if b:GetAttribute("Kind") ~= def.Breaks then
			notify(p, "Rocks need a ⛏ Pickaxe, logs need a 🪓 Axe", "warn")
			return
		end
		local hp = ((b:GetAttribute("HP") :: number?) or 1) - hitPower(p)
		b:SetAttribute("HP", hp)
		Remotes.WolfAlert:FireAllClients("hit", root.Position)
		if hp <= 0 then breakBarrier(b, p.DisplayName) else notify(p, ("%s %d more hits"):format(def.Icon, hp)) end
	elseif def.Cool then
		-- холодное снимает жару; впустую не тратится
		local heat = (p:GetAttribute("Heat") :: number?) or 0
		if heat < 5 then notify(p, "You are not hot. Save it for a hot place", "info") return end
		local cool = math.floor(def.Cool * (if p:GetAttribute("Class") == "Cook" then Config.ClassBonus.CookWarmth else 1) + 0.5)
		p:SetAttribute("Heat", math.max(0, heat - cool))
		cookShare(p, root.Position, "Heat", -cool)
		local left = ((m:GetAttribute("Sips") :: number?) or 1) - 1
		notify(p, ("%s %s -%d heat"):format(def.Icon, def.Title, math.min(cool, math.ceil(heat))), "good")
		if left > 0 then
			m:SetAttribute("Sips", left)
		else
			-- пустое остаётся в руке, пока не опустит
			m:SetAttribute("Spent", true)
			task.delay(0.6, function() if held[p] == m then consume(p) elseif m.Parent then m:Destroy() end end)
		end
	elseif def.Warmth then
		local gain = math.floor(def.Warmth * (if p:GetAttribute("Class") == "Cook" then Config.ClassBonus.CookWarmth else 1) + 0.5)
		p:SetAttribute("Warmth", math.min(Config.Warmth.Max, ((p:GetAttribute("Warmth") :: number?) or 0) + gain))
		cookShare(p, root.Position, "Warmth", gain)
		local now = workspace:GetServerTimeNow()
		-- действие еды держится Speed[2] / Insulate[2] секунд (OnFootService, WarmthService); новое сменяет старое
		if def.Speed then p:SetAttribute("FoodSpeed", def.Speed[1]); p:SetAttribute("FoodSpeedUntil", now + def.Speed[2]) end
		if def.Insulate then p:SetAttribute("FoodInsulate", def.Insulate[1]); p:SetAttribute("FoodInsulateUntil", now + def.Insulate[2]) end
		local sips = ((m:GetAttribute("Sips") :: number?) or 1) - 1
		if sips > 0 then
			m:SetAttribute("Sips", sips)
			notify(p, ("%s %s +%d warmth · %d left"):format(def.Icon, def.Title, gain, sips), "good")
		else
			consume(p)
			Remotes.Notify:FireAllClients(("%s ate %s %s +warmth"):format(p.DisplayName, def.Title, def.Icon), "good")
		end
	elseif id == "Firewood" and feedBoiler(p, root) then
		consume(p)
	elseif id == "Battery" then
		local s = RunState.sled()
		local base = s and s.PrimaryPart
		if not s or not base or (base.Position - root.Position).Magnitude > 18 then notify(p, "Bring the battery to the sled", "warn") return end
		local M = Config.Motors[s:GetAttribute("Engine") or ""]
		if not M or M.Item ~= "Battery" then notify(p, "Only an electric motor takes a battery", "warn") return end
		local tank, fuel = Config.Engine.Tank, (s:GetAttribute("Fuel") :: number?) or 0
		if fuel > tank - 5 then notify(p, "The motor is fully charged") return end
		fuel = math.min(tank, fuel + def.Charge)
		s:SetAttribute("Fuel", fuel)
		consume(p)
		Remotes.Notify:FireAllClients(("%s charged the motor: %d%%"):format(p.DisplayName, fuel / tank * 100), "good")
	elseif id == "Firewood" then
		local ahead = root.Position + root.CFrame.LookVector * 5
		local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude
		local ex: {Instance} = {char, m}
		local s = RunState.sled(); if s then table.insert(ex, s) end
		params.FilterDescendantsInstances = ex
		local hit = workspace:Raycast(ahead + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), params)
		if not hit then notify(p, "No room for a fire here", "warn") return end
		placeFire(p, hit.Position)
		consume(p)
		Remotes.Notify:FireAllClients(p.DisplayName .. " made a campfire! 🔥 Wolves stay away", "good")
	elseif id == "Shovel" then
		-- лопата сбивает наледь с полозьев (буран, Config.Events.Ice)
		local s = RunState.sled()
		local base = s and s.PrimaryPart
		local I = Config.Events.Ice
		if not s or not base or (base.Position - root.Position).Magnitude > I.ShovelRange then notify(p, "Go to the sled to knock the ice off", "warn") return end
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.SeatPart then notify(p, "Get off the sled to use the shovel", "warn") return end
		local ice = (s:GetAttribute("Ice") :: number?) or 0
		if ice <= 0 then notify(p, "The runners are clean") return end
		local left = math.max(0, ice - def.Clear)
		s:SetAttribute("Ice", left)
		Remotes.WolfAlert:FireAllClients("hit", base.Position)
		if left <= 0 then Remotes.Notify:FireAllClients(p.DisplayName .. " cleaned the runners: the sled runs free", "good") end
	elseif id == "FuelCan" then
		local s = RunState.sled()
		local base = s and s.PrimaryPart
		if not s or not base or (base.Position - root.Position).Magnitude > 18 then notify(p, "Bring the fuel to the sled", "warn") return end
		local fuel = s:GetAttribute("Fuel") :: number?
		if not fuel then notify(p, "The sled has no motor yet. Look for one at a gas station", "warn") return end
		local motor = Config.Motors[s:GetAttribute("Engine") or ""]
		if motor and motor.Item ~= "FuelCan" then notify(p, if motor.Item == "Battery" then "This motor runs on batteries" else "The boiler burns firewood", "warn") return end
		local tank = Config.Engine.Tank
		if fuel > tank - 5 then notify(p, "The tank is full") return end
		fuel = math.min(tank, fuel + def.Fuel)
		s:SetAttribute("Fuel", fuel)
		consume(p)
		Remotes.Notify:FireAllClients(("%s refueled the motor ⛽ %d%%"):format(p.DisplayName, fuel / tank * 100), "good")
	elseif def.Medkit then
		-- друга возвращают на его призраке (GhostService); здесь — себе потраченную жизнь
		local alive = char:FindFirstChildOfClass("Humanoid")
		if not alive or alive.Health <= 0 or RunState.isOut(p) then return end
		for _, q in Players:GetPlayers() do
			if q ~= p and RunState.isOut(q) then notify(p, ("Save it for %s: look at the ghost and hold E"):format(q.DisplayName), "warn") return end
		end
		local n = RunState.down[p.UserId] or 0
		if n <= 0 then notify(p, "You still have all your lives. Keep the medkit") return end
		RunState.down[p.UserId] = if n > 1 then n - 1 else nil
		consume(p)
		;(Remotes:WaitForChild("Ghost") :: RemoteEvent):FireAllClients("revive", root.Position + Vector3.yAxis * 2)
		notify(p, "You got a life back", "good")
	elseif def.Unwrap then
		consume(p)
		local hum = char:FindFirstChildOfClass("Humanoid")
		local riding = hum ~= nil and hum.SeatPart ~= nil and RunState.sled() ~= nil and hum.SeatPart:IsDescendantOf(RunState.sled() :: Model)
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true; rp.FilterDescendantsInstances = { char, m }
		for i = 1, def.Unwrap do
			-- веером перед игроком, но не дальше стены
			local way = (root.CFrame * CFrame.Angles(0, math.rad((i - (def.Unwrap + 1) / 2) * 50), 0)).LookVector
			local hit = workspace:Raycast(root.Position, way * 3.6, rp)
			local at = root.Position + way * (if hit then math.max(0.3, hit.Distance - 0.9) else 2.7)
			task.spawn(function()
				local g = RunState.MakeProp:Invoke(if i == 1 then "GiftGold" elseif i == 2 then "GiftRed" else "GiftBlue", CFrame.new(at))
				if not g or not g.PrimaryPart then return end
				-- на ходу подарок летит вместе с санями; кто сидит в санях, у того он сразу ложится в кузов
				if riding and RunState.StowProp:Invoke(g) then return end
				g.PrimaryPart.AssemblyLinearVelocity = root.AssemblyLinearVelocity
				settleOnSled(g)
			end)
		end
	elseif def.Rocket then
		-- тот же салют, что у пиротехника (PyroService): летит вперёд, звери разбегаются
		local F, FLY = Config.Firework, 0.8
		local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		flat = if flat.Magnitude > 0.05 then flat.Unit else -Vector3.zAxis
		local from = root.Position + Vector3.yAxis * 3
		consume(p)
		;(Remotes:WaitForChild("FireworkFx") :: RemoteEvent):FireAllClients(p, from, from + flat * 55 + root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * FLY + Vector3.yAxis * 52, FLY, flat)
		RunState.Loud:Fire(root.Position)
		task.wait(FLY)
		if root.Parent then RunState.Scare:Fire(root.Position, F.Radius, F.Calm) end
	end
end

---------------------------------------------------------------- запросы клиента
local lastCall: {[Player]: number} = {}
local lastReload: {[Player]: number} = {}
Remotes.PropAction.OnServerEvent:Connect(function(p: Player, action: any, arg: any)
	local now = os.clock()
	-- отпустить вещь можно всегда: клиент её уже бросил у себя. С динамитом то же (его бросок — use)
	local own = held[p]
	local letGo = own ~= nil and (action == "drop" or action == "attach" or (action == "use" and ITEMS[own:GetAttribute("ItemId") :: string].Fuse ~= nil))
	-- у выстрелов свой счёт (lastUse в use): общие 0,12 секунды съедали пули автомата. И у перезарядки: иначе после выстрела R не срабатывала
	if action == "use" and own and ITEMS[own:GetAttribute("ItemId") :: string].Gun then use(p, arg) return end
	if action == "reload" then
		if (lastReload[p] or 0) > now then return end
		lastReload[p] = now + 0.3
		reload(p)
		return
	end
	if not letGo and (lastCall[p] or 0) > now then return end
	lastCall[p] = now + 0.12
	if action == "grab" then
		if typeof(arg) == "Instance" and arg:IsA("Model") and CollectionService:HasTag(arg, "Prop") then grab(p, arg) end
	elseif action == "drop" then
		drop(p, if typeof(arg) == "Vector3" then arg else nil)
	elseif action == "attach" then
		attach(p)
	elseif action == "use" then
		use(p, arg)
	end
end)

---------------------------------------------------------------- сани: стартовый груз и аварии
local function setupSled(s: Instance)
	if not s:IsA("Model") or s.Name ~= "Sled" then return end
	local base = s.PrimaryPart
	if not base then return end
	for i, id in (if s:GetAttribute("Rebuilt") then {} else C.Start) :: {string} do -- собранным заново саням груз вернёт RunManager
		local m = makeProp(id, base.CFrame * CFrame.new(START_POS[i]) * CFrame.Angles(0, if i % 2 == 0 then 0.3 else -0.3, 0))
		weldTo(m, base)
		m.Parent = s
	end
end

-- стартовые ресурсы ролей: предметы ложатся рядом с санями, один раз за забег каждому игроку и один раз саням.
-- Выдаём на старте, когда игрок уже у саней (не в лобби) и его данные загружены
local givenRole: {[number]: boolean} = {}
local givenSled = false
local hostWait = 0
local LATE = 50 -- столько секунд ждём запись игрока, если она не прочиталась сразу; потом даём набор обычной роли
local lateFor: {[number]: number} = {}
local ROLE: {[string]: any}, SLEDROLE: {[string]: any} = {}, {}
for _, c in Config.Classes do ROLE[c.Id] = c end
for _, r in Config.SledRoles do SLEDROLE[r.Id] = r end
local kitN = 0
local function giveKit(list: {string})
	local base = sledBase()
	if not base then return end
	for _, id in list do
		if not ITEMS[id] or not LOOK[id] then continue end
		-- два ряда по бокам саней
		local side = if kitN % 2 == 0 then 1 else -1
		local at = base.CFrame * Vector3.new(side * (7 + (kitN // 12) * 2.5), 2.5, -6 + (kitN // 2 % 6) * 2.6)
		kitN += 1
		local m = makeProp(id, CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		m.Parent = sectionFolder()
		setLoose(m, true)
	end
end
task.spawn(function()
	while true do
		task.wait(1)
		-- продолженный забег: стартовый набор уже был
		if RunState.get("State") ~= "Waiting" or RunState.resumed then continue end
		local function ready(p: Player): boolean
			return not p:GetAttribute("InLobby") and p:GetAttribute("DataLoaded") ~= nil and rootOf(p) ~= nil
		end
		-- набор саней — по роли хозяина группы: ждём его данные, но не дольше 20 секунд и не дольше, чем сел водитель
		local sled = RunState.sled()
		if not givenSled and sled then
			local here = false
			for _, p in Players:GetPlayers() do if ready(p) then here = true break end end
			local hostId = workspace:GetAttribute("PartyHost")
			local host = if type(hostId) == "number" then Players:GetPlayerByUserId(hostId) else nil
			local known = type(hostId) ~= "number" or (host ~= nil and host:GetAttribute("DataLoaded") == true)
			-- запись не прочиталась: DataService пробует ещё раз через 20 секунд, тогда и узнаем роль
			local limit = if host and host:GetAttribute("DataLoaded") == false then LATE else 20
			local seat = sled:FindFirstChild("DriverSeat") :: VehicleSeat?
			if here and not known then hostWait += 1 end
			if here and (known or hostWait >= limit or (seat ~= nil and seat.Occupant ~= nil)) then
				givenSled = true
				local sr = SLEDROLE[(sled:GetAttribute("Role") :: string?) or ""]
				if sr then giveKit(sr.Kit) end
			end
		end
		for _, p in Players:GetPlayers() do
			if givenRole[p.UserId] or not ready(p) then continue end
			if p:GetAttribute("DataLoaded") == false then
				lateFor[p.UserId] = (lateFor[p.UserId] or 0) + 1
				if lateFor[p.UserId] < LATE then continue end
			end
			givenRole[p.UserId] = true
			local role = ROLE[(p:GetAttribute("Class") :: string?) or Config.DefaultClass]
			if not role then continue end
			giveKit(role.Kit)
			if role.Scrap then RunState.addScrap(role.Scrap) end
			if #role.Kit > 0 or role.Scrap then notify(p, ("%s %s: your starting gear is next to the sled"):format(role.Icon, role.Title), "good") end
		end
	end
end)

RunState.SledCrashed.Event:Connect(function(impact: number, vel: Vector3)
	local base = sledBase()
	local sledNow = RunState.sled()
	local tight = if sledNow then (sledNow:GetAttribute("LoadMul") :: number?) or 1 else 1 -- «Freighter» держит груз крепче
	if not base or impact < C.SpillImpact or rng:NextNumber() > C.SpillChance * tight then return end
	local attached = {}
	for _, m in CollectionService:GetTagged("Prop") do
		if m:GetAttribute("Attached") and m:IsDescendantOf(workspace) then table.insert(attached, m) end
	end
	local n = math.min(#attached, if impact > C.SpillTwo then 2 else 1)
	local names = {}
	for _ = 1, n do
		local m = table.remove(attached, rng:NextInteger(1, #attached)) :: Model
		unweld(m)
		setLoose(m, true)
		local flat = Vector3.new(vel.X, 0, vel.Z) * 0.35
		;(m.PrimaryPart :: BasePart).AssemblyLinearVelocity = flat + Vector3.new(rng:NextNumber(-15, 15), rng:NextNumber(25, 40), rng:NextNumber(-15, 15))
		local def = ITEMS[m:GetAttribute("ItemId") :: string]
		table.insert(names, def.Icon .. " " .. def.Title)
	end
	if #names > 0 then
		Remotes.Notify:FireAllClients("💥 Cargo fell off: " .. table.concat(names, ", ") .. "! Pick it up", "warn")
	end
end)

-- добыча вылетает из открытого ящика дугой к тому, кто открыл, и падает рядом. Коробка ящика невидима и выше
-- самого сундука: пока вещь над ней, они не сталкиваются, иначе вещь ложится сверху и будто висит в воздухе
local function toss(m: Model, crate: BasePart, p: Player, i: number, n: number)
	local h = m.PrimaryPart :: BasePart
	local root = rootOf(p)
	local flat = (if root then root.Position - crate.Position else crate.CFrame.LookVector) * Vector3.new(1, 0, 1)
	local to = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	local half, r = crate.Size / 2, h.Size.Magnitude / 2
	local gates: {Instance} = {}
	local solids: {Instance} = crate:GetDescendants()
	table.insert(solids, crate)
	for _, d in solids do
		if d:IsA("BasePart") and d.CanCollide then
			local g = Instance.new("NoCollisionConstraint"); g.Part0 = h; g.Part1 = d; g.Parent = h
			table.insert(gates, g)
		end
	end
	local function jump()
		-- одна вещь падает сбоку от игрока, несколько — веером
		local ang = if n > 1 then (i - (n + 1) / 2) * 1.5 / (n - 1) + rng:NextNumber(-0.1, 0.1)
			else (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(0.35, 0.7)
		local dir = CFrame.Angles(0, ang, 0) * to
		local l = crate.CFrame:VectorToObjectSpace(dir)
		local edge = math.min(half.X / math.max(math.abs(l.X), 0.01), half.Z / math.max(math.abs(l.Z), 0.01))
		local far = edge + r + rng:NextNumber(0.8, 2)
		local from = crate.Position + Vector3.yAxis * 0.4
		if crate:GetAttribute("NoLook") then
			-- груз с парашютом выше человека и сплошной: вещи вылетают из его бока
			from = crate.Position + dir * (edge + r + 0.3); far = rng:NextNumber(2, 3.5)
		end
		h.CFrame = CFrame.new(from) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		local up = 42
		local air = (up + math.sqrt(up * up + 2 * workspace.Gravity * half.Y)) / workspace.Gravity
		h.AssemblyLinearVelocity = dir * (far / air) + Vector3.yAxis * up
		h.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-6, 6), rng:NextNumber(-9, 9))
	end
	pcall(function() h:SetNetworkOwner(nil) end)
	jump()
	task.spawn(function()
		local t0, last = os.clock(), os.clock()
		while os.clock() - t0 < 5 do
			task.wait(0.1)
			if not h.Parent or not crate.Parent or m:GetAttribute("Holder") or m:GetAttribute("Attached") then break end
			local lp = crate.CFrame:PointToObjectSpace(h.Position)
			if #gates > 0 and (math.abs(lp.X) > half.X + r or math.abs(lp.Z) > half.Z + r) then
				for _, g in gates do g:Destroy() end
				table.clear(gates)
			end
			local over = math.abs(lp.X) < half.X and math.abs(lp.Z) < half.Z
			if os.clock() - last > 1 and h.AssemblyLinearVelocity.Magnitude < 3 then
				if not over then break end
				last = os.clock(); jump() -- отскочила назад на ящик
			end
		end
		for _, g in gates do g:Destroy() end
		if h.Parent and not m:GetAttribute("Holder") and not m:GetAttribute("Attached") then pcall(function() h:SetNetworkOwnershipAuto() end) end
	end)
end

-- ящики иногда дают предмет
local function weightedPick(tbl: {[string]: number}): string
	local total = 0
	for _, w in tbl do total += w end
	local r = rng:NextNumber() * total
	for id, w in tbl do
		r -= w
		if r <= 0 then return id end
	end
	return next(tbl) :: string
end
RunState.CrateOpened.Event:Connect(function(p: Player, crate: BasePart)
	-- Items — сколько предметов в ящике точно есть (груз с парашютом)
	local sure = crate:GetAttribute("Items") :: number?
	local candy = crate:GetAttribute("Look") == "CandyChest"
	local far = math.clamp(((RunState.get("Distance") :: number?) or 0) / Config.Track.FinishDistance, 0, 1)
	-- компании нужно больше тепла, чем одиночке: за каждого лишнего игрока шанс ещё и еды
	local crew = 0
	for _, q in Players:GetPlayers() do if not q:GetAttribute("InLobby") then crew += 1 end end
	if rng:NextNumber() < (crew - 1) * C.PartyFood * RunState.mul("Loot") then
		local food = weightedPick(C.PartyFoods)
		local m = makeProp(food, CFrame.new(crate.Position))
		m.Parent = sectionFolder()
		setLoose(m, true)
		task.spawn(toss, m, crate, p, 2, 2)
		Remotes.Notify:FireAllClients(("%s found %s %s!"):format(p.DisplayName, ITEMS[food].Icon, ITEMS[food].Title), "good")
	end
	if not sure and rng:NextNumber() > (if candy then C.CandyChance else C.CrateItemChance + C.CrateFarAdd * far) * RunState.mul("Loot") then return end
	for i = 1, sure or 1 do
		if i > 1 then task.wait(0.12) end
		local id = weightedPick(if candy and rng:NextNumber() < C.CandyShare then C.CandyItems elseif RunState.get("Hot") and rng:NextNumber() < 0.4 then C.HotItems else C.CrateItems)
		local m = makeProp(id, CFrame.new(crate.Position))
		m.Parent = sectionFolder()
		setLoose(m, true)
		toss(m, crate, p, i, sure or 1)
		Remotes.Notify:FireAllClients(("%s found %s %s!"):format(p.DisplayName, ITEMS[id].Icon, ITEMS[id].Title), "good")
	end
end)

-- упавший, замёрзший или ушедший далеко игрок роняет предмет
task.spawn(function()
	while true do
		task.wait(0.25)
		for p, m in held do
			local char = p.Character
			local root = rootOf(p)
			local h = m.PrimaryPart
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			-- сидит в санях — предмет в руках их не задевает, иначе трясёт
			-- лёгкая вещь (HeldLight) в руке не сталкивается вовсе; у остальных твёрдая только коробка Handle
			local solid = hum ~= nil and hum.SeatPart == nil and m:GetAttribute("HeldLight") ~= true
			if hum and h and h.CanCollide ~= solid then
				for _, part in partsOf(m) do part.CanCollide = solid and part == h end
			end
			if not m.Parent or not h then
				release(p)
			elseif not root or not hum or hum.Health <= 0 then
				drop(p, if root then root.AssemblyLinearVelocity else nil, true) -- погиб: вещь падает и ложится на сани, как брошенная
			elseif Ragdoll.isRagdolled(char :: Model) or (char :: Model):GetAttribute("Frozen") or (h.Position - root.Position).Magnitude > 30 then
				drop(p, root.AssemblyLinearVelocity + Vector3.new(0, 15, 0), true)
			elseif m:GetAttribute("Burn") then
				local left = (m:GetAttribute("Burn") :: number) - 0.25
				m:SetAttribute("Burn", left)
				if left <= 0 then
					consume(p)
					notify(p, "Your 🕯 torch burned out", "warn")
				end
			end
		end
	end
end)

RunState.RunReset.Event:Connect(function()
	table.clear(held)
	for _, p in Players:GetPlayers() do p:SetAttribute("PropSlow", nil) end
	table.clear(givenRole); givenSled, kitN, hostWait = false, 0, 0
	-- новые сани уже созданы со стартовым грузом — его не трогаем
	local sled = RunState.sled()
	for _, m in CollectionService:GetTagged("Prop") do
		if not (sled and m:IsDescendantOf(sled)) then m:Destroy() end
	end
	for _, f in fires do f:Destroy() end
	table.clear(fires)
end)
Players.PlayerRemoving:Connect(function(p)
	local m = release(p)
	if m then m:SetAttribute("LeftAt", os.clock()) end -- держал в руках: RejoinService запишет вместе с грузом
	lastUse[p] = nil; lastCall[p] = nil; lastReload[p] = nil; bluntAt[p] = nil
	local f = fires[p]; if f then f:Destroy(); fires[p] = nil end
end)

for _, s in CollectionService:GetTagged("Sled") do task.spawn(setupSled, s) end
CollectionService:GetInstanceAddedSignal("Sled"):Connect(setupSled)

RunState.HandProp.OnInvoke = function(p: Player, id: string): Model?
	local root = rootOf(p)
	if not ITEMS[id] or not root then return nil end
	local m = makeProp(id, root.CFrame * CFrame.new(1.5, 1, -3))
	m.Parent = sectionFolder()
	setLoose(m, true)
	grab(p, m)
	return m
end

-- предмет забирают насовсем (GiftService): из рук, с саней или с земли. Он замирает на месте, груз над ним опускается;
-- метка CrowCarried — чтобы его больше никто не взял
RunState.TakeProp.OnInvoke = function(m: Model): boolean
	if not m.PrimaryPart or not CollectionService:HasTag(m, "Prop") or not m:IsDescendantOf(workspace) or m:GetAttribute("CrowCarried") then return false end
	for p, x in held do
		if x == m then release(p) break end
	end
	m:SetAttribute("CrowCarried", true)
	if m:GetAttribute("Attached") then unweld(m) end
	for _, d in partsOf(m) do d.Anchored = true; d.CanCollide = false; d.CanQuery = false end
	return true
end

-- ворона (CrowService) уносит предмет: только лежащий свободно, не в руках и не закреплённый
RunState.CrowTake.OnInvoke = function(prop: any): boolean
	if typeof(prop) ~= "Instance" or not prop:IsA("Model") or not CollectionService:HasTag(prop, "Prop") then return false end
	if prop:GetAttribute("Attached") == true or prop:GetAttribute("Holder") ~= nil or prop:GetAttribute("CrowCarried") then return false end
	if not prop.PrimaryPart then return false end
	prop:SetAttribute("CrowCarried", true)
	for _, d in prop:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = true end
	end
	return true
end

-- для проверок из Studio: workspace:SetAttribute("DebugProp", "Rifle") кладёт предмет рядом с санями
if game:GetService("RunService"):IsStudio() then
	workspace:GetAttributeChangedSignal("DebugProp"):Connect(function()
		local id = workspace:GetAttribute("DebugProp")
		local base = sledBase()
		if type(id) ~= "string" or not ITEMS[id] or not LOOK[id] or not base then return end
		workspace:SetAttribute("DebugProp", nil)
		local m = makeProp(id, CFrame.new(base.Position + base.CFrame.RightVector * 7 + Vector3.new(0, 3, 0)))
		m.Parent = sectionFolder()
		setLoose(m, true)
	end)
end
