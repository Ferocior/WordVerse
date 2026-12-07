--[[
	DestructionService.luau  (AI 3 — Destruction)
	Server-only. Renders a VoxelGrid as surface Parts, applies damage, collapses unsupported
	structures, manages capped/pooled debris, and resets the arena.

	Usage (server):
		local DestructionService = require(path.Destruction.DestructionService)
		local arena = DestructionService.new({
			origin = Vector3.new(0, 0, 0),   -- world position of the min corner of cell (0,0,0)
			voxelSize = 3,                    -- studs per voxel
			size = Vector3.new(32, 16, 32),   -- grid size in cells
		})
		arena:fillBox(Vector3.new(0,0,0), Vector3.new(31,0,31), Materials.Id.Bedrock)
		arena:build()                         -- snapshot + render
		arena:explode(worldPos, radiusStuds, power, "Blast", sourcePlayer)
		arena:reset()                         -- restore snapshot (yields)
		arena:destroy()

	Dependencies: Materials, VoxelGrid (siblings). Replication: all voxel Parts are server-owned
	Instances; Roblox replicates creation/removal. No client authority.

	STATUS: Implemented, UNTESTED in Roblox.
]]

local RunService = game:GetService("RunService")
local PhysicsService = game:GetService("PhysicsService")

local Materials = require(script.Parent.Materials)
local VoxelGrid = require(script.Parent.VoxelGrid)

local defs = Materials.Defs

local DEBRIS_GROUP = "WVDebris"
local POOL_CAP = 2048

local groupReady = false
local function ensureDebrisGroup()
	if groupReady then
		return
	end
	groupReady = true
	pcall(function()
		PhysicsService:RegisterCollisionGroup(DEBRIS_GROUP)
	end)
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(DEBRIS_GROUP, DEBRIS_GROUP, false)
	end)
end

local DestructionService = {}
local Arena = {}
Arena.__index = Arena

export type Config = {
	origin: Vector3?,
	voxelSize: number?,
	size: Vector3,
	parent: Instance?,
	name: string?,
	maxDebris: number?,
	debrisLifetime: number?,
	maxRadiusStuds: number?,
	maxPower: number?,
	collapseDelay: number?,
	maxCollapseCells: number?,
}

function DestructionService.new(config: Config)
	ensureDebrisGroup()
	local self = setmetatable({}, Arena)

	self.voxelSize = config.voxelSize or 3
	self.origin = config.origin or Vector3.zero
	self.grid = VoxelGrid.new(config.size.X, config.size.Y, config.size.Z)

	self.parts = {} -- idx -> Part (surface voxels only)
	self.pool = {} -- recycled Parts (Parent = nil)
	self.debris = {} -- { {part=, expire=} }
	self.epoch = 0 -- bumped on reset to cancel delayed collapse callbacks
	self.built = false
	self.resetting = false
	self.sweeper = nil
	self._scratch = {}

	self.maxDebris = config.maxDebris or 64
	self.debrisLifetime = config.debrisLifetime or 5
	self.maxRadius = config.maxRadiusStuds or 30
	self.maxPower = config.maxPower or 400
	self.collapseDelay = config.collapseDelay or 0.35
	self.maxCollapseCells = config.maxCollapseCells or 4000

	local folder = Instance.new("Folder")
	folder.Name = config.name or "WordverseArena"
	folder.Parent = config.parent or workspace
	self.folder = folder

	self._explodedBE = Instance.new("BindableEvent")
	self._collapsedBE = Instance.new("BindableEvent")
	-- Exploded(worldPos: Vector3, radiusStuds: number, destroyedCount: number, source: any)
	self.Exploded = self._explodedBE.Event
	-- Collapsed(centerPos: Vector3, cellCount: number)  — fired when the part release happens
	self.Collapsed = self._collapsedBE.Event

	return self
end

-- ===== authoring =====

function Arena:fillBox(minC: Vector3, maxC: Vector3, matId: number)
	assert(not self.built, "fillBox only before build()")
	self.grid:fillBox(minC.X, minC.Y, minC.Z, maxC.X, maxC.Y, maxC.Z, matId)
end

function Arena:protectBox(minC: Vector3, maxC: Vector3)
	self.grid:protectBox(minC.X, minC.Y, minC.Z, maxC.X, maxC.Y, maxC.Z)
end

function Arena:build()
	assert(not self.built, "already built")
	self.grid:snapshot()
	self:_renderAll()
	self.built = true
end

-- ===== queries =====

function Arena:cellCenter(idx: number): Vector3
	local x, y, z = self.grid:coords(idx)
	return self.origin + Vector3.new(x + 0.5, y + 0.5, z + 0.5) * self.voxelSize
end

function Arena:worldToCell(pos: Vector3): Vector3
	return (pos - self.origin) / self.voxelSize
end

function Arena:getMaterialAt(pos: Vector3): number
	local c = self:worldToCell(pos)
	return self.grid:get(math.floor(c.X), math.floor(c.Y), math.floor(c.Z))
end

