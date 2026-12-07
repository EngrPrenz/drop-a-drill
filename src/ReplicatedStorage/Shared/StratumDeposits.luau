--!strict
-- Deterministic per-drill seeded deposits, layer scenery, Jackpot veins, Vein Fever, and bonus resolution for Drop a Drill.

local GameConfig = require(script.Parent.GameConfig)
local DrillMath = require(script.Parent.DrillMath)

local StratumDeposits = {}

export type BonusKind = "Luck" | "Mutation" | "Size" | "Cash" | "Power" | "Depth"

export type DepositStyle =
	"OreVein"
	| "CrystalCluster"
	| "FossilShell"
	| "FossilBones"
	| "FossilSkull"
	| "AmberNode"
	| "PotteryShard"
	| "MushroomCluster"
	| "MagmaPocket"
	| "GasPocket"
	| "VoidRift"
	| "CoreShard"
	| "CoinCache"

export type SceneryStyle =
	"Root"
	| "Pebble"
	| "ClayChunk"
	| "RockStreak"
	| "Crack"
	| "QuartzStreak"
	| "CaveCrack"
	| "EmberCrack"
	| "CorePulse"

export type DepositDef = {
	id: string,
	name: string,
	stratumId: string,
	bonusKind: BonusKind,
	bonusAmount: number,
	weight: number,
	style: DepositStyle,
	color: Color3,
	accentColor: Color3,
	material: Enum.Material,
	scale: number,
	modelFindId: string?,
	modelMutationId: string?,
	glows: boolean?,
}

export type SceneryDef = {
	style: SceneryStyle,
	color: Color3,
	material: Enum.Material,
	widthRange: { number },
	heightRange: { number },
}

export type SpawnedDeposit = {
	defId: string,
	stratumId: string,
	relX: number,
	worldY: number,
	depthMeters: number,
	scale: number,
	isJackpot: boolean,
}

export type SpawnedScenery = {
	stratumId: string,
	style: SceneryStyle,
	relX: number,
	worldY: number,
	width: number,
	height: number,
	rotDeg: number,
	color: Color3,
	material: Enum.Material,
}

export type ResolvedHit = {
	defId: string,
	name: string,
	stratumId: string,
	bonusKind: BonusKind,
	grantedValue: number,
	popupText: string,
	color: { number },
	relX: number,
	worldY: number,
	depthMeters: number,
	scale: number,
	isJackpot: boolean,
}

export type PlungeDepositSummary = {
	hitCount: number,
	comboMax: number,
	feverTriggered: boolean,
	luckBonus: number,
	mutationBonus: number,
	sizeBonus: number,
	bonusCash: number,
	bonusPower: number,
	bonusDepth: number,
}

export type PlungeResolution = {
	finalDepth: number,
	bonusDepth: number,
	luckBonus: number,
	mutationBonus: number,
	sizeBonus: number,
	bonusCash: number,
	bonusPower: number,
	hits: { ResolvedHit },
	summary: PlungeDepositSummary,
}

StratumDeposits.CAPS = {
	maxLuckBonus = 1.50,
	maxMutationBonus = 0.35,
	maxSizeShift = 1.00,
	maxDepthBonusFrac = 0.25,
}

StratumDeposits.FEVER_THRESHOLD = 5
StratumDeposits.FEVER_MULT = 1.25
StratumDeposits.JACKPOT_CHANCE = 0.22
StratumDeposits.JACKPOT_VALUE_MULT = 2.0
StratumDeposits.JACKPOT_SCALE_MULT = 1.48

local BONUS_COLORS: { [BonusKind]: Color3 } = {
	Luck = Color3.fromRGB(70, 210, 255),
	Mutation = Color3.fromRGB(215, 105, 255),
	Size = Color3.fromRGB(255, 195, 60),
	Cash = Color3.fromRGB(95, 238, 95),
	Power = Color3.fromRGB(255, 150, 45),
	Depth = Color3.fromRGB(255, 95, 130),
}

local function toRgbTuple(c: Color3): { number }
	return {
		math.floor(c.R * 255 + 0.5),
		math.floor(c.G * 255 + 0.5),
		math.floor(c.B * 255 + 0.5),
	}
end

