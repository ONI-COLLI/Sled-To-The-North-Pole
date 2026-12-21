--!strict
-- Взаимодействие без стандартных плашек Roblox (E, H, F над предметом):
-- предмет обводится, а сбоку экрана плашка: клавиша и иконка действия, без текста.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ui = require(Shared:WaitForChild("Ui"))
local Outline = require(Shared:WaitForChild("Outline"))
local player = Players.LocalPlayer

-- стандартную плашку прячет стиль Custom; сама подсказка продолжает работать
local function strip(d: Instance)
	if d:IsA("ProximityPrompt") then d.Style = Enum.ProximityPromptStyle.Custom end
end
for _, d in workspace:GetDescendants() do strip(d) end
workspace.DescendantAdded:Connect(strip)

local gui = Instance.new("ScreenGui")
gui.Name = "InteractHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3
gui.Parent = player:WaitForChild("PlayerGui")
local list = Instance.new("Frame")
list.AnchorPoint = Vector2.new(1, 0.5)
list.Position = UDim2.new(1, -16, 0.5, 0) -- справа по центру
list.Size = UDim2.fromOffset(200, 0)
list.AutomaticSize = Enum.AutomaticSize.Y
list.BackgroundTransparency = 1
list.Parent = gui
local layout = Instance.new("UIListLayout")
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.Padding = UDim.new(0, 8)
layout.Parent = list

type Row = { button: TextButton, bar: Frame, fill: Frame, outline: Outline.Outline, holdAt: number? }
local rows: {[ProximityPrompt]: Row} = {}

local function keyText(pr: ProximityPrompt): string
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then return "tap" end
	if pr:GetAttribute("Mouse") and UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then return "LMB" end
	local code = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then pr.GamepadKeyCode else pr.KeyboardKeyCode
	local s = UserInputService:GetStringForKeyCode(code)
	return if s ~= "" then s else code.Name
end

-- помещается ли модель в одну обводку: место у дороги целиком не обводим
local function small(m: Model): boolean
	local s = m:GetExtentsSize()
	return math.max(s.X, s.Y, s.Z) <= 34
end
-- что обводить: всегда предмет целиком, одним контуром, а не отдельный его кусок
local function targetOf(pr: ProximityPrompt): Instance?
	local p = pr.Parent
	if p and p:IsA("Attachment") then p = p.Parent end
	if not p then return nil end
	local look = p:FindFirstChildWhichIsA("Model") -- ящик: невидимая коробка, а вид лежит внутри неё
	if look then return look end
	local m = p.Parent
	if m and m:IsA("Model") and m ~= workspace then
		if m:FindFirstChildOfClass("Humanoid") then return m end
		if m:FindFirstChildWhichIsA("VehicleSeat", true) then
			-- подсказка висит на корпусе саней: обводим ту запчасть, к которой она относится
			if pr.Name == "TakeOffPrompt" then
				local what, name = pr:GetAttribute("What"), pr:GetAttribute("Part") :: string
				if what == "Half" then return m:FindFirstChild("Half_Runners") end
				if what == "Slot" then return m:FindFirstChild("Part_" .. name) end
				local built = m:FindFirstChild("KitBuilt")
				built = built and built:FindFirstChild("Built_" .. name)
				if built then return built end
				local look = m:FindFirstChild("Look") -- полозья собраны: у них один меш скина
				if look and string.sub(name, 1, 6) == "Runner" then
					for _, d in look:GetChildren() do
						if d:IsA("BasePart") and d.Transparency < 1 and string.match(d.Name, "^%u%l+Metal$") then return d end
					end
				end
				return nil
			end
			return if pr.Name ~= "StovePrompt" then nil else m:FindFirstChild(if m:GetAttribute("Slot_Rear") == "Stove" then "Part_Rear" else "Part_Engine")
		end
		if small(m) then return m end
		-- большое место: ищем в нём предмет, внутри которого стоит подсказка
		if p:IsA("BasePart") then
			local best: Model?, bd = nil, math.huge
			for _, c in m:GetChildren() do
				if not c:IsA("Model") or not small(c) then continue end
				local cf, size = c:GetBoundingBox()
				local lp = cf:PointToObjectSpace(p.Position)
				local d = size.Magnitude
				if math.abs(lp.X) <= size.X / 2 and math.abs(lp.Y) <= size.Y / 2 + 2 and math.abs(lp.Z) <= size.Z / 2 and d < bd then best, bd = c, d end
			end
			if best then return best end
		end
	end
	return p
end

