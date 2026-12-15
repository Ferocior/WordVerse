--[[
	CombatLogicTest.server.luau  (AI 2 — Combat, M0)
	Path:     tests/Combat/CombatLogicTest.server.luau
	Purpose:  Unit checks for Falloff, Cooldowns, StatusRules and DamageModel, including the arithmetic
	          that docs/COMBAT_BALANCE.md relies on. No Instances.

	HEADLESS RUN (Luau CLI, from the repository root):
	    luau tests/Combat/CombatLogicTest.server.luau
	  Module paths are resolved relative to this file by loadModule() below. If your CLI version resolves
	  require() paths differently, change only loadModule(). Log the run as "Headless" in TESTING_LOG.

	STUDIO RUN (Rojo layout, ARCHITECTURE s2): this file becomes a Script in ServerScriptService/Tests/Combat
	  and the Logic modules sit in ServerScriptService/Server/Combat/Logic. Press Play, read Output.
	  Log as Studio-PC / Studio-Lite. (Needs the Rojo project file from AI 1 to map the folders.)

	Every expected value is derived by hand from the docs; a failing check can mean a wrong expectation
	as well as wrong code. Fix the doc or the code deliberately, and record it.

	STATUS:   written, NEVER RUN.
]]

local IS_ROBLOX = typeof(game) == "Instance"

local function loadModule(name: string)
	if IS_ROBLOX then
		local ServerScriptService = game:GetService("ServerScriptService")
		local logic = ServerScriptService:WaitForChild("Server"):WaitForChild("Combat"):WaitForChild("Logic")
		return require(logic:WaitForChild(name))
	end
	return require("../../src/server/Combat/Logic/" .. name)
end

local Falloff = loadModule("Falloff")
local Cooldowns = loadModule("Cooldowns")
local StatusRules = loadModule("StatusRules")
local DamageModel = loadModule("DamageModel")

local passed, failed = 0, 0
local function check(name: string, cond: boolean, detail: any?)
	if cond then
		passed += 1
		print(`[CombatLogicTest] PASS  {name}`)
	else
		failed += 1
		warn(`[CombatLogicTest] FAIL  {name}` .. (detail ~= nil and (" -> " .. tostring(detail)) or ""))
	end
end
local function approx(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-6)
end

-- ================= Falloff =================
do
	check("F1 quadratic centre = 1", approx(Falloff.quadratic(0, 10), 1))
	check("F1 quadratic edge = 0", approx(Falloff.quadratic(10, 10), 0))
	check("F1 quadratic half radius = 0.75", approx(Falloff.quadratic(5, 10), 0.75))
	check("F1 quadratic outside = 0", Falloff.quadratic(12, 10) == 0)

	-- Eruption env: power 240, r 14, marble floor tile HP 80.
	local tileRadius = 14 * math.sqrt(1 - 80 / 240)
	check("F2 tile destroyed out to ~11.4 studs (docs say ~12)", approx(tileRadius, 11.43, 0.01), tileRadius)
	check("F2 power 240 at d=11 kills a tile (>=80)", Falloff.damage(240, 11, 14) >= 80)
	check("F2 power 240 at d=12 does not (<80)", Falloff.damage(240, 12, 14) < 80)
	-- Component HP 240: only a blast centred inside the box (d = 0) kills in one hit.
	check("F2 marble component dies only at d=0", Falloff.damage(240, 0, 14) >= 240 and Falloff.damage(240, 1, 14) < 240)

	-- Eruption player damage: 55 at the centre, 40% (22) at the edge.
	check("F3 withMinimum centre", approx(Falloff.withMinimum(55, 0, 15, 0.4), 55))
	check("F3 withMinimum edge = 40%", approx(Falloff.withMinimum(55, 15, 15, 0.4), 22))
	check("F3 withMinimum half radius", approx(Falloff.withMinimum(55, 7.5, 15, 0.4), 55 * (0.4 + 0.6 * 0.75)))
	check("F3 withMinimum outside = 0", Falloff.withMinimum(55, 15.1, 15, 0.4) == 0)

	-- Scorch Wave: 70 degree cone (half angle 35), range 16, facing +X.
	local half = math.rad(35)
	check("F4 cone straight ahead in range", Falloff.inCone(0, 0, 0, 1, 0, 0, 10, 0, 0, 16, half))
	check("F4 cone beyond range", not Falloff.inCone(0, 0, 0, 1, 0, 0, 17, 0, 0, 16, half))
	check("F4 cone 30 degrees off axis", Falloff.inCone(0, 0, 0, 1, 0, 0, 10 * math.cos(math.rad(30)), 0, 10 * math.sin(math.rad(30)), 16, half))
	check("F4 cone 40 degrees off axis", not Falloff.inCone(0, 0, 0, 1, 0, 0, 10 * math.cos(math.rad(40)), 0, 10 * math.sin(math.rad(40)), 16, half))
	check("F4 cone behind", not Falloff.inCone(0, 0, 0, 1, 0, 0, -5, 0, 0, 16, half))
	check("F4 cone at origin", Falloff.inCone(0, 0, 0, 1, 0, 0, 0, 0, 0, 16, half))
	check("F4 cone non-normalized forward", Falloff.inCone(0, 0, 0, 5, 0, 0, 10, 0, 0, 16, half))
	check("F4 cone zero forward vector", not Falloff.inCone(0, 0, 0, 0, 0, 0, 5, 0, 0, 16, half))

	-- Telegraph escape rule vs the balance table.
	check("F5 Eruption r15 / 1.4 s escapable", Falloff.isEscapable(1.4, 15))
	check("F5 r22 / 1.4 s NOT escapable", not Falloff.isEscapable(1.4, 22))
	check("F5 Glacial Epoch r22 / 1.8 s escapable", Falloff.isEscapable(1.8, 22))
	check("F5 Singularity r22 / 1.8 s escapable", Falloff.isEscapable(1.8, 22))

	check("F6 pullStep limited by speed", approx(Falloff.pullStep(16, 0.5, 100, 100), 8))
	check("F6 pullStep limited by budget", approx(Falloff.pullStep(16, 0.5, 3, 100), 3))
	check("F6 pullStep limited by distance to centre", approx(Falloff.pullStep(16, 0.5, 100, 2), 2))
	check("F6 pullStep never negative", Falloff.pullStep(16, 0.5, -1, 5) == 0)
