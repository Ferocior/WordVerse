--[[
	ArenaBuilder.luau  (AI 3)  -- Celestial Colosseum: user's ArenaBuilder v4 layout, recoloured to the blueprint palette.
	Differences from v4 (everything else is v4 verbatim): palette + bright daytime lighting; the central platform (r<90) is
	replaced by the craterable FloorZone (r 20-85) with static transition ring (85-90), static step rings (90-100) and a static
	centre (r<20); 12 spawn pads (r=125); built by ArenaBuilder.build() so tests/gameplay can get the floor arena back.
	STATUS: Implemented, UNTESTED (no Luau runtime available to the author). Everything except the craterable floor is still STATIC;
	destructible conversion (StructureConverter) is the next step.
]]
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ServerScriptService = game:GetService("ServerScriptService")

local ArenaBuilder = {}

function ArenaBuilder.build(options)
options = options or {}
local floorArena, floorInfo = nil, nil
local spawnPads = {}
-- SETTINGS (if phones lag, lower the four "scenery" counts first)
local WALL_R = 153
local WALL_THICK = 6
local SEGMENTS = 96
local BARRIER_H = 90
local ISLAND_COUNT = 14
local MOUNTAIN_COUNT = 10
local CLOUD_COUNT = 20
local ROCK_COUNT = 14

local TAU = math.pi * 2
local rng = Random.new(4242)      -- fixed seed = same layout every time

-- PALETTE (blueprint: royal blue, deep blue, white marble, gold, cyan/turquoise, pink/coral)
local NAVY_DARK = Color3.fromRGB(11, 30, 63)       -- deep blue
local NAVY = Color3.fromRGB(30, 58, 138)           -- royal blue
local NAVY_LIGHT = Color3.fromRGB(59, 105, 205)    -- bright royal
local STONE_PALE = Color3.fromRGB(243, 244, 246)   -- white marble
local GOLD = Color3.fromRGB(251, 191, 36)
local GOLD_DARK = Color3.fromRGB(202, 138, 4)
local CYAN = Color3.fromRGB(34, 211, 238)
local BLUE_GLOW = Color3.fromRGB(56, 160, 255)
local VIOLET = Color3.fromRGB(236, 72, 153)       -- (was violet) now pink accent
local PINK = Color3.fromRGB(251, 113, 133)         -- coral
local ORANGE = Color3.fromRGB(251, 146, 60)
local WATER = Color3.fromRGB(45, 212, 191)         -- turquoise
local ROCK = Color3.fromRGB(71, 105, 175)
local BANNER = Color3.fromRGB(30, 58, 138)
local TILE_A = Color3.fromRGB(243, 244, 246)       -- marble tiles
local TILE_B = Color3.fromRGB(186, 206, 240)
local TILE_C = Color3.fromRGB(120, 160, 225)

local SLATE, GRANITE, MARBLE = Enum.Material.Slate, Enum.Material.Granite, Enum.Material.Marble
local METAL, NEON, PLASTIC = Enum.Material.Metal, Enum.Material.Neon, Enum.Material.SmoothPlastic
local FABRIC, GLASS = Enum.Material.Fabric, Enum.Material.Glass

-- Clean up anything from a previous run
for _, oldName in ipairs({ "Arena", "Baseplate" }) do
	local old = Workspace:FindFirstChild(oldName)
	if old then
		old:Destroy()
	end
end

local arena = Instance.new("Folder")        -- the playable map
arena.Name = "Arena"
arena.Parent = Workspace

local scenery = Instance.new("Folder")      -- far-away decoration
scenery.Name = "Scenery"
scenery.Parent = arena

local barriers = Instance.new("Folder")     -- invisible walls
barriers.Name = "Barriers"
barriers.Parent = arena

local target = arena     -- new parts go into whichever container this points at

------------------------------------------------------------------
-- BASIC HELPERS
------------------------------------------------------------------
local function makePart(name, size, cframe, color, material, shape)
	local part = Instance.new("Part")
	if shape then
		part.Shape = shape
	end
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = target
	return part
end

-- Decoration only: no bumping, never blocks projectiles
local function decorate(part)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

-- Upright cylinder (Roblox cylinders lie on their side, so we turn them)
local function cyl(name, diameter, height, center, color, material)
	return makePart(name, Vector3.new(height, diameter, diameter),
		CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
		color, material, Enum.PartType.Cylinder)
end

local function ball(name, diameter, center, color, material)
	return makePart(name, Vector3.new(diameter, diameter, diameter),
		CFrame.new(center), color, material, Enum.PartType.Ball)
end

-- A block placed on a circle. size = (along the circle, height, outward depth)
local function onRingAt(name, cx, cz, radius, theta, y, size, color, material)
	local cf = CFrame.new(cx + math.cos(theta) * radius, y, cz + math.sin(theta) * radius)
		* CFrame.Angles(0, math.pi / 2 - theta, 0)
	return makePart(name, size, cf, color, material)
end

local function onRing(name, radius, theta, y, size, color, material)
	return onRingAt(name, 0, 0, radius, theta, y, size, color, material)
end

-- A ring of flat floor tiles
local function tileRingAt(name, cx, cz, radius, count, radial, y, colorA, colorB, material)
	local along = (TAU * radius / count) - 0.5
	for k = 0, count - 1 do
		local theta = (k / count) * TAU
		decorate(onRingAt(name, cx, cz, radius, theta, y, Vector3.new(along, 0.12, radial),
			(k % 2 == 0) and colorA or colorB, material))
	end
end

local function tileRing(name, radius, count, radial, y, colorA, colorB, material)
	tileRingAt(name, 0, 0, radius, count, radial, y, colorA, colorB, material)
end

-- A flat disc used for floor layers
local function disc(name, radius, top, color, material)
	return decorate(cyl(name, radius * 2, 0.2, Vector3.new(0, top - 0.1, 0), color, material))
end

-- A beam between two points (used for rails)
local function beam(name, a, b, width, height, color, material)
	return makePart(name, Vector3.new(width, height, (b - a).Magnitude),
		CFrame.lookAt((a + b) / 2, b), color, material)
end

-- Gap between two angles (handles wrap-around)
local function angleGap(a, b)
	return math.abs((a - b + math.pi) % TAU - math.pi)
end

-- Invisible tall wall (keeps players inside, even when they jump or dash)
local function addBarrier(cframe, size)
	do return end -- invisible walls removed on purpose: players may fall off the edges (void = damage/death via game rules)
	local part = Instance.new("Part")
	part.Name = "Barrier"
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.Transparency = 1
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = barriers
end

local function barrierLine(a, b)
	local length = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
	if length < 0.1 then
		return
	end
	local mid = Vector3.new((a.X + b.X) / 2, BARRIER_H / 2 - 10, (a.Z + b.Z) / 2)
	addBarrier(CFrame.lookAt(mid, Vector3.new(b.X, mid.Y, b.Z)), Vector3.new(2.5, BARRIER_H, length))
end

-- Mark something to be animated on each player's screen (see ArenaAmbientClient)
local function animate(instance, spinDegreesPerSecond, bobHeight, bobSpeed)
	instance:SetAttribute("SpinSpeed", spinDegreesPerSecond or 0)
	instance:SetAttribute("BobHeight", bobHeight or 0)
	instance:SetAttribute("BobSpeed", bobSpeed or 1)
	instance:SetAttribute("Phase", rng:NextNumber(0, TAU))
	CollectionService:AddTag(instance, "ArenaAnimated")
end

local function addLight(parent, color, brightness, range)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = parent
end

-- Flames (put on a flat block)
local function addFire(part, size)
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 80, 30))
	fire.LightEmission = 0.8
	fire.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.6 * size),
		NumberSequenceKeypoint.new(1, 0),
	})
	fire.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	fire.Lifetime = NumberRange.new(0.5, 0.9)
	fire.Speed = NumberRange.new(3, 6)
	fire.Acceleration = Vector3.new(0, 4, 0)
	fire.Rate = 14
	fire.Rotation = NumberRange.new(0, 360)
	fire.Parent = part
	addLight(part, Color3.fromRGB(255, 170, 90), 1.2, 22)
end

-- A see-through sheet of falling water. "top" is the top center.
local function makeWaterfall(top, width, height, yaw)
	local sheet = decorate(makePart("Waterfall", Vector3.new(width, height, 0.8),
		CFrame.new(top - Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, yaw or 0, 0), WATER, GLASS))
	sheet.Transparency = 0.4
	sheet.CastShadow = false
	sheet.Parent = scenery

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255))
	sparkle.LightEmission = 0.6
	sparkle.Size = NumberSequence.new(0.8)
	sparkle.Lifetime = NumberRange.new(1, 2)
	sparkle.Speed = NumberRange.new(0, 1)
	sparkle.Rate = 12
	sparkle.Parent = sheet
	return sheet
