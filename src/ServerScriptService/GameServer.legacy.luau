--!strict
-- Authoritative server coordinator for Drop a Drill.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)

local WorldBuilder = require(script.Parent.WorldBuilder)
local DataService = require(script.Parent.DataService)
local ShopService = require(script.Parent.ShopService)
local MuseumService = require(script.Parent.MuseumService)

local worldFolder = WorldBuilder.ensureWorld()
ShopService.init()

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StateSync = Remotes:WaitForChild("StateSync") :: RemoteEvent
local TrainAction = Remotes:WaitForChild("TrainAction") :: RemoteEvent
local LaunchDrill = Remotes:WaitForChild("LaunchDrill") :: RemoteFunction
local ShopAction = Remotes:WaitForChild("ShopAction") :: RemoteFunction
local MuseumAction = Remotes:WaitForChild("MuseumAction") :: RemoteFunction
local MetaAction = Remotes:WaitForChild("MetaAction") :: RemoteFunction

local playerPlots: { [number]: number } = {}
local plotOwners: { [number]: Player? } = {}
local lastDrillAt: { [number]: number } = {}
local lastVaultTouchAt: { [number]: number } = {}
local trainingStates: { [number]: boolean } = {}

local function getPlotModel(plotIndex: number): Model?
	local plots = worldFolder:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	return plots:FindFirstChild("Plot_" .. plotIndex) :: Model?
end

local function countDiscovered(discovered: { [string]: boolean }): number
	local n = 0
	for _, v in pairs(discovered) do
		if v then
			n += 1
		end
	end
	return n
end

local function updateLeaderstats(player: Player, profile: DataService.PlayerProfile)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local cashVal = Instance.new("IntValue")
		cashVal.Name = "Cash"
		cashVal.Parent = ls

		local powerVal = Instance.new("IntValue")
		powerVal.Name = "Power"
		powerVal.Parent = ls

		local rebVal = Instance.new("IntValue")
		rebVal.Name = "Rebirths"
		rebVal.Parent = ls
	end

	local cashStat = ls:FindFirstChild("Cash") :: IntValue
	local powerStat = ls:FindFirstChild("Power") :: IntValue
	local rebStat = ls:FindFirstChild("Rebirths") :: IntValue
	cashStat.Value = math.floor(profile.cash)
	powerStat.Value = math.floor(profile.power)
	rebStat.Value = profile.rebirths
end

local function updateGlassCase(pModel: Model, unlocked: boolean, requiredHeight: number?): number
	local glassCase = pModel:FindFirstChild("GlassCase") :: Model?
	if not glassCase then
		return 4.8
	end
	local defaultH = (glassCase:GetAttribute("DefaultHeight") :: number?) or 4.8
	local caseH = math.max(defaultH, requiredHeight or defaultH)
	local cx = (glassCase:GetAttribute("CenterX") :: number?) or 0
	local cz = (glassCase:GetAttribute("CenterZ") :: number?) or 0
	local baseY = (glassCase:GetAttribute("BaseY") :: number?) or 0
	local halfSpan = 2.12
	local midY = baseY + caseH * 0.5
	local topY = baseY + caseH

	local paneColor = if unlocked then Color3.fromRGB(205, 238, 255) else Color3.fromRGB(220, 198, 200)
	local paneTransp = if unlocked then 0.82 else 0.66

	local strutOffsets = {
		{ -halfSpan, -halfSpan },
		{ halfSpan, -halfSpan },
		{ -halfSpan, halfSpan },
		{ halfSpan, halfSpan },
	}
	for sIdx, off in ipairs(strutOffsets) do
		local strut = glassCase:FindFirstChild("CornerStrut_" .. sIdx) :: BasePart?
		if strut then
			strut.Size = Vector3.new(0.16, caseH, 0.16)
			strut.CFrame = CFrame.new(cx + off[1], midY, cz + off[2])
		end
	end

	local topBarPositions = {
		Vector3.new(0, topY, -halfSpan),
		Vector3.new(0, topY, halfSpan),
		Vector3.new(-halfSpan, topY, 0),
		Vector3.new(halfSpan, topY, 0),
	}
	for bIdx, pos in ipairs(topBarPositions) do
		local bar = glassCase:FindFirstChild("TopBar_" .. bIdx) :: BasePart?
		if bar then
			bar.CFrame = CFrame.new(cx + pos.X, pos.Y, cz + pos.Z)
		end
	end

	local sidePanes = {
		{ name = "GlassPane_Front", size = Vector3.new(4.12, caseH, 0.10), off = Vector3.new(0, midY, halfSpan) },
		{ name = "GlassPane_Back", size = Vector3.new(4.12, caseH, 0.10), off = Vector3.new(0, midY, -halfSpan) },
		{ name = "GlassPane_Left", size = Vector3.new(0.10, caseH, 4.12), off = Vector3.new(-halfSpan, midY, 0) },
		{ name = "GlassPane_Right", size = Vector3.new(0.10, caseH, 4.12), off = Vector3.new(halfSpan, midY, 0) },
	}
	for _, sp in ipairs(sidePanes) do
		local pane = glassCase:FindFirstChild(sp.name) :: BasePart?
		if pane then
			pane.Size = sp.size
			pane.CFrame = CFrame.new(cx + sp.off.X, sp.off.Y, cz + sp.off.Z)
			pane.Color = paneColor
			pane.Transparency = paneTransp
		end
	end

	local topPane = glassCase:FindFirstChild("GlassPane_Top") :: BasePart?
	if topPane then
		topPane.CFrame = CFrame.new(cx, topY + 0.04, cz)
		topPane.Color = paneColor
		topPane.Transparency = paneTransp
	end

	return caseH