StratumDeposits.DEPOSITS_BY_STRATUM = {
	Topsoil = {
		{
			id = "topsoil_copper_ore",
			name = "Copper Vein",
			stratumId = "Topsoil",
			bonusKind = "Luck",
			bonusAmount = 0.08,
			weight = 26,
			style = "OreVein",
			color = Color3.fromRGB(214, 124, 62),
			accentColor = Color3.fromRGB(255, 185, 110),
			material = Enum.Material.Metal,
			scale = 1.0,
			glows = false,
		},
		{
			id = "topsoil_amber_resin",
			name = "Amber Scarab",
			stratumId = "Topsoil",
			bonusKind = "Mutation",
			bonusAmount = 0.025,
			weight = 16,
			style = "AmberNode",
			color = Color3.fromRGB(245, 165, 35),
			accentColor = Color3.fromRGB(255, 230, 120),
			material = Enum.Material.Neon,
			scale = 0.95,
			modelFindId = "amber_beetle",
			glows = true,
		},
		{
			id = "topsoil_root_bone",
			name = "Buried Femur",
			stratumId = "Topsoil",
			bonusKind = "Size",
			bonusAmount = 0.10,
			weight = 20,
			style = "FossilBones",
			color = Color3.fromRGB(234, 224, 202),
			accentColor = Color3.fromRGB(190, 175, 150),
			material = Enum.Material.SmoothPlastic,
			scale = 1.05,
			modelFindId = "quartz_pebble",
			glows = false,
		},
		{
			id = "topsoil_coin_stash",
			name = "Buried Coin Cache",
			stratumId = "Topsoil",
			bonusKind = "Cash",
			bonusAmount = 4.0,
			weight = 22,
			style = "CoinCache",
			color = Color3.fromRGB(196, 114, 72),
			accentColor = Color3.fromRGB(255, 215, 58),
			material = Enum.Material.SmoothPlastic,
			scale = 1.0,
			modelFindId = "mossy_coin",
			glows = false,
		},
		{
			id = "topsoil_peat_seam",
			name = "Terra Amphora",
			stratumId = "Topsoil",
			bonusKind = "Power",
			bonusAmount = 1.8,
			weight = 20,
			style = "PotteryShard",
			color = Color3.fromRGB(188, 108, 72),
			accentColor = Color3.fromRGB(255, 175, 85),
			material = Enum.Material.Slate,
			scale = 1.0,
			modelFindId = "clay_pottery",
			glows = false,
		},
		{
			id = "topsoil_mole_burrow",
			name = "Hollow Burrow",
			stratumId = "Topsoil",
			bonusKind = "Depth",
			bonusAmount = 0.04,
			weight = 14,
			style = "GasPocket",
			color = Color3.fromRGB(54, 38, 26),
			accentColor = Color3.fromRGB(145, 235, 130),
			material = Enum.Material.Ground,
			scale = 1.1,
			glows = true,
		},
	},
	Shale = {
		{
			id = "shale_iron_vein",
			name = "Iron Ore Seam",
			stratumId = "Shale",
			bonusKind = "Luck",
			bonusAmount = 0.11,
			weight = 25,
			style = "OreVein",
			color = Color3.fromRGB(178, 188, 205),
			accentColor = Color3.fromRGB(235, 245, 255),
			material = Enum.Material.Metal,
			scale = 1.05,
			glows = false,
		},
		{
			id = "shale_glow_shroom",
			name = "Ancient Fern",
			stratumId = "Shale",
			bonusKind = "Mutation",
			bonusAmount = 0.035,
			weight = 16,
			style = "MushroomCluster",
			color = Color3.fromRGB(120, 235, 185),
			accentColor = Color3.fromRGB(190, 255, 230),
			material = Enum.Material.Neon,
			scale = 1.0,
			modelFindId = "fern_imprint",
			glows = true,
		},
		{
			id = "shale_trilobite_bed",
			name = "Trilobite Slab",
			stratumId = "Shale",
			bonusKind = "Size",
			bonusAmount = 0.12,
			weight = 22,
			style = "FossilShell",
			color = Color3.fromRGB(224, 212, 192),
			accentColor = Color3.fromRGB(122, 106, 98),
			material = Enum.Material.Sandstone,
			scale = 1.08,
			modelFindId = "trilobite_slab",
			glows = false,
		},
		{
			id = "shale_pyrite_cache",
			name = "Shale Totem",
			stratumId = "Shale",
			bonusKind = "Cash",
			bonusAmount = 6.0,
			weight = 20,
			style = "CoinCache",
			color = Color3.fromRGB(232, 195, 72),
			accentColor = Color3.fromRGB(255, 242, 145),
			material = Enum.Material.Metal,
			scale = 1.0,
			modelFindId = "slate_idol",
			glows = false,
		},
		{
			id = "shale_oil_shale",
			name = "Oil Shale Pocket",
			stratumId = "Shale",
			bonusKind = "Power",
			bonusAmount = 2.4,
			weight = 18,
			style = "OreVein",
			color = Color3.fromRGB(64, 58, 72),
			accentColor = Color3.fromRGB(255, 175, 65),
			material = Enum.Material.Slate,
			scale = 1.05,
			glows = false,
		},
		{
			id = "shale_clay_fissure",
			name = "Soft Clay Pocket",
			stratumId = "Shale",
			bonusKind = "Depth",
			bonusAmount = 0.045,
			weight = 14,
			style = "GasPocket",
			color = Color3.fromRGB(72, 48, 36),
			accentColor = Color3.fromRGB(125, 230, 255),
			material = Enum.Material.Sandstone,
			scale = 1.12,
			glows = true,
		},
	},
	Sandstone = {
		{
			id = "sandstone_gold_vein",
			name = "Gold Nugget Vein",
			stratumId = "Sandstone",
			bonusKind = "Luck",
			bonusAmount = 0.14,
			weight = 24,
			style = "OreVein",
			color = Color3.fromRGB(255, 206, 52),
			accentColor = Color3.fromRGB(255, 244, 165),
			material = Enum.Material.Metal,
			scale = 1.08,
			glows = true,
		},
		{
			id = "sandstone_sun_crystal",
			name = "Desert Rose",
			stratumId = "Sandstone",
			bonusKind = "Mutation",
			bonusAmount = 0.045,
			weight = 17,
			style = "CrystalCluster",
			color = Color3.fromRGB(255, 138, 45),
			accentColor = Color3.fromRGB(255, 224, 110),
			material = Enum.Material.Neon,
			scale = 1.05,
			modelFindId = "desert_rose",
			glows = true,
		},
		{
			id = "sandstone_ammonite_wall",
			name = "Spiral Ammonite",
			stratumId = "Sandstone",
			bonusKind = "Size",
			bonusAmount = 0.14,
			weight = 20,
			style = "FossilShell",
			color = Color3.fromRGB(235, 185, 118),
			accentColor = Color3.fromRGB(255, 236, 195),
			material = Enum.Material.Sandstone,
			scale = 1.15,
			modelFindId = "ammonite_shell",
			glows = false,
		},
		{
			id = "sandstone_sun_chest",
			name = "Sun Medallion",
			stratumId = "Sandstone",
			bonusKind = "Cash",
			bonusAmount = 8.0,
			weight = 20,
			style = "CoinCache",
			color = Color3.fromRGB(255, 214, 58),
			accentColor = Color3.fromRGB(255, 145, 45),
			material = Enum.Material.Metal,
			scale = 1.05,
			modelFindId = "sun_medallion",
			glows = true,
		},
		{
			id = "sandstone_desert_amber",
			name = "Charged Amber",
			stratumId = "Sandstone",
			bonusKind = "Power",
			bonusAmount = 3.0,
			weight = 18,
			style = "AmberNode",
			color = Color3.fromRGB(255, 155, 35),
			accentColor = Color3.fromRGB(255, 235, 130),
			material = Enum.Material.Neon,
			scale = 1.05,
			glows = true,
		},
		{
			id = "sandstone_cavern_rift",
			name = "Fault Fissure",
			stratumId = "Sandstone",
			bonusKind = "Depth",
			bonusAmount = 0.05,
			weight = 14,
			style = "GasPocket",
			color = Color3.fromRGB(68, 70, 76),
			accentColor = Color3.fromRGB(255, 190, 65),
			material = Enum.Material.Rock,
			scale = 1.15,
			glows = true,
		},
	},
	Quartz = {
		{
			id = "quartz_rose_cluster",
			name = "Rose Quartz Spire",
			stratumId = "Quartz",
			bonusKind = "Luck",
			bonusAmount = 0.16,
			weight = 24,
			style = "CrystalCluster",
			color = Color3.fromRGB(255, 128, 178),
			accentColor = Color3.fromRGB(255, 224, 240),
			material = Enum.Material.Neon,
			scale = 1.12,
			modelFindId = "rose_quartz_cluster",
			glows = true,
		},
		{
			id = "quartz_prism_geode",
			name = "Prism Astrolabe",
			stratumId = "Quartz",
			bonusKind = "Mutation",
			bonusAmount = 0.055,
			weight = 18,
			style = "CrystalCluster",
			color = Color3.fromRGB(165, 115, 255),
			accentColor = Color3.fromRGB(115, 245, 255),
			material = Enum.Material.Neon,
			scale = 1.12,
			modelFindId = "quartz_astrolabe",
			modelMutationId = "Crystalline",
			glows = true,
		},
		{
			id = "quartz_raptor_bones",
			name = "Raptor Talon",
			stratumId = "Quartz",
			bonusKind = "Size",
			bonusAmount = 0.16,
			weight = 19,
			style = "FossilBones",
			color = Color3.fromRGB(240, 228, 206),
			accentColor = Color3.fromRGB(255, 150, 185),
			material = Enum.Material.SmoothPlastic,
			scale = 1.16,
			modelFindId = "raptor_claw",
			glows = false,
		},
		{
			id = "quartz_silver_reef",
			name = "Silver Quartz Seam",
			stratumId = "Quartz",
			bonusKind = "Cash",
			bonusAmount = 10.0,
			weight = 20,
			style = "OreVein",
			color = Color3.fromRGB(215, 228, 242),
			accentColor = Color3.fromRGB(255, 255, 255),
			material = Enum.Material.Metal,
			scale = 1.08,
			glows = false,
		},
		{
			id = "quartz_piezo_core",
			name = "Piezo Crystal",
			stratumId = "Quartz",
			bonusKind = "Power",
			bonusAmount = 3.8,
			weight = 18,
			style = "CrystalCluster",
			color = Color3.fromRGB(255, 192, 68),
			accentColor = Color3.fromRGB(255, 245, 175),
			material = Enum.Material.Neon,
			scale = 1.08,
			glows = true,
		},
		{
			id = "quartz_steam_vent",
			name = "Pressurized Vent",
			stratumId = "Quartz",
			bonusKind = "Depth",
			bonusAmount = 0.055,
			weight = 14,
			style = "GasPocket",
			color = Color3.fromRGB(80, 76, 86),
			accentColor = Color3.fromRGB(120, 240, 255),
			material = Enum.Material.Granite,
			scale = 1.18,
			glows = true,
		},
	},
	Cavern = {
		{
			id = "cavern_emerald_vein",
			name = "Emerald Geode",
			stratumId = "Cavern",
			bonusKind = "Luck",
			bonusAmount = 0.18,
			weight = 24,
			style = "CrystalCluster",
			color = Color3.fromRGB(68, 232, 128),
			accentColor = Color3.fromRGB(185, 255, 210),
			material = Enum.Material.Neon,
			scale = 1.16,
			modelFindId = "emerald_geode",
			glows = true,
		},
		{
			id = "cavern_biolum_cluster",
			name = "Luminous Mycelium",
			stratumId = "Cavern",
			bonusKind = "Mutation",
			bonusAmount = 0.065,
			weight = 18,
			style = "MushroomCluster",
			color = Color3.fromRGB(95, 245, 225),
			accentColor = Color3.fromRGB(185, 115, 255),
			material = Enum.Material.Neon,
			scale = 1.14,
			glows = true,
		},
		{
			id = "cavern_rex_skull",
			name = "Rex Cranium",
			stratumId = "Cavern",
			bonusKind = "Size",
			bonusAmount = 0.18,
			weight = 19,
			style = "FossilSkull",
			color = Color3.fromRGB(242, 230, 208),
			accentColor = Color3.fromRGB(90, 230, 145),
			material = Enum.Material.SmoothPlastic,
			scale = 1.22,
			modelFindId = "cavern_skull",
			glows = false,
		},
		{
			id = "cavern_mithril_ore",
			name = "Mithril Deposit",
			stratumId = "Cavern",
			bonusKind = "Cash",
			bonusAmount = 12.5,
			weight = 19,
			style = "OreVein",
			color = Color3.fromRGB(108, 215, 255),
			accentColor = Color3.fromRGB(220, 248, 255),
			material = Enum.Material.Metal,
			scale = 1.12,
			glows = true,
		},
		{
			id = "cavern_kinetic_crystal",
			name = "Cavern Chalice",
			stratumId = "Cavern",
			bonusKind = "Power",
			bonusAmount = 4.6,
			weight = 18,
			style = "CrystalCluster",
			color = Color3.fromRGB(255, 165, 48),
			accentColor = Color3.fromRGB(255, 232, 125),
			material = Enum.Material.Neon,
			scale = 1.12,
			modelFindId = "crystal_chalice",
			glows = true,
		},
		{
			id = "cavern_sinkhole",
			name = "Hollow Chasm",
			stratumId = "Cavern",
			bonusKind = "Depth",
			bonusAmount = 0.06,
			weight = 15,
			style = "GasPocket",
			color = Color3.fromRGB(36, 38, 44),
			accentColor = Color3.fromRGB(75, 240, 150),
			material = Enum.Material.Slate,
			scale = 1.22,
			glows = true,
		},
	},
	DeepSlate = {
		{
			id = "deepslate_sapphire_vein",
			name = "Abyssal Sapphire",
			stratumId = "DeepSlate",
			bonusKind = "Luck",
			bonusAmount = 0.21,
			weight = 24,
			style = "CrystalCluster",
			color = Color3.fromRGB(68, 150, 255),
			accentColor = Color3.fromRGB(190, 232, 255),
			material = Enum.Material.Neon,
			scale = 1.18,
			modelFindId = "sapphire_spire",
			glows = true,
		},
		{
			id = "deepslate_void_rift",
			name = "Void Seam",
			stratumId = "DeepSlate",
			bonusKind = "Mutation",
			bonusAmount = 0.075,
			weight = 19,
			style = "VoidRift",
			color = Color3.fromRGB(175, 72, 255),
			accentColor = Color3.fromRGB(255, 130, 255),
			material = Enum.Material.Neon,
			scale = 1.18,
			glows = true,
		},
		{
			id = "deepslate_titan_spine",
			name = "Titan Spine",
			stratumId = "DeepSlate",
			bonusKind = "Size",
			bonusAmount = 0.20,
			weight = 19,
			style = "FossilBones",
			color = Color3.fromRGB(224, 212, 192),
			accentColor = Color3.fromRGB(85, 165, 255),
			material = Enum.Material.SmoothPlastic,
			scale = 1.24,
			modelFindId = "titan_vertebra",
			glows = false,
		},
		{
			id = "deepslate_diamond_vein",
			name = "Obsidian Visage",
			stratumId = "DeepSlate",
			bonusKind = "Cash",
			bonusAmount = 15.0,
			weight = 18,
			style = "CrystalCluster",
			color = Color3.fromRGB(145, 245, 255),
			accentColor = Color3.fromRGB(255, 255, 255),
			material = Enum.Material.Neon,
			scale = 1.15,
			modelFindId = "obsidian_mask",
			modelMutationId = "Crystalline",
			glows = true,
		},
		{
			id = "deepslate_adamant_core",
			name = "Adamant Node",
			stratumId = "DeepSlate",
			bonusKind = "Power",
			bonusAmount = 5.5,
			weight = 18,
			style = "OreVein",
			color = Color3.fromRGB(85, 224, 214),
			accentColor = Color3.fromRGB(195, 255, 250),
			material = Enum.Material.Metal,
			scale = 1.15,
			glows = true,
		},
		{
			id = "deepslate_seismic_crack",
			name = "Tectonic Fault",
			stratumId = "DeepSlate",
			bonusKind = "Depth",
			bonusAmount = 0.065,
			weight = 15,
			style = "GasPocket",
			color = Color3.fromRGB(28, 26, 34),
			accentColor = Color3.fromRGB(185, 95, 255),
			material = Enum.Material.Basalt,
			scale = 1.24,
			glows = true,
		},
	},
	Basalt = {
		{
			id = "basalt_ruby_vein",
			name = "Magma Prism",
			stratumId = "Basalt",
			bonusKind = "Luck",
			bonusAmount = 0.24,
			weight = 24,
			style = "CrystalCluster",
			color = Color3.fromRGB(255, 70, 95),
			accentColor = Color3.fromRGB(255, 200, 120),
			material = Enum.Material.Neon,
			scale = 1.22,
			modelFindId = "magma_prism",
			glows = true,
		},
		{
			id = "basalt_magma_cell",
			name = "Magma Chamber",
			stratumId = "Basalt",
			bonusKind = "Mutation",
			bonusAmount = 0.085,
			weight = 20,
			style = "MagmaPocket",
			color = Color3.fromRGB(255, 118, 32),
			accentColor = Color3.fromRGB(255, 232, 95),
			material = Enum.Material.Neon,
			scale = 1.22,
			glows = true,
		},
		{
			id = "basalt_wyrm_skull",
			name = "Leviathan Fang",
			stratumId = "Basalt",
			bonusKind = "Size",
			bonusAmount = 0.22,
			weight = 18,
			style = "FossilSkull",
			color = Color3.fromRGB(215, 185, 165),
			accentColor = Color3.fromRGB(255, 110, 35),
			material = Enum.Material.Basalt,
			scale = 1.26,
			modelFindId = "leviathan_fang",
			glows = true,
		},
		{
			id = "basalt_gold_slag",
			name = "Sovereign Crown",
			stratumId = "Basalt",
			bonusKind = "Cash",
			bonusAmount = 18.0,
			weight = 18,
			style = "OreVein",
			color = Color3.fromRGB(255, 212, 48),
			accentColor = Color3.fromRGB(255, 125, 35),
			material = Enum.Material.Neon,
			scale = 1.18,
			modelFindId = "molten_crown",
			glows = true,
		},
		{
			id = "basalt_thermal_orb",
			name = "Thermal Core",
			stratumId = "Basalt",
			bonusKind = "Power",
			bonusAmount = 6.5,
			weight = 18,
			style = "MagmaPocket",
			color = Color3.fromRGB(255, 148, 36),
			accentColor = Color3.fromRGB(255, 240, 150),
			material = Enum.Material.Neon,
			scale = 1.18,
			glows = true,
		},
		{
			id = "basalt_geyser_rift",
			name = "Thermal Blowout",
			stratumId = "Basalt",
			bonusKind = "Depth",
			bonusAmount = 0.07,
			weight = 15,
			style = "GasPocket",
			color = Color3.fromRGB(92, 30, 18),
			accentColor = Color3.fromRGB(255, 175, 50),
			material = Enum.Material.CrackedLava,
			scale = 1.26,
			glows = true,
		},
	},
	EarthsCore = {
		{
			id = "core_star_vein",
			name = "Aether Core Gem",
			stratumId = "EarthsCore",
			bonusKind = "Luck",
			bonusAmount = 0.28,
			weight = 24,
			style = "CoreShard",
			color = Color3.fromRGB(255, 232, 90),
			accentColor = Color3.fromRGB(255, 255, 220),
			material = Enum.Material.Neon,
			scale = 1.26,
			modelFindId = "core_star_gem",
			glows = true,
		},
		{
			id = "core_cosmic_anomaly",
			name = "Primordial Rift",
			stratumId = "EarthsCore",
			bonusKind = "Mutation",
			bonusAmount = 0.095,
			weight = 20,
			style = "VoidRift",
			color = Color3.fromRGB(200, 90, 255),
			accentColor = Color3.fromRGB(255, 235, 110),
			material = Enum.Material.Neon,
			scale = 1.25,
			glows = true,
		},
		{
			id = "core_leviathan_fossil",
			name = "Primordial Heart",
			stratumId = "EarthsCore",
			bonusKind = "Size",
			bonusAmount = 0.25,
			weight = 18,
			style = "FossilSkull",
			color = Color3.fromRGB(255, 240, 195),
			accentColor = Color3.fromRGB(255, 155, 45),
			material = Enum.Material.Neon,
			scale = 1.30,
			modelFindId = "primordial_heart",
			glows = true,
		},
		{
			id = "core_solar_ingot",
			name = "Solar Gold Cache",
			stratumId = "EarthsCore",
			bonusKind = "Cash",
			bonusAmount = 22.0,
			weight = 18,
			style = "CoinCache",
			color = Color3.fromRGB(255, 224, 65),
			accentColor = Color3.fromRGB(255, 255, 230),
			material = Enum.Material.Neon,
			scale = 1.22,
			glows = true,
		},
		{
			id = "core_plasma_heart",
			name = "Chrono-Core Engine",
			stratumId = "EarthsCore",
			bonusKind = "Power",
			bonusAmount = 8.0,
			weight = 18,
			style = "CoreShard",
			color = Color3.fromRGB(255, 168, 42),
			accentColor = Color3.fromRGB(255, 250, 180),
			material = Enum.Material.Neon,
			scale = 1.22,
			modelFindId = "void_engine_relic",
			glows = true,
		},
		{
			id = "core_singularity_pocket",
			name = "Gravity Slipstream",
			stratumId = "EarthsCore",
			bonusKind = "Depth",
			bonusAmount = 0.08,
			weight = 15,
			style = "VoidRift",
			color = Color3.fromRGB(115, 65, 255),
			accentColor = Color3.fromRGB(255, 235, 120),
			material = Enum.Material.Neon,
			scale = 1.28,
			glows = true,
		},
	},
} :: { [string]: { DepositDef } }

