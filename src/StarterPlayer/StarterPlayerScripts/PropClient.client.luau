--!strict
-- Предметы на клиенте: подсветка при наведении, предмет в руках перед камерой,
-- взмах при ударе, бросок и крепление к саням.
-- ЛКМ: взять / использовать / выстрелить · T: перезарядить · F: прикрепить к саням · G: бросить
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Shared.Config)
local WeaponFx = require(ReplicatedStorage.Shared:WaitForChild("WeaponFx"))
local Grip = require(ReplicatedStorage.Shared:WaitForChild("Grip"))
local Trees = require(ReplicatedStorage.Shared:WaitForChild("Trees"))
local C = Config.Cargo
local ITEMS = C.Items :: {[string]: any}
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PropAction = Remotes:WaitForChild("PropAction") :: RemoteEvent
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
local grabAction = ctx:WaitForChild("GrabUse") :: InputAction
local dropAction = ctx:WaitForChild("DropItem") :: InputAction
local attachAction = ctx:WaitForChild("AttachItem") :: InputAction
-- действия перезарядки в PlayerContext нет, делаем его по образцу броска.
-- Клавиша T: R у водителя занята (SledContext.ResetSled)
local reloadAction = (ctx:FindFirstChild("ReloadGun") or dropAction:Clone()) :: InputAction
if not reloadAction.Parent then
	reloadAction.Name = "ReloadGun"
	;(reloadAction:FindFirstChild("KeyboardBinding") :: InputBinding).KeyCode = Enum.KeyCode.T
	;(reloadAction:FindFirstChild("GamepadBinding") :: InputBinding).KeyCode = Enum.KeyCode.DPadLeft
	reloadAction.Parent = ctx
end
-- прицеливание из оружия: ПКМ / L2 (у пустых рук ПКМ толкает сани, PushClient)
local aimAction = (ctx:FindFirstChild("AimGun") or dropAction:Clone()) :: InputAction
if not aimAction.Parent then
	aimAction.Name = "AimGun"
	;(aimAction:FindFirstChild("KeyboardBinding") :: InputBinding).KeyCode = Enum.KeyCode.MouseRightButton
	;(aimAction:FindFirstChild("GamepadBinding") :: InputBinding).KeyCode = Enum.KeyCode.ButtonL2
	aimAction.Parent = ctx
end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local hovered: Model? = nil
local hoverAt: Vector3? = nil -- куда попал прицел на предмете: за это место его и возьмут
local holding: Model? = nil
local swing = 0 -- 0..1, анимация взмаха
local grabbedAt = 0
-- взятый предмет плавно летит от того места, где лежал, к руке
local FLY_TIME = 0.3
local flyOf: Model? = nil
local flyFrom = Vector3.zero
local flyAt = 0
local kick = 0 -- 0..1, отдача
local nextShot = 0
local hitFlash = 0 -- точка прицела краснеет при попадании
local triggerDown = false -- ЛКМ зажата: автомат стреляет очередью
local aimDown = false
local aimT = 0 -- 0..1, насколько вскинуто к глазу

-- обводка предмета под прицелом: один контур по силуэту
local outline = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Outline")).new(nil, 0.6)

local gui = Instance.new("ScreenGui"); gui.Name = "PropHud"; gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local Ui = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui"))
-- подсказка простым текстом прямо над предметом: под прицелом — «взять», в руках — что с ним можно сделать
local tag = Instance.new("ScreenGui"); tag.Name = "PropTag"; tag.ResetOnSpawn = false; tag.DisplayOrder = 3; tag.IgnoreGuiInset = true
tag.Enabled = false; tag.Parent = player:WaitForChild("PlayerGui")
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 0); hint.Size = UDim2.fromOffset(520, 60); hint.Position = UDim2.new(0.5, 0, 0.5, 40) -- под прицелом по центру
hint.TextYAlignment = Enum.TextYAlignment.Top; hint.TextWrapped = true
hint.BackgroundTransparency = 1; hint.Font = Enum.Font.FredokaOne; hint.TextSize = 24
hint.TextColor3 = Color3.fromRGB(255, 226, 140); hint.TextStrokeColor3 = Color3.fromRGB(10, 22, 44); hint.TextStrokeTransparency = 0.2
hint.Text = ""; hint:SetAttribute("NoSkin", true); hint.Parent = tag
-- поставить подсказку над предметом (nil — убрать)
local function tagOn(target: Instance?, text: string, at: Vector3?)
	Ui.setText(hint, text)
	local pos: Vector3? = if at and target then at + Vector3.yAxis * 0.6 else nil -- над точкой под прицелом
	if pos then
	elseif target and target:IsA("Model") then
		local cf, size = target:GetBoundingBox()
		pos = cf.Position + Vector3.yAxis * (size.Y / 2 + 0.25)
	elseif target and target:IsA("BasePart") then
		pos = target.Position + Vector3.yAxis * (target.Size.Y / 2 + 0.25)
	end
	local cam = workspace.CurrentCamera
	local sp, onScreen = Vector3.zero, false
	if pos then sp, onScreen = cam:WorldToViewportPoint(pos) end
	tag.Enabled = onScreen and text ~= ""