end

-- ================= Cooldowns =================
do
	local cd = Cooldowns.new()
	check("C1 unknown ability is ready", cd:isReady("hellfire_primary", 0))
	cd:start("hellfire_primary", 10, 1.4)
	check("C1 not ready at 11.0", not cd:isReady("hellfire_primary", 11.0))
	check("C1 ready at 11.4", cd:isReady("hellfire_primary", 11.4))
	check("C2 latency tolerance 0.1 s accepts 11.3", cd:isReady("hellfire_primary", 11.3, 0.1))
	check("C2 latency tolerance rejects 11.2", not cd:isReady("hellfire_primary", 11.2, 0.1))
	check("C3 other ability unaffected", cd:isReady("ice_age_primary", 10.5))
	check("C4 remaining", approx(cd:remaining("hellfire_primary", 11.0), 0.4))
	check("C4 remaining is 0 when ready", cd:remaining("hellfire_primary", 12) == 0)

	-- "Loadout change" does not touch the store: same object, cooldown persists.
	cd:start("hellfire_secondary", 20, 10)
	check("C5 cooldown persists (no refresh by swapping powers)", not cd:isReady("hellfire_secondary", 25))

	local half = Cooldowns.new()
	half:startFraction("x", 0, 1.4, 0.5)
	check("C6 interrupted cast starts 50% cooldown", approx(half:readyAt("x"), 0.7))
	local snap = cd:snapshot()
	check("C7 snapshot copies readyAt", snap["hellfire_secondary"] == 30)
	snap["hellfire_secondary"] = 0
	check("C7 snapshot is a copy", cd:readyAt("hellfire_secondary") == 30)
	cd:clear()
	check("C8 clear (MatchReset) readies everything", cd:isReady("hellfire_secondary", 0))
end

