--!strict
-- M7: скольжение пешком по льду. Сервер ставит WalkSpeed = 0 и атрибут OnIce;
-- клиент сам разгоняет и тормозит персонажа по горизонтали с инерцией.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local S = Config.OnFoot
if not S or not S.Enabled or not S.IceSlide then return end

local player = Players.LocalPlayer

RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not root then return end
	if hum.SeatPart or char:GetAttribute("Frozen") or char:GetAttribute("Ragdolled") then return end

	if not player:GetAttribute("OnIce") then
		-- если сервер ещё не вернул скорость, не мешаем ему
		return
	end

	-- сервер держит 0 на льду; клиент двигает корень по инерции
	if hum.WalkSpeed ~= 0 then hum.WalkSpeed = 0 end
	local v = root.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z)
	local dir = hum.MoveDirection
	if dir.Magnitude > 0.1 then
		local d = Vector3.new(dir.X, 0, dir.Z)
		if d.Magnitude > 0.01 then
			local desired = d.Unit * S.IceWalkSpeed
			local delta = desired - flat
			local step = S.IceAccel * dt
			if delta.Magnitude > step then delta = delta.Unit * step end
			flat += delta
		end
	else
		local dec = S.IceFriction * dt
		if flat.Magnitude <= dec then
			flat = Vector3.zero
		else
			flat -= flat.Unit * dec
		end
	end
	root.AssemblyLinearVelocity = Vector3.new(flat.X, v.Y, flat.Z)
end)
