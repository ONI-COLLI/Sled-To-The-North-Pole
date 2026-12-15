--!strict
-- Предметы на клиенте: подсветка при наведении, предмет в руках перед камерой,
-- взмах при ударе, бросок и крепление к саням.
-- ЛКМ: взять / использовать · F: прикрепить к саням · G: бросить
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Shared.Config)
local C = Config.Cargo
local ITEMS = C.Items :: {[string]: any}
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PropAction = Remotes:WaitForChild("PropAction") :: RemoteEvent
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
local grabAction = ctx:WaitForChild("GrabUse") :: InputAction
local dropAction = ctx:WaitForChild("DropItem") :: InputAction
local attachAction = ctx:WaitForChild("AttachItem") :: InputAction

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local hovered: Model? = nil
local holding: Model? = nil
local swing = 0 -- 0..1, анимация взмаха
local grabbedAt = 0

local highlight = Instance.new("Highlight")
highlight.FillTransparency = 0.8; highlight.FillColor = Color3.fromRGB(255, 220, 120)
highlight.OutlineColor = Color3.fromRGB(255, 196, 0); highlight.DepthMode = Enum.HighlightDepthMode.Occluded
highlight.Parent = camera

local gui = Instance.new("ScreenGui"); gui.Name = "PropHud"; gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1); hint.Position = UDim2.new(0.5, 0, 1, -112); hint.Size = UDim2.fromOffset(640, 26)
hint.BackgroundTransparency = 1; hint.Font = Enum.Font.FredokaOne; hint.TextSize = 20
hint.TextColor3 = Color3.fromRGB(255, 226, 140); hint.TextStrokeTransparency = 0.4; hint.Text = ""; hint.Parent = gui
-- точка прицела от первого лица
local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5); dot.Position = UDim2.fromScale(0.5, 0.5); dot.Size = UDim2.fromOffset(6, 6)
dot.BackgroundColor3 = Color3.new(1, 1, 1); dot.BackgroundTransparency = 0.3; dot.Parent = gui
local dc = Instance.new("UICorner"); dc.CornerRadius = UDim.new(1, 0); dc.Parent = dot

local function firstPerson(): boolean
	return player:GetAttribute("FirstPerson") ~= false