-- ================= StatusRules =================
do
	-- Frost Shard every 1.0 s can never reach 4 stacks on its own.
	local st = StatusRules.newState()
	local froze, maxStacks = false, 0
	for i = 0, 10 do
		local r = StatusRules.applyChill(st, i * 1.0)
		if r.frozen then
			froze = true
		end
		maxStacks = math.max(maxStacks, StatusRules.chillStacks(st, i * 1.0))
	end
	check("S1 primary alone never freezes", not froze)
	check("S1 primary alone caps at 3 stacks", maxStacks == 3, maxStacks)

	-- A second source at t=2 pushes it to 4 stacks -> Freeze 1.0 s.
	st = StatusRules.newState()
	StatusRules.applyChill(st, 0)
	StatusRules.applyChill(st, 1)
	local a = StatusRules.applyChill(st, 2)
	local b = StatusRules.applyChill(st, 2)
	check("S2 third stack does not freeze", a.applied and not a.frozen and a.stacks == 3)
	check("S2 fourth stack freezes", b.frozen == true, b.frozen)
	check("S2 frozen until t=3.0", approx(st.hardUntil, 3.0))
	check("S2 move speed 0 while frozen", StatusRules.speedMultiplier(st, 2.5) == 0)
	check("S2 chill stacks cleared by freeze", StatusRules.chillStacks(st, 2.5) == 0)
	check("S2 move speed back to 1 after", approx(StatusRules.speedMultiplier(st, 3.1), 1))

	-- Frostbite (until 3.0 + 5 = 8.0) blocks a re-freeze; Chill still stacks.
	local last
	for _ = 1, 4 do
		last = StatusRules.applyChill(st, 4)
	end
	check("S3 frostbite: 4 stacks but no freeze", last.frozen == false and last.stacks == 4, last.stacks)
	for _ = 1, 4 do
		last = StatusRules.applyChill(st, 9)
	end
	check("S3 after frostbite and steadfast: freezes again", last.frozen == true)

	-- Speed multiplier from stacks.
	st = StatusRules.newState()
	StatusRules.applyChill(st, 0)
	StatusRules.applyChill(st, 0)
	check("S4 two chill stacks -> 0.76 speed", approx(StatusRules.speedMultiplier(st, 0.5), 0.76))
	StatusRules.clearSlows(st)
	check("S4 clearSlows (mobility) restores speed", approx(StatusRules.speedMultiplier(st, 0.5), 1))

	-- Burn stacking.
	st = StatusRules.newState()
	for _ = 1, 5 do
		StatusRules.applyBurn(st, 0)
	end
	check("S5 burn caps at 3 stacks", StatusRules.burnStacks(st, 0.1) == 3)
	check("S5 burn dps = 9", approx(StatusRules.burnDps(st, 0.1), 9))
	check("S5 burn expires after 4 s", StatusRules.burnStacks(st, 4.0) == 0)
	StatusRules.applyBurn(st, 5)
	StatusRules.applyBurn(st, 7)
	check("S5 re-application refreshes the shared timer", StatusRules.burnStacks(st, 10.5) == 2 and StatusRules.burnStacks(st, 11.0) == 0)

	-- Elemental cancel.
	st = StatusRules.newState()
	StatusRules.applyBurn(st, 0)
	StatusRules.applyBurn(st, 0.1)
	local c = StatusRules.applyChill(st, 0.2)
	check("S6 chill on burning target cancels a burn stack", c.cancelled == "burn" and c.applied == false)
	check("S6 ...and adds no chill", StatusRules.chillStacks(st, 0.2) == 0 and StatusRules.burnStacks(st, 0.2) == 1)
	st = StatusRules.newState()
	StatusRules.applyChill(st, 0)
	StatusRules.applyChill(st, 0)
	local bn = StatusRules.applyBurn(st, 0.1)
	check("S6 burn on chilled target cancels a chill stack", bn.cancelled == "chill" and StatusRules.chillStacks(st, 0.1) == 1 and StatusRules.burnStacks(st, 0.1) == 0)

	-- Hard CC limits.
	st = StatusRules.newState()
	local ok, dur = StatusRules.applyHardCc(st, 0, 3, "stun")
	check("S7 hard CC capped at 1.5 s", ok and approx(dur, 1.5))
	check("S7 no overlapping hard CC", select(1, StatusRules.applyHardCc(st, 0.5, 1, "stun")) == false)
	check("S7 steadfast blocks right after (t=2.0 < 3.5)", select(1, StatusRules.applyHardCc(st, 2.0, 1, "stun")) == false)
	check("S7 allowed after steadfast (t=3.6)", select(1, StatusRules.applyHardCc(st, 3.6, 1, "stun")) == true)

	-- Hellfire rotation arithmetic from COMBAT_BALANCE s3.1: Scorch Wave on a stationary target.
	st = StatusRules.newState()
	local total, prev = 0, 0
	for _, t in ipairs({ 0, 1.4, 2.8, 4.2 }) do
		total += StatusRules.burnDamageBetween(st, prev, t)
		total += 16
		StatusRules.applyBurn(st, t)
		prev = t
	end
	total += StatusRules.burnDamageBetween(st, prev, 5.0)
	check("S8 Scorch Wave x4 + Burn over 5 s = 96.4 (docs: ~96)", approx(total, 96.4, 1e-6), total)
	print(`[CombatLogicTest] NOTE health left after 5 s of perfect hits: {100 - total}. Burn alone (9 dps) then finishes in {(100 - total) / 9} s => ideal TTK ~{5 + (100 - total) / 9} s (docs say ~5.2).`)
