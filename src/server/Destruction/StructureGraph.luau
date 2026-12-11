--[[
	StructureGraph.luau  (AI 3 — Destruction, Stage 3, NEW)
	Component-based destruction for authored architecture (pillars, statues, bridges, towers).
	Reuses Materials (durability, damage-type multipliers) and the DestructionService arena's
	shared debris budget (arena:spawnDebris / arena:spawnFragments). Server-only.

	A component = a Model with a PrimaryPart (+ optional decor Parts) with material, HP and supports.
	supports: list of
		"ground"                      -> rests on indestructible ground (cost 0)
		"<componentId>"               -> rests on that component (cost 0)
		{ id = "<id>", cost = n }     -> weaker link (cantilever): costs n
		{ ground = true, cost = n }
	Stability: each live component's cost = min over live supports of (support cost + link cost),
	where ground = 0. A component FALLS if cost == inf or cost > maxReach (default inf).
	Falling components cannot support others (iterated until stable).
	Bridge deck segments use maxReach = 1 and neighbour links of cost 1 (cantilever of one segment).

	STATUS: Implemented, UNTESTED.
]]

local Materials = require(script.Parent.Materials)
local defs = Materials.Defs

local StructureGraph = {}
StructureGraph.__index = StructureGraph

export type Spec = {
	id: string,
	model: Model,
	material: number,
	supports: { any },
	maxReach: number?,
	hpScale: number?,
	fragments: number?,
}

