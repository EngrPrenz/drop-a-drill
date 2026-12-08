--!strict
-- Custom 5-slot Stud-Simulator Hotbar + Bag button with cached 3D ViewportFrame thumbnails.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local ModelFactory = require(ReplicatedStorage.Shared:WaitForChild("ModelFactory"))
local UiKit = require(script.Parent.UiKit)

local HotbarController = {}

export type Callbacks = {
	onToggleSlot: (slotIndex: number) -> (),
	onStowSlot: (slotIndex: number) -> (),
	onOpenBag: () -> (),
}

type SlotRefs = {
	button: TextButton,
	stroke: UIStroke,
	viewport: ViewportFrame,
	nameLabel: TextLabel,
	stowBtn: TextButton,
	emptyHint: TextLabel,
	cachedKey: string,
}

function HotbarController.create(screenGui: ScreenGui, callbacks: Callbacks)
	local container = Instance.new("Frame")
	container.Name = "HotbarContainer"
	container.Size = UDim2.fromOffset(0, 74)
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
		slotBtn.Size = UDim2.fromOffset(66, 66)
		slotBtn.BackgroundColor3 = Color3.fromRGB(48, 50, 58)
		slotBtn.Text = ""
		slotBtn.AutoButtonColor = false
		slotBtn.BorderSizePixel = 0
		slotBtn.LayoutOrder = i
		slotBtn.ZIndex = 10
		slotBtn.Parent = container
		UiKit.addCorner(slotBtn, 4)
		local slotStroke = UiKit.addStroke(slotBtn, 2.6, UiKit.Colors.Stroke)
		UiKit.attachSpring(slotBtn)

		local vp = Instance.new("ViewportFrame")
		vp.Name = "Thumb3D"
		vp.Size = UDim2.fromOffset(52, 44)
		vp.Position = UDim2.new(0.5, 0, 0, 4)
		vp.AnchorPoint = Vector2.new(0.5, 0)
		vp.BackgroundTransparency = 1
		vp.BorderSizePixel = 0
		vp.Visible = false
		vp.ZIndex = 11
		vp.Parent = slotBtn

		local keyBadge = Instance.new("Frame")
		keyBadge.Name = "KeyNum"
		keyBadge.Size = UDim2.fromOffset(18, 18)
		keyBadge.Position = UDim2.fromOffset(3, 2)
		keyBadge.BackgroundTransparency = 1
		keyBadge.BorderSizePixel = 0
		keyBadge.ZIndex = 13
		keyBadge.Parent = slotBtn
		UiKit.makeLabel({
			size = UDim2.fromScale(1, 1),
			text = tostring(i),
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 12,
			alignX = Enum.TextXAlignment.Left,
			textStroke = true,
			textStrokeThickness = 2.0,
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
			size = UDim2.new(1, -6, 0, 16),
			position = UDim2.new(0.5, 0, 1, -2),
			anchorPoint = Vector2.new(0.5, 1),
			text = "",
			color = UiKit.Colors.TextOnColor,
			fontFace = UiKit.Fonts.ExtraBold,
			textSize = 9,
			textStroke = true,
			textStrokeThickness = 1.5,
			truncate = true,
			parent = slotBtn,
		})
		nameLbl.ZIndex = 13

		local emptyHint = UiKit.makeLabel({
			name = "EmptyHint",
			size = UDim2.new(1, -8, 0, 18),
			position = UDim2.fromScale(0.5, 0.56),
			anchorPoint = Vector2.new(0.5, 0.5),
			text = "Empty",
			color = Color3.fromRGB(125, 130, 142),
			fontFace = UiKit.Fonts.ExtraBold,
			textSize = 10,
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
		size = UDim2.fromOffset(66, 66),
		text = "",
		gradient = UiKit.Gradients.Orange,
		radius = 4,
		strokeThickness = 2.8,
		parent = container,
	})
	bagBtn.LayoutOrder = GameConfig.HOTBAR_SLOTS + 1
	bagBtn.ZIndex = 10

	local bagIcon = Instance.new("Frame")
	bagIcon.Size = UDim2.fromOffset(30, 30)
	bagIcon.Position = UDim2.new(0.5, 0, 0, 8)
	bagIcon.AnchorPoint = Vector2.new(0.5, 0)
	bagIcon.BackgroundTransparency = 1
	bagIcon.ZIndex = 11
	bagIcon.Parent = bagBtn
	UiKit.Icons.buildMuseum(bagIcon)

	UiKit.makeLabel({
		size = UDim2.new(1, -6, 0, 18),
		position = UDim2.new(0.5, 0, 1, -4),
		anchorPoint = Vector2.new(0.5, 1),
		text = "BAG",
		color = UiKit.Colors.TextOnColor,
		fontFace = UiKit.Fonts.Heavy,
		textSize = 13,
		textStroke = true,
		textStrokeThickness = 2,
		parent = bagBtn,
	}).ZIndex = 12

	local bagCountBadge = Instance.new("Frame")
	bagCountBadge.Name = "BagCountBadge"
	bagCountBadge.Size = UDim2.fromOffset(30, 18)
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
		textSize = 13,
		alignX = Enum.TextXAlignment.Right,
		textStroke = true,
		textStrokeThickness = 2.2,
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

				slotRef.viewport.Visible = true
				slotRef.stowBtn.Visible = true
				slotRef.emptyHint.Visible = false
				slotRef.nameLabel.Visible = true
				slotRef.nameLabel.Text = if findDef then findDef.name else item.findId
				slotRef.nameLabel.TextColor3 = if item.mutationId ~= "Normal" then mutDef.color else rarDef.color

				slotRef.button.BackgroundColor3 = if isHeld then Color3.fromRGB(68, 86, 56) else Color3.fromRGB(54, 58, 68)
				slotRef.stroke.Color = if isHeld then UiKit.Colors.Gold else rarDef.color
				slotRef.stroke.Thickness = if isHeld then 3.4 else 2.6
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