function Arena:getStats()
	local partCount = 0
	for _ in self.parts do
		partCount += 1
	end
	return {
		solidCells = self.grid.solidCount,
		parts = partCount,
		debris = #self.debris,
		pooled = #self.pool,
	}
end

-- ===== parts / pooling =====

function Arena:_makePart(idx: number)
	local def = defs[self.grid.mat[idx]]
	local vs = self.voxelSize
	local part = table.remove(self.pool)
	if not part then
		part = Instance.new("Part")
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanTouch = false
	end
	part.Anchored = true
	part.CanCollide = true
	part.CanQuery = true
	pcall(function()
		part.CollisionGroup = "Default"
	end)
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
	part.Size = Vector3.new(vs, vs, vs)
	part.CFrame = CFrame.new(self:cellCenter(idx))
	part.Color = def.color
	part.Material = Enum.Material[def.robloxMaterial]
	part.Transparency = def.transparency
	part.Parent = self.folder
	self.parts[idx] = part
end

function Arena:_recycle(part: BasePart)
	part.Parent = nil
	if #self.pool < POOL_CAP then
		self.pool[#self.pool + 1] = part
	else
		part:Destroy()
	end
end

-- Turns an existing voxel Part into capped, short-lived physics debris (or recycles it if over budget).
-- opts.keepSize: do not shrink the Part. opts.discard: Destroy() instead of pooling when finished
-- (used for structure components, which carry children and must not enter the voxel Part pool).
-- Returns true if the Part became debris.
function Arena:_toDebris(part: BasePart, dir: Vector3, speed: number, opts: { keepSize: boolean?, discard: boolean? }?)
	opts = opts or {}
	if #self.debris >= self.maxDebris then
		if opts.discard then
			part:Destroy()
		else
			self:_recycle(part)
		end
		return false
	end
	local vs = self.voxelSize
	part.Anchored = false
	if not opts.keepSize then
		part.Size = Vector3.new(vs, vs, vs) * 0.7
	end
	pcall(function()
		part.CollisionGroup = DEBRIS_GROUP
	end)
	part.AssemblyLinearVelocity = dir * speed * (10 + math.random() * 14) + Vector3.new(0, speed * (6 + math.random() * 6), 0)
	part.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 12
	pcall(function()
		part:SetNetworkOwner(nil) -- keep debris physics on the server
	end)
	self.debris[#self.debris + 1] = {
		part = part,
		expire = os.clock() + self.debrisLifetime * (0.7 + math.random() * 0.6),
		discard = opts.discard,
	}
	self:_ensureSweeper()
	return true
end

function Arena:_retire(d)
	if d.discard then
		d.part:Destroy()
	else
		self:_recycle(d.part)
	end
end

function Arena:_ensureSweeper()
	if self.sweeper then
		return
	end
	local acc = 0
	self.sweeper = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		local now = os.clock()
		local debris = self.debris
		for i = #debris, 1, -1 do
			local d = debris[i]
			if now >= d.expire or d.part.Position.Y < self.origin.Y - 200 then
				table.remove(debris, i)
				self:_retire(d)
			end
		end
		if #debris == 0 and self.sweeper then
			self.sweeper:Disconnect()
			self.sweeper = nil
		end
	end)
end

function Arena:_renderAll()
	local grid = self.grid
	local made = 0
	for idx = 1, grid.count do
		local m = grid.mat[idx]
		if m ~= 0 and not defs[m].invisible and grid:isExposed(idx) then
			self:_makePart(idx)
			made += 1
			if made % 400 == 0 then
				task.wait() -- spread cost across frames
			end
		end
	end
end

-- Creates Parts for solid neighbours of the given (now empty) cells.
function Arena:_exposeNeighbors(list: { number })
	local grid, out = self.grid, self._scratch
	for _, idx in list do
		local n = grid:neighbors(idx, out)
		for k = 1, n do
			local nb = out[k]
			local m = grid.mat[nb]
			if m ~= 0 and not defs[m].invisible and not self.parts[nb] then
				self:_makePart(nb)
			end
		end
	end
end

function Arena:_tint(damaged: { number })
	local grid = self.grid
	for _, idx in damaged do
		local part = self.parts[idx]
		if part then
			local def = defs[grid.mat[idx]]
			local frac = grid.hp[idx] / def.maxHp
			part.Color = def.color:Lerp(Color3.new(0, 0, 0), 0.45 * (1 - frac))
		end
	end
end

-- ===== destruction =====

