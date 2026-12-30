--!strict
-- Клавиши сбоку: что сейчас можно нажать и что откроется. Вместо окна меню. Видны всегда, M прячет и возвращает.
-- Список зависит от дела: лобби, пешком, вещь в руках, деталь, водитель, пассажир. Справа внизу, над ломом и снежинками.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Belt = require(Shared:WaitForChild("Belt"))
local Controls = require(Shared:WaitForChild("Controls"))
local Ui = require(Shared:WaitForChild("Ui"))
local ITEMS = Config.Cargo.Items :: {[string]: any}
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "KeyHints"; gui.ResetOnSpawn = false; gui.DisplayOrder = 3; gui:SetAttribute("NoSkin", true)
Ui.autoScale(gui, true)
local box = Instance.new("Frame"); box.BackgroundTransparency = 1
box.AnchorPoint = Vector2.new(1, 1); box.Position = UDim2.new(1, -16, 1, -42); box.Size = UDim2.fromOffset(260, 200)
box.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local hidden = false -- игрок спрятал список клавишей M
local canInvite = false
local ROW = 23
local drawn = ""

local function draw(list: {string})
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local sign = if touch then "" else UserInputService.PreferredInput.Name .. tostring(hidden) .. table.concat(list, ",")
	if sign == drawn then return end
	drawn = sign
	if touch or #list == 0 then Ui.show(box, false, false) return end -- старые строки гаснут сами
	box:ClearAllChildren()
	local rows: {string} = {}
	for _, id in list do if Controls.key(id) ~= "" then table.insert(rows, id) end end
	for i, id in rows do
		local y = 200 - (#rows - i + 1) * ROW
		local cap, w = Controls.cap(box, Controls.key(id), 0.62)
		cap.Position = UDim2.fromOffset(260 - w, y)
		local a = Controls.ACTS[id]
		local what = if id == "Menu" and hidden then "Show keys" else a.text
		local l = Ui.label(box, what .. (if a.hold then " (hold)" else ""), 15, {
			TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(253 - w, 19), Position = UDim2.fromOffset(0, y),
		})
		Ui.ink(l)
	end
	Ui.show(box, true, false)
end

local function heldItem(): Model?
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("Holder") == player.UserId then return m end
	end
	return nil
end
local function carriedPart(char: Model): Model?
	for _, m in char:GetChildren() do
		if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) and not m:GetAttribute("Flying") then return m end
	end
	return nil
end
local function facingSled(root: BasePart): boolean
	local s = workspace:FindFirstChild("Sled")
	local base = s and s:IsA("Model") and s.PrimaryPart
	if not base or base.Anchored then return false end
	local p = base.CFrame:PointToObjectSpace(root.Position)
	if math.abs(p.X) > 8 or math.abs(p.Z) > 17 or math.abs(p.Y) > 8 then return false end
	return workspace.CurrentCamera.CFrame.LookVector:Dot((base.Position - root.Position).Unit) > 0.5
end

-- у саней можно сесть
local function nearSled(root: BasePart): boolean
	if player:GetAttribute("InLobby") then return false end
	local s = workspace:FindFirstChild("Sled")
	local base = s and s:IsA("Model") and s.PrimaryPart
	if not base then return false end
	local p = base.CFrame:PointToObjectSpace(root.Position)
	return math.abs(p.X) < 9 and math.abs(p.Z) < 19 and math.abs(p.Y) < 11
end

local function driving(seat: BasePart): {string}
	local list = { "Drive", "Steer", "Hop" }
	local sled = seat:FindFirstAncestorOfClass("Model")
	local engine = sled and sled:GetAttribute("Engine")
	if engine == "Rockets" or engine == "SodaGeyser" or engine == "RunWheel" or (Config :: any).Motors[engine or ""] then table.insert(list, "Boost") end
	for _, id in { "Horn", "Bail" } do table.insert(list, id) end
	return list
end

