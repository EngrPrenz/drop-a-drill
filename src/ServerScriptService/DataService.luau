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
	bits: { [string]: number },
	equippedBitId: string,
	autoEquipBestBit: boolean,
	finds: { FindInstance },
	placed: { [string]: string },
	hotbar: { [string]: string },
	heldUid: string?,
	unlockedSlots: number,
	discovered: { [string]: boolean },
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

local dataStore: GlobalDataStore? = nil
local storeAvailable = false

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
		bits = { rust_auger = 999 },
		equippedBitId = "rust_auger",
		autoEquipBestBit = true,
		finds = {},
		placed = {},
		hotbar = {},
		heldUid = nil,
		unlockedSlots = GameConfig.DEFAULT_UNLOCKED_SLOTS,
		discovered = {},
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

function DataService.reconcile(raw: any): PlayerProfile
	local def = DataService.createDefaultProfile()
	if type(raw) ~= "table" then
		return def
	end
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
	raw.unlockedSlots = math.clamp(raw.unlockedSlots or GameConfig.DEFAULT_UNLOCKED_SLOTS, GameConfig.DEFAULT_UNLOCKED_SLOTS, GameConfig.MAX_PEDESTAL_SLOTS)
	raw.rigTier = math.clamp(raw.rigTier or 1, 1, #GameConfig.RIG_TIERS)

	if type(raw.claimedDepthMilestones) ~= "table" then
		raw.claimedDepthMilestones = {}
	end
	if type(raw.claimedIndexRewards) ~= "table" then
		raw.claimedIndexRewards = {}
	end
	if type(raw.redeemedCodes) ~= "table" then
		raw.redeemedCodes = {}
	end

	if type(raw.hotbar) ~= "table" then
		raw.hotbar = {}
	end
	local validUids: { [string]: boolean } = {}
	if type(raw.finds) == "table" then
		for _, f in ipairs(raw.finds) do
			if type(f) == "table" and type(f.uid) == "string" then
				if type(f.sizeId) ~= "string" or not GameConfig.SizesById[f.sizeId] then
					f.sizeId = "Normal"
				end
				validUids[f.uid] = true
			end
		end
	end
	local placedUids: { [string]: boolean } = {}
	if type(raw.placed) == "table" then
		for _, uid in pairs(raw.placed) do
			if type(uid) == "string" then
				placedUids[uid] = true
			end
		end
	end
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
	local key = "Player_" .. tostring(player.UserId)
	local loaded: any = nil

	if storeAvailable and dataStore then
		local ok, res = pcall(function()
			return (dataStore :: GlobalDataStore):GetAsync(key)
		end)
		if ok then
			loaded = res
		else
			storeAvailable = false
		end
	end

	if loaded == nil and memoryFallbackStore[key] then
		loaded = deepCopy(memoryFallbackStore[key])
	end

	local profile = DataService.reconcile(loaded)
	profiles[player.UserId] = profile
	return profile
end

function DataService.getProfile(player: Player): PlayerProfile?
	return profiles[player.UserId]
end

function DataService.saveProfile(player: Player): boolean
	local profile = profiles[player.UserId]
	if not profile then
		return false
	end
	profile.lastLogoutUtc = os.time()
	local key = "Player_" .. tostring(player.UserId)
	memoryFallbackStore[key] = deepCopy(profile)

	if storeAvailable and dataStore then
		local ok = pcall(function()
			(dataStore :: GlobalDataStore):SetAsync(key, profile)
		end)
		return ok
	end
	return true
end

function DataService.releaseProfile(player: Player)
	DataService.saveProfile(player)
	profiles[player.UserId] = nil
end

function DataService.saveAll()
	for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
		DataService.saveProfile(player)
	end
end

return DataService
