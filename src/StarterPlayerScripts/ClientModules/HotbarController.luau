--!strict
-- Custom 5-slot Stud-Simulator Hotbar + Bag button with cached 3D ViewportFrame thumbnails.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local ModelFactory = require(ReplicatedStorage.Shared:WaitForChild("ModelFactory"))
local UiKit = require(script.Parent.UiKit)

local HotbarController = {}

local EXAGGERATED_TIER_STYLES: { [string]: { top: Color3, mid: Color3, bottom: Color3, glow: Color3, stroke: Color3 } } = {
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

export type Callbacks = {
	onToggleSlot: (slotIndex: number) -> (),
	onStowSlot: (slotIndex: number) -> (),
	onOpenBag: () -> (),
}

type SlotRefs = {
	button: TextButton,
	stroke: UIStroke,
	tierGrad: UIGradient,
	tierGlow: Frame,
	viewport: ViewportFrame,
	nameLabel: TextLabel,
	stowBtn: TextButton,
	emptyHint: TextLabel,
	cachedKey: string,
}

function HotbarController.create(screenGui: ScreenGui, callbacks: Callbacks)
	local container = Instance.new("Frame")
	container.Name = "HotbarContainer"
	container.Size = UDim2.fromOffset(0, 88)
	container.AutomaticSize = Enum.AutomaticSize.X
	container.Position = UDim2.new(0.5, 0, 1, -10)
	container.AnchorPoint = Vector2.new(0.5, 1)
	container.BackgroundTransparency = 1
	container.ZIndex = 10
	container.Parent = screenGui

	local containerScale = Instance.new("UIScale")
	containerScale.Scale = 1
	containerScale.Parent = container
	UiKit.bindResponsive(container, function(vp: Vector2)
		local s = UiKit.getHotbarScale(vp)
		containerScale.Scale = s
		local bottomPad = if math.min(vp.X, vp.Y) <= 460 then 6 else 10
		container.Position = UDim2.new(0.5, 0, 1, -bottomPad)
	end)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = container

	local slots: { SlotRefs } = {}

	for i = 1, GameConfig.HOTBAR_SLOTS do
		local slotBtn = Instance.new("TextButton")
		slotBtn.Name = "HotbarSlot_" .. i
		slotBtn.Size = UDim2.fromOffset(80, 80)
		slotBtn.BackgroundColor3 = Color3.fromRGB(48, 50, 58)
		slotBtn.Text = ""
		slotBtn.AutoButtonColor = false
		slotBtn.BorderSizePixel = 0
		slotBtn.LayoutOrder = i
		slotBtn.ZIndex = 10
		slotBtn.ClipsDescendants = true
		slotBtn.Parent = container
		UiKit.addCorner(slotBtn, 5)
		local slotStroke = UiKit.addStroke(slotBtn, 2.6, UiKit.Colors.Stroke)
		UiKit.attachSpring(slotBtn)

		local tierGrad = Instance.new("UIGradient")
		tierGrad.Name = "TierBgGradient"
		tierGrad.Rotation = 90
		tierGrad.Enabled = false
		tierGrad.Parent = slotBtn

		local tierGlow = Instance.new("Frame")
		tierGlow.Name = "TierBgGlow"
		tierGlow.Size = UDim2.fromScale(0.76, 0.76)
		tierGlow.Position = UDim2.fromScale(0.5, 0.46)
		tierGlow.AnchorPoint = Vector2.new(0.5, 0.5)
		tierGlow.BackgroundColor3 = Color3.new(1, 1, 1)
		tierGlow.BackgroundTransparency = 0.62
		tierGlow.BorderSizePixel = 0
		tierGlow.Visible = false
		tierGlow.ZIndex = 10
		tierGlow.Parent = slotBtn
		local glowAspect = Instance.new("UIAspectRatioConstraint")
		glowAspect.AspectRatio = 1
		glowAspect.AspectType = Enum.AspectType.FitWithinMaxSize
		glowAspect.Parent = tierGlow
		local glowCorner = Instance.new("UICorner")
		glowCorner.CornerRadius = UDim.new(1, 0)
		glowCorner.Parent = tierGlow

		local vp = Instance.new("ViewportFrame")
		vp.Name = "Thumb3D"
		vp.Size = UDim2.fromOffset(64, 54)
		vp.Position = UDim2.new(0.5, 0, 0, 5)
		vp.AnchorPoint = Vector2.new(0.5, 0)
		vp.BackgroundTransparency = 1
		vp.BorderSizePixel = 0
		vp.Visible = false
		vp.ZIndex = 11
		vp.Parent = slotBtn

		local keyBadge = Instance.new("Frame")
		keyBadge.Name = "KeyNum"
		keyBadge.Size = UDim2.fromOffset(22, 22)
		keyBadge.Position = UDim2.fromOffset(4, 2)
		keyBadge.BackgroundTransparency = 1
		keyBadge.BorderSizePixel = 0
		keyBadge.ZIndex = 13
		keyBadge.Parent = slotBtn
		UiKit.makeLabel({
			size = UDim2.fromScale(1, 1),
			text = tostring(i),
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 14,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 2.2,
			parent = keyBadge,
		}).ZIndex = 14

		local stowBtn = UiKit.makeButton({
			name = "StowBtn",
			size = UDim2.fromOffset(18, 18),
			position = UDim2.new(1, -3, 0, 3),
			anchorPoint = Vector2.new(1, 0),
			text = "×",
			gradient = UiKit.Gradients.Danger,
			textSize = 13,
			radius = 3,
			strokeThickness = 1.6,
			parent = slotBtn,
		})
		stowBtn.ZIndex = 15
		stowBtn.Visible = false

		local nameLbl = UiKit.makeLabel({
			name = "ItemName",
			size = UDim2.new(1, -6, 0, 18),
			position = UDim2.new(0.5, 0, 1, -2),
			anchorPoint = Vector2.new(0.5, 1),
			text = "",
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.ExtraBold,
			textSize = 11,
			textStroke = true,
			textStrokeThickness = 1.6,
			truncate = true,
			parent = slotBtn,
		})
		nameLbl.ZIndex = 13

		local emptyHint = UiKit.makeLabel({
			name = "EmptyHint",
			size = UDim2.new(1, -8, 0, 20),
			position = UDim2.fromScale(0.5, 0.55),
			anchorPoint = Vector2.new(0.5, 0.5),
			text = "Empty",
			color = Color3.fromRGB(135, 140, 152),
			fontFace = UiKit.Fonts.ExtraBold,
			textSize = 12,
			parent = slotBtn,
		})
		emptyHint.ZIndex = 11

		local slotIndex = i
		slotBtn.Activated:Connect(function()
			local currentSlot = slots[slotIndex]
			if currentSlot.cachedKey ~= "" then
				callbacks.onToggleSlot(slotIndex)
			else
				callbacks.onOpenBag()
			end
		end)
		stowBtn.Activated:Connect(function()
			callbacks.onStowSlot(slotIndex)
		end)

		slots[i] = {
			button = slotBtn,
			stroke = slotStroke,
			tierGrad = tierGrad,
			tierGlow = tierGlow,
			viewport = vp,
			nameLabel = nameLbl,
			stowBtn = stowBtn,
			emptyHint = emptyHint,
			cachedKey = "",
		}
	end

	-- Dedicated Bag toggle button at the end of the hotbar
	local bagBtn = UiKit.makeButton({
		name = "BagBtn",
		size = UDim2.fromOffset(80, 80),
		text = "",
		gradient = UiKit.Gradients.Orange,
		radius = 5,
		strokeThickness = 3.0,
		parent = container,
	})
	bagBtn.LayoutOrder = GameConfig.HOTBAR_SLOTS + 1
	bagBtn.ZIndex = 10

	local bagIcon = Instance.new("Frame")
	bagIcon.Size = UDim2.fromOffset(52, 44)
	bagIcon.Position = UDim2.new(0.5, 0, 0, 7)
	bagIcon.AnchorPoint = Vector2.new(0.5, 0)
	bagIcon.BackgroundTransparency = 1
	bagIcon.ZIndex = 11
	bagIcon.Parent = bagBtn
	UiKit.Icons.buildMuseum(bagIcon)

	UiKit.makeLabel({
		size = UDim2.new(1, -6, 0, 20),
		position = UDim2.new(0.5, 0, 1, -4),
		anchorPoint = Vector2.new(0.5, 1),
		text = "BAG",
		color = UiKit.Colors.TextOnColor,
		fontFace = UiKit.Fonts.Heavy,
		textSize = 15,
		textStroke = true,
		textStrokeThickness = 2.2,
		parent = bagBtn,
	}).ZIndex = 12

	local bagCountBadge = Instance.new("Frame")
	bagCountBadge.Name = "BagCountBadge"
	bagCountBadge.Size = UDim2.fromOffset(36, 20)
	bagCountBadge.Position = UDim2.new(1, 2, 0, -4)
	bagCountBadge.AnchorPoint = Vector2.new(1, 0)
	bagCountBadge.BackgroundTransparency = 1
	bagCountBadge.BorderSizePixel = 0
	bagCountBadge.ZIndex = 13
	bagCountBadge.Parent = bagBtn
	local bagCountLbl = UiKit.makeLabel({
		size = UDim2.fromScale(1, 1),
		text = "0",
		color = Color3.fromRGB(255, 240, 120),
		fontFace = UiKit.Fonts.Heavy,
		textSize = 15,
		alignX = Enum.TextXAlignment.Right,
		textStroke = true,
		textStrokeThickness = 2.4,
		parent = bagCountBadge,
	})
	bagCountLbl.ZIndex = 14

	bagBtn.Activated:Connect(function()
		callbacks.onOpenBag()
	end)

	local function update(profile: { [string]: any }?)
		if not profile then
			return
		end

		local findsByUid: { [string]: any } = {}
		local findsList = profile.finds or {}
		for _, f in ipairs(findsList) do
			findsByUid[f.uid] = f
		end
		bagCountLbl.Text = tostring(#findsList)

		local hotbar = profile.hotbar or {}
		local heldUid = profile.heldUid

		for i = 1, GameConfig.HOTBAR_SLOTS do
			local slotRef = slots[i]
			local uid = hotbar[tostring(i)]
			local item = if type(uid) == "string" then findsByUid[uid] else nil

			if item then
				local findDef = GameConfig.FindsById[item.findId]
				local mutDef = GameConfig.MUTATIONS[item.mutationId] or GameConfig.MUTATIONS.Normal
				local rarDef = if findDef then (GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common) else GameConfig.RARITIES.Common
				local isHeld = (heldUid == item.uid)
				local key = item.uid .. "|" .. item.findId .. "|" .. item.mutationId

				if slotRef.cachedKey ~= key then
					slotRef.cachedKey = key
					ModelFactory.frameModelInViewport(slotRef.viewport, item.findId, item.mutationId, math.rad(25))
				end

				local rarId = if findDef then findDef.rarity else "Common"
				local tierStyle = EXAGGERATED_TIER_STYLES[rarId] or EXAGGERATED_TIER_STYLES.Common
				slotRef.viewport.Visible = true
				slotRef.stowBtn.Visible = true
				slotRef.emptyHint.Visible = false
				slotRef.nameLabel.Visible = true
				slotRef.nameLabel.Text = if findDef then findDef.name else item.findId
				slotRef.nameLabel.TextColor3 = if item.mutationId ~= "Normal" then mutDef.color else UiKit.Colors.TextOnColor

				slotRef.button.BackgroundColor3 = Color3.new(1, 1, 1)
				slotRef.tierGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, tierStyle.top),
					ColorSequenceKeypoint.new(0.52, tierStyle.mid),
					ColorSequenceKeypoint.new(1, tierStyle.bottom),
				})
				slotRef.tierGrad.Enabled = true
				slotRef.tierGlow.BackgroundColor3 = tierStyle.glow
				slotRef.tierGlow.Visible = true
				slotRef.stroke.Color = if isHeld then UiKit.Colors.Gold else tierStyle.stroke
				slotRef.stroke.Thickness = if isHeld then 3.6 else 2.8
			else
				if slotRef.cachedKey ~= "" then
					slotRef.cachedKey = ""
					for _, child in ipairs(slotRef.viewport:GetChildren()) do
						if child:IsA("Model") or child:IsA("BasePart") then
							child:Destroy()
						end
					end
				end
				slotRef.viewport.Visible = false
				slotRef.stowBtn.Visible = false
				slotRef.emptyHint.Visible = true
				slotRef.nameLabel.Visible = false
				slotRef.tierGrad.Enabled = false
				slotRef.tierGlow.Visible = false
				slotRef.button.BackgroundColor3 = Color3.fromRGB(46, 48, 56)
				slotRef.stroke.Color = UiKit.Colors.Stroke
				slotRef.stroke.Thickness = 2.4
			end
		end
	end

	local function setVisible(visible: boolean)
		container.Visible = visible
	end

	return {
		update = update,
		setVisible = setVisible,
		getContainer = function()
			return container
		end,
	}
end

return HotbarController
