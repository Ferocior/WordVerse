--[[
	StructureConverter.luau  (AI 3 — Destruction, Stage 5)
	Converts an already-built map (e.g. ArenaBuilder's Workspace.Arena) into StructureGraph components so that
	everything in the playable arena is destructible EXCEPT THE GROUND (docs/MAP_BLUEPRINT.md, override 2026-12-11).

	StructureConverter.convert(root, graph, opts?) -> stats   (server-only; YIELDS with task.wait every ~400 parts)
		root   : Instance whose descendants are scanned (skips folders Scenery, Barriers, SpawnPads, FloorZone)
		graph  : StructureGraph (components are added to it)
		opts.extraStatic : { [name]=true }  additional part names to treat as indestructible ground
	stats = { components, static, decorAttached, waterfalls, supportsBelow, supportsWeak, orphans }

	Rules
	  * Static ground (never destructible): exact names / prefixes in STATIC_* below (walkway, steps, platform rim/centre,
	    star, entrance plates, forecourt bases). Anything with bottom Y <= 0.35 is ALSO treated as resting on ground.
	  * A collidable Part becomes one component. A Model (e.g. magic crystals) becomes one component (PrimaryPart or its
	    largest Part). CanCollide=false parts ("decor") are attached to the smallest component whose box contains them;
	    decor inside a static part stays static. "Waterfall" sheets in Scenery attach to the nearest "Spout" component, so
	    they vanish when the spout breaks.
	  * Supports (derived from axis-aligned box contact, tolerance 0.4 studs):
	      tier 1: components/static parts whose centre is below this one and touch it  -> cost 0
	      tier 2: any touching component (hanging things)                               -> cost 1
	      tier 3: none found -> treated as resting on ground ("orphan", counted; usually decor-like floaters)
	  * Material from Roblox Material: Marble->Marble, Metal->Metal, Neon/Glass/Ice->Crystal, Wood/Fabric/Grass/Leaf->Wood,
	    everything else->Stone. hpScale = clamp(smallest dimension / 2, 1, 6).

	LIMITS: AABB contact is approximate for rotated/curved parts (cylinders, arches); the result is not a physics
	simulation. Part count / performance is UNMEASURED.   STATUS: Implemented, UNTESTED.
]]

local Materials = require(script.Parent.Materials)
local Id = Materials.Id

local StructureConverter = {}

local CELL = 12
local TOL = 0.4

local STATIC_EXACT = {
	Floor = true, StepOuter = true, StepInner = true, StepGoldOuter = true, StepGoldInner = true,
	PlatformFallback = true, Crack = true,
}
local STATIC_PREFIX = { "Walk", "PlatEdge", "PlatRim", "PlatGold", "PlatCenter", "StarRay", "StarGlow", "StarCore", "EntrancePlate", "EntranceGem" }
local STATIC_SUFFIX = { "CourtBase", "CourtTile", "CourtGold" }
local SKIP_FOLDERS = { Scenery = true, Barriers = true, SpawnPads = true, FloorZone = true }

local function isStaticName(name: string, extra): boolean
	if STATIC_EXACT[name] or (extra and extra[name]) then
		return true
	end
	for _, p in STATIC_PREFIX do
		if string.sub(name, 1, #p) == p then
			return true
		end
	end
	for _, s in STATIC_SUFFIX do
		if string.sub(name, -#s) == s then
			return true
		end
	end
	return false
end

local function materialId(m: Enum.Material): number
	if m == Enum.Material.Marble then
		return Id.Marble
	elseif m == Enum.Material.Metal or m == Enum.Material.CorrodedMetal or m == Enum.Material.DiamondPlate then
		return Id.Metal
	elseif m == Enum.Material.Neon or m == Enum.Material.Glass or m == Enum.Material.Ice then
		return Id.Crystal
	elseif m == Enum.Material.Wood or m == Enum.Material.WoodPlanks or m == Enum.Material.Fabric
		or m == Enum.Material.Grass or m == Enum.Material.LeafyGrass then
		return Id.Wood
	end
	return Id.Stone
end

local function box(cf: CFrame, size: Vector3)
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	local hx = (math.abs(x.X) * size.X + math.abs(y.X) * size.Y + math.abs(z.X) * size.Z) / 2
	local hy = (math.abs(x.Y) * size.X + math.abs(y.Y) * size.Y + math.abs(z.Y) * size.Z) / 2
	local hz = (math.abs(x.Z) * size.X + math.abs(y.Z) * size.Y + math.abs(z.Z) * size.Z) / 2
	local p = cf.Position
	return { minX = p.X - hx, maxX = p.X + hx, minY = p.Y - hy, maxY = p.Y + hy, minZ = p.Z - hz, maxZ = p.Z + hz, cx = p.X, cy = p.Y, cz = p.Z }
end

local function cellKey(ix: number, iz: number): number
	return (ix + 4096) * 8192 + (iz + 4096)
end

local function touches(a, b, tol: number): boolean
	return math.min(a.maxX, b.maxX) - math.max(a.minX, b.minX) > -tol + 0.0
		and math.min(a.maxZ, b.maxZ) - math.max(a.minZ, b.minZ) > -tol
		and b.maxY >= a.minY - tol and b.minY <= a.maxY + tol
end

local function xzOverlap(a, b): boolean
	return math.min(a.maxX, b.maxX) - math.max(a.minX, b.minX) > 0.1
		and math.min(a.maxZ, b.maxZ) - math.max(a.minZ, b.minZ) > 0.1
end

local function volume(b): number
	return (b.maxX - b.minX) * (b.maxY - b.minY) * (b.maxZ - b.minZ)
end

function StructureConverter.convert(root: Instance, graph, opts)
	opts = opts or {}
	local stats = { components = 0, static = 0, decorAttached = 0, waterfalls = 0, supportsBelow = 0, supportsWeak = 0, orphans = 0 }

	-- 1. collect entries
	local entries = {} -- { inst, kind = "part"|"model", box, static, decor, id, decorList }
	local scenery
	local function skipped(inst: Instance): boolean
		local cur = inst.Parent
		while cur and cur ~= root do
			if cur:IsA("Folder") and SKIP_FOLDERS[cur.Name] then
				return true
			end
			cur = cur.Parent
		end
		return false
	end
	local waterfalls = {}
	for _, inst in root:GetDescendants() do
		if inst:IsA("Folder") and inst.Name == "Scenery" then
			scenery = inst
		end
	end
	if scenery then
		for _, inst in scenery:GetChildren() do
			if inst:IsA("BasePart") and inst.Name == "Waterfall" then
				waterfalls[#waterfalls + 1] = inst
			end
		end
	end

	local i = 0
	for _, inst in root:GetDescendants() do
		i += 1
		if i % 400 == 0 then
			task.wait()
		end
		if skipped(inst) then
			continue
		end
		local entry
		if inst:IsA("Model") then
			-- only top-most models (not nested inside another candidate model)
			local p = inst.Parent
			local nested = false
			while p and p ~= root do
				if p:IsA("Model") then
					nested = true
					break
				end
				p = p.Parent
			end
			if nested then
				continue
			end
			local primary = inst.PrimaryPart
			if not primary then
				local best, bestV = nil, -1
				for _, d in inst:GetDescendants() do
					if d:IsA("BasePart") then
						local v = d.Size.X * d.Size.Y * d.Size.Z
						if v > bestV then
							best, bestV = d, v
						end
					end
				end
				primary = best
				if primary then
					inst.PrimaryPart = primary
				end
			end
			if not primary then
				continue
			end
			local cf, size = inst:GetBoundingBox()
			entry = { inst = inst, kind = "model", box = box(cf, size), static = false, decor = false, primary = primary }
		elseif inst:IsA("BasePart") then
			if inst:FindFirstAncestorOfClass("Model") and inst:FindFirstAncestorOfClass("Model") ~= root then
				continue -- belongs to a model component
			end
			local static = isStaticName(inst.Name, opts.extraStatic)
			entry = {
				inst = inst, kind = "part", box = box(inst.CFrame, inst.Size), static = static,
				decor = (not inst.CanCollide) and not static, primary = inst,
			}
		end
		if entry then
			entries[#entries + 1] = entry
		end
	end

	-- 2. spatial hash over all entries
	local hash = {}
	local function insert(e)
		local b = e.box
		for ix = math.floor(b.minX / CELL), math.floor(b.maxX / CELL) do
			for iz = math.floor(b.minZ / CELL), math.floor(b.maxZ / CELL) do
				local k = cellKey(ix, iz)
				local bucket = hash[k]
				if not bucket then
					bucket = {}
					hash[k] = bucket
				end
				bucket[#bucket + 1] = e
			end
		end
	end
	for _, e in entries do
		insert(e)
	end
	local function neighbours(b, expand: number)
		local seen, list = {}, {}
		for ix = math.floor((b.minX - expand) / CELL), math.floor((b.maxX + expand) / CELL) do
			for iz = math.floor((b.minZ - expand) / CELL), math.floor((b.maxZ + expand) / CELL) do
				local bucket = hash[cellKey(ix, iz)]
				if bucket then
					for _, e in bucket do
						if not seen[e] then
							seen[e] = true
							list[#list + 1] = e
						end
					end
				end
			end
		end
		return list
	end

	-- 3. components: collidable parts + models (non-static, non-decor)
	local comps = {}
	for _, e in entries do
		if e.static then
			stats.static += 1
		elseif not e.decor then
			e.id = "c" .. (#comps + 1)
			e.decorList = {}
			comps[#comps + 1] = e
		end
	end

	-- 4. attach decor (CanCollide=false) to the smallest containing component; inside static ground it stays static
	local j = 0
	for _, e in entries do
		if not e.decor then
			continue
		end
		j += 1
		if j % 400 == 0 then
			task.wait()
		end
		local c = e.box
		local bestE, bestV = nil, math.huge
		for _, o in neighbours(c, 1.5) do
			if o ~= e and not o.decor then
				local b = o.box
				if c.cx >= b.minX - 1.5 and c.cx <= b.maxX + 1.5 and c.cy >= b.minY - 1.5 and c.cy <= b.maxY + 1.5
					and c.cz >= b.minZ - 1.5 and c.cz <= b.maxZ + 1.5 then
					local v = volume(b)
					if v < bestV then
						bestE, bestV = o, v
					end
				end
			end
		end
		if bestE and not bestE.static then
			table.insert(bestE.decorList, e.inst)
			stats.decorAttached += 1
		end -- else: stays static decor (on ground, or floating with nothing near)
	end

	-- waterfalls -> nearest Spout component
	for _, sheet in waterfalls do
		local top = sheet.Position + Vector3.new(0, sheet.Size.Y / 2, 0)
		local best, bestD = nil, 30
		for _, e in comps do
			if string.find(e.inst.Name, "Spout") then
				local d = (Vector3.new(e.box.cx, e.box.cy, e.box.cz) - top).Magnitude
				if d < bestD then
					best, bestD = e, d
				end
			end
		end
		if best then
			table.insert(best.decorList, sheet)
			stats.waterfalls += 1
		end
	end

	-- 5. supports
	for n, e in comps do
		if n % 200 == 0 then
			task.wait()
		end
		local a = e.box
		local supports, weak = {}, {}
		local grounded = a.minY <= 0.35
		for _, o in neighbours(a, TOL) do
			if o ~= e and not o.decor and touches(a, o.box, TOL) and (o.static or xzOverlap(a, o.box)) then
				if o.static then
					if o.box.cy < a.cy + 0.5 then
						grounded = true
					end
				elseif o.box.cy < a.cy - 0.01 then
					supports[#supports + 1] = o.id
				else
					weak[#weak + 1] = { id = o.id, cost = 1 }
				end
			end
		end
		local list = {}
		if grounded then
			list[#list + 1] = "ground"
		end
		for _, s in supports do
			list[#list + 1] = s
		end
		if #supports > 0 then
			stats.supportsBelow += 1
		elseif not grounded then
			if #weak > 0 then
				for _, w in weak do
					list[#list + 1] = w
				end
				stats.supportsWeak += 1
			else
				list[#list + 1] = "ground"
				stats.orphans += 1
			end
		end
		e.supports = list
	end

	-- 6. build models and register
	for n, e in comps do
		if n % 200 == 0 then
			task.wait()
		end
		local model
		if e.kind == "model" then
			model = e.inst
		else
			model = Instance.new("Model")
			model.Name = e.inst.Name
			e.inst.Parent = model
			model.PrimaryPart = e.inst
		end
		for _, d in e.decorList do
			d.Parent = model
		end
		local primary = model.PrimaryPart
		local s = primary.Size
		local minDim = math.min(s.X, s.Y, s.Z)
		graph:addComponent({
			id = e.id,
			model = model,
			material = materialId(primary.Material),
			supports = e.supports,
			hpScale = math.clamp(minDim / 2, 1, 6),
			fragments = (s.Magnitude > 9) and 6 or 3,
		})
		stats.components += 1
	end
	return stats
end

return StructureConverter