end

-- ================= DamageModel =================
do
	local v = DamageModel.new("victim")
	local applied, killed = DamageModel.applyDamage(v, 16, "A", 0)
	check("D1 damage applied", applied == 16 and not killed and v.health == 84)

	local a2 = DamageModel.applyDamage(v, 10, "A", 1, { protected = true })
	check("D2 spawn protection blocks damage", a2 == 0 and v.health == 84)
	local a3 = DamageModel.applyDamage(v, 10, "A", 1, { protected = true, bypassProtection = true, environmental = true })
	check("D2 void bypasses protection", a3 == 10 and v.health == 74)

	check("D3 self-damage ignored", select(1, DamageModel.applyDamage(v, 10, "victim", 2)) == 0 and v.health == 74)
	check("D4 NaN rejected", select(1, DamageModel.applyDamage(v, 0 / 0, "A", 2)) == 0)
	check("D4 negative rejected", select(1, DamageModel.applyDamage(v, -5, "A", 2)) == 0)
	check("D4 zero rejected", select(1, DamageModel.applyDamage(v, 0, "A", 2)) == 0)

	local big = DamageModel.new("big", 200)
	check("D5 single hit clamped to 100", select(1, DamageModel.applyDamage(big, 150, "A", 0)) == 100 and big.health == 100)

	local w = DamageModel.new("w")
	local ap, kl = DamageModel.applyDamage(w, 250, "A", 0)
	check("D6 lethal hit applies only remaining health and kills", ap == 100 and kl and not w.alive and w.health == 0)
	check("D6 dead players take no more damage", select(1, DamageModel.applyDamage(w, 10, "B", 1)) == 0)

	-- Kill credit and assists: A 30 @0, B 30 @2, E (cc only) @3, F 10 @3, C 40 @4 kills.
	local k = DamageModel.new("k")
	DamageModel.applyDamage(k, 30, "A", 0)
	DamageModel.applyDamage(k, 30, "B", 2)
	DamageModel.recordCc(k, "E", 3)
	DamageModel.applyDamage(k, 10, "F", 3)
	local _, dead = DamageModel.applyDamage(k, 40, "C", 4)
	check("D7 victim dead after 110 damage attempt", dead and not k.alive)
	check("D7 killer is the last damager", DamageModel.killCredit(k, 4) == "C")
	local as = DamageModel.assists(k, 4, "C")
	check("D7 assists: A, B (>=25 dmg) and E (cc); not F (10 dmg)", #as == 3 and as[1] == "A" and as[2] == "B" and as[3] == "E", table.concat(as, ","))

	-- Credit window and assist window.
	local e = DamageModel.new("e")
	DamageModel.applyDamage(e, 99, "A", 0)
	check("D8 credit inside 6 s", DamageModel.killCredit(e, 5.9) == "A")
	check("D8 no credit after 6 s", DamageModel.killCredit(e, 6.1) == nil)
	check("D8 assist window 8 s", #DamageModel.assists(e, 7.9, "Z") == 1 and #DamageModel.assists(e, 8.1, "Z") == 0)
	local _, k2 = DamageModel.applyDamage(e, 5, nil, 10, { environmental = true })
	check("D8 environmental final blow with no source: killed, no killer", k2 and DamageModel.killCredit(e, 10) == nil)

	-- Regen: 3 HP/s after 6 s without damage.
	local r = DamageModel.new("r")
	DamageModel.applyDamage(r, 50, "A", 0)
	check("D9 no regen before 6 s", DamageModel.regen(r, 5, 1) == 50)
	check("D9 regen after 6 s", approx(DamageModel.regen(r, 6, 1), 53))
	DamageModel.applyDamage(r, 10, "A", 7)
	check("D9 damage restarts the regen delay", DamageModel.regen(r, 8, 1) == r.health)
	local cap = DamageModel.new("cap")
	DamageModel.applyDamage(cap, 1, "A", 0)
	check("D9 regen caps at max health", DamageModel.regen(cap, 100, 10) == 100)

	-- Log pruning and reset.
	local p = DamageModel.new("p")
	DamageModel.applyDamage(p, 5, "A", 0)
	DamageModel.applyDamage(p, 5, "B", 20)
	check("D10 old log entries pruned after 10 s", #p.log == 1)
	DamageModel.reset(p)
	check("D10 reset restores health and clears log", p.health == 100 and p.alive and #p.log == 0)
end

print(`[CombatLogicTest] DONE  passed={passed} failed={failed}`)
if not IS_ROBLOX and failed > 0 then
	error(`CombatLogicTest: {failed} check(s) failed`)
end
