-- Tests for ReplicatedStorage.Shared.GameConfig catalog and ModelFactory.
return function(t)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
	local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)
	local expect = t.expect

	-- Catalog contains exactly 100 unique finds (12 or 13 per stratum).
	t.test("catalog has 100 unique finds balanced across strata", function()
		expect.equal(#GameConfig.FINDS, 100)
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
			local c = countsByStratum[s.id]
			expect.truthy(c == 12 or c == 13)
		end
	end)

	-- All 100 finds build valid models that fit inside the museum glass vitrine.
	t.test("buildFindModel succeeds and fits vitrine for all 100 finds", function()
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
		local sampleIds = { "clay_pottery", "mossy_coin", "amber_beetle", "flint_arrowhead", "acorn_fossil", "shadow_blade", "genesis_prism", "aether_seed_crystal", "origin_singularity" }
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

	-- Studio AI mesh folder contains all 100 generated templates (92 + 8 Secrets).
	t.test("FindModels folder contains 100 AI mesh templates", function()
		local folder = ReplicatedStorage:FindFirstChild("FindModels")
		expect.truthy(folder ~= nil)
		expect.equal(#folder:GetChildren(), 100)
		expect.truthy(folder:FindFirstChild("amber_beetle") ~= nil)
		expect.truthy(folder:FindFirstChild("flint_arrowhead") ~= nil)
		expect.truthy(folder:FindFirstChild("acorn_fossil") ~= nil)
		for _, f in ipairs(GameConfig.FINDS) do
			expect.truthy(folder:FindFirstChild(f.id) ~= nil)
		end
		local secretIds = {
			"aether_seed_crystal",
			"abyssal_trilobite",
			"mirage_diadem",
			"null_tesseract",
			"hollow_echo_skull",
			"hadal_riftblade",
			"coldfire_core",
			"origin_singularity",
		}
		for _, sId in ipairs(secretIds) do
			expect.truthy(folder:FindFirstChild(sId) ~= nil)
			local vp = Instance.new("ViewportFrame")
			local m = ModelFactory.frameModelInViewport(vp, sId, "Normal", 0)
			expect.truthy(m ~= nil)
			vp:Destroy()
		end
	end)

	local function hasFiniteCFrame(cf: CFrame): boolean
		local comps = { cf:GetComponents() }
		for _, v in ipairs(comps) do
			if v ~= v or v == math.huge or v == -math.huge then
				return false
			end
		end
		return true
	end

	t.test("builds all 11 drill bit variants with valid geometry", function()
		expect.equal(#GameConfig.DRILL_BITS, 11)
		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			local model = ModelFactory.buildDrillBitModel(bitDef.id, CFrame.new(0, 10, 0))
			expect.truthy(model.PrimaryPart ~= nil)
			expect.truthy(model:FindFirstChild("TipAnchor") ~= nil)

			local partCount = 0
			for _, desc in ipairs(model:GetDescendants()) do
				if desc:IsA("BasePart") then
					partCount += 1
					expect.truthy(hasFiniteCFrame(desc.CFrame))
				end
			end
			expect.truthy(partCount >= 15)
			model:Destroy()
		end
	end)

	t.test("previewMode builds lightweight geometry without VFX emitters or trails", function()
		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			local model = ModelFactory.buildDrillBitModel(bitDef.id, CFrame.new(), {
				previewMode = true,
				includeVfx = false,
			})
			expect.truthy(model.PrimaryPart ~= nil)
			for _, desc in ipairs(model:GetDescendants()) do
				expect.falsy(desc:IsA("ParticleEmitter"))
				expect.falsy(desc:IsA("Trail"))
				if desc:IsA("BasePart") then
					expect.falsy(desc.CastShadow)
				end
			end
			model:Destroy()
		end
	end)

	t.test("updateDrillBitAnimation runs cleanly scaled and unscaled", function()
		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			local model = ModelFactory.buildDrillBitModel(bitDef.id, CFrame.new(5, 2, -3))
			model:ScaleTo(1.5)
			local baseCF = CFrame.new(5, 2, -3)
			model:PivotTo(baseCF * CFrame.Angles(0, 1.2, 0))
			ModelFactory.updateDrillBitAnimation(model, baseCF, 1.2, 0.75)

			for _, desc in ipairs(model:GetDescendants()) do
				if desc:IsA("BasePart") then
					expect.truthy(hasFiniteCFrame(desc.CFrame))
				end
			end
			model:Destroy()
		end
	end)

	t.test("getDrillBitScale increases monotonically from T1 to T11", function()
		local prev = 0
		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			local scale = ModelFactory.getDrillBitScale(bitDef.id)
			expect.truthy(scale > prev)
			prev = scale
		end
	end)

	t.test("buildFindModel scales larger when sizeId is Colossal", function()
		local norm = ModelFactory.buildFindModel("clay_pottery", "Normal", CFrame.new(), "Normal")
		local col = ModelFactory.buildFindModel("clay_pottery", "Normal", CFrame.new(), "Colossal")
		local _, szNorm = norm:GetBoundingBox()
		local _, szCol = col:GetBoundingBox()
		expect.truthy(szCol.Y > szNorm.Y * 1.5)
		norm:Destroy()
		col:Destroy()
	end)
end
