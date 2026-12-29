--!strict
-- Ящики в лагерях и у дороги: металлолом.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Aim = require(ReplicatedStorage.Shared.Aim)
local RunState = require(script.Parent.RunState)
local L = Config.Loot
local Remotes = ReplicatedStorage.Remotes
local Dress = require(game:GetService("ServerStorage").Dress)

local rng = Random.new()

-- вид ящика: модель закрытого или открытого ящика внутри детали-ящика (без модели ящик просто бледнеет)
local function setLook(crate: BasePart, opened: boolean)
	if crate:GetAttribute("NoLook") then return end -- ящик нарисован моделью места (груз с парашютом)
	local kind = (crate:GetAttribute("Look") :: string?) or "LootCrate" -- CandyChest — пряничный сундук
	local want = if opened then kind .. "Open" else kind
	local look = crate:FindFirstChild(kind) or crate:FindFirstChild(kind .. "Open")
	if not look or not look:IsA("Model") then crate.Transparency = if opened then 0.55 else 0 return end
	if look.Name == want then return end
	local cf, scale = look:GetPivot(), look:GetScale()
	if Dress.put(want, cf, crate, scale) then look:Destroy() end
end

-- ящики
local function setupCrate(crate: Instance)
	if not crate:IsA("BasePart") then return end
	local prompt = crate:FindFirstChild("OpenPrompt") :: ProximityPrompt?
	if not prompt then
		local np = Instance.new("ProximityPrompt")
		np.Name = "OpenPrompt"; np.ActionText = "Open"; np.ObjectText = if crate:GetAttribute("Look") == "CandyChest" then "Gingerbread Chest" else "Crate"
		np.HoldDuration = 1; np.MaxActivationDistance = math.max(10, crate.Size.X / 2 + 7); np.RequiresLineOfSight = false
		np.Parent = crate
		prompt = np
		-- меток над ящиком нет: просто ящик
		np.Triggered:Connect(function(player)
			if crate:GetAttribute("Opened") then return end
			if not crate:GetAttribute("NoLook") and not Aim.clear(player.Character, crate) then return end -- не сквозь стену
			local locked = crate:GetAttribute("Locked") -- почему заперт (метеостанция)
			if locked then Remotes.Notify:FireClient(player, locked, "warn") return end
			crate:SetAttribute("Opened", true)
			np.Enabled = false
			setLook(crate :: BasePart, true)
			-- у больших ящиков своя добыча (атрибуты ставит PlaceGen)
			local scrap = rng:NextInteger((crate:GetAttribute("ScrapMin") :: number?) or L.CrateScrap[1], (crate:GetAttribute("ScrapMax") :: number?) or L.CrateScrap[2])
			local scav = player:GetAttribute("Class") == "Scavenger"
			if scav then scrap = math.floor(scrap * Config.ClassBonus.ScavengerScrap + 0.5) end
			-- под северным сиянием в ящиках лома больше
			local mul = ((RunState.get("LootMul") :: number?) or 1) * RunState.mul("Loot")
			-- и чем дальше от старта, тем больше
			mul *= 1 + L.FarMul * math.clamp(((RunState.get("Distance") :: number?) or 0) / Config.Track.FinishDistance, 0, 1)
			scrap = math.floor(scrap * mul + 0.5)
			RunState.addScrap(scrap)
			local text = ("+%d ⚙ scrap%s"):format(scrap, if scav then " (Scavenger)" else "")
			Remotes.Notify:FireAllClients(player.DisplayName .. ": " .. text, "good")
			RunState.CrateOpened:Fire(player, crate)
		end)
	end
end

local function resetCrates()
	for _, crate in CollectionService:GetTagged("LootCrate") do
		if crate:IsA("BasePart") then
			setupCrate(crate)
			crate:SetAttribute("Opened", false)
			setLook(crate, false)
			local pr = crate:FindFirstChild("OpenPrompt") :: ProximityPrompt?
			if pr then pr.Enabled = true end
		end
	end
end

CollectionService:GetInstanceAddedSignal("LootCrate"):Connect(setupCrate)
RunState.RunReset.Event:Connect(resetCrates)
resetCrates()
