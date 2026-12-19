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

function ShopService.addStock(bitId: string, amount: number): (boolean, string, number)
	local bitDef = GameConfig.BitsById[bitId]
	if not bitDef then
		return false, "Unknown drill bit.", 0
	end
	if bitDef.infinite then
		return false, bitDef.name .. " already has unlimited stock.", 999
	end
	local addAmt = math.clamp(math.floor(tonumber(amount) or 0), 1, 999)
	local nextQty = math.min(999, (currentStock[bitId] or 0) + addAmt)
	currentStock[bitId] = nextQty
	return true, string.format("[Admin] Added +%d %s (Stock: %d)", addAmt, bitDef.name, nextQty), nextQty
end

function ShopService.getBestOwnedStandardBitId(profile: DataService.PlayerProfile): string
	local bestDef: GameConfig.DrillBitDef? = nil
	for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
		if not bitDef.infinite and bitDef.isSpecial ~= true then
			local owned = profile.bits[bitDef.id] or 0
			if owned > 0 then
				if not bestDef or bitDef.order > bestDef.order or (bitDef.order == bestDef.order and bitDef.cost > bestDef.cost) then
					bestDef = bitDef
				end
			end
		end
	end
	if bestDef then
		return bestDef.id
	end
	return "rust_auger"
end

function ShopService.resolvePostDepletionBit(profile: DataService.PlayerProfile, depletedBitId: string): (string, string?)
	local depletedDef = GameConfig.BitsById[depletedBitId]
	local depletedName = if depletedDef then depletedDef.name else depletedBitId
	if profile.autoEquipBestBit ~= false then
		local nextBitId = ShopService.getBestOwnedStandardBitId(profile)
		profile.equippedBitId = nextBitId
		local nextDef = GameConfig.BitsById[nextBitId] or GameConfig.DRILL_BITS[1]
		if nextBitId ~= "rust_auger" then
			return nextBitId, string.format("Out of %s! Auto-equipped %s (x%d)", depletedName, nextDef.name, profile.bits[nextBitId] or 0)
		else
			return nextBitId, string.format("Out of %s! Reverted to %s", depletedName, nextDef.name)
		end
	end
	profile.equippedBitId = "rust_auger"
	return "rust_auger", string.format("Out of %s! Reverted to Rust Auger", depletedName)
end

function ShopService.toggleAutoEquipBestBit(profile: DataService.PlayerProfile): (boolean, string)
	local nextState = not (profile.autoEquipBestBit ~= false)
	profile.autoEquipBestBit = nextState
	if nextState then
		if profile.equippedBitId == "rust_auger" or not GameConfig.BitsById[profile.equippedBitId] then
			local bestId = ShopService.getBestOwnedStandardBitId(profile)
			if bestId ~= profile.equippedBitId then
				profile.equippedBitId = bestId
				local bestDef = GameConfig.BitsById[bestId]
				return true, "Auto-Best ON • Equipped " .. (if bestDef then bestDef.name else bestId)
			end
		end
		return true, "Auto-Best Bit ON"
	end
	return false, "Auto-Best Bit OFF"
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

	-- Auto-equip newly purchased higher-order standard bit when Auto-Best is enabled
	if profile.autoEquipBestBit ~= false and bitDef.isSpecial ~= true then
		local currentDef = GameConfig.BitsById[profile.equippedBitId]
		if not currentDef or (currentDef.isSpecial ~= true and bitDef.order >= currentDef.order) then
			profile.equippedBitId = bitDef.id
		end
	end

	return true, string.format("Purchased %dx %s!", count, bitDef.name)
end

return ShopService
