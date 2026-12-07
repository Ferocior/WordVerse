--[[
	FloorZone.luau  (AI 3 — Destruction, Stage 3, NEW)
	Builds the craterable annular combat floor as a DestructionService arena (voxel grid, existing code).

	Layout (voxelSize vs, default 4):
		layer 0: invisible Footing (anchor, indestructible)  -> Y in [topY-2vs, topY-vs]
		layer 1: destructible Marble tiles                   -> Y in [topY-vs, topY]
	Only cells whose CENTRE radius is within [innerR, outerR] are filled, so the protected centre
	(r < innerR) and protected transition (r > outerR) contain no destructible cells at all.
	Ragged edge <= ~0.71*vs from the ideal circle; to be hidden by static inlay rings (not in Stage 3).

	config: { voxelSize=4, innerR=20, outerR=85, topY=1.4, sectorDeg={min,max}?, name, parent,
	          maxDebris, debrisLifetime, pitDisc=true }
	Returns arena, info { tileCells, parts }.

	STATUS: Implemented, UNTESTED.
]]

local DestructionService = require(script.Parent.DestructionService)
local Materials = require(script.Parent.Materials)
local Id = Materials.Id

local FloorZone = {}

local function tileMaterial(x: number, z: number, r: number, innerR: number, outerR: number): number
	if r < innerR + 4 then
		return Id.MarbleGold
	end
	if r > outerR - 7 then
		return Id.MarbleCyan -- platform-edge band (r ~78-85), destructible
	end
	local ring = math.floor((r - innerR) / 12)
	if ring % 3 == 1 then
		return Id.MarbleDeep
	end
	return if (x + z) % 2 == 0 then Id.Marble else Id.MarbleBlue
end

function FloorZone.create(config)
	local vs = config.voxelSize or 4
	local innerR = config.innerR or 20
	local outerR = config.outerR or 85
	local topY = config.topY or 1.4
	local n = math.ceil(2 * outerR / vs)
	local half = n * vs / 2

	local arena = DestructionService.new({
		origin = Vector3.new(-half, topY - 2 * vs, -half),
		voxelSize = vs,
		size = Vector3.new(n, 2, n),
		name = config.name or "FloorZone",
		parent = config.parent,
		maxDebris = config.maxDebris or 64,
		debrisLifetime = config.debrisLifetime or 4,
	})

	local grid = arena.grid
	local tiles = 0
	for z = 0, n - 1 do
		for x = 0, n - 1 do
			local cx = -half + (x + 0.5) * vs
			local cz = -half + (z + 0.5) * vs
			local r = math.sqrt(cx * cx + cz * cz)
			local inSector = true
			if config.sectorDeg then
				local th = math.deg(math.atan2(cz, cx)) % 360
				inSector = th >= config.sectorDeg[1] and th <= config.sectorDeg[2]
			end
			if inSector and r >= innerR and r <= outerR then
				grid:setCell(grid:index(x, 0, z) :: number, Id.Footing)
				grid:setCell(grid:index(x, 1, z) :: number, tileMaterial(x, z, r, innerR, outerR))
				tiles += 1
			end
		end
	end

	if config.pitDisc ~= false then
		-- One static Part so craters show a clean pit floor (instead of rendering a Part per footing cell).
		local pit = Instance.new("Part")
		pit.Name = "PitDisc"
		pit.Shape = Enum.PartType.Cylinder
		pit.Anchored = true
		pit.CanQuery = false
		pit.CanTouch = false
		pit.Size = Vector3.new(1, (outerR + 2) * 2, (outerR + 2) * 2)
		pit.CFrame = CFrame.new(0, topY - vs - 0.5, 0) * CFrame.Angles(0, 0, math.rad(90))
		pit.Color = Color3.fromRGB(11, 30, 63)
		pit.Material = Enum.Material.Slate
		pit.Parent = arena.folder
	end

	arena:build()
	local stats = arena:getStats()
	return arena, { tileCells = tiles, parts = stats.parts }
end

return FloorZone
