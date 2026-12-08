--!strict
-- Builds and updates physical museum signage (SurfaceGuis on modeled plaques, towers, kiosks, and marquees)
-- so the world has zero cheap floating BillboardGui labels. Idempotent & non-destructive.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FontTheme = require(ReplicatedStorage.Shared.FontTheme)

local SignageBuilder = {}

local GOLD_FRAME = Color3.fromRGB(224, 176, 62)
local GOLD_BRIGHT = Color3.fromRGB(255, 214, 72)
local BRONZE_SUPPORT = Color3.fromRGB(148, 112, 42)
local SLATE_FACE = Color3.fromRGB(20, 24, 34)
local SLATE_BG = Color3.fromRGB(26, 31, 44)
local STEEL_DARK = Color3.fromRGB(36, 40, 50)
local STEEL_MID = Color3.fromRGB(56, 62, 76)
local HAZARD_YELLOW = Color3.fromRGB(245, 184, 42)
local VAULT_EMERALD_DARK = Color3.fromRGB(24, 52, 44)
local VAULT_SCREEN_BG = Color3.fromRGB(12, 24, 22)
local REBIRTH_INDIGO = Color3.fromRGB(32, 26, 58)

local function makePart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?,
	castShadow: boolean?,
	shape: Enum.PartType?,
	isWedge: boolean?,
	parent: Instance,
}): BasePart
	local p: BasePart = if props.isWedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cframe
	p.Color = props.color
	p.Material = props.material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else false
	p.CanQuery = false
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if not props.isWedge and props.shape then
		(p :: Part).Shape = props.shape
	end
	p.Parent = props.parent
	return p
end

local function makeSurfaceGui(parent: Instance, name: string, face: Enum.NormalId, canvasSize: Vector2): SurfaceGui
	local sg = Instance.new("SurfaceGui")
	sg.Name = name
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = canvasSize
	sg.LightInfluence = 0
	sg.ZOffset = 1
	sg.ClipsDescendants = true
	sg.Parent = parent
	return sg
end

