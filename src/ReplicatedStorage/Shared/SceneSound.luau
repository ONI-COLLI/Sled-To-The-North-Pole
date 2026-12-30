--!strict
-- Звуки сцен на весь экран: гибель (DeathFX) и итоги (EndFX). Записи выровнены по громкости; у каждого звука своё нарастание и затухание.
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local M = {}
local LOUD = 0.7
-- запись: id, громкость, при которой все звучат одинаково, с какой секунды начинается сам звук
local REC: {[string]: {number}} = {
	chimes2 = { 9120750794, 5.8, 0.02 }, glass = { 9118763011, 1.23, 0.02 }, cloth = { 9120205039, 4.9, 0.24 }, whoosh = { 9126229255, 0.56, 0.2 },
	sub = { 9119661508, 0.55, 0.29 }, flap = { 9113716663, 6.1, 1.38 }, fallby = { 9126232157, 1.36, 0.04 }, rush = { 9120697982, 1.1, 0.44 },
	freeze = { 9125611312, 0.57, 0.35 }, crack = { 9114858583, 0.58, 0.23 }, crack2 = { 9114858605, 0.6, 0.37 }, ["break"] = { 9114855870, 1.07, 0.33 },
	break2 = { 9114856016, 0.92, 0.74 }, fire = { 9114432358, 0.73, 0.53 }, snarl = { 9120790555, 1.1, 0.21 }, growl = { 9120788137, 0.94, 0.23 },
	mutter = { 9120788992, 0.95, 0.19 }, wood = { 9120957463, 0.28, 0.38 }, debris = { 9120828793, 0.41, 0.3 }, whomp = { 9116908179, 0.44, 0.14 },
	slide = { 9114866812, 8, 1.73 }, burn = { 9112780743, 8, 0 }, gust = { 9120697840, 0.78, 0 }, triangle = { 9116224196, 2, 0.14 },
	thud = { 9113524237, 0.93, 0.17 }, steam = { 9125579343, 3.9, 0.18 }, swing = { 9114083746, 1.93, 0.41 }, howl = { 9120789309, 0.54, 0.28 },
	blast = { 9117876720, 0.75, 0.2 },
	sneeze = { 9119304618, 1.4, 0.05 }, -- «а-а» до 0.4 с, потом «чхи»
}
export type Cue = { t: number, n: string, v: number, rate: number, at: number, dur: number?, fi: number, fo: number, wet: boolean }
-- список звуков сцены и функция, которая в него добавляет:
-- когда, запись, громкость, скорость, с какого места записи, сколько секунд, нарастание, затухание, с отголоском
function M.cues()
	local list: {Cue} = {}
	return list, function(t: number, n: string, v: number, rate: number?, at: number?, dur: number?, fi: number?, fo: number?, wet: boolean?)
		table.insert(list, { t = t, n = n, v = v, rate = rate or 1, at = at or 0, dur = dur, fi = fi or 0, fo = fo or 0.05, wet = wet == true })
	end
end
local bus: AudioDeviceOutput? = nil
local echo: AudioReverb? = nil
local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire"); w.SourceInstance = from; w.TargetInstance = to; w.Parent = from
end
export type Voice = { a: AudioPlayer, f: AudioFader, c: Cue, t0: number, base: number, len: number? }
function M.voice(c: Cue): Voice
	local out = bus
	if not out then
		out = Instance.new("AudioDeviceOutput"); (out :: Instance).Name = "DeathOutput"; (out :: Instance).Parent = SoundService
		bus = out
		local r = Instance.new("AudioReverb"); r.Name = "DeathEcho"; r.DecayTime = 1.6; r.DryLevel = -80; r.WetLevel = -9; r.Parent = SoundService
		wire(r, out :: Instance)
		echo = r
	end
	local rec = REC[c.n]
	local a = Instance.new("AudioPlayer"); a.Name = "Death_" .. c.n; a.Asset = "rbxassetid://" .. rec[1]; a.PlaybackSpeed = c.rate
	local g = rec[2] * c.v * LOUD
	a.Volume = math.min(2.5, g)
	local f = Instance.new("AudioFader"); f.Volume = 0; f.Parent = a
	a.Parent = SoundService
	wire(a, f); wire(f, out :: Instance)
	if c.wet and echo then wire(f, echo) end
	a.TimePosition = rec[3] + c.at
	a:Play()
	return { a = a, f = f, c = c, t0 = os.clock(), base = math.max(1, g / 2.5), len = c.dur }
end
-- громкость звука сейчас; false — отзвучал
function M.tend(v: Voice): boolean
	local s = os.clock() - v.t0
	local len = v.len
	if not len and v.a.IsReady and v.a.TimeLength > 0 then len = math.min(5, (v.a.TimeLength - REC[v.c.n][3] - v.c.at) / v.c.rate); v.len = len end
	if s > (len or 5) then return false end
	local k = if v.c.fi > 0 then math.min(1, s / v.c.fi) else 1
	if len then k *= math.clamp((len - s) / v.c.fo, 0, 1) end
	v.f.Volume = v.base * k
	return true
end

function M.preload()
	local ghosts = {}
	for _, r in REC do local a = Instance.new("AudioPlayer"); a.Asset = "rbxassetid://" .. r[1]; table.insert(ghosts, a) end
	pcall(function() ContentProvider:PreloadAsync(ghosts :: any) end)
	for _, a in ghosts do a:Destroy() end
end

return M
