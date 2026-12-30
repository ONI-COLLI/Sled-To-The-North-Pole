--!strict
-- Укрытие от ивентов: дом, подземелье, пещера, тоннель, навес или тент саней.
-- roofed — есть ли крыша над персонажем (одно правило для сервера и клиента).
-- felt — какая доля ивента видна и слышна этому игроку: 1 на улице, least под крышей (только клиент).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shelter = {}
Shelter.tent = false -- укрыт только тентом саней: волну мороза (DeepFreeze) он не держит
local UP, NEED = 32, 4 -- высота проверки; крыша — это когда закрыты почти все лучи, а не одна балка или край скалы
local CHECK, FADE = 0.2, 0.6 -- раз в столько секунд проверяем; за столько ивент стихает
local RAYS = { Vector3.new(0, 1, 0), Vector3.new(0.35, 1, 0), Vector3.new(-0.35, 1, 0), Vector3.new(0, 1, 0.35), Vector3.new(0, 1, -0.35) }

-- хвоя, частицы и украшения без столкновений — не крыша
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

function Shelter.roofed(char: Model, sled: Instance?): boolean
	local head = char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return false end
	local skip: {Instance} = { char }
	if sled then table.insert(skip, sled) end
	params.FilterDescendantsInstances = skip
	local hits = 0
	for _, ray in RAYS do
		if workspace:Raycast(head.Position, ray * UP, params) then hits += 1 end
	end
	return hits >= NEED
end

-- тент саней без столкновений, луч его не видит: укрыты все, кто сидит в санях или стоит под ним
local function underCanopy(char: Model, sled: Model): boolean
	if not sled:GetAttribute("BlizzardColdMul") then return false end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart and hum.SeatPart:IsDescendantOf(sled) then return true end
	local top, head = sled:FindFirstChild("Part_Top"), char:FindFirstChild("Head")
	if not top or not top:IsA("Model") or not head or not head:IsA("BasePart") then return false end
	local cf, size = top:GetBoundingBox()
	local p = cf:PointToObjectSpace(head.Position)
	return math.abs(p.X) < size.X / 2 and math.abs(p.Z) < size.Z / 2 and p.Y < size.Y / 2 and p.Y > -10
end

local cover = 0 -- 0 — под открытым небом, 1 — под крышей; меняется плавно
function Shelter.felt(least: number): number
	return 1 - (1 - least) * cover * cover * (3 - 2 * cover)
end

if RunService:IsClient() then
	local player = Players.LocalPlayer
	local goal, clock, was = 0, 0, false
	local function check(): boolean
		Shelter.tent = false
		-- выбыл и смотрит за другом (Spectate): крыша — та, под которой друг
		local id = player:GetAttribute("Watching")
		local friend = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
		local char = player.Character or (friend and friend.Character)
		if not char then return false end
		local sled = workspace:FindFirstChild("Sled")
		-- от смертельной метели вдали от дороги (Storm) не спасает ничто (OffRoadService): игрок должен её видеть
		if player:GetAttribute("Storm") then return false end
		if Shelter.roofed(char, sled) then return true end
		Shelter.tent = sled ~= nil and sled:IsA("Model") and underCanopy(char, sled)
		return Shelter.tent
	end
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if clock >= CHECK then
			clock = 0
			-- меняем только после двух одинаковых проверок: под аркой на ходу метель иначе мигала бы
			local now = check()
			if now == was then goal = if now then 1 else 0 end
			was = now
		end
		if cover < goal then cover = math.min(goal, cover + dt / FADE) elseif cover > goal then cover = math.max(goal, cover - dt / FADE) end
	end)
end

return Shelter