StratumDeposits.DepositsById = {} :: { [string]: DepositDef }
for _, list in pairs(StratumDeposits.DEPOSITS_BY_STRATUM) do
	for _, def in ipairs(list) do
		StratumDeposits.DepositsById[def.id] = def
	end
end

StratumDeposits.SCENERY_BY_STRATUM = {
	Topsoil = {
		{ style = "Root", color = Color3.fromRGB(92, 62, 34), material = Enum.Material.Wood, widthRange = { 1.0, 2.0 }, heightRange = { 9.5, 20.0 } },
		{ style = "Pebble", color = Color3.fromRGB(112, 108, 102), material = Enum.Material.Rock, widthRange = { 3.2, 6.4 }, heightRange = { 2.2, 4.4 } },
		{ style = "ClayChunk", color = Color3.fromRGB(148, 96, 56), material = Enum.Material.Ground, widthRange = { 6.0, 12.0 }, heightRange = { 2.4, 4.8 } },
	},
	Shale = {
		{ style = "ClayChunk", color = Color3.fromRGB(86, 56, 36), material = Enum.Material.Sandstone, widthRange = { 7.5, 16.0 }, heightRange = { 2.0, 4.0 } },
		{ style = "Pebble", color = Color3.fromRGB(128, 120, 114), material = Enum.Material.Rock, widthRange = { 3.6, 7.2 }, heightRange = { 2.6, 5.2 } },
		{ style = "RockStreak", color = Color3.fromRGB(132, 92, 62), material = Enum.Material.Slate, widthRange = { 10.5, 22.0 }, heightRange = { 1.5, 3.0 } },
	},
	Sandstone = {
		{ style = "RockStreak", color = Color3.fromRGB(154, 156, 162), material = Enum.Material.Rock, widthRange = { 11.5, 25.0 }, heightRange = { 1.8, 3.6 } },
		{ style = "Crack", color = Color3.fromRGB(82, 84, 90), material = Enum.Material.Slate, widthRange = { 1.0, 2.0 }, heightRange = { 8.0, 18.0 } },
		{ style = "Pebble", color = Color3.fromRGB(168, 152, 128), material = Enum.Material.Sandstone, widthRange = { 4.4, 8.8 }, heightRange = { 3.0, 5.6 } },
	},
	Quartz = {
		{ style = "QuartzStreak", color = Color3.fromRGB(225, 152, 182), material = Enum.Material.SmoothPlastic, widthRange = { 7.0, 15.5 }, heightRange = { 1.6, 3.2 } },
		{ style = "Crack", color = Color3.fromRGB(68, 64, 74), material = Enum.Material.Granite, widthRange = { 1.1, 2.2 }, heightRange = { 9.0, 20.0 } },
		{ style = "Pebble", color = Color3.fromRGB(136, 130, 142), material = Enum.Material.Granite, widthRange = { 4.5, 9.2 }, heightRange = { 3.0, 6.0 } },
	},
	Cavern = {
		{ style = "CaveCrack", color = Color3.fromRGB(36, 38, 44), material = Enum.Material.Slate, widthRange = { 5.5, 14.0 }, heightRange = { 2.6, 6.0 } },
		{ style = "RockStreak", color = Color3.fromRGB(92, 96, 108), material = Enum.Material.Slate, widthRange = { 10.5, 23.0 }, heightRange = { 1.8, 4.0 } },
		{ style = "QuartzStreak", color = Color3.fromRGB(78, 178, 120), material = Enum.Material.SmoothPlastic, widthRange = { 4.8, 10.5 }, heightRange = { 1.8, 3.6 } },
	},
	DeepSlate = {
		{ style = "CaveCrack", color = Color3.fromRGB(24, 22, 28), material = Enum.Material.Basalt, widthRange = { 6.5, 16.0 }, heightRange = { 3.0, 6.8 } },
		{ style = "QuartzStreak", color = Color3.fromRGB(70, 128, 210), material = Enum.Material.SmoothPlastic, widthRange = { 6.0, 12.5 }, heightRange = { 1.6, 3.4 } },
		{ style = "Crack", color = Color3.fromRGB(115, 78, 165), material = Enum.Material.Slate, widthRange = { 1.2, 2.4 }, heightRange = { 10.0, 22.0 } },
	},
	Basalt = {
		{ style = "EmberCrack", color = Color3.fromRGB(255, 112, 32), material = Enum.Material.Neon, widthRange = { 5.5, 14.0 }, heightRange = { 1.2, 2.6 } },
		{ style = "CaveCrack", color = Color3.fromRGB(58, 24, 18), material = Enum.Material.Basalt, widthRange = { 8.5, 19.0 }, heightRange = { 3.2, 7.2 } },
		{ style = "RockStreak", color = Color3.fromRGB(132, 42, 22), material = Enum.Material.CrackedLava, widthRange = { 10.5, 24.0 }, heightRange = { 2.2, 4.8 } },
	},
	EarthsCore = {
		{ style = "CorePulse", color = Color3.fromRGB(255, 234, 115), material = Enum.Material.Neon, widthRange = { 6.5, 15.0 }, heightRange = { 1.6, 3.6 } },
		{ style = "EmberCrack", color = Color3.fromRGB(255, 150, 38), material = Enum.Material.Neon, widthRange = { 7.5, 18.0 }, heightRange = { 1.5, 3.2 } },
		{ style = "Crack", color = Color3.fromRGB(190, 110, 25), material = Enum.Material.CrackedLava, widthRange = { 1.4, 2.8 }, heightRange = { 11.0, 24.0 } },
	},
} :: { [string]: { SceneryDef } }

