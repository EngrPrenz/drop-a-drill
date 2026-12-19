--!strict
-- Authoritative Museum, Pedestal, Vault, and Quarry Upgrade operations on a PlayerProfile.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local DataService = require(script.Parent.DataService)

local MuseumService = {}

export type FusionResult = {
	succeeded: boolean,
	chance: number,
	cost: number,
	copiesUsed: number,
	findId: string,
	sourceMutationId: string,
	targetMutationId: string,
	find: DataService.FindInstance?,
	cashPerSec: number?,
	sellValue: number?,
}

function MuseumService.isGrandSlot(slot: number): boolean
	local s = math.floor(slot)
	local startIdx = GameConfig.GRAND_SLOT_START or 9
	local endIdx = GameConfig.GRAND_SLOT_END or GameConfig.MAX_PEDESTAL_SLOTS
	return s >= startIdx and s <= endIdx
end

function MuseumService.isGrandSize(sizeId: string?): boolean
	local szDef = DrillMath.getSizeDef(sizeId)
	return szDef.order >= (GameConfig.GRAND_SIZE_MIN_ORDER or 3)
end

function MuseumService.isSlotUnlocked(profile: DataService.PlayerProfile, slot: number): boolean
	local s = math.floor(slot)
	if s < 1 or s > GameConfig.MAX_PEDESTAL_SLOTS then
		return false
	end
	if MuseumService.isGrandSlot(s) then
		local grandUnlocked = profile.unlockedGrandSlots or (GameConfig.DEFAULT_UNLOCKED_GRAND_SLOTS or 1)
		local grandIdx = s - (GameConfig.STANDARD_MAX_SLOTS or 8)
		return grandIdx >= 1 and grandIdx <= grandUnlocked
	end
	return s <= profile.unlockedSlots
end

function MuseumService.getSlotUnlockCost(slot: number): number?
	local s = math.floor(slot)
	if MuseumService.isGrandSlot(s) then
		return GameConfig.GRAND_SLOT_UNLOCK_COSTS and GameConfig.GRAND_SLOT_UNLOCK_COSTS[s] or GameConfig.SLOT_UNLOCK_COSTS[s]
	end
	return GameConfig.SLOT_UNLOCK_COSTS[s]
end

local function findIndexByUid(finds: { DataService.FindInstance }, uid: string): number?
	for i, f in ipairs(finds) do
		if f.uid == uid then
			return i
		end
	end
	return nil
end

function MuseumService.getPlacedSet(profile: DataService.PlayerProfile): { [string]: string }
	local uidToSlot: { [string]: string } = {}
	for slotKey, uid in pairs(profile.placed) do
		uidToSlot[uid] = slotKey
	end
	return uidToSlot
end

function MuseumService.getPlacedItems(profile: DataService.PlayerProfile): { { findId: string, mutationId: string, sizeId: string? } }
	local byUid: { [string]: DataService.FindInstance } = {}
	for _, f in ipairs(profile.finds) do
		byUid[f.uid] = f
	end
	local list = {}
	for _, uid in pairs(profile.placed) do
		local item = byUid[uid]
		if item then
			table.insert(list, { findId = item.findId, mutationId = item.mutationId, sizeId = item.sizeId or "Normal" })
		end
	end
	return list
end

function MuseumService.getSetBonus(profile: DataService.PlayerProfile): DrillMath.MuseumSetBonus
	return DrillMath.computeMuseumSetBonus(MuseumService.getPlacedItems(profile))
end

function MuseumService.getCashPerSec(profile: DataService.PlayerProfile): number
	local placed = MuseumService.getPlacedItems(profile)
	local base = DrillMath.computeTotalCashPerSec(placed, profile.rebirths)
	local setBonus = DrillMath.computeMuseumSetBonus(placed)
	return math.floor(base * setBonus.cashMult + 0.5)
end

function MuseumService.pruneHotbar(profile: DataService.PlayerProfile)
	if type(profile.hotbar) ~= "table" then
		profile.hotbar = {}
	end
	local validUids: { [string]: boolean } = {}
	for _, f in ipairs(profile.finds) do
		validUids[f.uid] = true
	end
	local placedSet = MuseumService.getPlacedSet(profile)
	local hotbarUids: { [string]: boolean } = {}
	local clean: { [string]: string } = {}
	for slot = 1, GameConfig.HOTBAR_SLOTS do
		local k = tostring(slot)
		local uid = profile.hotbar[k]
		if type(uid) == "string" and validUids[uid] and not placedSet[uid] and not hotbarUids[uid] then
			clean[k] = uid
			hotbarUids[uid] = true
		end
	end
	profile.hotbar = clean
	if type(profile.heldUid) ~= "string" or not hotbarUids[profile.heldUid] then
		profile.heldUid = nil
	end
