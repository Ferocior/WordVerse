--[[
	CentralArena.luau  (AI 3 — Map, Stage 4)
	Builds the STATIC (non-destructible) parts of the Celestial Colosseum core, per docs/MAP_BLUEPRINT.md:
		centrepiece (r 0-20, protected), inlay rims, platform transition (r 82-90), inner steps (90-95),
		outer walkway (95-150), outer wall (150-156, four 24-stud gateways), 12 spawn pads (r=125),
		invisible boundary + roof, optional bright lighting.
	The craterable floor (r 20-85) is NOT built here: FloorZone.create() builds it (voxel arena).
	No dependency on other WORDVERSE modules (location-agnostic). Server-only.

	CentralArena.build(parent, options?) -> { folder, pads = {BasePart}, partCount }
		options.lighting (default true), options.boundaryRadius (default 157; widen when wings are built)

	Datums: platform tile top Y=1.4, static platform pieces top 1.32 (0.08 below tiles), walkway top Y=0.
	Palette: Royal Blue #1E3A8A, Deep Blue #0B1E3F, White Marble #F3F4F6, Gold #FBBF24, Cyan #22D3EE.

	STATUS: Implemented, UNTESTED. ~440 anchored Parts (estimate; the test script prints the real count).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local CentralArena = {}

local ROYAL = Color3.fromRGB(30, 58, 138)
local DEEP = Color3.fromRGB(11, 30, 63)
local MARBLE = Color3.fromRGB(243, 244, 246)
local GOLD = Color3.fromRGB(251, 191, 36)
local CYAN = Color3.fromRGB(34, 211, 238)

local TAU = math.pi * 2

local function ringPos(r: number, theta: number, y: number): Vector3
	return Vector3.new(r * math.cos(theta), y, r * math.sin(theta))
end

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Upright cylinder: diameter d, height h, centre position.
local function cylinder(parent: Instance, name: string, d: number, h: number, center: Vector3, color: Color3, material: Enum.Material)
	local part = makePart(parent, name, Vector3.new(h, d, d), CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)), color, material)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- Ring of n blocks between rIn and rOut. Block length is sized for the OUTER radius so there are no wedge gaps
-- (inner overlaps; keep one colour per ring to avoid z-fighting). alt = optional second colour for alternating blocks.
local function ringBlocks(parent: Instance, name: string, rIn: number, rOut: number, n: number, topY: number, thick: number,
	color: Color3, material: Enum.Material, alt: Color3?)
	local rMid = (rIn + rOut) / 2
	local along = TAU * rOut / n * 1.04
	for k = 0, n - 1 do
		local th = k / n * TAU
		local pos = ringPos(rMid, th, topY - thick / 2)
		local cf = CFrame.lookAt(pos, pos + ringPos(1, th, 0))
		makePart(parent, name, Vector3.new(along, thick, rOut - rIn), cf, (alt and k % 2 == 1) and alt or color, material)
	end
end

local function invisible(part: BasePart)
	part.Transparency = 1
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

