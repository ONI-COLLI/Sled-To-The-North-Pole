--!strict
-- Часы саней «Midnight Express» у игрока: стрелка обходит круг до боя, последние секунды тикают, потом удар, волна света и рывок (даёт водитель).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Bells = require(Shared:WaitForChild("Bells"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local Fx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ChimeSledFx") :: RemoteEvent
local player = Players.LocalPlayer
local C = Config.MidnightSled
local GOLD = Color3.fromRGB(255, 208, 110)

local function sledNow(): (Model?, BasePart?)
	local s = workspace:FindFirstChild("Sled")
	if not s or not s:IsA("Model") or s:GetAttribute("Role") ~= "Chime" then return nil, nil end
	return s, s.PrimaryPart
end
-- где часы: по стрелке; модели нет — над носом
local function clockAt(sled: Model, base: BasePart): CFrame
	local role = sled:FindFirstChild("Role")
	local hand = role and role:FindFirstChild("Hand")
	local axle = hand and hand:GetAttribute("Axle")
	return base.CFrame * (if typeof(axle) == "CFrame" then axle else CFrame.new(0, 3, -8))
end
local lastTick, shown = 0, 0
local acc = 0
RunService.PreRender:Connect(function(dt)
	acc += dt
	if acc < 0.05 then return end
	acc = 0
	local sled, base = sledNow()
	if not sled or not base then return end
	local at = sled:GetAttribute("ChimeNext") :: number?
	local left = if at then at - workspace:GetServerTimeNow() else (sled:GetAttribute("ChimeLeft") :: number?) or C.Every
	local goal = (1 - math.clamp(left / C.Every, 0, 1)) * math.pi * 2
	-- после боя стрелка не отматывается назад, а идёт дальше с двенадцати
	if goal < shown - math.pi then shown -= math.pi * 2 end
	shown += (goal - shown) * 0.35
	local role = sled:FindFirstChild("Role")
	local hand = role and role:FindFirstChild("Hand")
	local w = hand and hand:FindFirstChild("Turn")
	local axle = hand and hand:GetAttribute("Axle")
	if w and w:IsA("Weld") and typeof(axle) == "CFrame" then w.C0 = axle * CFrame.Angles(0, 0, -shown) end
	local n = math.ceil(left)
	if at and n ~= lastTick then
		if n >= 1 and n <= C.Warn then Sfx.play("Clunk", clockAt(sled, base).Position, 0.3 + (C.Warn - n) * 0.08, if n % 2 == 0 then 1.7 else 2, 90) end
		lastTick = n
	end
end)

local function driving(sled: Model): boolean
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	return seat ~= nil and seat:IsA("VehicleSeat") and seat:IsDescendantOf(sled)
end
Fx.OnClientEvent:Connect(function()
	local sled, base = sledNow()
	if not sled or not base or (base.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > 400 then return end
	local at = clockAt(sled, base)
	Sfx.play("BigBell", at.Position, 0.55, 1.15, 300)
	Bells.wave(at.Position, 0.45, base.Position - Vector3.yAxis * 1.5)
	-- золотой след, пока тянет
	local a = Instance.new("Attachment"); a.CFrame = CFrame.new(0, 0.4, base.Size.Z / 2); a.Parent = base
	local e = Vfx.emitter(a, { tex = "spark", color = Vfx.tint(Color3.new(1, 1, 1), GOLD), size = {0, 1.3, 1, 0}, alpha = {0, 0, 1, 0.8}, life = {0.4, 0.9}, speed = {3, 9}, spread = {50, 50}, accel = Vector3.new(0, -4, 0), rate = 90, glow = 1, bright = 3 })
	local t = 0
	while t < C.Time and base.Parent do
		local dt = RunService.Heartbeat:Wait()
		local step = math.min(dt, C.Time - t)
		t += dt
		if driving(sled) and not base.Anchored and base.AssemblyLinearVelocity.Magnitude < C.Top then
			base:ApplyImpulse(base.CFrame.LookVector * C.Boost / C.Time * step * base.AssemblyMass)
		end
	end
	e.Enabled = false
	task.delay(1.2, function() a:Destroy() end)
end)
