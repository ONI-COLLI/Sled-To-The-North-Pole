--!strict
-- Камера: от первого лица; колесом мыши можно отъехать в третье лицо и вернуться.
-- При аварии (ragdoll) камера отъезжает и летит за телом, потом возвращается.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ui = require(ReplicatedStorage.Shared.Ui)
local Tumble = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Tumble"))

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
if player:GetAttribute("SceneCam") == nil then applyView() end -- вернулся уже выбывшим: камеру держит Spectate
local subject: Instance? = nil
-- вид определяется по тому, насколько камера отъехала от головы
RunService:BindToRenderStep("ViewMode", Enum.RenderPriority.Camera.Value + 2, function()
	if crashCam or camera.CameraType ~= Enum.CameraType.Custom or player:GetAttribute("SceneCam") ~= nil then return end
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

-- От первого лица Roblox прячет своё тело и на камере полёта сам его не показывает.
-- Показываем, а потом возвращаем как было: Roblox помнит прошлое значение и заново не прячет
local hidden: {[Instance]: number} = {}
local function showBody(char: Model)
	for _, d in char:GetDescendants() do
		if (d:IsA("BasePart") or d:IsA("Decal")) and (d :: any).LocalTransparencyModifier ~= 0 then
			if not hidden[d] then hidden[d] = (d :: any).LocalTransparencyModifier end
			(d :: any).LocalTransparencyModifier = 0
		end
	end
end
local function hideBody()
	for d, was in hidden do (d :: any).LocalTransparencyModifier = if firstPerson then was else 0 end
	table.clear(hidden)
end

-- сцена с чужой камерой (атрибут SceneCam): "pad" — сани на площадке лобби (LobbyScene), своё тело видно; "shop" — витрина (SkinShopUI);
-- "watch" — выбыл и смотрит за друзьями (Spectate): камера обычная, но вокруг друга, мышь её крутит.
-- Камеру ведёт сцена; кончилась — возвращаем обычную
local function scene(): any return player:GetAttribute("SceneCam") end
player:GetAttributeChangedSignal("SceneCam"):Connect(function()
	if scene() == "watch" then
		crashCam = false -- погиб в полёте: тела уже нет
		player:SetAttribute("CrashCam", nil)
		table.clear(hidden)
		camera.CameraType = Enum.CameraType.Custom
	end
	if scene() then return end
	hideBody()
	if crashCam then return end
	camera.CameraType = Enum.CameraType.Custom
	applyView()
end)

local function onRagdoll(char: Model)
	if char:GetAttribute("Ragdolled") then
		crashCam = true
		way = 0
		player:SetAttribute("CrashCam", true)
		Tumble.hit = 0
		crashPos = camera.CFrame.Position
		local launch = char:GetAttribute("LaunchVel")
		local flat = if typeof(launch) == "Vector3" then launch * Vector3.new(1, 0, 1) else camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		crashDir = if flat.Magnitude > 1 then flat.Unit else Vector3.new(0, 0, -1)
		-- старт сзади и сверху, а не из головы
		local t = torsoOf(char)
		if t then crashPos = t.Position - crashDir * 6 + Vector3.new(0, 3, 0) end
		camera.CameraType = Enum.CameraType.Scriptable
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	else
		-- плавный подъём показываем целиком
		task.delay(if char:GetAttribute("SoftRise") then Tumble.RISE + 0.1 else 0.35, function()
			if char:GetAttribute("Ragdolled") or player.Character ~= char or not crashCam then return end
			crashCam = false
			player:SetAttribute("CrashCam", nil)
			hideBody()
			camera.CameraType = Enum.CameraType.Custom
			applyView()
		end)
	end
end

local function onCharacter(char: Model)
	crashCam = false
	player:SetAttribute("CrashCam", nil)
	table.clear(hidden)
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
		if not rag and not scene() and (crashCam or camera.CameraType ~= Enum.CameraType.Custom) then stuck += 1 else stuck = 0 end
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
				if f:IsA("GuiObject") and f.Visible and f:GetAttribute("Menu") then return true end
			end
		end
	end
	return false
end
-- левый Alt: показать курсор, ещё раз — убрать. Нужен для кнопок самого Roblox (микрофон, окно с аватаром):
-- меню по Esc их закрывает. Пока курсор на экране, игра считает, что открыто окно, и клики в мир не проходят
local cursorFree = false
local cursorLine = Ui.top(5); cursorLine.Text = "Alt: back to the game"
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
		local still = scene() ~= nil and scene() ~= "watch"
		isMenu = window or cursorFree or still
		cursorLine.Visible = cursorFree and not window and not still
		player:SetAttribute("MenuOpen", isMenu)
		player:SetAttribute("CursorFree", if cursorLine.Visible then true else nil) -- окна нет, только курсор: клавиши сбоку остаются
	end
	if scene() == "pad" and player.Character then showBody(player.Character) end
	if isMenu then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	elseif not crashCam then
		-- курсора нет и от третьего лица: мышь в центре. Точка прицела (PropClient) — только от первого лица.
		-- Камера крутится мышью без ПКМ: ПКМ занята (толкать сани)
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	else
		UserInputService.MouseIconEnabled = true
	end
end)

-- Место камеры вокруг тела. Если сзади склон или дерево, она встаёт сбоку, спереди или сверху:
-- вплотную к преграде она оказывалась внутри тела, и оно пропадало с экрана
local WAYS = { 0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, math.pi }
local way = 0
local function roomAt(target: Vector3, a: number): (Vector3, number)
	local off = CFrame.Angles(0, a, 0):VectorToWorldSpace(crashDir * -9.5) + Vector3.new(0, 4, 0)
	local hit = workspace:Spherecast(target + Vector3.yAxis * 0.5, 0.4, off, rayParams)
	return off.Unit, if hit then hit.Distance - 0.3 else off.Magnitude
end
local function crashSpot(target: Vector3): (Vector3, number)
	local dir, room = roomAt(target, way)
	if room >= 6 then return dir, room end
	for _, a in WAYS do
		local d, r = roomAt(target, a)
		if r >= 8 then way = a; return d, r end
		if r > room then way, dir, room = a, d, r end
	end
	if room < 5 then return Vector3.new(0, 1, 0.05).Unit, 9 end -- яма: смотрит сверху
	return dir, room
end

RunService:BindToRenderStep("CrashCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not crashCam then return end
	local char = player.Character
	local t = char and torsoOf(char)
	if not char or not t then return end
	local target = t.Position
	-- камера держится позади по направлению полёта
	local v = t.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if v.Magnitude > 12 then crashDir = crashDir:Lerp(v.Unit, math.min(1, dt * 1.5)).Unit end
	showBody(char)
	rayParams.FilterDescendantsInstances = {char}
	local dir, room = crashSpot(target)
	crashPos = crashPos:Lerp(target + dir * room, 1 - math.exp(-dt * 18))
	-- и по дороге на новое место не проходит сквозь тело
	local gap = crashPos - target
	if gap.Magnitude < 5 then crashPos = target + (if gap.Magnitude > 0.1 then gap.Unit else dir) * 5 end
	-- удар тела встряхивает камеру
	Tumble.hit = math.max(0, Tumble.hit - dt * 2.2)
	local a = Tumble.hit * Tumble.hit * 0.09
	local now = os.clock() * 38
	camera.CFrame = CFrame.lookAt(crashPos, target) * CFrame.Angles(math.sin(now) * a, math.sin(now * 1.3 + 1) * a, math.sin(now * 0.9 + 2) * a)
end)
