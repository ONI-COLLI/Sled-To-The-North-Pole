--!strict
-- Новогодние подарки у игрока (GiftService): лежащий на снегу поблёскивает, чтобы его заметили с дороги;
-- сданный в лагере взлетает над санями и рассыпается искрами.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Sfx"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local Fx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GiftFx") :: RemoteEvent
local rgb = Color3.fromRGB
local GOLD, WARM, WHITE = rgb(255, 196, 84), rgb(255, 236, 180), Color3.new(1, 1, 1)

local function glint(m: Instance, h: Instance)
	if h.Name ~= "Handle" or not h:IsA("BasePart") or h:FindFirstChild("Glint") then return end
	local gold = m:GetAttribute("ItemId") == "GiftGold"
	local a = Instance.new("Attachment"); a.Name = "Glint"; a.Position = Vector3.new(0, h.Size.Y / 2, 0); a.Parent = h
	local stars = Vfx.emitter(a, { tex = "spark", color = Vfx.tint(WHITE, if gold then GOLD else WARM), size = {0, 0, 0.3, if gold then 1.5 else 1, 1, 0}, alpha = {0, 0.1, 1, 0.3},
		life = {0.7, 1.3}, speed = {0.6, 2.2}, spread = {50, 50}, glow = 1, rate = if gold then 5 else 3 })
	local glow = Vfx.emitter(a, { tex = "glow", color = Vfx.tint(if gold then GOLD else WARM), size = {0, 3, 0.5, if gold then 5 else 4, 1, 3}, alpha = {0, 1, 0.5, 0.72, 1, 1},
		life = {1.6, 1.6}, speed = {0, 0}, glow = 1, rate = 1.2, still = true })
	local function sync()
		local on = m:GetAttribute("Holder") == nil and m:GetAttribute("Attached") ~= true and not m:GetAttribute("CrowCarried")
		stars.Enabled = on; glow.Enabled = on
	end
	sync()
	local conn = m.AttributeChanged:Connect(function(name) if name == "Holder" or name == "Attached" or name == "CrowCarried" then sync() end end)
	a.Destroying:Connect(function() conn:Disconnect() end)
end
-- вдали модель приходит без деталей: они догружаются, когда сани подъехали, и уходят, когда отъехали
local function added(m: Instance)
	m.ChildAdded:Connect(function(h) glint(m, h) end)
	local h = m:FindFirstChild("Handle")
	if h then glint(m, h) end
end
CollectionService:GetInstanceAddedSignal("Gift"):Connect(added)
for _, m in CollectionService:GetTagged("Gift") do added(m) end

local function sledBase(): BasePart?
	for _, s in CollectionService:GetTagged("Sled") do
		if s:IsA("Model") and s:IsDescendantOf(workspace) and s.PrimaryPart then return s.PrimaryPart end
	end
	return nil
end
Fx.OnClientEvent:Connect(function(list: {Model})
	local base = sledBase()
	for i, m in list do
		-- вещь далеко и сюда не загружена
		local h = typeof(m) == "Instance" and m:FindFirstChild("Handle")
		if not h or not h:IsA("BasePart") then continue end
		local copy: {{p: BasePart, at: CFrame, size: Vector3}} = {}
		local from = h.CFrame
		for _, d in m:GetChildren() do
			if not d:IsA("BasePart") or d == h then continue end
			local c = d:Clone()
			for _, x in c:GetChildren() do if not x:IsA("SurfaceAppearance") and not x:IsA("DataModelMesh") then x:Destroy() end end
			c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.LocalTransparencyModifier = 0
			c.CFrame = d.CFrame; c.Parent = workspace.CurrentCamera
			table.insert(copy, { p = c, at = from:ToObjectSpace(d.CFrame), size = c.Size })
			d.LocalTransparencyModifier = 1
		end
		-- летит вместе с санями, даже если они едут
		local rel = if base and (base.Position - from.Position).Magnitude < 25 then base.CFrame:ToObjectSpace(from) else nil
		task.spawn(function()
			local t, TIME = -(i - 1) * 0.11, 0.75 -- взлетают по очереди, до этого стоят на санях
			local cf = from
			while t < TIME do
				t += RunService.Heartbeat:Wait()
				local k = math.clamp(t / TIME, 0, 1)
				local root = if rel and base and base.Parent then base.CFrame * rel else from
				cf = (root + Vector3.yAxis * 5.5 * (1 - (1 - k) ^ 2)) * CFrame.Angles(0, k * k * 9, 0)
				local s = (1 + 0.35 * math.sin(k * math.pi)) * (if k > 0.85 then (1 - k) / 0.15 * 0.9 + 0.1 else 1)
				for _, c in copy do c.p.Size = c.size * s; c.p.CFrame = cf * (c.at.Rotation + c.at.Position * s) end
			end
			for _, c in copy do c.p:Destroy() end
			Vfx.burst(cf, 26, { tex = "spark", color = Vfx.tint(WHITE, WARM, GOLD), size = {0, 1.1, 1, 0}, alpha = {0, 0, 1, 0.6}, life = {0.4, 0.9}, speed = {7, 18}, drag = 3, accel = Vector3.new(0, -14, 0), glow = 1 })
			Vfx.burst(cf, 1, { tex = "ring", color = Vfx.tint(WARM), size = {0, 0.6, 1, 6}, alpha = {0, 0.3, 1, 1}, life = {0.4, 0.4}, speed = {0, 0}, glow = 1, still = true })
			Sfx.play("Bell", cf.Position, 0.45, math.min(1.9, 1.05 + (i - 1) * 0.08), 160)
		end)
	end
end)
