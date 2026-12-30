--!strict
-- Внешний вид саней и запчасти. Физика остаётся на деталях SledTemplate (они скрыты),
-- модели из ServerStorage.Models.Sled привариваются к Base без массы и столкновений.
-- Состояния в модуле нет: всё хранится в атрибутах саней: Skin, Slot_<слот>,
-- Wear_<слот> (прочность детали: 100 новая, 0 отлетает), Q_<слот> (качество: 1 новая, меньше после поломки),
-- KitHP_<деталь набора>, KitQ_<деталь набора>, Fuel. У самих саней HP нет.
-- Парные детали (Parts.<id>.Pair) ставят по одной: пока стоит одна, она в HalfId_<слот>, HalfWear_, HalfQ_,
-- HalfSide_ (1 справа, -1 слева), HalfWeld_. Weld_<слот> — сколько штук в слоте приварено, KitWeld_<деталь набора> — приварена.
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Shared.Config)
local AnimalRig = require(ReplicatedStorage.Shared.AnimalRig)
local RunState = require(script.Parent.RunState)

local SledLook = {}

local store = ServerStorage:WaitForChild("Models"):WaitForChild("Sled")
local SKINS: {[string]: any} = {}
for _, s in Config.Skins do SKINS[s.Id] = s end
local PARTS = Config.Parts :: {[string]: any}
local D = Config.Damage
local KIT = Config.Kit.Items :: {[string]: any}

-- деталь сорвало с саней: (sled, "Slot" | "Kit", имя слота или детали набора, broken).
-- Снимает её и кладёт рядом PartsService
SledLook.Lifted = Instance.new("BindableEvent") -- (деталь на снегу, скорость): смерч подхватил (отвечает PartsService)
SledLook.Knocked = Instance.new("BindableEvent")

local LOOK = "Look"
-- чьи меши скина прячутся вместе: полозья с шишками на носу и сиденья с рамой и пуговицами
local GROUP: {[string]: string} = { Metal = "Metal", Tip = "Metal", Seat = "Seat", Knob = "Seat", Stand = "Seat" }
local function groupOf(d: Instance): string? return GROUP[string.match(d.Name, "^%u%l+(%u%l+)$") or ""] end
local function slotName(slot: string): string return "Part_" .. slot end

local function mount(sled: Model, source: Model, name: string): Model?
	local base = sled.PrimaryPart
	if not base then return nil end
	local m = source:Clone()
	m.Name = name
	m:PivotTo(base.CFrame)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = base; w.Part1 = d; w.Parent = d
			d.Anchored = false
			d:SetAttribute("C0", base.CFrame:ToObjectSpace(d.CFrame)) -- ровное место детали: от него считается изгиб
		end
	end
	-- погнутая версия (Part<Имя>Bent из blender/bent_parts.py): те же роли на том же месте, пока скрыта.
	-- Огонь печки и винт мотора остаются от целой детали: на них держатся эффекты и вращение
	local bentSrc = store:FindFirstChild(source.Name .. "Bent")
	if bentSrc and bentSrc:IsA("Model") then
		local b = bentSrc:Clone()
		b:PivotTo(base.CFrame)
		local f = Instance.new("Folder"); f.Name = "Bent"
		for _, d in b:GetChildren() do
			if not d:IsA("BasePart") or not m:FindFirstChild(d.Name) then continue end
			if d.Name == "Ember" or (source.Name == "PartEngine" and d.Name == "Wood") then continue end
			d.Massless = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = base; w.Part1 = d; w.Parent = d
			d.Anchored = false
			d:SetAttribute("BentT0", d.Transparency)
			d.Transparency = 1
			d.Parent = f
		end
		b:Destroy()
		f.Parent = m
	end
	m.Parent = sled
	return m
end

-- запчасти смоделированы в цветах Classic: перекрашиваем под текущий скин
local function tint(model: Model, skin: any)
	local list = model:GetChildren()
	local bentFolder = model:FindFirstChild("Bent")
	if bentFolder then for _, d in bentFolder:GetChildren() do table.insert(list, d) end end
	for _, d in list do
		if d:IsA("BasePart") then
			local role = string.match(d.Name, "^Classic(%a+)$")
			if role == "Frame" then
				local c = skin.Metal :: Color3
				d.Color = Color3.new(c.R * 0.6, c.G * 0.6, c.B * 0.6)
			elseif role and skin[role] then
				d.Color = skin[role]
				if role == "Body" then d.Material = skin.BodyMaterial or Enum.Material.SmoothPlastic end
			end
		end
	end
end

local function hideBody(sled: Model)
	if sled:GetAttribute("BodyHidden") then return end
	for _, d in sled:GetChildren() do
		if d:IsA("BasePart") then d.Transparency = 1 end
	end
	sled:SetAttribute("BodyHidden", true)
end

-- украшения (гараж): модели в ReplicatedStorage.SledDecor, атрибуты саней Decor_<слот> = id
local DECOR: {[string]: any} = {}
for _, it in Config.Decor.Items do DECOR[it.Id] = it end
local DSLOTS = Config.Decor.Slots :: {any}
local DHIDE = Config.Decor.Hide :: {[string]: string}

local function paintOf(sled: Model): any
	local id = sled:GetAttribute("Decor_Paint") :: string?
	local def = id and DECOR[id]
	return if def and def.Slot == "Paint" then def else nil
end

-- скин с учётом окраски: Body и Trim от окраски, остальное от скина
local function skinOf(sled: Model): any
	local skin = SKINS[(sled:GetAttribute("Skin") :: string?) or Config.DefaultSkin] or SKINS[Config.DefaultSkin]
	local paint = paintOf(sled)
	if not paint then return skin end
	local eff = table.clone(skin)
	eff.Body = paint.Body; eff.Trim = paint.Trim; eff.BodyMaterial = paint.BodyMaterial; eff.TrimMaterial = nil
	return eff
end

local function decorShown(sled: Model, slot: string): string?
	if sled:GetAttribute("Broken") then return nil end
	-- деталь-полозья (запчасть) важнее украшения
	if slot == "Runners" and sled:GetAttribute("Slot_Runners") ~= nil then return nil end
	local id = sled:GetAttribute("Decor_" .. slot) :: string?
	return if id and DECOR[id] and DECOR[id].Slot == slot then id else nil
