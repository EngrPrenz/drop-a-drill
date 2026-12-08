--!strict
-- Responsive client-side stratum description signs that glide along the cutaway Earth Column
-- to stay readable at any horizontal plot position, camera angle, or plunge depth.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local DrillMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DrillMath"))
local UiKit = require(script.Parent.UiKit)

local StratumSignController = {}

type SignEntry = {
	stratum: GameConfig.StratumDef,
	part: Part,
	curX: number,
	curY: number,
	initialized: boolean,
}

local started = false
local signEntries: { SignEntry } = {}
local signsFolder: Folder? = nil

local plungeActive = false
local plungeX = 0
local plungeY = GameConfig.TOTAL_COLUMN_HEIGHT

local NORMAL_SIGN_SIZE = Vector3.new(54, 21, 0.2)
local PLUNGE_SIGN_SIZE = Vector3.new(38, 15, 0.2)
local PLUNGE_SIGN_OFFSET_X = -36

local function hideStaticLabels(column: Instance)
	for _, desc in ipairs(column:GetDescendants()) do
		if desc:IsA("SurfaceGui") and (desc.Name == "StaticDepthLabel" or desc.Name == "DepthLabel") then
			desc.Enabled = false
		end
	end
end

local function ensureSignsFolder(): Folder
	local cam = Workspace.CurrentCamera
	local targetParent: Instance = cam or Workspace
	if signsFolder and signsFolder.Parent then
		if signsFolder.Parent ~= targetParent then
			signsFolder.Parent = targetParent
		end
		return signsFolder
	end

	local folder = Instance.new("Folder")
	folder.Name = "ResponsiveStratumSigns"
	folder.Parent = targetParent
	signsFolder = folder
	return folder
end

local function buildSignPart(stratum: GameConfig.StratumDef, parent: Folder): Part
	local anchor = Instance.new("Part")
	anchor.Name = "ResponsiveSign_" .. stratum.id
	anchor.Size = Vector3.new(54, 21, 0.2)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.CastShadow = false
	anchor.CFrame = CFrame.new(0, GameConfig.TOTAL_COLUMN_HEIGHT - 22, 51)
	anchor.Parent = parent

	local gui = Instance.new("SurfaceGui")
	gui.Name = "StratumCardGui"
	gui.Face = Enum.NormalId.Back -- +Z outward cutaway face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(540, 210)
	gui.LightInfluence = 0
	gui.MaxDistance = 1200
	gui.AlwaysOnTop = false
	gui.Parent = anchor

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	card.Parent = gui

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, -24, 0, 48)
	titleLbl.Position = UDim2.fromOffset(12, 10)
	titleLbl.BackgroundTransparency = 1
	titleLbl.FontFace = UiKit.Fonts.Heavy
	titleLbl.Text = string.upper(stratum.name)
	titleLbl.TextColor3 = Color3.new(1, 1, 1)
	titleLbl.TextSize = 36
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.Parent = card

	local titleStroke = Instance.new("UIStroke")
	titleStroke.Thickness = 4
	titleStroke.Color = UiKit.Fonts.StrokeColor
	titleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	titleStroke.LineJoinMode = Enum.LineJoinMode.Round
	titleStroke.Parent = titleLbl

	local pillsRow = Instance.new("Frame")
	pillsRow.Name = "PillsRow"
	pillsRow.Size = UDim2.new(1, -24, 0, 40)
	pillsRow.Position = UDim2.fromOffset(12, 64)
	pillsRow.BackgroundTransparency = 1
	pillsRow.Parent = card

	local pillsLayout = Instance.new("UIListLayout")
	pillsLayout.FillDirection = Enum.FillDirection.Horizontal
	pillsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	pillsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	pillsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pillsLayout.Padding = UDim.new(0, 14)
	pillsLayout.Parent = pillsRow

	local depthPill = UiKit.makePill({
		name = "DepthPill",
		height = 36,
		text = string.format("%s – %s", DrillMath.formatMeters(stratum.minDepth), DrillMath.formatMeters(stratum.maxDepth)),
		color = UiKit.Colors.PanelBg,
		textColor = UiKit.Colors.TextMain,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 2.5,
		textSize = 20,
		textStroke = true,
		paddingX = 14,
		parent = pillsRow,
	})
	depthPill.LayoutOrder = 1

	local luckPill = UiKit.makePill({
		name = "LuckPill",
		height = 36,
		text = string.format("x%.1f LUCK", stratum.luckMult),
		color = UiKit.Colors.Power,
		textColor = UiKit.Colors.TextOnColor,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 2.5,
		textSize = 20,
		textStroke = true,
		paddingX = 14,
		parent = pillsRow,
	})
	luckPill.LayoutOrder = 2

	local descLbl = Instance.new("TextLabel")
	descLbl.Name = "Description"
	descLbl.Size = UDim2.new(1, -36, 0, 82)
	descLbl.Position = UDim2.fromOffset(18, 114)
	descLbl.BackgroundTransparency = 1
	descLbl.FontFace = UiKit.Fonts.ExtraBold
	descLbl.Text = stratum.description
	descLbl.TextColor3 = Color3.fromRGB(255, 244, 224)
	descLbl.TextSize = 21
	descLbl.TextWrapped = true
	descLbl.Parent = card

	local descStroke = Instance.new("UIStroke")
	descStroke.Thickness = 3
	descStroke.Color = UiKit.Fonts.StrokeColor
	descStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	descStroke.LineJoinMode = Enum.LineJoinMode.Round
	descStroke.Parent = descLbl

	return anchor
