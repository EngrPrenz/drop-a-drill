--!strict
-- Stud-Simulator modals mimicking the Shop banner cards, Index rarity filter sidebar,
-- and cohesive dark-charcoal + thick black outline styling across all Drop a Drill menus.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local UiKit = require(script.Parent.UiKit)

local Modals = {}

export type Actions = {
	buyBit: (bitId: string, qty: number) -> (),
	selectBit: (bitId: string) -> (),
	buyRig: () -> (),
	museum: (payload: { [string]: any }) -> (),
	meta: (payload: { [string]: any }) -> (),
	teleportPlot: () -> (),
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
	cardScale.Scale = 0.88
	cardScale.Parent = card
	TweenService:Create(cardScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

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

	local earnBox = UiKit.makeFrame({
		size = UDim2.fromOffset(320, 58),
		position = UDim2.new(0.5, 0, 0, 122),
		anchorPoint = Vector2.new(0.5, 0),
		color = Color3.fromRGB(48, 54, 52),
		radius = 3,
		strokeThickness = 3,
		parent = card,
	})
	UiKit.makeLabel({
		size = UDim2.fromScale(1, 1),
		text = "+$" .. DrillMath.formatNumber(earned) .. " in Vault!",
		color = UiKit.Colors.Cash,
		textSize = 28,
		textStroke = true,
		textStrokeThickness = 2.6,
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
	backdrop.BackgroundTransparency = 0.88
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 5
	backdrop.Parent = screenGui

	-- Outer shell holds ModalWindow + optional right-side RaritySidebar for Index
	local shell = Instance.new("Frame")
	shell.Name = "ModalShell"
	shell.Size = UDim2.new(0.64, 0, 0.72, 0)
	shell.Position = UDim2.new(0.5, 0, 0.54, 0)
	shell.AnchorPoint = Vector2.new(0.5, 0.5)
	shell.BackgroundTransparency = 1
	shell.BorderSizePixel = 0
	shell.ClipsDescendants = false
	shell.ZIndex = 6
	shell.Parent = backdrop

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MaxSize = Vector2.new(720, 500)
	sizeConstraint.MinSize = Vector2.new(340, 340)
	sizeConstraint.Parent = shell

	local shellScale = Instance.new("UIScale")
	shellScale.Scale = 1
	shellScale.Parent = shell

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
		size = UDim2.new(1, -240, 1, -4),
		position = UDim2.fromOffset(64, 0),
		text = "Shop",
		color = UiKit.Colors.TextOnColor,
		font = Enum.Font.GothamBlack,
		textSize = 30,
		alignX = Enum.TextXAlignment.Left,
		textStroke = true,
		textStrokeThickness = 3,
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

	-- Right-side floating Rarity Filter Sidebar (shown ONLY on Index, mimicking Screenshot #3!)
	local raritySidebar = Instance.new("Frame")
	raritySidebar.Name = "RaritySidebar"
	raritySidebar.Size = UDim2.fromOffset(146, 0)
	raritySidebar.AutomaticSize = Enum.AutomaticSize.Y
	raritySidebar.Position = UDim2.new(1, 14, 0, 8)
	raritySidebar.BackgroundTransparency = 1
	raritySidebar.Visible = false
	raritySidebar.ZIndex = 8
	raritySidebar.Parent = shell

	local rarityLayout = Instance.new("UIListLayout")
	rarityLayout.FillDirection = Enum.FillDirection.Vertical
	rarityLayout.Padding = UDim.new(0, 10)
	rarityLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rarityLayout.Parent = raritySidebar

	local activeTab: string? = nil
	local selectedSlot: number = 1
	local selectedIndexRarity: string? = nil
	local lastState: { [string]: any }? = nil
	local rarityButtons: { [string]: TextButton } = {}

	local refresh: (state: { [string]: any }) -> ()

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
				btn.Text = if isActive then ("• " .. entry.label) else entry.label
			end
		end
	end

	for idx, entry in ipairs(RARITY_SIDEBAR_ORDER) do
		local rBtn = UiKit.makeButton({
			name = "Filter_" .. entry.id,
			size = UDim2.fromOffset(144, 46),
			text = entry.label,
			gradient = entry.gradient,
			textSize = 20,
			radius = 3,
			strokeThickness = 3,
			parent = raritySidebar,
		})
		rBtn.LayoutOrder = idx
		rBtn.ZIndex = 8
		rarityButtons[entry.id] = rBtn
		rBtn.Activated:Connect(function()
			if selectedIndexRarity == entry.id then
				selectedIndexRarity = nil
			else
				selectedIndexRarity = entry.id
			end
			updateRarityButtonVisuals()
			if lastState and activeTab == "Index" then
				refresh(lastState)
			end
		end)
	end

	local function close()
		activeTab = nil
		backdrop.Visible = false
		raritySidebar.Visible = false
	end
	closeBtn.Activated:Connect(close)
	backdrop.Activated:Connect(close)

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
		raritySidebar.Visible = showIndexRail
		-- Shift slightly left on Index so Window + Right Sidebar stay balanced in center of viewport
		shell.Position = if showIndexRail then UDim2.new(0.46, 0, 0.54, 0) else UDim2.new(0.5, 0, 0.54, 0)
	end

	-- =========================================================================
	-- 1. BUY / DRILL BIT SHOP
	-- =========================================================================
	local function renderBitShop(state: { [string]: any })
		local profile = state.profile
		local shop = state.shop or { stock = {}, secondsLeft = 0 }
		setHeader("BitShop", "Buy Bits", "Restock " .. formatTimer(shop.secondsLeft or 0))

		local topRow = UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, 44),
			color = UiKit.Colors.CardTint,
			radius = 3,
			strokeThickness = 2.5,
			parent = body,
		})
		UiKit.makeLabel({
			size = UDim2.new(1, -162, 1, 0),
			position = UDim2.fromOffset(12, 0),
			text = "Global stock refreshes every 4:00 • Equip owned bits anytime",
			color = UiKit.Colors.TextMuted,
			font = Enum.Font.GothamBold,
			textSize = 12,
			alignX = Enum.TextXAlignment.Left,
			truncate = true,
			parent = topRow,
		})
		local restockBtn = UiKit.makeButton({
			size = UDim2.fromOffset(142, 32),
			position = UDim2.new(1, -8, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			text = "Restock Now",
			gradient = UiKit.Gradients.Purple,
			textSize = 13,
			radius = 3,
			strokeThickness = 2.4,
			parent = topRow,
		})
		restockBtn.Activated:Connect(function()
			actions.meta({ action = "PromptProduct", key = "ForceRestock" })
		end)

		local bitGrid = Instance.new("Frame")
		bitGrid.Name = "BitGrid"
		bitGrid.Size = UDim2.new(1, 0, 0, 0)
		bitGrid.AutomaticSize = Enum.AutomaticSize.Y
		bitGrid.BackgroundTransparency = 1
		bitGrid.Parent = body

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(0.333, -7, 0, 206)
		grid.CellPadding = UDim2.fromOffset(9, 9)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = bitGrid

		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			local stockCount = (shop.stock and shop.stock[bitDef.id]) or 0
			local owned = if bitDef.infinite then 999 else (profile.bits[bitDef.id] or 0)
			local isEquipped = profile.equippedBitId == bitDef.id
			local isSoldOut = (not bitDef.infinite) and stockCount == 0

			local card = UiKit.makeFrame({
				name = "BitCard_" .. bitDef.id,
				size = UDim2.fromOffset(190, 206),
				color = if isEquipped
					then Color3.fromRGB(58, 92, 62)
					elseif isSoldOut then Color3.fromRGB(58, 58, 62)
					else UiKit.Colors.CardBg,
				radius = 3,
				strokeColor = if isEquipped then UiKit.Colors.Cash else UiKit.Colors.Stroke,
				strokeThickness = if isEquipped then 3 else 2.6,
				parent = bitGrid,
			})
			card.LayoutOrder = bitDef.order

			-- Top strip: square emblem + stock badge
			local medallion = UiKit.makeFrame({
				size = UDim2.fromOffset(44, 44),
				position = UDim2.fromOffset(10, 10),
				color = bitDef.color,
				radius = 3,
				strokeThickness = 2.4,
				gloss = true,
				parent = card,
			})
			local gem = UiKit.makeFrame({
				size = UDim2.fromOffset(16, 16),
				position = UDim2.fromScale(0.5, 0.5),
				anchorPoint = Vector2.new(0.5, 0.5),
				color = bitDef.accentColor,
				radius = 2,
				strokeThickness = 1.8,
				parent = medallion,
			})
			gem.Rotation = 45

			local stockPillText = if bitDef.infinite
				then "Unlimited"
				elseif stockCount > 0 then ("Stock: " .. stockCount)
				else "Sold Out"
			local stockPillBg = if bitDef.infinite
				then Color3.fromRGB(64, 68, 76)
				elseif stockCount > 0 then UiKit.Colors.CashDark
				else UiKit.Colors.Danger

			UiKit.makePill({
				height = 20,
				position = UDim2.new(1, -9, 0, 10),
				anchorPoint = Vector2.new(1, 0),
				text = stockPillText,
				color = stockPillBg,
				textColor = UiKit.Colors.TextOnColor,
				strokeColor = UiKit.Colors.Stroke,
				strokeThickness = 1.8,
				textSize = 10,
				paddingX = 7,
				radius = 2,
				parent = card,
			})

			if isEquipped then
				UiKit.makePill({
					height = 18,
					position = UDim2.new(1, -9, 0, 34),
					anchorPoint = Vector2.new(1, 0),
					text = "EQUIPPED",
					color = UiKit.Colors.Cash,
					textColor = UiKit.Colors.TextOnColor,
					strokeColor = UiKit.Colors.Stroke,
					strokeThickness = 1.8,
					textSize = 10,
					paddingX = 7,
					radius = 2,
					parent = card,
				})
			elseif not bitDef.infinite then
				UiKit.makeLabel({
					size = UDim2.fromOffset(110, 16),
					position = UDim2.new(1, -10, 0, 35),
					anchorPoint = Vector2.new(1, 0),
					text = "Owned: " .. owned,
					color = if owned > 0 then UiKit.Colors.Luck else UiKit.Colors.TextMuted,
					font = Enum.Font.GothamBold,
					textSize = 11,
					alignX = Enum.TextXAlignment.Right,
					parent = card,
				})
			end

			UiKit.makeLabel({
				size = UDim2.new(1, -16, 0, 22),
				position = UDim2.fromOffset(8, 60),
				text = bitDef.name,
				color = UiKit.Colors.TextOnColor,
				textSize = 15,
				textStroke = true,
				textStrokeThickness = 2,
				truncate = true,
				parent = card,
			})

			-- Stat Chips Row 1
			local chipsRow = Instance.new("Frame")
			chipsRow.Size = UDim2.new(1, -12, 0, 22)
			chipsRow.Position = UDim2.fromOffset(6, 85)
			chipsRow.BackgroundTransparency = 1
			chipsRow.Parent = card
			local cLayout = Instance.new("UIListLayout")
			cLayout.FillDirection = Enum.FillDirection.Horizontal
			cLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			cLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			cLayout.SortOrder = Enum.SortOrder.LayoutOrder
			cLayout.Padding = UDim.new(0, 5)
			cLayout.Parent = chipsRow

			local luckPill = UiKit.makePill({
				height = 20,
				text = string.format("x%.1f Luck", bitDef.luckMult),
				color = UiKit.Colors.LuckDark,
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 1.8,
				textSize = 10,
				paddingX = 6,
				radius = 2,
				parent = chipsRow,
			})
			luckPill.LayoutOrder = 1

			local depthPill = UiKit.makePill({
				height = 20,
				text = string.format("x%.2f Depth", bitDef.depthMult),
				color = UiKit.Colors.PowerDark,
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 1.8,
				textSize = 10,
				paddingX = 6,
				radius = 2,
				parent = chipsRow,
			})
			depthPill.LayoutOrder = 2

			if bitDef.mutationBonus > 0 then
				UiKit.makePill({
					height = 20,
					position = UDim2.new(0.5, 0, 0, 110),
					anchorPoint = Vector2.new(0.5, 0),
					text = string.format("+%d%% Mut", math.floor(bitDef.mutationBonus * 100)),
					color = UiKit.Colors.Purple,
					textColor = UiKit.Colors.TextOnColor,
					strokeThickness = 1.8,
					textSize = 10,
					paddingX = 7,
					radius = 2,
					parent = card,
				})
			else
				UiKit.makeLabel({
					size = UDim2.new(1, -16, 0, 18),
					position = UDim2.fromOffset(8, 110),
					text = "Starter Bit",
					color = UiKit.Colors.TextMuted,
					font = Enum.Font.GothamBold,
					textSize = 11,
					parent = card,
				})
			end

			if bitDef.infinite then
				if isEquipped then
					UiKit.makePill({
						height = 30,
						position = UDim2.new(0.5, 0, 1, -10),
						anchorPoint = Vector2.new(0.5, 1),
						text = "ACTIVE BIT",
						color = UiKit.Colors.CashDark,
						textColor = UiKit.Colors.TextOnColor,
						strokeThickness = 2.2,
						textSize = 12,
						paddingX = 14,
						radius = 3,
						parent = card,
					})
				else
					local eqBtn = UiKit.makeButton({
						size = UDim2.new(1, -18, 0, 34),
						position = UDim2.new(0.5, 0, 1, -10),
						anchorPoint = Vector2.new(0.5, 1),
						text = "Equip",
						gradient = UiKit.Gradients.Cyan,
						textSize = 15,
						radius = 3,
						strokeThickness = 2.4,
						parent = card,
					})
					eqBtn.Activated:Connect(function()
						actions.selectBit(bitDef.id)
					end)
				end
			else
				local hasEquipBtn = owned > 0 and not isEquipped
				if hasEquipBtn then
					local eqBtn = UiKit.makeButton({
						size = UDim2.new(1, -18, 0, 26),
						position = UDim2.new(0.5, 0, 1, -46),
						anchorPoint = Vector2.new(0.5, 1),
						text = "Equip",
						gradient = UiKit.Gradients.Cyan,
						textSize = 13,
						radius = 3,
						strokeThickness = 2.2,
						parent = card,
					})
					eqBtn.Activated:Connect(function()
						actions.selectBit(bitDef.id)
					end)
				end

				local canBuy = stockCount > 0 and profile.cash >= bitDef.cost
				local buyBtn = UiKit.makeButton({
					size = UDim2.new(1, -18, 0, if hasEquipBtn then 32 else 36),
					position = UDim2.new(0.5, 0, 1, -10),
					anchorPoint = Vector2.new(0.5, 1),
					text = if stockCount == 0 then "Sold Out" else ("$" .. DrillMath.formatNumber(bitDef.cost)),
					gradient = if canBuy then UiKit.Gradients.Green else UiKit.Gradients.Grey,
					textSize = if hasEquipBtn then 14 else 16,
					radius = 3,
					strokeThickness = 2.5,
					parent = card,
				})
				buyBtn.Activated:Connect(function()
					actions.buyBit(bitDef.id, 1)
				end)
			end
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
			size = UDim2.fromOffset(132, 38),
			position = UDim2.fromOffset(10, 9),
			text = "Place Best",
			gradient = UiKit.Gradients.Green,
			textSize = 15,
			radius = 3,
			strokeThickness = 2.5,
			parent = controls,
		})
		placeBestBtn.Activated:Connect(function()
			actions.museum({ action = "PlaceBest" })
		end)

		local sellDupsBtn = UiKit.makeButton({
			size = UDim2.fromOffset(132, 38),
			position = UDim2.fromOffset(150, 9),
			text = "Sell Dupes",
			gradient = UiKit.Gradients.Danger,
			textSize = 15,
			radius = 3,
			strokeThickness = 2.5,
			parent = controls,
		})
		sellDupsBtn.Activated:Connect(function()
			actions.museum({ action = "SellDuplicates" })
		end)

		local nextSlot = profile.unlockedSlots + 1
		local unlockCost = GameConfig.SLOT_UNLOCK_COSTS[nextSlot]
		local unlockBtn = UiKit.makeButton({
			size = UDim2.fromOffset(214, 38),
			position = UDim2.new(1, -10, 0, 9),
			anchorPoint = Vector2.new(1, 0),
			text = if unlockCost then ("Unlock #" .. nextSlot .. " ($" .. DrillMath.formatNumber(unlockCost) .. ")") else "All 12 Slots Open!",
			gradient = if unlockCost then UiKit.Gradients.Purple else UiKit.Gradients.Grey,
			textSize = 14,
			radius = 3,
			strokeThickness = 2.5,
			parent = controls,
		})
		unlockBtn.Activated:Connect(function()
			if unlockCost then
				actions.museum({ action = "UnlockSlot" })
			end
		end)

		local findsByUid: { [string]: any } = {}
		local placedByUid: { [string]: number } = {}
		for _, f in ipairs(profile.finds) do
			findsByUid[f.uid] = f
		end
		for k, uid in pairs(profile.placed) do
			local slotNum = tonumber(k)
			if slotNum then
				placedByUid[uid] = slotNum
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
				elseif fDef and fInst then string.format("#%d %s\n%s", s, fDef.name, DrillMath.formatMultiplier(DrillMath.computeFindMultiplier(fInst.mutationId, profile.rebirths)))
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
			local rA = DrillMath.computeFindCashPerSec(a.findId, a.mutationId, profile.rebirths)
			local rB = DrillMath.computeFindCashPerSec(b.findId, b.mutationId, profile.rebirths)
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
			local cps = DrillMath.computeFindCashPerSec(item.findId, item.mutationId, profile.rebirths)
			local sellVal = DrillMath.computeFindSellValue(item.findId, item.mutationId)

			local row = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 74),
				color = if placedSlot then Color3.fromRGB(54, 84, 58) else UiKit.Colors.CardBg,
				radius = 3,
				strokeColor = if placedSlot then UiKit.Colors.Cash else UiKit.Colors.Stroke,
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
				.. (if placedSlot then ("  [Slot #" .. placedSlot .. "]") else "")
			UiKit.makeLabel({
				size = UDim2.new(1, -220, 0, 24),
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
			badgeRow.Size = UDim2.new(1, -220, 0, 26)
			badgeRow.Position = UDim2.fromOffset(26, 38)
			badgeRow.BackgroundTransparency = 1
			badgeRow.Parent = row
			local bLayout = Instance.new("UIListLayout")
			bLayout.FillDirection = Enum.FillDirection.Horizontal
			bLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			bLayout.SortOrder = Enum.SortOrder.LayoutOrder
			bLayout.Padding = UDim.new(0, 6)
			bLayout.Parent = badgeRow

			local baseOneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(item.findId, item.mutationId))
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
				local pBtn = UiKit.makeButton({
					size = UDim2.fromOffset(92, 38),
					position = UDim2.new(1, -96, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "Place #" .. selectedSlot,
					gradient = UiKit.Gradients.Green,
					textSize = 13,
					radius = 3,
					strokeThickness = 2.4,
					parent = row,
				})
				pBtn.Activated:Connect(function()
					actions.museum({ action = "PlaceFind", findUid = item.uid, slotIndex = selectedSlot })
				end)

				local sBtn = UiKit.makeButton({
					size = UDim2.fromOffset(78, 38),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "$" .. DrillMath.formatNumber(sellVal),
					gradient = UiKit.Gradients.Danger,
					textSize = 13,
					radius = 3,
					strokeThickness = 2.4,
					parent = row,
				})
				sBtn.Activated:Connect(function()
					actions.museum({ action = "SellFind", findUid = item.uid })
				end)
			else
				local remBtn = UiKit.makeButton({
					size = UDim2.fromOffset(108, 38),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "Remove",
					gradient = UiKit.Gradients.Cyan,
					textSize = 14,
					radius = 3,
					strokeThickness = 2.4,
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
		setHeader("Quarry", "Upgrades", "Tier " .. profile.rigTier .. "/" .. #GameConfig.RIG_TIERS)

		for _, rigDef in ipairs(GameConfig.RIG_TIERS) do
			local owned = profile.rigTier >= rigDef.tier
			local isNext = profile.rigTier + 1 == rigDef.tier
			local card = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 82),
				color = if owned then Color3.fromRGB(54, 86, 58) else UiKit.Colors.CardBg,
				radius = 3,
				strokeColor = if isNext then UiKit.Colors.Gold elseif owned then UiKit.Colors.Cash else UiKit.Colors.Stroke,
				strokeThickness = if isNext then 3 else 2.5,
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
			UiKit.makePill({
				height = 24,
				position = UDim2.fromOffset(78, 44),
				text = string.format("+%s Power/sec", DrillMath.formatNumber(rigDef.powerPerSec)),
				color = UiKit.Colors.PowerDark,
				textColor = UiKit.Colors.TextOnColor,
				strokeThickness = 1.8,
				textSize = 12,
				textStroke = true,
				paddingX = 10,
				radius = 2,
				parent = card,
			})

			local btnText = if owned then "OWNED" else ("$" .. DrillMath.formatNumber(rigDef.cost))
			local canBuy = isNext and profile.cash >= rigDef.cost
			local btnGrad = if owned
				then UiKit.Gradients.Green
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
				if isNext then
					actions.buyRig()
				end
			end)
		end
	end

	-- =========================================================================
	-- 4. INDEX (Mimics Screenshot #3: Lime header, semi-transparent charcoal body,
	--    white square bordered slots, right-side floating Rarity Filter buttons!)
	-- =========================================================================
	local function renderIndex(state: { [string]: any })
		local profile = state.profile
		local uniqueCount = state.uniqueIndexCount or 0
		local totalFinds = #GameConfig.FINDS
		local bonus = DrillMath.getIndexLuckBonus(uniqueCount)
		setHeader("Index", "Index", string.format("%d/%d (+%d%% Luck)", uniqueCount, totalFinds, math.floor(bonus * 100)))
		updateRarityButtonVisuals()

		-- Compact milestone progress bar
		local mileCard = UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, 56),
			color = Color3.fromRGB(50, 50, 56),
			transparency = 0.15,
			radius = 2,
			strokeThickness = 2.4,
			parent = body,
		})
		local filterLabel = if selectedIndexRarity
			then ("Filter: " .. selectedIndexRarity .. " (click tab again for All)")
			else "Milestones: 6 (+15%) • 12 (+35%) • 18 (+70%) • 24 (+125%)"
		UiKit.makeLabel({
			size = UDim2.new(1, -20, 0, 20),
			position = UDim2.fromOffset(10, 6),
			text = filterLabel,
			color = UiKit.Colors.TextOnColor,
			font = Enum.Font.GothamBold,
			textSize = 12,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 1.6,
			parent = mileCard,
		})

		local barTrack = UiKit.makeFrame({
			size = UDim2.new(1, -20, 0, 16),
			position = UDim2.fromOffset(10, 31),
			color = Color3.fromRGB(34, 34, 38),
			radius = 2,
			strokeThickness = 2,
			parent = mileCard,
		})
		barTrack.ClipsDescendants = true
		local pct = math.clamp(uniqueCount / math.max(1, totalFinds), 0, 1)
		if pct > 0 then
			UiKit.makeFrame({
				size = UDim2.fromScale(pct, 1),
				gradient = UiKit.Gradients.Green,
				stroke = false,
				parent = barTrack,
			})
		end

		local gridHolder = Instance.new("Frame")
		gridHolder.Size = UDim2.new(1, 0, 0, 0)
		gridHolder.AutomaticSize = Enum.AutomaticSize.Y
		gridHolder.BackgroundTransparency = 1
		gridHolder.Parent = body

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(0.25, -8, 0, 118)
		grid.CellPadding = UDim2.fromOffset(10, 10)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = gridHolder

		for idx, findDef in ipairs(GameConfig.FINDS) do
			if selectedIndexRarity and findDef.rarity ~= selectedIndexRarity then
				continue
			end

			local found = profile.discovered[findDef.id] == true
			local rarityDef = GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common

			-- Crisp white square slot with thick black outline (matching Screenshot #3!)
			local tile = UiKit.makeFrame({
				size = UDim2.fromOffset(118, 118),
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

			-- Square artifact swatch / silhouette in center
			local swatch = UiKit.makeFrame({
				size = UDim2.fromOffset(42, 42),
				position = UDim2.new(0.5, 0, 0, 16),
				anchorPoint = Vector2.new(0.5, 0),
				color = if found then findDef.primaryColor else Color3.fromRGB(72, 74, 80),
				radius = 4,
				strokeThickness = 2.2,
				gloss = found,
				parent = tile,
			})
			if found then
				local innerGem = UiKit.makeFrame({
					size = UDim2.fromOffset(16, 16),
					position = UDim2.fromScale(0.5, 0.5),
					anchorPoint = Vector2.new(0.5, 0.5),
					color = findDef.accentColor,
					radius = 2,
					strokeThickness = 1.6,
					parent = swatch,
				})
				innerGem.Rotation = 45
			else
				UiKit.makeLabel({
					size = UDim2.fromScale(1, 1),
					text = "?",
					color = Color3.fromRGB(200, 200, 210),
					textSize = 24,
					textStroke = true,
					textStrokeThickness = 2,
					parent = swatch,
				})
			end

			UiKit.makeLabel({
				size = UDim2.new(1, -8, 0, 22),
				position = UDim2.fromOffset(4, 64),
				text = if found then findDef.name else "???",
				color = if found then UiKit.Colors.TextDark else Color3.fromRGB(92, 92, 98),
				font = Enum.Font.GothamBlack,
				textSize = 12,
				truncate = true,
				parent = tile,
			})

			local oneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(findDef.id, "Normal"))
			UiKit.makeLabel({
				size = UDim2.new(1, -8, 0, 26),
				position = UDim2.fromOffset(4, 86),
				text = string.format("%s • %s\n%s", findDef.rarity, oneInStr, findDef.stratumId),
				color = if found then UiKit.darken(rarityDef.color, 0.35) else Color3.fromRGB(108, 108, 114),
				font = Enum.Font.GothamBold,
				textSize = 10,
				parent = tile,
			})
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

		local multBanner = UiKit.makeFrame({
			size = UDim2.new(1, -24, 0, 48),
			position = UDim2.fromOffset(12, 12),
			gradient = UiKit.Gradients.Purple,
			radius = 3,
			strokeThickness = 2.6,
			parent = card,
		})
		UiKit.makeLabel({
			size = UDim2.fromScale(1, 1),
			text = string.format("Rebirth #%d  (%.1fx → %.1fx Cash & Power)", profile.rebirths + 1, curMult, nextMult),
			color = UiKit.Colors.TextOnColor,
			textSize = 18,
			textStroke = true,
			textStrokeThickness = 2.4,
			parent = multBanner,
		})

		local resetBox = UiKit.makeFrame({
			size = UDim2.new(0.5, -18, 0, 72),
			position = UDim2.fromOffset(12, 72),
			color = Color3.fromRGB(122, 42, 42),
			radius = 3,
			strokeThickness = 2.4,
			parent = card,
		})
		UiKit.makeLabel({
			size = UDim2.new(1, -16, 1, -8),
			position = UDim2.fromOffset(8, 4),
			text = "RESETS:\nCash, Power, Quarry, Bits & Bag",
			color = UiKit.Colors.TextOnColor,
			font = Enum.Font.GothamBold,
			textSize = 12,
			textStroke = true,
			textStrokeThickness = 1.6,
			parent = resetBox,
		})

		local keepBox = UiKit.makeFrame({
			size = UDim2.new(0.5, -18, 0, 72),
			position = UDim2.new(0.5, 6, 0, 72),
			color = Color3.fromRGB(40, 118, 52),
			radius = 3,
			strokeThickness = 2.4,
			parent = card,
		})
		UiKit.makeLabel({
			size = UDim2.new(1, -16, 1, -8),
			position = UDim2.fromOffset(8, 4),
			text = "KEEPS FOREVER:\nIndex, Pedestal Slots & Passes",
			color = UiKit.Colors.TextOnColor,
			font = Enum.Font.GothamBold,
			textSize = 12,
			textStroke = true,
			textStrokeThickness = 1.6,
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
	-- 6. SHOP / STORE (Mimics Screenshot #2: Magenta header, vivid stacked
	--    gradient banner cards with uppercase title, bright green price button,
	--    and crisp white square bordered icon box on the right!)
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
			size = UDim2.new(1, 0, 0, 150),
			gradient = props.bannerGradient,
			radius = 2,
			strokeThickness = 3,
			parent = body,
		})
		banner.LayoutOrder = props.order

		UiKit.makeLabel({
			name = "BannerTitle",
			size = UDim2.new(1, -152, 0, 38),
			position = UDim2.fromOffset(16, 12),
			text = string.upper(props.title),
			color = UiKit.Colors.TextOnColor,
			font = Enum.Font.GothamBlack,
			textSize = 26,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 2.8,
			truncate = true,
			parent = banner,
		})

		UiKit.makeLabel({
			name = "BannerDesc",
			size = UDim2.new(1, -156, 0, 30),
			position = UDim2.fromOffset(16, 50),
			text = props.description,
			color = UiKit.Colors.TextOnColor,
			font = Enum.Font.GothamBold,
			textSize = 12,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 1.5,
			truncate = true,
			parent = banner,
		})

		local buyBtn = UiKit.makeButton({
			name = "PriceBtn",
			size = UDim2.fromOffset(216, 48),
			position = UDim2.new(0, 16, 1, -14),
			anchorPoint = Vector2.new(0, 1),
			text = props.priceText,
			gradient = props.btnGradient,
			textSize = 20,
			radius = 2,
			strokeThickness = 2.8,
			parent = banner,
		})
		buyBtn.Activated:Connect(props.onClick)

		-- White square icon box on right (exact mimic of Screenshot #2!)
		local previewBox = UiKit.makeFrame({
			name = "PreviewBox",
			size = UDim2.fromOffset(108, 108),
			position = UDim2.new(1, -20, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			color = Color3.new(1, 1, 1),
			radius = 2,
			strokeThickness = 3,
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
		sc.Scale = 1.65
		sc.Parent = iconScaleHolder
		props.iconBuilder(iconScaleHolder)
	end

	local function renderStore(state: { [string]: any })
		local profile = state.profile
		setHeader("Store", "Shop", "")

		local orderedPasses: { { key: string, titleOverride: string?, gradient: UiKit.GradientPreset, icon: (Frame) -> () } } = {
			{ key = "DoublePower", titleOverride = "STARTER 2X POWER", gradient = UiKit.Gradients.Red, icon = UiKit.Icons.buildPowerBolt },
			{ key = "DoubleLuck", titleOverride = "VIP • 2X LUCK", gradient = UiKit.Gradients.Gold, icon = UiKit.Icons.buildVip },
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
		if slotOverride then
			selectedSlot = slotOverride
		end
		if activeTab == tabName and backdrop.Visible and not slotOverride then
			close()
			return
		end
		local wasClosed = not backdrop.Visible
		activeTab = tabName
		backdrop.Visible = true
		body.CanvasPosition = Vector2.zero
		refresh(state)
		if wasClosed then
			shellScale.Scale = 0.90
			TweenService:Create(shellScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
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
