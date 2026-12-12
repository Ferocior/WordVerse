--[[
	StatusRules.luau  (AI 2 — Combat, M0 pure logic)
	Path:        src/server/Combat/Logic/StatusRules.luau
	Purpose:     Rules for Burn, Chill, Frozen, Frostbite, Steadfast and generic hard CC.
	             State is a plain table per player; time is injected. No Instances.
	Dependencies: none.
	Design:      docs/COMBAT_DESIGN.md s10; numbers in docs/COMBAT_BALANCE.md s1, s3.

	Rules implemented:
	  Burn:   stacks to 3, 3 dmg/s per stack, 4 s, each application refreshes the shared timer.
	  Chill:  stacks to 4, each stack has its own 3 s timer, -12% move speed per stack.
	  Elemental cancel: a Chill application on a burning target removes 1 Burn stack and is consumed;
	          a Burn application on a chilled target removes the oldest Chill stack and is consumed.
	  Frozen: the 4th Chill stack applies a 1.0 s hard CC (stacks cleared), then 5 s Frostbite
	          (no new Freeze; Chill still stacks). If Frostbite/Steadfast/another hard CC blocks the
	          Freeze, the stacks stay at 4 and no Freeze happens.
	  Hard CC: capped at 1.5 s, cannot overlap, followed by 2 s Steadfast immunity.

	burnDamageBetween assumes the stack count is constant over the interval: callers tick at most every
	0.5 s and also call it just before each new application.

	STATUS: Implemented, UNTESTED. Not run anywhere yet.
]]

local StatusRules = {}

StatusRules.Config = {
	burn = { maxStacks = 3, duration = 4, dps = 3 },
	chill = { maxStacks = 4, duration = 3, slowPerStack = 0.12 },
	frozenDuration = 1.0,
	frostbiteDuration = 5,
	steadfastDuration = 2,
	hardCcCap = 1.5,
}

local Config = StatusRules.Config

function StatusRules.newState()
	return {
		burnStacks = 0,
		burnExpires = 0,
		chill = {}, -- ascending expiry times, one per stack
		hardUntil = 0,
		hardKind = nil,
		steadfastUntil = 0,
		frostbiteUntil = 0,
	}
end

local function purge(state, now: number)
	if state.burnStacks > 0 and state.burnExpires <= now then
		state.burnStacks = 0
	end
	local keep = {}
	for _, expiry in ipairs(state.chill) do
		if expiry > now then
			keep[#keep + 1] = expiry
		end
	end
	state.chill = keep
end

function StatusRules.burnStacks(state, now: number): number
	purge(state, now)
	return state.burnStacks
end

function StatusRules.chillStacks(state, now: number): number
	purge(state, now)
	return #state.chill
end

function StatusRules.isHardCc(state, now: number): boolean
	return now < state.hardUntil
end

-- Returns ok, appliedDuration. Fails if another hard CC is active or Steadfast immunity is running.
function StatusRules.applyHardCc(state, now: number, duration: number, kind: string?): (boolean, number)
	if now < state.hardUntil or now < state.steadfastUntil then
		return false, 0
	end
	local d = math.min(duration, Config.hardCcCap)
	if d <= 0 then
		return false, 0
	end
	state.hardUntil = now + d
	state.hardKind = kind
	state.steadfastUntil = state.hardUntil + Config.steadfastDuration
	return true, d
end

-- One Burn stack. Returns { applied, stacks? , cancelled? }.
function StatusRules.applyBurn(state, now: number)
	purge(state, now)
	if #state.chill > 0 then
		table.remove(state.chill, 1)
		return { applied = false, cancelled = "chill" }
	end
	state.burnStacks = math.min(state.burnStacks + 1, Config.burn.maxStacks)
	state.burnExpires = now + Config.burn.duration
	return { applied = true, stacks = state.burnStacks }
end

-- One Chill stack. Returns { applied, stacks?, frozen?, cancelled? }.
function StatusRules.applyChill(state, now: number)
	purge(state, now)
	if state.burnStacks > 0 then
		state.burnStacks -= 1
		return { applied = false, cancelled = "burn" }
	end

	local cfg = Config.chill
	if #state.chill >= cfg.maxStacks then
		table.remove(state.chill, 1) -- at the cap: refresh by replacing the oldest stack
	end
	state.chill[#state.chill + 1] = now + cfg.duration

	local frozen = false
	if #state.chill >= cfg.maxStacks and now >= state.frostbiteUntil then
		local ok = StatusRules.applyHardCc(state, now, Config.frozenDuration, "frozen")
		if ok then
			frozen = true
			state.chill = {}
			state.frostbiteUntil = state.hardUntil + Config.frostbiteDuration
		end
	end
	return { applied = true, stacks = #state.chill, frozen = frozen }
end

-- Movement multiplier: 0 while hard-CC'd, otherwise 1 minus 12% per Chill stack (never below 0).
function StatusRules.speedMultiplier(state, now: number): number
	if now < state.hardUntil then
		return 0
	end
	purge(state, now)
	return math.max(0, 1 - Config.chill.slowPerStack * #state.chill)
end

function StatusRules.burnDps(state, now: number): number
	purge(state, now)
	return state.burnStacks * Config.burn.dps
end

-- Burn damage accrued over [t0, t1], assuming the stack count did not change in that interval.
function StatusRules.burnDamageBetween(state, t0: number, t1: number): number
	if state.burnStacks <= 0 then
		return 0
	end
	local endTime = math.min(t1, state.burnExpires)
	local span = endTime - t0
	if span <= 0 then
		return 0
	end
	return state.burnStacks * Config.burn.dps * span
end

-- Mobility abilities clear Slow (Chill). They do not remove Frozen or other hard CC.
function StatusRules.clearSlows(state)
	state.chill = {}
end

-- Death / respawn: clears everything.
function StatusRules.clearAll(state)
	state.burnStacks = 0
	state.burnExpires = 0
	state.chill = {}
	state.hardUntil = 0
	state.hardKind = nil
	state.steadfastUntil = 0
	state.frostbiteUntil = 0
end

return StatusRules