end

local function computeStratumSpan(column: Instance, stratum: GameConfig.StratumDef): (number?, number?)
	local layerPart = column:FindFirstChild("Stratum_" .. stratum.id) :: BasePart?
	if not layerPart then
		return nil, nil
	end
	local bottomY = layerPart.Position.Y - layerPart.Size.Y * 0.5
	local topY = layerPart.Position.Y + layerPart.Size.Y * 0.5
	if stratum.id == "Topsoil" then
		local grass = column:FindFirstChild("GrassCap") :: BasePart?
		if grass then
			topY = math.max(topY, grass.Position.Y + grass.Size.Y * 0.5)
		end
	end
	return bottomY, topY
end

function StratumSignController.setPlungeFocus(x: number, y: number)
	local entering = not plungeActive
	plungeActive = true
	plungeX = x
	plungeY = y
	if entering then
		for _, entry in ipairs(signEntries) do
			entry.initialized = false
		end
	end
end

function StratumSignController.clearPlungeFocus()
	plungeActive = false
end

function StratumSignController.start()
	if started then
		return
	end
	started = true

	local folder = ensureSignsFolder()
	for _, stratum in ipairs(GameConfig.STRATA) do
		local p = buildSignPart(stratum, folder)
		table.insert(signEntries, {
			stratum = stratum,
			part = p,
			curX = 0,
			curY = GameConfig.TOTAL_COLUMN_HEIGHT - 22,
			initialized = false,
		})
	end

	local lastHiddenColumn: Instance? = nil

	RunService.RenderStepped:Connect(function(dt: number)
		local world = Workspace:FindFirstChild("DropADrillWorld")
		local site = world and world:FindFirstChild("SharedDrillSite")
		local column = site and site:FindFirstChild("EarthColumn")
		if not column then
			return
		end

		if column ~= lastHiddenColumn then
			lastHiddenColumn = column
			hideStaticLabels(column)
		end

		local topPart = column:FindFirstChild("Stratum_Topsoil") :: BasePart?
		if not topPart then
			return
		end

		ensureSignsFolder()

		local centerX = topPart.Position.X
		local halfW = topPart.Size.X * 0.5
		local frontFaceZ = topPart.Position.Z + topPart.Size.Z * 0.5
		local targetSize = if plungeActive then PLUNGE_SIGN_SIZE else NORMAL_SIGN_SIZE
		local marginX = targetSize.X * 0.5 + 4
		local minX = centerX - halfW + marginX
		local maxX = centerX + halfW - marginX

		local cam = Workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.new(0, GameConfig.TOTAL_COLUMN_HEIGHT, 0)
		local player = Players.LocalPlayer
		local char = player and player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

		local rawTargetX: number
		if plungeActive then
			rawTargetX = plungeX + PLUNGE_SIGN_OFFSET_X
		elseif hrp then
			rawTargetX = hrp.Position.X
		else
			rawTargetX = camPos.X
		end
		local clampedX = math.clamp(rawTargetX, minX, maxX)

		local alphaX = math.clamp(dt * 10, 0, 1)
		local alphaY = math.clamp(dt * 12, 0, 1)
		local padY = if plungeActive then 10 else 16

		for _, entry in ipairs(signEntries) do
			if entry.part.Size ~= targetSize then
				entry.part.Size = targetSize
			end
			local bottomY, topY = computeStratumSpan(column, entry.stratum)
			if bottomY and topY then
				local minY = bottomY + padY
				local maxY = topY - padY
				if minY > maxY then
					local mid = (bottomY + topY) * 0.5
					minY = mid
					maxY = mid
				end

				local targetY: number
				if plungeActive then
					targetY = math.clamp(plungeY - 6, minY, maxY)
				elseif camPos.Y < GameConfig.TOTAL_COLUMN_HEIGHT - 30 then
					targetY = math.clamp(camPos.Y - 8, minY, maxY)
				else
					targetY = maxY
				end

				if not entry.initialized then
					entry.curX = clampedX
					entry.curY = targetY
					entry.initialized = true
				else
					entry.curX += (clampedX - entry.curX) * alphaX
					entry.curY += (targetY - entry.curY) * alphaY
				end

				entry.part.CFrame = CFrame.new(entry.curX, entry.curY, frontFaceZ + 0.6)
			end
		end
	end)
end

return StratumSignController
