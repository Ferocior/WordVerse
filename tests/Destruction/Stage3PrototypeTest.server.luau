--[[
	Stage3PrototypeTest.server.luau  (AI 3 — Destruction, Stage 3)

	SETUP (Studio / Studio Lite):
		ServerScriptService
			Destruction (Folder)
				Materials, VoxelGrid, DestructionService, StructureGraph, FloorZone, DestructionManager
				(ModuleScripts, from src/server/Destruction/)
			PrototypeStructures (ModuleScript)          <- tests/Destruction/PrototypeStructures.luau
			Stage3PrototypeTest (Script)                <- this file
	Press Play, open Output, look for "[Stage3]" lines.

	WHAT IS AUTOMATED: floor zone, material durability, pillar / statue / bridge support logic,
	protection sphere, debris cap + expiry, reset. Lines starting "MEASURED" are real numbers from
	THIS run; paste them into docs/TESTING_LOG.md. Nothing is "tested" until you have run it.

	WHAT IS NOT AUTOMATED: multiplayer replication. After the checks the script loops a demo
	(DEMO = true). Use Test > Clients and Servers > Start (2 players) and compare what both clients see.

	STATUS: written, NEVER RUN.
]]

local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Destruction = ServerScriptService:WaitForChild("Destruction")
local Materials = require(Destruction:WaitForChild("Materials"))
local StructureGraph = require(Destruction:WaitForChild("StructureGraph"))
local FloorZone = require(Destruction:WaitForChild("FloorZone"))
local DestructionManager = require(Destruction:WaitForChild("DestructionManager"))
local P = require(ServerScriptService:WaitForChild("PrototypeStructures"))

local DEMO = false -- true = automatic explosion loop (for watching replication on 2+ clients)
local FLOOR_SECTOR = nil -- e.g. {0, 90} to build one quadrant only
local Id = Materials.Id

local passed, failed = 0, 0
local function check(name: string, cond: boolean, detail: any?)
	if cond then
		passed += 1
		print(`[Stage3] PASS  {name}`)
	else
		failed += 1
		warn(`[Stage3] FAIL  {name}` .. (detail ~= nil and (" -> " .. tostring(detail)) or ""))
	end
end
local function setOf(list)
	local s = {}
	for _, v in list do
		s[v] = true
	end
	return s
end
local function timed(fn, ...)
	local t0 = os.clock()
	local a, b = fn(...)
	return (os.clock() - t0) * 1000, a, b
end

-- ===== build =====
local old = workspace:FindFirstChild("WV_Stage3")
if old then
	old:Destroy()
end
local root = Instance.new("Folder")
root.Name = "WV_Stage3"
root.Parent = workspace

-- Stage 4: real central arena if ServerScriptService.Map.CentralArena is installed, else Stage 3 placeholder ground
local arenaInfo
do
	local mapFolder = ServerScriptService:FindFirstChild("Map")
	local mod = mapFolder and mapFolder:FindFirstChild("CentralArena")
	if mod then
		arenaInfo = require(mod).build(root, { lighting = true })
		print(`MEASURED CentralArena static Parts: {arenaInfo.partCount}`)
	else
		P.buildStatic(root)
	end
end

local tBuild = os.clock()
local floor, info = FloorZone.create({ parent = root, voxelSize = 4, innerR = 20, outerR = 85, topY = 1.4, sectorDeg = FLOOR_SECTOR })
local floorBuildMs = (os.clock() - tBuild) * 1000
print(`MEASURED floor build: {info.tileCells} tile cells, {info.parts} Parts, {string.format("%.0f", floorBuildMs)} ms`)

local function newGraph(name)
	return StructureGraph.new({ arena = floor, parent = root, name = name })
end
local gPillar, gStatue, gBridge, gSamples = newGraph("Pillar"), newGraph("Statue"), newGraph("Bridge"), newGraph("Samples")

local pillarPos = P.ringPos(140, 30, 0)
local statuePos = P.ringPos(112, 30, 0)
local pillar = P.buildPillar(gPillar, pillarPos, "pil_")
local statue = P.buildStatue(gStatue, statuePos, "sta_", Vector3.zero)
local bridge = P.buildBridge(gBridge, "br_")
local samples = P.buildSamples(gSamples, "sm_")

