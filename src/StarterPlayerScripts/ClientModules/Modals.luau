--!strict
-- Modal panels for Bit Shop, Museum & Pedestals, Quarry Upgrades, Index, Rebirth, Store, and Offline Welcome.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

function Modals.showOfflineWelcome(screenGui: ScreenGui, earned: number, seconds: number, onGoVault: () -> ())
	local existing = screenGui:FindFirstChild("OfflineModal")
	if existing then
		existing:Destroy()
	end

	local overlay = UiKit.makeFrame({
		name = "OfflineModal",
		size = UDim2.fromScale(1, 1),
		color = Color3.new(0, 0, 0),
		transparency = 0.45,
		stroke = false,
		parent = screenGui,
	})

	local card = UiKit.makeFrame({
		size = UDim2.fromOffset(390, 270),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = UiKit.Colors.PanelBg,
		radius = 18,
		parent = overlay,
	})

	UiKit.makeLabel({
		size = UDim2.new(1, -24, 0, 38),
		position = UDim2.fromOffset(12, 16),
		text = "WELCOME BACK, EXCAVATOR!",
		color = UiKit.Colors.Power,
		textSize = 22,
		parent = card,
	})

	local hrs = math.floor(seconds / 3600)
	local mins = math.floor((seconds % 3600) / 60)
	UiKit.makeLabel({
		size = UDim2.new(1, -28, 0, 44),
		position = UDim2.fromOffset(14, 62),
		text = string.format("Your Museum ran while you were away (%dh %dm) and deposited:", hrs, mins),
		color = UiKit.Colors.TextMuted,
		font = Enum.Font.GothamBold,
		textSize = 15,
		parent = card,
	})

	UiKit.makeLabel({
		size = UDim2.new(1, -24, 0, 46),
		position = UDim2.fromOffset(12, 114),
		text = "+$" .. DrillMath.formatNumber(earned) .. " in Vault!",
		color = UiKit.Colors.Cash,
		textSize = 30,
		parent = card,
	})

	local btn = UiKit.makeButton({
		size = UDim2.fromOffset(220, 46),
		position = UDim2.new(0.5, 0, 1, -22),
		anchorPoint = Vector2.new(0.5, 1),
		text = "Collect at Vault!",
		color = UiKit.Colors.Cash,
		textColor = Color3.fromRGB(16, 26, 18),
		textSize = 18,
		parent = card,
	})
	btn.Activated:Connect(function()
		overlay:Destroy()
		onGoVault()
	end)
end