end

-- какие меши штатного вида скрыты: полозья (<Skin>Metal) под запчастью или украшением, сиденья под украшением
local function syncHidden(sled: Model)
	local look = sled:FindFirstChild(LOOK)
	if not look then return end
	local hide: {[string]: boolean} = {}
	if sled:GetAttribute("Slot_Runners") ~= nil then hide.Metal = true end
	for slot, role in DHIDE do
		if decorShown(sled, slot) then hide[role] = true end
	end
	-- сборка на старте: ещё не поставленные полозья и сиденья не видны ни у скина, ни у украшений
	local kitOff: {[string]: boolean} = { Metal = sled:GetAttribute("Kit_Runners") == false, Seat = sled:GetAttribute("Kit_Seats") == false }
	-- собранные руками сиденья остаются на санях вместо меша скина (PartsService, KitSeatLook)
	if sled:GetAttribute("KitSeatLook") == true then hide.Seat = true end
	local bf = look:FindFirstChild("Bent")
	local bentR = bf ~= nil and look:GetAttribute("BentRunners") == true
	for _, d in look:GetChildren() do
		if d:IsA("BasePart") then
			local role = groupOf(d)
			if role then d.Transparency = if hide[role] or kitOff[role] or (role == "Metal" and bentR) then 1 else 0 end
		end
	end
	if bf then
		for _, b in bf:GetChildren() do
			if b:IsA("BasePart") and groupOf(b) == "Metal" then
				b.Transparency = if hide.Metal or kitOff.Metal or not bentR then 1 else 0
			end
		end
	end
	for slot, role in DHIDE do
		local dm = sled:FindFirstChild("Decor_" .. slot)
		if not dm then continue end
		for _, d in dm:GetDescendants() do
			if not d:IsA("BasePart") then continue end
			local t0 = d:GetAttribute("T0") :: number?
			if kitOff[role] then
				if t0 == nil then d:SetAttribute("T0", d.Transparency) end
				d.Transparency = 1
			elseif t0 ~= nil then
				d.Transparency = t0; d:SetAttribute("T0", nil)
			end
		end
	end
end

-- сборка на старте: kind = Runners / Seats (Config.Kit), on = поставлено
function SledLook.setKit(sled: Model, kind: string, on: boolean)
	sled:SetAttribute("Kit_" .. kind, on)
	syncHidden(sled)
end

local function syncDecor(sled: Model)
	local store2 = ReplicatedStorage:FindFirstChild("SledDecor")
	local skin = skinOf(sled)
	for _, sl in DSLOTS do
		if sl.Id == "Paint" then continue end
		local name = "Decor_" .. sl.Id
		local id = decorShown(sled, sl.Id)
		local cur = sled:FindFirstChild(name)
		if cur and cur:GetAttribute("Id") ~= id then cur:Destroy(); cur = nil end
		local src = id and store2 and store2:FindFirstChild(id)
		if src and not cur then
			local m = mount(sled, src :: Model, name)
			if m then m:SetAttribute("Id", id); tint(m, skin) end
		end
	end
	syncHidden(sled)
end
local syncRunners = syncDecor

-- пересобрать вид саней по атрибуту Skin
function SledLook.refresh(sled: Model)
	local skin = skinOf(sled)
	local name = "Sleigh" .. skin.Id
	local source = (store:FindFirstChild(name) or store:FindFirstChild("Sleigh" .. Config.DefaultSkin)) :: Model?
	if not source then return end
	local paint = paintOf(sled)
	local paintId = paint and paint.Id or ""
	local old = sled:FindFirstChild(LOOK)
	if old and old:GetAttribute("Source") == source.Name and old:GetAttribute("Paint") == paintId then syncDecor(sled) return end
	if old then old:Destroy() end
	local look = mount(sled, source, LOOK)
	if not look then return end
	look:SetAttribute("Source", source.Name)
	look:SetAttribute("Paint", paintId)
	if paint then
		local all = look:GetChildren()
		local bf = look:FindFirstChild("Bent")
		if bf then for _, d in bf:GetChildren() do table.insert(all, d) end end
		for _, d in all do
			if d:IsA("BasePart") then
				local role = string.match(d.Name, "^%u%l+(%u%l+)$")
				if role == "Body" then d.Color = paint.Body; d.Material = paint.BodyMaterial
				elseif role == "Trim" or role == "Tip" or role == "Knob" then d.Color = paint.Trim; d.Material = Enum.Material.SmoothPlastic end
			end
		end
	end
	hideBody(sled)
	-- украшения перекрашиваются под новый скин: собрать заново
	for _, c in sled:GetChildren() do
		if c:IsA("Model") and string.sub(c.Name, 1, 6) == "Decor_" then c:Destroy() end
	end
	syncDecor(sled)
	local lantern = sled:FindFirstChild("Lantern")
	local light = lantern and lantern:FindFirstChildOfClass("PointLight")
	if light then light.Color = skin.Lamp end
	for _, c in sled:GetChildren() do
		if c:IsA("Model") and (string.sub(c.Name, 1, 5) == "Part_" or string.sub(c.Name, 1, 5) == "Half_") then tint(c, skin) end
	end
	SledLook.bendAll(sled) -- новый вид собран ровным: вернуть изгиб
end

-- украшения игрока: {[слот] = id}; пустой слот снимает украшение
function SledLook.setDecor(sled: Model, decor: {[string]: string})
	for _, sl in DSLOTS do sled:SetAttribute("Decor_" .. sl.Id, decor[sl.Id]) end
	SledLook.refresh(sled)
end

function SledLook.setSkin(sled: Model, id: string)
	local skin = SKINS[id] or SKINS[Config.DefaultSkin]
	sled:SetAttribute("Skin", skin.Id)
	SledLook.refresh(sled)
end

