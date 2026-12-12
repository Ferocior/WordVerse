--[[
	DamageModel.luau  (AI 2 — Combat, M0 pure logic)
	Path:        src/server/Combat/Logic/DamageModel.luau
	Purpose:     Health, the damage choke-point rules, damage log, kill credit, assists and regeneration.
	             Pure data: CombatService wraps this and mirrors health to the Humanoid.
	Dependencies: none. Time is injected. Source ids may be anything comparable (UserId, string).
	Design:      docs/COMBAT_DESIGN.md s4; numbers in docs/COMBAT_BALANCE.md s1.

	applyDamage returns (appliedAmount, killed). Rejections return (0, false).
	opts: { protected = bool (spawn protection, read from MatchService), bypassProtection = bool,
	        environmental = bool, powerId = string?, abilityId = string? }

	STATUS: Implemented, UNTESTED. Not run anywhere yet.
]]

local DamageModel = {}

DamageModel.Config = {
	maxHealth = 100,
	maxHit = 100,
	regenDelay = 6,
	regenPerSecond = 3,
	killCreditWindow = 6,
	assistWindow = 8,
	assistMinDamage = 25,
	logWindow = 10,
}

local Config = DamageModel.Config

function DamageModel.new(id: any, maxHealth: number?)
	local mh = maxHealth or Config.maxHealth
	return {
		id = id,
		health = mh,
		maxHealth = mh,
		alive = true,
		lastDamagedAt = -math.huge,
		log = {},
	}
end

local function prune(state, now: number)
	local keep = {}
	for _, e in ipairs(state.log) do
		if now - e.t <= Config.logWindow then
			keep[#keep + 1] = e
		end
	end
	state.log = keep
end

function DamageModel.applyDamage(state, amount: number, sourceId: any, now: number, opts: { [string]: any }?): (number, boolean)
	opts = opts or {}
	if not state.alive then
		return 0, false
	end
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0, false
	end
	if opts.protected and not opts.bypassProtection then
		return 0, false
	end
	if sourceId ~= nil and sourceId == state.id and not opts.environmental then
		return 0, false -- no self-damage (CD7)
	end

	local applied = math.min(amount, Config.maxHit, state.health)
	state.health -= applied
	state.lastDamagedAt = now
	prune(state, now)
	state.log[#state.log + 1] = {
		source = sourceId,
		amount = applied,
		t = now,
		cc = false,
		powerId = opts.powerId,
		abilityId = opts.abilityId,
		environmental = opts.environmental == true,
	}

	local killed = state.health <= 0
	if killed then
		state.health = 0
		state.alive = false
	end
	return applied, killed
end

-- Records that `sourceId` applied a hard CC to this player (counts toward assists).
function DamageModel.recordCc(state, sourceId: any, now: number)
	if sourceId == nil or sourceId == state.id then
		return
	end
	prune(state, now)
	state.log[#state.log + 1] = { source = sourceId, amount = 0, t = now, cc = true }
end

-- Last damaging source within the credit window, or nil (self / pure environment).
function DamageModel.killCredit(state, now: number): any
	for i = #state.log, 1, -1 do
		local e = state.log[i]
		if not e.cc and e.source ~= nil and e.source ~= state.id and now - e.t <= Config.killCreditWindow then
			return e.source
		end
	end
	return nil
end

-- Other contributors within the assist window: >= assistMinDamage total damage, or a recorded hard CC.
-- Sorted by damage (descending) then by tostring(id) so the result is deterministic.
function DamageModel.assists(state, now: number, killerId: any): { any }
	local totals, ccFlag = {}, {}
	for _, e in ipairs(state.log) do
		if e.source ~= nil and e.source ~= state.id and e.source ~= killerId and now - e.t <= Config.assistWindow then
			if e.cc then
				ccFlag[e.source] = true
			else
				totals[e.source] = (totals[e.source] or 0) + e.amount
			end
		end
	end
	local out, seen = {}, {}
	for src, total in pairs(totals) do
		if total >= Config.assistMinDamage and not seen[src] then
			seen[src] = true
			out[#out + 1] = src
		end
	end
	for src in pairs(ccFlag) do
		if not seen[src] then
			seen[src] = true
			out[#out + 1] = src
		end
	end
	table.sort(out, function(a, b)
		local ta, tb = totals[a] or 0, totals[b] or 0
		if ta ~= tb then
			return ta > tb
		end
		return tostring(a) < tostring(b)
	end)
	return out
end

-- Out-of-combat regeneration: Config.regenPerSecond after Config.regenDelay without damage.
function DamageModel.regen(state, now: number, dt: number): number
	if state.alive and state.health < state.maxHealth and now - state.lastDamagedAt >= Config.regenDelay then
		state.health = math.min(state.maxHealth, state.health + Config.regenPerSecond * dt)
	end
	return state.health
end

-- Respawn / MatchReset: full health, alive, empty log.
function DamageModel.reset(state)
	state.health = state.maxHealth
	state.alive = true
	state.lastDamagedAt = -math.huge
	state.log = {}
end

return DamageModel