end

local function syncPlotVisuals(plotIndex: number, player: Player?, profile: DataService.PlayerProfile?)
	local plotModel = getPlotModel(plotIndex)
	if not plotModel then
		return
	end

	-- Owner Sign
	local ownerSign = plotModel:FindFirstChild("OwnerSign")
	if ownerSign then
		local signGui = ownerSign:FindFirstChild("SignGui")
		local ownerText = signGui and signGui:FindFirstChild("OwnerText") :: TextLabel?
		if ownerText then
			ownerText.Text = if player then string.upper(player.DisplayName) .. "'S MUSEUM" else "UNCLAIMED MUSEUM " .. plotIndex
		end
	end

	-- Quarry Boulder
	local quarryPad = plotModel:FindFirstChild("QuarryPad")
	local boulderHolder = quarryPad and quarryPad:FindFirstChild("BoulderHolder")
	if boulderHolder then
		local boulder = boulderHolder:FindFirstChild("TestBoulder") :: BasePart?
		local rigTier = if profile then profile.rigTier else 1
		local rigDef = GameConfig.RigsByTier[rigTier] or GameConfig.RIG_TIERS[1]
		if boulder then
			boulder.Color = rigDef.color
			boulder.Material = rigDef.material
			local scale = 4.6 + (rigTier - 1) * 0.45
			boulder.Size = Vector3.new(scale, scale * 0.85, scale)
			local prompt = boulder:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				prompt.ObjectText = rigDef.name
			end
		end
	end

	-- Vault Label
	local cashVault = plotModel:FindFirstChild("CashVault")
	local vaultPad = cashVault and cashVault:FindFirstChild("VaultPad")
	local vaultBb = vaultPad and vaultPad:FindFirstChild("VaultLabel")
	local vaultLbl = vaultBb and vaultBb:FindFirstChild("Label") :: TextLabel?
	if vaultLbl then
		if profile then
			local rate = MuseumService.getCashPerSec(profile)
			vaultLbl.Text = string.format("VAULT: $%s (+$%s/s)", DrillMath.formatNumber(profile.vaultCash), DrillMath.formatNumber(rate))
		else
			vaultLbl.Text = "VAULT: $0"
		end
	end

	-- Pedestals
	local pedestals = plotModel:FindFirstChild("Pedestals")
	if not pedestals then
		return
	end

	local findsByUid: { [string]: DataService.FindInstance } = {}
	if profile then
		for _, f in ipairs(profile.finds) do
			findsByUid[f.uid] = f
		end
	end

	for slot = 1, GameConfig.MAX_PEDESTAL_SLOTS do
		local pModel = pedestals:FindFirstChild("Pedestal_" .. slot)
		if pModel then
			local base = pModel:FindFirstChild("Plinth") :: BasePart?
			local topTrim = pModel:FindFirstChild("TopTrim") :: BasePart?
			local oldDisplay = pModel:FindFirstChild("DisplayFind")
			if oldDisplay then
				oldDisplay:Destroy()
			end

			local unlocked = if profile then (slot <= profile.unlockedSlots) else (slot <= GameConfig.DEFAULT_UNLOCKED_SLOTS)
			if topTrim then
				topTrim.Color = if unlocked then Color3.fromRGB(90, 185, 255) else Color3.fromRGB(185, 75, 75)
			end

			local labelBb = base and base:FindFirstChild("SlotLabel") :: BillboardGui?
			local slotLbl = labelBb and labelBb:FindFirstChild("Label") :: TextLabel?
			local prompt = base and base:FindFirstChildOfClass("ProximityPrompt")

			local placedUid = if profile then profile.placed[tostring(slot)] else nil
			local findInst = if placedUid then findsByUid[placedUid] else nil
			local requiredHeight: number? = nil

			if findInst and unlocked then
				local findDef = GameConfig.FindsById[findInst.findId]
				local mutDef = GameConfig.MUTATIONS[findInst.mutationId] or GameConfig.MUTATIONS.Normal
				if base and findDef then
					local originCF = CFrame.new(base.Position + Vector3.new(0, base.Size.Y * 0.5 + 0.25, 0))
					local disp = ModelFactory.buildFindModel(findInst.findId, findInst.mutationId, originCF)
					disp.Name = "DisplayFind"
					disp.Parent = pModel
					requiredHeight = disp:GetExtentsSize().Y + 1.0
				end
				if slotLbl and findDef and profile then
					local cps = DrillMath.computeFindCashPerSec(findInst.findId, findInst.mutationId, profile.rebirths)
					local mult = DrillMath.computeFindMultiplier(findInst.mutationId, profile.rebirths)
					local prefix = if findInst.mutationId ~= "Normal" then (mutDef.name .. " ") else ""
					slotLbl.Text = string.format("%s%s\n$%s/s (%s)", prefix, findDef.name, DrillMath.formatNumber(cps), DrillMath.formatMultiplier(mult))
					slotLbl.TextColor3 = mutDef.color
				end
				if prompt then
					prompt.ActionText = "Manage Pedestal"
					prompt.ObjectText = if findDef then findDef.name else "Find"
				end
			elseif unlocked then
				if slotLbl then
					slotLbl.Text = "Empty Slot #" .. slot
					slotLbl.TextColor3 = Color3.fromRGB(220, 230, 245)
				end
				if prompt then
					prompt.ActionText = "Place Find"
					prompt.ObjectText = "Pedestal #" .. slot
				end
			else
				local cost = GameConfig.SLOT_UNLOCK_COSTS[slot] or 0
				if slotLbl then
					slotLbl.Text = string.format("Locked #$%s", DrillMath.formatNumber(cost))
					slotLbl.TextColor3 = Color3.fromRGB(255, 130, 130)
				end
				if prompt then
					prompt.ActionText = "Unlock Slot"
					prompt.ObjectText = "$" .. DrillMath.formatNumber(cost)
				end
			end

			local caseH = updateGlassCase(pModel :: Model, unlocked, requiredHeight)
			if labelBb then
				labelBb.StudsOffset = Vector3.new(0, caseH + 2.1, 0)
			end
		end
	end
