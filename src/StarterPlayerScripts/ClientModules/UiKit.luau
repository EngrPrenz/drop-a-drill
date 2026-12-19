--!strict
-- Classic Roblox Stud-Simulator UI kit with thick black outlines, vertical gradients,
-- procedural stud overlays, chunky GothamBlack typography, and crisp vector icons.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local FontTheme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FontTheme"))

local UiKit = {}
UiKit.Fonts = FontTheme

export type GradientPreset = {
	top: Color3,
	bottom: Color3,
	lip: Color3,
}

UiKit.Gradients = {
	Green = {
		top = Color3.fromRGB(148, 255, 42),
		bottom = Color3.fromRGB(28, 196, 22),
		lip = Color3.fromRGB(16, 134, 12),
	},
	Orange = {
		top = Color3.fromRGB(255, 214, 24),
		bottom = Color3.fromRGB(242, 110, 10),
		lip = Color3.fromRGB(178, 68, 4),
	},
	Cyan = {
		top = Color3.fromRGB(132, 240, 255),
		bottom = Color3.fromRGB(32, 162, 246),
		lip = Color3.fromRGB(16, 106, 178),
	},
	Red = {
		top = Color3.fromRGB(255, 118, 28),
		bottom = Color3.fromRGB(238, 18, 18),
		lip = Color3.fromRGB(158, 8, 8),
	},
	Danger = {
		top = Color3.fromRGB(255, 92, 92),
		bottom = Color3.fromRGB(214, 18, 18),
		lip = Color3.fromRGB(142, 8, 8),
	},
	Purple = {
		top = Color3.fromRGB(170, 96, 255),
		bottom = Color3.fromRGB(102, 34, 232),
		lip = Color3.fromRGB(64, 16, 168),
	},
	Magenta = {
		top = Color3.fromRGB(255, 86, 240),
		bottom = Color3.fromRGB(184, 20, 186),
		lip = Color3.fromRGB(122, 10, 128),
	},
	Gold = {
		top = Color3.fromRGB(255, 242, 36),
		bottom = Color3.fromRGB(255, 174, 10),
		lip = Color3.fromRGB(192, 118, 4),
	},
	Blue = {
		top = Color3.fromRGB(68, 192, 255),
		bottom = Color3.fromRGB(18, 106, 245),
		lip = Color3.fromRGB(10, 66, 172),
	},
	Grey = {
		top = Color3.fromRGB(218, 218, 222),
		bottom = Color3.fromRGB(124, 124, 130),
		lip = Color3.fromRGB(82, 82, 88),
	},
	White = {
		top = Color3.fromRGB(255, 255, 255),
		bottom = Color3.fromRGB(228, 232, 240),
		lip = Color3.fromRGB(178, 184, 198),
	},
	Mythic = {
		top = Color3.fromRGB(255, 86, 148),
		bottom = Color3.fromRGB(216, 20, 74),
		lip = Color3.fromRGB(146, 10, 44),
	},
	Secret = {
		top = Color3.fromRGB(28, 86, 98),
		bottom = Color3.fromRGB(14, 24, 34),
		lip = Color3.fromRGB(56, 245, 224),
	},
	Dark = {
		top = Color3.fromRGB(92, 94, 102),
		bottom = Color3.fromRGB(58, 60, 66),
		lip = Color3.fromRGB(36, 38, 42),
	},
} :: { [string]: GradientPreset }

UiKit.Colors = {
	-- Dark charcoal window surfaces & pure black borders
	PanelBg = Color3.fromRGB(92, 92, 96),
	PanelAlt = Color3.fromRGB(72, 72, 76),
	CardBg = Color3.fromRGB(68, 68, 74),
	CardTint = Color3.fromRGB(54, 54, 60),
	CardLight = Color3.fromRGB(255, 255, 255),
	Stroke = Color3.fromRGB(0, 0, 0),
	StrokeSoft = Color3.fromRGB(28, 28, 32),

	-- Typography
	TextMain = Color3.fromRGB(255, 255, 255),
	TextDark = Color3.fromRGB(24, 24, 28),
	TextMuted = Color3.fromRGB(212, 214, 222),
	TextOnColor = Color3.fromRGB(255, 255, 255),
	TextStrokeDark = FontTheme.StrokeColor,

	-- Vivid simulator accents
	Cash = Color3.fromRGB(94, 232, 34),
	CashDark = Color3.fromRGB(26, 160, 22),
	Power = Color3.fromRGB(255, 186, 24),
	PowerDark = Color3.fromRGB(238, 122, 12),
	Luck = Color3.fromRGB(58, 196, 255),
	LuckDark = Color3.fromRGB(28, 134, 235),
	Accent = Color3.fromRGB(48, 168, 252),
	Coral = Color3.fromRGB(255, 102, 24),
	Danger = Color3.fromRGB(238, 42, 42),
	Purple = Color3.fromRGB(144, 68, 250),
	Pink = Color3.fromRGB(236, 52, 224),
	Gold = Color3.fromRGB(255, 214, 24),
	Disabled = Color3.fromRGB(128, 128, 134),
}

