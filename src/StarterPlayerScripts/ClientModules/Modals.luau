--!strict
-- Stud-Simulator modals mimicking the Shop banner cards, Index rarity filter sidebar,
-- and cohesive dark-charcoal + thick black outline styling across all Drop a Drill menus.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local SeasonConfig = require(ReplicatedStorage.Shared.SeasonConfig)
local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)
local UiKit = require(script.Parent.UiKit)

local Modals = {}

export type Actions = {
	buyBit: (bitId: string, qty: number) -> (),
	selectBit: (bitId: string) -> (),
	buyRig: () -> (),
	equipRig: (tier: number) -> (),
	museum: (payload: { [string]: any }) -> (),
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
		windowTransparency = 0.25,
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
	UiKit.makeLabel({
		size = UDim2.new(1, -32, 0, 44),
		position = UDim2.fromOffset(16, 68),
		text = string.format("Your Museum earned passive cash while you were away (%dh %dm):", hrs, mins),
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
	local selectedIndexRarity: string = "Common"
	local lastState: { [string]: any }? = nil
	local rarityButtons: { [string]: TextButton } = {}
	local indexTierHeaders: { [string]: Frame } = {}
	local isJumpingIndexScroll = false
	local indexScrollTween: Tween? = nil
	local showcaseOverlay: Instance? = nil
	local showcaseConns: { RBXScriptConnection } = {}

	local refresh: (state: { [string]: any }) -> ()

	local function closeIndexShowcase()
		for _, conn in ipairs(showcaseConns) do
			conn:Disconnect()
		end
		table.clear(showcaseConns)
		if showcaseOverlay then
			showcaseOverlay:Destroy()
			showcaseOverlay = nil
		end
	end

	local function openIndexShowcase(findDef: GameConfig.FindDef, profile: { [string]: any })
		closeIndexShowcase()

		local rarityDef = GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common
		local stratumDef = GameConfig.StrataById[findDef.stratumId]
		local rarityGrad = UiKit.Gradients.Grey
		for _, entry in ipairs(RARITY_SIDEBAR_ORDER) do
			if entry.id == findDef.rarity then
				rarityGrad = entry.gradient
				break
			end
		end

		local overlay = Instance.new("TextButton")
		overlay.Name = "IndexShowcaseOverlay"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = Color3.new(0, 0, 0)
		overlay.BackgroundTransparency = 0.45
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.BorderSizePixel = 0
		overlay.ZIndex = 24
		overlay.Parent = screenGui
		showcaseOverlay = overlay

		local card = UiKit.makeFrame({
			name = "ShowcaseCard",
			size = UDim2.fromOffset(440, 506),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = UiKit.Colors.PanelBg,
			transparency = 0.04,
			radius = 4,
			strokeColor = rarityDef.color,
			strokeThickness = 3.5,
			parent = overlay,
		})
		card.ClipsDescendants = true
		card.Active = true
		card.ZIndex = 25

		local cardScale = Instance.new("UIScale")
		cardScale.Parent = card
		local targetScScale = 1
		UiKit.bindResponsive(card, function(vp: Vector2)
			local s = UiKit.fitScale(440, 506, 0.90, 0.86, 0.48, 1.08, vp)
			targetScScale = s
			cardScale.Scale = s
		end)
		cardScale.Scale = targetScScale * 0.82
		TweenService:Create(cardScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetScScale }):Play()

		-- Header
		local scHeader = UiKit.makeFrame({
			name = "Header",
			size = UDim2.new(1, 0, 0, 58),
			gradient = rarityGrad,
			stroke = false,
			parent = card,
		})
		scHeader.ZIndex = 26

		UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, 3),
			position = UDim2.new(0, 0, 1, 0),
			anchorPoint = Vector2.new(0, 1),
			color = UiKit.Colors.Stroke,
			stroke = false,
			parent = scHeader,
		}).ZIndex = 28

		UiKit.makeLabel({
			size = UDim2.new(1, -74, 0, 30),
			position = UDim2.fromOffset(14, 4),
			text = string.upper(findDef.name),
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 24,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 2.8,
			truncate = true,
			parent = scHeader,
		}).ZIndex = 27

		UiKit.makeLabel({
			size = UDim2.new(1, -74, 0, 18),
			position = UDim2.fromOffset(14, 34),
			text = string.format("%s  •  %s", findDef.category, if stratumDef then stratumDef.name else findDef.stratumId),
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.ExtraBold,
			textSize = 12,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 1.6,
			truncate = true,
			parent = scHeader,
		}).ZIndex = 27

		local scClose = UiKit.makeButton({
			name = "CloseBtn",
			size = UDim2.fromOffset(52, 52),
			position = UDim2.new(1, -3, 0, 3),
			anchorPoint = Vector2.new(1, 0),
			text = "X",
			gradient = UiKit.Gradients.Danger,
			textSize = 28,
			radius = 2,
			strokeThickness = 2.8,
			parent = scHeader,
		})
		scClose.ZIndex = 28

		-- Enlarged 3D Stage
		local stageFrame = UiKit.makeFrame({
			name = "StageFrame",
			size = UDim2.new(1, -24, 0, 246),
			position = UDim2.fromOffset(12, 68),
			color = rarityDef.color,
			transparency = 0.72,
			radius = 4,
			strokeColor = rarityDef.color,
			strokeThickness = 2.5,
			parent = card,
		})
		stageFrame.ZIndex = 26

		local vp = Instance.new("ViewportFrame")
		vp.Name = "ShowcaseViewport"
		vp.Size = UDim2.new(1, -8, 1, -8)
		vp.Position = UDim2.fromScale(0.5, 0.5)
		vp.AnchorPoint = Vector2.new(0.5, 0.5)
		vp.BackgroundColor3 = Color3.fromRGB(38, 40, 48)
		vp.BorderSizePixel = 0
		vp.ZIndex = 27
		vp.Parent = stageFrame
		UiKit.addCorner(vp, 4)

		local dragHint = UiKit.makeLabel({
			size = UDim2.fromOffset(120, 18),
			position = UDim2.new(1, -8, 1, -4),
			anchorPoint = Vector2.new(1, 1),
			text = "Drag to Rotate",
			color = UiKit.Colors.TextMuted,
			fontFace = UiKit.Fonts.ExtraBold,
			textSize = 11,
			alignX = Enum.TextXAlignment.Right,
			parent = vp,
		})
		dragHint.TextTransparency = 0.25
		dragHint.ZIndex = 28

		local TIER_STAGE_ATMOSPHERE: { [string]: { bg: Color3, border: Color3 } } = {
			Normal = { bg = Color3.fromRGB(38, 40, 48), border = rarityDef.color },
			Golden = { bg = Color3.fromRGB(48, 42, 26), border = Color3.fromRGB(255, 212, 59) },
			Crystalline = { bg = Color3.fromRGB(26, 44, 58), border = Color3.fromRGB(80, 235, 255) },
			Molten = { bg = Color3.fromRGB(46, 26, 22), border = Color3.fromRGB(255, 110, 40) },
			Void = { bg = Color3.fromRGB(30, 20, 48), border = Color3.fromRGB(175, 75, 255) },
		}

		local selectedMut = "Normal"
		local yaw = math.rad(25)
		local showcaseElapsed = 0
		local dragging = false
		local lastDragX = 0
		local previewModel: Model? = nil
		local basePivot = CFrame.new()
		local stageStroke = stageFrame:FindFirstChildOfClass("UIStroke")

		local function rebuildShowcaseModel(mutId: string)
			local atmo = TIER_STAGE_ATMOSPHERE[mutId] or TIER_STAGE_ATMOSPHERE.Normal
			stageFrame.BackgroundColor3 = atmo.border
			if stageStroke then
				stageStroke.Color = atmo.border
			end
			vp.BackgroundColor3 = atmo.bg
			local m, cam, pivot = ModelFactory.frameModelInViewport(vp, findDef.id, mutId, yaw)
			cam.FieldOfView = 36
			previewModel = m
			basePivot = pivot
			ModelFactory.animateTierAccents(m, showcaseElapsed)
		end

		rebuildShowcaseModel(selectedMut)

		-- Mutation Preview Selector Row
		local mutRow = Instance.new("Frame")
		mutRow.Name = "MutationSelector"
		mutRow.Size = UDim2.new(1, -24, 0, 30)
		mutRow.Position = UDim2.fromOffset(12, 324)
		mutRow.BackgroundTransparency = 1
		mutRow.ZIndex = 26
		mutRow.Parent = card

		local mutLayout = Instance.new("UIListLayout")
		mutLayout.FillDirection = Enum.FillDirection.Horizontal
		mutLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		mutLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		mutLayout.Padding = UDim.new(0, 6)
		mutLayout.SortOrder = Enum.SortOrder.LayoutOrder
		mutLayout.Parent = mutRow

		-- Stats Panel
		local statsPanel = UiKit.makeFrame({
			name = "StatsPanel",
			size = UDim2.new(1, -24, 0, 128),
			position = UDim2.fromOffset(12, 364),
			color = UiKit.Colors.CardTint,
			radius = 3,
			strokeThickness = 2.4,
			parent = card,
		})
		statsPanel.ZIndex = 26

		local row1 = Instance.new("Frame")
		row1.Size = UDim2.new(1, -16, 0, 28)
		row1.Position = UDim2.fromOffset(8, 10)
		row1.BackgroundTransparency = 1
		row1.ZIndex = 27
		row1.Parent = statsPanel
		local r1Layout = Instance.new("UIListLayout")
		r1Layout.FillDirection = Enum.FillDirection.Horizontal
		r1Layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		r1Layout.VerticalAlignment = Enum.VerticalAlignment.Center
		r1Layout.Padding = UDim.new(0, 8)
		r1Layout.SortOrder = Enum.SortOrder.LayoutOrder
		r1Layout.Parent = row1

		local row2 = Instance.new("Frame")
		row2.Size = UDim2.new(1, -16, 0, 28)
		row2.Position = UDim2.fromOffset(8, 46)
		row2.BackgroundTransparency = 1
		row2.ZIndex = 27
		row2.Parent = statsPanel
		local r2Layout = Instance.new("UIListLayout")
		r2Layout.FillDirection = Enum.FillDirection.Horizontal
		r2Layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		r2Layout.VerticalAlignment = Enum.VerticalAlignment.Center
		r2Layout.Padding = UDim.new(0, 8)
		r2Layout.SortOrder = Enum.SortOrder.LayoutOrder
		r2Layout.Parent = row2

		local ownedCount = 0
		if type(profile.finds) == "table" then
			for _, inst in ipairs(profile.finds) do
				if inst.findId == findDef.id then
					ownedCount += 1
				end
			end
		end

		local ownedLbl = UiKit.makeLabel({
			size = UDim2.new(1, -16, 0, 24),
			position = UDim2.fromOffset(8, 92),
			text = if ownedCount > 0 then string.format("Owned in Bag: %d", ownedCount) else "Discovered in Index",
			color = if ownedCount > 0 then UiKit.Colors.Luck else UiKit.Colors.TextMuted,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 13,
			textStroke = true,
			textStrokeThickness = 1.6,
			parent = statsPanel,
		})
		ownedLbl.ZIndex = 27

		local function updateStats(mutId: string)
			clearChildren(row1)
			clearChildren(row2)

			local rebirths = profile.rebirths or 0
			local oneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(findDef.id, mutId))
			local cps = DrillMath.computeFindCashPerSec(findDef.id, mutId, rebirths)
			local mult = DrillMath.computeFindMultiplier(mutId, rebirths)
			local sellVal = DrillMath.computeFindSellValue(findDef.id, mutId)
			local layerName = if stratumDef then stratumDef.name else findDef.stratumId

			local pOdds = UiKit.makePill({
				height = 26,
				text = rarityDef.name .. " • " .. oneInStr,
				color = rarityDef.color,
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 2,
				textSize = 12,
				textStroke = true,
				paddingX = 10,
				radius = 3,
				parent = row1,
			})
			pOdds.LayoutOrder = 1
			pOdds.ZIndex = 27

			local pLayer = UiKit.makePill({
				height = 26,
				text = "Layer: " .. layerName,
				color = Color3.fromRGB(58, 62, 74),
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 2,
				textSize = 12,
				textStroke = true,
				paddingX = 10,
				radius = 3,
				parent = row1,
			})
			pLayer.LayoutOrder = 2
			pLayer.ZIndex = 27

			local pIncome = UiKit.makePill({
				height = 26,
				text = string.format("+$%s/s (%s)", DrillMath.formatNumber(cps), DrillMath.formatMultiplier(mult)),
				color = UiKit.Colors.CashDark,
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 2,
				textSize = 12,
				textStroke = true,
				paddingX = 10,
				radius = 3,
				parent = row2,
			})
			pIncome.LayoutOrder = 1
			pIncome.ZIndex = 27

			local pSell = UiKit.makePill({
				height = 26,
				text = "Sell: $" .. DrillMath.formatNumber(sellVal),
				color = Color3.fromRGB(162, 92, 42),
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 2,
				textSize = 12,
				textStroke = true,
				paddingX = 10,
				radius = 3,
				parent = row2,
			})
			pSell.LayoutOrder = 2
			pSell.ZIndex = 27
		end

		local mutEntries: { { id: string, label: string } } = {
			{ id = "Normal", label = "Standard" },
			{ id = "Golden", label = "Golden" },
			{ id = "Crystalline", label = "Crystalline" },
			{ id = "Molten", label = "Molten" },
			{ id = "Void", label = "Void" },
		}
		local mutButtons: { [string]: TextButton } = {}

		local function refreshMutButtons()
			for _, mEntry in ipairs(mutEntries) do
				local b = mutButtons[mEntry.id]
				if b then
					local active = (mEntry.id == selectedMut)
					local stroke = b:FindFirstChildOfClass("UIStroke")
					if stroke then
						stroke.Color = if active then Color3.new(1, 1, 1) else UiKit.Colors.Stroke
						stroke.Thickness = if active then 2.8 else 2
					end
				end
			end
		end

		for i, mEntry in ipairs(mutEntries) do
			local mDef = GameConfig.MUTATIONS[mEntry.id] or GameConfig.MUTATIONS.Normal
			local mBtn = UiKit.makeButton({
				name = "Mut_" .. mEntry.id,
				size = UDim2.fromOffset(78, 28),
				text = mEntry.label,
				color = if mEntry.id == "Normal" then Color3.fromRGB(78, 82, 94) else UiKit.darken(mDef.color, 0.25),
				textSize = 11,
				radius = 3,
				strokeThickness = 2,
				parent = mutRow,
			})
			mBtn.LayoutOrder = i
			mBtn.ZIndex = 27
			mutButtons[mEntry.id] = mBtn
			table.insert(showcaseConns, mBtn.Activated:Connect(function()
				if selectedMut ~= mEntry.id then
					selectedMut = mEntry.id
					refreshMutButtons()
					rebuildShowcaseModel(selectedMut)
					updateStats(selectedMut)
				end
			end))
		end

		refreshMutButtons()
		updateStats(selectedMut)

		table.insert(showcaseConns, overlay.Activated:Connect(closeIndexShowcase))
		table.insert(showcaseConns, scClose.Activated:Connect(closeIndexShowcase))

		table.insert(showcaseConns, vp.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				lastDragX = input.Position.X
			end
		end))
		table.insert(showcaseConns, UserInputService.InputChanged:Connect(function(input: InputObject)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local dx = input.Position.X - lastDragX
				lastDragX = input.Position.X
				yaw += dx * 0.012
				if previewModel and previewModel.Parent then
					previewModel:PivotTo(CFrame.Angles(0, yaw, 0) * basePivot)
				end
			end
		end))
		table.insert(showcaseConns, UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end))
		table.insert(showcaseConns, RunService.RenderStepped:Connect(function(dt: number)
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

	local function updateRarityButtonVisuals()
		for _, entry in ipairs(RARITY_SIDEBAR_ORDER) do
			local btn = rarityButtons[entry.id]
			if btn then
				local isActive = selectedIndexRarity == entry.id
				local stroke = btn:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color = if isActive then Color3.new(1, 1, 1) else UiKit.Colors.Stroke
					stroke.Thickness = if isActive then 3.5 else 3
				end
				btn.Text = if isActive then ("▶ " .. entry.label) else entry.label
			end
		end
	end

	local function scrollIndexToTier(rarityId: string)
		local targetHeader = indexTierHeaders[rarityId]
		if not targetHeader or not targetHeader.Parent then
			return
		end
		if indexScrollTween then
			indexScrollTween:Cancel()
			indexScrollTween = nil
		end
		local rawY = targetHeader.AbsolutePosition.Y - body.AbsolutePosition.Y + body.CanvasPosition.Y - 6
		local maxY = math.max(0, body.AbsoluteCanvasSize.Y - body.AbsoluteWindowSize.Y)
		local clampedY = math.clamp(rawY, 0, maxY)
		isJumpingIndexScroll = true
		local tw = TweenService:Create(
			body,
			TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CanvasPosition = Vector2.new(0, clampedY) }
		)
		indexScrollTween = tw
		tw.Completed:Connect(function()
			if indexScrollTween == tw then
				indexScrollTween = nil
				isJumpingIndexScroll = false
			end
		end)
		tw:Play()
	end

	body:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if activeTab ~= "Index" or not backdrop.Visible or isJumpingIndexScroll then
			return
		end
		local bodyTop = body.AbsolutePosition.Y + 48
		local bestTier = RARITY_SIDEBAR_ORDER[1].id
		for _, entry in ipairs(RARITY_SIDEBAR_ORDER) do
			local hdr = indexTierHeaders[entry.id]
			if hdr and hdr.Parent then
				if hdr.AbsolutePosition.Y <= bodyTop then
					bestTier = entry.id
				end
			end
		end
		if bestTier ~= selectedIndexRarity then
			selectedIndexRarity = bestTier
			updateRarityButtonVisuals()
		end
	end)

	for idx, entry in ipairs(RARITY_SIDEBAR_ORDER) do
		local rBtn = UiKit.makeButton({
			name = "Filter_" .. entry.id,
			size = UDim2.fromOffset(122, 40),
			text = entry.label,
			gradient = entry.gradient,
			textSize = 16,
			radius = 3,
			strokeThickness = 2.8,
			parent = raritySidebar,
		})
		rBtn.LayoutOrder = idx
		rBtn.ZIndex = 14
		rarityButtons[entry.id] = rBtn
		rBtn.Activated:Connect(function()
			closeIndexShowcase()
			selectedIndexRarity = entry.id
			updateRarityButtonVisuals()
			if activeTab == "Index" then
				scrollIndexToTier(entry.id)
			end
		end)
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

	local function stopShopPreviews()
		stopMuseumConnections()
		if shopPreviewConn then
			shopPreviewConn:Disconnect()
			shopPreviewConn = nil
		end
		table.clear(shopPreviewEntries)
	end

	backdrop.Destroying:Connect(stopShopPreviews)

	local function close()
		closeIndexShowcase()
		stopShopPreviews()
		if indexScrollTween then
			indexScrollTween:Cancel()
			indexScrollTween = nil
		end
		isJumpingIndexScroll = false
		local wasOpen = backdrop.Visible
		activeTab = nil
		museumLastSig = nil
		backdrop.Visible = false
		raritySidebar.Visible = false
		if wasOpen and actions.onModalVisibilityChanged then
			actions.onModalVisibilityChanged(false)
		end
	end
	closeBtn.Activated:Connect(close)
	backdrop.Activated:Connect(close)

	local BIT_SHOP_WIDTH = 920
	local BIT_SHOP_STD_COLS = 4
	local BIT_SHOP_CARD_H = 134
	local BIT_SHOP_GRID_GAP = 8
	local BIT_SHOP_TOP_ROW_H = 36
	local BIT_SHOP_SECTION_GAP = 7

	local function getBitShopLayoutMetrics(): (number, number, number, number)
		local stdCount = 0
		local spcCount = 0
		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			if bitDef.isSpecial then
				spcCount += 1
			else
				stdCount += 1
			end
		end
		local stdRows = math.max(1, math.ceil(stdCount / BIT_SHOP_STD_COLS))
		local spcCols = if spcCount > 0 then math.min(4, spcCount) else 0
		local spcRows = if spcCount > 0 then math.ceil(spcCount / spcCols) else 0
		local stdH = stdRows * BIT_SHOP_CARD_H + math.max(0, stdRows - 1) * BIT_SHOP_GRID_GAP
		local spcH = if spcRows > 0 then (spcRows * BIT_SHOP_CARD_H + math.max(0, spcRows - 1) * BIT_SHOP_GRID_GAP) else 0
		local bodyInnerH = 5 + BIT_SHOP_TOP_ROW_H + BIT_SHOP_SECTION_GAP + stdH + (if spcH > 0 then (BIT_SHOP_SECTION_GAP + spcH) else 0) + 6
		local totalH = 68 + bodyInnerH + 4
		return BIT_SHOP_WIDTH, totalH, stdH, spcH
	end

	local function applyModalResponsiveLayout(vp: Vector2?)
		local size = vp or UiKit.getViewportSize()
		local topInset = UiKit.getSafeTopInset()
		local showIndexRail = (activeTab == "Index")
		local isNarrow = size.X < 640
		local availH = math.max(220, (size.Y - topInset - 18) * 0.88)

		if showIndexRail then
			shell.Size = UDim2.fromOffset(470, 490)
			local combinedW = 470 + 10 + 124
			local availW = size.X * (if isNarrow then 0.94 else 0.76)
			local s = math.clamp(math.min(availW / combinedW, availH / 490), 0.46, 1.08)
			targetModalScale = s
			shellScale.Scale = s
			-- Center [Index Window + right RaritySidebar] mathematically dead-center on any aspect ratio
			shell.Position = UDim2.new(0.5, -math.floor(67 * s), 0.5, math.floor(topInset * 0.2))
		elseif activeTab == "BitShop" then
			local shopW, shopH = getBitShopLayoutMetrics()
			shell.Size = UDim2.fromOffset(shopW, shopH)
			local availW = size.X * (if isNarrow then 0.96 else 0.92)
			local shopAvailH = math.max(220, (size.Y - topInset - 14) * 0.90)
			local s = math.clamp(math.min(availW / shopW, shopAvailH / shopH), 0.38, 1.12)
			targetModalScale = s
			shellScale.Scale = s
			shell.Position = UDim2.new(0.5, 0, 0.5, math.floor(topInset * 0.2))
		elseif activeTab == "Museum" then
			local musW, musH = 820, 515
			shell.Size = UDim2.fromOffset(musW, musH)
			local availW = size.X * (if isNarrow then 0.96 else 0.88)
			local musAvailH = math.max(220, (size.Y - topInset - 14) * 0.90)
			local s = math.clamp(math.min(availW / musW, musAvailH / musH), 0.38, 1.12)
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

		local showIndexRail = (tabId == "Index")
		local isBitShop = (tabId == "BitShop")
		local isMuseum = (tabId == "Museum")
		raritySidebar.Visible = showIndexRail
		if isBitShop or isMuseum then
			body.ScrollingEnabled = false
			body.ScrollBarThickness = 0
			body.AutomaticCanvasSize = Enum.AutomaticSize.None
			body.CanvasSize = UDim2.new(0, 0, 0, 0)
			body.CanvasPosition = Vector2.zero
			if isBitShop then
				bodyPadding.PaddingTop = UDim.new(0, 5)
				bodyPadding.PaddingRight = UDim.new(0, 5)
				bodyPadding.PaddingBottom = UDim.new(0, 6)
				bodyPadding.PaddingLeft = UDim.new(0, 5)
				layout.Padding = UDim.new(0, BIT_SHOP_SECTION_GAP)
			else
				bodyPadding.PaddingTop = UDim.new(0, 6)
				bodyPadding.PaddingRight = UDim.new(0, 6)
				bodyPadding.PaddingBottom = UDim.new(0, 6)
				bodyPadding.PaddingLeft = UDim.new(0, 6)
				layout.Padding = UDim.new(0, 8)
			end
		else
			body.ScrollingEnabled = true
			body.ScrollBarThickness = 6
			body.AutomaticCanvasSize = Enum.AutomaticSize.Y
			body.CanvasSize = UDim2.new()
			bodyPadding.PaddingTop = UDim.new(0, 6)
			bodyPadding.PaddingRight = UDim.new(0, 8)
			bodyPadding.PaddingBottom = UDim.new(0, 10)
			bodyPadding.PaddingLeft = UDim.new(0, 4)
			layout.Padding = UDim.new(0, 9)
		end
		applyModalResponsiveLayout()
	end

	-- =========================================================================
	-- 1. BUY / DRILL BIT SHOP
	-- =========================================================================
	local function renderBitShop(state: { [string]: any })
		local profile = state.profile
		local shop = state.shop or { stock = {}, secondsLeft = 0 }
		setHeader("BitShop", "Buy Bits", "Restock " .. formatTimer(shop.secondsLeft or 0))

		local autoBestOn = profile.autoEquipBestBit ~= false
		local inStockCount = 0
		local totalLimited = 0
		local hasHighTierStock = false
		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			if not bitDef.infinite then
				totalLimited += 1
				local sc = (shop.stock and shop.stock[bitDef.id]) or 0
				if sc > 0 then
					inStockCount += 1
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
			size = UDim2.new(1, -244, 1, 0),
			position = UDim2.fromOffset(8, 0),
			text = if hasHighTierStock
				then string.format("%d/%d In Stock • High-Tier!", inStockCount, totalLimited)
				else string.format("%d/%d In Stock • Restocks 4:00", inStockCount, totalLimited),
			color = if hasHighTierStock then UiKit.Colors.Gold else UiKit.Colors.TextMuted,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 12,
			alignX = Enum.TextXAlignment.Left,
			textStroke = hasHighTierStock,
			textStrokeThickness = 1.6,
			truncate = true,
			parent = topRow,
		})
		local autoBestBtn = UiKit.makeButton({
			name = "AutoBestBtn",
			size = UDim2.fromOffset(116, 26),
			position = UDim2.new(1, -124, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			text = if autoBestOn then "Auto-Best: ON" else "Auto-Best: OFF",
			gradient = if autoBestOn then UiKit.Gradients.Green else UiKit.Gradients.Grey,
			textSize = 10,
			radius = 3,
			strokeThickness = 2.2,
			parent = topRow,
		})
		autoBestBtn.Activated:Connect(function()
			actions.meta({ action = "ToggleAutoEquipBestBit" })
		end)
		local restockBtn = UiKit.makeButton({
			size = UDim2.fromOffset(112, 26),
			position = UDim2.new(1, -6, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			text = "Restock Now",
			gradient = UiKit.Gradients.Purple,
			textSize = 11,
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

		local function buildBitCard(parent: Instance, bitDef: GameConfig.DrillBitDef, isSpecialRow: boolean)
			local stockCount = (shop.stock and shop.stock[bitDef.id]) or 0
			local owned = if bitDef.infinite then 999 else (profile.bits[bitDef.id] or 0)
			local isEquipped = profile.equippedBitId == bitDef.id
			local isSoldOut = (not bitDef.infinite) and stockCount == 0
			local isInStockLimited = (not bitDef.infinite) and stockCount > 0
			local isHighTier = bitDef.order >= 5 or bitDef.isSpecial == true
			local isMythicTier = bitDef.order >= 8 or bitDef.isSpecial == true

			local cardBg: Color3
			local cardStroke: Color3
			local cardStrokeW: number
			local vpTransparency: number

			if isEquipped then
				cardBg = Color3.fromRGB(44, 86, 54):Lerp(bitDef.color, 0.10)
				cardStroke = UiKit.Colors.Cash
				cardStrokeW = 3.2
				vpTransparency = 0
			elseif isSoldOut then
				cardBg = Color3.fromRGB(36, 38, 44):Lerp(bitDef.color, 0.04)
				cardStroke = Color3.fromRGB(28, 30, 36)
				cardStrokeW = 2.0
				vpTransparency = if owned > 0 then 0.18 else 0.45
			elseif isInStockLimited then
				cardBg = Color3.fromRGB(48, 54, 66):Lerp(
					bitDef.color,
					if isMythicTier then 0.28 elseif isHighTier then 0.22 else 0.14
				)
				cardStroke = if bitDef.isSpecial
					then bitDef.accentColor
					elseif isMythicTier then Color3.fromRGB(220, 125, 255)
					elseif isHighTier then UiKit.Colors.Gold
					else UiKit.Colors.Cash
				cardStrokeW = if isMythicTier then 3.2 elseif isHighTier then 3.0 else 2.6
				vpTransparency = 0
			else
				cardBg = Color3.fromRGB(46, 50, 58)
				cardStroke = UiKit.Colors.Stroke
				cardStrokeW = 2.2
				vpTransparency = 0
			end

			local card = UiKit.makeFrame({
				name = "BitRow_" .. bitDef.id,
				size = UDim2.fromOffset(210, BIT_SHOP_CARD_H),
				color = cardBg,
				radius = 4,
				strokeColor = cardStroke,
				strokeThickness = cardStrokeW,
				parent = parent,
			})
			card.ClipsDescendants = false
			card.LayoutOrder = bitDef.order

			-- Top strip: Tier + Owned tag on left, Stock status on right
			local topLeft = Instance.new("Frame")
			topLeft.Name = "TopLeft"
			topLeft.Size = UDim2.new(0.52, -6, 0, 18)
			topLeft.Position = UDim2.fromOffset(6, 5)
			topLeft.BackgroundTransparency = 1
			topLeft.ClipsDescendants = true
			topLeft.Parent = card

			local topLeftLayout = Instance.new("UIListLayout")
			topLeftLayout.FillDirection = Enum.FillDirection.Horizontal
			topLeftLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			topLeftLayout.SortOrder = Enum.SortOrder.LayoutOrder
			topLeftLayout.Padding = UDim.new(0, 5)
			topLeftLayout.Parent = topLeft

			local tierLabelText = if bitDef.isSpecial
				then "SPC"
				else ("T" .. bitDef.order)
			local tierLabelColor = if bitDef.isSpecial
				then bitDef.accentColor
				elseif bitDef.order >= 8 then Color3.fromRGB(228, 140, 255)
				elseif bitDef.order >= 6 then UiKit.Colors.Gold
				elseif bitDef.order >= 4 then Color3.fromRGB(110, 232, 255)
				else Color3.fromRGB(190, 198, 212)

			local tierTag = UiKit.makeLabel({
				name = "TierTag",
				size = UDim2.fromOffset(0, 18),
				text = tierLabelText,
				color = tierLabelColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 11,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 1.8,
				parent = topLeft,
			})
			tierTag.AutomaticSize = Enum.AutomaticSize.X
			tierTag.LayoutOrder = 1

			local ownedText = if isEquipped
				then "EQUIP"
				elseif bitDef.infinite then ""
				elseif owned > 0 then ("x" .. owned)
				else ""
			if ownedText ~= "" then
				local ownedLbl = UiKit.makeLabel({
					name = "OwnedTag",
					size = UDim2.fromOffset(0, 18),
					text = ownedText,
					color = if isEquipped then UiKit.Colors.Cash else UiKit.Colors.Luck,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 10,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.6,
					parent = topLeft,
				})
				ownedLbl.AutomaticSize = Enum.AutomaticSize.X
				ownedLbl.LayoutOrder = 2
			end

			local stockText = if bitDef.infinite
				then "Inf"
				elseif stockCount > 0 then ("Stock: " .. stockCount)
				else "Sold Out"
			local stockColor = if bitDef.infinite
				then Color3.fromRGB(145, 235, 170)
				elseif isInStockLimited and (isHighTier or bitDef.isSpecial) then UiKit.Colors.Gold
				elseif isInStockLimited then UiKit.Colors.Cash
				else UiKit.Colors.Danger

			UiKit.makeLabel({
				name = "StockLabel",
				size = UDim2.new(0.48, -6, 0, 18),
				position = UDim2.new(1, -6, 0, 5),
				anchorPoint = Vector2.new(1, 0),
				text = stockText,
				color = stockColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 11,
				alignX = Enum.TextXAlignment.Right,
				textStroke = true,
				textStrokeThickness = 1.8,
				truncate = true,
				parent = card,
			})

			-- Left: 58x58 3D ViewportFrame using shared camera distance
			local vp = Instance.new("ViewportFrame")
			vp.Name = "BitViewport"
			vp.Size = UDim2.fromOffset(58, 58)
			vp.Position = UDim2.fromOffset(6, 26)
			vp.BackgroundColor3 = Color3.fromRGB(28, 32, 40):Lerp(
				bitDef.color,
				if isSoldOut and owned == 0 then 0.08 else (0.14 + math.min(bitDef.order, 10) * 0.018)
			)
			vp.Ambient = Color3.fromRGB(205, 210, 222)
			vp.LightColor = Color3.fromRGB(255, 250, 240)
			vp.LightDirection = Vector3.new(-1, -1.2, -1)
			vp.ImageTransparency = vpTransparency
			vp.Parent = card
			UiKit.addCorner(vp, 4)
			UiKit.addStroke(
				vp,
				if isMythicTier or isEquipped then 2.4 else 1.8,
				if isEquipped then UiKit.Colors.Cash elseif isHighTier and not isSoldOut then bitDef.color else UiKit.Colors.Stroke
			)

			local vpCam = Instance.new("Camera")
			vpCam.FieldOfView = 42
			vpCam.CFrame = CFrame.lookAt(Vector3.new(0, -0.35, 13.4), Vector3.new(0, -0.55, 0))
			vpCam.Parent = vp
			vp.CurrentCamera = vpCam

			local baseTilt = CFrame.Angles(math.rad(14), 0, math.rad(-20))
			local bitModel = ModelFactory.buildDrillBitModel(bitDef.id, CFrame.new(), {
				previewMode = true,
				includeVfx = false,
			})
			bitModel.Parent = vp
			bitModel:PivotTo(baseTilt)
			table.insert(shopPreviewEntries, {
				model = bitModel,
				baseTilt = baseTilt,
				phase = bitDef.order * 0.7,
			})

			-- Right of viewport: Name + Compact Stats
			local infoX = 70
			local nameColor = if isSoldOut and owned == 0 then UiKit.Colors.TextMuted else UiKit.Colors.TextOnColor
			local statsColor = if isSoldOut and owned == 0 then Color3.fromRGB(150, 158, 172) else Color3.fromRGB(165, 232, 255)

			if isSpecialRow then
				UiKit.makeLabel({
					name = "BitName",
					size = UDim2.new(1, -(infoX + 6), 0, 20),
					position = UDim2.fromOffset(infoX, 26),
					text = bitDef.name,
					color = nameColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 13,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.8,
					truncate = true,
					parent = card,
				})

				local statsText = string.format(
					"x%.1f Luck • x%.2f Depth • +%d%% Mut",
					bitDef.luckMult,
					bitDef.depthMult,
					math.floor(bitDef.mutationBonus * 100)
				)
				UiKit.makeLabel({
					name = "StatsLine",
					size = UDim2.new(1, -(infoX + 6), 0, 16),
					position = UDim2.fromOffset(infoX, 48),
					text = statsText,
					color = statsColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 11,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.5,
					truncate = true,
					parent = card,
				})

				local perkText = bitDef.specialTag or bitDef.description
				local perkColor = if isSoldOut and owned == 0
					then UiKit.darken(bitDef.accentColor, 0.35)
					else bitDef.accentColor
				UiKit.makeLabel({
					name = "SpecialTagLine",
					size = UDim2.new(1, -(infoX + 6), 0, 18),
					position = UDim2.fromOffset(infoX, 66),
					text = perkText,
					color = perkColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 11,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.6,
					truncate = true,
					parent = card,
				})
			else
				UiKit.makeLabel({
					name = "BitName",
					size = UDim2.new(1, -(infoX + 6), 0, 29),
					position = UDim2.fromOffset(infoX, 24),
					text = bitDef.name,
					color = nameColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 12,
					alignX = Enum.TextXAlignment.Left,
					alignY = Enum.TextYAlignment.Center,
					textStroke = true,
					textStrokeThickness = 1.8,
					truncate = true,
					parent = card,
				})

				local statsLine1 = string.format("x%.1f Luck • x%.2f Depth", bitDef.luckMult, bitDef.depthMult)
				UiKit.makeLabel({
					name = "StatsLine1",
					size = UDim2.new(1, -(infoX + 6), 0, 15),
					position = UDim2.fromOffset(infoX, 54),
					text = statsLine1,
					color = statsColor,
					fontFace = UiKit.Fonts.Heavy,
					textSize = 10,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.4,
					truncate = true,
					parent = card,
				})

				local statsLine2 = if bitDef.mutationBonus > 0
					then string.format("+%d%% Mutation", math.floor(bitDef.mutationBonus * 100))
					else "Free Unlimited Starter"
				local statsLine2Color = if bitDef.mutationBonus > 0
					then (if isSoldOut and owned == 0 then Color3.fromRGB(165, 145, 200) else Color3.fromRGB(224, 170, 255))
					else (if isEquipped then Color3.fromRGB(190, 255, 200) else UiKit.Colors.TextMuted)
				UiKit.makeLabel({
					name = "StatsLine2",
					size = UDim2.new(1, -(infoX + 6), 0, 15),
					position = UDim2.fromOffset(infoX, 70),
					text = statsLine2,
					color = statsLine2Color,
					fontFace = UiKit.Fonts.ExtraBold,
					textSize = 10,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.4,
					truncate = true,
					parent = card,
				})
			end

			-- Bottom ActionBox (Equip / Buy / Sold Out)
			local actionBox = Instance.new("Frame")
			actionBox.Name = "ActionBox"
			actionBox.Size = UDim2.new(1, -12, 0, 34)
			actionBox.Position = UDim2.fromOffset(6, 94)
			actionBox.BackgroundTransparency = 1
			actionBox.Parent = card

			if bitDef.infinite then
				if isEquipped then
					UiKit.makeLabel({
						size = UDim2.fromScale(1, 1),
						text = "ACTIVE BIT",
						color = UiKit.Colors.Cash,
						fontFace = UiKit.Fonts.Heavy,
						textSize = 13,
						textStroke = true,
						textStrokeThickness = 2.0,
						parent = actionBox,
					})
				else
					local eqBtn = UiKit.makeButton({
						size = UDim2.fromScale(1, 1),
						text = "Equip",
						gradient = UiKit.Gradients.Cyan,
						textSize = 13,
						radius = 3,
						strokeThickness = 2.2,
						parent = actionBox,
					})
					eqBtn.Activated:Connect(function()
						actions.selectBit(bitDef.id)
					end)
				end
			else
				local hasEquipBtn = owned > 0 and not isEquipped
				if hasEquipBtn then
					local eqBtn = UiKit.makeButton({
						size = UDim2.new(0.42, -2, 1, 0),
						position = UDim2.fromScale(0, 0),
						text = "Equip",
						gradient = UiKit.Gradients.Cyan,
						textSize = 12,
						radius = 3,
						strokeThickness = 2.2,
						parent = actionBox,
					})
					eqBtn.Activated:Connect(function()
						actions.selectBit(bitDef.id)
					end)
				end

				local canBuy = stockCount > 0 and profile.cash >= bitDef.cost
				local buyBtn = UiKit.makeButton({
					size = if hasEquipBtn then UDim2.new(0.58, -2, 1, 0) else UDim2.fromScale(1, 1),
					position = UDim2.fromScale(1, 0),
					anchorPoint = Vector2.new(1, 0),
					text = if stockCount == 0
						then "Sold Out"
						elseif hasEquipBtn then ("$" .. DrillMath.formatNumber(bitDef.cost))
						else ("Buy $" .. DrillMath.formatNumber(bitDef.cost)),
					gradient = if canBuy then UiKit.Gradients.Green else UiKit.Gradients.Grey,
					textSize = if hasEquipBtn then 12 else 13,
					radius = 3,
					strokeThickness = 2.2,
					parent = actionBox,
				})
				buyBtn.Activated:Connect(function()
					actions.buyBit(bitDef.id, 1)
				end)
			end
		end

		local _, _, stdH, spcH = getBitShopLayoutMetrics()

		local standardGrid = Instance.new("Frame")
		standardGrid.Name = "StandardBitGrid"
		standardGrid.Size = UDim2.new(1, 0, 0, stdH)
		standardGrid.BackgroundTransparency = 1
		standardGrid.LayoutOrder = 2
		standardGrid.Parent = body

		local stdGridLayout = Instance.new("UIGridLayout")
		stdGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		stdGridLayout.CellSize = UDim2.new(
			1 / BIT_SHOP_STD_COLS,
			-math.ceil((BIT_SHOP_STD_COLS - 1) * BIT_SHOP_GRID_GAP / BIT_SHOP_STD_COLS),
			0,
			BIT_SHOP_CARD_H
		)
		stdGridLayout.CellPadding = UDim2.fromOffset(BIT_SHOP_GRID_GAP, BIT_SHOP_GRID_GAP)
		stdGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
		stdGridLayout.Parent = standardGrid

		for _, bitDef in ipairs(standardBits) do
			buildBitCard(standardGrid, bitDef, false)
		end

		if #specialBits > 0 then
			local spcCols = math.min(4, #specialBits)
			local specialGrid = Instance.new("Frame")
			specialGrid.Name = "SpecialBitGrid"
			specialGrid.Size = UDim2.new(1, 0, 0, spcH)
			specialGrid.BackgroundTransparency = 1
			specialGrid.LayoutOrder = 3
			specialGrid.Parent = body

			local spcGridLayout = Instance.new("UIGridLayout")
			spcGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			spcGridLayout.CellSize = UDim2.new(
				1 / spcCols,
				-math.ceil((spcCols - 1) * BIT_SHOP_GRID_GAP / spcCols),
				0,
				BIT_SHOP_CARD_H
			)
			spcGridLayout.CellPadding = UDim2.fromOffset(BIT_SHOP_GRID_GAP, BIT_SHOP_GRID_GAP)
			spcGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
			spcGridLayout.Parent = specialGrid

			for _, bitDef in ipairs(specialBits) do
				buildBitCard(specialGrid, bitDef, true)
			end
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

			-- Large Spinning 3D Preview Stage
			local stage = UiKit.makeFrame({
				name = "PreviewStage",
				size = UDim2.new(1, 0, 0, 148),
				position = UDim2.fromOffset(0, 30),
				color = rarityDef.color,
				transparency = 0.72,
				radius = 4,
				strokeColor = rarityDef.color,
				strokeThickness = 2.6,
				parent = inner,
			})

			local vp = Instance.new("ViewportFrame")
			vp.Name = "InspectorViewport"
			vp.Size = UDim2.new(1, -6, 1, -6)
			vp.Position = UDim2.fromScale(0.5, 0.5)
			vp.AnchorPoint = Vector2.new(0.5, 0.5)
			vp.BackgroundColor3 = Color3.fromRGB(32, 34, 42)
			vp.BorderSizePixel = 0
			vp.Parent = stage
			UiKit.addCorner(vp, 3)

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

			-- Item Name
			UiKit.makeLabel({
				name = "ItemName",
				size = UDim2.new(1, 0, 0, 36),
				position = UDim2.fromOffset(0, 182),
				text = if findDef then findDef.name else item.findId,
				color = UiKit.Colors.TextOnColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 17,
				textStroke = true,
				textStrokeThickness = 2.2,
				truncate = true,
				parent = inner,
			})

			-- Earnings + Rarity row
			local midRow = Instance.new("Frame")
			midRow.Size = UDim2.new(1, 0, 0, 24)
			midRow.Position = UDim2.fromOffset(0, 220)
			midRow.BackgroundTransparency = 1
			midRow.Parent = inner

			local midLayout = Instance.new("UIListLayout")
			midLayout.FillDirection = Enum.FillDirection.Horizontal
			midLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			midLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			midLayout.SortOrder = Enum.SortOrder.LayoutOrder
			midLayout.Padding = UDim.new(0, 6)
			midLayout.Parent = midRow

			makeSolidPill(midRow, rarityDef.name, rarityDef.color, 11, 22).LayoutOrder = 1
			makeSolidPill(midRow, "+$" .. DrillMath.formatNumber(cps) .. "/s", UiKit.Colors.CashDark, 12, 22).LayoutOrder = 2

			-- Compact Stats Pills (1 in X, Mutation, Size/Weight)
			local statsRow = Instance.new("Frame")
			statsRow.Size = UDim2.new(1, 0, 0, 22)
			statsRow.Position = UDim2.fromOffset(0, 248)
			statsRow.BackgroundTransparency = 1
			statsRow.Parent = inner

			local statsLayout = Instance.new("UIListLayout")
			statsLayout.FillDirection = Enum.FillDirection.Horizontal
			statsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			statsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
			statsLayout.Padding = UDim.new(0, 5)
			statsLayout.Parent = statsRow

			local baseOneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(item.findId, item.mutationId, sizeId))
			makeSolidPill(statsRow, baseOneInStr, Color3.fromRGB(58, 62, 74), 10, 20).LayoutOrder = 1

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
					position = UDim2.new(0, 0, 1, -22),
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
					size = UDim2.new(1, 0, 0, 18),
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
					size = UDim2.new(1, 0, 0, 42),
					position = UDim2.new(0, 0, 1, -44),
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
				bottomRow.Size = UDim2.new(1, 0, 0, 38)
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

					local defaultStrokeColor = if placedSlot
						then UiKit.Colors.Cash
						elseif hotbarSlot then Color3.fromRGB(255, 196, 40)
						else rarityDef.color
					local defaultStrokeThick = if placedSlot or hotbarSlot then 2.6 else 2.2

					local tile = Instance.new("TextButton")
					tile.Name = "BagTile_" .. idx
					tile.Size = UDim2.fromOffset(104, 102)
					tile.BackgroundColor3 = rarityDef.color:Lerp(Color3.fromRGB(28, 30, 38), 0.72)
					tile.Text = ""
					tile.AutoButtonColor = false
					tile.BorderSizePixel = 0
					tile.LayoutOrder = idx
					tile.ClipsDescendants = true
					tile.Parent = gridScroll
					UiKit.addCorner(tile, 4)
					local tileStroke = UiKit.addStroke(
						tile,
						if isSelected then 3.2 else defaultStrokeThick,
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

						tile.BackgroundColor3 = rarityDef.color:Lerp(Color3.fromRGB(28, 34, 34), 0.70)
						local tileStroke = UiKit.addStroke(
							tile,
							if isSelected then 3.2 else 2.6,
							if isSelected then UiKit.Colors.Gold else UiKit.Colors.Cash
						)
						tileStrokesByUid[fInst.uid] = {
							stroke = tileStroke,
							defaultColor = UiKit.Colors.Cash,
							defaultThick = 2.6,
						}

						local vp = Instance.new("ViewportFrame")
						vp.Name = "Stand3D"
						vp.Size = UDim2.new(1, -10, 1, -26)
						vp.Position = UDim2.new(0.5, 0, 0, 4)
						vp.AnchorPoint = Vector2.new(0.5, 0)
						vp.BackgroundTransparency = 1
						vp.BorderSizePixel = 0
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
	-- 3. UPGRADES / QUARRY BOULDERS
	-- =========================================================================
	local function renderQuarry(state: { [string]: any })
		local profile = state.profile
		local activeTier = profile.equippedRigTier or profile.rigTier or 1
		setHeader("Quarry", "Upgrades", string.format("Active T%d • Unlocked %d/%d", activeTier, profile.rigTier, #GameConfig.RIG_TIERS))

		for _, rigDef in ipairs(GameConfig.RIG_TIERS) do
			local owned = profile.rigTier >= rigDef.tier
			local isEquipped = owned and (activeTier == rigDef.tier)
			local isNext = profile.rigTier + 1 == rigDef.tier
			local card = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 82),
				color = if isEquipped then Color3.fromRGB(54, 86, 58) elseif owned then Color3.fromRGB(46, 60, 74) else UiKit.Colors.CardBg,
				radius = 3,
				strokeColor = if isEquipped then UiKit.Colors.Cash elseif isNext then UiKit.Colors.Gold elseif owned then UiKit.Colors.Blue else UiKit.Colors.Stroke,
				strokeThickness = if isEquipped or isNext then 3 else 2.5,
				parent = body,
			})

			local boulderBadge = UiKit.makeFrame({
				size = UDim2.fromOffset(52, 52),
				position = UDim2.fromOffset(14, 15),
				color = rigDef.color,
				radius = 3,
				strokeThickness = 2.5,
				gloss = true,
				parent = card,
			})
			UiKit.makeLabel({
				size = UDim2.fromScale(1, 1),
				text = "T" .. rigDef.tier,
				color = UiKit.Colors.TextOnColor,
				textSize = 18,
				textStroke = true,
				textStrokeThickness = 2.2,
				parent = boulderBadge,
			})

			UiKit.makeLabel({
				size = UDim2.new(1, -250, 0, 26),
				position = UDim2.fromOffset(78, 12),
				text = rigDef.name,
				color = UiKit.Colors.TextOnColor,
				textSize = 18,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.2,
				parent = card,
			})
			local minPower = rigDef.minPower or 0
			local hasPower = (profile.power or 0) >= minPower

			local pillRow = Instance.new("Frame")
			pillRow.Size = UDim2.new(1, -245, 0, 24)
			pillRow.Position = UDim2.fromOffset(78, 44)
			pillRow.BackgroundTransparency = 1
			pillRow.BorderSizePixel = 0
			pillRow.Parent = card

			local pillLayout = Instance.new("UIListLayout")
			pillLayout.FillDirection = Enum.FillDirection.Horizontal
			pillLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			pillLayout.Padding = UDim.new(0, 6)
			pillLayout.Parent = pillRow

			UiKit.makePill({
				height = 24,
				text = string.format("+%s Power/sec", DrillMath.formatNumber(rigDef.powerPerSec)),
				color = UiKit.Colors.PowerDark,
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 1.8,
				textSize = 12,
				textStroke = true,
				paddingX = 10,
				radius = 2,
				parent = pillRow,
			})
			if minPower > 0 and not owned then
				UiKit.makePill({
					height = 24,
					text = string.format("Req: %s Pwr", DrillMath.formatNumber(minPower)),
					color = if hasPower then Color3.fromRGB(48, 140, 76) else Color3.fromRGB(150, 52, 58),
					textColor = UiKit.Colors.TextOnColor,
					strokeThickness = 1.8,
					textSize = 12,
					textStroke = true,
					paddingX = 10,
					radius = 2,
					parent = pillRow,
				})
			end

			local btnText = if isEquipped
				then "EQUIPPED"
				elseif owned then "EQUIP"
				elseif isNext and not hasPower then ("NEED " .. DrillMath.formatNumber(minPower) .. " PWR")
				else ("$" .. DrillMath.formatNumber(rigDef.cost))
			local canBuy = isNext and hasPower and (profile.cash or 0) >= rigDef.cost
			local btnGrad = if isEquipped
				then UiKit.Gradients.Green
				elseif owned then UiKit.Gradients.Blue
				elseif canBuy then UiKit.Gradients.Orange
				else UiKit.Gradients.Grey

			local btn = UiKit.makeButton({
				size = UDim2.fromOffset(150, 44),
				position = UDim2.new(1, -14, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = btnText,
				gradient = btnGrad,
				textSize = 16,
				radius = 3,
				strokeThickness = 2.6,
				parent = card,
			})
			btn.Activated:Connect(function()
				if owned and not isEquipped then
					actions.equipRig(rigDef.tier)
				elseif isNext then
					actions.buyRig()
				end
			end)
		end
	end

	-- =========================================================================
	-- 4. INDEX (Full scrollable codex separated into Common → Secret tier sections,
	--    with right-side rarity buttons jumping smoothly to each tier!)
	-- =========================================================================
	local function renderIndex(state: { [string]: any })
		local profile = state.profile
		local uniqueCount = state.uniqueIndexCount or 0
		local totalFinds = #GameConfig.FINDS
		local bonus = DrillMath.getIndexLuckBonus(uniqueCount)
		setHeader("Index", "Index", string.format("%d/%d (+%d%% Luck)", uniqueCount, totalFinds, math.floor(bonus * 100)))
		updateRarityButtonVisuals()
		table.clear(indexTierHeaders)

		local sectionOrder = 1
		for _, tierEntry in ipairs(RARITY_SIDEBAR_ORDER) do
			local rarityId = tierEntry.id
			local tierFinds: { GameConfig.FindDef } = {}
			local tierFoundCount = 0
			for _, findDef in ipairs(GameConfig.FINDS) do
				if findDef.rarity == rarityId then
					table.insert(tierFinds, findDef)
					if profile.discovered[findDef.id] == true then
						tierFoundCount += 1
					end
				end
			end

			if #tierFinds == 0 then
				continue
			end

			table.sort(tierFinds, function(a: GameConfig.FindDef, b: GameConfig.FindDef)
				local oneInA = DrillMath.computeBaseOneIn(a.id, "Normal")
				local oneInB = DrillMath.computeBaseOneIn(b.id, "Normal")
				if oneInA ~= oneInB then
					return oneInA < oneInB
				end
				return a.baseCashPerSec < b.baseCashPerSec
			end)

			local isSecretTier = rarityId == "Secret"
			local rarityDef = GameConfig.RARITIES[rarityId] or GameConfig.RARITIES.Common

			-- Tier Section Header & Progress Banner
			local tierCard = UiKit.makeFrame({
				name = "TierHeader_" .. rarityId,
				size = UDim2.new(1, 0, 0, 56),
				color = if isSecretTier then Color3.fromRGB(16, 24, 30) else Color3.fromRGB(48, 48, 54),
				transparency = if isSecretTier then 0.04 else 0.10,
				radius = 2,
				strokeColor = rarityDef.color,
				strokeThickness = if isSecretTier then 3.0 else 2.6,
				parent = body,
			})
			tierCard.LayoutOrder = sectionOrder
			sectionOrder += 1
			indexTierHeaders[rarityId] = tierCard

			UiKit.makeLabel({
				size = UDim2.new(0.55, -12, 0, 24),
				position = UDim2.fromOffset(12, 4),
				text = string.upper(rarityDef.name) .. " TIER",
				color = rarityDef.color,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 16,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2,
				parent = tierCard,
			})
			UiKit.makeLabel({
				size = UDim2.new(0.45, -12, 0, 24),
				position = UDim2.new(1, -12, 0, 4),
				anchorPoint = Vector2.new(1, 0),
				text = string.format("%d / %d Discovered", tierFoundCount, #tierFinds),
				color = UiKit.Colors.TextOnColor,
				fontFace = UiKit.Fonts.Heavy,
				textSize = 13,
				alignX = Enum.TextXAlignment.Right,
				textStroke = true,
				textStrokeThickness = 1.8,
				parent = tierCard,
			})

			local barTrack = UiKit.makeFrame({
				size = UDim2.new(1, -24, 0, 15),
				position = UDim2.fromOffset(12, 32),
				color = Color3.fromRGB(32, 32, 36),
				radius = 2,
				strokeThickness = 2,
				parent = tierCard,
			})
			barTrack.ClipsDescendants = true
			local tierPct = math.clamp(tierFoundCount / math.max(1, #tierFinds), 0, 1)
			if tierPct > 0 then
				UiKit.makeFrame({
					size = UDim2.fromScale(tierPct, 1),
					gradient = tierEntry.gradient,
					stroke = false,
					parent = barTrack,
				})
			end

			-- Dedicated Grid for this tier's finds
			local gridHolder = Instance.new("Frame")
			gridHolder.Name = "TierGrid_" .. rarityId
			gridHolder.Size = UDim2.new(1, 0, 0, 0)
			gridHolder.AutomaticSize = Enum.AutomaticSize.Y
			gridHolder.BackgroundTransparency = 1
			gridHolder.LayoutOrder = sectionOrder
			sectionOrder += 1
			gridHolder.Parent = body

			local grid = Instance.new("UIGridLayout")
			grid.CellSize = UDim2.new(0.333, -7, 0, 140)
			grid.CellPadding = UDim2.fromOffset(10, 10)
			grid.SortOrder = Enum.SortOrder.LayoutOrder
			grid.Parent = gridHolder

			for idx, findDef in ipairs(tierFinds) do
				local found = profile.discovered[findDef.id] == true
				local isSecretMystery = isSecretTier and not found

				-- Crisp white square slot (or shadowy obsidian card for undiscovered Secrets)
				local tile = UiKit.makeFrame({
					size = UDim2.fromOffset(128, 140),
					color = if isSecretMystery
						then Color3.fromRGB(20, 26, 34)
						elseif found then Color3.fromRGB(255, 255, 255)
						else Color3.fromRGB(224, 224, 228),
					radius = 2,
					strokeColor = if isSecretMystery then Color3.fromRGB(36, 152, 146) else UiKit.Colors.Stroke,
					strokeThickness = 2.8,
					parent = gridHolder,
				})
				tile.LayoutOrder = idx
				tile.ClipsDescendants = true

				-- Top rarity strip
				UiKit.makeFrame({
					size = UDim2.new(1, 0, 0, 8),
					color = rarityDef.color,
					stroke = false,
					parent = tile,
				})

				-- 3D ViewportFrame preview for discovered items; mystery '?' box for undiscovered
				if found then
					local vp = Instance.new("ViewportFrame")
					vp.Name = "Preview3D"
					vp.Size = UDim2.fromOffset(82, 64)
					vp.Position = UDim2.new(0.5, 0, 0, 14)
					vp.AnchorPoint = Vector2.new(0.5, 0)
					vp.BackgroundColor3 = if isSecretTier then Color3.fromRGB(16, 24, 30) else Color3.fromRGB(46, 48, 56)
					vp.BorderSizePixel = 0
					vp.Parent = tile
					UiKit.addCorner(vp, 4)
					UiKit.addStroke(vp, 2.2, rarityDef.color)
					ModelFactory.frameModelInViewport(vp, findDef.id, "Normal", math.rad(25))
				else
					local swatch = UiKit.makeFrame({
						size = UDim2.fromOffset(78, 64),
						position = UDim2.new(0.5, 0, 0, 14),
						anchorPoint = Vector2.new(0.5, 0),
						color = if isSecretMystery then Color3.fromRGB(12, 18, 26) else Color3.fromRGB(72, 74, 80),
						radius = 4,
						strokeColor = if isSecretMystery then rarityDef.color else nil,
						strokeThickness = 2.2,
						gloss = false,
						parent = tile,
					})
					UiKit.makeLabel({
						size = UDim2.fromScale(1, 1),
						text = "?",
						color = if isSecretMystery then rarityDef.color else Color3.fromRGB(200, 200, 210),
						textSize = 26,
						textStroke = true,
						textStrokeThickness = 2,
						parent = swatch,
					})
				end

				UiKit.makeLabel({
					size = UDim2.new(1, -10, 0, 22),
					position = UDim2.fromOffset(5, 82),
					text = if found then findDef.name else "???",
					color = if found
						then UiKit.Colors.TextDark
						elseif isSecretMystery then Color3.fromRGB(165, 232, 228)
						else Color3.fromRGB(92, 92, 98),
					fontFace = UiKit.Fonts.Heavy,
					textSize = 13,
					truncate = true,
					parent = tile,
				})

				local oneInStr = if isSecretMystery
					then "???"
					else DrillMath.formatOneIn(DrillMath.computeBaseOneIn(findDef.id, "Normal"))
				UiKit.makeLabel({
					size = UDim2.new(1, -10, 0, 28),
					position = UDim2.fromOffset(5, 104),
					text = string.format("%s • %s\n%s", findDef.rarity, oneInStr, findDef.stratumId),
					color = if found
						then UiKit.darken(rarityDef.color, 0.35)
						elseif isSecretMystery then Color3.fromRGB(110, 206, 200)
						else Color3.fromRGB(108, 108, 114),
					fontFace = UiKit.Fonts.ExtraBold,
					textSize = 10,
					parent = tile,
				})

				if found then
					local tileStroke = tile:FindFirstChildOfClass("UIStroke")
					local inspectBtn = Instance.new("TextButton")
					inspectBtn.Name = "InspectBtn"
					inspectBtn.Size = UDim2.fromScale(1, 1)
					inspectBtn.BackgroundTransparency = 1
					inspectBtn.Text = ""
					inspectBtn.AutoButtonColor = false
					inspectBtn.ZIndex = 12
					inspectBtn.Parent = tile

					inspectBtn.MouseEnter:Connect(function()
						if tileStroke then
							tileStroke.Color = rarityDef.color
							tileStroke.Thickness = 3.4
						end
					end)
					inspectBtn.MouseLeave:Connect(function()
						if tileStroke then
							tileStroke.Color = UiKit.Colors.Stroke
							tileStroke.Thickness = 2.8
						end
					end)
					inspectBtn.Activated:Connect(function()
						openIndexShowcase(findDef, profile)
					end)
				end
			end
		end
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

		if state.isAdmin == true or state.canStartSeason == true then
			local adminHeader = makeSectionHeader(body, "Admin Tools", UiKit.Colors.Coral)
			adminHeader.LayoutOrder = ord
			ord += 1
		end
		if state.isAdmin == true then
			local restock = UiKit.makeButton({
				name = "AdminRestockBtn",
				size = UDim2.fromOffset(154, 36),
				text = "Restock Bit Shop",
				gradient = UiKit.Gradients.Green,
				textSize = 13,
				radius = 3,
				strokeThickness = 2.0,
				parent = body,
			})
			restock.LayoutOrder = ord
			ord += 1
			restock.Activated:Connect(function()
				actions.meta({ action = "AdminRestock" })
			end)
		end

		if state.canStartSeason == true then
			local seasonHeader = makeSectionHeader(body, "Start a Season", UiKit.Colors.Gold)
			seasonHeader.LayoutOrder = ord
			ord += 1
			local seasonButtons = Instance.new("Frame")
			seasonButtons.Name = "AdminSeasonButtons"
			seasonButtons.BackgroundTransparency = 1
			seasonButtons.Size = UDim2.new(1, 0, 0, 82)
			seasonButtons.LayoutOrder = ord
			seasonButtons.Parent = body
			ord += 1

			local grid = Instance.new("UIGridLayout")
			grid.CellSize = UDim2.new(0.5, -4, 0, 37)
			grid.CellPadding = UDim2.fromOffset(8, 8)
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
					text = event.Name,
					gradient = gradients[id] or UiKit.Gradients.Gold,
					textSize = 13,
					radius = 3,
					strokeThickness = 2,
					parent = seasonButtons,
				})
				button.LayoutOrder = index
				button.Activated:Connect(function()
					actions.meta({ action = "AdminStartSeason", seasonId = id })
				end)
			end
		end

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
		if tabName == "Index" then
			selectedIndexRarity = "Common"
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
