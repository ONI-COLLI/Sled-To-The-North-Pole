--!strict
-- Интерфейс забега: этап, тепло, металлолом, снежинки, сообщения, верстак, итоги.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Season = require(ReplicatedStorage.Shared.Season)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local FONT = Ui.Font
local DARK = Ui.Colors.Dark
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 193, 7)

local gui = Instance.new("ScreenGui")
gui.Name = "RunHud"; gui.ResetOnSpawn = false; gui.DisplayOrder = 2
local scale = Instance.new("UIScale"); scale.Parent = gui

local function corner(p: Instance, r: number?) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(r or 1, 0); c.Parent = p end
local function label(parent: Instance, text: string, size: number, props: {[string]: any}?): TextLabel
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Font = FONT; l.TextSize = size
	l.TextColor3 = WHITE; l.Text = text; l.Size = UDim2.fromScale(1, 1)
	if props then for k, v in props do (l :: any)[k] = v end end
	l.Parent = parent
	return l
end
local function frame(parent: Instance, props: {[string]: any}): Frame
	local f = Instance.new("Frame"); f.BackgroundColor3 = DARK; f.BackgroundTransparency = 0.15; f.BorderSizePixel = 0
	for k, v in props do (f :: any)[k] = v end
	f.Parent = parent
	return f
end

-- тепло и жара: значок и тонкая полоска слева внизу. Жара видна в жаркой местности и пока не остыл
local WARM, CHILL = Color3.fromRGB(255, 166, 60), Color3.fromRGB(90, 190, 250)
local warmPill, warmFill = Ui.meter(gui, "🔥", WARM)
warmPill.Position = Ui.vitalAt(0)
local heatPill, heatFill = Ui.meter(gui, "☀", GOLD)
heatPill.Name = "Heat"; heatPill.Position = Ui.vitalAt(1); heatPill.Visible = false

-- деньги снизу справа в ряд: число и значок, без плашек
local res = frame(gui, {Name = "Money", Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.new(1, -16, 1, -12), AnchorPoint = Vector2.new(1, 1), BackgroundTransparency = 1})
res:SetAttribute("NoSkin", true)
local row = Instance.new("UIListLayout"); row.FillDirection = Enum.FillDirection.Horizontal; row.HorizontalAlignment = Enum.HorizontalAlignment.Right
row.VerticalAlignment = Enum.VerticalAlignment.Center; row.SortOrder = Enum.SortOrder.LayoutOrder; row.Padding = UDim.new(0, 14); row.Parent = res
local function counter(icon: string, order: number): TextLabel
	local cell = frame(res, {Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = order})
	local cl = Instance.new("UIListLayout"); cl.FillDirection = Enum.FillDirection.Horizontal; cl.VerticalAlignment = Enum.VerticalAlignment.Center
	cl.SortOrder = Enum.SortOrder.LayoutOrder; cl.Padding = UDim.new(0, 4); cl.Parent = cell
	local l = label(cell, "0", 18, {Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1})
	Ui.ink(l)
	local sign = Ui.icon(cell, icon, {LayoutOrder = 2})
	Ui.onPaint(sign, function(on) sign.Size = UDim2.fromOffset(if on then 24 else 20, if on then 24 else 20) end)
	return l
end
-- число докручивается до нового и подпрыгивает, когда прибавилось
local function roller(l: TextLabel, write: (n: number) -> string): (goal: number, dt: number) -> ()
	local now, last = nil :: number?, nil :: number?
	return function(goal, dt)
		if last and goal > last then Ui.pop(l) end
		last = goal
		local v = now or goal
		v += (goal - v) * (1 - math.exp(-dt * 7))
		if math.abs(goal - v) < 0.6 then v = goal end
		now = v
		local text = write(math.floor(v + 0.5))
		if l.Text ~= text then l.Text = text end
	end