end

local function buildStatePayload(player: Player, extra: { [string]: any }?): { [string]: any }
	local profile = DataService.getProfile(player)
	if not profile then
		return {}
	end
	local plotIdx = playerPlots[player.UserId] or 1
	local payload: { [string]: any } = {
		profile = profile,
		plotIndex = plotIdx,
		cashPerSec = MuseumService.getCashPerSec(profile),
		isTraining = trainingStates[player.UserId] == true,
		shop = ShopService.getSnapshot(),
		uniqueIndexCount = countDiscovered(profile.discovered),
	}
	if extra then
		for k, v in pairs(extra) do
			payload[k] = v
		end
	end
	return payload
end

local function pushState(player: Player, extra: { [string]: any }?)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	updateLeaderstats(player, profile)
	StateSync:FireClient(player, buildStatePayload(player, extra))
end

local function broadcastShop()
	local snap = ShopService.getSnapshot()
	for _, player in ipairs(Players:GetPlayers()) do
		StateSync:FireClient(player, { shop = snap })
	end
end

local function claimOpenPlot(player: Player): number
	for i = 1, #WorldBuilder.PLOT_XS do
		if plotOwners[i] == nil then
			plotOwners[i] = player
			playerPlots[player.UserId] = i
			return i
		end
	end
	playerPlots[player.UserId] = 1
	return 1
