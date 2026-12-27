--!strict
-- Витрина лобби (клиент — SkinShopUI). Сани собирает сервер тем же SledLook, что и настоящие, и кладёт игроку в PlayerGui:
-- их видит только он. Для ролей игрока — вещи, которые надевает его двойник: ReplicatedStorage.RoleGear.<роль>.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local SledLook = require(script.Parent.SledLook)

local SKINS: {[string]: any}, ROLES: {[string]: any}, DECOR: {[string]: any} = {}, {}, {}
for _, s in Config.Skins do SKINS[s.Id] = s end
for _, r in Config.SledRoles do ROLES[r.Id] = r end
for _, d in Config.Decor.Items do DECOR[d.Id] = d end

---------------------------------------------------------------- вещи ролей
-- {место, модель, запасная модель}: первой может не быть, пока её не загрузили
local GEAR: {[string]: {{string}}} = {
	Rider = { {"Head", "RoleGear/GearRider"}, {"Hand", "Supply/Coffee"} },
	Mechanic = { {"Head", "RoleGear/GearMechanic"}, {"Hand", "RoleGear/GearWrench", "Items/RepairKit"} },
	Lumberjack = { {"Head", "RoleGear/GearLumberjack"}, {"Hand", "Items/Axe"} },
	Scavenger = { {"Back", "RoleGear/GearScavenger"}, {"Hand", "Items/Shovel"} },
	Cook = { {"Head", "RoleGear/GearCook"}, {"Hand", "Items/Soup"} },
	Hunter = { {"Head", "RoleGear/GearHunter"}, {"Hand", "Items/Rifle"} },
	Firekeeper = { {"Head", "RoleGear/GearFirekeeper"}, {"Hand", "Items/Torch"} },
	Scout = { {"Head", "RoleGear/GearScout"}, {"Hand", "Supply/EnergyBar"} },
	Stuntman = { {"Head", "RoleGear/GearStuntman"}, {"Hand", "Gear/Dynamite"} },
}
do
	local out = Instance.new("Folder"); out.Name = "RoleGear"
	local store = ServerStorage:WaitForChild("Models")
	local function find(path: string): Model?
		local set, name = string.match(path, "(.+)/(.+)")
		local s = store:FindFirstChild(set :: string)
		local m = s and s:FindFirstChild(name :: string)
		return if m and m:IsA("Model") then m else nil
	end
	for role, list in GEAR do
		local f = Instance.new("Folder"); f.Name = role; f.Parent = out
		for _, g in list do
			local src = find(g[2]) or (g[3] and find(g[3])) or nil
			if not src then continue end
			local m = src:Clone()
			m:SetAttribute("Item", src.Name); m.Name = g[1]
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then d.Anchored = false; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true
				elseif d:IsA("BaseScript") or d:IsA("Constraint") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy() end
			end
			m.Parent = f
		end
	end
	out.Parent = ReplicatedStorage
end

---------------------------------------------------------------- сани на витрину
local ask = Instance.new("RemoteFunction"); ask.Name = "ShopLook"; ask.Parent = ReplicatedStorage:WaitForChild("Remotes")
local nextAt: {[Player]: number} = {}
Players.PlayerRemoving:Connect(function(p) nextAt[p] = nil end)

-- skin — вид саней; plain — без своих украшений; item — примерить украшение; role — роль саней
ask.OnServerInvoke = function(p: Player, skin: any, plain: any, item: any, role: any): Model?
	local now = os.clock()
	if now < (nextAt[p] or 0) then return nil end -- чаще не собираем; витрина переспросит сама
	nextAt[p] = now + 0.1
	if p:GetAttribute("InLobby") ~= true or type(skin) ~= "string" or not SKINS[skin] then return nil end
	local gui = p:FindFirstChildOfClass("PlayerGui")
	if not gui then return nil end
	local decor = if plain == true then {} else table.clone(DataService.decorOf(p))
	local def = type(item) == "string" and DECOR[item] or nil
	if def then decor[def.Slot] = def.Id end
	local m = Instance.new("Model"); m.Name = "ShopSled"
	local b = Instance.new("Part"); b.Name = "Base"; b.Size = Vector3.one; b.Transparency = 1; b.Anchored = true; b.CFrame = CFrame.identity
	b.CanCollide = false; b.CanQuery = false; b.CanTouch = false; b.Parent = m
	m.PrimaryPart = b
	SledLook.setSkin(m, skin)
	SledLook.setDecor(m, decor)
	SledLook.setRole(m, if type(role) == "string" and ROLES[role] then role else Config.DefaultSledRole)
	for _, d in m:GetDescendants() do
		if d.Name == "Bent" and d:IsA("Folder") or d:IsA("WeldConstraint") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false end
	end
	local box = gui:FindFirstChild("ShopLook")
	if not box then box = Instance.new("Folder"); (box :: Folder).Name = "ShopLook"; (box :: Folder).Parent = gui end
	;(box :: Folder):ClearAllChildren()
	m.Parent = box
	return m
end
