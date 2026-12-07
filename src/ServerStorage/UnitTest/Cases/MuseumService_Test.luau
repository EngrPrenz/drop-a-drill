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

	-- addToHotbar fills 5 slots, rejects a 6th item, and rejects placed items.
	t.test("addToHotbar fills 5 slots and protects placed items", function()
		local p = makeProfile()
		for i = 1, 6 do
			table.insert(p.finds, { uid = "u" .. i, findId = "clay_pottery", mutationId = "Normal", foundAt = i })
		end
		MuseumService.placeFind(p, "u6", 1)
		local placedOk = MuseumService.addToHotbar(p, "u6")
		expect.falsy(placedOk)

		for i = 1, 5 do
			local ok, _, slot = MuseumService.addToHotbar(p, "u" .. i)
			expect.truthy(ok)
			expect.equal(slot, i)
		end

		table.insert(p.finds, { uid = "u7", findId = "mossy_coin", mutationId = "Normal", foundAt = 7 })
		local fullOk = MuseumService.addToHotbar(p, "u7")
		expect.falsy(fullOk)
	end)

	-- removeFromHotbar keeps the item in Bag (finds) and clears heldUid.
	t.test("removeFromHotbar stows item in bag and clears heldUid", function()
		local p = makeProfile()
		table.insert(p.finds, { uid = "u1", findId = "mossy_coin", mutationId = "Golden", foundAt = 1 })
		MuseumService.addToHotbar(p, "u1")
		MuseumService.setHeldFind(p, "u1")
		expect.equal(p.heldUid, "u1")

		local ok = MuseumService.removeFromHotbar(p, nil, 1)
		expect.truthy(ok)
		expect.equal(#p.finds, 1)
		expect.equal(p.hotbar["1"], nil)
		expect.equal(p.heldUid, nil)
	end)

	-- setHeldFind toggles hold on/off and rejects items not in hotbar.
	t.test("setHeldFind toggles hold and requires hotbar membership", function()
		local p = makeProfile()
		table.insert(p.finds, { uid = "u1", findId = "mossy_coin", mutationId = "Normal", foundAt = 1 })
		local notInHotbarOk = MuseumService.setHeldFind(p, "u1")
		expect.falsy(notInHotbarOk)

		MuseumService.addToHotbar(p, "u1")
		local holdOk = MuseumService.setHeldFind(p, "u1")
		expect.truthy(holdOk)
		expect.equal(p.heldUid, "u1")

		local toggleOffOk = MuseumService.setHeldFind(p, "u1")
		expect.truthy(toggleOffOk)
		expect.equal(p.heldUid, nil)
	end)

	-- placeFind and sellFind automatically prune hotbar and clear heldUid.
	t.test("placeFind and sellFind prune hotbar and heldUid", function()
		local p = makeProfile()
		table.insert(p.finds, { uid = "u1", findId = "clay_pottery", mutationId = "Normal", foundAt = 1 })
		table.insert(p.finds, { uid = "u2", findId = "mossy_coin", mutationId = "Normal", foundAt = 2 })
		MuseumService.addToHotbar(p, "u1")
		MuseumService.addToHotbar(p, "u2")
		MuseumService.setHeldFind(p, "u1")

		local placedOk = MuseumService.placeFind(p, "u1", 1)
		expect.truthy(placedOk)
		expect.equal(p.hotbar["1"], nil)
		expect.equal(p.heldUid, nil)

		MuseumService.setHeldFind(p, "u2")
		local soldOk = MuseumService.sellFind(p, "u2")
		expect.truthy(soldOk)
		expect.equal(p.hotbar["2"], nil)
		expect.equal(p.heldUid, nil)
	end)

	-- transferFind moves unplaced finds between players and protects placed ones.
	t.test("transferFind transfers unplaced find and updates receiver discovered", function()
		local sender = makeProfile()
		local receiver = makeProfile()
		table.insert(sender.finds, { uid = "g1", findId = "amber_beetle", mutationId = "Golden", sizeId = "Huge", foundAt = 1 })
		table.insert(sender.finds, { uid = "g2", findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = 2 })
		MuseumService.placeFind(sender, "g2", 1)

		local failOk = MuseumService.transferFind(sender, receiver, "g2")
		expect.falsy(failOk)

		local ok, _, transferred = MuseumService.transferFind(sender, receiver, "g1")
		expect.truthy(ok)
		expect.truthy(transferred ~= nil)
		expect.equal(#sender.finds, 1)
		expect.equal(#receiver.finds, 1)
		expect.truthy(receiver.discovered["amber_beetle"] == true)
	end)

	-- buyNextRig requires both minPower and cash without spending power.
	t.test("buyNextRig requires both minPower and cash without spending power", function()
		local p = makeProfile()
		p.rigTier = 1
		p.power = 50
		p.cash = 5000

		local failPowerOk = MuseumService.buyNextRig(p)
		expect.falsy(failPowerOk)
		expect.equal(p.rigTier, 1)
		expect.equal(p.cash, 5000)

		p.power = 150
		p.cash = 100
		local failCashOk = MuseumService.buyNextRig(p)
		expect.falsy(failCashOk)
		expect.equal(p.rigTier, 1)
		expect.equal(p.power, 150)

		p.cash = 1000
		local ok = MuseumService.buyNextRig(p)
		expect.truthy(ok)
		expect.equal(p.rigTier, 2)
		expect.equal(p.equippedRigTier, 2)
		expect.equal(p.cash, 250)
		expect.equal(p.power, 150)
	end)

	-- equipRig lets players switch back to unlocked lower tiers and blocks locked tiers.
	t.test("equipRig switches between unlocked tiers and blocks locked ones", function()
		local p = makeProfile()
		p.rigTier = 4
		p.equippedRigTier = 4

		local okLower = MuseumService.equipRig(p, 2)
		expect.truthy(okLower)
		expect.equal(p.equippedRigTier, 2)
		expect.equal(p.rigTier, 4)

		local sameOk = MuseumService.equipRig(p, 2)
		expect.falsy(sameOk)

		local lockedOk = MuseumService.equipRig(p, 5)
		expect.falsy(lockedOk)
		expect.equal(p.equippedRigTier, 2)

		local legacy = DataService.reconcile({ rigTier = 6 })
		expect.equal(legacy.rigTier, 6)
		expect.equal(legacy.equippedRigTier, 6)
	end)
end