function StratumDeposits.depthToWorldY(depthMeters: number): number
	local topY = GameConfig.TOTAL_COLUMN_HEIGHT
	for _, s in ipairs(GameConfig.STRATA) do
		local bottomY = topY - s.visualHeight
		if depthMeters <= s.maxDepth then
			local span = math.max(1, s.maxDepth - s.minDepth)
			local alpha = math.clamp((depthMeters - s.minDepth) / span, 0, 1)
			return topY - alpha * s.visualHeight
		end
		topY = bottomY
	end
	return 2
end

function StratumDeposits.worldYToDepth(worldY: number): number
	local topY = GameConfig.TOTAL_COLUMN_HEIGHT
	for _, s in ipairs(GameConfig.STRATA) do
		local bottomY = topY - s.visualHeight
		if worldY >= bottomY then
			local alpha = math.clamp((topY - worldY) / math.max(1, s.visualHeight), 0, 1)
			return math.floor(s.minDepth + alpha * (s.maxDepth - s.minDepth) + 0.5)
		end
		topY = bottomY
	end
	return GameConfig.MAX_DEPTH
end

function StratumDeposits.getStratumBounds(stratumId: string): (number, number)
	local topY = GameConfig.TOTAL_COLUMN_HEIGHT
	for _, s in ipairs(GameConfig.STRATA) do
		local bottomY = topY - s.visualHeight
		if s.id == stratumId then
			return topY, bottomY
		end
		topY = bottomY
	end
	return GameConfig.TOTAL_COLUMN_HEIGHT, GameConfig.TOTAL_COLUMN_HEIGHT - 160