local function addStroke(parent: Instance, thickness: number, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or FontTheme.StrokeColor
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end

local function addCorner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
	return c
end

local function brightenForDarkPlate(col: Color3): Color3
	local h, s, v = col:ToHSV()
	return Color3.fromHSV(h, s, math.max(v, 0.88))
end

local function destroyDescendantsNamed(root: Instance, className: string, targetName: string)
	for _, desc in ipairs(root:GetDescendants()) do
		if desc:IsA(className) and desc.Name == targetName then
			desc:Destroy()
		end
	end
end

-- ============================================================================
-- 1. PEDESTAL STAND PLAQUES (widened & angled upward on existing plinth front)
-- ============================================================================

function SignageBuilder.upgradePedestalPlaque(pModel: Model)
	local plinth = pModel:FindFirstChild("Plinth") :: BasePart?
	if not plinth then
		return
	end

	destroyDescendantsNamed(pModel, "BillboardGui", "SlotLabel")

	local plaqueFrame = pModel:FindFirstChild("PlaqueFrame") :: BasePart?
	local namePlaque = pModel:FindFirstChild("NamePlaque") :: BasePart?

	local cx = plinth.Position.X
	local cy = plinth.Position.Y - 0.06
	local frontZ = plinth.Position.Z + plinth.Size.Z * 0.5
	local frameCF = CFrame.new(cx, cy, frontZ + 0.46) * CFrame.Angles(math.rad(-26), 0, 0)

	if plaqueFrame then
		plaqueFrame.Size = Vector3.new(5.68, 1.92, 0.22)
		plaqueFrame.CFrame = frameCF
		plaqueFrame.Color = GOLD_FRAME
		plaqueFrame.Material = Enum.Material.Metal
		plaqueFrame.Anchored = true
		plaqueFrame.CanCollide = false
		plaqueFrame.CanQuery = false
		plaqueFrame.TopSurface = Enum.SurfaceType.Smooth
		plaqueFrame.BottomSurface = Enum.SurfaceType.Smooth
	else
		plaqueFrame = makePart({
			name = "PlaqueFrame",
			size = Vector3.new(5.68, 1.92, 0.22),
			cframe = frameCF,
			color = GOLD_FRAME,
			material = Enum.Material.Metal,
			parent = pModel,
		})
	end

	local oldSupport = pModel:FindFirstChild("PlaqueSupport")
	if oldSupport then
		oldSupport:Destroy()
	end
	makePart({
		name = "PlaqueSupport",
		size = Vector3.new(5.16, 0.48, 0.50),
		cframe = CFrame.new(cx, cy - 0.74, frontZ + 0.25),
		color = BRONZE_SUPPORT,
		material = Enum.Material.Metal,
		parent = pModel,
	})

	local faceCF = frameCF * CFrame.new(0, 0, 0.06)
	if namePlaque then
		namePlaque.Size = Vector3.new(5.36, 1.62, 0.18)
		namePlaque.CFrame = faceCF
		namePlaque.Color = SLATE_FACE
		namePlaque.Material = Enum.Material.SmoothPlastic
		namePlaque.Anchored = true
		namePlaque.CanCollide = false
		namePlaque.CanQuery = false
		namePlaque.CastShadow = false
		namePlaque.TopSurface = Enum.SurfaceType.Smooth
		namePlaque.BottomSurface = Enum.SurfaceType.Smooth
	else
		namePlaque = makePart({
			name = "NamePlaque",
			size = Vector3.new(5.36, 1.62, 0.18),
			cframe = faceCF,
			color = SLATE_FACE,
			material = Enum.Material.SmoothPlastic,
			castShadow = false,
			parent = pModel,
		})
	end

	local existingGui = namePlaque:FindFirstChild("PlaqueGui")
	if existingGui then
		existingGui:Destroy()
	end

	local gui = makeSurfaceGui(namePlaque, "PlaqueGui", Enum.NormalId.Back, Vector2.new(500, 170))

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = SLATE_BG
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local innerStroke = Instance.new("UIStroke")
	innerStroke.Thickness = 2
	innerStroke.Color = Color3.fromRGB(72, 80, 102)
	innerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	innerStroke.Parent = bg

	local rarityBar = Instance.new("Frame")
	rarityBar.Name = "RarityBar"
	rarityBar.Position = UDim2.new(0.014, 0, 0.07, 0)
	rarityBar.Size = UDim2.new(0.020, 0, 0.86, 0)
	rarityBar.BackgroundColor3 = Color3.fromRGB(165, 178, 200)
	rarityBar.BorderSizePixel = 0
	rarityBar.Parent = bg
	addCorner(rarityBar, 5)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLabel"
	nameLbl.Position = UDim2.new(0.050, 0, 0.05, 0)
	nameLbl.Size = UDim2.new(0.925, 0, 0.52, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.FontFace = FontTheme.Heavy
	nameLbl.Text = "SLOT"
	nameLbl.TextColor3 = Color3.fromRGB(240, 245, 255)
	nameLbl.TextScaled = true
	nameLbl.TextWrapped = true
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextYAlignment = Enum.TextYAlignment.Center
	nameLbl.Parent = bg
	local nameConstraint = Instance.new("UITextSizeConstraint")
	nameConstraint.MinTextSize = 14
	nameConstraint.MaxTextSize = 42
	nameConstraint.Parent = nameLbl
	addStroke(nameLbl, 3)

	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.Position = UDim2.new(0.050, 0, 0.59, 0)
	divider.Size = UDim2.new(0.925, 0, 0.020, 0)
	divider.BackgroundColor3 = Color3.fromRGB(76, 86, 112)
	divider.BorderSizePixel = 0
	divider.Parent = bg

	local statsRow = Instance.new("Frame")
	statsRow.Name = "StatsRow"
	statsRow.Position = UDim2.new(0.050, 0, 0.64, 0)
	statsRow.Size = UDim2.new(0.925, 0, 0.31, 0)
	statsRow.BackgroundTransparency = 1
	statsRow.Parent = bg

	local incomeLbl = Instance.new("TextLabel")
	incomeLbl.Name = "IncomeLabel"
	incomeLbl.Position = UDim2.fromScale(0, 0.04)
	incomeLbl.Size = UDim2.fromScale(0.36, 0.92)
	incomeLbl.BackgroundTransparency = 1
	incomeLbl.FontFace = FontTheme.Heavy
	incomeLbl.Text = "$0/s"
	incomeLbl.TextColor3 = Color3.fromRGB(95, 255, 145)
	incomeLbl.TextScaled = true
	incomeLbl.TextXAlignment = Enum.TextXAlignment.Left
	incomeLbl.Parent = statsRow
	local incConstraint = Instance.new("UITextSizeConstraint")
	incConstraint.MinTextSize = 12
	incConstraint.MaxTextSize = 34
	incConstraint.Parent = incomeLbl
	addStroke(incomeLbl, 2.5)

	local multBadge = Instance.new("Frame")
	multBadge.Name = "MultBadge"
	multBadge.Position = UDim2.fromScale(0.37, 0.08)
	multBadge.Size = UDim2.fromScale(0.18, 0.84)
	multBadge.BackgroundColor3 = Color3.fromRGB(48, 38, 16)
	multBadge.BorderSizePixel = 0
	multBadge.Parent = statsRow
	addCorner(multBadge, 6)
	local multStroke = Instance.new("UIStroke")
	multStroke.Thickness = 2
	multStroke.Color = Color3.fromRGB(235, 185, 65)
	multStroke.Parent = multBadge

	local multLbl = Instance.new("TextLabel")
	multLbl.Name = "MultLabel"
	multLbl.Size = UDim2.fromScale(0.88, 0.84)
	multLbl.Position = UDim2.fromScale(0.06, 0.08)
	multLbl.BackgroundTransparency = 1
	multLbl.FontFace = FontTheme.Heavy
	multLbl.Text = "x1.0"
	multLbl.TextColor3 = GOLD_BRIGHT
	multLbl.TextScaled = true
	multLbl.Parent = multBadge
	addStroke(multLbl, 2)

	local weightLbl = Instance.new("TextLabel")
	weightLbl.Name = "WeightLabel"
	weightLbl.Position = UDim2.fromScale(0.57, 0.04)
	weightLbl.Size = UDim2.fromScale(0.20, 0.92)
	weightLbl.BackgroundTransparency = 1
	weightLbl.FontFace = FontTheme.Heavy
	weightLbl.Text = "1.0 kg"
	weightLbl.TextColor3 = Color3.fromRGB(165, 215, 255)
	weightLbl.TextScaled = true
	weightLbl.TextXAlignment = Enum.TextXAlignment.Center
	weightLbl.Parent = statsRow
	local wtConstraint = Instance.new("UITextSizeConstraint")
	wtConstraint.MinTextSize = 11
	wtConstraint.MaxTextSize = 30
	wtConstraint.Parent = weightLbl
	addStroke(weightLbl, 2.5)

	local rarityTag = Instance.new("TextLabel")
	rarityTag.Name = "RarityTag"
	rarityTag.Position = UDim2.fromScale(0.78, 0.04)
	rarityTag.Size = UDim2.fromScale(0.22, 0.92)
	rarityTag.BackgroundTransparency = 1
	rarityTag.FontFace = FontTheme.Heavy
	rarityTag.Text = "COMMON"
	rarityTag.TextColor3 = Color3.fromRGB(205, 215, 235)
	rarityTag.TextScaled = true
	rarityTag.TextXAlignment = Enum.TextXAlignment.Right
	rarityTag.Parent = statsRow
	local rarConstraint = Instance.new("UITextSizeConstraint")
	rarConstraint.MinTextSize = 11
	rarConstraint.MaxTextSize = 26
	rarConstraint.Parent = rarityTag
	addStroke(rarityTag, 2.5)
end

export type PedestalPlaqueData = {
	mode: "occupied" | "empty" | "locked",
	slot: number,
	name: string?,
	nameColor: Color3?,
	cpsText: string?,
	multText: string?,
	weightText: string?,
	rarityName: string?,
	rarityColor: Color3?,
	unlockCostText: string?,
}

function SignageBuilder.updatePedestalPlaque(pModel: Model, data: PedestalPlaqueData)
	local namePlaque = pModel:FindFirstChild("NamePlaque")
	local gui = namePlaque and namePlaque:FindFirstChild("PlaqueGui")
	if not gui then
		SignageBuilder.upgradePedestalPlaque(pModel)
		namePlaque = pModel:FindFirstChild("NamePlaque")
		gui = namePlaque and namePlaque:FindFirstChild("PlaqueGui")
	end
	local bg = gui and gui:FindFirstChild("Bg") :: Frame?
	if not bg then
		return
	end

	local rarityBar = bg:FindFirstChild("RarityBar") :: Frame?
	local nameLbl = bg:FindFirstChild("NameLabel") :: TextLabel?
	local divider = bg:FindFirstChild("Divider") :: Frame?
	local statsRow = bg:FindFirstChild("StatsRow") :: Frame?
	if not (rarityBar and nameLbl and divider and statsRow) then
		return
	end

	local incomeLbl = statsRow:FindFirstChild("IncomeLabel") :: TextLabel?
	local multBadge = statsRow:FindFirstChild("MultBadge") :: Frame?
	local multLbl = multBadge and multBadge:FindFirstChild("MultLabel") :: TextLabel?
	local weightLbl = statsRow:FindFirstChild("WeightLabel") :: TextLabel?
	local rarityTag = statsRow:FindFirstChild("RarityTag") :: TextLabel?

	if data.mode == "occupied" then
		local rarCol = brightenForDarkPlate(data.rarityColor or Color3.fromRGB(200, 210, 230))
		rarityBar.BackgroundColor3 = rarCol
		divider.BackgroundColor3 = rarCol
		nameLbl.Text = data.name or "Unknown Find"
		nameLbl.TextColor3 = brightenForDarkPlate(data.nameColor or Color3.fromRGB(255, 255, 255))

		if incomeLbl then
			incomeLbl.Size = UDim2.fromScale(0.36, 0.92)
			incomeLbl.Text = data.cpsText or "$0/s"
			incomeLbl.TextColor3 = Color3.fromRGB(95, 255, 145)
		end
		if multBadge and multLbl then
			multBadge.Visible = true
			multLbl.Text = data.multText or "x1.0"
		end
		if weightLbl then
			weightLbl.Visible = (data.weightText ~= nil and data.weightText ~= "")
			weightLbl.Text = data.weightText or ""
		end
		if rarityTag then
			rarityTag.Visible = true
			rarityTag.Text = string.upper(data.rarityName or "COMMON")
			rarityTag.TextColor3 = rarCol
		end
	elseif data.mode == "empty" then
		local col = Color3.fromRGB(110, 195, 255)
		rarityBar.BackgroundColor3 = col
		divider.BackgroundColor3 = Color3.fromRGB(70, 92, 126)
		nameLbl.Text = "SLOT #" .. tostring(data.slot) .. " — EMPTY"
		nameLbl.TextColor3 = Color3.fromRGB(220, 234, 255)

		if incomeLbl then
			incomeLbl.Size = UDim2.fromScale(1, 0.92)
			incomeLbl.Text = "Approach stand to place a find"
			incomeLbl.TextColor3 = Color3.fromRGB(155, 195, 235)
		end
		if multBadge then multBadge.Visible = false end
		if weightLbl then weightLbl.Visible = false end
		if rarityTag then rarityTag.Visible = false end
	else
		local col = Color3.fromRGB(235, 95, 95)
		rarityBar.BackgroundColor3 = col
		divider.BackgroundColor3 = Color3.fromRGB(125, 58, 58)
		nameLbl.Text = "LOCKED STAND #" .. tostring(data.slot)
		nameLbl.TextColor3 = Color3.fromRGB(255, 145, 145)

		if incomeLbl then
			incomeLbl.Size = UDim2.fromScale(1, 0.92)
			incomeLbl.Text = "UNLOCK: $" .. tostring(data.unlockCostText or "0")
			incomeLbl.TextColor3 = GOLD_BRIGHT
		end
		if multBadge then multBadge.Visible = false end
		if weightLbl then weightLbl.Visible = false end
		if rarityTag then rarityTag.Visible = false end
	end
end

-- ============================================================================
-- 2. QUARRY TRAIN SIGN TOWER (raised industrial marquee clearing Tier 8 rig)
-- ============================================================================

function SignageBuilder.ensureQuarrySign(quarryPad: Model)
	destroyDescendantsNamed(quarryPad, "BillboardGui", "TrainLabel")

	local existing = quarryPad:FindFirstChild("QuarrySignTower")
	if existing then
		existing:Destroy()
	end

	local trainZone = quarryPad:FindFirstChild("TrainZone") :: BasePart?
	local trainBase = quarryPad:FindFirstChild("TrainBase") :: BasePart?
	local rearBorder = quarryPad:FindFirstChild("PadBorder_Outer_N") :: BasePart?
	if not trainZone then
		return
	end

	local cx = trainZone.Position.X
	local rearZ = if rearBorder then rearBorder.Position.Z else (trainZone.Position.Z - trainZone.Size.Z * 0.5 - 1.1)
	local baseBottomY = if trainBase
		then (trainBase.Position.Y - trainBase.Size.Y * 0.5 + 0.55)
		else (trainZone.Position.Y - trainZone.Size.Y * 0.5)

	local tower = Instance.new("Model")
	tower.Name = "QuarrySignTower"

	local legXOffset = 5.45
	local legBottomY = baseBottomY
	local boardCenterY = baseBottomY + 13.05
	local boardH = 3.8
	local boardBottomY = boardCenterY - boardH * 0.5
	local legH = (boardBottomY + 0.3) - legBottomY
	local legMidY = legBottomY + legH * 0.5

	for _, side in ipairs({ -1, 1 }) do
		local lx = cx + side * legXOffset
		makePart({
			name = if side < 0 then "Foot_L" else "Foot_R",
			size = Vector3.new(1.55, 0.75, 1.55),
			cframe = CFrame.new(lx, legBottomY + 0.375, rearZ),
			color = STEEL_MID,
			material = Enum.Material.Metal,
			parent = tower,
		})
		makePart({
			name = if side < 0 then "Leg_L" else "Leg_R",
			size = Vector3.new(0.76, legH, 0.76),
			cframe = CFrame.new(lx, legMidY, rearZ),
			color = STEEL_DARK,
			material = Enum.Material.Metal,
			parent = tower,
		})
		makePart({
			name = if side < 0 then "LegBandLow_L" else "LegBandLow_R",
			size = Vector3.new(0.96, 0.38, 0.96),
			cframe = CFrame.new(lx, legBottomY + 3.2, rearZ),
			color = HAZARD_YELLOW,
			material = Enum.Material.Metal,
			parent = tower,
		})
		makePart({
			name = if side < 0 then "LegBandHigh_L" else "LegBandHigh_R",
			size = Vector3.new(0.96, 0.38, 0.96),
			cframe = CFrame.new(lx, legBottomY + 8.4, rearZ),
			color = HAZARD_YELLOW,
			material = Enum.Material.Metal,
			parent = tower,
		})
	end

	makePart({
		name = "HeaderBeam",
		size = Vector3.new(11.6, 0.48, 0.58),
		cframe = CFrame.new(cx, boardBottomY - 0.16, rearZ),
		color = STEEL_MID,
		material = Enum.Material.Metal,
		parent = tower,
	})

	local boardW = 12.8
	makePart({
		name = "BoardBacking",
		size = Vector3.new(boardW, boardH, 0.72),
		cframe = CFrame.new(cx, boardCenterY, rearZ),
		color = STEEL_DARK,
		material = Enum.Material.Metal,
		parent = tower,
	})
	makePart({
		name = "TrimTop",
		size = Vector3.new(boardW + 0.56, 0.36, 0.86),
		cframe = CFrame.new(cx, boardCenterY + boardH * 0.5 + 0.12, rearZ),
		color = HAZARD_YELLOW,
		material = Enum.Material.Metal,
		parent = tower,
	})
	makePart({
		name = "TrimBot",
		size = Vector3.new(boardW + 0.56, 0.36, 0.86),
		cframe = CFrame.new(cx, boardCenterY - boardH * 0.5 - 0.12, rearZ),
		color = HAZARD_YELLOW,
		material = Enum.Material.Metal,
		parent = tower,
	})
	makePart({
		name = "TrimL",
		size = Vector3.new(0.38, boardH + 0.58, 0.86),
		cframe = CFrame.new(cx - boardW * 0.5 - 0.12, boardCenterY, rearZ),
		color = HAZARD_YELLOW,
		material = Enum.Material.Metal,
		parent = tower,
	})
	makePart({
		name = "TrimR",
		size = Vector3.new(0.38, boardH + 0.58, 0.86),
		cframe = CFrame.new(cx + boardW * 0.5 + 0.12, boardCenterY, rearZ),
		color = HAZARD_YELLOW,
		material = Enum.Material.Metal,
		parent = tower,
	})
	makePart({
		name = "TopBeaconBar",
		size = Vector3.new(7.4, 0.22, 0.40),
		cframe = CFrame.new(cx, boardCenterY + boardH * 0.5 + 0.39, rearZ),
		color = Color3.fromRGB(255, 196, 60),
		material = Enum.Material.Neon,
		castShadow = false,
		parent = tower,
	})

	local signFace = makePart({
		name = "SignFace",
		size = Vector3.new(boardW - 0.55, boardH - 0.55, 0.12),
		cframe = CFrame.new(cx, boardCenterY, rearZ + 0.37),
		color = SLATE_FACE,
		material = Enum.Material.SmoothPlastic,
		castShadow = false,
		parent = tower,
	})

	local gui = makeSurfaceGui(signFace, "QuarrySignGui", Enum.NormalId.Back, Vector2.new(520, 155))

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = SLATE_BG
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Position = UDim2.fromScale(0.03, 0.05)
	titleLbl.Size = UDim2.fromScale(0.94, 0.50)
	titleLbl.BackgroundTransparency = 1
	titleLbl.FontFace = FontTheme.Heavy
	titleLbl.Text = "QUARRY TRAIN"
	titleLbl.TextColor3 = GOLD_BRIGHT
	titleLbl.TextScaled = true
	titleLbl.Parent = bg
	addStroke(titleLbl, 4)

	local bottomRow = Instance.new("Frame")
	bottomRow.Name = "BottomRow"
	bottomRow.Position = UDim2.fromScale(0.03, 0.58)
	bottomRow.Size = UDim2.fromScale(0.94, 0.34)
	bottomRow.BackgroundTransparency = 1
	bottomRow.Parent = bg

	local powerBadge = Instance.new("Frame")
	powerBadge.Name = "PowerBadge"
	powerBadge.Position = UDim2.fromScale(0, 0.05)
	powerBadge.Size = UDim2.fromScale(0.27, 0.90)
	powerBadge.BackgroundColor3 = Color3.fromRGB(245, 148, 32)
	powerBadge.BorderSizePixel = 0
	powerBadge.Parent = bottomRow
	addCorner(powerBadge, 8)
	local pStroke = Instance.new("UIStroke")
	pStroke.Thickness = 2.5
	pStroke.Color = Color3.fromRGB(255, 224, 118)
	pStroke.Parent = powerBadge

	local powerLbl = Instance.new("TextLabel")
	powerLbl.Name = "PowerLabel"
	powerLbl.Size = UDim2.fromScale(0.84, 0.80)
	powerLbl.Position = UDim2.fromScale(0.08, 0.10)
	powerLbl.BackgroundTransparency = 1
	powerLbl.FontFace = FontTheme.Heavy
	powerLbl.Text = "+POWER"
	powerLbl.TextColor3 = Color3.new(1, 1, 1)
	powerLbl.TextScaled = true
	powerLbl.Parent = powerBadge
	addStroke(powerLbl, 2.5)

	local tierLbl = Instance.new("TextLabel")
	tierLbl.Name = "TierLabel"
	tierLbl.Position = UDim2.fromScale(0.30, 0.05)
	tierLbl.Size = UDim2.fromScale(0.70, 0.90)
	tierLbl.BackgroundTransparency = 1
	tierLbl.FontFace = FontTheme.Heavy
	tierLbl.Text = "TIER 1 • STONE BOULDER"
	tierLbl.TextColor3 = Color3.fromRGB(190, 232, 255)
	tierLbl.TextScaled = true
	tierLbl.TextXAlignment = Enum.TextXAlignment.Left
	tierLbl.Parent = bottomRow
	addStroke(tierLbl, 3)

	tower.Parent = quarryPad
end

function SignageBuilder.updateQuarrySign(quarryPad: Model, rigTier: number, rigDef: { name: string, accentColor: Color3? }?)
	if not quarryPad:FindFirstChild("QuarrySignTower") then
		SignageBuilder.ensureQuarrySign(quarryPad)
	end
	local tower = quarryPad:FindFirstChild("QuarrySignTower")
	local signFace = tower and tower:FindFirstChild("SignFace")
	local gui = signFace and signFace:FindFirstChild("QuarrySignGui")
	local bg = gui and gui:FindFirstChild("Bg")
	local bottomRow = bg and bg:FindFirstChild("BottomRow")
	local tierLbl = bottomRow and bottomRow:FindFirstChild("TierLabel") :: TextLabel?
	if tierLbl and rigDef then
		tierLbl.Text = string.format("TIER %d • %s", rigTier, string.upper(rigDef.name))
		tierLbl.TextColor3 = brightenForDarkPlate(rigDef.accentColor or Color3.fromRGB(190, 232, 255))
	end
end

-- ============================================================================
-- 3. CASH VAULT BANK TERMINAL KIOSK (rear-edge emerald & gold ledger display)
-- ============================================================================

function SignageBuilder.ensureVaultSign(cashVault: Model)
	destroyDescendantsNamed(cashVault, "BillboardGui", "VaultLabel")

	local existing = cashVault:FindFirstChild("VaultSignKiosk")
	if existing then
		existing:Destroy()
	end

	local vaultPad = cashVault:FindFirstChild("VaultPad") :: BasePart?
	local vaultFrame = cashVault:FindFirstChild("VaultFrame") :: BasePart?
	local rearBorder = cashVault:FindFirstChild("PadBorder_Outer_N") :: BasePart?
	if not vaultPad then
		return
	end

	local cx = vaultPad.Position.X
	local rearZ = if rearBorder then rearBorder.Position.Z else (vaultPad.Position.Z - vaultPad.Size.Z * 0.5 - 1.1)
	local baseBottomY = if vaultFrame
		then (vaultFrame.Position.Y - vaultFrame.Size.Y * 0.5 + 0.55)
		else (vaultPad.Position.Y - vaultPad.Size.Y * 0.5)

	local kiosk = Instance.new("Model")
	kiosk.Name = "VaultSignKiosk"

	makePart({
		name = "KioskPlinth",
		size = Vector3.new(12.2, 1.85, 1.35),
		cframe = CFrame.new(cx, baseBottomY + 0.925, rearZ),
		color = VAULT_EMERALD_DARK,
		material = Enum.Material.Metal,
		parent = kiosk,
	})
	makePart({
		name = "KioskBaseTrim",
		size = Vector3.new(12.6, 0.28, 1.50),
		cframe = CFrame.new(cx, baseBottomY + 1.92, rearZ),
		color = GOLD_FRAME,
		material = Enum.Material.Metal,
		parent = kiosk,
	})

	local screenCenterY = baseBottomY + 4.35
	local screenW = 10.6
	local screenH = 4.45
	makePart({
		name = "ScreenHousing",
		size = Vector3.new(screenW + 0.6, screenH + 0.4, 0.95),
		cframe = CFrame.new(cx, screenCenterY, rearZ),
		color = VAULT_EMERALD_DARK,
		material = Enum.Material.Metal,
		parent = kiosk,
	})

	for _, side in ipairs({ -1, 1 }) do
		local px = cx + side * (screenW * 0.5 + 0.58)
		makePart({
			name = if side < 0 then "Pillar_L" else "Pillar_R",
			size = Vector3.new(0.92, 5.2, 1.18),
			cframe = CFrame.new(px, baseBottomY + 4.55, rearZ),
			color = STEEL_DARK,
			material = Enum.Material.Metal,
			parent = kiosk,
		})
		makePart({
			name = if side < 0 then "PillarCap_L" else "PillarCap_R",
			size = Vector3.new(1.18, 0.42, 1.38),
			cframe = CFrame.new(px, baseBottomY + 7.25, rearZ),
			color = GOLD_FRAME,
			material = Enum.Material.Metal,
			parent = kiosk,
		})
	end

	makePart({
		name = "TopCornice",
		size = Vector3.new(screenW + 2.2, 0.48, 1.30),
		cframe = CFrame.new(cx, baseBottomY + 6.95, rearZ),
		color = GOLD_FRAME,
		material = Enum.Material.Metal,
		parent = kiosk,
	})
	makePart({
		name = "VaultCrestWheel",
		size = Vector3.new(0.32, 1.45, 1.45),
		cframe = CFrame.new(cx, baseBottomY + 7.75, rearZ) * CFrame.Angles(0, math.rad(90), 0),
		color = GOLD_BRIGHT,
		material = Enum.Material.Metal,
		shape = Enum.PartType.Cylinder,
		parent = kiosk,
	})
	makePart({
		name = "VaultCrestCore",
		size = Vector3.new(0.38, 0.72, 0.72),
		cframe = CFrame.new(cx, baseBottomY + 7.75, rearZ) * CFrame.Angles(0, math.rad(90), 0),
		color = Color3.fromRGB(70, 255, 145),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		castShadow = false,
		parent = kiosk,
	})

	local signFace = makePart({
		name = "SignFace",
		size = Vector3.new(screenW - 0.25, screenH - 0.3, 0.12),
		cframe = CFrame.new(cx, screenCenterY, rearZ + 0.49),
		color = VAULT_SCREEN_BG,
		material = Enum.Material.SmoothPlastic,
		castShadow = false,
		parent = kiosk,
	})

	local gui = makeSurfaceGui(signFace, "VaultSignGui", Enum.NormalId.Back, Vector2.new(500, 200))

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = VAULT_SCREEN_BG
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local headerBar = Instance.new("Frame")
	headerBar.Name = "HeaderBar"
	headerBar.Position = UDim2.fromScale(0.025, 0.04)
	headerBar.Size = UDim2.fromScale(0.95, 0.20)
	headerBar.BackgroundColor3 = Color3.fromRGB(22, 62, 48)
	headerBar.BorderSizePixel = 0
	headerBar.Parent = bg
	addCorner(headerBar, 7)

	local headerLbl = Instance.new("TextLabel")
	headerLbl.Name = "HeaderLabel"
	headerLbl.Size = UDim2.fromScale(0.94, 0.86)
	headerLbl.Position = UDim2.fromScale(0.03, 0.07)
	headerLbl.BackgroundTransparency = 1
	headerLbl.FontFace = FontTheme.Heavy
	headerLbl.Text = "CASH VAULT"
	headerLbl.TextColor3 = GOLD_BRIGHT
	headerLbl.TextScaled = true
	headerLbl.Parent = headerBar
	addStroke(headerLbl, 2.5)

	local amountLbl = Instance.new("TextLabel")
	amountLbl.Name = "AmountLabel"
	amountLbl.Position = UDim2.fromScale(0.04, 0.27)
	amountLbl.Size = UDim2.fromScale(0.92, 0.45)
	amountLbl.BackgroundTransparency = 1
	amountLbl.FontFace = FontTheme.Heavy
	amountLbl.Text = "CASH VAULT"
	amountLbl.TextColor3 = Color3.fromRGB(95, 255, 145)
	amountLbl.TextScaled = true
	amountLbl.Parent = bg
	addStroke(amountLbl, 4)

	local rateLbl = Instance.new("TextLabel")
	rateLbl.Name = "RateLabel"
	rateLbl.Position = UDim2.fromScale(0.04, 0.74)
	rateLbl.Size = UDim2.fromScale(0.92, 0.21)
	rateLbl.BackgroundTransparency = 1
	rateLbl.FontFace = FontTheme.Heavy
	rateLbl.Text = "PRIVATE VAULT"
	rateLbl.TextColor3 = Color3.fromRGB(165, 225, 190)
	rateLbl.TextScaled = true
	rateLbl.Parent = bg
	addStroke(rateLbl, 3)

	kiosk.Parent = cashVault
end

function SignageBuilder.updateVaultSignVisitor(cashVault: Model)
	local kiosk = cashVault:FindFirstChild("VaultSignKiosk")
	local signFace = kiosk and kiosk:FindFirstChild("SignFace")
	local gui = signFace and signFace:FindFirstChild("VaultSignGui")
	local bg = gui and gui:FindFirstChild("Bg")
	if not bg then
		return
	end
	local amountLbl = bg:FindFirstChild("AmountLabel") :: TextLabel?
	local rateLbl = bg:FindFirstChild("RateLabel") :: TextLabel?
	if amountLbl then
		amountLbl.Text = "CASH VAULT"
		amountLbl.TextColor3 = Color3.fromRGB(130, 235, 175)
	end
	if rateLbl then
		rateLbl.Text = "PRIVATE VAULT"
		rateLbl.TextColor3 = Color3.fromRGB(165, 210, 185)
	end
end

-- ============================================================================
-- 4. CENTERPIECE #1 TROPHY PEDESTAL (angled grand gold plaque)
-- ============================================================================

function SignageBuilder.ensureTrophyPlaque(trophyModel: Model)
	destroyDescendantsNamed(trophyModel, "BillboardGui", "TrophyLabel")

	local existing = trophyModel:FindFirstChild("TrophyPlaque")
	if existing then
		existing:Destroy()
	end

	local plinth = trophyModel:FindFirstChild("TrophyPlinth") :: BasePart?
	if not plinth then
		return
	end

	local cx = plinth.Position.X
	local py = plinth.Position.Y
	local cz = plinth.Position.Z
	local radius = plinth.Size.Y * 0.5

	local plaqueModel = Instance.new("Model")
	plaqueModel.Name = "TrophyPlaque"

	local frameCF = CFrame.new(cx, py - 0.14, cz + radius + 0.50) * CFrame.Angles(math.rad(-28), 0, 0)

	-- Solid marble base bracket tucked strictly behind the lower back of PlaqueFrame
	makePart({
		name = "SupportBlock",
		size = Vector3.new(5.00, 0.62, 0.56),
		cframe = CFrame.new(cx, py - 0.86, cz + radius + 0.22),
		color = Color3.fromRGB(46, 48, 62),
		material = Enum.Material.Marble,
		parent = plaqueModel,
	})

	makePart({
		name = "PlaqueFrame",
		size = Vector3.new(5.96, 2.26, 0.24),
		cframe = frameCF,
		color = GOLD_BRIGHT,
		material = Enum.Material.Metal,
		parent = plaqueModel,
	})
	makePart({
		name = "CrownBar",
		size = Vector3.new(3.4, 0.28, 0.30),
		cframe = frameCF * CFrame.new(0, 1.22, 0),
		color = GOLD_FRAME,
		material = Enum.Material.Metal,
		parent = plaqueModel,
	})

	local face = makePart({
		name = "PlaqueFace",
		size = Vector3.new(5.60, 1.94, 0.18),
		cframe = frameCF * CFrame.new(0, 0, 0.06),
		color = SLATE_FACE,
		material = Enum.Material.SmoothPlastic,
		castShadow = false,
		parent = plaqueModel,
	})

	local gui = makeSurfaceGui(face, "TrophyPlaqueGui", Enum.NormalId.Back, Vector2.new(480, 180))

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(22, 24, 38)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local headerLbl = Instance.new("TextLabel")
	headerLbl.Name = "HeaderLabel"
	headerLbl.Position = UDim2.fromScale(0.03, 0.04)
	headerLbl.Size = UDim2.fromScale(0.94, 0.20)
	headerLbl.BackgroundTransparency = 1
	headerLbl.FontFace = FontTheme.Heavy
	headerLbl.Text = "★ #1 TROPHY ★"
	headerLbl.TextColor3 = GOLD_BRIGHT
	headerLbl.TextScaled = true
	headerLbl.Parent = bg
	addStroke(headerLbl, 2.5)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLabel"
	nameLbl.Position = UDim2.fromScale(0.035, 0.25)
	nameLbl.Size = UDim2.fromScale(0.93, 0.46)
	nameLbl.BackgroundTransparency = 1
	nameLbl.FontFace = FontTheme.Heavy
	nameLbl.Text = "Unearth a find to showcase!"
	nameLbl.TextColor3 = Color3.fromRGB(245, 245, 255)
	nameLbl.TextScaled = true
	nameLbl.TextWrapped = true
	nameLbl.Parent = bg
	local nc = Instance.new("UITextSizeConstraint")
	nc.MinTextSize = 14
	nc.MaxTextSize = 42
	nc.Parent = nameLbl
	addStroke(nameLbl, 3)

	local bottomRow = Instance.new("Frame")
	bottomRow.Name = "BottomRow"
	bottomRow.Position = UDim2.fromScale(0.04, 0.73)
	bottomRow.Size = UDim2.fromScale(0.92, 0.23)
	bottomRow.BackgroundTransparency = 1
	bottomRow.Parent = bg

	local oddsLbl = Instance.new("TextLabel")
	oddsLbl.Name = "OddsLabel"
	oddsLbl.Size = UDim2.fromScale(0.55, 1)
	oddsLbl.BackgroundTransparency = 1
	oddsLbl.FontFace = FontTheme.Heavy
	oddsLbl.Text = ""
	oddsLbl.TextColor3 = Color3.fromRGB(215, 195, 255)
	oddsLbl.TextScaled = true
	oddsLbl.TextXAlignment = Enum.TextXAlignment.Left
	oddsLbl.Parent = bottomRow
	addStroke(oddsLbl, 2.5)

	local incomeLbl = Instance.new("TextLabel")
	incomeLbl.Name = "IncomeLabel"
	incomeLbl.Position = UDim2.fromScale(0.56, 0)
	incomeLbl.Size = UDim2.fromScale(0.44, 1)
	incomeLbl.BackgroundTransparency = 1
	incomeLbl.FontFace = FontTheme.Heavy
	incomeLbl.Text = ""
	incomeLbl.TextColor3 = Color3.fromRGB(95, 255, 145)
	incomeLbl.TextScaled = true
	incomeLbl.TextXAlignment = Enum.TextXAlignment.Right
	incomeLbl.Parent = bottomRow
	addStroke(incomeLbl, 2.5)

	plaqueModel.Parent = trophyModel
end

function SignageBuilder.updateTrophyPlaque(trophyModel: Model, nameText: string?, nameColor: Color3?, oddsText: string?, cpsText: string?)
	if not trophyModel:FindFirstChild("TrophyPlaque") then
		SignageBuilder.ensureTrophyPlaque(trophyModel)
	end
	local plaqueModel = trophyModel:FindFirstChild("TrophyPlaque")
	local face = plaqueModel and plaqueModel:FindFirstChild("PlaqueFace")
	local gui = face and face:FindFirstChild("TrophyPlaqueGui")
	local bg = gui and gui:FindFirstChild("Bg")
	if not bg then
		return
	end
	local nameLbl = bg:FindFirstChild("NameLabel") :: TextLabel?
	local bottomRow = bg:FindFirstChild("BottomRow")
	local oddsLbl = bottomRow and bottomRow:FindFirstChild("OddsLabel") :: TextLabel?
	local incomeLbl = bottomRow and bottomRow:FindFirstChild("IncomeLabel") :: TextLabel?
	if nameLbl then
		nameLbl.Text = nameText or "Unearth a find to showcase!"
		nameLbl.TextColor3 = brightenForDarkPlate(nameColor or GOLD_BRIGHT)
	end
	if oddsLbl then
		oddsLbl.Text = oddsText or ""
	end
	if incomeLbl then
		incomeLbl.Text = cpsText or ""
	end
end

-- ============================================================================
-- 5. REBIRTH MONUMENT (matching Shop-style marquee + angled front base tablet)
-- ============================================================================

function SignageBuilder.ensureRebirthSign(monument: Model)
	destroyDescendantsNamed(monument, "BillboardGui", "RebirthSign")

	for _, oldName in ipairs({ "RebirthMarquee", "RebirthBasePlaque" }) do
		local old = monument:FindFirstChild(oldName)
		if old then
			old:Destroy()
		end
	end

	local obelisk = monument:FindFirstChild("CoreObelisk") :: BasePart?
	local frontBorder = monument:FindFirstChild("GoldBorderBack") :: BasePart?
	if not obelisk then
		return
	end

	local marquee = Instance.new("Model")
	marquee.Name = "RebirthMarquee"

	local mx = obelisk.Position.X
	local my = obelisk.Position.Y + 0.12
	local mz = obelisk.Position.Z - obelisk.Size.Z * 0.5 - 0.36
	local mw, mh = 8.8, 2.4

	makePart({
		name = "Backing",
		size = Vector3.new(mw, mh, 0.72),
		cframe = CFrame.new(mx, my, mz),
		color = REBIRTH_INDIGO,
		material = Enum.Material.SmoothPlastic,
		parent = marquee,
	})
	makePart({
		name = "TrimT",
		size = Vector3.new(mw + 0.46, 0.30, 0.80),
		cframe = CFrame.new(mx, my + mh * 0.5 + 0.10, mz),
		color = GOLD_BRIGHT,
		material = Enum.Material.SmoothPlastic,
		parent = marquee,
	})
	makePart({
		name = "TrimB",
		size = Vector3.new(mw + 0.46, 0.30, 0.80),
		cframe = CFrame.new(mx, my - mh * 0.5 - 0.10, mz),
		color = GOLD_BRIGHT,
		material = Enum.Material.SmoothPlastic,
		parent = marquee,
	})
	makePart({
		name = "TrimL",
		size = Vector3.new(0.32, mh + 0.50, 0.80),
		cframe = CFrame.new(mx - mw * 0.5 - 0.10, my, mz),
		color = GOLD_BRIGHT,
		material = Enum.Material.SmoothPlastic,
		parent = marquee,
	})
	makePart({
		name = "TrimR",
		size = Vector3.new(0.32, mh + 0.50, 0.80),
		cframe = CFrame.new(mx + mw * 0.5 + 0.10, my, mz),
		color = GOLD_BRIGHT,
		material = Enum.Material.SmoothPlastic,
		parent = marquee,
	})
	for _, cxOff in ipairs({ -mw * 0.5 - 0.10, mw * 0.5 + 0.10 }) do
		for _, cyOff in ipairs({ -mh * 0.5 - 0.10, mh * 0.5 + 0.10 }) do
			makePart({
				name = "CornerBolt",
				size = Vector3.new(0.50, 0.50, 0.86),
				cframe = CFrame.new(mx + cxOff, my + cyOff, mz),
				color = STEEL_DARK,
				material = Enum.Material.Metal,
				parent = marquee,
			})
		end
	end

	local marqueeFace = makePart({
		name = "SignFace",
		size = Vector3.new(mw - 0.55, mh - 0.48, 0.10),
		cframe = CFrame.new(mx, my, mz - 0.37),
		color = REBIRTH_INDIGO,
		material = Enum.Material.SmoothPlastic,
		castShadow = false,
		parent = marquee,
	})
	local mGui = makeSurfaceGui(marqueeFace, "RebirthMarqueeGui", Enum.NormalId.Front, Vector2.new(450, 110))
	local mLbl = Instance.new("TextLabel")
	mLbl.Name = "Title"
	mLbl.Size = UDim2.fromScale(0.94, 0.84)
	mLbl.Position = UDim2.fromScale(0.03, 0.08)
	mLbl.BackgroundTransparency = 1
	mLbl.FontFace = FontTheme.Heavy
	mLbl.Text = "REBIRTH"
	mLbl.TextColor3 = Color3.fromRGB(240, 175, 255)
	mLbl.TextScaled = true
	mLbl.Parent = mGui
	addStroke(mLbl, 4.5, Color3.fromRGB(16, 12, 28))

	marquee.Parent = monument

	if frontBorder then
		local basePlaque = Instance.new("Model")
		basePlaque.Name = "RebirthBasePlaque"

		local bx = frontBorder.Position.X
		local by = frontBorder.Position.Y + frontBorder.Size.Y * 0.5 + 0.65
		local bz = frontBorder.Position.Z - frontBorder.Size.Z * 0.5 - 0.12
		local tiltCF = CFrame.new(bx, by, bz) * CFrame.Angles(math.rad(28), 0, 0)

		makePart({
			name = "Pedestal",
			size = Vector3.new(5.5, 0.44, 0.44),
			cframe = CFrame.new(bx, by - 0.48, bz + 0.20),
			color = REBIRTH_INDIGO,
			material = Enum.Material.SmoothPlastic,
			parent = basePlaque,
		})
		makePart({
			name = "Frame",
			size = Vector3.new(6.1, 1.56, 0.22),
			cframe = tiltCF,
			color = GOLD_BRIGHT,
			material = Enum.Material.Metal,
			parent = basePlaque,
		})
		local bFace = makePart({
			name = "SignFace",
			size = Vector3.new(5.76, 1.24, 0.16),
			cframe = tiltCF * CFrame.new(0, 0, -0.06),
			color = REBIRTH_INDIGO,
			material = Enum.Material.SmoothPlastic,
			castShadow = false,
			parent = basePlaque,
		})
		local bGui = makeSurfaceGui(bFace, "RebirthBaseGui", Enum.NormalId.Front, Vector2.new(430, 100))
		local bLbl = Instance.new("TextLabel")
		bLbl.Name = "Title"
		bLbl.Size = UDim2.fromScale(0.94, 0.84)
		bLbl.Position = UDim2.fromScale(0.03, 0.08)
		bLbl.BackgroundTransparency = 1
		bLbl.FontFace = FontTheme.Heavy
		bLbl.Text = "REBIRTH"
		bLbl.TextColor3 = GOLD_BRIGHT
		bLbl.TextScaled = true
		bLbl.Parent = bGui
		addStroke(bLbl, 3.5, Color3.fromRGB(16, 12, 28))

		basePlaque.Parent = monument
	end
end

-- ============================================================================
-- 6. FULL WORLD PASS
-- ============================================================================

function SignageBuilder.ensureAllWorldSigns(worldFolder: Folder)
	local plots = worldFolder:FindFirstChild("Plots")
	if plots then
		for _, plotModel in ipairs(plots:GetChildren()) do
			local quarryPad = plotModel:FindFirstChild("QuarryPad")
			if quarryPad and quarryPad:IsA("Model") then
				SignageBuilder.ensureQuarrySign(quarryPad)
			end
			local cashVault = plotModel:FindFirstChild("CashVault")
			if cashVault and cashVault:IsA("Model") then
				SignageBuilder.ensureVaultSign(cashVault)
			end
			local pedestals = plotModel:FindFirstChild("Pedestals")
			if pedestals then
				for _, pModel in ipairs(pedestals:GetChildren()) do
					if pModel:IsA("Model") then
						SignageBuilder.upgradePedestalPlaque(pModel)
						local slotIdx = (pModel:GetAttribute("SlotIndex") :: number?) or tonumber(string.match(pModel.Name, "%d+")) or 1
						SignageBuilder.updatePedestalPlaque(pModel, {
							mode = "empty",
							slot = slotIdx,
						})
					end
				end
			end
			local trophy = plotModel:FindFirstChild("TrophyPedestal")
			if trophy and trophy:IsA("Model") then
				SignageBuilder.ensureTrophyPlaque(trophy)
			end
		end
	end

	local rebirth = worldFolder:FindFirstChild("RebirthMonument")
	if rebirth and rebirth:IsA("Model") then
		SignageBuilder.ensureRebirthSign(rebirth)
	end
end

return SignageBuilder
