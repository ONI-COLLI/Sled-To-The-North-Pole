--!strict
-- Экран загрузки. При входе держит игрока, пока не приехали картинки моделей, земля и его персонаж, иначе первые минуты всё серое.
-- Перед дорогой ждёт ещё саму дорогу и всю группу (LoadGate), поэтому открывается у всех вместе.
-- Долго не держит: через 8 секунд можно пропустить, через LIMIT уходит сам. Остальные местности качаются потом, понемногу.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local LIMIT = { join = 45, track = 75 }
local TIPS = {
	"Hold parts with LMB and put them on the sled the same way",
	"Going off the road? The blizzard gets you far from the sled",
	"Birds fly towards the nearest crate or sled part",
	"Feed a reindeer and it will help to pull the sled",
	"Lightning strikes the glowing circles. Keep moving",
	"A canopy keeps the wind noise out",
	"Unhitch the trailer with T before a narrow bridge",
	"Dynamite opens what an axe can't",
	"Every camp saves your trip",
	"A torch in your hand keeps you warm on foot",
}
-- на телефоне вместо клавиш кнопки с экрана (общие замены — Ui.forTouch, но здесь он ещё не загружен)
if game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch then
	TIPS[1] = "Hold the round button at the sled to put a part on it"
	TIPS[7] = "Unhitch the trailer before a narrow bridge"
end

while not Players.LocalPlayer do Players:GetPropertyChangedSignal("LocalPlayer"):Wait() end
local player = Players.LocalPlayer :: Player
local LoadScene = require(ReplicatedFirst:WaitForChild("LoadScene") :: ModuleScript) :: any

-- пока экран закрыт, вслепую не ходим: иначе можно забрести на площадку или уйти от саней
local function still(on: boolean)
	if not on then RunService:UnbindFromRenderStep("LoaderStill") return end
	RunService:BindToRenderStep("LoaderStill", Enum.RenderPriority.Input.Value + 5, function() -- сразу после управления Roblox
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:Move(Vector3.zero, false); hum.Jump = false end
	end)