end

local function teleportToPlot(player: Player, plotIndex: number)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local plotX = WorldBuilder.PLOT_XS[plotIndex] or 0
	if hrp then
		hrp.CFrame = CFrame.new(plotX, WorldBuilder.DECK_Y + 4, WorldBuilder.PLOT_SPAWN_Z)
	end
end

-- Check GamePass ownership safely (id == 0 skips Marketplace call)
local function syncPasses(player: Player, profile: DataService.PlayerProfile)
	for passKey, passInfo in pairs(GameConfig.MONETIZATION.GamePasses) do
		if passInfo.id > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passInfo.id)
			end)
			if ok and owns then
				(profile.passes :: any)[passKey] = true
			end
		end
	end
end

-- Wire Vault Pads and Return Pad
do
	local plaza = worldFolder:FindFirstChild("CentralPlaza")
	local returnPad = plaza and plaza:FindFirstChild("ReturnToRidgePad")
	local returnPrompt = returnPad and returnPad:FindFirstChildOfClass("ProximityPrompt")
	if returnPrompt then
		returnPrompt.Triggered:Connect(function(player: Player)
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				hrp.CFrame = CFrame.new(0, WorldBuilder.DECK_Y + 4, WorldBuilder.PLAZA_SPAWN_Z)
			end
		end)
	end

	for i = 1, #WorldBuilder.PLOT_XS do
		local plotModel = getPlotModel(i)
		local cashVault = plotModel and plotModel:FindFirstChild("CashVault")
		local vaultPad = cashVault and cashVault:FindFirstChild("VaultPad") :: BasePart?
		if vaultPad then
			vaultPad.Touched:Connect(function(hit: BasePart)
				local owner = plotOwners[i]
				if not owner then
					return
				end
				local char = owner.Character
				if not char or not hit:IsDescendantOf(char) then
					return
				end
				local now = os.clock()
				if (lastVaultTouchAt[owner.UserId] or 0) + 0.6 > now then
					return
				end
				lastVaultTouchAt[owner.UserId] = now

				local profile = DataService.getProfile(owner)
				if not profile then
					return
				end
				local ok, claimed = MuseumService.claimVault(profile)
				if ok and claimed > 0 then
					syncPlotVisuals(i, owner, profile)
					pushState(owner, { toast = string.format("Collected $%s from Vault!", DrillMath.formatNumber(claimed)) })
				end
			end)
		end
	end
end

Players.PlayerAdded:Connect(function(player: Player)
	local profile = DataService.loadProfile(player)
	syncPasses(player, profile)
	local plotIndex = claimOpenPlot(player)

	-- Offline earnings (capped at 24h)
	local elapsed = math.max(0, os.time() - (profile.lastLogoutUtc or os.time()))
	local offlineCash = DrillMath.computeOfflineEarnings(MuseumService.getPlacedItems(profile), elapsed, profile.rebirths)
	if offlineCash > 0 then
		profile.vaultCash += offlineCash
	end

	syncPlotVisuals(plotIndex, player, profile)

	player.CharacterAdded:Connect(function(char)
		task.wait(0.15)
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local plotX = WorldBuilder.PLOT_XS[plotIndex] or 0
		if hrp then
			hrp.CFrame = CFrame.new(plotX, WorldBuilder.DECK_Y + 4, WorldBuilder.PLOT_SPAWN_Z)
		end
	end)

	task.defer(function()
		pushState(player, {
			offlineEarned = offlineCash,
			offlineSeconds = math.min(elapsed, GameConfig.OFFLINE_CAP_SEC),
		})
	end)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	player:SetAttribute("IsTraining", false)
	local plotIndex = playerPlots[player.UserId]
	DataService.releaseProfile(player)
	playerPlots[player.UserId] = nil
	lastDrillAt[player.UserId] = nil
	lastVaultTouchAt[player.UserId] = nil
	trainingStates[player.UserId] = nil
	if plotIndex and plotOwners[plotIndex] == player then
		plotOwners[plotIndex] = nil
		syncPlotVisuals(plotIndex, nil, nil)
	end
end)