local function decor(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

function CentralArena.build(parent: Instance, options: { lighting: boolean?, boundaryRadius: number? }?)
	options = options or {}
	local folder = Instance.new("Folder")
	folder.Name = "CentralArena"
	folder.Parent = parent

	-- ===== centrepiece (r 0-20, protected, static) =====
	local centre = Instance.new("Folder")
	centre.Name = "Centrepiece"
	centre.Parent = folder
	cylinder(centre, "BaseDisc", 46, 4, Vector3.new(0, 1.32 - 2, 0), ROYAL, Enum.Material.SmoothPlastic) -- r=23, top 1.32 (extends under tiles)
	cylinder(centre, "RingWhite", 40, 4, Vector3.new(0, 1.5 - 2, 0), MARBLE, Enum.Material.Marble) -- r=20, top 1.5
	cylinder(centre, "RingBlue", 32, 4, Vector3.new(0, 1.7 - 2, 0), ROYAL, Enum.Material.Marble) -- r=16
	cylinder(centre, "RingWhite2", 24, 4, Vector3.new(0, 1.9 - 2, 0), MARBLE, Enum.Material.Marble) -- r=12
	cylinder(centre, "RingGold", 16, 4, Vector3.new(0, 2.3 - 2, 0), GOLD, Enum.Material.Metal) -- r=8
	cylinder(centre, "Pedestal", 10, 4, Vector3.new(0, 3.2 - 2, 0), DEEP, Enum.Material.Marble) -- r=5, top 3.2
	local orb = makePart(centre, "EnergyOrb", Vector3.new(6, 6, 6), CFrame.new(0, 7.5, 0), CYAN, Enum.Material.Neon)
	orb.Shape = Enum.PartType.Ball
	orb.CanCollide = false
	local beam = cylinder(centre, "EnergyBeam", 3.2, 130, Vector3.new(0, 10.5 + 65, 0), CYAN, Enum.Material.Neon)
	beam.Transparency = 0.35
	decor(beam)
	local light = Instance.new("PointLight")
	light.Color = CYAN
	light.Brightness = 2
	light.Range = 40
	light.Shadows = false
	light.Parent = orb

	-- ===== inlay rims (solid, deep, hide the floor zone's ragged edges; stay if edge tiles are destroyed) =====
	ringBlocks(folder, "InnerRim", 18.5, 22, 24, 1.6, 4.2, GOLD, Enum.Material.Metal) -- r 18.5-22, top 1.6, bottom -2.6
	ringBlocks(folder, "OuterRim", 84, 88, 48, 1.6, 4.2, GOLD, Enum.Material.Metal)

	-- ===== platform transition r 82-90, steps 90-95, walkway 95-150 =====
	ringBlocks(folder, "Transition", 82, 90, 48, 1.32, 4, ROYAL, Enum.Material.Marble)
	ringBlocks(folder, "StepA", 90, 95, 48, 0.7, 4, MARBLE, Enum.Material.Marble)
	ringBlocks(folder, "Walkway", 95, 151, 64, 0, 4, MARBLE, Enum.Material.Marble)

	-- ===== outer wall r 150-156 (120 segments of 3 deg, 4 gateways of 3 segments = ~24 studs) =====
	do
		local wall = Instance.new("Folder")
		wall.Name = "Wall"
		wall.Parent = folder
		local n, rMid, h = 120, 153, 22
		local chord = 2 * 156 * math.sin(math.pi / n) * 1.03
		for k = 0, n - 1 do
			local deg = k * 360 / n -- segment centre angle; gateways at 0/90/180/270 (3 segments skipped each)
			local nearest = math.abs((deg + 45) % 90 - 45)
			if nearest > 3.1 then
				local th = math.rad(deg)
				local pos = ringPos(rMid, th, h / 2)
				makePart(wall, "WallSegment", Vector3.new(chord, h, 6), CFrame.lookAt(pos, pos + ringPos(1, th, 0)),
					(k % 2 == 0) and MARBLE or ROYAL, Enum.Material.Marble)
			end
		end
	end

	-- ===== spawn pads: 12 at r=125, theta = 15 + 30k deg (protected; attribute-tagged for AI 5) =====
	local pads = {}
	do
		local padFolder = Instance.new("Folder")
		padFolder.Name = "SpawnPads"
		padFolder.Parent = folder
		for k = 0, 11 do
			local th = math.rad(15 + 30 * k)
			local base = cylinder(padFolder, "SpawnPad" .. (k + 1), 16, 0.4, ringPos(125, th, 0.2), MARBLE, Enum.Material.Marble)
			local ring = cylinder(padFolder, "SpawnPadRing", 12, 0.5, ringPos(125, th, 0.25), CYAN, Enum.Material.Neon)
			ring.Transparency = 0.2
			decor(ring)
			base:SetAttribute("SpawnPad", true)
			base:SetAttribute("ProtectionRadius", 14)
			CollectionService:AddTag(base, "SpawnPad")
			pads[#pads + 1] = base
		end
	end

	-- ===== invisible boundary (no CanQuery: abilities do not hit it) + roof =====
	do
		local barrier = Instance.new("Folder")
		barrier.Name = "Barriers"
		barrier.Parent = folder
		local r = options.boundaryRadius or 157
		local n = 64
		local chord = 2 * r * math.sin(math.pi / n) * 1.04
		for k = 0, n - 1 do
			local th = (k + 0.5) / n * TAU
			local pos = ringPos(r, th, 50)
			local wallPart = makePart(barrier, "Barrier", Vector3.new(chord, 120, 2.5), CFrame.lookAt(pos, pos + ringPos(1, th, 0)),
				MARBLE, Enum.Material.SmoothPlastic)
			invisible(wallPart)
		end
		local roof = cylinder(barrier, "Roof", (r + 4) * 2, 2, Vector3.new(0, 110, 0), MARBLE, Enum.Material.SmoothPlastic)
		invisible(roof)
	end

	-- ===== bright lighting (minimal; full sky/scenery is Stage 6) =====
	if options.lighting ~= false then
		Lighting.ClockTime = 14
		Lighting.Brightness = 2.5
		Lighting.OutdoorAmbient = Color3.fromRGB(190, 205, 255)
		Lighting.Ambient = Color3.fromRGB(140, 150, 190)
		if not Lighting:FindFirstChild("WV_Atmosphere") then
			local atm = Instance.new("Atmosphere")
			atm.Name = "WV_Atmosphere"
			atm.Density = 0.2
			atm.Color = Color3.fromRGB(190, 215, 255)
			atm.Haze = 0.6
			atm.Parent = Lighting
		end
		if not Lighting:FindFirstChild("WV_Bloom") then
			local bloom = Instance.new("BloomEffect")
			bloom.Name = "WV_Bloom"
			bloom.Intensity = 0.4
			bloom.Size = 24
			bloom.Threshold = 1.2
			bloom.Parent = Lighting
		end
	end

	return { folder = folder, pads = pads, partCount = #folder:GetDescendants() }
end

return CentralArena
