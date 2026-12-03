--!strict
-- Cozy sunlit simulator UI kit inspired by Grow a Garden & Throw a Seed.

local TweenService = game:GetService("TweenService")

local UiKit = {}

UiKit.Colors = {
	-- Warm sunlit cream & cocoa-wood surfaces
	PanelBg = Color3.fromRGB(255, 249, 236),
	PanelAlt = Color3.fromRGB(244, 232, 206),
	CardBg = Color3.fromRGB(255, 252, 245),
	CardTint = Color3.fromRGB(247, 237, 217),
	Stroke = Color3.fromRGB(96, 58, 34),
	StrokeSoft = Color3.fromRGB(214, 188, 152),

	-- Typography
	TextMain = Color3.fromRGB(68, 44, 28),
	TextMuted = Color3.fromRGB(134, 102, 76),
	TextOnColor = Color3.fromRGB(255, 255, 255),
	TextStrokeDark = Color3.fromRGB(56, 32, 18),

	-- Vibrant simulator accents (+ dark variants for cream cards)
	Cash = Color3.fromRGB(76, 212, 96),
	CashDark = Color3.fromRGB(26, 132, 52),
	Power = Color3.fromRGB(255, 186, 48),
	PowerDark = Color3.fromRGB(184, 102, 14),
	Luck = Color3.fromRGB(62, 188, 245),
	LuckDark = Color3.fromRGB(24, 118, 178),
	Accent = Color3.fromRGB(72, 168, 248),
	Coral = Color3.fromRGB(255, 132, 64),
	Danger = Color3.fromRGB(240, 86, 86),
	Purple = Color3.fromRGB(166, 94, 242),
	Pink = Color3.fromRGB(242, 98, 154),
	Disabled = Color3.fromRGB(196, 184, 166),
}

function UiKit.darken(c: Color3, amount: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), math.clamp(amount, 0, 1))
end

function UiKit.lighten(c: Color3, amount: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), math.clamp(amount, 0, 1))
end

local function isLightText(c: Color3): boolean
	local lum = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
	return lum >= 0.55
end

function UiKit.addCorner(inst: GuiObject, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 14)
	c.Parent = inst
	return c
end

function UiKit.addStroke(
	inst: GuiObject,
	thickness: number?,
	color: Color3?,
	mode: Enum.ApplyStrokeMode?
): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2.5
	s.Color = color or UiKit.Colors.Stroke
	s.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

function UiKit.addPadding(
	inst: GuiObject,
	top: number?,
	right: number?,
	bottom: number?,
	left: number?
): UIPadding
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, top or 0)
	p.PaddingRight = UDim.new(0, right or (top or 0))
	p.PaddingBottom = UDim.new(0, bottom or (top or 0))
	p.PaddingLeft = UDim.new(0, left or (right or (top or 0)))
	p.Parent = inst
	return p
end

function UiKit.addGloss(inst: GuiObject, topLift: number?): UIGradient
	local lift = topLift or 0.14
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.45, Color3.new(1, 1, 1):Lerp(Color3.fromRGB(242, 240, 236), lift)),
		ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1):Lerp(Color3.fromRGB(205, 198, 188), lift * 1.4)),
	})
	g.Parent = inst
	return g
end

function UiKit.attachSpring(btn: GuiButton): UIScale
	local existing = btn:FindFirstChildOfClass("UIScale")
	local scale = existing or Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = btn

	local isHover = false
	local isDown = false
	local hoverTween = TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local pressTween = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local function tweenTo(target: number, info: TweenInfo)
		TweenService:Create(scale, info, { Scale = target }):Play()
	end

	btn.MouseEnter:Connect(function()
		isHover = true
		if not isDown then
			tweenTo(1.04, hoverTween)
		end
	end)
	btn.MouseLeave:Connect(function()
		isHover = false
		isDown = false
		tweenTo(1.0, hoverTween)
	end)
	btn.MouseButton1Down:Connect(function()
		isDown = true
		tweenTo(0.94, pressTween)
	end)
	btn.MouseButton1Up:Connect(function()
		isDown = false
		tweenTo(if isHover then 1.04 else 1.0, hoverTween)
	end)

	return scale
end

