--!strict
-- Экран загрузки: держит игрока, пока не приехали картинки моделей, земля и его персонаж, иначе первые минуты всё серое.
-- Долго не держит: через SKIP секунд можно пропустить, через MAX уходит сам. Остальные местности качаются потом, понемногу.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SKIP, MAX = 8, 45
local TIPS = {
	"Hold parts with LMB and put them on the sled the same way",
	"Going off the road? The blizzard gets you far from the sled",
	"Birds fly towards the nearest crate or sled part",
	"Feed a reindeer and it will help to pull the sled",
	"Lightning strikes the glowing circles. Keep moving",
	"A canopy keeps the wind noise out",
	"Unhitch the trailer with T before a narrow bridge",
	"Dynamite opens what an axe can't",
}

ReplicatedFirst:RemoveDefaultLoadingScreen()
local player = Players.LocalPlayer or Players:GetPropertyChangedSignal("LocalPlayer"):Wait() and Players.LocalPlayer
local started = os.clock()

local gui = Instance.new("ScreenGui"); gui.Name = "Loader"; gui.IgnoreGuiInset = true; gui.DisplayOrder = 10000; gui.ResetOnSpawn = false
gui:SetAttribute("NoSkin", true)
local back = Instance.new("Frame"); back.Size = UDim2.fromScale(1, 1); back.BackgroundColor3 = Color3.fromRGB(9, 12, 20); back.BorderSizePixel = 0; back.Active = true; back.Parent = gui -- цвет как у Iris
local snow = Instance.new("Frame"); snow.Size = UDim2.fromScale(1, 1); snow.BackgroundTransparency = 1; snow.Parent = back
local function text(value: string, size: number, y: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5); t.Position = UDim2.new(0.5, 0, 0.5, y); t.Size = UDim2.new(1, -40, 0, size * 2.4)
	t.Font = Enum.Font.FredokaOne; t.TextSize = size; t.TextColor3 = color; t.Text = value; t.TextWrapped = true; t.Parent = back
	return t
