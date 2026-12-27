--!strict
-- Список картинок всех моделей для загрузчика (ReplicatedFirst.Loader): сами модели лежат в ServerStorage, игрок их не видит.
-- First — то, что встретится сразу (лобби, старт, сани, предметы, лес), Later — остальные местности: качаются уже во время игры.
local ServerStorage = game:GetService("ServerStorage")
local FIRST = { "LobbyHub", "Lobby", "Base", "Camp", "Sled", "SledRoles", "Items", "Gear", "Supply", "Road", "Nature", "Forest", "Clutter", "Stops", "Obstacles", "Reindeer" }

local seen: {[string]: boolean} = {}
local function collect(root: Instance?, looks: Instance): {string}
	local out: {string} = {}
	if not root then return out end
	local function add(id: string)
		if id ~= "" and not seen[id] then seen[id] = true; table.insert(out, id) end
	end
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") then add(d.TextureID)
		elseif d:IsA("SurfaceAppearance") then
			-- адреса картинок игре прочитать нельзя, поэтому отдаём копию самого объекта
			local c = d:Clone(); c:ClearAllChildren(); c.Parent = looks
		elseif d:IsA("Decal") then add(d.Texture)
		elseif d:IsA("SpecialMesh") then add(d.TextureId) end
	end
	return out
end
local function publish(name: string, list: {string}, parent: Instance)
	local v = Instance.new("StringValue"); v.Name = name; v.Value = table.concat(list, "\n"); v.Parent = parent
end

local models = ServerStorage:WaitForChild("Models")
local box = Instance.new("Folder"); box.Name = "AssetList"
local first: {string} = {}
local a = Instance.new("Folder"); a.Name = "FirstLooks"; a.Parent = box
local b = Instance.new("Folder"); b.Name = "LaterLooks"; b.Parent = box
local early: {[string]: boolean} = {}
for _, name in FIRST do
	early[name] = true
	for _, id in collect(models:FindFirstChild(name), a) do table.insert(first, id) end
end
-- кузова скинов качаем вместе с формой: выставка в мастерской меняет скин каждые 9 секунд, и без этого новый кузов появлялся позже деталей
local shapes: {[string]: boolean} = {}
local sleds = models:FindFirstChild("Sled")
for _, m in (if sleds then sleds:GetChildren() else {}) do
	if not string.find(m.Name, "^Sleigh") or string.find(m.Name, "Bent$") then continue end
	for _, d in m:GetChildren() do
		if d:IsA("MeshPart") and not shapes[d.MeshId] then
			shapes[d.MeshId] = true
			local c = d:Clone(); c.Parent = a
		end
	end
end
publish("First", first, box)
local later: {string} = {}
for _, m in models:GetChildren() do
	if not early[m.Name] then for _, id in collect(m, b) do table.insert(later, id) end end
end
publish("Later", later, box)
box.Parent = game:GetService("ReplicatedStorage")
