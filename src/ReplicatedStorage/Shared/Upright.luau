--!strict
-- Перевёрнутые сани сами плавно встают на полозья. Кнопки сброса в игре нет.
-- Зовёт тот, у кого физика саней: водитель (SledController) или сервер, когда водителя нет (SledService).
local Players = game:GetService("Players")

local Upright = {}
local TILT = 0.35 -- наклон, после которого сами уже не встанут (боком физика справляется)
local SLOW = 6 -- пока ещё катятся, не трогаем
local WAIT, TIME, LIFT = 1.2, 0.7, 2.5

export type Job = { low: number, t: number, from: CFrame?, to: CFrame? }
function Upright.new(): Job return { low = 0, t = 0, from = nil, to = nil } end
function Upright.clear(job: Job) job.low = 0; job.from = nil; job.to = nil end

local function target(sled: Model, base: BasePart): CFrame
	local look = base.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude < 0.1 then Vector3.new(0, 0, -1) else look.Unit
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local skip: {Instance} = { sled }
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	rp.FilterDescendantsInstances = skip
	local pos = base.Position + Vector3.yAxis * 4
	local hit = workspace:Raycast(pos, Vector3.yAxis * -30, rp)
	local up = if hit and hit.Normal.Y > 0.3 then hit.Normal else Vector3.yAxis
	if hit then pos = hit.Position + up * 2 end
	return CFrame.fromMatrix(pos, look:Cross(up).Unit, up)
end

-- каждый кадр физики
function Upright.step(job: Job, sled: Model, base: BasePart, dt: number)
	if base.Anchored or sled:GetAttribute("Placing") then Upright.clear(job) return end
	if not (base.Position.Magnitude < 1e6 and base.AssemblyLinearVelocity.Magnitude < 1e4) then Upright.clear(job) return end -- место не число: чинит сторож
	local from, to = job.from, job.to
	if from and to then
		job.t = math.min(job.t + dt / TIME, 1)
		local k = job.t * job.t * (3 - 2 * job.t)
		sled:PivotTo(from:Lerp(to, k) + Vector3.yAxis * (math.sin(math.pi * job.t) * LIFT))
		base.AssemblyLinearVelocity = Vector3.zero
		base.AssemblyAngularVelocity = Vector3.zero
		if job.t >= 1 then Upright.clear(job) end
		return
	end
	if base.CFrame.UpVector.Y > TILT or base.AssemblyLinearVelocity.Magnitude > SLOW then job.low = 0 return end
	job.low += dt
	if job.low < WAIT then return end
	job.t = 0; job.from = sled:GetPivot(); job.to = target(sled, base)
end

return Upright
