--!strict
-- Общее состояние забега. Реплицируется клиентам атрибутами ReplicatedStorage.RunInfo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent.DataService)
local Monetization = require(script.Parent.MonetizationService)

local RunState = {}
RunState.earned = {} :: {[Player]: number}

-- режим забега (Config.Modes): атрибут Mode, сбросы забега его не трогают. Нет или незнакомый — Medium
local MODES = Config.Modes :: {[string]: any}
info:SetAttribute("Mode", "Medium")
function RunState.goodMode(id: any): string return if type(id) == "string" and MODES[id] then id else "Medium" end
function RunState.modeId(): string return RunState.goodMode(info:GetAttribute("Mode")) end
function RunState.mode(): any return MODES[RunState.modeId()] end
-- сложность участка: 0..1, в Endless дальше растёт до 2
function RunState.diff(stage: number): number
	if stage <= 1 then return 0 end
	local m, D = RunState.mode(), Config.Difficulty
	local d = math.clamp(m.From + (1 - m.From) * (stage - 1) / (m.FullAt - 1), 0, 1)
	if m.NoPole then d += math.clamp((stage - m.FullAt) / (D.OverAt - m.FullAt), 0, 1) end
	return math.min(d, m.Max)
end
-- множитель режима: "Cold", "Wear", "Loot", "Back", "Events"
function RunState.mul(key: string): number
	local m = RunState.mode()
	local v = m[key] or 1
	if m.Over and m.Over[key] then v += m.Over[key] * math.max(0, RunState.diff((info:GetAttribute("Stage") :: number?) or 1) - 1) end
	return v
