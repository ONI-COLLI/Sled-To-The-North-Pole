--!strict
-- Камера: от первого лица; колесом мыши можно отъехать в третье лицо и вернуться.
-- При аварии (ragdoll) камера отъезжает и летит за телом, потом возвращается.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local firstPerson = true -- колесо мыши: приблизил до упора — первое лицо, отъехал — третье
local MAX_ZOOM = 20
local crashCam = false
local crashPos = Vector3.zero
local crashDir = Vector3.new(0, 0, -1)

-- Вид выбирает игрок колесом, и он не меняется сам: ни при посадке и выходе из саней, ни после аварии.
-- Камера Roblox помнит отъезд отдельно для сиденья и для ходьбы, поэтому наш отъезд ставим сами:
-- минимум и максимум на миг одинаковые — камера встаёт ровно туда
local zoom = 0.5
local holdUntil = 0
local function applyView()
	firstPerson = zoom < 1.5
	player:SetAttribute("FirstPerson", firstPerson)
	holdUntil = os.clock() + 0.25
	-- порядок важен: минимум не может стать больше максимума
	player.CameraMinZoomDistance = 0.5
	player.CameraMaxZoomDistance = zoom
	player.CameraMinZoomDistance = zoom
end
applyView()
local subject: Instance? = nil
-- вид определяется по тому, насколько камера отъехала от головы
RunService:BindToRenderStep("ViewMode", Enum.RenderPriority.Camera.Value + 2, function()
	if crashCam or camera.CameraType ~= Enum.CameraType.Custom then return end
	if camera.CameraSubject ~= subject then
		subject = camera.CameraSubject
		applyView() -- сел или вышел: отъезд прежний
	end
	if holdUntil > 0 then
		if os.clock() < holdUntil then return end
		holdUntil = 0
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = MAX_ZOOM
	end
	local dist = (camera.Focus.Position - camera.CFrame.Position).Magnitude
	zoom = math.clamp(dist, 0.5, MAX_ZOOM)
	local fp = dist < 1.5
	if fp ~= firstPerson then
		firstPerson = fp
		player:SetAttribute("FirstPerson", fp)
	end
end)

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

-- Страховка: упал в яму, а тело уже поставили к саням — камера и тело не должны застрять в полёте
task.spawn(function()
	local stuck, limp = 0, 0
	while true do
		task.wait(0.5)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not char or not hum or hum.Health <= 0 then stuck, limp = 0, 0 continue end
		local rag = char:GetAttribute("Ragdolled") == true
		-- камера полёта без полёта или чужая камера
		if not rag and (crashCam or camera.CameraType ~= Enum.CameraType.Custom) then stuck += 1 else stuck = 0 end
		if stuck >= 4 then
			stuck = 0; crashCam = false
			player:SetAttribute("CrashCam", nil)
			hideBody()
			camera.CameraType = Enum.CameraType.Custom
			applyView()
		end
		local s = camera.CameraSubject
		if not crashCam and (not s or not s:IsDescendantOf(workspace) or s:IsA("Humanoid") and s ~= hum) then camera.CameraSubject = hum end
		-- лежит, хотя давно должен стоять
		if not rag and hum.PlatformStand then limp += 1 else limp = 0 end
		if limp >= 3 then limp = 0; hum.PlatformStand = false; hum:ChangeState(Enum.HumanoidStateType.GettingUp) end
	end
end)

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
-- левый Alt: показать курсор, ещё раз — убрать. Нужен для кнопок самого Roblox (микрофон, окно с аватаром):
-- меню по Esc их закрывает. Пока курсор на экране, игра считает, что открыто окно, и клики в мир не проходят
local cursorFree = false
local cursorGui = Instance.new("ScreenGui")
cursorGui.Name = "CursorHint"; cursorGui.ResetOnSpawn = false; cursorGui.DisplayOrder = 5; cursorGui.Enabled = false
local cursorPill = Ui.pill(cursorGui, UDim2.fromOffset(170, 26), UDim2.new(0.5, 0, 1, -52), Vector2.new(0.5, 1))
Ui.label(cursorPill, "Alt: back to the game", 14, {})
cursorGui.Parent = playerGui
local cursorAction = Instance.new("InputAction")
cursorAction.Name = "FreeCursor"; cursorAction.Type = Enum.InputActionType.Bool
local cursorKey = Instance.new("InputBinding")
cursorKey.Name = "KeyboardBinding"; cursorKey.KeyCode = Enum.KeyCode.LeftAlt; cursorKey.Parent = cursorAction
cursorAction.Parent = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
cursorAction.Pressed:Connect(function() cursorFree = not cursorFree end)
UserInputService.WindowFocusReleased:Connect(function() cursorFree = false end) -- Alt+Tab
local menuAcc = 0
local isMenu = false
RunService:BindToRenderStep("MenuCursor", Enum.RenderPriority.Last.Value, function(dt)
	menuAcc += dt
	if menuAcc > 0.15 then
		menuAcc = 0
		local window = menuOpen()
		isMenu = window or cursorFree
		cursorGui.Enabled = cursorFree and not window
		player:SetAttribute("MenuOpen", isMenu)
	end
	if isMenu then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	elseif not crashCam then
		-- курсора нет и от третьего лица: мышь в центре, вместо курсора точка прицела (PropClient).
		-- Камера крутится мышью без ПКМ: ПКМ занята (толкать сани)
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