end

------------------------------------------------------------------
-- ARCHITECTURE KIT
------------------------------------------------------------------
-- Railing between two points: posts, gold finials, top and middle rails, invisible barrier
local function railing(name, a, b, height, color, trim)
	local length = (b - a).Magnitude
	local count = math.max(1, math.floor(length / 4))
	for i = 0, count do
		local p = a:Lerp(b, i / count)
		makePart(name .. "Post", Vector3.new(1, height, 1),
			CFrame.new(p + Vector3.new(0, height / 2, 0)), color, MARBLE)
		decorate(ball(name .. "Finial", 1.3, p + Vector3.new(0, height + 0.3, 0), trim, METAL))
	end
	beam(name .. "TopRail", a + Vector3.new(0, height - 0.3, 0), b + Vector3.new(0, height - 0.3, 0), 0.8, 0.8, trim, METAL)
	beam(name .. "MidRail", a + Vector3.new(0, height * 0.45, 0), b + Vector3.new(0, height * 0.45, 0), 0.6, 0.6, color, MARBLE)
	barrierLine(a, b)
end

-- Stairs: every step is its own block, with a gold edge. dir = horizontal unit vector uphill.
local function makeStairs(name, startPos, dir, steps, rise, run, width, baseY, color, trim)
	for i = 1, steps do
		local topY = baseY + i * rise
		local blockHeight = i * rise + 2
		local center = startPos + dir * (run * (i - 0.5))
		local midY = topY - blockHeight / 2
		makePart(name .. "Step", Vector3.new(width, blockHeight, run),
			CFrame.lookAt(Vector3.new(center.X, midY, center.Z), Vector3.new(center.X + dir.X, midY, center.Z + dir.Z)),
			color, MARBLE)
		local front = startPos + dir * (run * (i - 1) + 0.25)
		decorate(makePart(name .. "Nosing", Vector3.new(width, 0.2, 0.5),
			CFrame.lookAt(Vector3.new(front.X, topY + 0.1, front.Z), Vector3.new(front.X + dir.X, topY + 0.1, front.Z + dir.Z)),
			trim, METAL))
	end
end

-- Railings along both sides of a staircase
local function stairRails(name, startPos, dir, steps, rise, run, width, baseY, color, trim)
	local sideways = Vector3.new(-dir.Z, 0, dir.X)
	local offset = width / 2 - 0.9
	for _, side in ipairs({ -1, 1 }) do
		local a = startPos + dir * (run * 0.5) + sideways * (offset * side) + Vector3.new(0, baseY + rise, 0)
		local b = startPos + dir * (run * (steps - 0.5)) + sideways * (offset * side) + Vector3.new(0, baseY + steps * rise, 0)
		railing(name .. "Rail", a, b, 3.2, color, trim)
	end
end

-- Stone arch built from 11 wedge-shaped blocks plus a gold keystone.
-- "base" sits at the middle of the opening on the ground; local X is across the opening.
local function makeArch(name, base, width, spring, depth, thick, color, trim)
	local radius = width / 2
	local count = 11
	local middle = radius + thick / 2
	local tangent = 2 * middle * math.sin(math.pi / (2 * count)) * 1.04
	for i = 0, count - 1 do
		local a = (i + 0.5) / count * math.pi
		makePart(name .. "Voussoir", Vector3.new(thick, tangent, depth),
			base * CFrame.new(math.cos(a) * middle, spring + math.sin(a) * middle, 0) * CFrame.Angles(0, 0, a),
			color, MARBLE)
	end
	makePart(name .. "Keystone", Vector3.new(thick + 0.8, tangent * 1.15, depth + 0.8),
		base * CFrame.new(0, spring + middle, 0) * CFrame.Angles(0, 0, math.pi / 2), trim, METAL)
end

-- Multi-section pillar: plinth, flutes, gold bands, flared capital, glowing orb. Breakable.
local function makePillar(id, x, y, z, height, accent)
	local n = "Break_" .. id .. "_"
	makePart(n .. "Plinth", Vector3.new(9, 1.6, 9), CFrame.new(x, y + 0.8, z), NAVY, GRANITE)
	makePart(n .. "Plinth2", Vector3.new(7.2, 1.4, 7.2), CFrame.new(x, y + 2.3, z), NAVY_LIGHT, MARBLE)
	decorate(makePart(n .. "GoldBase", Vector3.new(7.8, 0.5, 7.8), CFrame.new(x, y + 3.2, z), GOLD, METAL))

	local shaftBottom = y + 3.45
	local lowerHeight = height * 0.55
	cyl(n .. "ShaftLow", 4.6, lowerHeight, Vector3.new(x, shaftBottom + lowerHeight / 2, z), NAVY_LIGHT, MARBLE)
	for k = 0, 5 do          -- carved flutes
		local a = (k / 6) * TAU
		decorate(makePart(n .. "Flute", Vector3.new(0.7, lowerHeight - 1, 0.7),
			CFrame.new(x + math.cos(a) * 2.35, shaftBottom + lowerHeight / 2, z + math.sin(a) * 2.35),
			NAVY, SLATE))
	end

	local bandY = shaftBottom + lowerHeight + 0.5
	decorate(cyl(n .. "GoldBand", 5.4, 1, Vector3.new(x, bandY, z), GOLD, METAL))
	local upperHeight = height * 0.45
	cyl(n .. "ShaftUp", 3.8, upperHeight, Vector3.new(x, bandY + 0.5 + upperHeight / 2, z), NAVY_LIGHT, MARBLE)

	local capY = bandY + 0.5 + upperHeight
	decorate(cyl(n .. "CapRing", 5.6, 0.9, Vector3.new(x, capY + 0.45, z), GOLD, METAL))
	makePart(n .. "Capital1", Vector3.new(7, 1.4, 7), CFrame.new(x, capY + 1.6, z), NAVY, GRANITE)
	makePart(n .. "Capital2", Vector3.new(8.6, 1.2, 8.6),
		CFrame.new(x, capY + 2.9, z) * CFrame.Angles(0, math.rad(45), 0), NAVY_LIGHT, MARBLE)
	decorate(makePart(n .. "CapitalTrim", Vector3.new(9, 0.4, 9), CFrame.new(x, capY + 3.7, z), GOLD, METAL))
	local orb = decorate(ball(n .. "Orb", 2.6, Vector3.new(x, capY + 5.3, z), accent, NEON))
	orb.Transparency = 0.15
	return capY + 5.3
end

-- Lamp post with a glowing lantern. Breakable.
local function makeLampPost(id, x, y, z, glow)
	local n = "Break_" .. id .. "_"
	makePart(n .. "Base", Vector3.new(2.8, 1, 2.8), CFrame.new(x, y + 0.5, z), NAVY_LIGHT, MARBLE)
	cyl(n .. "Shaft", 1, 5, Vector3.new(x, y + 3.5, z), NAVY, GRANITE)
	decorate(cyl(n .. "Ring", 1.7, 0.4, Vector3.new(x, y + 5.7, z), GOLD, METAL))
	local lamp = decorate(ball(n .. "Lamp", 2.1, Vector3.new(x, y + 7, z), glow or CYAN, NEON))
	lamp.Transparency = 0.1
	decorate(makePart(n .. "Cap", Vector3.new(2.6, 0.5, 2.6), CFrame.new(x, y + 8.3, z), GOLD, METAL))
end

-- Hanging banner. cf = center of the cloth; its local -Z side carries the emblem.
local function hangBanner(name, cf)
	decorate(makePart(name .. "Cloth", Vector3.new(4, 9, 0.3), cf, BANNER, FABRIC))
	decorate(makePart(name .. "Rod", Vector3.new(5.2, 0.5, 0.7), cf * CFrame.new(0, 4.7, 0), GOLD, METAL))
	decorate(makePart(name .. "Fringe", Vector3.new(4, 0.4, 0.5), cf * CFrame.new(0, -4.6, 0), GOLD, METAL))
	local emblem = decorate(makePart(name .. "Emblem", Vector3.new(1.7, 1.7, 0.2),
		cf * CFrame.new(0, 0.6, -0.2) * CFrame.Angles(0, 0, math.rad(45)), GOLD, NEON))
	emblem.Transparency = 0.15
end

