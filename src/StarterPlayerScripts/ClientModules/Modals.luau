--!strict
-- Cozy sunlit modals for Bit Shop, Museum & Pedestals, Quarry, Index, Rebirth, Store, and Offline Welcome.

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

local TAB_THEMES: { [string]: Color3 } = {
	BitShop = UiKit.Colors.Coral,
	Museum = UiKit.Colors.Cash,
	Quarry = UiKit.Colors.Power,
	Index = UiKit.Colors.Luck,
	Rebirth = UiKit.Colors.Purple,
	Store = UiKit.Colors.Pink,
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
		color = color or UiKit.Colors.TextMuted,
		font = Enum.Font.FredokaOne,
		textSize = 15,
		alignX = Enum.TextXAlignment.Left,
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
	overlay.BackgroundColor3 = Color3.fromRGB(42, 28, 18)
	overlay.BackgroundTransparency = 0.45
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.BorderSizePixel = 0
	overlay.Parent = screenGui

	local card = UiKit.makeFrame({
		name = "OfflineCard",
		size = UDim2.fromOffset(400, 278),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = UiKit.Colors.PanelBg,
		radius = 22,
		strokeThickness = 3.5,
		parent = overlay,
	})
	card.ClipsDescendants = true
	card.Active = true

	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 0.88
	cardScale.Parent = card
	TweenService:Create(cardScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	local banner = UiKit.makeFrame({
		name = "Header",
		size = UDim2.new(1, 0, 0, 56),
		color = UiKit.Colors.Power,
		stroke = false,
		gloss = true,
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
		textSize = 24,
		textStroke = true,
		parent = banner,
	})

	local hrs = math.floor(seconds / 3600)
	local mins = math.floor((seconds % 3600) / 60)
	UiKit.makeLabel({
		size = UDim2.new(1, -32, 0, 44),
		position = UDim2.fromOffset(16, 70),
		text = string.format("Your Museum earned passive cash while you were away (%dh %dm):", hrs, mins),
		color = UiKit.Colors.TextMuted,
		font = Enum.Font.GothamBold,
		textSize = 14,
		parent = card,
	})

	local earnPill = UiKit.makeFrame({
		size = UDim2.fromOffset(310, 56),
		position = UDim2.new(0.5, 0, 0, 126),
		anchorPoint = Vector2.new(0.5, 0),
		color = Color3.fromRGB(232, 250, 235),
		radius = 16,
		strokeColor = UiKit.Colors.Cash,
		strokeThickness = 2.5,
		parent = card,
	})
	UiKit.makeLabel({
		size = UDim2.fromScale(1, 1),
		text = "+$" .. DrillMath.formatNumber(earned) .. " in Vault!",
		color = UiKit.Colors.CashDark,
		textSize = 26,
		parent = earnPill,
	})

	local btn = UiKit.makeButton({
		size = UDim2.fromOffset(230, 48),
		position = UDim2.new(0.5, 0, 1, -22),
		anchorPoint = Vector2.new(0.5, 1),
		text = "Collect at Vault!",
		color = UiKit.Colors.Cash,
		textSize = 18,
		radius = 14,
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
	backdrop.BackgroundColor3 = Color3.fromRGB(42, 28, 18)
	backdrop.BackgroundTransparency = 0.45
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.Parent = screenGui

	local window = UiKit.makeFrame({
		name = "ModalWindow",
		size = UDim2.new(0.90, 0, 0.84, 0),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = UiKit.Colors.PanelBg,
		radius = 22,
		strokeThickness = 3.5,
		parent = backdrop,
	})
	window.ClipsDescendants = true
	window.Active = true

	local windowScale = Instance.new("UIScale")
	windowScale.Scale = 1
	windowScale.Parent = window

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MaxSize = Vector2.new(820, 560)
	sizeConstraint.MinSize = Vector2.new(320, 360)
	sizeConstraint.Parent = window

	local header = UiKit.makeFrame({
		name = "Header",
		size = UDim2.new(1, 0, 0, 60),
		color = UiKit.Colors.Coral,
		stroke = false,
		gloss = true,
		parent = window,
	})
	UiKit.makeFrame({
		name = "HeaderDivider",
		size = UDim2.new(1, 0, 0, 3),
		position = UDim2.new(0, 0, 1, 0),
		anchorPoint = Vector2.new(0, 1),
		color = UiKit.Colors.Stroke,
		stroke = false,
		parent = header,
	})

	local titleLbl = UiKit.makeLabel({
		name = "Title",
		size = UDim2.new(1, -240, 1, -4),
		position = UDim2.fromOffset(20, 0),
		text = "MENU",
		color = UiKit.Colors.TextOnColor,
		textSize = 23,
		alignX = Enum.TextXAlignment.Left,
		textStroke = true,
		truncate = true,
		parent = header,
	})

	local subtitlePill, subtitleLbl = UiKit.makePill({
		name = "SubtitlePill",
		height = 30,
		position = UDim2.new(1, -60, 0.5, -1),
		anchorPoint = Vector2.new(1, 0.5),
		text = "",
		color = UiKit.Colors.PanelBg,
		textColor = UiKit.Colors.TextMain,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 2,
		textSize = 13,
		paddingX = 12,
		parent = header,
	})

	local closeBtn = UiKit.makeButton({
		name = "CloseBtn",
		size = UDim2.fromOffset(38, 38),
		position = UDim2.new(1, -12, 0.5, -1),
		anchorPoint = Vector2.new(1, 0.5),
		text = "X",
		color = UiKit.Colors.Danger,
		textSize = 18,
		radius = 12,
		parent = header,
	})

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -24, 1, -70)
	body.Position = UDim2.fromOffset(12, 64)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = UiKit.Colors.Stroke
	body.ScrollBarImageTransparency = 0.35
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.Parent = window

	UiKit.addPadding(body, 6, 8, 8, 4)

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = body

	local activeTab: string? = nil
	local selectedSlot: number = 1
	local lastState: { [string]: any }? = nil

	local function close()
		activeTab = nil
		backdrop.Visible = false
	end
	closeBtn.Activated:Connect(close)
	backdrop.Activated:Connect(close)

	local function setHeader(tabId: string, titleText: string, subtitleText: string)
		header.BackgroundColor3 = TAB_THEMES[tabId] or UiKit.Colors.Accent
		titleLbl.Text = titleText
		subtitlePill.Visible = subtitleText ~= ""
		subtitleLbl.Text = subtitleText
	end

	local refresh: (state: { [string]: any }) -> ()

	local function renderBitShop(state: { [string]: any })
		local profile = state.profile
		local shop = state.shop or { stock = {}, secondsLeft = 0 }
		setHeader("BitShop", "DRILL BIT SHOP", "Restock " .. formatTimer(shop.secondsLeft or 0))

		local topRow = UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, 42),
			color = UiKit.Colors.CardTint,
			radius = 12,
			strokeColor = UiKit.Colors.StrokeSoft,
			strokeThickness = 2,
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
			size = UDim2.fromOffset(134, 30),
			position = UDim2.new(1, -8, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			text = "Restock Now",
			color = UiKit.Colors.Purple,
			textSize = 13,
			radius = 9,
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
		grid.CellSize = UDim2.new(0.25, -6, 0, 200)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = bitGrid

		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			local stockCount = (shop.stock and shop.stock[bitDef.id]) or 0
			local owned = if bitDef.infinite then 999 else (profile.bits[bitDef.id] or 0)
			local isEquipped = profile.equippedBitId == bitDef.id
			local isSoldOut = (not bitDef.infinite) and stockCount == 0

			local card = UiKit.makeFrame({
				name = "BitCard_" .. bitDef.id,
				size = UDim2.fromOffset(180, 200),
				color = if isEquipped
					then Color3.fromRGB(238, 252, 240)
					elseif isSoldOut then UiKit.Colors.CardTint
					else UiKit.Colors.CardBg,
				radius = 14,
				strokeColor = if isEquipped
					then UiKit.Colors.Cash
					elseif (not bitDef.infinite and stockCount > 0) then UiKit.Colors.Stroke
					else UiKit.Colors.StrokeSoft,
				strokeThickness = if isEquipped then 2.5 else 2,
				parent = bitGrid,
			})
			card.LayoutOrder = bitDef.order

			-- Top strip: left medallion + right stock/owned pills
			local medallion = UiKit.makeFrame({
				size = UDim2.fromOffset(40, 40),
				position = UDim2.fromOffset(10, 10),
				color = bitDef.color,
				radius = 12,
				strokeThickness = 2,
				gloss = true,
				parent = card,
			})
			local gem = UiKit.makeFrame({
				size = UDim2.fromOffset(14, 14),
				position = UDim2.fromScale(0.5, 0.5),
				anchorPoint = Vector2.new(0.5, 0.5),
				color = bitDef.accentColor,
				radius = 4,
				strokeThickness = 1.5,
				parent = medallion,
			})
			gem.Rotation = 45

			local stockPillText = if bitDef.infinite
				then "Unlimited"
				elseif stockCount > 0 then ("Stock: " .. stockCount)
				else "Sold Out"
			local stockPillBg = if bitDef.infinite
				then UiKit.Colors.CardTint
				elseif stockCount > 0 then UiKit.Colors.Cash
				else UiKit.Colors.Danger
			local stockPillTxtCol = if bitDef.infinite then UiKit.Colors.TextMuted else UiKit.Colors.TextOnColor
			local stockPillStroke = if bitDef.infinite then UiKit.Colors.StrokeSoft else UiKit.darken(stockPillBg, 0.35)

			UiKit.makePill({
				height = 20,
				position = UDim2.new(1, -9, 0, 10),
				anchorPoint = Vector2.new(1, 0),
				text = stockPillText,
				color = stockPillBg,
				textColor = stockPillTxtCol,
				strokeColor = stockPillStroke,
				strokeThickness = 1.5,
				textSize = 10,
				paddingX = 7,
				parent = card,
			})

			if isEquipped then
				UiKit.makePill({
					height = 18,
					position = UDim2.new(1, -9, 0, 33),
					anchorPoint = Vector2.new(1, 0),
					text = "EQUIPPED",
					color = UiKit.Colors.Cash,
					textColor = UiKit.Colors.TextOnColor,
					strokeColor = UiKit.Colors.CashDark,
					strokeThickness = 1.5,
					textSize = 9,
					paddingX = 7,
					parent = card,
				})
			elseif not bitDef.infinite then
				UiKit.makeLabel({
					size = UDim2.fromOffset(110, 16),
					position = UDim2.new(1, -10, 0, 34),
					anchorPoint = Vector2.new(1, 0),
					text = "Owned: " .. owned,
					color = if owned > 0 then UiKit.Colors.LuckDark else UiKit.Colors.TextMuted,
					font = Enum.Font.GothamBold,
					textSize = 11,
					alignX = Enum.TextXAlignment.Right,
					parent = card,
				})
			end

			-- Bit Name
			UiKit.makeLabel({
				size = UDim2.new(1, -16, 0, 22),
				position = UDim2.fromOffset(8, 56),
				text = bitDef.name,
				color = UiKit.Colors.TextMain,
				textSize = 15,
				truncate = true,
				parent = card,
			})

			-- Stat Chips Row 1: Luck + Depth
			local chipsRow = Instance.new("Frame")
			chipsRow.Size = UDim2.new(1, -12, 0, 21)
			chipsRow.Position = UDim2.fromOffset(6, 80)
			chipsRow.BackgroundTransparency = 1
			chipsRow.Parent = card
			local cLayout = Instance.new("UIListLayout")
			cLayout.FillDirection = Enum.FillDirection.Horizontal
			cLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			cLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			cLayout.SortOrder = Enum.SortOrder.LayoutOrder
			cLayout.Padding = UDim.new(0, 4)
			cLayout.Parent = chipsRow

			local luckPill = UiKit.makePill({
				height = 19,
				text = string.format("x%.1f Luck", bitDef.luckMult),
				color = Color3.fromRGB(230, 246, 255),
				textColor = UiKit.Colors.LuckDark,
				strokeColor = UiKit.Colors.Luck,
				strokeThickness = 1.5,
				textSize = 10,
				paddingX = 6,
				parent = chipsRow,
			})
			luckPill.LayoutOrder = 1

			local depthPill = UiKit.makePill({
				height = 19,
				text = string.format("x%.2f Depth", bitDef.depthMult),
				color = Color3.fromRGB(255, 244, 218),
				textColor = UiKit.Colors.PowerDark,
				strokeColor = UiKit.Colors.Power,
				strokeThickness = 1.5,
				textSize = 10,
				paddingX = 6,
				parent = chipsRow,
			})
			depthPill.LayoutOrder = 2

			-- Stat Row 2: Mutation bonus or Starter subtitle
			if bitDef.mutationBonus > 0 then
				UiKit.makePill({
					height = 19,
					position = UDim2.new(0.5, 0, 0, 104),
					anchorPoint = Vector2.new(0.5, 0),
					text = string.format("+%d%% Mut", math.floor(bitDef.mutationBonus * 100)),
					color = Color3.fromRGB(244, 232, 255),
					textColor = Color3.fromRGB(116, 46, 186),
					strokeColor = UiKit.Colors.Purple,
					strokeThickness = 1.5,
					textSize = 10,
					paddingX = 7,
					parent = card,
				})
			else
				UiKit.makeLabel({
					size = UDim2.new(1, -16, 0, 18),
					position = UDim2.fromOffset(8, 104),
					text = "Starter Bit",
					color = UiKit.Colors.TextMuted,
					font = Enum.Font.GothamBold,
					textSize = 11,
					parent = card,
				})
			end

			-- Bottom Action Buttons
			if bitDef.infinite then
				if isEquipped then
					UiKit.makePill({
						height = 30,
						position = UDim2.new(0.5, 0, 1, -12),
						anchorPoint = Vector2.new(0.5, 1),
						text = "ACTIVE BIT",
						color = UiKit.Colors.Cash,
						textColor = UiKit.Colors.TextOnColor,
						strokeColor = UiKit.Colors.CashDark,
						strokeThickness = 2,
						textSize = 12,
						paddingX = 14,
						parent = card,
					})
				else
					local eqBtn = UiKit.makeButton({
						size = UDim2.new(1, -18, 0, 34),
						position = UDim2.new(0.5, 0, 1, -10),
						anchorPoint = Vector2.new(0.5, 1),
						text = "Equip",
						color = UiKit.Colors.Accent,
						textSize = 14,
						radius = 10,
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
						color = UiKit.Colors.Accent,
						textSize = 12,
						radius = 9,
						parent = card,
					})
					eqBtn.Activated:Connect(function()
						actions.selectBit(bitDef.id)
					end)
				end

				local canBuy = stockCount > 0 and profile.cash >= bitDef.cost
				local buyBtn = UiKit.makeButton({
					size = UDim2.new(1, -18, 0, if hasEquipBtn then 32 else 38),
					position = UDim2.new(0.5, 0, 1, -10),
					anchorPoint = Vector2.new(0.5, 1),
					text = if stockCount == 0 then "Sold Out" else ("$" .. DrillMath.formatNumber(bitDef.cost)),
					color = if canBuy then UiKit.Colors.Cash else UiKit.Colors.Disabled,
					textColor = if canBuy then UiKit.Colors.TextOnColor else UiKit.Colors.TextMain,
					textSize = if hasEquipBtn then 14 else 15,
					radius = 11,
					parent = card,
				})
				buyBtn.Activated:Connect(function()
					actions.buyBit(bitDef.id, 1)
				end)
			end
		end
	end

	local function renderMuseum(state: { [string]: any })
		local profile = state.profile
		setHeader("Museum", "MUSEUM & PEDESTALS", string.format("+$%s/s", DrillMath.formatNumber(state.cashPerSec or 0)))

		local controls = UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, 56),
			color = UiKit.Colors.CardTint,
			radius = 14,
			strokeColor = UiKit.Colors.StrokeSoft,
			strokeThickness = 2,
			parent = body,
		})

		local placeBestBtn = UiKit.makeButton({
			size = UDim2.fromOffset(132, 38),
			position = UDim2.fromOffset(10, 9),
			text = "Place Best",
			color = UiKit.Colors.Cash,
			textSize = 14,
			radius = 10,
			parent = controls,
		})
		placeBestBtn.Activated:Connect(function()
			actions.museum({ action = "PlaceBest" })
		end)

		local sellDupsBtn = UiKit.makeButton({
			size = UDim2.fromOffset(134, 38),
			position = UDim2.fromOffset(150, 9),
			text = "Sell Dupes",
			color = UiKit.Colors.Danger,
			textSize = 14,
			radius = 10,
			parent = controls,
		})
		sellDupsBtn.Activated:Connect(function()
			actions.museum({ action = "SellDuplicates" })
		end)

		local nextSlot = profile.unlockedSlots + 1
		local unlockCost = GameConfig.SLOT_UNLOCK_COSTS[nextSlot]
		local unlockBtn = UiKit.makeButton({
			size = UDim2.fromOffset(204, 38),
			position = UDim2.new(1, -10, 0, 9),
			anchorPoint = Vector2.new(1, 0),
			text = if unlockCost then ("Unlock #" .. nextSlot .. " ($" .. DrillMath.formatNumber(unlockCost) .. ")") else "All 12 Slots Open!",
			color = if unlockCost then UiKit.Colors.Purple else UiKit.Colors.Disabled,
			textColor = if unlockCost then UiKit.Colors.TextOnColor else UiKit.Colors.TextMain,
			textSize = 14,
			radius = 10,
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
			UiKit.Colors.TextMain
		)

		-- AutomaticSize Y fixes grid overlap across all screen widths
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

			local bgColor = if not unlocked
				then Color3.fromRGB(224, 214, 198)
				elseif fDef then Color3.fromRGB(228, 248, 232)
				else UiKit.Colors.CardBg

			local txtColor = if not unlocked
				then UiKit.Colors.TextMuted
				elseif fDef then UiKit.Colors.CashDark
				else UiKit.Colors.TextMain

			local slotBtn = UiKit.makeButton({
				size = UDim2.fromOffset(160, 62),
				text = labelTxt,
				color = bgColor,
				textColor = txtColor,
				textSize = 12,
				radius = 12,
				strokeColor = if isSelected then UiKit.Colors.Power elseif fDef then UiKit.Colors.Cash else UiKit.Colors.StrokeSoft,
				strokeThickness = if isSelected then 3 else 2,
				textStroke = false,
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
			UiKit.Colors.LuckDark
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
				radius = 12,
				strokeColor = UiKit.Colors.StrokeSoft,
				strokeThickness = 2,
				parent = body,
			})
			UiKit.makeLabel({
				size = UDim2.new(1, -24, 1, 0),
				position = UDim2.fromOffset(12, 0),
				text = "Bag is empty! Cross the launch strip at your Drill Rig to unearth finds.",
				color = UiKit.Colors.TextMuted,
				font = Enum.Font.GothamBold,
				textSize = 14,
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
				size = UDim2.new(1, 0, 0, 72),
				color = if placedSlot then Color3.fromRGB(238, 252, 240) else UiKit.Colors.CardBg,
				radius = 12,
				strokeColor = if placedSlot then UiKit.Colors.Cash else UiKit.Colors.StrokeSoft,
				strokeThickness = 2,
				parent = body,
			})

			UiKit.makeFrame({
				size = UDim2.fromOffset(6, 52),
				position = UDim2.fromOffset(10, 10),
				color = rarityDef.color,
				radius = 3,
				stroke = false,
				parent = row,
			})

			local infoTitle = (if findDef then findDef.name else item.findId)
				.. (if placedSlot then ("  [Slot #" .. placedSlot .. "]") else "")
			UiKit.makeLabel({
				size = UDim2.new(1, -220, 0, 24),
				position = UDim2.fromOffset(24, 8),
				text = infoTitle,
				color = UiKit.Colors.TextMain,
				textSize = 16,
				alignX = Enum.TextXAlignment.Left,
				truncate = true,
				parent = row,
			})

			local badgeRow = Instance.new("Frame")
			badgeRow.Size = UDim2.new(1, -220, 0, 26)
			badgeRow.Position = UDim2.fromOffset(24, 36)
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
				strokeColor = UiKit.darken(rarityDef.color, 0.35),
				strokeThickness = 1.5,
				textSize = 11,
				textStroke = true,
				paddingX = 8,
				parent = badgeRow,
			})

			if item.mutationId ~= "Normal" then
				UiKit.makePill({
					height = 22,
					text = mutDef.name,
					color = mutDef.color,
					textColor = UiKit.Colors.TextOnColor,
					strokeColor = UiKit.darken(mutDef.color, 0.35),
					strokeThickness = 1.5,
					textSize = 11,
					textStroke = true,
					paddingX = 8,
					parent = badgeRow,
				})
			end

			UiKit.makePill({
				height = 22,
				text = "$" .. DrillMath.formatNumber(cps) .. "/s",
				color = Color3.fromRGB(232, 250, 235),
				textColor = UiKit.Colors.CashDark,
				strokeColor = UiKit.Colors.Cash,
				strokeThickness = 1.5,
				textSize = 11,
				paddingX = 8,
				parent = badgeRow,
			})

			if not placedSlot then
				local pBtn = UiKit.makeButton({
					size = UDim2.fromOffset(92, 38),
					position = UDim2.new(1, -96, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "Place #" .. selectedSlot,
					color = UiKit.Colors.Cash,
					textSize = 13,
					radius = 10,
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
					color = UiKit.Colors.Danger,
					textSize = 13,
					radius = 10,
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
					color = UiKit.Colors.Accent,
					textSize = 14,
					radius = 10,
					parent = row,
				})
				remBtn.Activated:Connect(function()
					actions.museum({ action = "RemoveFind", slotIndex = placedSlot })
				end)
			end
		end
	end

	local function renderQuarry(state: { [string]: any })
		local profile = state.profile
		setHeader("Quarry", "QUARRY BOULDERS", "Tier " .. profile.rigTier .. "/" .. #GameConfig.RIG_TIERS)

		for _, rigDef in ipairs(GameConfig.RIG_TIERS) do
			local owned = profile.rigTier >= rigDef.tier
			local isNext = profile.rigTier + 1 == rigDef.tier
			local card = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 78),
				color = if owned then Color3.fromRGB(238, 252, 240) else UiKit.Colors.CardBg,
				radius = 14,
				strokeColor = if isNext then UiKit.Colors.Power elseif owned then UiKit.Colors.Cash else UiKit.Colors.StrokeSoft,
				strokeThickness = if isNext then 2.5 else 2,
				parent = body,
			})

			local boulderBadge = UiKit.makeFrame({
				size = UDim2.fromOffset(48, 48),
				position = UDim2.fromOffset(14, 15),
				color = rigDef.color,
				radius = 14,
				strokeThickness = 2,
				gloss = true,
				parent = card,
			})
			UiKit.makeLabel({
				size = UDim2.fromScale(1, 1),
				text = "T" .. rigDef.tier,
				color = UiKit.Colors.TextOnColor,
				textSize = 16,
				textStroke = true,
				parent = boulderBadge,
			})

			UiKit.makeLabel({
				size = UDim2.new(1, -250, 0, 26),
				position = UDim2.fromOffset(74, 12),
				text = rigDef.name,
				color = UiKit.Colors.TextMain,
				textSize = 18,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})
			UiKit.makePill({
				height = 24,
				position = UDim2.fromOffset(74, 42),
				text = string.format("+%s Power/sec", DrillMath.formatNumber(rigDef.powerPerSec)),
				color = Color3.fromRGB(255, 244, 218),
				textColor = UiKit.Colors.PowerDark,
				strokeColor = UiKit.Colors.Power,
				strokeThickness = 1.5,
				textSize = 12,
				paddingX = 10,
				parent = card,
			})

			local btnText = if owned
				then "OWNED"
				elseif isNext then ("$" .. DrillMath.formatNumber(rigDef.cost))
				else ("$" .. DrillMath.formatNumber(rigDef.cost))
			local canBuy = isNext and profile.cash >= rigDef.cost
			local btnColor = if owned
				then UiKit.Colors.Cash
				elseif canBuy then UiKit.Colors.Power
				else UiKit.Colors.Disabled

			local btn = UiKit.makeButton({
				size = UDim2.fromOffset(148, 42),
				position = UDim2.new(1, -14, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = btnText,
				color = btnColor,
				textColor = if (owned or canBuy) then UiKit.Colors.TextOnColor else UiKit.Colors.TextMain,
				textSize = 15,
				radius = 12,
				parent = card,
			})
			btn.Activated:Connect(function()
				if isNext then
					actions.buyRig()
				end
			end)
		end
	end

	local function renderIndex(state: { [string]: any })
		local profile = state.profile
		local uniqueCount = state.uniqueIndexCount or 0
		local totalFinds = #GameConfig.FINDS
		local bonus = DrillMath.getIndexLuckBonus(uniqueCount)
		setHeader("Index", "MUSEUM INDEX", string.format("%d/%d (+%d%% Luck)", uniqueCount, totalFinds, math.floor(bonus * 100)))

		local mileCard = UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, 74),
			color = UiKit.Colors.CardTint,
			radius = 14,
			strokeColor = UiKit.Colors.StrokeSoft,
			strokeThickness = 2,
			parent = body,
		})
		UiKit.makeLabel({
			size = UDim2.new(1, -24, 0, 24),
			position = UDim2.fromOffset(12, 8),
			text = "Luck Milestones:  6 (+15%)   •   12 (+35%)   •   18 (+70%)   •   24 (+125%)",
			color = UiKit.Colors.LuckDark,
			font = Enum.Font.GothamBold,
			textSize = 13,
			parent = mileCard,
		})

		local barTrack = UiKit.makeFrame({
			size = UDim2.new(1, -28, 0, 18),
			position = UDim2.fromOffset(14, 40),
			color = Color3.fromRGB(224, 210, 186),
			radius = 9,
			strokeColor = UiKit.Colors.StrokeSoft,
			strokeThickness = 1.5,
			parent = mileCard,
		})
		barTrack.ClipsDescendants = true
		local pct = math.clamp(uniqueCount / math.max(1, totalFinds), 0, 1)
		if pct > 0 then
			UiKit.makeFrame({
				size = UDim2.fromScale(pct, 1),
				color = UiKit.Colors.Luck,
				radius = 9,
				stroke = false,
				gloss = true,
				parent = barTrack,
			})
		end

		local gridHolder = Instance.new("Frame")
		gridHolder.Size = UDim2.new(1, 0, 0, 0)
		gridHolder.AutomaticSize = Enum.AutomaticSize.Y
		gridHolder.BackgroundTransparency = 1
		gridHolder.Parent = body
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(0.25, -6, 0, 82)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = gridHolder

		for idx, findDef in ipairs(GameConfig.FINDS) do
			local found = profile.discovered[findDef.id] == true
			local rarityDef = GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common
			local tile = UiKit.makeFrame({
				size = UDim2.fromOffset(160, 82),
				color = if found then UiKit.Colors.CardBg else UiKit.Colors.CardTint,
				radius = 12,
				strokeColor = if found then rarityDef.color else UiKit.Colors.StrokeSoft,
				strokeThickness = if found then 2.5 else 1.5,
				parent = gridHolder,
			})
			tile.LayoutOrder = idx
			tile.ClipsDescendants = true

			if found then
				UiKit.makeFrame({
					size = UDim2.new(1, 0, 0, 6),
					color = rarityDef.color,
					stroke = false,
					parent = tile,
				})
			end

			UiKit.makeLabel({
				size = UDim2.new(1, -12, 0, 34),
				position = UDim2.fromOffset(6, 10),
				text = if found then findDef.name else "???",
				color = if found then UiKit.Colors.TextMain else UiKit.Colors.TextMuted,
				textSize = 14,
				truncate = true,
				parent = tile,
			})

			local oneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(findDef.id, "Normal"))
			UiKit.makeLabel({
				size = UDim2.new(1, -12, 0, 28),
				position = UDim2.fromOffset(6, 46),
				text = string.format("%s • %s\n%s", findDef.rarity, oneInStr, findDef.stratumId),
				color = if found then UiKit.darken(rarityDef.color, 0.25) else UiKit.Colors.TextMuted,
				font = Enum.Font.GothamBold,
				textSize = 10,
				parent = tile,
			})
		end
	end

	local function renderRebirth(state: { [string]: any })
		local profile = state.profile
		local curMult = DrillMath.getRebirthMultiplier(profile.rebirths)
		local nextMult = DrillMath.getRebirthMultiplier(profile.rebirths + 1)
		local cost = DrillMath.getRebirthCost(profile.rebirths)
		local reqDepth = GameConfig.REBIRTH.minBestDepth
		setHeader("Rebirth", "REBIRTH ALTAR", string.format("Rebirths: %d (%.1fx)", profile.rebirths, curMult))

		local card = UiKit.makeFrame({
			size = UDim2.new(1, 0, 0, 344),
			color = UiKit.Colors.CardBg,
			radius = 16,
			strokeColor = UiKit.Colors.Purple,
			strokeThickness = 2.5,
			parent = body,
		})

		local multBanner = UiKit.makeFrame({
			size = UDim2.new(1, -24, 0, 48),
			position = UDim2.fromOffset(12, 12),
			color = Color3.fromRGB(244, 232, 255),
			radius = 12,
			strokeColor = UiKit.Colors.Purple,
			strokeThickness = 2,
			parent = card,
		})
		UiKit.makeLabel({
			size = UDim2.fromScale(1, 1),
			text = string.format("Ascend to Rebirth #%d   (%.1fx  →  %.1fx Cash & Power)", profile.rebirths + 1, curMult, nextMult),
			color = Color3.fromRGB(116, 46, 186),
			textSize = 18,
			parent = multBanner,
		})

		-- Keeps vs Resets summary columns
		local resetBox = UiKit.makeFrame({
			size = UDim2.new(0.5, -18, 0, 74),
			position = UDim2.fromOffset(12, 72),
			color = Color3.fromRGB(255, 240, 236),
			radius = 12,
			strokeColor = UiKit.Colors.Danger,
			strokeThickness = 1.5,
			parent = card,
		})
		UiKit.makeLabel({
			size = UDim2.new(1, -16, 1, -8),
			position = UDim2.fromOffset(8, 4),
			text = "RESETS:\nCash, Power, Quarry, Bits & Bag",
			color = UiKit.darken(UiKit.Colors.Danger, 0.2),
			font = Enum.Font.GothamBold,
			textSize = 12,
			parent = resetBox,
		})

		local keepBox = UiKit.makeFrame({
			size = UDim2.new(0.5, -18, 0, 74),
			position = UDim2.new(0.5, 6, 0, 72),
			color = Color3.fromRGB(234, 250, 236),
			radius = 12,
			strokeColor = UiKit.Colors.Cash,
			strokeThickness = 1.5,
			parent = card,
		})
		UiKit.makeLabel({
			size = UDim2.new(1, -16, 1, -8),
			position = UDim2.fromOffset(8, 4),
			text = "KEEPS FOREVER:\nIndex, Pedestal Slots & Passes",
			color = UiKit.Colors.CashDark,
			font = Enum.Font.GothamBold,
			textSize = 12,
			parent = keepBox,
		})

		-- Requirement progress bars
		local hasCash = profile.cash >= cost
		local cashPct = math.clamp(profile.cash / math.max(1, cost), 0, 1)
		local req1 = UiKit.makeFrame({
			size = UDim2.new(1, -24, 0, 36),
			position = UDim2.fromOffset(12, 160),
			color = UiKit.Colors.CardTint,
			radius = 10,
			strokeColor = if hasCash then UiKit.Colors.Cash else UiKit.Colors.StrokeSoft,
			strokeThickness = 2,
			parent = card,
		})
		req1.ClipsDescendants = true
		if cashPct > 0 then
			local fill = UiKit.makeFrame({
				size = UDim2.fromScale(cashPct, 1),
				color = if hasCash then Color3.fromRGB(210, 246, 214) else Color3.fromRGB(255, 224, 198),
				stroke = false,
				parent = req1,
			})
			fill.ZIndex = 1
		end
		local req1Lbl = UiKit.makeLabel({
			size = UDim2.new(1, -20, 1, 0),
			position = UDim2.fromOffset(10, 0),
			text = string.format("Cash: $%s / $%s  (%s)", DrillMath.formatNumber(profile.cash), DrillMath.formatNumber(cost), if hasCash then "READY!" else "Need More"),
			color = if hasCash then UiKit.Colors.CashDark else UiKit.Colors.TextMain,
			font = Enum.Font.GothamBold,
			textSize = 14,
			parent = req1,
		})
		req1Lbl.ZIndex = 2

		local hasDepth = profile.bestDepth >= reqDepth
		local depthPct = math.clamp(profile.bestDepth / math.max(1, reqDepth), 0, 1)
		local req2 = UiKit.makeFrame({
			size = UDim2.new(1, -24, 0, 36),
			position = UDim2.fromOffset(12, 206),
			color = UiKit.Colors.CardTint,
			radius = 10,
			strokeColor = if hasDepth then UiKit.Colors.Cash else UiKit.Colors.StrokeSoft,
			strokeThickness = 2,
			parent = card,
		})
		req2.ClipsDescendants = true
		if depthPct > 0 then
			local fill2 = UiKit.makeFrame({
				size = UDim2.fromScale(depthPct, 1),
				color = if hasDepth then Color3.fromRGB(210, 246, 214) else Color3.fromRGB(216, 236, 255),
				stroke = false,
				parent = req2,
			})
			fill2.ZIndex = 1
		end
		local req2Lbl = UiKit.makeLabel({
			size = UDim2.new(1, -20, 1, 0),
			position = UDim2.fromOffset(10, 0),
			text = string.format("Best Depth: %dm / %dm  (%s)", profile.bestDepth, reqDepth, if hasDepth then "READY!" else "Drill Deeper"),
			color = if hasDepth then UiKit.Colors.CashDark else UiKit.Colors.TextMain,
			font = Enum.Font.GothamBold,
			textSize = 14,
			parent = req2,
		})
		req2Lbl.ZIndex = 2

		local canRebirth = hasCash and hasDepth
		local rebBtn = UiKit.makeButton({
			size = UDim2.fromOffset(250, 50),
			position = UDim2.new(0.5, 0, 1, -20),
			anchorPoint = Vector2.new(0.5, 1),
			text = "REBIRTH NOW",
			color = if canRebirth then UiKit.Colors.Purple else UiKit.Colors.Disabled,
			textColor = if canRebirth then UiKit.Colors.TextOnColor else UiKit.Colors.TextMain,
			textSize = 19,
			radius = 14,
			parent = card,
		})
		rebBtn.Activated:Connect(function()
			if canRebirth then
				actions.meta({ action = "Rebirth" })
			end
		end)
	end

	local function renderStore(state: { [string]: any })
		local profile = state.profile
		setHeader("Store", "PASSES & BOOSTS", "Upgrades")

		makeSectionHeader(body, "Permanent Passes", UiKit.Colors.TextMain)

		for key, info in pairs(GameConfig.MONETIZATION.GamePasses) do
			local owned = (profile.passes :: any)[key] == true
			local card = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 82),
				color = if owned then Color3.fromRGB(238, 252, 240) else UiKit.Colors.CardBg,
				radius = 14,
				strokeColor = if owned then UiKit.Colors.Cash else UiKit.Colors.StrokeSoft,
				strokeThickness = 2,
				parent = body,
			})
			UiKit.makeLabel({
				size = UDim2.new(1, -196, 0, 26),
				position = UDim2.fromOffset(14, 10),
				text = info.name .. if owned then "  [ACTIVE]" else "",
				color = if owned then UiKit.Colors.CashDark else UiKit.Colors.TextMain,
				textSize = 18,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})
			UiKit.makeLabel({
				size = UDim2.new(1, -196, 0, 36),
				position = UDim2.fromOffset(14, 38),
				text = info.description,
				color = UiKit.Colors.TextMuted,
				font = Enum.Font.GothamBold,
				textSize = 12,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})

			local btnLabel = if info.id == 0
				then (if owned then "Dev: ON" else "Dev Toggle (" .. info.priceRobux .. " R$)")
				elseif owned then "OWNED"
				else (info.priceRobux .. " Robux")

			local btn = UiKit.makeButton({
				size = UDim2.fromOffset(164, 42),
				position = UDim2.new(1, -12, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = btnLabel,
				color = if owned then UiKit.Colors.Cash else UiKit.Colors.Purple,
				textSize = 14,
				radius = 12,
				parent = card,
			})
			btn.Activated:Connect(function()
				actions.meta({ action = "PromptPass", key = key })
			end)
		end

		makeSectionHeader(body, "Instant Boosts", UiKit.Colors.TextMain)

		for key, info in pairs(GameConfig.MONETIZATION.DevProducts) do
			local card = UiKit.makeFrame({
				size = UDim2.new(1, 0, 0, 82),
				color = UiKit.Colors.CardBg,
				radius = 14,
				strokeColor = UiKit.Colors.StrokeSoft,
				strokeThickness = 2,
				parent = body,
			})
			UiKit.makeLabel({
				size = UDim2.new(1, -196, 0, 26),
				position = UDim2.fromOffset(14, 10),
				text = info.name,
				color = UiKit.Colors.LuckDark,
				textSize = 18,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})
			UiKit.makeLabel({
				size = UDim2.new(1, -196, 0, 36),
				position = UDim2.fromOffset(14, 38),
				text = info.description,
				color = UiKit.Colors.TextMuted,
				font = Enum.Font.GothamBold,
				textSize = 12,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})
			local btn = UiKit.makeButton({
				size = UDim2.fromOffset(164, 42),
				position = UDim2.new(1, -12, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = if info.id == 0 then ("Dev Restock (" .. info.priceRobux .. " R$)") else (info.priceRobux .. " Robux"),
				color = UiKit.Colors.Accent,
				textSize = 14,
				radius = 12,
				parent = card,
			})
			btn.Activated:Connect(function()
				actions.meta({ action = "PromptProduct", key = key })
			end)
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
			windowScale.Scale = 0.90
			TweenService:Create(windowScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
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