function Modals.createController(screenGui: ScreenGui, actions: Actions)
	local backdrop = UiKit.makeFrame({
		name = "ModalBackdrop",
		size = UDim2.fromScale(1, 1),
		color = Color3.new(0, 0, 0),
		transparency = 0.45,
		stroke = false,
		parent = screenGui,
	})
	backdrop.Visible = false

	local window = UiKit.makeFrame({
		name = "ModalWindow",
		size = UDim2.new(0.86, 0, 0.80, 0),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = UiKit.Colors.PanelBg,
		radius = 18,
		parent = backdrop,
	})
	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MaxSize = Vector2.new(780, 560)
	sizeConstraint.MinSize = Vector2.new(320, 340)
	sizeConstraint.Parent = window

	local header = UiKit.makeFrame({
		name = "Header",
		size = UDim2.new(1, 0, 0, 56),
		color = UiKit.Colors.PanelAlt,
		radius = 18,
		stroke = false,
		parent = window,
	})

	local titleLbl = UiKit.makeLabel({
		size = UDim2.new(1, -120, 1, 0),
		position = UDim2.fromOffset(20, 0),
		text = "MENU",
		color = UiKit.Colors.TextMain,
		textSize = 24,
		alignX = Enum.TextXAlignment.Left,
		parent = header,
	})

	local subtitleLbl = UiKit.makeLabel({
		size = UDim2.fromOffset(220, 28),
		position = UDim2.new(1, -60, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		text = "",
		color = UiKit.Colors.Power,
		font = Enum.Font.GothamBold,
		textSize = 14,
		alignX = Enum.TextXAlignment.Right,
		parent = header,
	})

	local closeBtn = UiKit.makeButton({
		size = UDim2.fromOffset(36, 36),
		position = UDim2.new(1, -12, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		text = "X",
		color = UiKit.Colors.Danger,
		textSize = 18,
		radius = 10,
		parent = header,
	})

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -24, 1, -72)
	body.Position = UDim2.fromOffset(12, 62)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 6
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.Parent = window

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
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

	local function renderBitShop(state: { [string]: any })
		local profile = state.profile
		local shop = state.shop or { stock = {}, secondsLeft = 0 }
		titleLbl.Text = "GLOBAL DRILL BIT SHOP"
		subtitleLbl.Text = "Restock in " .. formatTimer(shop.secondsLeft or 0)

		-- Top quick Restock DevProduct banner
		local topRow = UiKit.makeFrame({
			size = UDim2.new(1, -8, 0, 52),
			color = UiKit.Colors.CardBg,
			radius = 12,
			parent = body,
		})
		UiKit.makeLabel({
			size = UDim2.new(1, -180, 1, 0),
			position = UDim2.fromOffset(14, 0),
			text = "Shop refreshes globally every 4:00. Equip owned bits anytime!",
			color = UiKit.Colors.TextMuted,
			font = Enum.Font.GothamBold,
			textSize = 14,
			alignX = Enum.TextXAlignment.Left,
			parent = topRow,
		})
		local restockBtn = UiKit.makeButton({
			size = UDim2.fromOffset(156, 36),
			position = UDim2.new(1, -10, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			text = "Force Restock",
			color = UiKit.Colors.Purple,
			textSize = 14,
			parent = topRow,
		})
		restockBtn.Activated:Connect(function()
			actions.meta({ action = "PromptProduct", key = "ForceRestock" })
		end)

		for _, bitDef in ipairs(GameConfig.DRILL_BITS) do
			local stockCount = (shop.stock and shop.stock[bitDef.id]) or 0
			local owned = if bitDef.infinite then 999 else (profile.bits[bitDef.id] or 0)
			local isEquipped = profile.equippedBitId == bitDef.id

			local card = UiKit.makeFrame({
				size = UDim2.new(1, -8, 0, 86),
				color = UiKit.Colors.CardBg,
				radius = 12,
				parent = body,
			})

			local swatch = UiKit.makeFrame({
				size = UDim2.fromOffset(14, 62),
				position = UDim2.fromOffset(10, 12),
				color = bitDef.color,
				radius = 6,
				stroke = false,
				parent = card,
			})
			swatch.ZIndex = 2

			UiKit.makeLabel({
				size = UDim2.new(0.55, 0, 0, 26),
				position = UDim2.fromOffset(34, 8),
				text = bitDef.name .. if isEquipped then " [EQUIPPED]" else "",
				color = if isEquipped then UiKit.Colors.Cash else UiKit.Colors.TextMain,
				textSize = 18,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})

			UiKit.makeLabel({
				size = UDim2.new(0.62, 0, 0, 22),
				position = UDim2.fromOffset(34, 34),
				text = string.format("Luck x%.1f  |  Depth x%.2f  |  Mut +%d%%", bitDef.luckMult, bitDef.depthMult, math.floor(bitDef.mutationBonus * 100)),
				color = UiKit.Colors.Luck,
				font = Enum.Font.GothamBold,
				textSize = 13,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})

			local stockText = if bitDef.infinite
				then "Stock: Unlimited  |  Owned: Unlimited"
				else string.format("Stock: %d  |  Owned: %d", stockCount, owned)
			UiKit.makeLabel({
				size = UDim2.new(0.62, 0, 0, 20),
				position = UDim2.fromOffset(34, 58),
				text = stockText,
				color = if (not bitDef.infinite and stockCount == 0) then UiKit.Colors.Danger else UiKit.Colors.TextMuted,
				font = Enum.Font.GothamBold,
				textSize = 12,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})

			if owned > 0 and not isEquipped then
				local eqBtn = UiKit.makeButton({
					size = UDim2.fromOffset(82, 34),
					position = UDim2.new(1, -184, 0.5, 0),
					anchorPoint = Vector2.new(0, 0.5),
					text = "Equip",
					color = UiKit.Colors.Accent,
					textSize = 14,
					parent = card,
				})
				eqBtn.Activated:Connect(function()
					actions.selectBit(bitDef.id)
				end)
			end

			if not bitDef.infinite then
				local canBuy = stockCount > 0 and profile.cash >= bitDef.cost
				local buyBtn = UiKit.makeButton({
					size = UDim2.fromOffset(90, 44),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "$" .. DrillMath.formatNumber(bitDef.cost),
					color = if canBuy then UiKit.Colors.Cash else Color3.fromRGB(70, 74, 88),
					textColor = if canBuy then Color3.fromRGB(16, 26, 18) else UiKit.Colors.TextMuted,
					textSize = 16,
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
		titleLbl.Text = "MUSEUM & PEDESTALS"
		subtitleLbl.Text = string.format("Income: $%s/s", DrillMath.formatNumber(state.cashPerSec or 0))

		local controls = UiKit.makeFrame({
			size = UDim2.new(1, -8, 0, 56),
			color = UiKit.Colors.CardBg,
			radius = 12,
			parent = body,
		})

		local placeBestBtn = UiKit.makeButton({
			size = UDim2.fromOffset(145, 38),
			position = UDim2.fromOffset(10, 9),
			text = "Place Best",
			color = UiKit.Colors.Cash,
			textColor = Color3.fromRGB(16, 26, 18),
			textSize = 15,
			parent = controls,
		})
		placeBestBtn.Activated:Connect(function()
			actions.museum({ action = "PlaceBest" })
		end)

		local sellDupsBtn = UiKit.makeButton({
			size = UDim2.fromOffset(155, 38),
			position = UDim2.fromOffset(165, 9),
			text = "Sell Duplicates",
			color = UiKit.Colors.Danger,
			textSize = 15,
			parent = controls,
		})
		sellDupsBtn.Activated:Connect(function()
			actions.museum({ action = "SellDuplicates" })
		end)

		local nextSlot = profile.unlockedSlots + 1
		local unlockCost = GameConfig.SLOT_UNLOCK_COSTS[nextSlot]
		local unlockBtn = UiKit.makeButton({
			size = UDim2.fromOffset(210, 38),
			position = UDim2.new(1, -10, 0, 9),
			anchorPoint = Vector2.new(1, 0),
			text = if unlockCost then ("Unlock Slot #" .. nextSlot .. " ($" .. DrillMath.formatNumber(unlockCost) .. ")") else "All 12 Slots Unlocked!",
			color = if unlockCost then UiKit.Colors.Purple else Color3.fromRGB(70, 74, 88),
			textSize = 14,
			parent = controls,
		})
		unlockBtn.Activated:Connect(function()
			if unlockCost then
				actions.museum({ action = "UnlockSlot" })
			end
		end)

		-- Active Pedestal Slots selector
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

		UiKit.makeLabel({
			size = UDim2.new(1, -12, 0, 24),
			text = string.format("Pedestal Slots (%d/%d Unlocked) — Selected Slot #%d:", profile.unlockedSlots, GameConfig.MAX_PEDESTAL_SLOTS, selectedSlot),
			color = UiKit.Colors.Power,
			font = Enum.Font.GothamBold,
			textSize = 14,
			alignX = Enum.TextXAlignment.Left,
			parent = body,
		})

		local slotGrid = Instance.new("Frame")
		slotGrid.Size = UDim2.new(1, -8, 0, 128)
		slotGrid.BackgroundTransparency = 1
		slotGrid.Parent = body
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(172, 58)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.Parent = slotGrid

		for s = 1, GameConfig.MAX_PEDESTAL_SLOTS do
			local unlocked = s <= profile.unlockedSlots
			local uid = profile.placed[tostring(s)]
			local fInst = if uid then findsByUid[uid] else nil
			local fDef = if fInst then GameConfig.FindsById[fInst.findId] else nil

			local labelTxt = if not unlocked
				then ("Slot #" .. s .. "\nLocked")
				elseif fDef and fInst then string.format("#%d: %s\n%s", s, fDef.name, DrillMath.formatMultiplier(DrillMath.computeFindMultiplier(fInst.mutationId, profile.rebirths)))
				else ("Slot #" .. s .. "\nEmpty")

			local slotBtn = UiKit.makeButton({
				size = UDim2.fromOffset(172, 58),
				text = labelTxt,
				color = if s == selectedSlot
					then UiKit.Colors.Accent
					elseif not unlocked then Color3.fromRGB(58, 42, 48)
					elseif fDef then Color3.fromRGB(48, 72, 62)
					else UiKit.Colors.CardBg,
				textSize = 13,
				radius = 10,
				parent = slotGrid,
			})
			slotBtn.Activated:Connect(function()
				if not unlocked then
					actions.museum({ action = "UnlockSlot" })
				else
					selectedSlot = s
					if fInst then
						actions.museum({ action = "RemoveFind", slotIndex = s })
					elseif lastState then
						Modals.refresh(lastState)
					end
				end
			end)
		end

		UiKit.makeLabel({
			size = UDim2.new(1, -12, 0, 24),
			text = string.format("Inventory Bag (%d/%d Finds) — Click Place to put on Slot #%d:", #profile.finds, GameConfig.MAX_INVENTORY_FINDS, selectedSlot),
			color = UiKit.Colors.Luck,
			font = Enum.Font.GothamBold,
			textSize = 14,
			alignX = Enum.TextXAlignment.Left,
			parent = body,
		})

		local sortedFinds = table.clone(profile.finds)
		table.sort(sortedFinds, function(a, b)
			local rA = DrillMath.computeFindCashPerSec(a.findId, a.mutationId, profile.rebirths)
			local rB = DrillMath.computeFindCashPerSec(b.findId, b.mutationId, profile.rebirths)
			return rA > rB
		end)

		if #sortedFinds == 0 then
			UiKit.makeLabel({
				size = UDim2.new(1, -12, 0, 40),
				text = "Bag is empty! Head to your Drill Rig and excavate the Earth Column!",
				color = UiKit.Colors.TextMuted,
				textSize = 15,
				parent = body,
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
				size = UDim2.new(1, -8, 0, 62),
				color = UiKit.Colors.CardBg,
				radius = 10,
				parent = body,
			})

			local mutTag = if item.mutationId ~= "Normal" then ("[" .. mutDef.name .. "] ") else ""
			UiKit.makeLabel({
				size = UDim2.new(0.58, 0, 0, 26),
				position = UDim2.fromOffset(12, 6),
				text = mutTag .. (if findDef then findDef.name else item.findId) .. if placedSlot then (" [Slot #" .. placedSlot .. "]") else "",
				color = mutDef.color,
				textSize = 16,
				alignX = Enum.TextXAlignment.Left,
				parent = row,
			})

			local baseOneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(item.findId, item.mutationId))
			local multStr = DrillMath.formatMultiplier(DrillMath.computeFindMultiplier(item.mutationId, profile.rebirths))
			UiKit.makeLabel({
				size = UDim2.new(0.58, 0, 0, 20),
				position = UDim2.fromOffset(12, 34),
				text = string.format("%s (%s) | %s | $%s/s | Sell $%s", rarityDef.name, baseOneInStr, multStr, DrillMath.formatNumber(cps), DrillMath.formatNumber(sellVal)),
				color = rarityDef.color,
				font = Enum.Font.GothamBold,
				textSize = 12,
				alignX = Enum.TextXAlignment.Left,
				parent = row,
			})

			if not placedSlot then
				local pBtn = UiKit.makeButton({
					size = UDim2.fromOffset(88, 36),
					position = UDim2.new(1, -102, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "Place #" .. selectedSlot,
					color = UiKit.Colors.Cash,
					textColor = Color3.fromRGB(16, 26, 18),
					textSize = 14,
					parent = row,
				})
				pBtn.Activated:Connect(function()
					actions.museum({ action = "PlaceFind", findUid = item.uid, slotIndex = selectedSlot })
				end)

				local sBtn = UiKit.makeButton({
					size = UDim2.fromOffset(82, 36),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "Sell",
					color = UiKit.Colors.Danger,
					textSize = 14,
					parent = row,
				})
				sBtn.Activated:Connect(function()
					actions.museum({ action = "SellFind", findUid = item.uid })
				end)
			else
				local remBtn = UiKit.makeButton({
					size = UDim2.fromOffset(110, 36),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					text = "Unplace",
					color = UiKit.Colors.Accent,
					textSize = 14,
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
		titleLbl.Text = "QUARRY TEST BOULDERS"
		subtitleLbl.Text = "Current Tier: " .. profile.rigTier .. "/" .. #GameConfig.RIG_TIERS

		for _, rigDef in ipairs(GameConfig.RIG_TIERS) do
			local owned = profile.rigTier >= rigDef.tier
			local isNext = profile.rigTier + 1 == rigDef.tier
			local card = UiKit.makeFrame({
				size = UDim2.new(1, -8, 0, 74),
				color = UiKit.Colors.CardBg,
				radius = 12,
				parent = body,
			})

			UiKit.makeLabel({
				size = UDim2.new(0.62, 0, 0, 28),
				position = UDim2.fromOffset(14, 8),
				text = string.format("Tier %d: %s", rigDef.tier, rigDef.name),
				color = if owned then UiKit.Colors.Cash else UiKit.Colors.TextMain,
				textSize = 18,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})
			UiKit.makeLabel({
				size = UDim2.new(0.62, 0, 0, 24),
				position = UDim2.fromOffset(14, 38),
				text = string.format("Base Training Rate: +%.1f Power/sec", rigDef.powerPerSec),
				color = UiKit.Colors.Power,
				font = Enum.Font.GothamBold,
				textSize = 14,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})

			local btnText = if owned then "OWNED" elseif isNext then ("Upgrade $" .. DrillMath.formatNumber(rigDef.cost)) else ("Locked ($" .. DrillMath.formatNumber(rigDef.cost) .. ")")
			local canBuy = isNext and profile.cash >= rigDef.cost
			local btn = UiKit.makeButton({
				size = UDim2.fromOffset(164, 42),
				position = UDim2.new(1, -12, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = btnText,
				color = if owned then Color3.fromRGB(52, 84, 62) elseif canBuy then UiKit.Colors.Power else Color3.fromRGB(70, 74, 88),
				textColor = if canBuy then Color3.fromRGB(24, 18, 8) else UiKit.Colors.TextMain,
				textSize = 15,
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
		local bonus = DrillMath.getIndexLuckBonus(uniqueCount)
		titleLbl.Text = "MUSEUM INDEX"
		subtitleLbl.Text = string.format("%d/%d Discovered (+%d%% Luck)", uniqueCount, #GameConfig.FINDS, math.floor(bonus * 100))

		local mileCard = UiKit.makeFrame({
			size = UDim2.new(1, -8, 0, 56),
			color = UiKit.Colors.CardBg,
			radius = 12,
			parent = body,
		})
		UiKit.makeLabel({
			size = UDim2.new(1, -24, 1, 0),
			position = UDim2.fromOffset(12, 0),
			text = "Milestones: 6 (+15% Luck)  |  12 (+35%)  |  18 (+70%)  |  24 (+125%)",
			color = UiKit.Colors.Luck,
			font = Enum.Font.GothamBold,
			textSize = 14,
			parent = mileCard,
		})

		local gridHolder = Instance.new("Frame")
		gridHolder.Size = UDim2.new(1, -8, 0, 520)
		gridHolder.BackgroundTransparency = 1
		gridHolder.Parent = body
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(172, 74)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.Parent = gridHolder

		for _, findDef in ipairs(GameConfig.FINDS) do
			local found = profile.discovered[findDef.id] == true
			local rarityDef = GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common
			local tile = UiKit.makeFrame({
				size = UDim2.fromOffset(172, 74),
				color = if found then UiKit.Colors.CardBg else Color3.fromRGB(26, 28, 38),
				radius = 10,
				parent = gridHolder,
			})
			UiKit.makeLabel({
				size = UDim2.new(1, -12, 0, 36),
				position = UDim2.fromOffset(6, 6),
				text = if found then findDef.name else "???",
				color = if found then rarityDef.color else UiKit.Colors.TextMuted,
				textSize = 14,
				parent = tile,
			})
			local oneInStr = DrillMath.formatOneIn(DrillMath.computeBaseOneIn(findDef.id, "Normal"))
			UiKit.makeLabel({
				size = UDim2.new(1, -12, 0, 24),
				position = UDim2.fromOffset(6, 42),
				text = string.format("%s • %s\n%s", findDef.rarity, oneInStr, findDef.stratumId),
				color = UiKit.Colors.TextMuted,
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
		titleLbl.Text = "REBIRTH ALTAR"
		subtitleLbl.Text = string.format("Rebirths: %d (%.1fx)", profile.rebirths, curMult)

		local card = UiKit.makeFrame({
			size = UDim2.new(1, -8, 0, 290),
			color = UiKit.Colors.CardBg,
			radius = 14,
			parent = body,
		})

		UiKit.makeLabel({
			size = UDim2.new(1, -24, 0, 36),
			position = UDim2.fromOffset(12, 16),
			text = string.format("Ascend to Rebirth #%d (%.1fx -> %.1fx Cash & Power!)", profile.rebirths + 1, curMult, nextMult),
			color = UiKit.Colors.Purple,
			textSize = 20,
			parent = card,
		})

		UiKit.makeLabel({
			size = UDim2.new(1, -36, 0, 68),
			position = UDim2.fromOffset(18, 62),
			text = "Resets Cash, Power, Quarry Boulder, Bits, and Bag Finds.\nKEEPS your Museum Index discoveries, Unlocked Pedestal Slots, and GamePasses!",
			color = UiKit.Colors.TextMuted,
			font = Enum.Font.GothamBold,
			textSize = 15,
			parent = card,
		})

		local hasCash = profile.cash >= cost
		local hasDepth = profile.bestDepth >= reqDepth
		UiKit.makeLabel({
			size = UDim2.new(1, -24, 0, 28),
			position = UDim2.fromOffset(12, 144),
			text = string.format("Requirement 1: $%s Cash (%s)", DrillMath.formatNumber(cost), if hasCash then "READY" else "Need More"),
			color = if hasCash then UiKit.Colors.Cash else UiKit.Colors.Danger,
			font = Enum.Font.GothamBold,
			textSize = 16,
			parent = card,
		})
		UiKit.makeLabel({
			size = UDim2.new(1, -24, 0, 28),
			position = UDim2.fromOffset(12, 176),
			text = string.format("Requirement 2: %dm Best Depth (Current: %dm)", reqDepth, profile.bestDepth),
			color = if hasDepth then UiKit.Colors.Cash else UiKit.Colors.Danger,
			font = Enum.Font.GothamBold,
			textSize = 16,
			parent = card,
		})

		local canRebirth = hasCash and hasDepth
		local rebBtn = UiKit.makeButton({
			size = UDim2.fromOffset(240, 48),
			position = UDim2.new(0.5, 0, 1, -22),
			anchorPoint = Vector2.new(0.5, 1),
			text = "REBIRTH NOW",
			color = if canRebirth then UiKit.Colors.Purple else Color3.fromRGB(70, 74, 88),
			textSize = 19,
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
		titleLbl.Text = "PASSES & BOOSTS STORE"
		subtitleLbl.Text = "Placeholder Hooks Ready"

		for key, info in pairs(GameConfig.MONETIZATION.GamePasses) do
			local owned = (profile.passes :: any)[key] == true
			local card = UiKit.makeFrame({
				size = UDim2.new(1, -8, 0, 82),
				color = UiKit.Colors.CardBg,
				radius = 12,
				parent = body,
			})
			UiKit.makeLabel({
				size = UDim2.new(0.65, 0, 0, 28),
				position = UDim2.fromOffset(14, 10),
				text = info.name .. if owned then " [ACTIVE]" else "",
				color = if owned then UiKit.Colors.Cash else UiKit.Colors.Power,
				textSize = 18,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})
			UiKit.makeLabel({
				size = UDim2.new(0.65, 0, 0, 36),
				position = UDim2.fromOffset(14, 38),
				text = info.description,
				color = UiKit.Colors.TextMuted,
				font = Enum.Font.GothamBold,
				textSize = 13,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})

			local btnLabel = if info.id == 0
				then (if owned then "Dev: ON" else "Dev Toggle (" .. info.priceRobux .. " R$)")
				elseif owned then "OWNED"
				else (info.priceRobux .. " Robux")

			local btn = UiKit.makeButton({
				size = UDim2.fromOffset(165, 42),
				position = UDim2.new(1, -12, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = btnLabel,
				color = if owned then Color3.fromRGB(52, 84, 62) else UiKit.Colors.Purple,
				textSize = 14,
				parent = card,
			})
			btn.Activated:Connect(function()
				actions.meta({ action = "PromptPass", key = key })
			end)
		end

		for key, info in pairs(GameConfig.MONETIZATION.DevProducts) do
			local card = UiKit.makeFrame({
				size = UDim2.new(1, -8, 0, 82),
				color = UiKit.Colors.CardBg,
				radius = 12,
				parent = body,
			})
			UiKit.makeLabel({
				size = UDim2.new(0.65, 0, 0, 28),
				position = UDim2.fromOffset(14, 10),
				text = info.name,
				color = UiKit.Colors.Luck,
				textSize = 18,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})
			UiKit.makeLabel({
				size = UDim2.new(0.65, 0, 0, 36),
				position = UDim2.fromOffset(14, 38),
				text = info.description,
				color = UiKit.Colors.TextMuted,
				font = Enum.Font.GothamBold,
				textSize = 13,
				alignX = Enum.TextXAlignment.Left,
				parent = card,
			})
			local btn = UiKit.makeButton({
				size = UDim2.fromOffset(165, 42),
				position = UDim2.new(1, -12, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				text = if info.id == 0 then "Dev Restock (" .. info.priceRobux .. " R$)" else (info.priceRobux .. " Robux"),
				color = UiKit.Colors.Accent,
				textSize = 14,
				parent = card,
			})
			btn.Activated:Connect(function()
				actions.meta({ action = "PromptProduct", key = key })
			end)
		end
	end

	local function refresh(state: { [string]: any })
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

	local function open(tabName: string, state: { [string]: any }, slotOverride: number?)
		if slotOverride then
			selectedSlot = slotOverride
		end
		if activeTab == tabName and backdrop.Visible and not slotOverride then
			close()
			return
		end
		activeTab = tabName
		backdrop.Visible = true
		refresh(state)
	end

	return {
		open = open,
		close = close,
		refresh = refresh,
		isOpen = function()
			return backdrop.Visible
		end,
		getActiveTab = function()
			return activeTab
		end,
	}
end

return Modals