-- q — качество детали: у сломанной и поставленной обратно прибавки слабее
local function applyEffects(sled: Model, def: any, sign: number, q: number)
	for attr, k in (def.Mul or {}) :: {[string]: number} do
		local v = (sled:GetAttribute(attr) :: number?) or 1
		local kq = 1 + (k - 1) * (if k > 1 then q else 1) -- штраф детали (k < 1) от качества не уменьшается
		sled:SetAttribute(attr, if sign > 0 then v * kq else v / kq)
	end
	for attr, k in (def.Add or {}) :: {[string]: number} do
		sled:SetAttribute(attr, ((sled:GetAttribute(attr) :: number?) or 0) + k * q * sign)
	end
	for attr, v in (def.Set or {}) :: {[string]: any} do
		sled:SetAttribute(attr, if sign > 0 then v else nil)
	end
end

-- роль саней (Config.SledRoles): множители и модель «Role» поверх вида. Меняют её только до выезда
local ROLES: {[string]: any} = {}
for _, r in Config.SledRoles do ROLES[r.Id] = r end
local function roleModel(sled: Model, def: any)
	local old = sled:FindFirstChild("Role")
	if old then old:Destroy() end
	local set = ServerStorage.Models:FindFirstChild("SledRoles")
	local src = def.Model and set and set:FindFirstChild(def.Model)
	if not src or not src:IsA("Model") then return end -- модель ещё не импортирована: бонус есть, вида нет
	local m = mount(sled, src, "Role")
	if not m then return end
	tint(m, skinOf(sled))
	-- стрелка часов «Midnight Express» держится на оси: её крутит клиент (ChimeSledFX) по атрибуту саней ChimeNext
	local hand = m:FindFirstChild("Hand")
	local axle = hand and hand:GetAttribute("Axle")
	local base = sled.PrimaryPart
	if hand and hand:IsA("BasePart") and typeof(axle) == "CFrame" and base then
		for _, w in hand:GetChildren() do if w:IsA("WeldConstraint") then w:Destroy() end end
		local w = Instance.new("Weld"); w.Name = "Turn"; w.Part0 = base; w.Part1 = hand
		w.C0 = axle; w.C1 = hand.CFrame:ToObjectSpace(base.CFrame * axle); w.Parent = hand
	end
	-- грелки «Cozy Cabin» светятся
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Ember" then
			local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 160, 70); l.Range = 14; l.Brightness = 1.5; l.Parent = d
		end
	end
end
function SledLook.setRole(sled: Model, id: string)
	local def = ROLES[id] or ROLES[Config.DefaultSledRole]
	local was = ROLES[(sled:GetAttribute("Role") :: string?) or ""]
	if was ~= def then
		if was then applyEffects(sled, was, -1, 1) end
		applyEffects(sled, def, 1, 1)
		sled:SetAttribute("Role", def.Id)
	end
	roleModel(sled, def) -- и при той же роли: скин мог смениться, цвета берём от него
end

-- фары: лучи вперёд из фонарей на носу; only — светит одна сторона (1 правая, -1 левая)
local function addLights(m: Model, base: BasePart, range: number, only: number?)
	local lamp = m:FindFirstChild("ClassicLamp")
	if not lamp or not lamp:IsA("BasePart") then return end
	for _, x in {-3, 3} do
		if only and x * only < 0 then continue end
		local a = Instance.new("Attachment"); a.Name = "Headlight"; a.Parent = lamp
		a.WorldCFrame = base.CFrame * CFrame.new(x, 3.2, -8.4) * CFrame.Angles(math.rad(-6), 0, 0)
		local l = Instance.new("SpotLight"); l.Face = Enum.NormalId.Front; l.Range = math.min(60, 30 * range); l.Angle = 75; l.Brightness = 3
		l.Color = Color3.fromRGB(255, 220, 140); l.Parent = a
	end
end

-- печка: огонь в дверце, свет и дым из трубы; включает StoveService, пока горят дрова
local function addFire(m: Model, base: BasePart)
	local ember = m:FindFirstChild("Ember")
	if not ember or not ember:IsA("BasePart") then return end
	local f = Instance.new("Fire"); f.Size = 2; f.Heat = 3; f.Enabled = false; f.Parent = ember
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 160, 70); l.Range = 18; l.Brightness = 2; l.Enabled = false; l.Parent = ember
	local a = Instance.new("Attachment"); a.Name = "Pipe"; a.Parent = ember
	a.WorldCFrame = base.CFrame * CFrame.new(0, 6.6, 15.2)
	local s = Instance.new("Smoke"); s.Color = Color3.fromRGB(190, 195, 202); s.Size = 2; s.RiseVelocity = 6; s.Opacity = 0.25; s.Enabled = false; s.Parent = a
	ember.Transparency = 0.6
end

function SledLook.setStoveFire(sled: Model, on: boolean)
	local m = sled:FindFirstChild(slotName("Rear"))
	local ember = m and m:FindFirstChild("Ember")
	if not ember or not ember:IsA("BasePart") then return end
	ember.Transparency = if on then 0 else 0.6
	for _, d in ember:GetDescendants() do
		if d:IsA("Fire") or d:IsA("PointLight") or d:IsA("Smoke") then d.Enabled = on end
	end
end

-- мотор: винт держится на Weld, его крутит клиент (SledController); выхлоп включает CareService
local HUB = CFrame.new(0, 3.4, 13.2)
local function addEngine(m: Model, base: BasePart)
	local blade = m:FindFirstChild("Wood")
	local frame = m:FindFirstChild("ClassicFrame")
	if not blade or not blade:IsA("BasePart") or not frame then return end
	local old = blade:FindFirstChildOfClass("WeldConstraint"); if old then old:Destroy() end
	local w = Instance.new("Weld"); w.Name = "Blade"; w.Part0 = base; w.Part1 = blade
	w.C0 = HUB; w.C1 = blade.CFrame:ToObjectSpace(base.CFrame * HUB); w.Parent = blade
	local a = Instance.new("Attachment"); a.Name = "Exhaust"; a.Parent = frame
	a.WorldCFrame = base.CFrame * CFrame.new(1.2, 5, 11)
	local s = Instance.new("Smoke"); s.Color = Color3.fromRGB(150, 152, 158); s.Size = 1; s.RiseVelocity = 4; s.Opacity = 0.2; s.Enabled = false; s.Parent = a
end

