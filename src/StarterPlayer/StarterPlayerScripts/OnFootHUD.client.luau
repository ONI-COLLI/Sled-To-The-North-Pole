--!strict
-- M7: «Waiting for <name>», стрелка к саням и затемнение при возврате.
-- Только показывает; расстояния считает клиент по своим персонажам.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local S = Config.OnFoot
if not S or not S.Enabled then return end

local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local returnRemote = Remotes:WaitForChild("OnFootReturn") :: RemoteEvent
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

---------------------------------------------------------------- гудок саней: H, на геймпаде вниз на крестовине
local horn = Remotes:WaitForChild("SledHorn") :: RemoteEvent
local hornUntil = 0
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
local hornAction = (ctx:FindFirstChild("SledHorn") or ctx:WaitForChild("DropItem"):Clone()) :: InputAction
if not hornAction.Parent then
	hornAction.Name = "SledHorn"
	;(hornAction:FindFirstChild("KeyboardBinding") :: InputBinding).KeyCode = Enum.KeyCode.H
	;(hornAction:FindFirstChild("GamepadBinding") :: InputBinding).KeyCode = Enum.KeyCode.DPadDown
	hornAction.Parent = ctx
end
-- H занята, пока на экране подсказка починки
local fixShown: {[ProximityPrompt]: boolean} = {}
ProximityPromptService.PromptShown:Connect(function(pr)
	if pr.KeyboardKeyCode == Enum.KeyCode.H then fixShown[pr] = true end
	-- «Help carry» на детали в своих руках не нужна
	if pr.Name == "HelpPrompt" and player.Character and pr:IsDescendantOf(player.Character) then pr.Enabled = false end
end)
ProximityPromptService.PromptHidden:Connect(function(pr) fixShown[pr] = nil end)
hornAction.Pressed:Connect(function()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart and not next(fixShown) then horn:FireServer() end
end)
horn.OnClientEvent:Connect(function() hornUntil = os.clock() + 3 end)

local GOLD, COLD = Color3.fromRGB(255, 193, 7), Color3.fromRGB(150, 215, 255)
local gui = Instance.new("ScreenGui")
gui.Name = "OnFootHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.IgnoreGuiInset = false -- как RunHud
local scale = Instance.new("UIScale")
scale.Parent = gui

local waitLabel = Instance.new("TextLabel")
waitLabel.AnchorPoint = Vector2.new(0.5, 0)
waitLabel.Position = UDim2.new(0.5, 0, 0, 104)
waitLabel.Size = UDim2.fromOffset(520, 28)
waitLabel.BackgroundTransparency = 1
waitLabel.Font = Enum.Font.FredokaOne
waitLabel.TextSize = 20
waitLabel.TextColor3 = Color3.fromRGB(255, 193, 7)
waitLabel.TextStrokeColor3 = Color3.fromRGB(30, 42, 56)
waitLabel.TextStrokeTransparency = 0.4
waitLabel.Text = ""
waitLabel.Visible = false
waitLabel.Parent = gui

local arrow = Instance.new("TextLabel")
arrow.AnchorPoint = Vector2.new(0.5, 1)
arrow.Position = UDim2.new(0.5, 0, 1, -150) -- выше подсказки «Run back and sit in the sled»
arrow.Size = UDim2.fromOffset(360, 34)
arrow.BackgroundColor3 = Color3.fromRGB(30, 42, 56)
arrow.BackgroundTransparency = 0.15
arrow.Font = Enum.Font.FredokaOne
arrow.TextSize = 20
arrow.TextColor3 = Color3.new(1, 1, 1)
arrow.Text = ""
arrow.Visible = false
arrow.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = arrow

local fade = Instance.new("Frame")
fade.Size = UDim2.fromScale(1, 1)
fade.BackgroundColor3 = Color3.new(0, 0, 0)
fade.BackgroundTransparency = 1
fade.ZIndex = 20
fade.Parent = gui

gui.Parent = player:WaitForChild("PlayerGui")

local function fit()
	local vp = camera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.6, 1.2)
end
fit()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function seatedIn(p: Player, sled: Model): boolean
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsDescendantOf(sled)
end

local function arrowFor(localPos: Vector3, target: Vector3): string
	local v = camera.CFrame:VectorToObjectSpace(target - localPos)
	local angle = math.deg(math.atan2(v.X, -v.Z))
	if angle > -45 and angle <= 45 then return "↑" end
	if angle > 45 and angle <= 135 then return "→" end
	if angle < -45 and angle >= -135 then return "←" end
	return "↓"
end

RunService.Heartbeat:Connect(function()
	if Ui.isMenuOpen() then
		waitLabel.Visible = false
		arrow.Visible = false
		return
	end
	local st = info:GetAttribute("State")
	local sled = workspace:FindFirstChild("Sled")
	if st ~= "Riding" or not sled or not sled:IsA("Model") or not sled.PrimaryPart then
		waitLabel.Visible = false
		arrow.Visible = false
		return
	end
	local base = sled.PrimaryPart

	local waiting: {string} = {}
	for _, p in Players:GetPlayers() do
		local r = rootOf(p)
		if p ~= player and r and not seatedIn(p, sled) and (r.Position - base.Position).Magnitude > S.WaitDistance then
			table.insert(waiting, p.DisplayName)
		end
	end
	local aboard = seatedIn(player, sled)
	waitLabel.TextColor3 = GOLD
	if os.clock() < hornUntil and not aboard then
		Ui.setText(waitLabel, "📯 The sled is calling you back!")
		waitLabel.Visible = true
	elseif not aboard and player:GetAttribute("InWild") and not player:GetAttribute("RoadDist") then -- дальше подсказывает OffRoadHUD
		Ui.setText(waitLabel, "❄ Too cold out here: head back to the road")
		waitLabel.TextColor3 = COLD
		waitLabel.Visible = true
	elseif #waiting > 0 then
		local names = table.concat(waiting, ", ")
		if #names > 42 then names = #waiting .. " players" end
		local key = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "D-Pad Down" else "H"
		Ui.setText(waitLabel, if aboard then ("Waiting for %s  ·  %s horn"):format(names, key) else ("Waiting for %s"):format(names))
		waitLabel.Visible = true
	else
		waitLabel.Visible = false
	end

	local myRoot = rootOf(player)
	arrow.TextColor3 = if os.clock() < hornUntil then GOLD else Color3.new(1, 1, 1)
	if myRoot and not aboard then
		local d = (myRoot.Position - base.Position).Magnitude
		arrow.Text = ("Sled %d m  %s"):format(math.floor(d + 0.5), arrowFor(myRoot.Position, base.Position))
		arrow.Visible = true
	else
		arrow.Visible = false
	end
end)

returnRemote.OnClientEvent:Connect(function()
	fade.BackgroundTransparency = 0
	TweenService:Create(fade, TweenInfo.new(0.45), {BackgroundTransparency = 1}):Play()
end)