function UiKit.darken(c: Color3, amount: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), math.clamp(amount, 0, 1))
end

function UiKit.lighten(c: Color3, amount: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), math.clamp(amount, 0, 1))
end

local function isLightText(c: Color3): boolean
	local lum = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
	return lum >= 0.45
end

function UiKit.addCorner(inst: GuiObject, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 3)
	c.Parent = inst
	return c
end

function UiKit.addStroke(
	inst: GuiObject,
	thickness: number?,
	color: Color3?,
	mode: Enum.ApplyStrokeMode?
): UIStroke
	local applyMode = mode or Enum.ApplyStrokeMode.Border
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2.8
	s.Color = color or (if applyMode == Enum.ApplyStrokeMode.Contextual then UiKit.Colors.TextStrokeDark else UiKit.Colors.Stroke)
	s.ApplyStrokeMode = applyMode
	s.LineJoinMode = if applyMode == Enum.ApplyStrokeMode.Contextual then Enum.LineJoinMode.Round else Enum.LineJoinMode.Miter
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

function UiKit.addGradient(inst: GuiObject, topColor: Color3, bottomColor: Color3): UIGradient
	local existing = inst:FindFirstChild("BgGradient")
	if existing and existing:IsA("UIGradient") then
		existing.Color = ColorSequence.new(topColor, bottomColor)
		return existing
	end
	inst.BackgroundColor3 = Color3.new(1, 1, 1)
	local g = Instance.new("UIGradient")
	g.Name = "BgGradient"
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor),
		ColorSequenceKeypoint.new(1, bottomColor),
	})
	g.Parent = inst
	return g
end

function UiKit.applyPreset(inst: GuiObject, preset: GradientPreset): UIGradient
	return UiKit.addGradient(inst, preset.top, preset.bottom)
end

function UiKit.addGloss(inst: GuiObject, topLift: number?): UIGradient
	local lift = topLift or 0.22
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.45, Color3.new(1, 1, 1):Lerp(Color3.fromRGB(238, 238, 238), lift)),
		ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1):Lerp(Color3.fromRGB(165, 165, 165), lift * 1.6)),
	})
	g.Parent = inst
	return g
end

-- Procedural classic Roblox embossed stud grid overlay (zero external asset dependencies).
function UiKit.addStudPattern(inst: GuiObject, cols: number, rows: number, zIndex: number?): Frame
	local holder = Instance.new("Frame")
	holder.Name = "StudOverlay"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.ClipsDescendants = true
	holder.ZIndex = zIndex or (inst.ZIndex + 1)
	holder.Parent = inst

	local cellW = 1 / math.max(1, cols)
	local cellH = 1 / math.max(1, rows)

	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			local stud = Instance.new("Frame")
			stud.Name = "S"
			stud.Size = UDim2.fromScale(cellW * 0.56, cellH * 0.56)
			stud.Position = UDim2.fromScale((c + 0.5) * cellW, (r + 0.5) * cellH)
			stud.AnchorPoint = Vector2.new(0.5, 0.5)
			stud.BackgroundColor3 = Color3.new(1, 1, 1)
			stud.BackgroundTransparency = 0.80
			stud.BorderSizePixel = 0
			stud.ZIndex = holder.ZIndex
			stud.Parent = holder

			-- Dark bottom bevel on each stud for embossed Roblox plastic depth
			local shadow = Instance.new("Frame")
			shadow.Size = UDim2.new(1, 0, 0, 2)
			shadow.Position = UDim2.new(0, 0, 1, 0)
			shadow.AnchorPoint = Vector2.new(0, 1)
			shadow.BackgroundColor3 = Color3.new(0, 0, 0)
			shadow.BackgroundTransparency = 0.82
			shadow.BorderSizePixel = 0
			shadow.ZIndex = holder.ZIndex
			shadow.Parent = stud

			local rightEdge = Instance.new("Frame")
			rightEdge.Size = UDim2.new(0, 2, 1, 0)
			rightEdge.Position = UDim2.new(1, 0, 0, 0)
			rightEdge.AnchorPoint = Vector2.new(1, 0)
			rightEdge.BackgroundColor3 = Color3.new(0, 0, 0)
			rightEdge.BackgroundTransparency = 0.85
			rightEdge.BorderSizePixel = 0
			rightEdge.ZIndex = holder.ZIndex
			rightEdge.Parent = stud
		end
	end

	return holder
