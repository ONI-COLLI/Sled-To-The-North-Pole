--!strict
-- Пояс: два места на игроке для быстрого доступа (клавиши 1 и 2; число мест — Belt.SLOTS, экран — BeltHud).
-- Сама вещь на это время уходит из мира в ServerStorage (RunState.BeltProp, PropService), а на спине висит её копия без физики:
-- упасть под карту, загореться или пропасть вместе с участком дороги убранная вещь не может.
-- Погиб или вышел — всё падает на снег рядом. Упал с саней (ragdoll) — остаётся на поясе.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Belt = require(ReplicatedStorage.Shared:WaitForChild("Belt"))
local RunState = require(script.Parent.RunState)
local ITEMS = Config.Cargo.Items :: {[string]: any}
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local belts: {[Player]: {[number]: Model}} = {}
local nextAt: {[Player]: number} = {}

---------------------------------------------------------------- вид на спине
local BACK, SMALL = 3.4, 0.95 -- длиннее этого инструмент и мелочь на теле не бывают: уменьшаем
local function clearLook(p: Player, slot: number)
	local box = p.Character and p.Character:FindFirstChild("Belt")
	local old = box and box:FindFirstChild("Slot" .. slot)
	if old then old:Destroy() end
end
local function look(p: Player, slot: number)
	clearLook(p, slot)
	local char, m = p.Character, belts[p] and belts[p][slot]
	local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
	local h = m and m:FindFirstChild("Handle")
	if not char or not torso or not torso:IsA("BasePart") or not m or not h or not h:IsA("BasePart") then return end
	local def = ITEMS[m:GetAttribute("ItemId") :: string]

	-- только детали модели, без пламени, света и креплений. Заодно габарит в осях коробки Handle
	local g = Instance.new("Model"); g.Name = "Slot" .. slot
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, src in m:GetChildren() do
		if not src:IsA("BasePart") or src == h or string.match(src.Name, "^Round%d+$") then continue end -- патроны в закрытой коробке
		local d = src:Clone()
		for _, x in d:GetDescendants() do
			if not (x:IsA("DataModelMesh") or x:IsA("Decal") or x:IsA("SurfaceAppearance")) then x:Destroy() end
		end
		d.Anchored = false; d.CanCollide = false; d.CanTouch = false; d.CanQuery = false; d.Massless = true; d.CollisionGroup = "Default"
		if d.Name == "Rag" then d.Material = Enum.Material.Fabric; d.Color = Color3.fromRGB(70, 48, 34) end -- факел на поясе не горит
		local at, s = h.CFrame:ToObjectSpace(src.CFrame), src.Size / 2
		local half = at.RightVector:Abs() * s.X + at.UpVector:Abs() * s.Y + at.LookVector:Abs() * s.Z
		lo = lo:Min(at.Position - half); hi = hi:Max(at.Position + half)
		d.Parent = g
	end
	if #g:GetChildren() == 0 then g:Destroy() return end
	g.WorldPivot = h.CFrame

	local size, mid = hi - lo, (lo + hi) / 2
	local most = math.max(size.X, size.Y, size.Z)
	local tool = def.Gun or def.Breaks or def.Clear or def.WolfFear
	local k = math.min(1, (if tool then BACK else SMALL) / most)
	local back = torso.Size.Z / 2
	local wear = char:FindFirstChild("RoleWear")
	if slot < 3 and wear and wear:FindFirstChild("Back") then back += 0.9 end -- поверх рюкзака роли
	local place: CFrame, turn: CFrame
	if tool then
		-- длинной стороной вдоль спины, плоской к ней: 1 и 2 — крест-накрест, 3 — поперёк пояса. Ствол и лезвие (-Z) вверх
		local long = if most == size.Z then -Vector3.zAxis elseif most == size.Y then Vector3.yAxis else Vector3.xAxis
		local flat = if most == size.Z then (if size.X < size.Y then Vector3.xAxis else Vector3.yAxis)
			elseif most == size.Y then (if size.X < size.Z then Vector3.xAxis else Vector3.zAxis)
			else (if size.Y < size.Z then Vector3.yAxis else Vector3.zAxis)
		turn = CFrame.fromMatrix(Vector3.zero, long:Cross(flat), long, flat):Inverse()
		local z = back + size:Dot(flat) * k / 2 + (if slot == 2 then 0.15 else 0)
		place = CFrame.new(0, if slot == 3 then -0.85 else 0.05, z) * CFrame.Angles(0, 0, math.rad(({ -35, 35, 90 })[slot]))
	else
		turn = if size.X >= size.Z then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
		place = CFrame.new(({ 0.5, -0.5, 0 })[slot], if slot == 3 then -0.85 else 0.15, back + math.min(size.X, size.Z) * k / 2)
	end
	g:ScaleTo(k)
	g:PivotTo(torso.CFrame * place * turn * CFrame.new(mid * -k))
	for _, d in g:GetChildren() do
		if not d:IsA("BasePart") then continue end
		local w = Instance.new("Weld"); w.Name = "BeltWeld"; w.Part0 = torso; w.Part1 = d
		w.C0 = torso.CFrame:ToObjectSpace(d.CFrame); w.Parent = d
	end
	-- в папке, как RoleWear: модель прямо в персонаже скрипты принимают за вещь в руках
	local box = char:FindFirstChild("Belt")
	if not box then
		local f = Instance.new("Folder"); f.Name = "Belt"; f.Parent = char
		box = f
	end
	g.Parent = box
