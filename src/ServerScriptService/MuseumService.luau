--!strict
-- Authoritative Museum, Pedestal, Vault, and Quarry Upgrade operations on a PlayerProfile.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local DataService = require(script.Parent.DataService)

local MuseumService = {}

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
	if slot < 1 or slot > profile.unlockedSlots then
		return false, "Pedestal slot is locked."
	end
	local idx = findIndexByUid(profile.finds, findUid)
	if not idx then
		return false, "Find not found in inventory."
	end

	-- Remove from any previous slot if already placed elsewhere
	for k, existingUid in pairs(profile.placed) do
		if existingUid == findUid then
			profile.placed[k] = nil
		end
	end

	profile.placed[tostring(slot)] = findUid
	MuseumService.pruneHotbar(profile)
	return true, "Placed on Pedestal #" .. slot .. "!"
end

function MuseumService.removeFind(profile: DataService.PlayerProfile, slotIndex: number): (boolean, string)
	local key = tostring(math.floor(slotIndex))
	if not profile.placed[key] then
		return false, "Slot is already empty."
	end
	profile.placed[key] = nil
	return true, "Returned find to inventory."
end

function MuseumService.placeBest(profile: DataService.PlayerProfile): (boolean, string)
	if #profile.finds == 0 then
		return false, "No finds in inventory yet."
	end

	local ranked = table.clone(profile.finds)
	table.sort(ranked, function(a, b)
		local rateA = DrillMath.computeFindCashPerSec(a.findId, a.mutationId, profile.rebirths, a.sizeId)
		local rateB = DrillMath.computeFindCashPerSec(b.findId, b.mutationId, profile.rebirths, b.sizeId)
		if rateA ~= rateB then
			return rateA > rateB
		end
		return a.foundAt < b.foundAt
	end)

	profile.placed = {}
	local count = math.min(profile.unlockedSlots, #ranked)
	for slot = 1, count do
		profile.placed[tostring(slot)] = ranked[slot].uid
	end
	MuseumService.pruneHotbar(profile)
	return true, string.format("Placed your top %d finds!", count)
end

function MuseumService.sellFind(profile: DataService.PlayerProfile, findUid: string, cashMultiplier: number?): (boolean, string)
	local placedSet = MuseumService.getPlacedSet(profile)
	if placedSet[findUid] then
		return false, "Remove from pedestal before selling."
	end
	local idx = findIndexByUid(profile.finds, findUid)
	if not idx then
		return false, "Find not found."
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
	local seenSpecies: { [string]: boolean } = {}

	-- Sort descending by value so we always keep the strongest copy of every species
	local ordered = table.clone(profile.finds)
	table.sort(ordered, function(a, b)
		local valA = DrillMath.computeFindCashPerSec(a.findId, a.mutationId, profile.rebirths, a.sizeId)
		local valB = DrillMath.computeFindCashPerSec(b.findId, b.mutationId, profile.rebirths, b.sizeId)
		return valA > valB
	end)

	local keepUids: { [string]: boolean } = {}
	for _, item in ipairs(ordered) do
		if placedSet[item.uid] then
			keepUids[item.uid] = true
			seenSpecies[item.findId] = true
		elseif not seenSpecies[item.findId] then
			keepUids[item.uid] = true
			seenSpecies[item.findId] = true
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
		return false, "No unplaced duplicates to sell."
	end

	profile.finds = remaining
	totalEarned = math.floor(totalEarned * (cashMultiplier or 1) + 0.5)
	profile.cash += totalEarned
	MuseumService.pruneHotbar(profile)
	return true, string.format("Sold %d duplicates for $%s!", soldCount, DrillMath.formatNumber(totalEarned))
end

function MuseumService.addToHotbar(profile: DataService.PlayerProfile, findUid: string, slotIndex: number?): (boolean, string, number?)
	MuseumService.pruneHotbar(profile)
	local idx = findIndexByUid(profile.finds, findUid)
	if not idx then
		return false, "Find not found in bag.", nil
	end
	local placedSet = MuseumService.getPlacedSet(profile)
	if placedSet[findUid] then
		return false, "Remove from pedestal first.", nil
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
			return true, "Already in Hotbar #" .. existingSlot .. "!", existingSlot
		end
		local dest = math.clamp(math.floor(slotIndex), 1, GameConfig.HOTBAR_SLOTS)
		local displacedUid = profile.hotbar[tostring(dest)]
		profile.hotbar[tostring(dest)] = findUid
		if displacedUid then
			profile.hotbar[tostring(existingSlot)] = displacedUid
		else
			profile.hotbar[tostring(existingSlot)] = nil
		end
		return true, "Moved to Hotbar #" .. dest .. "!", dest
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
		return false, string.format("Hotbar full (%d/%d)! Put an item in your Bag first.", GameConfig.HOTBAR_SLOTS, GameConfig.HOTBAR_SLOTS), nil
	end

	local replacedUid = profile.hotbar[tostring(targetSlot)]
	if replacedUid and profile.heldUid == replacedUid then
		profile.heldUid = nil
	end
	profile.hotbar[tostring(targetSlot)] = findUid
	return true, "Added to Hotbar #" .. targetSlot .. "!", targetSlot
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
		return false, "Hotbar slot is already empty."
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
		return true, "Stowed item."
	end

	local inHotbar = false
	for slot = 1, GameConfig.HOTBAR_SLOTS do
		if profile.hotbar[tostring(slot)] == findUid then
			inHotbar = true
			break
		end
	end
	if not inHotbar then
		return false, "Move item to Hotbar first."
	end

	profile.heldUid = findUid
	return true, "Holding item!"
end

function MuseumService.unlockNextSlot(profile: DataService.PlayerProfile): (boolean, string)
	local nextSlot = profile.unlockedSlots + 1
	if nextSlot > GameConfig.MAX_PEDESTAL_SLOTS then
		return false, "All 12 pedestal slots are unlocked!"
	end
	local cost = GameConfig.SLOT_UNLOCK_COSTS[nextSlot]
	if not cost then
		return false, "Invalid slot."
	end
	if profile.cash < cost then
		return false, string.format("Need $%s to unlock Slot #%d.", DrillMath.formatNumber(cost), nextSlot)
	end
	profile.cash -= cost
	profile.unlockedSlots = nextSlot
	return true, string.format("Unlocked Pedestal Slot #%d!", nextSlot)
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
): (boolean, string, DataService.FindInstance?)
	local placedSet = MuseumService.getPlacedSet(fromProfile)
	if placedSet[findUid] then
		return false, "Cannot gift a find currently placed in Museum.", nil
	end
	if #toProfile.finds >= GameConfig.MAX_INVENTORY_FINDS then
		return false, "Recipient's Museum bag is full!", nil
	end
	local idx = findIndexByUid(fromProfile.finds, findUid)
	if not idx then
		return false, "Find is no longer in sender's bag.", nil
	end
	local item = table.remove(fromProfile.finds, idx) :: DataService.FindInstance
	MuseumService.pruneHotbar(fromProfile)
	table.insert(toProfile.finds, item)
	toProfile.discovered[item.findId] = true
	return true, "Gift transferred!", item
end

return MuseumService
