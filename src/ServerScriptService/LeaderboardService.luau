--!strict
-- Global & live server leaderboards (TOP REBIRTHS & TOP MONEY) with 1:1 3D cabinets and OrderedDataStore sync.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local FontTheme = require(ReplicatedStorage.Shared.FontTheme)
local DataService = require(script.Parent.DataService)

export type BoardKind = "Rebirths" | "Money"

export type LeaderboardEntry = {
	userId: number,
	username: string?,
	value: number,
}

local LeaderboardService = {}

local BOARD_VERSION = 2
local MAX_ROWS = 15
local MIN_PLACEHOLDER_ROWS = 5
local CLOUD_SYNC_INTERVAL_SEC = 45
local DISPLAY_REFRESH_INTERVAL_SEC = 5

local REBIRTH_STORE_NAME = "DropADrill_TopRebirths_v1"
local MONEY_STORE_NAME = "DropADrill_TopMoney_v1"

local DECK_Y = 3200.06
local REBIRTHS_CENTER = Vector3.new(-72.5, DECK_Y, 8.2)
local MONEY_CENTER = Vector3.new(-93.5, DECK_Y, 8.2)

local MONEY_SCALE = 1e9

local THEMES = {
	Rebirths = {
		modelName = "TopRebirthsBoard",
		titleLine1 = "TOP",
		titleLine2 = "REBIRTHS",
		accentPrimary = Color3.fromRGB(184, 52, 242),
		accentBright = Color3.fromRGB(224, 72, 255),
		accentLight = Color3.fromRGB(226, 76, 255),
		valueColor = Color3.fromRGB(255, 192, 46),
		pedestalTrimOuter = Color3.fromRGB(246, 248, 252),
		pedestalTrimMaterial = Enum.Material.SmoothPlastic,
		stepBorderColor = Color3.fromRGB(228, 182, 54),
		isMoney = false,
	},
	Money = {
		modelName = "TopMoneyBoard",
		titleLine1 = "TOP",
		titleLine2 = "MONEY",
		accentPrimary = Color3.fromRGB(84, 222, 46),
		accentBright = Color3.fromRGB(108, 244, 64),
		accentLight = Color3.fromRGB(255, 208, 42),
		valueColor = Color3.fromRGB(98, 246, 76),
		pedestalTrimOuter = Color3.fromRGB(248, 200, 38),
		pedestalTrimMaterial = Enum.Material.Plastic,
		stepBorderColor = Color3.fromRGB(248, 200, 38),
		isMoney = true,
	},
}

local COLORS = {
	DarkSlate = Color3.fromRGB(34, 40, 52),
	CharcoalBacking = Color3.fromRGB(24, 29, 40),
	StudDeck = Color3.fromRGB(48, 54, 68),
	StudStepTread = Color3.fromRGB(56, 62, 76),
	DeepBase = Color3.fromRGB(28, 32, 42),
	Gold = Color3.fromRGB(250, 202, 42),
	GoldDark = Color3.fromRGB(174, 114, 16),
	GoldNeon = Color3.fromRGB(255, 214, 48),
	Emerald = Color3.fromRGB(36, 186, 58),
	CashGreen = Color3.fromRGB(52, 198, 74),
	CashStrap = Color3.fromRGB(236, 242, 226),
	CrystalViolet = Color3.fromRGB(158, 42, 242),
	CrystalNeon = Color3.fromRGB(224, 68, 255),
}

local rebirthStore: OrderedDataStore? = nil
local moneyStore: OrderedDataStore? = nil
local storesAvailable = false
local apiAccessWarned = false

local cloudRebirths: { [number]: number } = {}
local cloudMoney: { [number]: number } = {}
local dirtyScores: { [number]: { rebirths: number, money: number } } = {}
local nameCache: { [number]: string } = {}
local lookupInFlight: { [number]: boolean } = {}

local cachedWorldFolder: Folder? = nil
local started = false

local function isStudioApiBlockedError(err: any): boolean
	local s = tostring(err)
	return string.find(s, "StudioAccessToApisNotAllowed", 1, true) ~= nil
		or string.find(s, "Studio access to APIs is not allowed", 1, true) ~= nil
		or string.find(s, "publish", 1, true) ~= nil
end

local function disableCloudStores(err: any)
	storesAvailable = false
	if not apiAccessWarned then
		apiAccessWarned = true
		warn(string.format("[LeaderboardService] OrderedDataStore unavailable (%s); serving live server rankings.", tostring(err)))
	end
end

local function initStores()
	if storesAvailable or rebirthStore or moneyStore then
		return
	end
	local okR, rStore = pcall(function()
		return DataStoreService:GetOrderedDataStore(REBIRTH_STORE_NAME)
	end)
	local okM, mStore = pcall(function()
		return DataStoreService:GetOrderedDataStore(MONEY_STORE_NAME)
	end)
	if okR and okM and rStore and mStore then
		rebirthStore = rStore :: OrderedDataStore
		moneyStore = mStore :: OrderedDataStore
		storesAvailable = true
	else
		disableCloudStores(if not okR then rStore else mStore)
	end
end

function LeaderboardService.encodeMoney(cash: number): number
	if type(cash) ~= "number" or cash ~= cash or cash <= 0 then
		return 0
	end
	local encoded = math.floor(math.log10(cash + 1) * MONEY_SCALE)
	if encoded > 9e18 then
		return 9e18
	end
	return math.max(0, encoded)
end

function LeaderboardService.decodeMoney(encoded: number): number
	if type(encoded) ~= "number" or encoded ~= encoded or encoded <= 0 then
		return 0
	end
	local val = (10 ^ (encoded / MONEY_SCALE)) - 1
	if val == math.huge or val ~= val then
		return 0
	end
	return math.floor(val + 0.5)
end

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, allStuds: boolean?, topStudsOnly: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = true
	p.Color = color
	p.Material = mat or Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	if allStuds then
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Studs
		p.FrontSurface = Enum.SurfaceType.Studs
		p.BackSurface = Enum.SurfaceType.Studs
		p.LeftSurface = Enum.SurfaceType.Studs
		p.RightSurface = Enum.SurfaceType.Studs
	elseif topStudsOnly then
		p.TopSurface = Enum.SurfaceType.Studs
	end
	p.Parent = parent
	return p
end

