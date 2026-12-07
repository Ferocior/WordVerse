--[[
	Materials.luau  (AI 3 — Destruction)
	Pure data. No Roblox services required except Color3 (only used for display).

	Damage types (strings, agreed interface with AI 2 — PROPOSED):
		"Blast", "Fire", "Ice", "Gravity", "Arcane", "Physical"
	Unlisted types use def.defaultMultiplier (default 1).
]]

local Materials = {}

Materials.Id = {
	Air = 0,
	Wood = 1,
	Stone = 2,
	Metal = 3,
	Crystal = 4,
	Arcane = 5,
	Bedrock = 6,
	-- Added in Stage 3 (Celestial Colosseum):
	Footing = 7, -- invisible anchor layer (no Part is ever rendered)
	Marble = 8,
	MarbleBlue = 9, -- Marble durability, different colour (floor patterns)
	MarbleDeep = 10,
	MarbleGold = 11,
	MarbleCyan = 12,
}

-- maxHp is per voxel. Values are INITIAL TUNING GUESSES, not tested balance.
local defs = {
	[1] = {
		name = "Wood",
		maxHp = 20,
		color = Color3.fromRGB(139, 94, 60),
		robloxMaterial = "Wood",
		transparency = 0,
		multipliers = { Fire = 2.5, Ice = 0.5 },
		defaultMultiplier = 1,
		debrisChance = 0.8,
	},
	[2] = {
		name = "Stone",
		maxHp = 60,
		color = Color3.fromRGB(125, 125, 130),
		robloxMaterial = "Slate",
		transparency = 0,
		multipliers = { Fire = 0.3 },
		defaultMultiplier = 1,
		debrisChance = 0.5,
	},
	[3] = {
		name = "Metal",
		maxHp = 200,
		color = Color3.fromRGB(170, 175, 185),
		robloxMaterial = "Metal",
		transparency = 0,
		multipliers = { Blast = 0.5, Fire = 0.2, Ice = 0.5, Gravity = 0.7 },
		defaultMultiplier = 0.5,
		debrisChance = 0.3,
	},
	[4] = {
		name = "Crystal",
		maxHp = 25,
		color = Color3.fromRGB(170, 110, 255),
		robloxMaterial = "Glass",
		transparency = 0.25,
		multipliers = { Blast = 1.5, Fire = 0.5, Arcane = 1.5 },
		defaultMultiplier = 1,
		debrisChance = 1,
		-- Distinctive behaviour: shattering damages adjacent Crystal voxels (chain reaction).
		shatter = { damage = 18 },
	},
	[5] = {
		name = "Arcane",
		maxHp = 120,
		color = Color3.fromRGB(60, 220, 200),
		robloxMaterial = "ForceField",
		transparency = 0,
		multipliers = { Arcane = 3 },
		defaultMultiplier = 0.25, -- resists everything except Arcane
		debrisChance = 1,
	},
	[6] = {
		name = "Bedrock",
		maxHp = math.huge,
		color = Color3.fromRGB(45, 45, 50),
		robloxMaterial = "Concrete",
		transparency = 0,
		multipliers = {},
		defaultMultiplier = 0,
		debrisChance = 0,
		anchor = true, -- structural support source
		indestructible = true,
	},
}

-- Stage 3 additions (existing materials above are unchanged). INITIAL TUNING GUESSES.
defs[7] = {
	name = "Footing",
	maxHp = math.huge,
	color = Color3.fromRGB(11, 30, 63),
	robloxMaterial = "Concrete",
	transparency = 0,
	multipliers = {},
	defaultMultiplier = 0,
	debrisChance = 0,
	anchor = true,
	indestructible = true,
	invisible = true, -- DestructionService never creates Parts for this material
}
defs[8] = {
	name = "Marble",
	maxHp = 80,
	color = Color3.fromRGB(243, 244, 246),
	robloxMaterial = "Marble",
	transparency = 0,
	multipliers = { Fire = 0.3 },
	defaultMultiplier = 1,
	debrisChance = 0.6,
}
local function marbleVariant(id: number, name: string, color: Color3)
	local copy = table.clone(defs[8])
	copy.name = name
	copy.color = color
	defs[id] = copy
end
marbleVariant(9, "MarbleBlue", Color3.fromRGB(30, 58, 138))
marbleVariant(10, "MarbleDeep", Color3.fromRGB(11, 30, 63))
marbleVariant(11, "MarbleGold", Color3.fromRGB(251, 191, 36))
marbleVariant(12, "MarbleCyan", Color3.fromRGB(34, 211, 238))

Materials.Defs = defs

function Materials.multiplier(def, damageType: string): number
	local m = def.multipliers[damageType]
	if m == nil then
		return def.defaultMultiplier
	end
	return m
end

return Materials