end
-- точка прицела от первого лица
local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5); dot.Position = UDim2.fromScale(0.5, 0.5); dot.Size = UDim2.fromOffset(6, 6)
dot.BackgroundColor3 = Color3.new(1, 1, 1); dot.BorderSizePixel = 0
dot:SetAttribute("NoSkin", true) -- сплошная точка, без рамки общего стиля
dot.Parent = gui
local dotEdge = Instance.new("UIStroke"); dotEdge.Thickness = 1.5; dotEdge.Color = Color3.fromRGB(10, 22, 44); dotEdge.Transparency = 0.35; dotEdge.Parent = dot
local dc = Instance.new("UICorner"); dc.CornerRadius = UDim.new(1, 0); dc.Parent = dot
-- оптика: круг обзора, вокруг чёрное (толстая обводка круга), перекрестие
local scope = Instance.new("Frame")
scope.AnchorPoint = Vector2.new(0.5, 0.5); scope.Position = UDim2.fromScale(0.5, 0.5); scope.Size = UDim2.fromScale(0.86, 0.86)
scope.SizeConstraint = Enum.SizeConstraint.RelativeYY; scope.BackgroundTransparency = 1; scope.Visible = false
scope:SetAttribute("NoSkin", true); scope.Parent = gui
do
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.5, 0); c.Parent = scope
	local st = Instance.new("UIStroke"); st.Thickness = 2400; st.Color = Color3.new(0, 0, 0); st.Parent = scope
	for _, v in {{UDim2.new(1, 0, 0, 2), UDim2.fromScale(0.5, 0.5)}, {UDim2.new(0, 2, 1, 0), UDim2.fromScale(0.5, 0.5)}} do
		local l = Instance.new("Frame"); l.AnchorPoint = Vector2.new(0.5, 0.5); l.Size = v[1]; l.Position = v[2]
		l.BackgroundColor3 = Color3.new(0, 0, 0); l.BackgroundTransparency = 0.15; l.BorderSizePixel = 0; l:SetAttribute("NoSkin", true); l.Parent = scope
	end
	local ring = Instance.new("UIStroke"); ring.Thickness = 3; ring.Color = Color3.fromRGB(20, 20, 20)
	local inner = Instance.new("Frame"); inner.AnchorPoint = Vector2.new(0.5, 0.5); inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromScale(0.08, 0.08); inner.BackgroundTransparency = 1; inner:SetAttribute("NoSkin", true); inner.Parent = scope
	local ic = Instance.new("UICorner"); ic.CornerRadius = UDim.new(0.5, 0); ic.Parent = inner
	ring.Parent = inner
end

local function firstPerson(): boolean
	return player:GetAttribute("FirstPerson") ~= false
end
local function rootOf(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function keyName(action: InputAction): string
	local b = action:FindFirstChild("KeyboardBinding") :: InputBinding?
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then b = action:FindFirstChild("GamepadBinding") :: InputBinding? end
	if not b then return "?" end
	if b.KeyCode == Enum.KeyCode.MouseLeftButton then return "LMB" end
	if b.KeyCode == Enum.KeyCode.MouseRightButton then return "RMB" end
	return UserInputService:GetStringForKeyCode(b.KeyCode) ~= "" and UserInputService:GetStringForKeyCode(b.KeyCode) or b.KeyCode.Name
end

-- на что смотрит игрок: центр экрана от первого лица, курсор — от третьего
local function aimRay(): Ray
	if firstPerson() or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		return camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
	end
	local mp = UserInputService:GetMouseLocation()
	return camera:ViewportPointToRay(mp.X, mp.Y)
end
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Include
-- в руках деталь саней: ЛКМ её ставит (Interact), предметы рядом не берём и не подсвечиваем
local function carriesPart(): boolean
	local c = player.Character
	for _, m in (if c then c:GetChildren() else {}) do
		if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) and not m:GetAttribute("Flying") then return true end
	end
	return false
