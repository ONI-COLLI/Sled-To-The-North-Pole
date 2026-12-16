--!strict
-- Отвал: какой завал сани снесут в ближайшую четверть секунды.
-- Сервер (PropService) ломает завал и даёт награду, клиент водителя (SledController) сразу
-- убирает столкновение: физику саней считает он, а удаление с сервера доходит с опозданием.
local CollectionService = game:GetService("CollectionService")
local L = require(script.Parent.Config).PartsLoot

local Plow = {}

function Plow.target(sled: Model): Model?
	local base = sled.PrimaryPart
	if not base or base.Anchored or not sled:GetAttribute("PlowDamageMul") or sled:GetAttribute("Broken") then return nil end
	local v = base.AssemblyLinearVelocity
	if v:Dot(base.CFrame.LookVector) < L.PlowMinSpeed then return nil end
	local nose = base.CFrame * Vector3.new(0, 1, -13)
	for _, b in CollectionService:GetTagged("Barrier") do
		if not b:IsA("Model") or not b:IsDescendantOf(workspace) or b:GetAttribute("Plowed") then continue end
		local cf, size = b:GetBoundingBox()
		if (cf.Position - nose).Magnitude > 90 then continue end
		for k = 0, 5 do
			local lp = cf:PointToObjectSpace(nose + v * (k * 0.05))
			if math.abs(lp.X) < size.X / 2 + 3.5 and math.abs(lp.Y) < size.Y / 2 + 6 and math.abs(lp.Z) < size.Z / 2 + 3.5 then return b end
		end
	end
	return nil
end

return Plow