-- Faceted glowing crystal (a Model, so it can spin and bob as one piece)
local function makeCrystal(name, parent, x, y, z, height, color, lit)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	local previous = target
	target = model

	local w = height * 0.26
	local turned = CFrame.Angles(0, math.rad(45), 0)
	local function facet(suffix, width, h, centerY, turn)
		local part = decorate(makePart(name .. suffix, Vector3.new(width, h, width),
			CFrame.new(x, y + centerY, z) * turn, color, NEON))
		part.Transparency = 0.15
		return part
	end
	local body = facet("Body", w, height * 0.5, height * 0.25, turned)
	facet("BodyB", w * 0.86, height * 0.5, height * 0.25, CFrame.identity)
	facet("Mid", w * 0.62, height * 0.26, height * 0.63, turned)
	facet("Upper", w * 0.38, height * 0.16, height * 0.84, CFrame.identity)
	facet("Tip", w * 0.16, height * 0.1, height * 0.97, turned)
	for k = 0, 2 do
		local a = (k / 3) * TAU + 0.5
		local shard = decorate(makePart(name .. "Shard", Vector3.new(w * 0.34, height * 0.36, w * 0.34),
			CFrame.new(x + math.cos(a) * w * 0.9, y + height * 0.16, z + math.sin(a) * w * 0.9)
				* CFrame.Angles(math.sin(a) * 0.35, a, -math.cos(a) * 0.35),
			color, NEON))
		shard.Transparency = 0.25
	end
	if lit then
		addLight(body, color, 1.4, 38)
	end
	model.PrimaryPart = body
	target = previous
	return model
end

-- Stepped stone pedestal. Returns the height of its top.
local function makePedestal(name, x, y, z, radius)
	cyl(name .. "PedestalA", radius * 2, 1.2, Vector3.new(x, y + 0.6, z), NAVY_LIGHT, MARBLE)
	decorate(cyl(name .. "PedestalGold", radius * 2 + 0.6, 0.3, Vector3.new(x, y + 1.3, z), GOLD, METAL))
	cyl(name .. "PedestalB", radius * 1.5, 1, Vector3.new(x, y + 1.95, z), NAVY, GRANITE)
	decorate(cyl(name .. "PedestalGoldB", radius * 1.5 + 0.5, 0.25, Vector3.new(x, y + 2.5, z), GOLD, METAL))
	return y + 2.6
end

-- Statue on a pedestal. kind = "angel" or "guardian". Breakable.
local function makeStatue(id, kind, x, y, z, yaw)
	local n = "Break_" .. id .. "_"
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
	local function sp(suffix, size, offset, color, material, turn, shape)
		return makePart(n .. suffix, size, base * CFrame.new(offset) * (turn or CFrame.identity), color, material, shape)
	end
	sp("Ped1", Vector3.new(7, 3, 7), Vector3.new(0, 1.5, 0), NAVY, GRANITE)
	sp("Ped2", Vector3.new(5.4, 1.2, 5.4), Vector3.new(0, 3.6, 0), NAVY_LIGHT, MARBLE)
	decorate(sp("PedTrim", Vector3.new(5.8, 0.3, 5.8), Vector3.new(0, 4.35, 0), GOLD, METAL))
	sp("Legs", Vector3.new(3, 3, 2.2), Vector3.new(0, 6.2, 0), STONE_PALE, MARBLE)
	sp("Robe", Vector3.new(3.8, 5.5, 2.8), Vector3.new(0, 10.4, 0), STONE_PALE, MARBLE)
	sp("Shoulders", Vector3.new(5.2, 1.2, 2.6), Vector3.new(0, 13.4, 0), STONE_PALE, MARBLE)
	sp("Head", Vector3.new(2.6, 2.6, 2.6), Vector3.new(0, 15.2, 0), STONE_PALE, MARBLE, nil, Enum.PartType.Ball)
	for _, side in ipairs({ -1, 1 }) do
		sp("Arm", Vector3.new(1, 4.4, 1), Vector3.new(side * 3.0, 11.2, 0), STONE_PALE, MARBLE,
			CFrame.Angles(0, 0, math.rad(side * 8)))
	end

	if kind == "angel" then
		local halo = decorate(sp("Halo", Vector3.new(0.3, 4, 4), Vector3.new(0, 15.4, 1.2), GOLD, NEON,
			CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder))
		halo.Transparency = 0.25
		local feathers = { { 3.4, 12.6, 9, 20 }, { 5.4, 11.4, 7.4, 32 }, { 7.2, 10, 5.6, 46 } }
		for _, side in ipairs({ -1, 1 }) do
			for i, f in ipairs(feathers) do
				sp("Wing" .. i, Vector3.new(0.5, f[3], 2.4), Vector3.new(side * f[1], f[2], 1.6),
					STONE_PALE, MARBLE, CFrame.Angles(0, 0, math.rad(-side * f[4])))
			end
		end
		sp("Spear", Vector3.new(0.5, 15, 0.5), Vector3.new(3.6, 11.5, -0.4), GOLD, METAL)
		decorate(sp("SpearTip", Vector3.new(1.2, 1.6, 0.6), Vector3.new(3.6, 19.8, -0.4), GOLD, NEON))
	else
		sp("Helmet", Vector3.new(2.8, 1.6, 2.8), Vector3.new(0, 16.5, 0), NAVY_LIGHT, METAL)
		decorate(sp("Crest", Vector3.new(0.5, 2.2, 3), Vector3.new(0, 18, 0), GOLD, METAL))
		for _, side in ipairs({ -1, 1 }) do
			sp("Pauldron", Vector3.new(2.2, 1.6, 2.8), Vector3.new(side * 3.4, 13.8, 0), NAVY_LIGHT, METAL)
		end
		sp("Shield", Vector3.new(0.7, 6, 4.2), Vector3.new(-3.6, 9.6, -1), NAVY, METAL)
		decorate(sp("ShieldGem", Vector3.new(0.3, 1.6, 1.6), Vector3.new(-3.95, 9.6, -1), CYAN, NEON))
		sp("Sword", Vector3.new(0.6, 13, 0.9), Vector3.new(3.6, 10.5, -0.5), STONE_PALE, METAL)
		decorate(sp("Hilt", Vector3.new(0.8, 0.6, 3.2), Vector3.new(3.6, 11.2, -0.5), GOLD, METAL))
	end
end

-- Fountain with a water jet
local function makeFountain(name, x, y, z, glow)
	cyl(name .. "Basin", 17, 2.6, Vector3.new(x, y + 1.3, z), NAVY_LIGHT, MARBLE)
	decorate(cyl(name .. "BasinGold", 17.8, 0.4, Vector3.new(x, y + 2.3, z), GOLD, METAL))
	local pool = decorate(cyl(name .. "Water", 14.4, 0.5, Vector3.new(x, y + 2.65, z), WATER, GLASS))
	pool.Transparency = 0.3
	cyl(name .. "Column", 2.6, 7, Vector3.new(x, y + 6, z), NAVY, GRANITE)
	cyl(name .. "Bowl", 8, 1.2, Vector3.new(x, y + 9.6, z), NAVY_LIGHT, MARBLE)
	local bowlWater = decorate(cyl(name .. "BowlWater", 6.6, 0.4, Vector3.new(x, y + 10.3, z), WATER, GLASS))
	bowlWater.Transparency = 0.3
	local gem = decorate(ball(name .. "Gem", 2, Vector3.new(x, y + 11.6, z), glow, NEON))
	gem.Transparency = 0.15

	local jet = Instance.new("ParticleEmitter")
	jet.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	jet.Color = ColorSequence.new(Color3.fromRGB(190, 225, 255))
	jet.LightEmission = 0.5
	jet.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.2) })
	jet.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	jet.Lifetime = NumberRange.new(1.2, 1.8)
	jet.Speed = NumberRange.new(8, 13)
	jet.SpreadAngle = Vector2.new(25, 25)
	jet.Acceleration = Vector3.new(0, -26, 0)
	jet.Rate = 22
	jet.Parent = gem
end

