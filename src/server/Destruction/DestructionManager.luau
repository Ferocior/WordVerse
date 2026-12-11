--[[
	DestructionManager.luau  (AI 3 — Destruction, Stage 3, NEW)
	Single entry point for gameplay code (AI 2 abilities, AI 5 match system). Server-only.
	Owns: the floor arena (voxel), StructureGraphs, spawn-protection spheres.
	The floor arena's debris budget is shared with all graphs (graphs spawn debris through it).

	local manager = DestructionManager.new({ floor = floorArena })
	manager:addGraph(graph)
	manager:addProtectedSphere(Vector3, radius)      -- structures inside are never damaged
	manager:explode(pos, radius, power, "Blast", sourcePlayer) -> { floorCells, destroyed, fell }
	manager:reset()                                  -- yields (floor re-render)
	manager:getStats()

	explode() clamps radius/power and rejects NaN/non-numbers but DOES NOT authorize the caller.
	LIMITATION: protection spheres apply to structures only; the floor zone is far from spawn pads.

	STATUS: Implemented, UNTESTED.
]]

local DestructionManager = {}
local Manager = {}
Manager.__index = Manager

function DestructionManager.new(config)
	local self = setmetatable({}, Manager)
	self.floor = config.floor
	self.graphs = {}
	self.spheres = {}
	self._conns = {}
	self._explodedBE = Instance.new("BindableEvent")
	self._collapsedBE = Instance.new("BindableEvent")
	-- Exploded(worldPos, radiusStuds, result: {floorCells, destroyed, fell}, source)
	self.Exploded = self._explodedBE.Event
	-- Collapsed(centerPos, count) — forwarded from the floor arena and every StructureGraph
	self.Collapsed = self._collapsedBE.Event
	self._conns[#self._conns + 1] = self.floor.Collapsed:Connect(function(pos, count)
		self._collapsedBE:Fire(pos, count)
	end)
	return self
end

function Manager:addGraph(graph)
	self.graphs[#self.graphs + 1] = graph
	self._conns[#self._conns + 1] = graph.Collapsed:Connect(function(pos, count)
		self._collapsedBE:Fire(pos, count)
	end)
end

function Manager:addProtectedSphere(center: Vector3, radius: number)
	self.spheres[#self.spheres + 1] = { center = center, radius = radius }
end

function Manager:clearProtectedSpheres()
	table.clear(self.spheres)
end

function Manager:isProtected(pos: Vector3): boolean
	for _, s in self.spheres do
		if (pos - s.center).Magnitude <= s.radius then
			return true
		end
	end
	return false
end

function Manager:explode(worldPos: Vector3, radiusStuds: number, power: number, damageType: string?, source: any?)
	if typeof(worldPos) ~= "Vector3" or type(radiusStuds) ~= "number" or type(power) ~= "number" then
		return nil
	end
	if radiusStuds ~= radiusStuds or power ~= power or worldPos.X ~= worldPos.X then
		return nil
	end
	local floor = self.floor
	radiusStuds = math.clamp(radiusStuds, 0, floor.maxRadius)
	power = math.clamp(power, 0, floor.maxPower)
	if radiusStuds <= 0 or power <= 0 then
		return { floorCells = 0, destroyed = 0, fell = 0 }
	end

	local result = { floorCells = 0, destroyed = 0, fell = 0 }
	result.floorCells = floor:explode(worldPos, radiusStuds, power, damageType, source) or 0

	local protectedFn = function(pos: Vector3)
		return self:isProtected(pos)
	end
	for _, g in self.graphs do
		local d, f = g:explode(worldPos, radiusStuds, power, damageType, protectedFn)
		result.destroyed += #d
		result.fell += #f
	end
	self._explodedBE:Fire(worldPos, radiusStuds, result, source)
	return result
end

function Manager:reset()
	for _, g in self.graphs do
		g:reset()
	end
	self.floor:reset() -- also clears shared debris
end

function Manager:getStats()
	local stats = self.floor:getStats()
	local comps = 0
	for _, g in self.graphs do
		comps += g:aliveCount()
	end
	stats.aliveComponents = comps
	return stats
end

function Manager:destroy()
	for _, c in self._conns do
		c:Disconnect()
	end
	self._conns = {}
	self._explodedBE:Destroy()
	self._collapsedBE:Destroy()
	for _, g in self.graphs do
		g:destroy()
	end
	self.graphs = {}
	self.floor:destroy()
end

return DestructionManager