end

function UiKit.attachSpring(btn: GuiButton): UIScale
	local existing = btn:FindFirstChildOfClass("UIScale")
	local scale = existing or Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = btn

	local isHover = false
	local isDown = false
	local hoverTween = TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local pressTween = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local function tweenTo(target: number, info: TweenInfo)
		TweenService:Create(scale, info, { Scale = target }):Play()
	end

	btn.MouseEnter:Connect(function()
		isHover = true
		if not isDown then
			tweenTo(1.05, hoverTween)
		end
	end)
	btn.MouseLeave:Connect(function()
		isHover = false
		isDown = false
		tweenTo(1.0, hoverTween)
	end)
	btn.MouseButton1Down:Connect(function()
		isDown = true
		tweenTo(0.93, pressTween)
	end)
	btn.MouseButton1Up:Connect(function()
		isDown = false
		tweenTo(if isHover then 1.05 else 1.0, hoverTween)
	end)

	return scale
end

function UiKit.makeFrame(props: {
	name: string?,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	color: Color3?,
	gradient: GradientPreset?,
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
		UiKit.addStroke(f, props.strokeThickness or 2.8, props.strokeColor or UiKit.Colors.Stroke)
	end
	if props.gradient then
		UiKit.applyPreset(f, props.gradient)
	elseif props.gloss then
		UiKit.addGloss(f, 0.2)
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
	fontFace: Font?,
	textSize: number?,
	scaled: boolean?,
	alignX: Enum.TextXAlignment?,
	alignY: Enum.TextYAlignment?,
	textStroke: boolean?,
	textStrokeThickness: number?,
	textStrokeColor: Color3?,
	truncate: boolean?,
	parent: Instance,
}): TextLabel
	local txtCol = props.color or UiKit.Colors.TextMain
	local txtSize = props.textSize or 18
	local l = Instance.new("TextLabel")
	l.Name = props.name or "Label"
	l.Size = props.size
	l.Position = props.position or UDim2.new()
	l.AnchorPoint = props.anchorPoint or Vector2.zero
	l.BackgroundTransparency = 1
	l.Text = props.text
	l.TextColor3 = txtCol
	l.FontFace = props.fontFace or FontTheme.resolveFace(props.font)
	l.TextSize = txtSize
	l.TextScaled = props.scaled == true
	l.TextWrapped = true
	l.TextXAlignment = props.alignX or Enum.TextXAlignment.Center
	l.TextYAlignment = props.alignY or Enum.TextYAlignment.Center
	if props.truncate then
		l.TextTruncate = Enum.TextTruncate.AtEnd
	end
	l.Parent = props.parent
	local shouldStroke = if props.textStroke ~= nil then props.textStroke else isLightText(txtCol)
	if shouldStroke then
		local strokeThick = props.textStrokeThickness or FontTheme.strokeThicknessForSize(txtSize)
		UiKit.addStroke(
			l,
			strokeThick,
			props.textStrokeColor or UiKit.Colors.TextStrokeDark,
			Enum.ApplyStrokeMode.Contextual
		)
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
	gradient: GradientPreset?,
	textColor: Color3?,
	textSize: number?,
	radius: number?,
	strokeThickness: number?,
	strokeColor: Color3?,
	textStroke: boolean?,
	studs: { cols: number, rows: number }?,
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
	b.FontFace = FontTheme.Heavy
	b.TextSize = props.textSize or 18
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.ClipsDescendants = true
	b.Parent = props.parent

	local rad = if props.radius ~= nil then props.radius else 3
	if rad > 0 then
		UiKit.addCorner(b, rad)
	end
	UiKit.addStroke(b, props.strokeThickness or 2.8, props.strokeColor or UiKit.Colors.Stroke)

	local lipColor: Color3
	if props.gradient then
		UiKit.applyPreset(b, props.gradient)
		lipColor = props.gradient.lip
	else
		UiKit.addGradient(b, UiKit.lighten(bg, 0.22), UiKit.darken(bg, 0.14))
		lipColor = UiKit.darken(bg, 0.34)
	end

	if props.studs then
		UiKit.addStudPattern(b, props.studs.cols, props.studs.rows, b.ZIndex + 1)
	end

	local lip = Instance.new("Frame")
	lip.Name = "BottomLip"
	lip.Size = UDim2.new(1, 0, 0, 5)
	lip.Position = UDim2.new(0, 0, 1, 0)
	lip.AnchorPoint = Vector2.new(0, 1)
	lip.BackgroundColor3 = lipColor
	lip.BackgroundTransparency = 0.15
	lip.BorderSizePixel = 0
	lip.ZIndex = b.ZIndex + 2
	lip.Parent = b

	local lbl = Instance.new("TextLabel")
	lbl.Name = "BtnLabel"
	lbl.Size = UDim2.new(1, -10, 1, -4)
	lbl.Position = UDim2.fromOffset(5, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = b.Text
	lbl.TextColor3 = b.TextColor3
	lbl.FontFace = b.FontFace
	lbl.TextSize = b.TextSize
	lbl.TextWrapped = true
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = b.ZIndex + 3
	lbl.Parent = b

	local btnStrokeThick = math.clamp(b.TextSize * 0.145, 2.0, 3.6)
	local txtStroke = UiKit.addStroke(lbl, btnStrokeThick, UiKit.Colors.TextStrokeDark, Enum.ApplyStrokeMode.Contextual)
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
		if not props.gradient then
			local col = b.BackgroundColor3
			if col ~= Color3.new(1, 1, 1) then
				lip.BackgroundColor3 = UiKit.darken(col, 0.34)
				local grad = b:FindFirstChild("BgGradient")
				if grad and grad:IsA("UIGradient") then
					grad.Color = ColorSequence.new(UiKit.lighten(col, 0.22), UiKit.darken(col, 0.14))
					b.BackgroundColor3 = Color3.new(1, 1, 1)
				end
			end
		end
	end)

	UiKit.attachSpring(b)
	return b
