--[[
	DestructionPrototypeTest.server.luau  (AI 3 — Destruction)

	SETUP (Studio / Studio Lite):
		ServerScriptService
			Destruction (Folder)
				Materials          (ModuleScript)  <- src/server/Destruction/Materials.luau
				VoxelGrid          (ModuleScript)  <- src/server/Destruction/VoxelGrid.luau
				DestructionService (ModuleScript)  <- src/server/Destruction/DestructionService.luau
			DestructionPrototypeTest (Script, RunContext Legacy/Server) <- this file
	Press Play, open Output. Look for "[DestructionTest]" lines and the final summary.

	Part 1: pure VoxelGrid unit checks (no Instances).
	Part 2: arena integration (builds an arena at x=20..116, z=-20..76; takes ~15 s).

	STATUS: written but NOT YET RUN. Record real results in docs/TESTING_LOG.md.
]]

local ServerScriptService = game:GetService("ServerScriptService")
local Destruction = ServerScriptService:WaitForChild("Destruction")
local Materials = require(Destruction:WaitForChild("Materials"))
local VoxelGrid = require(Destruction:WaitForChild("VoxelGrid"))
local DestructionService = require(Destruction:WaitForChild("DestructionService"))

local Id = Materials.Id
local passed, failed = 0, 0

local function check(name: string, cond: boolean, detail: any?)
	if cond then
		passed += 1
		print(`[DestructionTest] PASS  {name}`)
	else
		failed += 1
		warn(`[DestructionTest] FAIL  {name}` .. (detail ~= nil and (" -> " .. tostring(detail)) or ""))
	end
end

-- ================= Part 1: VoxelGrid =================

local function hit(grid, x, y, z, power, dtype, radius)
	return grid:damageSphere(x + 0.5, y + 0.5, z + 0.5, radius or 0.9, power, dtype or "Blast")
end

