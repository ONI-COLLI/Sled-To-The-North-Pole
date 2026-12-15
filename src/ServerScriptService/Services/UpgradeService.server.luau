--!strict
-- Верстак в лагере: улучшения саней за металлолом, действуют до конца забега.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local Remotes = ReplicatedStorage.Remotes
local lastCall: {[Player]: number} = {}

local function setupBench(wb: Instance)
	if wb:IsA("BasePart") and not wb:FindFirstChild("UpgradePrompt") then
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "UpgradePrompt"; pr.ActionText = "Upgrade sled"; pr.ObjectText = "Workbench"
		pr.HoldDuration = 0; pr.MaxActivationDistance = 12; pr.RequiresLineOfSight = false
		pr:SetAttribute("OpensUI", "Workbench")
		pr.Parent = wb
	end
end
for _, wb in CollectionService:GetTagged("Workbench") do setupBench(wb) end
CollectionService:GetInstanceAddedSignal("Workbench"):Connect(setupBench)

local function nearWorkbench(p: Player): boolean
	local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then return false end
	for _, wb in CollectionService:GetTagged("Workbench") do
		if wb:IsA("BasePart") and (wb.Position - r.Position).Magnitude < 20 then return true end
	end
	return false
end

Remotes.RequestUpgrade.OnServerInvoke = function(p: Player, id: any)
	local now = os.clock()
	if lastCall[p] and now - lastCall[p] < 0.3 then return false, "Too fast" end
	lastCall[p] = now
	if type(id) ~= "string" then return false, "Bad request" end
	local up = (Config.Upgrades :: any)[id]
	if not up then return false, "Unknown upgrade" end
	if RunState.get("State") ~= "Camp" then return false, "The sled already left the camp" end
	if not nearWorkbench(p) then return false, "Go to the workbench" end
	if RunState.upgrades[id] then return false, "Already installed" end
	local sled = RunState.sled()
	if not sled then return false, "No sled" end
	if not RunState.spendScrap(up.Cost) then return false, ("Need %d ⚙ scrap: open the crates in camp"):format(up.Cost) end
	RunState.upgrades[id] = true
	RunState.set("Up_" .. id, true)
	if id == "Armor" then
		sled:SetAttribute("MaxHP", (sled:GetAttribute("MaxHP") :: number) + 25)
		sled:SetAttribute("HP", (sled:GetAttribute("HP") :: number) + 25)
	elseif id == "Runners" then
		-- стальные полозья: модель на санях и +10% скорости из Config.Parts
		SledLook.install(sled, "RunnersSteel")
	elseif id == "Steering" then
		sled:SetAttribute("SteerMul", (sled:GetAttribute("SteerMul") :: number) * 1.2)
	end
	Remotes.Notify:FireAllClients(("%s installed %s"):format(p.DisplayName, up.Title), "good")
	return true, "Installed"
end

Players.PlayerRemoving:Connect(function(p) lastCall[p] = nil end)
