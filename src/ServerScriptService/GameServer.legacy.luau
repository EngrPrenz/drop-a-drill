--!strict
-- Authoritative server coordinator for Drop a Drill.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local MaterialService = game:GetService("MaterialService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)
local StratumDeposits = require(ReplicatedStorage.Shared.StratumDeposits)

local WorldBuilder = require(script.Parent.WorldBuilder)
local SignageBuilder = require(script.Parent.SignageBuilder)
local DataService = require(script.Parent.DataService)
local ShopService = require(script.Parent.ShopService)
local MuseumService = require(script.Parent.MuseumService)
local SeasonService = require(script.Parent.SeasonService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local LuckObby = require(script.Parent.LuckObby)

local worldFolder = WorldBuilder.ensureWorld()
ShopService.init()
SeasonService.start()
LeaderboardService.start(worldFolder)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StateSync = Remotes:WaitForChild("StateSync") :: RemoteEvent
local TrainAction = Remotes:WaitForChild("TrainAction") :: RemoteEvent
local LaunchDrill = Remotes:WaitForChild("LaunchDrill") :: RemoteFunction
local ShopAction = Remotes:WaitForChild("ShopAction") :: RemoteFunction
local MuseumAction = Remotes:WaitForChild("MuseumAction") :: RemoteFunction
local MetaAction = Remotes:WaitForChild("MetaAction") :: RemoteFunction
local DrillVFXEvent = Remotes:FindFirstChild("DrillVFXEvent") :: RemoteEvent?
if not DrillVFXEvent then
	local ev = Instance.new("RemoteEvent")
	ev.Name = "DrillVFXEvent"
	ev.Parent = Remotes
	DrillVFXEvent = ev
end

local playerPlots: { [number]: number } = {}
local plotOwners: { [number]: Player? } = {}
local lastDrillAt: { [number]: number } = {}
local lastVaultTouchAt: { [number]: number } = {}
local trainingStates: { [number]: boolean } = {}
local trainingCooldownUntil: { [number]: number } = {}
local lastTrainingTickAt: { [number]: number } = {}
local trainingChainHits: { [number]: number } = {}
local lastTrainingHitAt: { [number]: number } = {}
local lastTrainingChainAt: { [number]: number } = {}
local trainingPulseSeq: { [number]: number } = {}
local lastAdminBroadcastAt: { [number]: number } = {}
local perfectStreaks: { [number]: number } = {}
local serverBestDepth = 0
local serverBestHolder = ""

type PendingGiftOffer = {
	offerId: string,
	fromUserId: number,
	fromName: string,
	findUid: string,
	expiresAt: number,
}
local pendingGifts: { [number]: PendingGiftOffer } = {}

-- World owners & editors granted full Admin Tools access (Bit Shop, Season, Dev Chat) on live Roblox client
local WORLD_EDITOR_ADMIN_IDS: { [number]: boolean } = table.freeze({
	[100751298] = true, -- calost
	[96152444] = true, -- doppelganger24 (owner)
	[7066123274] = true, -- akosiCerwin
})

local function isServerAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if WORLD_EDITOR_ADMIN_IDS[player.UserId] == true then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	if game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0 then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		if ok and type(rank) == "number" and rank >= 200 then
			return true
		end
	end
	return false
end

local function canStartSeason(player: Player): boolean
	return isServerAdmin(player)
end

local function computeTrainingPowerRate(profile: DataService.PlayerProfile): number
	local activeTier = math.clamp(profile.equippedRigTier or profile.rigTier or 1, 1, profile.rigTier or 1)
	local rigDef = GameConfig.RigsByTier[activeTier] or GameConfig.RIG_TIERS[1]
	local rebirthMult = DrillMath.getRebirthPowerMultiplier(profile.rebirths)
	local passMult = if profile.passes.DoublePower then 2 else 1
	return rigDef.powerPerSec * rebirthMult * passMult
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

	local heldModel, isGrand = ModelFactory.buildHeldFindModel(findInst.findId, findInst.mutationId, findInst.sizeId)
	heldModel.Name = "HeldRelicModel"

	local primary = heldModel.PrimaryPart
	if primary then
		local headTop = head.Size.Y * 0.5
		local modelPivot = heldModel:GetPivot()
		-- Preserve the build orientation, including the cylinder root's local rotation.
		local carryCF = head.CFrame * CFrame.new(0, headTop + 0.7, 0) * modelPivot.Rotation
		if isGrand then
			local boundsCF, boundsSize = heldModel:GetBoundingBox()
			local boundsAtCarry = carryCF * modelPivot:ToObjectSpace(boundsCF)
			local headUp = head.CFrame.UpVector
			local halfHeight = 0.5 * (
				math.abs(headUp:Dot(boundsAtCarry.RightVector)) * boundsSize.X
				+ math.abs(headUp:Dot(boundsAtCarry.UpVector)) * boundsSize.Y
				+ math.abs(headUp:Dot(boundsAtCarry.LookVector)) * boundsSize.Z
			)
			local bottom = headUp:Dot(boundsAtCarry.Position - head.Position) - halfHeight
			carryCF += headUp * math.max(0, headTop + 0.15 - bottom)
		end
		heldModel:PivotTo(carryCF)
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = head
		wc.Part1 = primary
		wc.Parent = primary
	end
	heldModel.Parent = char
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

	local plinth = pModel:FindFirstChild("Plinth") :: BasePart?
	local topTrim = pModel:FindFirstChild("TopTrim") :: BasePart?

	-- Always anchor to the live Plinth/TopTrim in Workspace so Edit-mode moves/scales stay synced
	local cx = if plinth then plinth.Position.X elseif topTrim then topTrim.Position.X else ((glassCase:GetAttribute("CenterX") :: number?) or 0)
	local cz = if plinth then plinth.Position.Z elseif topTrim then topTrim.Position.Z else ((glassCase:GetAttribute("CenterZ") :: number?) or 0)
	local baseY = if topTrim
		then (topTrim.Position.Y + topTrim.Size.Y * 0.5)
		elseif plinth then (plinth.Position.Y + plinth.Size.Y * 0.5)
		else ((glassCase:GetAttribute("BaseY") :: number?) or 0)

	local origHalfSpan = glassCase:GetAttribute("OrigHalfSpan") :: number?
	local origH = glassCase:GetAttribute("OrigHeight") :: number?
	local origStrutThick = glassCase:GetAttribute("OrigStrutThick") :: number?
	local origPaneThick = glassCase:GetAttribute("OrigPaneThick") :: number?

	if not origHalfSpan or not origH or not origStrutThick or not origPaneThick then
		local strut1 = glassCase:FindFirstChild("CornerStrut_1") :: BasePart?
		local frontPane = glassCase:FindFirstChild("GlassPane_Front") :: BasePart?

		local halfFromTrim = if topTrim then (topTrim.Size.X * (2.12 / 4.30)) else nil
		local halfFromStrut = if strut1 then math.abs(strut1.Position.X - cx) else nil
		origHalfSpan = halfFromTrim or halfFromStrut or 2.12
		origH = if strut1 then strut1.Size.Y else ((glassCase:GetAttribute("DefaultHeight") :: number?) or 4.8)
		origStrutThick = if strut1 then strut1.Size.X else 0.16
		origPaneThick = if frontPane then frontPane.Size.Z else 0.10

		glassCase:SetAttribute("OrigHalfSpan", origHalfSpan)
		glassCase:SetAttribute("OrigHeight", origH)
		glassCase:SetAttribute("OrigStrutThick", origStrutThick)
		glassCase:SetAttribute("OrigPaneThick", origPaneThick)
	end

	local caseH = math.max(origH :: number, requiredHeight or (origH :: number))
	local halfSpan = math.max(origHalfSpan :: number, (requiredSpan or ((origHalfSpan :: number) * 2)) * 0.5)
	local strutThick = origStrutThick :: number
	local paneThick = origPaneThick :: number
	local paneW = halfSpan * 2 - paneThick
	local barLen = halfSpan * 2 + strutThick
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
			strut.Size = Vector3.new(strutThick, caseH, strutThick)
			strut.CFrame = CFrame.new(cx + off[1], midY, cz + off[2])
		end
	end

	local topBarSpecs = {
		{ pos = Vector3.new(0, topY, -halfSpan), size = Vector3.new(barLen, strutThick, strutThick) },
		{ pos = Vector3.new(0, topY, halfSpan), size = Vector3.new(barLen, strutThick, strutThick) },
		{ pos = Vector3.new(-halfSpan, topY, 0), size = Vector3.new(strutThick, strutThick, barLen) },
		{ pos = Vector3.new(halfSpan, topY, 0), size = Vector3.new(strutThick, strutThick, barLen) },
	}
	for bIdx, spec in ipairs(topBarSpecs) do
		local bar = glassCase:FindFirstChild("TopBar_" .. bIdx) :: BasePart?
		if bar then
			bar.Size = spec.size
			bar.CFrame = CFrame.new(cx + spec.pos.X, spec.pos.Y, cz + spec.pos.Z)
		end
	end

	local sidePanes = {
		{ name = "GlassPane_Front", size = Vector3.new(paneW, caseH, paneThick), off = Vector3.new(0, midY, halfSpan) },
		{ name = "GlassPane_Back", size = Vector3.new(paneW, caseH, paneThick), off = Vector3.new(0, midY, -halfSpan) },
		{ name = "GlassPane_Left", size = Vector3.new(paneThick, caseH, paneW), off = Vector3.new(-halfSpan, midY, 0) },
		{ name = "GlassPane_Right", size = Vector3.new(paneThick, caseH, paneW), off = Vector3.new(halfSpan, midY, 0) },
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
		topPane.Size = Vector3.new(paneW, paneThick, paneW)
		topPane.CFrame = CFrame.new(cx, topY + paneThick * 0.4, cz)
		topPane.Color = paneColor
		topPane.Transparency = paneTransp
	end

	return caseH
end

local function resolvePbrVariant(variantName: string, fallback: Enum.Material): (Enum.Material, string)
	local mv = MaterialService:FindFirstChild(variantName)
	if mv and mv:IsA("MaterialVariant") then
		return mv.BaseMaterial, mv.Name
	end
	return fallback, ""
end

local function rebuildQuarryRigVisuals(boulderHolder: Instance, boulder: BasePart, rigTier: number, rigDef: GameConfig.RigTierDef)
	local oldAcc = boulderHolder:FindFirstChild("QuarryRigAccents")
	if oldAcc then
		oldAcc:Destroy()
	end
	local legacyStuds = boulderHolder:FindFirstChild("OreGemStuds")
	if legacyStuds then
		legacyStuds:Destroy()
	end
	for _, child in ipairs(boulder:GetChildren()) do
		if child.Name == "RigGlow" or child.Name == "RigSparkles" then
			child:Destroy()
		end
	end

	local acc = Instance.new("Model")
	acc.Name = "QuarryRigAccents"
	acc:SetAttribute("RigTier", rigTier)
	acc:SetAttribute("BoulderCFrame", boulder.CFrame)
	acc:SetAttribute("BoulderSize", boulder.Size)
	acc.Parent = boulderHolder

	local center = boulder.Position
	local halfXZ = boulder.Size.X * 0.5
	local halfY = boulder.Size.Y * 0.5
	local bottomY = center.Y - halfY
	local topY = center.Y + halfY
	local cornerR = halfXZ * 1.4142

	local function addPart(
		parent: Instance,
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material,
		matVar: string?,
		shape: Enum.PartType?,
		transp: number?,
		refl: number?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.MaterialVariant = matVar or ""
		if shape then
			p.Shape = shape
		end
		p.Transparency = transp or 0
		p.Reflectance = refl or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = parent
		return p
	end

	local function addWedge(
		parent: Instance,
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material,
		matVar: string?,
		transp: number?,
		refl: number?
	): WedgePart
		local w = Instance.new("WedgePart")
		w.Name = name
		w.Size = size
		w.CFrame = cf
		w.Color = color
		w.Material = mat
		w.MaterialVariant = matVar or ""
		w.Transparency = transp or 0
		w.Reflectance = refl or 0
		w.TopSurface = Enum.SurfaceType.Smooth
		w.BottomSurface = Enum.SurfaceType.Smooth
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.CastShadow = false
		w.Parent = parent
		return w
	end

	local function addCrystalSpire(
		parent: Instance,
		namePrefix: string,
		baseCF: CFrame,
		width: number,
		height: number,
		bodyColor: Color3,
		bodyMat: Enum.Material,
		bodyVar: string?,
		tipColor: Color3,
		transp: number?,
		refl: number?
	)
		addPart(parent, namePrefix .. "_Shaft", Vector3.new(width, height, width), baseCF, bodyColor, bodyMat, bodyVar, nil, transp, refl)
		local tipH = width * 0.92
		local tipY = height * 0.5 + tipH * 0.5
		addWedge(
			parent,
			namePrefix .. "_TipA",
			Vector3.new(width, tipH, width * 0.5),
			baseCF * CFrame.new(0, tipY, -width * 0.25),
			tipColor,
			bodyMat,
			bodyVar,
			transp,
			refl
		)
		addWedge(
			parent,
			namePrefix .. "_TipB",
			Vector3.new(width, tipH, width * 0.5),
			baseCF * CFrame.new(0, tipY, width * 0.25) * CFrame.Angles(0, math.pi, 0),
			tipColor,
			bodyMat,
			bodyVar,
			transp,
			refl
		)
	end

	local function addDoubleCrystal(
		parent: Instance,
		namePrefix: string,
		baseCF: CFrame,
		width: number,
		height: number,
		bodyColor: Color3,
		bodyMat: Enum.Material,
		bodyVar: string?,
		transp: number?,
		refl: number?
	)
		addCrystalSpire(parent, namePrefix .. "_Up", baseCF, width, height, bodyColor, bodyMat, bodyVar, bodyColor, transp, refl)
		local tipH = width * 0.92
		local botY = -(height * 0.5 + tipH * 0.5)
		addWedge(
			parent,
			namePrefix .. "_BotA",
			Vector3.new(width, tipH, width * 0.5),
			baseCF * CFrame.new(0, botY, -width * 0.25) * CFrame.Angles(0, 0, math.pi),
			bodyColor,
			bodyMat,
			bodyVar,
			transp,
			refl
		)
		addWedge(
			parent,
			namePrefix .. "_BotB",
			Vector3.new(width, tipH, width * 0.5),
			baseCF * CFrame.new(0, botY, width * 0.25) * CFrame.Angles(0, math.pi, math.pi),
			bodyColor,
			bodyMat,
			bodyVar,
			transp,
			refl
		)
	end

	local function addCrystalCluster(
		parent: Instance,
		namePrefix: string,
		originCF: CFrame,
		scaleMult: number,
		bodyColor: Color3,
		bodyMat: Enum.Material,
		bodyVar: string?,
		coreColor: Color3,
		transp: number?,
		refl: number?
	)
		local mainW = 0.58 * scaleMult
		local mainH = 1.65 * scaleMult
		addCrystalSpire(parent, namePrefix .. "_Main", originCF, mainW, mainH, bodyColor, bodyMat, bodyVar, bodyColor, transp, refl)
		-- Glowing inner core needle nestled slightly proud of main spire
		addPart(
			parent,
			namePrefix .. "_Core",
			Vector3.new(mainW * 0.34, mainH * 0.86, mainW * 0.34),
			originCF * CFrame.new(0, mainH * 0.04, 0),
			coreColor,
			Enum.Material.Neon,
			"",
			nil,
			0.22,
			0
		)
		-- Flanking smaller angled shards
		local sideSpecs = {
			{ x = -0.34 * scaleMult, z = 0.12 * scaleMult, h = 1.05 * scaleMult, w = 0.38 * scaleMult, roll = math.rad(22), pitch = math.rad(10) },
			{ x = 0.34 * scaleMult, z = -0.08 * scaleMult, h = 0.92 * scaleMult, w = 0.34 * scaleMult, roll = math.rad(-24), pitch = math.rad(-8) },
		}
		for sIdx, spec in ipairs(sideSpecs) do
			local sideCF = originCF * CFrame.new(spec.x, -0.22 * scaleMult, spec.z) * CFrame.Angles(spec.pitch, 0, spec.roll)
			addCrystalSpire(
				parent,
				namePrefix .. "_Side" .. sIdx,
				sideCF,
				spec.w,
				spec.h,
				bodyColor,
				bodyMat,
				bodyVar,
				coreColor,
				transp,
				refl
			)
		end
	end

	local function makeSpinGroup(
		name: string,
		pivotPos: Vector3,
		spinSpeed: number,
		bobAmp: number,
		bobSpeed: number,
		tiltX: number,
		tiltZ: number,
		phase: number
	): Model
		local grp = Instance.new("Model")
		grp.Name = name
		grp:SetAttribute("RigFloatSpin", true)
		grp:SetAttribute("BaseX", pivotPos.X)
		grp:SetAttribute("BaseY", pivotPos.Y)
		grp:SetAttribute("BaseZ", pivotPos.Z)
		grp:SetAttribute("SpinSpeed", spinSpeed)
		grp:SetAttribute("BobAmp", bobAmp)
		grp:SetAttribute("BobSpeed", bobSpeed)
		grp:SetAttribute("TiltX", tiltX)
		grp:SetAttribute("TiltZ", tiltZ)
		grp:SetAttribute("Phase", phase)

		local anchor = addPart(grp, "PivotAnchor", Vector3.new(0.2, 0.2, 0.2), CFrame.new(pivotPos), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, "", nil, 1, 0)
		grp.PrimaryPart = anchor
		grp.Parent = acc
		return grp
	end

	local function addSmoothRing(
		parent: Instance,
		namePrefix: string,
		centerPos: Vector3,
		radius: number,
		thickness: number,
		segments: number,
		color: Color3,
		mat: Enum.Material,
		transp: number?
	)
		local segLen = (2 * math.pi * radius) / segments * 1.08
		for i = 1, segments do
			local a = (i - 1) * (math.pi * 2 / segments)
			local cf = CFrame.new(centerPos) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, radius)
			addPart(parent, namePrefix .. "_" .. i, Vector3.new(segLen, thickness, thickness), cf, color, mat, "", nil, transp, 0)
		end
	end

	local voidMat, voidVar = resolvePbrVariant("MutVoid_PBR", Enum.Material.Basalt)
	local cryMat, cryVar = resolvePbrVariant("MutCrystal_PBR", Enum.Material.Ice)
	local goldMat, goldVar = resolvePbrVariant("MutGold_PBR", Enum.Material.Metal)
	local molMat, molVar = resolvePbrVariant("MutMolten_PBR", Enum.Material.CrackedLava)
	local goldVeinMat, goldVeinVar = resolvePbrVariant("BoulderGoldVeins_PBR", Enum.Material.Rock)
	local charObsMat, charObsVar = resolvePbrVariant("BoulderCharredObsidian_PBR", Enum.Material.Basalt)
	local emTempleMat, emTempleVar = resolvePbrVariant("BoulderEmeraldTemple_PBR", Enum.Material.Granite)
	local adamMat, adamVar = resolvePbrVariant("BoulderAdamantium_PBR", Enum.Material.Metal)
	local geodeCrustMat, geodeCrustVar = resolvePbrVariant("BoulderGeodeCrust_PBR", Enum.Material.Basalt)

	local function addTopBevelCrown(
		parent: Instance,
		prefix: string,
		bevelH: number,
		insetRatio: number,
		color: Color3,
		mat: Enum.Material,
		matVar: string?,
		refl: number?
	)
		local capW = boulder.Size.X * insetRatio
		local depth = halfXZ * (1 - insetRatio)
		addPart(
			parent,
			prefix .. "_Cap",
			Vector3.new(capW, bevelH, capW),
			CFrame.new(center.X, topY + bevelH * 0.5, center.Z),
			color,
			mat,
			matVar,
			nil,
			0,
			refl
		)
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5)
			local sideH = if i % 2 == 0 then (bevelH - 0.004) else bevelH
			addWedge(
				parent,
				prefix .. "_Side_" .. i,
				Vector3.new(boulder.Size.X, sideH, depth),
				CFrame.new(center.X, topY + sideH * 0.5, center.Z)
					* CFrame.Angles(0, a, 0)
					* CFrame.new(0, 0, halfXZ * insetRatio + depth * 0.5)
					* CFrame.Angles(0, math.pi, 0),
				color,
				mat,
				matVar,
				0,
				refl
			)
		end
	end

	local function addOctagonalBase(
		parent: Instance,
		prefix: string,
		extraSpan: number,
		height: number,
		color: Color3,
		mat: Enum.Material,
		matVar: string?,
		refl: number?
	)
		local span = boulder.Size.X + extraSpan
		addPart(
			parent,
			prefix .. "_Main",
			Vector3.new(span, height, span),
			CFrame.new(center.X, bottomY + height * 0.5, center.Z),
			color,
			mat,
			matVar,
			nil,
			0,
			refl
		)
		local diagSpan = span * 0.90
		local diagH = math.max(0.12, height - 0.03)
		addPart(
			parent,
			prefix .. "_Diag",
			Vector3.new(diagSpan, diagH, diagSpan),
			CFrame.new(center.X, bottomY + diagH * 0.5, center.Z) * CFrame.Angles(0, math.rad(45), 0),
			color,
			mat,
			matVar,
			nil,
			0,
			refl
		)
	end

	local function addOreNuggetCluster(
		parent: Instance,
		prefix: string,
		originCF: CFrame,
		scaleMult: number,
		color: Color3,
		mat: Enum.Material,
		matVar: string?,
		refl: number?
	)
		addPart(
			parent,
			prefix .. "_ChunkA",
			Vector3.new(0.74 * scaleMult, 0.78 * scaleMult, 0.66 * scaleMult),
			originCF * CFrame.Angles(math.rad(16), math.rad(24), math.rad(-14)),
			color,
			mat,
			matVar,
			nil,
			0,
			refl
		)
		addPart(
			parent,
			prefix .. "_ChunkB",
			Vector3.new(0.52 * scaleMult, 0.56 * scaleMult, 0.54 * scaleMult),
			originCF * CFrame.new(-0.34 * scaleMult, -0.18 * scaleMult, 0.14 * scaleMult) * CFrame.Angles(math.rad(-22), math.rad(-18), math.rad(28)),
			color,
			mat,
			matVar,
			nil,
			0,
			refl
		)
		addWedge(
			parent,
			prefix .. "_FacetC",
			Vector3.new(0.48 * scaleMult, 0.62 * scaleMult, 0.44 * scaleMult),
			originCF * CFrame.new(0.28 * scaleMult, 0.24 * scaleMult, 0.10 * scaleMult) * CFrame.Angles(math.rad(14), math.rad(35), math.rad(-22)),
			color,
			mat,
			matVar,
			0,
			refl
		)
	end

	if rigTier == 1 then
		-- Tier 1: Sculpted Sandstone Boulder with octagonal base, beveled desert crown & corner rocks
		local baseSand = Color3.fromRGB(166, 114, 70)
		local crownSand = Color3.fromRGB(196, 146, 94)
		addOctagonalBase(acc, "SandBase", 0.85, 0.52, baseSand, Enum.Material.Sandstone, "", 0)
		addTopBevelCrown(acc, "SandCrown", 0.65, 0.62, crownSand, Enum.Material.Sandstone, "", 0)
		addPart(
			acc,
			"DesertCapStone",
			Vector3.new(boulder.Size.X * 0.40, 0.34, boulder.Size.Z * 0.36),
			CFrame.new(center.X + 0.18, topY + 0.65 + 0.17, center.Z - 0.12) * CFrame.Angles(0, math.rad(18), 0),
			baseSand,
			Enum.Material.Sandstone,
			"",
			nil,
			0,
			0
		)
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5) + math.pi * 0.25
			local cCF = CFrame.new(center.X, center.Y, center.Z) * CFrame.Angles(0, a, 0)
			addPart(
				acc,
				"SandCornerRib_" .. i,
				Vector3.new(0.78, boulder.Size.Y * 0.84, 0.62),
				cCF * CFrame.new(0, -0.08, cornerR - 0.18),
				crownSand,
				Enum.Material.Sandstone,
				"",
				nil,
				0,
				0
			)
			addWedge(
				acc,
				"SandShoulder_" .. i,
				Vector3.new(0.95, 1.55, 0.82),
				CFrame.new(center.X, bottomY + 0.52 + 0.775, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.12) * CFrame.Angles(0, math.pi, 0),
				baseSand,
				Enum.Material.Sandstone,
				"",
				0,
				0
			)
			addPart(
				acc,
				"TerraPebble_" .. i,
				Vector3.new(0.65, 0.44, 0.58),
				CFrame.new(center.X, bottomY + 0.52 + 0.22, center.Z) * CFrame.Angles(0, a + 0.22, 0) * CFrame.new(0, 0, cornerR + 0.32) * CFrame.Angles(0, math.rad(25), 0),
				Color3.fromRGB(145, 92, 58),
				Enum.Material.Sandstone,
				"",
				nil,
				0,
				0
			)
		end
	elseif rigTier == 2 then
		-- Tier 2: Iron-Vein Boulder with chiseled slate facets & raw metallic iron ore outcrops
		local darkSlate = Color3.fromRGB(76, 82, 94)
		local quarrySlate = Color3.fromRGB(108, 114, 126)
		local ironCol = rigDef.accentColor
		addOctagonalBase(acc, "IronBase", 0.90, 0.54, darkSlate, Enum.Material.Slate, "", 0)
		addTopBevelCrown(acc, "IronCrown", 0.72, 0.62, quarrySlate, Enum.Material.Slate, "", 0)
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5) + math.pi * 0.25
			local cCF = CFrame.new(center.X, center.Y, center.Z) * CFrame.Angles(0, a, 0)
			addPart(
				acc,
				"SlateCorner_" .. i,
				Vector3.new(0.84, boulder.Size.Y * 0.88, 0.66),
				cCF * CFrame.new(0, 0, cornerR - 0.16),
				darkSlate,
				Enum.Material.Slate,
				"",
				nil,
				0,
				0
			)
			addWedge(
				acc,
				"SlateFoot_" .. i,
				Vector3.new(0.92, 1.45, 0.80),
				CFrame.new(center.X, bottomY + 0.54 + 0.725, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.16) * CFrame.Angles(0, math.pi, 0),
				darkSlate,
				Enum.Material.Slate,
				"",
				0,
				0
			)
			local oreOrigin = CFrame.new(center.X, center.Y + halfY * 0.45, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.08)
			addOreNuggetCluster(acc, "IronOre_" .. i, oreOrigin, 0.92, ironCol, Enum.Material.Metal, "", 0.28)
			addPart(
				acc,
				"IronVein_" .. i,
				Vector3.new(0.24, boulder.Size.Y * 0.64, 0.24),
				cCF * CFrame.new(0, -0.1, cornerR + 0.18),
				ironCol,
				Enum.Material.Metal,
				"",
				nil,
				0,
				0.28
			)
		end
		addOreNuggetCluster(acc, "IronTopOutcrop", CFrame.new(center.X, topY + 0.72 + 0.18, center.Z), 0.95, ironCol, Enum.Material.Metal, "", 0.28)
	elseif rigTier == 3 then
		-- Tier 3: Golden Ore Mass with BoulderGoldVeins_PBR rock, MutGold_PBR collar, bold corner gold clusters & spire crown
		local rockBase = Color3.fromRGB(118, 102, 90)
		local rockMid = Color3.fromRGB(142, 124, 108)
		local goldCol = rigDef.accentColor
		addOctagonalBase(acc, "GoldBase", 1.05, 0.56, rockBase, goldVeinMat, goldVeinVar, 0.08)
		addPart(
			acc,
			"GoldRimBand",
			Vector3.new(boulder.Size.X + 0.62, 0.20, boulder.Size.Z + 0.62),
			CFrame.new(center.X, bottomY + 0.66, center.Z),
			goldCol,
			goldMat,
			goldVar,
			nil,
			0,
			0.32
		)
		addTopBevelCrown(acc, "GoldCrown", 0.80, 0.58, rockMid, goldVeinMat, goldVeinVar, 0.10)
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5) + math.pi * 0.25
			local cCF = CFrame.new(center.X, center.Y, center.Z) * CFrame.Angles(0, a, 0)
			addPart(
				acc,
				"BedrockCorner_" .. i,
				Vector3.new(0.92, boulder.Size.Y * 0.90, 0.70),
				cCF * CFrame.new(0, 0.04, cornerR - 0.14),
				rockBase,
				goldVeinMat,
				goldVeinVar,
				nil,
				0,
				0.08
			)
			addWedge(
				acc,
				"BedrockFoot_" .. i,
				Vector3.new(0.98, 1.55, 0.86),
				CFrame.new(center.X, bottomY + 0.56 + 0.775, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.18) * CFrame.Angles(0, math.pi, 0),
				rockBase,
				goldVeinMat,
				goldVeinVar,
				0,
				0.08
			)
			addWedge(
				acc,
				"BedrockShoulder_" .. i,
				Vector3.new(0.92, 0.70, 0.70),
				CFrame.new(center.X, center.Y + boulder.Size.Y * 0.45 + 0.38, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR - 0.14) * CFrame.Angles(0, math.pi, 0),
				rockMid,
				goldVeinMat,
				goldVeinVar,
				0,
				0.10
			)
			local baseGoldCF = CFrame.new(center.X, bottomY + 0.82, center.Z) * CFrame.Angles(0, a + 0.22, 0) * CFrame.new(0, 0, cornerR + 0.26)
			addOreNuggetCluster(acc, "BaseGold_" .. i, baseGoldCF, 0.78, goldCol, goldMat, goldVar, 0.32)
			local goldOrigin = CFrame.new(center.X, center.Y + halfY * 0.52, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.22)
			addOreNuggetCluster(acc, "GoldOre_" .. i, goldOrigin, 1.18, goldCol, goldMat, goldVar, 0.32)
			addPart(
				acc,
				"GoldVein_" .. i,
				Vector3.new(0.28, boulder.Size.Y * 0.76, 0.24),
				cCF * CFrame.new(0, 0, cornerR + 0.24),
				goldCol,
				goldMat,
				goldVar,
				nil,
				0,
				0.32
			)
			addPart(
				acc,
				"GoldCrownRidge_" .. i,
				Vector3.new(0.24, 0.18, halfXZ * 0.65),
				CFrame.new(center.X, topY + 0.42, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, halfXZ * 0.82) * CFrame.Angles(math.rad(-26), 0, 0),
				goldCol,
				goldMat,
				goldVar,
				nil,
				0,
				0.32
			)
		end
		local topGoldPos = CFrame.new(center.X, topY + 0.80 + 0.32, center.Z)
		addCrystalCluster(acc, "GoldCrownSpire", topGoldPos, 0.92, goldCol, goldMat, goldVar, Color3.fromRGB(255, 240, 145), 0, 0.34)
		addOreNuggetCluster(acc, "GoldenOreCrown", topGoldPos * CFrame.new(0, -0.15, 0), 1.24, goldCol, goldMat, goldVar, 0.32)
	elseif rigTier == 4 then
		-- Tier 4: Molten Magma Core with BoulderCharredObsidian_PBR volcanic crust, furnace vents, caldera & swirling embers
		local charCrust = Color3.fromRGB(58, 52, 62)
		local charRim = Color3.fromRGB(68, 60, 72)
		local ironBand = Color3.fromRGB(40, 38, 46)
		local magmaCol = rigDef.accentColor
		addOctagonalBase(acc, "MoltenBase", 1.12, 0.58, charCrust, charObsMat, charObsVar, 0)
		addPart(
			acc,
			"CalderaFloorGlow",
			Vector3.new(boulder.Size.X + 0.62, 0.14, boulder.Size.Z + 0.62),
			CFrame.new(center.X, bottomY + 0.65, center.Z),
			magmaCol,
			Enum.Material.Neon,
			"",
			nil,
			0.18,
			0
		)
		addTopBevelCrown(acc, "VolcanicCrown", 0.90, 0.56, charRim, charObsMat, charObsVar, 0)
		addPart(
			acc,
			"LavaPool",
			Vector3.new(boulder.Size.X * 0.44, 0.16, boulder.Size.Z * 0.44),
			CFrame.new(center.X, topY + 0.90 + 0.04, center.Z),
			Color3.fromRGB(255, 118, 32),
			Enum.Material.Neon,
			"",
			nil,
			0.16,
			0
		)
		addPart(
			acc,
			"LavaHotspot",
			Vector3.new(boulder.Size.X * 0.24, 0.18, boulder.Size.Z * 0.24),
			CFrame.new(center.X, topY + 0.90 + 0.08, center.Z),
			Color3.fromRGB(255, 224, 110),
			Enum.Material.Neon,
			"",
			nil,
			0.20,
			0
		)
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5) + math.pi * 0.25
			local faceA = (i - 1) * (math.pi * 0.5)
			local cCF = CFrame.new(center.X, center.Y, center.Z) * CFrame.Angles(0, a, 0)
			-- Thin top/bottom rim lips framing the glowing molten core without blocking face centers
			addPart(
				acc,
				"FaceBottomLip_" .. i,
				Vector3.new(boulder.Size.X * 0.72, 0.28, 0.22),
				CFrame.new(center.X, bottomY + 0.72, center.Z) * CFrame.Angles(0, faceA, 0) * CFrame.new(0, 0, halfXZ + 0.05),
				charCrust,
				charObsMat,
				charObsVar,
				nil,
				0,
				0
			)
			addPart(
				acc,
				"FaceTopLip_" .. i,
				Vector3.new(boulder.Size.X * 0.72, 0.26, 0.22),
				CFrame.new(center.X, topY - 0.12, center.Z) * CFrame.Angles(0, faceA, 0) * CFrame.new(0, 0, halfXZ + 0.05),
				charRim,
				charObsMat,
				charObsVar,
				nil,
				0,
				0
			)
			addPart(
				acc,
				"CharPillar_" .. i,
				Vector3.new(1.02, boulder.Size.Y * 0.94, 0.78),
				cCF * CFrame.new(0, 0.08, cornerR - 0.12),
				charCrust,
				charObsMat,
				charObsVar,
				nil,
				0,
				0
			)
			addPart(
				acc,
				"FurnaceBandBot_" .. i,
				Vector3.new(1.14, 0.26, 0.88),
				cCF * CFrame.new(0, -halfY * 0.45, cornerR - 0.10),
				ironBand,
				Enum.Material.Metal,
				"",
				nil,
				0,
				0.18
			)
			addPart(
				acc,
				"FurnaceBandTop_" .. i,
				Vector3.new(1.12, 0.24, 0.86),
				cCF * CFrame.new(0, halfY * 0.55, cornerR - 0.10),
				ironBand,
				Enum.Material.Metal,
				"",
				nil,
				0,
				0.18
			)
			addWedge(
				acc,
				"CharFoot_" .. i,
				Vector3.new(1.08, 1.72, 0.92),
				CFrame.new(center.X, bottomY + 0.58 + 0.86, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.24) * CFrame.Angles(0, math.pi, 0),
				charCrust,
				charObsMat,
				charObsVar,
				0,
				0
			)
			addWedge(
				acc,
				"CharCap_" .. i,
				Vector3.new(1.02, 0.72, 0.78),
				CFrame.new(center.X, center.Y + 0.08 + boulder.Size.Y * 0.47 + 0.36, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR - 0.12) * CFrame.Angles(0, math.pi, 0),
				charRim,
				charObsMat,
				charObsVar,
				0,
				0
			)
			addWedge(
				acc,
				"CalderaSpike_" .. i,
				Vector3.new(0.72, 1.05, 0.66),
				CFrame.new(center.X, topY + 0.90 + 0.48, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, halfXZ * 0.60) * CFrame.Angles(0, math.pi, 0),
				charRim,
				charObsMat,
				charObsVar,
				0,
				0
			)
			addPart(
				acc,
				"MagmaFissure_" .. i,
				Vector3.new(0.24, boulder.Size.Y * 0.80, 0.24),
				cCF * CFrame.new(0, 0.10, cornerR + 0.24),
				magmaCol,
				Enum.Material.Neon,
				"",
				nil,
				0.16,
				0
			)
			addPart(
				acc,
				"BaseCrag_" .. i,
				Vector3.new(0.62, 0.48, 0.58),
				CFrame.new(center.X, bottomY + 0.58 + 0.24, center.Z) * CFrame.Angles(0, a + 0.24, 0) * CFrame.new(0, 0, cornerR + 0.36) * CFrame.Angles(0, math.rad(20), 0),
				charCrust,
				charObsMat,
				charObsVar,
				nil,
				0,
				0
			)
		end
		local emberPos = Vector3.new(center.X, topY + 2.05, center.Z)
		local emberGrp = makeSpinGroup("SpinGroup_MagmaEmbers", emberPos, 0.75, 0.22, 2.2, 0, 0, 0)
		for s = 1, 4 do
			local sa = (s - 1) * (math.pi * 0.5)
			local eCF = CFrame.new(emberPos) * CFrame.Angles(0, sa, 0) * CFrame.new(0, (if s % 2 == 0 then 0.22 else -0.15), 1.45) * CFrame.Angles(math.rad(18 * s), sa, math.rad(12))
			addPart(emberGrp, "EmberRock_" .. s, Vector3.new(0.42, 0.38, 0.40), eCF, rigDef.color, molMat, molVar, nil, 0, 0.08)
			addPart(emberGrp, "EmberGlow_" .. s, Vector3.new(0.24, 0.24, 0.24), eCF, magmaCol, Enum.Material.Neon, "", nil, 0.2, 0)
		end
	elseif rigTier == 5 then
		-- Tier 5: Emerald Monolith with BoulderEmeraldTemple_PBR carved temple stone, MutGold_PBR collars,
		-- protruding emerald clusters & double-ring emerald+gold relic crown
		local templeStone = Color3.fromRGB(52, 134, 92)
		local templeMid = Color3.fromRGB(64, 158, 108)
		local antiqueGold = Color3.fromRGB(255, 212, 74)
		local emeraldNeon = rigDef.accentColor
		addOctagonalBase(acc, "JadeBase", 1.16, 0.54, templeStone, emTempleMat, emTempleVar, 0.10)
		addPart(
			acc,
			"JadePlinthUpper",
			Vector3.new(boulder.Size.X + 0.68, 0.30, boulder.Size.Z + 0.68),
			CFrame.new(center.X, bottomY + 0.54 + 0.15, center.Z),
			templeMid,
			emTempleMat,
			emTempleVar,
			nil,
			0,
			0.12
		)
		addPart(
			acc,
			"TempleGoldTrim",
			Vector3.new(boulder.Size.X + 0.74, 0.16, boulder.Size.Z + 0.74),
			CFrame.new(center.X, bottomY + 0.88, center.Z),
			antiqueGold,
			goldMat,
			goldVar,
			nil,
			0,
			0.30
		)
		addPart(
			acc,
			"EmeraldBaseGlow",
			Vector3.new(boulder.Size.X + 0.52, 0.10, boulder.Size.Z + 0.52),
			CFrame.new(center.X, bottomY + 0.56, center.Z),
			emeraldNeon,
			Enum.Material.Neon,
			"",
			nil,
			0.24,
			0
		)
		addTopBevelCrown(acc, "JadeCrown", 0.78, 0.62, templeMid, emTempleMat, emTempleVar, 0.12)
		addPart(
			acc,
			"AltarPad",
			Vector3.new(2.5, 0.16, 2.5),
			CFrame.new(center.X, topY + 0.78 + 0.08, center.Z),
			antiqueGold,
			goldMat,
			goldVar,
			nil,
			0,
			0.30
		)
		addPart(
			acc,
			"AltarEmeraldGlow",
			Vector3.new(1.85, 0.12, 1.85),
			CFrame.new(center.X, topY + 0.78 + 0.17, center.Z),
			emeraldNeon,
			Enum.Material.Neon,
			"",
			nil,
			0.26,
			0
		)
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5) + math.pi * 0.25
			local cCF = CFrame.new(center.X, center.Y, center.Z) * CFrame.Angles(0, a, 0)
			addPart(
				acc,
				"JadeObelisk_" .. i,
				Vector3.new(0.98, boulder.Size.Y * 0.94, 0.76),
				cCF * CFrame.new(0, 0.10, cornerR - 0.12),
				templeMid,
				emTempleMat,
				emTempleVar,
				nil,
				0,
				0.12
			)
			addPart(
				acc,
				"PillarGoldBot_" .. i,
				Vector3.new(1.10, 0.24, 0.88),
				cCF * CFrame.new(0, -halfY * 0.56, cornerR - 0.10),
				antiqueGold,
				goldMat,
				goldVar,
				nil,
				0,
				0.30
			)
			addPart(
				acc,
				"PillarGoldTop_" .. i,
				Vector3.new(1.08, 0.24, 0.86),
				cCF * CFrame.new(0, halfY * 0.68, cornerR - 0.10),
				antiqueGold,
				goldMat,
				goldVar,
				nil,
				0,
				0.30
			)
			addWedge(
				acc,
				"JadeFoot_" .. i,
				Vector3.new(1.04, 1.65, 0.88),
				CFrame.new(center.X, bottomY + 0.54 + 0.825, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.22) * CFrame.Angles(0, math.pi, 0),
				templeStone,
				emTempleMat,
				emTempleVar,
				0,
				0.10
			)
			addWedge(
				acc,
				"JadeCap_" .. i,
				Vector3.new(0.98, 0.78, 0.76),
				CFrame.new(center.X, center.Y + 0.10 + boulder.Size.Y * 0.47 + 0.39, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR - 0.12) * CFrame.Angles(0, math.pi, 0),
				templeMid,
				emTempleMat,
				emTempleVar,
				0,
				0.12
			)
			addPart(
				acc,
				"EmeraldRune_" .. i,
				Vector3.new(0.24, boulder.Size.Y * 0.82, 0.22),
				cCF * CFrame.new(0, 0.14, cornerR + 0.25),
				emeraldNeon,
				Enum.Material.Neon,
				"",
				nil,
				0.20,
				0
			)
			local clusterCF = CFrame.new(center.X, center.Y + halfY * 0.48, center.Z)
				* CFrame.Angles(0, a, 0)
				* CFrame.new(0, 0, cornerR + 0.24)
				* CFrame.Angles(math.rad(34), 0, 0)
			addCrystalCluster(
				acc,
				"EmeraldCluster_" .. i,
				clusterCF,
				1.05,
				Color3.fromRGB(34, 224, 124),
				Enum.Material.Glass,
				"",
				emeraldNeon,
				0.08,
				0.24
			)
			addCrystalSpire(
				acc,
				"AltarGem_" .. i,
				CFrame.new(center.X, topY + 0.78 + 0.34, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 1.45),
				0.30,
				0.48,
				Color3.fromRGB(34, 224, 124),
				Enum.Material.Glass,
				"",
				emeraldNeon,
				0.10,
				0.24
			)
		end
		local crownPos = Vector3.new(center.X, topY + 2.35, center.Z)
		local spinGrp = makeSpinGroup("SpinGroup_EmeraldCrown", crownPos, 0.85, 0.20, 2.0, 0, 0, 0)
		addDoubleCrystal(spinGrp, "HoverEmerald", CFrame.new(crownPos), 0.84, 0.82, Color3.fromRGB(34, 224, 124), Enum.Material.Glass, "", 0.08, 0.26)
		addPart(spinGrp, "HoverEmeraldCore", Vector3.new(0.42, 0.80, 0.42), CFrame.new(crownPos), emeraldNeon, Enum.Material.Neon, "", nil, 0.16, 0)
		for s = 1, 4 do
			local sa = (s - 1) * (math.pi * 0.5)
			local gemCF = CFrame.new(crownPos) * CFrame.Angles(0, sa, 0) * CFrame.new(0, 0, 1.55) * CFrame.Angles(math.rad(14), 0, 0)
			addDoubleCrystal(spinGrp, "OrbitEmerald_" .. s, gemCF, 0.28, 0.38, emeraldNeon, Enum.Material.Glass, "", 0.12, 0.24)
		end
		local haloGrp = makeSpinGroup("SpinGroup_EmeraldHalo", crownPos, -0.70, 0.20, 2.0, math.rad(20), math.rad(-12), 0.5)
		local segLen = (2 * math.pi * 1.95) / 16 * 1.08
		for s = 1, 16 do
			local sa = (s - 1) * (math.pi * 2 / 16)
			local cf = CFrame.new(crownPos) * CFrame.Angles(0, sa, 0) * CFrame.new(0, 0, 1.95)
			addPart(haloGrp, "GoldHalo_" .. s, Vector3.new(segLen, 0.16, 0.16), cf, Color3.fromRGB(255, 214, 78), goldMat, goldVar, nil, 0, 0.34)
		end
		addSmoothRing(haloGrp, "EmeraldInnerHalo", crownPos, 1.65, 0.10, 16, emeraldNeon, Enum.Material.Neon, 0.28)
		haloGrp:PivotTo(CFrame.new(crownPos) * CFrame.Angles(math.rad(20), 0, math.rad(-12)))
	elseif rigTier == 6 then
		-- Tier 6: Adamantium Node with BoulderAdamantium_PBR alloy plating, emitter claws, louver fins & dual-gyro plasma core
		local gunmetal = Color3.fromRGB(34, 42, 54)
		local gunmetalMid = Color3.fromRGB(44, 56, 72)
		local tealAlloy = rigDef.color
		local cyanNeon = rigDef.accentColor
		addOctagonalBase(acc, "ArmorBase", 1.22, 0.56, gunmetal, adamMat, adamVar, 0.22)
		addPart(
			acc,
			"ArmorCollarUpper",
			Vector3.new(boulder.Size.X + 0.72, 0.30, boulder.Size.Z + 0.72),
			CFrame.new(center.X, bottomY + 0.56 + 0.15, center.Z),
			gunmetalMid,
			adamMat,
			adamVar,
			nil,
			0,
			0.25
		)
		addPart(
			acc,
			"EnergyCollar",
			Vector3.new(boulder.Size.X + 0.78, 0.14, boulder.Size.Z + 0.78),
			CFrame.new(center.X, bottomY + 0.90, center.Z),
			cyanNeon,
			Enum.Material.Neon,
			"",
			nil,
			0.24,
			0
		)
		addTopBevelCrown(acc, "ArmorCrown", 0.84, 0.64, gunmetalMid, adamMat, adamVar, 0.24)
		addPart(
			acc,
			"TopCorePlate",
			Vector3.new(2.5, 0.16, 2.5),
			CFrame.new(center.X, topY + 0.84 + 0.08, center.Z),
			cyanNeon,
			Enum.Material.Neon,
			"",
			nil,
			0.26,
			0
		)
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5) + math.pi * 0.25
			local faceA = (i - 1) * (math.pi * 0.5)
			local cCF = CFrame.new(center.X, center.Y, center.Z) * CFrame.Angles(0, a, 0)
			addPart(acc, "ArmorPylon_" .. i, Vector3.new(1.02, boulder.Size.Y * 0.96, 0.80), cCF * CFrame.new(0, 0.08, cornerR - 0.10), gunmetal, adamMat, adamVar, nil, 0, 0.24)
			addWedge(
				acc,
				"PylonFoot_" .. i,
				Vector3.new(1.08, 1.72, 0.94),
				CFrame.new(center.X, bottomY + 0.56 + 0.86, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.26) * CFrame.Angles(0, math.pi, 0),
				gunmetal,
				adamMat,
				adamVar,
				0,
				0.24
			)
			addPart(
				acc,
				"StabilizerStrut_" .. i,
				Vector3.new(0.28, 1.35, 0.30),
				CFrame.new(center.X, bottomY + 0.56 + 0.55, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.42) * CFrame.Angles(math.rad(-26), 0, 0),
				tealAlloy,
				Enum.Material.Metal,
				"",
				nil,
				0,
				0.30
			)
			addWedge(
				acc,
				"PylonCap_" .. i,
				Vector3.new(1.02, 0.84, 0.80),
				CFrame.new(center.X, center.Y + 0.08 + boulder.Size.Y * 0.48 + 0.42, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR - 0.10) * CFrame.Angles(0, math.pi, 0),
				gunmetalMid,
				adamMat,
				adamVar,
				0,
				0.24
			)
			-- Inward-aimed upper plasma emitter claw targeting the hovering reactor core
			local clawCF = CFrame.new(center.X, topY + 0.72, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR - 0.35) * CFrame.Angles(math.rad(-28), 0, 0)
			addWedge(acc, "EmitterClaw_" .. i, Vector3.new(0.56, 1.15, 0.52), clawCF, gunmetalMid, adamMat, adamVar, 0, 0.24)
			addPart(acc, "EmitterTip_" .. i, Vector3.new(0.26, 0.36, 0.26), clawCF * CFrame.new(0, 0.65, 0.06), cyanNeon, Enum.Material.Neon, "", nil, 0.18, 0)
			-- Brushed-teal titanium collar clamps
			addPart(acc, "PylonClampBot_" .. i, Vector3.new(1.16, 0.26, 0.92), cCF * CFrame.new(0, -halfY * 0.42, cornerR - 0.08), tealAlloy, Enum.Material.Metal, "", nil, 0, 0.30)
			addPart(acc, "PylonClampTop_" .. i, Vector3.new(1.14, 0.26, 0.90), cCF * CFrame.new(0, halfY * 0.42, cornerR - 0.08), tealAlloy, Enum.Material.Metal, "", nil, 0, 0.30)
			addPart(acc, "Conduit_" .. i, Vector3.new(0.24, boulder.Size.Y * 0.84, 0.24), cCF * CFrame.new(0, 0.12, cornerR + 0.26), cyanNeon, Enum.Material.Neon, "", nil, 0.20, 0)
			-- Louver fin along each bevel slope
			addPart(
				acc,
				"LouverFin_" .. i,
				Vector3.new(1.85, 0.14, 0.36),
				CFrame.new(center.X, topY + 0.44, center.Z) * CFrame.Angles(0, faceA, 0) * CFrame.new(0, 0, halfXZ * 0.84) * CFrame.Angles(math.rad(32), 0, 0),
				tealAlloy,
				Enum.Material.Metal,
				"",
				nil,
				0,
				0.28
			)
		end
		local prismPos = Vector3.new(center.X, topY + 2.50, center.Z)
		local spinGrp = makeSpinGroup("SpinGroup_CorePrism", prismPos, 1.1, 0.16, 2.2, 0, 0, 0)
		addDoubleCrystal(spinGrp, "AdamantiumPrism", CFrame.new(prismPos), 0.88, 0.78, tealAlloy, adamMat, adamVar, 0, 0.35)
		addPart(spinGrp, "PrismHeart", Vector3.new(0.42, 0.82, 0.42), CFrame.new(prismPos), cyanNeon, Enum.Material.Neon, "", nil, 0.16, 0)
		addPart(spinGrp, "PlasmaField", Vector3.new(1.85, 1.85, 1.85), CFrame.new(prismPos), Color3.fromRGB(115, 250, 255), Enum.Material.ForceField, "", Enum.PartType.Ball, 0.20, 0)
		local ringAGrp = makeSpinGroup("SpinGroup_ReactorRingA", prismPos, 1.0, 0.16, 2.2, math.rad(22), math.rad(-14), 0.2)
		addSmoothRing(ringAGrp, "ReactorRingA", prismPos, 2.05, 0.15, 16, cyanNeon, Enum.Material.Neon, 0.26)
		ringAGrp:PivotTo(CFrame.new(prismPos) * CFrame.Angles(math.rad(22), 0, math.rad(-14)))
		local ringBGrp = makeSpinGroup("SpinGroup_ReactorRingB", prismPos, -1.3, 0.16, 2.2, math.rad(-24), math.rad(18), 0.9)
		addSmoothRing(ringBGrp, "ReactorRingB", prismPos, 2.45, 0.14, 16, gunmetalMid, Enum.Material.Metal, 0)
		for p = 1, 4 do
			local pa = (p - 1) * (math.pi * 0.5)
			addPart(ringBGrp, "CapacitorPod_" .. p, Vector3.new(0.38, 0.26, 0.34), CFrame.new(prismPos) * CFrame.Angles(0, pa, 0) * CFrame.new(0, 0, 2.45), cyanNeon, Enum.Material.Neon, "", nil, 0.20, 0)
		end
		ringBGrp:PivotTo(CFrame.new(prismPos) * CFrame.Angles(math.rad(-24), 0, math.rad(18)))
	elseif rigTier == 7 then
		-- Tier 7: Diamond Geode with BoulderGeodeCrust_PBR cracked outer rock walls bursting with MutCrystal_PBR diamond clusters
		local crustDark = Color3.fromRGB(54, 58, 76)
		local crustUpper = Color3.fromRGB(64, 68, 90)
		local sapphireRim = Color3.fromRGB(72, 165, 255)
		addOctagonalBase(acc, "GeodeCrustBase", 1.32, 0.64, crustDark, geodeCrustMat, geodeCrustVar, 0)
		addPart(
			acc,
			"GeodeCrustUpper",
			Vector3.new(boulder.Size.X + 0.80, 0.32, boulder.Size.Z + 0.80),
			CFrame.new(center.X, bottomY + 0.64 + 0.16, center.Z),
			crustUpper,
			geodeCrustMat,
			geodeCrustVar,
			nil,
			0,
			0
		)
		addPart(
			acc,
			"SapphireSeam",
			Vector3.new(boulder.Size.X + 0.86, 0.12, boulder.Size.Z + 0.86),
			CFrame.new(center.X, bottomY + 0.98, center.Z),
			sapphireRim,
			Enum.Material.Neon,
			"",
			nil,
			0.30,
			0
		)
		addTopBevelCrown(acc, "DiamondBevelCrown", 0.78, 0.58, Color3.fromRGB(118, 234, 255), Enum.Material.Ice, "", 0.28)
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5) + math.pi * 0.25
			-- Thick jagged outer geode rock shell cradling lower & corner faces
			addWedge(
				acc,
				"CrustShell_" .. i,
				Vector3.new(1.95, 2.95, 1.35),
				CFrame.new(center.X, bottomY + 0.64 + 1.475, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.12) * CFrame.Angles(0, math.pi, 0),
				crustDark,
				geodeCrustMat,
				geodeCrustVar,
				0,
				0
			)
			addPart(
				acc,
				"CrustRib_" .. i,
				Vector3.new(1.10, boulder.Size.Y * 0.74, 0.84),
				CFrame.new(center.X, bottomY + 0.64 + boulder.Size.Y * 0.37, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR - 0.10),
				crustUpper,
				geodeCrustMat,
				geodeCrustVar,
				nil,
				0,
				0
			)
			addWedge(
				acc,
				"CrustShard_" .. i,
				Vector3.new(0.88, 1.15, 0.74),
				CFrame.new(center.X, bottomY + 0.64 + 0.575, center.Z) * CFrame.Angles(0, a + 0.24, 0) * CFrame.new(0, 0, cornerR + 0.34) * CFrame.Angles(0, math.pi, 0),
				crustDark,
				geodeCrustMat,
				geodeCrustVar,
				0,
				0
			)
			-- Large protruding corner diamond clusters bursting out past the geode shell
			local clusterCF = CFrame.new(center.X, center.Y + halfY * 0.52, center.Z)
				* CFrame.Angles(0, a, 0)
				* CFrame.new(0, 0, cornerR + 0.22)
				* CFrame.Angles(math.rad(34), 0, 0)
			addCrystalCluster(
				acc,
				"DiamondCluster_" .. i,
				clusterCF,
				1.18,
				Color3.fromRGB(142, 240, 255),
				Enum.Material.Glass,
				"",
				rigDef.accentColor,
				0.08,
				0.35
			)
			-- Tall crown spires + flanking teeth
			local topSpireCF = CFrame.new(center.X, topY + 0.78 + 0.32, center.Z)
				* CFrame.Angles(0, a + math.pi * 0.25, 0)
				* CFrame.new(0, 0, halfXZ * 0.52)
				* CFrame.Angles(math.rad(16), 0, 0)
			addCrystalSpire(acc, "CrownDiamond_" .. i, topSpireCF, 0.56, 1.38, Color3.fromRGB(142, 240, 255), Enum.Material.Glass, "", rigDef.accentColor, 0.08, 0.35)
			local toothCF = CFrame.new(center.X, topY + 0.78 + 0.18, center.Z)
				* CFrame.Angles(0, a, 0)
				* CFrame.new(0, 0, halfXZ * 0.62)
				* CFrame.Angles(math.rad(22), 0, 0)
			addCrystalSpire(acc, "CrownTooth_" .. i, toothCF, 0.38, 0.92, rigDef.accentColor, Enum.Material.Glass, "", rigDef.accentColor, 0.10, 0.28)
		end
		local crownPos = Vector3.new(center.X, topY + 2.65, center.Z)
		local spinGrp = makeSpinGroup("SpinGroup_DiamondCrown", crownPos, 0.80, 0.20, 2.0, 0, 0, 0)
		addDoubleCrystal(spinGrp, "CentralDiamond", CFrame.new(crownPos), 1.02, 0.92, Color3.fromRGB(150, 244, 255), Enum.Material.Glass, "", 0.06, 0.38)
		addPart(spinGrp, "DiamondCore", Vector3.new(0.46, 0.94, 0.46), CFrame.new(crownPos), rigDef.accentColor, Enum.Material.Neon, "", nil, 0.16, 0)
		addPart(spinGrp, "DiamondPrismAura", Vector3.new(1.90, 1.90, 1.90), CFrame.new(crownPos), rigDef.color, Enum.Material.ForceField, "", Enum.PartType.Ball, 0.25, 0)
		for s = 1, 6 do
			local sa = (s - 1) * (math.pi * 2 / 6)
			local shardCF = CFrame.new(crownPos) * CFrame.Angles(0, sa, 0) * CFrame.new(0, (if s % 2 == 0 then 0.22 else -0.18), 2.25) * CFrame.Angles(math.rad(16), 0, 0)
			addDoubleCrystal(spinGrp, "OrbitDiamond_" .. s, shardCF, 0.36, 0.48, rigDef.accentColor, Enum.Material.Glass, "", 0.12, 0.26)
		end
		local ringAGrp = makeSpinGroup("SpinGroup_DiamondRingA", crownPos, 0.85, 0.20, 2.0, math.rad(20), math.rad(14), 0.3)
		addSmoothRing(ringAGrp, "DiamondRingA", crownPos, 2.15, 0.13, 16, rigDef.accentColor, Enum.Material.Neon, 0.30)
		ringAGrp:PivotTo(CFrame.new(crownPos) * CFrame.Angles(math.rad(20), 0, math.rad(14)))
		local ringBGrp = makeSpinGroup("SpinGroup_DiamondRingB", crownPos, -1.05, 0.20, 2.0, math.rad(-22), math.rad(-16), 1.0)
		addSmoothRing(ringBGrp, "DiamondRingB", crownPos, 2.60, 0.12, 16, sapphireRim, Enum.Material.Neon, 0.34)
		ringBGrp:PivotTo(CFrame.new(crownPos) * CFrame.Angles(math.rad(-22), 0, math.rad(-16)))
	elseif rigTier >= 8 then
		-- Tier 8: Void Monolith — Stepped PBR cosmic-obsidian foundation, sculpted obelisk buttresses,
		-- faceted void crystal clusters, and a floating singularity & counter-rotating rings above the crown.
		local obsidianVoid = Color3.fromRGB(52, 28, 92)
		local pillarVoid = Color3.fromRGB(58, 30, 104)
		local crystalBody = Color3.fromRGB(110, 48, 212)
		local neonMagenta = rigDef.accentColor -- (224, 105, 255)

		-- Stepped Cosmic-Obsidian Foundation (strictly above bottomY)
		addPart(
			acc,
			"VoidPlinthLower",
			Vector3.new(boulder.Size.X + 1.24, 0.48, boulder.Size.Z + 1.24),
			CFrame.new(center.X, bottomY + 0.24, center.Z),
			obsidianVoid,
			voidMat,
			voidVar,
			nil,
			0,
			0.12
		)
		addPart(
			acc,
			"VoidPlinthUpper",
			Vector3.new(boulder.Size.X + 0.68, 0.36, boulder.Size.Z + 0.68),
			CFrame.new(center.X, bottomY + 0.66, center.Z),
			pillarVoid,
			voidMat,
			voidVar,
			nil,
			0,
			0.14
		)
		addPart(
			acc,
			"VoidBaseTrim",
			Vector3.new(boulder.Size.X + 0.76, 0.12, boulder.Size.Z + 0.76),
			CFrame.new(center.X, bottomY + 0.86, center.Z),
			neonMagenta,
			Enum.Material.Neon,
			"",
			nil,
			0.28,
			0
		)

		-- 4 Corner Obelisk-Buttresses & Upper-Corner Void Crystal Clusters
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5) + math.pi * 0.25
			local cornerBaseCF = CFrame.new(center.X, center.Y, center.Z) * CFrame.Angles(0, a, 0)
			addPart(
				acc,
				"ObeliskPillar_" .. i,
				Vector3.new(1.06, boulder.Size.Y * 0.94, 0.86),
				cornerBaseCF * CFrame.new(0, 0.14, cornerR - 0.12),
				pillarVoid,
				voidMat,
				voidVar,
				nil,
				0,
				0.14
			)
			addWedge(
				acc,
				"ObeliskFoot_" .. i,
				Vector3.new(1.12, 1.85, 0.96),
				CFrame.new(center.X, bottomY + 0.48 + 0.925, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR + 0.28) * CFrame.Angles(0, math.pi, 0),
				obsidianVoid,
				voidMat,
				voidVar,
				0,
				0.12
			)
			addWedge(
				acc,
				"ObeliskCap_" .. i,
				Vector3.new(1.06, 0.92, 0.86),
				CFrame.new(center.X, center.Y + 0.14 + boulder.Size.Y * 0.47 + 0.46, center.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, cornerR - 0.12) * CFrame.Angles(0, math.pi, 0),
				pillarVoid,
				voidMat,
				voidVar,
				0,
				0.14
			)
			addPart(
				acc,
				"VoidVein_" .. i,
				Vector3.new(0.22, boulder.Size.Y * 0.84, 0.20),
				cornerBaseCF * CFrame.new(0, 0.18, cornerR + 0.28),
				neonMagenta,
				Enum.Material.Neon,
				"",
				nil,
				0.22,
				0
			)

			-- Upper-corner crystal cluster
			local clusterCF = CFrame.new(center.X, center.Y + halfY * 0.56, center.Z)
				* CFrame.Angles(0, a, 0)
				* CFrame.new(0, 0, cornerR - 0.05)
				* CFrame.Angles(math.rad(28), 0, 0)
			addCrystalCluster(
				acc,
				"VoidCluster_" .. i,
				clusterCF,
				1.10,
				crystalBody,
				voidMat,
				voidVar,
				neonMagenta,
				0.04,
				0.22
			)
		end

		-- Stepped Obsidian Crown Cap + Glowing Void Rune Pad
		addPart(
			acc,
			"VoidCrownCap",
			Vector3.new(boulder.Size.X * 0.72, 0.44, boulder.Size.Z * 0.72),
			CFrame.new(center.X, topY + 0.22, center.Z),
			obsidianVoid,
			voidMat,
			voidVar,
			nil,
			0,
			0.14
		)
		addPart(
			acc,
			"VoidRunePad",
			Vector3.new(2.7, 0.14, 2.7),
			CFrame.new(center.X, topY + 0.50, center.Z),
			neonMagenta,
			Enum.Material.Neon,
			"",
			nil,
			0.30,
			0
		)

		-- Floating Animated Void Singularity & Dual Counter-Rotating Rings (strictly above topY)
		local singPos = Vector3.new(center.X, topY + 2.45, center.Z)

		local coreGrp = makeSpinGroup("SpinGroup_VoidCore", singPos, 0.9, 0.22, 2.0, 0, 0, 0)
		addDoubleCrystal(coreGrp, "SingularityGem", CFrame.new(singPos), 0.96, 0.88, pillarVoid, voidMat, voidVar, 0, 0.24)
		addPart(coreGrp, "SingularityHeart", Vector3.new(0.46, 0.92, 0.46), CFrame.new(singPos), neonMagenta, Enum.Material.Neon, "", nil, 0.15, 0)
		addPart(coreGrp, "SingularityAura", Vector3.new(2.1, 2.1, 2.1), CFrame.new(singPos), neonMagenta, Enum.Material.ForceField, "", Enum.PartType.Ball, 0.15, 0)

		local ringAGrp = makeSpinGroup("SpinGroup_VoidRingA", singPos, 0.75, 0.12, 2.0, math.rad(22), math.rad(14), 0)
		addSmoothRing(ringAGrp, "VoidRingA", singPos, 2.35, 0.16, 16, rigDef.color, Enum.Material.Neon, 0.28)
		ringAGrp:PivotTo(CFrame.new(singPos) * CFrame.Angles(math.rad(22), 0, math.rad(14)))

		local ringBGrp = makeSpinGroup("SpinGroup_VoidRingB", singPos, -1.05, 0.12, 2.0, math.rad(-24), math.rad(-18), 1.2)
		addSmoothRing(ringBGrp, "VoidRingB", singPos, 2.85, 0.14, 16, neonMagenta, Enum.Material.Neon, 0.34)
		ringBGrp:PivotTo(CFrame.new(singPos) * CFrame.Angles(math.rad(-24), 0, math.rad(-18)))

		local shardsGrp = makeSpinGroup("SpinGroup_VoidShards", singPos, -0.60, 0.24, 2.4, 0, 0, 0.6)
		for s = 1, 4 do
			local sa = (s - 1) * (math.pi * 0.5)
			local shardCF = CFrame.new(singPos) * CFrame.Angles(0, sa, 0) * CFrame.new(0, 0, 3.25) * CFrame.Angles(math.rad(16), 0, 0)
			addDoubleCrystal(shardsGrp, "OrbitVoidShard_" .. s, shardCF, 0.36, 0.52, crystalBody, voidMat, voidVar, 0, 0.22)
			addPart(shardsGrp, "OrbitVoidGlow_" .. s, Vector3.new(0.16, 0.42, 0.16), shardCF, neonMagenta, Enum.Material.Neon, "", nil, 0.2, 0)
		end
	end

	if rigTier >= 3 then
		local light = Instance.new("PointLight")
		light.Name = "RigGlow"
		light.Color = rigDef.accentColor
		light.Range = 8.5 + (rigTier - 3) * 1.05
		light.Brightness = 0.35 + (rigTier - 3) * 0.10
		light.Shadows = false
		light.Parent = boulder
	end
	if rigTier >= 4 then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "RigSparkles"
		pe.Rate = if rigTier >= 8 then 12 elseif rigTier >= 7 then 10 elseif rigTier >= 6 then 8 elseif rigTier >= 5 then 7 else 6
		pe.Speed = NumberRange.new(1.5, 3.8)
		pe.Lifetime = NumberRange.new(0.9, 1.6)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.26), NumberSequenceKeypoint.new(1, 0) })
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

	trophy.Parent = plotModel
	SignageBuilder.ensureTrophyPlaque(trophy)
	return trophy
