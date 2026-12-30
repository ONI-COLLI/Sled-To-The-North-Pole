--!strict
-- Окно админки (клавиша K). Есть только у тех, чей UserId в Config.Party.Admins; права ещё раз проверяет AdminService.
-- Слева вкладки, сверху поиск по всем вкладкам и выбор местности. Плитки рисуются по Shared.AdminList при первом открытии.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local player = Players.LocalPlayer
if not table.find(Config.Party.Admins, player.UserId) then return end

local List = require(ReplicatedStorage.Shared:WaitForChild("AdminList")) :: any
local Ui = require(ReplicatedStorage.Shared:WaitForChild("Ui"))
local C = Ui.Colors
local action = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("AdminAction") :: RemoteEvent
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold) -- в шрифте игры нет русских букв
local THIN = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)
local LIT = Color3.fromRGB(64, 78, 102) -- выбранная вкладка и плитка под курсором
local W, H, SIDE = 940, 590, 158

local gui = Instance.new("ScreenGui"); gui.Name = "AdminUI"; gui.ResetOnSpawn = false; gui.DisplayOrder = 20
gui:SetAttribute("NoSkin", true)
Ui.autoScale(gui)
local win = Ui.window(gui, "", { Name = "Admin", Width = W, Height = H })

local close = win:FindFirstChild("CloseButton")
if close and close:IsA("GuiObject") then close.Size = UDim2.fromOffset(32, 32); close.Position = UDim2.new(1, -14, 0, 14); close.BackgroundColor3 = C.Row end