end

---------------------------------------------------------------- что на поясе: атрибуты игрока для BeltHud
local function publish(p: Player)
	for slot = 1, Belt.SLOTS do
		local m = belts[p] and belts[p][slot]
		p:SetAttribute("Belt" .. slot, if m then m:GetAttribute("ItemId") else nil)
		p:SetAttribute("BeltN" .. slot, if m then m:GetAttribute("Ammo") or m:GetAttribute("Rounds") or m:GetAttribute("Sips") else nil)
	end
end
local function rootOf(p: Player): BasePart?
	local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function press(p: Player, slot: number)
	local belt, char, root = belts[p], p.Character, rootOf(p)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not belt or not char or not root or not hum or hum.Health <= 0 or p:GetAttribute("InLobby") then return end
	if char:GetAttribute("Ragdolled") or char:GetAttribute("Frozen") then return end
	for _, c in char:GetChildren() do
		if c:IsA("Model") and (c:GetAttribute("KitPart") or c:GetAttribute("PartId")) and not c:GetAttribute("Flying") then
			Remotes.Notify:FireClient(p, "Put the sled part down first", "warn")
			return
		end
	end
	local was = belt[slot]
	local got: Model?, why: string? = RunState.BeltProp:Invoke(p, "put")
	if why then Remotes.Notify:FireClient(p, why, "warn") return end
	if not got and not was then return end
	belt[slot] = got :: any
	-- из-за спины вещь подлетает к руке. Взять не вышло — упадёт рядом
	if was then RunState.BeltProp:Invoke(p, "take", was, root.CFrame * CFrame.new(0.6, 0.8, 0.6)) end
	look(p, slot)
	publish(p)
end

local function dropAll(p: Player, left: boolean?)
	local belt = belts[p]
	if not belt or not next(belt) then return end
	local root = rootOf(p)
	local sled = RunState.sled()
	-- тело пропало (упало под карту): вещи лягут у саней
	local at = if root then root.CFrame elseif sled then sled:GetPivot() * CFrame.new(8, 3, 0) else nil
	belts[p] = {}
	for slot, m in belt do
		clearLook(p, slot)
		if left then m:SetAttribute("LeftAt", os.clock()) end -- вышел: RunSave запишет вместе с грузом
		if at then RunState.BeltProp:Invoke(p, "drop", m, at * CFrame.new((slot - 2) * 1.2, 0.8, 0)) else m:Destroy() end
	end
	if not left then publish(p) end
end

Remotes.PropAction.OnServerEvent:Connect(function(p: Player, action: any, slot: any)
	if action ~= "belt" or type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Belt.SLOTS then return end
	local now = os.clock()
	if (nextAt[p] or 0) > now then return end
	nextAt[p] = now + 0.2
	press(p, slot)
end)

local function onPlayer(p: Player)
	belts[p] = {}
	local function on(char: Model)
		local hum = char:WaitForChild("Humanoid", 10)
		if not hum or not hum:IsA("Humanoid") then return end
		hum.Died:Once(function() dropAll(p) end)
		if hum.Health <= 0 then dropAll(p) return end
		-- новое тело без гибели (прежнее потерялось): вещи по-прежнему на поясе
		if char:WaitForChild("UpperTorso", 10) and p.Character == char then
			for slot in belts[p] or {} do look(p, slot) end
		end
	end
	p.CharacterAdded:Connect(on)
	if p.Character then task.spawn(on, p.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do onPlayer(p) end
Players.PlayerRemoving:Connect(function(p)
	dropAll(p, true)
	belts[p] = nil; nextAt[p] = nil
end)

-- вещь могла исчезнуть сама: новый забег, кончилась коробка патронов. И патроны в коробке тратятся прямо на поясе
while true do
	task.wait(0.25)
	for p, belt in belts do
		if not next(belt) then continue end
		for slot, m in belt do
			if m.Parent and CollectionService:HasTag(m, "Prop") then continue end
			m:Destroy()
			belt[slot] = nil
			clearLook(p, slot)
		end
		publish(p)
	end
end
