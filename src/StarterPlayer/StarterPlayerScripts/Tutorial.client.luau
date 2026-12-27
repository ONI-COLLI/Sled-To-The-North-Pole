--!strict
-- Обучение новичка: подсказка-баннер + стрелка над целью. Каждый шаг показывается один раз за заход.
-- Новичок = при входе не прошёл ни одного этапа (Best Stage = 0). Подсказка про магазин — для всех.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

---------------------------------------------------------------- кто новичок
local newbie = false
task.spawn(function()
	local ls = player:WaitForChild("leaderstats", 30)
	local best = ls and ls:WaitForChild("Best Stage", 10) :: IntValue?
	newbie = (best ~= nil and best.Value == 0) or workspace:GetAttribute("ForceTutorial") == true
end)

---------------------------------------------------------------- баннер
local FONT = Ui.Font
local GOLD = Color3.fromRGB(255, 193, 7)
local gui = Instance.new("ScreenGui"); gui.Name = "Tutorial"; gui.ResetOnSpawn = false; gui.DisplayOrder = 4
local scale = Instance.new("UIScale"); scale.Parent = gui
local banner = Instance.new("Frame"); banner.AnchorPoint = Vector2.new(0, 1); banner.Position = UDim2.new(0, 16, 1, -96) -- слева внизу, над шкалами
banner.Size = UDim2.fromOffset(230, 0); banner.AutomaticSize = Enum.AutomaticSize.Y; banner.BackgroundColor3 = Ui.Colors.Dark; banner.BackgroundTransparency = 0.3
banner.Visible = false; banner.Parent = gui
do
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.3, 0); c.Parent = banner
	banner.ClipsDescendants = true
	local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 5); pad.PaddingBottom = UDim.new(0, 5); pad.Parent = banner
end
local chip = Instance.new("Frame"); chip.Size = UDim2.new(0, 2, 1, 10); chip.Position = UDim2.fromOffset(0, -5); chip.BackgroundColor3 = GOLD; chip.BorderSizePixel = 0; chip.Parent = banner -- золотая полоска: это совет
local text = Instance.new("TextLabel"); text.Size = UDim2.new(1, -20, 0, 14); text.AutomaticSize = Enum.AutomaticSize.Y; text.Position = UDim2.fromOffset(11, 0)
text.BackgroundTransparency = 1; text.Font = FONT; text.TextSize = 12; text.TextColor3 = Color3.new(1, 1, 1)
text.TextXAlignment = Enum.TextXAlignment.Left; text.TextWrapped = true; text.Parent = banner
local bannerScale = Instance.new("UIScale"); bannerScale.Parent = banner
gui.Parent = player:WaitForChild("PlayerGui")

-- на телефоне слева внизу джойстик: совет стоит выше него
do
	local input = game:GetService("UserInputService")
	local function put()
		local touch = input.PreferredInput == Enum.PreferredInput.Touch
		banner.AnchorPoint = Vector2.new(0, if touch then 0.5 else 1)
		banner.Position = if touch then UDim2.new(0, 16, 0.36, 0) else UDim2.new(0, 16, 1, -96)
	end
	put()
	input:GetPropertyChangedSignal("PreferredInput"):Connect(put)
end

-- стрелка над целью
local beacon = Instance.new("BillboardGui"); beacon.Name = "TutorialBeacon"; beacon.AlwaysOnTop = true
beacon.Size = UDim2.fromOffset(24, 24); beacon.LightInfluence = 0; beacon.Enabled = false; beacon.Parent = gui
local arrow = Instance.new("TextLabel"); arrow.Size = UDim2.fromScale(1, 1); arrow.BackgroundTransparency = 1
arrow.Font = FONT; arrow.TextScaled = true; arrow.TextColor3 = GOLD; arrow.TextStrokeTransparency = 0; arrow.Text = "▼"; arrow.Parent = beacon

