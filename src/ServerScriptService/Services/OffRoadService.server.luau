--!strict
-- Свободная езда: с дороги можно съехать, но далеко от неё метель. Каждому игроку ставим атрибуты:
-- RoadDist — расстояние до оси ближайшей дороги, RoadPoint — точка на ней (стрелка «назад», оба nil рядом с дорогой),
-- Storm — сила смертельной метели 0..1 (nil, если её нет). По ним работают OffRoadHUD, WeatherFX, SledAudio и SledController.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Shelter = require(ReplicatedStorage.Shared.Shelter)
local RunState = require(script.Parent.RunState)
local O = Config.OffRoad
local FLAT = Vector3.new(1, 0, 1)
local Notify = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify") :: RemoteEvent
local lost: {[Player]: boolean} = {} -- кому уже сказали, что он далеко от саней
Players.PlayerRemoving:Connect(function(p) lost[p] = nil end)

local function nearestOn(spine: {{pos: Vector3, dist: number}}, pos: Vector3, best: number, point: Vector3?): (number, Vector3?)
	for i = 1, #spine - 1 do
		local a, b = spine[i].pos, spine[i + 1].pos
		local ab = (b - a) * FLAT
		local L2 = ab:Dot(ab)
		local t = if L2 > 0.01 then math.clamp((pos - a):Dot(ab) / L2, 0, 1) else 0
		local d = ((pos - a) * FLAT - ab * t).Magnitude
		if d < best then best, point = d, a:Lerp(b, t) end
	end
	return best, point
end

local function nearestRoad(pos: Vector3): (number, Vector3?)
	local best, point = math.huge, nil :: Vector3?
	for _, sec in RunState.sections do
		best, point = nearestOn(sec.spine, pos, best, point)
		for _, side in sec.sideRoads or {} do best, point = nearestOn(side, pos, best, point) end
	end
	return best, point
end

local function stormAt(d: number): number return math.clamp((d - O.StormAt) / (O.FullAt - O.StormAt), 0, 1) end
-- на дне обрыва тоже метель: оттуда не выбраться, упавший замерзает
local function pitAt(pos: Vector3, road: Vector3?): number
	return if road then math.clamp((road.Y - pos.Y - O.PitAt) / (O.PitFull - O.PitAt), 0, 1) else 0
end

local function clear(p: Player)
	p:SetAttribute("RoadDist", nil); p:SetAttribute("RoadPoint", nil); p:SetAttribute("Storm", nil)
end

-- сани остались в метели, а живых в них нет: возвращаем на дорогу, погибший появится рядом с ними
local function rescueSled()
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not sled or not base then return end
	local d, road = nearestRoad(base.Position)
	if math.max(stormAt(d), pitAt(base.Position, road)) <= 0 then return end
	for _, p in Players:GetPlayers() do
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and hum.SeatPart and hum.SeatPart:IsDescendantOf(sled) then return end
	end
	RunState.ReturnSled:Fire(if RunState.get("Hot") then "The scorching wind took you! The sled is back on the road." else "The blizzard took you! The sled is back on the road.")
end

local DT = 0.25
while true do
	task.wait(DT)
	local state = RunState.get("State")
	local active = state == "Riding" or state == "Camp"
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not active or p:GetAttribute("InScene") or p:GetAttribute("InLobby") or p:GetAttribute("Spectating") and not char then clear(p) continue end
		if not root or not hum or hum.Health <= 0 then continue end -- у погибшего метель видна до возрождения
		local d, point = nearestRoad(root.Position)
		local storm = math.max(stormAt(d), pitAt(root.Position, point))
		-- край земли закрыт горами, и до него не добежать: чем дальше, тем холоднее
		local harsh = 1 + O.Harsh * math.clamp((d - O.FullAt) / 90, 0, 1)
		-- пешком далеко от саней: туда тоже приходит метель, хоть и слабее
		local sled = RunState.sled()
		local base = sled and sled.PrimaryPart
		if sled and base and not hum.SeatPart and not RunState.onTrail(root.Position) then
			local far = (root.Position - base.Position).Magnitude
			local s = math.clamp((far - O.SledAt) / (O.SledFull - O.SledAt), 0, 1) * O.SledMax
			if far > O.SledAt - 90 and s >= storm and not Shelter.roofed(char :: Model, sled) then -- в доме и подземелье пережидают
				if not lost[p] then
					lost[p] = true
					Notify:FireClient(p, if RunState.get("Hot") then "You are far from the sled: scorching wind is coming. Go back!" else "You are far from the sled: a blizzard is coming. Go back!", "warn")
				end
				storm = s; d = far; point = base.Position
			elseif far < O.SledAt - 150 then lost[p] = nil end
		end
		if not point or (d < O.HintAt and storm <= 0) then clear(p) continue end
		p:SetAttribute("RoadDist", math.floor(d + 0.5))
		p:SetAttribute("RoadPoint", point)
		p:SetAttribute("Storm", if storm > 0 then storm else nil)
		if storm <= 0 then continue end
		-- в жаркой местности вместо метели раскалённый ветер: растёт жара
		if RunState.get("Hot") then
			local heat = math.min(Config.Heat.Max, ((p:GetAttribute("Heat") :: number?) or 0) + Config.Heat.Storm * storm * harsh * DT)
			p:SetAttribute("Heat", heat)
			if heat >= Config.Heat.Max then
				hum:TakeDamage(O.Damage * DT)
				if hum.Health <= 0 then
					lost[p] = nil
					Notify:FireAllClients(("☠ %s burned up in the scorching wind"):format(p.DisplayName), "bad")
					task.delay(1, rescueSled)
				end
			end
			continue
		end
		local warmth = math.max(0, ((p:GetAttribute("Warmth") :: number?) or Config.Warmth.Max) - O.Cold * storm * harsh * DT)
		p:SetAttribute("Warmth", warmth)
		if warmth <= 0 then
			hum:TakeDamage(O.Damage * DT)
			if hum.Health <= 0 then
				lost[p] = nil
				Notify:FireAllClients(("☠ %s froze to death in the blizzard"):format(p.DisplayName), "bad")
				task.delay(1, rescueSled)
			end
		end
	end
end