end
local function findHover(root: BasePart): Model?
	if carriesPart() then return nil end
	local list = {}
	for _, m in CollectionService:GetTagged("Prop") do
		if not m:GetAttribute("Holder") then table.insert(list, m) end
	end
	if #list == 0 then return nil end
	castParams.FilterDescendantsInstances = list
	local ray = aimRay()
	local camDist = (camera.CFrame.Position - root.Position).Magnitude
	local hit = workspace:Spherecast(ray.Origin, 0.6, ray.Direction * math.min(C.GrabRange + camDist, 500), castParams)
	if not hit then return nil end
	local m = hit.Instance:FindFirstAncestorOfClass("Model")
	if not m or not CollectionService:HasTag(m, "Prop") then return nil end
	if (hit.Position - root.Position).Magnitude > C.GrabRange then return nil end
	hoverAt = hit.Position
	return m
end

local function inAttachZone(pos: Vector3): boolean
	local sled = workspace:FindFirstChild("Sled") :: Model?
	local base = sled and sled.PrimaryPart
	if not base then return false end
	local lp = base.CFrame:PointToObjectSpace(pos)
	local z = C.AttachZone
	return lp.X >= z.Min.X and lp.X <= z.Max.X and lp.Y >= z.Min.Y and lp.Y <= z.Max.Y and lp.Z >= z.Min.Z and lp.Z <= z.Max.Z
end

-- предмет в руках касается саней (или прицепа) — F прикрепит его прямо тут
local touchParams = OverlapParams.new()
touchParams.FilterType = Enum.RaycastFilterType.Include
local function touchingSled(m: Model): boolean
	local sled = workspace:FindFirstChild("Sled") :: Model?
	if not sled then return false end
	touchParams.FilterDescendantsInstances = { sled }
	local cf, size = m:GetBoundingBox()
	for _, d in workspace:GetPartBoundsInBox(cf, size + Vector3.one * 0.8, touchParams) do
		local owner = d:FindFirstAncestorWhichIsA("Model")
		if d.Name ~= "PushWall" and (d.Transparency < 0.95 or d.CanCollide) and not (owner and owner:GetAttribute("ItemId")) then return true end
	end
	return false
end

-- как держать предмет в руках
local GRIP: {[string]: CFrame} = {
	-- инструмент повёрнут ребром: лезвие смотрит вперёд, по удару
	Pickaxe = CFrame.Angles(math.rad(65), math.rad(-15), 0) * CFrame.Angles(0, 0, math.rad(90)),
	Axe = CFrame.Angles(math.rad(65), math.rad(-15), 0) * CFrame.Angles(0, 0, math.rad(90)),
	Fish = CFrame.Angles(0, math.rad(60), 0),
	Firewood = CFrame.Angles(0, math.rad(20), 0),
	Shovel = CFrame.Angles(math.rad(50), math.rad(-15), 0), -- лопастью вверх: иначе вся лопата за кистью
	Ammo = CFrame.Angles(0, math.rad(-20), 0),
	FuelCan = CFrame.Angles(0, math.rad(-25), 0),
	Torch = CFrame.Angles(math.rad(-15), 0, math.rad(-8)),
	Dynamite = CFrame.Angles(math.rad(25), math.rad(-20), 0),
	GingerMan = CFrame.Angles(0, math.rad(180), 0), -- лицом к игроку
	Donut = CFrame.Angles(math.rad(70), 0, 0),
	StickyGum = CFrame.Angles(math.rad(20), math.rad(20), 0),
}
-- лёгкие вещи (факел, еда) в руке без столкновений, чтобы не дрожали и не подбрасывали игрока. Чтобы они при этом
-- не проходили сквозь стены, деревья и сани, руку подтягиваем: коробку вещи ведём от тела вперёд, потом по высоте
local clearParams = RaycastParams.new()
clearParams.FilterType = Enum.RaycastFilterType.Exclude
clearParams.RespectCanCollide = true
clearParams.CollisionGroup = "Carried" -- те же преграды, что у тяжёлых вещей в руках
local pulled = 0 -- на сколько studs рука сейчас подтянута
local function clearOf(root: BasePart, char: Model, item: Model, target: CFrame, size: Vector3, dt: number): CFrame
	clearParams.FilterDescendantsInstances = { char, item }
	local box = size
	local tp, rp = target.Position, root.Position
	local from = Vector3.new(rp.X, math.max(tp.Y, rp.Y - 2.8 + size.Y / 2), rp.Z)
	local out = Vector3.new(tp.X - rp.X, 0, tp.Z - rp.Z)
	local far = out.Magnitude
	if far < 0.05 then return target end
	-- начинаем чуть позади тела: наклонённая вещь у самой стены иначе стартует уже внутри неё, и луч стену не видит
	local BACK = 0.6
	local hit = workspace:Blockcast(target.Rotation + (from - out.Unit * BACK), box, out.Unit * (far + BACK + 0.1), clearParams)
	local need = if hit then math.max(0, far - math.max(0.35, hit.Distance - BACK - 0.1)) else 0
	-- к телу — сразу, обратно — плавно
	pulled = if need > pulled then need else math.max(need, pulled - dt * 8)
	local at = from + out.Unit * math.max(0.35, far - pulled)
	local dy = tp.Y - at.Y
	if math.abs(dy) > 0.01 then
		local v = workspace:Blockcast(target.Rotation + at, box, Vector3.yAxis * dy, clearParams)
		at += Vector3.yAxis * (if v then math.sign(dy) * math.max(0, v.Distance - 0.05) else dy)
	end
	return target.Rotation + at