local shownText = ""
local function show(msg: string?, target: BasePart?)
	if msg then
		if msg ~= shownText then
			shownText = msg; Ui.setText(text, msg); banner.Visible = true
			bannerScale.Scale = 0.94
			TweenService:Create(bannerScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), {Scale = 1}):Play()
		end
	else
		shownText = ""; banner.Visible = false
	end
	beacon.Adornee = target
	beacon.Enabled = target ~= nil
end

---------------------------------------------------------------- вспомогательное
local function touch(): boolean return UserInputService.PreferredInput == Enum.PreferredInput.Touch end
local function gamepad(): boolean return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad end
local function holdE(): string return if touch() then "tap the button" elseif gamepad() then "hold X" else "hold E" end
local function keyUse(): string return if gamepad() then "RT" elseif touch() then "tap" else "LMB" end
local function keyAttach(): string return if gamepad() then "X" else "Z" end
local function keyDrop(): string return if gamepad() then "B" else "G" end

-- предметы: что держит игрок и что валяется рядом
local function heldItem(): string?
	for _, m in CollectionService:GetTagged("Prop") do
		if m:GetAttribute("Holder") == player.UserId then return m:GetAttribute("ItemId") :: string? end
	end
	return nil
end
local function partOf(m: Instance): BasePart?
	if m:IsA("BasePart") then return m end
	if m:IsA("Model") then return m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true) end
	return nil
end
local function nearestLooseProp(maxDist: number): BasePart?
	-- считаем от саней: после аварии игрока может отбросить далеко, а груз лежит у саней
	local s = workspace:FindFirstChild("Sled")
	local r = (s and (s :: Model).PrimaryPart) or (player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?)
	if not r then return nil end
	local best, bd = nil, maxDist
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsDescendantOf(workspace) and not m:GetAttribute("Attached") and not m:GetAttribute("Holder") then
			local p = partOf(m)
			if p and (p.Position - r.Position).Magnitude < bd then best, bd = p, (p.Position - r.Position).Magnitude end
		end
	end
	return best
end

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function sledBase(): BasePart?
	local s = workspace:FindFirstChild("Sled")
	return s and (s :: Model).PrimaryPart
end
local function noFrontSeat(): boolean
	local s = workspace:FindFirstChild("Sled")
	return Config.Kit.Enabled and s ~= nil and s:GetAttribute("Built") ~= true and s:GetAttribute("KitIn_Seat1") ~= true
end
local function seat(): (boolean, boolean)
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local sp = hum and hum.SeatPart
	local s = workspace:FindFirstChild("Sled")
	if sp and s and sp:IsDescendantOf(s) then return true, sp:IsA("VehicleSeat") end
	return false, false
end
local function nearest(tag: string, filter: ((BasePart) -> boolean)?, maxDist: number): BasePart?
	local r = root()
	if not r then return nil end
	local best, bd = nil, maxDist
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) and (not filter or filter(inst)) then
			local d = (inst.Position - r.Position).Magnitude
			if d < bd then best, bd = inst, d end
		end
	end
	return best
end
local function anyUpgrade(): boolean
	for _, id in Config.UpgradeOrder do if ((info:GetAttribute("Up_" .. id) :: number?) or 0) > 0 then return true end end
	return false
end

---------------------------------------------------------------- шаги
local done: {[string]: boolean} = {}
local timed: {[string]: number} = {} -- шаги «показать N сек»: когда закончить
local function timedStep(id: string, secs: number): boolean
	if not timed[id] then timed[id] = os.clock() + secs end
	if os.clock() >= timed[id] then done[id] = true return false end
	return true
end

local crashedAt = 0
Remotes.CrashHappened.OnClientEvent:Connect(function(pos: Vector3)
	local b = sledBase()
	if b and (b.Position - pos).Magnitude < 40 then crashedAt = os.clock() end
end)

local howledAt = -100
Remotes:WaitForChild("WolfAlert").OnClientEvent:Connect(function(kind: string)
	if kind == "howl" then howledAt = os.clock() end
end)