-- Gate pylon: base, gold plinth, carved panels, cornice, lantern tower. "cf" is the base center.
local function makePylon(name, cf, width, depth, height, accent)
	local function sp(suffix, size, offset, color, material, turn)
		return makePart(name .. suffix, size, cf * CFrame.new(offset) * (turn or CFrame.identity), color, material)
	end
	sp("Base", Vector3.new(width + 2, 4, depth + 2), Vector3.new(0, 2, 0), NAVY_DARK, GRANITE)
	decorate(sp("BaseTrim", Vector3.new(width + 2.6, 0.6, depth + 2.6), Vector3.new(0, 4.3, 0), GOLD, METAL))

	local shaftHeight = height - 7.1
	sp("Shaft", Vector3.new(width, shaftHeight, depth), Vector3.new(0, 4.6 + shaftHeight / 2, 0), NAVY, SLATE)

	local panelHeight = shaftHeight * 0.6
	local panelY = 4.6 + shaftHeight * 0.5
	for _, face in ipairs({ -1, 1 }) do
		decorate(sp("PanelFrame", Vector3.new(width * 0.62, panelHeight + 0.8, 0.4),
			Vector3.new(0, panelY, face * (depth / 2 + 0.1)), GOLD, METAL))
		decorate(sp("PanelInset", Vector3.new(width * 0.56, panelHeight, 0.4),
			Vector3.new(0, panelY, face * (depth / 2 + 0.25)), NAVY_DARK, SLATE))
		local rune = decorate(sp("PanelRune", Vector3.new(width * 0.2, width * 0.2, 0.2),
			Vector3.new(0, panelY, face * (depth / 2 + 0.5)), accent, NEON, CFrame.Angles(0, 0, math.rad(45))))
		rune.Transparency = 0.2
	end

	local yTop = 4.6 + shaftHeight
	sp("Cornice", Vector3.new(width + 1.6, 2, depth + 1.6), Vector3.new(0, yTop + 1, 0), NAVY_LIGHT, MARBLE)
	decorate(sp("CorniceTrim", Vector3.new(width + 2, 0.5, depth + 2), Vector3.new(0, yTop + 2.25, 0), GOLD, METAL))

	local lanternWidth = width * 0.66
	sp("Lantern", Vector3.new(lanternWidth, 5, lanternWidth), Vector3.new(0, yTop + 5, 0), NAVY_LIGHT, MARBLE)
	local glow = decorate(sp("LanternGlow", Vector3.new(lanternWidth * 0.7, 3, lanternWidth + 0.8),
		Vector3.new(0, yTop + 5, 0), accent, NEON))
	glow.Transparency = 0.25
	sp("LanternRoof", Vector3.new(lanternWidth + 1.2, 0.8, lanternWidth + 1.2), Vector3.new(0, yTop + 7.9, 0), GOLD, METAL)
	local finial = decorate(makePart(name .. "Finial", Vector3.new(1.6, 1.6, 1.6),
		cf * CFrame.new(0, yTop + 9.2, 0), accent, NEON, Enum.PartType.Ball))
	finial.Transparency = 0.15
end