end
-- показать сцену и держать её, пока идёт work
local function hold(mode: string, work: (any) -> (), shown: (() -> ())?)
	local scene = LoadScene.new(mode, player)
	if shown then shown() end
	still(true)
	local limit = os.clock() + (LIMIT :: any)[mode]
	local ready = false
	task.spawn(function()
		local ok, err = pcall(work, scene)
		if not ok then warn("[Loader] " .. tostring(err)) end
		scene:set(1)
		ready = true
	end)
	local tipAt = 0
	while not (ready and scene:full()) and not scene.skipped and os.clock() < limit do
		if os.clock() > tipAt then tipAt = os.clock() + 5; scene:tip(TIPS[math.random(#TIPS)]) end
		task.wait(0.05)
	end
	still(false)
	scene:finish()
end

-- качает список и считает, сколько приехало. Возвращает, с какого места осталось (пропустили экран)
local function fetch(scene: any, list: {any}, step: (number) -> ()): number
	local ready = 0
	for i = 1, #list, 12 do
		if scene.closed then return i end
		local part = table.move(list, i, math.min(#list, i + 11), 1, {})
		pcall(ContentProvider.PreloadAsync, ContentProvider, part, function() ready += 1; step(ready / #list) end)
	end
	return #list + 1
end
local function body(): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end
-- персонаж стоит на земле, а не висит в пустоте
local function grounded(): boolean
	local root = body()
	if not root or player:GetAttribute("DataLoaded") == nil then return false end
	local rp = RaycastParams.new(); rp.FilterDescendantsInstances = { player.Character :: Instance }
	return workspace:Raycast(root.Position, Vector3.yAxis * -40, rp) ~= nil
end
local function wait(scene: any, seconds: number, ok: () -> boolean)
	local t0 = os.clock()
	while not scene.closed and os.clock() - t0 < seconds and not ok() do task.wait(0.15) end
end
local function atSled(): boolean
	local root, sled = body(), workspace:FindFirstChild("Sled")
	local base = sled and sled:IsA("Model") and sled.PrimaryPart
	return root ~= nil and base ~= nil and base ~= false and (root.Position - (base :: BasePart).Position).Magnitude < 250
end

-- кто едет: сначала сам, потом остальные; кто ещё в пути между серверами — безымянный кристалл
local function crew(scene: any, me: boolean): (number, number)
	local list = { { name = player.DisplayName, ready = me } }
	local ready = if me then 1 else 0
	for _, p in Players:GetPlayers() do
		if p == player or p:GetAttribute("InLobby") then continue end
		local on = p:GetAttribute("OnRoad") == true
		if on then ready += 1 end
		table.insert(list, { name = p.DisplayName, ready = on })
	end
	local need = math.clamp((workspace:GetAttribute("GateNeed") :: number?) or 1, #list, 8)
	for _ = #list + 1, need do table.insert(list, { name = "", ready = false }) end
	scene:people(list)
	return ready, need
end
-- дорога: сани и земля рядом, дорога построена, все загрузились
local function road(scene: any, from: number)
	local remotes = ReplicatedStorage:WaitForChild("Remotes", 20)
	local info = ReplicatedStorage:FindFirstChild("RunInfo")
	local me = false
	scene:set(from + (1 - from) * 0.12)
	task.spawn(function() while not scene.closed do crew(scene, me); task.wait(0.2) end end)
	-- приехали к группе, которая уже в пути: сервер держит рядом с санями (LoadGate), долго не ждём
	wait(scene, if workspace:GetAttribute("GateOpen") == true then 8 else 20, function() return atSled() and grounded() end)
	scene:set(from + (1 - from) * 0.4)
	wait(scene, 45, function()
		if workspace:GetAttribute("RoadReady") == true then return true end
		scene:say(if info and info:GetAttribute("Opening") == true then "OPENING YOUR TRIP" else "BUILDING THE ROAD")
		return false
	end)
	if info and info:GetAttribute("Mode") == "Endless" then pcall(function() scene.title.Text = "Off on the endless road" end) end
	scene:say("LOADING")
	local sled = workspace:FindFirstChild("Sled")
	if sled then pcall(ContentProvider.PreloadAsync, ContentProvider, { sled }) end
	scene:set(from + (1 - from) * 0.8)
	me = true
	local call = remotes and remotes:WaitForChild("LoadReady", 5)
	if call and call:IsA("RemoteEvent") then call:FireServer() else return end
	wait(scene, 60, function()
		if workspace:GetAttribute("GateOpen") == true then return true end
		local ready, need = crew(scene, true)
		if need > 1 then scene:say(("WAITING FOR FRIENDS  %d/%d"):format(ready, need)) end
		return false
	end)
	crew(scene, true)
	scene:say("LET'S GO")
end
-- пропустил или время вышло: остальные не должны его ждать
local function seen()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local call = remotes and remotes:FindFirstChild("LoadReady")
	if call and call:IsA("RemoteEvent") then call:FireServer() end
end

---------------------------------------------------------------- вход
-- данные переезда ставит PartyService: Run — номер забега
local good, data = pcall(function() return TeleportService:GetLocalPlayerTeleportData() end)
local onRun = good and type(data) == "table" and type((data :: any).Run) == "string"
local later: {any} = {}   -- остальные местности
local missed: {any} = {}  -- не успели из первого списка: игрок нажал «пропустить»
local listed = false
---------------------------------------------------------------- из лобби к саням на этом же сервере (Studio и админка)
local busy = true
local inLobby = player:GetAttribute("InLobby") == true
local function fromLobby()
	if player:GetAttribute("InLobby") == true then inLobby = true return end
	if busy or onRun or not inLobby then return end
	inLobby = false
	busy = true
	hold("track", function(scene) road(scene, 0) end)
	seen()
	busy = false
end
player:GetAttributeChangedSignal("InLobby"):Connect(fromLobby)

hold(if onRun then "track" else "join", function(scene)
	scene:people({ { name = if onRun then player.DisplayName else "", ready = not onRun } })
	if not game:IsLoaded() then game.Loaded:Wait() end
	scene:set(0.1)
	local box = ReplicatedStorage:WaitForChild("AssetList", 20)
	local first: {any} = {}
	for _, m in game:GetService("MaterialService"):GetChildren() do table.insert(first, m) end
	if box then
		for id in string.gmatch((box:WaitForChild("First") :: StringValue).Value, "[^\n]+") do table.insert(first, id) end
		for _, s in box:WaitForChild("FirstLooks"):GetChildren() do table.insert(first, s) end
		for id in string.gmatch((box:WaitForChild("Later") :: StringValue).Value, "[^\n]+") do table.insert(later, id) end
		for _, s in box:WaitForChild("LaterLooks"):GetChildren() do table.insert(later, s) end
	end
	local part = if onRun then 0.5 else 0.75
	local from = fetch(scene, first, function(k) scene:set(0.1 + part * k) end)
	table.move(first, from, #first, 1, missed)
	listed = true
	if onRun and not player:GetAttribute("InLobby") then
		road(scene, 0.6)
	else
		wait(scene, 12, grounded)
	end
end, function()
	-- сцена уже на экране: убираем заставку Roblox и тёмный экран переезда (Iris.carry), под ним такая же снежинка
	ReplicatedFirst:RemoveDefaultLoadingScreen()
	pcall(function()
		local g = TeleportService:GetArrivingTeleportGui()
		if g then g:Destroy() end
	end)
end)
seen() -- и тот, кто зашёл в чужой забег сам, без данных переезда; игрока в лобби сервер не считает
player:SetAttribute("LoaderDone", true)
busy = false
task.spawn(fromLobby) -- группа уехала, пока этот игрок ещё смотрел первый экран

-- что не успели и остальные местности: по нескольку штук, чтобы не мешать игре
task.wait(5)
while not listed do task.wait(0.5) end
for _, list in { missed, later } do
	for i = 1, #list, 4 do
		pcall(ContentProvider.PreloadAsync, ContentProvider, table.move(list, i, math.min(#list, i + 3), 1, {}))
		task.wait(0.4)
	end
end
