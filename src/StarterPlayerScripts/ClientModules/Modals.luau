--!strict
-- Stud-Simulator modals mimicking the Shop banner cards, Index rarity filter sidebar,
-- and cohesive dark-charcoal + thick black outline styling across all Drop a Drill menus.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local SeasonConfig = require(ReplicatedStorage.Shared.SeasonConfig)
local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)
local UiKit = require(script.Parent.UiKit)

local Modals = {}

local FUSION_SFX_CHARGE = "rbxassetid://139131445232833"
local FUSION_SFX_HUM = "rbxassetid://9114319095"
local FUSION_SFX_PULSE = "rbxassetid://9126073001"
local FUSION_SFX_SURGE = "rbxassetid://133068399068479"
local FUSION_SFX_REVEAL_BIG = "rbxassetid://77246536805921"
local FUSION_SFX_RARE = "rbxassetid://80777027985562"
local FUSION_SFX_CHIME = "rbxassetid://85343009717356"
local FUSION_SFX_JACKPOT = "rbxassetid://126452360116772"
local FUSION_SFX_FANFARE = "rbxassetid://124020670395643"
local FUSION_SFX_MUTATION = "rbxassetid://135385970610304"
local FUSION_SFX_BLING = "rbxassetid://4612374036"
local FUSION_SFX_SHATTER = "rbxassetid://139826391278483"
local FUSION_SFX_CRACK = "rbxassetid://9125930310"
local FUSION_SFX_POWER_DOWN = "rbxassetid://129195133833772"
local FUSION_SFX_ELEC_FAIL = "rbxassetid://135847326073354"

export type Actions = {
	buyBit: (bitId: string, qty: number) -> (),
	selectBit: (bitId: string) -> (),
	buyRig: () -> (),
	equipRig: (tier: number) -> (),
	museum: (payload: { [string]: any }) -> (),
	fuse: ((findUids: { string }) -> { [string]: any }?)?,
	meta: (payload: { [string]: any }) -> (),
	teleportPlot: () -> (),
	onModalVisibilityChanged: ((isOpen: boolean) -> ())?,
}

type TabConfig = {
	gradient: UiKit.GradientPreset,
	icon: (holder: Frame) -> (),
	windowTransparency: number,
}

local TAB_CONFIGS: { [string]: TabConfig } = {
	BitShop = {
		gradient = UiKit.Gradients.Green,
		icon = UiKit.Icons.buildDrillBit,
		windowTransparency = 0.08,
	},
	Museum = {
		gradient = UiKit.Gradients.Red,
		icon = UiKit.Icons.buildMuseum,
		windowTransparency = 0.08,
	},
	Quarry = {
		gradient = UiKit.Gradients.Cyan,
		icon = UiKit.Icons.buildUpgrades,
		windowTransparency = 0.08,
	},
	Index = {
		gradient = UiKit.Gradients.Green,
		icon = UiKit.Icons.buildIndex,
		windowTransparency = 0.08,
	},
	Rebirth = {
		gradient = UiKit.Gradients.Cyan,
		icon = UiKit.Icons.buildRebirth,
		windowTransparency = 0.08,
	},
	Store = {
		gradient = UiKit.Gradients.Magenta,
		icon = UiKit.Icons.buildShop,
		windowTransparency = 0.06,
	},
	Rewards = {
		gradient = UiKit.Gradients.Gold,
		icon = UiKit.Icons.buildVip,
		windowTransparency = 0.08,
	},
	Fusion = {
		gradient = UiKit.Gradients.Purple,
		icon = UiKit.Icons.buildFusion,
		windowTransparency = 0.08,
	},
	Admin = {
		gradient = UiKit.Gradients.Danger,
		icon = UiKit.Icons.buildVip,
		windowTransparency = 0.08,
	},
}

local RARITY_SIDEBAR_ORDER: { { id: string, label: string, gradient: UiKit.GradientPreset } } = {
	{ id = "Common", label = "Common", gradient = UiKit.Gradients.White },
	{ id = "Uncommon", label = "Uncommon", gradient = UiKit.Gradients.Green },
	{ id = "Rare", label = "Rare", gradient = UiKit.Gradients.Blue },
	{ id = "Epic", label = "Epic", gradient = UiKit.Gradients.Purple },
	{ id = "Legendary", label = "Legendary", gradient = UiKit.Gradients.Orange },
	{ id = "Mythic", label = "Mythic", gradient = UiKit.Gradients.Mythic },
	{ id = "Secret", label = "Secret", gradient = UiKit.Gradients.Secret },
}

type ExaggeratedTierStyle = {
	top: Color3,
	mid: Color3,
	bottom: Color3,
	glow: Color3,
	stroke: Color3,
}

local EXAGGERATED_TIER_STYLES: { [string]: ExaggeratedTierStyle } = {
	Common = {
		top = Color3.fromRGB(255, 255, 255),
		mid = Color3.fromRGB(224, 232, 248),
		bottom = Color3.fromRGB(164, 178, 204),
		glow = Color3.fromRGB(255, 255, 255),
		stroke = Color3.fromRGB(255, 255, 255),
	},
	Uncommon = {
		top = Color3.fromRGB(118, 255, 108),
		mid = Color3.fromRGB(36, 214, 78),
		bottom = Color3.fromRGB(10, 122, 42),
		glow = Color3.fromRGB(184, 255, 172),
		stroke = Color3.fromRGB(108, 255, 134),
	},
	Rare = {
		top = Color3.fromRGB(102, 224, 255),
		mid = Color3.fromRGB(30, 148, 255),
		bottom = Color3.fromRGB(14, 62, 196),
		glow = Color3.fromRGB(174, 240, 255),
		stroke = Color3.fromRGB(96, 208, 255),
	},
	Epic = {
		top = Color3.fromRGB(232, 122, 255),
		mid = Color3.fromRGB(168, 46, 255),
		bottom = Color3.fromRGB(84, 14, 178),
		glow = Color3.fromRGB(246, 188, 255),
		stroke = Color3.fromRGB(224, 124, 255),
	},
	Legendary = {
		top = Color3.fromRGB(255, 248, 96),
		mid = Color3.fromRGB(255, 176, 18),
		bottom = Color3.fromRGB(204, 82, 4),
		glow = Color3.fromRGB(255, 254, 184),
		stroke = Color3.fromRGB(255, 228, 76),
	},
	Mythic = {
		top = Color3.fromRGB(255, 120, 168),
		mid = Color3.fromRGB(252, 28, 92),
		bottom = Color3.fromRGB(148, 8, 46),
		glow = Color3.fromRGB(255, 192, 216),
		stroke = Color3.fromRGB(255, 108, 154),
	},
	Secret = {
		top = Color3.fromRGB(112, 255, 246),
		mid = Color3.fromRGB(12, 212, 204),
		bottom = Color3.fromRGB(8, 72, 98),
		glow = Color3.fromRGB(190, 255, 250),
		stroke = Color3.fromRGB(96, 255, 244),
	},
}

local function getExaggeratedTierStyle(rarityId: string?, fallbackColor: Color3?): ExaggeratedTierStyle
	if rarityId and EXAGGERATED_TIER_STYLES[rarityId] then
		return EXAGGERATED_TIER_STYLES[rarityId]
	end
	local c = fallbackColor or Color3.fromRGB(224, 232, 248)
	return {
		top = c:Lerp(Color3.new(1, 1, 1), 0.42),
		mid = c,
		bottom = c:Lerp(Color3.fromRGB(12, 16, 28), 0.44),
		glow = c:Lerp(Color3.new(1, 1, 1), 0.62),
		stroke = c:Lerp(Color3.new(1, 1, 1), 0.25),
	}
end

local function applyExaggeratedTierBg(
	frame: GuiObject,
	rarityId: string?,
	fallbackColor: Color3?,
	baseZ: number?,
	customColorOverride: Color3?
): ExaggeratedTierStyle
	local style = if customColorOverride
		then {
			top = customColorOverride:Lerp(Color3.new(1, 1, 1), 0.45),
			mid = customColorOverride,
			bottom = customColorOverride:Lerp(Color3.fromRGB(12, 16, 28), 0.46),
			glow = customColorOverride:Lerp(Color3.new(1, 1, 1), 0.65),
			stroke = customColorOverride:Lerp(Color3.new(1, 1, 1), 0.25),
		}
		else getExaggeratedTierStyle(rarityId, fallbackColor)

	for _, tag in ipairs({ "TierBgGradient", "TierBgGlow", "TierBgGloss" }) do
		local old = frame:FindFirstChild(tag)
		if old then
			old:Destroy()
		end
	end

	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = 0

	local grad = Instance.new("UIGradient")
	grad.Name = "TierBgGradient"
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, style.top),
		ColorSequenceKeypoint.new(0.52, style.mid),
		ColorSequenceKeypoint.new(1, style.bottom),
	})
	grad.Parent = frame

	local z = baseZ or frame.ZIndex

	local glow = Instance.new("Frame")
	glow.Name = "TierBgGlow"
	glow.Size = UDim2.fromScale(0.76, 0.76)
	glow.Position = UDim2.fromScale(0.5, 0.45)
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.BackgroundColor3 = style.glow
	glow.BackgroundTransparency = 0.62
	glow.BorderSizePixel = 0
	glow.ZIndex = z
	glow.Parent = frame
	local glowAspect = Instance.new("UIAspectRatioConstraint")
	glowAspect.AspectRatio = 1
	glowAspect.AspectType = Enum.AspectType.FitWithinMaxSize
	glowAspect.Parent = glow
	local glowCorner = Instance.new("UICorner")
	glowCorner.CornerRadius = UDim.new(1, 0)
	glowCorner.Parent = glow

	local gloss = Instance.new("Frame")
	gloss.Name = "TierBgGloss"
	gloss.Size = UDim2.new(1, 0, 0.42, 0)
	gloss.Position = UDim2.fromScale(0, 0)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.80
	gloss.BorderSizePixel = 0
	gloss.ZIndex = z + 1
	gloss.Parent = frame
	local glossGrad = Instance.new("UIGradient")
	glossGrad.Rotation = 90
	glossGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	glossGrad.Parent = gloss

	return style
end

local function clearChildren(parent: Instance)
	for _, c in ipairs(parent:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIGridLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function formatTimer(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local m = math.floor(s / 60)
	local rem = s % 60
	return string.format("%02d:%02d", m, rem)
end

local function makeSectionHeader(parent: Instance, text: string, color: Color3?)
	return UiKit.makeLabel({
		size = UDim2.new(1, -8, 0, 24),
		text = text,
		color = color or UiKit.Colors.TextOnColor,
		fontFace = UiKit.Fonts.Heavy,
		textSize = 15,
		alignX = Enum.TextXAlignment.Left,
		textStroke = true,
		textStrokeThickness = 2,
		parent = parent,
	})
end

function Modals.showOfflineWelcome(screenGui: ScreenGui, earned: number, seconds: number, onGoVault: () -> ())
	local existing = screenGui:FindFirstChild("OfflineModal")
	if existing then
		existing:Destroy()
	end

	local overlay = Instance.new("TextButton")
	overlay.Name = "OfflineModal"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.new(0, 0, 0)
	overlay.BackgroundTransparency = 0.55
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.BorderSizePixel = 0
	overlay.Active = true
	overlay.Modal = true
	overlay.ZIndex = 16
	overlay.Parent = screenGui

	local card = UiKit.makeFrame({
		name = "OfflineCard",
		size = UDim2.fromOffset(420, 280),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = UiKit.Colors.PanelBg,
		radius = 3,
		strokeThickness = 3.5,
		parent = overlay,
	})
	card.ClipsDescendants = true
	card.Active = true

	local cardScale = Instance.new("UIScale")
	cardScale.Parent = card
	local targetOfflineScale = 1
	UiKit.bindResponsive(card, function(vp: Vector2)
		local s = UiKit.fitScale(420, 280, 0.90, 0.82, 0.54, 1.08, vp)
		targetOfflineScale = s
		cardScale.Scale = s
	end)
	cardScale.Scale = targetOfflineScale * 0.88
	TweenService:Create(cardScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetOfflineScale }):Play()

	local banner = UiKit.makeFrame({
		name = "Header",
		size = UDim2.new(1, 0, 0, 56),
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
		parent = banner,
	})
	UiKit.makeLabel({
		size = UDim2.new(1, -24, 1, 0),
		position = UDim2.fromOffset(12, 0),
		text = "WELCOME BACK!",
		color = UiKit.Colors.TextOnColor,
		textSize = 26,
		textStroke = true,
		textStrokeThickness = 2.8,
		parent = banner,
	})

	local hrs = math.floor(seconds / 3600)
	local mins = math.floor((seconds % 3600) / 60)
	local offlinePct = math.floor(((GameConfig.VAULT and GameConfig.VAULT.offlineRateMult) or 0.25) * 100 + 0.5)
	UiKit.makeLabel({
		size = UDim2.new(1, -32, 0, 44),
		position = UDim2.fromOffset(16, 68),
		text = string.format("Your Museum earned passive cash while away (%dh %dm at %d%% rate):", hrs, mins, offlinePct),
		color = UiKit.Colors.TextOnColor,
		fontFace = UiKit.Fonts.ExtraBold,
		textSize = 14,
		textStroke = true,
		textStrokeThickness = 1.6,
		parent = card,
	})

	local earnBox = Instance.new("Frame")
	earnBox.Name = "EarnAmount"
	earnBox.Size = UDim2.fromOffset(340, 58)
	earnBox.Position = UDim2.new(0.5, 0, 0, 122)
	earnBox.AnchorPoint = Vector2.new(0.5, 0)
	earnBox.BackgroundTransparency = 1
	earnBox.BorderSizePixel = 0
	earnBox.Parent = card
	UiKit.makeLabel({
		size = UDim2.fromScale(1, 1),
		text = "+$" .. DrillMath.formatNumber(earned) .. " in Vault!",
		color = UiKit.Colors.Cash,
		textSize = 30,
		textStroke = true,
		textStrokeThickness = 2.8,
		parent = earnBox,
	})

	local btn = UiKit.makeButton({
		size = UDim2.fromOffset(240, 48),
		position = UDim2.new(0.5, 0, 1, -20),
		anchorPoint = Vector2.new(0.5, 1),
		text = "COLLECT AT VAULT",
		gradient = UiKit.Gradients.Green,
		textSize = 18,
		radius = 3,
		strokeThickness = 3,
		parent = card,
	})
	btn.Activated:Connect(function()
		overlay:Destroy()
		onGoVault()
	end)
end

function Modals.createController(screenGui: ScreenGui, actions: Actions)
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "ModalBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.52
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BorderSizePixel = 0
	backdrop.Active = true
	backdrop.Modal = true
	backdrop.Visible = false
	backdrop.ZIndex = 12
	backdrop.Parent = screenGui

	-- Outer shell holds ModalWindow + optional right-side RaritySidebar for Index
	-- Fixed reference design size scaled uniformly by shellScale for consistent proportions on phones, tablets & laptops
	local shell = Instance.new("Frame")
	shell.Name = "ModalShell"
	shell.Size = UDim2.fromOffset(540, 495)
	shell.Position = UDim2.new(0.5, 0, 0.5, 0)
	shell.AnchorPoint = Vector2.new(0.5, 0.5)
	shell.BackgroundTransparency = 1
	shell.BorderSizePixel = 0
	shell.ClipsDescendants = false
	shell.ZIndex = 13
	shell.Parent = backdrop

	local shellScale = Instance.new("UIScale")
	shellScale.Scale = 1
	shellScale.Parent = shell
	local targetModalScale = 1

	local window = UiKit.makeFrame({
		name = "ModalWindow",
		size = UDim2.fromScale(1, 1),
		color = UiKit.Colors.PanelBg,
		transparency = 0.08,
		radius = 2,
		strokeThickness = 3.2,
		parent = shell,
	})
	window.ClipsDescendants = true
	window.Active = true
	window.ZIndex = 6

	-- Header bar (vivid top-to-bottom gradient + left cartoon icon + bold white outlined title + red X)
	local header = UiKit.makeFrame({
		name = "Header",
		size = UDim2.new(1, 0, 0, 58),
		gradient = UiKit.Gradients.Magenta,
		stroke = false,
		parent = window,
	})
	header.ZIndex = 7

	UiKit.makeFrame({
		name = "HeaderDivider",
		size = UDim2.new(1, 0, 0, 3),
		position = UDim2.new(0, 0, 1, 0),
		anchorPoint = Vector2.new(0, 1),
		color = UiKit.Colors.Stroke,
		stroke = false,
		parent = header,
	}).ZIndex = 9

	local headerIconHolder = Instance.new("Frame")
	headerIconHolder.Name = "HeaderIcon"
	headerIconHolder.Size = UDim2.fromOffset(44, 44)
	headerIconHolder.Position = UDim2.new(0, 12, 0.5, -1)
	headerIconHolder.AnchorPoint = Vector2.new(0, 0.5)
	headerIconHolder.BackgroundTransparency = 1
	headerIconHolder.ZIndex = 8
	headerIconHolder.Parent = header

	local titleLbl = UiKit.makeLabel({
		name = "Title",
		size = UDim2.new(1, -210, 1, -4),
		position = UDim2.fromOffset(62, 0),
		text = "Shop",
		color = UiKit.Colors.TextOnColor,
		fontFace = UiKit.Fonts.Heavy,
		textSize = 26,
		alignX = Enum.TextXAlignment.Left,
		textStroke = true,
		textStrokeThickness = 2.8,
		truncate = true,
		parent = header,
	})
	titleLbl.ZIndex = 8

	local subtitlePill, subtitleLbl = UiKit.makePill({
		name = "SubtitlePill",
		height = 30,
		position = UDim2.new(1, -66, 0.5, -1),
		anchorPoint = Vector2.new(1, 0.5),
		text = "",
		color = Color3.fromRGB(48, 48, 54),
		textColor = UiKit.Colors.TextOnColor,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 2.4,
		textSize = 13,
		textStroke = true,
		radius = 3,
		paddingX = 10,
		parent = header,
	})
	subtitlePill.ZIndex = 8

	-- Flush square bright red X close button (matching screenshots #2 & #3)
	local closeBtn = UiKit.makeButton({
		name = "CloseBtn",
		size = UDim2.fromOffset(54, 54),
		position = UDim2.new(1, -1, 0, 1),
		anchorPoint = Vector2.new(1, 0),
		text = "X",
		gradient = UiKit.Gradients.Danger,
		textSize = 30,
		radius = 0,
		strokeThickness = 3,
		parent = header,
	})
	closeBtn.ZIndex = 9

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -20, 1, -68)
	body.Position = UDim2.fromOffset(10, 62)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = Color3.new(1, 1, 1)
	body.ScrollBarImageTransparency = 0.4
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ZIndex = 7
	body.Parent = window

	local bodyPadding = UiKit.addPadding(body, 6, 8, 10, 4)

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = body

	-- Right-side floating Rarity Filter Sidebar (shown ONLY on Index)
	local raritySidebar = Instance.new("Frame")
	raritySidebar.Name = "RaritySidebar"
	raritySidebar.Size = UDim2.fromOffset(124, 0)
	raritySidebar.AutomaticSize = Enum.AutomaticSize.Y
	raritySidebar.Position = UDim2.new(1, 10, 0, 8)
	raritySidebar.BackgroundTransparency = 1
	raritySidebar.Visible = false
	raritySidebar.ZIndex = 8
	raritySidebar.Parent = shell

	local rarityLayout = Instance.new("UIListLayout")
	rarityLayout.FillDirection = Enum.FillDirection.Vertical
	rarityLayout.Padding = UDim.new(0, 6)
	rarityLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rarityLayout.Parent = raritySidebar

	local activeTab: string? = nil
	local activeShopSubTab: string = "Shop"
	local activeAdminSubTab: string = "BitShop"
	local adminSeasonDurationSec: number = SeasonConfig.Duration or 120
	local adminBroadcastDraft: string = ""
	local adminChatHistory: { string } = {}
	local adminCanvasY: number = 0
	local adminScrollConn: RBXScriptConnection? = nil
	local selectedSlot: number = 1
	local museumSubTab: string = "Bag"
	local museumSearchText: string = ""
	local museumSortMode: string = "cps"
	local selectedMuseumUid: string? = nil
	local museumTargetSlot: number? = nil
	local museumCanvasY: number = 0
	local museumRenderToken: number = 0
	local museumLastSig: string? = nil
	local museumInspectorConn: RBXScriptConnection? = nil
	local museumScrollConn: RBXScriptConnection? = nil
	local selectedIndexRarity: string = "All"
	local selectedIndexFindId: string? = nil
	local selectedIndexMut: string = "Normal"
	local indexStatusFilter: string = "All"
	local indexSearchText: string = ""
	local indexCanvasY: number = 0
	local indexRenderToken: number = 0
	local indexInspectorConns: { RBXScriptConnection } = {}
	local indexScrollConn: RBXScriptConnection? = nil
	local isDraggingIndexModel: boolean = false
	local indexDragSuppressUntil: number = 0
	local lastState: { [string]: any }? = nil
	local selectedFusionUids: { [string]: boolean } = {}
	local fusionLockedKey: string? = nil
	local isFusing: boolean = false
	local fusionSessionToken: number = 0
	local lastFusionBanner: { succeeded: boolean, text: string, subtext: string, color: Color3 }? = nil
	local lastFusionResultModel: { findId: string, mutationId: string }? = nil
	local fusionSearchText: string = ""
	local fusionMatchingOnly: boolean = false
	local fusionCanvasY: number = 0
	local fusionRenderToken: number = 0
	local fusionPreviewConn: RBXScriptConnection? = nil
	local fusionScrollConn: RBXScriptConnection? = nil
	local fusionCinematicOverlay: Instance? = nil
	local fusionCinematicConn: RBXScriptConnection? = nil
	local fusionAudioFolder: Folder? = nil
	local fusionConfirmOverlay: Instance? = nil
	local suppressFusionDangerWarn: boolean = false

	local function playModalSfx(soundId: string, volume: number?, speed: number?)
		local s = Instance.new("Sound")
		s.SoundId = soundId
		s.Volume = volume or 0.4
		s.PlaybackSpeed = speed or 1.0
		s.Parent = SoundService
		s:Play()
		s.Ended:Connect(function()
			if s.Parent then s:Destroy() end
		end)
		task.delay(3.0, function()
			if s.Parent then s:Destroy() end
		end)
	end

	local function cleanupFusionCinematic()
		if fusionCinematicConn then
			fusionCinematicConn:Disconnect()
			fusionCinematicConn = nil
		end
		if fusionCinematicOverlay then
			fusionCinematicOverlay:Destroy()
			fusionCinematicOverlay = nil
		end
		if fusionAudioFolder then
			fusionAudioFolder:Destroy()
			fusionAudioFolder = nil
		end
		local leftover = SoundService:FindFirstChild("FusionRitualAudio")
		if leftover then
			leftover:Destroy()
		end
		if activeTab ~= nil then
			shell.Visible = true
		end
	end

	local function playFusionAudio(
		folder: Folder,
		name: string,
		soundId: string,
		volume: number,
		speed: number,
		looped: boolean?,
		delaySec: number?
	): Sound?
		local function createAndPlay(): Sound?
			if not folder.Parent then
				return nil
			end
			local s = Instance.new("Sound")
			s.Name = name
			s.SoundId = soundId
			s.Volume = volume
			s.PlaybackSpeed = speed
			s.Looped = looped == true
			s.Parent = folder
			s:Play()
			if not s.Looped then
				s.Ended:Connect(function()
					if s.Parent then
						s:Destroy()
					end
				end)
				task.delay(6.5, function()
					if s.Parent then
						s:Destroy()
					end
				end)
			end
			return s
		end
		if delaySec and delaySec > 0 then
			task.delay(delaySec, function()
				createAndPlay()
			end)
			return nil
		end
		return createAndPlay()
	end

	local function closeFusionConfirm()
		if fusionConfirmOverlay then
			fusionConfirmOverlay:Destroy()
			fusionConfirmOverlay = nil
		end
	end

	local function showFusionFeeConfirm(costAmount: number, onConfirm: () -> ())
		closeFusionConfirm()

		local overlay = Instance.new("TextButton")
		overlay.Name = "FusionConfirmOverlay"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
		overlay.BackgroundTransparency = 0.42
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.BorderSizePixel = 0
		overlay.Modal = true
		overlay.ZIndex = 25
		overlay.Parent = screenGui
		fusionConfirmOverlay = overlay
		overlay.Activated:Connect(closeFusionConfirm)

		local card = UiKit.makeFrame({
			name = "FeeConfirmCard",
			size = UDim2.fromOffset(400, 195),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = Color3.fromRGB(24, 26, 38),
			transparency = 0.04,
			radius = 5,
			strokeColor = UiKit.Colors.Gold,
			strokeThickness = 3.0,
			parent = overlay,
		})
		card.ZIndex = 27
		card.Active = true

		local targetSc = math.max(0.6, shellScale.Scale)
		local cardScale = Instance.new("UIScale")
		cardScale.Scale = targetSc * 0.90
		cardScale.Parent = card
		TweenService:Create(cardScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = targetSc,
		}):Play()

		local hdr = UiKit.makeLabel({
			name = "ConfirmHeader",
			size = UDim2.new(1, -32, 0, 30),
			position = UDim2.fromOffset(16, 16),
			text = "CONFIRM FUSION",
			color = UiKit.Colors.Gold,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 18,
			textStroke = true,
			textStrokeThickness = 2.0,
			parent = card,
		})
		hdr.ZIndex = 28

		local bodyLbl = UiKit.makeLabel({
			name = "ConfirmBody",
			size = UDim2.new(1, -36, 0, 62),
			position = UDim2.fromOffset(18, 54),
			text = string.format("Proceed with fusion for $%s?", DrillMath.formatNumber(costAmount)),
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.Bold,
			textSize = 16,
			wrapped = true,
			textStroke = true,
			textStrokeThickness = 1.6,
			parent = card,
		})
		bodyLbl.ZIndex = 28

		local btnRow = Instance.new("Frame")
		btnRow.Name = "ConfirmBtnRow"
		btnRow.Size = UDim2.new(1, -36, 0, 42)
		btnRow.Position = UDim2.new(0.5, 0, 1, -18)
		btnRow.AnchorPoint = Vector2.new(0.5, 1)
		btnRow.BackgroundTransparency = 1
		btnRow.ZIndex = 28
		btnRow.Parent = card

		local cancelBtn = UiKit.makeButton({
			name = "ConfirmCancelBtn",
			size = UDim2.new(0.48, 0, 1, 0),
			text = "Cancel",
			gradient = UiKit.Gradients.Grey,
			textSize = 15,
			radius = 4,
			strokeThickness = 2.4,
			parent = btnRow,
		})
		cancelBtn.ZIndex = 29
		cancelBtn.Activated:Connect(closeFusionConfirm)

		local proceedBtn = UiKit.makeButton({
			name = "ConfirmProceedBtn",
			size = UDim2.new(0.48, 0, 1, 0),
			position = UDim2.fromScale(1, 0),
			anchorPoint = Vector2.new(1, 0),
			text = "Confirm",
			gradient = UiKit.Gradients.Green,
			textSize = 15,
			radius = 4,
			strokeThickness = 2.4,
			studs = { cols = 5, rows = 2 },
			parent = btnRow,
		})
		proceedBtn.ZIndex = 29
		proceedBtn.Activated:Connect(function()
			closeFusionConfirm()
			onConfirm()
		end)
	end

	local function showFusionDangerConfirm(chancePct: number, copiesCount: number, onProceed: () -> ())
		closeFusionConfirm()

		local overlay = Instance.new("TextButton")
		overlay.Name = "FusionConfirmOverlay"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
		overlay.BackgroundTransparency = 0.42
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.BorderSizePixel = 0
		overlay.Modal = true
		overlay.ZIndex = 25
		overlay.Parent = screenGui
		fusionConfirmOverlay = overlay
		overlay.Activated:Connect(closeFusionConfirm)

		local card = UiKit.makeFrame({
			name = "DangerConfirmCard",
			size = UDim2.fromOffset(440, 288),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = Color3.fromRGB(28, 18, 24),
			transparency = 0.04,
			radius = 5,
			strokeColor = UiKit.Colors.Danger,
			strokeThickness = 3.2,
			parent = overlay,
		})
		card.ZIndex = 27
		card.Active = true

		local targetSc = math.max(0.6, shellScale.Scale)
		local cardScale = Instance.new("UIScale")
		cardScale.Scale = targetSc * 0.90
		cardScale.Parent = card
		TweenService:Create(cardScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = targetSc,
		}):Play()

		local hdr = UiKit.makeLabel({
			name = "ConfirmHeader",
			size = UDim2.new(1, -32, 0, 30),
			position = UDim2.fromOffset(16, 14),
			text = "DANGER ZONE!",
			color = UiKit.Colors.Danger,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 20,
			textStroke = true,
			textStrokeThickness = 2.2,
			parent = card,
		})
		hdr.ZIndex = 28

		local chanceBigLbl = UiKit.makeLabel({
			name = "DangerChanceLabel",
			size = UDim2.new(1, -32, 0, 44),
			position = UDim2.fromOffset(16, 48),
			text = string.format("%d%% CHANCE!", chancePct),
			color = Color3.fromRGB(255, 78, 78),
			fontFace = UiKit.Fonts.Heavy,
			textSize = 32,
			textStroke = true,
			textStrokeThickness = 2.6,
			parent = card,
		})
		chanceBigLbl.ZIndex = 28

		local bodyLbl = UiKit.makeLabel({
			name = "ConfirmBody",
			size = UDim2.new(1, -40, 0, 50),
			position = UDim2.fromOffset(20, 98),
			text = if copiesCount == 1
				then "If fusion fails, your copy and the cash fee will be lost."
				else string.format("If fusion fails, all %d copies and the cash fee will be lost.", copiesCount),
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.Bold,
			textSize = 14,
			wrapped = true,
			textStroke = true,
			textStrokeThickness = 1.6,
			parent = card,
		})
		bodyLbl.ZIndex = 28

		local dontShowChecked = false
		local muteBtn = Instance.new("TextButton")
		muteBtn.Name = "DangerMuteBtn"
		muteBtn.Size = UDim2.new(1, -40, 0, 34)
		muteBtn.Position = UDim2.fromOffset(20, 160)
		muteBtn.BackgroundTransparency = 1
		muteBtn.Text = ""
		muteBtn.AutoButtonColor = false
		muteBtn.ZIndex = 28
		muteBtn.Parent = card

		local checkBox = Instance.new("Frame")
		checkBox.Name = "CheckBox"
		checkBox.Size = UDim2.fromOffset(22, 22)
		checkBox.Position = UDim2.new(0, 10, 0.5, 0)
		checkBox.AnchorPoint = Vector2.new(0, 0.5)
		checkBox.BackgroundColor3 = Color3.fromRGB(36, 38, 52)
		checkBox.BorderSizePixel = 0
		checkBox.ZIndex = 29
		checkBox.Parent = muteBtn
		UiKit.addCorner(checkBox, 4)
		UiKit.addStroke(checkBox, 2.2, Color3.new(1, 1, 1))

		local checkMark = UiKit.makeLabel({
			name = "CheckMark",
			size = UDim2.fromScale(1, 1),
			text = "",
			color = Color3.new(1, 1, 1),
			fontFace = UiKit.Fonts.Heavy,
			textSize = 15,
			textStroke = true,
			textStrokeThickness = 1.6,
			parent = checkBox,
		})
		checkMark.ZIndex = 30

		local muteLbl = UiKit.makeLabel({
			name = "MuteLabel",
			size = UDim2.new(1, -44, 1, 0),
			position = UDim2.fromOffset(40, 0),
			text = "Do not show again (this session)",
			color = UiKit.Colors.TextMuted,
			fontFace = UiKit.Fonts.Bold,
			textSize = 13,
			alignX = Enum.TextXAlignment.Left,
			truncate = true,
			parent = muteBtn,
		})
		muteLbl.ZIndex = 29

		muteBtn.Activated:Connect(function()
			dontShowChecked = not dontShowChecked
			checkBox.BackgroundColor3 = if dontShowChecked then Color3.fromRGB(36, 178, 52) else Color3.fromRGB(36, 38, 52)
			checkMark.Text = if dontShowChecked then "✓" else ""
			muteLbl.TextColor3 = if dontShowChecked then UiKit.Colors.TextOnColor else UiKit.Colors.TextMuted
		end)

		local btnRow = Instance.new("Frame")
		btnRow.Name = "ConfirmBtnRow"
		btnRow.Size = UDim2.new(1, -36, 0, 42)
		btnRow.Position = UDim2.new(0.5, 0, 1, -18)
		btnRow.AnchorPoint = Vector2.new(0.5, 1)
		btnRow.BackgroundTransparency = 1
		btnRow.ZIndex = 28
		btnRow.Parent = card

		local cancelBtn = UiKit.makeButton({
			name = "ConfirmCancelBtn",
			size = UDim2.new(0.48, 0, 1, 0),
			text = "Cancel",
			gradient = UiKit.Gradients.Grey,
			textSize = 15,
			radius = 4,
			strokeThickness = 2.4,
			parent = btnRow,
		})
		cancelBtn.ZIndex = 29
		cancelBtn.Activated:Connect(closeFusionConfirm)

		local proceedBtn = UiKit.makeButton({
			name = "ConfirmProceedBtn",
			size = UDim2.new(0.48, 0, 1, 0),
			position = UDim2.fromScale(1, 0),
			anchorPoint = Vector2.new(1, 0),
			text = "Proceed",
			gradient = UiKit.Gradients.Red,
			textSize = 15,
			radius = 4,
			strokeThickness = 2.4,
			studs = { cols = 5, rows = 2 },
			parent = btnRow,
		})
		proceedBtn.ZIndex = 29
		proceedBtn.Activated:Connect(function()
			if dontShowChecked then
				suppressFusionDangerWarn = true
			end
			closeFusionConfirm()
			onProceed()
		end)
	end

	local function playFusionCinematic(opts: {
		findId: string,
		findName: string,
		srcMutId: string,
		targetMutId: string,
		copiesCount: number,
		chancePct: number,
		myFuseToken: number,
		onInvokeServer: () -> { [string]: any }?,
		onComplete: (res: { [string]: any }?) -> (),
	})
		cleanupFusionCinematic()

		-- Hide the Fusion Chamber modal window while fusioning so ONLY the floating items & dramatic effects show
		shell.Visible = false

		local srcMutDef = GameConfig.MUTATIONS[opts.srcMutId] or GameConfig.MUTATIONS.Normal
		local targetMutDef = GameConfig.MUTATIONS[opts.targetMutId] or GameConfig.MUTATIONS.Normal

		-- Exaggerated dramatic color palettes per target mutation
		type FusionPalette = {
			primary: Color3,
			secondary: Color3,
			core: Color3,
			ray: Color3,
			bgTint: Color3,
			flash: Color3,
			rainbow: boolean?,
		}
		local FUSION_PALETTES: { [string]: FusionPalette } = {
			Golden = {
				primary = Color3.fromRGB(255, 214, 24),
				secondary = Color3.fromRGB(255, 132, 12),
				core = Color3.fromRGB(255, 250, 158),
				ray = Color3.fromRGB(255, 232, 74),
				bgTint = Color3.fromRGB(48, 30, 4),
				flash = Color3.fromRGB(255, 236, 118),
			},
			Crystalline = {
				primary = Color3.fromRGB(42, 242, 255),
				secondary = Color3.fromRGB(28, 124, 255),
				core = Color3.fromRGB(224, 255, 255),
				ray = Color3.fromRGB(112, 248, 255),
				bgTint = Color3.fromRGB(6, 28, 52),
				flash = Color3.fromRGB(175, 252, 255),
			},
			Molten = {
				primary = Color3.fromRGB(255, 92, 18),
				secondary = Color3.fromRGB(245, 22, 34),
				core = Color3.fromRGB(255, 226, 76),
				ray = Color3.fromRGB(255, 138, 34),
				bgTint = Color3.fromRGB(52, 10, 4),
				flash = Color3.fromRGB(255, 178, 72),
			},
			Void = {
				primary = Color3.fromRGB(186, 54, 255),
				secondary = Color3.fromRGB(92, 18, 245),
				core = Color3.fromRGB(255, 134, 255),
				ray = Color3.fromRGB(224, 86, 255),
				bgTint = Color3.fromRGB(26, 6, 48),
				flash = Color3.fromRGB(226, 138, 255),
			},
			Prismatic = {
				primary = Color3.fromRGB(255, 76, 218),
				secondary = Color3.fromRGB(52, 238, 255),
				core = Color3.fromRGB(255, 250, 176),
				ray = Color3.fromRGB(255, 214, 72),
				bgTint = Color3.fromRGB(24, 10, 44),
				flash = Color3.fromRGB(255, 244, 255),
				rainbow = true,
			},
		}
		local palette: FusionPalette = FUSION_PALETTES[opts.targetMutId] or {
			primary = targetMutDef.color,
			secondary = UiKit.darken(targetMutDef.color, 0.25),
			core = Color3.new(1, 1, 1),
			ray = targetMutDef.color:Lerp(Color3.new(1, 1, 1), 0.3),
			bgTint = Color3.fromRGB(12, 14, 26),
			flash = targetMutDef.color:Lerp(Color3.new(1, 1, 1), 0.5),
		}
		local accentCol = palette.primary
		local isRainbowPalette = palette.rainbow == true

		local audioFolder = Instance.new("Folder")
		audioFolder.Name = "FusionRitualAudio"
		audioFolder.Parent = SoundService
		fusionAudioFolder = audioFolder

		-- Full-screen frameless dramatic stage (NO rectangular modal box!)
		local overlay = Instance.new("TextButton")
		overlay.Name = "FusionCinematicOverlay"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = palette.bgTint
		overlay.BackgroundTransparency = 0.88
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.BorderSizePixel = 0
		overlay.Modal = true
		overlay.ZIndex = 26
		overlay.Parent = screenGui
		fusionCinematicOverlay = overlay

		TweenService:Create(overlay, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 0.22,
		}):Play()

		-- Exaggerated full-screen mutation-colored edge glow vignettes (left, right, top, bottom)
		local edgeVignettes: { Frame } = {}
		local edgeSpecs = {
			{ name = "EdgeGlowL", anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0), sz = UDim2.fromScale(0.26, 1), rot = 0 },
			{ name = "EdgeGlowR", anchor = Vector2.new(1, 0), pos = UDim2.fromScale(1, 0), sz = UDim2.fromScale(0.26, 1), rot = 180 },
			{ name = "EdgeGlowT", anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0), sz = UDim2.fromScale(1, 0.24), rot = 90 },
			{ name = "EdgeGlowB", anchor = Vector2.new(0, 1), pos = UDim2.fromScale(0, 1), sz = UDim2.fromScale(1, 0.24), rot = 270 },
		}
		for _, spec in ipairs(edgeSpecs) do
			local eg = Instance.new("Frame")
			eg.Name = spec.name
			eg.AnchorPoint = spec.anchor
			eg.Position = spec.pos
			eg.Size = spec.sz
			eg.BackgroundColor3 = accentCol
			eg.BackgroundTransparency = 0.56
			eg.BorderSizePixel = 0
			eg.ZIndex = 26
			eg.Parent = overlay

			local grad = Instance.new("UIGradient")
			grad.Rotation = spec.rot
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(0.45, 0.58),
				NumberSequenceKeypoint.new(1, 1),
			})
			grad.Parent = eg
			table.insert(edgeVignettes, eg)
		end

		-- Completely transparent, boxless responsive stage container
		local card = Instance.new("Frame")
		card.Name = "RitualStageCard"
		card.Size = UDim2.fromOffset(620, 520)
		card.Position = UDim2.fromScale(0.5, 0.5)
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.BackgroundTransparency = 1
		card.BorderSizePixel = 0
		card.ClipsDescendants = false
		card.ZIndex = 27
		card.Parent = overlay

		local cardScale = Instance.new("UIScale")
		cardScale.Scale = 0.92
		cardScale.Parent = card
		local targetStageScale = 1.0
		UiKit.bindResponsive(card, function(vpSize: Vector2)
			targetStageScale = UiKit.fitScale(640, 540, 0.94, 0.90, 0.52, 1.08, vpSize)
			cardScale.Scale = targetStageScale
		end)
		cardScale.Scale = targetStageScale * 0.90
		TweenService:Create(cardScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = targetStageScale,
		}):Play()

		-- Bold centered floating phase header (zero box background)
		local phaseLabel = UiKit.makeLabel({
			name = "PhaseLabel",
			size = UDim2.new(1, 40, 0, 40),
			position = UDim2.new(0.5, 0, 0, 6),
			anchorPoint = Vector2.new(0.5, 0),
			text = string.format("CONVERGING %d COPIES...", opts.copiesCount),
			color = accentCol,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 30,
			alignX = Enum.TextXAlignment.Center,
			textStroke = true,
			textStrokeThickness = 3.6,
			truncate = false,
			parent = card,
		})
		phaseLabel.ZIndex = 34

		local chanceBadge = UiKit.makeLabel({
			name = "ChanceBadge",
			size = UDim2.new(1, 0, 0, 22),
			position = UDim2.new(0.5, 0, 0, 48),
			anchorPoint = Vector2.new(0.5, 0),
			text = if opts.chancePct >= 100 then "100% GUARANTEED" else string.format("%d%% CHANCE", opts.chancePct),
			color = if opts.chancePct >= 100 then Color3.fromRGB(95, 255, 118) elseif opts.chancePct >= 50 then Color3.fromRGB(255, 212, 72) else Color3.fromRGB(255, 92, 92),
			fontFace = UiKit.Fonts.Heavy,
			textSize = 15,
			alignX = Enum.TextXAlignment.Center,
			textStroke = true,
			textStrokeThickness = 2.4,
			parent = card,
		})
		chanceBadge.ZIndex = 34

		-- Boxless transparent showcase area for the aura, rays, rings, and 3D items ONLY
		local stageHolder = Instance.new("Frame")
		stageHolder.Name = "ChamberStageHolder"
		stageHolder.Size = UDim2.fromOffset(560, 320)
		stageHolder.Position = UDim2.new(0.5, 0, 0, 72)
		stageHolder.AnchorPoint = Vector2.new(0.5, 0)
		stageHolder.BackgroundTransparency = 1
		stageHolder.BorderSizePixel = 0
		stageHolder.ClipsDescendants = false
		stageHolder.ZIndex = 28
		stageHolder.Parent = card

		-- Dramatic multi-layered glowing aura + 16 rotating sunburst rays behind the items
		local auraAnchor = Instance.new("Frame")
		auraAnchor.Name = "FusionGlowAura"
		auraAnchor.Size = UDim2.fromOffset(420, 420)
		auraAnchor.Position = UDim2.fromScale(0.5, 0.5)
		auraAnchor.AnchorPoint = Vector2.new(0.5, 0.5)
		auraAnchor.BackgroundTransparency = 1
		auraAnchor.BorderSizePixel = 0
		auraAnchor.ZIndex = 27
		auraAnchor.Parent = stageHolder

		local auraPulseScale = Instance.new("UIScale")
		auraPulseScale.Scale = 0.85
		auraPulseScale.Parent = auraAnchor

		local haloOuter = UiKit.makeFrame({
			name = "HaloOuter",
			size = UDim2.fromOffset(400, 400),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = palette.secondary,
			transparency = 0.68,
			radius = 200,
			stroke = false,
			parent = auraAnchor,
		})
		haloOuter.ZIndex = 27

		local haloMid = UiKit.makeFrame({
			name = "HaloMid",
			size = UDim2.fromOffset(296, 296),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = palette.primary,
			transparency = 0.44,
			radius = 148,
			stroke = false,
			parent = auraAnchor,
		})
		haloMid.ZIndex = 28

		local haloCore = UiKit.makeFrame({
			name = "HaloCore",
			size = UDim2.fromOffset(186, 186),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = palette.core,
			transparency = 0.24,
			radius = 93,
			stroke = false,
			parent = auraAnchor,
		})
		haloCore.ZIndex = 29

		local raysHolder = Instance.new("Frame")
		raysHolder.Name = "FusionSunburstRays"
		raysHolder.Size = UDim2.fromScale(1, 1)
		raysHolder.Position = UDim2.fromScale(0.5, 0.5)
		raysHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		raysHolder.BackgroundTransparency = 1
		raysHolder.ZIndex = 28
		raysHolder.Parent = auraAnchor

		local fusionRays: { Frame } = {}
		local RAY_COUNT = 16
		for r = 1, RAY_COUNT do
			local ray = Instance.new("Frame")
			ray.Name = "FusionRay_" .. r
			ray.Size = UDim2.fromOffset(if r % 2 == 0 then 26 else 14, 420)
			ray.Position = UDim2.fromScale(0.5, 0.5)
			ray.AnchorPoint = Vector2.new(0.5, 0.5)
			ray.Rotation = (r - 1) * (180 / RAY_COUNT)
			ray.BackgroundColor3 = if r % 2 == 0 then palette.ray else palette.core
			ray.BackgroundTransparency = 0.36
			ray.BorderSizePixel = 0
			ray.ZIndex = 28
			ray.Parent = raysHolder
			table.insert(fusionRays, ray)

			local rayGrad = Instance.new("UIGradient")
			rayGrad.Rotation = 90
			rayGrad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.22, 0.35),
				NumberSequenceKeypoint.new(0.5, 0.08),
				NumberSequenceKeypoint.new(0.78, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			})
			rayGrad.Parent = ray
		end

		local function makeEnergyRing(name: string, sizePx: number, ringCol: Color3, thick: number, zIdx: number): Frame
			local r = Instance.new("Frame")
			r.Name = name
			r.Size = UDim2.fromOffset(sizePx, sizePx)
			r.Position = UDim2.fromScale(0.5, 0.5)
			r.AnchorPoint = Vector2.new(0.5, 0.5)
			r.BackgroundTransparency = 1
			r.BorderSizePixel = 0
			r.ZIndex = zIdx
			r.Parent = stageHolder
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = r
			local st = Instance.new("UIStroke")
			st.Thickness = thick
			st.Color = ringCol
			st.Transparency = 0.12
			st.Parent = r
			return r
		end

		local outerRing = makeEnergyRing("RingOuter", 286, palette.primary, 4.5, 29)
		local midRing = makeEnergyRing("RingMid", 224, palette.secondary, 3.2, 29)
		local innerRing = makeEnergyRing("RingInner", 162, palette.core, 2.8, 29)

		local vp = Instance.new("ViewportFrame")
		vp.Name = "FusionCinematicViewport"
		vp.Size = UDim2.fromScale(1, 1)
		vp.BackgroundTransparency = 1
		vp.BorderSizePixel = 0
		vp.Ambient = Color3.fromRGB(215, 218, 230)
		vp.LightColor = palette.core:Lerp(Color3.new(1, 1, 1), 0.55)
		vp.ZIndex = 31
		vp.Parent = stageHolder

		local orbitWorld = Instance.new("WorldModel")
		orbitWorld.Name = "OrbitWorld"
		orbitWorld.Parent = vp

		local orbitCam = Instance.new("Camera")
		orbitCam.Name = "RitualCamera"
		orbitCam.FieldOfView = 44
		orbitCam.CFrame = CFrame.lookAt(Vector3.new(0, 1.5, 11.2), Vector3.new(0, 0, 0))
		orbitCam.Parent = vp
		vp.CurrentCamera = orbitCam

		-- Sleek floating charge bar (clean thin bar, no heavy modal box)
		local chargeTrack = UiKit.makeFrame({
			name = "RitualChargeTrack",
			size = UDim2.fromOffset(420, 16),
			position = UDim2.new(0.5, 0, 0, 404),
			anchorPoint = Vector2.new(0.5, 0),
			color = Color3.fromRGB(20, 22, 32),
			transparency = 0.15,
			radius = 8,
			strokeColor = palette.primary,
			strokeThickness = 2.4,
			parent = card,
		})
		chargeTrack.ClipsDescendants = true
		chargeTrack.ZIndex = 33

		local chargeBarFill = Instance.new("Frame")
		chargeBarFill.Name = "ChargeBarFill"
		chargeBarFill.Size = UDim2.new(0, 0, 1, 0)
		chargeBarFill.BackgroundColor3 = palette.primary
		chargeBarFill.BorderSizePixel = 0
		chargeBarFill.ZIndex = 34
		chargeBarFill.Parent = chargeTrack
		UiKit.addCorner(chargeBarFill, 8)
		local fillGrad = Instance.new("UIGradient")
		fillGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, palette.secondary),
			ColorSequenceKeypoint.new(0.5, palette.primary),
			ColorSequenceKeypoint.new(1, palette.core),
		})
		fillGrad.Parent = chargeBarFill

		local chargeBarText = UiKit.makeLabel({
			name = "ChargeBarText",
			size = UDim2.new(1, 0, 0, 22),
			position = UDim2.new(0.5, 0, 0, 424),
			anchorPoint = Vector2.new(0.5, 0),
			text = string.format("%s -> %s", srcMutDef.name, targetMutDef.name),
			color = Color3.new(1, 1, 1),
			fontFace = UiKit.Fonts.Heavy,
			textSize = 15,
			textStroke = true,
			textStrokeThickness = 2.4,
			parent = card,
		})
		chargeBarText.ZIndex = 34

		local resultDetails = Instance.new("Frame")
		resultDetails.Name = "ResultDetails"
		resultDetails.Size = UDim2.fromOffset(560, 122)
		resultDetails.Position = UDim2.new(0.5, 0, 0, 396)
		resultDetails.AnchorPoint = Vector2.new(0.5, 0)
		resultDetails.BackgroundTransparency = 1
		resultDetails.Visible = false
		resultDetails.ZIndex = 33
		resultDetails.Parent = card

		local resultTitle = UiKit.makeLabel({
			name = "ResultTitle",
			size = UDim2.new(1, 0, 0, 34),
			position = UDim2.fromOffset(0, 0),
			text = "",
			color = accentCol,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 26,
			textStroke = true,
			textStrokeThickness = 3.2,
			truncate = false,
			parent = resultDetails,
		})
		resultTitle.ZIndex = 34

		local resultSub = UiKit.makeLabel({
			name = "ResultSub",
			size = UDim2.new(1, 0, 0, 24),
			position = UDim2.fromOffset(0, 36),
			text = "",
			color = Color3.fromRGB(145, 255, 165),
			fontFace = UiKit.Fonts.Heavy,
			textSize = 17,
			textStroke = true,
			textStrokeThickness = 2.4,
			truncate = false,
			parent = resultDetails,
		})
		resultSub.ZIndex = 34

		local dismissBtn = UiKit.makeButton({
			name = "FusionDismissBtn",
			size = UDim2.fromOffset(230, 46),
			position = UDim2.new(0.5, 0, 1, 0),
			anchorPoint = Vector2.new(0.5, 1),
			text = "CONTINUE",
			gradient = UiKit.Gradients.Purple,
			textSize = 18,
			radius = 4,
			strokeThickness = 3.0,
			studs = { cols = 7, rows = 2 },
			parent = resultDetails,
		})
		dismissBtn.ZIndex = 35

		-- Full-screen dramatic climax flash
		local coreFlash = Instance.new("Frame")
		coreFlash.Name = "CoreFlash"
		coreFlash.Size = UDim2.fromScale(1, 1)
		coreFlash.BackgroundColor3 = palette.flash
		coreFlash.BackgroundTransparency = 1
		coreFlash.BorderSizePixel = 0
		coreFlash.ZIndex = 38
		coreFlash.Parent = overlay

		-- Build orbiting items STRAIGHT UPRIGHT (translation-only center offset — never inherit PrimaryPart roll!)
		local orbitEntries: { { model: Model, rel: CFrame, baseAngle: number, lockDelay: number } } = {}
		local copyCount = math.clamp(opts.copiesCount, 1, 5)
		for idx = 1, copyCount do
			local okM, m = pcall(ModelFactory.buildFindModel, opts.findId, opts.srcMutId, CFrame.new())
			if okM and m and m:IsA("Model") then
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
					end
				end
				pcall(function()
					local _, sz = m:GetBoundingBox()
					local maxDim = math.max(sz.X, sz.Y, sz.Z, 0.1)
					local targetScale = 2.85 / maxDim
					m:ScaleTo(math.clamp(m:GetScale() * targetScale, 0.08, 12))
				end)
				local bbCF = m:GetBoundingBox()
				local pivCF = m:GetPivot()
				-- Keep world-upright orientation! Subtract only the bounding-box center translation.
				local rel = CFrame.new(bbCF.Position):ToObjectSpace(pivCF)
				m.Parent = orbitWorld
				table.insert(orbitEntries, {
					model = m,
					rel = rel,
					baseAngle = ((idx - 1) / copyCount) * math.pi * 2,
					lockDelay = (idx - 1) * 0.16,
				})
			end
		end

		local serverDone = false
		local serverRes: { [string]: any }? = nil
		task.spawn(function()
			serverRes = opts.onInvokeServer()
			serverDone = true
		end)

		local chargeSnd = playFusionAudio(audioFolder, "FusionCharge", FUSION_SFX_CHARGE, 0.52, 1.02, false, nil)
		local humSnd = playFusionAudio(audioFolder, "FusionHum", FUSION_SFX_HUM, 0.06, 0.78, true, nil)
		if humSnd then
			TweenService:Create(humSnd, TweenInfo.new(2.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Volume = 0.42,
				PlaybackSpeed = 1.45,
			}):Play()
		end
		for i = 1, copyCount do
			playFusionAudio(audioFolder, "LockPulse_" .. i, FUSION_SFX_PULSE, 0.35, 0.88 + i * 0.09, false, (i - 1) * 0.16)
		end

		local tensionTimes = { 1.45, 1.72, 1.94, 2.12, 2.26, 2.38 }
		for idx, tSec in ipairs(tensionTimes) do
			local spd = 1.15 + ((idx - 1) / math.max(1, #tensionTimes - 1)) * 0.43
			playFusionAudio(audioFolder, "TensionPulse_" .. idx, FUSION_SFX_PULSE, 0.38, spd, false, tSec)
		end
		playFusionAudio(audioFolder, "ClimaxSurge", FUSION_SFX_SURGE, 0.50, 1.15, false, 2.05)

		TweenService:Create(chargeBarFill, TweenInfo.new(2.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = UDim2.new(1, 0, 1, 0),
		}):Play()

		local startClock = os.clock()
		local orbitAngleAccum = 0
		local raysSpinSpeed = 38
		local currentPhase = "ACT1"
		local canBackdropDismiss = false
		local finishedCalled = false
		local postSpinModel: Model? = nil
		local postSpinBasePivot: CFrame? = nil
		local postElapsed = 0
		local revealSucceeded = false
		local shatterPieces: { { part: BasePart, startCF: CFrame, startTrans: number, vel: Vector3, rotSpeed: Vector3 } } = {}
		local shatterShakeRemain = 0

		local function finishRitual()
			if finishedCalled then
				return
			end
			finishedCalled = true
			cleanupFusionCinematic()
			opts.onComplete(serverRes)
		end

		dismissBtn.Activated:Connect(finishRitual)
		overlay.Activated:Connect(function()
			if canBackdropDismiss then
				finishRitual()
			end
		end)

		local outerRingStroke = outerRing:FindFirstChildOfClass("UIStroke")
		local midRingStroke = midRing:FindFirstChildOfClass("UIStroke")
		local innerRingStroke = innerRing:FindFirstChildOfClass("UIStroke")
		local chargeTrackStroke = chargeTrack:FindFirstChildOfClass("UIStroke")

		local function spawnFusionShockwaves(colA: Color3, colB: Color3, count: number)
			for rIdx = 1, count do
				task.delay((rIdx - 1) * 0.085, function()
					if not stageHolder.Parent then
						return
					end
					local ring = Instance.new("Frame")
					ring.Name = "FusionShockwave_" .. rIdx
					ring.Size = UDim2.fromOffset(64, 64)
					ring.Position = UDim2.fromScale(0.5, 0.5)
					ring.AnchorPoint = Vector2.new(0.5, 0.5)
					ring.BackgroundTransparency = 1
					ring.ZIndex = 32
					ring.Parent = stageHolder
					UiKit.addCorner(ring, 400)
					local st = Instance.new("UIStroke")
					st.Color = if rIdx % 2 == 1 then colA else colB
					st.Thickness = 7.0
					st.Transparency = 0
					st.Parent = ring
					local endSz = 560 + rIdx * 110
					TweenService:Create(ring, TweenInfo.new(0.58, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
						Size = UDim2.fromOffset(endSz, endSz),
					}):Play()
					local stw = TweenService:Create(st, TweenInfo.new(0.58, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
						Thickness = 1,
					})
					stw:Play()
					stw.Completed:Connect(function()
						if ring.Parent then
							ring:Destroy()
						end
					end)
				end)
			end
		end

		local function spawnFusionSparks(colA: Color3, colB: Color3, colC: Color3, rainbowMode: boolean, count: number)
			for s = 1, count do
				local ang = (s / count) * math.pi * 2 + (math.random() - 0.5) * 0.16
				local col = if rainbowMode
					then Color3.fromHSV((s / count) % 1, 0.92, 1)
					elseif s % 3 == 0 then colC
					elseif s % 2 == 0 then colA
					else colB
				local isRibbon = (s % 2 == 0)
				local spark = Instance.new("Frame")
				spark.Name = "FusionBurstSpark_" .. s
				spark.Size = if isRibbon then UDim2.fromOffset(math.random(10, 16), math.random(5, 8)) else UDim2.fromOffset(12, 12)
				spark.Position = UDim2.fromScale(0.5, 0.5)
				spark.AnchorPoint = Vector2.new(0.5, 0.5)
				spark.Rotation = math.random(-180, 180)
				spark.BackgroundColor3 = col
				spark.BorderSizePixel = 0
				spark.ZIndex = 33
				spark.Parent = stageHolder
				UiKit.addCorner(spark, if isRibbon then 2 else 6)
				local dist = 175 + math.random(0, 145)
				local targetPos = UDim2.new(0.5, math.cos(ang) * dist, 0.5, math.sin(ang) * dist)
				local stw = TweenService:Create(spark, TweenInfo.new(0.72, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Position = targetPos,
					Rotation = spark.Rotation + math.random(-260, 260),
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

		local function applyLiveRainbow(t: number)
			local c1 = Color3.fromHSV((t * 0.36) % 1, 0.92, 1.0)
			local c2 = Color3.fromHSV((t * 0.36 + 0.33) % 1, 0.92, 1.0)
			local c3 = Color3.fromHSV((t * 0.36 + 0.66) % 1, 0.85, 1.0)
			haloOuter.BackgroundColor3 = c2
			haloMid.BackgroundColor3 = c1
			haloCore.BackgroundColor3 = c3
			if outerRingStroke then outerRingStroke.Color = c1 end
			if midRingStroke then midRingStroke.Color = c2 end
			if innerRingStroke then innerRingStroke.Color = c3 end
			if chargeTrackStroke then chargeTrackStroke.Color = c1 end
			chargeBarFill.BackgroundColor3 = c1
			for idx, eg in ipairs(edgeVignettes) do
				eg.BackgroundColor3 = if idx % 2 == 1 then c1 else c2
			end
			for idx, ray in ipairs(fusionRays) do
				ray.BackgroundColor3 = Color3.fromHSV((t * 0.36 + idx / RAY_COUNT) % 1, 0.9, 1)
			end
			if currentPhase ~= "ACT4" or revealSucceeded then
				phaseLabel.TextColor3 = c1
				if currentPhase == "ACT4" and revealSucceeded then
					resultTitle.TextColor3 = c2
				end
			end
		end

		fusionCinematicConn = RunService.RenderStepped:Connect(function(dt: number)
			if fusionSessionToken ~= opts.myFuseToken or not overlay.Parent then
				cleanupFusionCinematic()
				return
			end
			local elapsed = os.clock() - startClock
			raysHolder.Rotation = (raysHolder.Rotation + dt * raysSpinSpeed) % 360

			if isRainbowPalette and (currentPhase ~= "ACT4" or revealSucceeded) then
				applyLiveRainbow(elapsed)
			end

			if currentPhase == "ACT1" then
				local alpha = math.clamp(elapsed / 1.35, 0, 1)
				local radius = 3.9 + (0.55 - 3.9) * (alpha * alpha)
				local orbitSpeed = 2.4 + (13.5 - 2.4) * alpha
				orbitAngleAccum += dt * orbitSpeed
				raysSpinSpeed = 38 + alpha * 90

				if elapsed >= 0.75 then
					phaseLabel.Text = string.format("CHANNELING %s ENERGY...", string.upper(targetMutDef.name))
				end

				local pulse = 1 + math.sin(elapsed * 8) * 0.05
				auraPulseScale.Scale = (0.85 + alpha * 0.25) * pulse
				for _, eg in ipairs(edgeVignettes) do
					eg.BackgroundTransparency = 0.58 - alpha * 0.22
				end
				outerRing.Size = UDim2.fromOffset(math.floor((286 - alpha * 78) * pulse), math.floor((286 - alpha * 78) * pulse))
				midRing.Size = UDim2.fromOffset(math.floor((224 - alpha * 58) * pulse), math.floor((224 - alpha * 58) * pulse))
				innerRing.Size = UDim2.fromOffset(math.floor((162 - alpha * 42) * pulse), math.floor((162 - alpha * 42) * pulse))

				for idx, entry in ipairs(orbitEntries) do
					if entry.model.Parent then
						local localAlpha = math.clamp((elapsed - entry.lockDelay) / 1.15, 0, 1)
						local r = 3.9 + (radius - 3.9) * localAlpha
						local ang = entry.baseAngle + orbitAngleAccum
						local pos = Vector3.new(math.cos(ang) * r, math.sin(elapsed * 3.5 + idx) * 0.35 * (1 - alpha), math.sin(ang) * r)
						-- Strictly straight upright while orbiting!
						entry.model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, orbitAngleAccum * 1.4, 0) * entry.rel)
						ModelFactory.animateTierAccents(entry.model, elapsed)
					end
				end

				if elapsed >= 1.35 then
					currentPhase = "ACT2"
				end
			elseif currentPhase == "ACT2" then
				local actAlpha = math.clamp((elapsed - 1.35) / 1.20, 0, 1)
				local radius = math.max(0, 0.55 * (1 - actAlpha))
				local orbitSpeed = 13.5 + actAlpha * 14.0
				orbitAngleAccum += dt * orbitSpeed
				raysSpinSpeed = 128 + actAlpha * 140

				local shakeAmp = 1.5 + actAlpha * 10
				card.Position = UDim2.new(0.5, math.round((math.random() - 0.5) * 2 * shakeAmp), 0.5, math.round((math.random() - 0.5) * 2 * shakeAmp))
				auraPulseScale.Scale = 1.10 + actAlpha * 0.32 + math.sin(elapsed * 26) * 0.06
				for _, eg in ipairs(edgeVignettes) do
					eg.BackgroundTransparency = math.max(0.14, 0.36 - actAlpha * 0.22)
				end

				if elapsed >= 2.05 then
					phaseLabel.Text = "CRITICAL MASS!"
				elseif opts.chancePct < 100 then
					phaseLabel.Text = string.format("STABILIZING CORE (%d%%)...", opts.chancePct)
				else
					phaseLabel.Text = "CRITICAL MASS!"
				end

				if opts.chancePct < 100 and not isRainbowPalette then
					local dangerFlash = math.sin(elapsed * 28) > 0
					local col = if dangerFlash then Color3.fromRGB(255, 58, 58) else accentCol
					phaseLabel.TextColor3 = col
					for _, eg in ipairs(edgeVignettes) do
						eg.BackgroundColor3 = col
					end
				end

				local ringContract = math.max(28, 208 * (1 - actAlpha * 0.84))
				outerRing.Size = UDim2.fromOffset(math.floor(ringContract), math.floor(ringContract))
				midRing.Size = UDim2.fromOffset(math.floor(ringContract * 0.76), math.floor(ringContract * 0.76))
				innerRing.Size = UDim2.fromOffset(math.floor(ringContract * 0.54), math.floor(ringContract * 0.54))
				if outerRingStroke then
					outerRingStroke.Transparency = 0
				end

				if elapsed >= 2.07 and coreFlash.BackgroundTransparency > 0.98 then
					coreFlash.BackgroundColor3 = palette.flash
					TweenService:Create(coreFlash, TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						BackgroundTransparency = 0,
					}):Play()
				end

				for idx, entry in ipairs(orbitEntries) do
					if entry.model.Parent then
						local ang = entry.baseAngle + orbitAngleAccum
						local jitter = Vector3.new((math.random() - 0.5) * 0.22 * actAlpha, (math.random() - 0.5) * 0.22 * actAlpha, (math.random() - 0.5) * 0.22 * actAlpha)
						local pos = Vector3.new(math.cos(ang) * radius, math.sin(elapsed * 18 + idx) * 0.14, math.sin(ang) * radius) + jitter
						-- Stay strictly straight upright even at critical mass!
						entry.model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, orbitAngleAccum * 1.8, 0) * entry.rel)
						ModelFactory.animateTierAccents(entry.model, elapsed)
					end
				end

				if elapsed >= 2.55 then
					currentPhase = "ACT3"
					card.Position = UDim2.fromScale(0.5, 0.5)
					phaseLabel.Text = ""
					coreFlash.BackgroundTransparency = 0
					if chargeSnd and chargeSnd.Parent then
						TweenService:Create(chargeSnd, TweenInfo.new(0.07), { Volume = 0 }):Play()
					end
					if humSnd and humSnd.Parent then
						TweenService:Create(humSnd, TweenInfo.new(0.07), { Volume = 0 }):Play()
					end
				end
			elseif currentPhase == "ACT3" then
				if elapsed >= 2.82 and serverDone then
					currentPhase = "ACT4"
					for _, entry in ipairs(orbitEntries) do
						if entry.model.Parent then
							entry.model:Destroy()
						end
					end
					table.clear(orbitEntries)
					outerRing.Visible = false
					midRing.Visible = false
					innerRing.Visible = false
					chargeTrack.Visible = false
					chargeBarText.Visible = false
					resultDetails.Visible = true

					local res = serverRes
					if res and res.ok and res.result then
						local r = res.result
						local fDef = GameConfig.FindsById[r.findId]
						local fName = if fDef then fDef.name else tostring(r.findId)
						local tMut = GameConfig.MUTATIONS[r.targetMutationId] or GameConfig.MUTATIONS.Normal
						local tPal = FUSION_PALETTES[r.targetMutationId] or palette
						if r.succeeded and r.find then
							revealSucceeded = true
							if orbitWorld.Parent then
								orbitWorld:Destroy()
							end
							if orbitCam.Parent then
								orbitCam:Destroy()
							end
							local okF, model, framedCam, basePivot = pcall(function()
								return ModelFactory.frameModelInViewport(vp, r.findId, r.targetMutationId, 0)
							end)
							if okF and model and basePivot then
								postSpinModel = model
								postSpinBasePivot = basePivot
							end
							local activeCam = if framedCam and framedCam:IsA("Camera") then framedCam else vp.CurrentCamera
							if activeCam and activeCam:IsA("Camera") then
								local targetFov = math.clamp(activeCam.FieldOfView, 34, 44)
								activeCam.FieldOfView = 64
								TweenService:Create(activeCam, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
									FieldOfView = targetFov,
								}):Play()
							end

							local mutPitch = if r.targetMutationId == "Prismatic"
								then 1.22
								elseif r.targetMutationId == "Crystalline" then 1.14
								elseif r.targetMutationId == "Molten" then 0.90
								elseif r.targetMutationId == "Void" then 0.82
								elseif r.targetMutationId == "Golden" then 1.02
								else 1.0
							playFusionAudio(audioFolder, "RevealBig", FUSION_SFX_REVEAL_BIG, 0.48, 1.0, false, nil)
							playFusionAudio(audioFolder, "RevealMut", FUSION_SFX_MUTATION, 0.56, mutPitch, false, 0.06)
							if r.targetMutationId == "Golden" or r.targetMutationId == "Crystalline" then
								playFusionAudio(audioFolder, "RevealRare", FUSION_SFX_RARE, 0.55, 1.04, false, nil)
								playFusionAudio(audioFolder, "RevealChime", FUSION_SFX_CHIME, 0.46, 1.10, false, 0.08)
							elseif r.targetMutationId == "Molten" or r.targetMutationId == "Void" or r.targetMutationId == "Prismatic" then
								playFusionAudio(audioFolder, "RevealJackpot", FUSION_SFX_JACKPOT, 0.64, 1.05, false, nil)
								playFusionAudio(audioFolder, "RevealFanfare", FUSION_SFX_FANFARE, 0.64, if r.targetMutationId == "Prismatic" then 1.08 else 1.0, false, 0.05)
								playFusionAudio(audioFolder, "RevealBling", FUSION_SFX_BLING, 0.52, 1.12, false, 0.18)
							end

							-- Exaggerated celebratory aura, sunburst rays, triple shockwaves & sparks!
							raysSpinSpeed = 48
							haloOuter.BackgroundColor3 = tPal.secondary
							haloOuter.BackgroundTransparency = 0.52
							haloMid.BackgroundColor3 = tPal.primary
							haloMid.BackgroundTransparency = 0.30
							haloCore.BackgroundColor3 = tPal.core
							haloCore.BackgroundTransparency = 0.14
							auraPulseScale.Scale = 1.48
							TweenService:Create(auraPulseScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
								Scale = 1.16,
							}):Play()
							for _, eg in ipairs(edgeVignettes) do
								eg.BackgroundColor3 = tPal.primary
								eg.BackgroundTransparency = 0.24
							end
							for rIdx, ray in ipairs(fusionRays) do
								ray.BackgroundColor3 = if rIdx % 2 == 0 then tPal.ray else tPal.core
								ray.BackgroundTransparency = 0.24
							end

							coreFlash.BackgroundColor3 = tPal.flash
							coreFlash.BackgroundTransparency = 0
							TweenService:Create(coreFlash, TweenInfo.new(0.60, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
								BackgroundTransparency = 1,
							}):Play()

							spawnFusionShockwaves(tPal.core, tPal.primary, 3)
							spawnFusionSparks(tPal.primary, tPal.secondary, tPal.core, tPal.rainbow == true, 28)

							phaseLabel.Text = "FUSION SUCCESS!"
							phaseLabel.TextColor3 = tPal.primary
							local szDef = DrillMath.getSizeDef(r.find.sizeId)
							resultTitle.Text = string.format("[%s] %s (%s)", tMut.name, fName, szDef.name)
							resultTitle.TextColor3 = tPal.primary
							resultSub.Text = string.format("+$%s/s  •  %s", DrillMath.formatNumber(r.cashPerSec or 0), DrillMath.formatWeight(r.find.weightKg))
							resultSub.TextColor3 = Color3.fromRGB(145, 255, 165)
						else
							revealSucceeded = false
							isRainbowPalette = false
							orbitCam.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, 9.5), Vector3.new(0, 0, 0))
							local okS, shatterModel = pcall(ModelFactory.buildFindModel, opts.findId, opts.srcMutId, CFrame.new())
							if okS and shatterModel and shatterModel:IsA("Model") then
								pcall(function()
									local _, sz = shatterModel:GetBoundingBox()
									local maxDim = math.max(sz.X, sz.Y, sz.Z, 0.1)
									shatterModel:ScaleTo(math.clamp(shatterModel:GetScale() * (3.4 / maxDim), 0.1, 14))
								end)
								local bbCF = shatterModel:GetBoundingBox()
								local pivCF = shatterModel:GetPivot()
								-- Keep shatter model upright!
								shatterModel:PivotTo(CFrame.new(bbCF.Position):ToObjectSpace(pivCF))
								shatterModel.Parent = orbitWorld
								local centerPos = shatterModel:GetBoundingBox().Position
								for _, part in ipairs(shatterModel:GetDescendants()) do
									if part:IsA("BasePart") then
										part.Anchored = true
										part.CanCollide = false
										local dir = part.Position - centerPos
										if dir.Magnitude < 0.05 then
											dir = Vector3.new((math.random() - 0.5) * 2, math.random() * 1.4, (math.random() - 0.5) * 2)
										end
										dir = dir.Unit + Vector3.new((math.random() - 0.5) * 0.85, 0.25 + math.random() * 0.65, (math.random() - 0.5) * 0.85)
										table.insert(shatterPieces, {
											part = part,
											startCF = part.CFrame,
											startTrans = part.Transparency,
											vel = dir.Unit * (6.5 + math.random() * 7.5),
											rotSpeed = Vector3.new((math.random() - 0.5) * 14, (math.random() - 0.5) * 14, (math.random() - 0.5) * 14),
										})
									end
								end
							end

							playFusionAudio(audioFolder, "ShatterMain", FUSION_SFX_SHATTER, 0.60, 1.0, false, nil)
							playFusionAudio(audioFolder, "ShatterCrack", FUSION_SFX_CRACK, 0.40, 0.92, false, nil)
							playFusionAudio(audioFolder, "PowerDown", FUSION_SFX_POWER_DOWN, 0.56, 0.95, false, 0.08)
							playFusionAudio(audioFolder, "ElecFail", FUSION_SFX_ELEC_FAIL, 0.38, 0.90, false, 0.16)

							local failRed = Color3.fromRGB(255, 42, 42)
							local failDark = Color3.fromRGB(165, 16, 22)
							overlay.BackgroundColor3 = Color3.fromRGB(40, 6, 8)
							haloOuter.BackgroundColor3 = failDark
							haloMid.BackgroundColor3 = failRed
							haloCore.BackgroundColor3 = Color3.fromRGB(255, 130, 110)
							raysSpinSpeed = 12
							for _, ray in ipairs(fusionRays) do
								ray.BackgroundColor3 = failRed
								ray.BackgroundTransparency = 0.55
							end
							for _, eg in ipairs(edgeVignettes) do
								eg.BackgroundColor3 = failRed
								eg.BackgroundTransparency = 0.22
							end
							spawnFusionShockwaves(failRed, failDark, 2)
							spawnFusionSparks(failRed, Color3.fromRGB(255, 128, 52), failDark, false, 20)

							coreFlash.BackgroundColor3 = failRed
							coreFlash.BackgroundTransparency = 0.06
							TweenService:Create(coreFlash, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
								BackgroundTransparency = 1,
							}):Play()
							shatterShakeRemain = 0.45

							phaseLabel.Text = "FUSION SHATTERED!"
							phaseLabel.TextColor3 = failRed
							resultTitle.Text = string.format("%d Copies Lost (%d%% Chance)", r.copiesUsed or opts.copiesCount, math.floor((r.chance or 0) * 100 + 0.5))
							resultTitle.TextColor3 = Color3.fromRGB(255, 86, 86)
							resultSub.Text = "Tip: Use 5 copies for a 100% guarantee!"
							resultSub.TextColor3 = Color3.fromRGB(235, 220, 220)
							local btnLbl = dismissBtn:FindFirstChild("BtnLabel") :: TextLabel?
							if btnLbl then
								btnLbl.Text = "TRY AGAIN"
							end
						end
					else
						revealSucceeded = false
						playFusionAudio(audioFolder, "PowerDownErr", FUSION_SFX_POWER_DOWN, 0.45, 0.90, false, nil)
						coreFlash.BackgroundTransparency = 1
						phaseLabel.Text = "FUSION CANCELLED"
						phaseLabel.TextColor3 = UiKit.Colors.Danger
						resultTitle.Text = tostring((res and res.message) or "Unable to complete fusion")
						resultTitle.TextColor3 = UiKit.Colors.Danger
						resultSub.Text = "No items were consumed"
						local btnLbl = dismissBtn:FindFirstChild("BtnLabel") :: TextLabel?
						if btnLbl then
							btnLbl.Text = "CLOSE"
						end
					end

					resultDetails.Position = UDim2.new(0.5, 0, 0, 396)
					local resScale = Instance.new("UIScale")
					resScale.Scale = 0.5
					resScale.Parent = resultDetails
					TweenService:Create(resScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
						Scale = 1.0,
					}):Play()

					task.delay(0.6, function()
						if overlay.Parent then
							canBackdropDismiss = true
						end
					end)
				end
			elseif currentPhase == "ACT4" then
				postElapsed += dt
				if revealSucceeded then
					auraPulseScale.Scale = 1.16 + math.sin(postElapsed * 4.2) * 0.05
				end
				if postSpinModel and postSpinModel.Parent and postSpinBasePivot then
					postSpinModel:PivotTo(CFrame.Angles(0, postElapsed * 1.45, 0) * postSpinBasePivot)
					ModelFactory.animateTierAccents(postSpinModel, postElapsed)
				end
				if #shatterPieces > 0 then
					local fadeT = math.clamp(postElapsed / 0.75, 0, 1)
					for _, sp in ipairs(shatterPieces) do
						if sp.part.Parent then
							local offset = sp.vel * postElapsed + Vector3.new(0, -5 * postElapsed * postElapsed, 0)
							local rot = CFrame.Angles(sp.rotSpeed.X * postElapsed, sp.rotSpeed.Y * postElapsed, sp.rotSpeed.Z * postElapsed)
							sp.part.CFrame = (sp.startCF + offset) * rot
							sp.part.Transparency = sp.startTrans + (1 - sp.startTrans) * fadeT
						end
					end
				end
				if shatterShakeRemain > 0 then
					shatterShakeRemain = math.max(0, shatterShakeRemain - dt)
					local amp = (shatterShakeRemain / 0.45) * 14
					card.Position = UDim2.new(0.5, math.round((math.random() - 0.5) * 2 * amp), 0.5, math.round((math.random() - 0.5) * 2 * amp))
					if shatterShakeRemain <= 0 then
						card.Position = UDim2.fromScale(0.5, 0.5)
					end
				end
			end
		end)
	end

	local refresh: (state: { [string]: any }) -> ()

	local INDEX_STAGE_ATMOSPHERE: { [string]: { override: Color3?, border: Color3?, rainbow: boolean? } } = {
		Normal = { override = nil, border = nil },
		Golden = { override = Color3.fromRGB(255, 198, 22), border = Color3.fromRGB(255, 240, 100) },
		Crystalline = { override = Color3.fromRGB(36, 224, 255), border = Color3.fromRGB(150, 250, 255) },
		Molten = { override = Color3.fromRGB(255, 88, 16), border = Color3.fromRGB(255, 178, 68) },
		Void = { override = Color3.fromRGB(162, 36, 255), border = Color3.fromRGB(230, 134, 255) },
		Prismatic = { override = Color3.fromRGB(255, 96, 220), border = Color3.fromRGB(255, 232, 128), rainbow = true },
	}

	local INDEX_MUTATION_ENTRIES: { { id: string, label: string, grad: ColorSequence, rot: number, lip: Color3 } } = {
		{
			id = "Normal",
			label = "Standard",
			grad = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(224, 232, 246)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(158, 172, 198)),
			}),
			rot = 90,
			lip = Color3.fromRGB(122, 136, 162),
		},
		{
			id = "Golden",
			label = "Golden",
			grad = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 252, 108)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 192, 16)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 92, 0)),
			}),
			rot = 90,
			lip = Color3.fromRGB(168, 68, 0),
		},
		{
			id = "Crystalline",
			label = "Crystalline",
			grad = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(174, 255, 255)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(32, 224, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 114, 228)),
			}),
			rot = 90,
			lip = Color3.fromRGB(6, 78, 176),
		},
		{
			id = "Molten",
			label = "Molten",
			grad = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 68)),
				ColorSequenceKeypoint.new(0.48, Color3.fromRGB(255, 88, 14)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 16, 8)),
			}),
			rot = 90,
			lip = Color3.fromRGB(142, 10, 4),
		},
		{
			id = "Void",
			label = "Void",
			grad = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(238, 118, 255)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(158, 28, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(68, 6, 174)),
			}),
			rot = 90,
			lip = Color3.fromRGB(46, 4, 128),
		},
		{
			id = "Prismatic",
			label = "Prismatic",
			grad = ColorSequence.new({
				ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 76, 186)),
				ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 232, 66)),
				ColorSequenceKeypoint.new(0.50, Color3.fromRGB(64, 255, 192)),
				ColorSequenceKeypoint.new(0.75, Color3.fromRGB(84, 162, 255)),
				ColorSequenceKeypoint.new(1.00, Color3.fromRGB(222, 86, 255)),
			}),
			rot = 25,
			lip = Color3.fromRGB(148, 42, 196),
		},
	}

	local function stopIndexConnections()
		indexRenderToken += 1
		isDraggingIndexModel = false
		if indexScrollConn then
			indexScrollConn:Disconnect()
			indexScrollConn = nil
		end
		for _, conn in ipairs(indexInspectorConns) do
			conn:Disconnect()
		end
		table.clear(indexInspectorConns)
	end

	local shopPreviewEntries: { { model: Model, baseTilt: CFrame, phase: number } } = {}
	local shopPreviewConn: RBXScriptConnection? = nil
	local shopPreviewElapsed = 0

	local function stopMuseumConnections()
		museumRenderToken += 1
		if museumInspectorConn then
			museumInspectorConn:Disconnect()
			museumInspectorConn = nil
		end
		if museumScrollConn then
			museumScrollConn:Disconnect()
			museumScrollConn = nil
		end
	end

	local function stopFusionConnections()
		fusionRenderToken += 1
		if fusionPreviewConn then
			fusionPreviewConn:Disconnect()
			fusionPreviewConn = nil
		end
		if fusionScrollConn then
			fusionScrollConn:Disconnect()
			fusionScrollConn = nil
		end
		if not isFusing then
			closeFusionConfirm()
			cleanupFusionCinematic()
		end
	end

	local bitShopCanvasY = 0
	local bitShopScrollConn: RBXScriptConnection? = nil
	local bitShopWasNarrow: boolean? = nil
	local renderBitShop: (state: { [string]: any }) -> ()
	local quarryCanvasY = 0
	local quarryScrollConn: RBXScriptConnection? = nil
	local quarryPreviewEntries: { { model: Model, basePivot: CFrame, phase: number } } = {}
	local quarryPreviewConn: RBXScriptConnection? = nil
	local quarryPreviewElapsed = 0

	local function stopBitShopScroll()
		if bitShopScrollConn then
			bitShopScrollConn:Disconnect()
			bitShopScrollConn = nil
		end
	end

	local function stopQuarryPreviews()
		if quarryScrollConn then
			quarryScrollConn:Disconnect()
			quarryScrollConn = nil
		end
		if quarryPreviewConn then
			quarryPreviewConn:Disconnect()
			quarryPreviewConn = nil
		end
		table.clear(quarryPreviewEntries)
	end

	local function stopShopPreviews()
		stopMuseumConnections()
		stopFusionConnections()
		stopIndexConnections()
		stopBitShopScroll()
		stopQuarryPreviews()
		if shopPreviewConn then
			shopPreviewConn:Disconnect()
			shopPreviewConn = nil
		end
		table.clear(shopPreviewEntries)
	end

	backdrop.Destroying:Connect(function()
		closeFusionConfirm()
		cleanupFusionCinematic()
		stopShopPreviews()
	end)

	local function close()
		isFusing = false
		fusionSessionToken += 1
		closeFusionConfirm()
		cleanupFusionCinematic()
		stopShopPreviews()
		table.clear(selectedFusionUids)
		fusionLockedKey = nil
		lastFusionBanner = nil
		lastFusionResultModel = nil
		fusionSearchText = ""
		fusionMatchingOnly = false
		fusionCanvasY = 0
		selectedIndexFindId = nil
		selectedIndexMut = "Normal"
		indexSearchText = ""
		indexCanvasY = 0
		isDraggingIndexModel = false
		indexDragSuppressUntil = 0
		local wasOpen = backdrop.Visible
		activeTab = nil
		bitShopWasNarrow = nil
		museumLastSig = nil
		backdrop.Visible = false
		raritySidebar.Visible = false
		if wasOpen and actions.onModalVisibilityChanged then
			actions.onModalVisibilityChanged(false)
		end
	end
	closeBtn.Activated:Connect(close)
	backdrop.Activated:Connect(function()
		if isFusing or isDraggingIndexModel or os.clock() < indexDragSuppressUntil then
			return
		end
		close()
	end)

	local BIT_SHOP_WIDE_WIDTH = 1080
	local BIT_SHOP_NARROW_WIDTH = 520
	local BIT_SHOP_NARROW_HEIGHT = 560
	local BIT_SHOP_STD_COLS_WIDE = 4
	local BIT_SHOP_COLS_NARROW = 2
	local BIT_SHOP_STD_CARD_H = 148
	local BIT_SHOP_SPC_CARD_H = 152
	local BIT_SHOP_GRID_GAP = 8
	local BIT_SHOP_TOP_ROW_H = 38
	local BIT_SHOP_SPC_HEADER_H = 22
	local BIT_SHOP_SECTION_GAP = 8

	local function getBitShopLayoutMetrics(isNarrow: boolean): (number, number, number, number, number, number)
		local stdCount = 0
		local spcCount = 0
		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			if bitDef.isSpecial then
				spcCount += 1
			else
				stdCount += 1
			end
		end
		local stdCols = if isNarrow then BIT_SHOP_COLS_NARROW else BIT_SHOP_STD_COLS_WIDE
		local spcCols = if spcCount == 0 then 0 elseif isNarrow then BIT_SHOP_COLS_NARROW else math.min(4, spcCount)
		local stdRows = math.max(1, math.ceil(stdCount / stdCols))
		local spcRows = if spcCount > 0 then math.ceil(spcCount / spcCols) else 0
		local stdH = stdRows * BIT_SHOP_STD_CARD_H + math.max(0, stdRows - 1) * BIT_SHOP_GRID_GAP
		local spcH = if spcRows > 0 then (spcRows * BIT_SHOP_SPC_CARD_H + math.max(0, spcRows - 1) * BIT_SHOP_GRID_GAP) else 0
		if isNarrow then
			return BIT_SHOP_NARROW_WIDTH, BIT_SHOP_NARROW_HEIGHT, stdCols, spcCols, stdH, spcH
		end
		local spcSectionH = if spcH > 0 then (BIT_SHOP_SECTION_GAP + BIT_SHOP_SPC_HEADER_H + BIT_SHOP_SECTION_GAP + spcH) else 0
		local bodyInnerH = 6 + BIT_SHOP_TOP_ROW_H + BIT_SHOP_SECTION_GAP + stdH + spcSectionH + 6
		local totalH = 68 + bodyInnerH
		return BIT_SHOP_WIDE_WIDTH, totalH, stdCols, spcCols, stdH, spcH
	end

	local function applyModalResponsiveLayout(vp: Vector2?)
		local size = vp or UiKit.getViewportSize()
		local topInset = UiKit.getSafeTopInset()
		local isNarrow = size.X < 640
		local availH = math.max(220, (size.Y - topInset - 18) * 0.88)

		if activeTab == "Index" then
			local idxW, idxH = 960, 575
			shell.Size = UDim2.fromOffset(idxW, idxH)
			local availW = size.X * (if isNarrow then 0.96 else 0.90)
			local idxAvailH = math.max(220, (size.Y - topInset - 14) * 0.90)
			local s = math.clamp(math.min(availW / idxW, idxAvailH / idxH), 0.38, 1.12)
			targetModalScale = s
			shellScale.Scale = s
			shell.Position = UDim2.new(0.5, 0, 0.5, math.floor(topInset * 0.2))
		elseif activeTab == "BitShop" then
			local shopW, shopH = getBitShopLayoutMetrics(isNarrow)
			shell.Size = UDim2.fromOffset(shopW, shopH)
			local availW = size.X * 0.94
			local shopAvailH = math.max(220, (size.Y - topInset - 14) * 0.92)
			local s = math.clamp(math.min(availW / shopW, shopAvailH / shopH), if isNarrow then 0.44 else 0.38, 1.12)
			targetModalScale = s
			shellScale.Scale = s
			shell.Position = UDim2.new(0.5, 0, 0.5, math.floor(topInset * 0.2))
			if backdrop.Visible and lastState ~= nil and bitShopWasNarrow ~= nil and bitShopWasNarrow ~= isNarrow then
				local stateSnapshot = lastState
				task.defer(function()
					if activeTab == "BitShop" and backdrop.Visible and lastState ~= nil and bitShopWasNarrow ~= isNarrow then
						stopShopPreviews()
						clearChildren(body)
						renderBitShop(stateSnapshot)
					end
				end)
			end
		elseif activeTab == "Museum" then
			local musW, musH = 820, 515
			shell.Size = UDim2.fromOffset(musW, musH)
			local availW = size.X * (if isNarrow then 0.96 else 0.88)
			local musAvailH = math.max(220, (size.Y - topInset - 14) * 0.90)
			local s = math.clamp(math.min(availW / musW, musAvailH / musH), 0.38, 1.12)
			targetModalScale = s
			shellScale.Scale = s
			shell.Position = UDim2.new(0.5, 0, 0.5, math.floor(topInset * 0.2))
		elseif activeTab == "Fusion" then
			local fusW, fusH = 820, 515
			shell.Size = UDim2.fromOffset(fusW, fusH)
			local availW = size.X * (if isNarrow then 0.96 else 0.88)
			local fusAvailH = math.max(220, (size.Y - topInset - 14) * 0.90)
			local s = math.clamp(math.min(availW / fusW, fusAvailH / fusH), 0.38, 1.12)
			targetModalScale = s
			shellScale.Scale = s
			shell.Position = UDim2.new(0.5, 0, 0.5, math.floor(topInset * 0.2))
		else
			shell.Size = UDim2.fromOffset(540, 495)
			local availW = size.X * (if isNarrow then 0.90 else 0.70)
			local s = math.clamp(math.min(availW / 540, availH / 495), 0.48, 1.12)
			targetModalScale = s
			shellScale.Scale = s
			shell.Position = UDim2.new(0.5, 0, 0.5, math.floor(topInset * 0.2))
		end
	end

	UiKit.bindResponsive(shell, applyModalResponsiveLayout)

	local function setHeader(tabId: string, titleText: string, subtitleText: string)
		local cfg = TAB_CONFIGS[tabId] or TAB_CONFIGS.Store
		UiKit.applyPreset(header, cfg.gradient)
		window.BackgroundTransparency = cfg.windowTransparency

		clearChildren(headerIconHolder)
		cfg.icon(headerIconHolder)

		titleLbl.Text = titleText
		subtitlePill.Visible = subtitleText ~= ""
		subtitleLbl.Text = subtitleText

		local isIndex = (tabId == "Index")
		local isBitShop = (tabId == "BitShop")
		local isBitShopWide = isBitShop and (UiKit.getViewportSize().X >= 640)
		local isMuseum = (tabId == "Museum")
		local isFusion = (tabId == "Fusion")
		raritySidebar.Visible = false
		if isBitShopWide or isIndex or isMuseum or isFusion then
			body.ScrollingEnabled = false
			body.ScrollBarThickness = 0
			body.AutomaticCanvasSize = Enum.AutomaticSize.None
			body.CanvasSize = UDim2.new(0, 0, 0, 0)
			body.CanvasPosition = Vector2.zero
			bodyPadding.PaddingTop = UDim.new(0, 6)
			bodyPadding.PaddingRight = UDim.new(0, 6)
			bodyPadding.PaddingBottom = UDim.new(0, 6)
			bodyPadding.PaddingLeft = UDim.new(0, 6)
			layout.Padding = UDim.new(0, if isBitShop then BIT_SHOP_SECTION_GAP else 8)
		else
			body.ScrollingEnabled = true
			body.ScrollBarThickness = 6
			body.AutomaticCanvasSize = Enum.AutomaticSize.Y
			body.CanvasSize = UDim2.new()
			bodyPadding.PaddingTop = UDim.new(0, 6)
			bodyPadding.PaddingRight = UDim.new(0, 8)
			bodyPadding.PaddingBottom = UDim.new(0, 10)
			bodyPadding.PaddingLeft = UDim.new(0, 4)
			layout.Padding = UDim.new(0, if isBitShop then BIT_SHOP_SECTION_GAP else 9)
		end
		applyModalResponsiveLayout()
	end

	-- =========================================================================
	-- 1. BUY / DRILL BIT SHOP
	-- =========================================================================
	renderBitShop = function(state: { [string]: any })
		local profile = state.profile
		local shop = state.shop or { stock = {}, secondsLeft = 0 }
		local isNarrow = UiKit.getViewportSize().X < 640
		bitShopWasNarrow = isNarrow
		setHeader("BitShop", "Buy Bits", "Restock " .. formatTimer(shop.secondsLeft or 0))

		local autoBestOn = profile.autoEquipBestBit ~= false
		local inStockCount = 0
		local totalLimited = 0
		local hasHighTierStock = false
		local hasSpecialStock = false
		local specialInStockCount = 0
		local specialTotalCount = 0
		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			if not bitDef.infinite then
				totalLimited += 1
				if bitDef.isSpecial then
					specialTotalCount += 1
				end
				local sc = (shop.stock and shop.stock[bitDef.id]) or 0
				if sc > 0 then
					inStockCount += 1
					if bitDef.isSpecial then
						hasSpecialStock = true
						specialInStockCount += 1
					end
					if bitDef.order >= 5 or bitDef.isSpecial == true then
						hasHighTierStock = true
					end
				end
			end
		end

		local topRow = UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, BIT_SHOP_TOP_ROW_H),
			color = UiKit.Colors.CardTint,
			radius = 3,
			strokeThickness = 2.4,
			parent = body,
		})
		topRow.LayoutOrder = 1
		UiKit.makeLabel({
			size = UDim2.new(1, if isNarrow then -238 else -264, 1, 0),
			position = UDim2.fromOffset(10, 0),
			text = if hasSpecialStock
				then string.format("%d/%d In Stock • SPECIAL IN STOCK!", inStockCount, totalLimited)
				elseif hasHighTierStock then string.format("%d/%d In Stock • High-Tier!", inStockCount, totalLimited)
				else string.format("%d/%d In Stock • Restocks 4:00", inStockCount, totalLimited),
			color = if hasSpecialStock
				then Color3.fromRGB(255, 240, 96)
				elseif hasHighTierStock then UiKit.Colors.Gold
				else UiKit.Colors.TextMuted,
			fontFace = UiKit.Fonts.Heavy,
			textSize = if isNarrow then 12 else 14,
			alignX = Enum.TextXAlignment.Left,
			textStroke = hasHighTierStock or hasSpecialStock,
			textStrokeThickness = 1.8,
			truncate = true,
			parent = topRow,
		})
		local autoBestBtn = UiKit.makeButton({
			name = "AutoBestBtn",
			size = if isNarrow then UDim2.fromOffset(114, 26) else UDim2.fromOffset(126, 28),
			position = if isNarrow then UDim2.new(1, -120, 0.5, 0) else UDim2.new(1, -134, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			text = if autoBestOn then "Auto-Best: ON" else "Auto-Best: OFF",
			gradient = if autoBestOn then UiKit.Gradients.Green else UiKit.Gradients.Grey,
			textSize = if isNarrow then 10 else 11,
			radius = 3,
			strokeThickness = 2.2,
			parent = topRow,
		})
		autoBestBtn.Activated:Connect(function()
			actions.meta({ action = "ToggleAutoEquipBestBit" })
		end)
		local restockBtn = UiKit.makeButton({
			size = if isNarrow then UDim2.fromOffset(110, 26) else UDim2.fromOffset(122, 28),
			position = UDim2.new(1, -6, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			text = "Restock Now",
			gradient = UiKit.Gradients.Purple,
			textSize = if isNarrow then 11 else 12,
			radius = 3,
			strokeThickness = 2.2,
			parent = topRow,
		})
		restockBtn.Activated:Connect(function()
			actions.meta({ action = "PromptProduct", key = "ForceRestock" })
		end)

		local standardBits: { GameConfig.DrillBitDef } = {}
		local specialBits: { GameConfig.DrillBitDef } = {}
		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			if bitDef.isSpecial then
				table.insert(specialBits, bitDef)
			else
				table.insert(standardBits, bitDef)
			end
		end

		stopBitShopScroll()
		local BIT_TIER_STYLES: { [number]: ExaggeratedTierStyle } = {
			[1] = {
				top = Color3.fromRGB(252, 254, 255),
				mid = Color3.fromRGB(214, 224, 240),
				bottom = Color3.fromRGB(148, 162, 188),
				glow = Color3.fromRGB(255, 255, 255),
				stroke = Color3.fromRGB(255, 255, 255),
			},
			[2] = {
				top = Color3.fromRGB(118, 255, 108),
				mid = Color3.fromRGB(36, 214, 78),
				bottom = Color3.fromRGB(10, 122, 42),
				glow = Color3.fromRGB(184, 255, 172),
				stroke = Color3.fromRGB(108, 255, 134),
			},
			[3] = {
				top = Color3.fromRGB(102, 224, 255),
				mid = Color3.fromRGB(30, 148, 255),
				bottom = Color3.fromRGB(14, 62, 196),
				glow = Color3.fromRGB(174, 240, 255),
				stroke = Color3.fromRGB(96, 208, 255),
			},
			[4] = {
				top = Color3.fromRGB(168, 255, 255),
				mid = Color3.fromRGB(22, 220, 255),
				bottom = Color3.fromRGB(10, 102, 204),
				glow = Color3.fromRGB(214, 255, 255),
				stroke = Color3.fromRGB(132, 246, 255),
			},
			[5] = {
				top = Color3.fromRGB(236, 122, 255),
				mid = Color3.fromRGB(172, 44, 255),
				bottom = Color3.fromRGB(84, 14, 178),
				glow = Color3.fromRGB(246, 188, 255),
				stroke = Color3.fromRGB(224, 124, 255),
			},
			[6] = {
				top = Color3.fromRGB(255, 248, 96),
				mid = Color3.fromRGB(255, 176, 18),
				bottom = Color3.fromRGB(204, 82, 4),
				glow = Color3.fromRGB(255, 254, 184),
				stroke = Color3.fromRGB(255, 228, 76),
			},
			[7] = {
				top = Color3.fromRGB(112, 255, 246),
				mid = Color3.fromRGB(12, 214, 204),
				bottom = Color3.fromRGB(8, 74, 102),
				glow = Color3.fromRGB(190, 255, 250),
				stroke = Color3.fromRGB(96, 255, 244),
			},
			[8] = {
				top = Color3.fromRGB(255, 114, 174),
				mid = Color3.fromRGB(250, 26, 98),
				bottom = Color3.fromRGB(136, 8, 56),
				glow = Color3.fromRGB(255, 192, 218),
				stroke = Color3.fromRGB(255, 108, 158),
			},
		}

		local function getBitTierStyle(bitDef: GameConfig.DrillBitDef): (ExaggeratedTierStyle, boolean)
			if bitDef.isSpecial then
				local lid = string.lower(bitDef.id)
				if string.find(lid, "prismatic") then
					return {
						top = Color3.fromRGB(255, 86, 192),
						mid = Color3.fromRGB(72, 255, 200),
						bottom = Color3.fromRGB(168, 84, 255),
						glow = Color3.fromRGB(255, 255, 255),
						stroke = Color3.fromRGB(255, 228, 120),
					}, true
				elseif string.find(lid, "titan") then
					return {
						top = Color3.fromRGB(255, 252, 128),
						mid = Color3.fromRGB(255, 194, 20),
						bottom = Color3.fromRGB(194, 88, 4),
						glow = Color3.fromRGB(255, 255, 200),
						stroke = Color3.fromRGB(255, 236, 92),
					}, false
				elseif string.find(lid, "deep") then
					return {
						top = Color3.fromRGB(255, 214, 68),
						mid = Color3.fromRGB(255, 78, 16),
						bottom = Color3.fromRGB(178, 12, 8),
						glow = Color3.fromRGB(255, 224, 148),
						stroke = Color3.fromRGB(255, 168, 56),
					}, false
				end
				return getExaggeratedTierStyle(nil, bitDef.color), false
			end
			return BIT_TIER_STYLES[bitDef.order] or getExaggeratedTierStyle(nil, bitDef.color), false
		end

		local function dimColor(c: Color3): Color3
			return c:Lerp(Color3.fromRGB(36, 40, 48), 0.78)
		end

		local function buildBitCard(parent: Instance, bitDef: GameConfig.DrillBitDef, isSpecialRow: boolean)
			local stockCount = (shop.stock and shop.stock[bitDef.id]) or 0
			local owned = if bitDef.infinite then 999 else (profile.bits[bitDef.id] or 0)
			local isEquipped = profile.equippedBitId == bitDef.id
			local isSoldOut = (not bitDef.infinite) and stockCount == 0
			local isInStockLimited = (not bitDef.infinite) and stockCount > 0
			local isHighTier = bitDef.order >= 5 or bitDef.isSpecial == true
			local isDimmed = isSoldOut and not isEquipped
			local tierStyle, isRainbow = getBitTierStyle(bitDef)
			local cardH = if isSpecialRow then BIT_SHOP_SPC_CARD_H else BIT_SHOP_STD_CARD_H

			local function gradColor(c: Color3): Color3
				return if isDimmed then dimColor(c) else c
			end

			local cardStroke: Color3
			local cardStrokeW: number
			if isEquipped then
				cardStroke = UiKit.Colors.Cash
				cardStrokeW = 3.6
			elseif isDimmed then
				cardStroke = Color3.fromRGB(26, 28, 34)
				cardStrokeW = 2.0
			elseif isInStockLimited and bitDef.isSpecial then
				cardStroke = Color3.fromRGB(255, 242, 110)
				cardStrokeW = 3.8
			elseif isInStockLimited and isHighTier then
				cardStroke = Color3.fromRGB(255, 232, 108)
				cardStrokeW = 3.6
			else
				cardStroke = tierStyle.stroke
				cardStrokeW = 2.8
			end

			local card = UiKit.makeFrame({
				name = "BitRow_" .. bitDef.id,
				size = UDim2.fromOffset(256, cardH),
				color = Color3.new(1, 1, 1),
				radius = 6,
				strokeColor = cardStroke,
				strokeThickness = cardStrokeW,
				gloss = false,
				parent = parent,
			})
			card.ClipsDescendants = true
			card.LayoutOrder = bitDef.order

			-- Exaggerated vivid tier gradient on In-Stock / Equipped cards; darkened charcoal on Sold-Out
			local bgGrad = Instance.new("UIGradient")
			bgGrad.Name = "TierBgGradient"
			if isRainbow then
				bgGrad.Rotation = 18
				bgGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0.00, gradColor(Color3.fromRGB(255, 76, 186))),
					ColorSequenceKeypoint.new(0.25, gradColor(Color3.fromRGB(255, 234, 68))),
					ColorSequenceKeypoint.new(0.50, gradColor(Color3.fromRGB(64, 255, 192))),
					ColorSequenceKeypoint.new(0.75, gradColor(Color3.fromRGB(84, 164, 255))),
					ColorSequenceKeypoint.new(1.00, gradColor(Color3.fromRGB(218, 84, 255))),
				})
			else
				bgGrad.Rotation = 90
				bgGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, gradColor(tierStyle.top)),
					ColorSequenceKeypoint.new(0.52, gradColor(tierStyle.mid)),
					ColorSequenceKeypoint.new(1, gradColor(tierStyle.bottom)),
				})
			end
			bgGrad.Parent = card

			local gloss = Instance.new("Frame")
			gloss.Name = "TierBgGloss"
			gloss.Size = UDim2.new(1, 0, 0.42, 0)
			gloss.BackgroundColor3 = Color3.new(1, 1, 1)
			gloss.BackgroundTransparency = if isDimmed then 0.92 else 0.78
			gloss.BorderSizePixel = 0
			gloss.ZIndex = 2
			gloss.Parent = card
			local glossGrad = Instance.new("UIGradient")
			glossGrad.Rotation = 90
			glossGrad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.15),
				NumberSequenceKeypoint.new(1, 1),
			})
			glossGrad.Parent = gloss

			-- Top strip: Tier + Owned tag on left, Stock status on right
			local topLeft = Instance.new("Frame")
			topLeft.Name = "TopLeft"
			topLeft.Size = UDim2.new(0.58, -8, 0, 20)
			topLeft.Position = UDim2.fromOffset(8, 6)
			topLeft.BackgroundTransparency = 1
			topLeft.ClipsDescendants = true
			topLeft.ZIndex = 5
			topLeft.Parent = card

			local topLeftLayout = Instance.new("UIListLayout")
			topLeftLayout.FillDirection = Enum.FillDirection.Horizontal
			topLeftLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			topLeftLayout.SortOrder = Enum.SortOrder.LayoutOrder
			topLeftLayout.Padding = UDim.new(0, 6)
			topLeftLayout.Parent = topLeft

			local tierLabelText = if bitDef.isSpecial
				then "SPECIAL"
				else ("Tier " .. tostring(bitDef.order))
			local tierTag = UiKit.makeLabel({
				name = "TierTag",
				size = UDim2.fromOffset(0, 20),
				text = tierLabelText,
				color = if isDimmed
					then Color3.fromRGB(175, 182, 196)
					elseif bitDef.isSpecial then Color3.fromRGB(255, 246, 128)
					else Color3.new(1, 1, 1),
				fontFace = UiKit.Fonts.Heavy,
				textSize = 12,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.0,
				parent = topLeft,
			})
			tierTag.AutomaticSize = Enum.AutomaticSize.X
			tierTag.LayoutOrder = 1
			tierTag.ZIndex = 6

			local ownedText = if isEquipped
				then "• EQUIPPED"
				elseif bitDef.infinite then ""
				elseif owned > 0 then ("• x" .. owned)
				else ""
			if ownedText ~= "" then
				local ownedLbl = UiKit.makeLabel({
					name = "OwnedTag",
					size = UDim2.fromOffset(0, 20),
					text = ownedText,
					color = if isEquipped then Color3.fromRGB(118, 255, 128) else Color3.fromRGB(168, 242, 255),
					fontFace = UiKit.Fonts.Heavy,
					textSize = 11,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.8,
					parent = topLeft,
				})
				ownedLbl.AutomaticSize = Enum.AutomaticSize.X
				ownedLbl.LayoutOrder = 2
				ownedLbl.ZIndex = 6
			end

			local stockText = if bitDef.infinite
				then "Inf Stock"
				elseif stockCount > 0 then ("Stock: " .. stockCount)
				else "Sold Out"
			local stockColor = if bitDef.infinite
				then Color3.fromRGB(162, 255, 174)
				elseif isInStockLimited and (isHighTier or bitDef.isSpecial) then Color3.fromRGB(255, 244, 108)
				elseif isInStockLimited then Color3.fromRGB(128, 255, 138)
				else Color3.fromRGB(255, 118, 118)

			UiKit.makeLabel({
				name = "StockLabel",
				size = UDim2.new(0.42, -8, 0, 20),
				position = UDim2.new(1, -8, 0, 6),
				anchorPoint = Vector2.new(1, 0),
				text = stockText,
				color = stockColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 12,
				alignX = Enum.TextXAlignment.Right,
				textStroke = true,
				textStrokeThickness = 2.0,
				truncate = true,
				parent = card,
			}).ZIndex = 5

			-- Left: Circular radial aura + 72x72 3D spinning drill bit
			local vpGlow = Instance.new("Frame")
			vpGlow.Name = "BitAura"
			vpGlow.Size = UDim2.fromOffset(64, 64)
			vpGlow.Position = UDim2.fromOffset(42, 64)
			vpGlow.AnchorPoint = Vector2.new(0.5, 0.5)
			vpGlow.BackgroundColor3 = if isDimmed then dimColor(tierStyle.glow) else tierStyle.glow
			vpGlow.BackgroundTransparency = if isDimmed
				then 0.86
				elseif isInStockLimited and bitDef.isSpecial then 0.36
				elseif isInStockLimited and isHighTier then 0.44
				else 0.56
			vpGlow.BorderSizePixel = 0
			vpGlow.ZIndex = 2
			vpGlow.Parent = card
			local glowCorner = Instance.new("UICorner")
			glowCorner.CornerRadius = UDim.new(1, 0)
			glowCorner.Parent = vpGlow

			local vp = Instance.new("ViewportFrame")
			vp.Name = "BitViewport"
			vp.Size = UDim2.fromOffset(72, 72)
			vp.Position = UDim2.fromOffset(6, 28)
			vp.BackgroundTransparency = 1
			vp.BorderSizePixel = 0
			vp.Ambient = Color3.fromRGB(215, 220, 232)
			vp.LightColor = Color3.fromRGB(255, 252, 242)
			vp.LightDirection = Vector3.new(-1, -1.2, -1)
			vp.ImageTransparency = if isDimmed then (if owned > 0 then 0.25 else 0.55) else 0
			vp.ZIndex = 4
			vp.Parent = card

			local vpCam = Instance.new("Camera")
			vpCam.FieldOfView = 38
			vpCam.Parent = vp
			vp.CurrentCamera = vpCam

			local baseTilt = CFrame.Angles(math.rad(14), 0, math.rad(-20))
			local bitModel = ModelFactory.buildDrillBitModel(bitDef.id, CFrame.new(), {
				previewMode = true,
				includeVfx = false,
			})
			bitModel.Parent = vp
			bitModel:PivotTo(baseTilt)
			local bcf, bsz = bitModel:GetBoundingBox()
			local maxSpan = math.max(bsz.X, bsz.Y, bsz.Z, 4)
			local camDist = (maxSpan * 0.5) / math.tan(math.rad(19)) * 1.18
			vpCam.CFrame = CFrame.lookAt(Vector3.new(0, bcf.Position.Y, camDist), Vector3.new(0, bcf.Position.Y, 0))
			table.insert(shopPreviewEntries, {
				model = bitModel,
				baseTilt = baseTilt,
				phase = bitDef.order * 0.7,
			})

			-- Right of viewport: Name + Readable Stats
			local infoX = 82
			local infoWOffset = -(infoX + 8)
			local nameColor = if isDimmed and owned == 0 then Color3.fromRGB(188, 194, 206) else UiKit.Colors.TextOnColor
			local statsColor = if isDimmed and owned == 0 then Color3.fromRGB(154, 162, 176) else Color3.new(1, 1, 1)

			local nameLbl = UiKit.makeLabel({
				name = "BitName",
				size = UDim2.new(1, infoWOffset, 0, 24),
				position = UDim2.fromOffset(infoX, 28),
				text = bitDef.name,
				color = nameColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = if isSpecialRow and not isNarrow then 16 elseif isNarrow then 13 else 14,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.2,
				truncate = true,
				parent = card,
			})
			nameLbl.ZIndex = 5

			if isSpecialRow then
				local statsText = string.format(
					"x%.1f Luck • x%.2f Depth • +%d%% Mut",
					bitDef.luckMult,
					bitDef.depthMult,
					math.floor(bitDef.mutationBonus * 100)
				)
				UiKit.makeLabel({
					name = "StatsLine",
					size = UDim2.new(1, infoWOffset, 0, 18),
					position = UDim2.fromOffset(infoX, 53),
					text = statsText,
					color = statsColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = if isNarrow then 11 else 12,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.8,
					truncate = true,
					parent = card,
				}).ZIndex = 5

				local perkText = bitDef.specialTag or bitDef.description
				UiKit.makeLabel({
					name = "SpecialTagLine",
					size = UDim2.new(1, infoWOffset, 0, 20),
					position = UDim2.fromOffset(infoX, 73),
					text = perkText,
					color = if isDimmed and owned == 0
						then Color3.fromRGB(186, 178, 124)
						else Color3.fromRGB(255, 246, 128),
					fontFace = UiKit.Fonts.Heavy,
					textSize = if isNarrow then 11 else 13,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.8,
					truncate = true,
					parent = card,
				}).ZIndex = 5
			else
				local statsLine1 = string.format("x%.1f Luck • x%.2f Depth", bitDef.luckMult, bitDef.depthMult)
				UiKit.makeLabel({
					name = "StatsLine1",
					size = UDim2.new(1, infoWOffset, 0, 18),
					position = UDim2.fromOffset(infoX, 53),
					text = statsLine1,
					color = statsColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = if isNarrow then 11 else 12,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.8,
					truncate = true,
					parent = card,
				}).ZIndex = 5

				local statsLine2 = if bitDef.mutationBonus > 0
					then string.format("+%d%% Mutation Chance", math.floor(bitDef.mutationBonus * 100))
					else "Free Unlimited Starter"
				local statsLine2Color = if bitDef.mutationBonus > 0
					then (if isDimmed and owned == 0 then Color3.fromRGB(172, 166, 136) else Color3.fromRGB(255, 244, 152))
					else (if isEquipped then Color3.fromRGB(224, 255, 228) else Color3.fromRGB(218, 226, 238))
				UiKit.makeLabel({
					name = "StatsLine2",
					size = UDim2.new(1, infoWOffset, 0, 18),
					position = UDim2.fromOffset(infoX, 72),
					text = statsLine2,
					color = statsLine2Color,
					fontFace = UiKit.Fonts.ExtraBold,
					textSize = if isNarrow then 11 else 12,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.8,
					truncate = true,
					parent = card,
				}).ZIndex = 5
			end

			-- Bottom ActionBox: Clean Buy (1x) + Equip side-by-side
			local actionBox = Instance.new("Frame")
			actionBox.Name = "ActionBox"
			actionBox.Size = UDim2.new(1, -16, 0, 36)
			actionBox.Position = UDim2.new(0, 8, 1, -8)
			actionBox.AnchorPoint = Vector2.new(0, 1)
			actionBox.BackgroundTransparency = 1
			actionBox.ZIndex = 5
			actionBox.Parent = card

			if bitDef.infinite then
				if isEquipped then
					UiKit.makeLabel({
						size = UDim2.fromScale(1, 1),
						text = "ACTIVE BIT",
						color = Color3.fromRGB(128, 255, 138),
						fontFace = UiKit.Fonts.Heavy,
						textSize = 15,
						textStroke = true,
						textStrokeThickness = 2.2,
						parent = actionBox,
					}).ZIndex = 6
				else
					local eqBtn = UiKit.makeButton({
						size = UDim2.fromScale(1, 1),
						text = "Equip",
						gradient = UiKit.Gradients.Cyan,
						textSize = 14,
						radius = 4,
						strokeThickness = 2.4,
						parent = actionBox,
					})
					eqBtn.ZIndex = 6
					eqBtn.Activated:Connect(function()
						actions.selectBit(bitDef.id)
					end)
				end
			else
				local hasEquipBtn = owned > 0 and not isEquipped
				local canBuy = stockCount > 0 and profile.cash >= bitDef.cost
				if hasEquipBtn then
					local eqBtn = UiKit.makeButton({
						size = UDim2.new(0.42, -3, 1, 0),
						position = UDim2.fromScale(0, 0),
						text = "Equip",
						gradient = UiKit.Gradients.Cyan,
						textSize = 13,
						radius = 4,
						strokeThickness = 2.2,
						parent = actionBox,
					})
					eqBtn.ZIndex = 6
					eqBtn.Activated:Connect(function()
						actions.selectBit(bitDef.id)
					end)

					local buyBtn = UiKit.makeButton({
						size = UDim2.new(0.58, -3, 1, 0),
						position = UDim2.fromScale(1, 0),
						anchorPoint = Vector2.new(1, 0),
						text = if stockCount == 0 then "Sold Out" else ("Buy $" .. DrillMath.formatNumber(bitDef.cost)),
						gradient = if canBuy then UiKit.Gradients.Green else UiKit.Gradients.Grey,
						textSize = 13,
						radius = 4,
						strokeThickness = 2.2,
						parent = actionBox,
					})
					buyBtn.ZIndex = 6
					buyBtn.Activated:Connect(function()
						actions.buyBit(bitDef.id, 1)
					end)
				else
					local buyBtn = UiKit.makeButton({
						size = UDim2.fromScale(1, 1),
						text = if stockCount == 0 then "Sold Out" else ("Buy $" .. DrillMath.formatNumber(bitDef.cost)),
						gradient = if canBuy then UiKit.Gradients.Green else UiKit.Gradients.Grey,
						textSize = 14,
						radius = 4,
						strokeThickness = 2.4,
						parent = actionBox,
					})
					buyBtn.ZIndex = 6
					buyBtn.Activated:Connect(function()
						actions.buyBit(bitDef.id, 1)
					end)
				end
			end
		end

		local _, _, stdCols, spcCols, stdH, spcH = getBitShopLayoutMetrics(isNarrow)

		local standardGrid = Instance.new("Frame")
		standardGrid.Name = "StandardBitGrid"
		standardGrid.Size = UDim2.new(1, 0, 0, stdH)
		standardGrid.BackgroundTransparency = 1
		standardGrid.LayoutOrder = 2
		standardGrid.Parent = body

		local stdGridLayout = Instance.new("UIGridLayout")
		stdGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		stdGridLayout.CellSize = UDim2.new(
			1 / stdCols,
			-math.ceil((stdCols - 1) * BIT_SHOP_GRID_GAP / stdCols),
			0,
			BIT_SHOP_STD_CARD_H
		)
		stdGridLayout.CellPadding = UDim2.fromOffset(BIT_SHOP_GRID_GAP, BIT_SHOP_GRID_GAP)
		stdGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
		stdGridLayout.Parent = standardGrid

		for _, bitDef in ipairs(standardBits) do
			buildBitCard(standardGrid, bitDef, false)
		end

		if #specialBits > 0 then
			local spcHeader = Instance.new("Frame")
			spcHeader.Name = "SpecialDrillsHeader"
			spcHeader.Size = UDim2.new(1, 0, 0, BIT_SHOP_SPC_HEADER_H)
			spcHeader.BackgroundTransparency = 1
			spcHeader.LayoutOrder = 3
			spcHeader.Parent = body

			UiKit.makeLabel({
				size = UDim2.new(0.65, 0, 1, 0),
				position = UDim2.fromOffset(4, 0),
				text = "SPECIAL DRILLS",
				color = Color3.fromRGB(255, 232, 92),
				fontFace = UiKit.Fonts.Heavy,
				textSize = 14,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.0,
				parent = spcHeader,
			})

			UiKit.makeLabel({
				size = UDim2.new(0.35, -4, 1, 0),
				position = UDim2.new(1, -4, 0, 0),
				anchorPoint = Vector2.new(1, 0),
				text = string.format(
					"%d/%d IN STOCK%s",
					specialInStockCount,
					specialTotalCount,
					if specialInStockCount > 0 then "!" else ""
				),
				color = if specialInStockCount > 0 then Color3.fromRGB(255, 244, 108) else Color3.fromRGB(178, 184, 196),
				fontFace = UiKit.Fonts.Heavy,
				textSize = 12,
				alignX = Enum.TextXAlignment.Right,
				textStroke = true,
				textStrokeThickness = 1.8,
				parent = spcHeader,
			})

			local specialGrid = Instance.new("Frame")
			specialGrid.Name = "SpecialBitGrid"
			specialGrid.Size = UDim2.new(1, 0, 0, spcH)
			specialGrid.BackgroundTransparency = 1
			specialGrid.LayoutOrder = 4
			specialGrid.Parent = body

			local spcGridLayout = Instance.new("UIGridLayout")
			spcGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			spcGridLayout.CellSize = UDim2.new(
				1 / spcCols,
				-math.ceil((spcCols - 1) * BIT_SHOP_GRID_GAP / spcCols),
				0,
				BIT_SHOP_SPC_CARD_H
			)
			spcGridLayout.CellPadding = UDim2.fromOffset(BIT_SHOP_GRID_GAP, BIT_SHOP_GRID_GAP)
			spcGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
			spcGridLayout.Parent = specialGrid

			for _, bitDef in ipairs(specialBits) do
				buildBitCard(specialGrid, bitDef, true)
			end
		end

		if isNarrow then
			body.CanvasPosition = Vector2.new(0, bitShopCanvasY)
			bitShopScrollConn = body:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				if activeTab == "BitShop" then
					bitShopCanvasY = body.CanvasPosition.Y
				end
			end)
		else
			body.CanvasPosition = Vector2.zero
		end

		if #shopPreviewEntries > 0 then
			shopPreviewConn = RunService.RenderStepped:Connect(function(dt: number)
				shopPreviewElapsed += dt
				for _, entry in ipairs(shopPreviewEntries) do
					if entry.model.Parent then
						local angle = shopPreviewElapsed * 1.45 + entry.phase
						entry.model:PivotTo(entry.baseTilt * CFrame.Angles(0, angle, 0))
						ModelFactory.updateDrillBitAnimation(entry.model, entry.baseTilt, angle, shopPreviewElapsed)
					end
				end
			end)
		end
	end

	-- =========================================================================
	-- 2. MUSEUM & STANDS (Visual 3D Grid + Side Inspector)
	-- =========================================================================
	local RARITY_RANK: { [string]: number } = {}
	for idx, entry in ipairs(RARITY_SIDEBAR_ORDER) do
		RARITY_RANK[entry.id] = idx
	end

	local function isRarePlus(rarityId: string): boolean
		return rarityId == "Epic" or rarityId == "Legendary" or rarityId == "Mythic" or rarityId == "Secret"
	end

	local function makeSolidPill(parent: Instance, text: string, bgColor: Color3, textSize: number?, height: number?): Frame
		local h = height or 20
		local pill = Instance.new("Frame")
		pill.Size = UDim2.fromOffset(0, h)
		pill.AutomaticSize = Enum.AutomaticSize.X
		pill.BackgroundColor3 = bgColor
		pill.BorderSizePixel = 0
		pill.Parent = parent
		UiKit.addCorner(pill, 3)
		UiKit.addStroke(pill, 1.6, UiKit.Colors.Stroke)
		UiKit.addPadding(pill, 0, 6, 0, 6)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromOffset(0, h)
		lbl.AutomaticSize = Enum.AutomaticSize.X
		lbl.BackgroundTransparency = 1
		lbl.Text = text
		lbl.TextColor3 = UiKit.Colors.TextOnColor
		lbl.FontFace = UiKit.Fonts.Heavy
		lbl.TextSize = textSize or 11
		lbl.Parent = pill
		UiKit.addStroke(lbl, 1.6, UiKit.Colors.TextStrokeDark, Enum.ApplyStrokeMode.Contextual)
		return pill
	end

	local function renderMuseum(state: { [string]: any })
		stopMuseumConnections()
		local myToken = museumRenderToken

		local profile = state.profile
		setHeader("Museum", "Museum", string.format("+$%s/s", DrillMath.formatNumber(state.cashPerSec or 0)))

		local findsByUid: { [string]: any } = {}
		local placedByUid: { [string]: number } = {}
		local hotbarByUid: { [string]: number } = {}
		local placedCount = 0

		for _, f in ipairs(profile.finds) do
			findsByUid[f.uid] = f
		end
		for k, uid in pairs(profile.placed) do
			local slotNum = tonumber(k)
			if slotNum and findsByUid[uid] then
				placedByUid[uid] = slotNum
				placedCount += 1
			end
		end
		if type(profile.hotbar) == "table" then
			for k, uid in pairs(profile.hotbar) do
				local slotNum = tonumber(k)
				if slotNum and findsByUid[uid] then
					hotbarByUid[uid] = slotNum
				end
			end
		end

		local stdMax = GameConfig.STANDARD_MAX_SLOTS or 8
		local grandStart = GameConfig.GRAND_SLOT_START or 9
		local grandEnd = GameConfig.GRAND_SLOT_END or GameConfig.MAX_PEDESTAL_SLOTS
		local unlockedGrand = profile.unlockedGrandSlots or (GameConfig.DEFAULT_UNLOCKED_GRAND_SLOTS or 1)
		local totalOpenSlots = profile.unlockedSlots + unlockedGrand

		local function isGrandSlot(s: number): boolean
			return s >= grandStart and s <= grandEnd
		end
		local function isGrandSize(sizeId: string?): boolean
			local szDef = DrillMath.getSizeDef(sizeId)
			return szDef.order >= (GameConfig.GRAND_SIZE_MIN_ORDER or 3)
		end
		local function isSlotUnlocked(s: number): boolean
			if isGrandSlot(s) then
				return (s - stdMax) >= 1 and (s - stdMax) <= unlockedGrand
			end
			return s >= 1 and s <= profile.unlockedSlots
		end
		local function getSlotCost(s: number): number
			if isGrandSlot(s) then
				return (GameConfig.GRAND_SLOT_UNLOCK_COSTS and GameConfig.GRAND_SLOT_UNLOCK_COSTS[s]) or GameConfig.SLOT_UNLOCK_COSTS[s] or 0
			end
			return GameConfig.SLOT_UNLOCK_COSTS[s] or 0
		end

		if museumTargetSlot and not isSlotUnlocked(museumTargetSlot) then
			museumTargetSlot = nil
		end

		local function resolveAutoEquipSlot(item: any?): (number?, string)
			local wantGrand = if item then isGrandSize(item.sizeId) else false
			local rangeStart = if wantGrand then grandStart else 1
			local rangeEnd = if wantGrand then (stdMax + unlockedGrand) else profile.unlockedSlots
			if rangeEnd < rangeStart then
				return nil, "none"
			end
			if museumTargetSlot and isSlotUnlocked(museumTargetSlot) and (isGrandSlot(museumTargetSlot) == wantGrand) then
				return museumTargetSlot, "target"
			end
			for s = rangeStart, rangeEnd do
				local uid = profile.placed[tostring(s)]
				if not uid or not findsByUid[uid] then
					return s, "empty"
				end
			end
			local weakestSlot = rangeStart
			local weakestCps = math.huge
			for s = rangeStart, rangeEnd do
				local uid = profile.placed[tostring(s)]
				local f = if uid then findsByUid[uid] else nil
				local c = if f then DrillMath.computeFindCashPerSec(f.findId, f.mutationId, profile.rebirths, f.sizeId or "Normal") else 0
				if c < weakestCps then
					weakestCps = c
					weakestSlot = s
				end
			end
			return weakestSlot, "swap"
		end

		-- ---------------------------------------------------------------------
		-- TOP QUICK-ACTION BAR (Equip Best • Unequip All • Sell Dupes • Unlock)
		-- ---------------------------------------------------------------------
		local controls = UiKit.makeFrame({
			name = "MuseumTopBar",
			size = UDim2.new(1, 0, 0, 44),
			color = UiKit.Colors.CardTint,
			radius = 4,
			strokeThickness = 2.4,
			parent = body,
		})
		controls.LayoutOrder = 1

		local ctrlPad = UiKit.addPadding(controls, 4, 6, 4, 6)
		local ctrlLayout = Instance.new("UIListLayout")
		ctrlLayout.FillDirection = Enum.FillDirection.Horizontal
		ctrlLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		ctrlLayout.SortOrder = Enum.SortOrder.LayoutOrder
		ctrlLayout.Padding = UDim.new(0, 6)
		ctrlLayout.Parent = controls
		local _ = ctrlPad

		local equipBestBtn = UiKit.makeButton({
			size = UDim2.new(0.24, -4, 1, 0),
			text = "Equip Best",
			gradient = UiKit.Gradients.Green,
			textSize = 13,
			radius = 3,
			strokeThickness = 2.2,
			parent = controls,
		})
		equipBestBtn.LayoutOrder = 1
		equipBestBtn.Activated:Connect(function()
			museumTargetSlot = nil
			actions.museum({ action = "PlaceBest" })
		end)

		local unequipAllBtn = UiKit.makeButton({
			size = UDim2.new(0.24, -4, 1, 0),
			text = "Unequip All",
			gradient = if placedCount > 0 then UiKit.Gradients.Cyan else UiKit.Gradients.Grey,
			textSize = 13,
			radius = 3,
			strokeThickness = 2.2,
			parent = controls,
		})
		unequipAllBtn.LayoutOrder = 2
		unequipAllBtn.Activated:Connect(function()
			if placedCount > 0 then
				museumTargetSlot = nil
				actions.museum({ action = "RemoveAll" })
			end
		end)

		local sellDupsBtn = UiKit.makeButton({
			size = UDim2.new(0.24, -4, 1, 0),
			text = "Sell Dupes",
			gradient = UiKit.Gradients.Danger,
			textSize = 13,
			radius = 3,
			strokeThickness = 2.2,
			parent = controls,
		})
		sellDupsBtn.LayoutOrder = 3
		sellDupsBtn.Activated:Connect(function()
			actions.museum({ action = "SellDuplicates" })
		end)

		local nextStdSlot = if profile.unlockedSlots < stdMax then (profile.unlockedSlots + 1) else nil
		local nextGrandSlot = if unlockedGrand < (grandEnd - stdMax) then (stdMax + unlockedGrand + 1) else nil
		local nextUnlockSlot = nextStdSlot or nextGrandSlot
		local unlockCost = if nextUnlockSlot then getSlotCost(nextUnlockSlot) else nil
		local unlockTrack = if nextStdSlot then "Standard" elseif nextGrandSlot then "Grand" else nil
		local unlockBtnText = if nextStdSlot and unlockCost
			then ("Unlock #" .. nextStdSlot .. " ($" .. DrillMath.formatNumber(unlockCost) .. ")")
			elseif nextGrandSlot and unlockCost then ("Grand #" .. nextGrandSlot .. " ($" .. DrillMath.formatNumber(unlockCost) .. ")")
			else "All 12 Open!"
		local unlockBtn = UiKit.makeButton({
			size = UDim2.new(0.28, -5, 1, 0),
			text = unlockBtnText,
			gradient = if unlockCost then UiKit.Gradients.Purple else UiKit.Gradients.Grey,
			textSize = 12,
			radius = 3,
			strokeThickness = 2.2,
			parent = controls,
		})
		unlockBtn.LayoutOrder = 4
		unlockBtn.Activated:Connect(function()
			if unlockTrack then
				actions.museum({ action = "UnlockSlot", track = unlockTrack })
			end
		end)

		-- ---------------------------------------------------------------------
		-- MAIN SPLIT CONTAINER (Left: 3D Grid, Right: Side Inspector)
		-- ---------------------------------------------------------------------
		local split = Instance.new("Frame")
		split.Name = "MuseumSplit"
		split.Size = UDim2.new(1, 0, 1, -52)
		split.BackgroundTransparency = 1
		split.BorderSizePixel = 0
		split.LayoutOrder = 2
		split.Parent = body

		local leftPanel = UiKit.makeFrame({
			name = "LeftGridPanel",
			size = UDim2.new(0.615, -4, 1, 0),
			color = UiKit.Colors.CardTint,
			radius = 4,
			strokeThickness = 2.5,
			parent = split,
		})
		leftPanel.ClipsDescendants = true

		local rightPanel = UiKit.makeFrame({
			name = "SideInspectorPanel",
			size = UDim2.new(0.385, -4, 1, 0),
			position = UDim2.new(1, 0, 0, 0),
			anchorPoint = Vector2.new(1, 0),
			color = UiKit.Colors.CardTint,
			radius = 4,
			strokeThickness = 2.5,
			parent = split,
		})
		rightPanel.ClipsDescendants = true

		-- Left Sub-header (Tabs + persistent Search/Sort for Bag OR Stand summary for Display)
		local subHeader = Instance.new("Frame")
		subHeader.Name = "SubHeader"
		subHeader.Size = UDim2.new(1, -12, 0, 36)
		subHeader.Position = UDim2.fromOffset(6, 6)
		subHeader.BackgroundTransparency = 1
		subHeader.Parent = leftPanel

		local bagTabBtn = UiKit.makeButton({
			name = "BagTabBtn",
			size = UDim2.fromOffset(108, 34),
			position = UDim2.fromOffset(0, 1),
			text = string.format("Bag (%d/%d)", #profile.finds, GameConfig.MAX_INVENTORY_FINDS),
			gradient = if museumSubTab == "Bag" then UiKit.Gradients.Blue else UiKit.Gradients.Dark,
			textSize = 12,
			radius = 3,
			strokeThickness = 2.2,
			parent = subHeader,
		})

		local displayTabBtn = UiKit.makeButton({
			name = "DisplayTabBtn",
			size = UDim2.fromOffset(116, 34),
			position = UDim2.fromOffset(114, 1),
			text = string.format("Display (%d/%d)", placedCount, totalOpenSlots),
			gradient = if museumSubTab == "Display" then UiKit.Gradients.Green else UiKit.Gradients.Dark,
			textSize = 12,
			radius = 3,
			strokeThickness = 2.2,
			parent = subHeader,
		})

		-- Persistent Bag toolbar (Search TextBox + Sort Toggle) so typing never loses focus
		local bagTools = Instance.new("Frame")
		bagTools.Name = "BagTools"
		bagTools.Size = UDim2.new(1, -236, 0, 34)
		bagTools.Position = UDim2.fromOffset(236, 1)
		bagTools.BackgroundTransparency = 1
		bagTools.Visible = (museumSubTab == "Bag")
		bagTools.Parent = subHeader

		local searchBoxFrame = UiKit.makeFrame({
			name = "SearchBoxFrame",
			size = UDim2.new(1, -68, 1, 0),
			color = Color3.fromRGB(34, 36, 42),
			radius = 3,
			strokeThickness = 2,
			parent = bagTools,
		})

		local searchInput = Instance.new("TextBox")
		searchInput.Name = "SearchInput"
		searchInput.Size = UDim2.new(1, -28, 1, 0)
		searchInput.Position = UDim2.fromOffset(8, 0)
		searchInput.BackgroundTransparency = 1
		searchInput.Text = museumSearchText
		searchInput.PlaceholderText = "Search..."
		searchInput.PlaceholderColor3 = Color3.fromRGB(146, 150, 162)
		searchInput.TextColor3 = UiKit.Colors.TextOnColor
		searchInput.FontFace = UiKit.Fonts.Bold
		searchInput.TextSize = 12
		searchInput.TextXAlignment = Enum.TextXAlignment.Left
		searchInput.ClearTextOnFocus = false
		searchInput.Parent = searchBoxFrame

		local clearSearchBtn = Instance.new("TextButton")
		clearSearchBtn.Name = "ClearSearch"
		clearSearchBtn.Size = UDim2.fromOffset(22, 22)
		clearSearchBtn.Position = UDim2.new(1, -4, 0.5, 0)
		clearSearchBtn.AnchorPoint = Vector2.new(1, 0.5)
		clearSearchBtn.BackgroundTransparency = 1
		clearSearchBtn.Text = "×"
		clearSearchBtn.TextColor3 = Color3.fromRGB(190, 194, 206)
		clearSearchBtn.FontFace = UiKit.Fonts.Heavy
		clearSearchBtn.TextSize = 16
		clearSearchBtn.Visible = (museumSearchText ~= "")
		clearSearchBtn.Parent = searchBoxFrame

		local function getSortButtonText(): string
			if museumSortMode == "rarity" then
				return "Rarity"
			elseif museumSortMode == "newest" then
				return "Newest"
			end
			return "$/s"
		end

		local sortBtn = UiKit.makeButton({
			name = "SortBtn",
			size = UDim2.fromOffset(62, 34),
			position = UDim2.new(1, 0, 0, 0),
			anchorPoint = Vector2.new(1, 0),
			text = getSortButtonText(),
			gradient = UiKit.Gradients.Purple,
			textSize = 11,
			radius = 3,
			strokeThickness = 2,
			parent = bagTools,
		})

		-- Display tab summary pill
		local sb = state.museumSetBonus
		local displaySummaryText = string.format("%d/%d Stands • %d/%d Grand", profile.unlockedSlots, stdMax, unlockedGrand, grandEnd - stdMax)
		local displaySummaryColor = Color3.fromRGB(184, 190, 204)
		if type(sb) == "table" and type(sb.cashMult) == "number" and sb.cashMult > 1 then
			local pct = math.floor((sb.cashMult - 1) * 100 + 0.5)
			displaySummaryText = string.format("Set Bonus +%d%%", pct)
			displaySummaryColor = UiKit.Colors.Gold
		end
		local displayInfoFrame = UiKit.makeFrame({
			name = "DisplayInfo",
			size = UDim2.new(1, -236, 0, 34),
			position = UDim2.fromOffset(236, 1),
			color = Color3.fromRGB(38, 40, 48),
			radius = 3,
			strokeThickness = 2,
			parent = subHeader,
		})
		displayInfoFrame.Visible = (museumSubTab == "Display")
		UiKit.makeLabel({
			size = UDim2.new(1, -10, 1, 0),
			position = UDim2.fromOffset(5, 0),
			text = displaySummaryText,
			color = displaySummaryColor,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 12,
			textStroke = true,
			textStrokeThickness = 1.6,
			truncate = true,
			parent = displayInfoFrame,
		})

		-- Grid ScrollingFrame
		local gridScroll = Instance.new("ScrollingFrame")
		gridScroll.Name = "GridScroll"
		gridScroll.Size = UDim2.new(1, -12, 1, -48)
		gridScroll.Position = UDim2.fromOffset(6, 46)
		gridScroll.BackgroundTransparency = 1
		gridScroll.BorderSizePixel = 0
		gridScroll.ScrollBarThickness = 5
		gridScroll.ScrollBarImageColor3 = Color3.new(1, 1, 1)
		gridScroll.ScrollBarImageTransparency = 0.45
		gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		gridScroll.CanvasSize = UDim2.new()
		gridScroll.Parent = leftPanel

		-- Inspector state & render function
		local tileStrokesByUid: { [string]: { stroke: UIStroke, defaultColor: Color3, defaultThick: number } } = {}
		local lastGridClickUid: string? = nil
		local lastGridClickAt = 0
		local sellConfirmToken = 0

		local function updateTileSelectionVisuals()
			for uid, rec in pairs(tileStrokesByUid) do
				if uid == selectedMuseumUid then
					rec.stroke.Color = UiKit.Colors.Gold
					rec.stroke.Thickness = 3.2
				else
					rec.stroke.Color = rec.defaultColor
					rec.stroke.Thickness = rec.defaultThick
				end
			end
		end

		local function renderInspector()
			if museumInspectorConn then
				museumInspectorConn:Disconnect()
				museumInspectorConn = nil
			end
			sellConfirmToken += 1
			clearChildren(rightPanel)

			local inner = Instance.new("Frame")
			inner.Name = "InspectorInner"
			inner.Size = UDim2.new(1, -18, 1, -18)
			inner.Position = UDim2.fromOffset(9, 9)
			inner.BackgroundTransparency = 1
			inner.Parent = rightPanel

			local item = if selectedMuseumUid then findsByUid[selectedMuseumUid] else nil
			if not item then
				UiKit.makeLabel({
					size = UDim2.new(1, -16, 1, 0),
					position = UDim2.fromOffset(8, 0),
					text = if #profile.finds == 0
						then "Your Bag is empty!\nCross the Drill launch strip to unearth items."
						else "Tap any item on the left\nto inspect, Equip, Hold, or Sell.",
					color = UiKit.Colors.TextMuted,
					fontFace = UiKit.Fonts.ExtraBold,
					textSize = 13,
					parent = inner,
				})
				return
			end

			local findDef = GameConfig.FindsById[item.findId]
			local mutDef = GameConfig.MUTATIONS[item.mutationId] or GameConfig.MUTATIONS.Normal
			local rarityId = if findDef then findDef.rarity else "Common"
			local rarityDef = GameConfig.RARITIES[rarityId] or GameConfig.RARITIES.Common
			local sizeId = item.sizeId or "Normal"
			local sizeDef = DrillMath.getSizeDef(sizeId)
			local placedSlot = placedByUid[item.uid]
			local hotbarSlot = hotbarByUid[item.uid]
			local cps = DrillMath.computeFindCashPerSec(item.findId, item.mutationId, profile.rebirths, sizeId)
			local sellVal = DrillMath.computeFindSellValue(item.findId, item.mutationId, sizeId)

			-- Top Status Banner
			local statusText = "IN BAG"
			local statusColor = Color3.fromRGB(58, 62, 72)
			if placedSlot then
				statusText = "ON DISPLAY • STAND #" .. placedSlot
				statusColor = UiKit.Colors.CashDark
			elseif hotbarSlot then
				statusText = "IN HAND • SLOT #" .. hotbarSlot
				statusColor = Color3.fromRGB(204, 134, 12)
			elseif museumTargetSlot then
				statusText = "PICKED FOR STAND #" .. museumTargetSlot
				statusColor = UiKit.Colors.LuckDark
			end

			local statusBar = UiKit.makeFrame({
				name = "StatusBanner",
				size = UDim2.new(1, 0, 0, 24),
				color = statusColor,
				radius = 3,
				strokeThickness = 2,
				parent = inner,
			})
			UiKit.makeLabel({
				size = UDim2.fromScale(1, 1),
				text = statusText,
				color = UiKit.Colors.TextOnColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 11,
				textStroke = true,
				textStrokeThickness = 1.6,
				parent = statusBar,
			})

			-- Full Exaggerated Tier Card (3D item + ALL specifications inside)
			local bottomReserve = if placedSlot then 68 else 88
			local tierStyle = getExaggeratedTierStyle(rarityId, rarityDef.color)
			local stage = UiKit.makeFrame({
				name = "PreviewStage",
				size = UDim2.new(1, 0, 1, -(28 + bottomReserve)),
				position = UDim2.fromOffset(0, 28),
				color = rarityDef.color,
				radius = 6,
				strokeColor = tierStyle.stroke,
				strokeThickness = 3.2,
				gloss = false,
				parent = inner,
			})
			stage.ClipsDescendants = true
			applyExaggeratedTierBg(stage, rarityId, rarityDef.color, 2)

			local vp = Instance.new("ViewportFrame")
			vp.Name = "InspectorViewport"
			vp.Size = UDim2.new(1, -12, 1, -94)
			vp.Position = UDim2.fromOffset(6, 4)
			vp.BackgroundTransparency = 1
			vp.BorderSizePixel = 0
			vp.ZIndex = 4
			vp.Parent = stage

			local okModel, model, _, basePivot = pcall(function()
				return ModelFactory.frameModelInViewport(vp, item.findId, item.mutationId, 0)
			end)
			if okModel and model and basePivot then
				local spinAngle = 0
				museumInspectorConn = RunService.RenderStepped:Connect(function(dt: number)
					if not vp.Parent or myToken ~= museumRenderToken then
						if museumInspectorConn then
							museumInspectorConn:Disconnect()
							museumInspectorConn = nil
						end
						return
					end
					spinAngle += dt * 1.15
					model:PivotTo(CFrame.Angles(0, spinAngle, 0) * basePivot)
				end)
			end

			-- All Item Specifications INSIDE the full tier box
			local specsBox = Instance.new("Frame")
			specsBox.Name = "ItemSpecsBox"
			specsBox.Size = UDim2.new(1, -10, 0, 86)
			specsBox.Position = UDim2.new(0.5, 0, 1, -6)
			specsBox.AnchorPoint = Vector2.new(0.5, 1)
			specsBox.BackgroundTransparency = 1
			specsBox.BorderSizePixel = 0
			specsBox.ZIndex = 6
			specsBox.Parent = stage

			local specsLayout = Instance.new("UIListLayout")
			specsLayout.FillDirection = Enum.FillDirection.Vertical
			specsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			specsLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
			specsLayout.SortOrder = Enum.SortOrder.LayoutOrder
			specsLayout.Padding = UDim.new(0, 4)
			specsLayout.Parent = specsBox

			-- Item Name (inside tier box)
			local itemNameLbl = UiKit.makeLabel({
				name = "ItemName",
				size = UDim2.new(1, -4, 0, 26),
				text = if findDef then findDef.name else item.findId,
				color = UiKit.Colors.TextOnColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 16,
				textStroke = true,
				textStrokeThickness = 2.4,
				truncate = true,
				parent = specsBox,
			})
			itemNameLbl.LayoutOrder = 1
			itemNameLbl.ZIndex = 7

			-- Earnings + Rarity row (inside tier box)
			local midRow = Instance.new("Frame")
			midRow.Name = "MidSpecsRow"
			midRow.Size = UDim2.new(1, 0, 0, 24)
			midRow.BackgroundTransparency = 1
			midRow.LayoutOrder = 2
			midRow.ZIndex = 7
			midRow.Parent = specsBox

			local midLayout = Instance.new("UIListLayout")
			midLayout.FillDirection = Enum.FillDirection.Horizontal
			midLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			midLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			midLayout.SortOrder = Enum.SortOrder.LayoutOrder
			midLayout.Padding = UDim.new(0, 5)
			midLayout.Parent = midRow

			makeSolidPill(midRow, rarityDef.name, rarityDef.color, 11, 22).LayoutOrder = 1
			makeSolidPill(midRow, "+$" .. DrillMath.formatNumber(cps) .. "/s", UiKit.Colors.CashDark, 12, 22).LayoutOrder = 2

			-- Compact Stats Pills: 1 in X, Mutation, Size/Weight (inside tier box)
			local statsRow = Instance.new("Frame")
			statsRow.Name = "BottomSpecsRow"
			statsRow.Size = UDim2.new(1, 0, 0, 22)
			statsRow.BackgroundTransparency = 1
			statsRow.LayoutOrder = 3
			statsRow.ZIndex = 7
			statsRow.Parent = specsBox

			local statsLayout = Instance.new("UIListLayout")
			statsLayout.FillDirection = Enum.FillDirection.Horizontal
			statsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			statsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
			statsLayout.Padding = UDim.new(0, 4)
			statsLayout.Parent = statsRow

			local baseOneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(item.findId, item.mutationId, sizeId))
			makeSolidPill(statsRow, baseOneInStr, Color3.fromRGB(28, 34, 48), 10, 20).LayoutOrder = 1

			if item.mutationId ~= "Normal" then
				makeSolidPill(statsRow, mutDef.name, mutDef.color, 10, 20).LayoutOrder = 2
			end

			if sizeId ~= "Normal" or item.weightKg ~= nil then
				local wtTxt = if item.weightKg then (sizeDef.name .. " " .. DrillMath.formatWeight(item.weightKg)) else sizeDef.name
				makeSolidPill(statsRow, wtTxt, sizeDef.color, 10, 20).LayoutOrder = 3
			end

			-- Action Buttons (anchored at bottom of inspector)
			if placedSlot then
				local unequipBtn = UiKit.makeButton({
					name = "UnequipBtn",
					size = UDim2.new(1, 0, 0, 42),
					position = UDim2.new(0, 0, 1, -20),
					anchorPoint = Vector2.new(0, 1),
					text = "Unequip",
					gradient = UiKit.Gradients.Cyan,
					textSize = 15,
					radius = 3,
					strokeThickness = 2.4,
					parent = inner,
				})
				unequipBtn.Activated:Connect(function()
					actions.museum({ action = "RemoveFind", slotIndex = placedSlot })
				end)

				UiKit.makeLabel({
					size = UDim2.new(1, 0, 0, 16),
					position = UDim2.new(0, 0, 1, 0),
					anchorPoint = Vector2.new(0, 1),
					text = "Unequip to Hold or Sell",
					color = UiKit.Colors.TextMuted,
					fontFace = UiKit.Fonts.ExtraBold,
					textSize = 11,
					parent = inner,
				})
			else
				local equipSlot, equipMode = resolveAutoEquipSlot(item)
				local equipText = if equipMode == "target" and equipSlot
					then ((if isGrandSlot(equipSlot) then "Grand #" else "Equip #") .. equipSlot)
					elseif equipMode == "swap" and equipSlot then ((if isGrandSlot(equipSlot) then "Swap Grand #" else "Swap #") .. equipSlot)
					elseif equipMode == "empty" and equipSlot then (if isGrandSlot(equipSlot) then ("Equip Grand #" .. equipSlot) else "Equip")
					else "No Stands"

				local equipBtn = UiKit.makeButton({
					name = "EquipBtn",
					size = UDim2.new(1, 0, 0, 40),
					position = UDim2.new(0, 0, 1, -42),
					anchorPoint = Vector2.new(0, 1),
					text = equipText,
					gradient = if equipSlot then UiKit.Gradients.Green else UiKit.Gradients.Grey,
					textSize = 15,
					radius = 3,
					strokeThickness = 2.4,
					parent = inner,
				})
				equipBtn.Activated:Connect(function()
					if equipSlot then
						museumTargetSlot = nil
						actions.museum({ action = "PlaceFind", findUid = item.uid, slotIndex = equipSlot })
					end
				end)

				local bottomRow = Instance.new("Frame")
				bottomRow.Name = "BottomActionRow"
				bottomRow.Size = UDim2.new(1, 0, 0, 36)
				bottomRow.Position = UDim2.new(0, 0, 1, 0)
				bottomRow.AnchorPoint = Vector2.new(0, 1)
				bottomRow.BackgroundTransparency = 1
				bottomRow.Parent = inner

				local holdBtn = UiKit.makeButton({
					name = "HoldBtn",
					size = UDim2.new(0.5, -3, 1, 0),
					text = if hotbarSlot then "Put Away" else "Hold",
					gradient = if hotbarSlot then UiKit.Gradients.Orange else UiKit.Gradients.Purple,
					textSize = 13,
					radius = 3,
					strokeThickness = 2.2,
					parent = bottomRow,
				})
				holdBtn.Activated:Connect(function()
					if hotbarSlot then
						actions.museum({ action = "RemoveFromHotbar", findUid = item.uid })
					else
						actions.museum({ action = "AddToHotbar", findUid = item.uid, autoHold = true })
					end
				end)

				local defaultSellText = "Sell $" .. DrillMath.formatNumber(sellVal)
				local sellBtn = UiKit.makeButton({
					name = "SellBtn",
					size = UDim2.new(0.5, -3, 1, 0),
					position = UDim2.new(1, 0, 0, 0),
					anchorPoint = Vector2.new(1, 0),
					text = defaultSellText,
					gradient = UiKit.Gradients.Danger,
					textSize = 12,
					radius = 3,
					strokeThickness = 2.2,
					parent = bottomRow,
				})

				local armedSell = false
				sellBtn.Activated:Connect(function()
					if not isRarePlus(rarityId) or armedSell then
						actions.museum({ action = "SellFind", findUid = item.uid })
						return
					end
					armedSell = true
					sellConfirmToken += 1
					local localSellToken = sellConfirmToken
					sellBtn.Text = "Confirm?"
					UiKit.applyPreset(sellBtn, UiKit.Gradients.Gold)
					local lip = sellBtn:FindFirstChild("BottomLip")
					if lip and lip:IsA("Frame") then
						lip.BackgroundColor3 = UiKit.Gradients.Gold.lip
					end
					task.delay(3, function()
						if sellConfirmToken == localSellToken and sellBtn.Parent then
							armedSell = false
							sellBtn.Text = defaultSellText
							UiKit.applyPreset(sellBtn, UiKit.Gradients.Danger)
							if lip and lip:IsA("Frame") then
								lip.BackgroundColor3 = UiKit.Gradients.Danger.lip
							end
						end
					end)
				end)
			end
		end

		local function renderGrid()
			if museumScrollConn then
				museumScrollConn:Disconnect()
				museumScrollConn = nil
			end
			table.clear(tileStrokesByUid)
			clearChildren(gridScroll)

			bagTools.Visible = (museumSubTab == "Bag")
			displayInfoFrame.Visible = (museumSubTab == "Display")
			UiKit.applyPreset(bagTabBtn, if museumSubTab == "Bag" then UiKit.Gradients.Blue else UiKit.Gradients.Dark)
			UiKit.applyPreset(displayTabBtn, if museumSubTab == "Display" then UiKit.Gradients.Green else UiKit.Gradients.Dark)

			local pad = UiKit.addPadding(gridScroll, 2, 8, 6, 2)
			local _ = pad

			if museumSubTab == "Bag" then
				local query = string.lower(museumSearchText)
				local filtered: { any } = {}
				for _, item in ipairs(profile.finds) do
					local findDef = GameConfig.FindsById[item.findId]
					local mutDef = GameConfig.MUTATIONS[item.mutationId] or GameConfig.MUTATIONS.Normal
					local matches = true
					if query ~= "" then
						local haystack = string.lower(
							(if findDef then findDef.name else item.findId)
								.. " "
								.. (if findDef then findDef.rarity else "")
								.. " "
								.. (if item.mutationId ~= "Normal" then mutDef.name else "")
						)
						matches = string.find(haystack, query, 1, true) ~= nil
					end
					if matches then
						table.insert(filtered, item)
					end
				end

				table.sort(filtered, function(a, b)
					local cpsA = DrillMath.computeFindCashPerSec(a.findId, a.mutationId, profile.rebirths, a.sizeId)
					local cpsB = DrillMath.computeFindCashPerSec(b.findId, b.mutationId, profile.rebirths, b.sizeId)
					if museumSortMode == "rarity" then
						local defA = GameConfig.FindsById[a.findId]
						local defB = GameConfig.FindsById[b.findId]
						local rankA = if defA then (RARITY_RANK[defA.rarity] or 1) else 1
						local rankB = if defB then (RARITY_RANK[defB.rarity] or 1) else 1
						if rankA ~= rankB then
							return rankA > rankB
						end
					elseif museumSortMode == "newest" then
						local tA = a.foundAt or 0
						local tB = b.foundAt or 0
						if tA ~= tB then
							return tA > tB
						end
					end
					if cpsA ~= cpsB then
						return cpsA > cpsB
					end
					return (a.foundAt or 0) > (b.foundAt or 0)
				end)

				if (not selectedMuseumUid or not findsByUid[selectedMuseumUid]) and #filtered > 0 then
					selectedMuseumUid = filtered[1].uid
				end

				if #filtered == 0 then
					UiKit.makeLabel({
						size = UDim2.new(1, 0, 0, 80),
						text = if #profile.finds == 0
							then "Bag is empty! Go drill to find items."
							else ("No items match \"" .. museumSearchText .. "\""),
						color = UiKit.Colors.TextMuted,
						fontFace = UiKit.Fonts.ExtraBold,
						textSize = 13,
						parent = gridScroll,
					})
					renderInspector()
					return
				end

				local grid = Instance.new("UIGridLayout")
				grid.CellSize = UDim2.new(0.25, -6, 0, 102)
				grid.CellPadding = UDim2.fromOffset(6, 6)
				grid.SortOrder = Enum.SortOrder.LayoutOrder
				grid.Parent = gridScroll

				local lazyEntries: { { rowIdx: number, vp: ViewportFrame, findId: string, mutationId: string, loaded: boolean } } = {}

				for idx, item in ipairs(filtered) do
					local findDef = GameConfig.FindsById[item.findId]
					local mutDef = GameConfig.MUTATIONS[item.mutationId] or GameConfig.MUTATIONS.Normal
					local rarityDef = if findDef then (GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common) else GameConfig.RARITIES.Common
					local placedSlot = placedByUid[item.uid]
					local hotbarSlot = hotbarByUid[item.uid]
					local cps = DrillMath.computeFindCashPerSec(item.findId, item.mutationId, profile.rebirths, item.sizeId or "Normal")
					local isSelected = (item.uid == selectedMuseumUid)

					local rarityId = if findDef then findDef.rarity else "Common"
					local tierStyle = getExaggeratedTierStyle(rarityId, rarityDef.color)
					local defaultStrokeColor = if placedSlot
						then UiKit.Colors.Cash
						elseif hotbarSlot then Color3.fromRGB(255, 196, 40)
						else tierStyle.stroke
					local defaultStrokeThick = if placedSlot or hotbarSlot then 2.8 else 2.6

					local tile = Instance.new("TextButton")
					tile.Name = "BagTile_" .. idx
					tile.Size = UDim2.fromOffset(104, 102)
					tile.Text = ""
					tile.AutoButtonColor = false
					tile.BorderSizePixel = 0
					tile.LayoutOrder = idx
					tile.ClipsDescendants = true
					tile.Parent = gridScroll
					UiKit.addCorner(tile, 5)
					applyExaggeratedTierBg(tile, rarityId, rarityDef.color, 1)
					local tileStroke = UiKit.addStroke(
						tile,
						if isSelected then 3.4 else defaultStrokeThick,
						if isSelected then UiKit.Colors.Gold else defaultStrokeColor
					)
					UiKit.attachSpring(tile)

					tileStrokesByUid[item.uid] = {
						stroke = tileStroke,
						defaultColor = defaultStrokeColor,
						defaultThick = defaultStrokeThick,
					}

					local vp = Instance.new("ViewportFrame")
					vp.Name = "Thumb3D"
					vp.Size = UDim2.new(1, -10, 1, -26)
					vp.Position = UDim2.new(0.5, 0, 0, 4)
					vp.AnchorPoint = Vector2.new(0.5, 0)
					vp.BackgroundTransparency = 1
					vp.BorderSizePixel = 0
					vp.ZIndex = 4
					vp.Parent = tile

					table.insert(lazyEntries, {
						rowIdx = math.floor((idx - 1) / 4),
						vp = vp,
						findId = item.findId,
						mutationId = item.mutationId,
						loaded = false,
					})

					if placedSlot then
						local badge = makeSolidPill(tile, "#" .. placedSlot, UiKit.Colors.CashDark, 10, 17)
						badge.Position = UDim2.fromOffset(4, 4)
						badge.ZIndex = 5
					elseif hotbarSlot then
						local badge = makeSolidPill(tile, "HAND", Color3.fromRGB(206, 134, 12), 9, 17)
						badge.Position = UDim2.fromOffset(4, 4)
						badge.ZIndex = 5
					end

					if item.mutationId ~= "Normal" then
						local mutDot = Instance.new("Frame")
						mutDot.Size = UDim2.fromOffset(10, 10)
						mutDot.Position = UDim2.new(1, -5, 0, 5)
						mutDot.AnchorPoint = Vector2.new(1, 0)
						mutDot.BackgroundColor3 = mutDef.color
						mutDot.BorderSizePixel = 0
						mutDot.ZIndex = 5
						mutDot.Parent = tile
						UiKit.addCorner(mutDot, 5)
						UiKit.addStroke(mutDot, 1.5, UiKit.Colors.Stroke)
					end

					local cpsLbl = UiKit.makeLabel({
						size = UDim2.new(1, -6, 0, 18),
						position = UDim2.new(0.5, 0, 1, -3),
						anchorPoint = Vector2.new(0.5, 1),
						text = "+$" .. DrillMath.formatNumber(cps) .. "/s",
						color = UiKit.Colors.Cash,
						fontFace = UiKit.Fonts.Heavy,
						textSize = 11,
						textStroke = true,
						textStrokeThickness = 1.8,
						truncate = true,
						parent = tile,
					})
					cpsLbl.ZIndex = 5

					tile.Activated:Connect(function()
						local now = os.clock()
						local isDouble = (lastGridClickUid == item.uid) and ((now - lastGridClickAt) <= 0.35)
						lastGridClickUid = item.uid
						lastGridClickAt = now

						selectedMuseumUid = item.uid
						updateTileSelectionVisuals()
						renderInspector()

						if isDouble then
							if placedSlot then
								actions.museum({ action = "RemoveFind", slotIndex = placedSlot })
							else
								local targetSlot = resolveAutoEquipSlot(item)
								if targetSlot then
									museumTargetSlot = nil
									actions.museum({ action = "PlaceFind", findUid = item.uid, slotIndex = targetSlot })
								end
							end
						end
					end)
				end

				local function loadVisibleViewports()
					if myToken ~= museumRenderToken or not gridScroll.Parent then
						return
					end
					local viewH = if gridScroll.AbsoluteSize.Y > 1 then gridScroll.AbsoluteSize.Y else 340
					local topY = gridScroll.CanvasPosition.Y - 120
					local bottomY = gridScroll.CanvasPosition.Y + viewH + 160
					for _, entry in ipairs(lazyEntries) do
						if not entry.loaded then
							local tileTop = 2 + entry.rowIdx * 108
							local tileBottom = tileTop + 102
							if tileBottom >= topY and tileTop <= bottomY then
								entry.loaded = true
								pcall(function()
									ModelFactory.frameModelInViewport(entry.vp, entry.findId, entry.mutationId, math.rad(25))
								end)
							end
						end
					end
				end

				gridScroll.CanvasPosition = Vector2.new(0, museumCanvasY)
				museumScrollConn = gridScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
					museumCanvasY = gridScroll.CanvasPosition.Y
					loadVisibleViewports()
				end)
				loadVisibleViewports()
				task.defer(loadVisibleViewports)
			else
				-- DISPLAY TAB: 12 Visual Stands in a clean 4x3 grid
				local grid = Instance.new("UIGridLayout")
				grid.CellSize = UDim2.new(0.25, -6, 0, 102)
				grid.CellPadding = UDim2.fromOffset(6, 6)
				grid.SortOrder = Enum.SortOrder.LayoutOrder
				grid.Parent = gridScroll

				for s = 1, GameConfig.MAX_PEDESTAL_SLOTS do
					local isGrand = isGrandSlot(s)
					local unlocked = isSlotUnlocked(s)
					local uid = profile.placed[tostring(s)]
					local fInst = if uid then findsByUid[uid] else nil
					local fDef = if fInst then GameConfig.FindsById[fInst.findId] else nil

					local tile = Instance.new("TextButton")
					tile.Name = "StandTile_" .. s
					tile.Size = UDim2.fromOffset(104, 102)
					tile.Text = ""
					tile.AutoButtonColor = false
					tile.BorderSizePixel = 0
					tile.LayoutOrder = s
					tile.ClipsDescendants = true
					tile.Parent = gridScroll
					UiKit.addCorner(tile, 4)
					UiKit.attachSpring(tile)

					if not unlocked then
						local isNextUnlock = if isGrand
							then (s == stdMax + unlockedGrand + 1)
							else (s == profile.unlockedSlots + 1)
						tile.BackgroundColor3 = if isNextUnlock then Color3.fromRGB(56, 44, 78) else Color3.fromRGB(48, 50, 56)
						UiKit.addStroke(
							tile,
							2.2,
							if isNextUnlock then UiKit.Colors.Purple else Color3.fromRGB(30, 32, 36)
						)

						local numPill = makeSolidPill(tile, if isGrand then ("GRAND #" .. s) else ("#" .. s), Color3.fromRGB(40, 42, 48), 10, 17)
						numPill.Position = UDim2.fromOffset(4, 4)

						UiKit.makeLabel({
							size = UDim2.new(1, -8, 0, 20),
							position = UDim2.new(0.5, 0, 0.48, 0),
							anchorPoint = Vector2.new(0.5, 0.5),
							text = if isNextUnlock then "UNLOCK" else "LOCKED",
							color = if isNextUnlock then Color3.fromRGB(224, 190, 255) else Color3.fromRGB(160, 164, 174),
							fontFace = UiKit.Fonts.Heavy,
							textSize = 11,
							textStroke = true,
							textStrokeThickness = 1.6,
							parent = tile,
						})

						local cost = getSlotCost(s)
						UiKit.makeLabel({
							size = UDim2.new(1, -8, 0, 18),
							position = UDim2.new(0.5, 0, 0.72, 0),
							anchorPoint = Vector2.new(0.5, 0.5),
							text = "$" .. DrillMath.formatNumber(cost),
							color = UiKit.Colors.TextOnColor,
							fontFace = UiKit.Fonts.Heavy,
							textSize = 12,
							textStroke = true,
							textStrokeThickness = 1.6,
							parent = tile,
						})

						tile.Activated:Connect(function()
							actions.museum({ action = "UnlockSlot", slotIndex = s })
						end)
					elseif fInst and fDef then
						local rarityDef = GameConfig.RARITIES[fDef.rarity] or GameConfig.RARITIES.Common
						local cps = DrillMath.computeFindCashPerSec(fInst.findId, fInst.mutationId, profile.rebirths, fInst.sizeId or "Normal")
						local isSelected = (fInst.uid == selectedMuseumUid)

						applyExaggeratedTierBg(tile, fDef.rarity, rarityDef.color, 1)
						local tileStroke = UiKit.addStroke(
							tile,
							if isSelected then 3.4 else 2.8,
							if isSelected then UiKit.Colors.Gold else UiKit.Colors.Cash
						)
						tileStrokesByUid[fInst.uid] = {
							stroke = tileStroke,
							defaultColor = UiKit.Colors.Cash,
							defaultThick = 2.8,
						}

						local vp = Instance.new("ViewportFrame")
						vp.Name = "Stand3D"
						vp.Size = UDim2.new(1, -10, 1, -26)
						vp.Position = UDim2.new(0.5, 0, 0, 4)
						vp.AnchorPoint = Vector2.new(0.5, 0)
						vp.BackgroundTransparency = 1
						vp.BorderSizePixel = 0
						vp.ZIndex = 4
						vp.Parent = tile
						pcall(function()
							ModelFactory.frameModelInViewport(vp, fInst.findId, fInst.mutationId, math.rad(25))
						end)

						local numPill = makeSolidPill(tile, if isGrand then ("GRAND #" .. s) else ("#" .. s), UiKit.Colors.CashDark, 10, 17)
						numPill.Position = UDim2.fromOffset(4, 4)
						numPill.ZIndex = 5

						local cpsLbl = UiKit.makeLabel({
							size = UDim2.new(1, -6, 0, 18),
							position = UDim2.new(0.5, 0, 1, -3),
							anchorPoint = Vector2.new(0.5, 1),
							text = "+$" .. DrillMath.formatNumber(cps) .. "/s",
							color = UiKit.Colors.Cash,
							fontFace = UiKit.Fonts.Heavy,
							textSize = 11,
							textStroke = true,
							textStrokeThickness = 1.8,
							truncate = true,
							parent = tile,
						})
						cpsLbl.ZIndex = 5

						tile.Activated:Connect(function()
							local now = os.clock()
							local isDouble = (lastGridClickUid == fInst.uid) and ((now - lastGridClickAt) <= 0.35)
							lastGridClickUid = fInst.uid
							lastGridClickAt = now

							selectedMuseumUid = fInst.uid
							updateTileSelectionVisuals()
							renderInspector()

							if isDouble then
								actions.museum({ action = "RemoveFind", slotIndex = s })
							end
						end)
					else
						local isTargeted = (museumTargetSlot == s)
						tile.BackgroundColor3 = Color3.fromRGB(38, 42, 50)
						UiKit.addStroke(
							tile,
							if isTargeted then 3 else 2.2,
							if isTargeted then UiKit.Colors.Luck else Color3.fromRGB(72, 78, 92)
						)

						local numPill = makeSolidPill(tile, if isGrand then ("GRAND #" .. s) else ("#" .. s), Color3.fromRGB(54, 60, 74), 10, 17)
						numPill.Position = UDim2.fromOffset(4, 4)

						UiKit.makeLabel({
							size = UDim2.new(1, -8, 0, 26),
							position = UDim2.fromScale(0.5, 0.48),
							anchorPoint = Vector2.new(0.5, 0.5),
							text = "+",
							color = UiKit.Colors.Luck,
							fontFace = UiKit.Fonts.Heavy,
							textSize = 24,
							textStroke = true,
							textStrokeThickness = 2,
							parent = tile,
						})

						UiKit.makeLabel({
							size = UDim2.new(1, -8, 0, 18),
							position = UDim2.new(0.5, 0, 1, -6),
							anchorPoint = Vector2.new(0.5, 1),
							text = if isGrand then "Giant Only" else "Empty",
							color = if isGrand then UiKit.Colors.Gold else Color3.fromRGB(165, 172, 188),
							fontFace = UiKit.Fonts.ExtraBold,
							textSize = 11,
							parent = tile,
						})

						tile.Activated:Connect(function()
							museumTargetSlot = s
							museumSubTab = "Bag"
							museumCanvasY = 0
							renderGrid()
							renderInspector()
						end)
					end
				end
			end

			renderInspector()
		end

		-- Wire Sub-header controls (once per renderMuseum, never destroyed on search typing!)
		bagTabBtn.Activated:Connect(function()
			if museumSubTab ~= "Bag" then
				museumSubTab = "Bag"
				renderGrid()
			end
		end)

		displayTabBtn.Activated:Connect(function()
			if museumSubTab ~= "Display" then
				museumSubTab = "Display"
				renderGrid()
			end
		end)

		searchInput:GetPropertyChangedSignal("Text"):Connect(function()
			museumSearchText = searchInput.Text
			clearSearchBtn.Visible = (museumSearchText ~= "")
			museumCanvasY = 0
			renderGrid()
		end)

		clearSearchBtn.Activated:Connect(function()
			searchInput.Text = ""
		end)

		sortBtn.Activated:Connect(function()
			if museumSortMode == "cps" then
				museumSortMode = "rarity"
			elseif museumSortMode == "rarity" then
				museumSortMode = "newest"
			else
				museumSortMode = "cps"
			end
			sortBtn.Text = getSortButtonText()
			museumCanvasY = 0
			renderGrid()
		end)

		renderGrid()
	end

	-- =========================================================================
	-- 3. UPGRADES / QUARRY BOULDERS (Exaggerated Tiers + 3D Quarry Block Models)
	-- =========================================================================
	local QUARRY_TIER_STYLES: { [number]: ExaggeratedTierStyle } = {
		[1] = {
			top = Color3.fromRGB(255, 224, 156),
			mid = Color3.fromRGB(220, 152, 74),
			bottom = Color3.fromRGB(142, 82, 32),
			glow = Color3.fromRGB(255, 244, 204),
			stroke = Color3.fromRGB(255, 214, 134),
		},
		[2] = {
			top = Color3.fromRGB(242, 248, 255),
			mid = Color3.fromRGB(168, 184, 208),
			bottom = Color3.fromRGB(92, 106, 134),
			glow = Color3.fromRGB(255, 255, 255),
			stroke = Color3.fromRGB(228, 238, 255),
		},
		[3] = {
			top = Color3.fromRGB(255, 252, 108),
			mid = Color3.fromRGB(255, 186, 18),
			bottom = Color3.fromRGB(198, 92, 4),
			glow = Color3.fromRGB(255, 254, 192),
			stroke = Color3.fromRGB(255, 232, 84),
		},
		[4] = {
			top = Color3.fromRGB(255, 214, 68),
			mid = Color3.fromRGB(255, 84, 16),
			bottom = Color3.fromRGB(182, 16, 8),
			glow = Color3.fromRGB(255, 226, 148),
			stroke = Color3.fromRGB(255, 166, 56),
		},
		[5] = {
			top = Color3.fromRGB(124, 255, 142),
			mid = Color3.fromRGB(28, 214, 96),
			bottom = Color3.fromRGB(10, 114, 52),
			glow = Color3.fromRGB(192, 255, 204),
			stroke = Color3.fromRGB(112, 255, 148),
		},
		[6] = {
			top = Color3.fromRGB(132, 255, 248),
			mid = Color3.fromRGB(20, 216, 212),
			bottom = Color3.fromRGB(10, 90, 124),
			glow = Color3.fromRGB(206, 255, 252),
			stroke = Color3.fromRGB(118, 255, 248),
		},
		[7] = {
			top = Color3.fromRGB(202, 255, 255),
			mid = Color3.fromRGB(64, 224, 255),
			bottom = Color3.fromRGB(18, 112, 234),
			glow = Color3.fromRGB(234, 255, 255),
			stroke = Color3.fromRGB(168, 248, 255),
		},
		[8] = {
			top = Color3.fromRGB(238, 122, 255),
			mid = Color3.fromRGB(156, 36, 255),
			bottom = Color3.fromRGB(66, 8, 174),
			glow = Color3.fromRGB(246, 196, 255),
			stroke = Color3.fromRGB(224, 128, 255),
		},
	}

	local function buildQuarryBoulderPreview(rigDef: GameConfig.RigTierDef): Model
		local m = Instance.new("Model")
		m.Name = "QuarryBoulderPreview_T" .. rigDef.tier
		local tier = rigDef.tier
		local coreS = 2.6
		local halfS = coreS * 0.5

		local function mkPart(size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?, transp: number?, refl: number?): Part
			local p = Instance.new("Part")
			p.Size = size
			p.CFrame = cf
			p.Color = col
			p.Material = mat
			if shape then
				p.Shape = shape
			end
			p.Transparency = transp or 0
			p.Reflectance = refl or 0
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Anchored = true
			p.CanCollide = false
			p.Parent = m
			return p
		end

		local function mkWedge(size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, transp: number?, refl: number?): WedgePart
			local w = Instance.new("WedgePart")
			w.Size = size
			w.CFrame = cf
			w.Color = col
			w.Material = mat
			w.Transparency = transp or 0
			w.Reflectance = refl or 0
			w.TopSurface = Enum.SurfaceType.Smooth
			w.BottomSurface = Enum.SurfaceType.Smooth
			w.Anchored = true
			w.CanCollide = false
			w.Parent = m
			return w
		end

		local function mkSpire(baseCF: CFrame, w: number, h: number, col: Color3, mat: Enum.Material, tipCol: Color3, transp: number?)
			mkPart(Vector3.new(w, h, w), baseCF, col, mat, nil, transp, 0.15)
			local tipH = w * 0.9
			local tipY = h * 0.5 + tipH * 0.5
			mkWedge(Vector3.new(w, tipH, w * 0.5), baseCF * CFrame.new(0, tipY, -w * 0.25), tipCol, mat, transp, 0.15)
			mkWedge(Vector3.new(w, tipH, w * 0.5), baseCF * CFrame.new(0, tipY, w * 0.25) * CFrame.Angles(0, math.pi, 0), tipCol, mat, transp, 0.15)
		end

		-- Main Quarry Boulder Block Core
		local core = mkPart(Vector3.new(coreS, coreS, coreS), CFrame.new(0, 0, 0), rigDef.color, rigDef.material)
		m.PrimaryPart = core

		-- Octagonal stepped base + beveled top crown (matches in-world Quarry Train blocks)
		local baseCol = rigDef.color:Lerp(Color3.fromRGB(24, 24, 30), 0.28)
		mkPart(Vector3.new(coreS + 0.52, 0.36, coreS + 0.52), CFrame.new(0, -halfS + 0.16, 0), baseCol, rigDef.material)
		mkPart(Vector3.new(coreS + 0.32, 0.30, coreS + 0.32), CFrame.new(0, -halfS + 0.14, 0) * CFrame.Angles(0, math.rad(45), 0), baseCol, rigDef.material)
		mkPart(Vector3.new(coreS * 0.66, 0.40, coreS * 0.66), CFrame.new(0, halfS + 0.18, 0), rigDef.color, rigDef.material)

		-- Tier-specific iconic Quarry Train details
		if tier == 1 then
			-- Sandstone corner ribs & cap stone
			mkPart(Vector3.new(1.15, 0.24, 1.05), CFrame.new(0.12, halfS + 0.46, -0.08) * CFrame.Angles(0, math.rad(18), 0), rigDef.accentColor, Enum.Material.Sandstone)
			for i = 1, 4 do
				local a = (i - 1) * math.pi * 0.5 + math.pi * 0.25
				local r = halfS * 1.32
				mkPart(Vector3.new(0.46, coreS * 0.80, 0.40), CFrame.Angles(0, a, 0) * CFrame.new(0, -0.06, r), rigDef.accentColor, Enum.Material.Sandstone)
			end
		elseif tier == 2 then
			-- Iron-Vein metallic ore nuggets & vertical veins
			for i = 1, 4 do
				local a = (i - 1) * math.pi * 0.5 + math.pi * 0.25
				local r = halfS * 1.38
				mkPart(Vector3.new(0.24, coreS * 0.72, 0.24), CFrame.Angles(0, a, 0) * CFrame.new(0, 0, r), rigDef.accentColor, Enum.Material.Metal, nil, 0, 0.35)
				mkPart(Vector3.new(0.54, 0.54, 0.48), CFrame.Angles(0, a, 0) * CFrame.new(0, 0.48, r) * CFrame.Angles(0.3, 0.4, -0.2), rigDef.accentColor, Enum.Material.Metal, nil, 0, 0.35)
			end
			mkPart(Vector3.new(0.76, 0.64, 0.68), CFrame.new(0, halfS + 0.54, 0) * CFrame.Angles(0.25, 0.5, -0.2), rigDef.accentColor, Enum.Material.Metal, nil, 0, 0.38)
		elseif tier == 3 then
			-- Golden Ore Mass: gold rim band, nuggets & central gold crystal crown
			mkPart(Vector3.new(coreS + 0.44, 0.16, coreS + 0.44), CFrame.new(0, -halfS + 0.42, 0), rigDef.accentColor, Enum.Material.Metal, nil, 0, 0.38)
			for i = 1, 4 do
				local a = (i - 1) * math.pi * 0.5 + math.pi * 0.25
				local r = halfS * 1.38
				mkPart(Vector3.new(0.62, 0.64, 0.56), CFrame.Angles(0, a, 0) * CFrame.new(0, 0.45, r) * CFrame.Angles(0.25, 0.4, -0.2), rigDef.accentColor, Enum.Material.Metal, nil, 0, 0.38)
			end
			mkSpire(CFrame.new(0, halfS + 0.78, 0), 0.54, 1.05, rigDef.accentColor, Enum.Material.Metal, Color3.fromRGB(255, 246, 152))
		elseif tier == 4 then
			-- Molten Magma Core: charred obsidian pillars, glowing neon fissures & lava caldera
			local charCol = Color3.fromRGB(54, 48, 58)
			mkPart(Vector3.new(coreS * 0.56, 0.16, coreS * 0.56), CFrame.new(0, halfS + 0.42, 0), Color3.fromRGB(255, 168, 42), Enum.Material.Neon)
			mkPart(Vector3.new(coreS + 0.44, 0.14, coreS + 0.44), CFrame.new(0, -halfS + 0.40, 0), rigDef.accentColor, Enum.Material.Neon)
			for i = 1, 4 do
				local a = (i - 1) * math.pi * 0.5 + math.pi * 0.25
				local r = halfS * 1.34
				mkPart(Vector3.new(0.56, coreS * 0.94, 0.48), CFrame.Angles(0, a, 0) * CFrame.new(0, 0.06, r), charCol, Enum.Material.Basalt)
				mkPart(Vector3.new(0.18, coreS * 0.80, 0.18), CFrame.Angles(0, a, 0) * CFrame.new(0, 0.08, r + 0.22), Color3.fromRGB(255, 134, 28), Enum.Material.Neon)
			end
		elseif tier == 5 then
			-- Emerald Monolith: temple gold trim + glowing emerald crystal cluster
			local goldCol = Color3.fromRGB(255, 212, 74)
			mkPart(Vector3.new(coreS + 0.46, 0.16, coreS + 0.46), CFrame.new(0, -halfS + 0.44, 0), goldCol, Enum.Material.Metal, nil, 0, 0.35)
			mkPart(Vector3.new(1.55, 0.16, 1.55), CFrame.new(0, halfS + 0.40, 0), goldCol, Enum.Material.Metal, nil, 0, 0.35)
			mkSpire(CFrame.new(0, halfS + 0.92, 0), 0.58, 1.15, rigDef.accentColor, Enum.Material.Neon, Color3.fromRGB(190, 255, 210), 0.12)
			mkSpire(CFrame.new(-0.48, halfS + 0.68, 0.18) * CFrame.Angles(0.15, 0, 0.36), 0.34, 0.72, rigDef.accentColor, Enum.Material.Neon, Color3.fromRGB(190, 255, 210), 0.15)
			mkSpire(CFrame.new(0.48, halfS + 0.64, -0.14) * CFrame.Angles(-0.12, 0, -0.38), 0.32, 0.68, rigDef.accentColor, Enum.Material.Neon, Color3.fromRGB(190, 255, 210), 0.15)
		elseif tier == 6 then
			-- Adamantium Node: cyber alloy fins + glowing cyan core & energy ring
			mkPart(Vector3.new(coreS + 0.42, 0.18, coreS + 0.42), CFrame.new(0, 0, 0), rigDef.accentColor, Enum.Material.Neon)
			for i = 1, 4 do
				local a = (i - 1) * math.pi * 0.5 + math.pi * 0.25
				local r = halfS * 1.40
				mkPart(Vector3.new(0.42, coreS * 1.05, 0.54), CFrame.Angles(0, a, 0) * CFrame.new(0, 0.12, r), Color3.fromRGB(48, 132, 146), Enum.Material.Metal, nil, 0, 0.32)
			end
			mkPart(Vector3.new(0.92, 0.92, 0.92), CFrame.new(0, halfS + 0.88, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), rigDef.accentColor, Enum.Material.Neon)
		elseif tier == 7 then
			-- Diamond Geode: dark crust framing + radiant translucent diamond spires
			local crust = Color3.fromRGB(46, 56, 76)
			for i = 1, 4 do
				local a = (i - 1) * math.pi * 0.5 + math.pi * 0.25
				local r = halfS * 1.32
				mkPart(Vector3.new(0.56, coreS * 0.88, 0.48), CFrame.Angles(0, a, 0) * CFrame.new(0, -0.05, r), crust, Enum.Material.Basalt)
			end
			mkSpire(CFrame.new(0, halfS + 0.98, 0), 0.64, 1.28, Color3.fromRGB(142, 244, 255), Enum.Material.Ice, Color3.fromRGB(235, 255, 255), 0.14)
			mkSpire(CFrame.new(-0.56, halfS + 0.72, 0.22) * CFrame.Angles(0.18, 0, 0.40), 0.40, 0.86, Color3.fromRGB(98, 224, 255), Enum.Material.Ice, Color3.fromRGB(235, 255, 255), 0.14)
			mkSpire(CFrame.new(0.56, halfS + 0.68, -0.18) * CFrame.Angles(-0.14, 0, -0.42), 0.38, 0.82, Color3.fromRGB(168, 250, 255), Enum.Material.Neon, Color3.fromRGB(255, 255, 255), 0.22)
		else
			-- Tier 8: Void Monolith — obsidian monolith + glowing neon violet fissures + floating void crystal & ring
			local voidDark = Color3.fromRGB(28, 16, 48)
			mkPart(Vector3.new(coreS + 0.46, 0.16, coreS + 0.46), CFrame.new(0, -halfS + 0.42, 0), rigDef.accentColor, Enum.Material.Neon)
			for i = 1, 4 do
				local a = (i - 1) * math.pi * 0.5 + math.pi * 0.25
				local r = halfS * 1.36
				mkPart(Vector3.new(0.52, coreS * 1.06, 0.48), CFrame.Angles(0, a, 0) * CFrame.new(0, 0.14, r), voidDark, Enum.Material.Basalt)
				mkPart(Vector3.new(0.18, coreS * 0.88, 0.18), CFrame.Angles(0, a, 0) * CFrame.new(0, 0.14, r + 0.22), rigDef.accentColor, Enum.Material.Neon)
			end
			mkSpire(CFrame.new(0, halfS + 1.06, 0), 0.60, 1.24, rigDef.accentColor, Enum.Material.Neon, Color3.fromRGB(255, 212, 255), 0.08)
			for s = 1, 8 do
				local sa = (s - 1) * (math.pi * 2 / 8)
				mkPart(Vector3.new(0.74, 0.14, 0.14), CFrame.new(0, halfS + 0.96, 0) * CFrame.Angles(0.28, sa, 0) * CFrame.new(0, 0, 1.38), Color3.fromRGB(238, 142, 255), Enum.Material.Neon)
			end
		end

		return m
	end

	local function renderQuarry(state: { [string]: any })
		stopQuarryPreviews()
		local profile = state.profile
		local activeTier = profile.equippedRigTier or profile.rigTier or 1
		setHeader("Quarry", "Upgrades", string.format("Active Tier %d • Unlocked %d/%d", activeTier, profile.rigTier, #GameConfig.RIG_TIERS))

		for _, rigDef in ipairs(GameConfig.RIG_TIERS) do
			local owned = profile.rigTier >= rigDef.tier
			local isEquipped = owned and (activeTier == rigDef.tier)
			local isNext = profile.rigTier + 1 == rigDef.tier
			local tierStyle = QUARRY_TIER_STYLES[rigDef.tier] or getExaggeratedTierStyle(nil, rigDef.color)

			local card = UiKit.makeFrame({
				name = "QuarryRow_T" .. rigDef.tier,
				size = UDim2.new(1, 0, 0, 102),
				color = Color3.new(1, 1, 1),
				radius = 6,
				strokeColor = if isEquipped then UiKit.Colors.Cash elseif isNext then UiKit.Colors.Gold else tierStyle.stroke,
				strokeThickness = if isEquipped then 3.6 elseif isNext then 3.2 else 2.8,
				gloss = false,
				parent = body,
			})
			card.ClipsDescendants = true
			card.LayoutOrder = rigDef.tier

			-- Exaggerated vivid tier gradient background
			local bgGrad = Instance.new("UIGradient")
			bgGrad.Name = "TierBgGradient"
			bgGrad.Rotation = 90
			bgGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, tierStyle.top),
				ColorSequenceKeypoint.new(0.52, tierStyle.mid),
				ColorSequenceKeypoint.new(1, tierStyle.bottom),
			})
			bgGrad.Parent = card

			-- Subtle top glossy highlight
			local gloss = Instance.new("Frame")
			gloss.Name = "TierBgGloss"
			gloss.Size = UDim2.new(1, 0, 0.42, 0)
			gloss.BackgroundColor3 = Color3.new(1, 1, 1)
			gloss.BackgroundTransparency = 0.80
			gloss.BorderSizePixel = 0
			gloss.ZIndex = 2
			gloss.Parent = card
			local glossGrad = Instance.new("UIGradient")
			glossGrad.Rotation = 90
			glossGrad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.15),
				NumberSequenceKeypoint.new(1, 1),
			})
			glossGrad.Parent = gloss

			-- 3D Quarry Train Block Model Viewport (background of the Tier badge & left hero showcase)
			local blockStage = Instance.new("Frame")
			blockStage.Name = "QuarryBlockStage"
			blockStage.Size = UDim2.fromOffset(86, 86)
			blockStage.Position = UDim2.new(0, 10, 0.5, 0)
			blockStage.AnchorPoint = Vector2.new(0, 0.5)
			blockStage.BackgroundTransparency = 1
			blockStage.BorderSizePixel = 0
			blockStage.ZIndex = 3
			blockStage.Parent = card

			local blockAura = Instance.new("Frame")
			blockAura.Name = "BlockAura"
			blockAura.Size = UDim2.fromOffset(74, 74)
			blockAura.Position = UDim2.fromScale(0.5, 0.5)
			blockAura.AnchorPoint = Vector2.new(0.5, 0.5)
			blockAura.BackgroundColor3 = tierStyle.glow
			blockAura.BackgroundTransparency = 0.56
			blockAura.BorderSizePixel = 0
			blockAura.ZIndex = 3
			blockAura.Parent = blockStage
			UiKit.addCorner(blockAura, 37)

			local vp = Instance.new("ViewportFrame")
			vp.Name = "QuarryBlockViewport"
			vp.Size = UDim2.fromScale(1, 1)
			vp.Position = UDim2.fromScale(0.5, 0.5)
			vp.AnchorPoint = Vector2.new(0.5, 0.5)
			vp.BackgroundTransparency = 1
			vp.BorderSizePixel = 0
			vp.Ambient = Color3.fromRGB(210, 216, 228)
			vp.LightColor = Color3.fromRGB(255, 250, 238)
			vp.LightDirection = Vector3.new(-0.8, -1.1, -0.9)
			vp.ZIndex = 4
			vp.Parent = blockStage

			local bModel = buildQuarryBoulderPreview(rigDef)
			bModel.Parent = vp
			local bcf, bsz = bModel:GetBoundingBox()
			local maxSpan = math.max(bsz.X, bsz.Y, bsz.Z, 3.2)
			local dist = (maxSpan * 0.5) / math.tan(math.rad(19)) * 1.24
			local vpCam = Instance.new("Camera")
			vpCam.FieldOfView = 38
			vpCam.CFrame = CFrame.lookAt(Vector3.new(dist * 0.42, bcf.Position.Y + dist * 0.36, dist * 0.88), Vector3.new(0, bcf.Position.Y, 0))
			vpCam.Parent = vp
			vp.CurrentCamera = vpCam

			table.insert(quarryPreviewEntries, {
				model = bModel,
				basePivot = bModel:GetPivot(),
				phase = rigDef.tier * 0.8,
			})

			-- Middle Info Column: Tier tag + Boulder Name + Power/sec + Req
			local infoX = 104
			local infoWOffset = -(infoX + 168)

			local topRow = Instance.new("Frame")
			topRow.Size = UDim2.new(1, infoWOffset, 0, 20)
			topRow.Position = UDim2.fromOffset(infoX, 11)
			topRow.BackgroundTransparency = 1
			topRow.ZIndex = 5
			topRow.Parent = card

			local topRowLayout = Instance.new("UIListLayout")
			topRowLayout.FillDirection = Enum.FillDirection.Horizontal
			topRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			topRowLayout.Padding = UDim.new(0, 8)
			topRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
			topRowLayout.Parent = topRow

			local tierHdr = UiKit.makeLabel({
				size = UDim2.fromOffset(0, 20),
				text = "Tier " .. tostring(rigDef.tier),
				color = Color3.fromRGB(255, 248, 148),
				fontFace = UiKit.Fonts.Heavy,
				textSize = 13,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.2,
				parent = topRow,
			})
			tierHdr.AutomaticSize = Enum.AutomaticSize.X
			tierHdr.LayoutOrder = 1
			tierHdr.ZIndex = 6

			if isEquipped then
				local eqTag = UiKit.makeLabel({
					size = UDim2.fromOffset(0, 20),
					text = "• ACTIVE",
					color = Color3.fromRGB(122, 255, 134),
					fontFace = UiKit.Fonts.Heavy,
					textSize = 12,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 2.0,
					parent = topRow,
				})
				eqTag.AutomaticSize = Enum.AutomaticSize.X
				eqTag.LayoutOrder = 2
				eqTag.ZIndex = 6
			elseif owned then
				local ownTag = UiKit.makeLabel({
					size = UDim2.fromOffset(0, 20),
					text = "• UNLOCKED",
					color = Color3.fromRGB(178, 244, 255),
					fontFace = UiKit.Fonts.Heavy,
					textSize = 12,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 2.0,
					parent = topRow,
				})
				ownTag.AutomaticSize = Enum.AutomaticSize.X
				ownTag.LayoutOrder = 2
				ownTag.ZIndex = 6
			end

			UiKit.makeLabel({
				name = "BoulderName",
				size = UDim2.new(1, infoWOffset, 0, 28),
				position = UDim2.fromOffset(infoX, 32),
				text = rigDef.name,
				color = UiKit.Colors.TextOnColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 18,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.4,
				truncate = true,
				parent = card,
			}).ZIndex = 5

			local minPower = rigDef.minPower or 0
			local hasPower = (profile.power or 0) >= minPower

			local pillRow = Instance.new("Frame")
			pillRow.Size = UDim2.new(1, infoWOffset, 0, 24)
			pillRow.Position = UDim2.fromOffset(infoX, 64)
			pillRow.BackgroundTransparency = 1
			pillRow.BorderSizePixel = 0
			pillRow.ZIndex = 5
			pillRow.Parent = card

			local pillLayout = Instance.new("UIListLayout")
			pillLayout.FillDirection = Enum.FillDirection.Horizontal
			pillLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			pillLayout.Padding = UDim.new(0, 8)
			pillLayout.Parent = pillRow

			local pwrLbl = UiKit.makeLabel({
				size = UDim2.fromOffset(0, 22),
				text = string.format("+%s Power/sec", DrillMath.formatNumber(rigDef.powerPerSec)),
				color = Color3.fromRGB(255, 232, 92),
				fontFace = UiKit.Fonts.Heavy,
				textSize = 13,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.0,
				parent = pillRow,
			})
			pwrLbl.AutomaticSize = Enum.AutomaticSize.X
			pwrLbl.ZIndex = 6

			if minPower > 0 and not owned then
				local reqLbl = UiKit.makeLabel({
					size = UDim2.fromOffset(0, 22),
					text = string.format("Req: %s Pwr", DrillMath.formatNumber(minPower)),
					color = if hasPower then Color3.fromRGB(128, 255, 138) else Color3.fromRGB(255, 128, 128),
					fontFace = UiKit.Fonts.Heavy,
					textSize = 12,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 2.0,
					parent = pillRow,
				})
				reqLbl.AutomaticSize = Enum.AutomaticSize.X
				reqLbl.ZIndex = 6
			end

			local btnText = if isEquipped
				then "EQUIPPED"
				elseif owned then "EQUIP"
				elseif isNext and not hasPower then ("NEED " .. DrillMath.formatNumber(minPower) .. " PWR")
				else ("$" .. DrillMath.formatNumber(rigDef.cost))
			local canBuy = isNext and hasPower and (profile.cash or 0) >= rigDef.cost
			local btnGrad = if isEquipped
				then UiKit.Gradients.Green
				elseif owned then UiKit.Gradients.Cyan
				elseif canBuy then UiKit.Gradients.Orange
				else UiKit.Gradients.Grey

			local btn = UiKit.makeButton({
				size = UDim2.fromOffset(146, 46),
				position = UDim2.new(1, -12, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = btnText,
				gradient = btnGrad,
				textSize = if isNext and not hasPower then 12 else 15,
				radius = 4,
				strokeThickness = 2.6,
				parent = card,
			})
			btn.ZIndex = 6
			btn.Activated:Connect(function()
				if owned and not isEquipped then
					actions.equipRig(rigDef.tier)
				elseif isNext then
					actions.buyRig()
				end
			end)
		end

		if #quarryPreviewEntries > 0 then
			quarryPreviewConn = RunService.RenderStepped:Connect(function(dt: number)
				quarryPreviewElapsed += dt
				for _, entry in ipairs(quarryPreviewEntries) do
					if entry.model.Parent then
						entry.model:PivotTo(CFrame.Angles(0, quarryPreviewElapsed * 0.85 + entry.phase, 0) * entry.basePivot)
					end
				end
			end)
		end

		body.CanvasPosition = Vector2.new(0, quarryCanvasY)
		quarryScrollConn = body:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			if activeTab == "Quarry" then
				quarryCanvasY = body.CanvasPosition.Y
			end
		end)
	end

	-- =========================================================================
	-- 4. INDEX (Wide Museum-Style Split: Top Rarity Bar + 4-Col Grid + Live 3D Inspector)
	-- =========================================================================
	local function renderIndex(state: { [string]: any })
		stopIndexConnections()
		local myToken = indexRenderToken

		local profile = state.profile
		local uniqueCount = state.uniqueIndexCount or 0
		local totalFinds = #GameConfig.FINDS
		local bonus = DrillMath.getIndexLuckBonus(uniqueCount)
		setHeader("Index", "Index", string.format("%d/%d (+%d%% Luck)", uniqueCount, totalFinds, math.floor(bonus * 100)))

		local discoveredMap = profile.discovered or {}
		local discoveredMutMap = profile.discoveredMutations or {}
		local ownedCountByFindId: { [string]: number } = {}
		local ownedMutsByFindId: { [string]: { [string]: boolean } } = {}
		if type(profile.finds) == "table" then
			for _, inst in ipairs(profile.finds) do
				if type(inst.findId) == "string" then
					ownedCountByFindId[inst.findId] = (ownedCountByFindId[inst.findId] or 0) + 1
					local mMap = ownedMutsByFindId[inst.findId]
					if not mMap then
						mMap = {}
						ownedMutsByFindId[inst.findId] = mMap
					end
					if type(inst.mutationId) == "string" and GameConfig.MUTATIONS[inst.mutationId] then
						mMap[inst.mutationId] = true
					end
				end
			end
		end

		local totalMutTypes = #INDEX_MUTATION_ENTRIES
		local function getUnlockedMutationsMap(findId: string): ({ [string]: boolean }, number)
			if discoveredMap[findId] ~= true then
				return {}, 0
			end
			local unlocked: { [string]: boolean } = { Normal = true }
			local stored = discoveredMutMap[findId]
			if type(stored) == "table" then
				for mutId, flag in pairs(stored) do
					if flag == true and GameConfig.MUTATIONS[mutId] then
						unlocked[mutId] = true
					end
				end
			end
			local ownedMuts = ownedMutsByFindId[findId]
			if ownedMuts then
				for mutId, flag in pairs(ownedMuts) do
					if flag == true and GameConfig.MUTATIONS[mutId] then
						unlocked[mutId] = true
					end
				end
			end
			local count = 0
			for _, mEntry in ipairs(INDEX_MUTATION_ENTRIES) do
				if unlocked[mEntry.id] then
					count += 1
				end
			end
			return unlocked, count
		end

		-- ---------------------------------------------------------------------
		-- TOP RARITY TAB BAR (All + Common -> Secret)
		-- ---------------------------------------------------------------------
		local topBar = UiKit.makeFrame({
			name = "IndexTopBar",
			size = UDim2.new(1, 0, 0, 44),
			color = UiKit.Colors.CardTint,
			radius = 4,
			strokeThickness = 2.4,
			parent = body,
		})
		topBar.LayoutOrder = 1

		UiKit.addPadding(topBar, 4, 6, 4, 6)
		local topBarLayout = Instance.new("UIListLayout")
		topBarLayout.FillDirection = Enum.FillDirection.Horizontal
		topBarLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		topBarLayout.SortOrder = Enum.SortOrder.LayoutOrder
		topBarLayout.Padding = UDim.new(0, 5)
		topBarLayout.Parent = topBar

		local rarityTabButtons: { [string]: TextButton } = {}
		local allBtn = UiKit.makeButton({
			name = "RarityTab_All",
			size = UDim2.new(0.088, -5, 1, 0),
			text = "All",
			gradient = UiKit.Gradients.Dark,
			textSize = 13,
			radius = 3,
			strokeThickness = 2.2,
			parent = topBar,
		})
		allBtn.LayoutOrder = 1
		rarityTabButtons.All = allBtn

		for idx, entry in ipairs(RARITY_SIDEBAR_ORDER) do
			local rBtn = UiKit.makeButton({
				name = "RarityTab_" .. entry.id,
				size = UDim2.new(0.912 / #RARITY_SIDEBAR_ORDER, -5, 1, 0),
				text = entry.label,
				gradient = entry.gradient,
				textSize = 13,
				radius = 3,
				strokeThickness = 2.2,
				parent = topBar,
			})
			rBtn.LayoutOrder = idx + 1
			rarityTabButtons[entry.id] = rBtn
		end

		local function refreshRarityTabsVisuals()
			for tabKey, btn in pairs(rarityTabButtons) do
				local isActive = (selectedIndexRarity == tabKey)
				local stroke = btn:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color = if isActive then Color3.new(1, 1, 1) else UiKit.Colors.Stroke
					stroke.Thickness = if isActive then 3.2 else 2.0
				end
			end
		end

		-- ---------------------------------------------------------------------
		-- MAIN SPLIT CONTAINER (Left: Progress + Toolbar + 4-Col Grid, Right: 3D Inspector)
		-- ---------------------------------------------------------------------
		local split = Instance.new("Frame")
		split.Name = "IndexSplit"
		split.Size = UDim2.new(1, 0, 1, -52)
		split.BackgroundTransparency = 1
		split.BorderSizePixel = 0
		split.LayoutOrder = 2
		split.Parent = body

		local leftPanel = UiKit.makeFrame({
			name = "LeftGridPanel",
			size = UDim2.new(0.60, -4, 1, 0),
			color = UiKit.Colors.CardTint,
			radius = 4,
			strokeThickness = 2.5,
			parent = split,
		})
		leftPanel.ClipsDescendants = true

		local rightPanel = UiKit.makeFrame({
			name = "SideInspectorPanel",
			size = UDim2.new(0.40, -4, 1, 0),
			position = UDim2.new(1, 0, 0, 0),
			anchorPoint = Vector2.new(1, 0),
			color = UiKit.Colors.CardTint,
			radius = 4,
			strokeThickness = 2.5,
			parent = split,
		})
		rightPanel.ClipsDescendants = true

		-- Progress Banner (dynamic for active rarity or All)
		local progressBanner = UiKit.makeFrame({
			name = "ProgressBanner",
			size = UDim2.new(1, -12, 0, 34),
			position = UDim2.fromOffset(6, 6),
			color = Color3.fromRGB(40, 42, 50),
			radius = 3,
			strokeThickness = 2.2,
			parent = leftPanel,
		})

		local progressTitleLbl = UiKit.makeLabel({
			size = UDim2.new(0.55, -8, 0, 18),
			position = UDim2.fromOffset(8, 2),
			text = "ALL RELICS",
			color = UiKit.Colors.Cash,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 12,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 1.6,
			truncate = true,
			parent = progressBanner,
		})

		local progressCountLbl = UiKit.makeLabel({
			size = UDim2.new(0.45, -8, 0, 18),
			position = UDim2.new(1, -8, 0, 2),
			anchorPoint = Vector2.new(1, 0),
			text = "0 / 0 Discovered",
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 11,
			alignX = Enum.TextXAlignment.Right,
			textStroke = true,
			textStrokeThickness = 1.6,
			truncate = true,
			parent = progressBanner,
		})

		local barTrack = UiKit.makeFrame({
			size = UDim2.new(1, -16, 0, 8),
			position = UDim2.fromOffset(8, 22),
			color = Color3.fromRGB(24, 26, 32),
			radius = 2,
			strokeThickness = 1.6,
			parent = progressBanner,
		})
		barTrack.ClipsDescendants = true

		local barFill = UiKit.makeFrame({
			name = "ProgressFill",
			size = UDim2.fromScale(0, 1),
			gradient = UiKit.Gradients.Green,
			stroke = false,
			parent = barTrack,
		})

		-- Persistent Toolbar: Search Box + All / Found / Missing filter buttons
		local toolbar = Instance.new("Frame")
		toolbar.Name = "Toolbar"
		toolbar.Size = UDim2.new(1, -12, 0, 34)
		toolbar.Position = UDim2.fromOffset(6, 44)
		toolbar.BackgroundTransparency = 1
		toolbar.Parent = leftPanel

		local searchBoxFrame = UiKit.makeFrame({
			name = "SearchBoxFrame",
			size = UDim2.new(1, -184, 1, 0),
			color = Color3.fromRGB(34, 36, 42),
			radius = 3,
			strokeThickness = 2,
			parent = toolbar,
		})

		local searchInput = Instance.new("TextBox")
		searchInput.Name = "SearchInput"
		searchInput.Size = UDim2.new(1, -28, 1, 0)
		searchInput.Position = UDim2.fromOffset(8, 0)
		searchInput.BackgroundTransparency = 1
		searchInput.Text = indexSearchText
		searchInput.PlaceholderText = "Search relics or layers..."
		searchInput.PlaceholderColor3 = Color3.fromRGB(146, 150, 162)
		searchInput.TextColor3 = UiKit.Colors.TextOnColor
		searchInput.FontFace = UiKit.Fonts.Bold
		searchInput.TextSize = 12
		searchInput.TextXAlignment = Enum.TextXAlignment.Left
		searchInput.ClearTextOnFocus = false
		searchInput.Parent = searchBoxFrame

		local clearSearchBtn = Instance.new("TextButton")
		clearSearchBtn.Name = "ClearSearch"
		clearSearchBtn.Size = UDim2.fromOffset(22, 22)
		clearSearchBtn.Position = UDim2.new(1, -4, 0.5, 0)
		clearSearchBtn.AnchorPoint = Vector2.new(1, 0.5)
		clearSearchBtn.BackgroundTransparency = 1
		clearSearchBtn.Text = "×"
		clearSearchBtn.TextColor3 = Color3.fromRGB(190, 194, 206)
		clearSearchBtn.FontFace = UiKit.Fonts.Heavy
		clearSearchBtn.TextSize = 16
		clearSearchBtn.Visible = (indexSearchText ~= "")
		clearSearchBtn.Parent = searchBoxFrame

		local statusBtns: { [string]: TextButton } = {}
		local statusSpecs = {
			{ id = "All", label = "All", grad = UiKit.Gradients.Blue, x = -122 },
			{ id = "Found", label = "Found", grad = UiKit.Gradients.Green, x = -61 },
			{ id = "Missing", label = "Missing", grad = UiKit.Gradients.Orange, x = 0 },
		}
		for _, spec in ipairs(statusSpecs) do
			local sBtn = UiKit.makeButton({
				name = "StatusBtn_" .. spec.id,
				size = UDim2.fromOffset(58, 34),
				position = UDim2.new(1, spec.x, 0, 0),
				anchorPoint = Vector2.new(1, 0),
				text = spec.label,
				gradient = UiKit.Gradients.Dark,
				textSize = 11,
				radius = 3,
				strokeThickness = 2,
				parent = toolbar,
			})
			statusBtns[spec.id] = sBtn
		end

		local function refreshStatusButtonsVisuals()
			for _, spec in ipairs(statusSpecs) do
				local b = statusBtns[spec.id]
				if b then
					local active = (indexStatusFilter == spec.id)
					UiKit.applyPreset(b, if active then spec.grad else UiKit.Gradients.Dark)
					local lip = b:FindFirstChild("BottomLip")
					if lip and lip:IsA("Frame") then
						lip.BackgroundColor3 = if active then spec.grad.lip else UiKit.Gradients.Dark.lip
					end
					local stroke = b:FindFirstChildOfClass("UIStroke")
					if stroke then
						stroke.Color = if active then Color3.new(1, 1, 1) else UiKit.Colors.Stroke
						stroke.Thickness = if active then 2.6 else 2.0
					end
				end
			end
		end

		-- Grid ScrollingFrame
		local gridScroll = Instance.new("ScrollingFrame")
		gridScroll.Name = "GridScroll"
		gridScroll.Size = UDim2.new(1, -12, 1, -90)
		gridScroll.Position = UDim2.fromOffset(6, 84)
		gridScroll.BackgroundTransparency = 1
		gridScroll.BorderSizePixel = 0
		gridScroll.ScrollBarThickness = 5
		gridScroll.ScrollBarImageColor3 = Color3.new(1, 1, 1)
		gridScroll.ScrollBarImageTransparency = 0.45
		gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		gridScroll.CanvasSize = UDim2.new()
		gridScroll.Parent = leftPanel

		local tileStrokesById: { [string]: { stroke: UIStroke, defaultColor: Color3, defaultThick: number } } = {}

		local function updateTileSelectionVisuals()
			for fId, rec in pairs(tileStrokesById) do
				if fId == selectedIndexFindId then
					rec.stroke.Color = UiKit.Colors.Gold
					rec.stroke.Thickness = 3.4
				else
					rec.stroke.Color = rec.defaultColor
					rec.stroke.Thickness = rec.defaultThick
				end
			end
		end

		local function clearInspectorConns()
			isDraggingIndexModel = false
			for _, conn in ipairs(indexInspectorConns) do
				conn:Disconnect()
			end
			table.clear(indexInspectorConns)
		end

		local function renderInspector()
			clearInspectorConns()
			clearChildren(rightPanel)

			local inner = Instance.new("Frame")
			inner.Name = "InspectorInner"
			inner.Size = UDim2.new(1, -18, 1, -18)
			inner.Position = UDim2.fromOffset(9, 9)
			inner.BackgroundTransparency = 1
			inner.Parent = rightPanel

			local findDef = if selectedIndexFindId then GameConfig.FindsById[selectedIndexFindId] else nil
			if not findDef then
				UiKit.makeLabel({
					size = UDim2.new(1, -16, 1, 0),
					position = UDim2.fromOffset(8, 0),
					text = "No relics match this filter.\nTry clearing Search or switching tabs!",
					color = UiKit.Colors.TextMuted,
					fontFace = UiKit.Fonts.ExtraBold,
					textSize = 13,
					parent = inner,
				})
				return
			end

			local found = discoveredMap[findDef.id] == true
			local rarityDef = GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common
			local stratumDef = GameConfig.StrataById[findDef.stratumId]
			local isSecretTier = (findDef.rarity == "Secret")
			local tierStyle = getExaggeratedTierStyle(findDef.rarity, rarityDef.color)

			if not found then
				-- Undiscovered "???" Card with Stratum + Depth hunting clues
				local statusBar = UiKit.makeFrame({
					name = "StatusBanner",
					size = UDim2.new(1, 0, 0, 24),
					color = if isSecretTier then Color3.fromRGB(16, 98, 96) else Color3.fromRGB(58, 62, 72),
					radius = 3,
					strokeThickness = 2,
					parent = inner,
				})
				UiKit.makeLabel({
					size = UDim2.fromScale(1, 1),
					text = if isSecretTier then "UNDISCOVERED SECRET" else "UNDISCOVERED RELIC",
					color = UiKit.Colors.TextOnColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 11,
					textStroke = true,
					textStrokeThickness = 1.6,
					parent = statusBar,
				})

				local stage = UiKit.makeFrame({
					name = "MysteryStage",
					size = UDim2.new(1, 0, 0, 294),
					position = UDim2.fromOffset(0, 28),
					color = if isSecretTier then Color3.fromRGB(14, 22, 30) else Color3.fromRGB(28, 32, 42),
					radius = 6,
					strokeColor = rarityDef.color,
					strokeThickness = 3.0,
					gloss = false,
					parent = inner,
				})
				stage.ClipsDescendants = true

				local mystGrad = Instance.new("UIGradient")
				mystGrad.Rotation = 90
				mystGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 28, 38):Lerp(rarityDef.color, 0.25)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 16, 24)),
				})
				mystGrad.Parent = stage

				local qBadge = UiKit.makeFrame({
					size = UDim2.fromOffset(112, 112),
					position = UDim2.new(0.5, 0, 0.36, 0),
					anchorPoint = Vector2.new(0.5, 0.5),
					color = Color3.fromRGB(18, 22, 30),
					radius = 14,
					strokeColor = rarityDef.color,
					strokeThickness = 3.2,
					gloss = false,
					parent = stage,
				})
				UiKit.makeLabel({
					size = UDim2.fromScale(1, 1),
					text = "?",
					color = rarityDef.color,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 62,
					textStroke = true,
					textStrokeThickness = 3,
					parent = qBadge,
				})

				local specsBox = Instance.new("Frame")
				specsBox.Size = UDim2.new(1, -12, 0, 68)
				specsBox.Position = UDim2.new(0.5, 0, 1, -10)
				specsBox.AnchorPoint = Vector2.new(0.5, 1)
				specsBox.BackgroundTransparency = 1
				specsBox.Parent = stage

				local specsLayout = Instance.new("UIListLayout")
				specsLayout.FillDirection = Enum.FillDirection.Vertical
				specsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
				specsLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
				specsLayout.SortOrder = Enum.SortOrder.LayoutOrder
				specsLayout.Padding = UDim.new(0, 6)
				specsLayout.Parent = specsBox

				UiKit.makeLabel({
					size = UDim2.new(1, 0, 0, 26),
					text = "???",
					color = rarityDef.color,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 22,
					textStroke = true,
					textStrokeThickness = 2.4,
					parent = specsBox,
				}).LayoutOrder = 1

				local pillRow = Instance.new("Frame")
				pillRow.Size = UDim2.new(1, 0, 0, 24)
				pillRow.BackgroundTransparency = 1
				pillRow.LayoutOrder = 2
				pillRow.Parent = specsBox

				local pLayout = Instance.new("UIListLayout")
				pLayout.FillDirection = Enum.FillDirection.Horizontal
				pLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
				pLayout.VerticalAlignment = Enum.VerticalAlignment.Center
				pLayout.SortOrder = Enum.SortOrder.LayoutOrder
				pLayout.Padding = UDim.new(0, 5)
				pLayout.Parent = pillRow

				local baseOneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(findDef.id, "Normal"))
				makeSolidPill(pillRow, rarityDef.name, rarityDef.color, 11, 22).LayoutOrder = 1
				makeSolidPill(pillRow, baseOneInStr, Color3.fromRGB(28, 34, 48), 11, 22).LayoutOrder = 2
				makeSolidPill(pillRow, findDef.category, Color3.fromRGB(58, 66, 86), 11, 22).LayoutOrder = 3

				local clueCard = UiKit.makeFrame({
					name = "ClueCard",
					size = UDim2.new(1, 0, 0, 97),
					position = UDim2.fromOffset(0, 328),
					color = Color3.fromRGB(34, 38, 48),
					radius = 5,
					strokeColor = rarityDef.color,
					strokeThickness = 2.2,
					parent = inner,
				})
				UiKit.makeLabel({
					size = UDim2.new(1, -16, 0, 18),
					position = UDim2.fromOffset(8, 6),
					text = "HUNTING CLUE",
					color = rarityDef.color,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 12,
					textStroke = true,
					textStrokeThickness = 1.6,
					parent = clueCard,
				})
				local stratumName = if stratumDef then stratumDef.name else findDef.stratumId
				UiKit.makeLabel({
					size = UDim2.new(1, -16, 0, 20),
					position = UDim2.fromOffset(8, 26),
					text = "Found in: " .. stratumName,
					color = UiKit.Colors.TextOnColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 13,
					textStroke = true,
					textStrokeThickness = 1.8,
					truncate = true,
					parent = clueCard,
				})
				local depthText = if stratumDef
					then string.format("Depth: %s – %s", DrillMath.formatMeters(stratumDef.minDepth), DrillMath.formatMeters(stratumDef.maxDepth))
					else "Depth: Deep Strata"
				UiKit.makeLabel({
					size = UDim2.new(1, -16, 0, 18),
					position = UDim2.fromOffset(8, 48),
					text = depthText,
					color = Color3.fromRGB(152, 232, 255),
					fontFace = UiKit.Fonts.Heavy,
					textSize = 12,
					textStroke = true,
					textStrokeThickness = 1.6,
					truncate = true,
					parent = clueCard,
				})
				UiKit.makeLabel({
					size = UDim2.new(1, -16, 0, 22),
					position = UDim2.fromOffset(8, 69),
					text = "Excavate in this stratum to unlock its 3D entry & mutations!",
					color = UiKit.Colors.TextMuted,
					fontFace = UiKit.Fonts.Bold,
					textSize = 11,
					truncate = true,
					parent = clueCard,
				})
				return
			end

			-- Discovered Relic: Live Drag-to-Rotate 3D Stage + 2x3 Mutation Unlock Switcher
			local unlockedMap, unlockedCount = getUnlockedMutationsMap(findDef.id)
			if not unlockedMap[selectedIndexMut] then
				selectedIndexMut = "Normal"
			end
			local ownedCount = ownedCountByFindId[findDef.id] or 0

			local statusText = if ownedCount > 0
				then string.format("DISCOVERED • IN BAG: %d", ownedCount)
				else string.format("DISCOVERED • %d/%d MUTATIONS", unlockedCount, totalMutTypes)
			local statusBar = UiKit.makeFrame({
				name = "StatusBanner",
				size = UDim2.new(1, 0, 0, 24),
				color = if ownedCount > 0 then UiKit.Colors.CashDark else UiKit.Colors.LuckDark,
				radius = 3,
				strokeThickness = 2,
				parent = inner,
			})
			UiKit.makeLabel({
				size = UDim2.fromScale(1, 1),
				text = statusText,
				color = UiKit.Colors.TextOnColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 11,
				textStroke = true,
				textStrokeThickness = 1.6,
				parent = statusBar,
			})

			local stage = UiKit.makeFrame({
				name = "PreviewStage",
				size = UDim2.new(1, 0, 0, 294),
				position = UDim2.fromOffset(0, 28),
				color = rarityDef.color,
				radius = 6,
				strokeColor = tierStyle.stroke,
				strokeThickness = 3.2,
				gloss = false,
				parent = inner,
			})
			stage.ClipsDescendants = true
			stage.ZIndex = 4

			local stageStroke = stage:FindFirstChildOfClass("UIStroke")

			local dragHint = UiKit.makeLabel({
				size = UDim2.fromOffset(112, 18),
				position = UDim2.new(1, -8, 0, 6),
				anchorPoint = Vector2.new(1, 0),
				text = "Drag to Rotate",
				color = Color3.new(1, 1, 1),
				fontFace = UiKit.Fonts.ExtraBold,
				textSize = 10,
				textStroke = true,
				textStrokeThickness = 1.6,
				alignX = Enum.TextXAlignment.Right,
				parent = stage,
			})
			dragHint.TextTransparency = 0.12
			dragHint.ZIndex = 10

			local vp = Instance.new("ViewportFrame")
			vp.Name = "InspectorViewport"
			vp.Size = UDim2.new(1, -12, 1, -92)
			vp.Position = UDim2.fromOffset(6, 4)
			vp.BackgroundTransparency = 1
			vp.BorderSizePixel = 0
			vp.ZIndex = 6
			vp.Parent = stage

			local dragBtn = Instance.new("TextButton")
			dragBtn.Name = "DragHitbox"
			dragBtn.Size = vp.Size
			dragBtn.Position = vp.Position
			dragBtn.BackgroundTransparency = 1
			dragBtn.Text = ""
			dragBtn.AutoButtonColor = false
			dragBtn.BorderSizePixel = 0
			dragBtn.Active = true
			dragBtn.ZIndex = 7
			dragBtn.Parent = stage

			local specsBox = Instance.new("Frame")
			specsBox.Name = "ItemSpecsBox"
			specsBox.Size = UDim2.new(1, -12, 0, 84)
			specsBox.Position = UDim2.new(0.5, 0, 1, -6)
			specsBox.AnchorPoint = Vector2.new(0.5, 1)
			specsBox.BackgroundTransparency = 1
			specsBox.BorderSizePixel = 0
			specsBox.ZIndex = 8
			specsBox.Parent = stage

			local specsLayout = Instance.new("UIListLayout")
			specsLayout.FillDirection = Enum.FillDirection.Vertical
			specsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			specsLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
			specsLayout.SortOrder = Enum.SortOrder.LayoutOrder
			specsLayout.Padding = UDim.new(0, 4)
			specsLayout.Parent = specsBox

			local itemNameLbl = UiKit.makeLabel({
				name = "ItemName",
				size = UDim2.new(1, -4, 0, 24),
				text = findDef.name,
				color = UiKit.Colors.TextOnColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 17,
				textStroke = true,
				textStrokeThickness = 2.4,
				truncate = true,
				parent = specsBox,
			})
			itemNameLbl.LayoutOrder = 1
			itemNameLbl.ZIndex = 9

			local midRow = Instance.new("Frame")
			midRow.Name = "MidSpecsRow"
			midRow.Size = UDim2.new(1, 0, 0, 24)
			midRow.BackgroundTransparency = 1
			midRow.LayoutOrder = 2
			midRow.ZIndex = 9
			midRow.Parent = specsBox
			local midLayout = Instance.new("UIListLayout")
			midLayout.FillDirection = Enum.FillDirection.Horizontal
			midLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			midLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			midLayout.SortOrder = Enum.SortOrder.LayoutOrder
			midLayout.Padding = UDim.new(0, 4)
			midLayout.Parent = midRow

			local statsRow = Instance.new("Frame")
			statsRow.Name = "BottomSpecsRow"
			statsRow.Size = UDim2.new(1, 0, 0, 22)
			statsRow.BackgroundTransparency = 1
			statsRow.LayoutOrder = 3
			statsRow.ZIndex = 9
			statsRow.Parent = specsBox
			local statsLayout = Instance.new("UIListLayout")
			statsLayout.FillDirection = Enum.FillDirection.Horizontal
			statsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			statsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
			statsLayout.Padding = UDim.new(0, 4)
			statsLayout.Parent = statsRow

			local mutGridFrame = Instance.new("Frame")
			mutGridFrame.Name = "MutationSwitcherGrid"
			mutGridFrame.Size = UDim2.new(1, 0, 0, 76)
			mutGridFrame.Position = UDim2.fromOffset(0, 328)
			mutGridFrame.BackgroundTransparency = 1
			mutGridFrame.Parent = inner

			local mutGrid = Instance.new("UIGridLayout")
			mutGrid.CellSize = UDim2.new(0.333, -4, 0, 35)
			mutGrid.CellPadding = UDim2.fromOffset(5, 5)
			mutGrid.SortOrder = Enum.SortOrder.LayoutOrder
			mutGrid.Parent = mutGridFrame

			local defaultHintText = string.format("Drag 3D relic to rotate • %d/%d Mutations Unlocked", unlockedCount, totalMutTypes)
			local hintLbl = UiKit.makeLabel({
				name = "MutationHintLabel",
				size = UDim2.new(1, 0, 0, 18),
				position = UDim2.fromOffset(0, 407),
				text = defaultHintText,
				color = UiKit.Colors.TextMuted,
				fontFace = UiKit.Fonts.ExtraBold,
				textSize = 11,
				truncate = true,
				parent = inner,
			})

			local yaw = math.rad(25)
			local showcaseElapsed = 0
			local dragging = false
			local lastDragX = 0
			local previewModel: Model? = nil
			local basePivot = CFrame.new()

			local function rebuildStageForMutation(mutId: string)
				local atmo = INDEX_STAGE_ATMOSPHERE[mutId] or INDEX_STAGE_ATMOSPHERE.Normal
				applyExaggeratedTierBg(stage, findDef.rarity, rarityDef.color, 4, atmo.override)
				if atmo.rainbow then
					local bgGrad = stage:FindFirstChild("TierBgGradient")
					if bgGrad and bgGrad:IsA("UIGradient") then
						bgGrad.Rotation = 35
						bgGrad.Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 76, 186)),
							ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 234, 68)),
							ColorSequenceKeypoint.new(0.50, Color3.fromRGB(64, 255, 192)),
							ColorSequenceKeypoint.new(0.75, Color3.fromRGB(84, 164, 255)),
							ColorSequenceKeypoint.new(1.00, Color3.fromRGB(218, 84, 255)),
						})
					end
				end
				if stageStroke then
					stageStroke.Color = atmo.border or tierStyle.stroke
				end
				vp.BackgroundTransparency = 1
				local okModel, m, cam, pivot = pcall(function()
					return ModelFactory.frameModelInViewport(vp, findDef.id, mutId, yaw)
				end)
				if okModel and m and cam and pivot then
					cam.FieldOfView = 36
					previewModel = m
					basePivot = pivot
					ModelFactory.animateTierAccents(m, showcaseElapsed)
				end

				clearChildren(midRow)
				clearChildren(statsRow)
				local rebirths = profile.rebirths or 0
				local oneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(findDef.id, mutId))
				local cps = DrillMath.computeFindCashPerSec(findDef.id, mutId, rebirths)
				local mult = DrillMath.computeFindMultiplier(mutId, rebirths)
				local sellVal = DrillMath.computeFindSellValue(findDef.id, mutId)
				local layerName = if stratumDef then stratumDef.name else findDef.stratumId
				local mutDef = GameConfig.MUTATIONS[mutId] or GameConfig.MUTATIONS.Normal

				makeSolidPill(midRow, rarityDef.name, rarityDef.color, 11, 22).LayoutOrder = 1
				makeSolidPill(
					midRow,
					string.format("+$%s/s (%s)", DrillMath.formatNumber(cps), DrillMath.formatMultiplier(mult)),
					UiKit.Colors.CashDark,
					11,
					22
				).LayoutOrder = 2
				makeSolidPill(midRow, "$" .. DrillMath.formatNumber(sellVal), Color3.fromRGB(184, 122, 12), 11, 22).LayoutOrder = 3

				makeSolidPill(statsRow, oneInStr, Color3.fromRGB(28, 34, 48), 10, 20).LayoutOrder = 1
				makeSolidPill(statsRow, layerName, Color3.fromRGB(58, 66, 86), 10, 20).LayoutOrder = 2
				if mutId ~= "Normal" then
					makeSolidPill(statsRow, mutDef.name, mutDef.color, 10, 20).LayoutOrder = 3
				end
			end

			local mutButtons: { [string]: TextButton } = {}
			local function refreshMutButtons()
				for _, mEntry in ipairs(INDEX_MUTATION_ENTRIES) do
					local b = mutButtons[mEntry.id]
					if b then
						local isUnlocked = unlockedMap[mEntry.id] == true
						local active = isUnlocked and (mEntry.id == selectedIndexMut)
						if isUnlocked then
							b.Text = if active then ("▶ " .. mEntry.label) else mEntry.label
							b.TextColor3 = UiKit.Colors.TextOnColor
						else
							b.Text = mEntry.label
							b.TextColor3 = Color3.fromRGB(148, 154, 168)
						end
						local stroke = b:FindFirstChildOfClass("UIStroke")
						if stroke then
							stroke.Color = if active then Color3.new(1, 1, 1) else UiKit.Colors.Stroke
							stroke.Thickness = if active then 3.2 else 2.0
						end
					end
				end
			end

			for i, mEntry in ipairs(INDEX_MUTATION_ENTRIES) do
				local isUnlocked = unlockedMap[mEntry.id] == true
				local mBtn = UiKit.makeButton({
					name = "Mut_" .. mEntry.id,
					size = UDim2.fromOffset(110, 35),
					text = mEntry.label,
					color = if isUnlocked then Color3.new(1, 1, 1) else Color3.fromRGB(40, 44, 52),
					textColor = if isUnlocked then UiKit.Colors.TextOnColor else Color3.fromRGB(148, 154, 168),
					textSize = 11,
					radius = 4,
					strokeThickness = 2.0,
					parent = mutGridFrame,
				})
				mBtn.LayoutOrder = i
				mBtn.ClipsDescendants = true
				if isUnlocked then
					for _, child in ipairs(mBtn:GetChildren()) do
						if child:IsA("UIGradient") then
							child:Destroy()
						end
					end
					local btnGrad = Instance.new("UIGradient")
					btnGrad.Name = "MutExaggeratedGrad"
					btnGrad.Rotation = mEntry.rot
					btnGrad.Color = mEntry.grad
					btnGrad.Parent = mBtn
					local lip = mBtn:FindFirstChild("BottomLip")
					if lip and lip:IsA("Frame") then
						lip.BackgroundColor3 = mEntry.lip
					end
				else
					local lip = mBtn:FindFirstChild("BottomLip")
					if lip and lip:IsA("Frame") then
						lip.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
					end
				end

				mutButtons[mEntry.id] = mBtn
				table.insert(indexInspectorConns, mBtn.Activated:Connect(function()
					if not isUnlocked then
						hintLbl.Text = if mEntry.id == "Prismatic"
							then "Unlock Prismatic by Fusing Void copies!"
							else ("Unlock " .. mEntry.label .. " via Drilling or Fusion!")
						hintLbl.TextColor3 = Color3.fromRGB(255, 206, 86)
						return
					end
					hintLbl.Text = defaultHintText
					hintLbl.TextColor3 = UiKit.Colors.TextMuted
					if selectedIndexMut ~= mEntry.id then
						selectedIndexMut = mEntry.id
						refreshMutButtons()
						rebuildStageForMutation(selectedIndexMut)
					end
				end))
			end

			refreshMutButtons()
			rebuildStageForMutation(selectedIndexMut)

			table.insert(indexInspectorConns, dragBtn.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					dragging = true
					isDraggingIndexModel = true
					lastDragX = input.Position.X
				end
			end))
			table.insert(indexInspectorConns, UserInputService.InputChanged:Connect(function(input: InputObject)
				if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
					local dx = input.Position.X - lastDragX
					lastDragX = input.Position.X
					yaw += dx * 0.012
					if previewModel and previewModel.Parent then
						previewModel:PivotTo(CFrame.Angles(0, yaw, 0) * basePivot)
					end
				end
			end))
			table.insert(indexInspectorConns, UserInputService.InputEnded:Connect(function(input: InputObject)
				if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
					dragging = false
					isDraggingIndexModel = false
					indexDragSuppressUntil = os.clock() + 0.18
				end
			end))
			table.insert(indexInspectorConns, RunService.RenderStepped:Connect(function(dt: number)
				if not vp.Parent or myToken ~= indexRenderToken then
					return
				end
				showcaseElapsed += dt
				if previewModel and previewModel.Parent then
					if not dragging then
						yaw += dt * 0.85
						previewModel:PivotTo(CFrame.Angles(0, yaw, 0) * basePivot)
					end
					ModelFactory.animateTierAccents(previewModel, showcaseElapsed)
				end
			end))
		end

		local function rebuildGrid()
			if indexScrollConn then
				indexScrollConn:Disconnect()
				indexScrollConn = nil
			end
			table.clear(tileStrokesById)
			clearChildren(gridScroll)

			refreshRarityTabsVisuals()
			refreshStatusButtonsVisuals()

			-- Compute tier progress banner stats
			local tierTotal = 0
			local tierFound = 0
			for _, findDef in ipairs(GameConfig.FINDS) do
				if selectedIndexRarity == "All" or findDef.rarity == selectedIndexRarity then
					tierTotal += 1
					if discoveredMap[findDef.id] == true then
						tierFound += 1
					end
				end
			end

			if selectedIndexRarity == "All" then
				progressTitleLbl.Text = "ALL RELICS"
				progressTitleLbl.TextColor3 = UiKit.Colors.Cash
				UiKit.applyPreset(barFill, UiKit.Gradients.Green)
			else
				local rarityDef = GameConfig.RARITIES[selectedIndexRarity] or GameConfig.RARITIES.Common
				progressTitleLbl.Text = string.upper(rarityDef.name) .. " TIER"
				progressTitleLbl.TextColor3 = rarityDef.color
				local activeGrad = UiKit.Gradients.Green
				for _, entry in ipairs(RARITY_SIDEBAR_ORDER) do
					if entry.id == selectedIndexRarity then
						activeGrad = entry.gradient
						break
					end
				end
				UiKit.applyPreset(barFill, activeGrad)
			end
			progressCountLbl.Text = string.format("%d / %d Discovered", tierFound, tierTotal)
			local pct = math.clamp(tierFound / math.max(1, tierTotal), 0, 1)
			barFill.Visible = pct > 0
			barFill.Size = UDim2.fromScale(pct, 1)

			-- Filter & sort finds
			local query = string.lower(indexSearchText)
			local filtered: { GameConfig.FindDef } = {}
			for _, findDef in ipairs(GameConfig.FINDS) do
				local found = discoveredMap[findDef.id] == true
				local matchesRarity = (selectedIndexRarity == "All") or (findDef.rarity == selectedIndexRarity)
				local matchesStatus = (indexStatusFilter == "All")
					or (indexStatusFilter == "Found" and found)
					or (indexStatusFilter == "Missing" and not found)
				local matchesQuery = true
				if query ~= "" then
					local stratumDef = GameConfig.StrataById[findDef.stratumId]
					local layerName = if stratumDef then stratumDef.name else ""
					local haystack = if found
						then string.lower(findDef.name .. " " .. findDef.rarity .. " " .. findDef.category .. " " .. findDef.stratumId .. " " .. layerName)
						else string.lower(findDef.rarity .. " " .. findDef.category .. " " .. findDef.stratumId .. " " .. layerName)
					matchesQuery = string.find(haystack, query, 1, true) ~= nil
				end
				if matchesRarity and matchesStatus and matchesQuery then
					table.insert(filtered, findDef)
				end
			end

			table.sort(filtered, function(a: GameConfig.FindDef, b: GameConfig.FindDef)
				local rankA = RARITY_RANK[a.rarity] or 1
				local rankB = RARITY_RANK[b.rarity] or 1
				if rankA ~= rankB then
					return rankA < rankB
				end
				local oneInA = DrillMath.computeBaseOneIn(a.id, "Normal")
				local oneInB = DrillMath.computeBaseOneIn(b.id, "Normal")
				if oneInA ~= oneInB then
					return oneInA < oneInB
				end
				return a.baseCashPerSec < b.baseCashPerSec
			end)

			local selectedInFiltered = false
			if selectedIndexFindId then
				for _, f in ipairs(filtered) do
					if f.id == selectedIndexFindId then
						selectedInFiltered = true
						break
					end
				end
			end
			if not selectedInFiltered then
				if #filtered > 0 then
					-- Prefer selecting the first discovered relic if available, else the first entry
					selectedIndexFindId = filtered[1].id
					for _, f in ipairs(filtered) do
						if discoveredMap[f.id] == true then
							selectedIndexFindId = f.id
							break
						end
					end
				else
					selectedIndexFindId = nil
				end
				selectedIndexMut = "Normal"
			end

			UiKit.addPadding(gridScroll, 2, 8, 6, 2)

			if #filtered == 0 then
				UiKit.makeLabel({
					size = UDim2.new(1, 0, 0, 80),
					text = "No relics match this filter.",
					color = UiKit.Colors.TextMuted,
					fontFace = UiKit.Fonts.ExtraBold,
					textSize = 13,
					parent = gridScroll,
				})
				renderInspector()
				return
			end

			local grid = Instance.new("UIGridLayout")
			grid.CellSize = UDim2.new(0.25, -5, 0, 126)
			grid.CellPadding = UDim2.fromOffset(6, 6)
			grid.SortOrder = Enum.SortOrder.LayoutOrder
			grid.Parent = gridScroll

			local lazyEntries: { { rowIdx: number, vp: ViewportFrame, findId: string, loaded: boolean } } = {}

			for idx, findDef in ipairs(filtered) do
				local found = discoveredMap[findDef.id] == true
				local rarityDef = GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common
				local isSecretTier = (findDef.rarity == "Secret")
				local tierStyle = getExaggeratedTierStyle(findDef.rarity, rarityDef.color)
				local isSelected = (findDef.id == selectedIndexFindId)
				local oneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(findDef.id, "Normal"))

				local defaultStrokeColor = if found
					then tierStyle.stroke
					elseif isSecretTier then Color3.fromRGB(36, 152, 146)
					else rarityDef.color:Lerp(Color3.fromRGB(54, 58, 68), 0.55)
				local defaultStrokeThick = if found then 2.6 else 2.2

				local tile = Instance.new("TextButton")
				tile.Name = "IndexTile_" .. findDef.id
				tile.Size = UDim2.fromOffset(124, 126)
				tile.BackgroundColor3 = if found
					then rarityDef.color
					elseif isSecretTier then Color3.fromRGB(16, 22, 30)
					else Color3.fromRGB(32, 36, 46)
				tile.Text = ""
				tile.AutoButtonColor = false
				tile.BorderSizePixel = 0
				tile.LayoutOrder = idx
				tile.ClipsDescendants = true
				tile.Parent = gridScroll
				UiKit.addCorner(tile, 5)
				local tileStroke = UiKit.addStroke(
					tile,
					if isSelected then 3.4 else defaultStrokeThick,
					if isSelected then UiKit.Colors.Gold else defaultStrokeColor
				)
				UiKit.attachSpring(tile)

				tileStrokesById[findDef.id] = {
					stroke = tileStroke,
					defaultColor = defaultStrokeColor,
					defaultThick = defaultStrokeThick,
				}

				if found then
					applyExaggeratedTierBg(tile, findDef.rarity, rarityDef.color, 1)

					local topOddsLbl = UiKit.makeLabel({
						name = "TopOdds",
						size = UDim2.new(0.62, -4, 0, 16),
						position = UDim2.fromOffset(5, 4),
						text = oneInStr,
						color = UiKit.Colors.TextOnColor,
						fontFace = UiKit.Fonts.Heavy,
						textSize = 10,
						alignX = Enum.TextXAlignment.Left,
						textStroke = true,
						textStrokeThickness = 1.6,
						truncate = true,
						parent = tile,
					})
					topOddsLbl.ZIndex = 6

					local _, unlockedCount = getUnlockedMutationsMap(findDef.id)
					local isMaxMuts = (unlockedCount >= totalMutTypes)
					local mutBadgeText = string.format("%d/%d", unlockedCount, totalMutTypes)
					local mutBadge = makeSolidPill(
						tile,
						mutBadgeText,
						if isMaxMuts then Color3.fromRGB(214, 146, 12) else Color3.fromRGB(28, 34, 48),
						9,
						16
					)
					mutBadge.Position = UDim2.new(1, -4, 0, 4)
					mutBadge.AnchorPoint = Vector2.new(1, 0)
					mutBadge.ZIndex = 6

					local vp = Instance.new("ViewportFrame")
					vp.Name = "Preview3D"
					vp.Size = UDim2.new(1, -12, 1, -44)
					vp.Position = UDim2.new(0.5, 0, 0, 21)
					vp.AnchorPoint = Vector2.new(0.5, 0)
					vp.BackgroundTransparency = 1
					vp.BorderSizePixel = 0
					vp.ZIndex = 4
					vp.Parent = tile

					table.insert(lazyEntries, {
						rowIdx = math.floor((idx - 1) / 4),
						vp = vp,
						findId = findDef.id,
						loaded = false,
					})

					local nameLbl = UiKit.makeLabel({
						size = UDim2.new(1, -8, 0, 20),
						position = UDim2.new(0.5, 0, 1, -3),
						anchorPoint = Vector2.new(0.5, 1),
						text = findDef.name,
						color = UiKit.Colors.TextOnColor,
						fontFace = UiKit.Fonts.Heavy,
						textSize = 11,
						textStroke = true,
						textStrokeThickness = 1.8,
						truncate = true,
						parent = tile,
					})
					nameLbl.ZIndex = 6
				else
					local topOddsLbl = UiKit.makeLabel({
						name = "TopOdds",
						size = UDim2.new(1, -10, 0, 16),
						position = UDim2.fromOffset(5, 4),
						text = oneInStr,
						color = Color3.fromRGB(162, 170, 188),
						fontFace = UiKit.Fonts.Heavy,
						textSize = 10,
						alignX = Enum.TextXAlignment.Left,
						textStroke = true,
						textStrokeThickness = 1.4,
						truncate = true,
						parent = tile,
					})
					topOddsLbl.ZIndex = 5

					local qBox = UiKit.makeFrame({
						size = UDim2.fromOffset(52, 52),
						position = UDim2.new(0.5, 0, 0.48, 0),
						anchorPoint = Vector2.new(0.5, 0.5),
						color = if isSecretTier then Color3.fromRGB(10, 16, 24) else Color3.fromRGB(22, 25, 34),
						radius = 6,
						strokeColor = rarityDef.color,
						strokeThickness = 2.0,
						gloss = false,
						parent = tile,
					})
					UiKit.makeLabel({
						size = UDim2.fromScale(1, 1),
						text = "?",
						color = rarityDef.color,
						fontFace = UiKit.Fonts.Heavy,
						textSize = 26,
						textStroke = true,
						textStrokeThickness = 2,
						parent = qBox,
					})

					UiKit.makeLabel({
						size = UDim2.new(1, -8, 0, 20),
						position = UDim2.new(0.5, 0, 1, -3),
						anchorPoint = Vector2.new(0.5, 1),
						text = "???",
						color = if isSecretTier then Color3.fromRGB(145, 224, 220) else Color3.fromRGB(142, 148, 164),
						fontFace = UiKit.Fonts.Heavy,
						textSize = 13,
						textStroke = true,
						textStrokeThickness = 1.6,
						truncate = true,
						parent = tile,
					})
				end

				tile.Activated:Connect(function()
					selectedIndexFindId = findDef.id
					local unlockedMap = getUnlockedMutationsMap(findDef.id)
					if not unlockedMap[selectedIndexMut] then
						selectedIndexMut = "Normal"
					end
					updateTileSelectionVisuals()
					renderInspector()
				end)
			end

			local function loadVisibleViewports()
				if myToken ~= indexRenderToken or not gridScroll.Parent then
					return
				end
				local viewH = if gridScroll.AbsoluteSize.Y > 1 then gridScroll.AbsoluteSize.Y else 340
				local topY = gridScroll.CanvasPosition.Y - 140
				local bottomY = gridScroll.CanvasPosition.Y + viewH + 180
				for _, entry in ipairs(lazyEntries) do
					if not entry.loaded then
						local tileTop = 2 + entry.rowIdx * 132
						local tileBottom = tileTop + 126
						if tileBottom >= topY and tileTop <= bottomY then
							entry.loaded = true
							pcall(function()
								ModelFactory.frameModelInViewport(entry.vp, entry.findId, "Normal", math.rad(25))
							end)
						end
					end
				end
			end

			gridScroll.CanvasPosition = Vector2.new(0, indexCanvasY)
			indexScrollConn = gridScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				indexCanvasY = gridScroll.CanvasPosition.Y
				loadVisibleViewports()
			end)
			loadVisibleViewports()
			task.defer(loadVisibleViewports)

			renderInspector()
		end

		for tabKey, btn in pairs(rarityTabButtons) do
			btn.Activated:Connect(function()
				if selectedIndexRarity ~= tabKey then
					selectedIndexRarity = tabKey
					indexCanvasY = 0
					rebuildGrid()
				end
			end)
		end

		for _, spec in ipairs(statusSpecs) do
			local b = statusBtns[spec.id]
			if b then
				b.Activated:Connect(function()
					if indexStatusFilter ~= spec.id then
						indexStatusFilter = spec.id
						indexCanvasY = 0
						rebuildGrid()
					end
				end)
			end
		end

		searchInput:GetPropertyChangedSignal("Text"):Connect(function()
			indexSearchText = searchInput.Text
			clearSearchBtn.Visible = (indexSearchText ~= "")
			indexCanvasY = 0
			rebuildGrid()
		end)
		clearSearchBtn.Activated:Connect(function()
			searchInput.Text = ""
		end)

		rebuildGrid()
	end

	-- =========================================================================
	-- 5. REBIRTH
	-- =========================================================================
	local function renderRebirth(state: { [string]: any })
		local profile = state.profile
		local curMult = DrillMath.getRebirthMultiplier(profile.rebirths)
		local nextMult = DrillMath.getRebirthMultiplier(profile.rebirths + 1)
		local cost = DrillMath.getRebirthCost(profile.rebirths)
		local reqDepth = GameConfig.REBIRTH.minBestDepth
		setHeader("Rebirth", "Rebirth", string.format("Rebirths: %d (%.1fx)", profile.rebirths, curMult))

		local card = UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, 356),
			color = UiKit.Colors.CardBg,
			radius = 3,
			strokeThickness = 2.8,
			parent = body,
		})

		local multBanner = Instance.new("Frame")
		multBanner.Name = "MultBanner"
		multBanner.Size = UDim2.new(1, -24, 0, 44)
		multBanner.Position = UDim2.fromOffset(12, 12)
		multBanner.BackgroundTransparency = 1
		multBanner.BorderSizePixel = 0
		multBanner.Parent = card
		UiKit.makeLabel({
			size = UDim2.fromScale(1, 1),
			text = string.format("Rebirth #%d  (%.1fx → %.1fx Cash & Power)", profile.rebirths + 1, curMult, nextMult),
			color = Color3.fromRGB(218, 152, 255),
			textSize = 20,
			textStroke = true,
			textStrokeThickness = 2.6,
			parent = multBanner,
		})

		local resetBox = Instance.new("Frame")
		resetBox.Name = "ResetInfo"
		resetBox.Size = UDim2.new(0.5, -18, 0, 72)
		resetBox.Position = UDim2.fromOffset(12, 68)
		resetBox.BackgroundTransparency = 1
		resetBox.BorderSizePixel = 0
		resetBox.Parent = card
		UiKit.makeLabel({
			size = UDim2.new(1, -12, 1, -8),
			position = UDim2.fromOffset(6, 4),
			text = "RESETS:\nCash, Power, Quarry, Bits & Bag",
			color = Color3.fromRGB(255, 130, 130),
			fontFace = UiKit.Fonts.ExtraBold,
			textSize = 13,
			textStroke = true,
			textStrokeThickness = 2.0,
			parent = resetBox,
		})

		local keepBox = Instance.new("Frame")
		keepBox.Name = "KeepInfo"
		keepBox.Size = UDim2.new(0.5, -18, 0, 72)
		keepBox.Position = UDim2.new(0.5, 6, 0, 68)
		keepBox.BackgroundTransparency = 1
		keepBox.BorderSizePixel = 0
		keepBox.Parent = card
		UiKit.makeLabel({
			size = UDim2.new(1, -12, 1, -8),
			position = UDim2.fromOffset(6, 4),
			text = "KEEPS FOREVER:\nIndex, Pedestal Slots & Passes",
			color = Color3.fromRGB(122, 246, 130),
			fontFace = UiKit.Fonts.ExtraBold,
			textSize = 13,
			textStroke = true,
			textStrokeThickness = 2.0,
			parent = keepBox,
		})

		-- Requirement 1: Cash
		local hasCash = profile.cash >= cost
		local cashPct = math.clamp(profile.cash / math.max(1, cost), 0, 1)
		local req1 = UiKit.makeFrame({
			size = UDim2.new(1, -24, 0, 38),
			position = UDim2.fromOffset(12, 160),
			color = Color3.fromRGB(42, 42, 48),
			radius = 3,
			strokeThickness = 2.4,
			parent = card,
		})
		req1.ClipsDescendants = true
		if cashPct > 0 then
			local fill = UiKit.makeFrame({
				size = UDim2.fromScale(cashPct, 1),
				gradient = if hasCash then UiKit.Gradients.Green else UiKit.Gradients.Orange,
				stroke = false,
				parent = req1,
			})
			fill.ZIndex = 1
		end
		local req1Lbl = UiKit.makeLabel({
			size = UDim2.new(1, -20, 1, 0),
			position = UDim2.fromOffset(10, 0),
			text = string.format("Cash: $%s / $%s  (%s)", DrillMath.formatNumber(profile.cash), DrillMath.formatNumber(cost), if hasCash then "READY!" else "Need More"),
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 14,
			textStroke = true,
			textStrokeThickness = 2,
			parent = req1,
		})
		req1Lbl.ZIndex = 2

		-- Requirement 2: Best Depth
		local hasDepth = profile.bestDepth >= reqDepth
		local depthPct = math.clamp(profile.bestDepth / math.max(1, reqDepth), 0, 1)
		local req2 = UiKit.makeFrame({
			size = UDim2.new(1, -24, 0, 38),
			position = UDim2.fromOffset(12, 208),
			color = Color3.fromRGB(42, 42, 48),
			radius = 3,
			strokeThickness = 2.4,
			parent = card,
		})
		req2.ClipsDescendants = true
		if depthPct > 0 then
			local fill2 = UiKit.makeFrame({
				size = UDim2.fromScale(depthPct, 1),
				gradient = if hasDepth then UiKit.Gradients.Green else UiKit.Gradients.Cyan,
				stroke = false,
				parent = req2,
			})
			fill2.ZIndex = 1
		end
		local req2Lbl = UiKit.makeLabel({
			size = UDim2.new(1, -20, 1, 0),
			position = UDim2.fromOffset(10, 0),
			text = string.format("Best Depth: %dm / %dm  (%s)", profile.bestDepth, reqDepth, if hasDepth then "READY!" else "Drill Deeper"),
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 14,
			textStroke = true,
			textStrokeThickness = 2,
			parent = req2,
		})
		req2Lbl.ZIndex = 2

		local canRebirth = hasCash and hasDepth
		local rebBtn = UiKit.makeButton({
			size = UDim2.fromOffset(260, 52),
			position = UDim2.new(0.5, 0, 1, -20),
			anchorPoint = Vector2.new(0.5, 1),
			text = "REBIRTH NOW",
			gradient = if canRebirth then UiKit.Gradients.Cyan else UiKit.Gradients.Grey,
			textSize = 20,
			radius = 3,
			strokeThickness = 3,
			parent = card,
		})
		rebBtn.Activated:Connect(function()
			if canRebirth then
				actions.meta({ action = "Rebirth" })
			end
		end)
	end

	-- =========================================================================
	-- 6. SHOP / STORE (Unified top tabs: Shop | VIP | Codes)
	-- =========================================================================
	local function makeShopBanner(props: {
		title: string,
		description: string,
		priceText: string,
		bannerGradient: UiKit.GradientPreset,
		btnGradient: UiKit.GradientPreset,
		iconBuilder: (holder: Frame) -> (),
		onClick: () -> (),
		order: number,
	})
		local banner = UiKit.makeFrame({
			name = "ShopBanner_" .. props.order,
			size = UDim2.new(1, 0, 0, 128),
			gradient = props.bannerGradient,
			radius = 3,
			strokeThickness = 2.8,
			parent = body,
		})
		banner.LayoutOrder = props.order

		UiKit.makeLabel({
			name = "BannerTitle",
			size = UDim2.new(1, -124, 0, 32),
			position = UDim2.fromOffset(14, 10),
			text = string.upper(props.title),
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 21,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 2.6,
			truncate = true,
			parent = banner,
		})

		UiKit.makeLabel({
			name = "BannerDesc",
			size = UDim2.new(1, -128, 0, 26),
			position = UDim2.fromOffset(14, 42),
			text = props.description,
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.ExtraBold,
			textSize = 11,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 1.5,
			truncate = true,
			parent = banner,
		})

		local buyBtn = UiKit.makeButton({
			name = "PriceBtn",
			size = UDim2.fromOffset(176, 42),
			position = UDim2.new(0, 14, 1, -12),
			anchorPoint = Vector2.new(0, 1),
			text = props.priceText,
			gradient = props.btnGradient,
			textSize = 18,
			radius = 3,
			strokeThickness = 2.6,
			parent = banner,
		})
		buyBtn.Activated:Connect(props.onClick)

		local previewBox = UiKit.makeFrame({
			name = "PreviewBox",
			size = UDim2.fromOffset(88, 88),
			position = UDim2.new(1, -14, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			color = Color3.new(1, 1, 1),
			radius = 3,
			strokeThickness = 2.8,
			parent = banner,
		})
		local iconScaleHolder = Instance.new("Frame")
		iconScaleHolder.Size = UDim2.fromOffset(48, 48)
		iconScaleHolder.Position = UDim2.fromScale(0.5, 0.5)
		iconScaleHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		iconScaleHolder.BackgroundTransparency = 1
		iconScaleHolder.ZIndex = previewBox.ZIndex + 1
		iconScaleHolder.Parent = previewBox
		local sc = Instance.new("UIScale")
		sc.Scale = 1.38
		sc.Parent = iconScaleHolder
		props.iconBuilder(iconScaleHolder)
	end

	local function renderCodesContent(state: { [string]: any }, startOrder: number)
		local profile = state.profile
		local uniqueCount = state.uniqueIndexCount or 0
		local ord = startOrder

		-- Promo Code Box
		local codeCard = UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, 88),
			color = UiKit.Colors.CardBg,
			radius = 3,
			strokeColor = UiKit.Colors.Gold,
			strokeThickness = 2.6,
			parent = body,
		})
		codeCard.LayoutOrder = ord
		ord += 1
		UiKit.makeLabel({
			size = UDim2.new(1, -20, 0, 22),
			position = UDim2.fromOffset(10, 8),
			text = "REDEEM CODE  (DRILL2026, BARNEY, TITAN, DEEPDROP)",
			color = UiKit.Colors.Gold,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 11,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 1.8,
			truncate = true,
			parent = codeCard,
		})

		local codeBox = Instance.new("TextBox")
		codeBox.Name = "PromoCodeInput"
		codeBox.Size = UDim2.new(1, -138, 0, 38)
		codeBox.Position = UDim2.fromOffset(10, 38)
		codeBox.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
		codeBox.TextColor3 = UiKit.Colors.TextOnColor
		codeBox.PlaceholderText = "Type code here..."
		codeBox.PlaceholderColor3 = UiKit.Colors.TextMuted
		codeBox.Text = ""
		codeBox.FontFace = UiKit.Fonts.Heavy
		codeBox.TextSize = 15
		codeBox.ClearTextOnFocus = false
		codeBox.Parent = codeCard
		UiKit.addCorner(codeBox, 4)
		UiKit.addStroke(codeBox, 2.2, UiKit.Colors.Stroke)

		local redeemBtn = UiKit.makeButton({
			size = UDim2.fromOffset(112, 38),
			position = UDim2.new(1, -10, 0, 38),
			anchorPoint = Vector2.new(1, 0),
			text = "REDEEM",
			gradient = UiKit.Gradients.Green,
			textSize = 15,
			radius = 3,
			strokeThickness = 2.4,
			parent = codeCard,
		})
		redeemBtn.Activated:Connect(function()
			actions.meta({ action = "RedeemCode", code = codeBox.Text })
		end)

		local depthHdr = makeSectionHeader(body, "Depth Milestones (Auto-Claimed on Plunge)", UiKit.Colors.Luck)
		depthHdr.LayoutOrder = ord
		ord += 1
		local claimedDepth = profile.claimedDepthMilestones or {}
		for _, m in ipairs(GameConfig.DEPTH_MILESTONES) do
			local done = claimedDepth[m.id] == true
			local bitDef = if m.rewardBitId then GameConfig.BitsById[m.rewardBitId] else nil
			local rewStr = string.format(
				"+$%s%s +%d%% Luck",
				DrillMath.formatNumber(m.rewardCash),
				if bitDef then string.format(" + %dx %s", m.rewardBitQty or 1, bitDef.name) else "",
				math.floor(m.luckBonus * 100 + 0.5)
			)
			local row = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 60),
				color = if done then Color3.fromRGB(48, 80, 54) else UiKit.Colors.CardBg,
				radius = 3,
				strokeColor = if done then UiKit.Colors.Cash else UiKit.Colors.Stroke,
				strokeThickness = 2.4,
				parent = body,
			})
			row.LayoutOrder = ord
			ord += 1
			UiKit.makeLabel({
				size = UDim2.new(1, -120, 0, 22),
				position = UDim2.fromOffset(10, 8),
				text = string.format("%s (%s)", m.label, DrillMath.formatMeters(m.depth)),
				color = UiKit.Colors.TextOnColor,
				textSize = 14,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2,
				truncate = true,
				parent = row,
			})
			UiKit.makeLabel({
				size = UDim2.new(1, -120, 0, 20),
				position = UDim2.fromOffset(10, 32),
				text = rewStr,
				color = UiKit.Colors.Luck,
				fontFace = UiKit.Fonts.ExtraBold,
				textSize = 11,
				alignX = Enum.TextXAlignment.Left,
				truncate = true,
				parent = row,
			})
			UiKit.makePill({
				height = 28,
				position = UDim2.new(1, -10, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = if done then "CLAIMED" else string.format("%dm/%dm", math.min(m.depth, profile.bestDepth or 0), m.depth),
				color = if done then UiKit.Colors.Cash else Color3.fromRGB(58, 60, 68),
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 2,
				textSize = 11,
				paddingX = 8,
				radius = 3,
				parent = row,
			})
		end

		local idxHdr = makeSectionHeader(body, "Index Discovery Perks (Every 10 Unique Finds)", UiKit.Colors.Luck)
		idxHdr.LayoutOrder = ord
		ord += 1
		local claimedIdx = profile.claimedIndexRewards or {}
		for _, tierRew in ipairs(GameConfig.INDEX_TIER_REWARDS) do
			local done = claimedIdx[tierRew.id] == true
			local bitDef = GameConfig.BitsById[tierRew.rewardBitId]
			local row = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 56),
				color = if done then Color3.fromRGB(48, 80, 54) else UiKit.Colors.CardBg,
				radius = 3,
				strokeColor = if done then UiKit.Colors.Cash else UiKit.Colors.Stroke,
				strokeThickness = 2.4,
				parent = body,
			})
			row.LayoutOrder = ord
			ord += 1
			UiKit.makeLabel({
				size = UDim2.new(1, -110, 0, 22),
				position = UDim2.fromOffset(10, 8),
				text = tierRew.label,
				color = UiKit.Colors.TextOnColor,
				textSize = 14,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2,
				truncate = true,
				parent = row,
			})
			UiKit.makeLabel({
				size = UDim2.new(1, -110, 0, 20),
				position = UDim2.fromOffset(10, 30),
				text = string.format("+$%s + %dx %s", DrillMath.formatNumber(tierRew.rewardCash), tierRew.rewardBitQty, if bitDef then bitDef.name else tierRew.rewardBitId),
				color = UiKit.Colors.Gold,
				fontFace = UiKit.Fonts.ExtraBold,
				textSize = 11,
				alignX = Enum.TextXAlignment.Left,
				truncate = true,
				parent = row,
			})
			UiKit.makePill({
				height = 26,
				position = UDim2.new(1, -10, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = if done then "CLAIMED" else string.format("%d/%d", math.min(tierRew.count, uniqueCount), tierRew.count),
				color = if done then UiKit.Colors.Cash else Color3.fromRGB(58, 60, 68),
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 2,
				textSize = 11,
				paddingX = 8,
				radius = 3,
				parent = row,
			})
		end
	end

	local function formatAdminDuration(secs: number): string
		local s = math.clamp(math.floor(secs + 0.5), 15, 7200)
		local m = math.floor(s / 60)
		local rem = s % 60
		if m > 0 and rem > 0 then
			return string.format("%dm %ds", m, rem)
		elseif m > 0 then
			return string.format("%dm", m)
		end
		return string.format("%ds", rem)
	end

	local function renderAdmin(state: { [string]: any })
		if adminScrollConn then
			adminScrollConn:Disconnect()
			adminScrollConn = nil
		end
		if state.isAdmin ~= true and state.canStartSeason ~= true then
			close()
			return
		end
		if activeAdminSubTab == "BitShop" and state.isAdmin ~= true then
			activeAdminSubTab = "Season"
		elseif activeAdminSubTab == "Season" and state.canStartSeason ~= true then
			activeAdminSubTab = "BitShop"
		end

		local subTitle = if activeAdminSubTab == "BitShop"
			then "Bit Shop"
			elseif activeAdminSubTab == "Season" then "Season"
			else "Dev Chat"
		setHeader("Admin", "Admin Tools", subTitle)
		local ord = 1

		-- 1. Sub-tab bar: [ Bit Shop ] [ Season ] [ Dev Chat ]
		local tabBar = Instance.new("Frame")
		tabBar.Name = "AdminTopTabs"
		tabBar.Size = UDim2.new(1, 0, 0, 40)
		tabBar.BackgroundTransparency = 1
		tabBar.LayoutOrder = ord
		tabBar.Parent = body
		ord += 1

		local adminTabs = {
			{ id = "BitShop", label = "Bit Shop", activeGrad = UiKit.Gradients.Green, enabled = state.isAdmin == true },
			{ id = "Season", label = "Season", activeGrad = UiKit.Gradients.Gold, enabled = state.canStartSeason == true },
			{ id = "DevChat", label = "Dev Chat", activeGrad = UiKit.Gradients.Danger, enabled = true },
		}
		local visibleTabs = {}
		for _, t in ipairs(adminTabs) do
			if t.enabled then
				table.insert(visibleTabs, t)
			end
		end
		local tabCount = math.max(1, #visibleTabs)
		for idx, tSpec in ipairs(visibleTabs) do
			local isSelected = (activeAdminSubTab == tSpec.id)
			local tBtn = UiKit.makeButton({
				name = "AdminTab_" .. tSpec.id,
				size = UDim2.new(1 / tabCount, if tabCount > 1 then -6 else 0, 1, 0),
				position = UDim2.new((idx - 1) / tabCount, if idx == 1 then 0 elseif idx == tabCount then 6 else 3, 0, 0),
				text = tSpec.label,
				gradient = if isSelected then tSpec.activeGrad else UiKit.Gradients.Dark,
				textSize = 15,
				radius = 3,
				strokeThickness = if isSelected then 3.0 else 2.2,
				parent = tabBar,
			})
			tBtn.Activated:Connect(function()
				if activeAdminSubTab ~= tSpec.id then
					activeAdminSubTab = tSpec.id
					adminCanvasY = 0
					body.CanvasPosition = Vector2.zero
					if lastState then
						refresh(lastState)
					end
				end
			end)
		end

		-- 2. Active Sub-Tab Body
		if activeAdminSubTab == "BitShop" and state.isAdmin == true then
			local shop = state.shop or { stock = {}, secondsLeft = 0 }
			local stockMap = shop.stock or {}
			local inStockCount = 0
			local totalStockable = 0
			for _, b in ipairs(GameConfig.DRILL_BITS) do
				if not b.infinite then
					totalStockable += 1
					if (stockMap[b.id] or 0) > 0 then
						inStockCount += 1
					end
				end
			end

			local topBar = UiKit.makeFrame({
				name = "AdminShopTopBar",
				size = UDim2.new(1, 0, 0, 52),
				color = UiKit.Colors.CardBg,
				radius = 4,
				strokeColor = UiKit.Colors.Cash,
				strokeThickness = 2.4,
				parent = body,
			})
			topBar.LayoutOrder = ord
			ord += 1

			UiKit.makeLabel({
				size = UDim2.new(1, -172, 1, 0),
				position = UDim2.fromOffset(12, 0),
				text = string.format("%d/%d In Stock  •  Global Bit Shop", inStockCount, totalStockable),
				color = UiKit.Colors.TextOnColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 14,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.0,
				parent = topBar,
			})

			local restock = UiKit.makeButton({
				name = "AdminRestockBtn",
				size = UDim2.fromOffset(152, 36),
				position = UDim2.new(1, -10, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = "Restock All",
				gradient = UiKit.Gradients.Green,
				textSize = 14,
				radius = 4,
				strokeThickness = 2.4,
				parent = topBar,
			})
			restock.Activated:Connect(function()
				actions.meta({ action = "AdminRestock" })
			end)

			local listHdr = makeSectionHeader(body, "All Drill Bits — Manually Add Stock", UiKit.Colors.Cash)
			listHdr.LayoutOrder = ord
			ord += 1

			for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
				local qty = if bitDef.infinite then 999 else (stockMap[bitDef.id] or 0)
				local accentCol = bitDef.color or UiKit.Colors.Accent
				local tierLabel = if bitDef.isSpecial == true
					then "SPECIAL"
					else ("Tier " .. tostring(bitDef.order or 1))

				local row = UiKit.makeFrame({
					name = "AdminBitRow_" .. bitDef.id,
					size = UDim2.new(1, 0, 0, 56),
					color = UiKit.Colors.CardBg,
					radius = 4,
					strokeColor = accentCol,
					strokeThickness = 2.4,
					parent = body,
				})
				row.LayoutOrder = ord
				ord += 1

				local badge = UiKit.makeFrame({
					name = "TierPill",
					size = UDim2.fromOffset(74, 34),
					position = UDim2.fromOffset(10, 11),
					color = accentCol,
					radius = 4,
					strokeColor = UiKit.Colors.Stroke,
					strokeThickness = 2.0,
					parent = row,
				})
				UiKit.makeLabel({
					size = UDim2.fromScale(1, 1),
					text = tierLabel,
					color = UiKit.Colors.TextOnColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 12,
					textStroke = true,
					textStrokeThickness = 2.2,
					parent = badge,
				})

				UiKit.makeLabel({
					size = UDim2.new(1, -278, 0, 22),
					position = UDim2.fromOffset(94, 7),
					text = bitDef.name,
					color = UiKit.Colors.TextOnColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 15,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 2.2,
					truncate = true,
					parent = row,
				})

				local stockText = if bitDef.infinite
					then "Stock: Unlimited"
					elseif qty > 0 then string.format("Stock: %d  •  $%s", qty, DrillMath.formatNumber(bitDef.cost))
					else string.format("Sold Out (0)  •  $%s", DrillMath.formatNumber(bitDef.cost))
				local stockColor = if bitDef.infinite
					then UiKit.Colors.TextMuted
					elseif qty > 0 then UiKit.Colors.Cash
					else UiKit.Colors.Coral

				UiKit.makeLabel({
					size = UDim2.new(1, -278, 0, 20),
					position = UDim2.fromOffset(94, 30),
					text = stockText,
					color = stockColor,
					fontFace = UiKit.Fonts.ExtraBold,
					textSize = 12,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.8,
					truncate = true,
					parent = row,
				})

				if bitDef.infinite then
					UiKit.makeLabel({
						size = UDim2.fromOffset(120, 34),
						position = UDim2.new(1, -12, 0.5, 0),
						anchorPoint = Vector2.new(1, 0.5),
						text = "Starter (Inf)",
						color = UiKit.Colors.TextMuted,
						fontFace = UiKit.Fonts.Heavy,
						textSize = 13,
						alignX = Enum.TextXAlignment.Right,
						textStroke = true,
						textStrokeThickness = 1.8,
						parent = row,
					})
				else
					local btnStrip = Instance.new("Frame")
					btnStrip.Name = "AddStockBtns"
					btnStrip.Size = UDim2.fromOffset(172, 36)
					btnStrip.Position = UDim2.new(1, -10, 0.5, 0)
					btnStrip.AnchorPoint = Vector2.new(1, 0.5)
					btnStrip.BackgroundTransparency = 1
					btnStrip.Parent = row

					local stripLayout = Instance.new("UIListLayout")
					stripLayout.FillDirection = Enum.FillDirection.Horizontal
					stripLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
					stripLayout.VerticalAlignment = Enum.VerticalAlignment.Center
					stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
					stripLayout.Padding = UDim.new(0, 6)
					stripLayout.Parent = btnStrip

					local addOptions = {
						{ amt = 1, label = "+1", grad = UiKit.Gradients.Green },
						{ amt = 5, label = "+5", grad = UiKit.Gradients.Cyan },
						{ amt = 10, label = "+10", grad = UiKit.Gradients.Gold },
					}
					for optIdx, opt in ipairs(addOptions) do
						local addBtn = UiKit.makeButton({
							name = string.format("AdminAddStock_%s_%d", bitDef.id, opt.amt),
							size = UDim2.fromOffset(52, 34),
							text = opt.label,
							gradient = opt.grad,
							textSize = 14,
							radius = 4,
							strokeThickness = 2.2,
							parent = btnStrip,
						})
						addBtn.LayoutOrder = optIdx
						addBtn.Activated:Connect(function()
							actions.meta({ action = "AdminAddBitStock", bitId = bitDef.id, amount = opt.amt })
						end)
					end
				end
			end

			body.CanvasPosition = Vector2.new(0, adminCanvasY)
			adminScrollConn = body:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				if activeTab == "Admin" and activeAdminSubTab == "BitShop" then
					adminCanvasY = body.CanvasPosition.Y
				end
			end)
		elseif activeAdminSubTab == "Season" and state.canStartSeason == true then
			-- Duration Card
			local durCard = UiKit.makeFrame({
				name = "AdminSeasonDurationCard",
				size = UDim2.new(1, 0, 0, 108),
				color = UiKit.Colors.CardBg,
				radius = 4,
				strokeColor = UiKit.Colors.Gold,
				strokeThickness = 2.4,
				parent = body,
			})
			durCard.LayoutOrder = ord
			ord += 1

			local durTitle = UiKit.makeLabel({
				size = UDim2.new(1, -20, 0, 22),
				position = UDim2.fromOffset(10, 7),
				text = "Season Duration: " .. formatAdminDuration(adminSeasonDurationSec),
				color = UiKit.Colors.Gold,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 14,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.0,
				parent = durCard,
			})

			-- Custom seconds input
			UiKit.makeLabel({
				size = UDim2.fromOffset(120, 30),
				position = UDim2.fromOffset(10, 32),
				text = "Custom Seconds:",
				color = UiKit.Colors.TextOnColor,
				fontFace = UiKit.Fonts.ExtraBold,
				textSize = 13,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 1.8,
				parent = durCard,
			})

			local secBg = UiKit.makeFrame({
				name = "DurationInputBg",
				size = UDim2.fromOffset(110, 30),
				position = UDim2.fromOffset(132, 32),
				color = UiKit.Colors.PanelBgAlt,
				radius = 4,
				strokeColor = UiKit.Colors.Stroke,
				strokeThickness = 2.0,
				parent = durCard,
			})
			local secBox = Instance.new("TextBox")
			secBox.Name = "AdminSeasonDurationInput"
			secBox.Size = UDim2.new(1, -12, 1, 0)
			secBox.Position = UDim2.fromOffset(6, 0)
			secBox.BackgroundTransparency = 1
			secBox.Text = tostring(adminSeasonDurationSec)
			secBox.PlaceholderText = "15 - 7200"
			secBox.PlaceholderColor3 = UiKit.Colors.TextMuted
			secBox.TextColor3 = UiKit.Colors.TextOnColor
			secBox.FontFace = UiKit.Fonts.Heavy
			secBox.TextSize = 14
			secBox.ClearTextOnFocus = false
			secBox.Parent = secBg

			UiKit.makeLabel({
				size = UDim2.new(1, -256, 0, 30),
				position = UDim2.fromOffset(250, 32),
				text = "(15s – 7200s / 2h)",
				color = UiKit.Colors.TextMuted,
				fontFace = UiKit.Fonts.ExtraBold,
				textSize = 12,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 1.6,
				parent = durCard,
			})

			-- Preset duration chips
			local presetRow = Instance.new("Frame")
			presetRow.Name = "DurationPresets"
			presetRow.Size = UDim2.new(1, -20, 0, 30)
			presetRow.Position = UDim2.fromOffset(10, 70)
			presetRow.BackgroundTransparency = 1
			presetRow.Parent = durCard

			local presets = {
				{ label = "1m", secs = 60 },
				{ label = "2m", secs = 120 },
				{ label = "5m", secs = 300 },
				{ label = "10m", secs = 600 },
				{ label = "30m", secs = 1800 },
			}
			local presetBtns: { { secs: number, btn: TextButton } } = {}
			local function syncDurationUi()
				durTitle.Text = "Season Duration: " .. formatAdminDuration(adminSeasonDurationSec)
				for _, entry in ipairs(presetBtns) do
					local isMatch = (entry.secs == adminSeasonDurationSec)
					local preset = if isMatch then UiKit.Gradients.Gold else UiKit.Gradients.Dark
					for _, ch in ipairs(entry.btn:GetChildren()) do
						if ch:IsA("UIGradient") then
							ch:Destroy()
						end
					end
					UiKit.applyPreset(entry.btn, preset)
					local lip = entry.btn:FindFirstChild("BottomLip")
					if lip and lip:IsA("Frame") then
						lip.BackgroundColor3 = preset.lip
					end
				end
			end

			secBox:GetPropertyChangedSignal("Text"):Connect(function()
				local parsed = tonumber(secBox.Text)
				if parsed and parsed >= 15 then
					adminSeasonDurationSec = math.clamp(math.floor(parsed + 0.5), 15, 7200)
					syncDurationUi()
				end
			end)
			secBox.FocusLost:Connect(function()
				local parsed = tonumber(secBox.Text) or adminSeasonDurationSec
				adminSeasonDurationSec = math.clamp(math.floor(parsed + 0.5), 15, 7200)
				secBox.Text = tostring(adminSeasonDurationSec)
				syncDurationUi()
			end)

			for idx, p in ipairs(presets) do
				local isMatch = (p.secs == adminSeasonDurationSec)
				local pBtn = UiKit.makeButton({
					name = "DurationPreset_" .. p.label,
					size = UDim2.new(1 / #presets, -5, 1, 0),
					position = UDim2.new((idx - 1) / #presets, if idx > 1 then 4 else 0, 0, 0),
					text = p.label,
					gradient = if isMatch then UiKit.Gradients.Gold else UiKit.Gradients.Dark,
					textSize = 13,
					radius = 4,
					strokeThickness = 2.0,
					parent = presetRow,
				})
				table.insert(presetBtns, { secs = p.secs, btn = pBtn })
				pBtn.Activated:Connect(function()
					adminSeasonDurationSec = p.secs
					secBox.Text = tostring(p.secs)
					syncDurationUi()
				end)
			end

			local seasonHeader = makeSectionHeader(body, "Start a Season Event", UiKit.Colors.Gold)
			seasonHeader.LayoutOrder = ord
			ord += 1

			local seasonButtons = Instance.new("Frame")
			seasonButtons.Name = "AdminSeasonButtons"
			seasonButtons.BackgroundTransparency = 1
			seasonButtons.Size = UDim2.new(1, 0, 0, 124)
			seasonButtons.LayoutOrder = ord
			seasonButtons.Parent = body
			ord += 1

			local grid = Instance.new("UIGridLayout")
			grid.CellSize = UDim2.new(0.5, -5, 0, 56)
			grid.CellPadding = UDim2.fromOffset(10, 10)
			grid.FillDirectionMaxCells = 2
			grid.SortOrder = Enum.SortOrder.LayoutOrder
			grid.Parent = seasonButtons

			local gradients = {
				GoldenHour = UiKit.Gradients.Gold,
				Summer = UiKit.Gradients.Green,
				Winter = UiKit.Gradients.Cyan,
				BloodMoon = UiKit.Gradients.Purple,
			}
			for index, id in ipairs(SeasonConfig.Order) do
				local event = SeasonConfig.Events[id]
				local button = UiKit.makeButton({
					name = "StartSeason_" .. id,
					size = UDim2.fromScale(1, 1),
					text = string.format("%s\n(%s)", event.Name, event.Bonus),
					gradient = gradients[id] or UiKit.Gradients.Gold,
					textSize = 13,
					radius = 4,
					strokeThickness = 2.4,
					parent = seasonButtons,
				})
				button.LayoutOrder = index
				button.Activated:Connect(function()
					actions.meta({
						action = "AdminStartSeason",
						seasonId = id,
						durationSec = adminSeasonDurationSec,
					})
				end)
			end

			local stopBtn = UiKit.makeButton({
				name = "AdminStopSeasonBtn",
				size = UDim2.new(1, 0, 0, 40),
				text = "End Active Season Early",
				gradient = UiKit.Gradients.Danger,
				textSize = 14,
				radius = 4,
				strokeThickness = 2.4,
				parent = body,
			})
			stopBtn.LayoutOrder = ord
			ord += 1
			stopBtn.Activated:Connect(function()
				actions.meta({ action = "AdminStopSeason" })
			end)
		elseif activeAdminSubTab == "DevChat" then
			local lp = game:GetService("Players").LocalPlayer
			local devName = if lp then lp.DisplayName else "Dev"

			local chatHdr = makeSectionHeader(body, "Developer Global Chat (Broadcasts to ALL Players)", Color3.new(1, 1, 1))
			chatHdr.LayoutOrder = ord
			ord += 1

			local chatCard = UiKit.makeFrame({
				name = "AdminBroadcastCard",
				size = UDim2.new(1, 0, 0, 114),
				color = UiKit.Colors.CardBg,
				radius = 4,
				strokeColor = UiKit.Colors.Stroke,
				strokeThickness = 2.4,
				parent = body,
			})
			chatCard.LayoutOrder = ord
			ord += 1

			local previewLbl = UiKit.makeLabel({
				name = "BroadcastPreview",
				size = UDim2.new(1, -20, 0, 26),
				position = UDim2.fromOffset(10, 10),
				text = string.format("[Dev]%s: %s", devName, if adminBroadcastDraft ~= "" then adminBroadcastDraft else "Your message appears here..."),
				color = Color3.new(1, 1, 1),
				fontFace = UiKit.Fonts.Heavy,
				textSize = 15,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.6,
				truncate = true,
				parent = chatCard,
			})

			local chatInputBg = UiKit.makeFrame({
				name = "ChatInputBg",
				size = UDim2.new(1, -124, 0, 44),
				position = UDim2.fromOffset(10, 52),
				color = UiKit.Colors.PanelBgAlt,
				radius = 4,
				strokeColor = UiKit.Colors.Stroke,
				strokeThickness = 2.2,
				parent = chatCard,
			})
			local chatBox = Instance.new("TextBox")
			chatBox.Name = "AdminChatInput"
			chatBox.Size = UDim2.new(1, -16, 1, 0)
			chatBox.Position = UDim2.fromOffset(8, 0)
			chatBox.BackgroundTransparency = 1
			chatBox.Text = adminBroadcastDraft
			chatBox.PlaceholderText = "Type message for all players..."
			chatBox.PlaceholderColor3 = UiKit.Colors.TextMuted
			chatBox.TextColor3 = Color3.new(1, 1, 1)
			chatBox.FontFace = UiKit.Fonts.ExtraBold
			chatBox.TextSize = 15
			chatBox.TextXAlignment = Enum.TextXAlignment.Left
			chatBox.ClearTextOnFocus = false
			chatBox.Parent = chatInputBg

			chatBox:GetPropertyChangedSignal("Text"):Connect(function()
				if #chatBox.Text > 180 then
					chatBox.Text = string.sub(chatBox.Text, 1, 180)
				end
				adminBroadcastDraft = chatBox.Text
				previewLbl.Text = string.format("[Dev]%s: %s", devName, if adminBroadcastDraft ~= "" then adminBroadcastDraft else "Your message appears here...")
			end)

			local function sendBroadcastNow()
				local msg = string.gsub(chatBox.Text, "^%s*(.-)%s*$", "%1")
				if msg == "" then
					return
				end
				adminBroadcastDraft = ""
				chatBox.Text = ""
				table.insert(adminChatHistory, 1, msg)
				if #adminChatHistory > 8 then
					table.remove(adminChatHistory, #adminChatHistory)
				end
				actions.meta({ action = "AdminBroadcast", message = msg })
				if lastState then
					refresh(lastState)
				end
			end

			chatBox.FocusLost:Connect(function(enterPressed: boolean)
				if enterPressed then
					sendBroadcastNow()
				end
			end)

			local sendBtn = UiKit.makeButton({
				name = "AdminChatSendBtn",
				size = UDim2.fromOffset(98, 44),
				position = UDim2.new(1, -10, 0, 52),
				anchorPoint = Vector2.new(1, 0),
				text = "SEND",
				gradient = UiKit.Gradients.Danger,
				textSize = 16,
				radius = 4,
				strokeThickness = 2.4,
				parent = chatCard,
			})
			sendBtn.Activated:Connect(sendBroadcastNow)

			if #adminChatHistory > 0 then
				local histHdr = makeSectionHeader(body, "Recent Developer Broadcasts", UiKit.Colors.TextMuted)
				histHdr.LayoutOrder = ord
				ord += 1

				for hIdx, pastMsg in ipairs(adminChatHistory) do
					local hRow = UiKit.makeFrame({
						name = "AdminChatHistory_" .. tostring(hIdx),
						size = UDim2.new(1, 0, 0, 42),
						color = UiKit.Colors.CardBg,
						radius = 4,
						strokeColor = UiKit.Colors.Stroke,
						strokeThickness = 2.0,
						parent = body,
					})
					hRow.LayoutOrder = ord
					ord += 1

					UiKit.makeLabel({
						size = UDim2.new(1, -108, 1, 0),
						position = UDim2.fromOffset(10, 0),
						text = string.format("[Dev]%s: %s", devName, pastMsg),
						color = Color3.new(1, 1, 1),
						fontFace = UiKit.Fonts.ExtraBold,
						textSize = 13,
						alignX = Enum.TextXAlignment.Left,
						textStroke = true,
						textStrokeThickness = 2.0,
						truncate = true,
						parent = hRow,
					})

					local resendBtn = UiKit.makeButton({
						name = "ResendChat_" .. tostring(hIdx),
						size = UDim2.fromOffset(86, 30),
						position = UDim2.new(1, -8, 0.5, 0),
						anchorPoint = Vector2.new(1, 0.5),
						text = "Resend",
						gradient = UiKit.Gradients.Blue,
						textSize = 12,
						radius = 4,
						strokeThickness = 2.0,
						parent = hRow,
					})
					resendBtn.Activated:Connect(function()
						actions.meta({ action = "AdminBroadcast", message = pastMsg })
					end)
				end
			end
		end
	end

	local function renderStore(state: { [string]: any })
		local profile = state.profile
		local subTitle = if activeShopSubTab == "Codes"
			then string.format("Best %dm", profile.bestDepth or 0)
			elseif activeShopSubTab == "VIP" then "2x Luck Pass"
			else ""
		setHeader("Store", "Shop", subTitle)

		-- Top tab bar inside Shop: [ Shop ] [ VIP ] [ Codes ]
		local tabBar = Instance.new("Frame")
		tabBar.Name = "ShopTopTabs"
		tabBar.Size = UDim2.new(1, 0, 0, 42)
		tabBar.BackgroundTransparency = 1
		tabBar.LayoutOrder = 0
		tabBar.Parent = body

		local tabSpecs = {
			{ id = "Shop", label = "Shop", activeGrad = UiKit.Gradients.Magenta },
			{ id = "VIP", label = "VIP", activeGrad = UiKit.Gradients.Gold },
			{ id = "Codes", label = "Codes", activeGrad = UiKit.Gradients.Green },
		}
		for idx, tSpec in ipairs(tabSpecs) do
			local isSelected = (activeShopSubTab == tSpec.id)
			local tBtn = UiKit.makeButton({
				name = "ShopTab_" .. tSpec.id,
				size = UDim2.new(1 / 3, -6, 1, 0),
				position = UDim2.new((idx - 1) / 3, if idx == 1 then 0 elseif idx == 2 then 3 else 6, 0, 0),
				text = tSpec.label,
				gradient = if isSelected then tSpec.activeGrad else UiKit.Gradients.Dark,
				textSize = 16,
				radius = 3,
				strokeThickness = if isSelected then 3.0 else 2.2,
				parent = tabBar,
			})
			tBtn.Activated:Connect(function()
				if activeShopSubTab ~= tSpec.id then
					activeShopSubTab = tSpec.id
					body.CanvasPosition = Vector2.zero
					if lastState then
						refresh(lastState)
					end
				end
			end)
		end

		if activeShopSubTab == "Codes" then
			renderCodesContent(state, 1)
			return
		end

		if activeShopSubTab == "VIP" then
			local vipInfo = (GameConfig.MONETIZATION.GamePasses :: any).DoubleLuck
			if vipInfo then
				local owned = (profile.passes :: any).DoubleLuck == true
				local priceLabel = if vipInfo.id == 0
					then (if owned then "ACTIVE (DEV)" else (tostring(vipInfo.priceRobux) .. " R$"))
					elseif owned then "OWNED"
					else (tostring(vipInfo.priceRobux) .. " R$")
				makeShopBanner({
					title = "VIP • 2X LUCK",
					description = vipInfo.description,
					priceText = priceLabel,
					bannerGradient = UiKit.Gradients.Gold,
					btnGradient = if owned then UiKit.Gradients.Cyan else UiKit.Gradients.Green,
					iconBuilder = UiKit.Icons.buildVip,
					onClick = function()
						actions.meta({ action = "PromptPass", key = "DoubleLuck" })
					end,
					order = 1,
				})
			end
			local perkCard = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 128),
				color = UiKit.Colors.CardBg,
				radius = 3,
				strokeColor = UiKit.Colors.Gold,
				strokeThickness = 2.6,
				parent = body,
			})
			perkCard.LayoutOrder = 2
			UiKit.makeLabel({
				size = UDim2.new(1, -24, 0, 26),
				position = UDim2.fromOffset(12, 10),
				text = "VIP PASS PERKS",
				color = UiKit.Colors.Gold,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 16,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.2,
				parent = perkCard,
			})
			UiKit.makeLabel({
				size = UDim2.new(1, -24, 0, 80),
				position = UDim2.fromOffset(12, 38),
				text = "• Permanently 2x Luck on every single drill plunge\n• Stacks with Drill Bits, Strata, Events & Index Luck\n• Unlocked forever across all Rebirths",
				color = UiKit.Colors.TextOnColor,
				fontFace = UiKit.Fonts.ExtraBold,
				textSize = 13,
				alignX = Enum.TextXAlignment.Left,
				alignY = Enum.TextYAlignment.Top,
				textStroke = true,
				textStrokeThickness = 1.6,
				parent = perkCard,
			})
			return
		end

		local orderedPasses: { { key: string, titleOverride: string?, gradient: UiKit.GradientPreset, icon: (Frame) -> () } } = {
			{ key = "DoubleLuck", titleOverride = "VIP • 2X LUCK", gradient = UiKit.Gradients.Gold, icon = UiKit.Icons.buildVip },
			{ key = "DoublePower", titleOverride = "STARTER 2X POWER", gradient = UiKit.Gradients.Red, icon = UiKit.Icons.buildPowerBolt },
			{ key = "AutoDrill", titleOverride = "AUTO-DRILL RIG", gradient = UiKit.Gradients.Cyan, icon = UiKit.Icons.buildDrillBit },
		}

		local order = 1
		for _, item in ipairs(orderedPasses) do
			local info = (GameConfig.MONETIZATION.GamePasses :: any)[item.key]
			if info then
				local owned = (profile.passes :: any)[item.key] == true
				local priceLabel = if info.id == 0
					then (if owned then "ACTIVE (DEV)" else (tostring(info.priceRobux) .. " R$"))
					elseif owned then "OWNED"
					else (tostring(info.priceRobux) .. " R$")

				makeShopBanner({
					title = item.titleOverride or info.name,
					description = info.description,
					priceText = priceLabel,
					bannerGradient = item.gradient,
					btnGradient = if owned then UiKit.Gradients.Cyan else UiKit.Gradients.Green,
					iconBuilder = item.icon,
					onClick = function()
						actions.meta({ action = "PromptPass", key = item.key })
					end,
					order = order,
				})
				order += 1
			end
		end

		for key, info in pairs(GameConfig.MONETIZATION.DevProducts) do
			local priceLabel = tostring(info.priceRobux) .. " R$"
			makeShopBanner({
				title = info.name,
				description = info.description,
				priceText = priceLabel,
				bannerGradient = UiKit.Gradients.Purple,
				btnGradient = UiKit.Gradients.Green,
				iconBuilder = UiKit.Icons.buildRebirth,
				onClick = function()
					actions.meta({ action = "PromptProduct", key = key })
				end,
				order = order,
			})
			order += 1
		end
	end

	local function renderFusion(state: { [string]: any })
		local profile = state.profile
		if not profile then
			return
		end
		stopFusionConnections()
		local myToken = fusionRenderToken
		setHeader("Fusion", "Fusion Chamber", "$" .. DrillMath.formatNumber(profile.cash or 0))

		local placedSet: { [string]: boolean } = {}
		if type(profile.placed) == "table" then
			for _, uid in pairs(profile.placed) do
				if type(uid) == "string" then
					placedSet[uid] = true
				end
			end
		end

		local mutStageRank: { [string]: number } = {}
		for idx, stId in ipairs(GameConfig.FUSION.stages) do
			mutStageRank[stId] = idx
		end

		local SIZE_SHORT: { [string]: string } = {
			Tiny = "TINY",
			Normal = "NORM",
			Big = "BIG",
			Huge = "HUGE",
			Colossal = "COL",
		}

		local eligible: { { item: { [string]: any }, findDef: GameConfig.FindDef, mutDef: GameConfig.MutationDef, targetMutId: string, key: string, cps: number } } = {}
		local eligibleByUid: { [string]: any } = {}
		local groupCounts: { [string]: number } = {}

		for _, item in ipairs(profile.finds or {}) do
			if not placedSet[item.uid] then
				local srcMutId = item.mutationId or "Normal"
				local nextMutId = DrillMath.getNextFusionMutation(srcMutId)
				local findDef = GameConfig.FindsById[item.findId]
				if nextMutId and findDef then
					local mutDef = GameConfig.MUTATIONS[srcMutId] or GameConfig.MUTATIONS.Normal
					local key = item.findId .. "|" .. srcMutId
					groupCounts[key] = (groupCounts[key] or 0) + 1
					local cps = DrillMath.computeFindCashPerSec(item.findId, srcMutId, profile.rebirths or 0, item.sizeId)
					local entry = {
						item = item,
						findDef = findDef,
						mutDef = mutDef,
						targetMutId = nextMutId,
						key = key,
						cps = cps,
					}
					table.insert(eligible, entry)
					eligibleByUid[item.uid] = entry
				end
			end
		end

		local function syncSelectedAndLock(): ({ any }, string?)
			local selList: { any } = {}
			local activeKey: string? = nil
			for uid, isSel in pairs(selectedFusionUids) do
				if isSel and eligibleByUid[uid] then
					local entry = eligibleByUid[uid]
					if activeKey == nil then
						activeKey = entry.key
					end
					if entry.key == activeKey and #selList < GameConfig.FUSION.maxCopies then
						table.insert(selList, entry)
					else
						selectedFusionUids[uid] = nil
					end
				else
					selectedFusionUids[uid] = nil
				end
			end
			fusionLockedKey = activeKey
			table.sort(selList, function(a, b)
				return a.cps < b.cps
			end)
			return selList, activeKey
		end

		syncSelectedAndLock()

		-- Split container (Left: 3D Bag Grid, Right: 3D Before->After Stage & Controls)
		local split = Instance.new("Frame")
		split.Name = "FusionSplit"
		split.Size = UDim2.fromScale(1, 1)
		split.BackgroundTransparency = 1
		split.BorderSizePixel = 0
		split.Parent = body

		local leftPanel = UiKit.makeFrame({
			name = "LeftFusionPanel",
			size = UDim2.new(0.57, -4, 1, 0),
			color = UiKit.Colors.CardTint,
			radius = 4,
			strokeThickness = 2.5,
			parent = split,
		})
		leftPanel.ClipsDescendants = true

		local rightPanel = UiKit.makeFrame({
			name = "RightFusionPanel",
			size = UDim2.new(0.43, -4, 1, 0),
			position = UDim2.new(1, 0, 0, 0),
			anchorPoint = Vector2.new(1, 0),
			color = UiKit.Colors.CardTint,
			radius = 4,
			strokeThickness = 2.5,
			parent = split,
		})
		rightPanel.ClipsDescendants = true

		-- Persistent Left Toolbar (Search + Matching Only toggle)
		local subHeader = Instance.new("Frame")
		subHeader.Name = "FusionSubHeader"
		subHeader.Size = UDim2.new(1, -12, 0, 34)
		subHeader.Position = UDim2.fromOffset(6, 6)
		subHeader.BackgroundTransparency = 1
		subHeader.Parent = leftPanel

		local searchBoxFrame = UiKit.makeFrame({
			name = "SearchBoxFrame",
			size = UDim2.new(1, -118, 1, 0),
			color = Color3.fromRGB(34, 36, 42),
			radius = 3,
			strokeThickness = 2,
			parent = subHeader,
		})

		local searchInput = Instance.new("TextBox")
		searchInput.Name = "SearchInput"
		searchInput.Size = UDim2.new(1, -28, 1, 0)
		searchInput.Position = UDim2.fromOffset(8, 0)
		searchInput.BackgroundTransparency = 1
		searchInput.Text = fusionSearchText
		searchInput.PlaceholderText = "Search fusable items..."
		searchInput.PlaceholderColor3 = Color3.fromRGB(146, 150, 162)
		searchInput.TextColor3 = UiKit.Colors.TextOnColor
		searchInput.FontFace = UiKit.Fonts.Bold
		searchInput.TextSize = 12
		searchInput.TextXAlignment = Enum.TextXAlignment.Left
		searchInput.ClearTextOnFocus = false
		searchInput.Parent = searchBoxFrame

		local clearSearchBtn = Instance.new("TextButton")
		clearSearchBtn.Name = "ClearSearch"
		clearSearchBtn.Size = UDim2.fromOffset(22, 22)
		clearSearchBtn.Position = UDim2.new(1, -4, 0.5, 0)
		clearSearchBtn.AnchorPoint = Vector2.new(1, 0.5)
		clearSearchBtn.BackgroundTransparency = 1
		clearSearchBtn.Text = "×"
		clearSearchBtn.TextColor3 = Color3.fromRGB(190, 194, 206)
		clearSearchBtn.FontFace = UiKit.Fonts.Heavy
		clearSearchBtn.TextSize = 16
		clearSearchBtn.Visible = (fusionSearchText ~= "")
		clearSearchBtn.Parent = searchBoxFrame

		local matchToggleBtn = UiKit.makeButton({
			name = "MatchingOnlyBtn",
			size = UDim2.fromOffset(112, 34),
			position = UDim2.new(1, 0, 0, 0),
			anchorPoint = Vector2.new(1, 0),
			text = if fusionMatchingOnly then "Dupes: ON" else "Show Dupes",
			gradient = if fusionMatchingOnly then UiKit.Gradients.Blue else UiKit.Gradients.Dark,
			textSize = 11,
			radius = 3,
			strokeThickness = 2.2,
			parent = subHeader,
		})

		local gridScroll = Instance.new("ScrollingFrame")
		gridScroll.Name = "FusionBagScroll"
		gridScroll.Size = UDim2.new(1, -12, 1, -48)
		gridScroll.Position = UDim2.fromOffset(6, 44)
		gridScroll.BackgroundTransparency = 1
		gridScroll.BorderSizePixel = 0
		gridScroll.ScrollBarThickness = 5
		gridScroll.ScrollBarImageColor3 = Color3.new(1, 1, 1)
		gridScroll.ScrollBarImageTransparency = 0.45
		gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		gridScroll.CanvasSize = UDim2.new()
		gridScroll.Parent = leftPanel

		local rebuildRightPanel: () -> ()
		local rebuildLeftGrid: () -> ()

		rebuildRightPanel = function()
			if fusionPreviewConn then
				fusionPreviewConn:Disconnect()
				fusionPreviewConn = nil
			end
			clearChildren(rightPanel)

			local selectedList = syncSelectedAndLock()
			local selectedCount = #selectedList
			local previewEntry = selectedList[1]
			local targetMutDef = if previewEntry then GameConfig.MUTATIONS[previewEntry.targetMutId] else nil
			local chance = DrillMath.getFusionChance(selectedCount)
			local cost = if previewEntry then DrillMath.computeFusionCost(previewEntry.item.findId, previewEntry.item.mutationId or "Normal") else nil
			local canAfford = cost ~= nil and (profile.cash or 0) >= (cost :: number)
			local canFuse = (not isFusing) and selectedCount >= GameConfig.FUSION.minCopies and selectedCount <= GameConfig.FUSION.maxCopies and canAfford

			local rightInner = Instance.new("Frame")
			rightInner.Name = "RightInner"
			rightInner.Size = UDim2.new(1, -16, 1, -16)
			rightInner.Position = UDim2.fromOffset(8, 8)
			rightInner.BackgroundTransparency = 1
			rightInner.Parent = rightPanel

			-- 1. Live Spinning 3D Before -> After Stage (148px)
			local previewArea = Instance.new("Frame")
			previewArea.Name = "PreviewArea"
			previewArea.Size = UDim2.new(1, 0, 0, 148)
			previewArea.BackgroundTransparency = 1
			previewArea.Parent = rightInner

			local spinModels: { { model: Model, pivot: CFrame } } = {}

			if previewEntry and targetMutDef then
				local srcMutId = previewEntry.item.mutationId or "Normal"
				local rarityDef = GameConfig.RARITIES[previewEntry.findDef.rarity] or GameConfig.RARITIES.Common

				local function buildStageBox(name: string, xPos: UDim2, anchorX: number, mutDef: GameConfig.MutationDef, mutId: string, labelPrefix: string)
					local tierStyle = getExaggeratedTierStyle(previewEntry.findDef.rarity, rarityDef.color)
					local stageBox = UiKit.makeFrame({
						name = name,
						size = UDim2.new(0.455, 0, 1, 0),
						position = xPos,
						anchorPoint = Vector2.new(anchorX, 0),
						color = rarityDef.color,
						radius = 5,
						strokeColor = if mutId == "Normal" then tierStyle.stroke else mutDef.color,
						strokeThickness = 2.8,
						gloss = false,
						parent = previewArea,
					})
					stageBox.ClipsDescendants = true
					applyExaggeratedTierBg(stageBox, previewEntry.findDef.rarity, rarityDef.color, 1)
					local vp = Instance.new("ViewportFrame")
					vp.Size = UDim2.new(1, -6, 1, -6)
					vp.Position = UDim2.fromScale(0.5, 0.5)
					vp.AnchorPoint = Vector2.new(0.5, 0.5)
					vp.BackgroundTransparency = 1
					vp.BorderSizePixel = 0
					vp.ZIndex = 3
					vp.Parent = stageBox
					UiKit.addCorner(vp, 3)

					local okM, model, _, basePivot = pcall(function()
						return ModelFactory.frameModelInViewport(vp, previewEntry.item.findId, mutId, 0)
					end)
					if okM and model and basePivot then
						table.insert(spinModels, { model = model, pivot = basePivot })
					end

					local topTag = UiKit.makePill({
						height = 17,
						position = UDim2.new(0.5, 0, 0, 4),
						anchorPoint = Vector2.new(0.5, 0),
						text = labelPrefix,
						color = Color3.fromRGB(28, 30, 40),
						textColor = UiKit.Colors.TextMuted,
						strokeThickness = 1.6,
						textSize = 9,
						textStroke = true,
						paddingX = 6,
						radius = 3,
						parent = stageBox,
					})
					topTag.ZIndex = 4

					local mutTag = UiKit.makePill({
						height = 19,
						position = UDim2.new(0.5, 0, 1, -4),
						anchorPoint = Vector2.new(0.5, 1),
						text = string.format("%s (%s)", mutDef.name, DrillMath.formatMultiplier(mutDef.cashMult)),
						color = if mutId == "Normal" then Color3.fromRGB(68, 72, 84) else UiKit.darken(mutDef.color, 0.25),
						textColor = UiKit.Colors.TextOnColor,
						strokeThickness = 1.6,
						textSize = 10,
						textStroke = true,
						paddingX = 6,
						radius = 3,
						parent = stageBox,
					})
					mutTag.ZIndex = 4
				end

				buildStageBox("BeforeStage", UDim2.fromScale(0, 0), 0, previewEntry.mutDef, srcMutId, "CURRENT")
				buildStageBox("AfterStage", UDim2.fromScale(1, 0), 1, targetMutDef, previewEntry.targetMutId, "UPGRADE")

				local arrowLbl = UiKit.makeLabel({
					size = UDim2.fromOffset(28, 28),
					position = UDim2.fromScale(0.5, 0.5),
					anchorPoint = Vector2.new(0.5, 0.5),
					text = "->",
					color = targetMutDef.color,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 18,
					textStroke = true,
					textStrokeThickness = 2.4,
					parent = previewArea,
				})
				arrowLbl.ZIndex = 6
			elseif lastFusionResultModel then
				local resMut = GameConfig.MUTATIONS[lastFusionResultModel.mutationId] or GameConfig.MUTATIONS.Normal
				local resFindDef = GameConfig.FindsById[lastFusionResultModel.findId]
				local resRarityId = if resFindDef then resFindDef.rarity else "Common"
				local resRarityDef = GameConfig.RARITIES[resRarityId] or GameConfig.RARITIES.Common
				local resStage = UiKit.makeFrame({
					name = "ResultStage",
					size = UDim2.fromScale(1, 1),
					color = resRarityDef.color,
					radius = 5,
					strokeColor = resMut.color,
					strokeThickness = 3.0,
					gloss = false,
					parent = previewArea,
				})
				resStage.ClipsDescendants = true
				applyExaggeratedTierBg(resStage, resRarityId, resRarityDef.color, 1)
				local vp = Instance.new("ViewportFrame")
				vp.Size = UDim2.new(1, -6, 1, -6)
				vp.Position = UDim2.fromScale(0.5, 0.5)
				vp.AnchorPoint = Vector2.new(0.5, 0.5)
				vp.BackgroundTransparency = 1
				vp.BorderSizePixel = 0
				vp.ZIndex = 3
				vp.Parent = resStage
				UiKit.addCorner(vp, 3)

				local okM, model, _, basePivot = pcall(function()
					return ModelFactory.frameModelInViewport(vp, lastFusionResultModel.findId, lastFusionResultModel.mutationId, 0)
				end)
				if okM and model and basePivot then
					table.insert(spinModels, { model = model, pivot = basePivot })
				end

				local forgedTag = UiKit.makePill({
					height = 20,
					position = UDim2.new(0.5, 0, 0, 5),
					anchorPoint = Vector2.new(0.5, 0),
					text = "NEWLY FORGED!",
					color = Color3.fromRGB(36, 178, 52),
					textColor = UiKit.Colors.TextOnColor,
					strokeThickness = 1.8,
					textSize = 10,
					textStroke = true,
					paddingX = 8,
					radius = 3,
					parent = resStage,
				})
				forgedTag.ZIndex = 4

				local mutTag = UiKit.makePill({
					height = 20,
					position = UDim2.new(0.5, 0, 1, -5),
					anchorPoint = Vector2.new(0.5, 1),
					text = string.format("%s (%s)", resMut.name, DrillMath.formatMultiplier(resMut.cashMult)),
					color = UiKit.darken(resMut.color, 0.25),
					textColor = UiKit.Colors.TextOnColor,
					strokeThickness = 1.8,
					textSize = 11,
					textStroke = true,
					paddingX = 8,
					radius = 3,
					parent = resStage,
				})
				mutTag.ZIndex = 4
			else
				local emptyStage = UiKit.makeFrame({
					name = "EmptyStage",
					size = UDim2.fromScale(1, 1),
					color = Color3.fromRGB(34, 36, 46),
					radius = 4,
					strokeColor = UiKit.Colors.StrokeSoft,
					strokeThickness = 2.2,
					parent = previewArea,
				})
				UiKit.makeLabel({
					size = UDim2.new(1, -20, 1, -12),
					position = UDim2.fromOffset(10, 6),
					text = if #eligible == 0
						then "No fusable items in Bag!\nUnequip finds or drill more."
						else "Tap any 3D item on the left\nto preview its next mutation!",
					color = UiKit.Colors.TextMuted,
					fontFace = UiKit.Fonts.ExtraBold,
					textSize = 13,
					parent = emptyStage,
				})
			end

			if #spinModels > 0 then
				local spinElapsed = 0
				fusionPreviewConn = RunService.RenderStepped:Connect(function(dt: number)
					if not previewArea.Parent or myToken ~= fusionRenderToken then
						if fusionPreviewConn then
							fusionPreviewConn:Disconnect()
							fusionPreviewConn = nil
						end
						return
					end
					spinElapsed += dt
					local angle = spinElapsed * 1.15
					for _, sm in ipairs(spinModels) do
						if sm.model.Parent then
							sm.model:PivotTo(CFrame.Angles(0, angle, 0) * sm.pivot)
							ModelFactory.animateTierAccents(sm.model, spinElapsed)
						end
					end
				end)
			end

			-- 2. Title / Banner Line (Y = 152, h = 24)
			local titleText = "Select 1–5 matching copies"
			local titleColor = UiKit.Colors.TextMuted
			if previewEntry and targetMutDef then
				titleText = string.format("%s  •  %s -> %s", previewEntry.findDef.name, previewEntry.mutDef.name, targetMutDef.name)
				titleColor = targetMutDef.color
			elseif lastFusionBanner then
				titleText = lastFusionBanner.text
				titleColor = lastFusionBanner.color
			end
			UiKit.makeLabel({
				size = UDim2.new(1, 0, 0, 24),
				position = UDim2.fromOffset(0, 152),
				text = titleText,
				color = titleColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 14,
				textStroke = true,
				textStrokeThickness = 2.0,
				truncate = true,
				parent = rightInner,
			})

			-- 3. 5 Compact Copy Slots Row (Y = 180, h = 44)
			local pipsRow = Instance.new("Frame")
			pipsRow.Size = UDim2.new(1, 0, 0, 44)
			pipsRow.Position = UDim2.fromOffset(0, 180)
			pipsRow.BackgroundTransparency = 1
			pipsRow.Parent = rightInner
			local pipsLayout = Instance.new("UIListLayout")
			pipsLayout.FillDirection = Enum.FillDirection.Horizontal
			pipsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			pipsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			pipsLayout.Padding = UDim.new(0, 5)
			pipsLayout.SortOrder = Enum.SortOrder.LayoutOrder
			pipsLayout.Parent = pipsRow

			for slotIdx = 1, GameConfig.FUSION.maxCopies do
				local slotEntry = selectedList[slotIdx]
				local pipBtn = Instance.new("TextButton")
				pipBtn.Name = "FusionSlot_" .. slotIdx
				pipBtn.Size = UDim2.new(0.2, -4, 0, 42)
				pipBtn.BackgroundColor3 = if slotEntry then UiKit.darken(slotEntry.mutDef.color, 0.42) else UiKit.Colors.CardBg
				pipBtn.Text = ""
				pipBtn.AutoButtonColor = false
				pipBtn.BorderSizePixel = 0
				pipBtn.LayoutOrder = slotIdx
				pipBtn.Parent = pipsRow
				UiKit.addCorner(pipBtn, 3)
				UiKit.addStroke(pipBtn, if slotEntry then 2.4 else 1.8, if slotEntry then slotEntry.mutDef.color else UiKit.Colors.StrokeSoft)

				if slotEntry then
					local szId = slotEntry.item.sizeId or "Normal"
					local szDef = DrillMath.getSizeDef(szId)
					UiKit.makeLabel({
						size = UDim2.new(1, -4, 0, 18),
						position = UDim2.fromOffset(2, 3),
						text = SIZE_SHORT[szId] or szId,
						color = szDef.color,
						fontFace = UiKit.Fonts.Heavy,
						textSize = 11,
						textStroke = true,
						textStrokeThickness = 1.4,
						truncate = true,
						parent = pipBtn,
					})
					UiKit.makeLabel({
						size = UDim2.new(1, -4, 0, 15),
						position = UDim2.fromOffset(2, 22),
						text = string.format("%.1fkg", tonumber(slotEntry.item.weightKg) or 2.5),
						color = UiKit.Colors.TextMuted,
						fontFace = UiKit.Fonts.Bold,
						textSize = 9,
						truncate = true,
						parent = pipBtn,
					})
					pipBtn.Activated:Connect(function()
						if isFusing then
							return
						end
						selectedFusionUids[slotEntry.item.uid] = nil
						rebuildRightPanel()
						rebuildLeftGrid()
					end)
				else
					UiKit.makeLabel({
						size = UDim2.fromScale(1, 1),
						text = "+",
						color = UiKit.Colors.TextMuted,
						fontFace = UiKit.Fonts.Heavy,
						textSize = 16,
						parent = pipBtn,
					})
				end
			end

			-- 4. Chance & Fee Pills Row (Y = 230, h = 28)
			local statsRow = Instance.new("Frame")
			statsRow.Size = UDim2.new(1, 0, 0, 32)
			statsRow.Position = UDim2.fromOffset(0, 228)
			statsRow.BackgroundTransparency = 1
			statsRow.Parent = rightInner
			local statsLayout = Instance.new("UIListLayout")
			statsLayout.FillDirection = Enum.FillDirection.Horizontal
			statsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			statsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			statsLayout.Padding = UDim.new(0, 8)
			statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
			statsLayout.Parent = statsRow

			local chancePct = math.floor(chance * 100 + 0.5)
			local chanceText = if selectedCount == 0
				then "Chance: --"
				elseif chancePct >= 100 then "100% GUARANTEED!"
				else string.format("Chance: %d%% (%d/5)", chancePct, selectedCount)
			local chanceCol = if selectedCount == 0
				then Color3.fromRGB(70, 74, 84)
				elseif chancePct >= 100 then Color3.fromRGB(36, 178, 52)
				elseif chancePct >= 50 then Color3.fromRGB(224, 152, 24)
				else Color3.fromRGB(205, 58, 58)
			local chancePill = UiKit.makePill({
				height = 30,
				text = chanceText,
				color = chanceCol,
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 2.4,
				textSize = 17,
				textStroke = true,
				paddingX = 12,
				radius = 3,
				parent = statsRow,
			})
			chancePill.LayoutOrder = 1

			-- 5. Size Hint / Result Subtext (Y = 262, h = 18)
			UiKit.makeLabel({
				size = UDim2.new(1, 0, 0, 18),
				position = UDim2.fromOffset(0, 262),
				text = if lastFusionBanner and selectedCount == 0 then lastFusionBanner.subtext else "Size re-rolls near avg (+upgrade chance)",
				color = if lastFusionBanner and selectedCount == 0 then lastFusionBanner.color else UiKit.Colors.TextMuted,
				fontFace = UiKit.Fonts.Bold,
				textSize = 11,
				truncate = true,
				parent = rightInner,
			})

			-- 6. Charge-Up Bar (Y = 284, h = 16)
			local chargeTrack = UiKit.makeFrame({
				name = "ChargeTrack",
				size = UDim2.new(1, 0, 0, 16),
				position = UDim2.fromOffset(0, 284),
				color = Color3.fromRGB(34, 36, 44),
				radius = 3,
				strokeThickness = 2,
				parent = rightInner,
			})
			chargeTrack.ClipsDescendants = true
			local chargeFill = Instance.new("Frame")
			chargeFill.Size = UDim2.new(0, 0, 1, 0)
			chargeFill.BackgroundColor3 = if targetMutDef then targetMutDef.color else UiKit.Colors.Luck
			chargeFill.BorderSizePixel = 0
			chargeFill.Parent = chargeTrack
			local chargeLabel = UiKit.makeLabel({
				size = UDim2.fromScale(1, 1),
				text = if selectedCount == 5 then "5/5 Locked — 100% Guaranteed!" elseif selectedCount > 0 then "5 copies = 100% guarantee (<5 risks fail)" else "Mutated items are kept by Sell Duplicates",
				color = UiKit.Colors.TextMuted,
				fontFace = UiKit.Fonts.Bold,
				textSize = 10,
				textStroke = true,
				textStrokeThickness = 1.4,
				truncate = true,
				parent = chargeTrack,
			})

			-- 7. Utility Row (Y = 308, h = 34)
			local utilRow = Instance.new("Frame")
			utilRow.Size = UDim2.new(1, 0, 0, 34)
			utilRow.Position = UDim2.fromOffset(0, 308)
			utilRow.BackgroundTransparency = 1
			utilRow.Parent = rightInner

			local autoFillBtn = UiKit.makeButton({
				name = "AutoFillBtn",
				size = UDim2.new(0.60, -3, 1, 0),
				text = "Auto-Fill 5",
				gradient = UiKit.Gradients.Cyan,
				textSize = 13,
				radius = 3,
				strokeThickness = 2.4,
				studs = { cols = 6, rows = 2 },
				parent = utilRow,
			})
			autoFillBtn.Activated:Connect(function()
				if isFusing or #eligible == 0 then
					return
				end
				lastFusionBanner = nil
				lastFusionResultModel = nil
				local targetKey = fusionLockedKey
				if not targetKey then
					local bestScore = -1
					local groupBestCps: { [string]: number } = {}
					for _, e in ipairs(eligible) do
						groupBestCps[e.key] = math.max(groupBestCps[e.key] or 0, e.cps)
					end
					for k, cnt in pairs(groupCounts) do
						local readyBonus = if cnt >= GameConfig.FUSION.maxCopies then 1e12 else cnt * 1e9
						local score = readyBonus + (groupBestCps[k] or 0)
						if score > bestScore then
							bestScore = score
							targetKey = k
						end
					end
				end
				if targetKey then
					local candidates = {}
					for _, e in ipairs(eligible) do
						if e.key == targetKey then
							table.insert(candidates, e)
						end
					end
					table.sort(candidates, function(a, b)
						return a.cps < b.cps
					end)
					table.clear(selectedFusionUids)
					for i = 1, math.min(GameConfig.FUSION.maxCopies, #candidates) do
						selectedFusionUids[candidates[i].item.uid] = true
					end
					fusionLockedKey = targetKey
					rebuildRightPanel()
					rebuildLeftGrid()
				end
			end)

			local clearBtn = UiKit.makeButton({
				name = "ClearBtn",
				size = UDim2.new(0.40, -3, 1, 0),
				position = UDim2.new(1, 0, 0, 0),
				anchorPoint = Vector2.new(1, 0),
				text = "Clear",
				gradient = UiKit.Gradients.Grey,
				textSize = 13,
				radius = 3,
				strokeThickness = 2.4,
				parent = utilRow,
			})
			clearBtn.Activated:Connect(function()
				if isFusing then
					return
				end
				table.clear(selectedFusionUids)
				fusionLockedKey = nil
				lastFusionBanner = nil
				lastFusionResultModel = nil
				rebuildRightPanel()
				rebuildLeftGrid()
			end)

			-- 8. Full-Width FUSE! Button (Y = 348, h = 44)
			local fuseBtn = UiKit.makeButton({
				name = "FuseBtn",
				size = UDim2.new(1, 0, 0, 44),
				position = UDim2.fromOffset(0, 348),
				text = if isFusing then "FUSING..." elseif selectedCount == 0 then "SELECT COPIES" elseif not canAfford then (if cost then ("NEED $" .. DrillMath.formatNumber(cost)) else "NEED CASH") elseif chancePct >= 100 then "FUSE! (100%)" else string.format("FUSE! (%d%%)", chancePct),
				gradient = if canFuse then UiKit.Gradients.Purple else UiKit.Gradients.Dark,
				textSize = 17,
				radius = 3,
				strokeThickness = 2.8,
				studs = { cols = 10, rows = 2 },
				parent = rightInner,
			})
			fuseBtn.Active = canFuse
			fuseBtn.Activated:Connect(function()
				if isFusing or not canFuse or not actions.fuse or not previewEntry or not cost then
					return
				end
				local uidsToFuse: { string } = {}
				for _, e in ipairs(selectedList) do
					table.insert(uidsToFuse, e.item.uid)
				end
				if #uidsToFuse == 0 then
					return
				end

				local feeCost = cost :: number
				local copiesCount = #uidsToFuse
				local snapChancePct = chancePct
				local snapFindId = previewEntry.item.findId
				local snapFindName = previewEntry.findDef.name
				local snapSrcMut = previewEntry.item.mutationId or "Normal"
				local snapTargetMut = previewEntry.targetMutId
				local snapTargetMutDef = targetMutDef

				local function startFusionRitual()
					if isFusing then
						return
					end
					isFusing = true
					lastFusionBanner = nil
					lastFusionResultModel = nil
					fusionSessionToken += 1
					local myFuseToken = fusionSessionToken

					fuseBtn.Active = false
					autoFillBtn.Active = false
					clearBtn.Active = false
					chargeLabel.Text = "FUSION RITUAL IN PROGRESS..."
					chargeLabel.TextColor3 = Color3.new(1, 1, 1)
					chargeFill.BackgroundColor3 = if snapTargetMutDef then snapTargetMutDef.color else UiKit.Colors.Purple
					chargeFill.Size = UDim2.new(1, 0, 1, 0)

					playFusionCinematic({
						findId = snapFindId,
						findName = snapFindName,
						srcMutId = snapSrcMut,
						targetMutId = snapTargetMut,
						copiesCount = copiesCount,
						chancePct = snapChancePct,
						myFuseToken = myFuseToken,
						onInvokeServer = function()
							return (actions.fuse :: any)(uidsToFuse)
						end,
						onComplete = function(res)
							if fusionSessionToken ~= myFuseToken then
								return
							end
							isFusing = false
							table.clear(selectedFusionUids)
							fusionLockedKey = nil

							if res and res.ok and res.result then
								local r = res.result
								local fDef = GameConfig.FindsById[r.findId]
								local fName = if fDef then fDef.name else tostring(r.findId)
								local tMut = GameConfig.MUTATIONS[r.targetMutationId] or GameConfig.MUTATIONS.Normal
								if r.succeeded and r.find then
									local szDef = DrillMath.getSizeDef(r.find.sizeId)
									lastFusionResultModel = { findId = r.findId, mutationId = r.targetMutationId }
									lastFusionBanner = {
										succeeded = true,
										text = string.format("FORGED [%s] %s (%s)!", tMut.name, fName, szDef.name),
										subtext = string.format("+$%s/s  •  %s", DrillMath.formatNumber(r.cashPerSec or 0), DrillMath.formatWeight(r.find.weightKg)),
										color = tMut.color,
									}
								else
									lastFusionBanner = {
										succeeded = false,
										text = string.format("FUSION FAILED! (%d%%)", math.floor((r.chance or 0) * 100 + 0.5)),
										subtext = string.format("%d copies shattered — try 5 for 100%%!", r.copiesUsed or #uidsToFuse),
										color = UiKit.Colors.Danger,
									}
								end
							elseif res and res.message then
								lastFusionBanner = {
									succeeded = false,
									text = tostring(res.message),
									subtext = "Fusion cancelled",
									color = UiKit.Colors.Danger,
								}
							end

							if backdrop.Visible and activeTab == "Fusion" and lastState then
								refresh(lastState)
							end
						end,
					})
				end

				local function openFeeStep()
					showFusionFeeConfirm(feeCost, startFusionRitual)
				end

				if snapChancePct <= 28 and not suppressFusionDangerWarn then
					showFusionDangerConfirm(snapChancePct, copiesCount, openFeeStep)
				else
					openFeeStep()
				end
			end)
		end

		rebuildLeftGrid = function()
			if fusionScrollConn then
				fusionScrollConn:Disconnect()
				fusionScrollConn = nil
			end
			clearChildren(gridScroll)

			UiKit.applyPreset(matchToggleBtn, if fusionMatchingOnly then UiKit.Gradients.Blue else UiKit.Gradients.Dark)
			local matchLbl = matchToggleBtn:FindFirstChild("BtnLabel") :: TextLabel?
			if matchLbl then
				matchLbl.Text = if fusionMatchingOnly then "Dupes: ON" else "Show Dupes"
			else
				matchToggleBtn.Text = if fusionMatchingOnly then "Dupes: ON" else "Show Dupes"
			end

			local _, lockedKey = syncSelectedAndLock()
			local query = string.lower(fusionSearchText)
			local filtered: { any } = {}

			for _, entry in ipairs(eligible) do
				local passMatch = if not fusionMatchingOnly
					then true
					elseif lockedKey ~= nil then (entry.key == lockedKey)
					else ((groupCounts[entry.key] or 0) >= 2)
				local passQuery = true
				if query ~= "" then
					local hay = string.lower(
						entry.findDef.name
							.. " "
							.. entry.findDef.rarity
							.. " "
							.. entry.mutDef.name
					)
					passQuery = string.find(hay, query, 1, true) ~= nil
				end
				if passMatch and passQuery then
					table.insert(filtered, entry)
				end
			end

			table.sort(filtered, function(a, b)
				local matchA = (lockedKey ~= nil and a.key == lockedKey)
				local matchB = (lockedKey ~= nil and b.key == lockedKey)
				if matchA ~= matchB then
					return matchA
				end
				local readyA = (groupCounts[a.key] or 0) >= GameConfig.FUSION.maxCopies
				local readyB = (groupCounts[b.key] or 0) >= GameConfig.FUSION.maxCopies
				if readyA ~= readyB then
					return readyA
				end
				local rankA = mutStageRank[a.item.mutationId or "Normal"] or 1
				local rankB = mutStageRank[b.item.mutationId or "Normal"] or 1
				if rankA ~= rankB then
					return rankA > rankB
				end
				if a.key ~= b.key then
					return a.cps > b.cps
				end
				return a.cps < b.cps
			end)

			UiKit.addPadding(gridScroll, 2, 8, 6, 2)

			if #filtered == 0 then
				UiKit.makeLabel({
					size = UDim2.new(1, 0, 0, 90),
					text = if #eligible == 0
						then "No fusable items in Bag!\nUnequip finds from Stands or drill more."
						else "No matching items found.",
					color = UiKit.Colors.TextMuted,
					fontFace = UiKit.Fonts.ExtraBold,
					textSize = 13,
					parent = gridScroll,
				})
				return
			end

			local grid = Instance.new("UIGridLayout")
			grid.CellSize = UDim2.new(0.25, -6, 0, 108)
			grid.CellPadding = UDim2.fromOffset(6, 6)
			grid.SortOrder = Enum.SortOrder.LayoutOrder
			grid.Parent = gridScroll

			local lazyEntries: { { rowIdx: number, vp: ViewportFrame, findId: string, mutationId: string, loaded: boolean } } = {}

			for idx, entry in ipairs(filtered) do
				local uid = entry.item.uid
				local isSelected = (selectedFusionUids[uid] == true)
				local isGroupMatch = (lockedKey == nil) or (entry.key == lockedKey)
				local groupCount = groupCounts[entry.key] or 1
				local szId = entry.item.sizeId or "Normal"
				local rarityDef = GameConfig.RARITIES[entry.findDef.rarity] or GameConfig.RARITIES.Common
				local srcMutId = entry.item.mutationId or "Normal"

				local tierStyle = getExaggeratedTierStyle(entry.findDef.rarity, rarityDef.color)
				local tile = Instance.new("TextButton")
				tile.Name = "FuseTile_" .. idx
				tile.Size = UDim2.fromOffset(102, 108)
				tile.Text = ""
				tile.AutoButtonColor = false
				tile.BorderSizePixel = 0
				tile.LayoutOrder = idx
				tile.ClipsDescendants = true
				tile.Parent = gridScroll
				UiKit.addCorner(tile, 5)
				applyExaggeratedTierBg(tile, entry.findDef.rarity, rarityDef.color, 1)
				tile.BackgroundTransparency = if isGroupMatch then 0 else 0.45
				UiKit.addStroke(
					tile,
					if isSelected then 3.4 elseif groupCount >= 5 and isGroupMatch then 2.6 else 2.4,
					if isSelected then Color3.new(1, 1, 1) elseif groupCount >= 5 and isGroupMatch then entry.mutDef.color else tierStyle.stroke
				)
				UiKit.attachSpring(tile)

				local vp = Instance.new("ViewportFrame")
				vp.Name = "Thumb3D"
				vp.Size = UDim2.new(1, -8, 1, -28)
				vp.Position = UDim2.new(0.5, 0, 0, 3)
				vp.AnchorPoint = Vector2.new(0.5, 0)
				vp.BackgroundTransparency = 1
				vp.BorderSizePixel = 0
				vp.ZIndex = 3
				vp.Parent = tile

				table.insert(lazyEntries, {
					rowIdx = math.floor((idx - 1) / 4),
					vp = vp,
					findId = entry.item.findId,
					mutationId = srcMutId,
					loaded = false,
				})

				if not isGroupMatch then
					local dimOverlay = Instance.new("Frame")
					dimOverlay.Size = UDim2.fromScale(1, 1)
					dimOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
					dimOverlay.BackgroundTransparency = 0.55
					dimOverlay.BorderSizePixel = 0
					dimOverlay.ZIndex = 4
					dimOverlay.Parent = tile
				end

				if isSelected then
					local b = makeSolidPill(tile, "SEL", UiKit.Colors.CashDark, 9, 17)
					b.Position = UDim2.fromOffset(4, 4)
					b.ZIndex = 6
				elseif groupCount >= 5 then
					local b = makeSolidPill(tile, string.format("%dx", groupCount), Color3.fromRGB(168, 58, 224), 9, 17)
					b.Position = UDim2.fromOffset(4, 4)
					b.ZIndex = 6
				elseif szId ~= "Normal" then
					local szDef = DrillMath.getSizeDef(szId)
					local b = makeSolidPill(tile, SIZE_SHORT[szId] or szId, UiKit.darken(szDef.color, 0.25), 9, 17)
					b.Position = UDim2.fromOffset(4, 4)
					b.ZIndex = 6
				end

				if srcMutId ~= "Normal" then
					local mutDot = Instance.new("Frame")
					mutDot.Size = UDim2.fromOffset(10, 10)
					mutDot.Position = UDim2.new(1, -5, 0, 5)
					mutDot.AnchorPoint = Vector2.new(1, 0)
					mutDot.BackgroundColor3 = entry.mutDef.color
					mutDot.BorderSizePixel = 0
					mutDot.ZIndex = 6
					mutDot.Parent = tile
					UiKit.addCorner(mutDot, 5)
					UiKit.addStroke(mutDot, 1.5, UiKit.Colors.Stroke)
				end

				local footerScrim = Instance.new("Frame")
				footerScrim.Size = UDim2.new(1, 0, 0, 28)
				footerScrim.Position = UDim2.new(0, 0, 1, 0)
				footerScrim.AnchorPoint = Vector2.new(0, 1)
				footerScrim.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
				footerScrim.BackgroundTransparency = 0.28
				footerScrim.BorderSizePixel = 0
				footerScrim.ZIndex = 5
				footerScrim.Parent = tile

				local nameLbl = UiKit.makeLabel({
					size = UDim2.new(1, -6, 0, 14),
					position = UDim2.fromOffset(3, 1),
					text = entry.findDef.name,
					color = rarityDef.color,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 10,
					textStroke = true,
					textStrokeThickness = 1.4,
					truncate = true,
					parent = footerScrim,
				})
				nameLbl.ZIndex = 6

				local cpsLbl = UiKit.makeLabel({
					size = UDim2.new(1, -6, 0, 13),
					position = UDim2.fromOffset(3, 14),
					text = "+$" .. DrillMath.formatNumber(entry.cps) .. "/s",
					color = UiKit.Colors.Cash,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 10,
					textStroke = true,
					textStrokeThickness = 1.4,
					truncate = true,
					parent = footerScrim,
				})
				cpsLbl.ZIndex = 6

				tile.Activated:Connect(function()
					if isFusing then
						return
					end
					lastFusionBanner = nil
					lastFusionResultModel = nil
					if fusionLockedKey ~= nil and entry.key ~= fusionLockedKey then
						table.clear(selectedFusionUids)
						selectedFusionUids[uid] = true
						fusionLockedKey = entry.key
					elseif selectedFusionUids[uid] then
						selectedFusionUids[uid] = nil
					else
						local curCount = 0
						for _, v in pairs(selectedFusionUids) do
							if v then
								curCount += 1
							end
						end
						if curCount >= GameConfig.FUSION.maxCopies then
							return
						end
						selectedFusionUids[uid] = true
						fusionLockedKey = entry.key
					end
					rebuildRightPanel()
					rebuildLeftGrid()
				end)
			end

			local function loadVisibleViewports()
				if myToken ~= fusionRenderToken or not gridScroll.Parent then
					return
				end
				local viewH = if gridScroll.AbsoluteSize.Y > 1 then gridScroll.AbsoluteSize.Y else 360
				local topY = gridScroll.CanvasPosition.Y - 120
				local bottomY = gridScroll.CanvasPosition.Y + viewH + 160
				for _, entry in ipairs(lazyEntries) do
					if not entry.loaded then
						local tileTop = 2 + entry.rowIdx * 114
						local tileBottom = tileTop + 108
						if tileBottom >= topY and tileTop <= bottomY then
							entry.loaded = true
							pcall(function()
								ModelFactory.frameModelInViewport(entry.vp, entry.findId, entry.mutationId, math.rad(25))
							end)
						end
					end
				end
			end

			gridScroll.CanvasPosition = Vector2.new(0, fusionCanvasY)
			fusionScrollConn = gridScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				fusionCanvasY = gridScroll.CanvasPosition.Y
				loadVisibleViewports()
			end)
			loadVisibleViewports()
			task.defer(loadVisibleViewports)
		end

		searchInput:GetPropertyChangedSignal("Text"):Connect(function()
			fusionSearchText = searchInput.Text
			clearSearchBtn.Visible = (fusionSearchText ~= "")
			fusionCanvasY = 0
			rebuildLeftGrid()
		end)
		clearSearchBtn.Activated:Connect(function()
			searchInput.Text = ""
		end)
		matchToggleBtn.Activated:Connect(function()
			fusionMatchingOnly = not fusionMatchingOnly
			fusionCanvasY = 0
			rebuildLeftGrid()
		end)

		rebuildRightPanel()
		rebuildLeftGrid()
	end

	local function computeMuseumSignature(state: { [string]: any }): string
		local profile = state.profile
		if not profile then
			return ""
		end
		local parts = {
			tostring(profile.unlockedSlots or 0),
			tostring(profile.rebirths or 0),
			tostring(profile.heldUid or ""),
			tostring(state.cashPerSec or 0),
			tostring(#(profile.finds or {})),
		}
		for s = 1, GameConfig.MAX_PEDESTAL_SLOTS do
			table.insert(parts, "p" .. s .. "=" .. tostring(profile.placed and profile.placed[tostring(s)] or ""))
		end
		if type(profile.hotbar) == "table" then
			for s = 1, GameConfig.HOTBAR_SLOTS do
				table.insert(parts, "h" .. s .. "=" .. tostring(profile.hotbar[tostring(s)] or ""))
			end
		end
		if type(profile.finds) == "table" then
			for _, f in ipairs(profile.finds) do
				table.insert(parts, tostring(f.uid))
			end
		end
		return table.concat(parts, "|")
	end

	refresh = function(state: { [string]: any })
		lastState = state
		if not activeTab or not backdrop.Visible then
			return
		end
		if activeTab == "Fusion" and isFusing then
			return
		end
		if activeTab == "Museum" then
			local sig = computeMuseumSignature(state)
			if sig == museumLastSig and body:FindFirstChild("MuseumSplit") ~= nil then
				subtitleLbl.Text = string.format("+$%s/s", DrillMath.formatNumber(state.cashPerSec or 0))
				return
			end
			museumLastSig = sig
		else
			museumLastSig = nil
		end
		stopShopPreviews()
		clearChildren(body)
		if activeTab == "BitShop" then
			renderBitShop(state)
		elseif activeTab == "Museum" then
			renderMuseum(state)
		elseif activeTab == "Quarry" then
			renderQuarry(state)
		elseif activeTab == "Index" then
			renderIndex(state)
		elseif activeTab == "Rebirth" then
			renderRebirth(state)
		elseif activeTab == "Store" then
			renderStore(state)
		elseif activeTab == "Fusion" then
			renderFusion(state)
		elseif activeTab == "Admin" then
			renderAdmin(state)
		end
	end

	local function updateTimer(state: { [string]: any })
		lastState = state
		if activeTab == "BitShop" and backdrop.Visible then
			local shop = state.shop or { secondsLeft = 0 }
			subtitleLbl.Text = "Restock " .. formatTimer(shop.secondsLeft or 0)
		end
	end

	local function open(tabName: string, state: { [string]: any }, slotOverride: number?)
		-- Never overlap windows or allow clicking another menu while one is already open
		if backdrop.Visible then
			return
		end
		if tabName == "Admin" and state.isAdmin ~= true and state.canStartSeason ~= true then
			return
		end
		if tabName == "Museum" then
			museumCanvasY = 0
			museumLastSig = nil
			if slotOverride then
				selectedSlot = slotOverride
				museumTargetSlot = slotOverride
				museumSubTab = "Bag"
			else
				museumTargetSlot = nil
			end
		elseif slotOverride then
			selectedSlot = slotOverride
		end
		if tabName == "BitShop" then
			bitShopCanvasY = 0
		elseif tabName == "Quarry" then
			quarryCanvasY = 0
		elseif tabName == "Admin" then
			adminCanvasY = 0
		end
		if tabName == "Index" then
			selectedIndexRarity = "All"
			selectedIndexFindId = nil
			selectedIndexMut = "Normal"
			indexStatusFilter = "All"
			indexSearchText = ""
			indexCanvasY = 0
		end
		if tabName == "Fusion" then
			table.clear(selectedFusionUids)
			fusionLockedKey = nil
			lastFusionBanner = nil
			lastFusionResultModel = nil
			fusionSearchText = ""
			fusionMatchingOnly = false
			fusionCanvasY = 0
			isFusing = false
		end
		if tabName == "Rewards" or tabName == "Codes" then
			activeTab = "Store"
			activeShopSubTab = "Codes"
		elseif tabName == "VIP" then
			activeTab = "Store"
			activeShopSubTab = "VIP"
		elseif tabName == "Store" then
			activeTab = "Store"
			activeShopSubTab = "Shop"
		else
			activeTab = tabName
		end
		backdrop.Visible = true
		if actions.onModalVisibilityChanged then
			actions.onModalVisibilityChanged(true)
		end
		body.CanvasPosition = Vector2.zero
		refresh(state)
		shellScale.Scale = targetModalScale * 0.90
		TweenService:Create(shellScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetModalScale }):Play()
	end

	return {
		open = open,
		close = close,
		refresh = refresh,
		updateTimer = updateTimer,
		isOpen = function()
			return backdrop.Visible
		end,
		getActiveTab = function()
			return activeTab
		end,
	}
end

return Modals
