--[[
	PrototypeStructures.luau  (AI 3 — Stage 3 prototype builders; NOT final map geometry)
	Builds one pillar, one statue, one bridge, material samples and minimal static ground,
	using blueprint coordinates (docs/MAP_BLUEPRINT.md). Plain blocks/cylinders/balls.

	Setup: ModuleScript placed next to the Stage 3 test script (see that file's header).
	STATUS: UNTESTED.
]]

local ServerScriptService = game:GetService("ServerScriptService")
local Materials = require(ServerScriptService:WaitForChild("Destruction"):WaitForChild("Materials"))
local Id = Materials.Id
local defs = Materials.Defs

local GOLD = Color3.fromRGB(251, 191, 36)
local CYAN = Color3.fromRGB(34, 211, 238)

local P = {}

function P.ringPos(r: number, thetaDeg: number, y: number): Vector3
	local t = math.rad(thetaDeg)
	return Vector3.new(r * math.cos(t), y, r * math.sin(t))
end

local function newPart(size: Vector3, cf: CFrame, matId: number, color: Color3?, shape: Enum.PartType?)
	local part = Instance.new("Part")
	if shape then
		part.Shape = shape
	end
	local def = defs[matId]
	part.Size = size
	part.CFrame = cf
	part.Color = color or def.color
	part.Material = Enum.Material[def.robloxMaterial]
	part.Transparency = def.transparency
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- opts: { cylinder = true (size = diameter, height, diameter; stands upright) | ball = true, color = Color3 }
local function makeModel(id: string, size: Vector3, cf: CFrame, matId: number, opts)
	opts = opts or {}
	local shape, sz, cframe = nil, size, cf
	if opts.cylinder then
		shape = Enum.PartType.Cylinder
		sz = Vector3.new(size.Y, size.X, size.Z)
		cframe = cf * CFrame.Angles(0, 0, math.rad(90))
	elseif opts.ball then
		shape = Enum.PartType.Ball
	end
	local model = Instance.new("Model")
	model.Name = id
	local part = newPart(sz, cframe, matId, opts.color, shape)
	part.Name = "Primary"
	part.Parent = model
	model.PrimaryPart = part
	return model
end

-- Non-colliding decoration owned by a component (removed when the component breaks/falls).
local function addDecor(model: Model, size: Vector3, cf: CFrame, color: Color3, matId: number, upright: boolean?)
	local part = newPart(size, cf, matId, color, if upright then Enum.PartType.Cylinder else nil)
	if upright then
		part.Size = Vector3.new(size.Y, size.X, size.Z)
		part.CFrame = cf * CFrame.Angles(0, 0, math.rad(90))
	end
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Name = "Decor"
	part.Parent = model
end

local function add(graph, id: string, size: Vector3, cf: CFrame, matId: number, supports, opts, extra)
	local model = makeModel(id, size, cf, matId, opts)
	graph:addComponent({
		id = id,
		model = model,
		material = matId,
		supports = supports,
		maxReach = extra and extra.maxReach,
		fragments = extra and extra.fragments,
	})
	return model
end

-- ===== static ground (visual only; not destructible) =====
function P.buildStatic(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Static"
	folder.Parent = parent
	local function put(part)
		part.Parent = folder
		part.CanQuery = true
	end
	-- centre disc r=23 (protected centrepiece, extends 3 studs into the zone), top 1.32
	local centre = newPart(Vector3.new(3, 46, 46), CFrame.new(0, 1.32 - 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Id.MarbleGold, nil, Enum.PartType.Cylinder)
	put(centre)
	-- transition ring r 82..100 (48 blocks), top 1.32
	for k = 0, 47 do
		local th = k * 7.5
		local pos = P.ringPos(91, th, 1.32 - 1.5)
		put(newPart(Vector3.new(13, 3, 18), CFrame.lookAt(pos, pos + P.ringPos(1, th, 0)), Id.MarbleBlue))
	end
	-- walkway ring r 99..151 (48 blocks), top 0
	for k = 0, 47 do
		local th = k * 7.5
		local pos = P.ringPos(125, th, -1.5)
		put(newPart(Vector3.new(20, 3, 52), CFrame.lookAt(pos, pos + P.ringPos(1, th, 0)), Id.Marble))
	end
end

-- ===== pillar: plinth + 4 shaft sections + capital =====
-- pos = ground contact point (Y ignored, ground at Y=0). Returns ids in build order.
function P.buildPillar(graph, pos: Vector3, prefix: string)
	local base = CFrame.new(pos.X, 0, pos.Z)
	local ids = { prefix .. "plinth", prefix .. "s1", prefix .. "s2", prefix .. "s3", prefix .. "s4", prefix .. "cap" }
	add(graph, ids[1], Vector3.new(9, 3, 9), base * CFrame.new(0, 1.5, 0), Id.Marble, { "ground" })
	for i = 1, 4 do
		local m = add(graph, ids[i + 1], Vector3.new(4.6, 7, 4.6), base * CFrame.new(0, 3 + 3.5 + (i - 1) * 7, 0),
			Id.Marble, { ids[i] }, { cylinder = true, color = Color3.fromRGB(30, 58, 138) })
		if i == 2 then
			addDecor(m, Vector3.new(5.4, 0.8, 5.4), base * CFrame.new(0, 13.5, 0), GOLD, Id.MarbleGold, true)
		end
	end
	local cap = add(graph, ids[6], Vector3.new(8.6, 3, 8.6), base * CFrame.new(0, 32.5, 0), Id.Marble, { ids[5] })
	addDecor(cap, Vector3.new(2.6, 2.6, 2.6), base * CFrame.new(0, 35.3, 0), CYAN, Id.MarbleCyan)
	return ids
end

-- ===== statue: 2 pedestal pieces, torso, head, 2 arms, 2 wings, spear =====
function P.buildStatue(graph, pos: Vector3, prefix: string, lookAt: Vector3)
	local base = CFrame.lookAt(Vector3.new(pos.X, 0, pos.Z), Vector3.new(lookAt.X, 0, lookAt.Z))
	local ids = {
		ped1 = prefix .. "ped1", ped2 = prefix .. "ped2", torso = prefix .. "torso", head = prefix .. "head",
		armL = prefix .. "armL", armR = prefix .. "armR", wingL = prefix .. "wingL", wingR = prefix .. "wingR",
		spear = prefix .. "spear",
	}
	add(graph, ids.ped1, Vector3.new(7, 3, 7), base * CFrame.new(0, 1.5, 0), Id.Marble, { "ground" })
	local ped2 = add(graph, ids.ped2, Vector3.new(5.4, 1.2, 5.4), base * CFrame.new(0, 3.6, 0), Id.Marble, { ids.ped1 })
	addDecor(ped2, Vector3.new(5.8, 0.3, 5.8), base * CFrame.new(0, 4.3, 0), GOLD, Id.MarbleGold)
	add(graph, ids.torso, Vector3.new(3.8, 8, 2.8), base * CFrame.new(0, 8.2, 0), Id.Marble, { ids.ped2 })
	local head = add(graph, ids.head, Vector3.new(2.6, 2.6, 2.6), base * CFrame.new(0, 13.5, 0), Id.Marble, { ids.torso },
		{ ball = true })
	addDecor(head, Vector3.new(4, 0.3, 4), base * CFrame.new(0, 15.6, 0), CYAN, Id.MarbleCyan, true)
	add(graph, ids.armL, Vector3.new(1, 4.4, 1), base * CFrame.new(-2.9, 9.5, 0), Id.Marble, { ids.torso })
	add(graph, ids.armR, Vector3.new(1, 4.4, 1), base * CFrame.new(2.9, 9.5, 0), Id.Marble, { ids.torso })
	add(graph, ids.wingL, Vector3.new(0.5, 9, 5), base * CFrame.new(-2.6, 10.5, 1.6) * CFrame.Angles(0, 0, math.rad(20)),
		Id.Marble, { ids.torso })
	add(graph, ids.wingR, Vector3.new(0.5, 9, 5), base * CFrame.new(2.6, 10.5, 1.6) * CFrame.Angles(0, 0, math.rad(-20)),
		Id.Marble, { ids.torso })
	add(graph, ids.spear, Vector3.new(0.5, 15, 0.5), base * CFrame.new(3.6, 10.5, -0.4), Id.Metal, { ids.armR })
	return ids
end

-- ===== bridge (E gateway, along +X): abutment, 8 deck segments, 2 pylons (2 sections each), end tower =====
-- Deck top Y=30. Deck segments: maxReach = 1 with neighbour links of cost 1 (cantilever of one segment).
function P.buildBridge(graph, prefix: string)
	local ids = {
		abut = prefix .. "abut", tower = prefix .. "T",
		p1a = prefix .. "P1a", p1b = prefix .. "P1b", p2a = prefix .. "P2a", p2b = prefix .. "P2b",
		deck = {},
	}
	for i = 0, 7 do
		ids.deck[i] = prefix .. "d" .. i
	end
	add(graph, ids.abut, Vector3.new(10, 30, 14), CFrame.new(145, 15, 0), Id.Marble, { "ground" })
	add(graph, ids.tower, Vector3.new(20, 60, 20), CFrame.new(244, 0, 0), Id.Marble, { "ground" })
	for _, x in { 185, 215 } do
		local a = if x == 185 then ids.p1a else ids.p2a
		local b = if x == 185 then ids.p1b else ids.p2b
		add(graph, a, Vector3.new(4, 20, 4), CFrame.new(x, 0, 0), Id.Marble, { "ground" }, { cylinder = true })
		add(graph, b, Vector3.new(4, 18.5, 4), CFrame.new(x, 19.25, 0), Id.Marble, { a }, { cylinder = true })
	end
	for i = 0, 7 do
		local x = 155 + 10 * i
		local supports = {}
		if i == 0 then supports[#supports + 1] = ids.abut end
		if i == 3 then supports[#supports + 1] = ids.p1b end
		if i == 6 then supports[#supports + 1] = ids.p2b end
		if i == 7 then supports[#supports + 1] = ids.tower end
		if i > 0 then supports[#supports + 1] = { id = ids.deck[i - 1], cost = 1 } end
		if i < 7 then supports[#supports + 1] = { id = ids.deck[i + 1], cost = 1 } end
		local m = add(graph, ids.deck[i], Vector3.new(10, 1.5, 14), CFrame.new(x, 29.25, 0), Id.Marble, supports, nil,
			{ maxReach = 1 })
		for _, z in { -6.7, 6.7 } do
			addDecor(m, Vector3.new(10, 0.6, 0.6), CFrame.new(x, 30.3, z), GOLD, Id.MarbleGold)
		end
	end
	return ids
end

-- ===== material samples on the north walkway: Wood, Marble, Metal cubes (4x4x4) =====
function P.buildSamples(graph, prefix: string)
	local ids = { wood = prefix .. "wood", marble = prefix .. "marble", metal = prefix .. "metal" }
	add(graph, ids.wood, Vector3.new(4, 4, 4), CFrame.new(-10, 2, -125), Id.Wood, { "ground" })
	add(graph, ids.marble, Vector3.new(4, 4, 4), CFrame.new(0, 2, -125), Id.Marble, { "ground" })
	add(graph, ids.metal, Vector3.new(4, 4, 4), CFrame.new(10, 2, -125), Id.Metal, { "ground" })
	return ids
end

return P
