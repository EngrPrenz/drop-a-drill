--!strict
-- Session-safe player profile persistence with graceful in-memory fallback for unpublished places.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

export type FindInstance = {
	uid: string,
	findId: string,
	mutationId: string,
	sizeId: string?,
	weightKg: number?,
	foundAt: number,
}

export type PlayerProfile = {
	cash: number,
	power: number,
	rigTier: number,
	equippedRigTier: number,
	bits: { [string]: number },
	equippedBitId: string,
	autoEquipBestBit: boolean,
	finds: { FindInstance },
	placed: { [string]: string },
	hotbar: { [string]: string },
	heldUid: string?,
	unlockedSlots: number,
	unlockedGrandSlots: number,
	discovered: { [string]: boolean },
	discoveredMutations: { [string]: { [string]: boolean } },
	claimedDepthMilestones: { [string]: boolean },
	claimedIndexRewards: { [string]: boolean },
	redeemedCodes: { [string]: boolean },
	rebirths: number,
	bestDepth: number,
	vaultCash: number,
	lastLogoutUtc: number,
	autoDrill: boolean,
	passes: {
		DoublePower: boolean,
		DoubleLuck: boolean,
		AutoDrill: boolean,
	},
}

local DataService = {}

local STORE_NAME = "DropADrill_Profiles_v1"
local profiles: { [number]: PlayerProfile } = {}
local memoryFallbackStore: { [string]: PlayerProfile } = {}
local loadFailed: { [number]: boolean } = {}
local savingUsers: { [number]: boolean } = {}
local activeSaves = 0
local apiAccessBlockedWarned = false

local dataStore: GlobalDataStore? = nil
local storeAvailable = false

local function isStudioApiBlockedError(err: any): boolean
	local s = tostring(err)
	return string.find(s, "StudioAccessToApisNotAllowed", 1, true) ~= nil
		or string.find(s, "Studio access to APIs is not allowed", 1, true) ~= nil
end

do
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok and store then
		dataStore = store
		storeAvailable = true
	end
end

local function deepCopy<T>(tbl: T): T
	if type(tbl) ~= "table" then
		return tbl
	end
	local copy = {} :: any
	for k, v in pairs(tbl :: any) do
		copy[k] = deepCopy(v)
	end
	return copy :: T
end

function DataService.createDefaultProfile(): PlayerProfile
	return {
		cash = 0,
		power = 0,
		rigTier = 1,
		equippedRigTier = 1,
		bits = { rust_auger = 999 },
		equippedBitId = "rust_auger",
		autoEquipBestBit = true,
		finds = {},
		placed = {},
		hotbar = {},
		heldUid = nil,
		unlockedSlots = GameConfig.DEFAULT_UNLOCKED_SLOTS,
		unlockedGrandSlots = GameConfig.DEFAULT_UNLOCKED_GRAND_SLOTS,
		discovered = {},
		discoveredMutations = {},
		claimedDepthMilestones = {},
		claimedIndexRewards = {},
		redeemedCodes = {},
		rebirths = 0,
		bestDepth = 0,
		vaultCash = 0,
		lastLogoutUtc = os.time(),
		autoDrill = false,
		passes = {
			DoublePower = false,
			DoubleLuck = false,
			AutoDrill = false,
		},
	}
end

function DataService.recordMutationDiscovery(profile: PlayerProfile, findId: string, mutationId: string?)
	if type(findId) ~= "string" or findId == "" then
		return
	end
	if type(profile.discovered) ~= "table" then
		profile.discovered = {}
	end
	profile.discovered[findId] = true
	if type(profile.discoveredMutations) ~= "table" then
		profile.discoveredMutations = {}
	end
	local entry = profile.discoveredMutations[findId]
	if type(entry) ~= "table" then
		entry = {}
		profile.discoveredMutations[findId] = entry
	end
	entry.Normal = true
	if type(mutationId) == "string" and GameConfig.MUTATIONS[mutationId] then
		entry[mutationId] = true
	end
end