game:BindToClose(function()
	DataService.saveAll()
end)

-- Remote: LaunchDrill
LaunchDrill.OnServerInvoke = function(player: Player, arg1: any)
	local profile = DataService.getProfile(player)
	if not profile then
		return { ok = false, message = "Profile not loaded." }
	end

	local now = os.clock()
	if (lastDrillAt[player.UserId] or 0) + GameConfig.DRILL_COOLDOWN_SEC > now then
		return { ok = false, message = "Drill rig cooling down!" }
	end

	local req = if type(arg1) == "table" then arg1 else {}
	local requestedBitId = if type(req.bitId) == "string" then req.bitId else profile.equippedBitId
	local bitDef = GameConfig.BitsById[requestedBitId]
	if not bitDef then
		bitDef = GameConfig.BitsById[profile.equippedBitId] or GameConfig.DRILL_BITS[1]
	end

	if not bitDef.infinite then
		local ownedCount = profile.bits[bitDef.id] or 0
		if ownedCount < 1 then
			bitDef = GameConfig.DRILL_BITS[1]
			profile.equippedBitId = bitDef.id
		else
			profile.bits[bitDef.id] = ownedCount - 1
			if profile.bits[bitDef.id] <= 0 then
				profile.bits[bitDef.id] = nil
				profile.equippedBitId = "rust_auger"
			else
				profile.equippedBitId = bitDef.id
			end
		end
	else
		profile.equippedBitId = bitDef.id
	end

	if #profile.finds >= GameConfig.MAX_INVENTORY_FINDS then
		return { ok = false, message = string.format("Inventory full (%d)! Sell duplicates in Museum.", GameConfig.MAX_INVENTORY_FINDS) }
	end

	lastDrillAt[player.UserId] = now

	local timingScore = if type(req.timingScore) == "number" then DrillMath.clamp(req.timingScore, 0, 1) else 0.5
	local depthMeters = DrillMath.computeDepth(
		profile.power,
		timingScore,
		bitDef,
		profile.rebirths,
		profile.passes.DoublePower
	)

	local breached = DrillMath.getBreachedStrata(depthMeters)
	local uniqueCount = countDiscovered(profile.discovered)
	local effectiveLuck = DrillMath.computeEffectiveLuck(breached, bitDef, uniqueCount, profile.passes.DoubleLuck)
	local findDef, mutDef = DrillMath.rollFind(breached, effectiveLuck, bitDef.mutationBonus)

	local isNewDiscovery = not profile.discovered[findDef.id]
	profile.discovered[findDef.id] = true
	if depthMeters > profile.bestDepth then
		profile.bestDepth = depthMeters
	end

	local findInstance: DataService.FindInstance = {
		uid = DataService.newUid(),
		findId = findDef.id,
		mutationId = mutDef.id,
		foundAt = os.time(),
	}
	table.insert(profile.finds, findInstance)

	local strataIds = {}
	local breachedSet: { [string]: boolean } = {}
	for _, s in ipairs(breached) do
		table.insert(strataIds, s.id)
		breachedSet[s.id] = true
	end

	local rollPool: { string } = {}
	for _, f in ipairs(GameConfig.FINDS) do
		if breachedSet[f.stratumId] then
			table.insert(rollPool, f.id)
		end
	end

	local oneIn = DrillMath.computeBaseOneIn(findDef.id, mutDef.id)
	local effectiveOneIn = DrillMath.computeRollOneIn(findDef.id, mutDef.id, breached, effectiveLuck, bitDef.mutationBonus)
	local mutationMult = mutDef.cashMult
	local rebirthMult = DrillMath.getRebirthMultiplier(profile.rebirths)
	local totalMult = DrillMath.computeFindMultiplier(mutDef.id, profile.rebirths)

	pushState(player)

	return {
		ok = true,
		bitId = bitDef.id,
		depth = depthMeters,
		strataIds = strataIds,
		effectiveLuck = effectiveLuck,
		oneIn = oneIn,
		effectiveOneIn = effectiveOneIn,
		mutationMult = mutationMult,
		rebirthMult = rebirthMult,
		totalMult = totalMult,
		rollPool = rollPool,
		find = findInstance,
		isNewDiscovery = isNewDiscovery,
		cashPerSec = DrillMath.computeFindCashPerSec(findDef.id, mutDef.id, profile.rebirths),
		sellValue = DrillMath.computeFindSellValue(findDef.id, mutDef.id),
	}
