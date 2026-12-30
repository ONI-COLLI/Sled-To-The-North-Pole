--!strict
-- Выбыл (жизни кончились): камера ходит за друзьями. Кого показать, решает сервер (SpectateService, атрибут Watching).
-- Камера обычная, как от третьего лица: мышь крутит, колесо приближает. Пока смотрит, SceneCam = "watch" —
-- по нему прячутся чужие шкалы и пояс, а список клавиш сбоку (KeyHints) показывает, как сменить друга и уйти.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Controls = require(Shared:WaitForChild("Controls"))
local Ui = require(Shared:WaitForChild("Ui"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Spectate") :: RemoteEvent
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local NEAR, FAR, FIRST = 6, 30, 14 -- отъезд камеры от друга: ближе, дальше, в начале
local ASK = 4 -- секунд ждём второго нажатия «в лобби»
local GREY = Color3.fromRGB(214, 224, 236)

---------------------------------------------------------------- имя друга снизу; на телефоне рядом стрелки и выход
local gui = Instance.new("ScreenGui"); gui.Name = "Spectate"; gui.ResetOnSpawn = false; gui.DisplayOrder = 3; gui.Enabled = false
gui:SetAttribute("NoSkin", true)
Ui.autoScale(gui, true)
local box = Instance.new("Frame"); box.BackgroundTransparency = 1; box.AnchorPoint = Vector2.new(0.5, 1)
box.Position = UDim2.new(0.5, 0, 1, -14); box.Size = UDim2.fromOffset(420, 52); box.Parent = gui
local small = Ui.label(box, "Watching", 15, { Size = UDim2.new(1, 0, 0, 18), TextColor3 = GREY })
Ui.ink(small)
local name = Ui.label(box, "", 26, { Size = UDim2.new(1, -110, 0, 32), Position = UDim2.fromOffset(55, 18), TextTruncate = Enum.TextTruncate.AtEnd })
Ui.ink(name)
local function tap(text: string, at: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton"); b.BackgroundTransparency = 1; b.Font = Ui.Font; b.Text = text; b.TextSize = 32
	b.TextColor3 = Color3.new(1, 1, 1); b.AnchorPoint = Vector2.new(0.5, 0.5); b.Position = at; b.Size = size; b.Parent = box
	Ui.ink(b)
	return b
end
local left = tap("<", UDim2.new(0, 30, 0, 30), UDim2.fromOffset(52, 52))
local right = tap(">", UDim2.new(1, -30, 0, 30), UDim2.fromOffset(52, 52))
local home = tap("Back to the lobby", UDim2.new(0.5, 0, 0, -22), UDim2.fromOffset(220, 44)); home.TextSize = 17
gui.Parent = player:WaitForChild("PlayerGui")

---------------------------------------------------------------- смотрим
local on = false
local askAt = -99

local function friend(): Player?
	local id = player:GetAttribute("Watching")
	return if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
end
local function draw()
	local q = friend()
	local asking = os.clock() - askAt < ASK
	small.Text = if asking then (if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "Tap again to leave your friends" else ("Press %s again to leave your friends"):format(Controls.key("GoHome")))
		elseif q then "Watching" else ""
	local text = if q then q.DisplayName else "Waiting for friends"
	gui.Enabled = on and not Ui.isMenuOpen() -- под окном итогов имя не нужно
	if name.Text ~= text then name.Text = text; Ui.pop(name, 1.08) end
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	left.Visible = touch; right.Visible = touch; home.Visible = touch
end
local function start()
	if on then return end
	on = true
	askAt = -99
	player:SetAttribute("SceneCam", "watch")
	player:SetAttribute("FirstPerson", false)
	-- сначала ставим ровно на FIRST, потом отпускаем колесо
	player.CameraMinZoomDistance = 0.5; player.CameraMaxZoomDistance = FIRST; player.CameraMinZoomDistance = FIRST
	task.delay(0.3, function()
		if not on then return end
		player.CameraMaxZoomDistance = FAR; player.CameraMinZoomDistance = NEAR
	end)
	draw()
end
local function finish()
	if not on then return end
	on = false
	gui.Enabled = false
	player:SetAttribute("SceneCam", nil) -- обычную камеру вернёт ViewCamera
end
-- тело ещё лежит — видно, отчего погиб; сервер уберёт его через пару секунд
local function sync()
	if not player:GetAttribute("Spectating") then finish() elseif not player.Character then start() end
end
player:GetAttributeChangedSignal("Spectating"):Connect(sync)
player:GetPropertyChangedSignal("Character"):Connect(sync)
player:GetAttributeChangedSignal("Watching"):Connect(function() if on then draw() end end)
sync()

-- точка над санями: вокруг самих саней камера оказалась бы внутри кузова
local above = Instance.new("Part"); above.Name = "WatchPoint"; above.Size = Vector3.one; above.Transparency = 1
above.Anchored = true; above.CanCollide = false; above.CanQuery = false; above.CanTouch = false
RunService:BindToRenderStep("Spectate", Enum.RenderPriority.Camera.Value - 1, function()
	if not on then
		if above.Parent then above.Parent = nil end
		return
	end
	local q = friend()
	local char = q and q.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local sled = workspace:FindFirstChild("Sled")
	-- друг далеко и ещё не подгрузился: пока видно сани
	local base = if sled and sled:IsA("Model") then sled.PrimaryPart else nil
	local at: Instance? = if hum and char and char:FindFirstChild("HumanoidRootPart") then hum elseif base then above else nil
	if at == above and base then above.CFrame = CFrame.new(base.Position + Vector3.yAxis * 8) end
	above.Parent = if at == above then workspace else nil
	if at and camera.CameraSubject ~= at then (camera :: any).CameraSubject = at end
	if camera.CameraType ~= Enum.CameraType.Custom then camera.CameraType = Enum.CameraType.Custom end
end)
task.spawn(function()
	while true do
		task.wait(0.25)
		if on then draw() end
	end
end)

---------------------------------------------------------------- клавиши
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
local function key(id: string, codes: {Enum.KeyCode}, fn: () -> ())
	local a = Instance.new("InputAction"); a.Name = id; a.Type = Enum.InputActionType.Bool
	for _, c in codes do
		local k = Instance.new("InputBinding"); k.Name = c.Name; k.KeyCode = c; k.Parent = a
	end
	a.Parent = ctx
	a.Pressed:Connect(function()
		if on and not Ui.isMenuOpen() and not UserInputService:GetFocusedTextBox() then fn() end
	end)
end
local function goHome()
	if os.clock() - askAt < ASK then askAt = -99; remote:FireServer("home") else askAt = os.clock() end
	draw()
end
key("WatchNext", { Enum.KeyCode.D, Enum.KeyCode.Right, Enum.KeyCode.ButtonR1 }, function() remote:FireServer("next") end)
key("WatchPrev", { Enum.KeyCode.A, Enum.KeyCode.Left, Enum.KeyCode.ButtonL1 }, function() remote:FireServer("prev") end)
key("GoHome", { Enum.KeyCode.B, Enum.KeyCode.ButtonY }, goHome)
left.Activated:Connect(function() remote:FireServer("prev") end)
right.Activated:Connect(function() remote:FireServer("next") end)
home.Activated:Connect(goHome)