local function makeCrystalCluster(parent: Instance, origin: CFrame, sideSign: number)
	local cluster = Instance.new("Model")
	cluster.Name = if sideSign > 0 then "CrystalCluster_L" else "CrystalCluster_R"
	cluster.Parent = parent

	local specs = {
		{ offset = Vector3.new(0, 1.15, 0), size = Vector3.new(0.92, 2.35, 0.92), rx = -8, rz = 12 * sideSign, neon = false },
		{ offset = Vector3.new(0.64 * sideSign, 0.80, -0.35), size = Vector3.new(0.70, 1.65, 0.70), rx = 14, rz = -22 * sideSign, neon = true },
		{ offset = Vector3.new(-0.56 * sideSign, 0.74, -0.38), size = Vector3.new(0.64, 1.50, 0.64), rx = 10, rz = 24 * sideSign, neon = true },
		{ offset = Vector3.new(0.24 * sideSign, 0.58, 0.55), size = Vector3.new(0.56, 1.20, 0.56), rx = -20, rz = -10 * sideSign, neon = false },
		{ offset = Vector3.new(-0.34 * sideSign, 0.46, -0.78), size = Vector3.new(0.48, 0.98, 0.48), rx = 24, rz = 14 * sideSign, neon = true },
	}

	for idx, s in ipairs(specs) do
		local color = if s.neon then COLORS.CrystalNeon else COLORS.CrystalViolet
		local mat = if s.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		local crystalCf = origin
			* CFrame.new(s.offset)
			* CFrame.Angles(math.rad(s.rx), math.rad(22 * idx * sideSign), math.rad(s.rz))
		local body = makePart(cluster, "CrystalBody_" .. idx, s.size, crystalCf, color, mat, false, false)
		body.CanCollide = false

		-- Pointed crystal pyramid cap formed from two back-to-back wedges
		local capH = s.size.X * 0.58
		local capW = s.size.X
		local capD = s.size.Z * 0.5
		local topOffset = crystalCf * CFrame.new(0, s.size.Y * 0.5 + capH * 0.5, 0)

		local w1 = Instance.new("WedgePart")
		w1.Name = "CrystalTipA_" .. idx
		w1.Size = Vector3.new(capW, capH, capD)
		w1.CFrame = topOffset * CFrame.new(0, 0, capD * 0.5)
		w1.Anchored = true
		w1.CanCollide = false
		w1.Color = color
		w1.Material = mat
		w1.Parent = cluster

		local w2 = Instance.new("WedgePart")
		w2.Name = "CrystalTipB_" .. idx
		w2.Size = Vector3.new(capW, capH, capD)
		w2.CFrame = topOffset * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, capD * 0.5)
		w2.Anchored = true
		w2.CanCollide = false
		w2.Color = color
		w2.Material = mat
		w2.Parent = cluster
	end

	local light = Instance.new("PointLight")
	light.Color = COLORS.CrystalNeon
	light.Range = 9
	light.Brightness = 1.15
	light.Parent = cluster:FindFirstChild("CrystalBody_1")
end

local function makeCashAndGoldPile(parent: Instance, origin: CFrame, sideSign: number)
	local pile = Instance.new("Model")
	pile.Name = if sideSign > 0 then "CashGoldPile_L" else "CashGoldPile_R"
	pile.Parent = parent

	-- Stacked cash bricks
	local bills = {
		{ pos = Vector3.new(0.25 * sideSign, 0.27, 0.10), yaw = 14 * sideSign },
		{ pos = Vector3.new(0.32 * sideSign, 0.80, 0.05), yaw = -8 * sideSign },
		{ pos = Vector3.new(0.18 * sideSign, 1.32, 0.14), yaw = 20 * sideSign },
	}
	for i, b in ipairs(bills) do
		local bCf = origin * CFrame.new(b.pos) * CFrame.Angles(0, math.rad(b.yaw), 0)
		local brick = makePart(pile, "CashStack_" .. i, Vector3.new(1.85, 0.52, 1.05), bCf, COLORS.CashGreen, Enum.Material.SmoothPlastic, false, true)
		brick.CanCollide = false
		local strap = makePart(pile, "CashStrap_" .. i, Vector3.new(0.42, 0.55, 1.09), bCf, COLORS.CashStrap, Enum.Material.SmoothPlastic, false, false)
		strap.CanCollide = false
	end

	-- Glowing gold nuggets & bar beside the bills toward center/front
	local nuggets = {
		{ pos = Vector3.new(-0.92 * sideSign, 0.24, -0.52), sz = Vector3.new(0.90, 0.48, 0.58), yaw = 24 * sideSign, neon = true },
		{ pos = Vector3.new(-0.55 * sideSign, 0.22, -0.92), sz = Vector3.new(0.56, 0.44, 0.56), yaw = -18 * sideSign, neon = false },
		{ pos = Vector3.new(-1.22 * sideSign, 0.19, 0.02), sz = Vector3.new(0.50, 0.38, 0.50), yaw = 38 * sideSign, neon = true },
		{ pos = Vector3.new(-0.78 * sideSign, 0.62, -0.50), sz = Vector3.new(0.44, 0.36, 0.44), yaw = 12 * sideSign, neon = true },
	}
	for i, n in ipairs(nuggets) do
		local nCf = origin * CFrame.new(n.pos) * CFrame.Angles(0, math.rad(n.yaw), 0)
		local np = makePart(pile, "GoldNugget_" .. i, n.sz, nCf, if n.neon then COLORS.GoldNeon else COLORS.Gold, if n.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic, false, false)
		np.CanCollide = false
	end

	local light = Instance.new("PointLight")
	light.Color = COLORS.GoldNeon
	light.Range = 9
	light.Brightness = 1.15
	light.Parent = pile:FindFirstChild("GoldNugget_1")
end

local function addGoldBolt(parent: Instance, cf: CFrame, boltSize: number)
	local washer = makePart(parent, "BoltWasher", Vector3.new(0.18, boltSize * 1.32, boltSize * 1.32), cf * CFrame.Angles(0, math.rad(90), 0), COLORS.DeepBase, Enum.Material.SmoothPlastic, false, false)
	washer.Shape = Enum.PartType.Cylinder
	washer.CanCollide = false

	local bolt = makePart(parent, "GoldBolt", Vector3.new(0.38, boltSize, boltSize), cf * CFrame.new(0, 0, -0.18) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 210, 48), Enum.Material.SmoothPlastic, false, false)
	bolt.Shape = Enum.PartType.Cylinder
	bolt.CanCollide = false
end

