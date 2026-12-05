--!strict
-- Authoritative server coordinator for Drop a Drill.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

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
local trainingCooldownUntil: { [number]: number } = {}
local trainingChainHits: { [number]: number } = {}
local lastTrainingHitAt: { [number]: number } = {}
local lastTrainingChainAt: { [number]: number } = {}
local trainingPulseSeq: { [number]: number } = {}
local perfectStreaks: { [number]: number } = {}
local serverBestDepth = 0
local serverBestHolder = ""

type GlobalEventDef = {
	id: string,
	name: string,
	description: string,
	color: { number },
	depthMult: number,
	luckMult: number,
	mutBonusAdd: number,
	powerMult: number,
}

local STRATUM_EVENTS: { GlobalEventDef } = {
	{
		id = "GoldenVein",
		name = "GOLDEN VEIN SURGE",
		description = "2.5x Mutation Odds & +50% Luck",
		color = { 255, 212, 59 },
		depthMult = 1.0,
		luckMult = 1.5,
		mutBonusAdd = 0.25,
		powerMult = 1.0,
	},
	{
		id = "SeismicFracture",
		name = "SEISMIC FRACTURE",
		description = "+25% Drill Depth & +50% Quarry Power",
		color = { 255, 138, 45 },
		depthMult = 1.25,
		luckMult = 1.0,
		mutBonusAdd = 0.0,
		powerMult = 1.5,
	},
	{
		id = "VoidRift",
		name = "VOID RIFT ANOMALY",
		description = "2.0x Luck & 3.0x Mutation Odds",
		color = { 178, 88, 255 },
		depthMult = 1.0,
		luckMult = 2.0,
		mutBonusAdd = 0.35,
		powerMult = 1.0,
	},
}

local activeEvent: GlobalEventDef? = nil
local eventEndsAt = 0
local nextEventAt = os.time() + 35
local lastEventIdx = 0

type PendingGiftOffer = {
	offerId: string,
	fromUserId: number,
	fromName: string,
	findUid: string,
	expiresAt: number,
}
local pendingGifts: { [number]: PendingGiftOffer } = {}

local function isServerAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	if game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0 then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		if ok and type(rank) == "number" and rank >= 250 then
			return true
		end
	end
	return false
end

local function getActiveEventSnapshot(): { [string]: any }?
	if not activeEvent then
		return nil
	end
	local rem = math.max(0, eventEndsAt - os.time())
	if rem <= 0 then
		return nil
	end
	return {
		id = activeEvent.id,
		name = activeEvent.name,
		description = activeEvent.description,
		color = activeEvent.color,
		secondsLeft = rem,
	}
end

local function triggerGlobalEvent(eventId: string, durationSec: number?, triggeredByName: string?): boolean
	local chosen: GlobalEventDef? = nil
	for idx, ev in ipairs(STRATUM_EVENTS) do
		if ev.id == eventId then
			chosen = ev
			lastEventIdx = idx
			break
		end
	end
	if not chosen then
		return false
	end
	activeEvent = chosen
	eventEndsAt = os.time() + (durationSec or 90)
	local snap = getActiveEventSnapshot()
	local prefix = if triggeredByName and triggeredByName ~= "" then (triggeredByName .. " triggered ") else ""
	for _, p in ipairs(Players:GetPlayers()) do
		StateSync:FireClient(p, {
			activeEvent = snap,
			eventStarted = snap,
			toast = if prefix ~= "" then (prefix .. chosen.name .. "!") else nil,
		})
	end
	return true
end

local function computeTrainingPowerRate(profile: DataService.PlayerProfile): number
	local rigDef = GameConfig.RigsByTier[profile.rigTier] or GameConfig.RIG_TIERS[1]
	local rebirthMult = DrillMath.getRebirthPowerMultiplier(profile.rebirths)
	local passMult = if profile.passes.DoublePower then 2 else 1
	local evPowerMult = if activeEvent then activeEvent.powerMult else 1.0
	return rigDef.powerPerSec * rebirthMult * passMult * evPowerMult
end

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