-- иконка действия вместо текста (эмодзи — ключ картинки в Ui.icon)
local ICONS: {{string}} = {
	{"remove", "🔧"}, {"take", "🎒"}, {"shop", "✨"}, {"open", "📦"}, {"firewood", "🔥"}, {"warm", "🔥"},
	{"carry", "🤸"}, {"hitch", "🔗"}, {"install", "🔧"}, {"fix", "🔧"}, {"repair", "🔧"},
	{"upgrade", "⚙"}, {"drive", "🛷"}, {"sit", "🛷"}, {"fish", "🐟"}, {"look", "🔭"}, {"change", "🚀"},
}
local function iconOf(pr: ProximityPrompt): string?
	local t = string.lower(pr.ActionText)
	for _, e in ICONS do
		if string.find(t, e[1], 1, true) then return e[2] end
	end
	return nil
end
-- цена в ломе, если она есть в тексте действия («Fix (16 ⚙)»)
local function costOf(pr: ProximityPrompt): string?
	return string.match(pr.ActionText, "%((%d+)")
end

local function show(pr: ProximityPrompt)
	if rows[pr] then return end
	pr.Style = Enum.ProximityPromptStyle.Custom
	-- плашка: клавиша в «колпачке» и иконка действия
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(0, 44)
	b.AutomaticSize = Enum.AutomaticSize.X
	b.BackgroundColor3 = Color3.fromRGB(32, 74, 138)
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	b.Text = ""
	b:SetAttribute("NoSkin", true)
	b.Parent = list
	local bCorner = Instance.new("UICorner"); bCorner.CornerRadius = UDim.new(0, 12); bCorner.Parent = b
	local bEdge = Instance.new("UIStroke"); bEdge.Thickness = 3; bEdge.Color = Color3.fromRGB(10, 22, 44)
	bEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; bEdge.Parent = b
	local bPad = Instance.new("UIPadding"); bPad.PaddingLeft = UDim.new(0, 8); bPad.PaddingRight = UDim.new(0, 8); bPad.Parent = b
	local line = Instance.new("UIListLayout")
	line.FillDirection = Enum.FillDirection.Horizontal
	line.VerticalAlignment = Enum.VerticalAlignment.Center
	line.SortOrder = Enum.SortOrder.LayoutOrder
	line.Padding = UDim.new(0, 8)
	line.Parent = b
	local cap = Instance.new("TextLabel")
	cap.LayoutOrder = 1
	cap.Size = UDim2.fromOffset(28, 28)
	cap.AutomaticSize = Enum.AutomaticSize.X
	cap.BackgroundColor3 = Color3.fromRGB(245, 248, 255)
	cap.BorderSizePixel = 0
	cap.Font = Enum.Font.FredokaOne
	cap.TextSize = 17
	cap.TextColor3 = Color3.fromRGB(10, 22, 44)
	cap.Text = keyText(pr)
	cap.Parent = b
	local capPad = Instance.new("UIPadding"); capPad.PaddingLeft = UDim.new(0, 6); capPad.PaddingRight = UDim.new(0, 6); capPad.Parent = cap
	local capCorner = Instance.new("UICorner"); capCorner.CornerRadius = UDim.new(0, 7); capCorner.Parent = cap
	local capEdge = Instance.new("UIStroke"); capEdge.Thickness = 2; capEdge.Color = Color3.fromRGB(10, 22, 44)
	capEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; capEdge.Parent = cap
	-- иконка действия; цена (число и шестерёнка) и запасной текст, если иконки нет
	local icon = Ui.icon(b, iconOf(pr) or "", {Size = UDim2.fromOffset(32, 32), LayoutOrder = 2})
	local cost = Instance.new("TextLabel")
	cost.LayoutOrder = 3
	cost.Size = UDim2.fromOffset(0, 28)
	cost.AutomaticSize = Enum.AutomaticSize.X
	cost.BackgroundTransparency = 1
	cost.Font = Enum.Font.FredokaOne
	cost.TextSize = 18
	cost.TextColor3 = Color3.fromRGB(255, 226, 140)
	cost.Parent = b
	local costIcon = Ui.icon(b, "⚙", {Size = UDim2.fromOffset(22, 22), LayoutOrder = 4})
	local function refresh()
		local em = iconOf(pr)
		local c = costOf(pr)
		icon.Visible = em ~= nil
		if em then
			local fresh = Ui.icon(b, em, {Size = UDim2.fromOffset(32, 32), LayoutOrder = 2})
			icon:Destroy(); icon = fresh
		end
		-- нет иконки для действия: показать его словом, чтобы подсказка не была пустой
		-- у саней рядом стоят несколько деталей: пишем, какую именно снимут
		cost.Text = if c then c elseif pr.Name == "TakeOffPrompt" then pr.ObjectText elseif em then "" else pr.ActionText
		cost.Visible = cost.Text ~= ""
		costIcon.Visible = c ~= nil
	end
	refresh()
	-- полоска удержания под колпачком
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 1, 2)
	bar.Size = UDim2.new(1, 12, 0, 5)
	bar.BackgroundColor3 = Color3.fromRGB(10, 22, 44)
	bar.BackgroundTransparency = 0.3
	bar.BorderSizePixel = 0
	bar.Visible = false
	bar:SetAttribute("NoSkin", true)
	bar.Parent = cap
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 196, 0)
	fill.BorderSizePixel = 0
	fill:SetAttribute("NoSkin", true)
	fill.Parent = bar
	-- касание и геймпад без курсора: нажать на строку
	b.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then pr:InputHoldBegin() end
	end)
	b.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then pr:InputHoldEnd() end
	end)
	local o = Outline.new()
	o:set(targetOf(pr))
	local row: Row = { button = b, bar = bar, fill = fill, outline = o, holdAt = nil }
	rows[pr] = row
	pr:GetPropertyChangedSignal("ActionText"):Connect(function()
		if rows[pr] == row then refresh() end
	end)
