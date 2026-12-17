--!strict
-- Внешний вид саней и запчасти. Физика остаётся на деталях SledTemplate (они скрыты),
-- модели из ServerStorage.Models.Sled привариваются к Base без массы и столкновений.
-- Состояния в модуле нет: всё хранится в атрибутах саней: Skin, Broken, Slot_<слот>,
-- Wear_<слот> (100 новая, 0 сломана), Broke_<слот>, Fuel.
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local SledLook = {}

local store = ServerStorage:WaitForChild("Models"):WaitForChild("Sled")
local SKINS: {[string]: any} = {}
for _, s in Config.Skins do SKINS[s.Id] = s end
local PARTS = Config.Parts :: {[string]: any}

local LOOK = "Look"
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
		end
	end
	m.Parent = sled
	return m
end

-- запчасти смоделированы в цветах Classic: перекрашиваем под текущий скин
local function tint(model: Model, skin: any)
	for _, d in model:GetChildren() do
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
	for _, d in look:GetChildren() do
		if d:IsA("BasePart") then
			local role = string.match(d.Name, "^%u%l+(%u%l+)$")
			if role == "Metal" or role == "Seat" then d.Transparency = if hide[role] or kitOff[role] then 1 else 0 end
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

-- пересобрать вид саней по атрибутам Skin и Broken
function SledLook.refresh(sled: Model)
	local skin = skinOf(sled)
	local name = if sled:GetAttribute("Broken") then "SleighBroken" else "Sleigh" .. skin.Id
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
		for _, d in look:GetChildren() do
			if d:IsA("BasePart") then
				local role = string.match(d.Name, "^%u%l+(%u%l+)$")
				if role == "Body" then d.Color = paint.Body; d.Material = paint.BodyMaterial
				elseif role == "Trim" then d.Color = paint.Trim; d.Material = Enum.Material.SmoothPlastic end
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
		if c:IsA("Model") and string.sub(c.Name, 1, 5) == "Part_" then tint(c, skin) end
	end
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

local function applyEffects(sled: Model, def: any, sign: number)
	for attr, k in (def.Mul or {}) :: {[string]: number} do
		local v = (sled:GetAttribute(attr) :: number?) or 1
		sled:SetAttribute(attr, if sign > 0 then v * k else v / k)
	end
	for attr, k in (def.Add or {}) :: {[string]: number} do
		sled:SetAttribute(attr, ((sled:GetAttribute(attr) :: number?) or 0) + k * sign)
		if attr == "MaxHP" then
			local hp = ((sled:GetAttribute("HP") :: number?) or 0) + k * sign
			sled:SetAttribute("HP", math.max(1, hp))
		end
	end
	for attr, v in (def.Set or {}) :: {[string]: any} do
		sled:SetAttribute(attr, if sign > 0 then v else nil)
	end
end

-- фары: два луча вперёд из фонарей на носу
local function addLights(m: Model, base: BasePart, range: number)
	local lamp = m:FindFirstChild("ClassicLamp")
	if not lamp or not lamp:IsA("BasePart") then return end
	for _, x in {-3, 3} do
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

function SledLook.setEngine(sled: Model, on: boolean)
	local m = sled:FindFirstChild(slotName("Engine"))
	local a = m and m:FindFirstChild("Exhaust", true)
	local s = a and a:FindFirstChildOfClass("Smoke")
	if s then s.Enabled = on end
end

---------------------------------------------------------------- износ
export type State = { Wear: number?, Fuel: number? }

local function setLights(sled: Model, slot: string, on: boolean)
	local m = sled:FindFirstChild(slotName(slot))
	if not m then return end
	for _, d in m:GetDescendants() do if d:IsA("SpotLight") then d.Enabled = on end end
end

local function breakSlot(sled: Model, slot: string, def: any)
	applyEffects(sled, def, -1)
	sled:SetAttribute("Broke_" .. slot, true)
	setLights(sled, slot, false)
end

-- изнашиваются только найденные детали (с Icon). На нуле деталь остаётся на месте, но без эффекта
function SledLook.wear(sled: Model, slot: string, amount: number)
	local id = sled:GetAttribute("Slot_" .. slot) :: string?
	local def = id and PARTS[id]
	if not def or not def.Icon or sled:GetAttribute("Broke_" .. slot) then return end
	local w = math.max(0, ((sled:GetAttribute("Wear_" .. slot) :: number?) or 100) - amount)
	sled:SetAttribute("Wear_" .. slot, w)
	if w <= 0 then breakSlot(sled, slot, def) end
end

function SledLook.fix(sled: Model, slot: string)
	local id = sled:GetAttribute("Slot_" .. slot) :: string?
	local def = id and PARTS[id]
	if not def or not def.Icon then return end
	sled:SetAttribute("Wear_" .. slot, 100)
	if sled:GetAttribute("Broke_" .. slot) then
		sled:SetAttribute("Broke_" .. slot, nil)
		applyEffects(sled, def, 1)
		setLights(sled, slot, true)
	end
end

-- снять запчасть из слота; возвращает её id и состояние (износ, топливо в баке)
function SledLook.remove(sled: Model, slot: string): (string?, State?)
	local id = sled:GetAttribute("Slot_" .. slot) :: string?
	if not id then return nil, nil end
	local state: State = { Wear = sled:GetAttribute("Wear_" .. slot) :: number? }
	local broke = sled:GetAttribute("Broke_" .. slot) == true
	if slot == "Engine" then
		state.Fuel = sled:GetAttribute("Fuel") :: number?
		sled:SetAttribute("Fuel", nil)
	end
	sled:SetAttribute("Wear_" .. slot, nil)
	sled:SetAttribute("Broke_" .. slot, nil)
	local m = sled:FindFirstChild(slotName(slot))
	if m then m:Destroy() end
	sled:SetAttribute("Slot_" .. slot, nil)
	local def = PARTS[id]
	if def and not broke then applyEffects(sled, def, -1) end
	if slot == "Runners" then syncRunners(sled) end
	return id, state
end

-- поставить запчасть: в слоте одна, старая снимается
function SledLook.install(sled: Model, id: string, state: State?): (boolean, string)
	local def = PARTS[id]
	if not def then return false, "Unknown part" end
	local source = store:FindFirstChild(def.Model)
	if not source or not source:IsA("Model") then return false, "No model for " .. id end
	local wear = (state and state.Wear) or 100
	-- такая же деталь годится, только если она целее стоящей
	if sled:GetAttribute("Slot_" .. def.Slot) == id and wear <= ((sled:GetAttribute("Wear_" .. def.Slot) :: number?) or 100) then return false, "Already installed" end
	SledLook.remove(sled, def.Slot)
	local m = mount(sled, source, slotName(def.Slot))
	if not m then return false, "No sled base" end
	tint(m, skinOf(sled))
	local base = sled.PrimaryPart :: BasePart
	if id == "Lanterns" then addLights(m, base, def.Set.LightRange) elseif id == "Stove" then addFire(m, base) elseif id == "Propeller" then addEngine(m, base) end
	sled:SetAttribute("Slot_" .. def.Slot, id)
	applyEffects(sled, def, 1)
	if def.Icon then sled:SetAttribute("Wear_" .. def.Slot, wear) end
	if id == "Propeller" then sled:SetAttribute("Fuel", (state and state.Fuel) or Config.Engine.StartFuel) end
	if wear <= 0 then breakSlot(sled, def.Slot, def) end
	if def.Slot == "Runners" then syncRunners(sled) end
	return true, def.Title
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

return SledLook
