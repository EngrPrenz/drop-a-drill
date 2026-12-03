-- Tests for ServerScriptService.MuseumService.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local DataService = require(ServerScriptService.DataService)
	local MuseumService = require(ServerScriptService.MuseumService)
	local expect = t.expect

	local function makeProfile()
		return DataService.createDefaultProfile()
	end

	-- Rejects placing a find into a locked pedestal slot.
	t.test("rejects placement on locked slot", function()
		local p = makeProfile()
		table.insert(p.finds, { uid = "u1", findId = "clay_pottery", mutationId = "Normal", foundAt = 1 })
		local ok = MuseumService.placeFind(p, "u1", 5)
		expect.falsy(ok)
	end)

	-- Places top-earning finds into unlocked slots when placeBest is called.
	t.test("placeBest picks highest income finds", function()
		local p = makeProfile() -- 4 unlocked slots
		table.insert(p.finds, { uid = "low", findId = "clay_pottery", mutationId = "Normal", foundAt = 1 }) -- 4/s
		table.insert(p.finds, { uid = "high", findId = "core_star_gem", mutationId = "Void", foundAt = 2 }) -- huge/s
		local ok = MuseumService.placeBest(p)
		expect.truthy(ok)
		expect.equal(p.placed["1"], "high")
		expect.equal(p.placed["2"], "low")
	end)

	-- Refuses to sell a find currently placed on a pedestal.
	t.test("protects placed finds from direct sale", function()
		local p = makeProfile()
		table.insert(p.finds, { uid = "u1", findId = "clay_pottery", mutationId = "Normal", foundAt = 1 })
		MuseumService.placeFind(p, "u1", 1)
		local ok = MuseumService.sellFind(p, "u1")
		expect.falsy(ok)
		expect.equal(#p.finds, 1)
	end)

	-- sellDuplicates keeps the strongest copy of each species and sells extras.
	t.test("sellDuplicates keeps strongest and sells extras", function()
		local p = makeProfile()
		table.insert(p.finds, { uid = "weak", findId = "clay_pottery", mutationId = "Normal", foundAt = 1 }) -- sell 25
		table.insert(p.finds, { uid = "gold", findId = "clay_pottery", mutationId = "Golden", foundAt = 2 })
		local ok = MuseumService.sellDuplicates(p)
		expect.truthy(ok)
		expect.equal(#p.finds, 1)
		expect.equal(p.finds[1].uid, "gold")
		expect.equal(p.cash, 25)
	end)

	-- Unlocks slot 5 when player has enough Cash and deducts cost.
	t.test("unlockNextSlot deducts cash and increments slots", function()
		local p = makeProfile()
		p.cash = 600
		local ok = MuseumService.unlockNextSlot(p)
		expect.truthy(ok)
		expect.equal(p.unlockedSlots, 5)
		expect.equal(p.cash, 100)
	end)

	-- Claims whole vault cash into wallet.
	t.test("claimVault transfers vaultCash to cash", function()
		local p = makeProfile()
		p.vaultCash = 123.8
		local ok, amount = MuseumService.claimVault(p)
		expect.truthy(ok)
		expect.equal(amount, 123)
		expect.equal(p.cash, 123)
	end)
end