-- Purple and pink blossom tree: trunk + four round leaf clusters
local function makeBlossomTree(name, x, baseY, z, scale)
	local trunkHeight = 14 * scale
	cyl(name .. "Trunk", 2.6 * scale, trunkHeight, Vector3.new(x, baseY + trunkHeight / 2, z),
		Color3.fromRGB(88, 60, 78), Enum.Material.Wood)
	local colors = {
		Color3.fromRGB(190, 100, 235), Color3.fromRGB(240, 130, 215),
		Color3.fromRGB(160, 95, 225), Color3.fromRGB(250, 160, 225),
	}
	local blobs = {
		{ Vector3.new(0, 1, 0), 13 },
		{ Vector3.new(4.5, -1, 1.5), 9 },
		{ Vector3.new(-4, 0, -2.5), 9 },
		{ Vector3.new(0.5, 4, -1), 8 },
	}
	local crown = Vector3.new(x, baseY + trunkHeight, z)
	for i, blob in ipairs(blobs) do
		local leaf = ball(name .. "Leaves" .. i, blob[2] * scale, crown + blob[1] * scale,
			colors[(i - 1) % #colors + 1], Enum.Material.LeafyGrass)
		leaf.CanCollide = false
	end
end

-- Small open-air shrine (for the floating islands)
local function makeShrine(name, x, y, z)
	makePart(name .. "Step", Vector3.new(16, 0.6, 16), CFrame.new(x, y + 0.3, z), NAVY, GRANITE)
	makePart(name .. "Floor", Vector3.new(13, 1, 13), CFrame.new(x, y + 0.5, z), NAVY_LIGHT, MARBLE)
	for _, ox in ipairs({ -5, 5 }) do
		for _, oz in ipairs({ -5, 5 }) do
			cyl(name .. "Post", 1.4, 8, Vector3.new(x + ox, y + 5, z + oz), NAVY_LIGHT, MARBLE)
		end
	end
	makePart(name .. "Roof", Vector3.new(15, 1, 15), CFrame.new(x, y + 9.5, z), NAVY, GRANITE)
	makePart(name .. "RoofTop", Vector3.new(9, 1.2, 9), CFrame.new(x, y + 10.7, z), GOLD, METAL)
	local orb = decorate(ball(name .. "Orb", 2.4, Vector3.new(x, y + 3, z), CYAN, NEON))
	orb.Transparency = 0.2
end

------------------------------------------------------------------
-- 1. THE FLOATING ISLAND UNDER THE ARENA
------------------------------------------------------------------
target = scenery
local tierRadii = { 158, 130, 102, 74, 48, 26 }
local tierTop = -1
for i, radius in ipairs(tierRadii) do
	cyl("IslandTier" .. i, radius * 2, 24, Vector3.new(0, tierTop - 12, 0),
		Color3.fromRGB(70 - i * 3, 120 - i * 5, 170 - i * 5), SLATE)
	tierTop -= 24
end
target = arena

------------------------------------------------------------------
-- 2. FLOOR, STEPS AND THE CENTRAL PLATFORM
------------------------------------------------------------------
local FLOOR_R = 150
cyl("Floor", FLOOR_R * 2, 1, Vector3.new(0, -0.5, 0), NAVY_DARK, SLATE)      -- top surface at height 0

-- Outer walkway: layered rings, each a hair higher than the one outside it
disc("WalkRim", 148.6, 0.02, GOLD, METAL)
disc("WalkA", 147.8, 0.04, NAVY, SLATE)
disc("WalkInlay", 130.6, 0.05, GOLD, METAL)
disc("WalkA2", 129.6, 0.06, NAVY, SLATE)
disc("WalkLine", 115.8, 0.07, GOLD, METAL)
disc("WalkB", 115, 0.08, NAVY_LIGHT, SLATE)
disc("WalkLine2", 99.8, 0.09, GOLD, METAL)
disc("WalkC", 99, 0.1, NAVY, SLATE)

-- Stone tiles on the outer walkway (spawn pads sit on the middle ring)
tileRing("WalkTile", 107, 62, 12, 0.14, TILE_A, TILE_B, MARBLE)
tileRing("WalkTile", 122, 70, 11.5, 0.14, TILE_B, TILE_A, MARBLE)
tileRing("WalkTile", 138, 78, 13, 0.14, TILE_A, TILE_B, MARBLE)

-- Cracks and wear
for _ = 1, 36 do
	local crack = decorate(onRing("Crack", rng:NextNumber(102, 146), rng:NextNumber(0, TAU), 0.215,
		Vector3.new(0.2, 0.03, rng:NextNumber(3, 8)), Color3.fromRGB(120, 140, 185), SLATE))
	crack.CFrame = crack.CFrame * CFrame.Angles(0, rng:NextNumber(-1.2, 1.2), 0)
end

-- Gold plates marking the four entrances
for k = 0, 3 do
	local theta = (k / 4) * TAU
	local plate = decorate(onRing("EntrancePlate", 139, theta, 0.23, Vector3.new(9, 0.05, 9), GOLD, METAL))
	plate.CFrame = plate.CFrame * CFrame.Angles(0, math.rad(45), 0)
	local gem = decorate(onRing("EntranceGem", 139, theta, 0.27, Vector3.new(3.4, 0.05, 3.4), VIOLET, NEON))
	gem.CFrame = gem.CFrame * CFrame.Angles(0, math.rad(45), 0)
	gem.Transparency = 0.4
end


-- Ring of low steps (static, ground): r 90-94 (top .95) and r 94-100 (top .5). Annulus blocks so the floor zone stays open.
local function ringBand(name, rIn, rOut, count, top, thick, color, material, alt)
	local rMid = (rIn + rOut) / 2
	local chord = 2 * rOut * math.sin(math.pi / count) + 0.5
	for k = 0, count - 1 do
		local theta = (k / count) * TAU
		onRing(name, rMid, theta, top - thick / 2, Vector3.new(chord, thick, rOut - rIn),
			(alt and k % 2 == 1) and alt or color, material)
	end
end
ringBand("StepOuter", 94, 100, 96, 0.5, 0.5, NAVY_LIGHT, MARBLE)
ringBand("StepInner", 90, 94, 96, 0.95, 0.95, NAVY, MARBLE)
local function goldRing(name, r, count, top, width)
	local chord = 2 * r * math.sin(math.pi / count) + 0.4
	for k = 0, count - 1 do
		decorate(onRing(name, r, (k / count) * TAU, top, Vector3.new(chord, 0.06, width), GOLD, METAL))
	end
end
goldRing("StepGoldOuter", 98.4, 120, 0.53, 0.8)
goldRing("StepGoldInner", 94.2, 120, 0.98, 0.7)

-- Platform transition r 85-90 (static ground, protected) and the gold rim that hides the ragged crater edge
local PLAT_TOP = 1.4
ringBand("PlatEdge", 85, 90, 96, PLAT_TOP - 0.08, 1.3, STONE_PALE, MARBLE)
goldRing("PlatRim", 88.6, 120, PLAT_TOP - 0.04, 1.0)
goldRing("PlatRimIn", 85.4, 110, PLAT_TOP - 0.02, 1.2)

-- THE CRATERABLE FLOOR r 20-85 (voxel arena, 4-stud) -- replaces v4's platform zones/tiles
do
	local destructionFolder = ServerScriptService:FindFirstChild("Destruction")
	if destructionFolder and not options.noFloor then
		local FloorZone = require(destructionFolder:WaitForChild("FloorZone"))
		floorArena, floorInfo = FloorZone.create({
			parent = arena, voxelSize = 4, innerR = 20, outerR = 85, topY = PLAT_TOP,
			sectorDeg = options.floorSector,
		})
	else
		-- fallback (no destruction modules installed): plain static disc so the map is still viewable
		cyl("PlatformFallback", 170, PLAT_TOP, Vector3.new(0, PLAT_TOP / 2, 0), NAVY, MARBLE)
	end
end

-- Static protected centre r<20 with the v4 compass star
local layerTop = PLAT_TOP - 0.08
local function layer(name, radius, color, material)
	layerTop += 0.02
	disc(name, radius, layerTop, color, material)
	return layerTop
end
layer("PlatGoldC", 21, GOLD, METAL)
local zc = layer("PlatCenter", 20, NAVY, MARBLE)
local starY = zc + 0.06
for k = 0, 7 do
	local theta = (k / 8) * TAU
	local lengths = (k % 2 == 0) and { 19, 13, 7 } or { 14, 10, 6 }
	local widths = { 1.4, 2.8, 4.4 }
	for i = 1, 3 do
		decorate(onRing("StarRay", lengths[i] / 2, theta, starY + i * 0.02,
			Vector3.new(widths[i], 0.05, lengths[i]), GOLD, METAL))
	end
end
local starGlow = decorate(cyl("StarGlow", 10, 0.05, Vector3.new(0, starY + 0.12, 0), CYAN, NEON))
starGlow.Transparency = 0.45
decorate(cyl("StarCore", 4, 0.06, Vector3.new(0, starY + 0.16, 0), GOLD, METAL))

-- Spawn pads on the walkway (r=125, 12 pads)
do
	local padFolder = Instance.new("Folder")
	padFolder.Name = "SpawnPads"
	padFolder.Parent = arena
	local saved = target
	target = padFolder
	for k = 0, 11 do
		local th = math.rad(15 + 30 * k)
		local base = decorate(cyl("SpawnPad" .. (k + 1), 16, 0.4, Vector3.new(math.cos(th) * 125, 0.34, math.sin(th) * 125), STONE_PALE, MARBLE))
		base.CanCollide = true
		base.CanQuery = true
		local ring = decorate(cyl("SpawnPadRing", 12, 0.5, Vector3.new(math.cos(th) * 125, 0.38, math.sin(th) * 125), CYAN, NEON))
		ring.Transparency = 0.2
		base:SetAttribute("SpawnPad", true)
		base:SetAttribute("ProtectionRadius", 14)
		CollectionService:AddTag(base, "SpawnPad")
		spawnPads[#spawnPads + 1] = base
	end
	target = saved
end


-- Lamp posts on the outer walkway, just outside the steps
for k = 0, 15 do
	local theta = ((k + 0.5) / 16) * TAU
	makeLampPost("LampA" .. k, math.cos(theta) * 104, 0.1, math.sin(theta) * 104, (k % 2 == 0) and CYAN or VIOLET)
end

-- Eight grand pillars near the outer wall
for k = 0, 7 do
	local theta = ((k + 0.5) / 8) * TAU
	makePillar("Pillar" .. k, math.cos(theta) * 141, 0.2, math.sin(theta) * 141, 22, (k % 2 == 0) and CYAN or VIOLET)
end

------------------------------------------------------------------
-- 3. THE OUTER WALL: base, recessed window bays, gold line, cap, battlements, banners
------------------------------------------------------------------
local wallChord = 2 * WALL_R * math.sin(math.pi / SEGMENTS) + 0.8
local openings = { 0, 24, 48, 72 }       -- east, south, west, north (3 segments each are removed)

local function isOpening(k)
	for _, index in ipairs(openings) do
		local gap = math.abs((k - index + SEGMENTS / 2) % SEGMENTS - SEGMENTS / 2)
		if gap <= 1 then
			return true
		end
	end
	return false
end

for k = 0, SEGMENTS - 1 do
	if not isOpening(k) then
		local theta = (k / SEGMENTS) * TAU
		local wx, wz = math.cos(theta) * WALL_R, math.sin(theta) * WALL_R
		local facing = CFrame.Angles(0, math.pi / 2 - theta, 0)

		onRing("WallBase", WALL_R, theta, 2, Vector3.new(wallChord, 4, WALL_THICK + 1.4), NAVY_DARK, GRANITE)

		if k % 6 == 3 then
			-- a recessed bay with a glowing arched window
			onRing("WallRecess", WALL_R + 1.2, theta, 7.25, Vector3.new(wallChord, 6.5, WALL_THICK - 2.4), NAVY_DARK, SLATE)
			local window = decorate(onRing("WallWindow", WALL_R - 0.8, theta, 7.4, Vector3.new(3.4, 4.6, 0.3), CYAN, NEON))
			window.Transparency = 0.35
			decorate(onRing("WallArchTop", WALL_R - 0.9, theta, 10, Vector3.new(4.6, 0.6, 0.6), GOLD, METAL))
			for _, side in ipairs({ -1, 1 }) do
				decorate(onRing("WallArchSide", WALL_R - 0.9, theta + side * 2.1 / WALL_R, 7.4,
					Vector3.new(0.6, 5, 0.6), GOLD, METAL))
			end
		else
			onRing("WallBody", WALL_R, theta, 7.25, Vector3.new(wallChord, 6.5, WALL_THICK), NAVY, SLATE)
		end

		decorate(onRing("WallGold", WALL_R - 3.1, theta, 10.8, Vector3.new(wallChord, 0.5, 0.5), GOLD, METAL))
		onRing("WallCap", WALL_R, theta, 11.6, Vector3.new(wallChord, 1.2, WALL_THICK + 1.4), NAVY_LIGHT, MARBLE)
		if k % 2 == 0 then
			onRing("Merlon", WALL_R, theta, 13.8, Vector3.new(wallChord * 0.5, 3.2, WALL_THICK), NAVY_LIGHT, MARBLE)
		end

		addBarrier(CFrame.new(wx, BARRIER_H / 2 - 10, wz) * facing, Vector3.new(wallChord, BARRIER_H, 3))

		if k % 6 == 5 then
			hangBanner("WallBanner",
				CFrame.new(math.cos(theta) * (WALL_R - 3.2), 6.4, math.sin(theta) * (WALL_R - 3.2)) * facing)
		end

		if k % 12 == 6 then
			-- a spout in the wall with a waterfall pouring off the island
			onRing("WaterSpout", WALL_R + 3.6, theta, 6.5, Vector3.new(4, 4, 4), GOLD_DARK, METAL)
			makeWaterfall(Vector3.new(math.cos(theta) * 159.2, 7.5, math.sin(theta) * 159.2), 7, 120, math.pi / 2 - theta)
		end
	end
end

------------------------------------------------------------------
-- 4. FOUR CRYSTAL PLATFORMS (raised 8, each with its own design)
------------------------------------------------------------------
local function makeCrystalPlatform(label, theta, accent, style)
	local cx, cz = math.cos(theta) * 132, math.sin(theta) * 132
	local n = "Plat" .. label

	cyl(n .. "Body", 26, 8, Vector3.new(cx, 4, cz), NAVY, GRANITE)
	decorate(cyl(n .. "GoldLip", 27.4, 0.5, Vector3.new(cx, 7.4, cz), GOLD, METAL))
	decorate(cyl(n .. "Plate", 25, 0.2, Vector3.new(cx, 8, cz), NAVY_LIGHT, MARBLE))
	tileRingAt(n .. "Tile", cx, cz, 8.8, 14, 5.4, 8.16, TILE_A, TILE_C, MARBLE)
	local pedTop = makePedestal(n, cx, 8.1, cz, 4.4)

	-- stairs climb outward from the walkway to the platform edge
	local outward = Vector3.new(math.cos(theta), 0, math.sin(theta))
	local startPos = Vector3.new(math.cos(theta) * 99, 0, math.sin(theta) * 99)
	makeStairs(n, startPos, outward, 8, 1, 2.5, 12, 0, NAVY_LIGHT, GOLD)
	stairRails(n, startPos, outward, 8, 1, 2.5, 12, 0, NAVY_LIGHT, GOLD)

	-- low wall around the platform, open where the stairs arrive
	local inward = theta + math.pi
	for k = 0, 23 do
		local phi = (k / 24) * TAU
		if angleGap(phi, inward) > 0.56 then
			local px, pz = cx + math.cos(phi) * 12.4, cz + math.sin(phi) * 12.4
			local facing = CFrame.Angles(0, math.pi / 2 - phi, 0)
			makePart(n .. "Parapet", Vector3.new(3.6, 2.4, 1.2), CFrame.new(px, 9.2, pz) * facing, NAVY_LIGHT, MARBLE)
			decorate(makePart(n .. "ParapetTrim", Vector3.new(3.8, 0.25, 1.5), CFrame.new(px, 10.5, pz) * facing, GOLD, METAL))
			addBarrier(CFrame.new(px, BARRIER_H / 2 - 10, pz) * facing, Vector3.new(3.6, BARRIER_H, 2.4))
		end
	end

	-- two lamp posts flanking the stairs
	for _, side in ipairs({ -1, 1 }) do
		local phi = inward + side * 0.62
		makeLampPost("Lamp" .. label .. (side + 2), cx + math.cos(phi) * 11.2, 8.1, cz + math.sin(phi) * 11.2, accent)
	end

	if style == "fire" then
		-- FIRE SHRINE: a great flame bowl and four flame pillars
		local bowl = makePart(n .. "Bowl", Vector3.new(7, 1.4, 7), CFrame.new(cx, pedTop + 0.7, cz),
			GOLD_DARK, METAL)
		addFire(bowl, 3.2)
		for k = 0, 3 do
			local phi = theta + math.rad(45 + k * 90)
			makePillar(n .. "Fire" .. k, cx + math.cos(phi) * 8.2, 8.1, cz + math.sin(phi) * 8.2, 12, ORANGE)
		end
	else
		local crystal = makeCrystal(n .. "Crystal", arena, cx, pedTop, cz, 14, accent, true)
		animate(crystal, 35, 1.2, 1.4)

		if style == "water" then
			local pool = decorate(cyl(n .. "Pool", 17, 0.4, Vector3.new(cx, 8.3, cz), WATER, GLASS))
			pool.Transparency = 0.35
			local sparkle = Instance.new("ParticleEmitter")
			sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			sparkle.Color = ColorSequence.new(CYAN)
			sparkle.LightEmission = 0.6
			sparkle.Size = NumberSequence.new(0.7)
			sparkle.Lifetime = NumberRange.new(1.5, 2.5)
			sparkle.Speed = NumberRange.new(1, 3)
			sparkle.Rate = 10
			sparkle.Parent = pool
		elseif style == "sky" then
			local ring = Instance.new("Model")
			ring.Name = n .. "Ring"
			ring.Parent = arena
			local previous = target
			target = ring
			for k = 0, 11 do
				local piece = decorate(onRingAt(n .. "RingPiece", cx, cz, 8, (k / 12) * TAU, 20,
					Vector3.new(4.6, 0.8, 1.4), accent, NEON))
				piece.Transparency = 0.3
			end
			target = previous
			animate(ring, 25, 0.6, 1.2)
		elseif style == "arcane" then
			for k = 0, 7 do
				local rune = decorate(onRingAt(n .. "Rune", cx, cz, 8, (k / 8) * TAU, 8.3,
					Vector3.new(2.6, 0.06, 2.6), VIOLET, NEON))
				rune.CFrame = rune.CFrame * CFrame.Angles(0, math.rad(45), 0)
				rune.Transparency = 0.4
			end
		end
	end
end

makeCrystalPlatform("NE", -math.pi / 4, BLUE_GLOW, "sky")
makeCrystalPlatform("SE", math.pi / 4, ORANGE, "fire")
makeCrystalPlatform("SW", 3 * math.pi / 4, CYAN, "water")
makeCrystalPlatform("NW", -3 * math.pi / 4, VIOLET, "arcane")

------------------------------------------------------------------
-- 5. NORTH AND SOUTH GATES: monumental gate, grand stairs, and a court with a monument
------------------------------------------------------------------
local function buildGate(label, s)
	local north = (s == -1)
	local accent = north and VIOLET or CYAN
	local gz = s * WALL_R
	local n = "Gate" .. label

	-- pylons, arch and crown
	for _, side in ipairs({ -1, 1 }) do
		makePylon(n .. "Pylon", CFrame.new(side * 21, 0, gz), 12, 14, 38, accent)
	end
	makeArch(n .. "Arch", CFrame.new(0, 0, gz), 30, 16, 12, 2.8, NAVY_LIGHT, GOLD)
	makePart(n .. "Pediment", Vector3.new(54, 4, 13), CFrame.new(0, 36, gz), NAVY, GRANITE)
	decorate(makePart(n .. "PedimentTrim", Vector3.new(54.6, 0.5, 13.6), CFrame.new(0, 38.25, gz), GOLD, METAL))
	makePart(n .. "Crown1", Vector3.new(24, 3, 11), CFrame.new(0, 40.5, gz), NAVY_LIGHT, MARBLE)
	makePart(n .. "Crown2", Vector3.new(14, 3, 9), CFrame.new(0, 43.5, gz), NAVY, GRANITE)
	decorate(makePart(n .. "CrownTrim", Vector3.new(14.6, 0.5, 9.6), CFrame.new(0, 45.25, gz), GOLD, METAL))
	animate(makeCrystal(n .. "CrownCrystal", arena, 0, 45.5, gz, 13, accent, true), 22, 0.8, 1.2)
	if not north then
		for _, side in ipairs({ -1, 1 }) do
			animate(makeCrystal(n .. "CrownShard", arena, side * 10, 42, gz, 8, accent, false), 18, 0.6, 1.1)
		end
	end

	-- grand staircase up to the court (16 steps, rises 8)
	local dir = Vector3.new(0, 0, s)
	local stairStart = Vector3.new(0, 0, s * 159)
	makeStairs(n, stairStart, dir, 16, 0.5, 2.5, 30, 0, NAVY_LIGHT, GOLD)
	stairRails(n, stairStart, dir, 16, 0.5, 2.5, 30, 0, NAVY_LIGHT, GOLD)

	-- the court
	local courtZ = s * 223
	makePart(n .. "CourtBase", Vector3.new(68, 10, 48), CFrame.new(0, 3, courtZ), NAVY, GRANITE)
	for i = 0, 7 do
		for j = 0, 5 do
			decorate(makePart(n .. "CourtTile", Vector3.new(8.1, 0.12, 7.6),
				CFrame.new(-34 + 4.25 + i * 8.5, 8.06, s * (203 + j * 8)),
				((i + j) % 2 == 0) and TILE_A or TILE_B, MARBLE))
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		decorate(makePart(n .. "CourtGold", Vector3.new(0.6, 0.2, 48), CFrame.new(side * 33.4, 8.1, courtZ), GOLD, METAL))
	end

	-- court railings (the stairs arrive in the middle of the front edge)
	local function courtRail(x1, z1, x2, z2)
		railing(n .. "CourtRail", Vector3.new(x1, 8, s * z1), Vector3.new(x2, 8, s * z2), 3.2, NAVY_LIGHT, GOLD)
	end
	courtRail(-33.2, 199.8, -33.2, 247)
	courtRail(33.2, 199.8, 33.2, 247)
	courtRail(-33.2, 199.8, -14.1, 199.8)
	courtRail(14.1, 199.8, 33.2, 199.8)
	barrierLine(Vector3.new(-34, 0, s * 249), Vector3.new(34, 0, s * 249))

	-- fountain, statues and blossom trees
	makeFountain(n .. "Fountain", 0, 8, s * 222, accent)
	for i, side in ipairs({ -1, 1 }) do
		makeStatue(label .. "Stat" .. i, north and "angel" or "guardian", side * 26, 8, s * 207, north and math.pi or 0)
		makeBlossomTree("Break_" .. label .. "Tree" .. i .. "_", side * 28, 8, s * 226, 1)
	end

	-- the monument facade at the far end
	makePart(n .. "Facade", Vector3.new(60, 24, 6), CFrame.new(0, 20, s * 244), NAVY, SLATE)
	makePart(n .. "FacadeCornice", Vector3.new(62, 2, 8), CFrame.new(0, 33, s * 244), NAVY_LIGHT, MARBLE)
	decorate(makePart(n .. "FacadeTrim", Vector3.new(62.4, 0.5, 8.4), CFrame.new(0, 34.25, s * 244), GOLD, METAL))
	makeArch(n .. "Door", CFrame.new(0, 8, s * 241.3), 14, 10, 2, 2, NAVY_LIGHT, GOLD)
	local portal = decorate(makePart(n .. "Portal", Vector3.new(14, 10, 0.6), CFrame.new(0, 13, s * 240.8), accent, NEON))
	portal.Transparency = 0.3
	local portalTop = decorate(makePart(n .. "PortalTop", Vector3.new(0.6, 14, 14), CFrame.new(0, 18, s * 240.8)
		* CFrame.Angles(0, math.rad(90), 0), accent, NEON, Enum.PartType.Cylinder))
	portalTop.Transparency = 0.3
	for _, side in ipairs({ -1, 1 }) do
		makePillar(n .. "Col" .. (side + 2), side * 18, 8, s * 238, 16, accent)
		makePylon(n .. "CourtTower", CFrame.new(side * 31, 8, s * 244), 9, 9, 36, accent)
		hangBanner(n .. "Banner", CFrame.new(side * 8.5, 20, s * 240.6) * CFrame.Angles(0, north and math.pi or 0, 0))
	end
	animate(makeCrystal(n .. "FacadeCrystal", arena, 0, 35.2, s * 244, 12, accent, true), 24, 0.8, 1.2)

	-- waterfalls pouring off both sides of the court
	for _, side in ipairs({ -1, 1 }) do
		makePart(n .. "Spout", Vector3.new(4, 4, 6), CFrame.new(side * 35.5, 6, s * 215), GOLD_DARK, METAL)
		makeWaterfall(Vector3.new(side * 37.8, 7.5, s * 215), 7, 110, math.pi / 2)
	end

	-- rock under the court and the stairs
	target = scenery
	for i, radius in ipairs({ 40, 30, 20, 11 }) do
		cyl(n .. "CourtRock" .. i, radius * 2, 14, Vector3.new(0, -2 - (i - 0.5) * 14, courtZ), ROCK, SLATE)
	end
	makePart(n .. "StairRock", Vector3.new(28, 20, 42), CFrame.new(0, -12, s * 179), ROCK, SLATE)
	target = arena
end

buildGate("North", -1)
buildGate("South", 1)

------------------------------------------------------------------
-- 6. EAST AND WEST: small gate, bridge, and a crystal tower
------------------------------------------------------------------
local function buildSideGate(label, side)
	local n = "Side" .. label
	local base = CFrame.new(side * WALL_R, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)    -- local X runs across the opening
	for _, lateral in ipairs({ -1, 1 }) do
		makePylon(n .. "Pylon", base * CFrame.new(lateral * 11.5, 0, 0), 7, 10, 24, CYAN)
	end
	makeArch(n .. "Arch", base, 16, 8, 9, 2.2, NAVY_LIGHT, GOLD)
	makePart(n .. "Lintel", Vector3.new(30, 5, 10), base * CFrame.new(0, 21, 0), NAVY, GRANITE)
	decorate(makePart(n .. "LintelTrim", Vector3.new(30.4, 0.5, 10.4), base * CFrame.new(0, 23.75, 0), GOLD, METAL))
	animate(makeCrystal(n .. "Crown", arena, side * WALL_R, 24, 0, 9, BLUE_GLOW, false), 20, 0.6, 1.1)
end

local function buildBridgeTower(label, sx)
	local n = "Bridge" .. label

	-- bridge deck with tiles, gold edges, railings and supports underneath
	makePart(n .. "Deck", Vector3.new(24, 2, 16), CFrame.new(sx * 168, -1, 0), NAVY_LIGHT, MARBLE)
	for i = 0, 2 do
		for j = 0, 1 do
			decorate(makePart(n .. "DeckTile", Vector3.new(7.6, 0.12, 7.4), CFrame.new(sx * (160 + i * 8), 0.07, -4 + j * 8),
				((i + j) % 2 == 0) and TILE_A or TILE_C, MARBLE))
		end
	end
	for _, zEdge in ipairs({ -7.5, 7.5 }) do
		decorate(makePart(n .. "DeckGold", Vector3.new(24, 0.2, 0.6), CFrame.new(sx * 168, 0.1, zEdge), GOLD, METAL))
		railing(n .. "Rail", Vector3.new(sx * 156, 0, zEdge * 0.987), Vector3.new(sx * 180, 0, zEdge * 0.987), 3.2, NAVY_LIGHT, GOLD)
	end
	for _, xp in ipairs({ 163, 175 }) do
		for _, zp in ipairs({ -5.5, 5.5 }) do
			makePart(n .. "PierCap", Vector3.new(3.6, 1.6, 3.6), CFrame.new(sx * xp, -2.8, zp), NAVY_LIGHT, MARBLE)
			cyl(n .. "PierShaft", 2.4, 16, Vector3.new(sx * xp, -11.6, zp), NAVY, GRANITE)
			decorate(cyl(n .. "PierBand", 3, 0.5, Vector3.new(sx * xp, -4.2, zp), GOLD, METAL))
		end
		makePart(n .. "PierBeam", Vector3.new(2, 1.2, 13), CFrame.new(sx * xp, -3, 0), NAVY, GRANITE)
	end

	-- stairs up to the tower (10 steps, rises 10)
	local stairStart = Vector3.new(sx * 180, 0, 0)
	local dir = Vector3.new(sx, 0, 0)
	makeStairs(n, stairStart, dir, 10, 1, 2.5, 17, 0, NAVY_LIGHT, GOLD)
	stairRails(n, stairStart, dir, 10, 1, 2.5, 17, 0, NAVY_LIGHT, GOLD)

	-- the tower platform
	local cx = sx * 222
	cyl(n .. "TowerBody", 40, 12, Vector3.new(cx, 4, 0), NAVY, GRANITE)
	decorate(cyl(n .. "TowerLip", 41.4, 0.5, Vector3.new(cx, 9.4, 0), GOLD, METAL))
	decorate(cyl(n .. "TowerFloor", 32, 0.2, Vector3.new(cx, 10, 0), NAVY_LIGHT, MARBLE))
	for k = 0, 3 do
		decorate(makePart(n .. "TowerRay", Vector3.new(1.6, 0.06, 28),
			CFrame.new(cx, 10.14, 0) * CFrame.Angles(0, k * math.pi / 4, 0), GOLD, METAL))
	end

	local pedTop = makePedestal(n .. "Tower", cx, 10.05, 0, 5.2)
	animate(makeCrystal(n .. "Crystal", arena, cx, pedTop, 0, 16, BLUE_GLOW, true), 30, 1.2, 1.3)

	-- low wall around the tower, open where the stairs arrive
	local stairAngle = (sx == 1) and math.pi or 0
	for k = 0, 27 do
		local phi = (k / 28) * TAU
		if angleGap(phi, stairAngle) >= 0.45 then
			local px, pz = cx + math.cos(phi) * 19.2, math.sin(phi) * 19.2
			local facing = CFrame.Angles(0, math.pi / 2 - phi, 0)
			makePart(n .. "Parapet", Vector3.new(4.7, 2.6, 1.2), CFrame.new(px, 11.3, pz) * facing, NAVY_LIGHT, MARBLE)
			decorate(makePart(n .. "ParapetTrim", Vector3.new(4.9, 0.25, 1.5), CFrame.new(px, 12.7, pz) * facing, GOLD, METAL))
			addBarrier(CFrame.new(px, BARRIER_H / 2 - 10, pz) * facing, Vector3.new(4.7, BARRIER_H, 2.4))
		end
	end

	-- pillars around the crystal (skipping the stairs side)
	for k = 0, 7 do
		local phi = (k / 8) * TAU
		if angleGap(phi, stairAngle) > 0.9 then
			makePillar(n .. "Pil" .. k, cx + math.cos(phi) * 13, 10.05, math.sin(phi) * 13, 14, (k % 2 == 0) and CYAN or BLUE_GLOW)
		end
	end

	-- waterfalls off the north and south edges of the tower
	for _, zSide in ipairs({ -1, 1 }) do
		makePart(n .. "Spout", Vector3.new(4, 4, 3), CFrame.new(cx, 7, zSide * 20.6), GOLD_DARK, METAL)
		makeWaterfall(Vector3.new(cx, 8.2, zSide * 22.4), 6, 110, 0)
	end

	-- rock under the tower
	target = scenery
	for i, radius in ipairs({ 23, 17, 11, 6 }) do
		cyl(n .. "TowerRock" .. i, radius * 2, 14, Vector3.new(cx, -2 - (i - 0.5) * 14, 0), ROCK, SLATE)
	end
	makePart(n .. "StairRock", Vector3.new(26, 14, 18), CFrame.new(sx * 192, -9, 0), ROCK, SLATE)
	target = arena
end

buildSideGate("East", 1)
buildSideGate("West", -1)
buildBridgeTower("East", 1)
buildBridgeTower("West", -1)

------------------------------------------------------------------
-- 7. THE SURROUNDINGS: floating islands, mountains, rocks, clouds, magic
------------------------------------------------------------------
target = scenery

-- Floating islands with blossom trees, waterfalls, shrines and crystals
for i = 1, ISLAND_COUNT do
	local angle = (i / ISLAND_COUNT) * TAU + rng:NextNumber(-0.2, 0.2)
	local distance = rng:NextNumber(340, 520)
	local radius = rng:NextNumber(26, 50)
	local x, z = math.cos(angle) * distance, math.sin(angle) * distance
	local top = rng:NextNumber(-10, 60)

	cyl("SkyGrass" .. i, radius * 2, 3, Vector3.new(x, top - 1.5, z), Color3.fromRGB(80, 200, 130), Enum.Material.Grass)
	local rockRadius = radius * 0.92
	local rockTop = top - 3
	for tier = 1, 4 do
		cyl("SkyRock" .. i .. "_" .. tier, rockRadius * 2, 12, Vector3.new(x, rockTop - 6, z),
			Color3.fromRGB(50 - tier * 3, 100 - tier * 5, 170 - tier * 6), SLATE)
		rockTop -= 12
		rockRadius *= 0.66
	end
	for t = 1, rng:NextInteger(1, 2) do
		local a = rng:NextNumber(0, TAU)
		local d = rng:NextNumber(0, radius * 0.55)
		makeBlossomTree("SkyTree" .. i .. "_" .. t, x + math.cos(a) * d, top, z + math.sin(a) * d, rng:NextNumber(0.9, 1.5))
	end
	if i % 3 == 0 then
		makeWaterfall(Vector3.new(x + radius * 0.95, top - 3, z), 6, 60, math.pi / 2)
	end
	if i % 4 == 0 then
		makeShrine("SkyShrine" .. i, x, top, z)
	end
	if i % 5 == 1 then
		makeCrystal("SkyCrystal" .. i, scenery, x + radius * 0.35, top, z, 9, PINK, false)
	end
end

-- Distant stepped mountains with snowy tops
for i = 1, MOUNTAIN_COUNT do
	local angle = (i / MOUNTAIN_COUNT) * TAU + rng:NextNumber(-0.18, 0.18)
	local distance = rng:NextNumber(680, 820)
	local base = rng:NextNumber(90, 140)
	local x, z = math.cos(angle) * distance, math.sin(angle) * distance
	for tier = 1, 7 do
		local shade = tier / 7
		cyl("Mountain" .. i .. "_" .. tier, base * (1.05 - tier * 0.13) * 2, 42,
			Vector3.new(x, -70 + (tier - 0.5) * 42, z),
			(tier == 7) and Color3.fromRGB(245, 250, 255) or Color3.fromRGB(40 + shade * 50, 90 + shade * 50, 160 + shade * 40),
			SLATE)
	end
end

-- Floating rocks that drift and turn
for i = 1, ROCK_COUNT do
	local angle = rng:NextNumber(0, TAU)
	local distance = rng:NextNumber(190, 300)
	local size = rng:NextNumber(6, 14)
	local rock = decorate(makePart("FloatingRock" .. i, Vector3.new(size, size * 0.8, size * 0.9),
		CFrame.new(math.cos(angle) * distance, rng:NextNumber(45, 100), math.sin(angle) * distance)
			* CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 3), rng:NextNumber(0, 1)),
		ROCK, SLATE))
	animate(rock, rng:NextNumber(4, 12), rng:NextNumber(1.5, 3), rng:NextNumber(0.6, 1.2))
end

-- Clouds above, and a sea of clouds below
for i = 1, CLOUD_COUNT do
	local angle = rng:NextNumber(0, TAU)
	local distance = rng:NextNumber(200, 600)
	local below = (i % 2 == 0)
	local height = below and rng:NextNumber(-110, -70) or rng:NextNumber(120, 190)
	for _ = 1, rng:NextInteger(3, 5) do
		local cloud = decorate(cyl("Cloud" .. i, rng:NextNumber(40, 90), rng:NextNumber(6, 10),
			Vector3.new(
				math.cos(angle) * distance + rng:NextNumber(-30, 30),
				height + rng:NextNumber(-3, 3),
				math.sin(angle) * distance + rng:NextNumber(-30, 30)),
			Color3.fromRGB(250, 252, 255), PLASTIC))
		cloud.Transparency = 0.12
		cloud.CastShadow = false
	end
end

-- A halo of glowing blocks high above the arena
local halo = Instance.new("Model")
halo.Name = "CelestialHalo"
halo.Parent = scenery
target = halo
local haloCore = decorate(makePart("HaloCore", Vector3.new(1, 1, 1), CFrame.new(0, 85, 0), NAVY, PLASTIC))
haloCore.Transparency = 1
halo.PrimaryPart = haloCore
for i = 0, 31 do
	local angle = (i / 32) * TAU
	local isGold = (i % 4 == 0)
	local block = decorate(makePart("HaloBlock", Vector3.new(9.6, 2.5, 3.5),
		CFrame.new(math.cos(angle) * 48, 85, math.sin(angle) * 48) * CFrame.Angles(0, math.pi / 2 - angle, 0),
		isGold and GOLD or VIOLET, isGold and METAL or NEON))
	if not isGold then
		block.Transparency = 0.35
	end
end
animate(halo, 10, 0, 0)

-- A ring of floating stones, turning the other way
local stones = Instance.new("Model")
stones.Name = "OrbitStones"
stones.Parent = scenery
target = stones
local stonesCore = decorate(makePart("StonesCore", Vector3.new(1, 1, 1), CFrame.new(0, 60, 0), NAVY, PLASTIC))
stonesCore.Transparency = 1
stones.PrimaryPart = stonesCore
for i = 0, 9 do
	local angle = (i / 10) * TAU
	local size = rng:NextNumber(4, 7)
	decorate(makePart("OrbitStone", Vector3.new(size, size, size),
		CFrame.new(math.cos(angle) * 75, 60 + rng:NextNumber(-4, 4), math.sin(angle) * 75)
			* CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 3), 0),
		ROCK, SLATE))
