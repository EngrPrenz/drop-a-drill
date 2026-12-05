-- Tests for ServerScriptService.ShopService and DataService.autoEquipBestBit.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local DataService = require(ServerScriptService.DataService)
	local ShopService = require(ServerScriptService.ShopService)
	local expect = t.expect

	local function makeProfile()
		return DataService.createDefaultProfile()
	end

	local function ensureStock(bitId: string)
		for _ = 1, 100 do
			local snap = ShopService.getSnapshot()
			if (snap.stock[bitId] or 0) > 0 then
				return true
			end
			ShopService.restock()
		end
		return false
	end

	t.test("default and reconciled profiles enable autoEquipBestBit", function()
		local def = DataService.createDefaultProfile()
		expect.equal(def.autoEquipBestBit, true)

		local rec = DataService.reconcile({})
		expect.equal(rec.autoEquipBestBit, true)
	end)

	t.test("getBestOwnedStandardBitId picks highest standard tier and skips special bits", function()
		local p = makeProfile()
		expect.equal(ShopService.getBestOwnedStandardBitId(p), "rust_auger")

		p.bits.iron_spiral = 2
		p.bits.diamond_crown = 1
		p.bits.prismatic_bit = 3
		p.bits.titan_bit = 2
		p.bits.deep_drop_charge = 1
		expect.equal(ShopService.getBestOwnedStandardBitId(p), "diamond_crown")

		p.bits.void_core = 1
		expect.equal(ShopService.getBestOwnedStandardBitId(p), "void_core")
	end)

	t.test("resolvePostDepletionBit respects autoEquipBestBit setting", function()
		local p = makeProfile()
		p.autoEquipBestBit = true
		p.bits.iron_spiral = 2
		p.bits.diamond_crown = 1
		p.bits.prismatic_bit = 1

		local nextId, msg = ShopService.resolvePostDepletionBit(p, "void_core")
		expect.equal(nextId, "diamond_crown")
		expect.equal(p.equippedBitId, "diamond_crown")
		expect.truthy(type(msg) == "string" and string.find(msg, "Diamond Crown Bit", 1, true) ~= nil)

		p.bits.diamond_crown = nil
		p.bits.iron_spiral = nil
		local fallbackId = ShopService.resolvePostDepletionBit(p, "diamond_crown")
		expect.equal(fallbackId, "rust_auger")
		expect.equal(p.equippedBitId, "rust_auger")

		p.autoEquipBestBit = false
		p.bits.void_core = 2
		local offId = ShopService.resolvePostDepletionBit(p, "diamond_crown")
		expect.equal(offId, "rust_auger")
		expect.equal(p.equippedBitId, "rust_auger")
	end)

	t.test("tryBuyBit respects autoEquipBestBit and skips special bits", function()
		ShopService.restock()
		local p = makeProfile()
		p.cash = 1000000

		expect.truthy(ensureStock("iron_spiral"))
		local ok1 = ShopService.tryBuyBit(p, "iron_spiral", 1)
		expect.truthy(ok1)
		expect.equal(p.equippedBitId, "iron_spiral")

		expect.truthy(ensureStock("prismatic_bit"))
		local ok2 = ShopService.tryBuyBit(p, "prismatic_bit", 1)
		expect.truthy(ok2)
		expect.equal(p.equippedBitId, "iron_spiral")

		p.autoEquipBestBit = false
		expect.truthy(ensureStock("diamond_crown"))
		local ok3 = ShopService.tryBuyBit(p, "diamond_crown", 1)
		expect.truthy(ok3)
		expect.equal(p.equippedBitId, "iron_spiral")
	end)

	t.test("toggleAutoEquipBestBit switches state and upgrades rust_auger without overriding special bit", function()
		local p = makeProfile()
		p.bits.tungsten_bore = 2
		p.equippedBitId = "rust_auger"
		p.autoEquipBestBit = false

		local onState = ShopService.toggleAutoEquipBestBit(p)
		expect.equal(onState, true)
		expect.equal(p.autoEquipBestBit, true)
		expect.equal(p.equippedBitId, "tungsten_bore")

		local offState = ShopService.toggleAutoEquipBestBit(p)
		expect.equal(offState, false)
		expect.equal(p.autoEquipBestBit, false)

		p.bits.prismatic_bit = 1
		p.equippedBitId = "prismatic_bit"
		local onAgain = ShopService.toggleAutoEquipBestBit(p)
		expect.equal(onAgain, true)
		expect.equal(p.equippedBitId, "prismatic_bit")
	end)
end