-- вращающаяся часть: вместо WeldConstraint — Weld с осью в точке at (в осях Base), крутит его клиент (CandySledFX)
local function spinner(base: BasePart, d: Instance?, name: string, at: Vector3?)
	if not d or not d:IsA("BasePart") then return end
	local old = d:FindFirstChildOfClass("WeldConstraint"); if old then old:Destroy() end
	local hub = CFrame.new(at or base.CFrame:PointToObjectSpace(d.Position))
	local w = Instance.new("Weld"); w.Name = name; w.Part0 = base; w.Part1 = d
	w.C0 = hub; w.C1 = d.CFrame:ToObjectSpace(base.CFrame * hub); w.Parent = d
end
local function addWheels(m: Model, base: BasePart)
	for _, d in m:GetChildren() do if string.match(d.Name, "^Wheel%d") then spinner(base, d, "Roll") end end
end
-- беличье колесо: внутри место для бегуна. Метка Rail: своей детали сиденья у него нет
local function addRunWheel(m: Model, base: BasePart)
	spinner(base, m:FindFirstChild("SpinWheel"), "RunSpin")
	local sled = m.Parent :: Instance
	local was = sled:FindFirstChild("RunSeat"); if was then was:Destroy() end
	local s = Instance.new("Seat"); s.Name = "RunSeat"; s:SetAttribute("Rail", true) -- снимает её CandySledService
	s.Size = Vector3.new(1.4, 0.3, 1); s.Transparency = 1; s.CastShadow = false
	s.CanCollide = false; s.CanTouch = false; s.CanQuery = false; s.Massless = true
	s.CFrame = base.CFrame * CFrame.new(-0.066, 2.35, 12.45)
	local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = s; w.Parent = s
	s.Parent = sled
end
local CANDY: {[string]: (Model, BasePart) -> ()} = {
	DonutWheels = addWheels,
	RunWheel = addRunWheel,
	GumTurret = function(m, base) spinner(base, m:FindFirstChild("TurretGun"), "Aim", Vector3.new(0, 3.4, 16.35)) end,
}

-- котёл: пар и дым над трубой
local function addBoiler(m: Model, base: BasePart)
	local cf, size = m:GetBoundingBox()
	local a = Instance.new("Attachment"); a.Name = "Exhaust"; a.Parent = m:FindFirstChildWhichIsA("BasePart")
	a.WorldCFrame = CFrame.new(cf.Position + base.CFrame.UpVector * (size.Y / 2))
	local s = Instance.new("Smoke"); s.Color = Color3.fromRGB(222, 224, 228); s.Size = 2; s.RiseVelocity = 9; s.Opacity = 0.35; s.Enabled = false; s.Parent = a
end

-- живая упряжка: звери стоят в сбруе (точки — из Blender: ошейники PartReindeer и PartHuskies), лапами шевелит WolfFX по метке TeamAnimal
local TEAM: {[string]: any} = {
	Reindeer = { Animal = "Deer", Scale = 0.62, High = 2.3, At = {{1.7, -19.9}, {-1.7, -19.9}, {1.7, -14.5}, {-1.7, -14.5}} },
	Huskies = { Animal = "Husky", Scale = 1, High = 1.7, At = {{1.35, -14.2}, {-1.35, -14.2}, {1.35, -18.2}, {-1.35, -18.2}, {1.35, -22.2}, {-1.35, -22.2}} },
}
local GROUND = -1.6 -- земля под санями в осях Base
local function addTeam(m: Model, base: BasePart, t: any)
	local src: Instance? = nil
	for _, f in ServerStorage.Models:GetChildren() do src = src or f:FindFirstChild(t.Animal) end
	if not src or not src:IsA("Model") then return end
	for _, at in t.At do
		local a = Instance.new("Model"); a.Name = t.Animal
		local body = Instance.new("Part"); body.Name = "Body"; body.Size = Vector3.new(1, 1, 2); body.Transparency = 1; body.Massless = true
		body.CanCollide = false; body.CanQuery = false; body.CanTouch = false; body.Parent = a
		local look = src:Clone()
		if t.Scale ~= 1 then look:ScaleTo(t.Scale) end
		look:PivotTo(CFrame.new(0, -t.High, 0))
		for _, d in look:GetDescendants() do
			if d:IsA("BasePart") then d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true; d.Anchored = false; d.Parent = a end
		end
		look:Destroy()
		AnimalRig.rig(a, body, t.Animal, CFrame.new(0, -t.High, 0), t.Scale)
		a.PrimaryPart = body
		if src:GetAttribute("Live") then a:SetAttribute("Live", true) end -- хаски на костях: BeastFX
		a:PivotTo(base.CFrame * CFrame.new(-at[1], GROUND + t.High, at[2]))
		local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = body; w.Parent = body
		a.Parent = m
		CollectionService:AddTag(a, "TeamAnimal")
	end
end

function SledLook.setEngine(sled: Model, on: boolean)
	local m = sled:FindFirstChild(slotName("Engine"))
	local a = m and m:FindFirstChild("Exhaust", true)
	local s = a and a:FindFirstChildOfClass("Smoke")
	if s then s.Enabled = on end
end

---------------------------------------------------------------- прочность деталей
export type State = { Wear: number?, Fuel: number?, Q: number?, Weld: number? }

local function setLights(sled: Model, slot: string, on: boolean)
	local m = sled:FindFirstChild(slotName(slot))
	if not m then return end
	for _, d in m:GetDescendants() do if d:IsA("SpotLight") then d.Enabled = on end end
end

local function qOf(sled: Model, slot: string): number
	return (sled:GetAttribute("Q_" .. slot) :: number?) or 1
end

-- сцепку не срывает как деталь: на нуле она остаётся без эффекта, прицеп отцепляет TrailerService
local function breakSlot(sled: Model, slot: string, def: any)
	applyEffects(sled, def, -1, qOf(sled, slot))
	sled:SetAttribute("Broke_" .. slot, true)
	setLights(sled, slot, false)
end

