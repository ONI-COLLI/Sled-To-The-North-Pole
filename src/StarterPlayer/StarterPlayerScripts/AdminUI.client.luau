--!strict
-- Окно админки (клавиша K). Есть только у тех, чей UserId в Config.Party.Admins; права ещё раз проверяет AdminService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local player = Players.LocalPlayer
if not table.find(Config.Party.Admins, player.UserId) then return end

local List = require(ReplicatedStorage.Shared:WaitForChild("AdminList"))
local Ui = require(ReplicatedStorage.Shared:WaitForChild("Ui"))
local C = Ui.Colors
local action = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("AdminAction") :: RemoteEvent
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold) -- в шрифте игры нет русских букв
local THIN = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)
local OFF = Color3.fromRGB(62, 82, 104)

local gui = Instance.new("ScreenGui"); gui.Name = "AdminUI"; gui.ResetOnSpawn = false; gui.DisplayOrder = 20
Ui.autoScale(gui)
local win = Ui.window(gui, "ADMIN", { Name = "Admin", Width = 900, Height = 580 })

local function round(i: Instance, r: number) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = i end
local function text(parent: Instance, s: string, size: number, font: Font, color: Color3, pos: UDim2, dim: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l:SetAttribute("NoSkin", true)
	l.BackgroundTransparency = 1; l.Text = s; l.TextSize = size; l.FontFace = font; l.TextColor3 = color
	l.Position = pos; l.Size = dim; l.TextXAlignment = Enum.TextXAlignment.Left; l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

local side = Instance.new("Frame"); side.Name = "Tabs"; side.BackgroundTransparency = 1
side.Position = UDim2.fromOffset(20, 80); side.Size = UDim2.new(0, 170, 1, -100); side.Parent = win
local sideList = Instance.new("UIListLayout"); sideList.Padding = UDim.new(0, 8); sideList.SortOrder = Enum.SortOrder.LayoutOrder; sideList.Parent = side

local pages: {[string]: ScrollingFrame} = {}
local tabs: {[string]: TextButton} = {}
local function choose(id: string)
	for k, page in pages do
		page.Visible = k == id
		tabs[k].BackgroundColor3 = if k == id then C.Blue else OFF
	end
end

for n, tab in List do
	local b = Instance.new("TextButton")
	b.Name = tab.Id; b:SetAttribute("NoSkin", true); b.AutoButtonColor = true; b.LayoutOrder = n
	b.Size = UDim2.new(1, 0, 0, 48); b.BackgroundColor3 = OFF; b.BorderSizePixel = 0
	b.FontFace = FONT; b.TextSize = 19; b.TextColor3 = C.White; b.Text = tab.Name
	round(b, 10); b.Parent = side
	tabs[tab.Id] = b
	b.Activated:Connect(function() choose(tab.Id) end)

	local page = Instance.new("ScrollingFrame")
	page.Name = "Page_" .. tab.Id; page.BackgroundTransparency = 1; page.BorderSizePixel = 0
	page.Position = UDim2.fromOffset(206, 80); page.Size = UDim2.new(1, -226, 1, -100)
	page.ScrollBarThickness = 8; page.ScrollBarImageColor3 = C.Grey
	page.CanvasSize = UDim2.new(); page.AutomaticCanvasSize = Enum.AutomaticSize.Y; page.Parent = win
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -11, 0, 64); grid.CellPadding = UDim2.fromOffset(8, 8); grid.SortOrder = Enum.SortOrder.LayoutOrder; grid.Parent = page
	pages[tab.Id] = page
	for k, item in tab.Items do
		local r = Instance.new("TextButton")
		r.Name = item.Id; r:SetAttribute("NoSkin", true); r.AutoButtonColor = true; r.LayoutOrder = k
		r.Text = ""; r.BackgroundColor3 = C.Row; r.BorderSizePixel = 0
		round(r, 10); r.Parent = page
		text(r, item.Name, 19, FONT, C.White, UDim2.fromOffset(14, 9), UDim2.new(1, -24, 0, 24))
		text(r, item.Text, 15, THIN, C.Grey, UDim2.fromOffset(14, 34), UDim2.new(1, -24, 0, 20))
		r.Activated:Connect(function()
			action:FireServer(tab.Id, item.Id)
			if item.Do ~= "Tool" then win.Visible = false end
		end)
	end
end
choose(List[1].Id)
gui.Parent = player:WaitForChild("PlayerGui")

local open = Instance.new("InputAction"); open.Name = "AdminPanel"; open.Type = Enum.InputActionType.Bool
local key = Instance.new("InputBinding"); key.Name = "KeyboardBinding"; key.KeyCode = Enum.KeyCode.K; key.Parent = open
open.Parent = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
open.Pressed:Connect(function()
	if UserInputService:GetFocusedTextBox() then return end
	if win.Visible then win.Visible = false else Ui.openWindow(gui, win) end
end)

-- повернуть камеру к тому, что показали
action.OnClientEvent:Connect(function(what: any, pos: any)
	if what ~= "look" or typeof(pos) ~= "Vector3" then return end
	local cam = workspace.CurrentCamera
	if (pos - cam.CFrame.Position).Magnitude > 1 then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos) end
end)