end

local USE_TEXT: {[string]: string} = {
	Food = "eat", Fish = "eat", Beans = "eat", Cocoa = "drink", Chocolate = "eat", Firewood = "make a fire", Shovel = "knock ice off the runners", FuelCan = "refuel the motor", Battery = "charge the motor", Meat = "eat", Dynamite = "light and throw",
}

---------------------------------------------------------------- стрельба
-- волк — коробка вокруг тела и головы (их части не ловят лучи), с небольшим запасом
local WOLF_C, WOLF_H = Vector3.new(0, -0.1, -0.7), Vector3.new(1.3, 2.2, 3.5)
local function wolfOnRay(origin: Vector3, dir: Vector3, maxDist: number): (Model?, number)
	local folder = workspace:FindFirstChild("Wolves")
	local best: Model?, bestD = nil, maxDist
	if not folder then return nil, maxDist end
	for _, w in folder:GetChildren() do
		local body = w:IsA("Model") and w.PrimaryPart
		if body and not w:GetAttribute("Dead") then
			local k = body.Size.Z / 4 -- альфа и олени крупнее волка
			local o = body.CFrame:PointToObjectSpace(origin) - WOLF_C * k
			local d = body.CFrame:VectorToObjectSpace(dir)
			local t0, t1 = 0, bestD
			for _, a in {"X", "Y", "Z"} do
				local oa, da, ha = (o :: any)[a], (d :: any)[a], (WOLF_H :: any)[a] * k
				if math.abs(da) < 1e-6 then
					if math.abs(oa) > ha then t1 = -1 end
				else
					local a0, a1 = (-ha - oa) / da, (ha - oa) / da
					t0 = math.max(t0, math.min(a0, a1)); t1 = math.min(t1, math.max(a0, a1))
				end
			end
			if t0 <= t1 then best, bestD = w :: Model, t0 end
		end
	end
	return best, bestD
end

local shotParams = RaycastParams.new()
shotParams.FilterType = Enum.RaycastFilterType.Exclude
-- до чего долетит пуля: невидимые триггеры, сани и люди не мешают
local function worldDistance(origin: Vector3, dir: Vector3, range: number): number
	local skip: {Instance} = {camera}
	for _, n in {"Sled", "Wolves"} do local x = workspace:FindFirstChild(n); if x then table.insert(skip, x) end end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	if holding then table.insert(skip, holding) end
	for _ = 1, 6 do
		shotParams.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(origin, dir * range, shotParams)
		if not hit then return range end
		if hit.Instance:IsA("Terrain") or hit.Instance.Transparency < 0.95 then return hit.Distance end
		table.insert(skip, hit.Instance)
	end
	return range
end

local function fire(gun: Model, h: BasePart, def: any, root: BasePart)
	local now = os.clock()
	if now < nextShot or gun:GetAttribute("Reloading") then return end
	nextShot = now + def.Cooldown
	local id = gun:GetAttribute("ItemId") :: string
	if ((gun:GetAttribute("Ammo") :: number?) or 0) <= 0 then
		WeaponFx.sound("Click")
		PropAction:FireServer("reload")
		return
	end
	local ray = aimRay()
	local dir = ray.Direction.Unit
	-- камера от третьего лица висит за спиной: луч начинаем у игрока
	local origin = ray.Origin + dir * math.max(0, (root.Position - ray.Origin):Dot(dir))
	local ends, hits = {}, {}
	local aim = CFrame.lookAt(Vector3.zero, dir)
	for _ = 1, def.Pellets do
		-- прицельно (ПКМ) разброс втрое меньше
		local r, a = math.rad(def.Spread * (1 - 0.65 * aimT)) * math.sqrt(math.random()), math.random() * math.pi * 2
		local pd = (aim * CFrame.Angles(math.sin(a) * r, math.cos(a) * r, 0)).LookVector
		local wolf, dist = wolfOnRay(origin, pd, worldDistance(origin, pd, def.Range))
		table.insert(ends, origin + pd * dist)
		if wolf then table.insert(hits, wolf) end
	end
	kick = 1
	if #hits > 0 then hitFlash = 1 end
	local _, size = gun:GetBoundingBox()
	WeaponFx.shot(id, h.Position + h.CFrame.LookVector * size.Z / 2 + h.CFrame.UpVector * 0.35, ends, true)
	PropAction:FireServer("use", { Dir = dir, From = origin, Ends = ends, Hits = hits })