end

local function resolvePillTextColor(bg: Color3?, textColor: Color3?): Color3
	if textColor and textColor ~= UiKit.Colors.TextOnColor and textColor ~= Color3.new(1, 1, 1) and textColor ~= UiKit.Colors.TextMain then
		return textColor
	end
	if bg then
		local h, s, v = bg:ToHSV()
		-- If a vivid/colored pill background was specified, carry that accent onto the text instead of a box
		if s >= 0.28 and v >= 0.22 then
			return Color3.fromHSV(h, math.min(1, s * 0.92), math.max(0.92, v))
		end
	end
	return textColor or UiKit.Colors.TextOnColor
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
	local h = props.height or 24
	local resolvedTxtCol = resolvePillTextColor(props.color, props.textColor)

	local pill = Instance.new("Frame")
	pill.Name = props.name or "Pill"
	pill.Size = UDim2.fromOffset(props.minWidth or 0, h)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Position = props.position or UDim2.new()
	pill.AnchorPoint = props.anchorPoint or Vector2.zero
	pill.BackgroundTransparency = 1
	pill.BorderSizePixel = 0
	pill.Parent = props.parent

	UiKit.addPadding(pill, 0, 2, 0, 2)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = pill

	if props.dotColor then
		local dot = Instance.new("Frame")
		dot.Name = "Dot"
		dot.Size = UDim2.fromOffset(9, 9)
		dot.BackgroundColor3 = props.dotColor
		dot.BorderSizePixel = 0
		dot.LayoutOrder = 1
		dot.Parent = pill
		UiKit.addCorner(dot, 2)
		UiKit.addStroke(dot, 1.5, UiKit.Colors.Stroke)
	end

	local lbl = Instance.new("TextLabel")
	lbl.Name = "PillLabel"
	lbl.Size = UDim2.fromOffset(0, h)
	lbl.AutomaticSize = Enum.AutomaticSize.X
	lbl.BackgroundTransparency = 1
	lbl.Text = props.text
	lbl.TextColor3 = resolvedTxtCol
	lbl.FontFace = FontTheme.Heavy
	lbl.TextSize = props.textSize or 12
	lbl.LayoutOrder = 2
	lbl.Parent = pill

	UiKit.addStroke(lbl, FontTheme.strokeThicknessForSize(lbl.TextSize), UiKit.Colors.TextStrokeDark, Enum.ApplyStrokeMode.Contextual)

	return pill, lbl
end

