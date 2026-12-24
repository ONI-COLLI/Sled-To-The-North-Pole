--!strict
-- Края экрана: оранжевые, когда перегреваешься (атрибут Heat), огненные, когда горишь, фиолетовые от спор (DizzyUntil).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local rgb = Color3.fromRGB

local gui = Instance.new("ScreenGui"); gui.Name = "HeatFX"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = -4; gui.Enabled = false
local edges: {{f: Frame, mul: number}} = {}
for _, d in {
	{ size = UDim2.fromScale(1, 0.3), pos = UDim2.fromScale(0, 0), rot = 90, mul = 0.8 },
	{ size = UDim2.fromScale(1, 0.34), pos = UDim2.fromScale(0, 0.66), rot = -90, mul = 1 },
	{ size = UDim2.fromScale(0.24, 1), pos = UDim2.fromScale(0, 0), rot = 0, mul = 0.9 },
	{ size = UDim2.fromScale(0.24, 1), pos = UDim2.fromScale(0.76, 0), rot = 180, mul = 0.9 },
} do
	local f = Instance.new("Frame"); f.Name = "Edge"; f.Size = d.size; f.Position = d.pos; f.BorderSizePixel = 0; f.BackgroundTransparency = 1
	f:SetAttribute("NoSkin", true)
	local g = Instance.new("UIGradient"); g.Rotation = d.rot
	g.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.4, 0.65), NumberSequenceKeypoint.new(1, 1)})
	g.Parent = f; f.Parent = gui
	table.insert(edges, { f = f, mul = d.mul })
end
gui.Parent = player:WaitForChild("PlayerGui")

local shown = 0
local color = rgb(255, 140, 40)
RunService.PreRender:Connect(function(dt)
	local heat = (player:GetAttribute("Heat") :: number?) or 0
	local char = player.Character
	local burning = char ~= nil and char:GetAttribute("Burning") == true
	if char and burning then
		-- себя не тушат: подсказка только для товарищей
		local prompt = char:FindFirstChild("DousePrompt", true)
		if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled then prompt.Enabled = false end
		-- от первого лица пламя с головы и груди закрыло бы весь экран
		local cam = workspace.CurrentCamera
		local head = char:FindFirstChild("Head") :: BasePart?
		local near = head ~= nil and (cam.CFrame.Position - head.Position).Magnitude < 2.5
		for _, name in {"Head", "UpperTorso", "Torso"} do
			local limb = char:FindFirstChild(name)
			local fire = limb and limb:FindFirstChild("HeatFire")
			if fire and fire:IsA("ParticleEmitter") and fire.Enabled == near then fire.Enabled = not near end
		end
	end
	local dizzy = ((player:GetAttribute("DizzyUntil") :: number?) or 0) > workspace:GetServerTimeNow()
	local want = if burning then 0.8 elseif dizzy then 0.7 else math.clamp((heat - 55) / 45, 0, 1) * 0.55
	if player:GetAttribute("InLobby") == true then want = 0 end
	shown += (want - shown) * math.min(1, dt * 3)
	if shown < 0.01 then
		if gui.Enabled then gui.Enabled = false end
		return
	end
	gui.Enabled = true
	color = color:Lerp(if dizzy and not burning then rgb(170, 90, 255) elseif burning then rgb(255, 80, 20) else rgb(255, 140, 40), math.min(1, dt * 5))
	local flicker = if burning then 0.8 + 0.35 * math.noise(os.clock() * 6, 2.7) else 0.92 + 0.08 * math.sin(os.clock() * 3)
	for _, e in edges do e.f.BackgroundColor3 = color; e.f.BackgroundTransparency = 1 - math.clamp(shown * e.mul * flicker, 0, 0.95) end
	if dizzy then
		local cam = workspace.CurrentCamera
		cam.CFrame *= CFrame.Angles(0, 0, 0.05 * shown * math.sin(os.clock() * 3.2))
	end
end)
