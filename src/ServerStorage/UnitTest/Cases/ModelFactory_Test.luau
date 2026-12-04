-- Tests for ReplicatedStorage.Shared.GameConfig catalog and ModelFactory.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
	local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)
	local expect = t.expect

	-- Catalog contains exactly 64 unique finds (8 per stratum).
	t.test("catalog has 64 unique finds balanced across strata", function()
		expect.equal(#GameConfig.FINDS, 64)
		local seenIds: { [string]: boolean } = {}
		local countsByStratum: { [string]: number } = {}
		for _, f in ipairs(GameConfig.FINDS) do
			expect.falsy(seenIds[f.id])
			seenIds[f.id] = true
			expect.truthy(GameConfig.StrataById[f.stratumId] ~= nil)
			expect.truthy(GameConfig.RARITIES[f.rarity] ~= nil)
			expect.truthy(f.baseCashPerSec > 0)
			expect.truthy(f.sellValue > 0)
			countsByStratum[f.stratumId] = (countsByStratum[f.stratumId] or 0) + 1
		end
		for _, s in ipairs(GameConfig.STRATA) do
			expect.equal(countsByStratum[s.id], 8)
		end
	end)

	-- All 64 finds build valid models that fit inside the museum glass vitrine.
	t.test("buildFindModel succeeds and fits vitrine for all 64 finds", function()
		for _, f in ipairs(GameConfig.FINDS) do
			local model = ModelFactory.buildFindModel(f.id, "Normal", CFrame.new(0, 10, 0))
			expect.truthy(model.PrimaryPart ~= nil)
			local _, size = model:GetBoundingBox()
			expect.truthy(size.Magnitude > 0.5)
			expect.truthy(size.X <= 3.8)
			expect.truthy(size.Z <= 3.8)
			expect.truthy(size.Y <= 5.0)
			model:Destroy()
		end
	end)

	-- Mutations preserve painted textures + layer SurfaceAppearance on Golden/Crystalline,
	-- apply AI PBR materials on Molten/Void, attach 3D tier accents/lights/highlights,
	-- and still fit inside the museum glass vitrine.
	t.test("mutations transform models cleanly with hybrid PBR and 3D prestige", function()
		local muts = { "Golden", "Crystalline", "Molten", "Void" }
		local sampleIds = { "clay_pottery", "mossy_coin", "amber_beetle", "flint_arrowhead", "acorn_fossil", "shadow_blade", "genesis_prism" }
		for _, findId in ipairs(sampleIds) do
			for _, mutId in ipairs(muts) do
				local model = ModelFactory.buildFindModel(findId, mutId, CFrame.new())
				local primary = model.PrimaryPart :: BasePart
				expect.truthy(primary ~= nil)
				expect.truthy(primary:FindFirstChild("MutationSparkles") ~= nil)
				expect.truthy(primary:FindFirstChild("TierLight") ~= nil)
				expect.truthy(model:FindFirstChild("TierHighlight") ~= nil)
				expect.truthy(model:FindFirstChild("TierAccents") ~= nil)

				local _, size = model:GetBoundingBox()
				expect.truthy(size.X <= 3.8)
				expect.truthy(size.Z <= 3.8)
				expect.truthy(size.Y <= 5.0)

				for _, desc in ipairs(model:GetDescendants()) do
					expect.falsy(desc.Name == "TierAppearances")
					if desc:IsA("MeshPart") then
						if mutId == "Golden" or mutId == "Crystalline" then
							expect.truthy(desc.TextureID ~= "")
							local sa = desc:FindFirstChildOfClass("SurfaceAppearance")
							expect.truthy(sa ~= nil)
							expect.equal((sa :: SurfaceAppearance).ColorMap, desc.TextureID)
						elseif mutId == "Molten" then
							expect.equal(desc.MaterialVariant, "MutMolten_PBR")
							expect.falsy(desc:FindFirstChildOfClass("SurfaceAppearance") ~= nil)
						elseif mutId == "Void" then
							expect.equal(desc.MaterialVariant, "MutVoid_PBR")
							expect.falsy(desc:FindFirstChildOfClass("SurfaceAppearance") ~= nil)
						end
					end
				end
				model:Destroy()
			end
		end
	end)

	-- Studio AI mesh folder contains all 42 generated templates.
	t.test("FindModels folder contains 42 AI mesh templates", function()
		local folder = ReplicatedStorage:FindFirstChild("FindModels")
		expect.truthy(folder ~= nil)
		expect.equal(#folder:GetChildren(), 42)
		expect.truthy(folder:FindFirstChild("amber_beetle") ~= nil)
		expect.truthy(folder:FindFirstChild("flint_arrowhead") ~= nil)
		expect.truthy(folder:FindFirstChild("acorn_fossil") ~= nil)
	end)
end
