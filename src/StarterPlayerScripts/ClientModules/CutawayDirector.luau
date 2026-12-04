--!strict
-- Handles the right-side frameless Power Gauge minigame with camera pan,
-- cutaway Earth Column plunge camera + VFX, and frameless silhouette RNG reveal
-- with glowing golden-yellow sunburst aura.

local Players = game:GetService("Players")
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
local savedPreDrillCamType: Enum.CameraType? = nil
local savedPreDrillCamCF: CFrame? = nil

function CutawayDirector.restoreCamera()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if savedPreDrillCamType ~= nil then
		cam.CameraType = if savedPreDrillCamType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else savedPreDrillCamType
		if savedPreDrillCamCF then
			cam.CFrame = savedPreDrillCamCF
		end
	elseif cam.CameraType == Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Custom
	end
	savedPreDrillCamType = nil
	savedPreDrillCamCF = nil
end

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

function CutawayDirector.runPowerGauge(screenGui: ScreenGui, _bitId: string): number?
	local sweetY = 0.14 + math.random() * 0.72

	-- Smoothly pan camera to frame the player character on the left-center while meter sits on the right
	local cam = Workspace.CurrentCamera
	if cam then
		if savedPreDrillCamType == nil then
			savedPreDrillCamType = cam.CameraType
			savedPreDrillCamCF = cam.CFrame
		end
		local player = Players.LocalPlayer
		local char = player and player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			cam.CameraType = Enum.CameraType.Scriptable
			local pos = hrp.Position
			local panCF = CFrame.lookAt(
				pos + Vector3.new(-7.5, 5.2, -10.5),
				pos + Vector3.new(2.2, 0.8, 3.5)
			)
			TweenService:Create(cam, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = panCF }):Play()
		end
	end

	-- Invisible full-screen tap/click catcher (no dark dim overlay, no card background!)
	local clickLayer = Instance.new("TextButton")
	clickLayer.Name = "PowerGaugeOverlay"
	clickLayer.Size = UDim2.fromScale(1, 1)
	clickLayer.BackgroundTransparency = 1
	clickLayer.Text = ""
	clickLayer.AutoButtonColor = false
	clickLayer.BorderSizePixel = 0
	clickLayer.Modal = true
	clickLayer.ZIndex = 16
	clickLayer.Parent = screenGui

	-- Right-side frameless meter container (ONLY the vertical meter + "Tap to Drill!")
	local meterGroup = Instance.new("Frame")
	meterGroup.Name = "RightMeterGroup"
	meterGroup.Size = UDim2.fromOffset(170, 410)
	meterGroup.Position = UDim2.new(1, -24, 0.5, 0)
	meterGroup.AnchorPoint = Vector2.new(1, 0.5)
	meterGroup.BackgroundTransparency = 1
	meterGroup.ZIndex = 17
	meterGroup.Parent = clickLayer

	local meterScale = Instance.new("UIScale")
	meterScale.Scale = 0.88
	meterScale.Parent = meterGroup
	TweenService:Create(meterScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	-- Small X cancel button cleanly above the meter bar
	local cancelBtn = UiKit.makeButton({
		name = "CancelBtn",
		size = UDim2.fromOffset(32, 32),
		position = UDim2.new(0.5, 22, 0, 2),
		anchorPoint = Vector2.new(0.5, 0),
		text = "X",
		gradient = UiKit.Gradients.Danger,
		textSize = 18,
		radius = 4,
		strokeThickness = 2.6,
		parent = meterGroup,
	})
	cancelBtn.ZIndex = 24

	-- Vertical segmented stud meter bar (matching reference screenshot)
	local barHeight = 316
	local trackBezel = UiKit.makeFrame({
		name = "TrackBezel",
		size = UDim2.fromOffset(54, barHeight),
		position = UDim2.new(0.5, 22, 0, 42),
		anchorPoint = Vector2.new(0.5, 0),
		color = Color3.fromRGB(224, 226, 232),
		radius = 10,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 3.5,
		parent = meterGroup,
	})
	trackBezel.ClipsDescendants = true
	trackBezel.ZIndex = 18
	trackBezel:SetAttribute("SweetY", sweetY)

	-- Rising animated fill from the bottom of the bar (sits BELOW the green MAX zone & stud overlay so studs never squish!)
	local fillBar = Instance.new("Frame")
	fillBar.Name = "FillBar"
	fillBar.Size = UDim2.fromScale(1, 0)
	fillBar.Position = UDim2.fromScale(0, 1)
	fillBar.AnchorPoint = Vector2.new(0, 1)
	fillBar.BackgroundColor3 = GREEN_COLOR
	fillBar.BorderSizePixel = 0
	fillBar.ZIndex = 19
	fillBar.Parent = trackBezel

	-- Bright Green MAX sweet-spot zone ALWAYS visible on top of fillBar!
	local sweetBand = UiKit.makeFrame({
		name = "SweetSpotBand",
		size = UDim2.new(1, 0, 0.11, 0),
		position = UDim2.fromScale(0, sweetY),
		anchorPoint = Vector2.new(0, 0.5),
		color = Color3.fromRGB(58, 242, 74),
		transparency = 0.08,
		radius = 0,
		stroke = false,
		parent = trackBezel,
	})
	sweetBand.ZIndex = 20

	-- Crisp top & bottom boundary lines framing the Green MAX zone
	local sweetTopLine = Instance.new("Frame")
	sweetTopLine.Size = UDim2.new(1, 0, 0, 2)
	sweetTopLine.Position = UDim2.fromScale(0, 0)
	sweetTopLine.BackgroundColor3 = Color3.fromRGB(16, 98, 24)
	sweetTopLine.BorderSizePixel = 0
	sweetTopLine.ZIndex = 21
	sweetTopLine.Parent = sweetBand

	local sweetBotLine = Instance.new("Frame")
	sweetBotLine.Size = UDim2.new(1, 0, 0, 2)
	sweetBotLine.Position = UDim2.new(0, 0, 1, 0)
	sweetBotLine.AnchorPoint = Vector2.new(0, 1)
	sweetBotLine.BackgroundColor3 = Color3.fromRGB(16, 98, 24)
	sweetBotLine.BorderSizePixel = 0
	sweetBotLine.ZIndex = 21
	sweetBotLine.Parent = sweetBand

	-- Single crisp static stud pattern overlaid across the whole bar (never squishes!)
	UiKit.addStudPattern(trackBezel, 3, 14, 21)

	-- 4 crisp horizontal black divider lines creating 5 classic segments
	for seg = 1, 4 do
		local div = Instance.new("Frame")
		div.Name = "Segment_" .. seg
		div.Size = UDim2.new(1, 0, 0, 3)
		div.Position = UDim2.fromScale(0, seg / 5)
		div.AnchorPoint = Vector2.new(0, 0.5)
		div.BackgroundColor3 = UiKit.Colors.Stroke
		div.BorderSizePixel = 0
		div.ZIndex = 22
		div.Parent = trackBezel
	end

	-- White horizontal needle indicator spanning across the bar
	local needleHolder = Instance.new("Frame")
	needleHolder.Name = "NeedleHolder"
	needleHolder.Size = UDim2.fromOffset(54, barHeight)
	needleHolder.Position = UDim2.new(0.5, 22, 0, 42)
	needleHolder.AnchorPoint = Vector2.new(0.5, 0)
	needleHolder.BackgroundTransparency = 1
	needleHolder.ZIndex = 23
	needleHolder.Parent = meterGroup

	local marker = UiKit.makeFrame({
		name = "Needle",
		size = UDim2.new(1, 16, 0, 11),
		position = UDim2.new(0.5, 0, 1, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.new(1, 1, 1),
		radius = 3,
		strokeThickness = 2.8,
		parent = needleHolder,
	})
	marker.ZIndex = 24

	-- Dynamic MAX! pointer tag on the LEFT side of the right-edge meter (spaced cleanly clear of needle)
	local maxPill = UiKit.makePill({
		name = "MaxZoneLabel",
		height = 26,
		position = UDim2.new(0.5, -22, 0, 42 + sweetY * barHeight),
		anchorPoint = Vector2.new(1, 0.5),
		text = "MAX! ►",
		color = UiKit.Colors.CashDark,
		textColor = UiKit.Colors.TextOnColor,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 2.4,
		textSize = 13,
		textStroke = true,
		radius = 3,
		paddingX = 8,
		parent = meterGroup,
	})
	maxPill.ZIndex = 25

	-- Bold outlined "Tap to Drill!" label directly below the bar
	local tapPrompt = UiKit.makeLabel({
		name = "TapPromptLabel",
		size = UDim2.new(1, 20, 0, 34),
		position = UDim2.new(0.5, 22, 0, 42 + barHeight + 10),
		anchorPoint = Vector2.new(0.5, 0),
		text = "Tap to Drill!",
		color = UiKit.Colors.TextOnColor,
		font = Enum.Font.GothamBlack,
		textSize = 22,
		textStroke = true,
		textStrokeThickness = 3,
		parent = meterGroup,
	})
	tapPrompt.ZIndex = 22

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
		fillBar.Size = UDim2.fromScale(1, phase)
		local dist = math.abs(needleY - sweetY)
		fillBar.BackgroundColor3 = sampleGaugeColor(dist)
		currentScore = if dist <= 0.055 then 1.0 else math.clamp(1 - ((dist - 0.055) / 0.52), 0, 1)
	end)

	clickLayer.Activated:Connect(function()
		finish(currentScore)
	end)

	cancelBtn.Activated:Connect(function()
		finish(nil)
	end)

	connInput = UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if gp then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space then
			finish(currentScore)
		elseif input.KeyCode == Enum.KeyCode.Escape then
			finish(nil)
		end
	end)

	while not resolved do
		task.wait()
	end

	clickLayer:Destroy()
	if resultScore == nil then
		CutawayDirector.restoreCamera()
	end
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
		CutawayDirector.restoreCamera()
		return
	end

	local topPart = column:FindFirstChild("Stratum_Topsoil") :: BasePart?
	if not topPart then
		CutawayDirector.restoreCamera()
		return
	end
	local colX = if type(launchX) == "number" then math.clamp(launchX, -185, 185) else ((plotIndex - 3.5) * 30)
	local frontZ = topPart.Position.Z + topPart.Size.Z * 0.5 + 2.4

	local cam = Workspace.CurrentCamera
	if savedPreDrillCamType == nil then
		savedPreDrillCamType = cam.CameraType
		savedPreDrillCamCF = cam.CFrame
	end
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

	-- Floating HUD banner during plunge
	local banner = UiKit.makeFrame({
		name = "PlungeBanner",
		size = UDim2.fromOffset(400, 96),
		position = UDim2.new(0.5, 0, 0, 20),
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

	-- =========================================================================
	-- FRAMELESS SILHOUETTE RNG REVEAL + GLOWING YELLOW SUNBURST BACKGROUND
	-- (No card background, no viewport box!)
	-- =========================================================================
	local findInst = plungeData.find
	local findDef = GameConfig.FindsById[findInst.findId]
	local mutDef = GameConfig.MUTATIONS[findInst.mutationId] or GameConfig.MUTATIONS.Normal
	local rarityDef = if findDef then (GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common) else GameConfig.RARITIES.Common
	local baseOneIn = plungeData.oneIn or DrillMath.computeBaseOneIn(findInst.findId, findInst.mutationId)
	local effOneIn = plungeData.effectiveOneIn or baseOneIn

	local modal = Instance.new("TextButton")
	modal.Name = "RevealModal"
	modal.Size = UDim2.fromScale(1, 1)
	modal.BackgroundTransparency = 1
	modal.Text = ""
	modal.AutoButtonColor = false
	modal.BorderSizePixel = 0
	modal.Active = true
	modal.Modal = true
	modal.ZIndex = 16
	modal.Parent = screenGui

	-- Centered transparent vertical stack (auto-scales to viewport height so elements NEVER overlap!)
	local stage = Instance.new("Frame")
	stage.Name = "RevealStage"
	stage.Size = UDim2.fromOffset(520, 500)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.BackgroundTransparency = 1
	stage.BorderSizePixel = 0
	stage.ZIndex = 17
	stage.Parent = modal

	local stageFitScale = Instance.new("UIScale")
	stageFitScale.Scale = math.clamp((screenGui.AbsoluteSize.Y - 24) / 520, 0.62, 1.0)
	stageFitScale.Parent = stage

	local stageLayout = Instance.new("UIListLayout")
	stageLayout.FillDirection = Enum.FillDirection.Vertical
	stageLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stageLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	stageLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stageLayout.Padding = UDim.new(0, 6)
	stageLayout.Parent = stage

	-- 1. Floating top banner text (hidden during silhouette-only roll)
	local headerLbl = UiKit.makeLabel({
		name = "HeaderLabel",
		size = UDim2.fromOffset(480, 36),
		text = "",
		color = UiKit.Colors.Gold,
		font = Enum.Font.GothamBlack,
		textSize = 30,
		textStroke = true,
		textStrokeThickness = 3.2,
		parent = stage,
	})
	headerLbl.LayoutOrder = 1
	headerLbl.Visible = false
	headerLbl.ZIndex = 24

	-- 2. Center artifact slot holding the glowing yellow sunburst + transparent 3D viewport
	local artSlot = Instance.new("Frame")
	artSlot.Name = "ArtifactSlot"
	artSlot.Size = UDim2.fromOffset(300, 260)
	artSlot.BackgroundTransparency = 1
	artSlot.BorderSizePixel = 0
	artSlot.ClipsDescendants = false
	artSlot.LayoutOrder = 2
	artSlot.ZIndex = 18
	artSlot.Parent = stage

	-- Glowing Golden-Yellow Sunburst & Concentric Halo Aura behind the artifact
	local glowAnchor = Instance.new("Frame")
	glowAnchor.Name = "YellowGlowAura"
	glowAnchor.Size = UDim2.fromOffset(360, 360)
	glowAnchor.Position = UDim2.fromScale(0.5, 0.5)
	glowAnchor.AnchorPoint = Vector2.new(0.5, 0.5)
	glowAnchor.BackgroundTransparency = 1
	glowAnchor.ZIndex = 17
	glowAnchor.Parent = artSlot

	local glowPulseScale = Instance.new("UIScale")
	glowPulseScale.Scale = 1
	glowPulseScale.Parent = glowAnchor

	local haloOuter = UiKit.makeFrame({
		name = "HaloOuter",
		size = UDim2.fromOffset(350, 350),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.fromRGB(255, 212, 32),
		transparency = 0.80,
		radius = 175,
		stroke = false,
		parent = glowAnchor,
	})
	haloOuter.ZIndex = 17

	local haloMid = UiKit.makeFrame({
		name = "HaloMid",
		size = UDim2.fromOffset(260, 260),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.fromRGB(255, 232, 68),
		transparency = 0.58,
		radius = 130,
		stroke = false,
		parent = glowAnchor,
	})
	haloMid.ZIndex = 18

	local haloCore = UiKit.makeFrame({
		name = "HaloCore",
		size = UDim2.fromOffset(175, 175),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.fromRGB(255, 248, 148),
		transparency = 0.28,
		radius = 88,
		stroke = false,
		parent = glowAnchor,
	})
	haloCore.ZIndex = 19

	local raysHolder = Instance.new("Frame")
	raysHolder.Name = "SunburstRays"
	raysHolder.Size = UDim2.fromScale(1, 1)
	raysHolder.Position = UDim2.fromScale(0.5, 0.5)
	raysHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	raysHolder.BackgroundTransparency = 1
	raysHolder.ZIndex = 18
	raysHolder.Parent = glowAnchor

	local RAY_COUNT = 12
	for r = 1, RAY_COUNT do
		local ray = Instance.new("Frame")
		ray.Name = "Ray_" .. r
		ray.Size = UDim2.fromOffset(22, 330)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Rotation = (r - 1) * (180 / RAY_COUNT)
		ray.BackgroundColor3 = Color3.fromRGB(255, 236, 86)
		ray.BackgroundTransparency = 0.52
		ray.BorderSizePixel = 0
		ray.ZIndex = 18
		ray.Parent = raysHolder

		local rayGrad = Instance.new("UIGradient")
		rayGrad.Rotation = 90
		rayGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.45),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(0.75, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		rayGrad.Parent = ray
	end

	-- Completely transparent 3D ViewportFrame (NO box background, NO border!)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "ArtifactViewport"
	vp.Size = UDim2.fromOffset(270, 250)
	vp.Position = UDim2.fromScale(0.5, 0.5)
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.BackgroundTransparency = 1
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(205, 208, 215)
	vp.LightColor = Color3.fromRGB(255, 252, 244)
	-- Pure black silhouette during RNG rolling!
	vp.ImageColor3 = Color3.new(0, 0, 0)
	vp.ZIndex = 22
	vp.Parent = artSlot

	local vpScale = Instance.new("UIScale")
	vpScale.Scale = 1
	vpScale.Parent = vp

	local vpCam = Instance.new("Camera")
	vpCam.FieldOfView = 45
	vpCam.CFrame = CFrame.lookAt(Vector3.new(0, 1.45, -2.95), Vector3.new(0, 0.95, 0))
	vpCam.Parent = vp
	vp.CurrentCamera = vpCam

	local previewModel: Model? = nil
	local previewBasePivot = CFrame.new()
	local previewSpinAngle = 0
	local function setPreviewModel(fId: string, mId: string)
		if (ModelFactory :: any).frameModelInViewport then
			local m, _, basePivot = (ModelFactory :: any).frameModelInViewport(vp, fId, mId, previewSpinAngle)
			previewBasePivot = basePivot
			previewModel = m
		else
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
	end

	local glowElapsed = 0
	local rotConn = RunService.RenderStepped:Connect(function(dt: number)
		glowElapsed += dt
		raysHolder.Rotation = (raysHolder.Rotation + dt * 28) % 360
		glowPulseScale.Scale = 1 + math.sin(glowElapsed * 4.5) * 0.045
		if previewModel and previewModel.Parent then
			previewSpinAngle += dt * 1.9
			previewModel:PivotTo(CFrame.Angles(0, previewSpinAngle, 0) * previewBasePivot)
			if (ModelFactory :: any).animateTierAccents then
				(ModelFactory :: any).animateTierAccents(previewModel, glowElapsed)
			end
		end
	end)

	-- 3. Floating Artifact Name
	local nameLbl = UiKit.makeLabel({
		name = "FindNameLabel",
		size = UDim2.fromOffset(480, 34),
		text = "",
		color = UiKit.Colors.TextOnColor,
		font = Enum.Font.GothamBlack,
		textSize = 28,
		textStroke = true,
		textStrokeThickness = 3,
		parent = stage,
	})
	nameLbl.LayoutOrder = 3
	nameLbl.Visible = false
	nameLbl.ZIndex = 24

	-- 4. Floating Rarity Pill
	local rarityPill = UiKit.makeFrame({
		name = "RarityPill",
		size = UDim2.fromOffset(340, 32),
		color = UiKit.Colors.Accent,
		radius = 3,
		stroke = false,
		gloss = true,
		parent = stage,
	})
	rarityPill.LayoutOrder = 4
	rarityPill.Visible = false
	rarityPill.ZIndex = 24
	local rarityStroke = UiKit.addStroke(rarityPill, 2.8, UiKit.Colors.Stroke)
	local rarityPillLbl = UiKit.makeLabel({
		size = UDim2.new(1, -12, 1, 0),
		position = UDim2.fromOffset(6, 0),
		text = "",
		color = UiKit.Colors.TextOnColor,
		font = Enum.Font.GothamBlack,
		textSize = 14,
		textStroke = true,
		textStrokeThickness = 2.2,
		parent = rarityPill,
	})
	rarityPillLbl.ZIndex = 25

	local rebirthMult = plungeData.rebirthMult or 1
	local mutMult = plungeData.mutationMult or mutDef.cashMult
	local totalMult = plungeData.totalMult or (mutMult * rebirthMult)

	-- 5. Floating Metrics Line (cleanly ABOVE the buttons, zero overlap!)
	local metricsLbl = UiKit.makeLabel({
		name = "MetricsLabel",
		size = UDim2.fromOffset(480, 26),
		text = "",
		color = UiKit.Colors.Cash,
		font = Enum.Font.GothamBlack,
		textSize = 18,
		textStroke = true,
		textStrokeThickness = 2.4,
		parent = stage,
	})
	metricsLbl.LayoutOrder = 5
	metricsLbl.Visible = false
	metricsLbl.ZIndex = 24

	-- Stage A: Build RNG Roulette sequence (pure black silhouette over glowing yellow aura!)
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

		setPreviewModel(tDef.id, tMut.id)
		-- Pure black silhouette during RNG rolling ticks
		vp.ImageColor3 = Color3.new(0, 0, 0)

		if i < totalTicks then
			vpScale.Scale = 1.12
			TweenService:Create(vpScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
			local progress = (i - 1) / math.max(1, totalTicks - 2)
			local delaySec = if autoMode
				then (0.05 + 0.09 * (progress ^ 2))
				else (0.045 + 0.315 * (progress ^ 3))
			task.wait(delaySec)
		end
	end

	-- Stage B: Impact Climax & Silhouette -> Full-Color Reveal over Glowing Yellow Sunburst!
	local impactFlash = UiKit.makeFrame({
		name = "ImpactFlash",
		size = UDim2.fromScale(1, 1),
		color = Color3.fromRGB(255, 240, 110),
		transparency = 0.22,
		stroke = false,
		parent = modal,
	})
	impactFlash.ZIndex = 30
	local flashTween = TweenService:Create(impactFlash, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	flashTween:Play()
	flashTween.Completed:Connect(function()
		if impactFlash.Parent then
			impactFlash:Destroy()
		end
	end)

	-- Reveal silhouette into full color + punchy pop
	TweenService:Create(vp, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageColor3 = Color3.new(1, 1, 1) }):Play()
	vpScale.Scale = 1.32
	TweenService:Create(vpScale, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

	-- Golden-yellow radial burst sparkles behind the unveiled artifact (parented to artSlot so UIListLayout ignores them!)
	for s = 1, 16 do
		local angle = (s / 16) * math.pi * 2
		local spark = UiKit.makeFrame({
			name = "RevealSpark",
			size = UDim2.fromOffset(12, 12),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = if s % 2 == 0 then Color3.fromRGB(255, 242, 92) else Color3.fromRGB(255, 204, 28),
			radius = 6,
			stroke = false,
			parent = artSlot,
		})
		spark.ZIndex = 23
		local dist = 145 + (s % 3) * 35
		local targetPos = UDim2.new(0.5, math.cos(angle) * dist, 0.5, math.sin(angle) * dist)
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

	headerLbl.Visible = true
	headerLbl.Text = if plungeData.isNewDiscovery then "NEW DISCOVERY!" else "EXCAVATED!"
	headerLbl.TextColor3 = if plungeData.isNewDiscovery then UiKit.Colors.Gold else UiKit.Colors.Luck

	local mutPrefix = if findInst.mutationId ~= "Normal" then ("[" .. mutDef.name .. "] ") else ""
	nameLbl.Visible = true
	nameLbl.Text = mutPrefix .. (if findDef then findDef.name else findInst.findId)
	nameLbl.TextColor3 = if findInst.mutationId == "Normal" then UiKit.Colors.TextOnColor else mutDef.color

	rarityPill.Visible = true
	rarityPill.BackgroundColor3 = rarityDef.color
	rarityPillLbl.Text = string.format("%s  •  %s  (Luck %s)", string.upper(rarityDef.name), DrillMath.formatOneIn(baseOneIn), DrillMath.formatOneIn(effOneIn))
	rarityStroke.Color = UiKit.Colors.Stroke

	metricsLbl.Visible = true
	metricsLbl.Text = string.format(
		"$%s/s   •   Sell $%s   •   %s",
		DrillMath.formatNumber(plungeData.cashPerSec),
		DrillMath.formatNumber(plungeData.sellValue),
		DrillMath.formatMultiplier(totalMult)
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
		CutawayDirector.restoreCamera()
		onAction(choice, findInst.uid)
	end

	task.wait(0.3)

	-- 6. Floating action buttons inside the vertical stack (guaranteed zero overlap with metrics!)
	local btnRow = Instance.new("Frame")
	btnRow.Name = "ActionButtons"
	btnRow.Size = UDim2.fromOffset(490, 52)
	btnRow.BackgroundTransparency = 1
	btnRow.LayoutOrder = 6
	btnRow.ZIndex = 26
	btnRow.Parent = stage

	local btnLayout = Instance.new("UIListLayout")
	btnLayout.FillDirection = Enum.FillDirection.Horizontal
	btnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	btnLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	btnLayout.SortOrder = Enum.SortOrder.LayoutOrder
	btnLayout.Padding = UDim.new(0, 10)
	btnLayout.Parent = btnRow

	local placeBtn = UiKit.makeButton({
		name = "PlaceBestBtn",
		size = UDim2.fromOffset(172, 46),
		text = "Auto-Place Best",
		gradient = UiKit.Gradients.Green,
		textSize = 16,
		radius = 3,
		strokeThickness = 3,
		parent = btnRow,
	})
	placeBtn.LayoutOrder = 1
	placeBtn.Activated:Connect(function()
		close("PlaceBest")
	end)

	local sellBtn = UiKit.makeButton({
		name = "QuickSellBtn",
		size = UDim2.fromOffset(142, 46),
		text = "Quick Sell",
		gradient = UiKit.Gradients.Danger,
		textSize = 16,
		radius = 3,
		strokeThickness = 3,
		parent = btnRow,
	})
	sellBtn.LayoutOrder = 2
	sellBtn.Activated:Connect(function()
		close("SellFind")
	end)

	local keepBtn = UiKit.makeButton({
		name = "KeepInBagBtn",
		size = UDim2.fromOffset(152, 46),
		text = "Keep in Bag",
		gradient = UiKit.Gradients.Cyan,
		textSize = 16,
		radius = 3,
		strokeThickness = 3,
		parent = btnRow,
	})
	keepBtn.LayoutOrder = 3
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