local function makeRebirthCrest(parent: Instance, origin: CFrame)
	local crest = Instance.new("Model")
	crest.Name = "RebirthCrest"
	crest.Parent = parent

	-- Outer bright purple circular rim
	local outer = Instance.new("Part")
	outer.Name = "CrestOuter"
	outer.Shape = Enum.PartType.Cylinder
	outer.Size = Vector3.new(0.75, 4.15, 4.15)
	outer.CFrame = origin * CFrame.Angles(0, math.rad(90), 0)
	outer.Anchored = true
	outer.CanCollide = false
	outer.Color = Color3.fromRGB(168, 56, 246)
	outer.Material = Enum.Material.SmoothPlastic
	outer.Parent = crest

	-- Inner dark indigo face
	local inner = Instance.new("Part")
	inner.Name = "CrestInner"
	inner.Shape = Enum.PartType.Cylinder
	inner.Size = Vector3.new(0.24, 3.45, 3.45)
	inner.CFrame = origin * CFrame.new(0, 0, -0.34) * CFrame.Angles(0, math.rad(90), 0)
	inner.Anchored = true
	inner.CanCollide = false
	inner.Color = Color3.fromRGB(48, 28, 92)
	inner.Material = Enum.Material.SmoothPlastic
	inner.Parent = crest

	-- Crisp glowing double rebirth arrows via SurfaceGui on CrestInner Front (Top/Right in world -> Cylinder X axis points +X world!)
	-- NOTE: Because Cylinder is rotated +90 deg on Y, its local Top/Right faces are rotated; use a non-rotated invisible front decal quad!
	local faceQuad = makePart(crest, "CrestArtQuad", Vector3.new(3.3, 3.3, 0.08), origin * CFrame.new(0, 0, -0.50), Color3.fromRGB(48, 28, 92), Enum.Material.SmoothPlastic, false, false)
	faceQuad.Transparency = 1
	faceQuad.CanCollide = false

	-- 3D Glowing Gold Curved Arcs (upper arrow + lower arrow)
	local arcR = 1.08
	local function buildArc(arcIdx: number, startDeg: number, endDeg: number)
		local steps = 6
		for i = 0, steps - 1 do
			local a0 = math.rad(startDeg + (endDeg - startDeg) * (i / steps))
			local a1 = math.rad(startDeg + (endDeg - startDeg) * ((i + 1) / steps))
			local am = (a0 + a1) * 0.5
			local chord = 2 * arcR * math.sin(math.abs(a1 - a0) * 0.5) + 0.12
			local px = math.cos(am) * arcR
			local py = math.sin(am) * arcR

			local backSeg = makePart(crest, string.format("ArcBack_%d_%d", arcIdx, i), Vector3.new(chord + 0.10, 0.52, 0.24),
				origin * CFrame.new(px, py, -0.44) * CFrame.Angles(0, 0, am + math.pi * 0.5),
				COLORS.GoldDark, Enum.Material.SmoothPlastic, false, false)
			backSeg.CanCollide = false

			local frontSeg = makePart(crest, string.format("ArcFront_%d_%d", arcIdx, i), Vector3.new(chord, 0.36, 0.26),
				origin * CFrame.new(px, py, -0.54) * CFrame.Angles(0, 0, am + math.pi * 0.5),
				COLORS.GoldNeon, Enum.Material.Neon, false, false)
			frontSeg.CanCollide = false
		end

		-- Tangent-aligned chevron arrowhead pointing counter-clockwise along the circle
		local tipAngle = math.rad(endDeg)
		local tangentAngle = tipAngle + math.pi * 0.5
		local tx = math.cos(tipAngle) * arcR
		local ty = math.sin(tipAngle) * arcR
		local tipCf = origin * CFrame.new(tx, ty, -0.54) * CFrame.Angles(0, 0, tangentAngle)

		for wingIdx, wingDeg in ipairs({ -36, 36 }) do
			local wingRad = math.rad(wingDeg)
			local wingOffset = CFrame.Angles(0, 0, wingRad) * CFrame.new(-0.34, 0, 0)
			local wBack = makePart(crest, string.format("ArrowWingBack_%d_%d", arcIdx, wingIdx), Vector3.new(0.82, 0.38, 0.24),
				tipCf * wingOffset * CFrame.new(0, 0, 0.10), COLORS.GoldDark, Enum.Material.SmoothPlastic, false, false)
			wBack.CanCollide = false
			local wFront = makePart(crest, string.format("ArrowWingFront_%d_%d", arcIdx, wingIdx), Vector3.new(0.74, 0.26, 0.28),
				tipCf * wingOffset, COLORS.GoldNeon, Enum.Material.Neon, false, false)
			wFront.CanCollide = false
		end
	end

	buildArc(1, 30, 158)
	buildArc(2, 210, 338)
end

