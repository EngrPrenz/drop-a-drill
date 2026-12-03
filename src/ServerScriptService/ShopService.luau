--!strict
-- Global rotating Drill Bit Shop service (refreshes every GameConfig.RESTOCK_INTERVAL_SEC).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DataService = require(script.Parent.DataService)

export type ShopSnapshot = {
	stock: { [string]: number },
	nextRestockUtc: number,
	secondsLeft: number,
}

local ShopService = {}

local currentStock: { [string]: number } = {}
local nextRestockUtc: number = 0

function ShopService.restock()
	local newStock: { [string]: number } = {}
	for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
		if bitDef.infinite then
			newStock[bitDef.id] = 999
		else
			if math.random() <= bitDef.restockChance then
				newStock[bitDef.id] = math.random(bitDef.minStock, bitDef.maxStock)
			else
				newStock[bitDef.id] = 0
			end
		end
	end
	currentStock = newStock
	nextRestockUtc = os.time() + GameConfig.RESTOCK_INTERVAL_SEC
end

function ShopService.init()
	ShopService.restock()
end

function ShopService.tick(): boolean
	if os.time() >= nextRestockUtc then
		ShopService.restock()
		return true
	end
	return false
end

function ShopService.getSnapshot(): ShopSnapshot
	return {
		stock = table.clone(currentStock),
		nextRestockUtc = nextRestockUtc,
		secondsLeft = math.max(0, nextRestockUtc - os.time()),
	}
end

function ShopService.tryBuyBit(profile: DataService.PlayerProfile, bitId: string, qty: number): (boolean, string)
	local bitDef = GameConfig.BitsById[bitId]
	if not bitDef then
		return false, "Unknown drill bit."
	end
	local count = math.floor(qty)
	if count < 1 or count > 25 then
		return false, "Invalid quantity."
	end
	if bitDef.infinite then
		profile.equippedBitId = bitDef.id
		return true, "Equipped " .. bitDef.name .. "."
	end

	local available = currentStock[bitId] or 0
	if available < count then
		return false, "Out of stock! Wait for the next restock."
	end

	local totalCost = bitDef.cost * count
	if profile.cash < totalCost then
		return false, "Not enough Cash."
	end

	profile.cash -= totalCost
	currentStock[bitId] = available - count
	profile.bits[bitId] = (profile.bits[bitId] or 0) + count

	-- Auto-equip newly purchased higher-order bit for smooth UX
	local currentDef = GameConfig.BitsById[profile.equippedBitId]
	if not currentDef or bitDef.order >= currentDef.order then
		profile.equippedBitId = bitDef.id
	end

	return true, string.format("Purchased %dx %s!", count, bitDef.name)
end

return ShopService
