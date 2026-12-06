--[[
	VoxelGrid.luau  (AI 3 — Destruction)
	Pure-data voxel grid: material, hit points, protection, damage, structural support.
	No Instances. Authoritative state lives here; rendering is DestructionService's job.

	Coordinates: integer cell coords (x,y,z), 0-based. Flat index = x + sx*(y + sy*z) + 1.
	A cell spans [x, x+1) in cell space.

	STATUS: Implemented, UNTESTED (no Luau runtime available when written).
]]

local Materials = require(script.Parent.Materials)
local defs = Materials.Defs

local VoxelGrid = {}
VoxelGrid.__index = VoxelGrid

local DEFAULT_MAX_VISIT = 4000

function VoxelGrid.new(sx: number, sy: number, sz: number)
	sx, sy, sz = math.floor(sx), math.floor(sy), math.floor(sz)
	local n = sx * sy * sz
	return setmetatable({
		sx = sx,
		sy = sy,
		sz = sz,
		count = n,
		mat = table.create(n, 0),
		hp = table.create(n, 0),
		protected = table.create(n, false),
		solidCount = 0,
		snapshotMat = nil,
	}, VoxelGrid)
end

function VoxelGrid:index(x: number, y: number, z: number): number?
	if x < 0 or y < 0 or z < 0 or x >= self.sx or y >= self.sy or z >= self.sz then
		return nil
	end
	return x + self.sx * (y + self.sy * z) + 1
end

function VoxelGrid:coords(idx: number): (number, number, number)
	local i = idx - 1
	local x = i % self.sx
	local yz = i // self.sx
	return x, yz % self.sy, yz // self.sy
end

function VoxelGrid:get(x: number, y: number, z: number): number
	local idx = self:index(x, y, z)
	return idx and self.mat[idx] or 0
end

function VoxelGrid:setCell(idx: number, matId: number)
	local old = self.mat[idx]
	if old ~= 0 then
		self.solidCount -= 1
	end
	self.mat[idx] = matId
	if matId ~= 0 then
		self.solidCount += 1
		self.hp[idx] = defs[matId].maxHp
	else
		self.hp[idx] = 0
	end
end

-- Inclusive box fill (cell coords). Out-of-bounds portions are clipped.
function VoxelGrid:fillBox(x0, y0, z0, x1, y1, z1, matId: number)
	for z = math.max(0, z0), math.min(self.sz - 1, z1) do
		for y = math.max(0, y0), math.min(self.sy - 1, y1) do
			for x = math.max(0, x0), math.min(self.sx - 1, x1) do
				self:setCell(x + self.sx * (y + self.sy * z) + 1, matId)
			end
		end
	end
end

-- Inclusive box; protected cells never take damage (spawn areas, boundaries).
function VoxelGrid:protectBox(x0, y0, z0, x1, y1, z1)
	for z = math.max(0, z0), math.min(self.sz - 1, z1) do
		for y = math.max(0, y0), math.min(self.sy - 1, y1) do
			for x = math.max(0, x0), math.min(self.sx - 1, x1) do
				self.protected[x + self.sx * (y + self.sy * z) + 1] = true
			end
		end
	end
end

-- Fills `out` with in-bounds 6-neighbour indices; returns count.
function VoxelGrid:neighbors(idx: number, out: { number }): number
	local sx, sy, sz = self.sx, self.sy, self.sz
	local i = idx - 1
	local x = i % sx
	local yz = i // sx
	local y = yz % sy
	local z = yz // sy
	local n = 0
	if x > 0 then n += 1; out[n] = idx - 1 end
	if x < sx - 1 then n += 1; out[n] = idx + 1 end
	if y > 0 then n += 1; out[n] = idx - sx end
	if y < sy - 1 then n += 1; out[n] = idx + sx end
	if z > 0 then n += 1; out[n] = idx - sx * sy end
	if z < sz - 1 then n += 1; out[n] = idx + sx * sy end
	return n
end

-- True if any face touches air, or the grid's side/top boundary. Bottom boundary is NOT exposed.
function VoxelGrid:isExposed(idx: number): boolean
	local sx, sy, sz = self.sx, self.sy, self.sz
	local x, y, z = self:coords(idx)
	if x == 0 or x == sx - 1 or z == 0 or z == sz - 1 or y == sy - 1 then
		return true
	end
	local mat = self.mat
	if mat[idx - 1] == 0 or mat[idx + 1] == 0 or mat[idx + sx] == 0 then
		return true
	end
	if y > 0 and mat[idx - sx] == 0 then
		return true
	end
	if mat[idx - sx * sy] == 0 or mat[idx + sx * sy] == 0 then
		return true
	end
	return false
end

