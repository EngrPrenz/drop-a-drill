-- Tests for ServerScriptService.LeaderboardService.
return function(t)
	local ServerScriptService = game:GetService("ServerScriptService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Workspace = game:GetService("Workspace")

	local LeaderboardService = require(ServerScriptService.LeaderboardService)
	local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
	local expect = t.expect

	t.test("encodeMoney and decodeMoney preserve ordering and precision", function()
		expect.equal(LeaderboardService.encodeMoney(0), 0)
		expect.equal(LeaderboardService.encodeMoney(-50), 0)
		expect.equal(LeaderboardService.decodeMoney(0), 0)

		local values = { 1, 500, 1500, 18.4e9, 1.25e15, 9.99e18 }
		local prevEnc = -1
		for _, val in ipairs(values) do
			local enc = LeaderboardService.encodeMoney(val)
			expect.truthy(enc > prevEnc)
			prevEnc = enc

			local dec = LeaderboardService.decodeMoney(enc)
			local relErr = math.abs(dec - val) / val
			expect.truthy(relErr < 1e-5)
		end

		local decBig = LeaderboardService.decodeMoney(LeaderboardService.encodeMoney(18.4e9))
		expect.equal(DrillMath.formatNumber(decBig), "18.4B")
	end)

	t.test("ensureBoards creates both boards idempotently inside DropADrillWorld", function()
		local world = Workspace:FindFirstChild("DropADrillWorld")
		expect.truthy(world ~= nil)

		local folderA = LeaderboardService.ensureBoards(world)
		local folderB = LeaderboardService.ensureBoards(world)
		expect.equal(folderA, folderB)
		expect.equal(folderA.Name, "Leaderboards")

		local reb = folderA:FindFirstChild("TopRebirthsBoard")
		local mon = folderA:FindFirstChild("TopMoneyBoard")
		expect.truthy(reb ~= nil and mon ~= nil)
		expect.truthy(reb:FindFirstChild("ScreenPart") and reb.ScreenPart:FindFirstChild("BoardGui"))
		expect.truthy(mon:FindFirstChild("ScreenPart") and mon.ScreenPart:FindFirstChild("BoardGui"))
	end)

	t.test("renderEntries populates Rebirth and Money SurfaceGui rows cleanly", function()
		local world = Workspace:FindFirstChild("DropADrillWorld")
		expect.truthy(world ~= nil)
		local folder = LeaderboardService.ensureBoards(world)

		LeaderboardService.renderEntries("Rebirths", {
			{ userId = 1, username = "TesterA", value = 24 },
			{ userId = 2, username = "TesterB", value = 1 },
		}, world)
		LeaderboardService.renderEntries("Money", {
			{ userId = 1, username = "TesterA", value = 18.4e9 },
		}, world)

		local rebRows = folder.TopRebirthsBoard.ScreenPart.BoardGui.Backdrop.Rows
		expect.equal(rebRows.Row_1.Username.Text, "TesterA")
		expect.equal(rebRows.Row_1.Value.Text, "24\nRebirths")
		expect.equal(rebRows.Row_2.Value.Text, "1\nRebirth")

		local monRows = folder.TopMoneyBoard.ScreenPart.BoardGui.Backdrop.Rows
		expect.equal(monRows.Row_1.Username.Text, "TesterA")
		expect.equal(monRows.Row_1.Value.Text, "$18.4B")
		expect.equal(monRows.Row_5.Username.Text, "---")
	end)
end
