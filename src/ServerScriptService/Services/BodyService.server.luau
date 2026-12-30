--!strict
-- Одно тело на всех: стандартные торс, руки и ноги R15, один рост и одни анимации. Под него рассчитаны хват предметов
-- (Shared/Grip), руки (Hands), посадка в санях и камера: чужие пропорции и позы (откинутый корпус, парение) их ломали.
-- Своими остаются голова, цвет кожи, рубашка и штаны, причёска, шапки, крылья. Объёмную верхнюю одежду (шубы, свитеры)
-- снимаем: она закрывает кисти и вещь в них.
-- Персонажа создаём сами: внешность меняется до появления, поэтому остальные скрипты видят уже готовое тело.
local Players = game:GetService("Players")
local RunState = require(script.Parent.RunState)

Players.CharacterAutoLoads = false

local PARTS = { "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local MOVES = { "IdleAnimation", "WalkAnimation", "RunAnimation", "JumpAnimation", "FallAnimation", "ClimbAnimation", "SwimAnimation" }
local BULKY = { [Enum.AccessoryType.Jacket] = true, [Enum.AccessoryType.Sweater] = true, [Enum.AccessoryType.Shirt] = true, [Enum.AccessoryType.TShirt] = true }

local function standard(d: HumanoidDescription): HumanoidDescription
	for _, k in PARTS do (d :: any)[k] = 0 end
	for _, k in MOVES do (d :: any)[k] = 0 end
	d.HeightScale = 1; d.WidthScale = 1; d.DepthScale = 1; d.HeadScale = 1
	d.BodyTypeScale = 0; d.ProportionScale = 0
	local keep = {}
	for _, a in d:GetAccessories(true) do
		if not BULKY[a.AccessoryType] then table.insert(keep, a) end
	end
	d:SetAccessories(keep, true)
	return d
end

-- внешность игрока; сайт не ответил или это тестовый игрок Studio — простое тело
local looks: {[Player]: HumanoidDescription} = {}
local function lookOf(p: Player): HumanoidDescription
	local got = looks[p]
	if got then return got end
	if p.UserId > 0 then
		for i = 1, 3 do
			local ok, d = pcall(function() return Players:GetHumanoidDescriptionFromUserIdAsync(p.CharacterAppearanceId) end)
			if ok and d then
				local fine, err = pcall(standard, d)
				if fine then looks[p] = d return d end
				warn("[BodyService] look of " .. p.Name .. ": " .. tostring(err))
				break
			end
			task.wait(i * 0.5)
		end
	end
	local d = Instance.new("HumanoidDescription")
	local skin = Color3.fromRGB(234, 184, 146)
	for _, k in {"HeadColor", "LeftArmColor", "RightArmColor"} do (d :: any)[k] = skin end
	d.TorsoColor = Color3.fromRGB(60, 90, 150); d.LeftLegColor = Color3.fromRGB(50, 55, 70); d.RightLegColor = d.LeftLegColor
	return d
end

RunState.lookOf = lookOf

local busy: {[Player]: boolean} = {}
local function spawnBody(p: Player)
	if busy[p] or not p.Parent then return end
	-- жизни кончились (и тот, кто вышел и вернулся): тела нет, летает призраком (GhostService)
	if RunState.isOut(p) then p:SetAttribute("Spectating", true) return end
	busy[p] = true
	local d = lookOf(p)
	local ok, err = false, nil :: any
	if p.Parent then ok, err = pcall(function() p:LoadCharacterWithHumanoidDescriptionAsync(d) end) end
	-- что-то во внешности не загрузилось: без персонажа игрока не оставляем
	if not ok and p.Parent then
		warn("[BodyService] " .. p.Name .. ": " .. tostring(err))
		pcall(function() p:LoadCharacterWithHumanoidDescriptionAsync(Instance.new("HumanoidDescription")) end)
	end
	busy[p] = nil
end

local function onPlayer(p: Player)
	p.CharacterAdded:Connect(function(c)
		local hum = c:WaitForChild("Humanoid", 10) :: Humanoid?
		if not hum then return end
		hum.Died:Once(function()
			-- сцена гибели (DeathService) сама скажет, когда экран закрыт и пора ставить тело
			task.wait(0.2)
			if p:GetAttribute("Dying") then repeat task.wait(0.05) until not p:GetAttribute("Dying") or p.Parent ~= Players
			else task.wait(Players.RespawnTime) end
			if p.Character ~= c then return end
			if RunState.isOut(p) then
				p.Character = nil
				c:Destroy()
			else spawnBody(p) end
		end)
	end)
	p:GetAttributeChangedSignal("Spectating"):Connect(function()
		if p:GetAttribute("Spectating") then return end
		local c = p.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then spawnBody(p) end
	end)
	spawnBody(p)
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
Players.PlayerRemoving:Connect(function(p) looks[p] = nil; busy[p] = nil end)

-- тело пропало не через смерть (упало под карту и удалилось): движок тут больше не поможет, возвращаем сами
task.spawn(function()
	while true do
		task.wait(3)
		for _, p in Players:GetPlayers() do
			local c = p.Character
			if not busy[p] and not p:GetAttribute("Spectating") and (not c or not c.Parent or not c:FindFirstChild("HumanoidRootPart")) then task.spawn(spawnBody, p) end
		end
	end
end)