end

local function hide(pr: ProximityPrompt)
	local row = rows[pr]
	if not row then return end
	rows[pr] = nil
	row.outline:set(nil)
	row.button:Destroy()
end

ProximityPromptService.PromptShown:Connect(show)
ProximityPromptService.PromptHidden:Connect(hide)
ProximityPromptService.PromptButtonHoldBegan:Connect(function(pr)
	local row = rows[pr]
	if row then row.holdAt = os.clock() end
end)
ProximityPromptService.PromptButtonHoldEnded:Connect(function(pr)
	local row = rows[pr]
	if row then row.holdAt = nil end
end)

-- «снять деталь» видит только тот, кто стоит у остановленных саней с пустыми руками
local offAcc = 0
local function canTakeOff(): boolean
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not hum or hum.SeatPart then return false end
	for _, m in c:GetChildren() do
		if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then return false end
	end
	local sled = workspace:FindFirstChild("Sled")
	local base = sled and sled:IsA("Model") and sled.PrimaryPart
	return base and base.AssemblyLinearVelocity.Magnitude < 4 or false
end
RunService.Heartbeat:Connect(function(dt)
	offAcc += dt
	if offAcc < 0.2 then return end
	offAcc = 0
	local on = canTakeOff()
	for _, pr in CollectionService:GetTagged("TakeOffPrompt") do
		if pr:IsA("ProximityPrompt") and pr.Enabled ~= on then pr.Enabled = on end
	end
end)

-- детали саней: взять — ЛКМ, поставить — удерживать ЛКМ. Подсказка с атрибутом Mouse, ближайшая к прицелу.
-- Предмет в руках или под прицелом — ЛКМ его (PropClient, атрибут PropBusy).
local grabAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext"):WaitForChild("GrabUse") :: InputAction
local mouseHeld: ProximityPrompt? = nil
grabAction.Pressed:Connect(function()
	if player:GetAttribute("PropBusy") or player:GetAttribute("MenuOpen") then return end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then return end -- у геймпада свои кнопки подсказок
	local cam = workspace.CurrentCamera
	local best: ProximityPrompt?, bd = nil, -2
	for pr in rows do
		if not pr:GetAttribute("Mouse") or not pr.Enabled then continue end
		local at = pr.Parent
		if at and at:IsA("Attachment") then at = at.Parent end
		if not at or not at:IsA("BasePart") then continue end
		local d = cam.CFrame.LookVector:Dot((at.Position - cam.CFrame.Position).Unit)
		if d > bd then best, bd = pr, d end
	end
	if best then
		mouseHeld = best
		-- берут деталь там, куда смотрит прицел (PartsService.GrabAt), а не всегда за середину
		local m = best.Name == "TakePrompt" and best:FindFirstAncestorOfClass("Model")
		local grabAt = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("GrabAt") :: RemoteEvent?
		if m and grabAt then
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Include
			rp.FilterDescendantsInstances = { m }
			local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
			local hit = workspace:Raycast(ray.Origin, ray.Direction * 40, rp)
				or workspace:Spherecast(ray.Origin, 0.8, ray.Direction * 40, rp)
			if hit then grabAt:FireServer(m, hit.Position) end
		end
		best:InputHoldBegin()
	end
end)
grabAction.Released:Connect(function()
	local pr = mouseHeld
	mouseHeld = nil
	if pr then pr:InputHoldEnd() end
end)

RunService.RenderStepped:Connect(function()
	gui.Enabled = not player:GetAttribute("MenuOpen")
	for pr, row in rows do
		if not pr.Parent then hide(pr) continue end
		local k = if row.holdAt and pr.HoldDuration > 0 then math.clamp((os.clock() - row.holdAt) / pr.HoldDuration, 0, 1) else 0
		row.bar.Visible = k > 0
		row.fill.Size = UDim2.fromScale(k, 1)
	end
	-- точка прицела подрастает, когда есть с чем взаимодействовать
	player:SetAttribute("CanInteract", next(rows) ~= nil)
end)