end

local function syncFindDisplay(
	container: Instance,
	name: "DisplayFind" | "TrophyDisplay",
	find: DataService.FindInstance,
	origin: CFrame,
	isGrand: boolean?
): Model
	local sizeId = find.sizeId or "Normal"
	local appearance = string.format("%s:%s:%s", find.findId, find.mutationId, sizeId)
	local existing = container:FindFirstChild(name)
	if existing and existing:IsA("Model") and existing:GetAttribute("Appearance") == appearance
		and existing:GetAttribute("DisplayOrigin") == origin then
		return existing
	end

	local display = ModelFactory.buildFindModel(find.findId, find.mutationId, origin, sizeId, isGrand)
	display.Name = name
	display:SetAttribute("Appearance", appearance)
	display:SetAttribute("DisplayOrigin", origin)
	if name == "TrophyDisplay" then
		local sizeDef = DrillMath.getSizeDef(sizeId)
		local showcaseScale = math.clamp(1.45 / math.max(1, sizeDef.visualScale * 0.65), 1.15, 1.55)
		display.WorldPivot = origin
		display:ScaleTo(display:GetScale() * showcaseScale)
	elseif find.mutationId == "Void" then
		ModelFactory.addVoidPedestalAura(display)
	end

	if existing then
		existing:Destroy()
	end
	display.Parent = container
	return display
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
		local rigTier = if profile
			then math.clamp(profile.equippedRigTier or profile.rigTier or 1, 1, profile.rigTier or 1)
			else 1
		local rigDef = GameConfig.RigsByTier[rigTier] or GameConfig.RIG_TIERS[1]
		if boulder then
			boulder.Color = rigDef.color
			if rigTier == 3 then
				local gvMat, gvVar = resolvePbrVariant("BoulderGoldVeins_PBR", rigDef.material)
				boulder.Material = gvMat
				boulder.MaterialVariant = gvVar
				boulder.Reflectance = 0.10
			elseif rigTier == 4 then
				local molMat, molVar = resolvePbrVariant("MutMolten_PBR", rigDef.material)
				boulder.Material = molMat
				boulder.MaterialVariant = molVar
				boulder.Reflectance = 0.08
			elseif rigTier == 5 then
				local emMat, emVar = resolvePbrVariant("BoulderEmeraldTemple_PBR", rigDef.material)
				boulder.Material = emMat
				boulder.MaterialVariant = emVar
				boulder.Reflectance = 0.14
			elseif rigTier == 6 then
				local adMat, adVar = resolvePbrVariant("BoulderAdamantium_PBR", rigDef.material)
				boulder.Material = adMat
				boulder.MaterialVariant = adVar
				boulder.Reflectance = 0.24
			elseif rigTier == 7 then
				boulder.Material = Enum.Material.Ice
				boulder.MaterialVariant = ""
				boulder.Reflectance = 0.28
			elseif rigTier >= 8 then
				local voidMat, voidVar = resolvePbrVariant("MutVoid_PBR", rigDef.material)
				boulder.Material = voidMat
				boulder.MaterialVariant = voidVar
				boulder.Reflectance = 0.14
			else
				boulder.Material = rigDef.material
				boulder.MaterialVariant = ""
				boulder.Reflectance = 0
			end
			boulder.TopSurface = Enum.SurfaceType.Smooth
			boulder.BottomSurface = Enum.SurfaceType.Smooth
			boulder.FrontSurface = Enum.SurfaceType.Smooth
			boulder.BackSurface = Enum.SurfaceType.Smooth
			boulder.LeftSurface = Enum.SurfaceType.Smooth
			boulder.RightSurface = Enum.SurfaceType.Smooth

			local scale = 4.6 + (rigTier - 1) * 0.45
			local boulderH = scale * 0.85
			boulder.Size = Vector3.new(scale, boulderH, scale)
			local pos = boulder.Position
			local trainZone = quarryPad and quarryPad:FindFirstChild("TrainZone")
			local surfaceY = if trainZone and trainZone:IsA("BasePart")
				then (trainZone.Position.Y + trainZone.Size.Y * 0.5)
				else (WorldBuilder.DECK_Y + 1.15)
			boulder.CFrame = CFrame.new(pos.X, surfaceY + boulderH * 0.5, pos.Z)
			local accents = boulderHolder:FindFirstChild("QuarryRigAccents")
			if not accents or accents:GetAttribute("RigTier") ~= rigTier
				or accents:GetAttribute("BoulderCFrame") ~= boulder.CFrame
				or accents:GetAttribute("BoulderSize") ~= boulder.Size then
				rebuildQuarryRigVisuals(boulderHolder, boulder, rigTier, rigDef)
			end

			if quarryPad and quarryPad:IsA("Model") then
				SignageBuilder.updateQuarrySign(quarryPad, rigTier, rigDef)
			end

			local prompt = boulder:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				prompt:Destroy()
			end
		end
	end

	-- Vault Sign Kiosk (exact amount is rendered client-side only for the plot owner)
	local cashVault = plotModel:FindFirstChild("CashVault")
	if cashVault and cashVault:IsA("Model") then
		if not cashVault:FindFirstChild("VaultSignKiosk") then
			SignageBuilder.ensureVaultSign(cashVault)
		end
		SignageBuilder.updateVaultSignVisitor(cashVault)
	end

	-- Pedestals
	local pedestals = plotModel:FindFirstChild("Pedestals")
	if not pedestals then
		return
	end

	local entrance = plotModel:FindFirstChild("EntranceStep")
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
			local isGrand = MuseumService.isGrandSlot(slot)
			local unlocked = if profile
				then MuseumService.isSlotUnlocked(profile, slot)
				else (slot <= GameConfig.DEFAULT_UNLOCKED_SLOTS or slot == (GameConfig.GRAND_SLOT_START or 9))
			if topTrim then
				topTrim.Color = if unlocked
					then Color3.fromRGB(90, 200, 255)
					elseif isGrand then Color3.fromRGB(196, 134, 88)
					else Color3.fromRGB(185, 75, 75)
				if isGrand then
					topTrim.Material = if unlocked then Enum.Material.Neon else Enum.Material.Plastic
				end
			end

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
					local origin = base.Position + Vector3.new(0, base.Size.Y * 0.5 + 0.25, 0)
					local front = if entrance and entrance:IsA("BasePart")
						then entrance.Position - origin
						else Vector3.zAxis
					local direction = Vector3.new(front.X, 0, front.Z)
					local originCF = CFrame.lookAlong(origin, if direction.Magnitude > 0.001 then direction else Vector3.zAxis)
					local disp = syncFindDisplay(pModel, "DisplayFind", findInst, originCF, isGrand)
					local ext = disp:GetExtentsSize()
					requiredHeight = ext.Y + 1.0
					requiredSpan = math.max(ext.X, ext.Z) + 0.9
				end
				if findDef and profile then
					local cps = DrillMath.computeFindCashPerSec(findInst.findId, findInst.mutationId, profile.rebirths, sizeId)
					local mult = DrillMath.computeFindMultiplier(findInst.mutationId, profile.rebirths, sizeId)
					local rarityDef = GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common
					local sizePrefix = if sizeId ~= "Normal" then (sizeDef.name .. " ") else ""
					local mutPrefix = if findInst.mutationId ~= "Normal" then (mutDef.name .. " ") else ""
					local wtText = if findInst.weightKg then DrillMath.formatWeight(findInst.weightKg) else ""
					SignageBuilder.updatePedestalPlaque(pModel :: Model, {
						mode = "occupied",
						slot = slot,
						name = string.format("%s%s%s", sizePrefix, mutPrefix, findDef.name),
						nameColor = if findInst.mutationId ~= "Normal" then mutDef.color else sizeDef.color,
						cpsText = "$" .. DrillMath.formatNumber(cps) .. "/s",
						multText = DrillMath.formatMultiplier(mult),
						weightText = wtText,
						rarityName = rarityDef.name,
						rarityColor = rarityDef.color,
					})
				end
				if prompt then
					prompt.ActionText = "Manage Pedestal"
					prompt.ObjectText = if findDef then findDef.name else "Find"
				end
			elseif unlocked then
				SignageBuilder.updatePedestalPlaque(pModel :: Model, {
					mode = "empty",
					slot = slot,
				})
				if prompt then
					prompt.ActionText = "Place Find"
					prompt.ObjectText = if isGrand then ("Grand Platform #" .. slot) else ("Pedestal #" .. slot)
				end
			else
				local cost = MuseumService.getSlotUnlockCost(slot) or 0
				SignageBuilder.updatePedestalPlaque(pModel :: Model, {
					mode = "locked",
					slot = slot,
					unlockCostText = DrillMath.formatNumber(cost),
				})
				if prompt then
					prompt.ActionText = if isGrand then "Unlock Grand Platform" else "Unlock Slot"
					prompt.ObjectText = "$" .. DrillMath.formatNumber(cost)
				end
			end

			if requiredHeight == nil then
				local display = pModel:FindFirstChild("DisplayFind")
				if display then
					display:Destroy()
				end
			end
			updateGlassCase(pModel :: Model, unlocked, requiredHeight, requiredSpan)
		end
	end

	-- Centerpiece Trophy Pedestal (showcases owner's #1 highest-income find at 1.45x scale)
	local trophy = ensureTrophyPedestal(plotModel)
	if trophy then
		local plinth = trophy:FindFirstChild("TrophyPlinth") :: BasePart?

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
			syncFindDisplay(trophy, "TrophyDisplay", bestInst, originCF)
			if findDef then
				local oneIn = DrillMath.computeBaseOneIn(bestInst.findId, bestInst.mutationId, sizeId)
				local sizePrefix = if sizeId ~= "Normal" then (string.upper(sizeDef.name) .. " ") else ""
				local mutPrefix = if bestInst.mutationId ~= "Normal" then (string.upper(mutDef.name) .. " ") else ""
				SignageBuilder.updateTrophyPlaque(
					trophy,
					string.format("%s%s%s", sizePrefix, mutPrefix, findDef.name),
					if bestInst.mutationId ~= "Normal" then mutDef.color else Color3.fromRGB(255, 220, 85),
					DrillMath.formatOneIn(oneIn),
					"$" .. DrillMath.formatNumber(bestCps) .. "/s"
				)
			end
		else
			local display = trophy:FindFirstChild("TrophyDisplay")
			if display then
				display:Destroy()
			end
			SignageBuilder.updateTrophyPlaque(trophy, nil, nil, nil, nil)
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
		cashPerSec = MuseumService.getCashPerSec(profile) * SeasonService.getMultipliers().cash,
		vaultCap = MuseumService.getVaultCapacity(profile),
		isTraining = trainingStates[player.UserId] == true,
		shop = ShopService.getSnapshot(),
		uniqueIndexCount = countDiscovered(profile.discovered),
		perfectStreak = perfectStreaks[player.UserId] or 0,
		museumSetBonus = MuseumService.getSetBonus(profile),
		isAdmin = isServerAdmin(player),
		canStartSeason = canStartSeason(player),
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

local function broadcastDevMessage(sender: string?, text: string)
	for _, target in ipairs(Players:GetPlayers()) do
		StateSync:FireClient(target, {
			devBroadcast = {
				sender = sender,
				text = text,
			},
		})
	end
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

local function getPlotSpawn(plotIndex: number): CFrame
	local plotX = WorldBuilder.PLOT_XS[plotIndex] or 0
	return CFrame.new(plotX, WorldBuilder.DECK_Y + 4, WorldBuilder.PLOT_SPAWN_Z)
end

local function teleportToPlot(player: Player, plotIndex: number)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		hrp.CFrame = getPlotSpawn(plotIndex)
	end
end

LuckObby.start(function(player)
	local plotIndex = playerPlots[player.UserId]
	return if plotIndex then getPlotSpawn(plotIndex) else nil
end)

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
		syncPlotVisuals(i, nil, nil)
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
	LuckObby.syncReward(player, profile)
	syncPasses(player, profile)
	local plotIndex = claimOpenPlot(player)
	player:SetAttribute("EquippedBitId", profile.equippedBitId)
	if profile.bestDepth > serverBestDepth then
		serverBestDepth = profile.bestDepth
		serverBestHolder = player.DisplayName
	end

	-- Offline earnings (capped at GameConfig.OFFLINE_CAP_SEC)
	local elapsed = math.max(0, os.time() - (profile.lastLogoutUtc or os.time()))
	local offlineCash = DrillMath.computeOfflineEarnings(MuseumService.getPlacedItems(profile), elapsed, profile.rebirths)
	if offlineCash > 0 then
		profile.vaultCash += offlineCash
	end

	syncPlotVisuals(plotIndex, player, profile)
	LeaderboardService.syncPlayer(player, profile, false)

	local function setupCharacter(char: Model)
		task.wait(0.15)
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			hrp.CFrame = getPlotSpawn(plotIndex)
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

-- Pending rare discovery broadcasts (held until client actually reveals the relic so digging is never spoiled!)
local discoveryAnnouncementSeq = 0
local pendingRareDiscoveries: {
	[number]: {
		token: number,
		msg: string,
		annColor: { number },
		vfx: { [string]: any },
	},
} = {}

local function flushPendingDiscovery(userId: number, expectedToken: number?)
	local entry = pendingRareDiscoveries[userId]
	if not entry then
		return
	end
	if expectedToken ~= nil and entry.token ~= expectedToken then
		return
	end
	pendingRareDiscoveries[userId] = nil
	for _, other in ipairs(Players:GetPlayers()) do
		StateSync:FireClient(other, {
			announcement = entry.msg,
			announcementColor = entry.annColor,
		})
	end
	if DrillVFXEvent then
		DrillVFXEvent:FireAllClients(entry.vfx)
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	joiningUsers[player.UserId] = nil
	player:SetAttribute("IsTraining", false)
	local plotIndex = playerPlots[player.UserId]
	local profile = DataService.getProfile(player)
	if profile then
		LeaderboardService.syncPlayer(player, profile, true)
	end
	DataService.releaseProfile(player)
	playerPlots[player.UserId] = nil
	lastDrillAt[player.UserId] = nil
	lastVaultTouchAt[player.UserId] = nil
	trainingStates[player.UserId] = nil
	trainingCooldownUntil[player.UserId] = nil
	lastTrainingTickAt[player.UserId] = nil
	trainingChainHits[player.UserId] = nil
	lastTrainingHitAt[player.UserId] = nil
	lastTrainingChainAt[player.UserId] = nil
	trainingPulseSeq[player.UserId] = nil
	lastAdminBroadcastAt[player.UserId] = nil
	perfectStreaks[player.UserId] = nil
	pendingGifts[player.UserId] = nil
	pendingRareDiscoveries[player.UserId] = nil
	if plotIndex and plotOwners[plotIndex] == player then
		plotOwners[plotIndex] = nil
		syncPlotVisuals(plotIndex, nil, nil)
	end
end)

