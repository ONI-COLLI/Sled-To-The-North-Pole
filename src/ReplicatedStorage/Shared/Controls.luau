--!strict
-- Одна схема клавиш на всю игру: отсюда берёт клавиши список сбоку (KeyHints).
-- ЛКМ — взять и использовать, удержание — поставить; G — бросить; R — перезарядить; C — повернуть груз;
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
	Turn = { key = "C", pad = "D-Pad ←", text = "Turn cargo" },
	Reload = { key = "R", pad = "D-Pad ↑", text = "Reload" },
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
	Firework = { key = "Q", pad = "", text = "Firework" },
	Horn = { key = "H", pad = "D-Pad ↓", text = "Horn" },
	Run = { key = "Shift", pad = "L3", text = "Run", hold = true },
	Shop = { key = "E", pad = "X", text = "Open a shop" },
	View = { key = "Wheel", pad = "", text = "Camera" },
	Cursor = { key = "Alt", pad = "", text = "Cursor" },
	Stow = { key = "1-2", pad = "", text = "Stow" },
	Invite = { key = "J", pad = "", text = "Invite friends" },
	News = { key = "U", pad = "D-Pad ←", text = "What's new" },
	WatchNext = { key = "F", pad = "RB", text = "Follow another friend" },
	GhostWarm = { key = "E", pad = "X", text = "Warm a friend" },
	GhostScare = { key = "Q", pad = "B", text = "Scare beasts" },
	GhostUp = { key = "Space", pad = "A", text = "Fly up" },
	Heal = { key = "LMB", pad = "RT", text = "Get a life back", hold = true },
	Revive = { key = "E", pad = "X", text = "Bring a ghost back", hold = true },
	Unwrap = { key = "LMB", pad = "RT", text = "Unwrap", hold = true },
	Launch = { key = "LMB", pad = "RT", text = "Launch", hold = true },
	GoHome = { key = "B", pad = "Y", text = "Back to the lobby" },
	Menu = { key = "M", pad = "D-Pad →", text = "Settings" },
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

-- рисованный вид: та же клавиша кусочком льда. Обычная прячется под ней. Звать до надписи: она должна лечь сверху
local function paintCap(f: Frame, key: string)
	local plain = f:GetChildren()
	local art = Instance.new("Frame"); art.Name = "Art"; art.BackgroundTransparency = 1; art.ZIndex = f.ZIndex
	art.AnchorPoint = Vector2.new(0.5, 0.5); art.Position = UDim2.fromScale(0.5, 0.5); art.Size = UDim2.new(1, 2, 1, 2)
	if key == "LMB" or key == "RMB" then Ui.brush(art, key, { Size = UDim2.fromScale(1, 1) })
	else
		-- края не тянутся, тянется середина
		for i, x in { 0, 64, 96, 160 } do
			if i == 4 then break end
			local next = ({ 64, 96, 160 })[i]
			local p = Ui.brush(art, "Key", { Size = if i == 2 then UDim2.new(1, -24, 1, 0) else UDim2.new(0, 13, 1, 0),
				Position = if i == 1 then UDim2.new() elseif i == 2 then UDim2.fromOffset(12, 0) else UDim2.new(1, -13, 0, 0) })
			p.ImageRectOffset += Vector2.new(x, 0); p.ImageRectSize = Vector2.new(next - x, 160)
		end
	end
	art.Parent = f
	Ui.onPaint(f, function(on)
		art.Visible = on
		f.BackgroundTransparency = if on then 1 else 0
		for _, c in plain do
			if c:IsA("UIStroke") then c.Enabled = not on elseif c:IsA("Frame") then c.Visible = not on end
		end
	end)
end

-- клавиша-колпачок; кнопка мыши — рисунок мыши с подсвеченной кнопкой. k — во сколько раз мельче. Возвращает ширину
function Controls.cap(parent: Instance, key: string, k: number?): (Frame, number)
	local f = Instance.new("Frame"); f.Name = "Key"; f.BackgroundColor3 = FACE; f.BorderSizePixel = 0
	f:SetAttribute("NoSkin", true)
	if k then local sc = Instance.new("UIScale"); sc.Scale = k; sc.Parent = f end
	if key == "LMB" or key == "RMB" then
		f.Size = UDim2.fromOffset(22, 30); round(f, 11); edge(f)
		-- кнопка вырезана из той же фигуры, что и корпус: изгиб совпадает, щелей по краю нет
		local left = key == "LMB"
		local cut = Instance.new("Frame"); cut.BackgroundTransparency = 1; cut.BorderSizePixel = 0; cut.ClipsDescendants = true
		cut.Size = UDim2.fromOffset(11, 13); cut.Position = UDim2.fromOffset(if left then 0 else 11, 0); cut.Parent = f
		local b = Instance.new("Frame"); b.BorderSizePixel = 0; b.BackgroundColor3 = GOLD
		b.Size = UDim2.fromOffset(22, 30); b.Position = UDim2.fromOffset(if left then 0 else -11, 0); round(b, 11); b.Parent = cut
		-- прорезь между кнопками и колёсико
		local slit = Instance.new("Frame"); slit.BorderSizePixel = 0; slit.BackgroundColor3 = INK
		slit.Size = UDim2.fromOffset(2, 6); slit.Position = UDim2.fromOffset(10, 0); slit.Parent = f
		local wheel = Instance.new("Frame"); wheel.BorderSizePixel = 0; wheel.BackgroundColor3 = INK
		wheel.Size = UDim2.fromOffset(6, 9); wheel.Position = UDim2.fromOffset(8, 5); round(wheel, 3); wheel.Parent = f
		paintCap(f, key)
		f.Parent = parent
		return f, 22 * (k or 1)
	end
	local w = math.max(30, 14 + #key * 10)
	f.Size = UDim2.fromOffset(w, 30); round(f, 9); edge(f)
	paintCap(f, key)
	local letter = Ui.label(f, key, 19, { TextColor3 = INK })
	Ui.onPaint(letter, function(on) letter.Position = UDim2.fromOffset(0, if on then -1 else 0) end)
	f.Parent = parent
	return f, w * (k or 1)
end

return Controls