end

function StratumDeposits.getHitHalfWidth(bitScale: number): number
	return math.max(3.2, 3.4 * math.max(0.8, bitScale))
end

local function pickWeightedDeposit(rng: Random, defs: { DepositDef }): DepositDef
	local totalW = 0
	for _, d in ipairs(defs) do
		totalW += math.max(0, d.weight)
	end
	if totalW <= 0 then
		return defs[1]
	end
	local roll = rng:NextNumber(0, totalW)
	local cum = 0
	for _, d in ipairs(defs) do
		cum += math.max(0, d.weight)
		if roll <= cum then
			return d
		end
	end
	return defs[#defs]
end

function StratumDeposits.generateStratumDeposits(
	seed: number,
	stratum: GameConfig.StratumDef,
	bitScale: number
): { hitCandidates: { SpawnedDeposit }, flanking: { SpawnedDeposit } }
	local defs = StratumDeposits.DEPOSITS_BY_STRATUM[stratum.id]
	if not defs or #defs == 0 then
		return { hitCandidates = {}, flanking = {} }
	end

	local rng = Random.new(seed * 31 + stratum.order * 9973)
	local topY, bottomY = StratumDeposits.getStratumBounds(stratum.id)
	local padTop = if stratum.order == 1 then 16 else 12
	local padBot = 12
	local usableTop = topY - padTop
	local usableBot = bottomY + padBot
	local usableH = math.max(20, usableTop - usableBot)

	local hitHalfW = StratumDeposits.getHitHalfWidth(bitScale)
	local corridorHalfX = hitHalfW * 0.72

	local hitCandidates: { SpawnedDeposit } = {}
	local bandCount = math.clamp(math.floor(stratum.visualHeight / 55 + 0.5), 4, 5)
	local bandH = usableH / bandCount

	for b = 1, bandCount do
		local bandTop = usableTop - (b - 1) * bandH
		local bandBot = bandTop - bandH
		local spawnChance = if stratum.order == 1 and b == 1 then 0.80 else 0.72
		if rng:NextNumber() <= spawnChance then
			local def = pickWeightedDeposit(rng, defs)
			local yMin = bandBot + math.min(5, bandH * 0.20)
			local yMax = bandTop - math.min(5, bandH * 0.20)
			if yMax < yMin then
				yMax = yMin
			end
			local worldY = rng:NextNumber(yMin, yMax)
			local relX = rng:NextNumber(-corridorHalfX, corridorHalfX)
			local depthM = StratumDeposits.worldYToDepth(worldY)
			local isJackpot = rng:NextNumber() < StratumDeposits.JACKPOT_CHANCE
			table.insert(hitCandidates, {
				defId = def.id,
				stratumId = stratum.id,
				relX = relX,
				worldY = worldY,
				depthMeters = depthM,
				scale = def.scale * rng:NextNumber(0.94, 1.08),
				isJackpot = isJackpot,
			})
		end
	end

	-- Flanking near-miss deposits across the wide camera corridor
	local flanking: { SpawnedDeposit } = {}
	local flankMinX = hitHalfW + 11.5
	local flankMaxX = 128
	local flankCount = math.clamp(math.floor(stratum.visualHeight / 15 + 0.5), 18, 34)

	for _ = 1, flankCount do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local relX = side * rng:NextNumber(flankMinX, flankMaxX)
		local worldY = rng:NextNumber(usableBot, usableTop)

		local tooClose = false
		for _, other in ipairs(flanking) do
			local dx = other.relX - relX
			local dy = other.worldY - worldY
			if dx * dx + dy * dy < 360 then
				tooClose = true
				break
			end
		end
		if not tooClose then
			local def = pickWeightedDeposit(rng, defs)
			local isJackpot = rng:NextNumber() < (StratumDeposits.JACKPOT_CHANCE * 0.75)
			table.insert(flanking, {
				defId = def.id,
				stratumId = stratum.id,
				relX = relX,
				worldY = worldY,
				depthMeters = StratumDeposits.worldYToDepth(worldY),
				scale = def.scale * rng:NextNumber(0.88, 1.15),
				isJackpot = isJackpot,
			})
		end
	end

	return {
		hitCandidates = hitCandidates,
		flanking = flanking,
	}
end

function StratumDeposits.generateStratumScenery(seed: number, stratum: GameConfig.StratumDef): { SpawnedScenery }
	local specs = StratumDeposits.SCENERY_BY_STRATUM[stratum.id]
	if not specs or #specs == 0 then
		return {}
	end

	local rng = Random.new(seed * 17 + stratum.order * 4099)
	local topY, bottomY = StratumDeposits.getStratumBounds(stratum.id)
	local usableTop = topY - (if stratum.order == 1 then 12 else 9)
	local usableBot = bottomY + 9

	local count = math.clamp(math.floor(stratum.visualHeight / 13 + 0.5), 24, 42)
	local out: { SpawnedScenery } = {}
	for _ = 1, count do
		local spec = specs[rng:NextInteger(1, #specs)]
		local relX = rng:NextNumber(-122, 122)
		local worldY = rng:NextNumber(usableBot, usableTop)
		local w = rng:NextNumber(spec.widthRange[1], spec.widthRange[2])
		local h = rng:NextNumber(spec.heightRange[1], spec.heightRange[2])
		local rotDeg = if spec.style == "Root" or spec.style == "Crack"
			then rng:NextNumber(-18, 18)
			else rng:NextNumber(-14, 14)

		table.insert(out, {
			stratumId = stratum.id,
			style = spec.style,
			relX = relX,
			worldY = worldY,
			width = w,
			height = h,
			rotDeg = rotDeg,
			color = spec.color,
			material = spec.material,
		})
	end
	return out
end

function StratumDeposits.resolvePlungeHits(
	seed: number,
	baseDepthMeters: number,
	bitScale: number,
	cashRateBase: number,
	powerRateBase: number
): PlungeResolution
	local clampedBaseDepth = math.clamp(math.floor(baseDepthMeters + 0.5), 1, GameConfig.MAX_DEPTH)
	local maxAllowedDepth = math.min(
		GameConfig.MAX_DEPTH,
		math.floor(clampedBaseDepth * (1 + StratumDeposits.CAPS.maxDepthBonusFrac) + 0.5)
	)

	local currentDepth = clampedBaseDepth
	local rawLuck = 0
	local rawMut = 0
	local rawSize = 0
	local bonusCash = 0
	local bonusPower = 0
	local bonusDepth = 0
	local hits: { ResolvedHit } = {}

	local safeCashBase = math.max(5, cashRateBase)
	local safePowerBase = math.max(2, powerRateBase)

	for _, stratum in ipairs(GameConfig.STRATA) do
		if currentDepth < stratum.minDepth then
			break
		end

		local generated = StratumDeposits.generateStratumDeposits(seed, stratum, bitScale)
		table.sort(generated.hitCandidates, function(a, b)
			return a.depthMeters < b.depthMeters
		end)

		local stratumMinCash = math.floor(15 * (2.6 ^ (stratum.order - 1)) + 0.5)
		local stratumMinPower = math.floor(8 * (2.4 ^ (stratum.order - 1)) + 0.5)
		local stratumMinDepth = math.max(4, math.floor(stratum.minDepth * 0.04 + 4 + stratum.order * 3))

		for _, cand in ipairs(generated.hitCandidates) do
			if cand.depthMeters <= currentDepth and cand.depthMeters >= 2 then
				local def = StratumDeposits.DepositsById[cand.defId]
				if def then
					local kind: BonusKind = def.bonusKind
					local isJackpot = cand.isJackpot == true
					local valueMult = if isJackpot then StratumDeposits.JACKPOT_VALUE_MULT else 1.0
					local prefix = if isJackpot then "★ " else ""
					local grantedValue = 0
					local popupText = ""

					if kind == "Luck" then
						local amt = def.bonusAmount * valueMult
						rawLuck += amt
						grantedValue = amt
						popupText = string.format("%s+%d%% LUCK!", prefix, math.floor(amt * 100 + 0.5))
					elseif kind == "Mutation" then
						local amt = def.bonusAmount * valueMult
						rawMut += amt
						grantedValue = amt
						popupText = string.format("%s+%d%% MUTATION!", prefix, math.floor(amt * 100 + 0.5))
					elseif kind == "Size" then
						local amt = def.bonusAmount * valueMult
						rawSize += amt
						grantedValue = amt
						popupText = string.format("%s+%d%% SIZE!", prefix, math.floor(amt * 100 + 0.5))
					elseif kind == "Cash" then
						local val = math.floor(math.max(stratumMinCash, safeCashBase * def.bonusAmount) * valueMult + 0.5)
						bonusCash += val
						grantedValue = val
						popupText = prefix .. "+$" .. DrillMath.formatNumber(val)
					elseif kind == "Power" then
						local val = math.floor(math.max(stratumMinPower, safePowerBase * def.bonusAmount) * valueMult + 0.5)
						bonusPower += val
						grantedValue = val
						popupText = prefix .. "+" .. DrillMath.formatNumber(val) .. " PWR"
					elseif kind == "Depth" then
						local rawAdd = math.floor(math.max(stratumMinDepth, clampedBaseDepth * def.bonusAmount) * valueMult + 0.5)
						local actualAdd = math.max(0, math.min(rawAdd, maxAllowedDepth - currentDepth))
						if actualAdd > 0 then
							currentDepth += actualAdd
							bonusDepth += actualAdd
							grantedValue = actualAdd
							popupText = prefix .. "+" .. DrillMath.formatMeters(actualAdd) .. " BOOST!"
						else
							kind = "Luck"
							local fallbackLuck = 0.06 * valueMult
							rawLuck += fallbackLuck
							grantedValue = fallbackLuck
							popupText = string.format("%s+%d%% LUCK!", prefix, math.floor(fallbackLuck * 100 + 0.5))
						end
					end

					table.insert(hits, {
						defId = def.id,
						name = def.name,
						stratumId = def.stratumId,
						bonusKind = kind,
						grantedValue = grantedValue,
						popupText = popupText,
						color = toRgbTuple(BONUS_COLORS[kind] or def.accentColor),
						relX = cand.relX,
						worldY = cand.worldY,
						depthMeters = cand.depthMeters,
						scale = cand.scale,
						isJackpot = isJackpot,
					})
				end
			end
		end
	end

	local comboMax = #hits
	local feverTriggered = comboMax >= StratumDeposits.FEVER_THRESHOLD
	local feverMult = if feverTriggered then StratumDeposits.FEVER_MULT else 1.0

	local luckBonus = math.min(StratumDeposits.CAPS.maxLuckBonus, rawLuck * feverMult)
	local mutationBonus = math.min(StratumDeposits.CAPS.maxMutationBonus, rawMut * feverMult)
	local sizeBonus = math.min(StratumDeposits.CAPS.maxSizeShift, rawSize * feverMult)

	return {
		finalDepth = currentDepth,
		bonusDepth = bonusDepth,
		luckBonus = luckBonus,
		mutationBonus = mutationBonus,
		sizeBonus = sizeBonus,
		bonusCash = bonusCash,
		bonusPower = bonusPower,
		hits = hits,
		summary = {
			hitCount = comboMax,
			comboMax = comboMax,
			feverTriggered = feverTriggered,
			luckBonus = luckBonus,
			mutationBonus = mutationBonus,
			sizeBonus = sizeBonus,
			bonusCash = bonusCash,
			bonusPower = bonusPower,
			bonusDepth = bonusDepth,
		},
	}
end

return StratumDeposits