end
local scrapLabel = counter("⚙", 1)
local flakeLabel = counter("❄", 2)
local rollScrap = roller(scrapLabel, tostring)
-- новогодние подарки: сколько их у игрока, а золотым — сколько ещё едет на санях (запишутся в лагере)
local giftLabel = counter("🎁", 0)
local giftCell = giftLabel.Parent :: Frame
giftCell.Visible = false
local giftMore = label(giftCell, "", 15, {Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 3, TextColor3 = GOLD, Visible = false})
Ui.ink(giftMore)
local giftsWere = 0
local rollGifts = roller(giftLabel, tostring)
local rollFlakes = roller(flakeLabel, function(n) return if n < 100000 then tostring(n) else ("%dk"):format(n // 1000) end)
-- геймпасс x2: метка у счётчика
local x2 = label(flakeLabel.Parent :: Instance, "x2", 15, {Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 3, TextColor3 = GOLD})
Ui.ink(x2)
local function syncX2() x2.Visible = player:GetAttribute("DoubleFlakes") == true end
syncX2()
player:GetAttributeChangedSignal("DoubleFlakes"):Connect(syncX2)

-- путь до полюса сверху по центру: только текст, без плашки и полоски
local stagePill = frame(gui, {Size = UDim2.fromOffset(420, 22), Position = UDim2.new(0.5, 0, 0, -47), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1})
stagePill:SetAttribute("NoSkin", true)
local stageLabel = label(stagePill, "", 18)
Ui.ink(stageLabel)
-- затемнение при переезде из лагеря на следующий участок
local fade = frame(gui, {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 50})
local fadeText = label(fade, "", 28, {ZIndex = 51, TextTransparency = 1})
-- таймер и сообщение забега — строки общей стопки сверху. Сообщение гаснет через MSG_SHOW секунд: дальше оно только мешает
local timerLabel = Ui.top(30); timerLabel.TextSize = 26; timerLabel.Size = UDim2.new(1, -24, 0, 28); timerLabel.TextColor3 = GOLD
local msgLabel = Ui.top(50)
local MSG_SHOW, msgAt = 12, 0

-- лента уведомлений
local feed = frame(gui, {Size = UDim2.fromOffset(320, 80), Position = UDim2.new(1, -16, 0, 4), AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1})
local feedList = Instance.new("UIListLayout"); feedList.Padding = UDim.new(0, 3); feedList.HorizontalAlignment = Enum.HorizontalAlignment.Right
feedList.SortOrder = Enum.SortOrder.LayoutOrder; feedList.Parent = feed
local KIND_COLOR = { good = Color3.fromRGB(160, 236, 160), built = Color3.fromRGB(160, 236, 160), warn = Color3.fromRGB(255, 200, 100), bad = Color3.fromRGB(255, 135, 122), stage = Color3.fromRGB(150, 212, 255), info = WHITE }
local order = 0
local function notify(text: string, kind: string?)
	order += 1
	-- короткая строка по ширине текста; о чём она, говорит цвет
	local f = frame(feed, {Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = order})
	local l = label(f, "", 15, {Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = KIND_COLOR[kind or "info"] or KIND_COLOR.info, Visible = false})
	-- на маленьком экране длинная строка доходила до середины и до открытого окна
	if workspace.CurrentCamera.ViewportSize.X < 1000 then
		local lim = Instance.new("UISizeConstraint"); lim.MaxSize = Vector2.new(if Ui.isMenuOpen() then 190 else 270, 22); lim.Parent = l
		l.TextTruncate = Enum.TextTruncate.AtEnd
	end
	Ui.setText(l, text)
	Ui.show(l, true, false)
	local kids = 0
	for _, c in feed:GetChildren() do if c:IsA("Frame") then kids += 1 end end
	if kids > 3 then
		local oldest, oo = nil, math.huge
		for _, c in feed:GetChildren() do if c:IsA("Frame") and c.LayoutOrder < oo then oldest, oo = c, c.LayoutOrder end end
		if oldest then oldest:Destroy() end
	end
	task.delay(4, function()
		if not f.Parent then return end
		Ui.show(l, false, false) -- сама строка держит место, пока гаснет текст
		task.wait(0.3)
		if not f.Parent then return end
		-- строки под ней мягко поднимаются на её место
		f.AutomaticSize = Enum.AutomaticSize.None; f:ClearAllChildren()
		TweenService:Create(f, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.new()}):Play()
		task.wait(0.27); f:Destroy()
	end)
end
Remotes.Notify.OnClientEvent:Connect(notify)

---------------------------------------------------------------- верстак
local wbWin = frame(gui, {Size = UDim2.fromOffset(420, 384), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, BackgroundTransparency = 0.05})
corner(wbWin, 0.06)
wbWin.Name = "Workbench" -- кнопку магазина деталей добавляет PartsShopHud
wbWin:SetAttribute("Menu", true) -- от первого лица освобождает курсор (ViewCamera)
label(wbWin, "WORKBENCH", 26, {Size = UDim2.new(1, 0, 0, 44)})
local wbScrap = label(wbWin, "", 16, {Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 40), TextColor3 = Color3.fromRGB(176, 190, 197)})
local closeBtn = Instance.new("TextButton"); closeBtn.Size = UDim2.fromOffset(46, 46); closeBtn.Position = UDim2.new(1, -54, 0, 6) -- не меньше 44 px: удобно попасть пальцем
closeBtn.BackgroundColor3 = Color3.fromRGB(198, 40, 40); closeBtn.Text = "X"; closeBtn.Font = FONT; closeBtn.TextSize = 20; closeBtn.TextColor3 = WHITE
corner(closeBtn); closeBtn.Parent = wbWin
local rows: {[string]: {Button: TextButton, Title: TextLabel, Text: TextLabel}} = {}
for i, id in Config.UpgradeOrder do
	local up = (Config.Upgrades :: any)[id]
	local row = frame(wbWin, {Size = UDim2.new(1, -32, 0, 72), Position = UDim2.fromOffset(16, 70 + (i - 1) * 82), BackgroundColor3 = Ui.Colors.Row, BackgroundTransparency = 0})
	corner(row, 0.15)
	local title = label(row, up.Title, 22, {Size = UDim2.new(1, -150, 0, 34), Position = UDim2.fromOffset(14, 6), TextXAlignment = Enum.TextXAlignment.Left})
	local text = label(row, "", 15, {Size = UDim2.new(1, -150, 0, 24), Position = UDim2.fromOffset(14, 38), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(176, 190, 197)})
	local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(120, 48); b.Position = UDim2.new(1, -132, 0.5, 0); b.AnchorPoint = Vector2.new(0, 0.5)
	b.Font = FONT; b.TextSize = 20; b.TextColor3 = WHITE; corner(b, 0.25); b.Parent = row
	rows[id] = {Button = b, Title = title, Text = text}
	b.Activated:Connect(function()
		local ok, msg = Remotes.RequestUpgrade:InvokeServer(id)
		if not ok then notify(msg, "warn") end
	end)