-- что игрок может сделать сейчас
local function options(): {string}
	if player:GetAttribute("SceneCam") == "watch" then -- выбыл и смотрит (Spectate)
		if player:GetAttribute("MenuOpen") and not player:GetAttribute("CursorFree") then return {} end
		local list = {}
		local ghosts = workspace:FindFirstChild("Ghosts")
		if ghosts and ghosts:FindFirstChild("Ghost_" .. player.UserId) then -- призрак: что готово, то и видно
			local now = workspace:GetServerTimeNow()
			if ((player:GetAttribute("GhostWarmAt") :: number?) or 0) <= now then table.insert(list, "GhostWarm") end
			if ((player:GetAttribute("GhostScareAt") :: number?) or 0) <= now then table.insert(list, "GhostScare") end
			table.insert(list, "GhostUp")
		end
		for _, id in { "WatchNext", "GoHome", "View", "Cursor" } do table.insert(list, id) end
		return list
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not root or hum.Health <= 0 then return {} end
	if char:GetAttribute("Ragdolled") or char:GetAttribute("Frozen") then return {} end
	-- на площадке курсор уже есть; в магазине и на спуске свои подсказки; под окном список не нужен
	local scene = player:GetAttribute("SceneCam")
	if scene == "pad" then return { "Invite" } end
	if scene ~= nil or player:GetAttribute("MenuOpen") and not player:GetAttribute("CursorFree") then return {} end
	if player:GetAttribute("InLobby") then
		local list = { "Shop", "Run", "View", "Cursor", "Invite" }
		if player:GetAttribute("LogNew") then table.insert(list, "News") end -- пока лог обновлений не прочитан (UpdatesUI)
		return list
	end
	local list = {}
	local item = heldItem()
	local spot = player:GetAttribute("CargoSpot") == true
	if item then
		local def = ITEMS[item:GetAttribute("ItemId") :: string]
		if def and def.Gun then
			table.insert(list, "Shoot")
			if not def.NoAim then table.insert(list, "Aim") end
			if ((item:GetAttribute("Ammo") :: number?) or 0) < def.Mag then table.insert(list, "Reload") end
		elseif def and def.Hold then
			local ghosts = workspace:FindFirstChild("Ghosts")
			if def.Medkit and ghosts and #ghosts:GetChildren() > 0 then table.insert(list, "Revive")
			elseif not spot then table.insert(list, if def.Medkit then "Heal" elseif def.Unwrap then "Unwrap" else "Launch") end
		elseif not (def and def.Gift) then table.insert(list, "Use") end
		if spot then table.insert(list, "Put"); table.insert(list, "Turn") end
		table.insert(list, "Drop")
		if def and not Belt.why(item:GetAttribute("ItemId") :: string) then table.insert(list, "Stow") end
		if hum.SeatPart then table.insert(list, "Bail")
		else
			if nearSled(root) then table.insert(list, "Sit") end
			table.insert(list, "Run")
		end
		return list
	end
	local part = carriedPart(char)
	if part then
		local sled = workspace:FindFirstChild("Sled")
		local base = sled and sled:IsA("Model") and sled.PrimaryPart
		local at = base and base:FindFirstChild("InstallSpot_" .. player.UserId) -- у саней подсказка переезжает туда
		local put = (at and at:FindFirstChild("InstallPrompt") or part:FindFirstChild("InstallPrompt", true)) :: ProximityPrompt?
		if put and put.Enabled then table.insert(list, "Put") end
		if spot then table.insert(list, "Turn") end
		table.insert(list, "Drop")
		return list
	end
	local seat = hum.SeatPart
	if seat and seat:IsA("Seat") then return { "Lean", "Hop", "Horn", "Bail" } end
	if seat and seat:IsA("VehicleSeat") then return driving(seat) end
	table.insert(list, "Take"); table.insert(list, "Interact")
	if not seat and facingSled(root) then table.insert(list, "Push") end
	if not seat and nearSled(root) then table.insert(list, "Sit") end
	for _, id in { "Run", "View", "Cursor" } do table.insert(list, id) end
	return list
end

local function refresh()
	local can = options()
	-- пиротехник: салют готов
	if #can > 0 and player:GetAttribute("Class") == "Pyro" and not player:GetAttribute("InLobby") and player:GetAttribute("SceneCam") == nil
		and ((player:GetAttribute("FireworkAt") :: number?) or 0) <= workspace:GetServerTimeNow() then table.insert(can, 1, "Firework") end
	local list = {}
	for _, id in can do
		-- спрятанный список всё же подскажет, как сесть в сани
		if (not hidden or id == "Sit") and (id ~= "Invite" or canInvite) then table.insert(list, id) end
	end
	if #can > 0 then table.insert(list, "Menu") end
	draw(list)
end
task.spawn(function()
	while true do
		refresh()
		task.wait(0.15)
	end
end)

---------------------------------------------------------------- M и приглашение друзей
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
local function key(name: string, code: Enum.KeyCode, pad: Enum.KeyCode?, fn: () -> ())
	local a = Instance.new("InputAction"); a.Name = name; a.Type = Enum.InputActionType.Bool
	local k = Instance.new("InputBinding"); k.Name = "KeyboardBinding"; k.KeyCode = code; k.Parent = a
	if pad then local g = Instance.new("InputBinding"); g.Name = "GamepadBinding"; g.KeyCode = pad; g.Parent = a end
	a.Parent = ctx
	a.Pressed:Connect(fn)
end
key("ToggleKeys", Enum.KeyCode.M, Enum.KeyCode.DPadRight, function()
	hidden = not hidden
	refresh()
end)
-- окно меню больше не открывается: его клавиша теперь у списка (скрипт Menu не тронут)
task.spawn(function()
	local old = ctx:WaitForChild("ToggleMenu", 60)
	if old and old:IsA("InputAction") then old.Enabled = false end
end)
task.spawn(function()
	local ok, can = pcall(function() return SocialService:CanSendGameInviteAsync(player) end)
	canInvite = ok and can == true
end)
key("InviteFriends", Enum.KeyCode.J, nil, function()
	if canInvite and player:GetAttribute("InLobby") then pcall(function() SocialService:PromptGameInvite(player) end) end
end)