end
local function rootOf(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function keyName(action: InputAction): string
	local b = action:FindFirstChild("KeyboardBinding") :: InputBinding?
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then b = action:FindFirstChild("GamepadBinding") :: InputBinding? end
	if not b then return "?" end
	if b.KeyCode == Enum.KeyCode.MouseLeftButton then return "LMB" end
	return UserInputService:GetStringForKeyCode(b.KeyCode) ~= "" and UserInputService:GetStringForKeyCode(b.KeyCode) or b.KeyCode.Name
end

-- на что смотрит игрок: центр экрана от первого лица, курсор — от третьего
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Include
local function findHover(root: BasePart): Model?
	local list = {}
	for _, m in CollectionService:GetTagged("Prop") do
		if not m:GetAttribute("Holder") then table.insert(list, m) end
	end
	if #list == 0 then return nil end
	castParams.FilterDescendantsInstances = list
	local ray: Ray
	if firstPerson() or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		ray = camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
	else
		local mp = UserInputService:GetMouseLocation()
		ray = camera:ViewportPointToRay(mp.X, mp.Y)
	end
	local camDist = (camera.CFrame.Position - root.Position).Magnitude
	local hit = workspace:Spherecast(ray.Origin, 0.6, ray.Direction * (C.GrabRange + camDist), castParams)
	if not hit then return nil end
	local m = hit.Instance:FindFirstAncestorOfClass("Model")
	if not m or not CollectionService:HasTag(m, "Prop") then return nil end
	if (hit.Position - root.Position).Magnitude > C.GrabRange then return nil end
	return m
end

local function inAttachZone(pos: Vector3): boolean
	local sled = workspace:FindFirstChild("Sled") :: Model?
	local base = sled and sled.PrimaryPart
	if not base then return false end
	local lp = base.CFrame:PointToObjectSpace(pos)
	local z = C.AttachZone
	return lp.X >= z.Min.X and lp.X <= z.Max.X and lp.Y >= z.Min.Y and lp.Y <= z.Max.Y and lp.Z >= z.Min.Z and lp.Z <= z.Max.Z
end

-- как держать предмет в руках
local GRIP: {[string]: CFrame} = {
	Pickaxe = CFrame.Angles(math.rad(65), math.rad(-15), 0),
	Axe = CFrame.Angles(math.rad(65), math.rad(-15), 0),
	Food = CFrame.Angles(0, 0, math.rad(90)), -- миска стоит ровно
	Firewood = CFrame.Angles(0, math.rad(20), 0),
	Kit = CFrame.Angles(0, math.rad(-20), 0),
}

RunService:BindToRenderStep("PropClient", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local root = rootOf()
	local char = player.Character
	dot.Visible = firstPerson() and camera.CameraType == Enum.CameraType.Custom
	holding = nil
	for _, m in CollectionService:GetTagged("Prop") do
		if m:GetAttribute("Holder") == player.UserId then holding = m break end
	end
	if not root or not char or char:GetAttribute("Ragdolled") then
		highlight.Adornee = nil; hovered = nil; hint.Text = ""
		return
	end

	local h = holding and holding.PrimaryPart
	if holding and h then
		hovered = nil
		local id = holding:GetAttribute("ItemId") :: string
		swing = math.max(0, swing - dt * 3.5)
		local swingRot = CFrame.Angles(-math.rad(80) * math.sin(math.pi * swing), 0, math.rad(15) * math.sin(math.pi * swing))
		local target: CFrame
		if firstPerson() then
			target = camera.CFrame * CFrame.new(1.45, -1.35, -3.3) * swingRot * (GRIP[id] or CFrame.new())
		else
			target = root.CFrame * CFrame.new(1.5, 0.8, -2.4) * swingRot * (GRIP[id] or CFrame.new())
		end
		local ap = h:FindFirstChild("HoldPos") :: AlignPosition?
		local ao = h:FindFirstChild("HoldRot") :: AlignOrientation?
		if ap then ap.Position = target.Position end
		if ao then ao.CFrame = target end
		-- сразу после захвата притягиваем предмет быстрее
		if os.clock() - grabbedAt < 0.25 and (h.Position - target.Position).Magnitude > 6 then
			h.AssemblyLinearVelocity = (target.Position - h.Position) * 12
		end
		local def = ITEMS[id]
		local useText = if def.Breaks then "hit" elseif id == "Food" then "eat" elseif id == "Firewood" then "make a fire" else "repair the sled"
		local attachText = if inAttachZone(h.Position) then ("%s attach to sled"):format(keyName(attachAction)) else "bring to sled to attach"
		hint.Text = ("%s %s  ·  %s %s  ·  %s  ·  %s drop"):format(def.Icon, def.Title, keyName(grabAction), useText, attachText, keyName(dropAction))
		highlight.Adornee = nil
		return
	end

	hovered = findHover(root)
	highlight.Adornee = hovered
	if hovered then
		local def = ITEMS[hovered:GetAttribute("ItemId") :: string]
		hint.Text = ("%s take %s %s"):format(keyName(grabAction), def.Icon, def.Title)
	else
		hint.Text = ""
	end
end)

grabAction.Pressed:Connect(function()
	local char = player.Character
	if not char or char:GetAttribute("Ragdolled") or player:GetAttribute("MenuOpen") then return end
	if holding then
		swing = 1
		PropAction:FireServer("use")
	elseif hovered then
		grabbedAt = os.clock()
		PropAction:FireServer("grab", hovered)
	end
end)

dropAction.Pressed:Connect(function()
	local m = holding
	local h = m and m.PrimaryPart
	local root = rootOf()
	if not m or not h or not root then return end
	-- физика предмета у нас: отпускаем и бросаем сразу, не дожидаясь сервера
	local ap = h:FindFirstChild("HoldPos") :: AlignPosition?
	local ao = h:FindFirstChild("HoldRot") :: AlignOrientation?
	if ap then ap.Enabled = false end
	if ao then ao.Enabled = false end
	local vel = camera.CFrame.LookVector * C.ThrowSpeed + Vector3.new(0, 8, 0) + root.AssemblyLinearVelocity
	h.AssemblyLinearVelocity = vel
	h.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 8
	PropAction:FireServer("drop", vel)
end)

attachAction.Pressed:Connect(function()
	if holding then PropAction:FireServer("attach") end
end)