end
local title = text("Sled to the North Pole", 34, -46, Color3.new(1, 1, 1))
local tip = text(TIPS[math.random(#TIPS)], 17, 44, Color3.fromRGB(170, 190, 214))
local count = text("", 14, 18, Color3.fromRGB(120, 142, 170))
local line = Instance.new("Frame"); line.AnchorPoint = Vector2.new(0.5, 0.5); line.Position = UDim2.fromScale(0.5, 0.5); line.Size = UDim2.new(0, 320, 0, 4)
line.BackgroundColor3 = Color3.fromRGB(44, 56, 76); line.BorderSizePixel = 0; line.Parent = back
local fill = Instance.new("Frame"); fill.Size = UDim2.fromScale(0, 1); fill.BackgroundColor3 = Color3.fromRGB(150, 205, 255); fill.BorderSizePixel = 0; fill.Parent = line
for _, f in { line, fill } do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f end
local skip = Instance.new("TextButton"); skip.AnchorPoint = Vector2.new(1, 1); skip.Position = UDim2.new(1, -24, 1, -24); skip.Size = UDim2.fromOffset(110, 44)
skip.BackgroundColor3 = Color3.fromRGB(40, 50, 68); skip.BackgroundTransparency = 1; skip.BorderSizePixel = 0; skip.Font = Enum.Font.FredokaOne; skip.TextSize = 20; skip.TextColor3 = Color3.new(1, 1, 1); skip.Text = "Skip"; skip.Visible = false; skip.Parent = back
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = skip end
gui.Parent = (player :: Player):WaitForChild("PlayerGui")
-- приехали с тёмным экраном (Iris.carry): под ним уже этот, такой же
pcall(function()
	local g = game:GetService("TeleportService"):GetArrivingTeleportGui()
	if g then g:Destroy() end
end)

-- снежинки: просто медленно падают
local flakes: {{f: Frame, x: number, y: number, v: number, w: number}} = {}
for i = 1, 42 do
	local s = math.random(2, 5)
	local f = Instance.new("Frame"); f.Size = UDim2.fromOffset(s, s); f.BackgroundColor3 = Color3.new(1, 1, 1); f.BackgroundTransparency = 0.35 + math.random() * 0.45; f.BorderSizePixel = 0
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
	f.Parent = snow
	flakes[i] = { f = f, x = math.random(), y = math.random(), v = 0.03 + s * 0.012, w = math.random() * 6.28 }
end

local done, goal, shown, skipped = false, 0, 0, false
skip.Activated:Connect(function() skipped = true end)
local tipAt = os.clock() + 5
local frame = RunService.RenderStepped:Connect(function(dt)
	for _, q in flakes do
		q.y += q.v * dt; q.w += dt
		if q.y > 1.02 then q.y = -0.02; q.x = math.random() end
		q.f.Position = UDim2.fromScale(q.x + math.sin(q.w) * 0.008, q.y)
	end
	shown += (goal - shown) * (1 - math.exp(-dt * 5))
	fill.Size = UDim2.fromScale(math.clamp(shown, 0, 1), 1)
	count.Text = ("%d%%"):format(math.floor(math.clamp(shown, 0, 1) * 100 + 0.5))
	if os.clock() > tipAt then tipAt = os.clock() + 5; tip.Text = TIPS[math.random(#TIPS)] end
	skip.Visible = os.clock() - started > SKIP
end)

-- качает список и считает, сколько приехало
local function fetch(list: {any}, step: (number) -> ())
	local ready = 0
	for i = 1, #list, 12 do
		if done then return end
		local part = table.move(list, i, math.min(#list, i + 11), 1, {})
		pcall(ContentProvider.PreloadAsync, ContentProvider, part, function() ready += 1; step(ready / #list) end)
	end
end
local later: {any} = {}
local loaded = false
task.spawn(function()
	if not game:IsLoaded() then game.Loaded:Wait() end
	goal = math.max(goal, 0.1)
	local box = ReplicatedStorage:WaitForChild("AssetList", 20)
	local first: {any} = {}
	for _, m in game:GetService("MaterialService"):GetChildren() do table.insert(first, m) end
	if box then
		for id in string.gmatch((box:WaitForChild("First") :: StringValue).Value, "[^\n]+") do table.insert(first, id) end
		for _, s in box:WaitForChild("FirstLooks"):GetChildren() do table.insert(first, s) end
		for id in string.gmatch((box:WaitForChild("Later") :: StringValue).Value, "[^\n]+") do table.insert(later, id) end
		for _, s in box:WaitForChild("LaterLooks"):GetChildren() do table.insert(later, s) end
	end
	fetch(first, function(k) goal = math.max(goal, 0.1 + 0.75 * k) end)
	-- персонаж стоит на земле, а не висит в пустоте
	local t0 = os.clock()
	while os.clock() - t0 < 12 do
		local char = (player :: Player).Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (player :: Player):GetAttribute("DataLoaded") ~= nil then
			local rp = RaycastParams.new(); rp.FilterDescendantsInstances = { char :: Instance }
			if workspace:Raycast(root.Position, Vector3.yAxis * -40, rp) then break end
		end
		task.wait(0.2)
	end
	goal = 1
	task.wait(0.6)
	loaded = true
end)
while not loaded and not skipped and os.clock() - started < MAX do task.wait(0.1) end
done = true
frame:Disconnect()
local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad)
back.Active = false
for _, d in back:GetDescendants() do
	if d:IsA("TextLabel") or d:IsA("TextButton") then TweenService:Create(d, info, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
	elseif d:IsA("Frame") then TweenService:Create(d, info, { BackgroundTransparency = 1 }):Play() end
end
task.wait(0.25)
-- темнота расходится от середины к углам
do
	local ring = Instance.new("Frame"); ring.AnchorPoint = Vector2.new(0.5, 0.5); ring.Position = UDim2.fromScale(0.5, 0.5); ring.BackgroundTransparency = 1; ring.Size = UDim2.fromOffset(2, 2)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = ring
	local s = Instance.new("UIStroke"); s.Color = back.BackgroundColor3; s.Parent = ring
	local reach = workspace.CurrentCamera.ViewportSize.Magnitude / 2
	s.Thickness = reach * 1.15
	ring.Parent = gui
	back.Visible = false
	local t0 = os.clock()
	while os.clock() - t0 < 0.8 do
		local e = ((os.clock() - t0) / 0.8) ^ 2
		ring.Size = UDim2.fromOffset(2 + e * reach * 2.1, 2 + e * reach * 2.1)
		RunService.RenderStepped:Wait()
	end
end
gui:Destroy()
;(player :: Player):SetAttribute("LoaderDone", true)

-- остальные местности: по нескольку штук, чтобы не мешать игре
task.wait(5)
for i = 1, #later, 4 do
	pcall(ContentProvider.PreloadAsync, ContentProvider, table.move(later, i, math.min(#later, i + 3), 1, {}))
	task.wait(0.4)
end