-- Classic square stud tile button (left 2x3 HUD grid: Rebirth, Museum, Index, Invite, Shop, VIP)
function UiKit.makeIconTile(props: {
	name: string?,
	size: number?,
	label: string,
	color: Color3?,
	gradient: GradientPreset?,
	glyph: string?,
	iconBuilder: ((holder: Frame) -> ())?,
	badgeText: string?,
	parent: Instance,
}): (TextButton, TextLabel?)
	local sz = props.size or 72
	local preset = props.gradient
	local baseCol = props.color or UiKit.Colors.Accent

	local tile = Instance.new("TextButton")
	tile.Name = props.name or (props.label .. "Tile")
	tile.Size = UDim2.fromOffset(sz, sz)
	tile.BackgroundColor3 = baseCol
	tile.Text = ""
	tile.AutoButtonColor = false
	tile.BorderSizePixel = 0
	tile.ClipsDescendants = false
	tile.Parent = props.parent
	UiKit.addCorner(tile, 2)
	UiKit.addStroke(tile, 3, UiKit.Colors.Stroke)

	-- Inner clipped surface so stud grid & bottom shadow stay cleanly inside borders
	local bgClip = Instance.new("Frame")
	bgClip.Name = "BgClip"
	bgClip.Size = UDim2.fromScale(1, 1)
	bgClip.BackgroundColor3 = baseCol
	bgClip.BorderSizePixel = 0
	bgClip.ClipsDescendants = true
	bgClip.ZIndex = tile.ZIndex
	bgClip.Parent = tile
	UiKit.addCorner(bgClip, 2)

	if preset then
		UiKit.applyPreset(bgClip, preset)
	else
		UiKit.addGradient(bgClip, UiKit.lighten(baseCol, 0.22), UiKit.darken(baseCol, 0.14))
	end

	UiKit.addStudPattern(bgClip, 4, 4, tile.ZIndex + 1)

	local lip = Instance.new("Frame")
	lip.Name = "BottomLip"
	lip.Size = UDim2.new(1, 0, 0, 5)
	lip.Position = UDim2.new(0, 0, 1, 0)
	lip.AnchorPoint = Vector2.new(0, 1)
	lip.BackgroundColor3 = if preset then preset.lip else UiKit.darken(baseCol, 0.34)
	lip.BackgroundTransparency = 0.15
	lip.BorderSizePixel = 0
	lip.ZIndex = tile.ZIndex + 2
	lip.Parent = bgClip

	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "IconHolder"
	iconHolder.Size = UDim2.fromScale(0.70, 0.64)
	iconHolder.Position = UDim2.new(0.5, 0, 0.43, 0)
	iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	iconHolder.BackgroundTransparency = 1
	iconHolder.ZIndex = tile.ZIndex + 3
	iconHolder.Parent = tile

	if props.iconBuilder then
		props.iconBuilder(iconHolder)
	else
		UiKit.makeLabel({
			size = UDim2.fromScale(1, 1),
			text = props.glyph or string.sub(props.label, 1, 1),
			color = UiKit.Colors.TextOnColor,
			textSize = 24,
			textStroke = true,
			textStrokeThickness = 2.6,
			parent = iconHolder,
		})
	end

	local lbl = UiKit.makeLabel({
		name = "TileLabel",
		size = UDim2.new(1, 14, 0, 24),
		position = UDim2.new(0.5, 0, 1, 2),
		anchorPoint = Vector2.new(0.5, 1),
		text = props.label,
		color = UiKit.Colors.TextOnColor,
		fontFace = FontTheme.Heavy,
		textSize = 17,
		textStroke = true,
		textStrokeThickness = 3.0,
		parent = tile,
	})
	lbl.ZIndex = tile.ZIndex + 5

	local badgeLbl: TextLabel? = nil
	if props.badgeText ~= nil then
		local cornerBadge = Instance.new("Frame")
		cornerBadge.Name = "CornerBadge"
		cornerBadge.Size = UDim2.fromOffset(44, 18)
		cornerBadge.Position = UDim2.new(1, 3, 0, -4)
		cornerBadge.AnchorPoint = Vector2.new(1, 0)
		cornerBadge.BackgroundTransparency = 1
		cornerBadge.BorderSizePixel = 0
		cornerBadge.ZIndex = tile.ZIndex + 6
		cornerBadge.Parent = tile
		badgeLbl = UiKit.makeLabel({
			name = "BadgeLabel",
			size = UDim2.fromScale(1, 1),
			text = props.badgeText,
			color = Color3.fromRGB(255, 240, 120),
			fontFace = FontTheme.Heavy,
			textSize = 13,
			alignX = Enum.TextXAlignment.Right,
			textStroke = true,
			textStrokeThickness = 2.4,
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
	if not container or not container.Parent or type(message) ~= "string" or message == "" then
		return
	end
	-- Keep at most 2 floating messages stacked cleanly (zero box background!)
	local existing: { GuiObject } = {}
	for _, child in ipairs(container:GetChildren()) do
		if child:IsA("GuiObject") and child.Name == "FloatingToast" then
			table.insert(existing, child)
		end
	end
	while #existing >= 2 do
		local oldest = table.remove(existing, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end

	local toast = Instance.new("TextLabel")
	toast.Name = "FloatingToast"
	toast.Size = UDim2.new(1, 0, 0, 30)
	toast.BackgroundTransparency = 1
	toast.BorderSizePixel = 0
	toast.Text = message
	toast.TextColor3 = color or Color3.new(1, 1, 1)
	toast.FontFace = FontTheme.Heavy
	toast.TextSize = 19
	toast.TextWrapped = true
	toast.TextXAlignment = Enum.TextXAlignment.Center
	toast.TextYAlignment = Enum.TextYAlignment.Center
	toast.ZIndex = container.ZIndex + 2
	toast.Parent = container

	local stroke = UiKit.addStroke(toast, 3.0, FontTheme.StrokeColor, Enum.ApplyStrokeMode.Contextual)
	local sc = Instance.new("UIScale")
	sc.Scale = 0.78
	sc.Parent = toast
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	task.delay(2.4, function()
		if not toast.Parent then
			return
		end
		local fadeInfo = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local tw = TweenService:Create(toast, fadeInfo, { TextTransparency = 1 })
		TweenService:Create(stroke, fadeInfo, { Transparency = 1 }):Play()
		tw:Play()
		tw.Completed:Connect(function()
			if toast.Parent then
				toast:Destroy()
			end
		end)
	end)
end

-- Crisp pure-Luau cartoon vector icons matching the reference stud-simulator artwork
UiKit.Icons = {}

local function iconPart(parent: Instance, size: UDim2, pos: UDim2, color: Color3, radius: number, rot: number?, strokeW: number?, zOffset: number?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Rotation = rot or 0
	if parent:IsA("GuiObject") then
		f.ZIndex = parent.ZIndex + (zOffset or 1)
	end
	f.Parent = parent
	if radius > 0 then
		UiKit.addCorner(f, radius)
	end
	if (strokeW or 2) > 0 then
		UiKit.addStroke(f, strokeW or 2, UiKit.Colors.Stroke)
	end
	return f
end

-- Uploaded custom icon assets (transparent cutouts)
UiKit.IconAssets = {
	Rebirth = "rbxassetid://80158352359064",
	Museum = "rbxassetid://131558478696239",
	Index = "rbxassetid://135571623564676",
	Shop = "rbxassetid://109512739250770",
	Cash = "rbxassetid://117611898742694",
	Upgrades = "rbxassetid://93054049495372",
}

local function makeIconImage(holder: Frame, name: string, assetId: string, scale: number): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.Size = UDim2.fromScale(scale, scale)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Image = assetId
	img.ScaleType = Enum.ScaleType.Fit
	img.ZIndex = holder.ZIndex + 1
	img.Parent = holder
	return img
end

-- Rebirth: Custom dual pink & white circular arrows icon
function UiKit.Icons.buildRebirth(holder: Frame)
	makeIconImage(holder, "RebirthIconImage", UiKit.IconAssets.Rebirth, 1.06)
end

-- Museum & Bag: Custom classical museum temple icon
function UiKit.Icons.buildMuseum(holder: Frame)
	makeIconImage(holder, "MuseumIconImage", UiKit.IconAssets.Museum, 1.24)
end

-- Index: Custom blue hardcover book icon with golden pages & ribbon bookmark
function UiKit.Icons.buildIndex(holder: Frame)
	makeIconImage(holder, "IndexIconImage", UiKit.IconAssets.Index, 1.12)
end

-- Invite: Two cheerful orange-yellow Roblox friend faces (matches reference Invite icon!)
function UiKit.Icons.buildInvite(holder: Frame)
	-- Back face (top-right)
	local backHead = iconPart(holder, UDim2.fromOffset(20, 20), UDim2.new(0.5, 10, 0.5, -6), Color3.fromRGB(255, 168, 28), 7, 10, 2.2, 1)
	iconPart(backHead, UDim2.fromOffset(3, 4), UDim2.fromScale(0.38, 0.45), Color3.fromRGB(20, 20, 24), 2, 0, 0, 1)
	iconPart(backHead, UDim2.fromOffset(3, 4), UDim2.fromScale(0.68, 0.45), Color3.fromRGB(20, 20, 24), 2, 0, 0, 1)
	-- Front face (bottom-left)
	local frontHead = iconPart(holder, UDim2.fromOffset(26, 26), UDim2.new(0.5, -5, 0.5, 3), Color3.fromRGB(255, 196, 38), 9, -6, 2.4, 2)
	UiKit.addGradient(frontHead, Color3.fromRGB(255, 224, 62), Color3.fromRGB(248, 146, 18))
	iconPart(frontHead, UDim2.fromOffset(5, 6), UDim2.fromScale(0.34, 0.46), Color3.fromRGB(16, 16, 20), 3, 0, 0, 1)
	iconPart(frontHead, UDim2.fromOffset(5, 6), UDim2.fromScale(0.68, 0.46), Color3.fromRGB(16, 16, 20), 3, 0, 0, 1)
	-- Eye shines
	iconPart(frontHead, UDim2.fromOffset(2, 2), UDim2.fromScale(0.32, 0.40), Color3.new(1, 1, 1), 1, 0, 0, 2)
	iconPart(frontHead, UDim2.fromOffset(2, 2), UDim2.fromScale(0.66, 0.40), Color3.new(1, 1, 1), 1, 0, 0, 2)
	-- Smile
	iconPart(frontHead, UDim2.fromOffset(8, 3), UDim2.fromScale(0.51, 0.72), Color3.fromRGB(145, 58, 12), 2, 0, 0, 1)
end

-- Shop: Custom red shopping basket icon with blue handle
function UiKit.Icons.buildShop(holder: Frame)
	makeIconImage(holder, "ShopIconImage", UiKit.IconAssets.Shop, 1.12)
end

-- VIP: Golden crown with purple velvet dome (matches reference VIP icon!)
function UiKit.Icons.buildVip(holder: Frame)
	-- Purple velvet center dome
	iconPart(holder, UDim2.fromOffset(22, 18), UDim2.new(0.5, 0, 0.5, -1), Color3.fromRGB(128, 38, 224), 8, 0, 2, 1)
	-- Crown left, center, right spikes
	iconPart(holder, UDim2.fromOffset(10, 20), UDim2.new(0.5, -12, 0.5, 0), Color3.fromRGB(255, 212, 24), 2, -16, 2.2, 2)
	iconPart(holder, UDim2.fromOffset(12, 24), UDim2.new(0.5, 0, 0.5, -3), Color3.fromRGB(255, 226, 44), 2, 0, 2.2, 3)
	iconPart(holder, UDim2.fromOffset(10, 20), UDim2.new(0.5, 12, 0.5, 0), Color3.fromRGB(255, 212, 24), 2, 16, 2.2, 2)
	-- Crown base band
	local band = iconPart(holder, UDim2.fromOffset(32, 11), UDim2.new(0.5, 0, 0.5, 10), Color3.fromRGB(255, 198, 20), 2, 0, 2.4, 4)
	UiKit.addGradient(band, Color3.fromRGB(255, 232, 48), Color3.fromRGB(238, 148, 8))
	-- Gem dot in center
	iconPart(band, UDim2.fromOffset(6, 6), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(168, 62, 255), 3, 0, 1.5, 1)
end

-- Cash Stack: Custom green bills bundle icon with orange-gold band
function UiKit.Icons.buildCashStack(holder: Frame)
	makeIconImage(holder, "CashIconImage", UiKit.IconAssets.Cash, 1.18)
end

-- Power Bolt: Golden-amber stylized power emblem for bottom-left Power HUD
function UiKit.Icons.buildPowerBolt(holder: Frame)
	iconPart(holder, UDim2.fromOffset(18, 18), UDim2.new(0.5, 0, 0.5, 0), Color3.fromRGB(255, 196, 24), 4, 45, 2.4, 1)
	iconPart(holder, UDim2.fromOffset(8, 8), UDim2.new(0.5, 0, 0.5, 0), Color3.fromRGB(255, 248, 180), 2, 45, 0, 2)
end

-- Drill Bit icon (for Buy / BitShop header)
function UiKit.Icons.buildDrillBit(holder: Frame)
	iconPart(holder, UDim2.fromOffset(22, 10), UDim2.new(0.5, 0, 0.5, -9), Color3.fromRGB(255, 196, 42), 2, 0, 2.2, 2)
	iconPart(holder, UDim2.fromOffset(16, 10), UDim2.new(0.5, 0, 0.5, 0), Color3.fromRGB(220, 230, 242), 2, 0, 2.2, 2)
	iconPart(holder, UDim2.fromOffset(10, 10), UDim2.new(0.5, 0, 0.5, 9), Color3.fromRGB(162, 178, 198), 2, 45, 2.2, 1)
end

-- Upgrades arrow icon: Custom shadowless green upward arrow (for Upgrades / Quarry header)
function UiKit.Icons.buildUpgrades(holder: Frame)
	makeIconImage(holder, "UpgradesIconImage", UiKit.IconAssets.Upgrades, 1.14)
end

-- Fusion icon: Converging cyan & magenta crystals around a bright core (for Fuse tile & header)
function UiKit.Icons.buildFusion(holder: Frame)
	iconPart(holder, UDim2.fromOffset(14, 18), UDim2.new(0.5, -9, 0.5, 2), Color3.fromRGB(80, 238, 255), 3, -18, 2.2, 1)
	iconPart(holder, UDim2.fromOffset(14, 18), UDim2.new(0.5, 9, 0.5, 2), Color3.fromRGB(255, 102, 242), 3, 18, 2.2, 1)
	local core = iconPart(holder, UDim2.fromOffset(16, 16), UDim2.new(0.5, 0, 0.5, -2), Color3.fromRGB(255, 245, 130), 4, 45, 2.4, 3)
	iconPart(core, UDim2.fromOffset(7, 7), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1), 2, 0, 0, 4)
end

-- ============================================================================
-- Responsive Viewport Utilities (Phones, Tablets, Laptops & Desktops)
-- ============================================================================
function UiKit.getViewportSize(): Vector2
	local cam = Workspace.CurrentCamera
	if cam then
		local sz = cam.ViewportSize
		if sz.X > 1 and sz.Y > 1 then
			return sz
		end
	end
	return Vector2.new(1280, 720)
end

function UiKit.getSafeTopInset(): number
	local ok, topLeft = pcall(function()
		local tl, _ = GuiService:GetGuiInset()
		return tl
	end)
	if ok and typeof(topLeft) == "Vector2" then
		return math.max(0, topLeft.Y)
	end
	return 36
end

function UiKit.isCompactTouch(vp: Vector2?): boolean
	local size = vp or UiKit.getViewportSize()
	local minDim = math.min(size.X, size.Y)
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return minDim <= 640
	end
	return minDim <= 460
end

function UiKit.getHudScale(vp: Vector2?): number
	local size = vp or UiKit.getViewportSize()
	local raw = math.min(size.X / 1180, size.Y / 680)
	return math.clamp(raw, 0.56, 1.08)
end

function UiKit.getHotbarScale(vp: Vector2?): number
	local size = vp or UiKit.getViewportSize()
	local isPortrait = size.Y > size.X
	local maxFracX = if isPortrait then 0.96 elseif size.X <= 860 then 0.62 else 0.72
	local hud = UiKit.getHudScale(size)
	local widthFit = (size.X * maxFracX) / 432
	return math.clamp(math.min(hud * 1.08, widthFit), 0.50, 1.15)
end

function UiKit.fitScale(
	contentW: number,
	contentH: number,
	maxFracX: number?,
	maxFracY: number?,
	minScale: number?,
	maxScale: number?,
	vp: Vector2?
): number
	local size = vp or UiKit.getViewportSize()
	local fx = maxFracX or 0.90
	local fy = maxFracY or 0.86
	local sX = (size.X * fx) / math.max(1, contentW)
	local sY = (size.Y * fy) / math.max(1, contentH)
	return math.clamp(math.min(sX, sY), minScale or 0.45, maxScale or 1.12)
end

function UiKit.bindResponsive(target: Instance, onUpdate: (vp: Vector2) -> ())
	local vpConn: RBXScriptConnection? = nil
	local camConn: RBXScriptConnection? = nil
	local alive = true

	local function invoke()
		if not alive or not target.Parent then
			return
		end
		onUpdate(UiKit.getViewportSize())
	end

	local function hookCamera(cam: Camera?)
		if vpConn then
			vpConn:Disconnect()
			vpConn = nil
		end
		if cam then
			vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(invoke)
		end
		invoke()
	end

	hookCamera(Workspace.CurrentCamera)
	camConn = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		hookCamera(Workspace.CurrentCamera)
	end)

	target.Destroying:Connect(function()
		alive = false
		if vpConn then
			vpConn:Disconnect()
			vpConn = nil
		end
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
	end)
end

return UiKit