end
animate(stones, -7, 0, 0)

-- Drifting sparkles over the whole map
target = scenery
local motePart = decorate(makePart("MagicMotes", Vector3.new(400, 80, 400), CFrame.new(0, 45, 0), NAVY, PLASTIC))
motePart.Transparency = 1
local motes = Instance.new("ParticleEmitter")
motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
motes.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, VIOLET),
	ColorSequenceKeypoint.new(0.5, CYAN),
	ColorSequenceKeypoint.new(1, PINK),
})
motes.LightEmission = 0.7
motes.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0.8),
	NumberSequenceKeypoint.new(1, 0),
})
motes.Lifetime = NumberRange.new(6, 10)
motes.Speed = NumberRange.new(0.5, 2)
motes.SpreadAngle = Vector2.new(180, 180)
motes.Acceleration = Vector3.new(0, 0.5, 0)
motes.Rate = 70
motes.Parent = motePart
target = arena

------------------------------------------------------------------
-- 8. LIGHTING: bright daytime, clear sky, soft blue shadows
------------------------------------------------------------------
Lighting.ClockTime = 13.5
Lighting.Brightness = 3
Lighting.ExposureCompensation = 0.15
Lighting.Ambient = Color3.fromRGB(140, 160, 200)
Lighting.OutdoorAmbient = Color3.fromRGB(165, 185, 225)
Lighting.ColorShift_Top = Color3.fromRGB(255, 244, 220)
Lighting.GlobalShadows = true

