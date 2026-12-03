--!strict
-- Reusable UI building helpers for Drop a Drill's stylized low-poly simulator HUD.

local TweenService = game:GetService("TweenService")

local UiKit = {}

UiKit.Colors = {
	PanelBg = Color3.fromRGB(24, 28, 40),
	PanelAlt = Color3.fromRGB(34, 40, 56),
	CardBg = Color3.fromRGB(42, 48, 68),
	Stroke = Color3.fromRGB(14, 16, 24),
	TextMain = Color3.fromRGB(245, 248, 255),
	TextMuted = Color3.fromRGB(172, 182, 206),
	Cash = Color3.fromRGB(85, 235, 130),
	Power = Color3.fromRGB(255, 185, 55),
	Luck = Color3.fromRGB(115, 210, 255),
	Accent = Color3.fromRGB(70, 155, 255),
	Danger = Color3.fromRGB(235, 75, 85),
	Purple = Color3.fromRGB(175, 90, 255),
}

function UiKit.addCorner(inst: GuiObject, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = inst
	return c
end

function UiKit.addStroke(inst: GuiObject, thickness: number?, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2.5
	s.Color = color or UiKit.Colors.Stroke
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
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
		UiKit.addStroke(f, 2.5)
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
	l.Parent = props.parent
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
	parent: Instance,
}): TextButton
	local b = Instance.new("TextButton")
	b.Name = props.name or "Button"
	b.Size = props.size
	b.Position = props.position or UDim2.new()
	b.AnchorPoint = props.anchorPoint or Vector2.zero
	b.BackgroundColor3 = props.color or UiKit.Colors.Accent
	b.Text = props.text
	b.TextColor3 = props.textColor or Color3.new(1, 1, 1)
	b.Font = Enum.Font.FredokaOne
	b.TextSize = props.textSize or 18
	b.AutoButtonColor = true
	b.BorderSizePixel = 0
	b.Parent = props.parent
	UiKit.addCorner(b, props.radius or 10)
	UiKit.addStroke(b, 2)
	return b
end

function UiKit.popToast(container: Frame, message: string, color: Color3?)
	local toast = UiKit.makeFrame({
		name = "Toast",
		size = UDim2.new(0, 380, 0, 42),
		color = UiKit.Colors.PanelBg,
		radius = 12,
		parent = container,
	})
	toast.BackgroundTransparency = 0.08
	local lbl = UiKit.makeLabel({
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.fromOffset(8, 0),
		text = message,
		color = color or UiKit.Colors.Power,
		textSize = 17,
		parent = toast,
	})
	lbl.TextTruncate = Enum.TextTruncate.AtEnd

	task.delay(2.6, function()
		if toast.Parent then
			local tw = TweenService:Create(toast, TweenInfo.new(0.25), { BackgroundTransparency = 1 })
			local tw2 = TweenService:Create(lbl, TweenInfo.new(0.25), { TextTransparency = 1 })
			tw:Play()
			tw2:Play()
			tw.Completed:Wait()
			toast:Destroy()
		end
	end)
end

return UiKit
