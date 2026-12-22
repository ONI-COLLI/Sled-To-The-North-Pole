--!strict
-- Шаги по поверхности: снег хрустит, лёд стучит, доски саней и лагеря глухо гудят, камень и металл — свои.
-- Слышны шаги всех игроков рядом (AudioEmitter на корне персонажа). Стандартный звук бега Roblox выключен.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local M = Enum.Material
-- файлы записаны с разной громкостью (замер AudioAnalyzer), поэтому vol свой у каждого: на слух все поверхности ровные и тихие
local SETS: {[string]: {{ id: string, vol: number }}} = {
	Snow  = { { id = "rbxassetid://96692894596329", vol = 0.1 }, { id = "rbxassetid://104023118530628", vol = 0.11 }, { id = "rbxassetid://75297687214064", vol = 0.12 }, { id = "rbxassetid://123155171379155", vol = 0.07 } },
	Ice   = { { id = "rbxassetid://109539706772312", vol = 0.06 } },
	Wood  = { { id = "rbxassetid://111727675061014", vol = 1.3 } },
	Stone = { { id = "rbxassetid://107199811484184", vol = 0.03 } },
	Metal = { { id = "rbxassetid://89370658606132", vol = 0.35 } },
	Gravel = { { id = "rbxassetid://97191716418261", vol = 0.055 } },
}
local LAND_VOL = 0.15 -- стандартный звук приземления (у Roblox 0.65)
local KIND: {[Enum.Material]: string} = {
	[M.Snow] = "Snow", [M.Fabric] = "Snow", [M.Sand] = "Snow",
	[M.Ice] = "Ice", [M.Glacier] = "Ice", [M.Glass] = "Ice",
	[M.Wood] = "Wood", [M.WoodPlanks] = "Wood",
	[M.Rock] = "Stone", [M.Slate] = "Stone", [M.Basalt] = "Stone", [M.Concrete] = "Stone", [M.Cobblestone] = "Stone",
	[M.Brick] = "Stone", [M.Granite] = "Stone", [M.Pavement] = "Stone", [M.Limestone] = "Stone", [M.Marble] = "Stone", [M.Sandstone] = "Stone",
	[M.Metal] = "Metal", [M.DiamondPlate] = "Metal", [M.CorrodedMetal] = "Metal", [M.Foil] = "Metal",
	[M.Ground] = "Gravel", [M.Mud] = "Gravel", [M.Grass] = "Gravel", [M.LeafyGrass] = "Gravel", [M.Asphalt] = "Gravel", [M.Rubber] = "Gravel",
}

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

-- на чём стоит персонаж. Пластик — чаще всего невидимая коробка столкновений: на санях это доски, вокруг — снег
local function surface(root: BasePart, char: Model): string?
	ray.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -5, 0), ray)
	if not hit then return nil end
	local kind = KIND[hit.Material]
	if kind then return kind end
	local sled = workspace:FindFirstChild("Sled")
	if sled and hit.Instance:IsDescendantOf(sled) then return "Wood" end
	return "Snow"
end

type Walker = { emitter: AudioEmitter, players: {[string]: {AudioPlayer}}, next: number, foot: number }
local walkers: {[Model]: Walker} = {}

local function setup(char: Model): Walker?
	local root = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not root then return nil end
	-- стандартный одинаковый «топ-топ» Roblox убираем: шаги теперь свои
	local run = root:WaitForChild("Running", 3)
	if run and run:IsA("Sound") then run.Volume = 0 end
	local land = root:WaitForChild("Landing", 3)
	if land and land:IsA("Sound") then land.Volume = LAND_VOL end
	local e = Instance.new("AudioEmitter"); e.Name = "Footsteps"; e.Parent = root
	local w: Walker = { emitter = e, players = {}, next = 0, foot = 0 }
	for kind, set in SETS do
		local list = {}
		for i, step in set do
			local a = Instance.new("AudioPlayer"); a.Name = kind .. i; a.Asset = step.id; a.Volume = step.vol; a.Parent = e
			local wire = Instance.new("Wire"); wire.SourceInstance = a; wire.TargetInstance = e; wire.Parent = a
			table.insert(list, a)
		end
		w.players[kind] = list
	end
	walkers[char] = w
	char.AncestryChanged:Connect(function() if not char.Parent then walkers[char] = nil end end)
	return w
end

local function watch(p: Player)
	p.CharacterAdded:Connect(function(c) task.spawn(setup, c) end)
	if p.Character then task.spawn(setup, p.Character) end
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do watch(p) end

local rng = Random.new()
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local cam = workspace.CurrentCamera
	for char, w in walkers do
		if now < w.next then continue end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hum or not root or hum.Health <= 0 or hum.SeatPart or char:GetAttribute("Ragdolled") then w.next = now + 0.2 continue end
		-- далёкие шаги не считаем
		if cam and (cam.CFrame.Position - root.Position).Magnitude > 90 then w.next = now + 0.5 continue end
		local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local speed = v.Magnitude
		local st = hum:GetState()
		if speed < 2 or st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping or st == Enum.HumanoidStateType.Swimming then
			w.next = now + 0.08
			continue
		end
		local kind = surface(root, char)
		if not kind then w.next = now + 0.08 continue end
		-- шаг на каждые ~3,6 studs: бегом чаще
		w.next = now + math.clamp(3.6 / speed, 0.22, 0.6)
		local list = w.players[kind]
		w.foot += 1
		local i = (w.foot % #list) + 1
		local a = list[i]
		a.PlaybackSpeed = rng:NextNumber(0.9, 1.1)
		a.Volume = SETS[kind][i].vol * math.clamp(speed / 16, 0.7, 1.1)
		a.TimePosition = 0
		a:Play()
	end
end)
