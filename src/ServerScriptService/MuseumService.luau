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

function MuseumService.getPlacedItems(profile: DataService.PlayerProfile): { { findId: string, mutationId: string } }
	local byUid: { [string]: DataService.FindInstance } = {}
	for _, f in ipairs(profile.finds) do
		byUid[f.uid] = f
	end
	local list = {}
	for _, uid in pairs(profile.placed) do
		local item = byUid[uid]
		if item then
			table.insert(list, { findId = item.findId, mutationId = item.mutationId })
		end
	end
	return list
end

function MuseumService.getCashPerSec(profile: DataService.PlayerProfile): number
	return DrillMath.computeTotalCashPerSec(MuseumService.getPlacedItems(profile), profile.rebirths)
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
		local rateA = DrillMath.computeFindCashPerSec(a.findId, a.mutationId, profile.rebirths)
		local rateB = DrillMath.computeFindCashPerSec(b.findId, b.mutationId, profile.rebirths)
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
	return true, string.format("Placed your top %d finds!", count)
end

function MuseumService.sellFind(profile: DataService.PlayerProfile, findUid: string): (boolean, string)
	local placedSet = MuseumService.getPlacedSet(profile)
	if placedSet[findUid] then
		return false, "Remove from pedestal before selling."
	end
	local idx = findIndexByUid(profile.finds, findUid)
	if not idx then
		return false, "Find not found."
	end
	local item = profile.finds[idx]
	local value = DrillMath.computeFindSellValue(item.findId, item.mutationId)
	table.remove(profile.finds, idx)
	profile.cash += value
	return true, string.format("Sold for $%s!", DrillMath.formatNumber(value))
end

function MuseumService.sellDuplicates(profile: DataService.PlayerProfile): (boolean, string)
	local placedSet = MuseumService.getPlacedSet(profile)
	local seenSpecies: { [string]: boolean } = {}

	-- Sort descending by value so we always keep the strongest copy of every species
	local ordered = table.clone(profile.finds)
	table.sort(ordered, function(a, b)
		local valA = DrillMath.computeFindCashPerSec(a.findId, a.mutationId, profile.rebirths)
		local valB = DrillMath.computeFindCashPerSec(b.findId, b.mutationId, profile.rebirths)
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
			totalEarned += DrillMath.computeFindSellValue(item.findId, item.mutationId)
		end
	end

	if soldCount == 0 then
		return false, "No unplaced duplicates to sell."
	end

	profile.finds = remaining
	profile.cash += totalEarned
	return true, string.format("Sold %d duplicates for $%s!", soldCount, DrillMath.formatNumber(totalEarned))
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
	if profile.cash < rigDef.cost then
		return false, string.format("Need $%s for %s.", DrillMath.formatNumber(rigDef.cost), rigDef.name)
	end
	profile.cash -= rigDef.cost
	profile.rigTier = nextTier
	return true, "Upgraded Quarry to " .. rigDef.name .. "!"
end

return MuseumService
