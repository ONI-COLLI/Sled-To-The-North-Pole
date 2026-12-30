--!strict
-- Как выглядят призраки (их ставит GhostService): тело плывёт и покачивается, ноги тают, с него сыплется снег, над головой имя.
-- И то, что они делают: тёплое дыхание к другу, крик, от которого разбегаются звери, и возвращение аптечкой.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Scene = require(Shared:WaitForChild("DeathScene"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Ui = require(Shared:WaitForChild("Ui"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Ghost") :: RemoteEvent
local folder = workspace:WaitForChild("Ghosts")
local player = Players.LocalPlayer
local rad, sin = math.rad, math.sin

type Ghost = { m: Model, root: BasePart, rest: {[Weld]: CFrame}, seed: number, lean: number, boo: number, breath: number, shine: (number) -> (), snow: ParticleEmitter }
local list: {[Model]: Ghost} = {}

local function add(m: Instance)
	if not m:IsA("Model") then return end
	local t0 = os.clock()
	while not m.PrimaryPart and m.Parent and os.clock() - t0 < 10 do task.wait(0.1) end
	local root = m.PrimaryPart
	if not root or list[m] then return end
	local mine = m:GetAttribute("Owner") == player.UserId
	local torso = (m:WaitForChild("LowerTorso", 3) or root) :: BasePart
	local snow = Vfx.emitter(torso, { tex = "snow", color = Vfx.tint(Color3.new(1, 1, 1), Color3.fromRGB(170, 215, 255)), size = {0, 0, 0.2, 0.34, 1, 0.1}, alpha = {0, 1, 0.15, 0.25, 1, 1},
		life = {1.1, 2}, speed = {0.3, 1.6}, spread = {60, 60}, accel = Vector3.new(0, -2.4, 0), rate = 13, glow = 0.7, dir = Enum.NormalId.Bottom, spin = 90 })
	Vfx.emitter(torso, { tex = "soft", color = Vfx.tint(Color3.fromRGB(205, 232, 255)), size = {0, 0.9, 1, 1.7}, alpha = {0, 1, 0.2, 0.86, 1, 1},
		life = {0.7, 1.1}, speed = {0.2, 0.8}, spread = {30, 30}, accel = Vector3.new(0, -1.5, 0), rate = 9, glow = 0.35, dir = Enum.NormalId.Bottom })
	local rest = {}
	for _, w in m:GetDescendants() do if w:IsA("Weld") then rest[w] = w.C0 end end
	list[m] = { m = m, root = root, rest = rest, seed = (((m:GetAttribute("Owner") :: number?) or 0) % 97) * 0.4, lean = 0, boo = -9, breath = -9,
		shine = Vfx.halo(root, 5.5, Color3.fromRGB(150, 200, 255), 260), snow = snow }
	-- свой призрак висит посреди экрана: он прозрачнее, чтобы не закрывал друга
	if mine then for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.LocalTransparencyModifier = 0.3 end end end
	if not mine then
		local b = Instance.new("BillboardGui"); b.Name = "GhostName"; b.Size = UDim2.fromOffset(200, 26); b.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0); b.MaxDistance = 110; b.LightInfluence = 0
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 1); t.Font = Ui.Font; t.TextSize = 16; t.TextColor3 = Color3.fromRGB(200, 228, 255)
		t.Text = tostring(m:GetAttribute("Title") or ""); t:SetAttribute("NoSkin", true); t.Parent = b
		Ui.ink(t)
		b.Parent = root
	end
end
local function drop(m: Instance) list[m :: Model] = nil end
folder.ChildAdded:Connect(add)
folder.ChildRemoved:Connect(drop)
for _, m in folder:GetChildren() do task.spawn(add, m) end

-- углы сустава: покой, качание, наклон от скорости, крик
local function pose(g: Ghost, name: string, t: number, boo: number, breath: number): CFrame
	local s, L = g.seed, g.lean
	if name == "Root" then return CFrame.new(0, sin(t * 1.7 + s) * 0.22, 0) * CFrame.Angles(rad(-6 * boo), 0, rad(sin(t * 1.1 + s) * 3))
	elseif name == "Waist" then return CFrame.Angles(rad(sin(t * 1.7 + s - 0.6) * 3 - 12 * boo + 8 * breath), 0, 0)
	elseif name == "Neck" then return CFrame.Angles(rad(18 * L + 14 * boo - 10 * breath), rad(sin(t * 0.7 + s) * 9), rad(sin(t * 0.9 + s) * 4))
	elseif name == "RightShoulder" or name == "LeftShoulder" then
		local k = if name == "RightShoulder" then 1 else -1
		return CFrame.Angles(rad(38 + sin(t * 1.5 + s + k * 0.5) * 9 - 46 * L + 105 * boo + 40 * breath), 0, rad(k * (14 + 26 * boo)))
	elseif name == "RightElbow" or name == "LeftElbow" then return CFrame.Angles(rad(34 + sin(t * 1.5 + s - 0.8) * 8 - 10 * boo + 20 * breath), 0, 0)
	elseif name == "RightWrist" or name == "LeftWrist" then return CFrame.Angles(rad(-26 + 40 * boo), 0, 0)
	elseif name == "RightHip" or name == "LeftHip" then
		local k = if name == "RightHip" then 0 else 1.3
		return CFrame.Angles(rad(8 + sin(t * 1.4 + s + k) * 7 - 34 * L - 10 * k), 0, 0)
	elseif name == "RightKnee" or name == "LeftKnee" then return CFrame.Angles(rad(-38 + sin(t * 1.4 + s - 0.7) * 8 + 14 * L), 0, 0)
	elseif name == "RightAnkle" or name == "LeftAnkle" then return CFrame.Angles(rad(-46), 0, 0) end
	return CFrame.identity
end
RunService:BindToRenderStep("GhostPose", Enum.RenderPriority.Character.Value + 1, function(dt)
	local t = os.clock()
	local cam = workspace.CurrentCamera.CFrame.Position
	for m, g in list do
		if not g.root.Parent then list[m] = nil continue end
		if (g.root.Position - cam).Magnitude > 260 then continue end
		local v = g.root.CFrame:VectorToObjectSpace(g.root.AssemblyLinearVelocity)
		g.lean += (math.clamp(-v.Z / 45, -0.3, 1) - g.lean) * (1 - math.exp(-dt * 4))
		local b = t - g.boo
		local boo = if b < 0.2 then b / 0.2 elseif b < 1 then 1 else math.max(0, 1 - (b - 1) / 0.5)
		local h = t - g.breath
		local breath = if h < 0 or h > 0.9 then 0 else sin(h / 0.9 * math.pi)
		if b < 0 or b > 1.5 then boo = 0 end
		for w, c0 in g.rest do if w.Parent and w.Name ~= "Wear" and w.Name ~= "Eye" then w.C0 = c0 * pose(g, w.Name, t, boo, breath) end end
		g.shine(0.22 + 0.06 * sin(t * 2 + g.seed) + 0.5 * boo)
	end
end)

local function ghostOf(id: any): Ghost?
	local m = folder:FindFirstChild("Ghost_" .. tostring(id))
	return if m then list[m :: Model] else nil
end
local function warm(g: Ghost, to: BasePart, cool: boolean)
	g.breath = os.clock()
	Sfx.play("Gust", g.root.Position, 0.35, 1.5, 70)
	local color = if cool then Vfx.tint(Color3.fromRGB(150, 220, 255)) else Vfx.tint(Color3.fromRGB(255, 214, 140), Color3.fromRGB(255, 160, 90))
	-- огоньки летят от груди призрака к другу
	for i = 1, 14 do
		task.delay(i * 0.045, function()
			local a = Vfx.spot(g.root.Position, 1.6)
			local e = Vfx.emitter(a, { tex = "orb", color = color, size = {0, 0.26, 1, 0.05}, alpha = {0, 0.25, 1, 1}, life = {0.25, 0.4}, speed = {0, 0.4}, rate = 34, glow = 0.6, bright = 1.1 })
			local from, side = g.root.CFrame * CFrame.new(0, 0.8, -1.2), Vector3.new(math.random() - 0.5, math.random() - 0.2, math.random() - 0.5) * 4
			local t = 0
			while t < 0.6 and to.Parent do
				t += RunService.PreRender:Wait()
				local k = math.min(1, t / 0.6)
				a.WorldPosition = from.Position:Lerp(to.Position, k * k * (3 - 2 * k)) + side * sin(k * math.pi)
			end
			e.Enabled = false
		end)
	end
	task.wait(0.75)
	if to.Parent then Vfx.burst(to.Position, 16, { tex = "orb", color = color, size = {0, 0.22, 1, 0}, alpha = {0, 0.2, 1, 1}, life = {0.5, 0.9}, speed = {3, 6}, accel = Vector3.new(0, 4, 0), glow = 0.6, bright = 1.1 }) end
end
local function scare(g: Ghost)
	g.boo = os.clock()
	local at = g.root.Position
	Sfx.play("Gust", at, 1, 0.8, 160); Sfx.play("IceGroan", at, 0.8, 1.35, 160)
	for i = 0, 2 do
		task.delay(0.12 * i, function() Vfx.wave(g.root.Position, 26 + i * 16, Color3.fromRGB(190, 225, 255), 0.8, 0.6) end)
	end
	Vfx.burst(at, 34, { tex = "snow", color = Vfx.tint(Color3.new(1, 1, 1)), size = {0, 0.6, 1, 0.1}, alpha = {0, 0, 1, 1}, life = {0.7, 1.3}, speed = {18, 34}, drag = 2.5, glow = 0.8 })
	Vfx.light(at, Color3.fromRGB(170, 215, 255), 60, 3, 0.9)
end
remote.OnClientEvent:Connect(function(what: any, a: any, b: any, c: any)
	if what == "revive" and typeof(a) == "Vector3" then
		Sfx.play("Triangle", a, 0.8, 1.1, 120); Sfx.play("Freeze", a, 0.7, 1.2, 120)
		Vfx.burst(a, 30, { tex = "snow", color = Vfx.tint(Color3.new(1, 1, 1), Color3.fromRGB(255, 210, 150)), size = {0, 0.6, 1, 0.1}, alpha = {0, 0, 1, 1}, life = {0.8, 1.5}, speed = {4, 12}, drag = 2, glow = 0.9 })
		Scene.flash(a, true)
		return
	end
	local g = ghostOf(a)
	if not g then return end
	if what == "warm" then
		local q = Players:GetPlayerByUserId(b)
		local to = q and q.Character and q.Character:FindFirstChild("UpperTorso")
		if to and to:IsA("BasePart") then warm(g, to, c == true) end
	elseif what == "scare" then scare(g) end
end)
