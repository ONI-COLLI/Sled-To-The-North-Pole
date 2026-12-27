--!strict
-- Одна схема клавиш на всю игру: отсюда берёт клавиши список сбоку (KeyHints).
-- ЛКМ — взять и использовать, удержание — поставить; G — бросить; R — перезарядить или повернуть;
-- E — открыть, починить, снять; Z — приварить.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))

local Controls = {}

export type Act = { key: string, pad: string, text: string, hold: boolean? }
local ACTS: {[string]: Act} = {
	Take = { key = "LMB", pad = "RT", text = "Take" },
	Use = { key = "LMB", pad = "RT", text = "Use" },
	Shoot = { key = "LMB", pad = "RT", text = "Shoot" },
	Put = { key = "LMB", pad = "RT", text = "Put on the sled", hold = true },
	Drop = { key = "G", pad = "B", text = "Throw" },
	Turn = { key = "R", pad = "D-Pad ←", text = "Turn cargo" },
	Reload = { key = "R", pad = "D-Pad ←", text = "Reload" },
	Aim = { key = "RMB", pad = "LT", text = "Aim", hold = true },
	Push = { key = "RMB", pad = "LT", text = "Push the sled", hold = true },
	Weld = { key = "Z", pad = "Y", text = "Weld a part", hold = true },
	Interact = { key = "E", pad = "X", text = "Open, fix, take off" },
	Sit = { key = "F", pad = "Select", text = "Sit on the sled" },
	Lean = { key = "A D", pad = "", text = "Lean as a passenger" },
	Hop = { key = "Ctrl", pad = "RB", text = "Hop" },
	Bail = { key = "Space", pad = "A", text = "Jump off" },
	Drive = { key = "W S", pad = "Stick", text = "Go, brake" },
	Steer = { key = "A D", pad = "Stick", text = "Steer" },
	Boost = { key = "Shift", pad = "LB", text = "Engine boost", hold = true },
	Reset = { key = "Backspace", pad = "Y", text = "Reset the sled", hold = true },
	Horn = { key = "H", pad = "D-Pad ↓", text = "Horn" },
	Run = { key = "Shift", pad = "L3", text = "Run", hold = true },
	Shop = { key = "E", pad = "X", text = "Open a shop" },
	View = { key = "Wheel", pad = "", text = "Camera" },
	Cursor = { key = "Alt", pad = "", text = "Cursor" },
	Invite = { key = "J", pad = "", text = "Invite friends" },
	Menu = { key = "M", pad = "D-Pad →", text = "Hide keys" },
}
Controls.ACTS = ACTS

local function gamepad(): boolean return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad end
function Controls.key(id: string): string
	local a = ACTS[id]
	return if gamepad() then a.pad else a.key
end

local INK, FACE, GOLD = Color3.fromRGB(28, 36, 52), Color3.new(1, 1, 1), Color3.fromRGB(255, 200, 70) -- белая клавиша с тёмной буквой
local function round(f: GuiObject, r: number)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = f
end
local function edge(f: GuiObject)
	local s = Instance.new("UIStroke"); s.Color = INK; s.Thickness = 1.5; s.Transparency = 0.35; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = f
end

-- клавиша-колпачок; кнопка мыши — рисунок мыши с подсвеченной кнопкой. k — во сколько раз мельче. Возвращает ширину
function Controls.cap(parent: Instance, key: string, k: number?): (Frame, number)
	local f = Instance.new("Frame"); f.Name = "Key"; f.BackgroundColor3 = FACE; f.BorderSizePixel = 0
	f:SetAttribute("NoSkin", true)
	if k then local sc = Instance.new("UIScale"); sc.Scale = k; sc.Parent = f end
	if key == "LMB" or key == "RMB" then
		f.Size = UDim2.fromOffset(22, 30); round(f, 11); edge(f)
		local b = Instance.new("Frame"); b.BorderSizePixel = 0; b.BackgroundColor3 = GOLD
		b.Size = UDim2.fromOffset(11, 14); b.Position = UDim2.fromOffset(if key == "LMB" then 0 else 11, 0); round(b, 9); b.Parent = f
		local line = Instance.new("Frame"); line.BorderSizePixel = 0; line.BackgroundColor3 = INK
		line.Size = UDim2.fromOffset(1, 14); line.Position = UDim2.fromOffset(10, 0); line.BackgroundTransparency = 0.5; line.Parent = f
		local mid = line:Clone(); mid.Size = UDim2.fromOffset(22, 1); mid.Position = UDim2.fromOffset(0, 14); mid.Parent = f
		f.Parent = parent
		return f, 22 * (k or 1)
	end
	local w = math.max(30, 14 + #key * 10)
	f.Size = UDim2.fromOffset(w, 30); round(f, 9); edge(f)
	Ui.label(f, key, 19, { TextColor3 = INK })
	f.Parent = parent
	return f, w * (k or 1)
end

local GROUPS = {
	{ "ITEMS", { "Take", "Use", "Put", "Turn", "Drop", "Weld", "Interact" } },
	{ "WEAPONS", { "Shoot", "Aim", "Reload" } },
	{ "SLED", { "Sit", "Drive", "Steer", "Lean", "Hop", "Bail", "Boost", "Reset", "Horn" } },
	{ "ON FOOT", { "Run", "Push", "Cursor", "Menu" } },
}
-- два столбца: слева первые две группы, справа остальные
local COLUMN = { 1, 1, 2, 2 }

-- заполняет окно Controls из меню (660 × 560)
function Controls.fill(win: Frame)
	local list = Instance.new("Frame"); list.Name = "List"; list.BackgroundTransparency = 1; list:SetAttribute("NoSkin", true)
	list.Size = UDim2.new(1, -48, 1, -76); list.Position = UDim2.fromOffset(24, 62); list.Parent = win
	local function build()
		list:ClearAllChildren()
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			Ui.label(list, "Use the buttons on the screen. Tap an item to take it.", 20, { TextWrapped = true })
			return
		end
		local y = { 0, 0 }
		for g, group in GROUPS do
			local col = COLUMN[g]
			local x = (col - 1) * 306
			Ui.label(list, group[1] :: string, 18, { TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(280, 24), Position = UDim2.fromOffset(x, y[col]) })
			y[col] += 26
			for _, id in group[2] :: {string} do
				local key = Controls.key(id)
				if key == "" then continue end
				local cap, w = Controls.cap(list, key)
				cap.Position = UDim2.fromOffset(x + 104 - w, y[col])
				local a = ACTS[id]
				Ui.label(list, a.text .. (if a.hold then " (hold)" else ""), 17, { TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(190, 30), Position = UDim2.fromOffset(x + 116, y[col]) })
				y[col] += 32
			end
			y[col] += 6
		end
	end
	build()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(build)
end

return Controls
