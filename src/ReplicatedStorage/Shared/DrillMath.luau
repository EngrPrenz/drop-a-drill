--!strict
-- Pure deterministic math and RNG helpers for Drop a Drill.

local GameConfig = require(script.Parent.GameConfig)

local DrillMath = {}

export type RngFn = () -> number

export type MuseumSetBonus = {
	cashMult: number,
	luckBonus: number,
	activeSets: { string },
}

local function defaultRng(): number
	return math.random()
end

function DrillMath.clamp(v: number, minVal: number, maxVal: number): number
	if v < minVal then
		return minVal
	elseif v > maxVal then
		return maxVal
	end
	return v
end

function DrillMath.getRebirthMultiplier(rebirths: number): number
	local r = math.max(0, math.floor(rebirths))
	return 1 + r * GameConfig.REBIRTH.cashMultPerRebirth
end

function DrillMath.getRebirthPowerMultiplier(rebirths: number): number
	local r = math.max(0, math.floor(rebirths))
	return 1 + r * GameConfig.REBIRTH.powerMultPerRebirth
end

function DrillMath.getRebirthCost(rebirths: number): number
	local r = math.max(0, math.floor(rebirths))
	return math.floor(GameConfig.REBIRTH.baseCashCost * (GameConfig.REBIRTH.costScale ^ r))
end

function DrillMath.getDepthMilestoneLuckBonus(claimedMap: { [string]: boolean }?): number
	if type(claimedMap) ~= "table" then
		return 0
	end
	local bonus = 0
	for _, milestone in ipairs(GameConfig.DEPTH_MILESTONES) do
		if claimedMap[milestone.id] == true then
			bonus += milestone.luckBonus
		end
	end
	return bonus
end

function DrillMath.getSizeDef(sizeId: string?): GameConfig.SizeDef
	if sizeId and GameConfig.SizesById[sizeId] then
		return GameConfig.SizesById[sizeId]
	end
	return GameConfig.SizesById.Normal or GameConfig.SIZES[2]
end

function DrillMath.rollSize(effectiveLuck: number, minSizeId: string?, rng: RngFn?, extraSizeShift: number?): (GameConfig.SizeDef, number)
	local rand = rng or defaultRng
	local minOrder = if minSizeId and GameConfig.SizesById[minSizeId] then GameConfig.SizesById[minSizeId].order else 1
	local luckShift = math.log10(math.max(1, effectiveLuck) + 1) * 0.45 + math.max(0, extraSizeShift or 0)

	local candidates: { { def: GameConfig.SizeDef, weight: number } } = {}
	local totalWeight = 0
	for _, sz in ipairs(GameConfig.SIZES) do
		if sz.order >= minOrder then
			local w = sz.weight
			if sz.order >= 3 then
				w *= (1 + luckShift * (sz.order - 2))
			end
			table.insert(candidates, { def = sz, weight = w })
			totalWeight += w
		end
	end

	local chosen = if #candidates > 0 then candidates[1].def else DrillMath.getSizeDef("Normal")
	if totalWeight > 0 then
		local roll = rand() * totalWeight
		local cum = 0
		for _, entry in ipairs(candidates) do
			cum += entry.weight
			if roll <= cum then
				chosen = entry.def
				break
			end
		end
	end

	local weightKg = math.floor((2.5 * chosen.weightMult * (0.85 + rand() * 0.35)) * 10 + 0.5) / 10
	return chosen, weightKg
end

function DrillMath.rollSuperchargedCrit(timingScore: number, streak: number, rng: RngFn?): boolean
	local rand = rng or defaultRng
	local chance = (if timingScore >= 0.99 then 0.15 else 0.06) + math.min(0.08, math.max(0, streak) * 0.02)
	return rand() < chance
end

function DrillMath.getIndexLuckBonus(uniqueCount: number): number
	local bonus = 0
	for _, milestone in ipairs(GameConfig.INDEX_MILESTONES) do
		if uniqueCount >= milestone.count then
			bonus = milestone.luckBonus
		end
	end
	return bonus
end

function DrillMath.computeDepth(
	power: number,
	timingScore: number,
	bitDef: GameConfig.DrillBitDef,
	rebirths: number,
	has2xPower: boolean
): number
	local clampedTiming = DrillMath.clamp(timingScore, 0, 1)
	local timingMult = 0.55 + 0.65 * clampedTiming
	local rebirthMult = DrillMath.getRebirthPowerMultiplier(rebirths)
	local passMult = if has2xPower then 2 else 1
	local effectivePower = math.max(0, power) * rebirthMult * passMult * timingMult * bitDef.depthMult

	local rawDepth = 18 + 8.5 * (effectivePower ^ 0.42)
	return math.floor(DrillMath.clamp(rawDepth, 1, GameConfig.MAX_DEPTH) + 0.5)