local function round(i: Instance, r: number) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = i end
local function label(parent: Instance, s: string, size: number, font: Font, color: Color3, pos: UDim2, dim: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Text = s; l.TextSize = size; l.FontFace = font; l.TextColor3 = color
	l.Position = pos; l.Size = dim; l.TextXAlignment = Enum.TextXAlignment.Left; l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end
local function button(parent: Instance, s: string, size: number, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true; b.BackgroundColor3 = color; b.BorderSizePixel = 0; b.FontFace = FONT; b.TextSize = size; b.TextColor3 = C.White; b.Text = s
	round(b, 7); b.Parent = parent
	return b
end
-- string.lower не знает русских букв
local function lower(s: string): string
	local out = {}
	for _, c in utf8.codes(string.lower(s)) do
		if c >= 0x410 and c <= 0x42F then c += 32 elseif c == 0x401 or c == 0x451 then c = 0x435 end
		table.insert(out, utf8.char(c))
	end
	return table.concat(out)
end

---------------------------------------------------------------- верх: поиск и местность
label(win, "Админка", 20, FONT, C.White, UDim2.fromOffset(20, 14), UDim2.fromOffset(SIDE - 10, 32))
local find = Instance.new("TextBox"); find.Name = "Search"
find.Position = UDim2.fromOffset(SIDE + 22, 14); find.Size = UDim2.fromOffset(360, 32); find.BackgroundColor3 = C.Row; find.BorderSizePixel = 0
find.FontFace = THIN; find.TextSize = 15; find.TextColor3 = C.White; find.PlaceholderColor3 = C.Grey; find.PlaceholderText = "Поиск: медведь, rifle, мост…"
find.Text = ""; find.ClearTextOnFocus = false; find.TextXAlignment = Enum.TextXAlignment.Left; find.ClipsDescendants = true
round(find, 7)
local fp = Instance.new("UIPadding"); fp.PaddingLeft = UDim.new(0, 12); fp.PaddingRight = UDim.new(0, 12); fp.Parent = find
find.Parent = win

local biome: string? = nil
local pick = button(win, "Местность: любая", 14, C.Row)
pick.Name = "Biome"; pick.Position = UDim2.fromOffset(SIDE + 392, 14); pick.Size = UDim2.fromOffset(230, 32)
local menu = Instance.new("Frame"); menu.Name = "BiomeMenu"; menu.Visible = false; menu.ZIndex = 5; menu.BackgroundColor3 = Color3.fromRGB(24, 30, 42); menu.BorderSizePixel = 0
menu.Position = UDim2.fromOffset(SIDE + 392, 52); menu.Size = UDim2.fromOffset(300, 262); round(menu, 9); menu.Parent = win
local mp = Instance.new("UIPadding"); mp.PaddingLeft = UDim.new(0, 8); mp.PaddingTop = UDim.new(0, 8); mp.Parent = menu
local mg = Instance.new("UIGridLayout"); mg.CellSize = UDim2.fromOffset(139, 29); mg.CellPadding = UDim2.fromOffset(6, 6); mg.SortOrder = Enum.SortOrder.LayoutOrder; mg.Parent = menu
local choices: {[string]: TextButton} = {}
local function setBiome(id: string?, name: string)
	biome = id
	pick.Text = "Местность: " .. name
	menu.Visible = false
	for k, b in choices do b.BackgroundColor3 = if k == (id or "") then C.Orange else C.Row end
end
local function choice(n: number, id: string?, name: string)
	local b = button(menu, name, 13, C.Row); b.ZIndex = 6; b.LayoutOrder = n
	choices[id or ""] = b
	b.Activated:Connect(function() setBiome(id, name) end)
end
choice(0, nil, "любая")
for _, tab in List do
	if tab.Id == "Biomes" then for n, it in tab.Items do choice(n, it.Id, it.Short) end end
end
setBiome(nil, "любая")
pick.Activated:Connect(function() menu.Visible = not menu.Visible end)

---------------------------------------------------------------- вкладки и плитки
local side = Instance.new("Frame"); side.Name = "Tabs"; side.BackgroundTransparency = 1
side.Position = UDim2.fromOffset(12, 60); side.Size = UDim2.new(0, SIDE, 1, -72); side.Parent = win
local sl = Instance.new("UIListLayout"); sl.Padding = UDim.new(0, 4); sl.SortOrder = Enum.SortOrder.LayoutOrder; sl.Parent = side
local page = Instance.new("ScrollingFrame"); page.Name = "Page"; page.BackgroundTransparency = 1; page.BorderSizePixel = 0
page.Position = UDim2.fromOffset(SIDE + 22, 60); page.Size = UDim2.new(1, -(SIDE + 34), 1, -72)
page.ScrollBarThickness = 6; page.ScrollBarImageColor3 = C.Grey; page.CanvasSize = UDim2.new(); page.AutomaticCanvasSize = Enum.AutomaticSize.Y; page.Parent = win
local pl = Instance.new("UIListLayout"); pl.Padding = UDim.new(0, 10); pl.SortOrder = Enum.SortOrder.LayoutOrder; pl.Parent = page
local none = label(page, "Ничего не нашлось", 15, THIN, C.Grey, UDim2.new(), UDim2.new(1, 0, 0, 30)); none.Visible = false; none.LayoutOrder = 10000

type Tile = { frame: TextButton, key: string }
type Group = { frame: Frame, grid: Frame, tab: string, tiles: {Tile} }
local groups: {Group} = {}
local tabs: {[string]: TextButton} = {}
local current = "Tools"
local STAY = { Tool = true, Item = true, Part = true, Role = true, Skin = true, Class = true } -- после этих команд окно не закрывается

local function refresh()
	local q = lower((string.gsub(find.Text, "^%s+", "")))
	local any = false
	for _, g in groups do
		local on = false
		for _, t in g.tiles do
			local yes = if q ~= "" then string.find(t.key, q, 1, true) ~= nil else g.tab == current
			t.frame.Visible = yes
			on = on or yes
		end
		-- недавнее и «Рядом» в поиске не повторяются
		if q ~= "" and (g.tab == "Here" or g.frame.Name == "Recent") then on = false end
		g.frame.Visible = on
		any = any or on
	end
	none.Visible = not any
	none.Text = if q == "" and current == "Here" then "Сначала построй дорогу: выбери биом, данж или место" else "Ничего не нашлось"
	for id, b in tabs do
		local on = q == "" and id == current
		b.BackgroundColor3 = LIT; b.BackgroundTransparency = if on then 0 else 1
		b.TextColor3 = if on then C.White else C.Grey
	end
	page.CanvasPosition = Vector2.zero
end

local function newGroup(tab: string, title: string, order: number): Group
	local f = Instance.new("Frame"); f.Name = title; f.BackgroundTransparency = 1; f.LayoutOrder = order
	f.Size = UDim2.new(1, -10, 0, 0); f.AutomaticSize = Enum.AutomaticSize.Y; f.Parent = page
	label(f, title, 13, FONT, C.Grey, UDim2.fromOffset(2, 0), UDim2.new(1, 0, 0, 18))
	local grid = Instance.new("Frame"); grid.Name = "Grid"; grid.BackgroundTransparency = 1; grid.Position = UDim2.fromOffset(0, 22)
	grid.Size = UDim2.new(1, 0, 0, 0); grid.AutomaticSize = Enum.AutomaticSize.Y; grid.Parent = f
	local l = Instance.new("UIGridLayout"); l.CellSize = UDim2.new(1 / 3, -4, 0, 48); l.CellPadding = UDim2.fromOffset(6, 6); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = grid
	local g: Group = { frame = f, grid = grid, tab = tab, tiles = {} }
	table.insert(groups, g)
	return g
end

local recent: Group
local last: {{tab: string, item: any}} = {}
local addTile: (Group, string, any, number) -> TextButton
local function remember(tab: string, item: any)
	if tab == "Here" or tab == "Tools" then return end
	for i, r in last do if r.item == item then table.remove(last, i) break end end
	table.insert(last, 1, { tab = tab, item = item })
	last[7] = nil
	for _, t in recent.tiles do t.frame:Destroy() end
	table.clear(recent.tiles)
	for i, r in last do addTile(recent, r.tab, r.item, i) end
	refresh()
end
local function send(tab: string, item: any, act: string?)
	if tab == "Tools" and item.Id == "paint" then Ui.setPainted(not Ui.painted()) return end
	if tab == "Tools" and (item.Id == "over" or item.Id == "won") then find:ReleaseFocus(); player:SetAttribute("ShowResults", item.Id) return end
	action:FireServer(tab, item.Id, act, biome)
	find:ReleaseFocus()
	menu.Visible = false
	if not STAY[item.Do or ""] then win.Visible = false end
	remember(tab, item)
end
addTile = function(g, tab, item, order)
	local r = button(g.grid, "", 14, C.Row)
	r.Name = item.Id; r.LayoutOrder = order
	local acts = item.Acts or {}
	local wide = 0
	for _, a in acts do wide = math.max(wide, 14 + (utf8.len(a[2]) or 6) * 7) end
	local line = #acts > 2 -- короткие кнопки (сложность 1, 2, 3) — в ряд
	local right = if line then #acts * 27 + 8 elseif #acts > 0 then wide + 12 else 8
	Ui.icon(r, item.Icon or "", { Position = UDim2.new(0, 10, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(24, 24) })
	label(r, item.Name, 14, FONT, C.White, UDim2.fromOffset(44, 7), UDim2.new(1, -44 - right, 0, 18))
	label(r, item.Text, 12, THIN, C.Grey, UDim2.fromOffset(44, 26), UDim2.new(1, -44 - right, 0, 15))
	for i, a in acts do
		local b = button(r, a[2], 11, LIT)
		b.Name = a[1]; b.AnchorPoint = Vector2.new(1, 0); b.Size = UDim2.fromOffset(wide, if #acts > 1 then 19 else 26)
		b.Position = UDim2.new(1, -6, 0, if #acts > 1 then 4 + (i - 1) * 21 else 11)
		if line then
			b.TextSize = 13; b.Size = UDim2.fromOffset(24, 26); b.Position = UDim2.new(1, -6 - (#acts - i) * 27, 0, 11)
		end
		b.Activated:Connect(function() send(tab, item, a[1]) end)
	end
	r.Activated:Connect(function() send(tab, item) end)
	table.insert(g.tiles, { frame = r, key = lower(item.Name .. " " .. item.Text .. " " .. item.Id .. " " .. (item.Group or "")) })
	return r
end

local function tabButton(id: string, name: string, icon: string, order: number)
	local b = button(side, name, 14, LIT); b.Name = id; b.LayoutOrder = order
	b.Size = UDim2.new(1, 0, 0, 34); b.TextXAlignment = Enum.TextXAlignment.Left
	local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 38); pad.Parent = b
	Ui.icon(b, icon, { Position = UDim2.new(0, -28, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(20, 20) })
	tabs[id] = b
	b.Activated:Connect(function()
		current = id
		menu.Visible = false
		if find.Text ~= "" then find.Text = "" else refresh() end
		if id == "Here" then action:FireServer("Here", "list") end
	end)
end

-- плитки-выключатели: зелёные, пока включено
local SWITCH: {[string]: string} = { god = "AdminGod", guide = "AdminGuide", paint = "PaintUi" }
local lit: {[string]: TextButton} = {}
local function showLit() for id, b in lit do b.BackgroundColor3 = if player:GetAttribute(SWITCH[id]) then C.Green else C.Row end end
local here: Group
local built = false
local function build()
	if built then return end
	built = true
	local order = 0
	for n, tab in List do
		tabButton(tab.Id, tab.Name, tab.Icon, n * 2)
		if tab.Id == "Tools" then
			tabButton("Here", "Рядом", "🔭", n * 2 + 1)
			recent = newGroup("Tools", "Недавнее", 1); recent.frame.Name = "Recent"
			here = newGroup("Here", "На этой дороге", 2)
			order = 2
		end
		local by: {[string]: Group} = {}
		for k, item in tab.Items do
			local title = item.Group or tab.Name
			local g = by[title]
			if not g then order += 1; g = newGroup(tab.Id, title, order); by[title] = g end
			local r = addTile(g, tab.Id, item, k)
			if tab.Id == "Tools" and SWITCH[item.Id] then lit[item.Id] = r end
		end
	end
	showLit()
	refresh()
end
for _, name in SWITCH do player:GetAttributeChangedSignal(name):Connect(showLit) end
find:GetPropertyChangedSignal("Text"):Connect(refresh)
gui.Parent = player:WaitForChild("PlayerGui")

local open = Instance.new("InputAction"); open.Name = "AdminPanel"; open.Type = Enum.InputActionType.Bool
local key = Instance.new("InputBinding"); key.Name = "KeyboardBinding"; key.KeyCode = Enum.KeyCode.K; key.Parent = open
open.Parent = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
open.Pressed:Connect(function()
	if UserInputService:GetFocusedTextBox() then return end
	if win.Visible then win.Visible = false return end
	build()
	action:FireServer("Here", "list")
	Ui.openWindow(gui, win)
end)

action.OnClientEvent:Connect(function(what: any, arg: any)
	if what == "look" and typeof(arg) == "Vector3" then
		-- повернуть камеру к тому, что показали
		local cam = workspace.CurrentCamera
		if (arg - cam.CFrame.Position).Magnitude > 1 then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, arg) end
	elseif what == "here" and type(arg) == "table" and built then
		for _, t in here.tiles do t.frame:Destroy() end
		table.clear(here.tiles)
		for i, s in arg do
			s.Text = (if s.Far >= 0 then ("Через %d м"):format(s.Far) else ("Позади %d м"):format(-s.Far)) .. " · " .. s.Text
			addTile(here, "Here", s, i)
		end
		refresh()
	end
end)