end

-- Remote: TrainAction
TrainAction.OnServerEvent:Connect(function(player: Player, req: any)
	if type(req) ~= "table" then
		return
	end
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local plotIndex = playerPlots[player.UserId] or 1

	if req.action == "BuyRig" then
		local ok, msg = MuseumService.buyNextRig(profile)
		if ok then
			syncPlotVisuals(plotIndex, player, profile)
		end
		pushState(player, { toast = msg })
	elseif req.action == "SelectBit" and type(req.bitId) == "string" then
		local bitDef = GameConfig.BitsById[req.bitId]
		if bitDef and (bitDef.infinite or (profile.bits[bitDef.id] or 0) > 0) then
			profile.equippedBitId = bitDef.id
			pushState(player, { toast = "Equipped " .. bitDef.name })
		end
	elseif req.action == "TeleportPlot" then
		teleportToPlot(player, plotIndex)
	end
end)

-- Remote: ShopAction
ShopAction.OnServerInvoke = function(player: Player, req: any)
	if type(req) ~= "table" then
		return { ok = false, message = "Invalid request." }
	end
	local profile = DataService.getProfile(player)
	if not profile then
		return { ok = false, message = "Profile missing." }
	end
	if req.action == "BuyBit" and type(req.bitId) == "string" then
		local qty = if type(req.qty) == "number" then req.qty else 1
		local ok, msg = ShopService.tryBuyBit(profile, req.bitId, qty)
		if ok then
			broadcastShop()
		end
		pushState(player, { toast = msg })
		return { ok = ok, message = msg }
	end
	return { ok = false, message = "Unknown shop action." }
end

-- Remote: MuseumAction
MuseumAction.OnServerInvoke = function(player: Player, req: any)
	if type(req) ~= "table" then
		return { ok = false, message = "Invalid request." }
	end
	local profile = DataService.getProfile(player)
	if not profile then
		return { ok = false, message = "Profile missing." }
	end
	local plotIndex = playerPlots[player.UserId] or 1
	local ok, msg = false, "Unknown museum action."

	if req.action == "PlaceFind" and type(req.findUid) == "string" and type(req.slotIndex) == "number" then
		ok, msg = MuseumService.placeFind(profile, req.findUid, req.slotIndex)
	elseif req.action == "RemoveFind" and type(req.slotIndex) == "number" then
		ok, msg = MuseumService.removeFind(profile, req.slotIndex)
	elseif req.action == "PlaceBest" then
		ok, msg = MuseumService.placeBest(profile)
	elseif req.action == "SellFind" and type(req.findUid) == "string" then
		ok, msg = MuseumService.sellFind(profile, req.findUid)
	elseif req.action == "SellDuplicates" then
		ok, msg = MuseumService.sellDuplicates(profile)
	elseif req.action == "UnlockSlot" then
		ok, msg = MuseumService.unlockNextSlot(profile)
	elseif req.action == "ClaimVault" then
		local claimedOk, amount = MuseumService.claimVault(profile)
		ok = claimedOk
		msg = if claimedOk then ("Collected $" .. DrillMath.formatNumber(amount)) else "Vault is empty."
	end

	if ok then
		syncPlotVisuals(plotIndex, player, profile)
	end
	pushState(player, { toast = msg })
	return { ok = ok, message = msg }