end

function MuseumService.placeFind(profile: DataService.PlayerProfile, findUid: string, slotIndex: number): (boolean, string)
	local slot = math.floor(slotIndex)
	if slot < 1 or slot > GameConfig.MAX_PEDESTAL_SLOTS then
		return false, "Invalid stand slot."
	end
	if not MuseumService.isSlotUnlocked(profile, slot) then
		return false, if MuseumService.isGrandSlot(slot) then "Grand Platform is locked." else "Stand is locked."
	end
	local idx = findIndexByUid(profile.finds, findUid)
	if not idx then
		return false, "Item not found in Bag."
	end

	local item = profile.finds[idx]
	local isGrandItem = MuseumService.isGrandSize(item.sizeId)
	local isGrandTarget = MuseumService.isGrandSlot(slot)
	if isGrandTarget and not isGrandItem then
		return false, "Grand Platforms (#9–#12) are for Big, Huge & Colossal finds only!"
	end
	if not isGrandTarget and isGrandItem then
		return false, "Too big for a standard stand! Place on a back Grand Platform (#9–#12)."
	end

	-- Remove from any previous slot if already placed elsewhere
	for k, existingUid in pairs(profile.placed) do
		if existingUid == findUid then
			profile.placed[k] = nil
		end
	end

	profile.placed[tostring(slot)] = findUid
	MuseumService.pruneHotbar(profile)
	return true, if isGrandTarget then ("Equipped on Grand Platform #" .. slot .. "!") else ("Equipped on Stand #" .. slot .. "!")
end

function MuseumService.removeFind(profile: DataService.PlayerProfile, slotIndex: number): (boolean, string)
	local key = tostring(math.floor(slotIndex))
	if not profile.placed[key] then
		return false, "Stand is already empty."
	end
	profile.placed[key] = nil
	return true, "Unequipped back to Bag."
end

function MuseumService.removeAllFinds(profile: DataService.PlayerProfile): (boolean, string)
	local count = 0
	for _ in pairs(profile.placed) do
		count += 1
	end
	if count == 0 then
		return false, "No items on display."
	end
	profile.placed = {}
	return true, string.format("Unequipped %d %s!", count, if count == 1 then "item" else "items")
end

