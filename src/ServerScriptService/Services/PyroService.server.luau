--!strict
-- Роль «Pyrotechnician» (новогодняя, за колокольчики): клавиша Q запускает салют. Через FLY секунд он разрывается впереди:
-- над дорогой повисают огни (рисует PyroFX у всех), а волки и звери рядом разбегаются (RunState.Scare).
-- Перезарядка — Config.Firework.Cooldown, время готовности — атрибут игрока FireworkAt (по нему подсказка в KeyHints).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local F = Config.Firework
local FLY = 0.8
local Fx = Instance.new("RemoteEvent"); Fx.Name = "FireworkFx"; Fx.Parent = ReplicatedStorage.Remotes

Fx.OnServerEvent:Connect(function(p: Player, look: any)
	if p:GetAttribute("Class") ~= "Pyro" or p:GetAttribute("InLobby") ~= false and p:GetAttribute("InLobby") ~= nil then return end
	local now = workspace:GetServerTimeNow()
	if ((p:GetAttribute("FireworkAt") :: number?) or 0) > now then return end
	if typeof(look) ~= "Vector3" or look ~= look or look.Magnitude > 2 then return end
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not root or not hum or hum.Health <= 0 or char:GetAttribute("Ragdolled") or char:GetAttribute("Frozen") then return end
	local flat = look * Vector3.new(1, 0, 1)
	flat = if flat.Magnitude > 0.05 then flat.Unit else root.CFrame.LookVector
	p:SetAttribute("FireworkAt", now + F.Cooldown)
	-- летит вместе с тем, кто едет: разрыв впереди саней, а не за ними
	local from = root.Position + Vector3.yAxis * 3
	local aim = from + flat * 55 + root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * FLY + Vector3.yAxis * 52
	Fx:FireAllClients(p, from, aim, FLY, flat)
	RunState.Loud:Fire(root.Position)
	task.wait(FLY)
	if root.Parent then RunState.Scare:Fire(root.Position, F.Radius, F.Calm) end
end)
Players.PlayerAdded:Connect(function(p) p:SetAttribute("FireworkAt", 0) end)