end

-- Remote: MetaAction (Rebirth, AutoDrill, Monetization hooks)
MetaAction.OnServerInvoke = function(player: Player, req: any)
	if type(req) ~= "table" then
		return { ok = false, message = "Invalid request." }
	end
	local profile = DataService.getProfile(player)
	if not profile then
		return { ok = false, message = "Profile missing." }
	end
	local plotIndex = playerPlots[player.UserId] or 1

	if req.action == "Rebirth" then
		local cost = DrillMath.getRebirthCost(profile.rebirths)
		if profile.cash < cost then
			return { ok = false, message = string.format("Need $%s Cash to Rebirth.", DrillMath.formatNumber(cost)) }
		end
		if profile.bestDepth < GameConfig.REBIRTH.minBestDepth then
			return { ok = false, message = string.format("Reach %dm Best Depth before Rebirthing.", GameConfig.REBIRTH.minBestDepth) }
		end

		profile.rebirths += 1
		profile.cash = 0
		profile.power = 0
		profile.rigTier = 1
		profile.vaultCash = 0
		profile.finds = {}
		profile.placed = {}
		profile.bits = { rust_auger = 999 }
		profile.equippedBitId = "rust_auger"

		syncPlotVisuals(plotIndex, player, profile)
		local msg = string.format("Rebirth #%d Complete! Permanent %.1fx Cash & Power!", profile.rebirths, DrillMath.getRebirthMultiplier(profile.rebirths))
		pushState(player, { toast = msg })
		return { ok = true, message = msg }

	elseif req.action == "ToggleAutoDrill" then
		local passId = GameConfig.MONETIZATION.GamePasses.AutoDrill.id
		if not profile.passes.AutoDrill then
			if passId > 0 then
				MarketplaceService:PromptGamePassPurchase(player, passId)
				return { ok = false, message = "Purchase Auto-Drill GamePass to enable!" }
			else
				return { ok = false, message = "Unlock Auto-Drill in Store (Studio Dev Hook) first!" }
			end
		end
		profile.autoDrill = not profile.autoDrill
		pushState(player)
		return { ok = true, autoDrill = profile.autoDrill }

	elseif req.action == "PromptPass" and type(req.key) == "string" then
		local passInfo = (GameConfig.MONETIZATION.GamePasses :: any)[req.key]
		if not passInfo then
			return { ok = false, message = "Unknown GamePass." }
		end
		if passInfo.id > 0 then
			MarketplaceService:PromptGamePassPurchase(player, passInfo.id)
			return { ok = true, message = "Opened Roblox Store prompt." }
		else
			-- Studio placeholder toggle when ID == 0
			(profile.passes :: any)[req.key] = not (profile.passes :: any)[req.key]
			local enabled = (profile.passes :: any)[req.key]
			local msg = string.format("[Dev Hook] %s %s!", passInfo.name, if enabled then "Activated" else "Disabled")
			pushState(player, { toast = msg })
			return { ok = true, message = msg }
		end

	elseif req.action == "PromptProduct" and type(req.key) == "string" then
		local prodInfo = (GameConfig.MONETIZATION.DevProducts :: any)[req.key]
		if not prodInfo then
			return { ok = false, message = "Unknown Product." }
		end
		if prodInfo.id > 0 then
			MarketplaceService:PromptProductPurchase(player, prodInfo.id)
			return { ok = true, message = "Opened Roblox Purchase prompt." }
		else
			if req.key == "ForceRestock" then
				ShopService.restock()
				broadcastShop()
				local msg = "[Dev Hook] Global Bit Shop Restocked!"
				pushState(player, { toast = msg })
				return { ok = true, message = msg }
			end
		end
	end

	return { ok = false, message = "Unsupported meta action." }
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, gamePassId: number, wasPurchased: boolean)
	if not wasPurchased then
		return
	end
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	for key, info in pairs(GameConfig.MONETIZATION.GamePasses) do
		if info.id == gamePassId then
			(profile.passes :: any)[key] = true
			pushState(player, { toast = info.name .. " Unlocked!" })
			break
		end
	end
