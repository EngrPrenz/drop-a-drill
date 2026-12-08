--!strict
-- Unified bold geometric Montserrat typography matching the reference simulator style
-- (heavy geometric letterforms paired with crisp rounded midnight-ink outlines across all UI & 3D signage).

local FontTheme = {}

FontTheme.FAMILY = "rbxasset://fonts/families/Montserrat.json"

FontTheme.Heavy = Font.new(FontTheme.FAMILY, Enum.FontWeight.Heavy, Enum.FontStyle.Normal)
FontTheme.ExtraBold = Font.new(FontTheme.FAMILY, Enum.FontWeight.ExtraBold, Enum.FontStyle.Normal)
FontTheme.Bold = Font.new(FontTheme.FAMILY, Enum.FontWeight.Bold, Enum.FontStyle.Normal)

-- Signature deep midnight-ink & forest-ink outline tones (smooth rounded joins)
FontTheme.StrokeColor = Color3.fromRGB(12, 20, 34)
FontTheme.CashStrokeColor = Color3.fromRGB(8, 24, 14)

function FontTheme.resolveFace(font: Enum.Font?): Font
	if font == Enum.Font.GothamMedium or font == Enum.Font.Gotham or font == Enum.Font.SourceSans then
		return FontTheme.Bold
	elseif font == Enum.Font.GothamBold or font == Enum.Font.GothamSemibold then
		return FontTheme.ExtraBold
	end
	return FontTheme.Heavy
end

function FontTheme.strokeThicknessForSize(textSize: number): number
	return math.clamp(textSize * 0.145, 1.6, 4.2)
end

function FontTheme.applyStroke(
	label: GuiObject,
	thickness: number?,
	color: Color3?,
	transparency: number?
): UIStroke
	local existing: UIStroke? = nil
	for _, child in ipairs(label:GetChildren()) do
		if child:IsA("UIStroke") and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
			existing = child
			break
		end
	end
	local stroke = existing or Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = thickness or 2.4
	stroke.Color = color or FontTheme.StrokeColor
	stroke.Transparency = transparency or 0
	stroke.Parent = label
	return stroke
end

return FontTheme