end

local function onGunFx(kind: string, a: any, b: any, c: any)
	if kind == "shot" then WeaponFx.shot(a, b, c, false)
	elseif kind == "boom" then WeaponFx.boom(a, b)
	elseif kind == "chop" then Trees.chop(a, b)
	elseif kind == "fall" then Trees.fall(a, b, c)
	elseif kind == "mine" then
		-- a — место камня, b — половина его ширины, c — раскололся
		WeaponFx.puff(a + Vector3.new(0, b * 0.6, 0), if c then 14 else 5, if c then b * 0.4 else 0.6, Color3.fromRGB(190, 200, 214))
		if c then WeaponFx.sound("Debris", a, 1.2) end
	elseif kind == "reload" then WeaponFx.sound("Reload", if a == player then nil else b, 1, c) end
end
task.spawn(function() (Remotes:WaitForChild("GunFx") :: RemoteEvent).OnClientEvent:Connect(onGunFx) end)

-- дерево или камень, по которому придётся удар: ищем не каждый кадр, деревьев сотни
local tree: Model? = nil
local treeAt = 0
-- вблизи крона закрывает весь вид: ветки дерева, которое рубишь, только для себя полупрозрачные
local seeThrough: Model? = nil
local function setSeeThrough(t: Model?)
	if t == seeThrough then return end
	for _, m in {seeThrough or false, t or false} do
		if m then
			for _, d in (m :: Model):GetDescendants() do
				if d:IsA("BasePart") and (d.Name == "Needles" or d.Name == "Snow") then d.LocalTransparencyModifier = if m == t then 0.75 else 0 end
			end
		end
	end
	seeThrough = t
end
local function findTree(root: BasePart, tag: string): Model?
	if os.clock() > treeAt then
		treeAt = os.clock() + 0.15
		tree = Trees.target(root.Position, root.CFrame.LookVector, tag)
	end
	return if tree and CollectionService:HasTag(tree, tag) then tree else nil
end