end
-- во сколько раз больше снежинок
function RunState.pay(): number
	local m = RunState.mode()
	return if m.Grow then math.min(m.MulMax, m.Mul + m.Grow * (((info:GetAttribute("Distance") :: number?) or 0) // 10000)) else m.Mul
end
-- повторяемая награда с учётом режима: хотя бы 1, если она вообще есть. Для give не нужно, он считает сам
function RunState.scaled(amount: number): number
	return if amount > 0 then math.max(1, math.floor(amount * RunState.pay() + 0.5)) else 0
end

-- начислить снежинки и учесть их в итогах забега. once — разовая награда: её не меняют ни режим, ни геймпасс x2
function RunState.give(p: Player, amount: number, once: boolean?): number
	local got = DataService.award(p, if once then amount else RunState.scaled(amount), once)
	RunState.earned[p] = (RunState.earned[p] or 0) + got
	return got
end
-- награда всем с сообщением: {n} в тексте — сколько получил именно этот игрок (с геймпассом x2 больше).
-- who — кому платим; сообщение видят все
function RunState.giveAll(text: string, amount: number, kind: string, who: ((Player) -> boolean)?)
	for _, p in Players:GetPlayers() do
		local got = if not who or who(p) then RunState.give(p, amount) else RunState.scaled(amount)
		ReplicatedStorage.Remotes.Notify:FireClient(p, (text:gsub("{n}", tostring(got))), kind)
	end
end
Monetization.setOwedHandler(function(p, amount) RunState.give(p, amount, true) end)
-- отказ не должен быть молчаливым: говорим игроку, почему не вышло. Одно и то же — не чаще раза в 4 секунды
local hinted: {[Player]: { text: string, at: number }} = {}
Players.PlayerRemoving:Connect(function(p) hinted[p] = nil end)
function RunState.hint(p: Player, text: string, kind: string?)
	local h = hinted[p]
	if h and h.text == text and os.clock() - h.at < 4 then return end
	hinted[p] = { text = text, at = os.clock() }
	ReplicatedStorage.Remotes.Notify:FireClient(p, text, kind or "warn")
end
RunState.info = info
-- этот забег: свои метры и гибели игроков (ключ — UserId), кто вышел замёрзшим
RunState.own = {} :: {[number]: number}
RunState.bestWas = {} :: {[number]: number} -- рекорд игрока до этого забега: по ходу он уже переписан
RunState.deaths = {} :: {[number]: number}
RunState.down = {} :: {[number]: number} -- потраченные жизни (Config.Run.Lives). Отдельно от deaths: туда пишется и выход из игры в дороге
RunState.cold = {} :: {[number]: boolean}
RunState.back = {} :: {[number]: number} -- с каким теплом вернётся погибший или вышедший
RunState.lastFire = false -- запасной костёр уже сгорел
RunState.tainted = false  -- помогала админка: ни рекордов, ни разовых наград
RunState.resumed = nil :: number? -- забег продолжен (RunSave): самое дальнее место, где сани уже были
RunState.crew = {} :: {[number]: string} -- попутчики поездки: UserId -> имя (TripService); их зовут, когда хозяин её продолжает
RunState.tripId = nil :: string? -- какая это поездка: у неё есть запись в лагере (TripService)
RunState.QuitPad = Instance.new("BindableFunction") -- (player, on): boolean — уезжает к друзьям: снять с площадки (лобби, отвечает PartyService)
RunState.memo = nil :: (() -> any)? -- что дорога помнит о себе: начало участка, местности, большие места, задачи (ставит RunManager)
RunState.Resumed = Instance.new("BindableEvent") -- (RunSave.Save): забег продолжен — вернуть часы и страницы дневника
RunState.StartTrip = Instance.new("BindableFunction") -- (player): boolean — увезти игрока в его поездку (лобби, отвечает PartyService)
RunState.Continue = Instance.new("BindableEvent") -- (player, id): продолжить поездку на этом же сервере (Studio)
RunState.setUpgrade = nil :: ((string, number) -> boolean)? -- уровень верстака на санях (ставит UpgradeService)
RunState.LightFire = Instance.new("BindableEvent") -- (pos, seconds): костёр на снегу (отвечает PropService)
RunState.upgrades = {} :: {[string]: number} -- улучшение -> уровень
RunState.StageCompleted = Instance.new("BindableEvent")
RunState.RunReset = Instance.new("BindableEvent")
RunState.SledCrashed = Instance.new("BindableEvent") -- (impact, velocity)
RunState.CrateOpened = Instance.new("BindableEvent") -- (player, crate)
RunState.ForceCrash = Instance.new("BindableEvent") -- (impact, velocity): авария от ивента (лавина)
RunState.WolfShot = Instance.new("BindableEvent") -- (player, wolfModel, damage, dir): попадание по волку
RunState.Blast = Instance.new("BindableEvent") -- (player, pos, radius, damage): взрыв динамита
RunState.EndEvent = Instance.new("BindableEvent") -- (вид): закончить событие раньше срока (отвечает EventService)
RunState.EventEnded = Instance.new("BindableEvent") -- (вид, успех): событие на дороге закончилось
RunState.Loud = Instance.new("BindableEvent") -- (pos): выстрел; шум обрушивает снежный вал (TaskService)
RunState.Shot = Instance.new("BindableEvent") -- (player, откуда, направление, дальность, {точки попадания}): выстрел из ружья (колокольчики у дороги)
RunState.Scare = Instance.new("BindableEvent") -- (pos, radius, seconds): салют пугает волков и зверей (WolfService, BeastService)
RunState.eventLeft = nil :: ((string, number) -> ())? -- (вид, секунд): сколько ещё идти событию (ставит EventService)
RunState.CrowTake = Instance.new("BindableFunction") -- (prop): boolean — ворона уносит предмет (отвечает PropService)
RunState.HandProp = Instance.new("BindableFunction") -- (player, id): Model? — новый предмет сразу в руки (админка, отвечает PropService)
-- какой это сервер. Run — отдельный сервер группы, где идёт забег (зарезервированный, без владельца);
-- Lobby — обычный или приватный сервер, на нём только лобби; Studio — и то и другое сразу, без переездов
RunState.Kind = (if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then "Run"
	elseif game:GetService("RunService"):IsStudio() then "Studio" else "Lobby") :: string
RunState.LeaveLobby = Instance.new("BindableEvent") -- ({Player}): перенести группу из лобби к саням (Studio)
RunState.BackToLobby = Instance.new("BindableFunction") -- (): boolean — увезти всех в лобби после забега (Run, отвечает PartyService)
RunState.Forecast = Instance.new("BindableFunction") -- (n): {string} — погода на следующих n участках (отвечает EventService)
RunState.TakeProp = Instance.new("BindableFunction") -- (prop): boolean — забрать предмет из рук, с саней или с земли; уничтожает тот, кто забрал (отвечает PropService)
RunState.StowProp = Instance.new("BindableFunction") -- (prop): boolean — уложить лежащий предмет на сани, если есть место (отвечает PropService)
-- пояс (просит BeltService, отвечает PropService): (player, "put"): Model?, почему нельзя — убрать вещь из рук;
-- (player, "take", prop, cframe): Model? — достать в руки; (player, "drop", prop, cframe) — уронить
RunState.BeltProp = Instance.new("BindableFunction")
RunState.section = nil :: any -- текущий участок трассы (ставит RunManager)
RunState.biomeId = nil :: ((number) -> string)? -- номер участка -> местность (ставит RunManager)
RunState.admin = {} :: any -- команды админки (ставит RunManager): show, jump, near, restart
RunState.field = {} :: any -- помощники для зверей и событий (ставит BeastService): people, hurt, hitSled, ground, roadPoint
RunState.sections = {} :: {[number]: any} -- все построенные участки (таблица RunManager)
RunState.ReturnSled = Instance.new("BindableEvent") -- (text, fatal, how): вернуть сани на последнюю контрольную точку; fatal — ехавшие погибают, how — от чего

-- TaskService: стоит ли место на тропе задачи и ждут ли сани у закрытой дороги
RunState.onTrail = function(_pos: Vector3): boolean return false end
RunState.taskNear = function(_range: number?): boolean return false end

-- кусок дороги с обрывами (RoadGen) на этом расстоянии или не дальше ahead впереди: {откуда, докуда}
function RunState.roadAhead(dist: number, ahead: number): {number}?
	local s = RunState.section
	for _, q in (if s then s.roadSpans else nil) or {} do
		if dist > q[1] - ahead and dist < q[2] then return q end
	end
	return nil
end

function RunState.get(key: string): any return info:GetAttribute(key) end
function RunState.set(key: string, value: any) info:SetAttribute(key, value) end

function RunState.addScrap(n: number) RunState.set("Scrap", (RunState.get("Scrap") or 0) + n) end
function RunState.spendScrap(n: number): boolean
	local cur = RunState.get("Scrap") or 0
	if cur < n then return false end
	RunState.set("Scrap", cur - n)
	return true
end

function RunState.resetValues()
	RunState.set("State", "Waiting")
	RunState.set("Stage", 1)
	RunState.set("Scrap", 0)
	RunState.set("Deadline", 0)
	table.clear(RunState.upgrades)
	table.clear(RunState.earned)
	table.clear(RunState.own); table.clear(RunState.bestWas); table.clear(RunState.deaths); table.clear(RunState.down); table.clear(RunState.gone); table.clear(RunState.before); table.clear(RunState.heat); table.clear(RunState.cold); table.clear(RunState.back)
	table.clear(RunState.crew); RunState.tripId = nil
	RunState.lastFire, RunState.tainted, RunState.resumed = false, false, nil
	RunState.set("Opening", false)
	for _, id in {"Armor", "Wax", "Steering"} do RunState.set("Up_" .. id, 0) end
end

-- вышел из забега: вернётся с тем же теплом и той же жарой, выход не лечит
function RunState.keepWarmth(p: Player)
	local s = RunState.get("State")
	if p:GetAttribute("InLobby") or s == "Finished" or s == "Failed" or (s == "Waiting" and not RunState.resumed) then return end
	RunState.back[p.UserId] = RunState.back[p.UserId] or math.max(1, (p:GetAttribute("Warmth") :: number?) or 100)
	local heat = (p:GetAttribute("Heat") :: number?) or 0
	RunState.heat[p.UserId] = RunState.heat[p.UserId] or (if RunState.charged[p] then math.min(heat, Config.Heat.Respawn) else heat)
end

-- жизни кончились: тела больше нет (BodyService), игрок летает призраком (GhostService). Виден и клиентам — атрибут Spectating
function RunState.isOut(p: Player): boolean
	return not p:GetAttribute("InLobby") and (RunState.down[p.UserId] or 0) >= Config.Run.Lives
end
-- кто-то вышел с живыми жизнями и ещё может вернуться (RejoinService): поездка не кончена, хотя остальные выбыли
RunState.gone = {} :: {[number]: number}
function RunState.awaited(): boolean
	local any = false
	for id, at in RunState.gone do
		if Players:GetPlayerByUserId(id) or os.clock() - at > Config.Run.OutWait then RunState.gone[id] = nil else any = true end
	end
	return any
end
RunState.deathScene = nil :: ((p: Player, char: Model) -> ())? -- показать погибшему сцену (ставит DeathService); пока она идёт, у игрока атрибут Dying
RunState.closing = false -- сервер закрывает Roblox: выход не по воле игрока
RunState.charged = setmetatable({}, { __mode = "k" }) :: any -- за эту гибель или этот выход жизнь уже взята; снимается с новым телом
RunState.before = {} :: {[number]: { t: number, down: number?, deaths: number?, warmth: number }} -- что было до платы за выход: вернём, если сервер закрыл Roblox
RunState.heat = {} :: {[number]: number} -- с какой жарой вернётся вышедший
RunState.quit = nil :: ((p: Player) -> ())? -- игрок выходит: ставит RunManager, зовёт и TripService до записи поездки
-- вернуть в забег со всеми жизнями: тело поставит BodyService
function RunState.revive(p: Player)
	RunState.down[p.UserId] = nil
	p:SetAttribute("Spectating", nil)
end
-- вернуть аптечкой: одна жизнь, тело — в at или у саней (RunManager)
RunState.reviveAt = {} :: {[number]: CFrame}
function RunState.reviveOne(p: Player, at: CFrame?)
	RunState.down[p.UserId] = math.max(0, Config.Run.Lives - 1)
	RunState.reviveAt[p.UserId] = at :: any
	p:SetAttribute("Spectating", nil)
end
RunState.lookOf = nil :: any -- (player): HumanoidDescription — внешность игрока (ставит BodyService)
RunState.GoHome = Instance.new("BindableFunction") -- (player): boolean — увезти одного в лобби (Run, отвечает PartyService)

function RunState.sled(): Model?
	local s = workspace:FindFirstChild("Sled")
	return if s and s:IsA("Model") then s else nil
end

return RunState
