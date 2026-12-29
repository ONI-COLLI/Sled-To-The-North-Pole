--!strict
-- Деталь саней в руках: приварена к телу (HoldWeld), здесь решаем, где она относительно тела. Длинную (лыжа, полоз)
-- ведёт Shared/Drag, его зовёт Hands: дальний конец волочится по снегу.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Grip = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Grip"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- вещь в руках и в полёте упирается в сани только у того, кто её держит (атрибут SolidFor): для остальных и для сервера
-- она в группе Held и саней не касается, поэтому столкнуть их ею нельзя (группы — PropService)
local solid: {[BasePart]: boolean} = {}
local function solidOf(m: Instance)
	if not m:IsA("Model") or m:GetAttribute("SolidFor") ~= player.UserId then return end
	-- брошенный предмет сквозь видимые детали саней падает на сиденья и пол (Thrown), в руках упирается и в них (Carried)
	local w = m.PrimaryPart and m.PrimaryPart:FindFirstChild("HoldWeld")
	-- отпустили у себя, а сервер ещё не ответил: уже летит. Иначе она отскакивала от видимых деталей саней
	local flown = m:GetAttribute("ItemId") ~= nil and (not w or (w:IsA("Weld") and not w.Enabled))
	local want = if flown or (m:GetAttribute("Thrown") and not m:GetAttribute("Holder")) then "Thrown" else "Carried"
	for _, d in m:GetDescendants() do
		if not d:IsA("BasePart") or d.CollisionGroup == want then continue end
		if d.CollisionGroup == "Held" or d.CollisionGroup == "Carried" or d.CollisionGroup == "Thrown" then
			d.CollisionGroup = want; solid[d] = true
		end
	end
end
RunService.Heartbeat:Connect(function()
	local char = player.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart :: any
		-- Occupant: после аварии Humanoid иногда «сидит» на пустом месте, тогда тело должно остаться твёрдым
		local riding = seat ~= nil and seat.Occupant == hum and seat:FindFirstAncestor("Sled") ~= nil
		local own = if riding then "Rider" else "Walker"
		for _, m in char:GetChildren() do
			-- своё тело упирается в сани тоже только у себя (группа Walker, см. PropService); сидя — ни во что (Rider)
			if m:IsA("BasePart") then
				local g = m.CollisionGroup
				if g ~= own and (g == "Characters" or g == "Walker" or g == "Rider") then m.CollisionGroup = own end
			else solidOf(m) end
		end
	end
	for _, m in CollectionService:GetTagged("Prop") do solidOf(m) end
	for d in solid do
		local m = d:FindFirstAncestorOfClass("Model")
		if not m or m:GetAttribute("SolidFor") == player.UserId then
			if not m then solid[d] = nil end
			continue
		end
		solid[d] = nil
		if m:GetAttribute("SolidFor") and (d.CollisionGroup == "Carried" or d.CollisionGroup == "Thrown") then d.CollisionGroup = "Held" end -- теперь её держит другой
	end
end)

local had = false
RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local short = false
	if char and root then
		local look = camera.CFrame.LookVector
		for _, m in char:GetChildren() do
			if not m:IsA("Model") or not (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then continue end
			local prim = m.PrimaryPart
			local weld = prim and prim:FindFirstChild("HoldWeld") :: Weld?
			local box, size = m:GetAttribute("HoldBox") :: CFrame?, m:GetAttribute("HoldSize") :: Vector3?
			if weld and weld.Enabled and m:GetAttribute("CarryLong") then short = true continue end
			if weld and weld.Enabled and box and size then
				local at = Grip.front(size) + Vector3.yAxis * math.clamp(look.Y, -0.5, 0.6) * 0.5
				local first = player:GetAttribute("FirstPerson") ~= false
				local target = Grip.clear(root, char, m, if first then Grip.view(camera.CFrame, size) else root.CFrame * CFrame.new(at), size, dt,
					size.Z / 2 + (if first then 1 else 0.7)) -- ближний край всегда перед грудью: большой мотор у саней оказывался вокруг игрока, а руки — за спиной
				Grip.mine = root.CFrame:ToObjectSpace(target)
				short = true
			end
		end
	end
	if had and not short then Grip.mine = nil end
	had = short
end)