RunService:BindToRenderStep("PropClient", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local root = rootOf()
	local char = player.Character
	dot.Visible = camera.CameraType == Enum.CameraType.Custom -- прицел и от третьего лица
	hitFlash = math.max(0, hitFlash - dt * 4)
	kick = math.max(0, kick - dt * 5)
	dot.BackgroundColor3 = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 70, 50), math.min(1, hitFlash * 2))
	local dotSize = (if hovered or player:GetAttribute("CanInteract") then 9 else 6) + 8 * hitFlash
	dot.Size = UDim2.fromOffset(dotSize, dotSize)
	holding = nil
	local chop: Model?, mine: Model? = nil, nil
	for _, m in CollectionService:GetTagged("Prop") do
		if m:GetAttribute("Holder") == player.UserId then holding = m break end
	end
	if not holding then flyOf = nil end
	-- тупым топором (Chops = 0) дерево не срубить: не подсвечиваем
	if root and holding and holding:GetAttribute("ItemId") == "Axe" then chop = if ((holding:GetAttribute("Chops") :: number?) or 1) > 0 then findTree(root, "ChopTree") else nil
	elseif root and holding and holding:GetAttribute("ItemId") == "Pickaxe" then mine = findTree(root, "MineRock") end
	setSeeThrough(chop)
	if not root or not char or char:GetAttribute("Ragdolled") then
		outline:set(nil); hovered = nil; tagOn(nil, "")
		return
	end

	local h = holding and holding.PrimaryPart
	if holding and h then
		hovered = nil
		local id = holding:GetAttribute("ItemId") :: string
		swing = math.max(0, swing - dt * 3.5)
		local swingRot = CFrame.Angles(-math.rad(80) * math.sin(math.pi * swing), 0, math.rad(15) * math.sin(math.pi * swing))
		local def = ITEMS[id]
		local target: CFrame
		if def.Gun then
			-- ствол смотрит туда, куда полетит пуля; отдача подбрасывает, при перезарядке опущен
			local ray = aimRay()
			-- рукоять у правого бока, в пределах обеих рук; длинное ружьё ближе, чтобы левая достала до цевья
			local back = if h.Size.Z < 2.6 then 1.55 else 1.2
			local at = if firstPerson() then (camera.CFrame * CFrame.new(0.3, -0.95, -back - h.Size.Z * 0.22)).Position
				else (root.CFrame * CFrame.new(0.35, 0.4, -0.75 - h.Size.Z * 0.22)).Position
			local pose = if holding:GetAttribute("Reloading") then CFrame.new(0, -0.35, 0.2) * CFrame.Angles(math.rad(-35), math.rad(25), math.rad(20))
				else CFrame.new(0, 0.1 * kick, 0.4 * kick) * CFrame.Angles(math.rad(16) * kick, 0, 0)
			target = CFrame.lookAt(at, ray.Origin + ray.Direction * 150) * pose
			if aimT > 0 and firstPerson() then
				-- приклад у щеки: центр оружия на полдлины перед камерой, прицел чуть ниже оси взгляда
				local eye = camera.CFrame * CFrame.new(0, -0.32 - 0.08 * kick, -(h.Size.Z * 0.5 + 0.35) + 0.25 * kick)
				target = target:Lerp(eye * pose, aimT)
			end
		elseif holding:GetAttribute("TwoHands") then
			-- дрова и ящик: перед собой в двух руках, ровно
			local look = if firstPerson() then camera.CFrame.LookVector else root.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = if flat.Magnitude > 0.05 then flat.Unit else root.CFrame.LookVector
			local body = CFrame.lookAlong(root.Position, flat)
			target = body * CFrame.new(Grip.front(h.Size) + Vector3.new(0, math.clamp(look.Y, -0.5, 0.6) * 0.5, 0))
		elseif firstPerson() then
			target = camera.CFrame * CFrame.new(1.3, -1.05, -2.2) * swingRot * (GRIP[id] or CFrame.new())
		else
			target = root.CFrame * CFrame.new(1.2, 0.5, -1.7) * swingRot * (GRIP[id] or CFrame.new())
		end
		-- предмет не должен уйти под ноги (глядя вниз): держим его перед телом и в пределах вытянутой руки
		if not holding:GetAttribute("TwoHands") then
			local tp = target.Position
			local flat = Vector3.new(tp.X - root.Position.X, 0, tp.Z - root.Position.Z)
			local MIN_R = 1.3
			if tp.Y < root.Position.Y + 0.5 and flat.Magnitude < MIN_R then
				local f = root.CFrame.LookVector * Vector3.new(1, 0, 1)
				local dir = if flat.Magnitude > 0.1 then flat.Unit else f.Unit
				tp = Vector3.new(root.Position.X, tp.Y, root.Position.Z) + dir * MIN_R
			end
			-- и не дальше бока: за спину рука не заводится
			local lp = root.CFrame:PointToObjectSpace(tp)
			if lp.Z > -1 then tp = root.CFrame * Vector3.new(lp.X, lp.Y, -1) end
			target = target.Rotation + Vector3.new(tp.X, math.max(tp.Y, root.Position.Y - 1.2), tp.Z)
			if def.Handle then
				-- канистра висит на ручке: рука чуть ниже пояса
				target = target.Rotation + (root.CFrame * Vector3.new(0.85, -0.05, -1.35))
			elseif not (def.Gun and aimT > 0) then
				target = Grip.within(char, root.CFrame, target, h.Size)
			end
		end
		-- лёгкая вещь держится жёстко и сама ни во что не упирается: ищем, докуда её можно вытянуть
		if holding:GetAttribute("HeldLight") then target = clearOf(root, char, holding, target, h.Size, dt) end
		local ap = h:FindFirstChild("HoldPos") :: AlignPosition?
		local ao = h:FindFirstChild("HoldRot") :: AlignOrientation?
		local hatt = h:FindFirstChild("HoldAtt") :: Attachment?
		if flyOf ~= holding then
			flyOf, flyAt = holding, os.clock()
			flyFrom = if hatt then hatt.WorldPosition else h.Position
		end
		local k = math.clamp((os.clock() - flyAt) / FLY_TIME, 0, 1)
		k = 1 - (1 - k) ^ 3 -- быстро в начале, мягко у руки
		if ap then ap.Position = flyFrom:Lerp(target.Position, k) end
		if ao then ao.CFrame = target end
		-- в оптику своё оружие не видно
		local hide = if def.Sight == "Scope" and aimT > 0.8 and firstPerson() then 1 else 0
		for _, d in holding:GetChildren() do if d:IsA("BasePart") and d.LocalTransparencyModifier ~= hide then d.LocalTransparencyModifier = hide end end
		local title = def.Title
		local useText = if def.Breaks then "hit" elseif def.Patch then "fix the sled" elseif def.AnyMotor then "refuel the motor"
			elseif def.Soft then "throw" elseif id == "HotChoco" then "drink" else USE_TEXT[id] or (if def.Warmth and not def.Gun then "eat" else nil)
		if chop then useText = "chop the tree" elseif mine then useText = "break it" end
		if def.Gun then
			title ..= (" %d/%d"):format((holding:GetAttribute("Ammo") :: number?) or 0, def.Mag)
			useText = if holding:GetAttribute("Reloading") then "reloading..." else ("shoot  ·  %s aim  ·  %s reload"):format(keyName(aimAction), keyName(reloadAction))
		elseif def.Sips then
			title ..= (" (%d left)"):format((holding:GetAttribute("Sips") :: number?) or 1)
		elseif def.Rounds then
			title ..= (" (%d rounds)"):format((holding:GetAttribute("Rounds") :: number?) or 0)
		elseif def.BurnTime then
			title ..= (" %d s"):format((holding:GetAttribute("Burn") :: number?) or 0)
		end
		local attachText = if touchingSled(holding) then ("%s attach here"):format(keyName(attachAction))
			elseif inAttachZone(h.Position) then ("%s attach to sled"):format(keyName(attachAction)) else "touch the sled to attach"
		outline:set(chop or mine)
		if chop or mine then
			-- топор у дерева, кирка у камня: подсказка на том, что рубят
			tagOn(chop or mine, ("%s %s"):format(keyName(grabAction), useText or "hit"))
		else
			local acts = {}
			if useText then table.insert(acts, ("%s %s"):format(keyName(grabAction), useText)) end
			table.insert(acts, attachText); table.insert(acts, keyName(dropAction) .. " drop")
			tagOn(holding, title .. "\n" .. table.concat(acts, "  ·  "))
		end
		return
	end

	hovered = findHover(root)
	outline:set(hovered)
	if hovered then
		local def = ITEMS[hovered:GetAttribute("ItemId") :: string]
		tagOn(hovered, ("%s take %s"):format(keyName(grabAction), def.Title), hoverAt)
	else
		tagOn(nil, "")
	end
