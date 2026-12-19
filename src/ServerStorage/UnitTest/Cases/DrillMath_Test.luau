-- Tests for ReplicatedStorage.Shared.DrillMath.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
	local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
	local expect = t.expect

	-- Zero power still reaches into Topsoil so new players can always excavate.
	t.test("zero power reaches topsoil depth", function()
		local depth = DrillMath.computeDepth(0, 0.5, GameConfig.DRILL_BITS[1], 0, false)
		expect.truthy(depth >= 1 and depth <= GameConfig.STRATA[1].maxDepth)
	end)

	-- Early power keeps players in Topsoil so the grind to deeper strata takes investment.
	t.test("early power stays in topsoil", function()
		local depth = DrillMath.computeDepth(100, 0.5, GameConfig.DRILL_BITS[1], 0, false)
		expect.truthy(depth > 20 and depth < GameConfig.STRATA[1].maxDepth)
	end)

	-- Massive power is clamped to GameConfig.MAX_DEPTH (100000m).
	t.test("clamps depth to MAX_DEPTH", function()
		local depth = DrillMath.computeDepth(1e9, 1.0, GameConfig.DRILL_BITS[8], 5, true)
		expect.equal(depth, GameConfig.MAX_DEPTH)
	end)

	-- Higher timing score produces deeper plunge for positive power.
	t.test("better timing yields deeper plunge", function()
		local low = DrillMath.computeDepth(500, 0.0, GameConfig.DRILL_BITS[1], 0, false)
		local high = DrillMath.computeDepth(500, 1.0, GameConfig.DRILL_BITS[1], 0, false)
		expect.truthy(high > low)
	end)

	-- Breaching Sandstone minDepth + 20 unlocks Topsoil, Shale, and Sandstone.
	t.test("getBreachedStrata returns all strata up to depth", function()
		local breached = DrillMath.getBreachedStrata(GameConfig.STRATA[3].minDepth + 20)
		expect.equal(#breached, 3)
		expect.equal(breached[3].id, "Sandstone")
	end)

	-- Effective luck multiplies deepest stratum, bit luck, index bonus, and 2x pass.
	t.test("computes effective luck multiplicatively", function()
		local breached = DrillMath.getBreachedStrata(GameConfig.STRATA[3].minDepth + 20) -- Sandstone = 2.5x
		local bit = GameConfig.BitsById.iron_spiral -- 1.6x
		local luck = DrillMath.computeEffectiveLuck(breached, bit, 6, true) -- index 6 = +15% -> 1.15x, pass 2x
		expect.near(luck, 2.5 * 1.6 * 1.15 * 2.0, 1e-5)
	end)

	-- Deterministic RNG rollFind returns a valid find from breached strata and valid mutation.
	t.test("rollFind stays within breached strata using injected rng", function()
		local breached = DrillMath.getBreachedStrata(20) -- Topsoil only
		local seq = { 0.1, 0.99, 0.99, 0.99, 0.99 }
		local idx = 0
		local function rng()
			idx += 1
			return seq[((idx - 1) % #seq) + 1]
		end
		local findDef, mutDef = DrillMath.rollFind(breached, 1.0, 0, rng)
		expect.equal(findDef.stratumId, "Topsoil")
		expect.equal(mutDef.id, "Normal")
	end)

	-- Offline earnings are capped at GameConfig.VAULT.offlineCapSec (6h) and scaled by offlineRateMult (25%).
	t.test("caps offline earnings at 6 hours and 25% rate", function()
		local placed = { { findId = "clay_pottery", mutationId = "Normal" } }
		local cps = DrillMath.computeFindCashPerSec("clay_pottery", "Normal", 0)
		local expected = math.floor(cps * GameConfig.VAULT.offlineCapSec * GameConfig.VAULT.offlineRateMult)
		local earned = DrillMath.computeOfflineEarnings(placed, 200000, 0)
		expect.equal(earned, expected)
	end)

	-- Short disconnects <= 5s grant zero offline cash.
	t.test("ignores tiny offline durations", function()
		local placed = { { findId = "clay_pottery", mutationId = "Normal" } }
		expect.equal(DrillMath.computeOfflineEarnings(placed, 4, 0), 0)
	end)

	-- Number formatter formats thousands and millions cleanly.
	t.test("formats numbers compactly", function()
		expect.equal(DrillMath.formatNumber(950), "950")
		expect.equal(DrillMath.formatNumber(1500), "1.50K")
		expect.equal(DrillMath.formatNumber(2500000), "2.50M")
	end)

	-- formatOneIn adds comma thousands separators and clamps below 1.
	t.test("formats 1 in X odds with commas", function()
		expect.equal(DrillMath.formatOneIn(5), "1 in 5")
		expect.equal(DrillMath.formatOneIn(500), "1 in 500")
		expect.equal(DrillMath.formatOneIn(12500), "1 in 12,500")
		expect.equal(DrillMath.formatOneIn(1250000), "1 in 1,250,000")
	end)

	-- formatMeters formats depth meters with comma thousands separators.
	t.test("formats meters with commas", function()
		expect.equal(DrillMath.formatMeters(0), "0m")
		expect.equal(DrillMath.formatMeters(1500), "1,500m")
		expect.equal(DrillMath.formatMeters(100000), "100,000m")
	end)

	-- computeBaseOneIn increases for rarer tiers and scales with mutation rarity.
	t.test("computeBaseOneIn scales by rarity and mutation", function()
		local commonOneIn = DrillMath.computeBaseOneIn("clay_pottery", "Normal")
		local legOneIn = DrillMath.computeBaseOneIn("magma_prism", "Normal")
		local mythicOneIn = DrillMath.computeBaseOneIn("core_star_gem", "Normal")
		local goldenCommon = DrillMath.computeBaseOneIn("clay_pottery", "Golden")
		local voidMythic = DrillMath.computeBaseOneIn("core_star_gem", "Void")
		expect.truthy(mythicOneIn > legOneIn)
		expect.truthy(legOneIn > commonOneIn)
		expect.truthy(goldenCommon > commonOneIn)
		expect.truthy(voidMythic > mythicOneIn)
	end)

	-- computeRollOneIn improves (decreases) for rare items as effectiveLuck increases.
	t.test("computeRollOneIn improves rare odds with higher luck", function()
		local breached = DrillMath.getBreachedStrata(GameConfig.MAX_DEPTH) -- All 8 strata
		local lowLuckOneIn = DrillMath.computeRollOneIn("core_star_gem", "Normal", breached, 1.0, 0)
		local highLuckOneIn = DrillMath.computeRollOneIn("core_star_gem", "Normal", breached, 65.0, 0)
		expect.truthy(highLuckOneIn < lowLuckOneIn)
	end)

	-- computeFindMultiplier combines mutation cash multiplier and rebirth multiplier.
	t.test("computeFindMultiplier scales by mutation and rebirths", function()
		expect.near(DrillMath.computeFindMultiplier("Normal", 0), 1.0, 1e-6)
		expect.near(DrillMath.computeFindMultiplier("Golden", 0), 1.8, 1e-6)
		expect.near(DrillMath.computeFindMultiplier("Void", 0), 6.5, 1e-6)
		expect.near(DrillMath.computeFindMultiplier("Golden", 1), 2.7, 1e-6)
	end)

	-- formatMultiplier prints 1 decimal for clean tenths and 2 decimals otherwise.
	t.test("formatMultiplier formats 1 or 2 decimals cleanly", function()
		expect.equal(DrillMath.formatMultiplier(1.0), "x1.0")
		expect.equal(DrillMath.formatMultiplier(2.5), "x2.5")
		expect.equal(DrillMath.formatMultiplier(3.75), "x3.75")
	end)

	-- computeMuseumSetBonus awards category and mutation set bonuses cleanly.
	t.test("computeMuseumSetBonus awards stackable category and mutation bonuses", function()
		local none = DrillMath.computeMuseumSetBonus({
			{ findId = "clay_pottery", mutationId = "Normal" },
			{ findId = "amber_beetle", mutationId = "Normal" },
		})
		expect.near(none.cashMult, 1.0, 1e-6)
		expect.near(none.luckBonus, 0.0, 1e-6)
		expect.equal(#none.activeSets, 0)

		local fossilsAndMut = DrillMath.computeMuseumSetBonus({
			{ findId = "amber_beetle", mutationId = "Golden" },
			{ findId = "trilobite_slab", mutationId = "Crystalline" },
			{ findId = "fern_imprint", mutationId = "Void" },
		})
		expect.near(fossilsAndMut.cashMult, 1.35, 1e-6) -- +15% Fossil + 20% Chromatic
		expect.near(fossilsAndMut.luckBonus, 0.15, 1e-6)
		expect.equal(#fossilsAndMut.activeSets, 2)
	end)

	-- rollTrainingBonusTier selects weighted tiers across [0, 1) boundaries deterministically.
	t.test("rollTrainingBonusTier maps deterministic rng across tier weights", function()
		local function pick(u: number)
			return DrillMath.rollTrainingBonusTier(function()
				return u
			end)
		end
		-- Weights: Standard=55 [0..0.55), VeinSurge=30 [0.55..0.85), MegaFracture=12 [0.85..0.97), GoldenCore=3 [0.97..1.0)
		expect.equal(pick(0.10).id, "Standard")
		expect.equal(pick(0.54).id, "Standard")
		expect.equal(pick(0.60).id, "VeinSurge")
		expect.equal(pick(0.84).id, "VeinSurge")
		expect.equal(pick(0.86).id, "MegaFracture")
		expect.equal(pick(0.96).id, "MegaFracture")
		expect.equal(pick(0.98).id, "GoldenCore")
	end)

	-- computeTrainingMinigamePower scales cleanly with rate, multiplier, and seconds, clamping >= 1 for positive rates.
	t.test("computeTrainingMinigamePower scales and clamps cleanly", function()
		expect.equal(DrillMath.computeTrainingMinigamePower(0, 2, 3), 0)
		expect.equal(DrillMath.computeTrainingMinigamePower(10, 1, 3), 30)
		expect.equal(DrillMath.computeTrainingMinigamePower(10, 8, 3), 240)
		expect.equal(DrillMath.computeTrainingMinigamePower(2, 1, 0.6), 1)
		expect.equal(DrillMath.computeTrainingMinigamePower(0.1, 1, 0.6), 1)
		expect.equal(DrillMath.computeTrainingMinigamePower(60, 4), 720)
	end)

	-- Size rolls respect minSizeId filter, forced mutations never return Normal, and Size scales income.
	t.test("rollSize, rollMutationForced, crits, and depth milestone luck work cleanly", function()
		local szHuge, wtHuge = DrillMath.rollSize(10, "Huge", function()
			return 0.05
		end)
		expect.truthy(szHuge.order >= 4)
		expect.truthy(wtHuge > 5)

		local forcedMut = DrillMath.rollMutationForced(0.25, function()
			return 0.4
		end)
		expect.falsy(forcedMut.id == "Normal")

		expect.truthy(DrillMath.rollSuperchargedCrit(1.0, 2, function()
			return 0.05
		end))
		expect.falsy(DrillMath.rollSuperchargedCrit(0.5, 0, function()
			return 0.99
		end))

		local normCps = DrillMath.computeFindCashPerSec("sun_medallion", "Normal", 0, "Normal")
		local colCps = DrillMath.computeFindCashPerSec("sun_medallion", "Normal", 0, "Colossal")
		expect.equal(colCps, math.floor(DrillMath.computeBasePassiveRate(165) * 3.0 + 0.5))
		expect.truthy(colCps > normCps * 2)

		-- Progressive passive curve compresses late-game items much harder than Topsoil items.
		local topRatio = DrillMath.computeBasePassiveRate(4) / 4
		local coreRatio = DrillMath.computeBasePassiveRate(85000) / 85000
		expect.truthy(topRatio > coreRatio * 5)

		-- Vault capacity respects minCapacityCash floor and scales with capacitySeconds.
		expect.equal(DrillMath.computeVaultCapacity(0), GameConfig.VAULT.minCapacityCash)
		expect.equal(DrillMath.computeVaultCapacity(10), 10 * GameConfig.VAULT.capacitySeconds)

		local mLuck = DrillMath.getDepthMilestoneLuckBonus({ depth_250 = true, depth_750 = true })
		expect.near(mLuck, 0.10, 1e-6)
	end)

	-- rollSize optional extraSizeShift shifts odds toward larger sizes while preserving 3-arg calls.
	t.test("rollSize applies extraSizeShift when provided", function()
		local baseSz = DrillMath.rollSize(1, nil, function()
			return 0.90
		end)
		local boostedSz = DrillMath.rollSize(1, nil, function()
			return 0.90
		end, 1.0)
		expect.truthy(boostedSz.order >= baseSz.order)
	end)

	-- Secret tier & progressive per-item 1-in-X odds across all 7 tiers.
	t.test("72 finds have strictly escalating base 1-in-X odds and Secret endgame balance", function()
		local SeasonConfig = require(ReplicatedStorage.Shared.SeasonConfig)
		expect.equal(#GameConfig.FINDS, 72)
		expect.truthy(SeasonConfig.RareTiers.Secret == true)

		local tierOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
		local byTier: { [string]: { GameConfig.FindDef } } = {}
		for _, tId in ipairs(tierOrder) do
			byTier[tId] = {}
		end
		for _, f in ipairs(GameConfig.FINDS) do
			table.insert(byTier[f.rarity], f)
		end
		expect.equal(#byTier.Secret, 8)
		local secretStrata: { [string]: boolean } = {}
		for _, f in ipairs(byTier.Secret) do
			expect.falsy(secretStrata[f.stratumId])
			secretStrata[f.stratumId] = true
		end

		local prevMax = 0
		for _, tId in ipairs(tierOrder) do
			local list = byTier[tId]
			table.sort(list, function(a, b)
				return DrillMath.computeBaseOneIn(a.id, "Normal") < DrillMath.computeBaseOneIn(b.id, "Normal")
			end)
			local seenOneIn: { [number]: boolean } = {}
			for _, f in ipairs(list) do
				local oneIn = DrillMath.computeBaseOneIn(f.id, "Normal")
				expect.truthy(oneIn > prevMax)
				expect.falsy(seenOneIn[oneIn])
				seenOneIn[oneIn] = true
				prevMax = oneIn
			end
		end

		-- Endgame Void Core + Earth's Core Secret drop probability stays between 1% and 10%.
		local breached = DrillMath.getBreachedStrata(GameConfig.MAX_DEPTH)
		local voidBit = GameConfig.BitsById.void_core
		local effLuck = DrillMath.computeEffectiveLuck(breached, voidBit, 72, false)
		local secretProb = 0
		for _, f in ipairs(byTier.Secret) do
			local oneIn = DrillMath.computeRollOneIn(f.id, "Normal", breached, effLuck, voidBit.mutationBonus)
			expect.truthy(oneIn > 1 and oneIn < 1e7)
			secretProb += 1 / oneIn
		end
		expect.truthy(secretProb >= 0.01 and secretProb <= 0.10)
	end)

	-- Fusion math: stages, chances, cash scaling, size roll, and Prismatic never rolling via drill.
	t.test("fusion math stages, chances, costs, size rolls, and drill exclusion", function()
		expect.equal(DrillMath.getNextFusionMutation("Normal"), "Golden")
		expect.equal(DrillMath.getNextFusionMutation("Golden"), "Crystalline")
		expect.equal(DrillMath.getNextFusionMutation("Crystalline"), "Molten")
		expect.equal(DrillMath.getNextFusionMutation("Molten"), "Void")
		expect.equal(DrillMath.getNextFusionMutation("Void"), "Prismatic")
		expect.equal(DrillMath.getNextFusionMutation("Prismatic"), nil)

		expect.near(DrillMath.getFusionChance(0), 0.0, 1e-6)
		expect.near(DrillMath.getFusionChance(1), 0.12, 1e-6)
		expect.near(DrillMath.getFusionChance(2), 0.28, 1e-6)
		expect.near(DrillMath.getFusionChance(3), 0.50, 1e-6)
		expect.near(DrillMath.getFusionChance(4), 0.75, 1e-6)
		expect.near(DrillMath.getFusionChance(5), 1.00, 1e-6)
		expect.near(DrillMath.getFusionChance(6), 0.0, 1e-6)

		local cLow = DrillMath.computeFusionCost("clay_pottery", "Normal")
		local cHighTier = DrillMath.computeFusionCost("clay_pottery", "Void")
		local cHighItem = DrillMath.computeFusionCost("core_star_gem", "Normal")
		expect.truthy(cLow ~= nil and cHighTier ~= nil and cHighItem ~= nil)
		expect.truthy((cHighTier :: number) > (cLow :: number))
		expect.truthy((cHighItem :: number) > (cLow :: number))
		expect.equal(DrillMath.computeFusionCost("clay_pottery", "Prismatic"), nil)

		local upSz = DrillMath.rollFusionSize({ "Normal", "Normal", "Normal" }, function()
			return 0.01
		end)
		expect.equal(upSz.id, "Big")

		local steadySz = DrillMath.rollFusionSize({ "Huge", "Huge" }, function()
			return 0.5
		end)
		expect.equal(steadySz.id, "Huge")

		-- Drilling rollMutation and rollMutationForced must never yield Prismatic.
		for u = 0, 0.99, 0.05 do
			local m1 = DrillMath.rollMutation(10, function() return u end)
			local m2 = DrillMath.rollMutationForced(10, function() return u end)
			expect.falsy(m1.id == "Prismatic")
			expect.falsy(m2.id == "Prismatic")
		end
	end)
end