for _, effectName in ipairs({ "ArenaAtmosphere", "ArenaColor", "ArenaBloom", "ArenaSunRays" }) do
	local oldEffect = Lighting:FindFirstChild(effectName)
	if oldEffect then
		oldEffect:Destroy()
	end
end

local atmosphere = Instance.new("Atmosphere")
atmosphere.Name = "ArenaAtmosphere"
atmosphere.Density = 0.22
atmosphere.Offset = 0.15
atmosphere.Color = Color3.fromRGB(170, 205, 255)
atmosphere.Decay = Color3.fromRGB(255, 205, 190)
atmosphere.Glare = 0.2
atmosphere.Haze = 0.8
atmosphere.Parent = Lighting

local colorCorrection = Instance.new("ColorCorrectionEffect")
colorCorrection.Name = "ArenaColor"
colorCorrection.Saturation = 0.2
colorCorrection.Contrast = 0.08
colorCorrection.TintColor = Color3.fromRGB(255, 252, 245)
colorCorrection.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Name = "ArenaBloom"
bloom.Intensity = 0.25
bloom.Size = 22
bloom.Threshold = 1.6
bloom.Parent = Lighting

local sunRays = Instance.new("SunRaysEffect")
sunRays.Name = "ArenaSunRays"
sunRays.Intensity = 0.06
sunRays.Spread = 0.6
sunRays.Parent = Lighting

local partCount = #arena:GetDescendants()
print("ArenaBuilder: built " .. partCount .. " objects")
return { arena = arena, floor = floorArena, floorInfo = floorInfo, pads = spawnPads, partCount = partCount }
end

return ArenaBuilder