function UiKit.makeFrame(props: {
	name: string?,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	color: Color3?,
	transparency: number?,
	radius: number?,
	stroke: boolean?,
	strokeColor: Color3?,
	strokeThickness: number?,
	gloss: boolean?,
	parent: Instance,
}): Frame
	local f = Instance.new("Frame")
	f.Name = props.name or "Frame"
	f.Size = props.size
	f.Position = props.position or UDim2.new()
	f.AnchorPoint = props.anchorPoint or Vector2.zero
	f.BackgroundColor3 = props.color or UiKit.Colors.PanelBg
	f.BackgroundTransparency = props.transparency or 0
	f.BorderSizePixel = 0
	f.Parent = props.parent
	if (props.radius or 0) > 0 then
		UiKit.addCorner(f, props.radius)
	end
	if props.stroke ~= false then
		UiKit.addStroke(f, props.strokeThickness or 2.5, props.strokeColor)
	end
	if props.gloss then
		UiKit.addGloss(f, 0.12)
	end
	return f
end

function UiKit.makeLabel(props: {
	name: string?,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	text: string,
	color: Color3?,
	font: Enum.Font?,
	textSize: number?,
	scaled: boolean?,
	alignX: Enum.TextXAlignment?,
	alignY: Enum.TextYAlignment?,
	textStroke: boolean?,
	truncate: boolean?,
	parent: Instance,
}): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = props.name or "Label"
	l.Size = props.size
	l.Position = props.position or UDim2.new()
	l.AnchorPoint = props.anchorPoint or Vector2.zero
	l.BackgroundTransparency = 1
	l.Text = props.text
	l.TextColor3 = props.color or UiKit.Colors.TextMain
	l.Font = props.font or Enum.Font.FredokaOne
	l.TextSize = props.textSize or 18
	l.TextScaled = props.scaled == true
	l.TextWrapped = true
	l.TextXAlignment = props.alignX or Enum.TextXAlignment.Center
	l.TextYAlignment = props.alignY or Enum.TextYAlignment.Center
	if props.truncate then
		l.TextTruncate = Enum.TextTruncate.AtEnd
	end
	l.Parent = props.parent
	if props.textStroke then
		UiKit.addStroke(l, 1.8, UiKit.Colors.TextStrokeDark, Enum.ApplyStrokeMode.Contextual)
	end
	return l
end

function UiKit.makeButton(props: {
	name: string?,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	text: string,
	color: Color3?,
	textColor: Color3?,
	textSize: number?,
	radius: number?,
	strokeThickness: number?,
	strokeColor: Color3?,
	textStroke: boolean?,
	parent: Instance,
}): TextButton
	local bg = props.color or UiKit.Colors.Accent
	local txtCol = props.textColor or UiKit.Colors.TextOnColor

	local b = Instance.new("TextButton")
	b.Name = props.name or "Button"
	b.Size = props.size
	b.Position = props.position or UDim2.new()
	b.AnchorPoint = props.anchorPoint or Vector2.zero
	b.BackgroundColor3 = bg
	b.Text = props.text
	b.TextColor3 = txtCol
	b.TextTransparency = 1
	b.Font = Enum.Font.FredokaOne
	b.TextSize = props.textSize or 17
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.ClipsDescendants = true
	b.Parent = props.parent
	UiKit.addCorner(b, props.radius or 12)
	UiKit.addStroke(b, props.strokeThickness or 2.5, props.strokeColor or UiKit.Colors.Stroke)
	UiKit.addGloss(b, 0.18)

	local lip = Instance.new("Frame")
	lip.Name = "BottomLip"
	lip.Size = UDim2.new(1, -10, 0, 4)
	lip.Position = UDim2.new(0.5, 0, 1, -2)
	lip.AnchorPoint = Vector2.new(0.5, 1)
	lip.BackgroundColor3 = UiKit.darken(bg, 0.22)
	lip.BorderSizePixel = 0
	lip.ZIndex = b.ZIndex + 1
	lip.Parent = b
	UiKit.addCorner(lip, 2)

	local lbl = Instance.new("TextLabel")
	lbl.Name = "BtnLabel"
	lbl.Size = UDim2.new(1, -12, 1, -4)
	lbl.Position = UDim2.fromOffset(6, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = b.Text
	lbl.TextColor3 = b.TextColor3
	lbl.Font = b.Font
	lbl.TextSize = b.TextSize
	lbl.TextWrapped = true
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = b.ZIndex + 2
	lbl.Parent = b

	local txtStroke = UiKit.addStroke(lbl, 1.8, UiKit.Colors.TextStrokeDark, Enum.ApplyStrokeMode.Contextual)
	if props.textStroke ~= nil then
		txtStroke.Enabled = props.textStroke
	else
		txtStroke.Enabled = isLightText(txtCol)
	end

	b:GetPropertyChangedSignal("Text"):Connect(function()
		lbl.Text = b.Text
	end)
	b:GetPropertyChangedSignal("TextColor3"):Connect(function()
		lbl.TextColor3 = b.TextColor3
		if props.textStroke == nil then
			txtStroke.Enabled = isLightText(b.TextColor3)
		end
	end)
	b:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		lip.BackgroundColor3 = UiKit.darken(b.BackgroundColor3, 0.22)
	end)

	UiKit.attachSpring(b)
	return b