end

function DrillMath.getBreachedStrata(depthMeters: number): { GameConfig.StratumDef }
	local breached = {}
	for _, stratum in ipairs(GameConfig.STRATA) do
		if depthMeters >= stratum.minDepth then
			table.insert(breached, stratum)
		end
	end
	if #breached == 0 then
		table.insert(breached, GameConfig.STRATA[1])
	end
	return breached
end

function DrillMath.getDeepestStratum(depthMeters: number): GameConfig.StratumDef
	local breached = DrillMath.getBreachedStrata(depthMeters)
	return breached[#breached]
end

function DrillMath.computeEffectiveLuck(
	breachedStrata: { GameConfig.StratumDef },
	bitDef: GameConfig.DrillBitDef,
	uniqueIndexCount: number,
	has2xLuck: boolean
): number
	local deepest = breachedStrata[#breachedStrata] or GameConfig.STRATA[1]
	local stratumLuck = deepest.luckMult
	local indexMult = 1 + DrillMath.getIndexLuckBonus(uniqueIndexCount)
	local passMult = if has2xLuck then 2 else 1
	return stratumLuck * bitDef.luckMult * indexMult * passMult
end

local MUTATION_ROLL_ORDER = { "Void", "Molten", "Crystalline", "Golden" }

local function computeCandidateWeights(
	breachedStrata: { GameConfig.StratumDef },
	effectiveLuck: number
): ({ { find: GameConfig.FindDef, weight: number } }, number)
	local unlockedStrata: { [string]: number } = {}
	for _, stratum in ipairs(breachedStrata) do
		unlockedStrata[stratum.id] = stratum.order
	end

	local deepestOrder = if #breachedStrata > 0 then breachedStrata[#breachedStrata].order else 1
	local candidates: { { find: GameConfig.FindDef, weight: number } } = {}
	local totalWeight = 0
	local safeLuck = math.max(1, effectiveLuck)

	for _, findDef in ipairs(GameConfig.FINDS) do
		local stratumOrder = unlockedStrata[findDef.stratumId]
		if stratumOrder then
			local rarityDef = GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common
			-- Bias toward deeper unlocked strata so breaching deeper layers feels impactful
			local depthBias = 1 + (stratumOrder / math.max(1, deepestOrder)) * 2.5
			local luckScale = safeLuck ^ rarityDef.luckPower
			local weight = rarityDef.weight * luckScale * depthBias
			table.insert(candidates, { find = findDef, weight = weight })
			totalWeight += weight
		end
	end

	return candidates, totalWeight
end

function DrillMath.getMutationProbability(mutationId: string, mutBonus: number): number
	local bonusScale = 1 + math.max(0, mutBonus) * 3.0
	local survive = 1.0
	for _, mutId in ipairs(MUTATION_ROLL_ORDER) do
		local mutDef = GameConfig.MUTATIONS[mutId]
		local chance = if mutDef then math.min(0.45, mutDef.baseChance * bonusScale) else 0
		if mutId == mutationId then
			return survive * chance
		end
		survive *= (1 - chance)
	end
	return survive
end

function DrillMath.rollMutationForced(mutBonus: number, rng: RngFn?): GameConfig.MutationDef
	local rand = rng or defaultRng
	local bonusScale = 1 + math.max(0, mutBonus) * 3.0
	local totalWeight = 0
	local entries: { { mut: GameConfig.MutationDef, weight: number } } = {}
	for _, mutId in ipairs(MUTATION_ROLL_ORDER) do
		local mutDef = GameConfig.MUTATIONS[mutId]
		if mutDef then
			local w = math.min(0.45, mutDef.baseChance * bonusScale)
			table.insert(entries, { mut = mutDef, weight = w })
			totalWeight += w
		end
	end
	if #entries == 0 then
		return GameConfig.MUTATIONS.Golden
	end
	local roll = rand() * totalWeight
	local cum = 0
	for _, entry in ipairs(entries) do
		cum += entry.weight
		if roll <= cum then
			return entry.mut
		end
	end
	return entries[#entries].mut
end

function DrillMath.rollMutation(mutBonus: number, rng: RngFn?): GameConfig.MutationDef
	local rand = rng or defaultRng
	local bonusScale = 1 + math.max(0, mutBonus) * 3.0

	for _, mutId in ipairs(MUTATION_ROLL_ORDER) do
		local mutDef = GameConfig.MUTATIONS[mutId]
		if mutDef then
			local chance = math.min(0.45, mutDef.baseChance * bonusScale)
			if rand() < chance then
				return mutDef
			end
		end
	end
	return GameConfig.MUTATIONS.Normal
end

function DrillMath.rollFind(
	breachedStrata: { GameConfig.StratumDef },
	effectiveLuck: number,
	mutBonus: number,
	rng: RngFn?
): (GameConfig.FindDef, GameConfig.MutationDef)
	local rand = rng or defaultRng
	local candidates, totalWeight = computeCandidateWeights(breachedStrata, effectiveLuck)

	if #candidates == 0 then
		return GameConfig.FINDS[1], DrillMath.rollMutation(mutBonus, rand)
	end

	local roll = rand() * totalWeight
	local cumulative = 0
	local chosen = candidates[#candidates].find
	for _, entry in ipairs(candidates) do
		cumulative += entry.weight
		if roll <= cumulative then
			chosen = entry.find
			break
		end
	end

	local mutation = DrillMath.rollMutation(mutBonus, rand)
	return chosen, mutation
end

function DrillMath.computeBaseOneIn(findId: string, mutationId: string, sizeId: string?): number
	local findDef = GameConfig.FindsById[findId]
	if not findDef then
		return 1
	end
	local stratumDef = GameConfig.StrataById[findDef.stratumId]
	local targetOrder = if stratumDef then stratumDef.order else 1
	local findRarity = GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common

	local totalBaseWeight = 0
	for _, candidate in ipairs(GameConfig.FINDS) do
		local cStratum = GameConfig.StrataById[candidate.stratumId]
		if cStratum and cStratum.order <= targetOrder then
			local cRarity = GameConfig.RARITIES[candidate.rarity] or GameConfig.RARITIES.Common
			totalBaseWeight += cRarity.weight
		end
	end

	local oneIn = totalBaseWeight / math.max(1e-9, findRarity.weight)
	if mutationId ~= "Normal" then
		local mutDef = GameConfig.MUTATIONS[mutationId]
		if mutDef and mutDef.baseChance > 0 then
			oneIn /= mutDef.baseChance
		end
	end
	if sizeId and sizeId ~= "Normal" then
		local szDef = DrillMath.getSizeDef(sizeId)
		if szDef.weight < 60 then
			oneIn /= math.max(0.01, szDef.weight / 100)
		end
	end
	return math.max(1, math.floor(oneIn + 0.5))
end

function DrillMath.computeRollOneIn(
	findId: string,
	mutationId: string,
	breachedStrata: { GameConfig.StratumDef },
	effectiveLuck: number,
	mutBonus: number
): number
	local candidates, totalWeight = computeCandidateWeights(breachedStrata, effectiveLuck)
	if #candidates == 0 or totalWeight <= 0 then
		return 1
	end
	local findWeight = 0
	for _, entry in ipairs(candidates) do
		if entry.find.id == findId then
			findWeight = entry.weight
			break
		end
	end
	if findWeight <= 0 then
		return DrillMath.computeBaseOneIn(findId, mutationId)
	end
	local pFind = findWeight / totalWeight
	local pMut = DrillMath.getMutationProbability(mutationId, mutBonus)
	return math.max(1, math.floor((1 / math.max(1e-9, pFind * pMut)) + 0.5))
end

function DrillMath.computeFindMultiplier(mutationId: string, rebirths: number, sizeId: string?): number
	local mutDef = GameConfig.MUTATIONS[mutationId] or GameConfig.MUTATIONS.Normal
	local sizeDef = DrillMath.getSizeDef(sizeId)
	return mutDef.cashMult * sizeDef.cashMult * DrillMath.getRebirthMultiplier(rebirths)
end

function DrillMath.formatMultiplier(mult: number): string
	if math.abs(mult * 10 - math.floor(mult * 10 + 0.5)) < 1e-4 then
		return string.format("x%.1f", mult)
	end
	return string.format("x%.2f", mult)
end

function DrillMath.computeBasePassiveRate(baseCashPerSec: number): number
	if baseCashPerSec <= 0 then
		return 0
	end
	local vaultCfg = GameConfig.VAULT
	local scale = if vaultCfg and vaultCfg.basePassiveScale then vaultCfg.basePassiveScale else 1.0
	local exp = if vaultCfg and vaultCfg.basePassiveExponent then vaultCfg.basePassiveExponent else 1.0
	return scale * (baseCashPerSec ^ exp)
end

function DrillMath.computeFindCashPerSec(findId: string, mutationId: string, rebirths: number, sizeId: string?): number
	local findDef = GameConfig.FindsById[findId]
	if not findDef then
		return 0
	end
	local mutDef = GameConfig.MUTATIONS[mutationId] or GameConfig.MUTATIONS.Normal
	local sizeDef = DrillMath.getSizeDef(sizeId)
	local rebirthMult = DrillMath.getRebirthMultiplier(rebirths)
	local baseRate = DrillMath.computeBasePassiveRate(findDef.baseCashPerSec)
	local raw = baseRate * mutDef.cashMult * sizeDef.cashMult * rebirthMult
	if raw <= 0 then
		return 0
	end
	return math.max(1, math.floor(raw + 0.5))
end

function DrillMath.computeFindSellValue(findId: string, mutationId: string, sizeId: string?): number
	local findDef = GameConfig.FindsById[findId]
	if not findDef then
		return 0
	end
	local mutDef = GameConfig.MUTATIONS[mutationId] or GameConfig.MUTATIONS.Normal
	local sizeDef = DrillMath.getSizeDef(sizeId)
	return math.floor(findDef.sellValue * mutDef.cashMult * sizeDef.cashMult + 0.5)
end

function DrillMath.computeTotalCashPerSec(
	placedList: { { findId: string, mutationId: string, sizeId: string? } },
	rebirths: number
): number
	local total = 0
	for _, item in ipairs(placedList) do
		total += DrillMath.computeFindCashPerSec(item.findId, item.mutationId, rebirths, item.sizeId)
	end
	return total
end

function DrillMath.computeMuseumSetBonus(
	placedList: { { findId: string, mutationId: string } }
): MuseumSetBonus
	local fossils = 0
	local crystals = 0
	local relics = 0
	local mutated = 0

	for _, item in ipairs(placedList) do
		local findDef = GameConfig.FindsById[item.findId]
		if findDef then
			if findDef.category == "Fossil" then
				fossils += 1
			elseif findDef.category == "Crystal" then
				crystals += 1
			elseif findDef.category == "Relic" then
				relics += 1
			end
		end
		if item.mutationId and item.mutationId ~= "Normal" then
			mutated += 1
		end
	end

	local cashBonus = 0
	local luckBonus = 0
	local activeSets: { string } = {}
	if fossils >= 3 then
		cashBonus += 0.15
		table.insert(activeSets, "Paleontology Hall (+15% Cash)")
	end
	if crystals >= 3 then
		cashBonus += 0.15
		table.insert(activeSets, "Prismatic Gallery (+15% Cash)")
	end
	if relics >= 3 then
		cashBonus += 0.15
		table.insert(activeSets, "Ancient Vault (+15% Cash)")
	end
	if mutated >= 3 then
		cashBonus += 0.20
		luckBonus += 0.15
		table.insert(activeSets, "Chromatic Showcase (+20% Cash, +15% Luck)")
	end

	return {
		cashMult = 1 + cashBonus,
		luckBonus = luckBonus,
		activeSets = activeSets,
	}
end

function DrillMath.computeVaultCapacity(cashPerSec: number): number
	local vaultCfg = GameConfig.VAULT
	local capSec = if vaultCfg and vaultCfg.capacitySeconds then vaultCfg.capacitySeconds else 1800
	local minCap = if vaultCfg and vaultCfg.minCapacityCash then vaultCfg.minCapacityCash else 500
	return math.max(minCap, math.floor(math.max(0, cashPerSec) * capSec + 0.5))
end

function DrillMath.computeOfflineEarnings(
	placedList: { { findId: string, mutationId: string, sizeId: string? } },
	elapsedSeconds: number,
	rebirths: number
): number
	local capSec = (GameConfig.VAULT and GameConfig.VAULT.offlineCapSec) or GameConfig.OFFLINE_CAP_SEC
	local clampedSec = DrillMath.clamp(elapsedSeconds, 0, capSec)
	if clampedSec <= 5 then
		return 0
	end
	local rate = DrillMath.computeTotalCashPerSec(placedList, rebirths)
	local offlineMult = (GameConfig.VAULT and GameConfig.VAULT.offlineRateMult) or 0.25
	return math.floor(rate * clampedSec * offlineMult)
end

function DrillMath.formatNumber(value: number): string
	local absVal = math.abs(value)
	local sign = if value < 0 then "-" else ""
	if absVal < 1000 then
		return string.format("%s%d", sign, math.floor(absVal + 0.5))
	end
	local suffixes = { "K", "M", "B", "T", "Qa", "Qi" }
	local idx = 0
	local scaled = absVal
	while scaled >= 1000 and idx < #suffixes do
		scaled /= 1000
		idx += 1
	end
	if scaled >= 100 then
		return string.format("%s%.0f%s", sign, scaled, suffixes[idx])
	elseif scaled >= 10 then
		return string.format("%s%.1f%s", sign, scaled, suffixes[idx])
	else
		return string.format("%s%.2f%s", sign, scaled, suffixes[idx])
	end
end

local function formatWithCommas(n: number): string
	local formatted = tostring(n)
	while true do
		local updated, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = updated
		if k == 0 then
			break
		end
	end
	return formatted
end

function DrillMath.formatOneIn(oneIn: number): string
	local rounded = math.max(1, math.floor(oneIn + 0.5))
	return "1 in " .. formatWithCommas(rounded)
end

function DrillMath.formatMeters(meters: number): string
	local rounded = math.max(0, math.floor(meters + 0.5))
	return formatWithCommas(rounded) .. "m"
end

function DrillMath.formatWeight(weightKg: number?): string
	local w = math.max(0.1, tonumber(weightKg) or 2.5)
	return string.format("%.1f kg", w)
end

function DrillMath.rollTrainingBonusTier(rng: RngFn?): GameConfig.TrainingBonusTierDef
	local rand = rng or defaultRng
	local tiers = GameConfig.TRAINING_MINIGAME.bonusTiers
	local totalWeight = 0
	for _, tier in ipairs(tiers) do
		totalWeight += math.max(0, tier.weight)
	end
	if totalWeight <= 0 then
		return tiers[1]
	end
	local roll = rand() * totalWeight
	local cumulative = 0
	for _, tier in ipairs(tiers) do
		cumulative += math.max(0, tier.weight)
		if roll <= cumulative then
			return tier
		end
	end
	return tiers[1]
end

function DrillMath.computeTrainingMinigamePower(powerPerSec: number, multiplier: number, baseSeconds: number?): number
	local safeRate = math.max(0, powerPerSec)
	local secs = if baseSeconds ~= nil then math.max(0, baseSeconds) else GameConfig.TRAINING_MINIGAME.baseChainSeconds
	local mult = math.max(0, multiplier)
	if safeRate <= 0 or secs <= 0 or mult <= 0 then
		return 0
	end
	return math.max(1, math.floor(safeRate * secs * mult + 0.5))
end

function DrillMath.getNextFusionMutation(mutationId: string): string?
	return GameConfig.FUSION.nextMutation[mutationId]
end

function DrillMath.getFusionChance(copyCount: number): number
	if type(copyCount) ~= "number" then
		return 0
	end
	local count = math.floor(copyCount)
	return GameConfig.FUSION.chancesByCount[count] or 0
end

function DrillMath.computeFusionCost(findId: string, sourceMutationId: string): number?
	local findDef = GameConfig.FindsById[findId]
	local targetMutId = DrillMath.getNextFusionMutation(sourceMutationId)
	if not findDef or not targetMutId then
		return nil
	end
	local targetMut = GameConfig.MUTATIONS[targetMutId]
	if not targetMut then
		return nil
	end
	local mult = GameConfig.FUSION.tierCostMult[targetMutId] or 1
	local raw = math.floor(findDef.sellValue * targetMut.cashMult * mult + 0.5)
	local floorVal = GameConfig.FUSION.minCostByTarget[targetMutId] or 50
	return math.max(floorVal, raw)
end

function DrillMath.rollFusionSize(inputSizeIds: { string? }, rng: RngFn?): (GameConfig.SizeDef, number)
	local rand = rng or defaultRng
	local sumOrder = 0
	local count = 0
	for _, sid in ipairs(inputSizeIds) do
		sumOrder += DrillMath.getSizeDef(sid).order
		count += 1
	end
	local avgOrder = if count > 0 then (sumOrder / count) else 2
	local baseOrder = math.clamp(math.floor(avgOrder + 0.5), 1, #GameConfig.SIZES)
	local fracBoost = math.max(0, avgOrder - baseOrder) * 0.30
	local upChance = GameConfig.FUSION.sizeUpgradeChance + fracBoost
	local downChance = GameConfig.FUSION.sizeDowngradeChance

	local roll = rand()
	local chosenOrder = baseOrder
	if baseOrder < #GameConfig.SIZES and roll < upChance then
		chosenOrder = baseOrder + 1
	elseif baseOrder > 1 and roll > (1 - downChance) then
		chosenOrder = baseOrder - 1
	end

	local chosen = GameConfig.SIZES[chosenOrder] or DrillMath.getSizeDef("Normal")
	local weightKg = math.floor((2.5 * chosen.weightMult * (0.85 + rand() * 0.35)) * 10 + 0.5) / 10
	return chosen, weightKg
end

return DrillMath
