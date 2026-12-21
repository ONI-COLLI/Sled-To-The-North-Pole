--!strict
-- Толкнуть сани руками (как в Long Drive): навёл прицел на сани вблизи, зажал ПКМ (на геймпаде L2) и идёшь.
-- Сервер (PushService) толкает сани в точке под прицелом туда, куда идёт игрок; руки ложатся на эту точку (Hands).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PushSled") :: RemoteEvent
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
local REACH = 7

-- действие PushSled: по образцу броска, клавиши — правая кнопка мыши и L2
local action = (ctx:FindFirstChild("PushSled") or ctx:WaitForChild("DropItem"):Clone()) :: InputAction
if not action.Parent then
	action.Name = "PushSled"
	;(action:FindFirstChild("KeyboardBinding") :: InputBinding).KeyCode = Enum.KeyCode.MouseRightButton
	;(action:FindFirstChild("GamepadBinding") :: InputBinding).KeyCode = Enum.KeyCode.ButtonL2
	action.Parent = ctx
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local active = false

local function start()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.SeatPart or player:GetAttribute("MenuOpen") then return end
	if player:GetAttribute("HoldingGun") then return end -- с оружием ПКМ — прицел
	local sleds = CollectionService:GetTagged("Sled")
	local list = {}
	for _, s in sleds do if s:IsDescendantOf(workspace) then table.insert(list, s) end end
	if #list == 0 then return end
	params.FilterDescendantsInstances = list
	local ray = camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 14, params)
	if not hit or (hit.Position - root.Position).Magnitude > REACH then return end
	local sled = hit.Instance:FindFirstAncestorOfClass("Model")
	while sled and not CollectionService:HasTag(sled, "Sled") do sled = sled:FindFirstAncestorOfClass("Model") end
	if not sled then return end
	active = true
	remote:FireServer("start", sled, hit.Position)
end
local function stop()
	if not active then return end
	active = false
	remote:FireServer("stop")
end
action.Pressed:Connect(start)
action.Released:Connect(stop)
-- сел в сани или упал — отпускаем
RunService.Heartbeat:Connect(function()
	if not active then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.SeatPart or (char :: Model):GetAttribute("Ragdolled") then stop() end
end)