end

function UiKit.makePill(props: {
	name: string?,
	height: number?,
	minWidth: number?,
	position: UDim2?,
	anchorPoint: Vector2?,
	text: string,
	color: Color3?,
	textColor: Color3?,
	textSize: number?,
	radius: number?,
	strokeColor: Color3?,
	strokeThickness: number?,
	dotColor: Color3?,
	textStroke: boolean?,
	paddingX: number?,
	parent: Instance,
}): (Frame, TextLabel)
	local h = props.height or 28
	local bg = props.color or UiKit.Colors.CardTint
	local txtCol = props.textColor or UiKit.Colors.TextMain

	local pill = Instance.new("Frame")
	pill.Name = props.name or "Pill"
	pill.Size = UDim2.fromOffset(props.minWidth or 0, h)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Position = props.position or UDim2.new()
	pill.AnchorPoint = props.anchorPoint or Vector2.zero
	pill.BackgroundColor3 = bg
	pill.BorderSizePixel = 0
	pill.Parent = props.parent
	UiKit.addCorner(pill, props.radius or math.floor(h / 2))
	UiKit.addStroke(pill, props.strokeThickness or 2, props.strokeColor or UiKit.Colors.StrokeSoft)

	local padX = props.paddingX or 10
	UiKit.addPadding(pill, 0, padX, 0, padX)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = pill

	if props.dotColor then
		local dot = Instance.new("Frame")
		dot.Name = "Dot"
		dot.Size = UDim2.fromOffset(10, 10)
		dot.BackgroundColor3 = props.dotColor
		dot.BorderSizePixel = 0
		dot.LayoutOrder = 1
		dot.Parent = pill
		UiKit.addCorner(dot, 5)
	end

	local lbl = Instance.new("TextLabel")
	lbl.Name = "PillLabel"
	lbl.Size = UDim2.fromOffset(0, h)
	lbl.AutomaticSize = Enum.AutomaticSize.X
	lbl.BackgroundTransparency = 1
	lbl.Text = props.text
	lbl.TextColor3 = txtCol
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = props.textSize or 13
	lbl.LayoutOrder = 2
	lbl.Parent = pill

	local useStroke = if props.textStroke ~= nil then props.textStroke else isLightText(txtCol)
	if useStroke then
		UiKit.addStroke(lbl, 1.5, UiKit.Colors.TextStrokeDark, Enum.ApplyStrokeMode.Contextual)
	end

	return pill, lbl
end