local function makeMoneyCrest(parent: Instance, origin: CFrame)
	local crest = Instance.new("Model")
	crest.Name = "MoneyCrest"
	crest.Parent = parent

	-- Left-side 3D chunky gold '$' sign overlapping front-left of green cash bill stack
	local dollarOrigin = origin * CFrame.new(0.82, 0.05, -0.28)
	local dollarBars = {
		{ pos = Vector3.new(0, 0, 0), sz = Vector3.new(0.50, 3.60, 0.44) }, -- Vertical stem
		{ pos = Vector3.new(0, 1.16, 0), sz = Vector3.new(1.92, 0.52, 0.44) }, -- Top horizontal
		{ pos = Vector3.new(0, 0.02, 0), sz = Vector3.new(1.82, 0.52, 0.44) }, -- Middle horizontal
		{ pos = Vector3.new(0, -1.14, 0), sz = Vector3.new(1.92, 0.52, 0.44) }, -- Bottom horizontal
		{ pos = Vector3.new(0.70, 0.59, 0), sz = Vector3.new(0.52, 1.14, 0.44) }, -- Upper-left vertical
		{ pos = Vector3.new(-0.70, -0.56, 0), sz = Vector3.new(0.52, 1.14, 0.44) }, -- Lower-right vertical
	}
	for i, bar in ipairs(dollarBars) do
		local back = makePart(crest, "DollarBack_" .. i, bar.sz + Vector3.new(0.22, 0.22, 0.06), dollarOrigin * CFrame.new(bar.pos + Vector3.new(0, 0, 0.16)), COLORS.GoldDark, Enum.Material.SmoothPlastic, false, false)
		back.CanCollide = false
		local front = makePart(crest, "DollarFront_" .. i, bar.sz, dollarOrigin * CFrame.new(bar.pos), COLORS.GoldNeon, Enum.Material.Neon, false, false)
		front.CanCollide = false
	end

	-- Right-side tilted 3D green cash stack tucked beside '$'
	local billOrigin = origin * CFrame.new(-0.82, -0.08, 0.04) * CFrame.Angles(0, 0, math.rad(-22))
	local billBack = makePart(crest, "BillStackBack", Vector3.new(1.85, 2.75, 0.65), billOrigin * CFrame.new(0, 0, 0.18), Color3.fromRGB(22, 118, 36), Enum.Material.SmoothPlastic, false, false)
	billBack.CanCollide = false
	local billFront = makePart(crest, "BillStackFront", Vector3.new(1.65, 2.50, 0.42), billOrigin, Color3.fromRGB(60, 214, 78), Enum.Material.SmoothPlastic, false, false)
	billFront.CanCollide = false
	local billCenter = makePart(crest, "BillCenter", Vector3.new(1.18, 1.98, 0.45), billOrigin * CFrame.new(0, 0, -0.02), Color3.fromRGB(116, 236, 124), Enum.Material.SmoothPlastic, false, false)
	billCenter.CanCollide = false
	local billStrap = makePart(crest, "BillStrap", Vector3.new(1.70, 0.54, 0.48), billOrigin * CFrame.new(0, 0, -0.03), COLORS.CashStrap, Enum.Material.SmoothPlastic, false, false)
	billStrap.CanCollide = false

	local emblemGui = Instance.new("SurfaceGui")
	emblemGui.Name = "BillSymbol"
	emblemGui.Face = Enum.NormalId.Front
	emblemGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	emblemGui.CanvasSize = Vector2.new(160, 80)
	emblemGui.LightInfluence = 0
	emblemGui.Parent = billStrap
	local symLbl = Instance.new("TextLabel")
	symLbl.Size = UDim2.fromScale(1, 1)
	symLbl.BackgroundTransparency = 1
	symLbl.FontFace = FontTheme.Heavy
	symLbl.Text = "$"
	symLbl.TextColor3 = Color3.fromRGB(26, 140, 42)
	symLbl.TextScaled = true
	symLbl.Parent = emblemGui
end