end
local function refreshWorkbench()
	local scrap = info:GetAttribute("Scrap") or 0
	wbScrap.Text = ("Team scrap: %d"):format(scrap)
	for id, row in rows do
		local up = (Config.Upgrades :: any)[id]
		local b = row.Button
		local level = (info:GetAttribute("Up_" .. id) :: number?) or 0
		local cost = up.Cost[level + 1]
		row.Title.Text = ("%s  %d/%d"):format(up.Title, level, #up.Cost)
		row.Text.Text = up.Text[level + 1] or "Fully upgraded"
		if not cost then
			Ui.setText(b, "Max"); b.BackgroundColor3 = Ui.Colors.Row; b.AutoButtonColor = false
		else
			Ui.setText(b, ("⚙ %d"):format(cost)); b.AutoButtonColor = true
			b.BackgroundColor3 = if scrap >= cost then Ui.Colors.Orange else Ui.Colors.Row
		end
	end
end
closeBtn.Activated:Connect(function() wbWin.Visible = false end)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("OpensUI") == "Workbench" then
		-- пришли пешком, а сани не в лагере: купить нельзя, и окно само закрылось бы
		if info:GetAttribute("State") ~= "Camp" then notify("Stop the sled in the camp first", "warn") return end
		refreshWorkbench()
		wbWin.Visible = true
	end
end)

