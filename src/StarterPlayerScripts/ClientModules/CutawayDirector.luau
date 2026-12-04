--!strict
-- Handles the 1-tap Power Gauge minigame, cutaway Earth Column plunge camera + VFX,
-- and the 3D Find Reveal Card.

local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)
local UiKit = require(script.Parent.UiKit)
local StratumSignController = require(script.Parent.StratumSignController)

local CutawayDirector = {}

local DECK_Y = GameConfig.TOTAL_COLUMN_HEIGHT

local function depthToWorldY(depthMeters: number): number
	local topY = DECK_Y
	for _, s in ipairs(GameConfig.STRATA) do
		local bottomY = topY - s.visualHeight
		if depthMeters <= s.maxDepth then
			local span = math.max(1, s.maxDepth - s.minDepth)
			local alpha = math.clamp((depthMeters - s.minDepth) / span, 0, 1)
			return topY - alpha * s.visualHeight
		end
		topY = bottomY
	end
	return 2
end

local function worldYToDepth(worldY: number): number
	local topY = DECK_Y
	for _, s in ipairs(GameConfig.STRATA) do
		local bottomY = topY - s.visualHeight
		if worldY >= bottomY then
			local alpha = math.clamp((topY - worldY) / math.max(1, s.visualHeight), 0, 1)
			return math.floor(s.minDepth + alpha * (s.maxDepth - s.minDepth) + 0.5)
		end
		topY = bottomY
	end
	return GameConfig.MAX_DEPTH
end

local GREEN_COLOR = Color3.fromRGB(65, 245, 125)
local GOLD_COLOR = Color3.fromRGB(250, 215, 55)
local ORANGE_COLOR = Color3.fromRGB(255, 125, 45)
local CRIMSON_COLOR = Color3.fromRGB(225, 55, 65)

local function sampleGaugeColor(dist: number): Color3
	if dist <= 0.055 then
		return GREEN_COLOR
	elseif dist <= 0.16 then
		return GREEN_COLOR:Lerp(GOLD_COLOR, (dist - 0.055) / (0.16 - 0.055))
	elseif dist <= 0.34 then
		return GOLD_COLOR:Lerp(ORANGE_COLOR, (dist - 0.16) / (0.34 - 0.16))
	else
		local t = math.clamp((dist - 0.34) / (0.58 - 0.34), 0, 1)
		return ORANGE_COLOR:Lerp(CRIMSON_COLOR, t)
	end
end