game:BindToClose(function()
	DataService.saveAll()
	LeaderboardService.flushAll()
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

	local season = SeasonService.getMultipliers()

	local baseDepth = DrillMath.computeDepth(
		profile.power,
		timingScore,
		bitDef,
		profile.rebirths,
		profile.passes.DoublePower
	) + (bitDef.bonusStartDepth or 0)
	local odDepthMult = if isOverdrive then 1.15 else 1.0
	local critDepthMult = if isSupercharged then 1.35 else 1.0
	local baseDepthMeters = math.floor(DrillMath.clamp(baseDepth * odDepthMult * critDepthMult, 1, GameConfig.MAX_DEPTH) + 0.5)
	local depositSeed = math.random(1, 2147483647)
	local bitScale = ModelFactory.getDrillBitScale(bitDef.id)
	local cashRateBase = math.max(10, MuseumService.getCashPerSec(profile))
	local powerRateBase = computeTrainingPowerRate(profile)
	local depositRes = StratumDeposits.resolvePlungeHits(
		depositSeed,
		baseDepthMeters,
		bitScale,
		cashRateBase,
		powerRateBase,
		season.cash
	)

	if depositRes.bonusCash > 0 then
		profile.cash += depositRes.bonusCash
	end
	if depositRes.bonusPower > 0 then
		profile.power += depositRes.bonusPower
	end

	local depthMeters = depositRes.finalDepth
	local breached = DrillMath.getBreachedStrata(depthMeters)
	local uniqueCount = countDiscovered(profile.discovered)
	local setBonus = MuseumService.getSetBonus(profile)
	local milestoneLuckBonus = DrillMath.getDepthMilestoneLuckBonus(profile.claimedDepthMilestones)
	local baseLuck = DrillMath.computeEffectiveLuck(breached, bitDef, uniqueCount, profile.passes.DoubleLuck)
	local odLuckMult = if isOverdrive then 1.25 else 1.0
	local effectiveLuck = baseLuck * (1 + setBonus.luckBonus + milestoneLuckBonus) * (1 + depositRes.luckBonus) * odLuckMult * season.luck * LuckObby.getLuckMultiplier(profile)
	local totalMutBonus = bitDef.mutationBonus + (if isSupercharged then 0.15 else 0) + depositRes.mutationBonus
	local findDef, mutDef = DrillMath.rollFind(breached, effectiveLuck, totalMutBonus, nil, season.rare)
	if bitDef.guaranteedMutation == true and mutDef.id == "Normal" then
		mutDef = DrillMath.rollMutationForced(totalMutBonus)
	end
	local sizeDef, weightKg = DrillMath.rollSize(effectiveLuck, bitDef.guaranteedMinSize, nil, depositRes.sizeBonus)

	local prevBestDepth = profile.bestDepth
	local prevServerBest = serverBestDepth
	local prevServerHolder = serverBestHolder

	local isNewDiscovery = not profile.discovered[findDef.id]
	profile.discovered[findDef.id] = true
	DataService.recordMutationDiscovery(profile, findDef.id, mutDef.id)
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
	local bonusFinds = math.floor(season.yield) - 1
	local fractionalYield = season.yield % 1
	if fractionalYield > 0 and math.random() < fractionalYield then bonusFinds += 1 end
	for _ = 1, bonusFinds do
		local bonusFind = table.clone(findInstance)
		bonusFind.uid = DataService.newUid()
		table.insert(profile.finds, bonusFind)
	end

	-- Auto-claim newly unlocked Depth Milestones & Index Tier Perks
	local unlockedMilestones: { string } = {}
	for _, m in ipairs(GameConfig.DEPTH_MILESTONES) do
		if profile.bestDepth >= m.depth and not profile.claimedDepthMilestones[m.id] then
			profile.claimedDepthMilestones[m.id] = true
			profile.cash += m.rewardCash * season.cash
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
			profile.cash += tierRew.rewardCash * season.cash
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
	local effectiveOneIn = DrillMath.computeRollOneIn(findDef.id, mutDef.id, breached, effectiveLuck, totalMutBonus, season.rare)
	local mutationMult = mutDef.cashMult
	local rebirthMult = DrillMath.getRebirthMultiplier(profile.rebirths)
	local totalMult = DrillMath.computeFindMultiplier(mutDef.id, profile.rebirths, sizeDef.id)

	local plotIdx = playerPlots[player.UserId]
	if plotIdx then
		syncPlotVisuals(plotIdx, player, profile)
	end
	pushState(player)

	if DrillVFXEvent then
		DrillVFXEvent:FireAllClients({
			kind = "DropImpact",
			userId = player.UserId,
			bitId = bitDef.id,
			plotIndex = plotIdx or 1,
			depth = depthMeters,
			isSupercharged = isSupercharged,
			isOverdrive = isOverdrive,
		})
	end

	local discoveryAnnouncementToken: number? = nil
	if findDef.rarity == "Legendary" or findDef.rarity == "Mythic" or findDef.rarity == "Secret" or mutDef.id == "Void" or sizeDef.id == "Colossal" then
		-- Flush any previous un-announced discovery before queuing the new one
		flushPendingDiscovery(player.UserId, nil)
		local secretPrefix = if findDef.rarity == "Secret" then "[SECRET] " else ""
		local sizePrefix = if sizeDef.id ~= "Normal" then ("[" .. sizeDef.name .. "] ") else ""
		local mutPrefix = if mutDef.id ~= "Normal" then ("[" .. mutDef.name .. "] ") else ""
		local msg = string.format("%s unearthed %s%s%s%s (%s)!", player.DisplayName, secretPrefix, sizePrefix, mutPrefix, findDef.name, DrillMath.formatOneIn(oneIn))
		local annColor = if findDef.rarity == "Secret" then { 56, 245, 224 } elseif sizeDef.id == "Colossal" then { 255, 85, 135 } elseif mutDef.id == "Void" then { 175, 75, 255 } elseif findDef.rarity == "Mythic" then { 255, 75, 115 } else { 255, 185, 45 }
		discoveryAnnouncementSeq += 1
		local myToken = discoveryAnnouncementSeq
		discoveryAnnouncementToken = myToken
		pendingRareDiscoveries[player.UserId] = {
			token = myToken,
			msg = msg,
			annColor = annColor,
			vfx = {
				kind = "RareDiscovery",
				userId = player.UserId,
				bitId = bitDef.id,
				findId = findDef.id,
				rarity = findDef.rarity,
				mutationId = mutDef.id,
				sizeId = sizeDef.id,
				plotIndex = plotIdx or 1,
			},
		}
		-- Safety fallback in case the client skips or disconnects before notifying reveal
		task.delay(18, function()
			flushPendingDiscovery(player.UserId, myToken)
		end)
	end

	return {
		ok = true,
		bitId = bitDef.id,
		autoEquipToast = autoEquipToast,
		discoveryAnnouncementToken = discoveryAnnouncementToken,
		depth = depthMeters,
		baseDepth = baseDepthMeters,
		depositSeed = depositSeed,
		depositHits = depositRes.hits,
		depositSummary = depositRes.summary,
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
		bonusFinds = bonusFinds,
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
			if trainingStates[userId] then
				player:SetAttribute("TrainingPowerRate", computeTrainingPowerRate(profile))
			end
		end
		pushState(player, { toast = msg })
	elseif req.action == "EquipRig" and type(req.tier) == "number" then
		local ok, msg = MuseumService.equipRig(profile, req.tier)
		if ok then
			syncPlotVisuals(plotIndex, player, profile)
			if trainingStates[userId] then
				player:SetAttribute("TrainingPowerRate", computeTrainingPowerRate(profile))
			end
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
	elseif req.action == "TeleportFusion" then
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
			hrp.CFrame = WorldBuilder.getFusionChamberFrontCFrame(worldFolder)
		end
	elseif req.action == "AnnounceDiscovery" then
		flushPendingDiscovery(userId, if type(req.token) == "number" then req.token else nil)
	elseif req.action == "LeaveTraining" then
		trainingCooldownUntil[userId] = os.clock() + GameConfig.TRAINING_MINIGAME.reentryCooldownSec
		trainingStates[userId] = false
		trainingChainHits[userId] = 0
		lastTrainingTickAt[userId] = nil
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
	local extraResult: MuseumService.FusionResult? = nil

	if req.action == "PlaceFind" and type(req.findUid) == "string" and type(req.slotIndex) == "number" then
		ok, msg = MuseumService.placeFind(profile, req.findUid, req.slotIndex)
		plotSyncNeeded = ok
		heldSyncNeeded = ok
	elseif req.action == "RemoveFind" and type(req.slotIndex) == "number" then
		ok, msg = MuseumService.removeFind(profile, req.slotIndex)
		plotSyncNeeded = ok
	elseif req.action == "RemoveAll" then
		ok, msg = MuseumService.removeAllFinds(profile)
		plotSyncNeeded = ok
	elseif req.action == "PlaceBest" then
		ok, msg = MuseumService.placeBest(profile)
		plotSyncNeeded = ok
		heldSyncNeeded = ok
	elseif req.action == "SellFind" and type(req.findUid) == "string" then
		ok, msg = MuseumService.sellFind(profile, req.findUid, SeasonService.getMultipliers().cash)
		plotSyncNeeded = ok
		heldSyncNeeded = ok
	elseif req.action == "SellDuplicates" then
		ok, msg = MuseumService.sellDuplicates(profile, SeasonService.getMultipliers().cash)
		plotSyncNeeded = ok
		heldSyncNeeded = ok
	elseif req.action == "UnlockSlot" then
		local trackOrSlot: (string | number)? = if type(req.track) == "string"
			then req.track
			elseif type(req.slotIndex) == "number" then req.slotIndex
			else nil
		ok, msg = MuseumService.unlockNextSlot(profile, trackOrSlot)
		plotSyncNeeded = ok
	elseif req.action == "ClaimVault" then
		local claimedOk, amount = MuseumService.claimVault(profile)
		ok = claimedOk
		msg = if claimedOk then ("Collected $" .. DrillMath.formatNumber(amount)) else "Vault is empty."
		if claimedOk then
			extraSfx = "VaultCash"
		end
	elseif req.action == "AddToHotbar" and type(req.findUid) == "string" then
		local slotArg = if type(req.slotIndex) == "number" then req.slotIndex else nil
		ok, msg = MuseumService.addToHotbar(profile, req.findUid, slotArg)
		if ok and req.autoHold == true then
			if profile.heldUid ~= req.findUid then
				local holdOk, holdMsg = MuseumService.setHeldFind(profile, req.findUid)
				if holdOk then
					msg = holdMsg
				end
			else
				msg = "Holding item!"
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
	elseif req.action == "FuseFinds" and type(req.findUids) == "table" then
		local fuseOk, fuseMsg, fuseResult = MuseumService.fuseFinds(profile, req.findUids)
		ok = fuseOk
		msg = fuseMsg
		extraResult = fuseResult
		if fuseOk and fuseResult then
			plotSyncNeeded = true
			heldSyncNeeded = true
			if DrillVFXEvent then
				DrillVFXEvent:FireAllClients({
					kind = "FusionCharge",
					userId = player.UserId,
					targetMutationId = fuseResult.targetMutationId,
					copiesUsed = fuseResult.copiesUsed,
					duration = 2.8,
				})
				task.delay(2.82, function()
					DrillVFXEvent:FireAllClients({
						kind = "FusionBurst",
						userId = player.UserId,
						succeeded = fuseResult.succeeded,
						targetMutationId = fuseResult.targetMutationId,
						findId = fuseResult.findId,
					})
				end)
			end
			if fuseResult.succeeded and GameConfig.FUSION.announceTargets[fuseResult.targetMutationId] then
				local findDef = GameConfig.FindsById[fuseResult.findId]
				local findName = if findDef then findDef.name else fuseResult.findId
				local mutDef = GameConfig.MUTATIONS[fuseResult.targetMutationId]
				local mutName = if mutDef then mutDef.name else fuseResult.targetMutationId
				local annMsg = string.format("%s fused a [%s] %s!", player.DisplayName, mutName, findName)
				local annColor = if fuseResult.targetMutationId == "Prismatic" then { 255, 110, 245 } else { 175, 75, 255 }
				task.delay(3.25, function()
					for _, other in ipairs(Players:GetPlayers()) do
						StateSync:FireClient(other, {
							announcement = annMsg,
							announcementColor = annColor,
						})
					end
				end)
			end
		end
	end

	if plotSyncNeeded then
		syncPlotVisuals(plotIndex, player, profile)
	end
	if heldSyncNeeded then
		syncHeldVisual(player, profile)
	end
	local suppressToast = req.action == "ToggleHold"
		or req.action == "AddToHotbar"
		or req.action == "RemoveFromHotbar"
		or (req.action == "FuseFinds" and ok)
	if suppressToast then
		pushState(player)
	else
		pushState(player, { toast = msg, sfx = extraSfx })
	end
	return { ok = ok, message = msg, result = extraResult }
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
		profile.equippedRigTier = 1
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
		LeaderboardService.syncPlayer(player, profile, true)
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
		if type(req.enabled) == "boolean" then
			profile.autoDrill = req.enabled
		else
			profile.autoDrill = not profile.autoDrill
		end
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

	elseif req.action == "AdminStartSeason" then
		if not canStartSeason(player) then
			return { ok = false, message = "Admin permission required." }
		end
		if type(req.seasonId) ~= "string" then
			return { ok = false, message = "Choose a season." }
		end
		local durationSec = tonumber(req.durationSec)
		local ok, message = SeasonService.startNow(req.seasonId, durationSec)
		if ok then
			broadcastDevMessage(nil, message)
		else
			pushState(player, { toast = message })
		end
		return { ok = ok, message = message }

	elseif req.action == "AdminStopSeason" then
		if not canStartSeason(player) then
			return { ok = false, message = "Admin permission required." }
		end
		local ok, message = SeasonService.stopNow()
		if ok then
			broadcastDevMessage(nil, message)
		else
			pushState(player, { toast = message })
		end
		return { ok = ok, message = message }

	elseif req.action == "AdminRestock" then
		if not isServerAdmin(player) then
			return { ok = false, message = "Admin permission required." }
		end
		ShopService.restock()
		broadcastShop(true)
		broadcastDevMessage(nil, "Bit Shop restocked!")
		return { ok = true, message = "Bit Shop restocked!" }

	elseif req.action == "AdminAddBitStock" then
		if not isServerAdmin(player) then
			return { ok = false, message = "Admin permission required." }
		end
		if type(req.bitId) ~= "string" then
			return { ok = false, message = "Select a Drill Bit." }
		end
		local amount = math.clamp(math.floor(tonumber(req.amount) or 1), 1, 999)
		local ok, msg = ShopService.addStock(req.bitId, amount)
		if ok then
			broadcastShop(false)
			local bitDef = GameConfig.BitsById[req.bitId]
			local bitName = if bitDef then bitDef.name else req.bitId
			broadcastDevMessage(nil, string.format("%s added stock x%d", bitName, amount))
		else
			pushState(player, { toast = msg })
		end
		return { ok = ok, message = msg }

	elseif req.action == "AdminBroadcast" then
		if not isServerAdmin(player) and not canStartSeason(player) then
			return { ok = false, message = "Admin permission required." }
		end
		if type(req.message) ~= "string" then
			return { ok = false, message = "Enter a message to broadcast." }
		end
		local rawMsg = string.gsub(req.message, "^%s*(.-)%s*$", "%1")
		rawMsg = string.gsub(rawMsg, "[%c]+", " ")
		if rawMsg == "" then
			return { ok = false, message = "Enter a message to broadcast." }
		end
		if #rawMsg > 180 then
			rawMsg = string.sub(rawMsg, 1, 180)
		end
		local now = os.clock()
		if now - (lastAdminBroadcastAt[player.UserId] or 0) < 1.5 then
			return { ok = false, message = "Wait a moment before broadcasting again." }
		end
		lastAdminBroadcastAt[player.UserId] = now

		local deliveredText = rawMsg
		local filterOk, filteredBroadcast = pcall(function()
			local res = TextService:FilterStringAsync(rawMsg, player.UserId, Enum.TextFilterContext.PublicChat)
			return res:GetNonChatStringForBroadcastAsync()
		end)
		if filterOk and type(filteredBroadcast) == "string" and filteredBroadcast ~= "" then
			deliveredText = filteredBroadcast
		end

		broadcastDevMessage(player.DisplayName, deliveredText)
		return { ok = true, message = "Broadcast sent to all players!" }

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
		local txOk, txMsg, transferred, assignedSlot = MuseumService.transferFind(senderProfile, profile, offer.findUid)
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
		syncHeldVisual(player, profile)
		local fName = if transferred and GameConfig.FindsById[transferred.findId] then GameConfig.FindsById[transferred.findId].name else "Find"
		local receiverToast = if assignedSlot ~= nil
			then string.format("Received %s from %s (Slot #%d)!", fName, offer.fromName, assignedSlot)
			else string.format("Received %s from %s (sent to Bag — hotbar full)!", fName, offer.fromName)
		pushState(sender, { toast = string.format("%s accepted your %s!", player.DisplayName, fName) })
		pushState(player, { toast = receiverToast })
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
local lastSeasonCashMultiplier = 1
local accumSave = 0

RunService.Heartbeat:Connect(function(dt: number)
	accumTrain += dt
	accumVault += dt
	accumSave += dt

	if accumTrain >= 0.25 then
		accumTrain = 0
		local now = os.clock()
		local trainInterval = GameConfig.TRAINING_TICK_INTERVAL_SEC or 1.0
		for _, player in ipairs(Players:GetPlayers()) do
			local profile = DataService.getProfile(player)
			local plotIndex = playerPlots[player.UserId]
			local plotModel = if plotIndex then getPlotModel(plotIndex) else nil
			local quarryPad = plotModel and plotModel:FindFirstChild("QuarryPad")
			local trainZone = quarryPad and quarryPad:FindFirstChild("TrainZone") :: BasePart?
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?

			local wasTraining = trainingStates[player.UserId] == true
			local onPad = false
			local gainRate = 0
			local awardedTick = false
			if profile and trainZone and hrp and now >= (trainingCooldownUntil[player.UserId] or 0) then
				local horizDist = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(trainZone.Position.X, 0, trainZone.Position.Z)).Magnitude
				if horizDist <= 8.0 and math.abs(hrp.Position.Y - trainZone.Position.Y) <= 10 then
					onPad = true
					gainRate = computeTrainingPowerRate(profile)
					if not wasTraining then
						-- Require a full interval on the pad before first training grant (prevents step-on/off spam)
						lastTrainingTickAt[player.UserId] = now
					elseif now - (lastTrainingTickAt[player.UserId] or 0) >= trainInterval then
						lastTrainingTickAt[player.UserId] = now
						profile.power += gainRate * trainInterval
						updateLeaderstats(player, profile)
						awardedTick = true
					end
				end
			end

			trainingStates[player.UserId] = onPad

			if wasTraining and not onPad then
				trainingChainHits[player.UserId] = 0
				lastTrainingTickAt[player.UserId] = nil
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

			if awardedTick or (wasTraining ~= onPad) then
				StateSync:FireClient(player, {
					power = if profile then profile.power else 0,
					isTraining = onPad,
				})
			end
		end
	end

	if accumVault >= 1.0 then
		local step = SeasonService.getCashWeightedSeconds(accumVault)
		accumVault = 0
		if ShopService.tick() then
			broadcastShop(true)
		end

		local cashMultiplier = SeasonService.getMultipliers().cash
		local cashRateChanged = cashMultiplier ~= lastSeasonCashMultiplier
		lastSeasonCashMultiplier = cashMultiplier
		for _, player in ipairs(Players:GetPlayers()) do
			local profile = DataService.getProfile(player)
			local plotIndex = playerPlots[player.UserId]
			if profile and plotIndex then
				local cps = MuseumService.getCashPerSec(profile)
				MuseumService.accrueVaultCash(profile, step)
				StateSync:FireClient(player, {
					vaultCash = profile.vaultCash,
					vaultCap = MuseumService.getVaultCapacity(profile),
					cashPerSec = if cashRateChanged then cps * cashMultiplier else nil,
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