--[[
	Server-side explosion. Callers (AI 2 ability code) must have already validated the action.
	damageType: "Blast" | "Fire" | "Ice" | "Gravity" | "Arcane" | "Physical" (default "Blast")
	Returns destroyedCount, or nil if rejected.
]]
function Arena:explode(worldPos: Vector3, radiusStuds: number, power: number, damageType: string?, source: any?)
	if not self.built or self.resetting then
		return nil
	end
	if typeof(worldPos) ~= "Vector3" or type(radiusStuds) ~= "number" or type(power) ~= "number" then
		return nil
	end
	if radiusStuds ~= radiusStuds or power ~= power or worldPos.X ~= worldPos.X then
		return nil -- NaN guard
	end
	radiusStuds = math.clamp(radiusStuds, 0, self.maxRadius)
	power = math.clamp(power, 0, self.maxPower)
	if radiusStuds <= 0 or power <= 0 then
		return 0
	end

	local c = self:worldToCell(worldPos)
	local destroyed, damaged, destroyedMats = self.grid:damageSphere(
		c.X, c.Y, c.Z, radiusStuds / self.voxelSize, power, damageType or "Blast"
	)

	-- Destroyed cells' Parts become debris (within budget) or are recycled.
	for i, idx in destroyed do
		local part = self.parts[idx]
		if part then
			self.parts[idx] = nil
			if math.random() < defs[destroyedMats[i]].debrisChance then
				local dir = part.Position - worldPos
				dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.yAxis
				self:_toDebris(part, dir, 1)
			else
				self:_recycle(part)
			end
		end
	end

	-- Structural integrity: remove floating components from the grid now (authoritative),
	-- release their Parts after a short delay so the collapse reads visually.
	local epoch = self.epoch
	if #destroyed > 0 then
		local comps = self.grid:findUnsupported(destroyed, self.maxCollapseCells)
		for _, comp in comps do
			self.grid:removeCells(comp)
			task.delay(self.collapseDelay, function()
				self:_release(comp, epoch)
			end)
		end
	end

	self:_exposeNeighbors(destroyed)
	self:_tint(damaged)
	self._explodedBE:Fire(worldPos, radiusStuds, #destroyed, source)
	return #destroyed
end

function Arena:_release(comp: { number }, epoch: number)
	if epoch ~= self.epoch then
		return -- arena was reset in the meantime
	end
	local falling = {}
	local sum = Vector3.zero
	for _, idx in comp do
		sum += self:cellCenter(idx)
		local p = self.parts[idx]
		if p then
			self.parts[idx] = nil
			falling[#falling + 1] = p
		end
	end

	local budget = math.max(0, self.maxDebris - #self.debris)
	local n = #falling
	local stride = if budget > 0 then math.max(1, math.ceil(n / budget)) else 0
	local kept = 0
	for i, p in falling do
		if stride > 0 and kept < budget and (i - 1) % stride == 0 then
			kept += 1
			self:_toDebris(p, Vector3.yAxis, 0) -- speed 0: just falls
		else
			self:_recycle(p)
		end
	end

	self:_exposeNeighbors(comp)
	self._collapsedBE:Fire(sum / #comp, #comp)
end

-- ===== shared debris API (Stage 3; used by StructureGraph / DestructionManager) =====

function Arena:debrisBudget(): number
	return math.max(0, self.maxDebris - #self.debris)
end

-- Turns a foreign Part (structure component) into budgeted debris; it is Destroyed when it expires
-- or immediately if over budget. Returns true if accepted.
function Arena:spawnDebris(part: BasePart, dir: Vector3, speed: number, keepSize: boolean?)
	return self:_toDebris(part, dir, speed, { keepSize = keepSize, discard = true })
end

-- Small pooled fragments at worldPos (stops when the debris budget is exhausted). Returns count made.
function Arena:spawnFragments(worldPos: Vector3, matId: number, count: number, size: number, dir: Vector3?)
	local def = defs[matId]
	local made = 0
	for _ = 1, count do
		if self:debrisBudget() <= 0 then
			break
		end
		local part = table.remove(self.pool)
		if not part then
			part = Instance.new("Part")
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			part.CanTouch = false
		end
		part.Anchored = true
		part.CanCollide = true
		part.CanQuery = false
		part.Size = Vector3.new(size, size, size)
		local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * size * 2
		part.CFrame = CFrame.new(worldPos + jitter)
			* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		part.Color = def.color
		part.Material = Enum.Material[def.robloxMaterial]
		part.Transparency = def.transparency
		part.Parent = self.folder
		local d = dir or Vector3.new(math.random() - 0.5, 0.5, math.random() - 0.5).Unit
		if self:_toDebris(part, d, 1, { keepSize = true }) then
			made += 1
		end
	end
	return made
end

-- ===== lifecycle =====

-- Restores the authored snapshot. Yields (spreads part creation over frames).
function Arena:reset()
	if self.resetting or not self.built then
		return
	end
	self.resetting = true
	self.epoch += 1
	for _, d in self.debris do
		self:_retire(d)
	end
	table.clear(self.debris)
	for _, p in self.parts do
		self:_recycle(p)
	end
	self.parts = {}
	self.grid:restore()
	self:_renderAll()
	self.resetting = false
end

function Arena:destroy()
	self.epoch += 1
	if self.sweeper then
		self.sweeper:Disconnect()
		self.sweeper = nil
	end
	self.folder:Destroy()
	for _, p in self.pool do
		p:Destroy()
	end
	self.pool = {}
	self.parts = {}
	self.debris = {}
	self._explodedBE:Destroy()
	self._collapsedBE:Destroy()
end

return DestructionService