function DataService.reconcile(raw: any): PlayerProfile
	local def = DataService.createDefaultProfile()
	if type(raw) ~= "table" then
		return def
	end
	local hadEquippedRig = (type(raw.equippedRigTier) == "number")
	local hadGrandField = (type(raw.unlockedGrandSlots) == "number")
	local legacyUnlocked = raw.unlockedSlots
	for k, v in pairs(def :: any) do
		if raw[k] == nil then
			raw[k] = deepCopy(v)
		elseif type(v) == "table" and type(raw[k]) == "table" and k == "passes" then
			for pk, pv in pairs(v) do
				if raw[k][pk] == nil then
					raw[k][pk] = pv
				end
			end
		end
	end
	raw.bits.rust_auger = 999
	if not GameConfig.BitsById[raw.equippedBitId] then
		raw.equippedBitId = "rust_auger"
	end
	local maxStandard = GameConfig.STANDARD_MAX_SLOTS or 8
	local maxGrandCount = (GameConfig.GRAND_SLOT_END or GameConfig.MAX_PEDESTAL_SLOTS) - maxStandard
	local defGrandCount = GameConfig.DEFAULT_UNLOCKED_GRAND_SLOTS or 1
	if not hadGrandField then
		if type(legacyUnlocked) == "number" and legacyUnlocked > maxStandard then
			raw.unlockedGrandSlots = math.clamp(math.floor(legacyUnlocked) - maxStandard, defGrandCount, maxGrandCount)
		else
			raw.unlockedGrandSlots = defGrandCount
		end
	else
		raw.unlockedGrandSlots = math.clamp(math.floor(raw.unlockedGrandSlots), defGrandCount, maxGrandCount)
	end
	raw.unlockedSlots = math.clamp(math.floor(raw.unlockedSlots or GameConfig.DEFAULT_UNLOCKED_SLOTS), GameConfig.DEFAULT_UNLOCKED_SLOTS, maxStandard)
	raw.rigTier = math.clamp(raw.rigTier or 1, 1, #GameConfig.RIG_TIERS)
	if not hadEquippedRig then
		raw.equippedRigTier = raw.rigTier
	else
		raw.equippedRigTier = math.clamp(math.floor(raw.equippedRigTier), 1, raw.rigTier)
	end

	if type(raw.claimedDepthMilestones) ~= "table" then
		raw.claimedDepthMilestones = {}
	end
	if type(raw.claimedIndexRewards) ~= "table" then
		raw.claimedIndexRewards = {}
	end
	if type(raw.redeemedCodes) ~= "table" then
		raw.redeemedCodes = {}
	end

	if type(raw.discovered) ~= "table" then
		raw.discovered = {}
	end
	local cleanDiscoveredMutations: { [string]: { [string]: boolean } } = {}
	if type(raw.discoveredMutations) == "table" then
		for findId, mutMap in pairs(raw.discoveredMutations) do
			if type(findId) == "string" and findId ~= "" and type(mutMap) == "table" then
				local cleanMap: { [string]: boolean } = {}
				for mutId, unlocked in pairs(mutMap) do
					if unlocked == true and type(mutId) == "string" and GameConfig.MUTATIONS[mutId] then
						cleanMap[mutId] = true
					end
				end
				if next(cleanMap) ~= nil then
					cleanMap.Normal = true
					cleanDiscoveredMutations[findId] = cleanMap
				end
			end
		end
	end
	raw.discoveredMutations = cleanDiscoveredMutations
	for findId, found in pairs(raw.discovered) do
		if found == true and type(findId) == "string" and findId ~= "" then
			DataService.recordMutationDiscovery(raw :: PlayerProfile, findId, "Normal")
		end
	end

	if type(raw.hotbar) ~= "table" then
		raw.hotbar = {}
	end
	local validUids: { [string]: boolean } = {}
	local findsByUid: { [string]: any } = {}
	if type(raw.finds) == "table" then
		for _, f in ipairs(raw.finds) do
			if type(f) == "table" and type(f.uid) == "string" then
				if type(f.sizeId) ~= "string" or not GameConfig.SizesById[f.sizeId] then
					f.sizeId = "Normal"
				end
				if type(f.findId) == "string" and f.findId ~= "" then
					DataService.recordMutationDiscovery(raw :: PlayerProfile, f.findId, if type(f.mutationId) == "string" then f.mutationId else "Normal")
				end
				validUids[f.uid] = true
				findsByUid[f.uid] = f
			end
		end
	end
	local grandStart = GameConfig.GRAND_SLOT_START or 9
	local grandMinOrder = GameConfig.GRAND_SIZE_MIN_ORDER or 3
	local placedUids: { [string]: boolean } = {}
	local cleanPlaced: { [string]: string } = {}
	if type(raw.placed) == "table" then
		for slotKey, uid in pairs(raw.placed) do
			local slotNum = tonumber(slotKey)
			if slotNum and type(uid) == "string" and findsByUid[uid] then
				local s = math.floor(slotNum)
				local isGrandSlot = s >= grandStart and s <= (GameConfig.GRAND_SLOT_END or GameConfig.MAX_PEDESTAL_SLOTS)
				local unlocked = if isGrandSlot
					then ((s - maxStandard) <= raw.unlockedGrandSlots)
					else (s >= 1 and s <= raw.unlockedSlots)
				local szDef = GameConfig.SizesById[findsByUid[uid].sizeId or "Normal"]
				local szOrder = if szDef then szDef.order else 2
				local isGrandItem = szOrder >= grandMinOrder
				if unlocked and (isGrandSlot == isGrandItem) and not placedUids[uid] then
					cleanPlaced[tostring(s)] = uid
					placedUids[uid] = true
				end
			end
		end
	end
	raw.placed = cleanPlaced
	local hotbarUids: { [string]: boolean } = {}
	local cleanHotbar: { [string]: string } = {}
	for slot = 1, GameConfig.HOTBAR_SLOTS do
		local k = tostring(slot)
		local uid = raw.hotbar[k]
		if type(uid) == "string" and validUids[uid] and not placedUids[uid] and not hotbarUids[uid] then
			cleanHotbar[k] = uid
			hotbarUids[uid] = true
		end
	end
	raw.hotbar = cleanHotbar
	if type(raw.heldUid) ~= "string" or not hotbarUids[raw.heldUid] then
		raw.heldUid = nil
	end

	return raw :: PlayerProfile
end

function DataService.newUid(): string
	return HttpService:GenerateGUID(false)
end

function DataService.loadProfile(player: Player): PlayerProfile
	local userId = player.UserId
	loadFailed[userId] = nil
	local key = "Player_" .. tostring(userId)
	local loaded: any = nil

	if storeAvailable and dataStore then
		local loadOk = false
		local lastErr: any = nil
		for attempt = 1, 3 do
			local ok, res = pcall(function()
				return (dataStore :: GlobalDataStore):GetAsync(key)
			end)
			if ok then
				loaded = res
				loadOk = true
				break
			elseif isStudioApiBlockedError(res) then
				storeAvailable = false
				if not apiAccessBlockedWarned then
					apiAccessBlockedWarned = true
					warn("[DataService] Studio DataStore API access is disabled. Enable Home -> Game Settings -> Security -> Enable Studio Access to API Services to persist saves in Studio.")
				end
				break
			else
				lastErr = res
				if attempt < 3 then
					task.wait(0.5 * attempt)
				end
			end
		end
		if not loadOk and storeAvailable then
			loadFailed[userId] = true
			warn(string.format("[DataService] Failed to load profile for %s (%d): %s. Cloud saves will be skipped for this session to protect existing data.", player.Name, userId, tostring(lastErr)))
		end
	end

	if loaded == nil and memoryFallbackStore[key] then
		loaded = deepCopy(memoryFallbackStore[key])
	end

	local profile = DataService.reconcile(loaded)
	profiles[userId] = profile
	return profile
end

function DataService.getProfile(player: Player): PlayerProfile?
	return profiles[player.UserId]
end

local function saveProfileByUserId(userId: number): boolean
	if savingUsers[userId] then
		local deadline = os.clock() + 15
		while savingUsers[userId] and os.clock() < deadline do
			task.wait(0.05)
		end
		if not profiles[userId] then
			return true
		end
	end

	local profile = profiles[userId]
	if not profile then
		return false
	end

	profile.lastLogoutUtc = os.time()
	local key = "Player_" .. tostring(userId)
	memoryFallbackStore[key] = deepCopy(profile)

	if loadFailed[userId] then
		warn(string.format("[DataService] Skipping DataStore SetAsync for userId %d because initial load failed.", userId))
		return false
	end

	if not (storeAvailable and dataStore) then
		return true
	end

	activeSaves += 1
	savingUsers[userId] = true
	local payload = deepCopy(profile)
	local saved = false
	local lastErr: any = nil

	for attempt = 1, 3 do
		local ok, err = pcall(function()
			(dataStore :: GlobalDataStore):SetAsync(key, payload)
		end)
		if ok then
			saved = true
			break
		elseif isStudioApiBlockedError(err) then
			storeAvailable = false
			if not apiAccessBlockedWarned then
				apiAccessBlockedWarned = true
				warn("[DataService] Studio DataStore API access is disabled. Enable Home -> Game Settings -> Security -> Enable Studio Access to API Services to persist saves in Studio.")
			end
			saved = true
			break
		else
			lastErr = err
			if attempt < 3 then
				task.wait(0.5 * attempt)
			end
		end
	end

	savingUsers[userId] = nil
	activeSaves -= 1

	if not saved then
		warn(string.format("[DataService] Failed to save profile for userId %d: %s", userId, tostring(lastErr)))
	end

	return saved
end

function DataService.saveProfile(player: Player): boolean
	return saveProfileByUserId(player.UserId)
end

function DataService.releaseProfile(player: Player)
	saveProfileByUserId(player.UserId)
	profiles[player.UserId] = nil
	loadFailed[player.UserId] = nil
end

function DataService.saveAll()
	local userIds: { number } = {}
	for uid, _ in pairs(profiles) do
		table.insert(userIds, uid)
	end
	local pending = #userIds
	for _, uid in ipairs(userIds) do
		task.spawn(function()
			saveProfileByUserId(uid)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while (pending > 0 or activeSaves > 0) and os.clock() < deadline do
		task.wait(0.05)
	end
end

return DataService

