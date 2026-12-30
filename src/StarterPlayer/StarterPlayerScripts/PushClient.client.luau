--!strict
-- Толкнуть сани руками (как в Long Drive): навёл прицел на сани вблизи, зажал ПКМ (на геймпаде L2) и идёшь.
-- Сервер (PushService) толкает сани в точке под прицелом туда, куда идёт игрок; руки ложатся на эту точку (Hands).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PushSled") :: RemoteEvent
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
local REACH = 7

-- действие PushSled: по образцу броска, клавиши — правая кнопка мыши и L2
local action = (ctx:FindFirstChild("PushSled") or ctx:WaitForChild("DropItem"):Clone()) :: InputAction
if not action.Parent then
	action.Name = "PushSled"
	;(action:FindFirstChild("KeyboardBinding") :: InputBinding).KeyCode = Enum.KeyCode.MouseRightButton
	;(action:FindFirstChild("GamepadBinding") :: InputBinding).KeyCode = Enum.KeyCode.ButtonL2
	action.Parent = ctx
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local active = false

-- прицеп лучи не видят (груз ищет место по его полу): берём ближайшую к игроку точку его короба, если он перед игроком
local function trailerAt(sled: Model, root: BasePart): Vector3?
	local m = sled:FindFirstChild("Part_Hitch")
	local tb = m and m:FindFirstChild("TrailerBody")
	if not tb or not tb:IsA("BasePart") then return nil end
	local h = tb.Size / 2
	local lp = tb.CFrame:PointToObjectSpace(root.Position)
	local at = tb.CFrame * Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y - 0.5, -h.Y, h.Y + 0.8), math.clamp(lp.Z, -h.Z, h.Z))
	local to = (at - root.Position) * Vector3.new(1, 0, 1)
	if to.Magnitude > 4 or math.abs(at.Y - root.Position.Y) > 5 then return nil end
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if to.Magnitude > 0.3 and look.Magnitude > 0.05 and to.Unit:Dot(look.Unit) < 0.3 then return nil end
	return at
end
-- какие сани, в какой точке и за прицеп ли можно толкнуть прямо сейчас
local function find(): (Model?, Vector3?, boolean?)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.SeatPart or player:GetAttribute("MenuOpen") then return nil end
	if player:GetAttribute("HoldingGun") then return nil end -- с оружием ПКМ — прицел
	local sleds = CollectionService:GetTagged("Sled")
	local list = {}
	for _, s in sleds do if s:IsDescendantOf(workspace) then table.insert(list, s) end end
	if #list == 0 then return nil end
	params.FilterDescendantsInstances = list
	local ray = camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
	-- от третьего лица камера позади: луч длиннее на её отъезд
	local back = (camera.CFrame.Position - root.Position).Magnitude
	local hit: RaycastResult? = workspace:Raycast(ray.Origin, ray.Direction * (14 + back), params)
	if not hit or (hit.Position - root.Position).Magnitude > REACH then
		-- прицел прошёл мимо или попал в дальний край: толкаем то, что прямо перед игроком
		hit = nil
		local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		for _, dir in { look, root.CFrame.LookVector * Vector3.new(1, 0, 1) } do
			if dir.Magnitude < 0.05 then continue end
			for _, y in { 0, -1.2 } do
				-- начинаем за спиной: стоя вплотную, иначе стартуем уже внутри борта
				hit = workspace:Spherecast(root.Position + Vector3.yAxis * y - dir.Unit * 2, 0.8, dir.Unit * (REACH + 1), params)
				if hit then break end
			end
			if hit then break end
		end
	end
	-- стоят у прицепа, а сани не под руками — толкаем прицеп
	local onIt = hit ~= nil and hit.Instance:FindFirstAncestor("Part_Hitch") ~= nil
	local reach = if hit and not onIt then ((hit.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude else math.huge
	for _, s in list do
		local at = trailerAt(s, root)
		if at and ((at - root.Position) * Vector3.new(1, 0, 1)).Magnitude < reach then return s, at, true end
	end
	if not hit then return nil end
	local sled = hit.Instance:FindFirstAncestorOfClass("Model")
	while sled and not CollectionService:HasTag(sled, "Sled") do sled = sled:FindFirstAncestorOfClass("Model") end
	return sled, hit.Position, onIt
end
-- прицеп низкий: без упора толкающий заходил на него ногами. Стенка есть только у самого игрока и только пока он толкает
local wall: Part? = nil
local wallAt = CFrame.identity
local wallOn: BasePart? = nil
local function dropWall()
	if wall then wall:Destroy() end
	wall = nil; wallOn = nil
end
local function putWall(tb: BasePart, at: Vector3)
	dropWall()
	local lp, h = tb.CFrame:PointToObjectSpace(at), tb.Size / 2
	local side = math.abs(lp.X) - h.X > math.abs(lp.Z) - h.Z -- стоит сбоку, а не сзади
	local w = Instance.new("Part"); w.Name = "PushStop"; w.Anchored = true; w.Transparency = 1; w.CastShadow = false; w.CanQuery = false; w.CanTouch = false
	w.Size = if side then Vector3.new(0.6, 6, tb.Size.Z) else Vector3.new(tb.Size.X, 6, 0.6)
	wallAt = CFrame.new(if side then math.sign(lp.X) * (h.X - 0.3) else 0, 3 - h.Y, if side then 0 else math.sign(lp.Z) * (h.Z - 0.3))
	w.CFrame = tb.CFrame * wallAt
	w.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
	w.Parent = workspace
	wall = w; wallOn = tb
end
local function start()
	local sled, at, onTrailer = find()
	if not sled or not at or not player.Character or player.Character:GetAttribute("Frozen") then return end
	active = true
	local tb = if onTrailer then sled:FindFirstChild("TrailerBody", true) else nil
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if tb and tb:IsA("BasePart") and root then putWall(tb, root.Position) end
	remote:FireServer("start", sled, at, onTrailer)
end
local function stop()
	if not active then return end
	active = false
	dropWall()
	remote:FireServer("stop")
end
action.Pressed:Connect(start)
action.Released:Connect(stop)
-- для кнопки PUSH на телефоне (TouchButtons): закреплённые сани не толкнуть
task.spawn(function()
	while true do
		task.wait(0.2)
		local can = false
		if game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch then
			local sled = find()
			can = sled ~= nil and sled.PrimaryPart ~= nil and not sled.PrimaryPart.Anchored
		end
		player:SetAttribute("CanPush", can or nil)
	end
end)
-- сел в сани или упал — отпускаем
RunService.Heartbeat:Connect(function()
	if not active then return end
	if wall and wallOn then wall.CFrame = wallOn.CFrame * wallAt end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.SeatPart or (char :: Model):GetAttribute("Ragdolled") or (char :: Model):GetAttribute("Frozen") then stop() end
end)