-- изгиб: чем сильнее побита деталь, тем дальше её части от ровного места (C0). Случайность постоянная
local function bend(m: Instance, base: BasePart, k: number, role: string?)
	local a = math.rad(D.BendAngle) * k
	local s = D.BendShift * k
	for i, d in m:GetDescendants() do
		if not d:IsA("BasePart") then continue end
		if role and groupOf(d) ~= role then continue end
		local c0 = d:GetAttribute("C0") :: CFrame?
		local w = d:FindFirstChildOfClass("WeldConstraint")
		if not c0 or not w then continue end
		local rng = Random.new(#d.Name * 7919 + i * 31)
		local cf = c0 * CFrame.new(rng:NextNumber(-1, 1) * s, rng:NextNumber(-0.3, 1) * s * 0.5, rng:NextNumber(-1, 1) * s)
			* CFrame.Angles(rng:NextNumber(-1, 1) * a, rng:NextNumber(-1, 1) * a, rng:NextNumber(-1, 1) * a)
		w.Enabled = false
		d.CFrame = base.CFrame * cf
		w.Enabled = true
	end
end

-- показать целую или погнутую версию запчасти; false — у детали нет погнутой модели
local function setBent(m: Instance, on: boolean): boolean
	local f = m:FindFirstChild("Bent")
	if not f then return false end
	if (m:GetAttribute("Bent") == true) == on then return true end
	m:SetAttribute("Bent", on)
	for _, b in f:GetChildren() do
		if not b:IsA("BasePart") then continue end
		local a = m:FindFirstChild(b.Name)
		if on then
			b.Transparency = (b:GetAttribute("BentT0") :: number?) or 0
			if a and a:IsA("BasePart") then a:SetAttribute("BentT0", a.Transparency); a.Transparency = 1 end
		else
			b.Transparency = 1
			if a and a:IsA("BasePart") then a.Transparency = (a:GetAttribute("BentT0") :: number?) or 0; a:SetAttribute("BentT0", nil) end
		end
	end
	return true
end

local function bendOf(hp: number, q: number): number
	return math.clamp((1 - hp / 100) * 0.7 + (1 - q) * 0.6, 0, 1)
end

-- видимые сейчас полозья, что бы ни стояло: найденная деталь, одна лыжа из пары, украшение,
-- полозья набора на старте или меш скина (и его гнутый вариант). На них нарастает лёд в буран (CareService)
function SledLook.runnerParts(sled: Model): {BasePart}
	local out: {BasePart} = {}
	local function add(root: Instance?, filter: ((BasePart) -> boolean)?)
		if not root then return end
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.9 and (not filter or filter(d)) then table.insert(out, d) end
		end
	end
	add(sled:FindFirstChild("Part_Runners"))
	add(sled:FindFirstChild("Half_Runners"))
	add(sled:FindFirstChild("Decor_Runners"))
	local kit = sled:FindFirstChild("KitBuilt")
	if kit then for _, h in kit:GetChildren() do if h:GetAttribute("Group") == "Runners" then add(h) end end end
	local look = sled:FindFirstChild(LOOK)
	if look then
		for _, d in look:GetChildren() do
			if d:IsA("BasePart") and d.Transparency < 0.9 and groupOf(d) == "Metal" then table.insert(out, d) end
		end
		add(look:FindFirstChild("Bent"), function(d) return groupOf(d) == "Metal" end)
	end
	return out
end

-- выглядит ли деталь с такой прочностью и качеством погнутой (для лежащих на снегу запчастей)
function SledLook.looksBent(wear: number?, q: number?): boolean
	return bendOf(wear or 100, q or 1) >= D.BentAt
end

-- что стоит на санях: слот -> id
function SledLook.installed(sled: Model): {[string]: string}
	local res = {}
	for attr, v in sled:GetAttributes() do
		local slot = string.match(attr, "^Slot_(%a+)$")
		if slot and type(v) == "string" then res[slot] = v end
	end
	return res
end

local function setWeldedCF(d: BasePart, cf: CFrame)
	local w = d:FindFirstChildOfClass("WeldConstraint")
	if w then w.Enabled = false end
	d.CFrame = cf
	if w then w.Enabled = true end
end

-- корпус и полозья скина: целые меши ↔ погнутые (папка Bent в Look, модель Sleigh<Скин>Bent).
-- false — у скина нет погнутой модели
local function syncLookBent(sled: Model, look: Instance, bodyOn: boolean, runOn: boolean): boolean
	local f = look:FindFirstChild("Bent")
	if not f then return false end
	if (look:GetAttribute("BentBody") == true) ~= bodyOn then
		look:SetAttribute("BentBody", bodyOn)
		for _, d in look:GetChildren() do
			if not d:IsA("BasePart") then continue end
			if groupOf(d) then continue end
			if not f:FindFirstChild(d.Name) then continue end
			if bodyOn then
				d:SetAttribute("BentT0", d.Transparency); d.Transparency = 1
			else
				d.Transparency = (d:GetAttribute("BentT0") :: number?) or 0; d:SetAttribute("BentT0", nil)
			end
		end
		for _, b in f:GetChildren() do
			if b:IsA("BasePart") and groupOf(b) ~= "Metal" then
				b.Transparency = if bodyOn then (b:GetAttribute("BentT0") :: number?) or 0 else 1
			end
		end
	end
	look:SetAttribute("BentRunners", runOn)
	syncHidden(sled)
	return true
end

-- собранные руками полозья и сиденья (KitBuilt): побитая деталь кренится и проседает целиком
local function leanBuilt(sled: Model, base: BasePart)
	local folder = sled:FindFirstChild("KitBuilt")
	if not folder then return end
	local groups: {[string]: {BasePart}} = {}
	for _, c in folder:GetDescendants() do
		local kind = c:GetAttribute("Kind") :: string?
		if not c:IsA("BasePart") or not kind then continue end
		if not c:GetAttribute("K0") then c:SetAttribute("K0", base.CFrame:ToObjectSpace(c.CFrame)) end
		groups[kind] = groups[kind] or {}
		table.insert(groups[kind], c)
	end
	for kind, parts in groups do
		local k = bendOf((sled:GetAttribute("KitHP_" .. kind) :: number?) or 100, (sled:GetAttribute("KitQ_" .. kind) :: number?) or 1)
		local sum, low = Vector3.zero, math.huge
		for _, c in parts do
			local p = (c:GetAttribute("K0") :: CFrame).Position
			sum += p; low = math.min(low, p.Y)
		end
		local pivot = CFrame.new(sum.X / #parts, low, sum.Z / #parts)
		local rng = Random.new(#kind * 131 + string.byte(kind, #kind))
		local a = math.rad(D.SeatLean) * k
		local function side(): number return (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(0.5, 1) end
		local t = pivot * CFrame.Angles(side() * a * 0.6, side() * a * 0.5, side() * a) * CFrame.new(0, -0.2 * k, 0) * pivot:Inverse()
		for _, c in parts do setWeldedCF(c, base.CFrame * t * (c:GetAttribute("K0") :: CFrame)) end
	end
end

-- привести вид всех деталей к их прочности
function SledLook.bendAll(sled: Model)
	local base = sled.PrimaryPart
	if not base then return end
	local total, count = 0, 0
	for slot in SledLook.installed(sled) do
		local m = sled:FindFirstChild(slotName(slot))
		if m then
			local k = bendOf((sled:GetAttribute("Wear_" .. slot) :: number?) or 100, qOf(sled, slot))
			if not setBent(m, k >= D.BentAt) then bend(m, base, k) end
			total += k; count += 1
		end
	end
	for _, slot in {"Runners", "Lights", "Sides"} do
		local m = sled:FindFirstChild("Half_" .. slot)
		if m then setBent(m, SledLook.looksBent(sled:GetAttribute("HalfWear_" .. slot) :: number?, sled:GetAttribute("HalfQ_" .. slot) :: number?)) end
	end
	-- полозья и сиденья: по средней прочности деталей группы
	local groupK: {[string]: number} = {}
	for group in Config.Kit.Groups :: {[string]: any} do
		local sum, n = 0, 0
		for kind, it in KIT do
			if it.Group == group and sled:GetAttribute("KitIn_" .. kind) then
				sum += bendOf((sled:GetAttribute("KitHP_" .. kind) :: number?) or 100, (sled:GetAttribute("KitQ_" .. kind) :: number?) or 1)
				n += 1
			end
		end
		groupK[group] = if n > 0 then sum / n else 0
		total += sum; count += n
	end
	leanBuilt(sled, base)
	local look = sled:FindFirstChild(LOOK)
	if not look then return end
	-- у корпуса своей прочности нет: он мнётся, когда сани в целом побиты (средний изгиб всех деталей).
	-- Голый кузов без единой детали остаётся каким был
	local bodyOn = if count > 0 then total / count >= D.BodyBentAt else look:GetAttribute("BentBody") == true
	if not syncLookBent(sled, look, bodyOn, (groupK.Runners or 0) >= D.BentAt) then
		bend(look, base, groupK.Runners or 0, "Metal")
	end
	bend(look, base, groupK.Seats or 0, "Seat")
end

-- gone — деталь разбита насовсем: PartsService её не кладёт рядом, а разбрасывает обломки (SledLook.shatter)
local function knock(sled: Model, kind: string, name: string, broken: boolean, gone: boolean?)
	if sled:GetAttribute("Knock_" .. name) then return end
	sled:SetAttribute("Knock_" .. name, true) -- до снятия деталь больше не трогаем
	SledLook.Knocked:Fire(sled, kind, name, broken, gone == true)
end

-- обломки: копия детали, стоящая на своём месте, разлетается и через 3 секунды исчезает
function SledLook.shatter(bits: Model, base: BasePart)
	bits.Name = "PartBits"
	bits.Parent = workspace
	for _, d in bits:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("Weld") then d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false; d.CanCollide = false; d.Massless = false
			d.AssemblyLinearVelocity = base.AssemblyLinearVelocity * 0.8 + Vector3.new(math.random(-22, 22), math.random(24, 44), math.random(-22, 22))
			d.AssemblyAngularVelocity = Vector3.new(math.random(-9, 9), math.random(-9, 9), math.random(-9, 9))
		end
	end
	game:GetService("Debris"):AddItem(bits, 3)
end

-- износ от работы (лёд под полозьями, мотор, буран): только найденные детали (с Icon). На нуле деталь отлетает
function SledLook.wear(sled: Model, slot: string, amount: number)
	local id = sled:GetAttribute("Slot_" .. slot) :: string?
	local def = id and PARTS[id]
	if not def or not def.Icon or sled:GetAttribute("Broke_" .. slot) or sled:GetAttribute("Knock_" .. slot) then return end
	local w = math.max(0, ((sled:GetAttribute("Wear_" .. slot) :: number?) or 100) - amount * RunState.mul("Wear") / qOf(sled, slot))
	sled:SetAttribute("Wear_" .. slot, w)
	if w > 0 then return end
	if slot == "Hitch" then breakSlot(sled, slot, def) else knock(sled, "Slot", slot, true) end
end

-- отвал снёс завал: их хватает на Care.PlowUses, последний разбивает и сам отвал (обломки, обратно не поставить).
-- Остаток считается по износу: снятый и поставленный обратно отвал не становится новым
function SledLook.plowHit(sled: Model)
	local slot = PARTS.Plow.Slot
	if sled:GetAttribute("Slot_" .. slot) ~= "Plow" then return end
	local step = 100 / Config.Care.PlowUses
	local w = ((sled:GetAttribute("Wear_" .. slot) :: number?) or 100) - step
	local left = math.ceil(w / step - 0.05)
	local say = game:GetService("ReplicatedStorage").Remotes.Notify
	if left > 0 then
		sled:SetAttribute("Wear_" .. slot, w)
		SledLook.bendAll(sled)
		say:FireAllClients(("🚜 Plow: %d %s left"):format(left, if left == 1 then "hit" else "hits"), if left == 1 then "warn" else "info")
		return
	end
	local base = sled.PrimaryPart :: BasePart
	local m = sled:FindFirstChild("Part_" .. slot)
	local bits = if m then m:Clone() else nil
	SledLook.remove(sled, slot)
	if bits then SledLook.shatter(bits, base) end
	say:FireAllClients("💥 The plow is smashed to pieces! Find a new one", "bad")
end

-- удар по саням: достаётся ближней к точке удара детали (без точки — случайной).
-- Деталь гнётся; сильный удар может её сорвать, на нуле она ломается насовсем.
-- splash — какая доля удара достаётся второй по близости детали (авария)
local function targets(sled: Model, base: BasePart): {{kind: string, name: string, pos: Vector3, attr: string, q: number, weld: boolean}}
	local list: {{kind: string, name: string, pos: Vector3, attr: string, q: number, weld: boolean}} = {}
	for slot, id in SledLook.installed(sled) do
		local def = PARTS[id]
		local m = sled:FindFirstChild(slotName(slot))
		if def and def.Icon and slot ~= "Hitch" and m and m:IsA("Model") and not sled:GetAttribute("Knock_" .. slot) then
			table.insert(list, { kind = "Slot", name = slot, pos = m:GetBoundingBox().Position, attr = "Wear_" .. slot, q = qOf(sled, slot),
				weld = ((sled:GetAttribute("Weld_" .. slot) :: number?) or 0) >= (if def.Pair then 2 else 1) })
		end
	end
	-- одна штука из пары тоже бьётся: иначе одинокая лыжа или фонарь были вечными
	for _, slot in {"Runners", "Lights", "Sides"} do
		local m = sled:FindFirstChild("Half_" .. slot)
		if sled:GetAttribute("HalfId_" .. slot) and m and m:IsA("Model") and not sled:GetAttribute("Knock_" .. slot) then
			table.insert(list, { kind = "Half", name = slot, pos = m:GetBoundingBox().Position, attr = "HalfWear_" .. slot,
				q = (sled:GetAttribute("HalfQ_" .. slot) :: number?) or 1, weld = sled:GetAttribute("HalfWeld_" .. slot) == true })
		end
	end
	for kind, it in KIT do
		-- свои полозья под подушкой не видны: удар достаётся ей
		if it.Group == "Runners" and sled:GetAttribute("Slot_Runners") then continue end
		if sled:GetAttribute("KitIn_" .. kind) and not sled:GetAttribute("Knock_" .. kind) then
			local pos = base.CFrame * Vector3.new(it.X or 0, if it.X then 0 else 1, it.Z or 0)
			table.insert(list, { kind = "Kit", name = kind, pos = pos, attr = "KitHP_" .. kind, q = (sled:GetAttribute("KitQ_" .. kind) :: number?) or 1,
				weld = sled:GetAttribute("KitWeld_" .. kind) == true })
		end
	end
	return list
end

-- сильный удар: срывает сразу несколько случайных деталей; приваренная чаще держится
function SledLook.tear(sled: Model, count: number)
	local base = sled.PrimaryPart
	if not base then return end
	local list = targets(sled, base)
	for _ = 1, count do
		if #list == 0 then return end
		local pick = table.remove(list, math.random(1, #list)) :: any
		if pick.weld and math.random() < Config.Crash.WeldHold then continue end
		-- отрыв тоже изнашивает: раньше сорванная деталь возвращалась на сани такой же целой
		local hp = math.max(0, ((sled:GetAttribute(pick.attr) :: number?) or 100) - Config.Crash.TearWear * RunState.mul("Wear") / pick.q)
		sled:SetAttribute(pick.attr, hp)
		knock(sled, pick.kind, pick.name, hp <= 0, hp <= 0)
	end
end

-- пропасть забирает насовсем одну найденную деталь (пару — целиком), приваренную тоже. Полозья и сиденья не трогает
function SledLook.lose(sled: Model): string?
	local base = sled.PrimaryPart
	if not base then return nil end
	local list = {}
	for _, c in targets(sled, base) do
		if c.kind == "Slot" and c.name ~= "Runners" then table.insert(list, c.name) end
	end
	if #list == 0 then return nil end
	local id = SledLook.remove(sled, list[math.random(1, #list)])
	SledLook.bendAll(sled)
	return if id then PARTS[id].Title else nil
end

-- йети срывает одну деталь. Водительское сиденье и полозья не трогает: на санях ещё ехать. Приваренное не оторвать
function SledLook.steal(sled: Model): boolean
	local base = sled.PrimaryPart
	if not base then return false end
	local slots, seats = {}, {}
	for _, c in targets(sled, base) do
		if c.weld or c.name == "Seat1" or string.find(c.name, "Runner") then continue end
		table.insert(if c.kind == "Slot" then slots else seats, c)
	end
	local from = if #slots > 0 then slots else seats
	if #from == 0 then return false end
	local c = from[math.random(1, #from)]
	sled:SetAttribute("Thief", os.clock()) -- PartsService не советует «поставь обратно»: деталь у йети
	knock(sled, c.kind, c.name, false)
	return true
end

function SledLook.damage(sled: Model, amount: number, at: Vector3?, splash: number?)
	local base = sled.PrimaryPart
	if not base or amount <= 0 or sled:GetAttribute("InScene") then return end -- все смотрят катсцену
	amount *= ((sled:GetAttribute("PartArmor") :: number?) or 1) * RunState.mul("Wear") -- режим забега
	local list = targets(sled, base)
	if #list == 0 then return end
	-- ближняя к удару, с разбросом: иначе лобовой удар всегда бил бы одну и ту же деталь
	local look = base.CFrame.LookVector
	local order = {}
	for _, c in list do
		local d = math.random() * 8
		if at then
			local gap = at - c.pos
			-- полоз длинный: считаем от ближнего его конца, а не от середины
			if string.find(c.name, "Runner") then gap -= look * math.clamp(gap:Dot(look), -6, 6) end
			d += gap.Magnitude
		end
		table.insert(order, { c = c, d = d })
	end
	table.sort(order, function(a, b) return a.d < b.d end)
	for i, share in { 1, splash or 0 } do
		local o = order[i]
		if not o or share <= 0 then continue end
		local pick = o.c
		local hit = amount * share / pick.q -- сломанная и поставленная обратно деталь слабее
		local hp = math.max(0, ((sled:GetAttribute(pick.attr) :: number?) or 100) - hit)
		sled:SetAttribute(pick.attr, hp)
		if hp <= 0 then
			knock(sled, pick.kind, pick.name, true, true)
		elseif hit >= D.KnockAt and not pick.weld and math.random() < D.KnockChance then -- приваренную удар только гнёт
			knock(sled, pick.kind, pick.name, false)
		end
	end
	SledLook.bendAll(sled)
end

-- вернуть прочность детали (покупка мгновенного ремонта)
function SledLook.fix(sled: Model, slot: string)
	local id = sled:GetAttribute("Slot_" .. slot) :: string?
	local def = id and PARTS[id]
	if not def or not def.Icon then return end
	sled:SetAttribute("Wear_" .. slot, 100)
	if sled:GetAttribute("Broke_" .. slot) then
		sled:SetAttribute("Broke_" .. slot, nil)
		applyEffects(sled, def, 1, qOf(sled, slot))
		setLights(sled, slot, true)
	end
	SledLook.bendAll(sled)
end

-- снять запчасть из слота; возвращает её id и состояние (износ, топливо в баке)
function SledLook.remove(sled: Model, slot: string): (string?, State?)
	local id = sled:GetAttribute("Slot_" .. slot) :: string?
	if not id then return nil, nil end
	local q = qOf(sled, slot)
	local state: State = { Wear = sled:GetAttribute("Wear_" .. slot) :: number?, Q = q, Weld = sled:GetAttribute("Weld_" .. slot) :: number? }
	local broke = sled:GetAttribute("Broke_" .. slot) == true
	if slot == "Engine" then
		state.Fuel = sled:GetAttribute("Fuel") :: number?
		sled:SetAttribute("Fuel", nil)
	end
	sled:SetAttribute("Wear_" .. slot, nil)
	sled:SetAttribute("Broke_" .. slot, nil)
	sled:SetAttribute("Q_" .. slot, nil)
	sled:SetAttribute("Weld_" .. slot, nil)
	sled:SetAttribute("Knock_" .. slot, nil)
	local m = sled:FindFirstChild(slotName(slot))
	if m then m:Destroy() end
	sled:SetAttribute("Slot_" .. slot, nil)
	local def = PARTS[id]
	if def and not broke then applyEffects(sled, def, -1, q) end
	if slot == "Runners" then syncRunners(sled) end
	return id, state
end

-- одна штука из пары: уже стоит на санях, но прибавку даёт только пара (фонарь светит сразу).
-- id = nil — снять её; side: 1 справа, -1 слева. Модели Part<Имя>One и Part<Имя>OneL
function SledLook.setHalf(sled: Model, slot: string, id: string?, state: State?, side: number?)
	local old = sled:FindFirstChild("Half_" .. slot)
	if old then old:Destroy() end
	local s = side or 1
	sled:SetAttribute("HalfSide_" .. slot, if id then s else nil)
	sled:SetAttribute("HalfWear_" .. slot, if id then (state and state.Wear) or 100 else nil)
	sled:SetAttribute("HalfQ_" .. slot, if id then state and state.Q else nil)
	sled:SetAttribute("HalfWeld_" .. slot, if id and state and (state.Weld or 0) > 0 then true else nil)
	sled:SetAttribute("HalfId_" .. slot, id)
	local def = id and PARTS[id]
	local src = def and ((s < 0 and store:FindFirstChild(def.Model .. "OneL")) or store:FindFirstChild(def.Model .. "One"))
	if not src or not src:IsA("Model") then return end
	local m = mount(sled, src, "Half_" .. slot)
	if not m then return end
	tint(m, skinOf(sled))
	if id == "Lanterns" then addLights(m, sled.PrimaryPart :: BasePart, 1, s) elseif id == "DonutWheels" then addWheels(m, sled.PrimaryPart :: BasePart) end
	if SledLook.looksBent(state and state.Wear, state and state.Q) then setBent(m, true) end
end

-- что стоит в слоте от пары: id, состояние, сторона
function SledLook.half(sled: Model, slot: string): (string?, State, number)
	return sled:GetAttribute("HalfId_" .. slot) :: string?,
		{ Wear = sled:GetAttribute("HalfWear_" .. slot) :: number?, Q = sled:GetAttribute("HalfQ_" .. slot) :: number?,
			Weld = if sled:GetAttribute("HalfWeld_" .. slot) then 1 else nil },
		(sled:GetAttribute("HalfSide_" .. slot) :: number?) or 1
end

-- поставить запчасть: в слоте одна, старая снимается
function SledLook.install(sled: Model, id: string, state: State?): (boolean, string)
	local def = PARTS[id]
	if not def then return false, "Unknown part" end
	local source = store:FindFirstChild(def.Model)
	if not source or not source:IsA("Model") then return false, "No model for " .. id end
	local wear = (state and state.Wear) or 100
	local q = math.clamp((state and state.Q) or 1, D.MinQ, 1)
	if wear <= 0 then wear = D.BrokenWear end
	-- такая же деталь годится, только если она целее стоящей
	if sled:GetAttribute("Slot_" .. def.Slot) == id and wear <= ((sled:GetAttribute("Wear_" .. def.Slot) :: number?) or 100) then return false, "Already installed" end
	SledLook.remove(sled, def.Slot)
	local m = mount(sled, source, slotName(def.Slot))
	if not m then return false, "No sled base" end
	tint(m, skinOf(sled))
	local base = sled.PrimaryPart :: BasePart
	if id == "Lanterns" then addLights(m, base, def.Set.LightRange) elseif id == "Stove" then addFire(m, base) elseif id == "Propeller" then addEngine(m, base)
	elseif id == "Boiler" then addBoiler(m, base) elseif TEAM[id] then addTeam(m, base, TEAM[id]) elseif CANDY[id] then CANDY[id](m, base) end
	sled:SetAttribute("Slot_" .. def.Slot, id)
	sled:SetAttribute("Q_" .. def.Slot, if q < 1 then q else nil)
	sled:SetAttribute("Weld_" .. def.Slot, state and state.Weld)
	applyEffects(sled, def, 1, q)
	if def.Icon then sled:SetAttribute("Wear_" .. def.Slot, wear) end
	if Config.Motors[id] then sled:SetAttribute("Fuel", (state and state.Fuel) or Config.Engine.StartFuel) end
	if def.Slot == "Runners" then syncRunners(sled) end
	SledLook.bendAll(sled)
	return true, def.Title
end

-- сани на витрине лобби: полный набор деталей, фары не светят
function SledLook.showKit(sled: Model)
	for _, id in Config.Showcase do SledLook.install(sled, id) end
	setLights(sled, "Lights", false)
end

return SledLook
