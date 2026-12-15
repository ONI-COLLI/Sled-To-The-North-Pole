--!strict
-- Физические предметы (как в The Long Drive): кирка, топор, суп, дрова, ремкомплект.
-- Их можно схватить (предмет висит в руках перед камерой), использовать, бросить
-- или прикрепить к саням в любом месте. При сильной аварии прикреплённое отрывается.
-- Предмет в руках двигает клиент держащего (он владеет физикой предмета) через AlignPosition/AlignOrientation.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Ragdoll = require(script.Parent.RagdollService)
local C = Config.Cargo
local ITEMS = C.Items :: {[string]: any}
local Remotes = ReplicatedStorage.Remotes
local rng = Random.new()

-- где лежат стартовые вещи в багажнике (относительно Base саней)
local START_POS = {
	Vector3.new(-1.4, 0.4, 10.0), Vector3.new(1.4, 0.4, 10.0),
	Vector3.new(-1.4, 0.4, 11.8), Vector3.new(1.4, 0.4, 11.8),
	Vector3.new(-1.4, 0.4, 13.4), Vector3.new(1.4, 0.4, 13.4),
}

local held: {[Player]: Model} = {}

---------------------------------------------------------------- модели
local WOODC = Color3.fromRGB(120, 78, 46)
local METALC = Color3.fromRGB(150, 158, 168)
local CYL = CFrame.Angles(0, 0, math.pi / 2)
local function bit(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then p.Shape = shape end
	p.Anchored = false; p.CanCollide = false; p.CanTouch = false; p.CanQuery = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- модель стоит на (0,0,0); все части приварены к Handle
local function buildItem(id: string, parent: Instance): BasePart
	local h: BasePart
	if id == "Pickaxe" then
		h = bit(parent, "Handle", Vector3.new(0.4, 0.4, 3), CFrame.new(0, 0.2, 0), WOODC, Enum.Material.Wood)
		bit(parent, "Head", Vector3.new(2.4, 0.45, 0.5), CFrame.new(0, 0.2, -1.3), METALC, Enum.Material.Metal)
	elseif id == "Axe" then
		h = bit(parent, "Handle", Vector3.new(0.4, 0.4, 3), CFrame.new(0, 0.2, 0), WOODC, Enum.Material.Wood)
		bit(parent, "Blade", Vector3.new(0.3, 1.2, 1.1), CFrame.new(0, 0.6, -1.2), METALC, Enum.Material.Metal)
	elseif id == "Food" then
		h = bit(parent, "Handle", Vector3.new(0.7, 1.3, 1.3), CFrame.new(0, 0.35, 0) * CYL, Color3.fromRGB(198, 40, 40), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		bit(parent, "Soup", Vector3.new(0.1, 1.1, 1.1), CFrame.new(0, 0.71, 0) * CYL, Color3.fromRGB(255, 167, 38), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	elseif id == "Firewood" then
		h = bit(parent, "Handle", Vector3.new(2.2, 0.6, 0.6), CFrame.new(0, 0.3, 0) * CFrame.Angles(0, math.pi / 2, 0), WOODC, Enum.Material.Wood, Enum.PartType.Cylinder)
		bit(parent, "Log", Vector3.new(2.2, 0.55, 0.55), CFrame.new(0.5, 0.3, 0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(96, 62, 38), Enum.Material.Wood, Enum.PartType.Cylinder)
		bit(parent, "Log", Vector3.new(2.2, 0.55, 0.55), CFrame.new(0.25, 0.75, 0) * CFrame.Angles(0, math.pi / 2, 0), WOODC, Enum.Material.Wood, Enum.PartType.Cylinder)
	else -- Kit
		h = bit(parent, "Handle", Vector3.new(1.4, 0.9, 1), CFrame.new(0, 0.45, 0), Color3.fromRGB(229, 57, 53))
		bit(parent, "CrossA", Vector3.new(0.7, 0.2, 0.92), CFrame.new(0, 0.91, 0), Color3.new(1, 1, 1))
		bit(parent, "CrossB", Vector3.new(0.2, 0.2, 0.7), CFrame.new(0, 0.91, 0) * CFrame.Angles(0, math.pi / 2, 0), Color3.new(1, 1, 1))
	end
	h.CanCollide = true
	for _, p in parent:GetChildren() do
		if p:IsA("BasePart") and p ~= h then
			local w = Instance.new("WeldConstraint"); w.Part0 = h; w.Part1 = p; w.Parent = p
		end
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
	local bb = Instance.new("BillboardGui"); bb.Name = "Marker"; bb.Size = UDim2.fromOffset(34, 34); bb.StudsOffset = Vector3.new(0, 2.5, 0)
	bb.AlwaysOnTop = true; bb.MaxDistance = 90; bb.Enabled = false; bb.Parent = h
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundColor3 = Color3.fromRGB(255, 160, 0); t.TextScaled = true
	t.Font = Enum.Font.FredokaOne; t.Text = ITEMS[id].Icon; t.Parent = bb
	local uc = Instance.new("UICorner"); uc.CornerRadius = UDim.new(1, 0); uc.Parent = t
	m:SetAttribute("ItemId", id)
	CollectionService:AddTag(m, "Prop")
	return m
end

---------------------------------------------------------------- крепление к саням
local function weldTo(m: Model, base: BasePart)
	local h = m.PrimaryPart :: BasePart
	for _, p in partsOf(m) do p.Massless = true; p.CanCollide = false end
	local w = Instance.new("WeldConstraint"); w.Name = "PropWeld"; w.Part0 = base; w.Part1 = h; w.Parent = h
	m:SetAttribute("Attached", true)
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
	if not m or not m.Parent then return nil end
	local h = m.PrimaryPart :: BasePart
	for _, n in {"HoldPos", "HoldRot", "HoldAtt"} do
		local x = h:FindFirstChild(n); if x then x:Destroy() end
	end
	m:SetAttribute("Holder", nil)
	h.CanCollide = true
	return m
end

local function grab(p: Player, m: Model)
	local h = m.PrimaryPart
	local root = rootOf(p)
	local char = p.Character
	if not h or not root or not char or not m:IsDescendantOf(workspace) then return end
	if m:GetAttribute("Holder") or Ragdoll.isRagdolled(char) or char:GetAttribute("Frozen") then return end
	if (h.Position - root.Position).Magnitude > C.GrabRange + 4 then return end
	if held[p] then release(p) end
	if m:GetAttribute("Attached") then unweld(m) end
	h.Anchored = false
	for _, part in partsOf(m) do part.CanCollide = false; part.Massless = false end
	local att = Instance.new("Attachment"); att.Name = "HoldAtt"; att.Parent = h
	local ap = Instance.new("AlignPosition"); ap.Name = "HoldPos"; ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = att; ap.Responsiveness = 120; ap.MaxForce = 1e6; ap.MaxVelocity = 400; ap.Position = h.Position; ap.Parent = h
	local ao = Instance.new("AlignOrientation"); ao.Name = "HoldRot"; ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att; ao.Responsiveness = 80; ao.MaxTorque = 1e6; ao.CFrame = h.CFrame; ao.Parent = h
	m.Parent = sectionFolder()
	m:SetAttribute("Holder", p.UserId)
	setLoose(m, false)
	held[p] = m
	pcall(function() h:SetNetworkOwner(p) end)
end

local function drop(p: Player, vel: Vector3?)
	local m = release(p)
	if not m then return end
	local h = m.PrimaryPart :: BasePart
	if vel then
		local v = if vel.Magnitude > C.ThrowSpeed + 90 then vel.Unit * (C.ThrowSpeed + 90) else vel
		h.AssemblyLinearVelocity = v
	end
	setLoose(m, true)
	task.delay(4, function()
		if h.Parent and not m:GetAttribute("Holder") and not m:GetAttribute("Attached") then
			pcall(function() h:SetNetworkOwnershipAuto() end)
		end
	end)
end

local function attach(p: Player)
	local m = held[p]
	local base = sledBase()
	if not m or not m.PrimaryPart or not base then return end
	if not inAttachZone(base, m.PrimaryPart.Position) then
		notify(p, "Bring it closer to the sled to attach it", "warn")
		return
	end
	release(p)
	m.PrimaryPart.AssemblyLinearVelocity = base.AssemblyLinearVelocity
	weldTo(m, base)
	m.Parent = base.Parent
end

---------------------------------------------------------------- завалы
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

local function breakBarrier(b: Model, who: Player)
	CollectionService:RemoveTag(b, "Barrier")
	local hint = b:FindFirstChild("Hint"); if hint then hint:Destroy() end
	local cf = b:GetBoundingBox()
	for _, p in b:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-20, 20), rng:NextNumber(25, 45), rng:NextNumber(-20, 20))
			p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(-5, 5), rng:NextNumber(-5, 5))
		end
	end
	Debris:AddItem(b, 2.5)
	if b:GetAttribute("Kind") == "Boulder" then
		local scrap = rng:NextInteger(C.BoulderScrap[1], C.BoulderScrap[2])
		RunState.addScrap(scrap)
		Remotes.Notify:FireAllClients(("%s smashed the rocks! +%d ⚙ scrap"):format(who.DisplayName, scrap), "good")
	else
		local m = makeProp("Firewood", cf + Vector3.new(0, 4, 0))
		m.Parent = sectionFolder()
		setLoose(m, true)
		;(m.PrimaryPart :: BasePart).AssemblyLinearVelocity = Vector3.new(0, 20, 0)
		Remotes.Notify:FireAllClients(who.DisplayName .. " chopped the logs! Free 🔥 firewood", "good")
	end
end

---------------------------------------------------------------- использование
local lastUse: {[Player]: number} = {}
local fires: {[Player]: Model} = {}

local function placeFire(p: Player, pos: Vector3)
	local old = fires[p]; if old then old:Destroy() end
	local m = Instance.new("Model"); m.Name = "PlacedFire"
	for i = 0, 2 do
		local l = Instance.new("Part"); l.Shape = Enum.PartType.Cylinder; l.Size = Vector3.new(4, 0.9, 0.9)
		l.CFrame = CFrame.new(pos + Vector3.new(0, 0.45, 0)) * CFrame.Angles(0, i * math.pi / 3, 0)
		l.Color = Color3.fromRGB(96, 62, 38); l.Material = Enum.Material.Wood; l.Anchored = true; l.CanCollide = false; l.Parent = m
	end
	local e = Instance.new("Part"); e.Name = "Ember"; e.Size = Vector3.new(2, 0.6, 2); e.CFrame = CFrame.new(pos + Vector3.new(0, 0.9, 0))
	e.Color = Color3.fromRGB(255, 140, 40); e.Material = Enum.Material.Neon; e.Anchored = true; e.CanCollide = false; e.Parent = m
	local f = Instance.new("Fire"); f.Size = 6; f.Heat = 9; f.Parent = e
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 170, 80); l.Range = 26; l.Brightness = 2; l.Parent = e
	CollectionService:AddTag(e, "Campfire")
	m.Parent = sectionFolder()
	fires[p] = m
	task.delay(ITEMS.Firewood.FireTime, function()
		if m.Parent then
			CollectionService:RemoveTag(e, "Campfire")
			f.Enabled = false
			l.Enabled = false
			Debris:AddItem(m, 3)
		end
	end)
