-- Tests for ServerScriptService.DailyRewardService and DataService daily reconciliation.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local DataService = require(ServerScriptService.DataService)
	local DailyRewardService = require(ServerScriptService.DailyRewardService)
	local expect = t.expect

	local DAY_SEC = 86400

	local function makeProfile()
		return DataService.createDefaultProfile()
	end

	t.test("default profile starts on Day 1 available", function()
		local p = makeProfile()
		local snap = DailyRewardService.getSnapshot(p, 100 * DAY_SEC + 3600)
		expect.truthy(snap.canClaim)
		expect.falsy(snap.claimedToday)
		expect.equal(snap.claimedInCycle, 0)
		expect.equal(snap.nextDay, 1)
		expect.equal(#snap.days, 6)
		expect.equal(snap.days[1].status, "available")
		expect.equal(snap.days[2].status, "locked")
		-- 01:00 UTC = 09:00 PHT -> 15 hours until midnight PHT
		expect.equal(snap.secondsUntilNextUtc, 15 * 3600)
	end)

	t.test("resets cleanly at Philippines midnight (UTC+8)", function()
		local p = makeProfile()
		local beforeMidnightPht = 100 * DAY_SEC + 15 * 3600 + 3599 -- 23:59:59 PHT
		local snapBefore = DailyRewardService.getSnapshot(p, beforeMidnightPht)
		expect.equal(snapBefore.secondsUntilNextUtc, 1)

		local ok1 = DailyRewardService.tryClaim(p, beforeMidnightPht)
		expect.truthy(ok1)

		local atMidnightPht = 100 * DAY_SEC + 16 * 3600 -- 00:00:00 PHT next day
		local snapAfter = DailyRewardService.getSnapshot(p, atMidnightPht)
		expect.truthy(snapAfter.canClaim)
		expect.equal(snapAfter.nextDay, 2)
		expect.equal(snapAfter.secondsUntilNextUtc, DAY_SEC)
	end)

	t.test("claiming Day 1 grants rewards and blocks same-day reclaim", function()
		local p = makeProfile()
		local t0 = 200 * DAY_SEC + 100
		local ok, _, claimedDay = DailyRewardService.tryClaim(p, t0)
		expect.truthy(ok)
		expect.equal(claimedDay, 1)
		expect.equal(p.cash, 250)
		expect.equal(p.bits.iron_spiral, 2)
		expect.equal(p.equippedBitId, "iron_spiral")
		expect.equal(p.daily.claimedInCycle, 1)
		expect.equal(p.daily.totalClaimed, 1)

		local ok2 = DailyRewardService.tryClaim(p, t0 + 7200)
		expect.falsy(ok2)

		local snap = DailyRewardService.getSnapshot(p, t0 + 7200)
		expect.falsy(snap.canClaim)
		expect.truthy(snap.claimedToday)
		expect.equal(snap.days[1].status, "claimed")
		expect.equal(snap.days[2].status, "locked")
	end)

	t.test("forgiving streak keeps progress across skipped UTC days", function()
		local p = makeProfile()
		local day1Time = 300 * DAY_SEC + 50
		local ok1 = DailyRewardService.tryClaim(p, day1Time)
		expect.truthy(ok1)

		-- Skip 4 days forward
		local day5Time = 305 * DAY_SEC + 50
		local snap = DailyRewardService.getSnapshot(p, day5Time)
		expect.truthy(snap.canClaim)
		expect.equal(snap.nextDay, 2)
		expect.equal(snap.days[1].status, "claimed")
		expect.equal(snap.days[2].status, "available")

		local ok2, _, claimedDay2 = DailyRewardService.tryClaim(p, day5Time)
		expect.truthy(ok2)
		expect.equal(claimedDay2, 2)
		expect.equal(p.power, 150)
		expect.equal(p.bits.tungsten_bore, 2)
		expect.equal(p.equippedBitId, "tungsten_bore")
	end)

	t.test("full 6-day cycle grants Grand Prize and loops to Day 1 next UTC day", function()
		local p = makeProfile()
		local baseDay = 400
		for d = 1, 6 do
			local ok, _, claimed = DailyRewardService.tryClaim(p, (baseDay + d) * DAY_SEC + 10)
			expect.truthy(ok)
			expect.equal(claimed, d)
		end

		expect.equal(p.bits.chrono_drill, 2)
		expect.equal(p.bits.void_core, 1)
		expect.equal(p.equippedBitId, "void_core")
		expect.equal(p.daily.totalClaimed, 6)

		-- Same UTC day as Day 6: all 6 shown as claimed, cannot claim again
		local snapSameDay = DailyRewardService.getSnapshot(p, (baseDay + 6) * DAY_SEC + 500)
		expect.falsy(snapSameDay.canClaim)
		expect.equal(snapSameDay.claimedInCycle, 6)
		expect.equal(snapSameDay.days[6].status, "claimed")

		-- Next UTC day: loops cleanly back to Day 1
		local snapNextDay = DailyRewardService.getSnapshot(p, (baseDay + 7) * DAY_SEC + 5)
		expect.truthy(snapNextDay.canClaim)
		expect.equal(snapNextDay.claimedInCycle, 0)
		expect.equal(snapNextDay.nextDay, 1)
		expect.equal(snapNextDay.days[1].status, "available")

		local okLoop, _, claimedLoop = DailyRewardService.tryClaim(p, (baseDay + 7) * DAY_SEC + 5)
		expect.truthy(okLoop)
		expect.equal(claimedLoop, 1)
		expect.equal(p.daily.totalClaimed, 7)
	end)

	t.test("rewards scale with Rebirth and Museum passive income", function()
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
		local p = makeProfile()
		p.rebirths = 2 -- 2.0x Cash & Power mult
		table.insert(p.finds, { uid = "f1", findId = "core_star_gem", mutationId = "Normal", foundAt = 1 })
		p.placed["1"] = "f1"

		local snap = DailyRewardService.getSnapshot(p, 500 * DAY_SEC)
		local expectedCps = DrillMath.computeFindCashPerSec("core_star_gem", "Normal", 2)
		expect.equal(snap.days[1].cash, expectedCps * 30)
		-- Day 2 basePower = 150 * 2.0 = 300 (greater than 2*2*45 = 180)
		expect.equal(snap.days[2].power, 300)
	end)

	t.test("DataService.reconcile initializes daily on legacy profiles", function()
		local legacy = {
			cash = 500,
			power = 100,
			bits = { rust_auger = 999 },
			passes = { DoublePower = true },
		}
		local reconciled = DataService.reconcile(legacy)
		expect.truthy(type(reconciled.daily) == "table")
		expect.equal(reconciled.daily.claimedInCycle, 0)
		expect.equal(reconciled.daily.lastClaimUtcDay, -1)
		expect.equal(reconciled.daily.totalClaimed, 0)
		expect.truthy(reconciled.passes.DoublePower)
	end)
end