---------------------------------------------------------------- итоги забега
local function fmtNum(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", ""))
end
local result = frame(gui, {Size = UDim2.fromOffset(460, 360), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, BackgroundTransparency = 0.05})
corner(result, 0.06)
result:SetAttribute("Menu", true)
local rTitle = label(result, "", 36, {Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 14)})
local rReason = label(result, "", 18, {Size = UDim2.new(1, -30, 0, 26), Position = UDim2.fromOffset(15, 70), TextColor3 = Color3.fromRGB(176, 190, 197)})
local rLines = label(result, "", 22, {Size = UDim2.new(1, -60, 0, 150), Position = UDim2.fromOffset(30, 108), TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1.3})
local rRestart = label(result, "", 18, {Size = UDim2.new(1, 0, 0, 30), Position = UDim2.new(0, 0, 1, -44), TextColor3 = GOLD})
local restartAt = 0
Remotes.RunResult.OnClientEvent:Connect(function(r)
	Ui.closeAll()
	local kind = (Config.Modes :: any)[r.mode or "Medium"]
	rTitle.Text = if r.success then "NORTH POLE REACHED!" elseif kind.NoPole then "ENDLESS RUN OVER" else "RUN OVER"
	rTitle.TextColor3 = if r.success or kind.NoPole then GOLD else Color3.fromRGB(239, 83, 80)
	rReason.Text = r.reason or "Great teamwork!"
	rLines.Text = ("Distance: %s m%s\nCamps: %d\nSnowflakes earned: %d%s\nTime: %d:%02d"):format(
		fmtNum(r.distance or 0), if kind.NoPole then ("  (best %s m)"):format(fmtNum(r.best or 0)) else (" / %s m"):format(fmtNum(r.totalDistance or 100000)),
		r.stages, r.earned, if r.mode and r.mode ~= "Medium" then ("  (%s x%.1f)"):format(kind.Title, r.mul or 1) else "", r.time // 60, r.time % 60)
	if r.nextKm then rLines.Text ..= ("\nNext goal: %d km, +%d snowflakes"):format(r.nextKm, r.nextFlakes) end
	restartAt = os.clock() + r.restartIn
	result.Visible = true
end)

-- замёрзшему кнопка Reset закрыта: иначе она бесплатно возвращает полное тепло
do
	local StarterGui = game:GetService("StarterGui")
	local was: boolean? = nil
	local function sync()
		local c = player.Character
		-- и озябшему (меньше 40 тепла): гибель возвращает не меньше 30, кнопка грела бы
		local free = player:GetAttribute("InLobby") == true or (not (c and c:GetAttribute("Frozen") == true) and ((player:GetAttribute("Warmth") :: number?) or 100) >= 40)
		if free == was then return end
		was = free
		task.spawn(function()
			for _ = 1, 20 do
				if pcall(function() StarterGui:SetCore("ResetButtonCallback", was == true) end) then return end -- пока ждали, могло измениться
				task.wait(0.5)
			end
		end)
	end
	local function watch(c: Model) c:GetAttributeChangedSignal("Frozen"):Connect(sync); sync() end
	player.CharacterAdded:Connect(watch)
	player:GetAttributeChangedSignal("Warmth"):Connect(sync)
	player:GetAttributeChangedSignal("InLobby"):Connect(sync)
	if player.Character then watch(player.Character) end
end

---------------------------------------------------------------- обновление
local lastTravel = 0
local function refresh()
	local state = info:GetAttribute("State") or "Waiting"
	local dist = (info:GetAttribute("Distance") :: number?) or 0
	local total = Config.Track.FinishDistance
	local mode = (Config.Modes :: any)[info:GetAttribute("Mode") or "Medium"]
	local shownDist = if state == "Waiting" then ((info:GetAttribute("StartDist") :: number?) or 0) else dist
	stageLabel.Text = if state == "Finished" then "North Pole reached!"
		elseif state == "Failed" then "Run failed"
		elseif mode.NoPole then ("Endless: %d m  ·  ❄ x%.1f"):format(math.floor(shownDist), math.min(mode.MulMax, mode.Mul + mode.Grow * (shownDist // 10000)))
		else ("North Pole: %d / %d m"):format(math.floor(math.min(shownDist, total)), total)
	local travel = (info:GetAttribute("Travel") :: number?) or 0
	if travel ~= lastTravel and workspace:GetServerTimeNow() - travel < 3 then
		lastTravel = travel
		fadeText.Text = ("On the road again...\n%s m to the North Pole"):format(fmtNum(math.max(0, total - dist)))
		local ti = TweenInfo.new(0.35)
		TweenService:Create(fade, ti, {BackgroundTransparency = 0}):Play()
		TweenService:Create(fadeText, ti, {TextTransparency = 0}):Play()
		task.delay(1.4, function()
			TweenService:Create(fade, TweenInfo.new(0.6), {BackgroundTransparency = 1}):Play()
			TweenService:Create(fadeText, TweenInfo.new(0.6), {TextTransparency = 1}):Play()
		end)
	end
	-- в лобби сверху ничего не пишем: ни пути до полюса, ни сообщений забега; тепло там не тратится — шкалы нет
	local inLobby = player:GetAttribute("InLobby") == true
	warmPill.Visible = not inLobby and player:GetAttribute("Spectating") == nil
	stagePill.Visible = not inLobby
	local msg = if inLobby then "" else ((info:GetAttribute("Message") :: string?) or "")
	if msg ~= msgLabel.Text then msgLabel.Text = msg; msgAt = os.clock() end
	if state == "Waiting" or state == "Camp" or state == "Riding" then result.Visible = false end
	if state ~= "Camp" then wbWin.Visible = false end
	if wbWin.Visible then refreshWorkbench() end
end
info.AttributeChanged:Connect(refresh)
player:GetAttributeChangedSignal("InLobby"):Connect(refresh)
player:GetAttributeChangedSignal("Spectating"):Connect(refresh)
refresh()

RunService.Heartbeat:Connect(function(dt)
	scale.Scale = Ui.hudScale()
	local w = (player:GetAttribute("Warmth") :: number?) or 100
	warmFill.Size = UDim2.fromScale(math.clamp(w / Config.Warmth.Max, 0, 1), 1)
	warmFill.BackgroundColor3 = if w < 25 then CHILL else WARM
	local heat = ((player:GetAttribute("Heat") :: number?) or 0) / Config.Heat.Max
	heatPill.Visible = Ui.heatShown()
	if heatPill.Visible then
		heatFill.Size = UDim2.fromScale(math.clamp(heat, 0, 1), 1)
		local red = GOLD:Lerp(Color3.fromRGB(235, 40, 30), math.clamp((heat - 0.25) / 0.5, 0, 1))
		heatFill.BackgroundColor3 = if heat * 100 >= Config.Heat.Warn and os.clock() % 0.6 < 0.2 then WHITE else red
	end
	rollScrap((info:GetAttribute("Scrap") :: number?) or 0, dt)
	local gifts = (info:GetAttribute("Gifts") :: number?) or 0
	if player:GetAttribute("InLobby") == true then gifts = 0 end
	local have = (player:GetAttribute("Chimes") :: number?) or 0
	giftCell.Visible = have > 0 or gifts > 0 or Season.newYear()
	rollGifts(have, dt)
	if gifts ~= giftsWere then
		giftMore.Text = "+" .. gifts; giftMore.Visible = gifts > 0
		if gifts > giftsWere then Ui.pop(giftMore) end
		giftsWere = gifts
	end
	rollFlakes((player:GetAttribute("Snowflakes") :: number?) or 0, dt)
	local deadline = info:GetAttribute("Deadline") or 0
	timerLabel.Visible = deadline > 0
	-- заблудившемуся важнее дорога (OffRoadHUD); пока идёт таймер, сообщение говорит, что успеть, а до выезда — чего не хватает
	-- новичку то же самое говорит карточка обучения (Tutorial): второй раз не пишем
	local guided = player:GetAttribute("Guide") == true and info:GetAttribute("State") ~= "Riding" and not msgLabel.Text:find("Building", 1, true)
	msgLabel.Visible = msgLabel.Text ~= "" and not guided and not Ui.isMenuOpen() and not player:GetAttribute("RoadPoint") and (deadline > 0 or info:GetAttribute("State") == "Waiting" or os.clock() - msgAt < MSG_SHOW)
	if deadline > 0 then
		local left = math.max(0, math.ceil(deadline - workspace:GetServerTimeNow()))
		timerLabel.Text = tostring(left)
	else
		timerLabel.Text = ""
	end
	if result.Visible then
		rRestart.Text = ("Back to the lobby in %d"):format(math.max(0, math.ceil(restartAt - os.clock())))
	end
end)

gui.Parent = player:WaitForChild("PlayerGui")