end)

-- физика предмета у нас: отпускаем и бросаем сразу, не дожидаясь сервера
local function throwHeld(action: string, speed: number, spin: number)
	local m = holding
	local h = m and m.PrimaryPart
	local root = rootOf()
	if not m or not h or not root then return end
	local ap = h:FindFirstChild("HoldPos") :: AlignPosition?
	local ao = h:FindFirstChild("HoldRot") :: AlignOrientation?
	if ap then ap.Enabled = false end
	if ao then ao.Enabled = false end
	-- лёгкая вещь в руке была без коллизии: летит уже твёрдой, не дожидаясь сервера (иначе провалится в снег)
	h.CanCollide = true
	local vel = camera.CFrame.LookVector * speed + Vector3.new(0, 8, 0) + root.AssemblyLinearVelocity
	h.AssemblyLinearVelocity = vel
	h.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * spin
	PropAction:FireServer(action, vel)
end

local function useHeld()
	local char = player.Character
	if not holding or not char then return end
	local id = holding:GetAttribute("ItemId") :: string
	local h, root = holding.PrimaryPart, rootOf()
	if ITEMS[id].Gun then
		if h and root and not char:GetAttribute("Frozen") then fire(holding, h, ITEMS[id], root) end
	elseif ITEMS[id].Fuse then
		if not char:GetAttribute("Frozen") then throwHeld("use", ITEMS[id].Throw, 1) end
	else
		swing = 1
		PropAction:FireServer("use")
	end