end

local function consume(p: Player)
	local m = release(p)
	if m then m:Destroy() end
end

local function use(p: Player)
	local now = os.clock()
	if (lastUse[p] or 0) > now then return end
	lastUse[p] = now + 0.45
	local m = held[p]
	local char = p.Character
	local root = rootOf(p)
	if not m or not char or not root or char:GetAttribute("Frozen") then return end
	local id = m:GetAttribute("ItemId") :: string
	local def = ITEMS[id]
	if def.Breaks then
		local b = nearestBarrier(root.Position, 9)
		if not b then
			notify(p, ("%s Walk up to a %s and click to hit it"):format(def.Icon, if def.Breaks == "Boulder" then "rock pile" else "log pile"))
			return
		end
		if b:GetAttribute("Kind") ~= def.Breaks then
			notify(p, "Rocks need a ⛏ Pickaxe, logs need a 🪓 Axe", "warn")
			return
		end
		local hp = ((b:GetAttribute("HP") :: number?) or 1) - 1
		b:SetAttribute("HP", hp)
		Remotes.WolfAlert:FireAllClients("hit", root.Position)
		if hp <= 0 then breakBarrier(b, p) else notify(p, ("%s %d more hits"):format(def.Icon, hp)) end
	elseif id == "Food" then
		p:SetAttribute("Warmth", math.min(Config.Warmth.Max, ((p:GetAttribute("Warmth") :: number?) or 0) + def.Warmth))
		consume(p)
		Remotes.Notify:FireAllClients(p.DisplayName .. " ate hot soup 🍲 +warmth", "good")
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
		Remotes.Notify:FireAllClients(p.DisplayName .. " made a campfire 🔥 Wolves stay away!", "good")
	elseif id == "Kit" then
		local s = RunState.sled()
		local base = s and s.PrimaryPart
		if not s or not base or (base.Position - root.Position).Magnitude > 18 then notify(p, "Go to the sled to repair it", "warn") return end
		if s:GetAttribute("Broken") then notify(p, "The sled is broken: hold E next to it to fix it first", "warn") return end
		local maxHp = (s:GetAttribute("MaxHP") :: number?) or 100
		local hp = (s:GetAttribute("HP") :: number?) or 0
		if hp >= maxHp then notify(p, "The sled is already fine") return end
		s:SetAttribute("HP", math.min(maxHp, hp + def.Repair))
		consume(p)
		Remotes.Notify:FireAllClients(p.DisplayName .. " used a repair kit 🔧 +" .. def.Repair .. " HP", "good")
	end