function CutawayDirector.runPowerGauge(screenGui: ScreenGui, bitId: string): number?
	local bitDef = GameConfig.BitsById[bitId] or GameConfig.DRILL_BITS[1]
	local sweetY = 0.14 + math.random() * 0.72

	local overlay = UiKit.makeFrame({
		name = "PowerGaugeOverlay",
		size = UDim2.fromScale(1, 1),
		color = Color3.new(0, 0, 0),
		transparency = 0.62,
		stroke = false,
		parent = screenGui,
	})
	overlay.Active = true
	overlay.ZIndex = 16

	local card = UiKit.makeFrame({
		name = "GaugeCard",
		size = UDim2.fromOffset(368, 536),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = UiKit.Colors.PanelBg,
		transparency = 0.06,
		radius = 3,
		strokeThickness = 3.2,
		parent = overlay,
	})
	card.ClipsDescendants = true

	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 0.90
	cardScale.Parent = card
	TweenService:Create(cardScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	local header = UiKit.makeFrame({
		name = "Header",
		size = UDim2.new(1, 0, 0, 52),
		gradient = UiKit.Gradients.Orange,
		stroke = false,
		parent = card,
	})
	UiKit.makeFrame({
		size = UDim2.new(1, 0, 0, 3),
		position = UDim2.new(0, 0, 1, 0),
		anchorPoint = Vector2.new(0, 1),
		color = UiKit.Colors.Stroke,
		stroke = false,
		parent = header,
	})

	UiKit.makeLabel({
		name = "TitleLabel",
		size = UDim2.new(1, -64, 1, -2),
		position = UDim2.fromOffset(14, 0),
		text = "TIME YOUR DRILL!",
		color = UiKit.Colors.TextOnColor,
		textSize = 22,
		alignX = Enum.TextXAlignment.Left,
		textStroke = true,
		textStrokeThickness = 2.6,
		parent = header,
	})

	UiKit.makePill({
		name = "BitPill",
		height = 26,
		position = UDim2.new(0.5, 0, 0, 62),
		anchorPoint = Vector2.new(0.5, 0),
		text = bitDef.name .. string.format("  •  x%.1f Luck", bitDef.luckMult),
		color = UiKit.Colors.CardTint,
		textColor = UiKit.Colors.TextOnColor,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 2.2,
		dotColor = bitDef.color,
		textSize = 12,
		textStroke = true,
		radius = 3,
		paddingX = 12,
		parent = card,
	})

	local trackBezel = UiKit.makeFrame({
		name = "TrackBezel",
		size = UDim2.fromOffset(82, 360),
		position = UDim2.new(0.5, 0, 0, 98),
		anchorPoint = Vector2.new(0.5, 0),
		color = Color3.fromRGB(34, 34, 38),
		radius = 3,
		strokeThickness = 3,
		parent = card,
	})

	local track = UiKit.makeFrame({
		name = "Track",
		size = UDim2.new(1, -12, 1, -12),
		position = UDim2.fromOffset(6, 6),
		color = Color3.new(1, 1, 1),
		radius = 2,
		stroke = false,
		parent = trackBezel,
	})
	track:SetAttribute("SweetY", sweetY)

	local keypoints: { ColorSequenceKeypoint } = {}
	for step = 0, 10 do
		local t = step / 10
		table.insert(keypoints, ColorSequenceKeypoint.new(t, sampleGaugeColor(math.abs(t - sweetY))))
	end

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(keypoints)
	grad.Parent = track

	local sweetBand = UiKit.makeFrame({
		name = "SweetSpotBand",
		size = UDim2.new(1, 0, 0.11, 0),
		position = UDim2.fromScale(0, sweetY),
		anchorPoint = Vector2.new(0, 0.5),
		color = Color3.new(1, 1, 1),
		transparency = 0.72,
		radius = 2,
		stroke = false,
		parent = track,
	})
	sweetBand.ZIndex = 2

	-- Dynamic MAX! target badge aligned to the randomized green zone
	UiKit.makePill({
		name = "MaxZoneLabel",
		height = 24,
		position = UDim2.new(0.5, 48, 0, 104 + sweetY * 348),
		anchorPoint = Vector2.new(0, 0.5),
		text = "◄ MAX!",
		color = UiKit.Colors.CashDark,
		textColor = UiKit.Colors.TextOnColor,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 2.2,
		textSize = 13,
		textStroke = true,
		radius = 3,
		paddingX = 8,
		parent = card,
	})

	local marker = UiKit.makeFrame({
		name = "Needle",
		size = UDim2.new(1, 24, 0, 14),
		position = UDim2.new(0.5, 0, 1, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.new(1, 1, 1),
		radius = 2,
		strokeThickness = 2.8,
		parent = track,
	})
	marker.ZIndex = 5

	local tapBtn = UiKit.makeButton({
		name = "TapLaunchBtn",
		size = UDim2.fromOffset(268, 48),
		position = UDim2.new(0.5, 0, 1, -16),
		anchorPoint = Vector2.new(0.5, 1),
		text = "DRILL NOW! [SPACE]",
		gradient = UiKit.Gradients.Green,
		textSize = 18,
		radius = 3,
		strokeThickness = 3,
		parent = card,
	})

	local cancelBtn = UiKit.makeButton({
		name = "CancelBtn",
		size = UDim2.fromOffset(48, 48),
		position = UDim2.new(1, -1, 0, 1),
		anchorPoint = Vector2.new(1, 0),
		text = "X",
		gradient = UiKit.Gradients.Danger,
		textSize = 24,
		radius = 0,
		strokeThickness = 2.8,
		parent = header,
	})

	local resolved = false
	local resultScore: number? = nil
	local elapsed = 0
	local currentScore = 0.5

	local connRender: RBXScriptConnection
	local connInput: RBXScriptConnection

	local function finish(score: number?)
		if resolved then
			return
		end
		resolved = true
		resultScore = score
		if connRender then
			connRender:Disconnect()
		end
		if connInput then
			connInput:Disconnect()
		end
	end

	local SWEEP_SPEED = 2.15
	connRender = RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		local cycle = (elapsed * SWEEP_SPEED) % 2
		local phase = if cycle <= 1 then cycle else (2 - cycle)
		local needleY = 1 - phase
		marker.Position = UDim2.new(0.5, 0, needleY, 0)
		local dist = math.abs(needleY - sweetY)
		currentScore = if dist <= 0.055 then 1.0 else math.clamp(1 - ((dist - 0.055) / 0.52), 0, 1)
	end)

	tapBtn.Activated:Connect(function()
		finish(currentScore)
	end)

	cancelBtn.Activated:Connect(function()
		finish(nil)
	end)

	connInput = UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if gp then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.MouseButton1 then
			finish(currentScore)
		elseif input.KeyCode == Enum.KeyCode.Escape then
			finish(nil)
		end
	end)

	while not resolved do
		task.wait()
	end

	overlay:Destroy()
	return resultScore
