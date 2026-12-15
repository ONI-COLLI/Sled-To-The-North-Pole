--!strict
-- M9: покупка простых запчастей на верстаке в лагере.
-- Открывает меню через ProximityPrompt; покупка идёт через RemoteFunction,
-- сервер проверяет Camp, близость к верстаку, металлолом и слот.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)

local PARTS = Config.Parts :: {[string]: any}
local L = Config.PartsLoot
if not PARTS.Enabled or not L or not L.Enabled then return end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local buyRemote = Remotes:FindFirstChild("BuyPart")
if not buyRemote or not buyRemote:IsA("RemoteFunction") then
	buyRemote = Instance.new("RemoteFunction")
	buyRemote.Name = "BuyPart"
	buyRemote.Parent = Remotes
end

local store = ServerStorage:WaitForChild("Models"):WaitForChild("Sled")
local configured: {[Instance]: boolean} = {}

local function nearWorkbench(p: Player): boolean
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return false end
	for _, wb in CollectionService:GetTagged("Workbench") do
		if wb:IsA("BasePart") and (wb.Position - root.Position).Magnitude < 20 then return true end
	end
	return false
end

local function setupBench(wb: Instance)
	if not wb:IsA("BasePart") or configured[wb] then return end
	configured[wb] = true
	local prompt = wb:FindFirstChild("PartsShopPrompt") :: ProximityPrompt?
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PartsShopPrompt"
		prompt.ActionText = "Buy parts"
		prompt.ObjectText = "Parts shop"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = wb
	end
	prompt:SetAttribute("OpensUI", "PartsShop")
end

for _, wb in CollectionService:GetTagged("Workbench") do setupBench(wb) end
CollectionService:GetInstanceAddedSignal("Workbench"):Connect(setupBench)

buyRemote.OnServerInvoke = function(p: Player, id: any): (boolean, string)
	if type(id) ~= "string" then return false, "Bad part" end
	local cost = (L.ShopCost :: {[string]: number})[id]
	local def = PARTS[id]
	if not cost or not def then return false, "This part is not for sale" end
	if RunState.get("State") ~= "Camp" then return false, "Buy parts at a camp workbench" end
	if not nearWorkbench(p) then return false, "Go to the workbench" end
	local sled = RunState.sled()
	if not sled or not sled.PrimaryPart then return false, "No sled" end
	if not store:FindFirstChild(def.Model) then return false, "Part model is missing" end
	local oldId = sled:GetAttribute("Slot_" .. def.Slot) :: string?
	if oldId == id then return false, "Already installed" end
	if not RunState.spendScrap(cost) then
		return false, ("Need %d ⚙ scrap"):format(cost)
	end
	local ok, reason = SledLook.install(sled, id)
	if not ok then
		RunState.addScrap(cost) -- вернуть металлолом, если модель не встала
		return false, reason
	end
	if oldId then
		local api = ServerStorage:FindFirstChild("SledPartsApi") :: BindableFunction?
		if api then
			local oldPos = sled.PrimaryPart.Position + sled.PrimaryPart.CFrame.RightVector * 8 + Vector3.new(0, 0, 2)
			api:Invoke("spawn", oldId, oldPos, workspace.Track, math.atan2(-sled.PrimaryPart.CFrame.LookVector.X, -sled.PrimaryPart.CFrame.LookVector.Z))
		end
	end
	Remotes.Notify:FireAllClients(("%s bought %s for %d ⚙"):format(p.DisplayName, def.Title, cost), "good")
	return true, "Installed"
end
