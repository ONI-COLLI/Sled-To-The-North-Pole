--!strict
-- Опасные места: лава (детали с меткой Lava). Наступил — обжёгся и отлетел, въехал на санях — авария.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Ragdoll = require(script.Parent.RagdollService)
local H = Config.Hazards
local Remotes = ReplicatedStorage.Remotes

local burnAt: {[Player]: number} = {}
local sledAt = 0
Players.PlayerRemoving:Connect(function(p) burnAt[p] = nil end)

local function inside(box: BasePart, pos: Vector3, up: number): boolean
	local lp = box.CFrame:PointToObjectSpace(pos)
	return (lp.X / box.Size.X) ^ 2 + (lp.Z / box.Size.Z) ^ 2 < 0.25 and math.abs(lp.Y) < box.Size.Y / 2 + up
end

while true do
	task.wait(0.2)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	for _, box in CollectionService:GetTagged("Lava") do
		if not box:IsA("BasePart") or not box:IsDescendantOf(workspace) then continue end
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if char and root and hum and hum.Health > 0 and not hum.SeatPart and (burnAt[p] or 0) < os.clock() and inside(box, root.Position, 3.5) then
				burnAt[p] = os.clock() + H.LavaEvery
				hum:TakeDamage(H.LavaDamage)
				local away = (root.Position - box.Position) * Vector3.new(1, 0, 1)
				away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
				Ragdoll.enable(char, away * 48 + Vector3.yAxis * 42)
				Ragdoll.recover(char, 1.2, 4)
				Remotes.Notify:FireClient(p, "🔥 Lava burns! Stay on the edge", "bad")
			end
		end
		if base and sled and not sled:GetAttribute("Broken") and os.clock() > sledAt and inside(box, base.Position, 5) then
			sledAt = os.clock() + 4
			local away = (base.Position - box.Position) * Vector3.new(1, 0, 1)
			away = if away.Magnitude > 0.1 then away.Unit else base.CFrame.LookVector
			RunState.ForceCrash:Fire(H.LavaCrash, away * 45 + Vector3.yAxis * 25)
			Remotes.Notify:FireAllClients("🔥 The sled hit the lava!", "bad")
		end
	end
end
