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

	-- sellDuplicates protects all mutated copies for Fusion and sells only extra unplaced Standard duplicates.
	t.test("sellDuplicates protects mutated finds and sells extra Standard copies", function()
		local p = makeProfile()
		table.insert(p.finds, { uid = "norm1", findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = 1 }) -- sell 25
		table.insert(p.finds, { uid = "norm2", findId = "clay_pottery", mutationId = "Normal", sizeId = "Big", foundAt = 2 }) -- kept best Normal
		table.insert(p.finds, { uid = "gold1", findId = "clay_pottery", mutationId = "Golden", sizeId = "Normal", foundAt = 3 })
		table.insert(p.finds, { uid = "gold2", findId = "clay_pottery", mutationId = "Golden", sizeId = "Normal", foundAt = 4 })
		local ok = MuseumService.sellDuplicates(p)
		expect.truthy(ok)
		expect.equal(#p.finds, 3)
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

	-- transferFind moves unplaced finds between players, protects placed ones, and auto-hotbars/auto-holds when eligible.
	t.test("transferFind transfers unplaced find, auto-hotbars, and respects held/full hotbar", function()
		local sender = makeProfile()
		local receiver = makeProfile()
		table.insert(sender.finds, { uid = "g1", findId = "amber_beetle", mutationId = "Golden", sizeId = "Huge", foundAt = 1 })
		table.insert(sender.finds, { uid = "g2", findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = 2 })
		MuseumService.placeFind(sender, "g2", 1)
		MuseumService.addToHotbar(sender, "g1")
		MuseumService.setHeldFind(sender, "g1")

		local failOk = MuseumService.transferFind(sender, receiver, "g2")
		expect.falsy(failOk)

		-- 1. Empty hotbar & empty hands -> slot 1 + auto-hold + sender cleanup
		local ok, _, transferred, slot1 = MuseumService.transferFind(sender, receiver, "g1")
		expect.truthy(ok)
		expect.truthy(transferred ~= nil)
		expect.equal(slot1, 1)
		expect.equal(#sender.finds, 1)
		expect.equal(sender.hotbar["1"], nil)
		expect.equal(sender.heldUid, nil)
		expect.equal(#receiver.finds, 1)
		expect.equal(receiver.hotbar["1"], "g1")
		expect.equal(receiver.heldUid, "g1")
		expect.truthy(receiver.discovered["amber_beetle"] == true)

		-- 2. Open hotbar slot while already holding an item -> slot 2, heldUid stays "r1"
		local receiver2 = makeProfile()
		table.insert(receiver2.finds, { uid = "r1", findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = 1 })
		MuseumService.addToHotbar(receiver2, "r1")
		MuseumService.setHeldFind(receiver2, "r1")
		table.insert(sender.finds, { uid = "g3", findId = "mossy_coin", mutationId = "Normal", sizeId = "Normal", foundAt = 3 })

		local ok2, _, _, slot2 = MuseumService.transferFind(sender, receiver2, "g3")
		expect.truthy(ok2)
		expect.equal(slot2, 2)
		expect.equal(receiver2.hotbar["1"], "r1")
		expect.equal(receiver2.hotbar["2"], "g3")
		expect.equal(receiver2.heldUid, "r1")

		-- 3. Full hotbar (5/5) -> stays in Bag, hotbar & heldUid unchanged
		local receiverFull = makeProfile()
		for i = 1, 5 do
			local uid = "f" .. i
			table.insert(receiverFull.finds, { uid = uid, findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = i })
			MuseumService.addToHotbar(receiverFull, uid)
		end
		MuseumService.setHeldFind(receiverFull, "f1")
		table.insert(sender.finds, { uid = "g4", findId = "mossy_coin", mutationId = "Normal", sizeId = "Normal", foundAt = 4 })

		local okFull, _, transferredFull, slotFull = MuseumService.transferFind(sender, receiverFull, "g4")
		expect.truthy(okFull)
		expect.truthy(transferredFull ~= nil)
		expect.equal(slotFull, nil)
		expect.equal(#receiverFull.finds, 6)
		expect.equal(receiverFull.heldUid, "f1")
		for i = 1, 5 do
			expect.equal(receiverFull.hotbar[tostring(i)], "f" .. i)
		end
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

	-- Fusion Station: 5-copy guarantee, <5 high-stakes fail/win, Void->Prismatic 25x, validation & hotbar pruning.
	t.test("fuseFinds guarantees 5-copy upgrade, handles <5 risk, Void->Prismatic, and rejects invalid inputs", function()
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local DrillMath = require(ReplicatedStorage.Shared.DrillMath)

		-- 5 copies guarantee 100% conversion even if rng() = 0.999
		local p5 = makeProfile()
		local cost5 = DrillMath.computeFusionCost("clay_pottery", "Normal") :: number
		p5.cash = cost5 + 100
		local uids5 = {}
		for i = 1, 5 do
			local uid = "c" .. i
			table.insert(p5.finds, { uid = uid, findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = i })
			table.insert(uids5, uid)
		end
		MuseumService.addToHotbar(p5, "c1")
		MuseumService.setHeldFind(p5, "c1")

		local ok5, _, res5 = MuseumService.fuseFinds(p5, uids5, function() return 0.999 end)
		expect.truthy(ok5)
		expect.truthy(res5 ~= nil and res5.succeeded == true)
		expect.equal(p5.cash, 100)
		expect.equal(#p5.finds, 1)
		expect.equal(p5.finds[1].mutationId, "Golden")
		expect.equal(p5.hotbar["1"], nil)
		expect.equal(p5.heldUid, nil)

		-- <5 copies failure consumes ALL submitted copies and cash fee
		local pFail = makeProfile()
		pFail.cash = cost5 + 50
		table.insert(pFail.finds, { uid = "f1", findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = 1 })
		table.insert(pFail.finds, { uid = "f2", findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = 2 })
		local okFail, _, resFail = MuseumService.fuseFinds(pFail, { "f1", "f2" }, function() return 0.95 end)
		expect.truthy(okFail)
		expect.truthy(resFail ~= nil and resFail.succeeded == false)
		expect.equal(#pFail.finds, 0)
		expect.equal(pFail.cash, 50)

		-- Void -> Prismatic 12x succeeds and Prismatic max tier is rejected
		local pVoid = makeProfile()
		local voidCost = DrillMath.computeFusionCost("clay_pottery", "Void") :: number
		pVoid.cash = voidCost * 2
		table.insert(pVoid.finds, { uid = "v1", findId = "clay_pottery", mutationId = "Void", sizeId = "Huge", foundAt = 1 })
		local okVoid, _, resVoid = MuseumService.fuseFinds(pVoid, { "v1" }, function() return 0.05 end)
		expect.truthy(okVoid)
		expect.truthy(resVoid ~= nil and resVoid.succeeded == true)
		expect.equal(pVoid.finds[1].mutationId, "Prismatic")
		local expectedPrismatic = math.max(1, math.floor(DrillMath.computeBasePassiveRate(4) * 12.0 + 0.5))
		expect.equal(DrillMath.computeFindCashPerSec("clay_pottery", "Prismatic", 0, "Normal"), expectedPrismatic)

		local maxOk = MuseumService.fuseFinds(pVoid, { pVoid.finds[1].uid })
		expect.falsy(maxOk)

		-- Reject duplicate UIDs, placed items, mismatched species/mutation, insufficient cash
		local pErr = makeProfile()
		pErr.cash = 1e9
		table.insert(pErr.finds, { uid = "e1", findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = 1 })
		table.insert(pErr.finds, { uid = "e2", findId = "mossy_coin", mutationId = "Normal", sizeId = "Normal", foundAt = 2 })
		table.insert(pErr.finds, { uid = "e3", findId = "clay_pottery", mutationId = "Golden", sizeId = "Normal", foundAt = 3 })
		table.insert(pErr.finds, { uid = "e4", findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = 4 })
		MuseumService.placeFind(pErr, "e4", 1)

		expect.falsy(MuseumService.fuseFinds(pErr, { "e1", "e1" }))
		expect.falsy(MuseumService.fuseFinds(pErr, { "e1", "e2" }))
		expect.falsy(MuseumService.fuseFinds(pErr, { "e1", "e3" }))
		expect.falsy(MuseumService.fuseFinds(pErr, { "e4" }))
		pErr.cash = 0
		expect.falsy(MuseumService.fuseFinds(pErr, { "e1" }))
	end)

	-- accrueVaultCash stops at Vault capacity, preserves pre-existing overflow, and resumes after claimVault.
	t.test("accrueVaultCash enforces online vault cap and preserves offline overflow", function()
		local p = makeProfile()
		table.insert(p.finds, { uid = "u1", findId = "clay_pottery", mutationId = "Normal", sizeId = "Normal", foundAt = 1 })
		MuseumService.placeFind(p, "u1", 1)

		local cap = MuseumService.getVaultCapacity(p)
		expect.truthy(cap >= 500)

		p.vaultCash = cap - 1
		local added1 = MuseumService.accrueVaultCash(p, 5)
		expect.equal(added1, 1)
		expect.equal(p.vaultCash, cap)

		-- Further online ticks at/above cap add nothing
		local added2 = MuseumService.accrueVaultCash(p, 5)
		expect.equal(added2, 0)
		expect.equal(p.vaultCash, cap)

		-- Pre-existing overflow (e.g. offline payout) is never truncated
		p.vaultCash = cap + 250
		local added3 = MuseumService.accrueVaultCash(p, 5)
		expect.equal(added3, 0)
		expect.equal(p.vaultCash, cap + 250)

		-- Claiming resets vaultCash and allows accrual again
		local claimedOk, claimedAmt = MuseumService.claimVault(p)
		expect.truthy(claimedOk)
		expect.equal(claimedAmt, cap + 250)
		local added4 = MuseumService.accrueVaultCash(p, 1)
		expect.equal(added4, MuseumService.getCashPerSec(p))
	end)
end
