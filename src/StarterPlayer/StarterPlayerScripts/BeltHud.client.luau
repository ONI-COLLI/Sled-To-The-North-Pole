--!strict
-- Пояс внизу, левее середины: что убрано за спину и под какой клавишей. 1 и 2 — убрать вещь из рук на это место
-- или достать её (занято — поменять местами); на телефоне — нажать на само место.
-- Что где лежит, решает сервер (BeltService): атрибуты Belt1, Belt2 — предмет, BeltN1, BeltN2 — сколько в нём осталось.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Belt = require(Shared:WaitForChild("Belt"))
local Controls = require(Shared:WaitForChild("Controls"))
local Swing = require(Shared:WaitForChild("Swing"))
local Toss = require(Shared:WaitForChild("Toss"))
local Ui = require(Shared:WaitForChild("Ui"))
local Use = require(Shared:WaitForChild("Use"))
local ITEMS = Config.Cargo.Items :: {[string]: any}
local PropAction = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PropAction") :: RemoteEvent
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
local player = Players.LocalPlayer

local PIC, GAP = 36, 8
local gui = Instance.new("ScreenGui")
gui.Name = "BeltHud"; gui.ResetOnSpawn = false; gui.DisplayOrder = 2; gui:SetAttribute("NoSkin", true)
Ui.autoScale(gui, true)
-- левее скорости, полоски бега и строки предупреждений, правее шкал тепла
local row = Instance.new("Frame"); row.Name = "Row"; row.BackgroundTransparency = 1; row.Visible = false
row.AnchorPoint = Vector2.new(1, 1); row.Position = UDim2.new(0.5, -135, 1, -8); row.Size = UDim2.fromOffset(Belt.SLOTS * PIC + (Belt.SLOTS - 1) * GAP, PIC + 17)
row.Parent = gui

type Slot = { b: TextButton, art: Frame, drawn: string, id: string? }
local slots: {Slot} = {}
for i = 1, Belt.SLOTS do
	local b = Instance.new("TextButton"); b.Name = "Slot" .. i; b.Text = ""; b.AutoButtonColor = false; b.BackgroundTransparency = 1; b.BorderSizePixel = 0
	b.AnchorPoint = Vector2.new(0.5, 1); b.Parent = row
	local art = Instance.new("Frame"); art.Name = "Art"; art.BackgroundTransparency = 1; art.Size = UDim2.fromScale(1, 1); art.Parent = b
	slots[i] = { b = b, art = art, drawn = "" }
end
gui.Parent = player:WaitForChild("PlayerGui")

local function touching(): boolean return UserInputService.PreferredInput == Enum.PreferredInput.Touch end
local function itemAt(i: number): string? return player:GetAttribute("Belt" .. i) :: string? end

local function draw(i: number)
	local s = slots[i]
	local id, n = itemAt(i), player:GetAttribute("BeltN" .. i) :: number?
	local touch = touching()
	local sign = ("%s %s %s"):format(id or "", tostring(n), tostring(touch))
	if sign == s.drawn then return end
	s.drawn = sign
	-- под палец место крупнее
	local size = if touch then 48 else PIC
	s.b.Size = UDim2.fromOffset(size, if touch then size else PIC + 17)
	s.b.Position = UDim2.new(1, -(Belt.SLOTS - i + 0.5) * (size + GAP) + GAP / 2, 1, 0)
	s.art:ClearAllChildren()
	if touch then
		-- вид как у круглых кнопок (TouchButtons): иначе пустое место не найти
		local f = Instance.new("Frame"); f.Size = UDim2.fromScale(1, 1); f.BackgroundColor3 = Ui.Colors.Dark; f.BorderSizePixel = 0
		f.BackgroundTransparency = if id then 0.4 else 0.75
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
		f.Parent = s.art
	else
		local cap, w = Controls.cap(s.art, tostring(i), 0.5)
		cap.Position = UDim2.new(0.5, -w / 2, 1, -15)
		if not id then
			-- пусто: только бледная клавиша
			local parts = cap:GetDescendants()
			table.insert(parts, cap)
			for _, d: any in parts do
				if d:IsA("ImageLabel") then d.ImageTransparency = 0.65
				elseif d:IsA("TextLabel") then d.TextTransparency = 0.5
				elseif d:IsA("UIStroke") then d.Transparency = 0.8
				elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then d.BackgroundTransparency = 0.7 end
			end
		end
	end
	if id then
		Ui.mini(s.art, id, if ITEMS[id] then ITEMS[id].Icon else "🎒", { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(PIC, PIC),
			Position = UDim2.new(0.5, 0, 0, if touch then (size - PIC) / 2 else 0) })
		if n then
			local l = Ui.label(s.art, tostring(n), 14, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 3, 0, PIC - 14), Size = UDim2.fromOffset(30, 16),
				TextXAlignment = Enum.TextXAlignment.Right })
			Ui.ink(l)
		end
	end
	if id and id ~= s.id then Ui.pop(s.b, 1.2) end
	s.id = id
end

-- вещь в руках, которую можно убрать (HeldItem ставит PropClient)
local function canStow(): boolean
	local held = player:GetAttribute("HeldItem") :: string?
	return held ~= nil and Belt.why(held) == nil
end
local function awake(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return char ~= nil and hum ~= nil and hum.Health > 0 and not char:GetAttribute("Ragdolled") and not player:GetAttribute("InLobby")
		and player:GetAttribute("SceneCam") == nil and (not player:GetAttribute("MenuOpen") or player:GetAttribute("CursorFree") == true)
end

local function press(i: number)
	if not awake() or not (itemAt(i) or player:GetAttribute("HeldItem")) then return end
	local char = player.Character
	if char and canStow() then Swing.stop(char); Toss.stop(char); Use.stop(char) end -- начатый взмах не перейдёт к вещи с пояса
	PropAction:FireServer("belt", i) -- нельзя убрать — почему, скажет сервер
end
for i, code in { Enum.KeyCode.One, Enum.KeyCode.Two } do
	local a = Instance.new("InputAction"); a.Name = "Belt" .. i; a.Type = Enum.InputActionType.Bool
	local k = Instance.new("InputBinding"); k.Name = "KeyboardBinding"; k.KeyCode = code; k.Parent = a
	local tap = Instance.new("InputBinding"); tap.Name = "ButtonBinding"; tap.UIButton = slots[i].b; tap.Parent = a
	a.Parent = ctx
	a.Pressed:Connect(function() press(i) end)
end

while true do
	local any = false
	for i = 1, Belt.SLOTS do
		draw(i)
		any = any or itemAt(i) ~= nil
	end
	Ui.show(row, awake() and (any or canStow()))
	task.wait(0.1)
end
