--!strict
-- Руки за работой: пока игрок держит кнопку у подсказки (чинит трещину, цепляет прицеп)
-- или ставит деталь, его клиент присылает точку, куда тянуть руки. Сервер кладёт её
-- в атрибут HandsAt персонажа, и позу видят все (StarterPlayerScripts.Hands).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = Instance.new("RemoteEvent"); remote.Name = "HandsWork"; remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
local REACH = 14

remote.OnServerEvent:Connect(function(p: Player, at: any)
	local c = p.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not c or not root then return end
	if typeof(at) == "Vector3" and at == at and (at - root.Position).Magnitude <= REACH then
		c:SetAttribute("HandsAt", at)
	else
		c:SetAttribute("HandsAt", nil)
	end
end)

-- где вещь относительно тела держащего (целится, замахивается, подтянул от стены): другие игроки ставят её так же
local pose = Instance.new("UnreliableRemoteEvent"); pose.Name = "HoldPose"; pose.Parent = ReplicatedStorage.Remotes
pose.OnServerEvent:Connect(function(p: Player, at: any)
	local c = p.Character
	if not c then return end
	if typeof(at) == "CFrame" and at == at and at.Position.Magnitude < 12 then c:SetAttribute("HoldPose", at) end
end)

Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(function(c) c:SetAttribute("HandsAt", nil); c:SetAttribute("HoldPose", nil) end)
end)
