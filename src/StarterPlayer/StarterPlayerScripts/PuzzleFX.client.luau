--!strict
-- Звуки загадок (камень, замок, лёд) и страница дневника на экране.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Fx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PuzzleFx") :: RemoteEvent

-- {звук, громкость, скорость}
local SFX: {[string]: {any}} = {
	click = {"rbxassetid://9113004501", 0.7, 1}, wrong = {"rbxassetid://9120270688", 0.6, 0.6}, solved = {"rbxassetid://1840076509", 0.5, 1},
	door = {"rbxassetid://9118047781", 0.7, 0.7}, ice = {"rbxassetid://9120801590", 0.8, 0.6}, fire = {"rbxassetid://9112912106", 0.4, 0.8}, page = {"rbxassetid://9113004501", 0.4, 1.6},
	rock = {"rbxassetid://9118047781", 0.9, 0.5}, crack = {"rbxassetid://9120801590", 0.9, 1.1},
	bell = {"rbxassetid://93529351909119", 1, 0.4}, saw = {"rbxassetid://9118047781", 0.8, 1.5},
	rune1 = {"rbxassetid://93529351909119", 0.5, 0.7}, rune2 = {"rbxassetid://93529351909119", 0.5, 0.85}, rune3 = {"rbxassetid://93529351909119", 0.5, 1}, rune4 = {"rbxassetid://93529351909119", 0.5, 1.2},
}
local out = Instance.new("AudioDeviceOutput"); out.Name = "PuzzleOutput"; out.Parent = SoundService
local function play(kind: string, pos: Vector3)
	local s = SFX[kind]
	if not s then return end
	local d = (workspace.CurrentCamera.CFrame.Position - pos).Magnitude
	if d > 220 then return end
	local a = Instance.new("AudioPlayer"); a.Asset = s[1]; a.Volume = s[2] * math.clamp(1 - d / 220, 0, 1); a.PlaybackSpeed = s[3]; a.Parent = out
	local w = Instance.new("Wire"); w.SourceInstance = a; w.TargetInstance = out; w.Parent = a
	a:Play()
	task.delay(8, function() a:Destroy() end)
end

local gui = Instance.new("ScreenGui"); gui.Name = "Journal"; gui.ResetOnSpawn = false; gui.DisplayOrder = 4
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local INK = Color3.fromRGB(74, 54, 42)
local page = Instance.new("Frame"); page.Size = UDim2.fromOffset(380, 290); page.AnchorPoint = Vector2.new(0, 0.5)
page.BackgroundColor3 = Color3.fromRGB(244, 230, 192); page.BorderSizePixel = 0; page.Visible = false; page:SetAttribute("NoSkin", true); page.Parent = gui
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = page
	local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(168, 138, 96); s.Thickness = 3; s.Parent = page
	local g = Instance.new("UIGradient"); g.Rotation = 70; g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(226, 208, 170)); g.Parent = page end
local function text(size: number, pos: UDim2, box: UDim2, font: Enum.Font): TextLabel
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Position = pos; t.Size = box; t.Font = font; t.TextSize = size
	t.TextColor3 = INK; t.TextWrapped = true; t.TextXAlignment = Enum.TextXAlignment.Left; t.TextYAlignment = Enum.TextYAlignment.Top
	t:SetAttribute("NoSkin", true); t.Parent = page
	return t
end
local date = text(26, UDim2.fromOffset(26, 20), UDim2.new(1, -52, 0, 30), Enum.Font.PatrickHand)
local body = text(23, UDim2.fromOffset(26, 60), UDim2.new(1, -52, 1, -104), Enum.Font.PatrickHand)
local foot = text(18, UDim2.new(0, 26, 1, -36), UDim2.new(1, -52, 0, 22), Enum.Font.PatrickHand)
foot.TextXAlignment = Enum.TextXAlignment.Right; foot.TextTransparency = 0.35
local shown = 0
local function journal(n: number, total: number, when: string, words: string)
	shown += 1
	local mine = shown
	date.Text = when; body.Text = words; foot.Text = ("page %d of %d"):format(n, total)
	page.Visible = true; page.Rotation = -8; page.Position = UDim2.new(0, -420, 0.5, 0)
	TweenService:Create(page, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, 28, 0.5, 20), Rotation = -2}):Play()
	task.delay(Config.Journal.Show, function()
		if shown ~= mine then return end
		TweenService:Create(page, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = UDim2.new(0, -440, 0.5, 40), Rotation = -10}):Play()
		task.wait(0.55)
		if shown == mine then page.Visible = false end
	end)
end

-- рычаг: резко вниз, пауза, обратно с лёгким качанием. hinge — ось вращения в мире
local function pull(lever: BasePart, hinge: CFrame)
	local rest = hinge:ToObjectSpace(lever.CFrame)
	local t0 = os.clock()
	play("click", hinge.Position)
	local clunk = false
	local con: RBXScriptConnection
	con = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local k = 0
		if t < 0.36 then k = (t / 0.36) ^ 2
		elseif t < 0.75 then
			local s = t - 0.36
			k = 1 - 0.07 * math.exp(-s * 12) * math.sin(s * 40)
			if not clunk then clunk = true; play("door", hinge.Position) end
		elseif t < 2.6 then
			local s = t - 0.75
			k = math.exp(-s * 3.2) * math.cos(s * 5)
		end
		if t >= 2.6 or not lever.Parent then con:Disconnect(); k = 0 end
		lever.CFrame = hinge * CFrame.Angles(math.rad(-65) * k, 0, 0) * rest
	end)
end

Fx.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any)
	if kind == "lever" then
		if typeof(a) == "Instance" and a:IsA("BasePart") and typeof(b) == "CFrame" then pull(a, b) end
		return
	end
	if kind == "journal" then journal(a, b, c, d) else play(kind, a) end
end)
