--[[
	Cooldowns.luau  (AI 2 — Combat, M0 pure logic)
	Path:        src/server/Combat/Logic/Cooldowns.luau
	Purpose:     Per-player, per-ability cooldown store. Keyed by abilityId, never by slot, so changing
	             the loadout or dying cannot refresh a cooldown (ARCHITECTURE s4.2, GAME_DESIGN s5/s9).
	Dependencies: none. Time is injected (`now`, seconds) so it is testable headless; the server passes
	             workspace:GetServerTimeNow().
	Design:      docs/COMBAT_DESIGN.md s7.1.
	STATUS:      Implemented, UNTESTED. Not run anywhere yet.
]]

local Cooldowns = {}
Cooldowns.__index = Cooldowns

function Cooldowns.new()
	return setmetatable({ ready = {} }, Cooldowns)
end

-- Starts (or restarts) a cooldown of `duration` seconds at time `now`.
function Cooldowns:start(abilityId: string, now: number, duration: number)
	self.ready[abilityId] = now + math.max(duration, 0)
end

-- Starts a cooldown at a fraction of its full length (e.g. 0.5 when a cast is interrupted).
function Cooldowns:startFraction(abilityId: string, now: number, duration: number, fraction: number)
	self:start(abilityId, now, duration * math.clamp(fraction, 0, 1))
end

-- `tolerance` (seconds) is a one-off latency allowance applied by the caller.
function Cooldowns:isReady(abilityId: string, now: number, tolerance: number?): boolean
	local r = self.ready[abilityId]
	return r == nil or now + (tolerance or 0) >= r
end

function Cooldowns:readyAt(abilityId: string): number
	return self.ready[abilityId] or 0
end

function Cooldowns:remaining(abilityId: string, now: number): number
	local r = self.ready[abilityId]
	if r == nil or r <= now then
		return 0
	end
	return r - now
end

-- Copy of the readyAt map (what Combat_Sync sends to the owner).
function Cooldowns:snapshot(): { [string]: number }
	return table.clone(self.ready)
end

-- Match-scoped reset (MatchReset). NOT called on death or loadout change.
function Cooldowns:clear()
	table.clear(self.ready)
end

return Cooldowns
