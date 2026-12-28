--!strict
-- Салют пиротехника. Q — запустить (решает сервер, PyroService). Видят все: ракета, разрыв и три огня, которые Config.Firework.Light секунд
-- плывут над дорогой впереди того, кто запустил, и светят.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Fireworks = require(Shared:WaitForChild("Fireworks"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local Fx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("FireworkFx") :: RemoteEvent
local player = Players.LocalPlayer
local FLAT = Vector3.new(1, 0, 1)
local COLORS = { Color3.fromRGB(255, 206, 120), Color3.fromRGB(255, 176, 96), Color3.fromRGB(255, 222, 160) }
local AHEAD = { 30, 80, 130 }

local a = Instance.new("InputAction"); a.Name = "Firework"; a.Type = Enum.InputActionType.Bool
local k = Instance.new("InputBinding"); k.Name = "KeyboardBinding"; k.KeyCode = Enum.KeyCode.Q; k.Parent = a
a.Parent = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
a.Pressed:Connect(function()
	if player:GetAttribute("Class") ~= "Pyro" or player:GetAttribute("InLobby") or player:GetAttribute("SceneCam") ~= nil then return end
	Fx:FireServer(workspace.CurrentCamera.CFrame.LookVector)
end)

-- куда смотрит тот, за кем плывут огни: сани — по ходу, пеший — куда запустил
local function lead(p: Player, dir: Vector3): (Vector3?, Vector3)
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not root then return nil, dir end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local v = root.AssemblyLinearVelocity * FLAT
	if seat then
		local l = (if v.Magnitude > 10 then v else seat.CFrame.LookVector * FLAT)
		if l.Magnitude > 0.05 then return root.Position, l.Unit end
	end
	return root.Position, dir
end
local function lights(p: Player, at: Vector3, dir: Vector3)
	local list = {}
	for i, ahead in AHEAD do
		local g = Vfx.ghost(Vector3.one * 1.1, workspace.CurrentCamera); g.Name = "FireworkLight"; g.Shape = Enum.PartType.Ball; g.Material = Enum.Material.Neon; g.Color = COLORS[i]; g.Transparency = 0
		g.Position = at
		local l = Instance.new("PointLight"); l.Color = COLORS[i]; l.Range = 60; l.Brightness = 0; l.Parent = g
		local s = Vfx.emitter(g, { tex = "spark", color = Vfx.tint(Color3.new(1, 1, 1), COLORS[i]), size = {0, 0.9, 1, 0}, alpha = {0, 0, 1, 0.8}, life = {0.8, 1.6}, speed = {1, 4}, spread = {180, 180}, accel = Vector3.new(0, -9, 0), rate = 26, glow = 1, bright = 3 })
		table.insert(list, { g = g, l = l, s = s, shine = Vfx.halo(g, 13, COLORS[i], 420), ahead = ahead, pos = at })
	end
	local t, look = 0, dir
	while t < Config.Firework.Light do
		local dt = RunService.PreRender:Wait()
		t += dt
		local from, to = lead(p, dir)
		look = look:Lerp(to, 1 - math.exp(-dt * 2.5))
		look = if look.Magnitude > 0.05 then look.Unit else to
		local power = math.min(1, t / 0.5) * math.clamp((Config.Firework.Light - t) / 2, 0, 1)
		for i, x in list do
			if from then
				local side = look:Cross(Vector3.yAxis)
				local want = from + look * x.ahead + side * 7 * math.sin(t * 0.9 + i * 2.1) + Vector3.yAxis * (21 + 2 * math.sin(t * 1.3 + i))
				x.pos = x.pos:Lerp(want, 1 - math.exp(-dt * 4.5))
			end
			x.g.Position = x.pos
			x.l.Brightness = 3.4 * power * (0.93 + 0.07 * math.sin(t * 23 + i * 4))
			x.g.Transparency = 1 - math.min(1, power * 2)
			x.shine(power)
			x.s.Rate = 26 * power
		end
	end
	for _, x in list do x.g:Destroy() end
end
Fx.OnClientEvent:Connect(function(p: Player, from: Vector3, aim: Vector3, time: number, dir: Vector3)
	if (from - workspace.CurrentCamera.CFrame.Position).Magnitude > 700 then return end
	Sfx.play("FireBy", from, 0.7, 1.5, 200)
	Fireworks.rocket(from, 0, 58, 0.5, aim, time, function(at)
		Vfx.light(at, COLORS[1], 60, 4, 0.7)
		task.spawn(lights, p, at, dir)
	end)
end)
