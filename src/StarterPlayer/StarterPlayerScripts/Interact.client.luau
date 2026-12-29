--!strict
-- Взаимодействие без стандартных плашек Roblox: всё, с чем можно что-то сделать рядом, обведено контуром.
-- Предмет, на который смотрит прицел, ещё и подсвечен. Что берут мышью, текста не требует; у остального — клавиша и
-- одно слово действия. Удержание показывает кольцо у прицела (RingHud).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ui = require(Shared:WaitForChild("Ui"))
local Controls = require(Shared:WaitForChild("Controls"))
local Outline = require(Shared:WaitForChild("Outline"))
local RingHud = require(Shared:WaitForChild("RingHud"))
local player = Players.LocalPlayer

-- стандартную плашку прячет стиль Custom; сама подсказка продолжает работать
local function strip(d: Instance)
	if d:IsA("ProximityPrompt") then d.Style = Enum.ProximityPromptStyle.Custom end
end
for _, d in workspace:GetDescendants() do strip(d) end
workspace.DescendantAdded:Connect(strip)

-- подсказка над предметом: текст на экране, каждый кадр ставится в точку над верхом предмета под прицелом
local tag = Instance.new("ScreenGui")
tag.Name = "InteractTag"
tag.ResetOnSpawn = false
tag.DisplayOrder = 3
tag.IgnoreGuiInset = true -- координаты как у WorldToViewportPoint
tag.Enabled = false
tag.Parent = player:WaitForChild("PlayerGui")
local list = Instance.new("Frame")
list.AnchorPoint = Vector2.new(0.5, 0) -- под прицелом по центру экрана; предмет отмечен обводкой
list.Position = UDim2.new(0.5, 0, 0.5, 24)
list.Size = UDim2.fromOffset(420, 120)
list.BackgroundTransparency = 1
list.Parent = tag
local layout = Instance.new("UIListLayout")
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Top
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 2)
layout.Parent = list

type Row = { outline: Outline.Outline, target: Instance?, holdAt: number? }
local rows: {[ProximityPrompt]: Row} = {}
-- строки подсказки у предмета под прицелом
type Line = { label: TextLabel | TextButton }
local lines: {[ProximityPrompt]: Line} = {}
local focusKey: Instance? = nil
local focusList = ""
local focusOutline = Outline.new(nil, 0.88) -- предмет под прицелом: контур и едва заметная подсветка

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
				if what == "Half" then return m:FindFirstChild("Half_" .. name) end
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

local function show(pr: ProximityPrompt)
	if rows[pr] then return end
	local only = pr:GetAttribute("For") -- «поставить» и «приварить» — тому, кто несёт деталь
	if only and only ~= player.UserId then return end
	pr.Style = Enum.ProximityPromptStyle.Custom
	local o = Outline.new()
	local t = targetOf(pr)
	o:set(t)
	rows[pr] = { outline = o, target = t, holdAt = nil }
end

local function clearLines()
	for _, l in lines do l.label:Destroy() end
	table.clear(lines)
end

local function hide(pr: ProximityPrompt)
	local row = rows[pr]
	if not row then return end
	rows[pr] = nil
	row.outline:set(nil)
	if lines[pr] then focusList = "" end -- строки перестроятся в следующем кадре
end

-- текст строки: действие и предмет; клавиша стоит слева рисунком (makeLine)
local function lineText(pr: ProximityPrompt): string
	-- взять и поставить мышью: хватает обводки
	if pr:GetAttribute("Mouse") and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then return "" end
	local what = pr.ActionText
	-- название предмета видно и так; оставляем, только если в нём есть число (топливо генератора, цена)
	if pr.ObjectText:find("%d") then what ..= " " .. pr.ObjectText end
	return what
end

local function makeLine(pr: ProximityPrompt, order: number, fresh: boolean): Line
	-- кнопка нужна только пальцу: для мыши это просто текст, иначе клик по нему не доходил до «поставить деталь»
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local b: any = Instance.new(if touch then "TextButton" else "TextLabel")
	b.LayoutOrder = order
	b.Size = UDim2.fromOffset(0, if touch then 30 else 24)
	b.AutomaticSize = Enum.AutomaticSize.X
	b.BackgroundTransparency = 1
	if touch then b.AutoButtonColor = false end
	b.RichText = true
	b.Font = Ui.Font
	b.TextSize = 17
	b.TextColor3 = Color3.fromRGB(255, 226, 140)
	Ui.ink(b)
	-- у того же предмета сменился только текст (отсчёт секунд): не мигаем
	if fresh then
		b.TextTransparency = 1
		game:GetService("TweenService"):Create(b, TweenInfo.new(0.16), {TextTransparency = 0}):Play()
	end
	b.Text = lineText(pr)
	b.Visible = b.Text ~= ""
	b:SetAttribute("NoSkin", true)
	if not touch and b.Visible then
		local cap, w = Controls.cap(b, (keyText(pr):gsub("^Button", "")), 0.72)
		cap.AnchorPoint = Vector2.new(0, 0.5); cap.Position = UDim2.new(0, -w - 7, 0.5, 0)
		local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, w + 7); pad.Parent = b
	end
	b.Parent = list
	if not touch then return { label = b } end
	-- касание: нажать на строку
	b.InputBegan:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch then pr:InputHoldBegin() end
	end)
	b.InputEnded:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch then pr:InputHoldEnd() end
	end)
	return { label = b }