local function buildBoardModel(kind: BoardKind, centerPos: Vector3): Model
	local theme = THEMES[kind]
	local model = Instance.new("Model")
	model.Name = theme.modelName
	model:SetAttribute("BoardKind", kind)
	model:SetAttribute("BoardVersion", BOARD_VERSION)

	local origin = CFrame.new(centerPos)
	local baseY = 0

	-- 1. Pedestal base & layered borders (Z_local spans -3.8..+3.6, center -0.1)
	local deckW, deckD, deckH = 15.0, 7.2, 1.24
	local deckZ = -0.1

	if kind == "Rebirths" then
		-- Dark charcoal lower shadow plinth + crisp white marble border frame
		makePart(model, "BasePlinth", Vector3.new(17.0, 0.36, 8.2), origin * CFrame.new(0, 0.18, deckZ), COLORS.DeepBase, Enum.Material.SmoothPlastic, false, false)
		makePart(model, "MarbleFrameBack", Vector3.new(16.6, 0.86, 0.95), origin * CFrame.new(0, 0.79, deckZ + 3.45), theme.pedestalTrimOuter, theme.pedestalTrimMaterial, false, true)
		makePart(model, "MarbleFrameLeft", Vector3.new(0.95, 0.86, 7.8), origin * CFrame.new(7.82, 0.79, deckZ), theme.pedestalTrimOuter, theme.pedestalTrimMaterial, false, true)
		makePart(model, "MarbleFrameRight", Vector3.new(0.95, 0.86, 7.8), origin * CFrame.new(-7.82, 0.79, deckZ), theme.pedestalTrimOuter, theme.pedestalTrimMaterial, false, true)
		makePart(model, "MarbleFrameFrontL", Vector3.new(5.1, 0.86, 0.95), origin * CFrame.new(5.75, 0.79, deckZ - 3.45), theme.pedestalTrimOuter, theme.pedestalTrimMaterial, false, true)
		makePart(model, "MarbleFrameFrontR", Vector3.new(5.1, 0.86, 0.95), origin * CFrame.new(-5.75, 0.79, deckZ - 3.45), theme.pedestalTrimOuter, theme.pedestalTrimMaterial, false, true)
	else
		-- Gold lower rim + emerald studded band + gold top trim rail
		makePart(model, "GoldLowerRim", Vector3.new(17.0, 0.36, 8.2), origin * CFrame.new(0, 0.18, deckZ), COLORS.Gold, Enum.Material.Plastic, false, true)
		makePart(model, "GreenStudBand", Vector3.new(16.6, 0.50, 7.8), origin * CFrame.new(0, 0.61, deckZ), COLORS.Emerald, Enum.Material.Plastic, true, false)
		makePart(model, "GoldFrameBack", Vector3.new(16.6, 0.36, 0.92), origin * CFrame.new(0, 1.04, deckZ + 3.44), COLORS.Gold, Enum.Material.Plastic, false, true)
		makePart(model, "GoldFrameLeft", Vector3.new(0.92, 0.36, 7.8), origin * CFrame.new(7.84, 1.04, deckZ), COLORS.Gold, Enum.Material.Plastic, false, true)
		makePart(model, "GoldFrameRight", Vector3.new(0.92, 0.36, 7.8), origin * CFrame.new(-7.84, 1.04, deckZ), COLORS.Gold, Enum.Material.Plastic, false, true)
		makePart(model, "GoldFrameFrontL", Vector3.new(5.1, 0.36, 0.92), origin * CFrame.new(5.75, 1.04, deckZ - 3.44), COLORS.Gold, Enum.Material.Plastic, false, true)
		makePart(model, "GoldFrameFrontR", Vector3.new(5.1, 0.36, 0.92), origin * CFrame.new(-5.75, 1.04, deckZ - 3.44), COLORS.Gold, Enum.Material.Plastic, false, true)
	end

	-- Main dark charcoal stud deck
	local mainDeck = makePart(model, "PedestalDeck", Vector3.new(deckW, deckH, deckD), origin * CFrame.new(0, deckH * 0.5, deckZ), COLORS.StudDeck, Enum.Material.Plastic, false, true)
	model.PrimaryPart = mainDeck

	-- Front step protruding at Z_local = -4.9 (world Z ~ 3.3, front edge 2.15)
	local stepZ = -4.85
	if kind == "Rebirths" then
		makePart(model, "StepTrimBase", Vector3.new(7.2, 0.32, 2.35), origin * CFrame.new(0, 0.16, stepZ), COLORS.DeepBase, Enum.Material.SmoothPlastic, false, false)
		makePart(model, "StepTrimGold", Vector3.new(7.05, 0.36, 2.22), origin * CFrame.new(0, 0.48, stepZ), theme.stepBorderColor, Enum.Material.SmoothPlastic, false, false)
	else
		makePart(model, "StepTrimEmerald", Vector3.new(7.2, 0.36, 2.35), origin * CFrame.new(0, 0.18, stepZ), COLORS.Emerald, Enum.Material.Plastic, true, false)
		makePart(model, "StepTrimGold", Vector3.new(7.05, 0.32, 2.22), origin * CFrame.new(0, 0.50, stepZ), theme.stepBorderColor, Enum.Material.Plastic, false, true)
	end
	makePart(model, "StepTread", Vector3.new(6.4, 0.72, 1.95), origin * CFrame.new(0, 0.36, stepZ), COLORS.StudStepTread, Enum.Material.Plastic, false, true)

	-- 2. Corner props resting on deck top (Y_local = deckH = 1.24)
	if kind == "Rebirths" then
		makeCrystalCluster(model, origin * CFrame.new(6.15, deckH, -2.05), 1)
		makeCrystalCluster(model, origin * CFrame.new(-6.15, deckH, -2.05), -1)
	else
		makeCashAndGoldPile(model, origin * CFrame.new(5.85, deckH, -2.05), 1)
		makeCashAndGoldPile(model, origin * CFrame.new(-5.85, deckH, -2.05), -1)
	end

	-- 3. Heavy cabinet frame, side stud pillars, top/bottom crossbeams, and gold corner bolts (Z_local = +2.2)
	local frameZ = 2.2
	local pillarX = 6.65
	local footingH = 1.30
	local pillarH = 9.75
	local pillarBottomY = deckH + footingH
	local topBeamY = pillarBottomY + pillarH + 0.70

	for _, side in ipairs({ 1, -1 }) do
		local suffix = if side > 0 then "_L" else "_R"
		local px = pillarX * side
		-- Dark charcoal footing
		makePart(model, "PillarFoot" .. suffix, Vector3.new(1.88, footingH, 1.95), origin * CFrame.new(px, deckH + footingH * 0.5, frameZ), COLORS.DarkSlate, Enum.Material.SmoothPlastic, false, false)
		-- Vivid stud accent pillar
		makePart(model, "AccentPillar" .. suffix, Vector3.new(1.52, pillarH, 1.62), origin * CFrame.new(px, pillarBottomY + pillarH * 0.5, frameZ), theme.accentPrimary, Enum.Material.Plastic, true, false)
		-- Dark charcoal top pillar cap
		makePart(model, "PillarCap" .. suffix, Vector3.new(2.05, 1.72, 2.10), origin * CFrame.new(px, topBeamY, frameZ), COLORS.DarkSlate, Enum.Material.SmoothPlastic, false, false)
		-- Gold cylindrical bolts on top cap (2 horizontal bolts on cap front, matching chunky stylized bolts) and 1 small footing bolt
		addGoldBolt(model, origin * CFrame.new(px, topBeamY + 0.05, frameZ - 1.10), 0.78)
		addGoldBolt(model, origin * CFrame.new(px, deckH + 0.65, frameZ - 1.02), 0.48)
	end

	-- Bottom and top horizontal dark charcoal beams
	makePart(model, "BottomBeam", Vector3.new(13.4, 0.92, 1.75), origin * CFrame.new(0, deckH + 0.46, frameZ), COLORS.DarkSlate, Enum.Material.SmoothPlastic, false, false)
	makePart(model, "TopBeam", Vector3.new(14.8, 1.38, 1.90), origin * CFrame.new(0, topBeamY, frameZ), COLORS.DarkSlate, Enum.Material.SmoothPlastic, false, false)

	-- Inner screen backing + ScreenPart
	local screenCenterY = deckH + 0.92 + 4.82
	makePart(model, "CabinetBacking", Vector3.new(12.2, 9.65, 1.32), origin * CFrame.new(0, screenCenterY, frameZ + 0.06), COLORS.CharcoalBacking, Enum.Material.SmoothPlastic, false, false)
	local screenPart = makePart(model, "ScreenPart", Vector3.new(11.8, 9.25, 0.16), origin * CFrame.new(0, screenCenterY, frameZ - 0.62), Color3.fromRGB(22, 26, 36), Enum.Material.SmoothPlastic, false, false)

	-- 4. Top header signboard + protruding 3D crest
	local headerCenterY = topBeamY + 2.38
	local headerZ = frameZ - 0.12
	makePart(model, "HeaderBorder", Vector3.new(12.8, 3.65, 0.76), origin * CFrame.new(-0.35, headerCenterY, headerZ + 0.12), theme.accentPrimary, Enum.Material.SmoothPlastic, false, false)
	local headerFace = makePart(model, "HeaderFace", Vector3.new(12.2, 3.15, 0.24), origin * CFrame.new(-0.35, headerCenterY, headerZ - 0.20), COLORS.CharcoalBacking, Enum.Material.SmoothPlastic, false, false)

	local headerGui = Instance.new("SurfaceGui")
	headerGui.Name = "HeaderGui"
	headerGui.Face = Enum.NormalId.Front
	headerGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	headerGui.CanvasSize = Vector2.new(900, 240)
	headerGui.LightInfluence = 0
	headerGui.Brightness = 1.05
	headerGui.Parent = headerFace

	local titleHolder = Instance.new("Frame")
	titleHolder.Name = "TitleHolder"
	titleHolder.BackgroundTransparency = 1
	-- Right-aligned area (x = 0.28..0.97) leaving left area cleanly for the 3D crest!
	titleHolder.Position = UDim2.fromScale(0.27, 0.04)
	titleHolder.Size = UDim2.fromScale(0.70, 0.92)
	titleHolder.Parent = headerGui

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Size = UDim2.fromScale(1, 1)
	titleLbl.BackgroundTransparency = 1
	titleLbl.FontFace = FontTheme.Heavy
	titleLbl.Text = theme.titleLine1 .. "\n" .. theme.titleLine2
	titleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	titleLbl.TextSize = 104
	titleLbl.LineHeight = 0.92
	titleLbl.TextXAlignment = Enum.TextXAlignment.Center
	titleLbl.TextYAlignment = Enum.TextYAlignment.Center
	titleLbl.Parent = titleHolder

	local titleStroke = Instance.new("UIStroke")
	titleStroke.Color = FontTheme.StrokeColor
	titleStroke.Thickness = 8
	titleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	titleStroke.LineJoinMode = Enum.LineJoinMode.Round
	titleStroke.Parent = titleLbl

	-- 3D Header Crest positioned at viewer-left (+X) protruding slightly forward
	if kind == "Rebirths" then
		makeRebirthCrest(model, origin * CFrame.new(4.35, headerCenterY + 0.05, headerZ - 0.42))
	else
		makeMoneyCrest(model, origin * CFrame.new(4.25, headerCenterY + 0.05, headerZ - 0.42))
	end

	-- 5. Live SurfaceGui screen on ScreenPart
	local boardGui = Instance.new("SurfaceGui")
	boardGui.Name = "BoardGui"
	boardGui.Face = Enum.NormalId.Front
	boardGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	boardGui.CanvasSize = Vector2.new(860, 660)
	boardGui.LightInfluence = 0
	boardGui.Brightness = 1.08
	boardGui.AlwaysOnTop = false
	boardGui.ClipsDescendants = true
	boardGui.Parent = screenPart

	local bg = Instance.new("Frame")
	bg.Name = "Backdrop"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(26, 31, 42)
	bg.BorderSizePixel = 0
	bg.Parent = boardGui

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 90
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(32, 38, 52)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(22, 26, 36)),
	})
	bgGrad.Parent = bg

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Rows"
	scroll.Position = UDim2.fromOffset(18, 16)
	scroll.Size = UDim2.new(1, -36, 1, -32)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = theme.accentPrimary
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = bg

	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 10)
	listLayout.Parent = scroll

	return model