local manager = DestructionManager.new({ floor = floor })
for _, g in { gPillar, gStatue, gBridge, gSamples } do
	manager:addGraph(g)
end

local function addPadSpheres()
	if arenaInfo then
		for _, pad in arenaInfo.pads do
			manager:addProtectedSphere(pad.Position, pad:GetAttribute("ProtectionRadius") or 14)
		end
	end
end
addPadSpheres()

local initialStats = manager:getStats()
local function resetGraphs()
	for _, g in { gPillar, gStatue, gBridge, gSamples } do
		g:reset()
	end
end

-- ===== initial state =====
check("G0 all graphs stable at build", #gPillar:finalize() == 0 and #gStatue:finalize() == 0
	and #gBridge:finalize() == 0 and #gSamples:finalize() == 0)
if arenaInfo then
	check("C1 12 spawn pads, tagged and protected", #arenaInfo.pads == 12 and arenaInfo.pads[1]:GetAttribute("SpawnPad") == true
		and arenaInfo.pads[1]:GetAttribute("ProtectionRadius") == 14)
	local r0 = Vector3.new(arenaInfo.pads[1].Position.X, 0, arenaInfo.pads[1].Position.Z).Magnitude
	check("C2 pads sit at r=125, outside the destructible floor", math.abs(r0 - 125) < 0.01, r0)
	check("C3 centrepiece ground has no destructible cells", floor:getMaterialAt(Vector3.new(0, 0, 0)) == 0)
end
check("F1 only tile cells render (Footing is invisible)", info.parts == info.tileCells, `{info.parts}/{info.tileCells}`)
check("F2 protected centre has no destructible cells", floor:getMaterialAt(Vector3.new(10, 0, 10)) == 0)
check("F2 combat floor has cells", floor:getMaterialAt(Vector3.new(45, 0, 25)) ~= 0)
check("F2 footing under tiles", floor:getMaterialAt(Vector3.new(45, -4, 25)) == Id.Footing)

-- ===== floor =====
do
	local before = floor:getStats().parts
	local ms, r = timed(function()
		return manager:explode(Vector3.new(45, 1.4, 25), 12, 300, "Blast")
	end)
	print(`MEASURED floor crater (r=12): {string.format("%.1f", ms)} ms, {r.floorCells} cells`)
	check("F3 crater removes tiles", r.floorCells > 0, r.floorCells)
	check("F3 Part count drops by destroyed cells", floor:getStats().parts == before - r.floorCells,
		`{before} -> {floor:getStats().parts}`)
	check("F3 footing survives crater", floor:getMaterialAt(Vector3.new(45, -4, 25)) == Id.Footing)

	local cell = Vector3.new(-44, -0.6, -24)
	manager:explode(cell, 4, 70, "Blast")
	check("F4 Marble tile survives 70 (hp 80)", floor:getMaterialAt(cell) ~= 0)
	manager:explode(cell, 4, 70, "Blast")
	check("F4 Marble tile dies on 2nd hit", floor:getMaterialAt(cell) == 0)

	local edge = Vector3.new(80, -0.6, 0) -- r = 80: platform-edge band, destructible
	manager:explode(edge, 4, 200, "Blast")
	check("F5 platform-edge band destructible", floor:getMaterialAt(edge) == 0)
end

-- ===== pillar =====
do
	local pil = gPillar
	local _, fell = pil:damage(pillar[2], 1e6)
	check("P1 destroying lowest shaft drops everything above (4)", #fell == 4, #fell)
	check("P1 only plinth remains", pil:aliveCount() == 1, pil:aliveCount())

	pil:reset()
	local decor = pil:getModel(pillar[3]):FindFirstChild("Decor")
	local ms, r = timed(function()
		return manager:explode(pillarPos + Vector3.new(0, 6.5, 0), 5, 300, "Blast")
	end)
	print(`MEASURED pillar explode: {string.format("%.1f", ms)} ms`)
	check("P2 explosion at base destroys 1 section, 4 fall", r.destroyed == 1 and r.fell == 4, `{r.destroyed}/{r.fell}`)
	task.wait(gPillar.collapseDelay + 0.4)
	check("P3 decor removed with its component", decor ~= nil and decor.Parent == nil)
	check("P3 falling pieces became debris within cap", floor:getStats().debris > 0 and floor:getStats().debris <= floor.maxDebris,
		floor:getStats().debris)

	pil:reset()
	manager:addProtectedSphere(pillarPos + Vector3.new(0, 15, 0), 40)
	local rp = manager:explode(pillarPos + Vector3.new(0, 6.5, 0), 5, 300, "Blast")
	check("P4 protection sphere blocks structure damage", rp.destroyed == 0 and pil:aliveCount() == 6)
	manager:clearProtectedSpheres()
	addPadSpheres()
end

-- ===== statue =====
do
	local st = gStatue
	local d, fell = st:damage(statue.armR, 1e6)
	check("S1 breaking an arm drops only the spear", #d == 1 and #fell == 1 and fell[1] == statue.spear, #fell)
	check("S1 rest of statue stands", st:aliveCount() == 7, st:aliveCount())

	st:reset()
	local _, fell2 = st:damage(statue.ped2, 1e6)
	check("S2 destroying upper pedestal topples the statue (7)", #fell2 == 7, #fell2)
	check("S2 only lower pedestal remains", st:aliveCount() == 1, st:aliveCount())
	check("S3 fragments spawned", floor:getStats().debris > 0)
end

-- ===== bridge =====
do
	local br = gBridge
	local d1, f1 = br:damage(bridge.p1b, 1e6)
	local s1 = setOf(f1)
	check("B1 pylon 1 destroyed: segments 2,3,4 collapse", #d1 == 1 and #f1 == 3 and s1[bridge.deck[2]] and s1[bridge.deck[3]]
		and s1[bridge.deck[4]], #f1)
	check("B1 abutment side and far side stay up", br:isAlive(bridge.deck[0]) and br:isAlive(bridge.deck[1])
		and br:isAlive(bridge.deck[5]) and br:isAlive(bridge.deck[6]))
	local _, f2 = br:damage(bridge.p2b, 1e6)
	check("B2 pylon 2 also destroyed: segment 5 collapses, 6 hangs from tower", #f2 == 1 and f2[1] == bridge.deck[5]
		and br:isAlive(bridge.deck[6]), #f2)

	br:reset()
	local ms, r = timed(function()
		return manager:explode(Vector3.new(185, 19.25, 0), 6, 400, "Blast")
	end)
	print(`MEASURED bridge explode: {string.format("%.1f", ms)} ms`)
	check("B3 explosion at pylon: 1 destroyed, 3 deck segments fall", r.destroyed == 1 and r.fell == 3, `{r.destroyed}/{r.fell}`)

	br:reset()
	local _, f3 = br:damage(bridge.abut, 1e6)
	check("B4 abutment destroyed: segments 0,1 collapse, 2 stays", #f3 == 2 and br:isAlive(bridge.deck[2]), #f3)
end

-- ===== material durability on components =====
do
	local wpos = Vector3.new(-10, 2, -125)
	local mpos = Vector3.new(0, 2, -125)
	local xpos = Vector3.new(10, 2, -125)
	local r1 = manager:explode(wpos, 3, 150, "Blast")
	check("M1 Wood dies to Blast 150", r1.destroyed == 1 and not gSamples:isAlive(samples.wood) and gSamples:isAlive(samples.marble))
	local r2 = manager:explode(mpos, 3, 150, "Blast")
	check("M2 Marble survives first hit with hp 90", r2.destroyed == 0 and math.abs(gSamples:getHp(samples.marble) - 90) < 0.01,
		gSamples:getHp(samples.marble))
	local r3 = manager:explode(mpos, 3, 150, "Blast")
	check("M3 Marble dies on second hit", r3.destroyed == 1)
	local r4 = manager:explode(xpos, 3, 150, "Blast")
	check("M4 Metal takes half Blast damage (hp 525)", r4.destroyed == 0 and math.abs(gSamples:getHp(samples.metal) - 525) < 0.01,
		gSamples:getHp(samples.metal))
end

-- ===== debris budget =====
do
	resetGraphs()
	local failedBefore = failed
	for i = 1, 12 do
		manager:explode(pillarPos + Vector3.new(0, 6.5, 0), 6, 400, "Blast")
		manager:explode(statuePos + Vector3.new(0, 3.6, 0), 6, 400, "Blast")
		manager:explode(Vector3.new(math.random(-60, 60), 1.4, math.random(-60, 60)), 12, 400, "Blast")
		resetGraphs()
		check(`D1.{i} debris <= cap`, floor:getStats().debris <= floor.maxDebris, floor:getStats().debris)
		if failed > failedBefore then break end
	end
	task.wait(floor.debrisLifetime * 1.3 + 1.5)
	check("D2 debris expires", floor:getStats().debris == 0, floor:getStats().debris)
end

-- ===== reset =====
do
	manager:explode(Vector3.new(45, 1.4, 25), 20, 400, "Blast")
	gBridge:damage(bridge.p1b, 1e6)
	local ms = timed(function()
		manager:reset()
	end)
	print(`MEASURED manager:reset (floor re-render, yields): {string.format("%.0f", ms)} ms`)
	local after = manager:getStats()
	check("R1 floor Parts restored", after.parts == initialStats.parts, `{after.parts}/{initialStats.parts}`)
	check("R1 floor solid cells restored", after.solidCells == initialStats.solidCells)
	check("R1 components restored", after.aliveComponents == initialStats.aliveComponents,
		`{after.aliveComponents}/{initialStats.aliveComponents}`)
	check("R1 debris cleared", after.debris == 0)
	check("R1 components have live models", gBridge:getModel(bridge.deck[3]) ~= nil and gPillar:getModel(pillar[6]) ~= nil)
end

-- ===== measurements (assumptions are listed separately in docs/STAGE3_PROTOTYPE.md) =====
do
	local sum, n = 0, 0
	local t0 = os.clock()
	while os.clock() - t0 < 3 do
		sum += RunService.Heartbeat:Wait()
		n += 1
	end
	print(`MEASURED idle Heartbeat avg: {string.format("%.2f", sum / n * 1000)} ms over {n} frames (Studio server)`)
	print(`MEASURED Lua memory: {string.format("%.1f", collectgarbage("count") / 1024)} MB`)
	print(`MEASURED workspace descendants: {#workspace:GetDescendants()}`)
	local s = manager:getStats()
	print(`MEASURED stats: parts={s.parts} solidCells={s.solidCells} components={s.aliveComponents} pooled={s.pooled}`)
end

print(`[Stage3] DONE  passed={passed} failed={failed}`)
_G.WVStage3 = { manager = manager, floor = floor }

-- ===== TEST-ONLY manual blasts (Stage3TestClient). NOT the production path: real abilities go through AI 2 =====
do
	local remote = Instance.new("RemoteEvent")
	remote.Name = "WV_TestBlast"
	remote.Parent = ReplicatedStorage
	local last, busy = {}, false
	remote.OnServerEvent:Connect(function(player, kind, pos)
		if type(kind) ~= "string" or typeof(pos) ~= "Vector3" or pos.X ~= pos.X or pos.Y ~= pos.Y or pos.Z ~= pos.Z then
			return
		end
		local now = os.clock()
		if now - (last[player] or 0) < 0.25 then
			return
		end
		last[player] = now
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or (root.Position - pos).Magnitude > 500 then
			return
		end
		if kind == "reset" then
			if not busy then
				busy = true
				manager:reset()
				busy = false
			end
		elseif kind == "small" then
			manager:explode(pos, 8, 150, "Blast", player)
		elseif kind == "big" then
			manager:explode(pos, 20, 400, "Blast", player)
		end
	end)
	Players.PlayerRemoving:Connect(function(pl)
		last[pl] = nil
	end)
	print("[Stage3] manual blasts ready: left click = small, right click = big, R = reset")
end

-- ===== multiplayer demo (observe on 2+ clients; replication is NOT asserted by this script) =====
if DEMO then
	while true do
		task.wait(6)
		manager:explode(Vector3.new(45, 1.4, 25), 12, 300, "Blast")
		task.wait(4)
		manager:explode(pillarPos + Vector3.new(0, 6.5, 0), 5, 300, "Blast")
		task.wait(5)
		manager:explode(Vector3.new(185, 19.25, 0), 6, 400, "Blast")
		task.wait(5)
		gStatue:damage(statue.ped2, 1e6)
		task.wait(6)
		manager:reset()
	end
end
