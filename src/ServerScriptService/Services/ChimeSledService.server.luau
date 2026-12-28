--!strict
-- Сани «Midnight Express» (роль Chime, новогодняя): часы на носу. Идут, только пока сани едут с водителем; раз в Config.MidnightSled.Every секунд
-- бьют: тепло всем, кто в санях, и рывок вперёд (его даёт клиент водителя, ChimeSledFX). Перед обрывами и на узкой дороге бой ждёт.
-- Атрибут саней ChimeNext — когда ударят (по общим часам), nil — часы стоят; ChimeLeft — сколько осталось.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local C = Config.MidnightSled
local Fx = Instance.new("RemoteEvent"); Fx.Name = "ChimeSledFx"; Fx.Parent = ReplicatedStorage.Remotes

local function warm(sled: Model)
	for _, p in Players:GetPlayers() do
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		if not hum or hum.Health <= 0 or not seat or not seat:IsDescendantOf(sled) then continue end
		p:SetAttribute("Warmth", math.min(Config.Warmth.Max, ((p:GetAttribute("Warmth") :: number?) or 0) + C.Warm))
		local heat = (p:GetAttribute("Heat") :: number?) or 0
		if heat > 0 then p:SetAttribute("Heat", math.max(0, heat - C.Warm)) end
	end
end
local left, told = C.Every, 0
RunState.RunReset.Event:Connect(function() left = C.Every end)
while true do
	local dt = task.wait(0.2)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not sled or not base or sled:GetAttribute("Role") ~= "Chime" then continue end
	local seat = sled:FindFirstChild("DriverSeat")
	local going = RunState.get("State") == "Riding" and not sled:GetAttribute("Broken") and seat ~= nil and seat:IsA("VehicleSeat") and seat.Occupant ~= nil
		and (base.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > C.MinSpeed
	if not going then
		if sled:GetAttribute("ChimeNext") ~= nil or sled:GetAttribute("ChimeLeft") == nil then sled:SetAttribute("ChimeLeft", left); sled:SetAttribute("ChimeNext", nil) end
		continue
	end
	left -= dt
	if left <= C.Warn + 0.5 and RunState.roadAhead((RunState.get("Distance") :: number?) or 0, C.Ahead + 100) then
		-- впереди обрыв: часы замерли и ждут, тиканья нет
		left = C.Warn + 0.5
		if sled:GetAttribute("ChimeNext") ~= nil or sled:GetAttribute("ChimeLeft") ~= left then sled:SetAttribute("ChimeLeft", left); sled:SetAttribute("ChimeNext", nil) end
		continue
	end
	if left <= 0 then
		left = C.Every
		warm(sled)
		Fx:FireAllClients()
	end
	local at = workspace:GetServerTimeNow() + left
	if sled:GetAttribute("ChimeNext") == nil or math.abs(told - at) > 0.35 then told = at; sled:SetAttribute("ChimeNext", at) end
end