end

local function createRankColors(rank: number): (Color3, Color3, Color3, Color3)
	if rank == 1 then
		return Color3.fromRGB(255, 214, 62), Color3.fromRGB(198, 134, 16), Color3.fromRGB(255, 232, 138), Color3.fromRGB(255, 198, 56)
	elseif rank == 2 then
		return Color3.fromRGB(230, 236, 246), Color3.fromRGB(122, 134, 152), Color3.fromRGB(246, 250, 255), Color3.fromRGB(178, 190, 208)
	elseif rank == 3 then
		return Color3.fromRGB(232, 150, 74), Color3.fromRGB(142, 76, 24), Color3.fromRGB(248, 186, 120), Color3.fromRGB(192, 118, 54)
	end
	return Color3.fromRGB(64, 72, 92), Color3.fromRGB(40, 46, 62), Color3.fromRGB(92, 102, 126), Color3.fromRGB(70, 80, 102)
end

local function makeRowFrame(kind: BoardKind, rank: number, entry: LeaderboardEntry?): Frame
	local theme = THEMES[kind]
	local badgeTop, badgeBot, ringCol, rowStrokeCol = createRankColors(rank)

	local row = Instance.new("Frame")
	row.Name = "Row_" .. rank
	row.LayoutOrder = rank
	row.Size = UDim2.new(1, 0, 0, 116)
	row.BackgroundColor3 = if rank <= 3 then Color3.fromRGB(45, 51, 68) else Color3.fromRGB(38, 44, 58)
	row.BorderSizePixel = 0

	local rowCorner = Instance.new("UICorner")
	rowCorner.CornerRadius = UDim.new(0, 14)
	rowCorner.Parent = row

	local rowStroke = Instance.new("UIStroke")
	rowStroke.Color = rowStrokeCol
	rowStroke.Thickness = if rank <= 3 then 2.5 else 1.5
	rowStroke.Transparency = if rank <= 3 then 0.25 else 0.55
	rowStroke.Parent = row

	local rowGrad = Instance.new("UIGradient")
	rowGrad.Rotation = 90
	rowGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 212, 226)),
	})
	rowGrad.Parent = row

	-- Rank medallion badge (#1, #2, #3...)
	local badge = Instance.new("Frame")
	badge.Name = "RankBadge"
	badge.Position = UDim2.new(0, 14, 0.5, -38)
	badge.Size = UDim2.fromOffset(76, 76)
	badge.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	badge.BorderSizePixel = 0
	badge.Parent = row

	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(1, 0)
	badgeCorner.Parent = badge

	local badgeGrad = Instance.new("UIGradient")
	badgeGrad.Rotation = 90
	badgeGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, badgeTop),
		ColorSequenceKeypoint.new(1, badgeBot),
	})
	badgeGrad.Parent = badge

	local badgeStroke = Instance.new("UIStroke")
	badgeStroke.Color = ringCol
	badgeStroke.Thickness = 4
	badgeStroke.Parent = badge

	local rankLbl = Instance.new("TextLabel")
	rankLbl.Name = "RankText"
	rankLbl.Size = UDim2.fromScale(1, 1)
	rankLbl.BackgroundTransparency = 1
	rankLbl.FontFace = FontTheme.Heavy
	rankLbl.Text = "#" .. tostring(rank)
	rankLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	rankLbl.TextSize = if rank >= 10 then 30 else 34
	rankLbl.Parent = badge

	local rankStroke = Instance.new("UIStroke")
	rankStroke.Color = FontTheme.StrokeColor
	rankStroke.Thickness = 3.5
	rankStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	rankStroke.LineJoinMode = Enum.LineJoinMode.Round
	rankStroke.Parent = rankLbl

	-- Circular avatar headshot frame
	local avatarFrame = Instance.new("Frame")
	avatarFrame.Name = "AvatarFrame"
	avatarFrame.Position = UDim2.new(0, 106, 0.5, -40)
	avatarFrame.Size = UDim2.fromOffset(80, 80)
	avatarFrame.BackgroundColor3 = Color3.fromRGB(30, 36, 48)
	avatarFrame.BorderSizePixel = 0
	avatarFrame.Parent = row

	local avCorner = Instance.new("UICorner")
	avCorner.CornerRadius = UDim.new(1, 0)
	avCorner.Parent = avatarFrame

	local avStroke = Instance.new("UIStroke")
	avStroke.Color = if rank <= 3 then ringCol else Color3.fromRGB(96, 108, 134)
	avStroke.Thickness = 3
	avStroke.Parent = avatarFrame

	local avatarImg = Instance.new("ImageLabel")
	avatarImg.Name = "Avatar"
	avatarImg.Size = UDim2.fromScale(1, 1)
	avatarImg.BackgroundTransparency = 1
	avatarImg.ScaleType = Enum.ScaleType.Crop
	avatarImg.Parent = avatarFrame

	local avImgCorner = Instance.new("UICorner")
	avImgCorner.CornerRadius = UDim.new(1, 0)
	avImgCorner.Parent = avatarImg

	if entry and entry.userId > 0 then
		avatarImg.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", entry.userId)
	elseif entry then
		avatarImg.Image = "rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150"
	else
		avatarImg.Image = ""
		avatarImg.Visible = false
	end

	-- Username label
	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "Username"
	nameLbl.Position = UDim2.new(0, 200, 0.5, -26)
	nameLbl.Size = UDim2.new(1, -446, 0, 52)
	nameLbl.BackgroundTransparency = 1
	nameLbl.FontFace = FontTheme.Heavy
	nameLbl.Text = if entry then (entry.username or ("Player_" .. tostring(entry.userId))) else "---"
	nameLbl.TextColor3 = if entry then Color3.fromRGB(248, 250, 255) else Color3.fromRGB(122, 132, 152)
	nameLbl.TextSize = 38
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.Parent = row

	local nameStroke = Instance.new("UIStroke")
	nameStroke.Color = FontTheme.StrokeColor
	nameStroke.Thickness = 3.5
	nameStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	nameStroke.LineJoinMode = Enum.LineJoinMode.Round
	nameStroke.Parent = nameLbl

	-- Right-aligned score value
	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "Value"
	valLbl.Position = UDim2.new(1, -236, 0, 6)
	valLbl.Size = UDim2.new(0, 220, 1, -12)
	valLbl.BackgroundTransparency = 1
	valLbl.FontFace = FontTheme.Heavy
	valLbl.TextColor3 = if entry then theme.valueColor else Color3.fromRGB(108, 118, 138)
	valLbl.TextXAlignment = Enum.TextXAlignment.Center
	valLbl.TextYAlignment = Enum.TextYAlignment.Center
	valLbl.LineHeight = 0.92

	if not entry then
		valLbl.Text = "--"
		valLbl.TextSize = 38
	elseif kind == "Rebirths" then
		local count = math.max(0, math.floor(entry.value))
		local word = if count == 1 then "Rebirth" else "Rebirths"
		valLbl.Text = string.format("%s\n%s", tostring(count), word)
		valLbl.TextSize = 42
	else
		valLbl.Text = "$" .. DrillMath.formatNumber(math.max(0, entry.value))
		valLbl.TextSize = 52
	end
	valLbl.Parent = row

	local valStroke = Instance.new("UIStroke")
	valStroke.Color = FontTheme.StrokeColor
	valStroke.Thickness = 3.5
	valStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	valStroke.LineJoinMode = Enum.LineJoinMode.Round
	valStroke.Parent = valLbl

	return row
