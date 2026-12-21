--!strict
-- Камера: только от первого лица.
-- При аварии (ragdoll) камера отъезжает и летит за телом, потом возвращается.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local firstPerson = true -- вида от третьего лица нет
local crashCam = false
local crashPos = Vector3.zero
local crashDir = Vector3.new(0, 0, -1)

local function applyView()
	player:SetAttribute("FirstPerson", firstPerson)
	if firstPerson then
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = 0.5
	else
		player.CameraMaxZoomDistance = 40
		player.CameraMinZoomDistance = 14 -- сразу отодвинуть камеру
		task.delay(0.2, function()
			if not firstPerson then player.CameraMinZoomDistance = 6 end
		end)
	end
end
applyView()

---------------------------------------------------------------- камера полёта
local function torsoOf(char: Model): BasePart?
	return (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")) :: BasePart?
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function onRagdoll(char: Model)
	if char:GetAttribute("Ragdolled") then
		crashCam = true
		crashPos = camera.CFrame.Position
		local launch = char:GetAttribute("LaunchVel")
		local flat = if typeof(launch) == "Vector3" then launch * Vector3.new(1, 0, 1) else camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		crashDir = if flat.Magnitude > 1 then flat.Unit else Vector3.new(0, 0, -1)
		-- старт сзади и сверху, а не из головы
		local t = torsoOf(char)
		if t then crashPos = t.Position - crashDir * 6 + Vector3.new(0, 4, 0) end
		camera.CameraType = Enum.CameraType.Scriptable
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	else
		task.delay(0.35, function()
			if char:GetAttribute("Ragdolled") then return end
			crashCam = false
			camera.CameraType = Enum.CameraType.Custom
			applyView()
		end)
	end
end

local function onCharacter(char: Model)
	crashCam = false
	camera.CameraType = Enum.CameraType.Custom
	applyView()
	char:GetAttributeChangedSignal("Ragdolled"):Connect(function() onRagdoll(char) end)
end
if player.Character then onCharacter(player.Character) end
player.CharacterAdded:Connect(onCharacter)

-- открыто окно (верстак, магазин, итоги): освободить курсор, чтобы можно было нажать кнопки
local playerGui = player:WaitForChild("PlayerGui")
local function menuOpen(): boolean
	for _, g in playerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			for _, f in g:GetChildren() do
				if f:IsA("GuiObject") and f.Visible and (f:GetAttribute("Menu") or g.Name == "SkinShop") then return true end
			end
		end
	end
	return false
end
local menuAcc = 0
local isMenu = false
RunService:BindToRenderStep("MenuCursor", Enum.RenderPriority.Last.Value, function(dt)
	menuAcc += dt
	if menuAcc > 0.15 then
		menuAcc = 0
		isMenu = menuOpen()
		player:SetAttribute("MenuOpen", isMenu)
	end
	if isMenu then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	elseif firstPerson and not crashCam then
		-- от первого лица курсора нет: мышь в центре, вместо курсора точка прицела (PropClient)
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	else
		UserInputService.MouseIconEnabled = true
	end
end)

RunService:BindToRenderStep("CrashCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not crashCam then return end
	local char = player.Character
	local t = char and torsoOf(char)
	if not char or not t then return end
	local target = t.Position
	-- камера держится позади по направлению полёта
	local v = t.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if v.Magnitude > 12 then crashDir = crashDir:Lerp(v.Unit, math.min(1, dt * 1.5)).Unit end
	local desired = target - crashDir * 15 + Vector3.new(0, 7, 0)
	rayParams.FilterDescendantsInstances = {char}
	local hit = workspace:Raycast(target, desired - target, rayParams)
	if hit then desired = hit.Position + (target - desired).Unit * 1.5 end
	crashPos = crashPos:Lerp(desired, 1 - math.exp(-dt * 7))
	camera.CFrame = CFrame.lookAt(crashPos, target)
end)