end

function CutawayDirector.playPlunge(
	screenGui: ScreenGui,
	plotIndex: number,
	plungeData: { [string]: any },
	onAction: (action: string, findUid: string) -> (),
	autoMode: boolean?,
	launchX: number?
)
	local world = Workspace:FindFirstChild("DropADrillWorld")
	local sharedSite = world and world:FindFirstChild("SharedDrillSite")
	local column = sharedSite and sharedSite:FindFirstChild("EarthColumn")
	if not column then
		return
	end

	local topPart = column:FindFirstChild("Stratum_Topsoil") :: BasePart?
	if not topPart then
		return
	end
	local colX = if type(launchX) == "number" then math.clamp(launchX, -185, 185) else ((plotIndex - 3.5) * 30)
	local frontZ = topPart.Position.Z + topPart.Size.Z * 0.5 + 2.4

	local cam = Workspace.CurrentCamera
	local oldType = cam.CameraType
	local oldCF = cam.CFrame
	cam.CameraType = Enum.CameraType.Scriptable

	-- Spawn visual spinning drill on front cutaway face
	local drillModel = ModelFactory.buildDrillBitModel(plungeData.bitId, CFrame.new(colX, DECK_Y + 4, frontZ))
	drillModel:ScaleTo(1.65)
	drillModel.Parent = Workspace

	local primary = drillModel.PrimaryPart :: BasePart
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 75
	sparks.Speed = NumberRange.new(12, 24)
	sparks.Lifetime = NumberRange.new(0.35, 0.75)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.1),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.SpreadAngle = Vector2.new(65, 65)
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 195, 95))
	sparks.Parent = primary

	-- Floating HUD banner during plunge (positioned below Top QuickNav)
	local banner = UiKit.makeFrame({
		name = "PlungeBanner",
		size = UDim2.fromOffset(400, 96),
		position = UDim2.new(0.5, 0, 0, 76),
		anchorPoint = Vector2.new(0.5, 0),
		color = UiKit.Colors.PanelBg,
		transparency = 0.12,
		radius = 3,
		strokeThickness = 3,
		parent = screenGui,
	})
	local depthLbl = UiKit.makeLabel({
		size = UDim2.new(1, -16, 0, 36),
		position = UDim2.fromOffset(8, 4),
		text = "0m",
		color = UiKit.Colors.Gold,
		textSize = 28,
		textStroke = true,
		textStrokeThickness = 2.6,
		parent = banner,
	})
	local stratumLbl = UiKit.makeLabel({
		size = UDim2.new(1, -16, 0, 22),
		position = UDim2.fromOffset(8, 40),
		text = "Dirt & Topsoil  •  x1.0 Luck",
		color = UiKit.Colors.Luck,
		font = Enum.Font.GothamBlack,
		textSize = 14,
		textStroke = true,
		textStrokeThickness = 2,
		parent = banner,
	})
	local descLbl = UiKit.makeLabel({
		size = UDim2.new(1, -24, 0, 24),
		position = UDim2.fromOffset(12, 66),
		text = GameConfig.STRATA[1].description,
		color = UiKit.Colors.TextMuted,
		font = Enum.Font.GothamBold,
		textSize = 12,
		truncate = true,
		parent = banner,
	})

	-- Compact proportional vertical Depth Rail on the right edge
	local depthRail = UiKit.makeFrame({
		name = "DepthRail",
		size = UDim2.fromOffset(28, 320),
		position = UDim2.new(1, -20, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Color3.fromRGB(48, 48, 54),
		radius = 3,
		strokeThickness = 2.8,
		parent = screenGui,
	})
	local railTrack = UiKit.makeFrame({
		name = "RailTrack",
		size = UDim2.new(1, -8, 1, -8),
		position = UDim2.fromOffset(4, 4),
		color = UiKit.Colors.CardTint,
		radius = 2,
		stroke = false,
		parent = depthRail,
	})
	railTrack.ClipsDescendants = true
	local railLayout = Instance.new("UIListLayout")
	railLayout.SortOrder = Enum.SortOrder.LayoutOrder
	railLayout.Padding = UDim.new(0, 0)
	railLayout.Parent = railTrack

	for idx, s in ipairs(GameConfig.STRATA) do
		local band = UiKit.makeFrame({
			name = "Band_" .. s.id,
			size = UDim2.fromScale(1, s.visualHeight / math.max(1, GameConfig.TOTAL_COLUMN_HEIGHT)),
			color = s.color,
			stroke = false,
			parent = railTrack,
		})
		band.LayoutOrder = idx
	end

	local pointerLayer = Instance.new("Frame")
	pointerLayer.Name = "PointerLayer"
	pointerLayer.Size = UDim2.new(1, -8, 1, -8)
	pointerLayer.Position = UDim2.fromOffset(4, 4)
	pointerLayer.BackgroundTransparency = 1
	pointerLayer.ZIndex = 3
	pointerLayer.Parent = depthRail

	local railPointer = UiKit.makeFrame({
		name = "Pointer",
		size = UDim2.new(1, 10, 0, 8),
		position = UDim2.new(0.5, 0, 0, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.new(1, 1, 1),
		radius = 2,
		strokeThickness = 2.4,
		parent = pointerLayer,
	})
	railPointer.ZIndex = 4

	-- Move camera to dramatic cutaway angle framing the outward +Z face and responsive stratum descriptions
	local camOffsetX = if colX > 110 then -18 else 18
	StratumSignController.setPlungeFocus(colX, DECK_Y)
	local startCamCF = CFrame.lookAt(Vector3.new(colX + camOffsetX, DECK_Y - 12, frontZ + 72), Vector3.new(colX, DECK_Y - 22, frontZ - 2))
	TweenService:Create(cam, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = startCamCF }):Play()
	task.wait(0.35)

	local targetDepth = plungeData.depth :: number
	local targetY = depthToWorldY(targetDepth)
	local startY = DECK_Y + 2
	local visualFrac = math.clamp((startY - targetY) / math.max(1, GameConfig.TOTAL_COLUMN_HEIGHT), 0, 1)
	local duration = if autoMode then 1.2 else math.clamp(1.7 + visualFrac * 5.3, 1.7, 7.0)

	local elapsed = 0
	local spinAngle = 0
	while elapsed < duration do
		local dt = RunService.RenderStepped:Wait()
		elapsed += dt
		local alpha = math.clamp(elapsed / duration, 0, 1)
		-- Ease out cubic for heavy drilling slowdown at final depth
		local eased = 1 - (1 - alpha) ^ 3

		local curY = startY + (targetY - startY) * eased
		local curDepth = math.min(targetDepth, worldYToDepth(curY))
		local stratum = DrillMath.getDeepestStratum(curDepth)

		StratumSignController.setPlungeFocus(colX, curY)

		spinAngle += dt * (28 - 14 * alpha)
		drillModel:PivotTo(CFrame.new(colX, curY, frontZ) * CFrame.Angles(0, spinAngle, 0))
		sparks.Color = ColorSequence.new(stratum.color)

		depthLbl.Text = DrillMath.formatMeters(curDepth)
		stratumLbl.Text = string.format("%s  •  x%.1f Luck", stratum.name, stratum.luckMult)
		stratumLbl.TextColor3 = stratum.color
		descLbl.Text = stratum.description

		local railAlpha = math.clamp((DECK_Y - curY) / math.max(1, GameConfig.TOTAL_COLUMN_HEIGHT), 0, 1)
		railPointer.Position = UDim2.new(0.5, 0, railAlpha, 0)

		local shake = math.sin(elapsed * 45) * 0.25 * (1 - alpha * 0.6)
		cam.CFrame = CFrame.lookAt(
			Vector3.new(colX + camOffsetX + shake, curY + 10, frontZ + 72),
			Vector3.new(colX, curY - 6, frontZ - 2)
		)
	end

	sparks.Rate = 0
	depthLbl.Text = "FINAL DEPTH: " .. DrillMath.formatMeters(targetDepth)
	task.wait(0.45)

	StratumSignController.clearPlungeFocus()
	banner:Destroy()
	depthRail:Destroy()
	drillModel:Destroy()

	-- Show Dramatic Real-Time RNG Reveal
	local findInst = plungeData.find
	local findDef = GameConfig.FindsById[findInst.findId]
	local mutDef = GameConfig.MUTATIONS[findInst.mutationId] or GameConfig.MUTATIONS.Normal
	local rarityDef = if findDef then (GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common) else GameConfig.RARITIES.Common
	local baseOneIn = plungeData.oneIn or DrillMath.computeBaseOneIn(findInst.findId, findInst.mutationId)
	local effOneIn = plungeData.effectiveOneIn or baseOneIn

	local modal = UiKit.makeFrame({
		name = "RevealModal",
		size = UDim2.fromScale(1, 1),
		color = Color3.new(0, 0, 0),
		transparency = 0.52,
		stroke = false,
		parent = screenGui,
	})
	modal.Active = true
	modal.ZIndex = 16
	local card = UiKit.makeFrame({
		name = "RevealCard",
		size = UDim2.fromOffset(416, 542),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = UiKit.Colors.PanelBg,
		transparency = 0.06,
		radius = 3,
		stroke = false,
		parent = modal,
	})
	local cardStroke = UiKit.addStroke(card, 3.5, UiKit.Colors.Stroke)
	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 1
	cardScale.Parent = card

	local headerLbl = UiKit.makeLabel({
		size = UDim2.new(1, -24, 0, 32),
		position = UDim2.fromOffset(12, 14),
		text = "ROLLING ARTIFACT RNG...",
		color = UiKit.Colors.Gold,
		textSize = 24,
		textStroke = true,
		textStrokeThickness = 2.6,
		parent = card,
	})

	UiKit.makeLabel({
		size = UDim2.new(1, -24, 0, 20),
		position = UDim2.fromOffset(12, 46),
		text = string.format("Depth: %dm   •   Luck x%.1f", targetDepth, plungeData.effectiveLuck or 1),
		color = UiKit.Colors.TextMuted,
		font = Enum.Font.GothamBold,
		textSize = 13,
		parent = card,
	})

	-- Radiant glow frame behind ViewportFrame
	local glowFrame = UiKit.makeFrame({
		name = "GlowFrame",
		size = UDim2.fromOffset(244, 198),
		position = UDim2.new(0.5, 0, 0, 72),
		anchorPoint = Vector2.new(0.5, 0),
		color = UiKit.Colors.Accent,
		transparency = 0.55,
		radius = 3,
		stroke = false,
		parent = card,
	})

	-- 3D ViewportFrame preview of rolling / unearthed Find
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromOffset(230, 184)
	vp.Position = UDim2.new(0.5, 0, 0, 79)
	vp.AnchorPoint = Vector2.new(0.5, 0)
	vp.BackgroundColor3 = Color3.fromRGB(48, 50, 56)
	vp.Ambient = Color3.fromRGB(205, 208, 215)
	vp.LightColor = Color3.fromRGB(255, 252, 244)
	vp.Parent = card
	UiKit.addCorner(vp, 3)
	local vpStroke = UiKit.addStroke(vp, 3, UiKit.Colors.Stroke)

	local vpCam = Instance.new("Camera")
	vpCam.FieldOfView = 55
	vpCam.CFrame = CFrame.lookAt(Vector3.new(0, 1.45, -2.95), Vector3.new(0, 0.95, 0))
	vpCam.Parent = vp
	vp.CurrentCamera = vpCam

	local previewModel: Model? = nil
	local previewBasePivot = CFrame.new()
	local previewSpinAngle = 0
	local function setPreviewModel(fId: string, mId: string)
		if previewModel then
			previewModel:Destroy()
			previewModel = nil
		end
		local m = ModelFactory.buildFindModel(fId, mId, CFrame.new())
		m.Parent = vp
		previewBasePivot = m:GetPivot()
		m:PivotTo(CFrame.Angles(0, previewSpinAngle, 0) * previewBasePivot)
		previewModel = m
	end

	local rotConn = RunService.RenderStepped:Connect(function(dt: number)
		if previewModel and previewModel.Parent then
			previewSpinAngle += dt * 1.8
			previewModel:PivotTo(CFrame.Angles(0, previewSpinAngle, 0) * previewBasePivot)
		end
	end)

	local nameLbl = UiKit.makeLabel({
		size = UDim2.new(1, -24, 0, 32),
		position = UDim2.fromOffset(12, 272),
		text = "...",
		color = UiKit.Colors.TextOnColor,
		textSize = 24,
		textStroke = true,
		textStrokeThickness = 2.6,
		parent = card,
	})

	local rarityPill = UiKit.makeFrame({
		name = "RarityPill",
		size = UDim2.fromOffset(324, 32),
		position = UDim2.new(0.5, 0, 0, 308),
		anchorPoint = Vector2.new(0.5, 0),
		color = UiKit.Colors.Accent,
		radius = 3,
		stroke = false,
		gloss = true,
		parent = card,
	})
	local rarityStroke = UiKit.addStroke(rarityPill, 2.5, UiKit.Colors.Stroke)
	local rarityPillLbl = UiKit.makeLabel({
		size = UDim2.new(1, -12, 1, 0),
		position = UDim2.fromOffset(6, 0),
		text = "ROLLING...",
		color = UiKit.Colors.TextOnColor,
		font = Enum.Font.GothamBlack,
		textSize = 14,
		textStroke = true,
		textStrokeThickness = 2,
		parent = rarityPill,
	})

	local mutStripLbl = UiKit.makeLabel({
		size = UDim2.new(1, -24, 0, 22),
		position = UDim2.fromOffset(12, 346),
		text = "Mutation Roll: ...",
		color = UiKit.Colors.TextMuted,
		font = Enum.Font.GothamBold,
		textSize = 13,
		parent = card,
	})

	local rebirthMult = plungeData.rebirthMult or 1
	local mutMult = plungeData.mutationMult or mutDef.cashMult
	local totalMult = plungeData.totalMult or (mutMult * rebirthMult)

	local multLbl = UiKit.makeLabel({
		name = "ItemMultLabel",
		size = UDim2.new(1, -24, 0, 22),
		position = UDim2.fromOffset(12, 370),
		text = "Item Multiplier: x1.0",
		color = UiKit.Colors.Gold,
		font = Enum.Font.GothamBlack,
		textSize = 14,
		textStroke = true,
		textStrokeThickness = 1.8,
		parent = card,
	})

	local metricsLbl = UiKit.makeLabel({
		name = "MetricsLabel",
		size = UDim2.new(1, -24, 0, 24),
		position = UDim2.fromOffset(12, 394),
		text = "",
		color = UiKit.Colors.Cash,
		font = Enum.Font.GothamBlack,
		textSize = 17,
		textStroke = true,
		textStrokeThickness = 2.2,
		parent = card,
	})

	-- Stage A: Build RNG Roulette sequence
	local pool: { string } = {}
	if type(plungeData.rollPool) == "table" and #plungeData.rollPool > 0 then
		for _, id in ipairs(plungeData.rollPool) do
			if GameConfig.FindsById[id] then
				table.insert(pool, id)
			end
		end
	end
	if #pool == 0 then
		for _, f in ipairs(GameConfig.FINDS) do
			table.insert(pool, f.id)
		end
	end

	local mutKeys = { "Normal", "Normal", "Normal", "Golden", "Crystalline", "Molten", "Void" }
	local totalTicks = if autoMode then 6 else 16
	local tickSequence: { { findId: string, mutId: string } } = {}
	local prevId = ""
	for i = 1, totalTicks do
		if i == totalTicks then
			table.insert(tickSequence, { findId = findInst.findId, mutId = findInst.mutationId })
		else
			local pick = pool[math.random(1, #pool)]
			if #pool > 1 and pick == prevId then
				for _, alt in ipairs(pool) do
					if alt ~= prevId then
						pick = alt
						break
					end
				end
			end
			prevId = pick
			local mutPick = mutKeys[math.random(1, #mutKeys)]
			table.insert(tickSequence, { findId = pick, mutId = mutPick })
		end
	end

	for i, entry in ipairs(tickSequence) do
		local tDef = GameConfig.FindsById[entry.findId] or GameConfig.FINDS[1]
		local tMut = GameConfig.MUTATIONS[entry.mutId] or GameConfig.MUTATIONS.Normal
		local tRar = GameConfig.RARITIES[tDef.rarity] or GameConfig.RARITIES.Common
		local tOneIn = DrillMath.computeBaseOneIn(tDef.id, tMut.id)
		local displayCol = if tMut.id ~= "Normal" then tMut.color else tRar.color

		setPreviewModel(tDef.id, tMut.id)
		local tPrefix = if tMut.id ~= "Normal" then ("[" .. tMut.name .. "] ") else ""
		nameLbl.Text = tPrefix .. tDef.name
		nameLbl.TextColor3 = if tMut.id == "Normal" then UiKit.Colors.TextOnColor else tMut.color

		rarityPill.BackgroundColor3 = tRar.color
		rarityPillLbl.Text = string.format("%s  •  %s", string.upper(tRar.name), DrillMath.formatOneIn(tOneIn))
		rarityStroke.Color = UiKit.Colors.Stroke
		vpStroke.Color = displayCol
		cardStroke.Color = displayCol
		glowFrame.BackgroundColor3 = displayCol
		mutStripLbl.Text = "Mutation Roll: " .. tMut.name
		mutStripLbl.TextColor3 = if tMut.id == "Normal" then UiKit.Colors.TextMuted else tMut.color
		multLbl.Text = string.format("Item Multiplier: %s (%s)", DrillMath.formatMultiplier(tMut.cashMult * rebirthMult), tMut.name)
		multLbl.TextColor3 = if tMut.id == "Normal" then UiKit.Colors.Gold else tMut.color

		if i < totalTicks then
			cardScale.Scale = 1.07
			TweenService:Create(cardScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
			local progress = (i - 1) / math.max(1, totalTicks - 2)
			local delaySec = if autoMode
				then (0.05 + 0.09 * (progress ^ 2))
				else (0.045 + 0.315 * (progress ^ 3))
			task.wait(delaySec)
		end
	end

	-- Stage B: Impact Climax & Final Reveal
	local winCol = if findInst.mutationId ~= "Normal" then mutDef.color else rarityDef.color
	local impactFlash = UiKit.makeFrame({
		name = "ImpactFlash",
		size = UDim2.fromScale(1, 1),
		color = winCol,
		transparency = 0.15,
		stroke = false,
		parent = modal,
	})
	impactFlash.ZIndex = 10
	local flashTween = TweenService:Create(impactFlash, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	flashTween:Play()
	flashTween.Completed:Connect(function()
		if impactFlash.Parent then
			impactFlash:Destroy()
		end
	end)

	cardScale.Scale = 1.28
	TweenService:Create(cardScale, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

	local isHighTier = findInst.mutationId ~= "Normal"
		or (findDef ~= nil and (findDef.rarity == "Rare" or findDef.rarity == "Epic" or findDef.rarity == "Legendary" or findDef.rarity == "Mythic"))
	if isHighTier then
		for s = 1, 14 do
			local angle = (s / 14) * math.pi * 2
			local spark = UiKit.makeFrame({
				name = "RevealSpark",
				size = UDim2.fromOffset(10, 10),
				position = UDim2.new(0.5, 0, 0, 176),
				anchorPoint = Vector2.new(0.5, 0.5),
				color = winCol,
				radius = 5,
				stroke = false,
				parent = card,
			})
			spark.ZIndex = 6
			local dist = 125 + (s % 3) * 35
			local targetPos = UDim2.new(0.5, math.cos(angle) * dist, 0, 176 + math.sin(angle) * dist)
			local stw = TweenService:Create(spark, TweenInfo.new(0.55, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
				Position = targetPos,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(4, 4),
			})
			stw:Play()
			stw.Completed:Connect(function()
				if spark.Parent then
					spark:Destroy()
				end
			end)
		end
	end

	headerLbl.Text = if plungeData.isNewDiscovery then "NEW DISCOVERY!" else "EXCAVATED!"
	headerLbl.TextColor3 = if plungeData.isNewDiscovery then UiKit.Colors.Gold else UiKit.Colors.Luck

	local mutPrefix = if findInst.mutationId ~= "Normal" then ("[" .. mutDef.name .. "] ") else ""
	nameLbl.Text = mutPrefix .. (if findDef then findDef.name else findInst.findId)
	nameLbl.TextColor3 = if findInst.mutationId == "Normal" then UiKit.Colors.TextOnColor else mutDef.color

	rarityPill.BackgroundColor3 = rarityDef.color
	rarityPillLbl.Text = string.format("%s  •  %s", string.upper(rarityDef.name), DrillMath.formatOneIn(baseOneIn))
	rarityStroke.Color = UiKit.Colors.Stroke
	mutStripLbl.Text = string.format("Roll Odds w/ x%.1f Luck: %s", plungeData.effectiveLuck or 1, DrillMath.formatOneIn(effOneIn))
	mutStripLbl.TextColor3 = UiKit.Colors.Luck
	if rebirthMult > 1 then
		multLbl.Text = string.format(
			"Item Multiplier: %s  (%s %s × R %s)",
			DrillMath.formatMultiplier(totalMult),
			mutDef.name,
			DrillMath.formatMultiplier(mutMult),
			DrillMath.formatMultiplier(rebirthMult)
		)
	else
		multLbl.Text = string.format("Item Multiplier: %s  (%s)", DrillMath.formatMultiplier(totalMult), mutDef.name)
	end
	multLbl.TextColor3 = if totalMult > 1 then UiKit.Colors.Gold else UiKit.Colors.TextMuted
	metricsLbl.Text = string.format(
		"$%s/s   •   Sell $%s",
		DrillMath.formatNumber(plungeData.cashPerSec),
		DrillMath.formatNumber(plungeData.sellValue)
	)

	local closed = false
	local function close(choice: string)
		if closed then
			return
		end
		closed = true
		rotConn:Disconnect()
		if previewModel then
			previewModel:Destroy()
			previewModel = nil
		end
		modal:Destroy()
		cam.CameraType = oldType
		cam.CFrame = oldCF
		onAction(choice, findInst.uid)
	end

	task.wait(0.3)

	local placeBtn = UiKit.makeButton({
		name = "PlaceBestBtn",
		size = UDim2.fromOffset(178, 44),
		position = UDim2.new(0.5, -184, 1, -110),
		text = "Auto-Place Best",
		gradient = UiKit.Gradients.Green,
		textSize = 16,
		radius = 3,
		strokeThickness = 2.8,
		parent = card,
	})
	placeBtn.Activated:Connect(function()
		close("PlaceBest")
	end)

	local sellBtn = UiKit.makeButton({
		name = "QuickSellBtn",
		size = UDim2.fromOffset(178, 44),
		position = UDim2.new(0.5, 6, 1, -110),
		text = "Quick Sell",
		gradient = UiKit.Gradients.Danger,
		textSize = 16,
		radius = 3,
		strokeThickness = 2.8,
		parent = card,
	})
	sellBtn.Activated:Connect(function()
		close("SellFind")
	end)

	local keepBtn = UiKit.makeButton({
		name = "KeepInBagBtn",
		size = UDim2.fromOffset(368, 44),
		position = UDim2.new(0.5, -184, 1, -56),
		text = "Keep in Bag",
		gradient = UiKit.Gradients.Cyan,
		textSize = 16,
		radius = 3,
		strokeThickness = 2.8,
		parent = card,
	})
	keepBtn.Activated:Connect(function()
		close("Keep")
	end)

	if autoMode then
		task.delay(1.6, function()
			close("Keep")
		end)
	end

	while not closed do
		task.wait()
	end
end

return CutawayDirector