end

---------------------------------------------------------------- запросы клиента
local lastCall: {[Player]: number} = {}
Remotes.PropAction.OnServerEvent:Connect(function(p: Player, action: any, arg: any)
	local now = os.clock()
	if (lastCall[p] or 0) > now then return end
	lastCall[p] = now + 0.12
	if action == "grab" then
		if typeof(arg) == "Instance" and arg:IsA("Model") and CollectionService:HasTag(arg, "Prop") then grab(p, arg) end
	elseif action == "drop" then
		drop(p, if typeof(arg) == "Vector3" then arg else nil)
	elseif action == "attach" then
		attach(p)
	elseif action == "use" then
		use(p)
	end
end)

---------------------------------------------------------------- сани: стартовый груз и аварии
local function setupSled(s: Instance)
	if not s:IsA("Model") or s.Name ~= "Sled" then return end
	local base = s.PrimaryPart
	if not base then return end
	for i, id in C.Start do
		local m = makeProp(id, base.CFrame * CFrame.new(START_POS[i]) * CFrame.Angles(0, if i % 2 == 0 then 0.3 else -0.3, 0))
		weldTo(m, base)
		m.Parent = s
	end
end

RunState.SledCrashed.Event:Connect(function(impact: number, vel: Vector3)
	local base = sledBase()
	if not base or impact < C.SpillImpact or rng:NextNumber() > C.SpillChance then return end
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

-- ящики иногда дают предмет: он выпрыгивает на ящик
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
	if rng:NextNumber() > C.CrateItemChance then return end
	local id = weightedPick(C.CrateItems)
	local m = makeProp(id, crate.CFrame + Vector3.new(0, crate.Size.Y / 2 + 1.5, 0))
	m.Parent = sectionFolder()
	setLoose(m, true)
	;(m.PrimaryPart :: BasePart).AssemblyLinearVelocity = Vector3.new(0, 18, 0)
	Remotes.Notify:FireAllClients(("%s found %s %s!"):format(p.DisplayName, ITEMS[id].Icon, ITEMS[id].Title), "good")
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
			if not m.Parent or not h or not root or not hum or hum.Health <= 0 then
				release(p)
			elseif Ragdoll.isRagdolled(char :: Model) or (char :: Model):GetAttribute("Frozen") or (h.Position - root.Position).Magnitude > 30 then
				drop(p, root.AssemblyLinearVelocity + Vector3.new(0, 15, 0))
			end
		end
	end
end)

RunState.RunReset.Event:Connect(function()
	table.clear(held)
	-- новые сани уже созданы со стартовым грузом — его не трогаем
	local sled = RunState.sled()
	for _, m in CollectionService:GetTagged("Prop") do
		if not (sled and m:IsDescendantOf(sled)) then m:Destroy() end
	end
	for _, f in fires do f:Destroy() end
	table.clear(fires)
end)
Players.PlayerRemoving:Connect(function(p)
	release(p)
	lastUse[p] = nil; lastCall[p] = nil
	local f = fires[p]; if f then f:Destroy(); fires[p] = nil end
end)

for _, s in CollectionService:GetTagged("Sled") do task.spawn(setupSled, s) end
CollectionService:GetInstanceAddedSignal("Sled"):Connect(setupSled)
