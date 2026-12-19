-- Tests for ReplicatedStorage.Shared.StratumDeposits.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
	local StratumDeposits = require(ReplicatedStorage.Shared.StratumDeposits)
	local expect = t.expect

	t.test("all 8 strata have unique deposits covering all bonus kinds and scenery", function()
		local seenIds: { [string]: boolean } = {}
		local requiredKinds = { "Luck", "Mutation", "Size", "Cash", "Power", "Depth" }

		for _, stratum in ipairs(GameConfig.STRATA) do
			local defs = StratumDeposits.DEPOSITS_BY_STRATUM[stratum.id]
			expect.truthy(type(defs) == "table" and #defs >= 6)

			local kindPresent: { [string]: boolean } = {}
			for _, def in ipairs(defs) do
				expect.equal(def.stratumId, stratum.id)
				expect.truthy(def.weight > 0)
				expect.truthy(def.bonusAmount > 0)
				expect.falsy(seenIds[def.id])
				seenIds[def.id] = true
				kindPresent[def.bonusKind] = true
			end

			for _, kind in ipairs(requiredKinds) do
				expect.truthy(kindPresent[kind])
			end

			local scenery = StratumDeposits.SCENERY_BY_STRATUM[stratum.id]
			expect.truthy(type(scenery) == "table" and #scenery >= 3)
		end
	end)

	t.test("same seed is deterministic and distinct seeds vary layout", function()
		local resA = StratumDeposits.resolvePlungeHits(424242, 3500, 1.0, 200, 50)
		local resB = StratumDeposits.resolvePlungeHits(424242, 3500, 1.0, 200, 50)
		local resC = StratumDeposits.resolvePlungeHits(989898, 3500, 1.0, 200, 50)

		expect.deepEqual(resA, resB)
		expect.truthy(#resA.hits > 0 and #resC.hits > 0)

		local anyDifferent = #resA.hits ~= #resC.hits
		if not anyDifferent then
			for i = 1, #resA.hits do
				if resA.hits[i].defId ~= resC.hits[i].defId or math.abs(resA.hits[i].relX - resC.hits[i].relX) > 1e-4 then
					anyDifferent = true
					break
				end
			end
		end
		expect.truthy(anyDifferent)
	end)

	t.test("flanking deposits stay outside the straight plunge hit corridor", function()
		local bitScale = 1.15
		local hitHalfW = StratumDeposits.getHitHalfWidth(bitScale)
		for _, stratum in ipairs(GameConfig.STRATA) do
			local gen = StratumDeposits.generateStratumDeposits(12345, stratum, bitScale)
			for _, cand in ipairs(gen.hitCandidates) do
				expect.truthy(math.abs(cand.relX) <= hitHalfW)
			end
			for _, flank in ipairs(gen.flanking) do
				expect.truthy(math.abs(flank.relX) > hitHalfW)
			end
		end
	end)

	t.test("soft caps strictly clamp luck, mutation, size, and depth bonuses", function()
		for seed = 1, 6 do
			local baseDepth = 75000
			local res = StratumDeposits.resolvePlungeHits(seed * 777, baseDepth, 1.25, 10000, 5000)
			local maxAllowedDepth = math.min(
				GameConfig.MAX_DEPTH,
				math.floor(baseDepth * (1 + StratumDeposits.CAPS.maxDepthBonusFrac) + 0.5)
			)

			expect.truthy(res.luckBonus <= StratumDeposits.CAPS.maxLuckBonus + 1e-6)
			expect.truthy(res.mutationBonus <= StratumDeposits.CAPS.maxMutationBonus + 1e-6)
			expect.truthy(res.sizeBonus <= StratumDeposits.CAPS.maxSizeShift + 1e-6)
			expect.truthy(res.finalDepth <= maxAllowedDepth)
			expect.truthy(res.finalDepth <= GameConfig.MAX_DEPTH)
			expect.equal(res.summary.hitCount, #res.hits)
		end
	end)

	t.test("depth pockets can boost plunge past stratum threshold", function()
		local foundCrossing = false
		for seed = 1, 120 do
			local res = StratumDeposits.resolvePlungeHits(seed * 13, 148, 1.0, 50, 10)
			if res.bonusDepth > 0 and res.finalDepth >= 150 then
				foundCrossing = true
				break
			end
		end
		expect.truthy(foundCrossing)
	end)

	t.test("modelFindId mappings reference valid finds, jackpots roll, and fever triggers at 5+ hits", function()
		for _, defs in pairs(StratumDeposits.DEPOSITS_BY_STRATUM) do
			for _, def in ipairs(defs) do
				if def.modelFindId then
					expect.truthy(GameConfig.FindsById[def.modelFindId] ~= nil)
				end
			end
		end

		local sawJackpot = false
		local sawFever = false
		local sawNonFever = false
		for seed = 1, 25 do
			local deep = StratumDeposits.resolvePlungeHits(seed * 37, 12000, 1.1, 500, 100)
			for _, hit in ipairs(deep.hits) do
				if hit.isJackpot then
					sawJackpot = true
				end
			end
			if deep.summary.hitCount >= StratumDeposits.FEVER_THRESHOLD then
				expect.truthy(deep.summary.feverTriggered)
				expect.equal(deep.summary.comboMax, deep.summary.hitCount)
				sawFever = true
			end

			local shallow = StratumDeposits.resolvePlungeHits(seed * 37, 45, 1.0, 50, 10)
			if shallow.summary.hitCount < StratumDeposits.FEVER_THRESHOLD then
				expect.falsy(shallow.summary.feverTriggered)
				sawNonFever = true
			end
		end
		expect.truthy(sawJackpot)
		expect.truthy(sawFever)
		expect.truthy(sawNonFever)
	end)
end
