--!strict
-- Stud-Simulator modals mimicking the Shop banner cards, Index rarity filter sidebar,
-- and cohesive dark-charcoal + thick black outline styling across all Drop a Drill menus.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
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
	{ id = "Common", label = "Common", gradient = UiKit.Gradients.Grey },
	{ id = "Uncommon", label = "Uncommon", gradient = UiKit.Gradients.Green },
	{ id = "Rare", label = "Rare", gradient = UiKit.Gradients.Blue },
	{ id = "Epic", label = "Epic", gradient = UiKit.Gradients.Purple },
	{ id = "Legendary", label = "Legendary", gradient = UiKit.Gradients.Orange },
	{ id = "Mythic", label = "Mythic", gradient = UiKit.Gradients.Mythic },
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
		font = Enum.Font.GothamBlack,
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
	local targetOfflineScale = UiKit.fitScale(420, 280, 0.90, 0.82, 0.54, 1.08)
	cardScale.Scale = targetOfflineScale * 0.88
	cardScale.Parent = card
	TweenService:Create(cardScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetOfflineScale }):Play()
	UiKit.bindResponsive(card, function(vp: Vector2)
		local s = UiKit.fitScale(420, 280, 0.90, 0.82, 0.54, 1.08, vp)
		targetOfflineScale = s
		cardScale.Scale = s
	end)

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
		font = Enum.Font.GothamBold,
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
		font = Enum.Font.GothamBlack,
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

	UiKit.addPadding(body, 6, 8, 10, 4)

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
	rarityLayout.Padding = UDim.new(0, 8)
	rarityLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rarityLayout.Parent = raritySidebar

	local activeTab: string? = nil
	local activeShopSubTab: string = "Shop"
	local selectedSlot: number = 1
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
		local targetScScale = UiKit.fitScale(440, 506, 0.90, 0.86, 0.48, 1.08)
		cardScale.Scale = targetScScale * 0.82
		cardScale.Parent = card
		TweenService:Create(cardScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetScScale }):Play()
		UiKit.bindResponsive(card, function(vp: Vector2)
			local s = UiKit.fitScale(440, 506, 0.90, 0.86, 0.48, 1.08, vp)
			targetScScale = s
			cardScale.Scale = s
		end)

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
			font = Enum.Font.GothamBlack,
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
			font = Enum.Font.GothamBold,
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
			font = Enum.Font.GothamBold,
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
			font = Enum.Font.GothamBlack,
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
			size = UDim2.fromOffset(122, 44),
			text = entry.label,
			gradient = entry.gradient,
			textSize = 17,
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

	local function stopShopPreviews()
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
		backdrop.Visible = false
		raritySidebar.Visible = false
		if wasOpen and actions.onModalVisibilityChanged then
			actions.onModalVisibilityChanged(false)
		end
	end
	closeBtn.Activated:Connect(close)
	backdrop.Activated:Connect(close)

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
		raritySidebar.Visible = showIndexRail
		layout.Padding = if isBitShop then UDim.new(0, 7) else UDim.new(0, 9)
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
			size = UDim2.new(1, 0, 0, 38),
			color = UiKit.Colors.CardTint,
			radius = 3,
			strokeThickness = 2.4,
			parent = body,
		})
		topRow.LayoutOrder = 1
		UiKit.makeLabel({
			size = UDim2.new(1, -234, 1, 0),
			position = UDim2.fromOffset(8, 0),
			text = if hasHighTierStock
				then string.format("%d/%d In Stock • High-Tier!", inStockCount, totalLimited)
				else string.format("%d/%d In Stock • Restocks 4:00", inStockCount, totalLimited),
			color = if hasHighTierStock then UiKit.Colors.Gold else UiKit.Colors.TextMuted,
			font = Enum.Font.GothamBlack,
			textSize = 11,
			alignX = Enum.TextXAlignment.Left,
			textStroke = hasHighTierStock,
			textStrokeThickness = 1.6,
			truncate = true,
			parent = topRow,
		})
		local autoBestBtn = UiKit.makeButton({
			name = "AutoBestBtn",
			size = UDim2.fromOffset(112, 28),
			position = UDim2.new(1, -118, 0.5, 0),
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
			size = UDim2.fromOffset(106, 28),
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

		-- Clean 1x1 vertical row layout (one wide showcase card per drill bit)
		local bitList = Instance.new("Frame")
		bitList.Name = "BitList"
		bitList.Size = UDim2.new(1, 0, 0, 0)
		bitList.AutomaticSize = Enum.AutomaticSize.Y
		bitList.BackgroundTransparency = 1
		bitList.LayoutOrder = 2
		bitList.Parent = body

		local bitListLayout = Instance.new("UIListLayout")
		bitListLayout.FillDirection = Enum.FillDirection.Vertical
		bitListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		bitListLayout.Padding = UDim.new(0, 8)
		bitListLayout.Parent = bitList

		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			local stockCount = (shop.stock and shop.stock[bitDef.id]) or 0
			local owned = if bitDef.infinite then 999 else (profile.bits[bitDef.id] or 0)
			local isEquipped = profile.equippedBitId == bitDef.id
			local isSoldOut = (not bitDef.infinite) and stockCount == 0
			local isInStockLimited = (not bitDef.infinite) and stockCount > 0
			local isHighTier = bitDef.order >= 5 or bitDef.isSpecial == true
			local isMythicTier = bitDef.order >= 8 or bitDef.isSpecial == true

			local tierTintAlpha = if isSoldOut and owned == 0
				then 0.05
				elseif isMythicTier then 0.22
				elseif isHighTier then 0.16
				elseif bitDef.order >= 3 then 0.10
				else 0.04

			local cardBg = if isEquipped
				then Color3.fromRGB(46, 84, 54):Lerp(bitDef.color, tierTintAlpha * 0.5)
				elseif isSoldOut then Color3.fromRGB(42, 44, 50):Lerp(bitDef.color, tierTintAlpha)
				else Color3.fromRGB(46, 50, 60):Lerp(bitDef.color, tierTintAlpha)

			local cardStroke = if isEquipped
				then UiKit.Colors.Cash
				elseif bitDef.isSpecial then bitDef.accentColor
				elseif isMythicTier then bitDef.color
				elseif isInStockLimited and isHighTier then UiKit.Colors.Gold
				elseif isInStockLimited then UiKit.Colors.Cash
				elseif isSoldOut then Color3.fromRGB(30, 32, 38)
				else UiKit.Colors.Stroke

			local rowStrokeW = if isEquipped
				then 3.2
				elseif isMythicTier then 3.2
				elseif isHighTier then 2.8
				elseif isInStockLimited then 2.6
				else 2.2

			local row = UiKit.makeFrame({
				name = "BitRow_" .. bitDef.id,
				size = UDim2.new(1, 0, 0, 90),
				color = cardBg,
				radius = 4,
				strokeColor = cardStroke,
				strokeThickness = rowStrokeW,
				parent = bitList,
			})
			row.LayoutOrder = bitDef.order

			-- Left: Generous 74x74 3D ViewportFrame using a shared camera distance so higher tiers visibly dwarf lower tiers
			local vp = Instance.new("ViewportFrame")
			vp.Name = "BitViewport"
			vp.Size = UDim2.fromOffset(74, 74)
			vp.Position = UDim2.new(0, 8, 0.5, 0)
			vp.AnchorPoint = Vector2.new(0, 0.5)
			vp.BackgroundColor3 = Color3.fromRGB(28, 32, 40):Lerp(bitDef.color, if isSoldOut and owned == 0 then 0.10 else (0.14 + math.min(bitDef.order, 10) * 0.018))
			vp.Ambient = Color3.fromRGB(205, 210, 222)
			vp.LightColor = Color3.fromRGB(255, 250, 240)
			vp.LightDirection = Vector3.new(-1, -1.2, -1)
			vp.ImageTransparency = if isSoldOut and owned == 0 then 0.30 else 0
			vp.Parent = row
			UiKit.addCorner(vp, 4)
			UiKit.addStroke(
				vp,
				if isMythicTier or isEquipped then 2.6 else 2.0,
				if isEquipped then UiKit.Colors.Cash elseif isHighTier then bitDef.color else UiKit.Colors.Stroke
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

			-- Middle info block (balanced for compact square modal width)
			local infoX = 90
			local rightReserve = 162

			local headerRow = Instance.new("Frame")
			headerRow.Name = "HeaderRow"
			headerRow.Size = UDim2.new(1, -(infoX + rightReserve), 0, 24)
			headerRow.Position = UDim2.fromOffset(infoX, 7)
			headerRow.BackgroundTransparency = 1
			headerRow.ClipsDescendants = true
			headerRow.Parent = row

			local headerLayout = Instance.new("UIListLayout")
			headerLayout.FillDirection = Enum.FillDirection.Horizontal
			headerLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			headerLayout.SortOrder = Enum.SortOrder.LayoutOrder
			headerLayout.Padding = UDim.new(0, 6)
			headerLayout.Parent = headerRow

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
				size = UDim2.fromOffset(0, 22),
				text = tierLabelText,
				color = tierLabelColor,
				font = Enum.Font.GothamBlack,
				textSize = 12,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 1.8,
				parent = headerRow,
			})
			tierTag.AutomaticSize = Enum.AutomaticSize.X
			tierTag.LayoutOrder = 1

			local nameLbl = UiKit.makeLabel({
				name = "BitName",
				size = UDim2.fromOffset(0, 22),
				text = bitDef.name,
				color = if isSoldOut and owned == 0 then UiKit.Colors.TextMuted else UiKit.Colors.TextOnColor,
				font = Enum.Font.GothamBlack,
				textSize = 15,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2.0,
				parent = headerRow,
			})
			nameLbl.AutomaticSize = Enum.AutomaticSize.X
			nameLbl.LayoutOrder = 2

			local stockPillText = if bitDef.infinite
				then "Inf"
				elseif stockCount > 0 then ("Stock:" .. stockCount)
				else "Out"
			local stockPillBg = if bitDef.infinite
				then Color3.fromRGB(145, 220, 165)
				elseif stockCount > 0 then UiKit.Colors.Cash
				else UiKit.Colors.Danger

			local stockPill = UiKit.makePill({
				name = "StockPill",
				height = 20,
				text = stockPillText,
				color = stockPillBg,
				textColor = UiKit.Colors.TextOnColor,
				textSize = 11,
				parent = headerRow,
			})
			stockPill.LayoutOrder = 3

			local ownedText = if isEquipped
				then "EQUIP"
				elseif bitDef.infinite then ""
				elseif owned > 0 then ("x" .. owned)
				else ""
			if ownedText ~= "" then
				local ownedLbl = UiKit.makeLabel({
					name = "OwnedTag",
					size = UDim2.fromOffset(0, 20),
					text = ownedText,
					color = if isEquipped then UiKit.Colors.Cash else UiKit.Colors.Luck,
					font = Enum.Font.GothamBlack,
					textSize = 11,
					alignX = Enum.TextXAlignment.Left,
					textStroke = true,
					textStrokeThickness = 1.8,
					parent = headerRow,
				})
				ownedLbl.AutomaticSize = Enum.AutomaticSize.X
				ownedLbl.LayoutOrder = 4
			end

			-- Stats line
			local statsText = string.format("x%.1f Luck • x%.2f Depth", bitDef.luckMult, bitDef.depthMult)
			if bitDef.mutationBonus > 0 then
				statsText = statsText .. string.format(" • +%d%% Mut", math.floor(bitDef.mutationBonus * 100))
			end
			UiKit.makeLabel({
				name = "StatsLine",
				size = UDim2.new(1, -(infoX + rightReserve), 0, 18),
				position = UDim2.fromOffset(infoX, 34),
				text = statsText,
				color = if isSoldOut and owned == 0 then Color3.fromRGB(150, 158, 172) else Color3.fromRGB(165, 232, 255),
				font = Enum.Font.GothamBlack,
				textSize = 12,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 1.6,
				truncate = true,
				parent = row,
			})

			-- Description / Special ability line
			local descText = if bitDef.specialTag
				then (bitDef.specialTag .. " • " .. bitDef.description)
				else bitDef.description
			local descColor = if bitDef.specialTag
				then bitDef.accentColor
				elseif isEquipped then Color3.fromRGB(205, 255, 212)
				else Color3.fromRGB(215, 220, 232)

			UiKit.makeLabel({
				name = "DescLine",
				size = UDim2.new(1, -(infoX + rightReserve), 0, 22),
				position = UDim2.fromOffset(infoX, 56),
				text = descText,
				color = descColor,
				font = if bitDef.specialTag then Enum.Font.GothamBlack else Enum.Font.GothamBold,
				textSize = 11,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 1.5,
				truncate = true,
				parent = row,
			})

			-- Right action column (clickable Equip & Buy buttons)
			local actionBox = Instance.new("Frame")
			actionBox.Name = "ActionBox"
			actionBox.Size = UDim2.fromOffset(148, 40)
			actionBox.Position = UDim2.new(1, -8, 0.5, 0)
			actionBox.AnchorPoint = Vector2.new(1, 0.5)
			actionBox.BackgroundTransparency = 1
			actionBox.Parent = row

			if bitDef.infinite then
				if isEquipped then
					UiKit.makeLabel({
						size = UDim2.fromScale(1, 1),
						text = "ACTIVE BIT",
						color = UiKit.Colors.Cash,
						font = Enum.Font.GothamBlack,
						textSize = 14,
						textStroke = true,
						textStrokeThickness = 2.0,
						parent = actionBox,
					})
				else
					local eqBtn = UiKit.makeButton({
						size = UDim2.fromScale(1, 1),
						text = "Equip",
						gradient = UiKit.Gradients.Cyan,
						textSize = 14,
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
						size = UDim2.new(0.44, -2, 1, 0),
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
					size = if hasEquipBtn then UDim2.new(0.56, -2, 1, 0) else UDim2.fromScale(1, 1),
					position = UDim2.fromScale(1, 0),
					anchorPoint = Vector2.new(1, 0),
					text = if stockCount == 0 then "Sold Out" elseif hasEquipBtn then ("$" .. DrillMath.formatNumber(bitDef.cost)) else ("Buy $" .. DrillMath.formatNumber(bitDef.cost)),
					gradient = if canBuy then UiKit.Gradients.Green else UiKit.Gradients.Grey,
					textSize = if hasEquipBtn then 12 else 14,
					radius = 3,
					strokeThickness = 2.2,
					parent = actionBox,
				})
				buyBtn.Activated:Connect(function()
					actions.buyBit(bitDef.id, 1)
				end)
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
	-- 2. MUSEUM & PEDESTALS
	-- =========================================================================
	local function renderMuseum(state: { [string]: any })
		local profile = state.profile
		setHeader("Museum", "Museum", string.format("+$%s/s", DrillMath.formatNumber(state.cashPerSec or 0)))

		local controls = UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, 56),
			color = UiKit.Colors.CardTint,
			radius = 3,
			strokeThickness = 2.5,
			parent = body,
		})

		local placeBestBtn = UiKit.makeButton({
			size = UDim2.new(0.30, -8, 0, 38),
			position = UDim2.new(0, 8, 0, 9),
			text = "Place Best",
			gradient = UiKit.Gradients.Green,
			textSize = 13,
			radius = 3,
			strokeThickness = 2.4,
			parent = controls,
		})
		placeBestBtn.Activated:Connect(function()
			actions.museum({ action = "PlaceBest" })
		end)

		local sellDupsBtn = UiKit.makeButton({
			size = UDim2.new(0.30, -8, 0, 38),
			position = UDim2.new(0.30, 4, 0, 9),
			text = "Sell Dupes",
			gradient = UiKit.Gradients.Danger,
			textSize = 13,
			radius = 3,
			strokeThickness = 2.4,
			parent = controls,
		})
		sellDupsBtn.Activated:Connect(function()
			actions.museum({ action = "SellDuplicates" })
		end)

		local nextSlot = profile.unlockedSlots + 1
		local unlockCost = GameConfig.SLOT_UNLOCK_COSTS[nextSlot]
		local unlockBtn = UiKit.makeButton({
			size = UDim2.new(0.40, -10, 0, 38),
			position = UDim2.new(1, -8, 0, 9),
			anchorPoint = Vector2.new(1, 0),
			text = if unlockCost then ("Unlock #" .. nextSlot .. " ($" .. DrillMath.formatNumber(unlockCost) .. ")") else "All 12 Slots Open!",
			gradient = if unlockCost then UiKit.Gradients.Purple else UiKit.Gradients.Grey,
			textSize = 12,
			radius = 3,
			strokeThickness = 2.4,
			parent = controls,
		})
		unlockBtn.Activated:Connect(function()
			if unlockCost then
				actions.museum({ action = "UnlockSlot" })
			end
		end)

		local findsByUid: { [string]: any } = {}
		local placedByUid: { [string]: number } = {}
		local hotbarByUid: { [string]: number } = {}
		for _, f in ipairs(profile.finds) do
			findsByUid[f.uid] = f
		end
		for k, uid in pairs(profile.placed) do
			local slotNum = tonumber(k)
			if slotNum then
				placedByUid[uid] = slotNum
			end
		end
		if type(profile.hotbar) == "table" then
			for k, uid in pairs(profile.hotbar) do
				local slotNum = tonumber(k)
				if slotNum then
					hotbarByUid[uid] = slotNum
				end
			end
		end

		makeSectionHeader(
			body,
			string.format("Pedestal Slots (%d/%d)  •  Selected: #%d", profile.unlockedSlots, GameConfig.MAX_PEDESTAL_SLOTS, selectedSlot),
			UiKit.Colors.TextOnColor
		)

		local slotGrid = Instance.new("Frame")
		slotGrid.Size = UDim2.new(1, 0, 0, 0)
		slotGrid.AutomaticSize = Enum.AutomaticSize.Y
		slotGrid.BackgroundTransparency = 1
		slotGrid.Parent = body
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(0.25, -6, 0, 62)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = slotGrid

		for s = 1, GameConfig.MAX_PEDESTAL_SLOTS do
			local unlocked = s <= profile.unlockedSlots
			local uid = profile.placed[tostring(s)]
			local fInst = if uid then findsByUid[uid] else nil
			local fDef = if fInst then GameConfig.FindsById[fInst.findId] else nil
			local isSelected = (s == selectedSlot)

			local labelTxt = if not unlocked
				then string.format("#%d Locked\n$%s", s, DrillMath.formatNumber(GameConfig.SLOT_UNLOCK_COSTS[s] or 0))
				elseif fDef and fInst then string.format("#%d %s\n%s", s, fDef.name, DrillMath.formatMultiplier(DrillMath.computeFindMultiplier(fInst.mutationId, profile.rebirths, fInst.sizeId)))
				else ("#" .. s .. "\nEmpty")

			local grad = if not unlocked
				then UiKit.Gradients.Grey
				elseif fDef then UiKit.Gradients.Green
				else UiKit.Gradients.Dark

			local slotBtn = UiKit.makeButton({
				size = UDim2.fromOffset(160, 62),
				text = labelTxt,
				gradient = grad,
				textSize = 12,
				radius = 3,
				strokeColor = if isSelected then UiKit.Colors.Gold else UiKit.Colors.Stroke,
				strokeThickness = if isSelected then 3.2 else 2.4,
				parent = slotGrid,
			})
			slotBtn.LayoutOrder = s
			slotBtn.Activated:Connect(function()
				if not unlocked then
					actions.museum({ action = "UnlockSlot" })
				else
					selectedSlot = s
					if fInst then
						actions.museum({ action = "RemoveFind", slotIndex = s })
					elseif lastState then
						refresh(lastState)
					end
				end
			end)
		end

		makeSectionHeader(
			body,
			string.format("Inventory Bag (%d/%d)  •  Place on Slot #%d", #profile.finds, GameConfig.MAX_INVENTORY_FINDS, selectedSlot),
			UiKit.Colors.Luck
		)

		local sortedFinds = table.clone(profile.finds)
		table.sort(sortedFinds, function(a, b)
			local rA = DrillMath.computeFindCashPerSec(a.findId, a.mutationId, profile.rebirths, a.sizeId)
			local rB = DrillMath.computeFindCashPerSec(b.findId, b.mutationId, profile.rebirths, b.sizeId)
			return rA > rB
		end)

		if #sortedFinds == 0 then
			local emptyCard = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 56),
				color = UiKit.Colors.CardTint,
				radius = 3,
				strokeThickness = 2.4,
				parent = body,
			})
			UiKit.makeLabel({
				size = UDim2.new(1, -24, 1, 0),
				position = UDim2.fromOffset(12, 0),
				text = "Bag is empty! Cross the launch strip at your Drill Rig to unearth finds.",
				color = UiKit.Colors.TextMuted,
				font = Enum.Font.GothamBold,
				textSize = 13,
				parent = emptyCard,
			})
		end

		for _, item in ipairs(sortedFinds) do
			local findDef = GameConfig.FindsById[item.findId]
			local mutDef = GameConfig.MUTATIONS[item.mutationId] or GameConfig.MUTATIONS.Normal
			local rarityDef = if findDef then (GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common) else GameConfig.RARITIES.Common
			local placedSlot = placedByUid[item.uid]
			local hotbarSlot = hotbarByUid[item.uid]
			local sizeId = item.sizeId or "Normal"
			local sizeDef = DrillMath.getSizeDef(sizeId)
			local cps = DrillMath.computeFindCashPerSec(item.findId, item.mutationId, profile.rebirths, sizeId)
			local sellVal = DrillMath.computeFindSellValue(item.findId, item.mutationId, sizeId)

			local row = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 74),
				color = if placedSlot then Color3.fromRGB(54, 84, 58) elseif hotbarSlot then Color3.fromRGB(52, 64, 82) else UiKit.Colors.CardBg,
				radius = 3,
				strokeColor = if placedSlot then UiKit.Colors.Cash elseif hotbarSlot then UiKit.Colors.Gold else UiKit.Colors.Stroke,
				strokeThickness = 2.5,
				parent = body,
			})

			UiKit.makeFrame({
				size = UDim2.fromOffset(8, 54),
				position = UDim2.fromOffset(10, 10),
				color = rarityDef.color,
				radius = 2,
				strokeThickness = 1.8,
				parent = row,
			})

			local infoTitle = (if findDef then findDef.name else item.findId)
				.. (if placedSlot then ("  [Slot #" .. placedSlot .. "]") elseif hotbarSlot then ("  [Hotbar #" .. hotbarSlot .. "]") else "")
			local rightInset = if placedSlot then -118 else -236
			UiKit.makeLabel({
				size = UDim2.new(1, rightInset, 0, 24),
				position = UDim2.fromOffset(26, 8),
				text = infoTitle,
				color = UiKit.Colors.TextOnColor,
				textSize = 16,
				alignX = Enum.TextXAlignment.Left,
				textStroke = true,
				textStrokeThickness = 2,
				truncate = true,
				parent = row,
			})

			local badgeRow = Instance.new("Frame")
			badgeRow.Size = UDim2.new(1, rightInset, 0, 26)
			badgeRow.Position = UDim2.fromOffset(26, 38)
			badgeRow.BackgroundTransparency = 1
			badgeRow.Parent = row
			local bLayout = Instance.new("UIListLayout")
			bLayout.FillDirection = Enum.FillDirection.Horizontal
			bLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			bLayout.SortOrder = Enum.SortOrder.LayoutOrder
			bLayout.Padding = UDim.new(0, 6)
			bLayout.Parent = badgeRow

			local baseOneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(item.findId, item.mutationId, sizeId))
			UiKit.makePill({
				height = 22,
				text = rarityDef.name .. " • " .. baseOneInStr,
				color = rarityDef.color,
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 1.8,
				textSize = 11,
				textStroke = true,
				paddingX = 8,
				radius = 2,
				parent = badgeRow,
			})

			if sizeId ~= "Normal" or item.weightKg ~= nil then
				local wtTxt = if item.weightKg then (sizeDef.name .. " " .. DrillMath.formatWeight(item.weightKg)) else sizeDef.name
				UiKit.makePill({
					height = 22,
					text = wtTxt,
					color = sizeDef.color,
					textColor = if sizeId == "Normal" then UiKit.Colors.TextDark else UiKit.Colors.TextOnColor,
					strokeThickness = 1.8,
					textSize = 11,
					textStroke = sizeId ~= "Normal",
					paddingX = 8,
					radius = 2,
					parent = badgeRow,
				})
			end

			if item.mutationId ~= "Normal" then
				UiKit.makePill({
					height = 22,
					text = mutDef.name,
					color = mutDef.color,
					textColor = UiKit.Colors.TextOnColor,
					strokeThickness = 1.8,
					textSize = 11,
					textStroke = true,
					paddingX = 8,
					radius = 2,
					parent = badgeRow,
				})
			end

			UiKit.makePill({
				height = 22,
				text = "$" .. DrillMath.formatNumber(cps) .. "/s",
				color = UiKit.Colors.CashDark,
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 1.8,
				textSize = 11,
				textStroke = true,
				paddingX = 8,
				radius = 2,
				parent = badgeRow,
			})

			if not placedSlot then
				local hbBtn = UiKit.makeButton({
					size = UDim2.fromOffset(72, 36),
					position = UDim2.new(1, -150, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = if hotbarSlot then "Bag" else "Hotbar",
					gradient = if hotbarSlot then UiKit.Gradients.Orange else UiKit.Gradients.Purple,
					textSize = 11,
					radius = 3,
					strokeThickness = 2.2,
					parent = row,
				})
				hbBtn.Activated:Connect(function()
					if hotbarSlot then
						actions.museum({ action = "RemoveFromHotbar", findUid = item.uid })
					else
						actions.museum({ action = "AddToHotbar", findUid = item.uid, autoHold = false })
					end
				end)

				local pBtn = UiKit.makeButton({
					size = UDim2.fromOffset(68, 36),
					position = UDim2.new(1, -78, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "Place #" .. selectedSlot,
					gradient = UiKit.Gradients.Green,
					textSize = 11,
					radius = 3,
					strokeThickness = 2.2,
					parent = row,
				})
				pBtn.Activated:Connect(function()
					actions.museum({ action = "PlaceFind", findUid = item.uid, slotIndex = selectedSlot })
				end)

				local sBtn = UiKit.makeButton({
					size = UDim2.fromOffset(64, 36),
					position = UDim2.new(1, -8, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "$" .. DrillMath.formatNumber(sellVal),
					gradient = UiKit.Gradients.Danger,
					textSize = 11,
					radius = 3,
					strokeThickness = 2.2,
					parent = row,
				})
				sBtn.Activated:Connect(function()
					actions.museum({ action = "SellFind", findUid = item.uid })
				end)
			else
				local remBtn = UiKit.makeButton({
					size = UDim2.fromOffset(96, 36),
					position = UDim2.new(1, -8, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "Remove",
					gradient = UiKit.Gradients.Cyan,
					textSize = 13,
					radius = 3,
					strokeThickness = 2.2,
					parent = row,
				})
				remBtn.Activated:Connect(function()
					actions.museum({ action = "RemoveFind", slotIndex = placedSlot })
				end)
			end
		end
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
	-- 4. INDEX (Full scrollable codex separated into Common → Mythic tier sections,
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

			local rarityDef = GameConfig.RARITIES[rarityId] or GameConfig.RARITIES.Common

			-- Tier Section Header & Progress Banner
			local tierCard = UiKit.makeFrame({
				name = "TierHeader_" .. rarityId,
				size = UDim2.new(1, 0, 0, 56),
				color = Color3.fromRGB(48, 48, 54),
				transparency = 0.10,
				radius = 2,
				strokeColor = rarityDef.color,
				strokeThickness = 2.6,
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
				font = Enum.Font.GothamBlack,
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
				font = Enum.Font.GothamBlack,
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

				-- Crisp white square slot with thick black outline
				local tile = UiKit.makeFrame({
					size = UDim2.fromOffset(128, 140),
					color = if found then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(224, 224, 228),
					radius = 2,
					strokeColor = UiKit.Colors.Stroke,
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
					vp.BackgroundColor3 = Color3.fromRGB(46, 48, 56)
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
						color = Color3.fromRGB(72, 74, 80),
						radius = 4,
						strokeThickness = 2.2,
						gloss = false,
						parent = tile,
					})
					UiKit.makeLabel({
						size = UDim2.fromScale(1, 1),
						text = "?",
						color = Color3.fromRGB(200, 200, 210),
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
					color = if found then UiKit.Colors.TextDark else Color3.fromRGB(92, 92, 98),
					font = Enum.Font.GothamBlack,
					textSize = 13,
					truncate = true,
					parent = tile,
				})

				local oneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(findDef.id, "Normal"))
				UiKit.makeLabel({
					size = UDim2.new(1, -10, 0, 28),
					position = UDim2.fromOffset(5, 104),
					text = string.format("%s • %s\n%s", findDef.rarity, oneInStr, findDef.stratumId),
					color = if found then UiKit.darken(rarityDef.color, 0.35) else Color3.fromRGB(108, 108, 114),
					font = Enum.Font.GothamBold,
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
			font = Enum.Font.GothamBold,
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
			font = Enum.Font.GothamBold,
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
			font = Enum.Font.GothamBlack,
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
			font = Enum.Font.GothamBlack,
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
			font = Enum.Font.GothamBlack,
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
			font = Enum.Font.GothamBold,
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
			font = Enum.Font.GothamBlack,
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
		codeBox.Font = Enum.Font.GothamBlack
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

		if state.isAdmin == true then
			local admHdr = makeSectionHeader(body, "Admin Live Events (Server-Wide)", UiKit.Colors.Coral)
			admHdr.LayoutOrder = ord
			ord += 1
			local adminRow = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 54),
				color = Color3.fromRGB(54, 42, 68),
				radius = 3,
				strokeColor = UiKit.Colors.Purple,
				strokeThickness = 2.4,
				parent = body,
			})
			adminRow.LayoutOrder = ord
			ord += 1
			local evButtons = {
				{ id = "GoldenVein", text = "Golden Vein", grad = UiKit.Gradients.Gold },
				{ id = "SeismicFracture", text = "Seismic", grad = UiKit.Gradients.Orange },
				{ id = "VoidRift", text = "Void Rift", grad = UiKit.Gradients.Purple },
				{ id = "ForceRestock", text = "Restock", grad = UiKit.Gradients.Green },
			}
			local bw = 0.25
			for idx, evBtnSpec in ipairs(evButtons) do
				local b = UiKit.makeButton({
					size = UDim2.new(bw, -8, 0, 36),
					position = UDim2.new((idx - 1) * bw, 4, 0.5, 0),
					anchorPoint = Vector2.new(0, 0.5),
					text = evBtnSpec.text,
					gradient = evBtnSpec.grad,
					textSize = 11,
					radius = 3,
					strokeThickness = 2.0,
					parent = adminRow,
				})
				b.Activated:Connect(function()
					actions.meta({ action = "TriggerAdminEvent", eventId = evBtnSpec.id })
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
				font = Enum.Font.GothamBold,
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
				font = Enum.Font.GothamBold,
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
				font = Enum.Font.GothamBlack,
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
				font = Enum.Font.GothamBold,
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

	refresh = function(state: { [string]: any })
		lastState = state
		if not activeTab or not backdrop.Visible then
			return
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
		if slotOverride then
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