-- Applies damage to one cell. Records destruction. Caller guarantees cell is solid.
local function applyDamage(self, idx: number, dmg: number, destroyed, destroyedMats, damagedSet)
	local mat, hp = self.mat, self.hp
	local m = mat[idx]
	hp[idx] -= dmg
	if hp[idx] <= 0 then
		mat[idx] = 0
		hp[idx] = 0
		self.solidCount -= 1
		destroyed[#destroyed + 1] = idx
		destroyedMats[#destroyedMats + 1] = m
		damagedSet[idx] = nil
	else
		damagedSet[idx] = true
	end
end

--[[
	Spherical damage in CELL space (cx,cy,cz may be fractional; radius in cells).
	damage = power * (1 - (d/r)^2) * materialMultiplier
	Returns: destroyedIdx[], damagedAliveIdx[], destroyedMat[] (parallel to destroyedIdx)
	Crystal shatter chains to adjacent Crystal voxels.
]]
function VoxelGrid:damageSphere(cx: number, cy: number, cz: number, radius: number, power: number, damageType: string)
	local sx, sy, sz = self.sx, self.sy, self.sz
	local mat, protected = self.mat, self.protected
	local destroyed, destroyedMats, damagedSet = {}, {}, {}
	local r2 = radius * radius

	local x0 = math.max(0, math.floor(cx - radius))
	local x1 = math.min(sx - 1, math.floor(cx + radius))
	local y0 = math.max(0, math.floor(cy - radius))
	local y1 = math.min(sy - 1, math.floor(cy + radius))
	local z0 = math.max(0, math.floor(cz - radius))
	local z1 = math.min(sz - 1, math.floor(cz + radius))

	for z = z0, z1 do
		for y = y0, y1 do
			for x = x0, x1 do
				local idx = x + sx * (y + sy * z) + 1
				local m = mat[idx]
				if m ~= 0 and not protected[idx] then
					local def = defs[m]
					if not def.indestructible then
						local dx, dy, dz = x + 0.5 - cx, y + 0.5 - cy, z + 0.5 - cz
						local d2 = dx * dx + dy * dy + dz * dz
						if d2 <= r2 then
							local dmg = power * (1 - d2 / r2) * Materials.multiplier(def, damageType)
							if dmg > 0 then
								applyDamage(self, idx, dmg, destroyed, destroyedMats, damagedSet)
							end
						end
					end
				end
			end
		end
	end

	-- Crystal chain reaction (list grows while iterating).
	local nb = {}
	local i = 1
	while i <= #destroyed do
		local def = defs[destroyedMats[i]]
		if def.shatter then
			local n = self:neighbors(destroyed[i], nb)
			for k = 1, n do
				local j = nb[k]
				local mj = mat[j]
				if mj == destroyedMats[i] and not protected[j] then
					applyDamage(self, j, def.shatter.damage, destroyed, destroyedMats, damagedSet)
				end
			end
		end
		i += 1
	end

	local damaged = {}
	for idx in damagedSet do
		if mat[idx] ~= 0 then
			damaged[#damaged + 1] = idx
		end
	end
	return destroyed, damaged, destroyedMats
end

--[[
	Structural integrity (connectivity model).
	A solid cell is supported if a path of face-adjacent solid cells reaches an anchor material
	(Bedrock). `seeds` = cells that were just destroyed; only their solid neighbours are checked.
	Returns: components[] (each an array of cell idx that are now floating), overflowCount.
	A search that exceeds maxVisit cells is treated as SUPPORTED (safe fallback) and counted in overflow.
	LIMITATION: pure connectivity — a bridge attached at one end still counts as supported.
]]
function VoxelGrid:findUnsupported(seeds: { number }, maxVisit: number?)
	maxVisit = maxVisit or DEFAULT_MAX_VISIT
	local mat = self.mat
	local supported, floatingSeen = {}, {}
	local components = {}
	local overflow = 0
	local nb = {}

	for s = 1, #seeds do
		local n0 = self:neighbors(seeds[s], nb)
		local starts = table.clone(nb)
		for k = 1, n0 do
			local start = starts[k]
			if mat[start] ~= 0 and not supported[start] and not floatingSeen[start] then
				local visited = { [start] = true }
				local queue = { start }
				local head = 1
				local anchored, over = false, false
				while head <= #queue do
					local cur = queue[head]
					head += 1
					if defs[mat[cur]].anchor or supported[cur] then
						anchored = true
						break
					end
					if head > maxVisit then
						over = true
						break
					end
					local nn = self:neighbors(cur, nb)
					for q = 1, nn do
						local c = nb[q]
						if mat[c] ~= 0 and not visited[c] then
							visited[c] = true
							queue[#queue + 1] = c
						end
					end
				end
				if anchored or over then
					if over then overflow += 1 end
					for c in visited do
						supported[c] = true
					end
				else
					components[#components + 1] = queue
					for c in visited do
						floatingSeen[c] = true
					end
				end
			end
		end
	end
	return components, overflow
end

function VoxelGrid:removeCells(list: { number })
	local mat, hp = self.mat, self.hp
	for _, idx in list do
		if mat[idx] ~= 0 then
			mat[idx] = 0
			hp[idx] = 0
			self.solidCount -= 1
		end
	end
end

-- Call once after the arena is authored; restore() returns to this state.
function VoxelGrid:snapshot()
	self.snapshotMat = table.clone(self.mat)
end

function VoxelGrid:restore()
	local snap = self.snapshotMat
	assert(snap, "VoxelGrid:restore() called before snapshot()")
	local mat, hp = self.mat, self.hp
	local solid = 0
	for i = 1, self.count do
		local m = snap[i]
		mat[i] = m
		if m ~= 0 then
			hp[i] = defs[m].maxHp
			solid += 1
		else
			hp[i] = 0
		end
	end
	self.solidCount = solid
end

return VoxelGrid
