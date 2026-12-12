--[[
	Falloff.luau  (AI 2 — Combat, M0 pure logic)
	Path:        src/server/Combat/Logic/Falloff.luau
	Purpose:     Damage falloff, cone test, pull-step clamp and the telegraph escape rule.
	Dependencies: none. No Roblox types or services (plain numbers only), so it runs in a headless Luau CLI.
	Design:      docs/COMBAT_DESIGN.md s8, s13; docs/COMBAT_BALANCE.md.
	STATUS:      Implemented, UNTESTED. Written without a Luau runtime; not run anywhere yet.
]]

local Falloff = {}

-- Same shape as AI 3's voxel/component falloff: 1 at the centre, 0 at the edge. d and r in studs.
function Falloff.quadratic(d: number, r: number): number
	if r <= 0 or d >= r then
		return 0
	end
	if d <= 0 then
		return 1
	end
	local q = d / r
	return 1 - q * q
end

function Falloff.damage(power: number, d: number, r: number): number
	return power * Falloff.quadratic(d, r)
end

-- Falloff with a floor: at the edge (d == r) the result is power * minFraction; beyond r it is 0.
-- Used by Eruption (55 at the centre, 40% at the edge).
function Falloff.withMinimum(power: number, d: number, r: number, minFraction: number): number
	if r <= 0 or d > r then
		return 0
	end
	local f = Falloff.quadratic(d, r)
	return power * (minFraction + (1 - minFraction) * f)
end

-- True if point p is within `range` of origin o and within halfAngle (radians) of the forward vector f.
-- f need not be normalized. A point at the origin counts as inside.
function Falloff.inCone(
	ox: number, oy: number, oz: number,
	fx: number, fy: number, fz: number,
	px: number, py: number, pz: number,
	range: number, halfAngle: number
): boolean
	local dx, dy, dz = px - ox, py - oy, pz - oz
	local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
	if dist > range then
		return false
	end
	if dist < 1e-6 then
		return true
	end
	local fl = math.sqrt(fx * fx + fy * fy + fz * fz)
	if fl < 1e-6 then
		return false
	end
	local cosA = (dx * fx + dy * fy + dz * fz) / (dist * fl)
	return cosA >= math.cos(halfAngle)
end

-- One tick of a pull: limited by speed*dt, the remaining displacement budget, and the distance to the centre.
function Falloff.pullStep(speed: number, dt: number, remainingBudget: number, distanceToCenter: number): number
	local step = math.min(speed * dt, math.max(remainingBudget, 0), math.max(distanceToCenter, 0))
	return math.max(step, 0)
end

-- COMBAT_DESIGN s13 escape rule: telegraph seconds * walk speed >= radius + margin.
function Falloff.isEscapable(telegraphSeconds: number, radius: number, walkSpeed: number?, margin: number?): boolean
	local speed = walkSpeed or 16
	local m = margin or 4
	return telegraphSeconds * speed >= radius + m
end

return Falloff