end
-- предмет у саней: короткое нажатие ЛКМ — использовать, удержание — прикрепить
local ATTACH_HOLD = C.AttachHold or 1
-- полоска удержания под прицелом, пока крепим предмет к саням
local attachBar = Instance.new("Frame")
attachBar.AnchorPoint = Vector2.new(0.5, 0); attachBar.Position = UDim2.new(0.5, 0, 0.5, 16); attachBar.Size = UDim2.fromOffset(54, 5)
attachBar.BackgroundColor3 = Color3.fromRGB(10, 22, 44); attachBar.BackgroundTransparency = 0.3; attachBar.BorderSizePixel = 0
attachBar.Visible = false; attachBar:SetAttribute("NoSkin", true); attachBar.Parent = gui
local attachFill = Instance.new("Frame")
attachFill.Size = UDim2.fromScale(0, 1); attachFill.BackgroundColor3 = Color3.fromRGB(255, 196, 0); attachFill.BorderSizePixel = 0
attachFill:SetAttribute("NoSkin", true); attachFill.Parent = attachBar
local attachHold: number? = nil
local useHold: number? = nil -- вещь, которую используют удержанием (Hold в Config): с какого времени держит
local function holdOf(): number?
	return if holding then ITEMS[holding:GetAttribute("ItemId") :: string].Hold else nil
end
local function canAttach(): boolean
	local h = holding and holding.PrimaryPart
	return h ~= nil and (touchingSled(holding :: Model) or inAttachZone(h.Position))
end
RunService.RenderStepped:Connect(function(dt)
	player:SetAttribute("PropBusy", holding ~= nil or hovered ~= nil)
	player:SetAttribute("PropHover", hovered ~= nil or nil) -- Interact не ставит свою подсказку поверх
	local def = holding and ITEMS[holding:GetAttribute("ItemId") :: string]
	local gun = def and def.Gun and def or nil
	player:SetAttribute("HoldingGun", gun ~= nil or nil)
	local char = player.Character
	local can = gun ~= nil and char ~= nil and not char:GetAttribute("Ragdolled") and not char:GetAttribute("Frozen") and not holding:GetAttribute("Reloading")
	aimT = math.clamp(aimT + (if aimDown and can then dt * 7 else -dt * 9), 0, 1)
	if gun and aimT > 0 then
		local base = (player:GetAttribute("BaseFov") :: number?) or Config.Camera.BaseFov
		local fov = base + ((gun.Zoom or base) - base) * aimT
		player:SetAttribute("AimFov", fov)
		UserInputService.MouseDeltaSensitivity = math.clamp(fov / base, 0.2, 1)
	elseif player:GetAttribute("AimFov") then
		player:SetAttribute("AimFov", nil)
		UserInputService.MouseDeltaSensitivity = 1
	end
	local scoped = gun ~= nil and gun.Sight == "Scope" and aimT > 0.8 and firstPerson()
	scope.Visible = scoped
	-- коллиматор: красная точка вместо белой
	if gun and gun.Sight == "RedDot" and aimT > 0.5 then dot.BackgroundColor3 = Color3.fromRGB(255, 40, 40); dot.Size = UDim2.fromOffset(5, 5) end
	if scoped then dot.Visible = false end
	if scoped then tag.Enabled = false end -- подсказка не лезет в круг оптики
	-- автомат: очередь, пока зажата ЛКМ
	if triggerDown and gun and gun.Auto and holding and not attachHold then
		local h, root = holding.PrimaryPart, rootOf()
		if h and root and char and not char:GetAttribute("Frozen") then fire(holding, h, gun, root) end
	end
	attachBar.Visible = attachHold ~= nil
	if attachHold then attachFill.Size = UDim2.fromScale(math.clamp((os.clock() - attachHold) / ATTACH_HOLD, 0, 1), 1) end
	if attachHold and os.clock() - attachHold >= ATTACH_HOLD then
		attachHold = nil
		if holding then PropAction:FireServer("attach") end
	end
end)
aimAction.Pressed:Connect(function() aimDown = true end)
aimAction.Released:Connect(function() aimDown = false end)
grabAction.Released:Connect(function()
	triggerDown = false
	useHold = nil
	if attachHold then
		attachHold = nil
		if not holdOf() then useHeld() end
	end
end)

grabAction.Pressed:Connect(function()
	local char = player.Character
	if not char or char:GetAttribute("Ragdolled") or char:GetAttribute("Frozen") or player:GetAttribute("MenuOpen") then return end
	triggerDown = true
	if holding then
		if canAttach() then attachHold = os.clock() elseif holdOf() then useHold = os.clock() else useHeld() end
	elseif hovered then
		grabbedAt = os.clock()
		PropAction:FireServer("grab", hovered)
	end
end)

dropAction.Pressed:Connect(function() throwHeld("drop", C.ThrowSpeed, 8) end)

reloadAction.Pressed:Connect(function()
	local m = holding
	if m and ITEMS[m:GetAttribute("ItemId") :: string].Gun then PropAction:FireServer("reload") end
end)

attachAction.Pressed:Connect(function()
	if holding then PropAction:FireServer("attach") end
end)
