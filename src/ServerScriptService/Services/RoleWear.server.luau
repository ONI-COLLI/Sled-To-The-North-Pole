--!strict
-- Вещи роли на самом игроке: шапка или рюкзак, те же, что на двойнике в лавке (ReplicatedStorage.RoleGear, ShopLookService).
-- Видны всем, в лобби и в поездке. У обычного ездока остаётся свой вид. То, что роль держит в руке, здесь не надеваем: руки заняты делом.
-- Лежат в папке RoleWear: модели прямо в персонаже скрипты принимают за вещь в руках.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local store = ReplicatedStorage:WaitForChild("RoleGear")

-- своя шапка и причёска торчали бы сквозь шапку роли: прячем, а какими были — помнит WearT
-- То же со спиной: свои крылья или рюкзак не лезут в рюкзак роли
local function own(a: Instance, hat: boolean, back: boolean)
	local h = if a:IsA("Accessory") then a:FindFirstChild("Handle") else nil
	if not h or not h:IsA("BasePart") then return end
	local onHead = h:FindFirstChild("HatAttachment") or h:FindFirstChild("HairAttachment")
	local onBack = h:FindFirstChild("BodyBackAttachment")
	if not onHead and not onBack then return end
	local hide = if onHead then hat else back
	local was = h:GetAttribute("WearT")
	if hide then
		if was == nil then h:SetAttribute("WearT", h.Transparency) end
		h.Transparency = 1
	elseif type(was) == "number" then
		h.Transparency = was; h:SetAttribute("WearT", nil)
	end
end

local function wear(p: Player, again: boolean?)
	local char = p.Character
	if not char then return end -- в мире его может ещё не быть: Roblox ставит персонажа туда последним
	local role = (p:GetAttribute("Class") :: string?) or Config.DefaultClass
	local old = char:FindFirstChild("RoleWear")
	if old and old:GetAttribute("Role") == role and not again then return end
	if old then old:Destroy() end
	local set = if role ~= Config.DefaultClass then store:FindFirstChild(role) else nil
	local box = Instance.new("Folder"); box.Name = "RoleWear"; box:SetAttribute("Role", role)
	local hat, back = false, false
	for _, src in (if set then set:GetChildren() else {}) :: {any} do
		local top = src.Name == "Head"
		if not top and src.Name ~= "Back" then continue end
		local part = char:FindFirstChild(if top then "Head" else "UpperTorso") or char:FindFirstChild("Torso")
		if not part or not part:IsA("BasePart") then continue end
		local a = part:FindFirstChild(if top then "HatAttachment" else "BodyBackAttachment")
		local at = if a and a:IsA("Attachment") then a.Position elseif top then Vector3.new(0, part.Size.Y / 2, 0) else Vector3.new(0, 0, part.Size.Z / 2)
		local g = src:Clone() :: Model
		if top then g:ScaleTo(g:GetScale() * math.clamp(part.Size.X / 1.2, 0.8, 1.6)); hat = true else back = true end
		g:PivotTo(CFrame.new(at))
		for _, d in g:GetDescendants() do
			if not d:IsA("BasePart") then continue end
			local w = Instance.new("Weld"); w.Name = "WearWeld"; w.Part0 = part; w.Part1 = d; w.C0 = d.CFrame; w.Parent = d
		end
		g.Parent = box
	end
	for _, x in char:GetChildren() do own(x, hat, back) end
	box:SetAttribute("Hat", hat); box:SetAttribute("Back", back)
	box.Parent = char
end

local function watch(p: Player)
	local function on(char: Model)
		if not char:WaitForChild("Head", 10) then return end
		char.ChildAdded:Connect(function(x)
			if not x:IsA("Accessory") then return end
			x:WaitForChild("Handle", 5)
			local box = char:FindFirstChild("RoleWear")
			if box then own(x, box:GetAttribute("Hat") == true, box:GetAttribute("Back") == true) end
		end)
		wear(p)
	end
	p.CharacterAdded:Connect(on)
	p.CharacterAppearanceLoaded:Connect(function() wear(p, true) end) -- у загруженного вида голова другого размера
	p:GetAttributeChangedSignal("Class"):Connect(function() wear(p) end)
	if p.Character then task.spawn(on, p.Character) end
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do watch(p) end
