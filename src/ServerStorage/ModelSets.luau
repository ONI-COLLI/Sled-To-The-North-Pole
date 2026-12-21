--!strict
-- Запасной путь для наборов моделей: если папки ServerStorage.Models.<Набор> нет (её дважды удаляли в Studio),
-- сервер при запуске загружает набор из ассета на аккаунте владельца и раскладывает его так же, как импорт.
-- Меши в ассете названы Модель_Роль_x_y_z[_HEX_Мат] (blender/export_packed.py); координаты — в осях Blender.
local InsertService = game:GetService("InsertService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ModelSets = {}

local NOCOL = { Rope = true, Window = true, BulbRed = true, Coal = true, Iron = true, Steel = true, Soup = true, Straw = true }
local BIG = { SledHangar = true, ExpeditionTent = true, RadioShack = true, Outhouse = true, DogKennel = true, Woodshed = true, FuelDepot = true }
local LABEL = { CanStew = 111602566920387, CanFish = 77159897844482, CanPeas = 83766380573760, CanPeach = 136290291509376 }

type Set = { Name: string, Asset: number, Count: number, Rule: (model: string, role: string, p: MeshPart) -> () }
ModelSets.Sets = {
	{ Name = "Base", Asset = 93334489969770, Count = 9, Rule = function(model, role, p)
		p.CanCollide = not NOCOL[role]
		if BIG[model] and p.CanCollide and math.max(p.Size.X, p.Size.Y, p.Size.Z) > 5 then
			p.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
		end
	end },
	{ Name = "Supply", Asset = 121746922104956, Count = 16, Rule = function(model, role, p)
		p.CanCollide = false
		local tex = LABEL[model]
		-- этикетка банки (в ассете LabelStew, LabelFish…): картинка, белый цвет, имя Label
		if string.sub(role, 1, 5) == "Label" and tex then
			p.TextureID = "rbxassetid://" .. tex; p.Color = Color3.new(1, 1, 1); p.Material = Enum.Material.SmoothPlastic
			p.Name = "Label"
		end
	end },
} :: {Set}

local function dec(s: string): number
	local neg = string.sub(s, 1, 1) == "n"
	local v = (tonumber(if neg then string.sub(s, 2) else s) or 0) / 1000
	return if neg then -v else v
end

local function unpack(src: Instance, set: Set): Folder?
	type Q = { p: MeshPart, model: string, role: string, enc: Vector3, hex: string?, mat: string? }
	local parts: {Q} = {}
	for _, d in src:GetDescendants() do
		if d:IsA("MeshPart") then
			local t = string.split(d.Name, "_")
			if #t >= 5 then
				table.insert(parts, { p = d, model = t[1], role = t[2], enc = Vector3.new(-dec(t[3]), dec(t[5]), dec(t[4])), hex = t[6], mat = t[7] })
			end
		end
	end
	if #parts < 2 then return nil end
	-- поворот импорта: по двум самым далёким деталям
	local a, b, best = parts[1], parts[1], 0
	for _, q in parts do
		local d = (q.enc - a.enc).Magnitude
		if d > best then best = d; b = q end
	end
	local da, de = b.p.Position - a.p.Position, b.enc - a.enc
	local inv = CFrame.Angles(0, math.atan2(-da.Z, da.X) - math.atan2(-de.Z, de.X), 0):Inverse()
	local folder = Instance.new("Folder"); folder.Name = set.Name
	local models: {[string]: Model} = {}
	for _, q in parts do
		local m = models[q.model]
		if not m then
			m = Instance.new("Model"); m.Name = q.model; m.WorldPivot = CFrame.new(); m.Parent = folder
			models[q.model] = m
		end
		local p = q.p
		local rot = inv * p.CFrame.Rotation
		p.Parent = m; p.CFrame = CFrame.new(q.enc) * rot; p.Name = q.role
		p.Anchored = true; p.CanTouch = false
		if q.hex then pcall(function() p.Color = Color3.fromHex(q.hex :: string) end) end
		if q.mat then pcall(function() p.Material = (Enum.Material :: any)[if q.mat == "SP" then "SmoothPlastic" else q.mat] end) end
		set.Rule(q.model, q.role, p)
	end
	return folder
end

-- достроить недостающие наборы; вызывать на сервере до того, как берут модели
local done = false
function ModelSets.ensure()
	if done or not RunService:IsServer() or not RunService:IsRunning() then return end
	done = true
	local root = ServerStorage:FindFirstChild("Models")
	if not root then return end
	for _, set in ModelSets.Sets do
		local f = root:FindFirstChild(set.Name)
		if f and #f:GetChildren() >= set.Count then continue end
		local ok, asset = pcall(function() return InsertService:LoadAsset(set.Asset) end)
		if not ok or not asset then
			warn(("[ModelSets] %s: no folder and asset %d did not load: %s"):format(set.Name, set.Asset, tostring(asset)))
			continue
		end
		local folder = unpack(asset, set)
		asset:Destroy()
		if folder then
			if f then f:Destroy() end
			folder.Parent = root
			warn(("[ModelSets] Models.%s was missing: loaded %d models from asset %d"):format(set.Name, #folder:GetChildren(), set.Asset))
		end
	end
end

return ModelSets
