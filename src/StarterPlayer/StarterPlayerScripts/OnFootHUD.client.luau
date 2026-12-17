--!strict
-- M7: «Waiting for <name>», стрелка к саням и затемнение при возврате.
-- Только показывает; расстояния считает клиент по своим персонажам.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local S = Config.OnFoot
if not S or not S.Enabled then return end

local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local returnRemote = Remotes:WaitForChild("OnFootReturn") :: RemoteEvent
local callRemote = Remotes:WaitForChild("CallSled") :: RemoteEvent
local hornRemote = Remotes:WaitForChild("SledHorn") :: RemoteEvent
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local hornUntil = 0

local inputs = ReplicatedStorage:WaitForChild("Inputs")
local ctx = inputs:WaitForChild("PlayerContext")
local callAction = ctx:FindFirstChild("CallSled")
if not callAction or not callAction:IsA("InputAction") then
	callAction = Instance.new("InputAction")
	callAction.Name = "CallSled"
	callAction.Parent = ctx
	local kb = Instance.new("InputBinding")
	kb.Name = "KeyboardBinding"
	kb.KeyCode = Enum.KeyCode.H
	kb.Parent = callAction
end
;(callAction :: InputAction).Pressed:Connect(function()
	callRemote:FireServer()
end)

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
	local myRoot = rootOf(player)
	local now = os.clock()
	if now < hornUntil then
		waitLabel.Text = "HORN! The sled is here"
		waitLabel.TextColor3 = Color3.fromRGB(255, 193, 7)
		waitLabel.Visible = true
	elseif #waiting > 0 then
		local names = table.concat(waiting, ", ")
		if #names > 42 then names = #waiting .. " players" end
		waitLabel.Text = ("Waiting for %s"):format(names)
		waitLabel.TextColor3 = Color3.fromRGB(255, 193, 7)
		waitLabel.Visible = true
	elseif player:GetAttribute("InWild") then
		waitLabel.Text = "Too cold out here — head back to the road"
		waitLabel.TextColor3 = Color3.fromRGB(150, 215, 255)
		waitLabel.Visible = true
	else
		local nearHut = false
		if myRoot then
			for _, stop in CollectionService:GetTagged("LootStop") do
				if stop:IsA("Model") and stop:GetAttribute("Kind") == "Cabin"
					and (stop:GetPivot().Position - myRoot.Position).Magnitude <= 60
				then
					nearHut = true
					break
				end
			end
			if not nearHut then
				for _, mark in CollectionService:GetTagged("PlaceMark") do
					if mark:IsA("BasePart")
						and string.find(tostring(mark:GetAttribute("Title") or ""), "Hunter")
						and (mark.Position - myRoot.Position).Magnitude <= 60
					then
						nearHut = true
						break
					end
				end
			end
		end
		if nearHut then
			waitLabel.Text = "Hunter's Hut — warm up, search the crates"
			waitLabel.TextColor3 = Color3.fromRGB(160, 230, 150)
			waitLabel.Visible = true
		else
			waitLabel.Visible = false
		end
	end

	if myRoot and not seatedIn(player, sled) then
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

hornRemote.OnClientEvent:Connect(function()
	hornUntil = os.clock() + 1.5
end)