end

-- где у предмета верх (туда ставится подсказка) и его середина (по ней ищется предмет под прицелом)
local function spotOf(pr: ProximityPrompt, t: Instance?): (Vector3?, Vector3?)
	if t and t:IsA("Model") then
		local cf, size = t:GetBoundingBox()
		return cf.Position + Vector3.yAxis * (size.Y / 2 + 0.3), cf.Position
	elseif t and t:IsA("BasePart") then
		return t.Position + Vector3.yAxis * (t.Size.Y / 2 + 0.3), t.Position
	end
	local at = pr.Parent
	if at and at:IsA("Attachment") then return at.WorldPosition + Vector3.yAxis * 0.8, at.WorldPosition end
	if at and at:IsA("BasePart") then return at.Position + Vector3.yAxis * (at.Size.Y / 2 + 0.3), at.Position end
	return nil, nil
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
-- деталь саней в руках: удержание ЛКМ у саней — поставить, G — бросить, как и любую вещь
local function carriedPart(): Model?
	local c = player.Character
	if not c then return nil end
	for _, m in c:GetChildren() do
		if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) and not m:GetAttribute("Flying") then return m end
	end
	return nil
end
grabAction.Pressed:Connect(function()
	if player:GetAttribute("MenuOpen") then return end
	local carryingPart = carriedPart() ~= nil
	if player:GetAttribute("PropBusy") and not carryingPart then return end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then return end -- у геймпада свои кнопки подсказок
	local cam = workspace.CurrentCamera
	local best: ProximityPrompt?, bd = nil, 0.3 -- за спиной и далеко в стороне от прицела не берут
	-- сначала — подсказка у предмета под прицелом: что написано над ним, то и делает ЛКМ
	for pr in lines do
		if carryingPart and pr.Name ~= "InstallPrompt" then continue end -- с деталью в руках чужую не берут
		if pr:GetAttribute("Mouse") and pr.Enabled and rows[pr] then best, bd = pr, 2 end
	end
	for pr in rows do
		if bd > 1 then break end
		if carryingPart and pr.Name ~= "InstallPrompt" then continue end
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
			if m:GetAttribute("Strapped") then rp.CollisionGroup = "Loose" end -- привязана грузом (группа Cargo): обычный луч её не видит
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
;(ReplicatedStorage.Inputs.PlayerContext:WaitForChild("DropItem") :: InputAction).Pressed:Connect(function()
	local part = carriedPart()
	if part and not player:GetAttribute("MenuOpen") then
		local drop = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("DropPart") :: RemoteEvent?
		local prim = part.PrimaryPart
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if drop and prim and root then
			-- физика детали у нас: отпускаем и бросаем сразу, не дожидаясь сервера. Тяжёлое летит ближе
			for _, n in {"KitHold", "KitDamp", "HoldWeld"} do
				local c = prim:FindFirstChild(n) :: any
				if c then c.Enabled = false end
			end
			for _, d in part:GetDescendants() do if d:IsA("BasePart") then d.CanCollide = true end end
			local kg = (part:GetAttribute("Kg") :: number?) or 10
			local look = workspace.CurrentCamera.CFrame.LookVector
			local vel = (look * 24 + Vector3.new(0, 8, 0)) * math.clamp(16 / (kg + 6), 0.3, 1) + root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			part:SetAttribute("Flying", true) -- у себя сразу: руки отпускают, ЛКМ снова берёт; сервер ставит то же
			prim.AssemblyLinearVelocity = vel
			prim.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3
			drop:FireServer(vel)
		end
	end
end)

-- точка «поставить» всегда под прицелом: за краем экрана Roblox прячет подсказку, и деталь ставилась, только если
-- смотреть на середину саней, а не на контур
local function aimSpot()
	local sled = workspace:FindFirstChild("Sled")
	local base = sled and sled:IsA("Model") and sled.PrimaryPart
	local spot = base and base:FindFirstChild("InstallSpot_" .. player.UserId)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not spot or not spot:IsA("Attachment") or not root then return end
	local cam = workspace.CurrentCamera.CFrame
	spot.WorldPosition = cam.Position + cam.LookVector * (math.max(0, (root.Position - cam.Position):Dot(cam.LookVector)) + 3)
end

RunService.RenderStepped:Connect(function()
	if carriedPart() then aimSpot() end
	local cam = workspace.CurrentCamera
	-- предмет под прицелом: из всех подсказок рядом — та, чей предмет ближе всего к центру экрана.
	-- Пока прицел на предмете груза (PropClient), подсказку показывает он
	local key: Instance?, top: Vector3?, best = nil, nil, 0.55
	local carrying = carriedPart() ~= nil
	if not player:GetAttribute("MenuOpen") and (carrying or not player:GetAttribute("PropHover")) then
		for pr, row in rows do
			if not pr.Parent then continue end
			-- с деталью у саней главное — поставить её, куда бы ни смотрел прицел
			if carrying and pr.Enabled and (pr.Name == "InstallPrompt" or pr.Name == "WeldPrompt") then
				best = 2; key = pr.Parent; top = cam.CFrame.Position + cam.CFrame.LookVector * 5
				break
			end
			local up, mid = spotOf(pr, row.target)
			if not mid then continue end
			local d = cam.CFrame.LookVector:Dot((mid - cam.CFrame.Position).Unit)
			-- у длинной детали середина далеко от края, на который смотрят: считаем и по точке самой подсказки
			local _, own = spotOf(pr, nil)
			if own then d = math.max(d, cam.CFrame.LookVector:Dot((own - cam.CFrame.Position).Unit)) end
			if d > best then best = d; key = row.target or pr.Parent; top = up end
		end
	end
	-- у длинного предмета верх середины далеко от прицела: ставим подсказку над точкой, куда смотрит прицел
	if key and (key:IsA("Model") or key:IsA("BasePart")) then
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { key }
		if key:GetAttribute("Strapped") then rp.CollisionGroup = "Loose" end
		local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 40, rp)
			or workspace:Spherecast(ray.Origin, 0.8, ray.Direction * 40, rp) -- тонкие полозья луч проскакивает
		if hit then top = hit.Position + Vector3.yAxis * 0.6 end
	end
	-- строки: все подсказки этого предмета
	local group: {ProximityPrompt} = {}
	if key then
		-- у длинной детали одна и та же подсказка стоит в нескольких точках: строка одна, ближняя к прицелу
		local byText: {[string]: ProximityPrompt} = {}
		local function aim(pr: ProximityPrompt): number
			local _, mid = spotOf(pr, nil)
			return if mid then cam.CFrame.LookVector:Dot((mid - cam.CFrame.Position).Unit) else -2
		end
		for pr, row in rows do
			if pr.Parent and pr.Enabled and ((row.target or pr.Parent) == key or pr:GetAttribute("Always")) then
				local k = pr.Name .. pr.ActionText .. pr.ObjectText
				local was = byText[k]
				if not was or aim(pr) > aim(was) then byText[k] = pr end
			end
		end
		for _, pr in byText do table.insert(group, pr) end
		table.sort(group, function(a, b) return a.Name < b.Name end)
	end
	local sig = ""
	for _, pr in group do sig ..= pr:GetFullName() .. keyText(pr) .. lineText(pr) .. "|" end
	if key ~= focusKey or sig ~= focusList then
		local fresh = key ~= focusKey
		focusKey, focusList = key, sig
		clearLines()
		for i, pr in group do lines[pr] = makeLine(pr, i, fresh) end
		local t = key and (key:IsA("Model") or key:IsA("BasePart")) and key or nil
		focusOutline:set(t)
	end
	-- строка стоит под прицелом, поэтому верх предмета может быть и за краем экрана: вплотную к прилавку она пропадала
	tag.Enabled = key ~= nil and top ~= nil
	local held: number? = nil
	for pr in lines do
		local row = rows[pr]
		if row and row.holdAt and pr.HoldDuration > 0 then held = math.clamp((os.clock() - row.holdAt) / pr.HoldDuration, 0, 1) end
	end
	RingHud.hold("prompt", held)
	for pr in rows do if not pr.Parent then hide(pr) end end
	-- точка прицела подрастает, когда есть с чем взаимодействовать
	player:SetAttribute("CanInteract", next(rows) ~= nil)
end)