do
	-- T1: pillar base destroyed -> upper pillar floats
	local g = VoxelGrid.new(8, 8, 8)
	g:fillBox(0, 0, 0, 7, 0, 7, Id.Bedrock)
	g:fillBox(3, 1, 3, 3, 4, 3, Id.Stone)
	local destroyed = hit(g, 3, 1, 3, 1000)
	check("T1 base cell destroyed", #destroyed == 1, #destroyed)
	local comps = g:findUnsupported(destroyed)
	check("T1 one floating component of 3 cells", #comps == 1 and #comps[1] == 3, #comps)

	-- T2/T3: bridge between two pillars (connectivity model)
	local b = VoxelGrid.new(8, 6, 4)
	b:fillBox(0, 0, 0, 7, 0, 3, Id.Bedrock)
	b:fillBox(1, 1, 1, 1, 3, 1, Id.Stone)
	b:fillBox(6, 1, 1, 6, 3, 1, Id.Stone)
	b:fillBox(2, 3, 1, 5, 3, 1, Id.Wood)
	local d1 = hit(b, 1, 1, 1, 1000)
	local c1 = b:findUnsupported(d1)
	check("T2 one-sided bridge still supported (documented limitation)", #c1 == 0, #c1)
	local d2 = hit(b, 6, 1, 1, 1000)
	local c2 = b:findUnsupported(d2)
	check("T3 both bases gone -> bridge+upper pillars (8 cells) float", #c2 == 1 and #c2[1] == 8, #c2 > 0 and #c2[1] or 0)

	-- T4: material durability (Blast 50 at cell center)
	local m = VoxelGrid.new(10, 3, 3)
	local mats = { Id.Wood, Id.Stone, Id.Metal, Id.Crystal, Id.Arcane }
	for i, mid in mats do
		m:setCell(m:index((i - 1) * 2, 1, 1) :: number, mid)
	end
	local expectDestroyed = { true, false, false, true, false }
	for i = 1, #mats do
		local d = hit(m, (i - 1) * 2, 1, 1, 50)
		check(`T4 {Materials.Defs[mats[i]].name} Blast50 destroyed={expectDestroyed[i]}`, (#d == 1) == expectDestroyed[i], #d)
	end
	-- second hit: stone (hp 10 left) dies, metal survives, arcane survives Blast
	check("T4 Stone dies on 2nd hit", #hit(m, 2, 1, 1, 50) == 1)
	check("T4 Metal survives 2nd hit", #hit(m, 4, 1, 1, 50) == 0)
	check("T4 Arcane survives Blast", #hit(m, 8, 1, 1, 50) == 0)
	check("T4 Arcane destroyed by Arcane", #hit(m, 8, 1, 1, 50, "Arcane") == 1)

	-- T5: crystal chain reaction
	local cr = VoxelGrid.new(6, 3, 3)
	cr:fillBox(1, 1, 1, 3, 1, 1, Id.Crystal)
	local dc = hit(cr, 1, 1, 1, 1000)
	local mid = cr:index(2, 1, 1) :: number
	check("T5 splash damages but does not kill neighbour", #dc == 1 and math.abs(cr.hp[mid] - 7) < 0.01, cr.hp[mid])
	local dc2 = hit(cr, 3, 1, 1, 1000)
	check("T5 second shatter chains through weakened crystal", #dc2 == 2, #dc2)

	-- T6: protection
	local p = VoxelGrid.new(4, 4, 4)
	p:fillBox(1, 1, 1, 1, 1, 1, Id.Stone)
	p:protectBox(1, 1, 1, 1, 1, 1)
	check("T6 protected cell takes no damage", #hit(p, 1, 1, 1, 1000) == 0)

	-- T7: snapshot/restore
	local r = VoxelGrid.new(4, 4, 4)
	r:fillBox(0, 0, 0, 3, 0, 3, Id.Bedrock)
	r:fillBox(1, 1, 1, 2, 2, 2, Id.Stone)
	r:snapshot()
	local before = r.solidCount
	hit(r, 1, 1, 1, 1000)
	check("T7 damage reduced solid count", r.solidCount < before)
	r:restore()
	check("T7 restore returns solid count", r.solidCount == before, r.solidCount)
	check("T7 restore returns hp", r.hp[r:index(1, 1, 1) :: number] == Materials.Defs[Id.Stone].maxHp)
end

-- ================= Part 2: arena integration =================

local VS = 3
local origin = Vector3.new(20, 0, -20)
local arena = DestructionService.new({
	origin = origin,
	voxelSize = VS,
	size = Vector3.new(32, 16, 32),
	maxDebris = 64,
	debrisLifetime = 2,
	name = "WV_TestArena",
})

local function V(x, y, z)
	return Vector3.new(x, y, z)
end
local function cellPos(x, y, z)
	return origin + V(x + 0.5, y + 0.5, z + 0.5) * VS
end
local function solidIn(x0, y0, z0, x1, y1, z1)
	local n = 0
	for z = z0, z1 do
		for y = y0, y1 do
			for x = x0, x1 do
				if arena.grid:get(x, y, z) ~= 0 then
					n += 1
				end
			end
		end
	end
	return n
end

arena:fillBox(V(0, 0, 0), V(31, 0, 31), Id.Bedrock)
arena:fillBox(V(0, 1, 0), V(31, 1, 31), Id.Stone) -- destructible terrain layer
-- Pillar (2x2 stone, y2..8) carrying a slab (y9)
arena:fillBox(V(4, 2, 4), V(5, 8, 5), Id.Stone)
arena:fillBox(V(2, 9, 2), V(7, 9, 7), Id.Stone)
-- Bridge: two towers (x10-11, x20-21; y2..6), wood deck y6 between them
arena:fillBox(V(10, 2, 10), V(11, 6, 11), Id.Stone)
arena:fillBox(V(20, 2, 10), V(21, 6, 11), Id.Stone)
arena:fillBox(V(12, 6, 10), V(19, 6, 11), Id.Wood)
-- Material samples, y2, z4, x = 24,26,28,30 ; arcane at (24,2,8)
arena:fillBox(V(24, 2, 4), V(24, 2, 4), Id.Wood)
arena:fillBox(V(26, 2, 4), V(26, 2, 4), Id.Stone)
arena:fillBox(V(28, 2, 4), V(28, 2, 4), Id.Metal)
arena:fillBox(V(30, 2, 4), V(30, 2, 4), Id.Crystal)
arena:fillBox(V(24, 2, 8), V(24, 2, 8), Id.Arcane)
-- Protected spawn zone with a stone block inside
arena:fillBox(V(1, 2, 28), V(1, 2, 28), Id.Stone)
arena:protectBox(V(0, 1, 27), V(3, 4, 30))

local tBuild = os.clock()
arena:build()
local buildTime = os.clock() - tBuild
local initial = arena:getStats()
print(`[DestructionTest] built: {initial.solidCells} cells, {initial.parts} parts in {string.format("%.2f", buildTime)}s`)
check("A0 surface-only rendering (parts < cells)", initial.parts < initial.solidCells, `{initial.parts}/{initial.solidCells}`)

-- A1: pillar base destroyed -> pillar + slab collapse
local pillarBefore = solidIn(4, 2, 4, 5, 8, 5) + solidIn(2, 9, 2, 7, 9, 7)
local t0 = os.clock()
-- centre = shared corner of the four base cells, i.e. cell-space (5, 2.5, 5)
arena:explode(origin + V(5, 2.5, 5) * VS, 4.5, 100, "Blast")
print(`[DestructionTest] explode took {string.format("%.1f", (os.clock() - t0) * 1000)} ms`)
local pillarAfter = solidIn(4, 2, 4, 5, 8, 5) + solidIn(2, 9, 2, 7, 9, 7)
check("A1 pillar+slab removed from grid after base destroyed", pillarBefore > 0 and pillarAfter == 0, `{pillarBefore}->{pillarAfter}`)

task.wait(arena.collapseDelay + 0.3)
local s1 = arena:getStats()
check("A1 debris active and within cap", s1.debris > 0 and s1.debris <= arena.maxDebris, s1.debris)

-- A2: bridge collapses when both supports are removed
local bridgeBefore = solidIn(10, 2, 10, 21, 6, 11)
arena:explode(origin + V(11, 2.5, 11) * VS, 4.5, 100, "Blast")
check("A2 one support hit: bridge still partly standing", solidIn(12, 6, 10, 19, 6, 11) > 0)
arena:explode(origin + V(21, 2.5, 11) * VS, 4.5, 100, "Blast")
local bridgeAfter = solidIn(12, 6, 10, 19, 6, 11) + solidIn(10, 3, 10, 11, 6, 11) + solidIn(20, 3, 10, 21, 6, 11)
check("A2 both supports hit: deck and upper towers collapse", bridgeBefore > 0 and bridgeAfter == 0, bridgeAfter)

-- A3: materials in the arena
local function matAt(x, y, z)
	return arena.grid:get(x, y, z)
end
for _, x in { 24, 26, 28, 30 } do
	arena:explode(cellPos(x, 2, 4), VS, 50, "Blast")
end
check("A3 wood destroyed by Blast50", matAt(24, 2, 4) == 0)
check("A3 stone survives first Blast50", matAt(26, 2, 4) == Id.Stone)
check("A3 metal survives Blast50", matAt(28, 2, 4) == Id.Metal)
check("A3 crystal destroyed by Blast50", matAt(30, 2, 4) == 0)
arena:explode(cellPos(24, 2, 8), VS, 50, "Blast")
check("A3 arcane survives Blast", matAt(24, 2, 8) == Id.Arcane)

-- A4: terrain crater, bedrock + protection
local floorBefore = solidIn(8, 1, 20, 16, 1, 28)
arena:explode(cellPos(12, 1, 24), 9, 200, "Blast")
check("A4 terrain layer cratered", solidIn(8, 1, 20, 16, 1, 28) < floorBefore)
check("A4 bedrock untouched", solidIn(8, 0, 20, 16, 0, 28) == 81)
arena:explode(cellPos(1, 2, 28), 9, 400, "Blast")
check("A4 protected spawn block survives", matAt(1, 2, 28) == Id.Stone)

-- A5: spam test — debris cap holds
for i = 1, 6 do
	arena:explode(cellPos(math.random(6, 25), 1, math.random(14, 26)), 12, 400, "Blast")
end
check("A5 debris never exceeds cap", arena:getStats().debris <= arena.maxDebris, arena:getStats().debris)

-- A6: debris expires
task.wait(arena.debrisLifetime * 1.3 + 1)
check("A6 debris expired and returned to pool", arena:getStats().debris == 0, arena:getStats().debris)

-- A7: reset
arena:reset()
local after = arena:getStats()
check("A7 reset restores solid cell count", after.solidCells == initial.solidCells, `{after.solidCells}/{initial.solidCells}`)
check("A7 reset restores part count", after.parts == initial.parts, `{after.parts}/{initial.parts}`)

print(`[DestructionTest] DONE  passed={passed} failed={failed}`)
_G.WVArena = arena -- for manual poking; may not be visible from the Studio command bar