local function syncHeldVisual(player: Player, profile: DataService.PlayerProfile?)
	local heldUid = if profile and type(profile.heldUid) == "string" then profile.heldUid else ""
	if player:GetAttribute("HeldFindUid") ~= heldUid then
		player:SetAttribute("HeldFindUid", heldUid)
	end

	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("HeldRelicModel")
	if old then
		old:Destroy()
	end

	if trainingStates[player.UserId] == true or not profile or heldUid == "" then
		return
	end

	local findInst: DataService.FindInstance? = nil
	for _, f in ipairs(profile.finds) do
		if f.uid == heldUid then
			findInst = f
			break
		end
	end
	if not findInst then
		return
	end

	local head = (char:FindFirstChild("Head") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not head then
		return
	end

	local heldModel = ModelFactory.buildHeldFindModel(findInst.findId, findInst.mutationId, findInst.sizeId)
	heldModel.Name = "HeldRelicModel"
	heldModel.Parent = char

	local primary = heldModel.PrimaryPart
	if primary then
		heldModel:PivotTo(head.CFrame * CFrame.new(0, head.Size.Y * 0.5 + 0.7, 0) * CFrame.Angles(0, 0, math.rad(90)))
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = head
		wc.Part1 = primary
		wc.Parent = primary
	end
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

local function updateGlassCase(pModel: Model, unlocked: boolean, requiredHeight: number?, requiredSpan: number?): number
	local glassCase = pModel:FindFirstChild("GlassCase") :: Model?
	if not glassCase then
		return 4.8
	end
	local defaultH = (glassCase:GetAttribute("DefaultHeight") :: number?) or 4.8
	local caseH = math.max(defaultH, requiredHeight or defaultH)
	local cx = (glassCase:GetAttribute("CenterX") :: number?) or 0
	local cz = (glassCase:GetAttribute("CenterZ") :: number?) or 0
	local baseY = (glassCase:GetAttribute("BaseY") :: number?) or 0
	local halfSpan = math.max(2.12, (requiredSpan or 4.24) * 0.5)
	local paneW = halfSpan * 2 - 0.12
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

	local topBarSpecs = {
		{ pos = Vector3.new(0, topY, -halfSpan), size = Vector3.new(halfSpan * 2 + 0.16, 0.16, 0.16) },
		{ pos = Vector3.new(0, topY, halfSpan), size = Vector3.new(halfSpan * 2 + 0.16, 0.16, 0.16) },
		{ pos = Vector3.new(-halfSpan, topY, 0), size = Vector3.new(0.16, 0.16, halfSpan * 2 + 0.16) },
		{ pos = Vector3.new(halfSpan, topY, 0), size = Vector3.new(0.16, 0.16, halfSpan * 2 + 0.16) },
	}
	for bIdx, spec in ipairs(topBarSpecs) do
		local bar = glassCase:FindFirstChild("TopBar_" .. bIdx) :: BasePart?
		if bar then
			bar.Size = spec.size
			bar.CFrame = CFrame.new(cx + spec.pos.X, spec.pos.Y, cz + spec.pos.Z)
		end
	end

	local sidePanes = {
		{ name = "GlassPane_Front", size = Vector3.new(paneW, caseH, 0.10), off = Vector3.new(0, midY, halfSpan) },
		{ name = "GlassPane_Back", size = Vector3.new(paneW, caseH, 0.10), off = Vector3.new(0, midY, -halfSpan) },
		{ name = "GlassPane_Left", size = Vector3.new(0.10, caseH, paneW), off = Vector3.new(-halfSpan, midY, 0) },
		{ name = "GlassPane_Right", size = Vector3.new(0.10, caseH, paneW), off = Vector3.new(halfSpan, midY, 0) },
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
		topPane.Size = Vector3.new(paneW, 0.10, paneW)
		topPane.CFrame = CFrame.new(cx, topY + 0.04, cz)
		topPane.Color = paneColor
		topPane.Transparency = paneTransp
	end

	return caseH
end

local function rebuildQuarryRigVisuals(boulderHolder: Instance, boulder: BasePart, rigTier: number, rigDef: GameConfig.RigTierDef)
	local oldAcc = boulderHolder:FindFirstChild("QuarryRigAccents")
	if oldAcc then
		oldAcc:Destroy()
	end
	if rigTier <= 1 then
		return
	end
	local acc = Instance.new("Model")
	acc.Name = "QuarryRigAccents"
	acc.Parent = boulderHolder

	local center = boulder.Position
	local halfXZ = boulder.Size.X * 0.5
	local halfY = boulder.Size.Y * 0.5

	local function addPart(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?, transp: number?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		if shape then
			p.Shape = shape
		end
		p.Transparency = transp or 0
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		p.Parent = acc
		return p
	end

	if rigTier >= 2 and rigTier <= 3 then
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5) + math.pi * 0.25
			addPart(
				"Clamp_" .. i,
				Vector3.new(0.7, boulder.Size.Y * 0.55, 0.45),
				CFrame.new(center) * CFrame.Angles(0, a, 0) * CFrame.new(0, -halfY * 0.2, halfXZ + 0.12),
				rigDef.accentColor,
				Enum.Material.Metal,
				nil,
				0
			)
		end
	elseif rigTier == 4 then
		for i = 1, 2 do
			local a = (i - 1) * math.pi * 0.5
			addPart(
				"MagmaSeam_" .. i,
				Vector3.new(boulder.Size.X + 0.18, 0.32, boulder.Size.Z * 0.26),
				CFrame.new(center) * CFrame.Angles(0, a, 0),
				rigDef.accentColor,
				Enum.Material.Neon,
				nil,
				0.1
			)
		end
	elseif rigTier >= 5 then
		local spikeCount = if rigTier >= 7 then 6 else 4
		for i = 1, spikeCount do
			local a = (i - 1) * (math.pi * 2 / spikeCount)
			local isVoid = rigTier >= 8
			addPart(
				"OreSpire_" .. i,
				Vector3.new(0.55, 1.9 + (rigTier - 5) * 0.35, 0.55),
				CFrame.new(center) * CFrame.Angles(0, a, 0) * CFrame.new(0, halfY * 0.45, halfXZ + (if isVoid then 0.95 else 0.15)) * CFrame.Angles(math.rad(28), 0, 0),
				if rigTier >= 8 and i % 2 == 0 then rigDef.color else rigDef.accentColor,
				Enum.Material.Neon,
				nil,
				if rigTier >= 8 then 0.12 else 0.05
			)
		end
		for s = 1, 10 do
			local a = (s - 1) * (math.pi * 2 / 10)
			local r = halfXZ + 1.25
			addPart(
				"CrownRing_" .. s,
				Vector3.new(r * 0.65, 0.18, 0.22),
				CFrame.new(center + Vector3.new(0, halfY + 0.85, 0)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, r),
				rigDef.accentColor,
				Enum.Material.Neon,
				nil,
				0.2
			)
		end
		if rigTier >= 8 then
			for s = 1, 10 do
				local a = (s - 1) * (math.pi * 2 / 10)
				local r = halfXZ + 1.55
				addPart(
					"VoidRing_" .. s,
					Vector3.new(r * 0.65, 0.18, 0.22),
					CFrame.new(center) * CFrame.Angles(math.rad(24), a, math.rad(-18)) * CFrame.new(0, 0, r),
					rigDef.color,
					Enum.Material.Neon,
					nil,
					0.18
				)
			end
		end
	end

	if rigTier >= 4 then
		local light = Instance.new("PointLight")
		light.Name = "RigGlow"
		light.Color = rigDef.accentColor
		light.Range = 14 + rigTier
		light.Brightness = 1.1 + (rigTier - 4) * 0.25
		light.Parent = boulder
	end
	if rigTier >= 7 then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "RigSparkles"
		pe.Rate = if rigTier >= 8 then 18 else 12
		pe.Speed = NumberRange.new(1.5, 3.8)
		pe.Lifetime = NumberRange.new(0.9, 1.6)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		pe.Color = ColorSequence.new(rigDef.accentColor, rigDef.color)
		pe.Parent = boulder
	end
end

local function ensureTrophyPedestal(plotModel: Model): Model?
	local existing = plotModel:FindFirstChild("TrophyPedestal")
	if existing and existing:IsA("Model") then
		return existing
	end
	local plotFloor = plotModel:FindFirstChild("PlotFloor") :: BasePart?
	if not plotFloor then
		return nil
	end
	local quarryPad = plotModel:FindFirstChild("QuarryPad")
	local qRef = quarryPad and (quarryPad:FindFirstChild("PadBase") or quarryPad:FindFirstChildOfClass("BasePart")) :: BasePart?
	local qZ = if qRef then qRef.Position.Z else (plotFloor.Position.Z + 23.5)
	local floorTopY = plotFloor.Position.Y + plotFloor.Size.Y * 0.5
	local cx = plotFloor.Position.X
	local cz = qZ - 8.5

	local trophy = Instance.new("Model")
	trophy.Name = "TrophyPedestal"

	local function addCyl(name: string, h: number, diam: number, yMid: number, color: Color3, mat: Enum.Material, transp: number?)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(h, diam, diam)
		p.CFrame = CFrame.new(cx, yMid, cz) * CFrame.Angles(0, 0, math.rad(90))
		p.Color = color
		p.Material = mat
		p.Transparency = transp or 0
		p.Anchored = true
		p.CanCollide = transp == nil
		p.CanQuery = false
		p.CastShadow = transp == nil
		p.Parent = trophy
		return p
	end

	addCyl("TrophyBaseStep", 0.7, 7.6, floorTopY + 0.35, Color3.fromRGB(36, 38, 48), Enum.Material.Slate, nil)
	local plinth = addCyl("TrophyPlinth", 1.8, 5.8, floorTopY + 1.6, Color3.fromRGB(52, 54, 68), Enum.Material.Marble, nil)
	addCyl("TrophyGoldTrim", 0.24, 6.1, floorTopY + 2.42, Color3.fromRGB(255, 210, 58), Enum.Material.Neon, nil)
	addCyl("SpotlightBeam", 12.0, 5.2, floorTopY + 8.5, Color3.fromRGB(255, 226, 120), Enum.Material.Neon, 0.88)

	local spotLight = Instance.new("PointLight")
	spotLight.Name = "TrophyLight"
	spotLight.Color = Color3.fromRGB(255, 224, 125)
	spotLight.Range = 20
	spotLight.Brightness = 1.6
	spotLight.Parent = plinth

	local bb = Instance.new("BillboardGui")
	bb.Name = "TrophyLabel"
	bb.Size = UDim2.fromOffset(270, 68)
	bb.StudsOffset = Vector3.new(0, 7.8, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 120
	bb.Parent = plinth

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.BorderSizePixel = 0
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 220, 85)
	lbl.Text = "★ #1 TROPHY PEDESTAL ★"
	lbl.Parent = bb
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingBottom = UDim.new(0, 2)
	pad.Parent = lbl
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(0, 0, 0)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = lbl

	trophy.Parent = plotModel
	return trophy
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
			local boulderH = scale * 0.85
			boulder.Size = Vector3.new(scale, boulderH, scale)
			local pos = boulder.Position
			boulder.CFrame = CFrame.new(pos.X, WorldBuilder.DECK_Y + 1.15 + boulderH * 0.5, pos.Z)
			rebuildQuarryRigVisuals(boulderHolder, boulder, rigTier, rigDef)
			local prompt = boulder:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				prompt:Destroy()
			end
		end
	end

	-- Vault Label (exact amount is rendered client-side only for the plot owner)
	local cashVault = plotModel:FindFirstChild("CashVault")
	local vaultPad = cashVault and cashVault:FindFirstChild("VaultPad")
	local vaultBb = vaultPad and vaultPad:FindFirstChild("VaultLabel")
	local vaultLbl = vaultBb and vaultBb:FindFirstChild("Label") :: TextLabel?
	if vaultLbl then
		vaultLbl.Text = "VAULT"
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
			local requiredSpan: number? = nil

			if findInst and unlocked then
				local findDef = GameConfig.FindsById[findInst.findId]
				local mutDef = GameConfig.MUTATIONS[findInst.mutationId] or GameConfig.MUTATIONS.Normal
				local sizeId = findInst.sizeId or "Normal"
				local sizeDef = DrillMath.getSizeDef(sizeId)
				if base and findDef then
					local originCF = CFrame.new(base.Position + Vector3.new(0, base.Size.Y * 0.5 + 0.25, 0))
					local disp = ModelFactory.buildFindModel(findInst.findId, findInst.mutationId, originCF, sizeId)
					disp.Name = "DisplayFind"
					disp.Parent = pModel
					local ext = disp:GetExtentsSize()
					requiredHeight = ext.Y + 1.0
					requiredSpan = math.max(ext.X, ext.Z) + 0.9
				end
				if slotLbl and findDef and profile then
					local cps = DrillMath.computeFindCashPerSec(findInst.findId, findInst.mutationId, profile.rebirths, sizeId)
					local mult = DrillMath.computeFindMultiplier(findInst.mutationId, profile.rebirths, sizeId)
					local sizePrefix = if sizeId ~= "Normal" then (sizeDef.name .. " ") else ""
					local mutPrefix = if findInst.mutationId ~= "Normal" then (mutDef.name .. " ") else ""
					local wtText = if findInst.weightKg then (" • " .. DrillMath.formatWeight(findInst.weightKg)) else ""
					slotLbl.Text = string.format("%s%s%s\n$%s/s (%s)%s", sizePrefix, mutPrefix, findDef.name, DrillMath.formatNumber(cps), DrillMath.formatMultiplier(mult), wtText)
					slotLbl.TextColor3 = if findInst.mutationId ~= "Normal" then mutDef.color else sizeDef.color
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

			local caseH = updateGlassCase(pModel :: Model, unlocked, requiredHeight, requiredSpan)
			if labelBb then
				labelBb.StudsOffset = Vector3.new(0, caseH + 2.1, 0)
			end
		end
	end

	-- Centerpiece Trophy Pedestal (showcases owner's #1 highest-income find at 1.45x scale)
	local trophy = ensureTrophyPedestal(plotModel)
	if trophy then
		local oldTrophyDisp = trophy:FindFirstChild("TrophyDisplay")
		if oldTrophyDisp then
			oldTrophyDisp:Destroy()
		end
		local plinth = trophy:FindFirstChild("TrophyPlinth") :: BasePart?
		local trophyBb = plinth and plinth:FindFirstChild("TrophyLabel") :: BillboardGui?
		local trophyLbl = trophyBb and trophyBb:FindFirstChild("Label") :: TextLabel?

		local bestInst: DataService.FindInstance? = nil
		local bestCps = -1
		if profile then
			local rebirths = profile.rebirths
			for _, uid in pairs(profile.placed) do
				local item = findsByUid[uid]
				if item then
					local cps = DrillMath.computeFindCashPerSec(item.findId, item.mutationId, rebirths, item.sizeId)
					if cps > bestCps then
						bestCps = cps
						bestInst = item
					end
				end
			end
			if not bestInst then
				for _, item in ipairs(profile.finds) do
					local cps = DrillMath.computeFindCashPerSec(item.findId, item.mutationId, rebirths, item.sizeId)
					if cps > bestCps then
						bestCps = cps
						bestInst = item
					end
				end
			end
		end

		if bestInst and plinth and profile then
			local findDef = GameConfig.FindsById[bestInst.findId]
			local mutDef = GameConfig.MUTATIONS[bestInst.mutationId] or GameConfig.MUTATIONS.Normal
			local sizeId = bestInst.sizeId or "Normal"
			local sizeDef = DrillMath.getSizeDef(sizeId)
			local originCF = CFrame.new(plinth.Position + Vector3.new(0, plinth.Size.X * 0.5 + 0.15, 0))
			local disp = ModelFactory.buildFindModel(bestInst.findId, bestInst.mutationId, originCF, sizeId)
			disp.Name = "TrophyDisplay"
			local showcaseScale = math.clamp(1.45 / math.max(1, sizeDef.visualScale * 0.65), 1.15, 1.55)
			disp.WorldPivot = originCF
			disp:ScaleTo(disp:GetScale() * showcaseScale)
			disp.Parent = trophy
			if trophyLbl and findDef then
				local oneIn = DrillMath.computeBaseOneIn(bestInst.findId, bestInst.mutationId, sizeId)
				local sizePrefix = if sizeId ~= "Normal" then (string.upper(sizeDef.name) .. " ") else ""
				local mutPrefix = if bestInst.mutationId ~= "Normal" then (string.upper(mutDef.name) .. " ") else ""
				trophyLbl.Text = string.format(
					"★ #1 TROPHY ★\n%s%s%s\n%s • $%s/s",
					sizePrefix,
					mutPrefix,
					findDef.name,
					DrillMath.formatOneIn(oneIn),
					DrillMath.formatNumber(bestCps)
				)
				trophyLbl.TextColor3 = if bestInst.mutationId ~= "Normal" then mutDef.color else Color3.fromRGB(255, 220, 85)
			end
		elseif trophyLbl then
			trophyLbl.Text = "★ #1 TROPHY PEDESTAL ★\nUnearth a find to showcase!"
			trophyLbl.TextColor3 = Color3.fromRGB(255, 220, 85)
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
		perfectStreak = perfectStreaks[player.UserId] or 0,
		museumSetBonus = MuseumService.getSetBonus(profile),
		activeEvent = getActiveEventSnapshot(),
		isAdmin = isServerAdmin(player),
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

local function broadcastShop(isRestock: boolean?)
	local snap = ShopService.getSnapshot()
	local featuredName: string? = nil
	if isRestock then
		for i = #GameConfig.DRILL_BITS, 1, -1 do
			local b = GameConfig.DRILL_BITS[i]
			if b.order >= 5 and (snap.stock[b.id] or 0) > 0 then
				featuredName = b.name
				break
			end
		end
	end
	for _, player in ipairs(Players:GetPlayers()) do
		StateSync:FireClient(player, {
			shop = snap,
			shopRestocked = isRestock == true,
			featuredBitName = featuredName,
		})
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
					pushState(owner, { toast = string.format("Collected $%s from Vault!", DrillMath.formatNumber(claimed)), sfx = "VaultCash" })
				end
			end)
		end
	end
end

local joiningUsers: { [number]: boolean } = {}

local function onPlayerAdded(player: Player)
	local userId = player.UserId
	if joiningUsers[userId] or DataService.getProfile(player) then
		return
	end
	joiningUsers[userId] = true

	local profile = DataService.loadProfile(player)
	if not player.Parent then
		DataService.releaseProfile(player)
		joiningUsers[userId] = nil
		return
	end
	syncPasses(player, profile)
	local plotIndex = claimOpenPlot(player)
	player:SetAttribute("EquippedBitId", profile.equippedBitId)
	if profile.bestDepth > serverBestDepth then
		serverBestDepth = profile.bestDepth
		serverBestHolder = player.DisplayName
	end

	-- Offline earnings (capped at 24h)
	local elapsed = math.max(0, os.time() - (profile.lastLogoutUtc or os.time()))
	local offlineCash = DrillMath.computeOfflineEarnings(MuseumService.getPlacedItems(profile), elapsed, profile.rebirths)
	if offlineCash > 0 then
		profile.vaultCash += offlineCash
	end

	syncPlotVisuals(plotIndex, player, profile)

	local function setupCharacter(char: Model)
		task.wait(0.15)
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local plotX = WorldBuilder.PLOT_XS[plotIndex] or 0
		if hrp then
			hrp.CFrame = CFrame.new(plotX, WorldBuilder.DECK_Y + 4, WorldBuilder.PLOT_SPAWN_Z)
			local giftPrompt = hrp:FindFirstChild("ReceiveGiftPrompt") :: ProximityPrompt?
			if not giftPrompt then
				giftPrompt = Instance.new("ProximityPrompt")
				giftPrompt.Name = "ReceiveGiftPrompt"
				giftPrompt.ActionText = "Gift Held Find"
				giftPrompt.ObjectText = player.DisplayName
				giftPrompt.MaxActivationDistance = 10
				giftPrompt.RequiresLineOfSight = false
				giftPrompt.HoldDuration = 0.25
				giftPrompt.Enabled = true
				giftPrompt.Parent = hrp
			end
		end
		task.wait(0.1)
		local p = DataService.getProfile(player)
		if p then
			syncHeldVisual(player, p)
		end
	end

	player.CharacterAdded:Connect(setupCharacter)
	if player.Character then
		task.spawn(setupCharacter, player.Character)
	end

	player.Chatted:Connect(function(msg: string)
		if not isServerAdmin(player) then
			return
		end
		local trimmed = string.gsub(msg, "^%s*(.-)%s*$", "%1")
		if trimmed == "/restock" then
			ShopService.restock()
			broadcastShop(true)
			pushState(player, { toast = "[Admin] Bit Shop restocked!" })
		elseif string.sub(trimmed, 1, 7) == "/event " then
			local evId = string.gsub(string.sub(trimmed, 8), "^%s*(.-)%s*$", "%1")
			if not triggerGlobalEvent(evId, 90, player.DisplayName) then
				pushState(player, { toast = "Unknown event: " .. evId .. " (GoldenVein / SeismicFracture / VoidRift)" })
			end
		end
	end)

	task.defer(function()
		pushState(player, {
			offlineEarned = offlineCash,
			offlineSeconds = math.min(elapsed, GameConfig.OFFLINE_CAP_SEC),
		})
	end)
	joiningUsers[userId] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existingPlayer in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existingPlayer)
end

Players.PlayerRemoving:Connect(function(player: Player)
	joiningUsers[player.UserId] = nil
	player:SetAttribute("IsTraining", false)
	local plotIndex = playerPlots[player.UserId]
	DataService.releaseProfile(player)
	playerPlots[player.UserId] = nil
	lastDrillAt[player.UserId] = nil
	lastVaultTouchAt[player.UserId] = nil
	trainingStates[player.UserId] = nil
	trainingCooldownUntil[player.UserId] = nil
	trainingChainHits[player.UserId] = nil
	lastTrainingHitAt[player.UserId] = nil
	lastTrainingChainAt[player.UserId] = nil
	trainingPulseSeq[player.UserId] = nil
	perfectStreaks[player.UserId] = nil
	pendingGifts[player.UserId] = nil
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

	if #profile.finds >= GameConfig.MAX_INVENTORY_FINDS then
		return { ok = false, message = string.format("Inventory full (%d)! Sell duplicates in Museum.", GameConfig.MAX_INVENTORY_FINDS) }
	end

	local req = if type(arg1) == "table" then arg1 else {}
	local requestedBitId = if type(req.bitId) == "string" then req.bitId else profile.equippedBitId
	local bitDef = GameConfig.BitsById[requestedBitId]
	if not bitDef then
		bitDef = GameConfig.BitsById[profile.equippedBitId] or GameConfig.DRILL_BITS[1]
	end

	local autoEquipToast: string? = nil
	if not bitDef.infinite then
		local ownedCount = profile.bits[bitDef.id] or 0
		if ownedCount < 1 then
			local fallbackId = if profile.autoEquipBestBit ~= false
				then ShopService.getBestOwnedStandardBitId(profile)
				else "rust_auger"
			bitDef = GameConfig.BitsById[fallbackId] or GameConfig.DRILL_BITS[1]
			if not bitDef.infinite then
				local fallbackOwned = profile.bits[bitDef.id] or 0
				profile.bits[bitDef.id] = fallbackOwned - 1
				if (profile.bits[bitDef.id] or 0) <= 0 then
					profile.bits[bitDef.id] = nil
					_, autoEquipToast = ShopService.resolvePostDepletionBit(profile, bitDef.id)
				else
					profile.equippedBitId = bitDef.id
				end
			else
				profile.equippedBitId = bitDef.id
			end
		else
			profile.bits[bitDef.id] = ownedCount - 1
			if profile.bits[bitDef.id] <= 0 then
				profile.bits[bitDef.id] = nil
				_, autoEquipToast = ShopService.resolvePostDepletionBit(profile, bitDef.id)
			else
				profile.equippedBitId = bitDef.id
			end
		end
	else
		profile.equippedBitId = bitDef.id
	end

	lastDrillAt[player.UserId] = now
	player:SetAttribute("EquippedBitId", profile.equippedBitId)

	local timingScore = if type(req.timingScore) == "number" then DrillMath.clamp(req.timingScore, 0, 1) else 0.5
	local newStreak = if timingScore >= 0.99 then ((perfectStreaks[player.UserId] or 0) + 1) else 0
	perfectStreaks[player.UserId] = newStreak
	local isOverdrive = newStreak >= 3
	local isSupercharged = DrillMath.rollSuperchargedCrit(timingScore, newStreak)

	local ev = activeEvent
	local evDepthMult = if ev then ev.depthMult else 1.0
	local evLuckMult = if ev then ev.luckMult else 1.0
	local evMutAdd = if ev then ev.mutBonusAdd else 0.0

	local baseDepth = DrillMath.computeDepth(
		profile.power,
		timingScore,
		bitDef,
		profile.rebirths,
		profile.passes.DoublePower
	) + (bitDef.bonusStartDepth or 0)
	local odDepthMult = if isOverdrive then 1.15 else 1.0
	local critDepthMult = if isSupercharged then 1.35 else 1.0
	local depthMeters = math.floor(DrillMath.clamp(baseDepth * evDepthMult * odDepthMult * critDepthMult, 1, GameConfig.MAX_DEPTH) + 0.5)

	local breached = DrillMath.getBreachedStrata(depthMeters)
	local uniqueCount = countDiscovered(profile.discovered)
	local setBonus = MuseumService.getSetBonus(profile)
	local milestoneLuckBonus = DrillMath.getDepthMilestoneLuckBonus(profile.claimedDepthMilestones)
	local baseLuck = DrillMath.computeEffectiveLuck(breached, bitDef, uniqueCount, profile.passes.DoubleLuck)
	local odLuckMult = if isOverdrive then 1.25 else 1.0
	local effectiveLuck = baseLuck * (1 + setBonus.luckBonus + milestoneLuckBonus) * evLuckMult * odLuckMult
	local totalMutBonus = bitDef.mutationBonus + evMutAdd + (if isSupercharged then 0.15 else 0)
	local findDef, mutDef = DrillMath.rollFind(breached, effectiveLuck, totalMutBonus)
	if bitDef.guaranteedMutation == true and mutDef.id == "Normal" then
		mutDef = DrillMath.rollMutationForced(totalMutBonus)
	end
	local sizeDef, weightKg = DrillMath.rollSize(effectiveLuck, bitDef.guaranteedMinSize)

	local prevBestDepth = profile.bestDepth
	local prevServerBest = serverBestDepth
	local prevServerHolder = serverBestHolder

	local isNewDiscovery = not profile.discovered[findDef.id]
	profile.discovered[findDef.id] = true
	if depthMeters > profile.bestDepth then
		profile.bestDepth = depthMeters
	end
	if depthMeters > serverBestDepth then
		serverBestDepth = depthMeters
		serverBestHolder = player.DisplayName
	end

	local findInstance: DataService.FindInstance = {
		uid = DataService.newUid(),
		findId = findDef.id,
		mutationId = mutDef.id,
		sizeId = sizeDef.id,
		weightKg = weightKg,
		foundAt = os.time(),
	}
	table.insert(profile.finds, findInstance)

	-- Auto-claim newly unlocked Depth Milestones & Index Tier Perks
	local unlockedMilestones: { string } = {}
	for _, m in ipairs(GameConfig.DEPTH_MILESTONES) do
		if profile.bestDepth >= m.depth and not profile.claimedDepthMilestones[m.id] then
			profile.claimedDepthMilestones[m.id] = true
			profile.cash += m.rewardCash
			if m.rewardBitId and (m.rewardBitQty or 0) > 0 then
				profile.bits[m.rewardBitId] = (profile.bits[m.rewardBitId] or 0) + (m.rewardBitQty :: number)
			end
			table.insert(unlockedMilestones, m.label .. " (" .. DrillMath.formatMeters(m.depth) .. ")")
		end
	end
	local newUniqueCount = countDiscovered(profile.discovered)
	for _, tierRew in ipairs(GameConfig.INDEX_TIER_REWARDS) do
		if newUniqueCount >= tierRew.count and not profile.claimedIndexRewards[tierRew.id] then
			profile.claimedIndexRewards[tierRew.id] = true
			profile.cash += tierRew.rewardCash
			profile.bits[tierRew.rewardBitId] = (profile.bits[tierRew.rewardBitId] or 0) + tierRew.rewardBitQty
			table.insert(unlockedMilestones, "Index " .. tierRew.count .. "/" .. #GameConfig.FINDS)
		end
	end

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

	local oneIn = DrillMath.computeBaseOneIn(findDef.id, mutDef.id, sizeDef.id)
	local effectiveOneIn = DrillMath.computeRollOneIn(findDef.id, mutDef.id, breached, effectiveLuck, totalMutBonus)
	local mutationMult = mutDef.cashMult
	local rebirthMult = DrillMath.getRebirthMultiplier(profile.rebirths)
	local totalMult = DrillMath.computeFindMultiplier(mutDef.id, profile.rebirths, sizeDef.id)

	local plotIdx = playerPlots[player.UserId]
	if plotIdx then
		syncPlotVisuals(plotIdx, player, profile)
	end
	pushState(player)

	if findDef.rarity == "Legendary" or findDef.rarity == "Mythic" or mutDef.id == "Void" or sizeDef.id == "Colossal" then
		local sizePrefix = if sizeDef.id ~= "Normal" then ("[" .. sizeDef.name .. "] ") else ""
		local mutPrefix = if mutDef.id ~= "Normal" then ("[" .. mutDef.name .. "] ") else ""
		local msg = string.format("%s unearthed %s%s%s (%s)!", player.DisplayName, sizePrefix, mutPrefix, findDef.name, DrillMath.formatOneIn(oneIn))
		local annColor = if sizeDef.id == "Colossal" then { 255, 85, 135 } elseif mutDef.id == "Void" then { 175, 75, 255 } elseif findDef.rarity == "Mythic" then { 255, 75, 115 } else { 255, 185, 45 }
		for _, other in ipairs(Players:GetPlayers()) do
			StateSync:FireClient(other, {
				announcement = msg,
				announcementColor = annColor,
			})
		end
	end

	return {
		ok = true,
		bitId = bitDef.id,
		autoEquipToast = autoEquipToast,
		depth = depthMeters,
		prevBestDepth = prevBestDepth,
		serverBestDepth = prevServerBest,
		serverBestHolder = prevServerHolder,
		perfectStreak = newStreak,
		isOverdrive = isOverdrive,
		isSupercharged = isSupercharged,
		sizeId = sizeDef.id,
		weightKg = weightKg,
		unlockedMilestones = unlockedMilestones,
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
		cashPerSec = DrillMath.computeFindCashPerSec(findDef.id, mutDef.id, profile.rebirths, sizeDef.id),
		sellValue = DrillMath.computeFindSellValue(findDef.id, mutDef.id, sizeDef.id),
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
	local userId = player.UserId
	local plotIndex = playerPlots[userId] or 1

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
			player:SetAttribute("EquippedBitId", profile.equippedBitId)
			pushState(player, { toast = "Equipped " .. bitDef.name })
		end
	elseif req.action == "TeleportPlot" then
		if trainingStates[userId] then
			trainingStates[userId] = false
			trainingChainHits[userId] = 0
			trainingCooldownUntil[userId] = os.clock() + 0.8
			player:SetAttribute("IsTraining", false)
			player:SetAttribute("TrainingPowerRate", 0)
			syncHeldVisual(player, profile)
			StateSync:FireClient(player, { isTraining = false })
		end
		teleportToPlot(player, plotIndex)
	elseif req.action == "TeleportBitShop" then
		if trainingStates[userId] then
			trainingStates[userId] = false
			trainingChainHits[userId] = 0
			trainingCooldownUntil[userId] = os.clock() + 0.8
			player:SetAttribute("IsTraining", false)
			player:SetAttribute("TrainingPowerRate", 0)
			syncHeldVisual(player, profile)
			StateSync:FireClient(player, { isTraining = false })
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			hrp.CFrame = WorldBuilder.getBitShopFrontCFrame(worldFolder)
		end
	elseif req.action == "LeaveTraining" then
		trainingCooldownUntil[userId] = os.clock() + GameConfig.TRAINING_MINIGAME.reentryCooldownSec
		trainingStates[userId] = false
		trainingChainHits[userId] = 0
		player:SetAttribute("IsTraining", false)
		player:SetAttribute("TrainingPowerRate", 0)
		syncHeldVisual(player, profile)
		StateSync:FireClient(player, { isTraining = false })
	elseif req.action == "MinigameHit" then
		if trainingStates[userId] ~= true then
			return
		end
		local now = os.clock()
		if now - (lastTrainingHitAt[userId] or 0) < GameConfig.TRAINING_MINIGAME.minHitIntervalSec then
			return
		end
		local rawHit = tonumber(req.hitIndex)
		if not rawHit then
			return
		end
		local hitIndex = math.floor(rawHit)
		local chainLen = GameConfig.TRAINING_MINIGAME.chainLength
		if hitIndex < 1 or hitIndex > chainLen then
			return
		end
		if hitIndex == 1 then
			if now - (lastTrainingChainAt[userId] or 0) < GameConfig.TRAINING_MINIGAME.minChainIntervalSec then
				return
			end
			trainingChainHits[userId] = 1
		elseif hitIndex == (trainingChainHits[userId] or 0) + 1 then
			trainingChainHits[userId] = hitIndex
		else
			return
		end

		lastTrainingHitAt[userId] = now
		local gainRate = computeTrainingPowerRate(profile)
		local seq = (trainingPulseSeq[userId] or 0) + 1
		trainingPulseSeq[userId] = seq

		if hitIndex < chainLen then
			local chipPower = DrillMath.computeTrainingMinigamePower(gainRate, 1, GameConfig.TRAINING_MINIGAME.chipSecondsPerHit)
			profile.power += chipPower
			updateLeaderstats(player, profile)
			player:SetAttribute("TrainingHitPulse", string.format("%d|Chip|1|%d", seq, chipPower))
			StateSync:FireClient(player, {
				power = profile.power,
				trainingHit = {
					hitIndex = hitIndex,
					isChainComplete = false,
					powerAwarded = chipPower,
					tierId = "Chip",
					tierName = "CRACK!",
					multiplier = 1,
					color = { 255, 205, 72 },
				},
			})
		else
			trainingChainHits[userId] = 0
			lastTrainingChainAt[userId] = now
			local tier = DrillMath.rollTrainingBonusTier()
			local bonusPower = DrillMath.computeTrainingMinigamePower(gainRate, tier.multiplier, GameConfig.TRAINING_MINIGAME.baseChainSeconds)
			profile.power += bonusPower
			updateLeaderstats(player, profile)
			player:SetAttribute("TrainingHitPulse", string.format("%d|%s|%d|%d", seq, tier.id, tier.multiplier, bonusPower))
			StateSync:FireClient(player, {
				power = profile.power,
				trainingHit = {
					hitIndex = hitIndex,
					isChainComplete = true,
					powerAwarded = bonusPower,
					tierId = tier.id,
					tierName = tier.name,
					multiplier = tier.multiplier,
					color = {
						math.floor(tier.color.R * 255 + 0.5),
						math.floor(tier.color.G * 255 + 0.5),
						math.floor(tier.color.B * 255 + 0.5),
					},
				},
			})
		end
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
			player:SetAttribute("EquippedBitId", profile.equippedBitId)
			broadcastShop(false)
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

	local plotSyncNeeded = false
	local heldSyncNeeded = false
	local extraSfx: string? = nil

	if req.action == "PlaceFind" and type(req.findUid) == "string" and type(req.slotIndex) == "number" then
		ok, msg = MuseumService.placeFind(profile, req.findUid, req.slotIndex)
		plotSyncNeeded = ok
		heldSyncNeeded = ok
	elseif req.action == "RemoveFind" and type(req.slotIndex) == "number" then
		ok, msg = MuseumService.removeFind(profile, req.slotIndex)
		plotSyncNeeded = ok
	elseif req.action == "PlaceBest" then
		ok, msg = MuseumService.placeBest(profile)
		plotSyncNeeded = ok
		heldSyncNeeded = ok
	elseif req.action == "SellFind" and type(req.findUid) == "string" then
		ok, msg = MuseumService.sellFind(profile, req.findUid)
		plotSyncNeeded = ok
		heldSyncNeeded = ok
	elseif req.action == "SellDuplicates" then
		ok, msg = MuseumService.sellDuplicates(profile)
		plotSyncNeeded = ok
		heldSyncNeeded = ok
	elseif req.action == "UnlockSlot" then
		ok, msg = MuseumService.unlockNextSlot(profile)
		plotSyncNeeded = ok
	elseif req.action == "ClaimVault" then
		local claimedOk, amount = MuseumService.claimVault(profile)
		ok = claimedOk
		msg = if claimedOk then ("Collected $" .. DrillMath.formatNumber(amount)) else "Vault is empty."
		plotSyncNeeded = ok
		if claimedOk then
			extraSfx = "VaultCash"
		end
	elseif req.action == "AddToHotbar" and type(req.findUid) == "string" then
		local slotArg = if type(req.slotIndex) == "number" then req.slotIndex else nil
		ok, msg = MuseumService.addToHotbar(profile, req.findUid, slotArg)
		if ok and req.autoHold == true then
			local holdOk, holdMsg = MuseumService.setHeldFind(profile, req.findUid)
			if holdOk then
				msg = holdMsg
			end
			heldSyncNeeded = true
		end
	elseif req.action == "RemoveFromHotbar" then
		local uidArg = if type(req.findUid) == "string" then req.findUid else nil
		local slotArg = if type(req.slotIndex) == "number" then req.slotIndex else nil
		ok, msg = MuseumService.removeFromHotbar(profile, uidArg, slotArg)
		heldSyncNeeded = ok
	elseif req.action == "ToggleHold" then
		local targetUid: string? = nil
		if type(req.findUid) == "string" then
			targetUid = req.findUid
		elseif type(req.slotIndex) == "number" then
			local slot = math.clamp(math.floor(req.slotIndex), 1, GameConfig.HOTBAR_SLOTS)
			targetUid = profile.hotbar[tostring(slot)]
		end
		ok, msg = MuseumService.setHeldFind(profile, targetUid)
		heldSyncNeeded = true
	end

	if plotSyncNeeded then
		syncPlotVisuals(plotIndex, player, profile)
	end
	if heldSyncNeeded then
		syncHeldVisual(player, profile)
	end
	local suppressToast = req.action == "ToggleHold" or req.action == "AddToHotbar" or req.action == "RemoveFromHotbar"
	if suppressToast then
		pushState(player)
	else
		pushState(player, { toast = msg, sfx = extraSfx })
	end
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
		profile.hotbar = {}
		profile.heldUid = nil
		profile.bits = { rust_auger = 999 }
		profile.equippedBitId = "rust_auger"
		player:SetAttribute("EquippedBitId", profile.equippedBitId)

		syncPlotVisuals(plotIndex, player, profile)
		syncHeldVisual(player, profile)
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

	elseif req.action == "ToggleAutoEquipBestBit" then
		local enabled, msg = ShopService.toggleAutoEquipBestBit(profile)
		player:SetAttribute("EquippedBitId", profile.equippedBitId)
		pushState(player, { toast = msg })
		return { ok = true, autoEquipBestBit = enabled, message = msg }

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
				broadcastShop(true)
				local msg = "[Dev Hook] Global Bit Shop Restocked!"
				pushState(player, { toast = msg })
				return { ok = true, message = msg }
			end
		end

	elseif req.action == "RedeemCode" and type(req.code) == "string" then
		local code = string.upper(string.gsub(req.code, "^%s*(.-)%s*$", "%1"))
		if code == "" then
			return { ok = false, message = "Enter a code first!" }
		end
		local reward = GameConfig.CODES[code]
		if not reward then
			return { ok = false, message = "Invalid or expired code." }
		end
		if profile.redeemedCodes[code] then
			return { ok = false, message = "Code already redeemed!" }
		end
		profile.redeemedCodes[code] = true
		profile.cash += reward.cash or 0
		profile.power += reward.power or 0
		if reward.bitId and (reward.bitQty or 0) > 0 then
			profile.bits[reward.bitId] = (profile.bits[reward.bitId] or 0) + (reward.bitQty :: number)
		end
		local msg = "Redeemed " .. code .. ": " .. reward.label
		pushState(player, { toast = msg })
		return { ok = true, message = msg }

	elseif req.action == "TriggerAdminEvent" and type(req.eventId) == "string" then
		if not isServerAdmin(player) then
			return { ok = false, message = "Admin permission required." }
		end
		if req.eventId == "ForceRestock" then
			ShopService.restock()
			broadcastShop(true)
			local msg = "[Admin] Global Bit Shop Restocked!"
			pushState(player, { toast = msg })
			return { ok = true, message = msg }
		end
		if triggerGlobalEvent(req.eventId, 90, player.DisplayName) then
			return { ok = true, message = "Triggered " .. req.eventId .. "!" }
		end
		return { ok = false, message = "Unknown event ID." }

	elseif req.action == "OfferGift" and type(req.targetUserId) == "number" then
		local target = Players:GetPlayerByUserId(req.targetUserId)
		if not target or target == player then
			return { ok = false, message = "Player not available." }
		end
		local targetProfile = DataService.getProfile(target)
		if not targetProfile then
			return { ok = false, message = "Recipient profile loading." }
		end
		if #targetProfile.finds >= GameConfig.MAX_INVENTORY_FINDS then
			return { ok = false, message = target.DisplayName .. "'s Museum bag is full!" }
		end
		local heldUid = profile.heldUid
		if type(heldUid) ~= "string" or heldUid == "" then
			return { ok = false, message = "Hold a find in your hands first to gift it!" }
		end
		local placedSet = MuseumService.getPlacedSet(profile)
		if placedSet[heldUid] then
			return { ok = false, message = "Cannot gift a placed museum find!" }
		end
		local foundInst: DataService.FindInstance? = nil
		for _, f in ipairs(profile.finds) do
			if f.uid == heldUid then
				foundInst = f
				break
			end
		end
		if not foundInst then
			return { ok = false, message = "Held find missing from bag." }
		end
		local offerId = HttpService:GenerateGUID(false)
		pendingGifts[target.UserId] = {
			offerId = offerId,
			fromUserId = player.UserId,
			fromName = player.DisplayName,
			findUid = heldUid,
			expiresAt = os.time() + 20,
		}
		local findDef = GameConfig.FindsById[foundInst.findId]
		local mutDef = GameConfig.MUTATIONS[foundInst.mutationId] or GameConfig.MUTATIONS.Normal
		local sizeId = foundInst.sizeId or "Normal"
		local sizeDef = DrillMath.getSizeDef(sizeId)
		StateSync:FireClient(target, {
			incomingGift = {
				offerId = offerId,
				fromName = player.DisplayName,
				findName = if findDef then findDef.name else foundInst.findId,
				mutationName = mutDef.name,
				mutationId = mutDef.id,
				sizeName = sizeDef.name,
				sizeId = sizeId,
				cashPerSec = DrillMath.computeFindCashPerSec(foundInst.findId, foundInst.mutationId, targetProfile.rebirths, sizeId),
			},
		})
		local msg = "Gift offer sent to " .. target.DisplayName .. "!"
		pushState(player, { toast = msg })
		return { ok = true, message = msg }

	elseif req.action == "RespondGift" and type(req.offerId) == "string" then
		local offer = pendingGifts[player.UserId]
		if not offer or offer.offerId ~= req.offerId then
			return { ok = false, message = "Gift offer expired." }
		end
		pendingGifts[player.UserId] = nil
		if os.time() > offer.expiresAt then
			return { ok = false, message = "Gift offer expired." }
		end
		local sender = Players:GetPlayerByUserId(offer.fromUserId)
		if req.accept ~= true then
			if sender then
				pushState(sender, { toast = player.DisplayName .. " declined your gift." })
			end
			return { ok = true, message = "Gift declined." }
		end
		local senderProfile = if sender then DataService.getProfile(sender) else nil
		if not sender or not senderProfile then
			return { ok = false, message = "Sender left the server." }
		end
		local txOk, txMsg, transferred = MuseumService.transferFind(senderProfile, profile, offer.findUid)
		if not txOk then
			pushState(player, { toast = txMsg })
			return { ok = false, message = txMsg }
		end
		local senderPlot = playerPlots[sender.UserId]
		if senderPlot then
			syncPlotVisuals(senderPlot, sender, senderProfile)
		end
		syncHeldVisual(sender, senderProfile)
		syncPlotVisuals(plotIndex, player, profile)
		local fName = if transferred and GameConfig.FindsById[transferred.findId] then GameConfig.FindsById[transferred.findId].name else "Find"
		pushState(sender, { toast = string.format("%s accepted your %s!", player.DisplayName, fName) })
		pushState(player, { toast = string.format("Received %s from %s!", fName, offer.fromName) })
		return { ok = true, message = "Gift accepted!" }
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
		broadcastShop(true)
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
		local now = os.clock()
		for _, player in ipairs(Players:GetPlayers()) do
			local profile = DataService.getProfile(player)
			local plotIndex = playerPlots[player.UserId]
			local plotModel = if plotIndex then getPlotModel(plotIndex) else nil
			local quarryPad = plotModel and plotModel:FindFirstChild("QuarryPad")
			local trainZone = quarryPad and quarryPad:FindFirstChild("TrainZone") :: BasePart?
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?

			local onPad = false
			local gainRate = 0
			if profile and trainZone and hrp and now >= (trainingCooldownUntil[player.UserId] or 0) then
				local horizDist = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(trainZone.Position.X, 0, trainZone.Position.Z)).Magnitude
				if horizDist <= 8.0 and math.abs(hrp.Position.Y - trainZone.Position.Y) <= 10 then
					onPad = true
					gainRate = computeTrainingPowerRate(profile)
					profile.power += gainRate * step
					updateLeaderstats(player, profile)
				end
			end

			local wasTraining = trainingStates[player.UserId] == true
			trainingStates[player.UserId] = onPad

			if wasTraining and not onPad then
				trainingChainHits[player.UserId] = 0
			end

			if wasTraining ~= onPad and profile then
				syncHeldVisual(player, profile)
			end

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
			broadcastShop(true)
		end

		local nowUtc = os.time()
		if activeEvent and nowUtc >= eventEndsAt then
			activeEvent = nil
			nextEventAt = nowUtc + 180
			for _, p in ipairs(Players:GetPlayers()) do
				StateSync:FireClient(p, { activeEvent = false, toast = "Stratum Event ended." })
			end
		elseif not activeEvent and nowUtc >= nextEventAt then
			lastEventIdx = (lastEventIdx % #STRATUM_EVENTS) + 1
			triggerGlobalEvent(STRATUM_EVENTS[lastEventIdx].id, 90, nil)
		end

		local evSnap = getActiveEventSnapshot()
		for _, player in ipairs(Players:GetPlayers()) do
			local profile = DataService.getProfile(player)
			local plotIndex = playerPlots[player.UserId]
			if profile and plotIndex then
				local cps = MuseumService.getCashPerSec(profile)
				if cps > 0 then
					profile.vaultCash += cps * step
				end
				StateSync:FireClient(player, {
					vaultCash = profile.vaultCash,
					shopSecondsLeft = ShopService.getSnapshot().secondsLeft,
					activeEvent = evSnap or false,
				})
			end
		end
	end

	if accumSave >= 45 then
		accumSave = 0
		DataService.saveAll()
	end
end)