type Step = { id: string, newbieOnly: boolean, check: () -> (string?, BasePart?) }
local STEPS: {Step} = {
	-- волки: всем, один раз за сессию
	{ id = "wolves", newbieOnly = false, check = function()
		if os.clock() - howledAt > 7 then return nil end
		if not timedStep("wolves", 7) then return nil end
		local wolf = workspace:FindFirstChild("Wolves") and workspace.Wolves:FindFirstChild("Wolf")
		return "🐺 Wolves! Take the 🔫 pistol from the sled and shoot, or ride fast. They are afraid of fire!", wolf and (wolf :: Model).PrimaryPart
	end },
	-- события и новые механики: всем, один раз за заход, когда игрок впервые с ними сталкивается
	{ id = "avalanche", newbieOnly = false, check = function()
		local ev = info:GetAttribute("Event")
		if ev ~= "AvalancheWarn" and ev ~= "Avalanche" then return nil end
		if not timedStep("avalanche", 7) then return nil end
		return "⚠ Avalanche! Keep pushing forward and don't crash. Outrun it for a reward!", nil
	end },
	{ id = "blizzard", newbieOnly = false, check = function()
		if info:GetAttribute("Event") ~= "Blizzard" then return nil end
		if not timedStep("blizzard", 9) then return nil end
		return ("❄ Blizzard drains warmth fast! Take 🍲 soup from the sled and %s to eat, or put 🔥 firewood down and %s to light a fire"):format(keyUse(), keyUse()), nil
	end },
	{ id = "spill", newbieOnly = false, check = function()
		local st = info:GetAttribute("State")
		if st ~= "Riding" and st ~= "Waiting" then return nil end
		if heldItem() then return nil end
		local prop = nearestLooseProp(70)
		if not prop or os.clock() - crashedAt > 25 then return nil end
		if not timedStep("spill", 10) then return nil end
		return ("Cargo fell off! Walk up and %s to pick it up, then bring it to the sled and press %s"):format(keyUse(), keyAttach()), prop
	end },
	{ id = "barrier", newbieOnly = false, check = function()
		if info:GetAttribute("State") ~= "Riding" then return nil end
		local r = root()
		if not r then return nil end
		local target: BasePart? = nil
		for _, b in CollectionService:GetTagged("Barrier") do
			local p = partOf(b)
			if p and p:IsDescendantOf(workspace) and (p.Position - r.Position).Magnitude < 130 then target = p break end
		end
		if not target then return nil end
		if not timedStep("barrier", 10) then return nil end
		local kind = target.Parent and target.Parent:GetAttribute("Kind") or (target:GetAttribute("Kind"))
		local tool = if kind == "LogPile" then "🪓 axe" else "⛏ pickaxe"
		return ("Blocked road! Stop, grab the %s from the sled and hit it (%s)"):format(tool, keyUse()), target
	end },
	{ id = "chop", newbieOnly = false, check = function()
		if info:GetAttribute("State") ~= "Riding" or seat() or heldItem() ~= "Axe" then return nil end
		for _, m in CollectionService:GetTagged("Prop") do -- тупым топором деревья не рубят
			if m:GetAttribute("Holder") == player.UserId and ((m:GetAttribute("Chops") :: number?) or 1) <= 0 then return nil end
		end
		if not timedStep("chop", 8) then return nil end
		return ("🪓 Walk up to any tree and %s to chop it. One axe cuts only 2 trees, so save them for the cold. Stay out from under it!"):format(keyUse()), nil
	end },
	-- без переднего сиденья ехать нельзя, а оно лежит где-то во дворе старта: сначала найти его
	{ id = "frontseat", newbieOnly = true, check = function()
		if info:GetAttribute("State") ~= "Waiting" or player:GetAttribute("InLobby") or not noFrontSeat() then return nil end
		local c = player.Character
		for _, m in if c then c:GetChildren() else {} do
			if m:IsA("Model") and m:GetAttribute("KitPart") then 				return ("Carry it to the sled and %s to put it on"):format(if touch() then "hold the button" elseif gamepad() then "hold X" else "hold LMB"), nil
			end
		end
		return "The sled has no front seat! Look in the buildings and tents, around them and behind the nearest trees", nil
	end },
	-- перед стартом: как брать вещи (новые кнопки — всем)
	{ id = "items", newbieOnly = false, check = function()
		if info:GetAttribute("State") ~= "Waiting" or seat() then return nil end
		local b = sledBase()
		local r = root()
		if not b or not r or (b.Position - r.Position).Magnitude > 40 then return nil end
		if heldItem() then done.items = true return nil end
		if not timedStep("items", 10) then return nil end
		return ("Your gear rides on the sled. Aim and %s to take it, %s to attach, %s to throw"):format(keyUse(), keyAttach(), keyDrop()), nil
	end },
	-- открыт старт с базового лагеря
	{ id = "startpick", newbieOnly = false, check = function()
		if info:GetAttribute("State") ~= "Waiting" or seat() then return nil end
		local ls = player:FindFirstChild("leaderstats")
		local best = ls and ls:FindFirstChild("Best Stage") :: IntValue?
		if not best or best.Value < Config.Track.StartEvery then return nil end
		if ((info:GetAttribute("StartStage") :: number?) or 1) > 1 then done.startpick = true return nil end
		local area = workspace:FindFirstChild("Track") and workspace.Track:FindFirstChild("StartArea")
		local sign = area and area:FindFirstChild("StartPicker") :: BasePart?
		if not sign then return nil end
		if not timedStep("startpick", 10) then return nil end
		return ("You can skip ahead! Use the START sign (%s) to start from a camp you reached"):format(holdE():gsub("hold ", "press ")), sign
	end },
	{ id = "sit", newbieOnly = true, check = function()
		if info:GetAttribute("State") ~= "Waiting" or player:GetAttribute("InLobby") or noFrontSeat() then return nil end
		local seated = seat()
		if seated then done.sit = true return nil end
		return "Press F at the sled to sit down. Friends can sit in the back!", sledBase()
	end },
	{ id = "push", newbieOnly = true, check = function()
		local _, driver = seat()
		local b = sledBase()
		if info:GetAttribute("State") ~= "Riding" or not driver or not b then return nil end
		if b.AssemblyLinearVelocity.Magnitude > 18 then done.push = true return nil end
		return if touch() then "Push the stick forward to start sliding" elseif gamepad() then "Push the left stick forward to start sliding" else "Press W to push off down the hill", nil
	end },
	{ id = "steer", newbieOnly = true, check = function()
		local _, driver = seat()
		if info:GetAttribute("State") ~= "Riding" or not driver then return nil end
		if not timedStep("steer", 7) then return nil end
		return if touch() then "Steer with the stick, pull back to brake. Dodge the trees!" elseif gamepad() then "Steer with the stick. Dodge the trees!" else "A / D to steer, S to brake. Dodge the trees!", nil
	end },
	{ id = "crash", newbieOnly = true, check = function()
		if os.clock() - crashedAt > 6 then return nil end
		if not timedStep("crash", 6) then return nil end
		return "Crashes break the sled! Run back and press F to sit, the team waits for you", sledBase()
	end },
	-- придорожная стоянка с лутом: показываем до первого открытого там ящика
	{ id = "stop", newbieOnly = true, check = function()
		if info:GetAttribute("State") ~= "Riding" then return nil end
		local r = root()
		if not r then return nil end
		for _, stop in CollectionService:GetTagged("LootStop") do
			for _, c in stop:GetChildren() do
				if c:IsA("BasePart") and c:HasTag("LootCrate") and (c.Position - r.Position).Magnitude < 110 then
					if c:GetAttribute("Opened") then done.stop = true return nil end
					local seated = seat()
					if seated then
						return ("Loot stop ahead! Brake (%s), pull off the road and open crates. Or keep riding!"):format(if touch() then "pull back" elseif gamepad() then "stick back" else "S"), c
					end
					return ("Open the crates: walk up and %s. Then run back to the sled!"):format(holdE()), c
				end
			end
		end
		return nil
	end },
	{ id = "cold", newbieOnly = true, check = function()
		if info:GetAttribute("State") ~= "Riding" then return nil end
		if ((player:GetAttribute("Warmth") :: number?) or 100) > 55 then return nil end
		if not timedStep("cold", 6) then return nil end
		return ("You're getting cold! Eat 🍲 soup (%s) or reach the camp fire"):format(keyUse()), nil
	end },
	-- лагерь
	{ id = "fire", newbieOnly = true, check = function()
		if info:GetAttribute("State") ~= "Camp" or seat() then return nil end
		local fire = nearest("Campfire", nil, 250)
		local r = root()
		if not fire or not r then return nil end
		local warm = (player:GetAttribute("Warmth") :: number?) or 100
		if (fire.Position - r.Position).Magnitude < Config.Warmth.FireRadius or warm >= 95 then done.fire = true return nil end
		return "Welcome to camp! Warm up at the campfire", fire
	end },
	{ id = "crates", newbieOnly = true, check = function()
		if info:GetAttribute("State") ~= "Camp" or seat() then return nil end
		local crate = nearest("LootCrate", function(c) return not c:GetAttribute("Opened") end, 250)
		if not crate or ((info:GetAttribute("Scrap") :: number?) or 0) >= 30 then done.crates = true return nil end
		return ("Open the crates for ⚙ scrap: walk up and %s"):format(holdE()), crate
	end },
	{ id = "upgrade", newbieOnly = true, check = function()
		if info:GetAttribute("State") ~= "Camp" or seat() then return nil end
		if anyUpgrade() then done.upgrade = true return nil end
		if ((info:GetAttribute("Scrap") :: number?) or 0) < 30 then return nil end
		return ("You have enough ⚙! Upgrade the sled at the workbench: %s"):format(if touch() then "tap the button" else "press E"), nearest("Workbench", nil, 300)
	end },
	{ id = "leave", newbieOnly = true, check = function()
		if info:GetAttribute("State") ~= "Camp" then return nil end
		if not (done.fire and (done.crates or done.upgrade)) then return nil end
		if seat() then done.leave = true return nil end
		return "Ready? Get in the sled to ride to the next stage", sledBase()
	end },
	-- магазин: для всех, когда хватает на первый скин
	{ id = "shop", newbieOnly = false, check = function()
		if not player:GetAttribute("InLobby") then return nil end
		if ((player:GetAttribute("OwnedSkins") :: string?) or "Classic") ~= "Classic" then done.shop = true return nil end
		local cheapest = math.huge
		for _, s in Config.Skins do if s.Price > 0 then cheapest = math.min(cheapest, s.Price) end end
		if ((player:GetAttribute("Snowflakes") :: number?) or 0) < cheapest then return nil end
		if not timedStep("shop", 10) then return nil end
		return "You have enough ❄ for a new sled! Visit the SLED WORKSHOP", nearest("SkinShop", nil, 1000)
	end },
}

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	gui.Enabled = not Ui.isMenuOpen() -- подсказка закрывала кнопки окна
	scale.Scale = Ui.hudScale()
	beacon.StudsOffset = Vector3.new(0, 6 + math.sin(os.clock() * 4) * 0.6, 0)
	acc += dt
	if acc < 0.2 then return end
	acc = 0
	local char = player.Character
	if char and (char:GetAttribute("Ragdolled") or char:GetAttribute("Frozen")) then show(nil) return end
	for _, step in STEPS do
		if not done[step.id] and (newbie or not step.newbieOnly) then
			local msg, target = step.check()
			if msg then show(msg, target) return end
		end
	end
	show(nil)
end)

-- новый забег: шаги лагеря и магазина можно показать снова, если игрок их пропустил
info:GetAttributeChangedSignal("State"):Connect(function()
	local st = info:GetAttribute("State")
	if st == "Camp" then
		-- в каждом лагере новичку заново напоминаем то, что он ещё не сделал
		if not done.upgrade then done.crates = nil end
		done.leave = nil
	end
end)
