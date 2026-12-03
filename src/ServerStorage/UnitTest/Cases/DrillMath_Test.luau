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

	-- Offline earnings are capped at 24 hours (86400 seconds).
	t.test("caps offline earnings at 24 hours", function()
		local placed = { { findId = "clay_pottery", mutationId = "Normal" } } -- 4/sec
		local earned = DrillMath.computeOfflineEarnings(placed, 200000, 0)
		expect.equal(earned, 4 * 86400)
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
		expect.near(DrillMath.computeFindMultiplier("Golden", 0), 2.5, 1e-6)
		expect.near(DrillMath.computeFindMultiplier("Void", 0), 12.0, 1e-6)
		expect.near(DrillMath.computeFindMultiplier("Golden", 1), 3.75, 1e-6)
	end)

	-- formatMultiplier prints 1 decimal for clean tenths and 2 decimals otherwise.
	t.test("formatMultiplier formats 1 or 2 decimals cleanly", function()
		expect.equal(DrillMath.formatMultiplier(1.0), "x1.0")
		expect.equal(DrillMath.formatMultiplier(2.5), "x2.5")
		expect.equal(DrillMath.formatMultiplier(3.75), "x3.75")
	end)
end