function MuseumService.placeBest(profile: DataService.PlayerProfile): (boolean, string)
	if #profile.finds == 0 then
		return false, "No items in Bag yet."
	end

	local stdFinds: { DataService.FindInstance } = {}
	local grandFinds: { DataService.FindInstance } = {}
	for _, f in ipairs(profile.finds) do
		if MuseumService.isGrandSize(f.sizeId) then
			table.insert(grandFinds, f)
		else
			table.insert(stdFinds, f)
		end
	end

	local function sortByCpsDesc(a: DataService.FindInstance, b: DataService.FindInstance): boolean
		local rateA = DrillMath.computeFindCashPerSec(a.findId, a.mutationId, profile.rebirths, a.sizeId)
		local rateB = DrillMath.computeFindCashPerSec(b.findId, b.mutationId, profile.rebirths, b.sizeId)
		if rateA ~= rateB then
			return rateA > rateB
		end
		return a.foundAt < b.foundAt
	end
	table.sort(stdFinds, sortByCpsDesc)
	table.sort(grandFinds, sortByCpsDesc)

	profile.placed = {}
	local maxStd = math.min(profile.unlockedSlots, GameConfig.STANDARD_MAX_SLOTS or 8)
	local stdCount = math.min(maxStd, #stdFinds)
	for slot = 1, stdCount do
		profile.placed[tostring(slot)] = stdFinds[slot].uid
	end

	local grandStart = GameConfig.GRAND_SLOT_START or 9
	local unlockedGrand = profile.unlockedGrandSlots or (GameConfig.DEFAULT_UNLOCKED_GRAND_SLOTS or 1)
	local grandCount = math.min(unlockedGrand, #grandFinds)
	for i = 1, grandCount do
		local slot = grandStart + i - 1
		profile.placed[tostring(slot)] = grandFinds[i].uid
	end

	MuseumService.pruneHotbar(profile)
	if stdCount > 0 and grandCount > 0 then
		return true, string.format("Equipped top %d standard & %d Grand finds!", stdCount, grandCount)
	elseif grandCount > 0 then
		return true, string.format("Equipped top %d Grand finds on back platforms!", grandCount)
	end
	return true, string.format("Equipped your top %d items!", stdCount)
end

function MuseumService.sellFind(profile: DataService.PlayerProfile, findUid: string, cashMultiplier: number?): (boolean, string)
	local placedSet = MuseumService.getPlacedSet(profile)
	if placedSet[findUid] then
		return false, "Unequip from Stand before selling."
	end
	local idx = findIndexByUid(profile.finds, findUid)
	if not idx then
		return false, "Item not found."
	end
	local item = profile.finds[idx]
	local value = math.floor(DrillMath.computeFindSellValue(item.findId, item.mutationId, item.sizeId) * (cashMultiplier or 1) + 0.5)
	table.remove(profile.finds, idx)
	profile.cash += value
	MuseumService.pruneHotbar(profile)
	return true, string.format("Sold for $%s!", DrillMath.formatNumber(value))
end

function MuseumService.sellDuplicates(profile: DataService.PlayerProfile, cashMultiplier: number?): (boolean, string)
	local placedSet = MuseumService.getPlacedSet(profile)
	local seenNormalSpecies: { [string]: boolean } = {}

	-- Sort descending by value so we always keep the strongest Standard copy of every species,
	-- while protecting all placed items and all mutated items for Fusion.
	local ordered = table.clone(profile.finds)
	table.sort(ordered, function(a, b)
		local valA = DrillMath.computeFindCashPerSec(a.findId, a.mutationId, profile.rebirths, a.sizeId)
		local valB = DrillMath.computeFindCashPerSec(b.findId, b.mutationId, profile.rebirths, b.sizeId)
		return valA > valB
	end)

	local keepUids: { [string]: boolean } = {}
	for _, item in ipairs(ordered) do
		local isNormal = (item.mutationId == nil or item.mutationId == "Normal")
		if placedSet[item.uid] then
			keepUids[item.uid] = true
			if isNormal then
				seenNormalSpecies[item.findId] = true
			end
		elseif not isNormal then
			keepUids[item.uid] = true
		elseif not seenNormalSpecies[item.findId] then
			keepUids[item.uid] = true
			seenNormalSpecies[item.findId] = true
		end
	end

	local remaining: { DataService.FindInstance } = {}
	local soldCount = 0
	local totalEarned = 0

	for _, item in ipairs(profile.finds) do
		if keepUids[item.uid] then
			table.insert(remaining, item)
		else
			soldCount += 1
			totalEarned += DrillMath.computeFindSellValue(item.findId, item.mutationId, item.sizeId)
		end
	end

	if soldCount == 0 then
		return false, "No extra Standard duplicates to sell (mutated finds are kept for Fusion)."
	end

	profile.finds = remaining
	totalEarned = math.floor(totalEarned * (cashMultiplier or 1) + 0.5)
	profile.cash += totalEarned
	MuseumService.pruneHotbar(profile)
	return true, string.format("Sold %d Standard duplicates for $%s!", soldCount, DrillMath.formatNumber(totalEarned))
end

function MuseumService.addToHotbar(profile: DataService.PlayerProfile, findUid: string, slotIndex: number?): (boolean, string, number?)
	MuseumService.pruneHotbar(profile)
	local idx = findIndexByUid(profile.finds, findUid)
	if not idx then
		return false, "Item not found in Bag.", nil
	end
	local placedSet = MuseumService.getPlacedSet(profile)
	if placedSet[findUid] then
		return false, "Unequip from Stand first.", nil
	end

	local existingSlot: number? = nil
	for slot = 1, GameConfig.HOTBAR_SLOTS do
		if profile.hotbar[tostring(slot)] == findUid then
			existingSlot = slot
			break
		end
	end

	if existingSlot then
		if slotIndex == nil or math.floor(slotIndex) == existingSlot then
			return true, "Already in Hand #" .. existingSlot .. "!", existingSlot
		end
		local dest = math.clamp(math.floor(slotIndex), 1, GameConfig.HOTBAR_SLOTS)
		local displacedUid = profile.hotbar[tostring(dest)]
		profile.hotbar[tostring(dest)] = findUid
		if displacedUid then
			profile.hotbar[tostring(existingSlot)] = displacedUid
		else
			profile.hotbar[tostring(existingSlot)] = nil
		end
		return true, "Moved to Hand #" .. dest .. "!", dest
	end

	local targetSlot: number? = nil
	if slotIndex ~= nil then
		targetSlot = math.clamp(math.floor(slotIndex), 1, GameConfig.HOTBAR_SLOTS)
	else
		for slot = 1, GameConfig.HOTBAR_SLOTS do
			if not profile.hotbar[tostring(slot)] then
				targetSlot = slot
				break
			end
		end
	end

	if not targetSlot then
		return false, string.format("Hand slots full (%d/%d)! Put an item away first.", GameConfig.HOTBAR_SLOTS, GameConfig.HOTBAR_SLOTS), nil
	end

	local replacedUid = profile.hotbar[tostring(targetSlot)]
	if replacedUid and profile.heldUid == replacedUid then
		profile.heldUid = nil
	end
	profile.hotbar[tostring(targetSlot)] = findUid
	return true, "Added to Hand #" .. targetSlot .. "!", targetSlot
end

function MuseumService.removeFromHotbar(profile: DataService.PlayerProfile, findUid: string?, slotIndex: number?): (boolean, string)
	MuseumService.pruneHotbar(profile)
	local removedUid: string? = nil
	if slotIndex ~= nil then
		local k = tostring(math.clamp(math.floor(slotIndex), 1, GameConfig.HOTBAR_SLOTS))
		if profile.hotbar[k] then
			removedUid = profile.hotbar[k]
			profile.hotbar[k] = nil
		end
	elseif findUid ~= nil then
		for slot = 1, GameConfig.HOTBAR_SLOTS do
			local k = tostring(slot)
			if profile.hotbar[k] == findUid then
				removedUid = findUid
				profile.hotbar[k] = nil
				break
			end
		end
	end

	if not removedUid then
		return false, "Hand slot is already empty."
	end
	if profile.heldUid == removedUid then
		profile.heldUid = nil
	end
	return true, "Put back in Bag!"
end

function MuseumService.setHeldFind(profile: DataService.PlayerProfile, findUid: string?): (boolean, string)
	MuseumService.pruneHotbar(profile)
	if findUid == nil or findUid == "" or findUid == profile.heldUid then
		profile.heldUid = nil
		return true, "Put item away."
	end

	local inHotbar = false
	for slot = 1, GameConfig.HOTBAR_SLOTS do
		if profile.hotbar[tostring(slot)] == findUid then
			inHotbar = true
			break
		end
	end
	if not inHotbar then
		return false, "Tap Hold on an item first."
	end

	profile.heldUid = findUid
	return true, "Holding item!"
end

function MuseumService.unlockNextSlot(profile: DataService.PlayerProfile, trackOrSlot: (string | number)?): (boolean, string)
	local isGrand = (trackOrSlot == "Grand")
		or (type(trackOrSlot) == "number" and MuseumService.isGrandSlot(trackOrSlot))

	if isGrand then
		local maxGrand = (GameConfig.GRAND_SLOT_END or GameConfig.MAX_PEDESTAL_SLOTS) - (GameConfig.STANDARD_MAX_SLOTS or 8)
		local curGrand = profile.unlockedGrandSlots or (GameConfig.DEFAULT_UNLOCKED_GRAND_SLOTS or 1)
		local nextGrandIdx = curGrand + 1
		if nextGrandIdx > maxGrand then
			return false, "All 4 Grand Platforms are unlocked!"
		end
		local nextSlot = (GameConfig.STANDARD_MAX_SLOTS or 8) + nextGrandIdx
		local cost = MuseumService.getSlotUnlockCost(nextSlot)
		if not cost then
			return false, "Invalid Grand Platform."
		end
		if profile.cash < cost then
			return false, string.format("Need $%s to unlock Grand Platform #%d.", DrillMath.formatNumber(cost), nextSlot)
		end
		profile.cash -= cost
		profile.unlockedGrandSlots = nextGrandIdx
		return true, string.format("Unlocked Grand Platform #%d!", nextSlot)
	end

	local maxStd = GameConfig.STANDARD_MAX_SLOTS or 8
	local nextSlot = profile.unlockedSlots + 1
	if nextSlot > maxStd then
		return false, "All 8 standard stands are unlocked!"
	end
	local cost = MuseumService.getSlotUnlockCost(nextSlot)
	if not cost then
		return false, "Invalid slot."
	end
	if profile.cash < cost then
		return false, string.format("Need $%s to unlock Stand #%d.", DrillMath.formatNumber(cost), nextSlot)
	end
	profile.cash -= cost
	profile.unlockedSlots = nextSlot
	return true, string.format("Unlocked Stand #%d!", nextSlot)
end

function MuseumService.claimVault(profile: DataService.PlayerProfile): (boolean, number)
	local amount = math.floor(profile.vaultCash)
	if amount <= 0 then
		return false, 0
	end
	profile.vaultCash -= amount
	profile.cash += amount
	return true, amount
end

function MuseumService.getVaultCapacity(profile: DataService.PlayerProfile): number
	return DrillMath.computeVaultCapacity(MuseumService.getCashPerSec(profile))
end

function MuseumService.accrueVaultCash(profile: DataService.PlayerProfile, stepSeconds: number): number
	local cps = MuseumService.getCashPerSec(profile)
	if cps <= 0 or stepSeconds <= 0 then
		return 0
	end
	local cap = MuseumService.getVaultCapacity(profile)
	if profile.vaultCash >= cap then
		return 0
	end
	local nextVal = math.min(cap, profile.vaultCash + cps * stepSeconds)
	local added = math.max(0, nextVal - profile.vaultCash)
	profile.vaultCash = nextVal
	return added
end

function MuseumService.buyNextRig(profile: DataService.PlayerProfile): (boolean, string)
	local nextTier = profile.rigTier + 1
	local rigDef = GameConfig.RigsByTier[nextTier]
	if not rigDef then
		return false, "Quarry Boulder is already Max Tier!"
	end
	local minPower = rigDef.minPower or 0
	if profile.power < minPower then
		return false, string.format(
			"Train to %s Power first to unlock %s! (You have %s)",
			DrillMath.formatNumber(minPower),
			rigDef.name,
			DrillMath.formatNumber(profile.power)
		)
	end
	if profile.cash < rigDef.cost then
		return false, string.format("Need $%s for %s.", DrillMath.formatNumber(rigDef.cost), rigDef.name)
	end
	profile.cash -= rigDef.cost
	profile.rigTier = nextTier
	profile.equippedRigTier = nextTier
	return true, "Upgraded Quarry to " .. rigDef.name .. "!"
end

function MuseumService.equipRig(profile: DataService.PlayerProfile, tier: number): (boolean, string)
	if type(tier) ~= "number" then
		return false, "Invalid boulder tier."
	end
	local targetTier = math.floor(tier)
	local rigDef = GameConfig.RigsByTier[targetTier]
	if not rigDef then
		return false, "Invalid boulder tier."
	end
	if targetTier < 1 or targetTier > profile.rigTier then
		return false, "Unlock " .. rigDef.name .. " first!"
	end
	local currentEquipped = profile.equippedRigTier or profile.rigTier
	if currentEquipped == targetTier then
		return false, rigDef.name .. " is already equipped."
	end
	profile.equippedRigTier = targetTier
	return true, "Equipped " .. rigDef.name .. "!"
end

function MuseumService.transferFind(
	fromProfile: DataService.PlayerProfile,
	toProfile: DataService.PlayerProfile,
	findUid: string
): (boolean, string, DataService.FindInstance?, number?)
	local placedSet = MuseumService.getPlacedSet(fromProfile)
	if placedSet[findUid] then
		return false, "Cannot gift a find currently placed in Museum.", nil, nil
	end
	if #toProfile.finds >= GameConfig.MAX_INVENTORY_FINDS then
		return false, "Recipient's Museum bag is full!", nil, nil
	end
	local idx = findIndexByUid(fromProfile.finds, findUid)
	if not idx then
		return false, "Find is no longer in sender's bag.", nil, nil
	end
	local item = table.remove(fromProfile.finds, idx) :: DataService.FindInstance
	MuseumService.pruneHotbar(fromProfile)
	table.insert(toProfile.finds, item)
	toProfile.discovered[item.findId] = true
	local addedOk, _, assignedSlot = MuseumService.addToHotbar(toProfile, item.uid)
	local hotbarSlot: number? = if addedOk then assignedSlot else nil
	if hotbarSlot ~= nil and (type(toProfile.heldUid) ~= "string" or toProfile.heldUid == "") then
		MuseumService.setHeldFind(toProfile, item.uid)
	end
	return true, "Gift transferred!", item, hotbarSlot
end

function MuseumService.fuseFinds(
	profile: DataService.PlayerProfile,
	findUids: { string },
	rng: DrillMath.RngFn?
): (boolean, string, FusionResult?)
	if type(findUids) ~= "table" then
		return false, "Invalid fusion input.", nil
	end
	local copyCount = #findUids
	if copyCount < GameConfig.FUSION.minCopies or copyCount > GameConfig.FUSION.maxCopies then
		return false, string.format("Select %d to %d copies to fuse.", GameConfig.FUSION.minCopies, GameConfig.FUSION.maxCopies), nil
	end

	local byUid: { [string]: DataService.FindInstance } = {}
	for _, f in ipairs(profile.finds) do
		byUid[f.uid] = f
	end
	local placedSet = MuseumService.getPlacedSet(profile)

	local seenUids: { [string]: boolean } = {}
	local selectedItems: { DataService.FindInstance } = {}
	local findId: string? = nil
	local sourceMutationId: string? = nil

	for _, uid in ipairs(findUids) do
		if type(uid) ~= "string" or seenUids[uid] then
			return false, "Duplicate or invalid find selection.", nil
		end
		seenUids[uid] = true
		local item = byUid[uid]
		if not item then
			return false, "One or more selected finds are no longer in your bag.", nil
		end
		if placedSet[uid] then
			return false, "Remove placed finds from pedestals before fusing.", nil
		end
		if findId == nil then
			findId = item.findId
			sourceMutationId = item.mutationId or "Normal"
		else
			if item.findId ~= findId then
				return false, "All fused copies must be the exact same species.", nil
			end
			if (item.mutationId or "Normal") ~= sourceMutationId then
				return false, "All fused copies must share the exact same mutation tier.", nil
			end
		end
		table.insert(selectedItems, item)
	end

	if not findId or not sourceMutationId then
		return false, "No valid finds selected.", nil
	end

	local targetMutId = DrillMath.getNextFusionMutation(sourceMutationId)
	if not targetMutId then
		return false, "This find is already at max mutation (Prismatic)!", nil
	end

	local cost = DrillMath.computeFusionCost(findId, sourceMutationId)
	if not cost then
		return false, "Unable to compute fusion cost.", nil
	end
	if profile.cash < cost then
		return false, string.format("Need $%s Cash to fuse!", DrillMath.formatNumber(cost)), nil
	end

	local inputSizes: { string? } = {}
	for _, item in ipairs(selectedItems) do
		table.insert(inputSizes, item.sizeId or "Normal")
	end

	profile.cash -= cost

	local remaining: { DataService.FindInstance } = {}
	for _, item in ipairs(profile.finds) do
		if not seenUids[item.uid] then
			table.insert(remaining, item)
		end
	end
	profile.finds = remaining
	MuseumService.pruneHotbar(profile)

	local chance = DrillMath.getFusionChance(copyCount)
	local rand = rng or math.random
	local succeeded = (chance >= 1.0) or (rand() < chance)

	local findDef = GameConfig.FindsById[findId]
	local findName = if findDef then findDef.name else findId
	local targetMutDef = GameConfig.MUTATIONS[targetMutId]
	local targetMutName = if targetMutDef then targetMutDef.name else targetMutId

	if succeeded then
		local newSizeDef, newWeightKg = DrillMath.rollFusionSize(inputSizes, rand)
		local newFind: DataService.FindInstance = {
			uid = DataService.newUid(),
			findId = findId,
			mutationId = targetMutId,
			sizeId = newSizeDef.id,
			weightKg = newWeightKg,
			foundAt = os.time(),
		}
		table.insert(profile.finds, newFind)
		profile.discovered[findId] = true
		DataService.recordMutationDiscovery(profile, findId, targetMutId)
		local cps = DrillMath.computeFindCashPerSec(findId, targetMutId, profile.rebirths, newSizeDef.id)
		local sellVal = DrillMath.computeFindSellValue(findId, targetMutId, newSizeDef.id)
		return true,
			string.format("Fusion Success! Forged [%s] %s!", targetMutName, findName),
			{
				succeeded = true,
				chance = chance,
				cost = cost,
				copiesUsed = copyCount,
				findId = findId,
				sourceMutationId = sourceMutationId,
				targetMutationId = targetMutId,
				find = newFind,
				cashPerSec = cps,
				sellValue = sellVal,
			}
	else
		return true,
			string.format("Fusion Failed! (%d%% chance) — %d copies shattered.", math.floor(chance * 100 + 0.5), copyCount),
			{
				succeeded = false,
				chance = chance,
				cost = cost,
				copiesUsed = copyCount,
				findId = findId,
				sourceMutationId = sourceMutationId,
				targetMutationId = targetMutId,
			}
	end
end

return MuseumService