local function normalize(list: { any }): { any }
	local out = {}
	for _, e in list do
		if e == "ground" then
			out[#out + 1] = { ground = true, cost = 0 }
		elseif type(e) == "string" then
			out[#out + 1] = { id = e, cost = 0 }
		elseif e.ground then
			out[#out + 1] = { ground = true, cost = e.cost or 0 }
		else
			out[#out + 1] = { id = e.id, cost = e.cost or 0 }
		end
	end
	return out
end

-- config: { arena = DestructionService arena (debris sink), parent = Instance?, name = string?,
--           hpScale = number? (default 3), collapseDelay = number? (default 0.35) }
function StructureGraph.new(config)
	local self = setmetatable({}, StructureGraph)
	self.arena = config.arena
	self.hpScale = config.hpScale or 3
	self.collapseDelay = config.collapseDelay or 0.35
	self.nodes = {}
	self.count = 0
	self.epoch = 0

	local folder = Instance.new("Folder")
	folder.Name = config.name or "StructureGraph"
	folder.Parent = config.parent or workspace
	self.folder = folder

	self._be = Instance.new("BindableEvent")
	-- ComponentDestroyed(id: string, reason: "damage" | "support")
	self.ComponentDestroyed = self._be.Event
	self._collapsedBE = Instance.new("BindableEvent")
	-- Collapsed(centerPos: Vector3, count: number) — fired when unsupported components are released
	self.Collapsed = self._collapsedBE.Event
	return self
end

function StructureGraph:addComponent(spec: Spec)
	assert(not self.nodes[spec.id], "duplicate component id " .. spec.id)
	assert(spec.model.PrimaryPart, "component model needs a PrimaryPart: " .. spec.id)
	local def = defs[spec.material]
	local maxHp = def.maxHp * (spec.hpScale or self.hpScale)
	local template = spec.model:Clone()
	template.Parent = nil
	spec.model.Parent = self.folder
	self.nodes[spec.id] = {
		id = spec.id,
		material = spec.material,
		maxHp = maxHp,
		hp = maxHp,
		supports = normalize(spec.supports),
		maxReach = spec.maxReach or math.huge,
		fragments = spec.fragments or 4,
		alive = true,
		bound = spec.model.PrimaryPart.Size.Magnitude / 2, -- bounding-sphere radius for cheap blast culling
		live = spec.model,
		template = template,
	}
	self.count += 1
end

-- Validates support ids and reports components that would already fall. Does not change state.
function StructureGraph:finalize(): { string }
	for id, n in self.nodes do
		for _, e in n.supports do
			if e.id and not self.nodes[e.id] then
				warn(`[StructureGraph] {id} references unknown support {e.id}`)
			end
		end
	end
	return self:_solve()
end

-- Pure computation: returns ids that fall given current `alive` flags (does not mutate nodes).
function StructureGraph:_solve(): { string }
	local nodes = self.nodes
	local alive = {}
	for id, n in nodes do
		if n.alive then
			alive[id] = true
		end
	end
	local fell = {}
	while true do
		local cost = {}
		for id in alive do
			cost[id] = math.huge
		end
		local changed, guard = true, 0
		while changed and guard <= self.count + 1 do
			changed = false
			guard += 1
			for id in alive do
				local best = cost[id]
				for _, e in nodes[id].supports do
					local c
					if e.ground then
						c = e.cost
					elseif alive[e.id] then
						c = cost[e.id] + e.cost
					end
					if c and c < best then
						best = c
					end
				end
				if best < cost[id] then
					cost[id] = best
					changed = true
				end
			end
		end
		local failed = {}
		for id in alive do
			local c = cost[id]
			if c == math.huge or c > nodes[id].maxReach then
				failed[#failed + 1] = id
			end
		end
		if #failed == 0 then
			break
		end
		for _, id in failed do
			alive[id] = nil
			fell[#fell + 1] = id
		end
	end
	return fell
end

-- Chunks per axis scale with component size (~6 studs each), total capped so big blocks break into
-- a handful of large pieces instead of dust. Small components skip chunking (fragments only).
local MAX_CHUNKS = 12
local function chunkDims(size: Vector3): (number, number, number)
	local dx = math.clamp(math.round(size.X / 6), 1, 3)
	local dy = math.clamp(math.round(size.Y / 6), 1, 3)
	local dz = math.clamp(math.round(size.Z / 6), 1, 3)
	while dx * dy * dz > MAX_CHUNKS do
		if dx >= dy and dx >= dz then
			dx -= 1
		elseif dy >= dz then
			dy -= 1
		else
			dz -= 1
		end
	end
	return dx, dy, dz
end

function StructureGraph:_breakVisual(node)
	local model = node.live
	if not model then
		return
	end
	node.live = nil
	local primary = model.PrimaryPart
	if primary then
		local s = primary.Size
		local center = primary.Position
		local dx, dy, dz = chunkDims(s)
		if dx * dy * dz > 1 then
			local cs = Vector3.new(s.X / dx, s.Y / dy, s.Z / dz)
			local origin = primary.CFrame
			for ix = 1, dx do
				for iy = 1, dy do
					for iz = 1, dz do
						if self.arena:debrisBudget() <= 0 then
							break
						end
						local chunk = primary:Clone()
						chunk:ClearAllChildren()
						chunk.Shape = Enum.PartType.Block
						chunk.Size = cs
						chunk.CFrame = origin * CFrame.new((ix - 0.5) * cs.X - s.X / 2, (iy - 0.5) * cs.Y - s.Y / 2, (iz - 0.5) * cs.Z - s.Z / 2)
						chunk.Anchored = true
						chunk.Parent = self.folder
						local dir = chunk.Position - center
						dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.yAxis
						self.arena:spawnDebris(chunk, dir, 0.6, true) -- destroyed if over budget
					end
				end
			end
		end
		local size = math.clamp(math.min(s.X, s.Y, s.Z) / 3, 0.6, 2.5)
		self.arena:spawnFragments(center, node.material, node.fragments, size)
	end
	model:Destroy()
end

function StructureGraph:_dropVisual(node)
	local model = node.live
	if not model then
		return
	end
	node.live = nil
	local primary = model.PrimaryPart
	if primary then
		primary.Parent = self.folder -- detach from the model so only the primary Part falls
		self.arena:spawnDebris(primary, Vector3.yAxis, 0, true)
	end
	model:Destroy() -- removes decor Parts
end

-- destroyedIds: components whose HP reached 0. Returns destroyedIds, fellIds.
function StructureGraph:_resolve(destroyedIds: { string })
	for _, id in destroyedIds do
		self.nodes[id].alive = false
	end
	local fell = self:_solve()
	for _, id in fell do
		self.nodes[id].alive = false
	end

	for _, id in destroyedIds do
		self:_breakVisual(self.nodes[id])
		self._be:Fire(id, "damage")
	end
	if #fell > 0 then
		local epoch = self.epoch
		task.delay(self.collapseDelay, function()
			if epoch ~= self.epoch then
				return -- reset in the meantime
			end
			local sum, n = Vector3.zero, 0
			for _, id in fell do
				local m = self.nodes[id].live
				if m and m.PrimaryPart then
					sum += m.PrimaryPart.Position
					n += 1
				end
			end
			for _, id in fell do
				self:_dropVisual(self.nodes[id])
			end
			if n > 0 then
				self._collapsedBE:Fire(sum / n, #fell)
			end
		end)
		for _, id in fell do
			self._be:Fire(id, "support")
		end
	end
	return destroyedIds, fell
end

-- Direct damage to one component (used by tests and by targeted abilities).
function StructureGraph:damage(id: string, amount: number, damageType: string?)
	local n = self.nodes[id]
	if not n or not n.alive then
		return {}, {}
	end
	local def = defs[n.material]
	if def.indestructible then
		return {}, {}
	end
	n.hp -= amount * Materials.multiplier(def, damageType or "Blast")
	if n.hp <= 0 then
		return self:_resolve({ id })
	end
	return {}, {}
end

--[[
	Spherical explosion. Damage uses the distance from the blast centre to the component's
	bounding box (cylinders/balls are approximated by their box), same falloff formula as the voxel grid:
		damage = power * (1 - (d/r)^2) * materialMultiplier
	isProtected(pos): optional predicate; components whose primary Part position is protected are skipped.
	Returns destroyedIds, fellIds.
]]
function StructureGraph:explode(worldPos: Vector3, radius: number, power: number, damageType: string?, isProtected: ((Vector3) -> boolean)?)
	if radius <= 0 or power <= 0 then
		return {}, {}
	end
	local dtype = damageType or "Blast"
	local destroyed = {}
	for id, n in self.nodes do
		if n.alive and n.live then
			local primary = n.live.PrimaryPart
			-- cheap cull first: with hundreds of components most are nowhere near the blast
			if (primary.Position - worldPos).Magnitude <= radius + n.bound
				and not (isProtected and isProtected(primary.Position)) then
				local def = defs[n.material]
				if not def.indestructible then
					local lp = primary.CFrame:PointToObjectSpace(worldPos)
					local half = primary.Size / 2
					local clamped = Vector3.new(
						math.clamp(lp.X, -half.X, half.X),
						math.clamp(lp.Y, -half.Y, half.Y),
						math.clamp(lp.Z, -half.Z, half.Z)
					)
					local d = (lp - clamped).Magnitude
					if d <= radius then
						local dmg = power * (1 - (d / radius) ^ 2) * Materials.multiplier(def, dtype)
						if dmg > 0 then
							n.hp -= dmg
							if n.hp <= 0 then
								destroyed[#destroyed + 1] = id
							end
						end
					end
				end
			end
		end
	end
	if #destroyed == 0 then
		return {}, {}
	end
	return self:_resolve(destroyed)
end

function StructureGraph:isAlive(id: string): boolean
	local n = self.nodes[id]
	return n ~= nil and n.alive
end

function StructureGraph:getHp(id: string): number?
	local n = self.nodes[id]
	return n and n.hp
end

function StructureGraph:aliveCount(): number
	local c = 0
	for _, n in self.nodes do
		if n.alive then
			c += 1
		end
	end
	return c
end

function StructureGraph:getModel(id: string): Model?
	local n = self.nodes[id]
	return n and n.live
end

-- Restores every component from its template (yields nothing; cheap for prototype sizes).
function StructureGraph:reset()
	self.epoch += 1
	for _, n in self.nodes do
		if n.live then
			n.live:Destroy()
		end
		local fresh = n.template:Clone()
		fresh.Parent = self.folder
		n.live = fresh
		n.alive = true
		n.hp = n.maxHp
	end
end

function StructureGraph:destroy()
	self.epoch += 1
	self.folder:Destroy()
	for _, n in self.nodes do
		n.template:Destroy()
	end
	self.nodes = {}
	self._be:Destroy()
	self._collapsedBE:Destroy()
end

return StructureGraph