end)

MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if receiptInfo.ProductId == GameConfig.MONETIZATION.DevProducts.ForceRestock.id and receiptInfo.ProductId > 0 then
		ShopService.restock()
		broadcastShop()
		pushState(player, { toast = "Forced Bit Shop Restock!" })
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

-- Main Simulation Loops
local accumTrain = 0
local accumVault = 0
local accumSave = 0

RunService.Heartbeat:Connect(function(dt: number)
	accumTrain += dt
	accumVault += dt
	accumSave += dt

	if accumTrain >= 0.5 then
		local step = accumTrain
		accumTrain = 0
		for _, player in ipairs(Players:GetPlayers()) do
			local profile = DataService.getProfile(player)
			local plotIndex = playerPlots[player.UserId]
			local plotModel = if plotIndex then getPlotModel(plotIndex) else nil
			local quarryPad = plotModel and plotModel:FindFirstChild("QuarryPad")
			local trainZone = quarryPad and quarryPad:FindFirstChild("TrainZone") :: BasePart?
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?

			local onPad = false
			local gainRate = 0
			if profile and trainZone and hrp then
				local horizDist = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(trainZone.Position.X, 0, trainZone.Position.Z)).Magnitude
				if horizDist <= 8.5 and math.abs(hrp.Position.Y - trainZone.Position.Y) <= 10 then
					onPad = true
					local rigDef = GameConfig.RigsByTier[profile.rigTier] or GameConfig.RIG_TIERS[1]
					local rebirthMult = DrillMath.getRebirthPowerMultiplier(profile.rebirths)
					local passMult = if profile.passes.DoublePower then 2 else 1
					gainRate = rigDef.powerPerSec * rebirthMult * passMult
					profile.power += gainRate * step
					updateLeaderstats(player, profile)
				end
			end

			local wasTraining = trainingStates[player.UserId] == true
			trainingStates[player.UserId] = onPad

			if player:GetAttribute("IsTraining") ~= onPad then
				player:SetAttribute("IsTraining", onPad)
			end
			if plotIndex and player:GetAttribute("TrainingPlotIndex") ~= plotIndex then
				player:SetAttribute("TrainingPlotIndex", plotIndex)
			end
			if player:GetAttribute("TrainingPowerRate") ~= gainRate then
				player:SetAttribute("TrainingPowerRate", gainRate)
			end

			if onPad or wasTraining then
				StateSync:FireClient(player, {
					power = if profile then profile.power else 0,
					isTraining = onPad,
				})
			end
		end
	end

	if accumVault >= 1.0 then
		local step = accumVault
		accumVault = 0
		if ShopService.tick() then
			broadcastShop()
		end
		for _, player in ipairs(Players:GetPlayers()) do
			local profile = DataService.getProfile(player)
			local plotIndex = playerPlots[player.UserId]
			if profile and plotIndex then
				local cps = MuseumService.getCashPerSec(profile)
				if cps > 0 then
					profile.vaultCash += cps * step
					local plotModel = getPlotModel(plotIndex)
					local cashVault = plotModel and plotModel:FindFirstChild("CashVault")
					local vaultPad = cashVault and cashVault:FindFirstChild("VaultPad")
					local vaultBb = vaultPad and vaultPad:FindFirstChild("VaultLabel")
					local vaultLbl = vaultBb and vaultBb:FindFirstChild("Label") :: TextLabel?
					if vaultLbl then
						vaultLbl.Text = string.format("VAULT: $%s (+$%s/s)", DrillMath.formatNumber(profile.vaultCash), DrillMath.formatNumber(cps))
					end
				end
				StateSync:FireClient(player, {
					vaultCash = profile.vaultCash,
					shopSecondsLeft = ShopService.getSnapshot().secondsLeft,
				})
			end
		end
	end

	if accumSave >= 45 then
		accumSave = 0
		DataService.saveAll()
	end
end)