function UiKit.makeIconTile(props: {
	name: string?,
	size: number?,
	label: string,
	color: Color3,
	glyph: string?,
	iconBuilder: ((holder: Frame) -> ())?,
	badgeText: string?,
	parent: Instance,
}): (TextButton, TextLabel?)
	local sz = props.size or 58
	local tile = Instance.new("TextButton")
	tile.Name = props.name or (props.label .. "Tile")
	tile.Size = UDim2.fromOffset(sz, sz)
	tile.BackgroundColor3 = props.color
	tile.Text = ""
	tile.AutoButtonColor = false
	tile.BorderSizePixel = 0
	tile.Parent = props.parent
	UiKit.addCorner(tile, 16)
	UiKit.addStroke(tile, 2.5, UiKit.Colors.Stroke)
	UiKit.addGloss(tile, 0.2)

	local lip = Instance.new("Frame")
	lip.Name = "BottomLip"
	lip.Size = UDim2.new(1, -6, 0, 5)
	lip.Position = UDim2.new(0.5, 0, 1, -2)
	lip.AnchorPoint = Vector2.new(0.5, 1)
	lip.BackgroundColor3 = UiKit.darken(props.color, 0.24)
	lip.BackgroundTransparency = 0.25
	lip.BorderSizePixel = 0
	lip.Parent = tile
	UiKit.addCorner(lip, 3)

	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "IconHolder"
	iconHolder.Size = UDim2.fromOffset(30, 26)
	iconHolder.Position = UDim2.new(0.5, 0, 0, 6)
	iconHolder.AnchorPoint = Vector2.new(0.5, 0)
	iconHolder.BackgroundTransparency = 1
	iconHolder.Parent = tile

	if props.iconBuilder then
		props.iconBuilder(iconHolder)
	else
		local badge = UiKit.makeFrame({
			name = "SymbolBadge",
			size = UDim2.fromOffset(26, 24),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = UiKit.lighten(props.color, 0.35),
			radius = 8,
			stroke = false,
			parent = iconHolder,
		})
		UiKit.makeLabel({
			size = UDim2.fromScale(1, 1),
			text = props.glyph or string.sub(props.label, 1, 1),
			color = UiKit.Colors.TextOnColor,
			textSize = 15,
			textStroke = true,
			parent = badge,
		})
	end

	UiKit.makeLabel({
		name = "TileLabel",
		size = UDim2.new(1, -4, 0, 18),
		position = UDim2.new(0.5, 0, 1, -6),
		anchorPoint = Vector2.new(0.5, 1),
		text = props.label,
		color = UiKit.Colors.TextOnColor,
		textSize = 12,
		textStroke = true,
		parent = tile,
	})

	local badgeLbl: TextLabel? = nil
	if props.badgeText ~= nil then
		local cornerBadge = UiKit.makeFrame({
			name = "CornerBadge",
			size = UDim2.fromOffset(36, 18),
			position = UDim2.new(1, 4, 0, -5),
			anchorPoint = Vector2.new(1, 0),
			color = UiKit.Colors.PanelBg,
			radius = 9,
			strokeThickness = 2,
			parent = tile,
		})
		cornerBadge.ZIndex = tile.ZIndex + 3
		badgeLbl = UiKit.makeLabel({
			name = "BadgeLabel",
			size = UDim2.fromScale(1, 1),
			text = props.badgeText,
			color = UiKit.Colors.TextMain,
			font = Enum.Font.GothamBold,
			textSize = 10,
			parent = cornerBadge,
		})
		if badgeLbl then
			badgeLbl.ZIndex = cornerBadge.ZIndex + 1
		end
	end

	UiKit.attachSpring(tile)
	return tile, badgeLbl
end

function UiKit.popToast(container: Frame, message: string, color: Color3?)
	local accent = color or UiKit.Colors.Power

	local toast = Instance.new("Frame")
	toast.Name = "Toast"
	toast.Size = UDim2.fromOffset(0, 40)
	toast.AutomaticSize = Enum.AutomaticSize.X
	toast.BackgroundColor3 = UiKit.Colors.PanelBg
	toast.BackgroundTransparency = 0.04
	toast.BorderSizePixel = 0
	toast.Parent = container
	UiKit.addCorner(toast, 14)
	local stroke = UiKit.addStroke(toast, 2.5, UiKit.Colors.Stroke)

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(220, 40)
	sizeConstraint.MaxSize = Vector2.new(420, 46)
	sizeConstraint.Parent = toast

	UiKit.addPadding(toast, 0, 14, 0, 10)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = toast

	local bar = Instance.new("Frame")
	bar.Name = "AccentBar"
	bar.Size = UDim2.fromOffset(6, 22)
	bar.BackgroundColor3 = accent
	bar.BorderSizePixel = 0
	bar.Parent = toast
	UiKit.addCorner(bar, 3)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromOffset(0, 36)
	lbl.AutomaticSize = Enum.AutomaticSize.X
	lbl.BackgroundTransparency = 1
	lbl.Text = message
	lbl.TextColor3 = UiKit.Colors.TextMain
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 15
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Parent = toast

	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = toast
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	task.delay(2.5, function()
		if toast.Parent then
			local info = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			local tw = TweenService:Create(toast, info, { BackgroundTransparency = 1 })
			TweenService:Create(lbl, info, { TextTransparency = 1 }):Play()
			TweenService:Create(bar, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(stroke, info, { Transparency = 1 }):Play()
			tw:Play()
			tw.Completed:Wait()
			if toast.Parent then
				toast:Destroy()
			end
		end
	end)
end

return UiKit