end

function LeaderboardService.renderEntries(kind: BoardKind, entries: { LeaderboardEntry }, worldFolder: Folder?)
	local folder = worldFolder or cachedWorldFolder or (Workspace:FindFirstChild("DropADrillWorld") :: Folder?)
	if not folder then
		return
	end
	local leaderboards = folder:FindFirstChild("Leaderboards")
	if not leaderboards then
		return
	end
	local theme = THEMES[kind]
	local board = leaderboards:FindFirstChild(theme.modelName)
	local screenPart = board and board:FindFirstChild("ScreenPart")
	local gui = screenPart and screenPart:FindFirstChild("BoardGui")
	local bg = gui and gui:FindFirstChild("Backdrop")
	local rows = bg and bg:FindFirstChild("Rows")
	if not rows then
		return
	end

	for _, child in ipairs(rows:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local renderCount = math.max(MIN_PLACEHOLDER_ROWS, math.min(MAX_ROWS, #entries))
	for rank = 1, renderCount do
		local entry = entries[rank]
		local row = makeRowFrame(kind, rank, entry)
		row.Parent = rows
	end
end

function LeaderboardService.ensureBoards(worldFolder: Folder?): Folder
	local targetWorld = worldFolder or cachedWorldFolder or (Workspace:FindFirstChild("DropADrillWorld") :: Folder?)
	assert(targetWorld, "DropADrillWorld folder not found in Workspace")
	cachedWorldFolder = targetWorld

	local existing = targetWorld:FindFirstChild("Leaderboards")
	if existing and existing:IsA("Folder") then
		if
			existing:GetAttribute("BoardVersion") == BOARD_VERSION
			and existing:FindFirstChild(THEMES.Rebirths.modelName)
			and existing:FindFirstChild(THEMES.Money.modelName)
		then
			return existing
		end
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "Leaderboards"
	folder:SetAttribute("BoardVersion", BOARD_VERSION)
	folder.Parent = targetWorld

	local rebirthsBoard = buildBoardModel("Rebirths", REBIRTHS_CENTER)
	rebirthsBoard.Parent = folder

	local moneyBoard = buildBoardModel("Money", MONEY_CENTER)
	moneyBoard.Parent = folder

	-- Populate clean initial placeholder rows so screens look sharp immediately
	LeaderboardService.renderEntries("Rebirths", {}, targetWorld)
	LeaderboardService.renderEntries("Money", {}, targetWorld)

	return folder
end

local function resolveUsername(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local livePlayer = Players:GetPlayerByUserId(userId)
	if livePlayer then
		local display = livePlayer.Name
		nameCache[userId] = display
		return display
	end
	if userId <= 0 then
		return "Guest_" .. tostring(math.abs(userId))
	end
	if not lookupInFlight[userId] then
		lookupInFlight[userId] = true
		task.spawn(function()
			local ok, resolved = pcall(function()
				return Players:GetNameFromUserIdAsync(userId)
			end)
			if ok and type(resolved) == "string" and resolved ~= "" then
				nameCache[userId] = resolved
			end
			lookupInFlight[userId] = nil
		end)
	end
	return "User_" .. tostring(userId)
end

local function buildSortedEntries(kind: BoardKind): { LeaderboardEntry }
	local combined: { [number]: number } = {}
	local sourceCloud = if kind == "Rebirths" then cloudRebirths else cloudMoney
	for uid, val in pairs(sourceCloud) do
		combined[uid] = val
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local profile = DataService.getProfile(player)
		if profile then
			local uid = player.UserId
			nameCache[uid] = player.Name
			local liveVal = if kind == "Rebirths"
				then math.max(0, math.floor(profile.rebirths or 0))
				else math.max(0, profile.cash or 0)
			-- Connected player's live profile always takes priority over stale cloud snapshot
			combined[uid] = liveVal
		end
	end

	local list: { LeaderboardEntry } = {}
	for uid, val in pairs(combined) do
		table.insert(list, {
			userId = uid,
			username = resolveUsername(uid),
			value = val,
		})
	end

	table.sort(list, function(a: LeaderboardEntry, b: LeaderboardEntry)
		if a.value ~= b.value then
			return a.value > b.value
		end
		return a.userId < b.userId
	end)

	while #list > MAX_ROWS do
		table.remove(list)
	end
	return list
end

function LeaderboardService.refreshDisplay()
	if not cachedWorldFolder or not cachedWorldFolder.Parent then
		cachedWorldFolder = Workspace:FindFirstChild("DropADrillWorld") :: Folder?
	end
	if not cachedWorldFolder then
		return
	end
	LeaderboardService.ensureBoards(cachedWorldFolder)
	LeaderboardService.renderEntries("Rebirths", buildSortedEntries("Rebirths"), cachedWorldFolder)
	LeaderboardService.renderEntries("Money", buildSortedEntries("Money"), cachedWorldFolder)
end

local function writePlayerScoresToCloud(userId: number, rebirths: number, cash: number)
	if not storesAvailable or userId <= 0 then
		return
	end
	local key = tostring(userId)
	local rScore = math.max(0, math.floor(rebirths))
	local mScore = LeaderboardService.encodeMoney(cash)

	if rebirthStore then
		local ok, err = pcall(function()
			(rebirthStore :: OrderedDataStore):SetAsync(key, rScore)
		end)
		if not ok then
			if isStudioApiBlockedError(err) then
				disableCloudStores(err)
				return
			end
			warn(string.format("[LeaderboardService] Failed rebirth SetAsync for %d: %s", userId, tostring(err)))
		else
			cloudRebirths[userId] = rScore
		end
	end

	if moneyStore and storesAvailable then
		local ok, err = pcall(function()
			(moneyStore :: OrderedDataStore):SetAsync(key, mScore)
		end)
		if not ok then
			if isStudioApiBlockedError(err) then
				disableCloudStores(err)
				return
			end
			warn(string.format("[LeaderboardService] Failed money SetAsync for %d: %s", userId, tostring(err)))
		else
			cloudMoney[userId] = LeaderboardService.decodeMoney(mScore)
		end
	end
end

local function fetchCloudTop()
	if not storesAvailable then
		return
	end

	if rebirthStore then
		local ok, pages = pcall(function()
			return (rebirthStore :: OrderedDataStore):GetSortedAsync(false, MAX_ROWS)
		end)
		if ok and pages then
			local newCloud: { [number]: number } = {}
			for _, item in ipairs((pages :: DataStorePages):GetCurrentPage()) do
				local uid = tonumber(item.key)
				if uid then
					newCloud[uid] = tonumber(item.value) or 0
					resolveUsername(uid)
				end
			end
			cloudRebirths = newCloud
		elseif not ok and isStudioApiBlockedError(pages) then
			disableCloudStores(pages)
			return
		end
	end

	if moneyStore and storesAvailable then
		local ok, pages = pcall(function()
			return (moneyStore :: OrderedDataStore):GetSortedAsync(false, MAX_ROWS)
		end)
		if ok and pages then
			local newCloud: { [number]: number } = {}
			for _, item in ipairs((pages :: DataStorePages):GetCurrentPage()) do
				local uid = tonumber(item.key)
				if uid then
					newCloud[uid] = LeaderboardService.decodeMoney(tonumber(item.value) or 0)
					resolveUsername(uid)
				end
			end
			cloudMoney = newCloud
		elseif not ok and isStudioApiBlockedError(pages) then
			disableCloudStores(pages)
		end
	end
end

function LeaderboardService.syncPlayer(player: Player, profile: { rebirths: number?, cash: number? }, flushNow: boolean?)
	local uid = player.UserId
	nameCache[uid] = player.Name
	local reb = math.max(0, math.floor(profile.rebirths or 0))
	local cash = math.max(0, profile.cash or 0)

	dirtyScores[uid] = { rebirths = reb, money = cash }
	LeaderboardService.refreshDisplay()

	if flushNow and storesAvailable and uid > 0 then
		dirtyScores[uid] = nil
		task.spawn(writePlayerScoresToCloud, uid, reb, cash)
	end
end

function LeaderboardService.flushAll()
	-- Snapshot latest live profiles first
	for _, player in ipairs(Players:GetPlayers()) do
		local profile = DataService.getProfile(player)
		if profile then
			dirtyScores[player.UserId] = {
				rebirths = math.max(0, math.floor(profile.rebirths or 0)),
				money = math.max(0, profile.cash or 0),
			}
		end
	end

	if not storesAvailable then
		return
	end

	local toFlush: { { uid: number, rebirths: number, money: number } } = {}
	for uid, data in pairs(dirtyScores) do
		if uid > 0 then
			table.insert(toFlush, { uid = uid, rebirths = data.rebirths, money = data.money })
		end
		dirtyScores[uid] = nil
	end

	local pending = #toFlush
	if pending == 0 then
		return
	end
	for _, entry in ipairs(toFlush) do
		task.spawn(function()
			writePlayerScoresToCloud(entry.uid, entry.rebirths, entry.money)
			pending -= 1
		end)
	end

	local deadline = os.clock() + 12
	while pending > 0 and os.clock() < deadline do
		task.wait(0.05)
	end
end

function LeaderboardService.start(worldFolder: Folder?)
	cachedWorldFolder = worldFolder or (Workspace:FindFirstChild("DropADrillWorld") :: Folder?)
	if cachedWorldFolder then
		LeaderboardService.ensureBoards(cachedWorldFolder)
	end

	if started then
		return
	end
	started = true
	initStores()

	if not RunService:IsRunning() then
		return
	end

	task.spawn(function()
		fetchCloudTop()
		LeaderboardService.refreshDisplay()
	end)

	task.spawn(function()
		local elapsedCloud = 0
		while started do
			task.wait(DISPLAY_REFRESH_INTERVAL_SEC)
			elapsedCloud += DISPLAY_REFRESH_INTERVAL_SEC
			LeaderboardService.refreshDisplay()
			if elapsedCloud >= CLOUD_SYNC_INTERVAL_SEC then
				elapsedCloud = 0
				LeaderboardService.flushAll()
				fetchCloudTop()
				LeaderboardService.refreshDisplay()
			end
		end
	end)
end

return LeaderboardService

