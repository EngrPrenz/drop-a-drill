--!strict
-- Client orchestrator for Drop a Drill HUD, world ProximityPrompts, Drill Launches, and Modals.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local DrillMath = require(ReplicatedStorage.Shared:WaitForChild("DrillMath"))
local ModelFactory = require(ReplicatedStorage.Shared:WaitForChild("ModelFactory"))
local FontTheme = require(ReplicatedStorage.Shared:WaitForChild("FontTheme"))

local ClientModules = script.Parent:WaitForChild("ClientModules")
local UiKit = require(ClientModules:WaitForChild("UiKit"))
local CutawayDirector = require(ClientModules:WaitForChild("CutawayDirector"))
local Modals = require(ClientModules:WaitForChild("Modals"))
local HotbarController = require(ClientModules:WaitForChild("HotbarController"))
local TrainingAnimator = require(ClientModules:WaitForChild("TrainingAnimator"))
local TrainingMinigame = require(ClientModules:WaitForChild("TrainingMinigame"))
local HoldAnimator = require(ClientModules:WaitForChild("HoldAnimator"))
local StratumSignController = require(ClientModules:WaitForChild("StratumSignController"))
local DrillVFXController = require(ClientModules:WaitForChild("DrillVFXController"))
local ShopRestockAlert = require(ClientModules:WaitForChild("ShopRestockAlert"))
HoldAnimator.start()
StratumSignController.start()

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StateSync = Remotes:WaitForChild("StateSync") :: RemoteEvent
local TrainAction = Remotes:WaitForChild("TrainAction") :: RemoteEvent
local LaunchDrill = Remotes:WaitForChild("LaunchDrill") :: RemoteFunction
local ShopAction = Remotes:WaitForChild("ShopAction") :: RemoteFunction
local MuseumAction = Remotes:WaitForChild("MuseumAction") :: RemoteFunction
local MetaAction = Remotes:WaitForChild("MetaAction") :: RemoteFunction
local DrillVFXEvent = Remotes:FindFirstChild("DrillVFXEvent") :: RemoteEvent?

local player = Players.LocalPlayer
local cliffRig = require(ClientModules:WaitForChild("CliffRigController")).start(player)
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DropADrillHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui
local seasonalHud = require(ClientModules:WaitForChild("SeasonUIController")).create(screenGui)

local function playUiSfx(soundId: string, volume: number?, speed: number?)
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume or 0.45
	s.PlaybackSpeed = speed or 1.0
	local sfxGroup = SoundService:FindFirstChild("SFXSoundGroup")
	if sfxGroup and sfxGroup:IsA("SoundGroup") then
		s.SoundGroup = sfxGroup
	end
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		if s.Parent then s:Destroy() end
	end)
	task.delay(3.5, function()
		if s.Parent then s:Destroy() end
	end)
end

-- Toast stack below the seasonal banner.
local toastHolder = Instance.new("Frame")
toastHolder.Name = "ToastHolder"
toastHolder.Size = UDim2.fromOffset(450, 160)
toastHolder.Position = UDim2.new(0.5, 0, 0, 112)
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.BackgroundTransparency = 1
toastHolder.ZIndex = 20
toastHolder.Parent = screenGui
local toastLayout = Instance.new("UIListLayout")
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.Padding = UDim.new(0, 6)
toastLayout.Parent = toastHolder

-- 1. Top-Center Stud QuickNav Bar: [ Buy ] [  Base  ] [ Upgrades ]
local quickNav = Instance.new("Frame")
quickNav.Name = "QuickNav"
quickNav.Size = UDim2.fromOffset(0, 56)
quickNav.AutomaticSize = Enum.AutomaticSize.X
quickNav.Position = UDim2.new(0.5, 0, 0, 12)
quickNav.AnchorPoint = Vector2.new(0.5, 0)
quickNav.BackgroundTransparency = 1
quickNav.ZIndex = 10
quickNav.Parent = screenGui
local quickLayout = Instance.new("UIListLayout")
quickLayout.FillDirection = Enum.FillDirection.Horizontal
quickLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
quickLayout.VerticalAlignment = Enum.VerticalAlignment.Center
quickLayout.SortOrder = Enum.SortOrder.LayoutOrder
quickLayout.Padding = UDim.new(0, 10)
quickLayout.Parent = quickNav

-- 2. Left-Edge Square Stud Icon Grid (Rebirth/Museum, Index/Invite, Shop/Fuse)
local sideRail = Instance.new("Frame")
sideRail.Name = "SideRail"
sideRail.Size = UDim2.fromOffset(180, 276)
sideRail.Position = UDim2.new(0, 14, 0.5, -18)
sideRail.AnchorPoint = Vector2.new(0, 0.5)
sideRail.BackgroundTransparency = 1
sideRail.ZIndex = 10
sideRail.Parent = screenGui
local sideGrid = Instance.new("UIGridLayout")
sideGrid.CellSize = UDim2.fromOffset(84, 84)
sideGrid.CellPadding = UDim2.fromOffset(12, 12)
sideGrid.FillDirection = Enum.FillDirection.Horizontal
sideGrid.FillDirectionMaxCells = 2
sideGrid.SortOrder = Enum.SortOrder.LayoutOrder
sideGrid.Parent = sideRail

-- 2b. Right-Edge Developer / Admin Tools Tab (STRICTLY visible to Admins / Developers only)
local adminRail = Instance.new("Frame")
adminRail.Name = "AdminRail"
adminRail.Size = UDim2.fromOffset(84, 84)
adminRail.Position = UDim2.new(1, -14, 0.46, 0)
adminRail.AnchorPoint = Vector2.new(1, 0.5)
adminRail.BackgroundTransparency = 1
adminRail.ZIndex = 12
adminRail.Visible = false
adminRail.Parent = screenGui
local adminRailScale = Instance.new("UIScale")
adminRailScale.Parent = adminRail

local adminTile = UiKit.makeIconTile({
	name = "AdminTile",
	size = 84,
	label = "Admin",
	gradient = UiKit.Gradients.Danger,
	iconBuilder = UiKit.Icons.buildVip,
	parent = adminRail,
})
adminTile.Position = UDim2.fromScale(0.5, 0.5)
adminTile.AnchorPoint = Vector2.new(0.5, 0.5)
adminTile.ZIndex = 12

-- 3. Bottom-Left Frameless Outlined Currency Stack (Power above, big green $Cash below)
local statStack = Instance.new("Frame")
statStack.Name = "StatStack"
statStack.Size = UDim2.fromOffset(0, 0)
statStack.AutomaticSize = Enum.AutomaticSize.XY
statStack.Position = UDim2.new(0, 14, 1, -12)
statStack.AnchorPoint = Vector2.new(0, 1)
statStack.BackgroundTransparency = 1
statStack.ZIndex = 10
statStack.Parent = screenGui
local statLayout = Instance.new("UIListLayout")
statLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
statLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
statLayout.SortOrder = Enum.SortOrder.LayoutOrder
statLayout.Padding = UDim.new(0, 2)
statLayout.Parent = statStack

local buffStack = Instance.new("Frame")
buffStack.Name = "BuffStack"
buffStack.Size = UDim2.fromOffset(0, 0)
buffStack.AutomaticSize = Enum.AutomaticSize.XY
buffStack.Position = UDim2.new(1, -64, 1, -20)
buffStack.AnchorPoint = Vector2.new(1, 1)
buffStack.BackgroundTransparency = 1
buffStack.ZIndex = 12
buffStack.Parent = screenGui
local buffLayout = Instance.new("UIListLayout")
buffLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
buffLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
buffLayout.SortOrder = Enum.SortOrder.LayoutOrder
buffLayout.Padding = UDim.new(0, 4)
buffLayout.Parent = buffStack

local setBonusChip, setBonusLbl = UiKit.makePill({
	name = "SetBonusChip",
	height = 32,
	text = "Set Bonus",
	color = Color3.fromRGB(54, 42, 78),
	textColor = Color3.fromRGB(255, 224, 115),
	strokeColor = UiKit.Colors.Stroke,
	strokeThickness = 2.6,
	textSize = 16,
	textStroke = true,
	radius = 3,
	paddingX = 10,
	parent = buffStack,
})
setBonusChip.LayoutOrder = 1
setBonusChip.Visible = false
require(ClientModules:WaitForChild("LuckObbyController")).start(buffStack)

local powerRow = Instance.new("Frame")
powerRow.Name = "PowerRow"
powerRow.Size = UDim2.fromOffset(0, 38)
powerRow.AutomaticSize = Enum.AutomaticSize.X
powerRow.BackgroundTransparency = 1
powerRow.LayoutOrder = 1
powerRow.Parent = statStack
local powerRowLayout = Instance.new("UIListLayout")
powerRowLayout.FillDirection = Enum.FillDirection.Horizontal
powerRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
powerRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
powerRowLayout.Padding = UDim.new(0, 7)
powerRowLayout.Parent = powerRow

local powerIconHolder = Instance.new("Frame")
powerIconHolder.Name = "PowerIcon"
powerIconHolder.Size = UDim2.fromOffset(36, 36)
powerIconHolder.BackgroundTransparency = 1
powerIconHolder.LayoutOrder = 1
powerIconHolder.Parent = powerRow
UiKit.Icons.buildPowerBolt(powerIconHolder)

local powerLbl = Instance.new("TextLabel")
powerLbl.Name = "PowerValue"
powerLbl.Size = UDim2.fromOffset(0, 36)
powerLbl.AutomaticSize = Enum.AutomaticSize.X
powerLbl.BackgroundTransparency = 1
powerLbl.Text = "0 PWR"
powerLbl.TextColor3 = Color3.fromRGB(255, 212, 36)
powerLbl.FontFace = FontTheme.Heavy
powerLbl.TextSize = 26
powerLbl.LayoutOrder = 2
powerLbl.Parent = powerRow
UiKit.addStroke(powerLbl, 3.0, FontTheme.StrokeColor, Enum.ApplyStrokeMode.Contextual)

local rebirthChip, rebirthChipLbl = UiKit.makePill({
	name = "RebirthChip",
	height = 28,
	text = "R1",
	color = UiKit.Colors.Purple,
	textColor = UiKit.Colors.TextOnColor,
	strokeColor = UiKit.Colors.Stroke,
	strokeThickness = 2.4,
	textSize = 15,
	textStroke = true,
	radius = 3,
	parent = powerRow,
})
rebirthChip.LayoutOrder = 3
rebirthChip.Visible = false

local cashRow = Instance.new("Frame")
cashRow.Name = "CashRow"
cashRow.Size = UDim2.fromOffset(0, 56)
cashRow.AutomaticSize = Enum.AutomaticSize.X
cashRow.BackgroundTransparency = 1
cashRow.LayoutOrder = 2
cashRow.Parent = statStack
local cashRowLayout = Instance.new("UIListLayout")
cashRowLayout.FillDirection = Enum.FillDirection.Horizontal
cashRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
cashRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
cashRowLayout.Padding = UDim.new(0, 10)
cashRowLayout.Parent = cashRow

local cashIconHolder = Instance.new("Frame")
cashIconHolder.Name = "CashIcon"
cashIconHolder.Size = UDim2.fromOffset(60, 52)
cashIconHolder.BackgroundTransparency = 1
cashIconHolder.LayoutOrder = 1
cashIconHolder.Parent = cashRow
UiKit.Icons.buildCashStack(cashIconHolder)

local cashLbl = Instance.new("TextLabel")
cashLbl.Name = "CashValue"
cashLbl.Size = UDim2.fromOffset(0, 50)
cashLbl.AutomaticSize = Enum.AutomaticSize.X
cashLbl.BackgroundTransparency = 1
cashLbl.Text = "$0"
cashLbl.TextColor3 = Color3.fromRGB(115, 238, 36)
cashLbl.FontFace = FontTheme.Heavy
cashLbl.TextSize = 44
cashLbl.LayoutOrder = 2
cashLbl.Parent = cashRow
UiKit.addStroke(cashLbl, 4.0, FontTheme.CashStrokeColor, Enum.ApplyStrokeMode.Contextual)

local cpsChip, cpsLbl = UiKit.makePill({
	name = "CpsChip",
	height = 28,
	text = "+$0/s",
	color = Color3.fromRGB(48, 52, 56),
	textColor = Color3.fromRGB(124, 246, 52),
	strokeColor = UiKit.Colors.Stroke,
	strokeThickness = 2.4,
	textSize = 15,
	textStroke = true,
	radius = 3,
	parent = cashRow,
})
cpsChip.LayoutOrder = 3
cpsChip.Visible = false

-- 4. Bottom-Center Compact Bit & Auto Tray (Stud-Simulator style)
local bottomTray = Instance.new("Frame")
bottomTray.Name = "BottomTray"
bottomTray.Size = UDim2.fromOffset(0, 46)
bottomTray.AutomaticSize = Enum.AutomaticSize.X
bottomTray.Position = UDim2.new(0.5, 0, 1, -94)
bottomTray.AnchorPoint = Vector2.new(0.5, 1)
bottomTray.BackgroundTransparency = 1
bottomTray.Parent = screenGui
local trayLayout = Instance.new("UIListLayout")
trayLayout.FillDirection = Enum.FillDirection.Horizontal
trayLayout.VerticalAlignment = Enum.VerticalAlignment.Center
trayLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
trayLayout.SortOrder = Enum.SortOrder.LayoutOrder
trayLayout.Padding = UDim.new(0, 8)
trayLayout.Parent = bottomTray

local bitBtn = Instance.new("TextButton")
bitBtn.Name = "EquippedBitBtn"
bitBtn.Size = UDim2.fromOffset(0, 46)
bitBtn.AutomaticSize = Enum.AutomaticSize.X
bitBtn.BackgroundColor3 = Color3.new(1, 1, 1)
bitBtn.Text = ""
bitBtn.AutoButtonColor = false
bitBtn.BorderSizePixel = 0
bitBtn.LayoutOrder = 1
bitBtn.Parent = bottomTray
UiKit.addCorner(bitBtn, 3)
UiKit.addStroke(bitBtn, 2.8, UiKit.Colors.Stroke)
local bitBtnGrad = Instance.new("UIGradient")
bitBtnGrad.Name = "BitTierGrad"
bitBtnGrad.Rotation = 90
bitBtnGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(252, 254, 255)),
	ColorSequenceKeypoint.new(0.52, Color3.fromRGB(214, 224, 240)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(148, 162, 188)),
})
bitBtnGrad.Parent = bitBtn
UiKit.addPadding(bitBtn, 0, 10, 0, 8)
UiKit.attachSpring(bitBtn)

local HUD_BIT_TIER_COLORS: { [number]: { top: Color3, mid: Color3, bottom: Color3 } } = {
	[1] = { top = Color3.fromRGB(252, 254, 255), mid = Color3.fromRGB(214, 224, 240), bottom = Color3.fromRGB(148, 162, 188) },
	[2] = { top = Color3.fromRGB(118, 255, 108), mid = Color3.fromRGB(36, 214, 78), bottom = Color3.fromRGB(10, 122, 42) },
	[3] = { top = Color3.fromRGB(102, 224, 255), mid = Color3.fromRGB(30, 148, 255), bottom = Color3.fromRGB(14, 62, 196) },
	[4] = { top = Color3.fromRGB(168, 255, 255), mid = Color3.fromRGB(22, 220, 255), bottom = Color3.fromRGB(10, 102, 204) },
	[5] = { top = Color3.fromRGB(236, 122, 255), mid = Color3.fromRGB(172, 44, 255), bottom = Color3.fromRGB(84, 14, 178) },
	[6] = { top = Color3.fromRGB(255, 248, 96), mid = Color3.fromRGB(255, 176, 18), bottom = Color3.fromRGB(204, 82, 4) },
	[7] = { top = Color3.fromRGB(112, 255, 246), mid = Color3.fromRGB(12, 214, 204), bottom = Color3.fromRGB(8, 74, 102) },
	[8] = { top = Color3.fromRGB(255, 114, 174), mid = Color3.fromRGB(250, 26, 98), bottom = Color3.fromRGB(136, 8, 56) },
}

local function applyEquippedBitColor(bitId: string)
	local bitDef = GameConfig.BitsById[bitId] or GameConfig.DRILL_BITS[1]
	bitBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	if bitDef.isSpecial then
		local lid = string.lower(bitDef.id)
		if string.find(lid, "prismatic") then
			bitBtnGrad.Rotation = 18
			bitBtnGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 84, 194)),
				ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 214, 66)),
				ColorSequenceKeypoint.new(0.50, Color3.fromRGB(78, 255, 178)),
				ColorSequenceKeypoint.new(0.75, Color3.fromRGB(82, 196, 255)),
				ColorSequenceKeypoint.new(1.0, Color3.fromRGB(196, 96, 255)),
			})
			return
		elseif string.find(lid, "titan") then
			bitBtnGrad.Rotation = 90
			bitBtnGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 252, 128)),
				ColorSequenceKeypoint.new(0.52, Color3.fromRGB(255, 194, 20)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(194, 88, 4)),
			})
			return
		elseif string.find(lid, "deep") then
			bitBtnGrad.Rotation = 90
			bitBtnGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 68)),
				ColorSequenceKeypoint.new(0.52, Color3.fromRGB(255, 78, 16)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(178, 12, 8)),
			})
			return
		end
	end
	local style = HUD_BIT_TIER_COLORS[bitDef.order]
	bitBtnGrad.Rotation = 90
	if style then
		bitBtnGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, style.top),
			ColorSequenceKeypoint.new(0.52, style.mid),
			ColorSequenceKeypoint.new(1, style.bottom),
		})
	else
		local base = bitDef.color or UiKit.Colors.Accent
		bitBtnGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, UiKit.lighten(base, 0.35)),
			ColorSequenceKeypoint.new(0.52, base),
			ColorSequenceKeypoint.new(1, UiKit.darken(base, 0.35)),
		})
	end
end

local bitLayout = Instance.new("UIListLayout")
bitLayout.FillDirection = Enum.FillDirection.Horizontal
bitLayout.VerticalAlignment = Enum.VerticalAlignment.Center
bitLayout.SortOrder = Enum.SortOrder.LayoutOrder
bitLayout.Padding = UDim.new(0, 7)
bitLayout.Parent = bitBtn

-- 3D ViewportFrame showing the actual equipped drill bit model
local bitVp = Instance.new("ViewportFrame")
bitVp.Name = "EquippedBitViewport"
bitVp.Size = UDim2.fromOffset(38, 38)
bitVp.BackgroundTransparency = 1
bitVp.BorderSizePixel = 0
bitVp.Ambient = Color3.fromRGB(215, 220, 232)
bitVp.LightColor = Color3.fromRGB(255, 252, 242)
bitVp.LightDirection = Vector3.new(-1, -1.2, -1)
bitVp.LayoutOrder = 1
bitVp.Parent = bitBtn

local bitVpCam = Instance.new("Camera")
bitVpCam.FieldOfView = 38
bitVpCam.CFrame = CFrame.lookAt(Vector3.new(0, -0.35, 11.8), Vector3.new(0, -0.55, 0))
bitVpCam.Parent = bitVp
bitVp.CurrentCamera = bitVpCam

local currentHudBitId: string? = nil
local currentHudBitModel: Model? = nil
local currentHudBitTilt = CFrame.Angles(math.rad(14), 0, math.rad(-18))

local function setEquippedBitPreview(bitId: string)
	applyEquippedBitColor(bitId)
	if currentHudBitId == bitId and currentHudBitModel and currentHudBitModel.Parent then
		return
	end
	currentHudBitId = bitId
	for _, child in ipairs(bitVp:GetChildren()) do
		if child:IsA("Model") or child:IsA("BasePart") then
			child:Destroy()
		end
	end
	currentHudBitModel = nil
	local ok, bitModel = pcall(function()
		return ModelFactory.buildDrillBitModel(bitId, CFrame.new(), {
			previewMode = true,
			includeVfx = false,
		})
	end)
	if ok and bitModel then
		bitModel.Parent = bitVp
		bitModel:PivotTo(currentHudBitTilt)
		local cf, sz = bitModel:GetBoundingBox()
		local maxSpan = math.max(sz.X, sz.Y, sz.Z, 4)
		local dist = (maxSpan * 0.5) / math.tan(math.rad(19)) * 1.20
		bitVpCam.CFrame = CFrame.lookAt(Vector3.new(0, cf.Position.Y, dist), Vector3.new(0, cf.Position.Y, 0))
		currentHudBitModel = bitModel
	end
end
setEquippedBitPreview(GameConfig.DRILL_BITS[1].id)

local bitLbl = Instance.new("TextLabel")
bitLbl.Name = "BitName"
bitLbl.Size = UDim2.fromOffset(0, 36)
bitLbl.AutomaticSize = Enum.AutomaticSize.X
bitLbl.BackgroundTransparency = 1
bitLbl.Text = "Rust Auger"
bitLbl.TextColor3 = UiKit.Colors.TextOnColor
bitLbl.FontFace = FontTheme.Heavy
bitLbl.TextSize = 15
bitLbl.LayoutOrder = 2
bitLbl.Parent = bitBtn
UiKit.addStroke(bitLbl, 2.2, FontTheme.StrokeColor, Enum.ApplyStrokeMode.Contextual)

local bitQtyChip, bitQtyLbl = UiKit.makePill({
	name = "BitQty",
	height = 24,
	text = "Inf",
	color = Color3.fromRGB(42, 44, 48),
	textColor = UiKit.Colors.TextMuted,
	strokeColor = UiKit.Colors.Stroke,
	strokeThickness = 2,
	textSize = 12,
	paddingX = 8,
	radius = 3,
	parent = bitBtn,
})
bitQtyChip.LayoutOrder = 3

-- Training Indicator Bar + Leave Button above BottomTray
local trainBar = Instance.new("Frame")
trainBar.Name = "TrainBar"
trainBar.Size = UDim2.fromOffset(0, 42)
trainBar.AutomaticSize = Enum.AutomaticSize.X
trainBar.Position = UDim2.new(0.5, 0, 1, -144)
trainBar.AnchorPoint = Vector2.new(0.5, 1)
trainBar.BackgroundTransparency = 1
trainBar.Visible = false
trainBar.ZIndex = 12
trainBar.Parent = screenGui

local trainBarLayout = Instance.new("UIListLayout")
trainBarLayout.FillDirection = Enum.FillDirection.Horizontal
trainBarLayout.VerticalAlignment = Enum.VerticalAlignment.Center
trainBarLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
trainBarLayout.SortOrder = Enum.SortOrder.LayoutOrder
trainBarLayout.Padding = UDim.new(0, 8)
trainBarLayout.Parent = trainBar

local trainPill = Instance.new("Frame")
trainPill.Name = "TrainPill"
trainPill.Size = UDim2.fromOffset(252, 42)
trainPill.BackgroundTransparency = 1
trainPill.BorderSizePixel = 0
trainPill.LayoutOrder = 1
trainPill.Parent = trainBar
local trainPillLbl = UiKit.makeLabel({
	size = UDim2.new(1, -8, 0, 22),
	position = UDim2.fromOffset(4, 2),
	text = "QUARRY TRAINING  +2 Power/s",
	color = Color3.fromRGB(255, 214, 52),
	textSize = 15,
	textStroke = true,
	textStrokeThickness = 2.6,
	truncate = true,
	parent = trainPill,
})
local trainHintLbl = UiKit.makeLabel({
	size = UDim2.new(1, -8, 0, 16),
	position = UDim2.fromOffset(4, 24),
	text = "Click glowing cracks for bonus!",
	color = Color3.fromRGB(255, 250, 232),
	fontFace = FontTheme.ExtraBold,
	textSize = 12,
	textStroke = true,
	textStrokeThickness = 2.0,
	truncate = true,
	parent = trainPill,
})

local leaveTrainBtn = UiKit.makeButton({
	name = "LeaveTrainBtn",
	size = UDim2.fromOffset(88, 42),
	text = "Leave",
	gradient = UiKit.Gradients.Danger,
	textSize = 15,
	radius = 3,
	strokeThickness = 2.8,
	studs = { cols = 4, rows = 2 },
	parent = trainBar,
})
leaveTrainBtn.LayoutOrder = 2
leaveTrainBtn.Activated:Connect(function()
	TrainingAnimator.requestUnlock(false)
end)

-- Persistent high-ZIndex "Stop Auto-Drill" button shown during Auto-Drill plunges & reveals
local stopAutoBtn = UiKit.makeButton({
	name = "StopAutoDrillBtn",
	size = UDim2.fromOffset(192, 44),
	position = UDim2.new(0.5, 0, 1, -18),
	anchorPoint = Vector2.new(0.5, 1),
	text = "■ Stop Auto-Drill",
	gradient = UiKit.Gradients.Danger,
	textSize = 16,
	radius = 4,
	strokeThickness = 3,
	studs = { cols = 7, rows = 2 },
	parent = screenGui,
})
stopAutoBtn.Visible = false
stopAutoBtn.ZIndex = 60
for _, desc in ipairs(stopAutoBtn:GetDescendants()) do
	if desc:IsA("GuiObject") then
		desc.ZIndex += 60
	end
end
local stopAutoScale = Instance.new("UIScale")
stopAutoScale.Parent = stopAutoBtn

-- Drill Area Floating "Touch / Click Screen to Dig" Indicator
local digPrompt = Instance.new("Frame")
digPrompt.Name = "DrillAreaDigPrompt"
digPrompt.Size = UDim2.fromOffset(360, 52)
digPrompt.Position = UDim2.new(0.5, 0, 1, -152)
digPrompt.AnchorPoint = Vector2.new(0.5, 1)
digPrompt.BackgroundTransparency = 1
digPrompt.BorderSizePixel = 0
digPrompt.Visible = false
digPrompt.ZIndex = 14
digPrompt.Parent = screenGui

local digPromptScale = Instance.new("UIScale")
digPromptScale.Scale = 1
digPromptScale.Parent = digPrompt
local digPromptBaseScale = 1

local digPromptMain = UiKit.makeLabel({
	name = "DigPromptTitle",
	size = UDim2.new(1, 0, 0, 30),
	position = UDim2.fromOffset(0, 0),
	text = if UserInputService.TouchEnabled then "TAP SCREEN TO DIG!" else "CLICK SCREEN TO DIG!",
	color = Color3.fromRGB(255, 232, 76),
	fontFace = FontTheme.Heavy,
	textSize = 24,
	textStroke = true,
	textStrokeThickness = 3.0,
	parent = digPrompt,
})
digPromptMain.ZIndex = 15

local digPromptSub = UiKit.makeLabel({
	name = "DigPromptHint",
	size = UDim2.new(1, 0, 0, 20),
	position = UDim2.fromOffset(0, 30),
	text = if UserInputService.TouchEnabled then "Touch anywhere to drop your drill" else "Click anywhere to drop your drill",
	color = Color3.new(1, 1, 1),
	fontFace = FontTheme.ExtraBold,
	textSize = 13,
	textStroke = true,
	textStrokeThickness = 2.0,
	parent = digPrompt,
})
digPromptSub.ZIndex = 15

-- Mobile / Touch Run Toggle Button (shown on Touch devices; PC/Laptop uses Shift)
local mobileRunBtn = UiKit.makeButton({
	name = "MobileRunBtn",
	size = UDim2.fromOffset(82, 44),
	position = UDim2.new(1, -14, 1, -210),
	anchorPoint = Vector2.new(1, 1),
	text = "RUN",
	gradient = UiKit.Gradients.Dark,
	textSize = 15,
	radius = 6,
	strokeThickness = 2.8,
	parent = screenGui,
})
mobileRunBtn.Visible = UserInputService.TouchEnabled
mobileRunBtn.ZIndex = 12
local mobileRunScale = Instance.new("UIScale")
mobileRunScale.Parent = mobileRunBtn

-- Responsive HUD Scaling & Safe-Area Positioning (Phones, Tablets, Laptops & Desktops)
local quickNavScale = Instance.new("UIScale")
quickNavScale.Parent = quickNav
local toastHolderScale = Instance.new("UIScale")
toastHolderScale.Parent = toastHolder
local sideRailScale = Instance.new("UIScale")
sideRailScale.Parent = sideRail
local statStackScale = Instance.new("UIScale")
statStackScale.Parent = statStack
local buffStackScale = Instance.new("UIScale")
buffStackScale.Parent = buffStack
local bottomTrayScale = Instance.new("UIScale")
bottomTrayScale.Parent = bottomTray
local trainBarScale = Instance.new("UIScale")
trainBarScale.Parent = trainBar

UiKit.bindResponsive(screenGui, function(vp: Vector2)
	local isPortrait = vp.Y > vp.X
	local minDim = math.min(vp.X, vp.Y)
	local topInset = UiKit.getSafeTopInset()
	local hudScale = UiKit.getHudScale(vp)
	local hotbarScale = UiKit.getHotbarScale(vp)
	local isPhoneTouch = UserInputService.TouchEnabled and minDim <= 540
	local edgePad = if minDim <= 460 then 8 else 14
	local bottomPad = if minDim <= 460 then 6 else 10

	-- 1. Top-Center QuickNav: drops cleanly below Roblox TopBar on narrow screens
	local topNavY = if vp.X < 760 then (topInset + 6) else 10
	local qMaxFrac = if isPortrait then 0.94 elseif vp.X < 880 then 0.56 else 0.58
	local qScale = math.clamp(math.min(hudScale, (vp.X * qMaxFrac) / 490), 0.50, 1.08)
	quickNavScale.Scale = qScale
	quickNav.Position = UDim2.new(0.5, 0, 0, topNavY)

	-- 2. General toasts stay below QuickNav
	local eScale = math.clamp(math.min(hudScale, (vp.X * 0.92) / 480), 0.54, 1.05)
	toastHolderScale.Scale = eScale
	local navBottomY = topNavY + math.floor(56 * qScale)
	toastHolder.Position = UDim2.new(0.5, 0, 0, navBottomY + 8)

	-- 3. Left SideRail (2x3 icon grid): bigger & punchier on laptops/tablets, stays clear on phones
	local sScale = math.clamp(math.min(hudScale * 1.12, (vp.Y * 0.54) / 276, (vp.X * 0.36) / 180), 0.50, 1.18)
	sideRailScale.Scale = sScale
	local sideYFrac = if isPhoneTouch or minDim <= 460 then 0.43 else 0.48
	sideRail.Position = UDim2.new(0, edgePad, sideYFrac, 0)

	-- 3b. Right-edge Admin Tile (Developers/Admins only)
	adminRailScale.Scale = sScale
	adminRail.Position = UDim2.new(1, -edgePad, sideYFrac, 0)

	-- 4. Currency StatStack: bigger cash/power stack; top-right on phones, bottom-left on tablets/laptops
	local stScale = math.clamp(math.min(hudScale * 1.10, (vp.X * 0.44) / 260), 0.54, 1.18)
	statStackScale.Scale = stScale
	if isPhoneTouch then
		statStack.AnchorPoint = Vector2.new(1, 0)
		statStack.Position = UDim2.new(1, -edgePad, 0, topInset + 6)
		statLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		statLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	else
		statStack.AnchorPoint = Vector2.new(0, 1)
		statStack.Position = UDim2.new(0, edgePad, 1, -bottomPad)
		statLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		statLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	end

	-- 5. BottomTray & TrainBar stacked dynamically right above the bigger scaled Hotbar
	local hotbarH = math.floor(88 * hotbarScale)
	local tScale = math.clamp(math.min(hudScale * 1.05, (vp.X * (if isPortrait then 0.94 else 0.60)) / 360), 0.54, 1.10)
	bottomTrayScale.Scale = tScale
	local trayBottomY = bottomPad + hotbarH + 8
	bottomTray.Position = UDim2.new(0.5, 0, 1, -trayBottomY)

	local trScale = math.clamp(math.min(hudScale, (vp.X * (if isPortrait then 0.95 else 0.72)) / 360), 0.50, 1.05)
	trainBarScale.Scale = trScale
	local trainBottomY = trayBottomY + math.floor(46 * tScale) + 8
	trainBar.Position = UDim2.new(0.5, 0, 1, -trainBottomY)

	-- Keep the right corner clear of the centered hotbar and touch controls (enlarged Season & Buffs!)
	local seasonalScale = math.clamp(hudScale * 1.38, 0.88, 1.48)
	local hotbarWidth = 432 * hotbarScale
	local rightGutter = (vp.X - hotbarWidth) / 2
	local overHud = rightGutter < 36 * seasonalScale + edgePad + 8
	local seasonInset = if overHud then trainBottomY + math.floor(42 * trScale) + 10 else bottomPad + 5
	if UserInputService.TouchEnabled then
		seasonInset = math.max(seasonInset, 146)
	end
	seasonalHud.setLayout(edgePad + 4, seasonInset, seasonalScale)

	-- Active HUD Buffs (Set Bonus, etc.) sit in the bottom-right alongside the Season badge
	local buffScale = math.clamp(hudScale * 1.14, 0.72, 1.22)
	buffStackScale.Scale = buffScale
	local seasonBtnPx = math.ceil(36 * seasonalScale)
	local fitsBesideSeason = (not overHud) and (rightGutter >= seasonBtnPx + edgePad + 18 + math.ceil(260 * buffScale))
	if fitsBesideSeason then
		buffStack.Position = UDim2.new(1, -(edgePad + 4 + seasonBtnPx + 12), 1, -(seasonInset + math.floor(8 * seasonalScale)))
	else
		buffStack.Position = UDim2.new(1, -(edgePad + 4), 1, -(seasonInset + seasonBtnPx + 8))
	end

	-- Stop Auto-Drill button: bottom-center on normal screens, top-right on ultra-short landscape phones
	stopAutoScale.Scale = math.clamp(hudScale, 0.72, 1.05)
	if vp.Y < 500 then
		stopAutoBtn.AnchorPoint = Vector2.new(1, 0)
		stopAutoBtn.Position = UDim2.new(1, -edgePad, 0, topInset + 6)
	else
		stopAutoBtn.AnchorPoint = Vector2.new(0.5, 1)
		stopAutoBtn.Position = UDim2.new(0.5, 0, 1, -(bottomPad + 10))
	end

	-- Drill Area Dig Prompt: stacked cleanly right above BottomTray
	digPromptBaseScale = math.clamp(math.min(hudScale, (vp.X * 0.92) / 360), 0.62, 1.08)
	digPromptScale.Scale = digPromptBaseScale
	digPrompt.Position = UDim2.new(0.5, 0, 1, -(trayBottomY + math.floor(46 * tScale) + 14))

	-- Mobile Run button: right side above Season / Buffs, completely clear of Jump & Hotbar
	local runScale = math.clamp(hudScale, 0.76, 1.08)
	mobileRunScale.Scale = runScale
	local runBottomY = if fitsBesideSeason
		then (seasonInset + seasonBtnPx + 14)
		else (seasonInset + seasonBtnPx + math.ceil(36 * buffScale) + 14)
	mobileRunBtn.Position = UDim2.new(1, -(edgePad + 4), 1, -runBottomY)
end)

local clientState: { [string]: any } = {
	profile = nil,
	plotIndex = 1,
	cashPerSec = 0,
	isTraining = false,
	shop = { stock = {}, secondsLeft = 240 },
	uniqueIndexCount = 0,
	vaultCash = 0,
	vaultCap = GameConfig.VAULT.minCapacityCash,
	perfectStreak = 0,
	museumSetBonus = nil,
	isAdmin = false,
	canStartSeason = false,
}

local isDrilling = false
DrillVFXController.start(function()
	return isDrilling
end)
local lastDrillFinishedAt = 0
local isInDrillArea = false
local isMovementLocked = false
local shiftHeld = false
local mobileRunOn = false
local WALK_SPEED = 16
local RUN_SPEED = 28
local BASE_FOV = 70
local RUN_FOV = 78

local function applySprintState()
	if isMovementLocked or isDrilling or clientState.isTraining == true then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = if (shiftHeld or mobileRunOn) then RUN_SPEED else WALK_SPEED
	end
end

local function refreshMobileRunBtnVisual()
	mobileRunBtn.Text = if mobileRunOn then "RUN ON" else "RUN"
	UiKit.applyPreset(mobileRunBtn, if mobileRunOn then UiKit.Gradients.Green else UiKit.Gradients.Dark)
	local lip = mobileRunBtn:FindFirstChild("BottomLip")
	if lip and lip:IsA("Frame") then
		lip.BackgroundColor3 = if mobileRunOn then UiKit.Gradients.Green.lip else UiKit.Gradients.Dark.lip
	end
	local stroke = mobileRunBtn:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if mobileRunOn then Color3.new(1, 1, 1) else UiKit.Colors.Stroke
		stroke.Thickness = if mobileRunOn then 3.2 else 2.8
	end
end

mobileRunBtn.Activated:Connect(function()
	mobileRunOn = not mobileRunOn
	playUiSfx("rbxassetid://9126029394", 0.34, if mobileRunOn then 1.18 else 0.92)
	refreshMobileRunBtnVisual()
	applySprintState()
end)

player.CharacterAdded:Connect(function(char: Model)
	local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
	if hum then
		task.defer(applySprintState)
	end
end)

local modalCtrl: any = nil
local hotbarCtrl: any = nil
local isModalOpen = false
local isOfflineModalOpen = false

local autoBtn: TextButton = nil :: any
local indexBadgeLbl: TextLabel? = nil
local museumBadgeLbl: TextLabel? = nil
local rebirthBadgeLbl: TextLabel? = nil

local function syncHudVisibility()
	local showHud = not isModalOpen and not isOfflineModalOpen and not isDrilling
	local isDevOrAdmin = (clientState.isAdmin == true) or (clientState.canStartSeason == true)
	quickNav.Visible = showHud
	sideRail.Visible = showHud
	adminRail.Visible = showHud and isDevOrAdmin
	statStack.Visible = showHud
	buffStack.Visible = showHud
	bottomTray.Visible = showHud
	mobileRunBtn.Visible = UserInputService.TouchEnabled and showHud
	if hotbarCtrl then
		hotbarCtrl.setVisible(showHud)
	end
	seasonalHud.setVisible(showHud)
	trainBar.Visible = showHud and (clientState.isTraining == true)
	local isAutoOn = clientState.profile ~= nil
		and clientState.profile.passes.AutoDrill == true
		and clientState.profile.autoDrill == true
	stopAutoBtn.Visible = isAutoOn and isDrilling and not isModalOpen and not isOfflineModalOpen
	digPrompt.Visible = showHud and isInDrillArea and (clientState.profile ~= nil) and not isAutoOn
end

local function isAnyWindowOpen(): boolean
	return isModalOpen or isOfflineModalOpen or isDrilling
end

TrainingMinigame.init(screenGui, {
	onHit = function(hitIndex: number, worldPos: Vector3)
		TrainAction:FireServer({ action = "MinigameHit", hitIndex = hitIndex })
		local hitColor = if hitIndex >= GameConfig.TRAINING_MINIGAME.chainLength
			then Color3.fromRGB(80, 235, 255)
			else Color3.fromRGB(255, 205, 72)
		TrainingAnimator.triggerHitImpact(player, 0.72 + hitIndex * 0.12, hitColor, worldPos, nil, nil)
	end,
	isPaused = isAnyWindowOpen,
})

TrainingAnimator.start({
	onLocalTrainingChanged = function(active: boolean, boulder: BasePart?)
		if active and boulder then
			clientState.isTraining = true
			TrainingMinigame.start(boulder)
		else
			clientState.isTraining = false
			TrainingMinigame.stop()
		end
		syncHudVisibility()
	end,
})

local OWNER_ONLY_BILLBOARDS: { [string]: boolean } = {}

local function syncPlotOwnershipUi()
	local world = Workspace:FindFirstChild("DropADrillWorld")
	local plots = world and world:FindFirstChild("Plots")
	if not plots then
		return
	end

	local hasProfile = clientState.profile ~= nil
	local myPlotIndex = clientState.plotIndex

	for _, plotModel in ipairs(plots:GetChildren()) do
		local plotIdx = plotModel:GetAttribute("PlotIndex")
		if type(plotIdx) == "number" then
			local isOwner = hasProfile and (plotIdx == myPlotIndex)

			for _, desc in ipairs(plotModel:GetDescendants()) do
				if desc:IsA("BillboardGui") and OWNER_ONLY_BILLBOARDS[desc.Name] then
					desc.Enabled = isOwner
				elseif desc:IsA("ProximityPrompt") then
					desc.Enabled = isOwner
				end
			end

			-- Update owner's Vault cash readout locally on the VaultSignKiosk (never shown on other players' plots)
			local cashVault = plotModel:FindFirstChild("CashVault")
			local kiosk = cashVault and cashVault:FindFirstChild("VaultSignKiosk")
			local signFace = kiosk and kiosk:FindFirstChild("SignFace")
			local vaultGui = signFace and signFace:FindFirstChild("VaultSignGui")
			local bg = vaultGui and vaultGui:FindFirstChild("Bg")
			local amountLbl = bg and bg:FindFirstChild("AmountLabel") :: TextLabel?
			local rateLbl = bg and bg:FindFirstChild("RateLabel") :: TextLabel?
			if amountLbl then
				if isOwner and clientState.profile then
					local vaultCash = clientState.profile.vaultCash or 0
					local cps = clientState.cashPerSec or 0
					local vaultCap = clientState.vaultCap or DrillMath.computeVaultCapacity(cps)
					if vaultCap > 0 and vaultCash >= vaultCap then
						amountLbl.Text = "$" .. DrillMath.formatNumber(vaultCash) .. " / $" .. DrillMath.formatNumber(vaultCap)
						amountLbl.TextColor3 = Color3.fromRGB(255, 215, 80)
						if rateLbl then
							rateLbl.Text = "VAULT FULL! STEP TO COLLECT"
							rateLbl.TextColor3 = Color3.fromRGB(255, 190, 65)
						end
					else
						amountLbl.Text = "$" .. DrillMath.formatNumber(vaultCash)
						amountLbl.TextColor3 = Color3.fromRGB(95, 255, 145)
						if rateLbl then
							if cps > 0 then
								rateLbl.Text = string.format("+$%s/s • Max $%s", DrillMath.formatNumber(cps), DrillMath.formatNumber(vaultCap))
								rateLbl.TextColor3 = Color3.fromRGB(255, 220, 105)
							else
								rateLbl.Text = "STEP ON PAD TO COLLECT"
								rateLbl.TextColor3 = Color3.fromRGB(185, 235, 205)
							end
						end
					end
				else
					amountLbl.Text = "CASH VAULT"
					amountLbl.TextColor3 = Color3.fromRGB(130, 235, 175)
					if rateLbl then
						rateLbl.Text = "PRIVATE VAULT"
						rateLbl.TextColor3 = Color3.fromRGB(165, 210, 185)
					end
				end
			end
		end
	end
end

local function stripSignBox(inst: Instance)
	if inst:IsA("BillboardGui") then
		for _, child in ipairs(inst:GetDescendants()) do
			if child:IsA("TextLabel") then
				child.BackgroundTransparency = 1
				child.BorderSizePixel = 0
				local corner = child:FindFirstChildOfClass("UICorner")
				if corner then
					corner:Destroy()
				end
				child.FontFace = FontTheme.Heavy
				local st = child:FindFirstChildOfClass("UIStroke")
				if st then
					st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
					st.LineJoinMode = Enum.LineJoinMode.Round
					st.Color = FontTheme.StrokeColor
					st.Thickness = math.max(2.6, st.Thickness)
				else
					UiKit.addStroke(child, 2.8, FontTheme.StrokeColor, Enum.ApplyStrokeMode.Contextual)
				end
			end
		end
	elseif inst:IsA("BasePart") and inst.Name == "OwnerSign" then
		inst.Transparency = 1
		inst.CanCollide = false
		inst.CastShadow = false
		local signGui = inst:FindFirstChild("SignGui")
		local ownerText = signGui and signGui:FindFirstChild("OwnerText")
		if ownerText and ownerText:IsA("TextLabel") then
			ownerText.BackgroundTransparency = 1
			ownerText.FontFace = FontTheme.Heavy
			local st = ownerText:FindFirstChildOfClass("UIStroke")
			if st then
				st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
				st.LineJoinMode = Enum.LineJoinMode.Round
				st.Color = FontTheme.StrokeColor
				st.Thickness = 4
			else
				UiKit.addStroke(ownerText, 4, FontTheme.StrokeColor, Enum.ApplyStrokeMode.Contextual)
			end
		end
	end
end

-- Watch for plots streaming/rebuilding so non-owner labels stay hidden & all world signs stay boxless
task.spawn(function()
	local world = Workspace:WaitForChild("DropADrillWorld", 15)
	if not world then
		return
	end
	for _, desc in ipairs(world:GetDescendants()) do
		if desc:IsA("BillboardGui") or (desc:IsA("BasePart") and desc.Name == "OwnerSign") then
			stripSignBox(desc)
		end
	end
	world.DescendantAdded:Connect(function(desc: Instance)
		if desc:IsA("BillboardGui") or (desc:IsA("BasePart") and desc.Name == "OwnerSign") then
			task.defer(stripSignBox, desc)
		end
	end)

	local plots = world:WaitForChild("Plots", 15)
	if plots then
		syncPlotOwnershipUi()
		plots.DescendantAdded:Connect(function(desc: Instance)
			if desc:IsA("BillboardGui") or desc:IsA("ProximityPrompt") or desc.Name == "VaultSignGui" then
				syncPlotOwnershipUi()
			end
		end)
	end
end)

local lastShownCash: number? = nil
local lastShownPower: number? = nil

local function spawnStatGainPopup(anchorObj: GuiObject, text: string, color: Color3, durationSec: number?)
	if not screenGui.Enabled or not statStack.Visible then
		return
	end
	if anchorObj.AbsoluteSize.X <= 0 or anchorObj.AbsoluteSize.Y <= 0 then
		return
	end
	local insetTL = GuiService:GetGuiInset()
	local startX = anchorObj.AbsolutePosition.X + anchorObj.AbsoluteSize.X * 0.5 + insetTL.X + math.random(-14, 14)
	local startY = anchorObj.AbsolutePosition.Y + insetTL.Y - 4

	local pop = Instance.new("TextLabel")
	pop.Name = "StatGainPopup"
	pop.Size = UDim2.fromOffset(220, 32)
	pop.Position = UDim2.fromOffset(startX, startY)
	pop.AnchorPoint = Vector2.new(0.5, 1)
	pop.BackgroundTransparency = 1
	pop.Text = text
	pop.TextColor3 = color
	pop.FontFace = FontTheme.Heavy
	pop.TextSize = 22
	pop.ZIndex = 48
	pop.Parent = screenGui

	local st = UiKit.addStroke(pop, 2.8, FontTheme.StrokeColor, Enum.ApplyStrokeMode.Contextual)
	local sc = Instance.new("UIScale")
	sc.Scale = 0.72
	sc.Parent = pop

	local dur = durationSec or 1.25
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	TweenService:Create(pop, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(startX, startY - 42),
	}):Play()

	task.delay(dur * 0.45, function()
		if not pop.Parent then
			return
		end
		local fadeDur = dur * 0.55
		local fadeInfo = TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local tw = TweenService:Create(pop, fadeInfo, { TextTransparency = 1 })
		TweenService:Create(st, fadeInfo, { Transparency = 1 }):Play()
		tw:Play()
		tw.Completed:Connect(function()
			if pop.Parent then
				pop:Destroy()
			end
		end)
	end)
end

local function updateHud()
	local profile = clientState.profile
	if not profile then
		return
	end
	if lastShownCash ~= nil and profile.cash > lastShownCash then
		local deltaCash = profile.cash - lastShownCash
		if deltaCash >= 1 then
			spawnStatGainPopup(cashLbl, "+$" .. DrillMath.formatNumber(deltaCash), Color3.fromRGB(92, 255, 118), 1.4)
		end
	end
	lastShownCash = profile.cash

	if lastShownPower ~= nil and profile.power > lastShownPower then
		local deltaPower = profile.power - lastShownPower
		if deltaPower >= 1 then
			spawnStatGainPopup(powerLbl, "+" .. DrillMath.formatNumber(deltaPower) .. " PWR", Color3.fromRGB(255, 224, 68), 1.1)
		end
	end
	lastShownPower = profile.power

	cashLbl.Text = "$" .. DrillMath.formatNumber(profile.cash)
	powerLbl.Text = DrillMath.formatNumber(profile.power) .. " PWR"

	local cps = clientState.cashPerSec or 0
	cpsChip.Visible = cps > 0
	cpsLbl.Text = "+$" .. DrillMath.formatNumber(cps) .. "/s"

	rebirthChip.Visible = profile.rebirths > 0
	rebirthChipLbl.Text = "R" .. tostring(profile.rebirths)

	local bitDef = GameConfig.BitsById[profile.equippedBitId] or GameConfig.DRILL_BITS[1]
	bitLbl.Text = bitDef.name
	setEquippedBitPreview(bitDef.id)
	if bitDef.infinite then
		bitQtyLbl.Text = "Inf"
		bitQtyLbl.TextColor3 = UiKit.Colors.TextMuted
	else
		bitQtyLbl.Text = "x" .. tostring(profile.bits[bitDef.id] or 0)
		bitQtyLbl.TextColor3 = UiKit.Colors.Luck
	end

	if indexBadgeLbl then
		indexBadgeLbl.Text = string.format("%d/%d", clientState.uniqueIndexCount or 0, #GameConfig.FINDS)
	end

	if museumBadgeLbl then
		museumBadgeLbl.Text = tostring(#(profile.finds or {}))
	end

	if rebirthBadgeLbl and rebirthBadgeLbl.Parent then
		local cost = DrillMath.getRebirthCost(profile.rebirths)
		local ready = profile.cash >= cost and profile.bestDepth >= GameConfig.REBIRTH.minBestDepth
		local badgeFrame = rebirthBadgeLbl.Parent :: GuiObject
		badgeFrame.Visible = ready
	end

	if autoBtn then
		if profile.passes.AutoDrill then
			autoBtn.Text = if profile.autoDrill then "Stop Auto" else "Auto OFF"
			autoBtn.BackgroundColor3 = if profile.autoDrill then UiKit.Colors.Danger else Color3.fromRGB(110, 110, 118)
		else
			autoBtn.Text = "Auto [Lock]"
			autoBtn.BackgroundColor3 = UiKit.Colors.Purple
		end
	end
	local isAutoActive = profile.passes.AutoDrill == true and profile.autoDrill == true
	stopAutoBtn.Visible = isAutoActive and isDrilling and not isModalOpen and not isOfflineModalOpen

	trainBar.Visible = (not isAnyWindowOpen()) and (clientState.isTraining == true)
	adminRail.Visible = (not isAnyWindowOpen()) and ((clientState.isAdmin == true) or (clientState.canStartSeason == true))
	if clientState.isTraining then
		local activeTier = profile.equippedRigTier or profile.rigTier or 1
		local rigDef = GameConfig.RigsByTier[activeTier] or GameConfig.RIG_TIERS[1]
		local mult = DrillMath.getRebirthPowerMultiplier(profile.rebirths) * (if profile.passes.DoublePower then 2 else 1)
		trainPillLbl.Text = string.format("QUARRY TRAINING  +%s Power/s", DrillMath.formatNumber(rigDef.powerPerSec * mult))
	end
	if hotbarCtrl then
		hotbarCtrl.update(profile)
	end

	local sb = clientState.museumSetBonus
	if type(sb) == "table" and type(sb.activeSets) == "table" and #sb.activeSets > 0 then
		local cashPct = math.floor(((sb.cashMult or 1) - 1) * 100 + 0.5)
		local luckPct = math.floor((sb.luckBonus or 0) * 100 + 0.5)
		local txt = string.format("Set (%d): +%d%% Cash", #sb.activeSets, cashPct)
		if luckPct > 0 then
			txt = txt .. string.format(", +%d%% Luck", luckPct)
		end
		setBonusLbl.Text = txt
		setBonusChip.Visible = true
	else
		setBonusChip.Visible = false
	end

	syncPlotOwnershipUi()
end

local function triggerDrillFlow(autoMode: boolean)
	if isDrilling or not clientState.profile then
		return
	end
	if #(clientState.profile.finds or {}) >= GameConfig.MAX_INVENTORY_FINDS then
		if autoMode then
			if clientState.profile.autoDrill then
				clientState.profile.autoDrill = false
				if autoBtn then
					autoBtn.Text = "Auto OFF"
					autoBtn.BackgroundColor3 = Color3.fromRGB(110, 110, 118)
				end
				task.spawn(function()
					pcall(function()
						MetaAction:InvokeServer({ action = "ToggleAutoDrill", enabled = false })
					end)
				end)
				UiKit.popToast(toastHolder, string.format("Auto-Drill paused: Inventory full (%d)! Sell duplicates in Museum.", GameConfig.MAX_INVENTORY_FINDS), UiKit.Colors.Danger)
			end
		else
			UiKit.popToast(toastHolder, string.format("Inventory full (%d)! Sell duplicates in Museum.", GameConfig.MAX_INVENTORY_FINDS), UiKit.Colors.Danger)
		end
		return
	end
	if isModalOpen or isOfflineModalOpen then
		if autoMode then
			return
		end
		if modalCtrl and modalCtrl.isOpen() then
			modalCtrl.close()
		end
	end
	if not autoMode then
		TrainingAnimator.requestUnlock(false)
	end
	isDrilling = true
	cliffRig.setBusy(true)
	syncHudVisibility()

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	local savedJumpPower: number? = nil
	local savedJumpHeight: number? = nil
	if not autoMode and hum then
		isMovementLocked = true
		savedJumpPower = hum.JumpPower
		savedJumpHeight = hum.JumpHeight
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
	end

	local postDrillToast: string? = nil

	local function restoreMovement()
		isMovementLocked = false
		if hum and hum.Parent and savedJumpPower ~= nil then
			hum.JumpPower = savedJumpPower :: number
			hum.JumpHeight = savedJumpHeight :: number
		end
		CutawayDirector.restoreCamera()
		lastDrillFinishedAt = os.clock()
		isDrilling = false
		applySprintState()
		cliffRig.setBusy(false)
		syncHudVisibility()
		if postDrillToast then
			UiKit.popToast(toastHolder, postDrillToast, UiKit.Colors.Luck)
			postDrillToast = nil
		end
	end

	local bitId = clientState.profile.equippedBitId or "rust_auger"
	local timingScore: number?
	if autoMode then
		timingScore = 0.85
	else
		local gaugeOk, gaugeScore = pcall(CutawayDirector.runPowerGauge, screenGui, bitId, clientState.perfectStreak, cliffRig)
		if gaugeOk then
			timingScore = gaugeScore
		else
			warn("[DropADrillClient] Power gauge error:", gaugeScore)
			timingScore = nil
		end
	end

	if not timingScore then
		restoreMovement()
		return
	end

	local requested, res = pcall(function()
		return LaunchDrill:InvokeServer({
			bitId = bitId,
			timingScore = timingScore,
		})
	end)

	if not requested or type(res) ~= "table" or not res.ok then
		UiKit.popToast(toastHolder, if type(res) == "table" and res.message then res.message else "Drill launch failed.", UiKit.Colors.Danger)
		restoreMovement()
		return
	end

	postDrillToast = if type(res.autoEquipToast) == "string" and res.autoEquipToast ~= "" then res.autoEquipToast else nil
	if type(res.bonusFinds) == "number" and res.bonusFinds > 0 then
		local note = string.format("Seasonal yield  •  +%d bonus %s", res.bonusFinds, if res.bonusFinds == 1 then "find" else "finds")
		postDrillToast = if postDrillToast then postDrillToast .. "  •  " .. note else note
	end

	local discoveryToken = res.discoveryAnnouncementToken
	local function onRevealShown()
		if type(discoveryToken) == "number" then
			TrainAction:FireServer({ action = "AnnounceDiscovery", token = discoveryToken })
		end
	end

	local function runPlungeSafely(isAuto: boolean)
		local finished = false
		local plungeOk, plungeErr = pcall(CutawayDirector.playPlunge, screenGui, clientState.plotIndex, res, function(choice, uid)
			if choice == "PlaceBest" then
				MuseumAction:InvokeServer({ action = "PlaceBest" })
			elseif choice == "SellFind" then
				MuseumAction:InvokeServer({ action = "SellFind", findUid = uid })
			elseif choice == "Hold" then
				MuseumAction:InvokeServer({ action = "AddToHotbar", findUid = uid, autoHold = true })
			end
			finished = true
			restoreMovement()
		end, isAuto, cliffRig.takeBit, seasonalHud.isBloodMoonActive, onRevealShown)
		if not plungeOk then
			warn("[DropADrillClient] Plunge error:", plungeErr)
		end
		if not finished then
			restoreMovement()
		end
	end

	if autoMode then
		task.spawn(runPlungeSafely, true)
	else
		runPlungeSafely(false)
	end
end

modalCtrl = Modals.createController(screenGui, {
	buyBit = function(bitId, qty)
		local res = ShopAction:InvokeServer({ action = "BuyBit", bitId = bitId, qty = qty })
		if res and res.ok then
			playUiSfx("rbxassetid://106489186601342", 0.42, 1.05)
		elseif res and not res.ok and res.message then
			UiKit.popToast(toastHolder, res.message, UiKit.Colors.Danger)
		end
	end,
	selectBit = function(bitId)
		playUiSfx("rbxassetid://9126029394", 0.36, 1.15)
		TrainAction:FireServer({ action = "SelectBit", bitId = bitId })
	end,
	buyRig = function()
		TrainAction:FireServer({ action = "BuyRig" })
	end,
	equipRig = function(tier: number)
		playUiSfx("rbxassetid://9126029394", 0.36, 1.15)
		TrainAction:FireServer({ action = "EquipRig", tier = tier })
	end,
	museum = function(payload)
		local res = MuseumAction:InvokeServer(payload)
		if res and not res.ok and res.message then
			UiKit.popToast(toastHolder, res.message, UiKit.Colors.Danger)
		end
	end,
	fuse = function(findUids: { string })
		return MuseumAction:InvokeServer({ action = "FuseFinds", findUids = findUids })
	end,
	meta = function(payload)
		local res = MetaAction:InvokeServer(payload)
		if res and not res.ok and res.message then
			UiKit.popToast(toastHolder, res.message, UiKit.Colors.Danger)
		end
	end,
	teleportPlot = function()
		TrainAction:FireServer({ action = "TeleportPlot" })
	end,
	onModalVisibilityChanged = function(openState: boolean)
		isModalOpen = openState
		syncHudVisibility()
	end,
})

hotbarCtrl = HotbarController.create(screenGui, {
	onToggleSlot = function(slotIndex: number)
		local res = MuseumAction:InvokeServer({ action = "ToggleHold", slotIndex = slotIndex })
		if res and not res.ok and res.message then
			UiKit.popToast(toastHolder, res.message, UiKit.Colors.Danger)
		end
	end,
	onStowSlot = function(slotIndex: number)
		local res = MuseumAction:InvokeServer({ action = "RemoveFromHotbar", slotIndex = slotIndex })
		if res and not res.ok and res.message then
			UiKit.popToast(toastHolder, res.message, UiKit.Colors.Danger)
		end
	end,
})

local HOTBAR_KEY_MAP: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
}

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or isAnyWindowOpen() or not clientState.profile then
		return
	end
	local slotIdx = HOTBAR_KEY_MAP[input.KeyCode]
	if not slotIdx then
		return
	end
	local hotbar = clientState.profile.hotbar or {}
	local uid = hotbar[tostring(slotIdx)]
	if type(uid) == "string" and uid ~= "" then
		MuseumAction:InvokeServer({ action = "ToggleHold", slotIndex = slotIdx })
	end
end)

bitBtn.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("BitShop", clientState)
	end
end)

-- Populate Top-Center Stud QuickNav: [ Buy ] [ Base ] [ Upgrades ]
local buyNavBtn = UiKit.makeButton({
	name = "BuyNavBtn",
	size = UDim2.fromOffset(146, 40),
	text = "Buy",
	gradient = UiKit.Gradients.Green,
	textSize = 20,
	radius = 3,
	strokeThickness = 3,
	studs = { cols = 7, rows = 2 },
	parent = quickNav,
})
buyNavBtn.LayoutOrder = 1
buyNavBtn.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("BitShop", clientState)
	end
end)

local baseNavBtn = UiKit.makeButton({
	name = "BaseNavBtn",
	size = UDim2.fromOffset(178, 54),
	text = "Base",
	gradient = UiKit.Gradients.Orange,
	textSize = 28,
	radius = 3,
	strokeThickness = 3.2,
	studs = { cols = 8, rows = 3 },
	parent = quickNav,
})
baseNavBtn.LayoutOrder = 2
baseNavBtn.Activated:Connect(function()
	TrainingAnimator.requestUnlock(false)
	TrainAction:FireServer({ action = "TeleportPlot" })
end)

local upgradesNavBtn = UiKit.makeButton({
	name = "UpgradesNavBtn",
	size = UDim2.fromOffset(146, 40),
	text = "Upgrades",
	gradient = UiKit.Gradients.Cyan,
	textSize = 20,
	radius = 3,
	strokeThickness = 3,
	studs = { cols = 7, rows = 2 },
	parent = quickNav,
})
upgradesNavBtn.LayoutOrder = 3
upgradesNavBtn.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Quarry", clientState)
	end
end)

-- Populate Left 2x3 Square Stud Icon Grid (matching reference layout & color scheme)
-- Row 1, Col 1: Rebirth (Cyan)
local rebirthTile, rebBadge = UiKit.makeIconTile({
	name = "RebirthTile",
	label = "Rebirth",
	gradient = UiKit.Gradients.Cyan,
	badgeText = "!",
	iconBuilder = UiKit.Icons.buildRebirth,
	parent = sideRail,
})
rebirthBadgeLbl = rebBadge
rebirthTile.LayoutOrder = 1
if rebirthBadgeLbl and rebirthBadgeLbl.Parent then
	local badgeFrame = rebirthBadgeLbl.Parent :: GuiObject
	badgeFrame.BackgroundColor3 = UiKit.Colors.Cash
	badgeFrame.Size = UDim2.fromOffset(22, 22)
	badgeFrame.Visible = false
	rebirthBadgeLbl.TextColor3 = UiKit.Colors.TextOnColor
end
rebirthTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Rebirth", clientState)
	end
end)

-- Row 1, Col 2: Museum (Red-Orange)
local museumTile, musBadge = UiKit.makeIconTile({
	name = "MuseumTile",
	label = "Museum",
	gradient = UiKit.Gradients.Red,
	badgeText = "0",
	iconBuilder = UiKit.Icons.buildMuseum,
	parent = sideRail,
})
museumBadgeLbl = musBadge
museumTile.LayoutOrder = 2
museumTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Museum", clientState)
	end
end)

-- Row 2, Col 1: Index (Lime Green)
local indexTile, idxBadge = UiKit.makeIconTile({
	name = "IndexTile",
	label = "Index",
	gradient = UiKit.Gradients.Green,
	badgeText = "0/" .. #GameConfig.FINDS,
	iconBuilder = UiKit.Icons.buildIndex,
	parent = sideRail,
})
indexBadgeLbl = idxBadge
indexTile.LayoutOrder = 3
if indexBadgeLbl and indexBadgeLbl.Parent then
	local badgeFrame = indexBadgeLbl.Parent :: GuiObject
	badgeFrame.BackgroundColor3 = Color3.fromRGB(48, 52, 58)
end
indexTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Index", clientState)
	end
end)

-- Row 2, Col 2: Invite (Purple)
local inviteTile = UiKit.makeIconTile({
	name = "InviteTile",
	label = "Invite",
	gradient = UiKit.Gradients.Purple,
	iconBuilder = UiKit.Icons.buildInvite,
	parent = sideRail,
})
inviteTile.LayoutOrder = 4
inviteTile.Activated:Connect(function()
	local ok, canInvite = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if ok and canInvite then
		pcall(function()
			SocialService:PromptGameInvite(player)
		end)
	else
		UiKit.popToast(toastHolder, "Invite friends to drill deeper together!", UiKit.Colors.Purple)
	end
end)

-- Row 3, Col 1: Shop (Magenta — contains Shop, VIP, and Codes tabs at the top)
local shopTile = UiKit.makeIconTile({
	name = "ShopTile",
	label = "Shop",
	gradient = UiKit.Gradients.Magenta,
	iconBuilder = UiKit.Icons.buildShop,
	parent = sideRail,
})
shopTile.LayoutOrder = 5
shopTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Store", clientState)
	end
end)

-- Row 3, Col 2: Fuse (Purple — opens Fusion Chamber & teleports right beside it)
local fuseTile = UiKit.makeIconTile({
	name = "FuseTile",
	label = "Fuse",
	gradient = UiKit.Gradients.Purple,
	iconBuilder = UiKit.Icons.buildFusion,
	parent = sideRail,
})
fuseTile.LayoutOrder = 6
fuseTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Fusion", clientState)
		TrainingAnimator.requestUnlock(false)
		TrainAction:FireServer({ action = "TeleportFusion" })
	end
end)

adminTile.Activated:Connect(function()
	if clientState.profile and (clientState.isAdmin == true or clientState.canStartSeason == true) then
		modalCtrl.open("Admin", clientState)
	end
end)

-- Auto-Drill toggle in BottomTray
autoBtn = UiKit.makeButton({
	name = "AutoDrillBtn",
	size = UDim2.fromOffset(112, 46),
	text = "Auto [Lock]",
	color = UiKit.Colors.Purple,
	textSize = 14,
	radius = 3,
	strokeThickness = 2.8,
	parent = bottomTray,
})
autoBtn.LayoutOrder = 2
local isStoppingAuto = false
local function stopAutoDrillNow()
	if isStoppingAuto or not clientState.profile then
		return
	end
	isStoppingAuto = true
	playUiSfx("rbxassetid://9126029394", 0.36, 0.92)
	clientState.profile.autoDrill = false
	stopAutoBtn.Visible = false
	if autoBtn then
		autoBtn.Text = "Auto OFF"
		autoBtn.BackgroundColor3 = Color3.fromRGB(110, 110, 118)
	end
	task.spawn(function()
		pcall(function()
			MetaAction:InvokeServer({ action = "ToggleAutoDrill", enabled = false })
		end)
		isStoppingAuto = false
	end)
end

stopAutoBtn.Activated:Connect(stopAutoDrillNow)

autoBtn.Activated:Connect(function()
	if not clientState.profile then
		return
	end
	if not clientState.profile.passes.AutoDrill then
		modalCtrl.open("Store", clientState)
		return
	end
	if clientState.profile.autoDrill then
		stopAutoDrillNow()
	else
		MetaAction:InvokeServer({ action = "ToggleAutoDrill", enabled = true })
	end
end)

-- World ProximityPrompt routing
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, triggeredBy: Player)
	if triggeredBy ~= player or not clientState.profile or isAnyWindowOpen() then
		return
	end
	local parent = prompt.Parent
	if not parent then
		return
	end

	if prompt.Name == "ReceiveGiftPrompt" then
		local targetChar = parent.Parent
		local targetPlayer = if targetChar then Players:GetPlayerFromCharacter(targetChar) else nil
		if targetPlayer and targetPlayer ~= player then
			local res = MetaAction:InvokeServer({ action = "OfferGift", targetUserId = targetPlayer.UserId })
			if res and not res.ok and res.message then
				UiKit.popToast(toastHolder, res.message, UiKit.Colors.Danger)
			end
		end
		return
	end

	local cur: Instance? = parent
	local plotIdx: number? = nil
	while cur and cur ~= workspace do
		local attr = cur:GetAttribute("PlotIndex")
		if type(attr) == "number" then
			plotIdx = attr
			break
		end
		cur = cur.Parent
	end

	if plotIdx ~= nil and plotIdx ~= clientState.plotIndex then
		UiKit.popToast(toastHolder, "That belongs to Plot #" .. plotIdx .. "! Visit your own Plot #" .. clientState.plotIndex .. ".", UiKit.Colors.Danger)
		return
	end

	if prompt.ActionText == "Launch Drill" then
		triggerDrillFlow(false)
	elseif prompt.ActionText == "Open Bit Shop" then
		modalCtrl.open("BitShop", clientState)
	elseif prompt.ActionText == "Open Fusion" then
		modalCtrl.open("Fusion", clientState)
	elseif prompt.ActionText == "Index & Rebirth" then
		modalCtrl.open("Rebirth", clientState)
	elseif parent.Name == "Plinth" and parent.Parent then
		local slotIdx = parent.Parent:GetAttribute("SlotIndex")
		if type(slotIdx) == "number" then
			local grandStart = GameConfig.GRAND_SLOT_START or 9
			local stdMax = GameConfig.STANDARD_MAX_SLOTS or 8
			local isUnlocked = if slotIdx >= grandStart
				then ((slotIdx - stdMax) <= (clientState.profile.unlockedGrandSlots or (GameConfig.DEFAULT_UNLOCKED_GRAND_SLOTS or 1)))
				else (slotIdx <= clientState.profile.unlockedSlots)
			if not isUnlocked then
				MuseumAction:InvokeServer({ action = "UnlockSlot", slotIndex = slotIdx })
			else
				local heldUid = clientState.profile.heldUid
				if type(heldUid) == "string" and heldUid ~= "" then
					MuseumAction:InvokeServer({ action = "PlaceFind", findUid = heldUid, slotIndex = slotIdx })
				else
					modalCtrl.open("Museum", clientState, slotIdx)
				end
			end
		end
	end
end)

-- StateSync receiver
local devBroadcastToken = 0
local activeDevBroadcastBanner: Frame? = nil

local function escapeRichText(str: string): string
	local s = string.gsub(str, "&", "&amp;")
	s = string.gsub(s, "<", "&lt;")
	s = string.gsub(s, ">", "&gt;")
	return s
end

local function showDevBroadcast(sender: string?, message: string)
	devBroadcastToken += 1
	local myToken = devBroadcastToken

	local hasSender = (type(sender) == "string" and sender ~= "")
	local fullLine = if hasSender then string.format("[Dev]%s: %s", sender :: string, message) else message

	-- 1. Also post to in-game TextChatService system channel so players see it in chat history
	task.spawn(function()
		pcall(function()
			local channels = TextChatService:FindFirstChild("TextChannels")
			local general = channels and channels:FindFirstChild("RBXGeneral")
			if general and general:IsA("TextChannel") then
				general:DisplaySystemMessage(string.format(
					'<font color="#FFFFFF"><b>%s</b></font>',
					escapeRichText(fullLine)
				))
			end
		end)
	end)

	-- 2. Frameless, clean all-white top-center Developer Broadcast text (zero background box)
	if activeDevBroadcastBanner and activeDevBroadcastBanner.Parent then
		activeDevBroadcastBanner:Destroy()
		activeDevBroadcastBanner = nil
	end

	local vp = UiKit.getViewportSize()
	local topInset = if isModalOpen then 16 else (if math.min(vp.X, vp.Y) <= 460 then 54 else 70)
	local targetScale = UiKit.fitScale(720, 48, 0.94, 0.14, 0.56, 1.05, vp)

	local banner = Instance.new("Frame")
	banner.Name = "DevBroadcastBanner"
	banner.Size = UDim2.fromOffset(720, 48)
	banner.Position = UDim2.new(0.5, 0, 0, topInset)
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.BackgroundTransparency = 1
	banner.BorderSizePixel = 0
	banner.ZIndex = 65
	banner.Parent = screenGui
	activeDevBroadcastBanner = banner

	local msgLbl = UiKit.makeLabel({
		name = "BroadcastText",
		size = UDim2.fromScale(1, 1),
		text = fullLine,
		color = Color3.new(1, 1, 1),
		fontFace = FontTheme.Heavy,
		textSize = 22,
		alignX = Enum.TextXAlignment.Center,
		wrap = true,
		textStroke = true,
		textStrokeThickness = 3.2,
		parent = banner,
	})
	msgLbl.ZIndex = 66

	local bannerScale = Instance.new("UIScale")
	bannerScale.Scale = targetScale * 0.80
	bannerScale.Parent = banner
	TweenService:Create(bannerScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = targetScale,
	}):Play()

	playUiSfx("rbxassetid://85343009717356", 0.42, 1.08)

	task.delay(6.5, function()
		if devBroadcastToken ~= myToken or not banner.Parent then
			return
		end
		local fade = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local tw = TweenService:Create(msgLbl, fade, { TextTransparency = 1 })
		for _, d in ipairs(banner:GetDescendants()) do
			if d:IsA("UIStroke") then
				TweenService:Create(d, fade, { Transparency = 1 }):Play()
			end
		end
		tw:Play()
		tw.Completed:Connect(function()
			if banner.Parent then
				banner:Destroy()
			end
			if activeDevBroadcastBanner == banner then
				activeDevBroadcastBanner = nil
			end
		end)
	end)
end

local offlineShown = false
StateSync.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then
		return
	end

	local hasStructuralChange = (payload.profile ~= nil)
		or (payload.shop ~= nil)
		or (payload.cashPerSec ~= nil)
		or (payload.uniqueIndexCount ~= nil)

	if payload.profile then
		clientState.profile = payload.profile
	end
	if payload.plotIndex then
		clientState.plotIndex = payload.plotIndex
	end
	if payload.cashPerSec ~= nil then
		clientState.cashPerSec = payload.cashPerSec
	end
	if payload.isTraining ~= nil then
		clientState.isTraining = payload.isTraining
	end
	if payload.shop then
		clientState.shop = payload.shop
	end
	if payload.shopSecondsLeft ~= nil and clientState.shop then
		clientState.shop.secondsLeft = payload.shopSecondsLeft
	end
	if payload.uniqueIndexCount ~= nil then
		clientState.uniqueIndexCount = payload.uniqueIndexCount
	end
	if payload.power ~= nil and clientState.profile then
		clientState.profile.power = payload.power
	end
	if payload.vaultCash ~= nil and clientState.profile then
		clientState.profile.vaultCash = payload.vaultCash
	end
	if payload.vaultCap ~= nil then
		clientState.vaultCap = payload.vaultCap
	end
	if payload.perfectStreak ~= nil then
		clientState.perfectStreak = payload.perfectStreak
	end
	if payload.museumSetBonus ~= nil then
		clientState.museumSetBonus = payload.museumSetBonus
	end
	if payload.isAdmin ~= nil then
		clientState.isAdmin = payload.isAdmin == true
	end
	if payload.canStartSeason ~= nil then
		clientState.canStartSeason = payload.canStartSeason == true
	end
	if type(payload.incomingGift) == "table" then
		local g = payload.incomingGift
		local existingPopup = screenGui:FindFirstChild("GiftOfferPopup")
		if existingPopup then
			existingPopup:Destroy()
		end
		local popup = UiKit.makeFrame({
			name = "GiftOfferPopup",
			size = UDim2.fromOffset(390, 126),
			position = UDim2.new(0.5, 0, 1, -135),
			anchorPoint = Vector2.new(0.5, 1),
			color = UiKit.Colors.PanelBg,
			radius = 4,
			strokeColor = UiKit.Colors.Gold,
			strokeThickness = 3,
			parent = screenGui,
		})
		popup.ZIndex = 30
		local popupScale = Instance.new("UIScale")
		popupScale.Parent = popup
		UiKit.bindResponsive(popup, function(vp: Vector2)
			popupScale.Scale = UiKit.fitScale(390, 126, 0.90, 0.34, 0.58, 1.05, vp)
			local hbH = math.floor(74 * UiKit.getHotbarScale(vp))
			local trH = math.floor(44 * UiKit.getHudScale(vp))
			popup.Position = UDim2.new(0.5, 0, 1, -(hbH + trH + 26))
		end)
		local sizeTxt = if g.sizeId and g.sizeId ~= "Normal" then (tostring(g.sizeName) .. " ") else ""
		local mutTxt = if g.mutationId and g.mutationId ~= "Normal" then (tostring(g.mutationName) .. " ") else ""
		UiKit.makeLabel({
			size = UDim2.new(1, -20, 0, 26),
			position = UDim2.fromOffset(10, 8),
			text = tostring(g.fromName) .. " wants to gift you:",
			color = UiKit.Colors.Gold,
			fontFace = FontTheme.Heavy,
			textSize = 15,
			textStroke = true,
			textStrokeThickness = 2,
			parent = popup,
		})
		UiKit.makeLabel({
			size = UDim2.new(1, -20, 0, 26),
			position = UDim2.fromOffset(10, 36),
			text = string.format("%s%s%s  (+$%s/s)", sizeTxt, mutTxt, tostring(g.findName), DrillMath.formatNumber(g.cashPerSec or 0)),
			color = UiKit.Colors.TextOnColor,
			fontFace = FontTheme.Heavy,
			textSize = 16,
			textStroke = true,
			textStrokeThickness = 2,
			parent = popup,
		})
		local accBtn = UiKit.makeButton({
			size = UDim2.fromOffset(150, 40),
			position = UDim2.new(0.5, -8, 1, -12),
			anchorPoint = Vector2.new(1, 1),
			text = "ACCEPT GIFT",
			gradient = UiKit.Gradients.Green,
			textSize = 14,
			radius = 3,
			strokeThickness = 2.5,
			parent = popup,
		})
		local decBtn = UiKit.makeButton({
			size = UDim2.fromOffset(130, 40),
			position = UDim2.new(0.5, 8, 1, -12),
			anchorPoint = Vector2.new(0, 1),
			text = "DECLINE",
			gradient = UiKit.Gradients.Danger,
			textSize = 14,
			radius = 3,
			strokeThickness = 2.5,
			parent = popup,
		})
		accBtn.Activated:Connect(function()
			popup:Destroy()
			MetaAction:InvokeServer({ action = "RespondGift", offerId = g.offerId, accept = true })
		end)
		decBtn.Activated:Connect(function()
			popup:Destroy()
			MetaAction:InvokeServer({ action = "RespondGift", offerId = g.offerId, accept = false })
		end)
		task.delay(20, function()
			if popup.Parent then
				popup:Destroy()
			end
		end)
	end
	if payload.sfx == "VaultCash" then
		playUiSfx("rbxassetid://87832714381193", 0.48, 1.0)
	end
	if payload.shopRestocked == true then
		local feat = if type(payload.featuredBitName) == "string" and payload.featuredBitName ~= ""
			then payload.featuredBitName
			else nil
		ShopRestockAlert.show(feat, function()
			if modalCtrl then
				playUiSfx("rbxassetid://9126029394", 0.36, 1.15)
				modalCtrl.open("BitShop", clientState)
			end
		end)
	end
	if type(payload.devBroadcast) == "table" and type(payload.devBroadcast.text) == "string" then
		local sender: string? = if type(payload.devBroadcast.sender) == "string" and payload.devBroadcast.sender ~= ""
			then payload.devBroadcast.sender
			else nil
		showDevBroadcast(sender, payload.devBroadcast.text)
	end
	if type(payload.announcement) == "string" then
		local c = if type(payload.announcementColor) == "table"
			then Color3.fromRGB(payload.announcementColor[1], payload.announcementColor[2], payload.announcementColor[3])
			else UiKit.Colors.Gold
		UiKit.popToast(toastHolder, payload.announcement, c)
		playUiSfx("rbxassetid://85343009717356", 0.38, 1.15)
	end
	if payload.toast then
		UiKit.popToast(toastHolder, payload.toast)
	end
	if type(payload.trainingHit) == "table" then
		TrainingMinigame.onServerHitResult(payload.trainingHit)
	end

	if not offlineShown and payload.offlineEarned and payload.offlineEarned > 0 then
		offlineShown = true
		isOfflineModalOpen = true
		syncHudVisibility()
		Modals.showOfflineWelcome(screenGui, payload.offlineEarned, payload.offlineSeconds or 0, function()
			isOfflineModalOpen = false
			syncHudVisibility()
			TrainAction:FireServer({ action = "TeleportPlot" })
		end)
	end

	updateHud()
	if modalCtrl then
		if hasStructuralChange then
			modalCtrl.refresh(clientState)
		else
			modalCtrl.updateTimer(clientState)
		end
	end
end)

-- Auto-Drill & Gift Prompt visibility loop
task.spawn(function()
	while true do
		task.wait(0.25)
		local canGift = clientState.profile ~= nil and type(clientState.profile.heldUid) == "string" and clientState.profile.heldUid ~= ""
		for _, other in ipairs(Players:GetPlayers()) do
			local hrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			local gp = hrp and hrp:FindFirstChild("ReceiveGiftPrompt") :: ProximityPrompt?
			if gp then
				gp.Enabled = (other ~= player) and canGift
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(1.0)
		local p = clientState.profile
		if p and p.passes.AutoDrill and p.autoDrill and not isDrilling then
			triggerDrillFlow(true)
		end
	end
end)

-- Track Drill Area presence (shows "TAP / CLICK SCREEN TO DIG!" — no jumping needed to dig again!)
RunService.Heartbeat:Connect(function()
	local world = Workspace:FindFirstChild("DropADrillWorld")
	local site = world and world:FindFirstChild("SharedDrillSite")
	local whiteFront = site and site:FindFirstChild("WhiteBorderFront") :: BasePart?
	local column = site and site:FindFirstChild("EarthColumn")
	local surfacePart = (column and (column:FindFirstChild("GrassCap") or column:FindFirstChild("Stratum_Topsoil"))) :: BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	local onLaunchZone = false
	if whiteFront and surfacePart and hrp then
		local pos = hrp.Position
		local minZ = whiteFront.Position.Z + whiteFront.Size.Z * 0.5
		local maxZ = surfacePart.Position.Z + surfacePart.Size.Z * 0.5
		local topY = math.max(surfacePart.Position.Y + surfacePart.Size.Y * 0.5, whiteFront.Position.Y)
		if pos.Z > minZ and pos.Z <= maxZ and math.abs(pos.X - surfacePart.Position.X) <= surfacePart.Size.X * 0.5 and math.abs(pos.Y - topY) <= 18 then
			onLaunchZone = true
		end
	end

	isInDrillArea = onLaunchZone
	local isAutoOn = clientState.profile ~= nil
		and clientState.profile.passes.AutoDrill == true
		and clientState.profile.autoDrill == true
	local shouldShowDig = onLaunchZone and not isAnyWindowOpen() and clientState.profile ~= nil and not isAutoOn
	if digPrompt.Visible ~= shouldShowDig then
		digPrompt.Visible = shouldShowDig
	end
end)

-- PC/Laptop Shift-to-Run + Click/Tap Screen to Dig in Drill Area
local digTouchStartPos: Vector3? = nil
local digTouchObj: InputObject? = nil
local digMouseStartPos: Vector3? = nil

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	-- PC / Laptop Sprint (hold LeftShift or RightShift)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		if not gameProcessed then
			shiftHeld = true
			applySprintState()
		end
		return
	end

	if gameProcessed or not isInDrillArea or isAnyWindowOpen() or clientState.profile == nil then
		return
	end
	if (os.clock() - lastDrillFinishedAt) <= 0.45 then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		digMouseStartPos = input.Position
	elseif input.UserInputType == Enum.UserInputType.Touch then
		digTouchStartPos = input.Position
		digTouchObj = input
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject, _gameProcessed: boolean)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		shiftHeld = false
		applySprintState()
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 and digMouseStartPos then
		local moved = (input.Position - digMouseStartPos).Magnitude
		digMouseStartPos = nil
		if moved <= 14 and isInDrillArea and not isAnyWindowOpen() and clientState.profile ~= nil and (os.clock() - lastDrillFinishedAt) > 0.45 then
			task.spawn(triggerDrillFlow, false)
		end
		return
	end

	if input.UserInputType == Enum.UserInputType.Touch and input == digTouchObj and digTouchStartPos then
		local moved = (input.Position - digTouchStartPos).Magnitude
		digTouchStartPos = nil
		digTouchObj = nil
		if moved <= 24 and isInDrillArea and not isAnyWindowOpen() and clientState.profile ~= nil and (os.clock() - lastDrillFinishedAt) > 0.45 then
			task.spawn(triggerDrillFlow, false)
		end
	end
end)

UserInputService.WindowFocusReleased:Connect(function()
	if shiftHeld then
		shiftHeld = false
		applySprintState()
	end
	digTouchStartPos = nil
	digTouchObj = nil
	digMouseStartPos = nil
end)

-- Gently spin & hover the 3 showcase drill bits at the BitShopStall and high-tier Quarry boulder crowns when nearby
local showcaseElapsed = 0
local cachedBitShop: Model? = nil
local nextBitShopSearchAt = 0
local cachedPlotsFolder: Folder? = nil
local nextPlotsSearchAt = 0
local cachedMonument: Model? = nil
local nextMonumentSearchAt = 0
local cachedFusionChamber: Model? = nil
local nextFusionSearchAt = 0
local fusionSurgeStartAt = 0
local fusionSurgeEndAt = 0
local fusionSpinAccum = 0

local function handleFusionBurstVfx(payload: any)
	if type(payload) ~= "table" or (payload.kind ~= "FusionBurst" and payload.kind ~= "FusionCharge") then
		return
	end
	local world = Workspace:FindFirstChild("DropADrillWorld")
	local chamber = cachedFusionChamber or (world and world:FindFirstChild("FusionChamber", true)) or Workspace:FindFirstChild("FusionChamber", true)
	if not (chamber and chamber:IsA("Model")) then
		return
	end
	local pad = chamber:FindFirstChild("FusionEmitterPad") :: BasePart?
	if not pad then
		return
	end
	local burstLight = pad:FindFirstChild("FusionBurstLight") :: PointLight?
	local ambientMotes = pad:FindFirstChild("AmbientFusionMotes") :: ParticleEmitter?

	if payload.kind == "FusionCharge" then
		local dur = tonumber(payload.duration) or 2.8
		fusionSurgeStartAt = os.clock()
		fusionSurgeEndAt = fusionSurgeStartAt + dur
		local mutDef = GameConfig.MUTATIONS[payload.targetMutationId]
		local targetCol = if mutDef then mutDef.color else Color3.fromRGB(95, 248, 255)
		if ambientMotes then
			ambientMotes.Rate = 55
			ambientMotes.Color = ColorSequence.new(targetCol, Color3.new(1, 1, 1))
		end
		if burstLight then
			burstLight.Color = targetCol
			TweenService:Create(burstLight, TweenInfo.new(math.max(0.4, dur - 0.3), Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Brightness = 9.0,
			}):Play()
		end
		return
	end

	fusionSurgeEndAt = 0
	if ambientMotes then
		ambientMotes.Rate = 10
		ambientMotes.Color = ColorSequence.new(Color3.fromRGB(0, 232, 255), Color3.fromRGB(224, 58, 255))
	end
	local burstCol: Color3
	if payload.succeeded then
		local mutDef = GameConfig.MUTATIONS[payload.targetMutationId]
		burstCol = if mutDef then mutDef.color else Color3.fromRGB(95, 248, 255)
	else
		burstCol = Color3.fromRGB(235, 58, 58)
	end
	local burstEmitter = pad:FindFirstChild("FusionBurstEmitter") :: ParticleEmitter?
	if burstEmitter then
		burstEmitter.Color = ColorSequence.new(burstCol, Color3.new(1, 1, 1))
		burstEmitter:Emit(if payload.succeeded then 85 else 42)
	end
	if burstLight then
		burstLight.Color = burstCol
		burstLight.Brightness = if payload.succeeded then 12.0 else 6.5
		TweenService:Create(burstLight, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Brightness = 2.0,
		}):Play()
	end
	local shock = Instance.new("Part")
	shock.Name = "FusionShockwave"
	shock.Shape = Enum.PartType.Ball
	shock.Material = Enum.Material.Neon
	shock.Color = burstCol
	shock.Transparency = 0.25
	shock.Anchored = true
	shock.CanCollide = false
	shock.CanQuery = false
	shock.CastShadow = false
	shock.Size = Vector3.new(2, 2, 2)
	shock.CFrame = CFrame.new(pad.Position + Vector3.new(0, 5.5, 0))
	shock.Parent = chamber
	local targetDiam = if payload.succeeded then 24 else 16
	local shockTween = TweenService:Create(shock, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(targetDiam, targetDiam, targetDiam),
		Transparency = 1,
	})
	shockTween.Completed:Connect(function()
		if shock.Parent then
			shock:Destroy()
		end
	end)
	shockTween:Play()
end

if DrillVFXEvent then
	DrillVFXEvent.OnClientEvent:Connect(handleFusionBurstVfx)
else
	task.spawn(function()
		local ev = Remotes:WaitForChild("DrillVFXEvent", 15)
		if ev and ev:IsA("RemoteEvent") then
			ev.OnClientEvent:Connect(handleFusionBurstVfx)
		end
	end)
end
RunService.RenderStepped:Connect(function(dt: number)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local now = os.clock()
	showcaseElapsed += dt

	-- Spin equipped 3D drill bit model inside BottomTray HUD
	if currentHudBitModel and currentHudBitModel.Parent and bottomTray.Visible then
		currentHudBitModel:PivotTo(CFrame.Angles(0, showcaseElapsed * 1.4, 0) * currentHudBitTilt)
	end

	-- Gentle pulse on Drill Area "TAP / CLICK SCREEN TO DIG!" prompt
	if digPrompt.Visible then
		digPromptScale.Scale = digPromptBaseScale * (1 + math.sin(showcaseElapsed * 5.2) * 0.05)
	end

	-- Smooth sprint FOV feedback (only when free-roaming, never during plunges/cutscenes)
	if not isDrilling and not isMovementLocked then
		local cam = Workspace.CurrentCamera
		local hum = char:FindFirstChildOfClass("Humanoid")
		if cam and cam.CameraType == Enum.CameraType.Custom and hum then
			local isActivelyRunning = (shiftHeld or mobileRunOn) and hum.MoveDirection.Magnitude > 0.08 and not clientState.isTraining
			local targetFov = if isActivelyRunning then RUN_FOV else BASE_FOV
			if math.abs(cam.FieldOfView - targetFov) > 0.05 then
				cam.FieldOfView = cam.FieldOfView + (targetFov - cam.FieldOfView) * math.min(1, dt * 10)
			end
		end
	end

	if cachedBitShop == nil or cachedBitShop.Parent == nil then
		if now >= nextBitShopSearchAt then
			nextBitShopSearchAt = now + 1.0
			local world = Workspace:FindFirstChild("DropADrillWorld")
			local found = (world and world:FindFirstChild("BitShopStall", true)) or Workspace:FindFirstChild("BitShopStall", true)
			if found and found:IsA("Model") then
				cachedBitShop = found
			else
				local counter = (world and world:FindFirstChild("ShopCounter", true)) or Workspace:FindFirstChild("ShopCounter", true)
				local parentModel = counter and counter:FindFirstAncestorOfClass("Model")
				if parentModel then
					cachedBitShop = parentModel
				end
			end
		end
	end
	local stall = cachedBitShop
	if stall and stall.Parent then
		local refPart = (stall:FindFirstChild("ShopCounter") or stall:FindFirstChild("ShopDeck")) :: BasePart?
		if not refPart or (hrp.Position - refPart.Position).Magnitude <= 120 then
			for _, child in ipairs(stall:GetChildren()) do
				if child:IsA("Model") and child:GetAttribute("ShowcaseSpin") == true then
					local bx = (child:GetAttribute("BaseX") :: number?) or 0
					local by = (child:GetAttribute("BaseY") :: number?) or 0
					local bz = (child:GetAttribute("BaseZ") :: number?) or 0
					local phase = (child:GetAttribute("Phase") :: number?) or 0
					local hover = math.sin(showcaseElapsed * 2.2 + phase) * 0.25
					local angle = showcaseElapsed * 1.1 + phase
					local baseCF = CFrame.new(bx, by + hover, bz)
					child:PivotTo(baseCF * CFrame.Angles(0, angle, 0))
					ModelFactory.updateDrillBitAnimation(child, baseCF, angle, showcaseElapsed)
				end
			end
		end
	end

	if cachedPlotsFolder == nil or cachedPlotsFolder.Parent == nil then
		if now >= nextPlotsSearchAt then
			nextPlotsSearchAt = now + 1.0
			local world = Workspace:FindFirstChild("DropADrillWorld")
			local plots = world and world:FindFirstChild("Plots")
			if plots and plots:IsA("Folder") then
				cachedPlotsFolder = plots
			end
		end
	end
	local plotsFolder = cachedPlotsFolder
	if plotsFolder and plotsFolder.Parent then
		for _, plotModel in ipairs(plotsFolder:GetChildren()) do
			local quarryPad = plotModel:FindFirstChild("QuarryPad")
			local holder = quarryPad and quarryPad:FindFirstChild("BoulderHolder")
			local boulder = holder and holder:FindFirstChild("TestBoulder") :: BasePart?
			if boulder and (hrp.Position - boulder.Position).Magnitude <= 130 then
				local accents = holder and holder:FindFirstChild("QuarryRigAccents")
				if accents then
					for _, m in ipairs(accents:GetChildren()) do
						if m:IsA("Model") and m:GetAttribute("RigFloatSpin") == true then
							local bx = (m:GetAttribute("BaseX") :: number?) or 0
							local by = (m:GetAttribute("BaseY") :: number?) or 0
							local bz = (m:GetAttribute("BaseZ") :: number?) or 0
							local spinSpeed = (m:GetAttribute("SpinSpeed") :: number?) or 0.8
							local bobAmp = (m:GetAttribute("BobAmp") :: number?) or 0.18
							local bobSpeed = (m:GetAttribute("BobSpeed") :: number?) or 2.0
							local tiltX = (m:GetAttribute("TiltX") :: number?) or 0
							local tiltZ = (m:GetAttribute("TiltZ") :: number?) or 0
							local phase = (m:GetAttribute("Phase") :: number?) or 0
							local hover = math.sin(showcaseElapsed * bobSpeed + phase) * bobAmp
							local angle = showcaseElapsed * spinSpeed + phase
							m:PivotTo(
								CFrame.new(bx, by + hover, bz)
									* CFrame.Angles(tiltX, 0, tiltZ)
									* CFrame.Angles(0, angle, 0)
							)
						end
					end
				end
			end
		end
	end

	if cachedMonument == nil or cachedMonument.Parent == nil then
		if now >= nextMonumentSearchAt then
			nextMonumentSearchAt = now + 1.0
			local world = Workspace:FindFirstChild("DropADrillWorld")
			local mon = (world and world:FindFirstChild("RebirthMonument", true)) or Workspace:FindFirstChild("RebirthMonument", true)
			if mon and mon:IsA("Model") then
				cachedMonument = mon
			end
		end
	end
	local monument = cachedMonument
	if monument and monument.Parent then
		local monBase = monument:FindFirstChild("MonumentBase") :: BasePart?
		if not monBase or (hrp.Position - monBase.Position).Magnitude <= 140 then
			for _, m in ipairs(monument:GetChildren()) do
				if m:IsA("Model") and m:GetAttribute("MonumentFloatSpin") == true then
					local bx = (m:GetAttribute("BaseX") :: number?) or 0
					local by = (m:GetAttribute("BaseY") :: number?) or 0
					local bz = (m:GetAttribute("BaseZ") :: number?) or 0
					local baseYaw = (m:GetAttribute("BaseYaw") :: number?) or 0
					local spinSpeed = (m:GetAttribute("SpinSpeed") :: number?) or 0.8
					local bobAmp = (m:GetAttribute("BobAmp") :: number?) or 0
					local bobSpeed = (m:GetAttribute("BobSpeed") :: number?) or 2.0
					local tiltX = (m:GetAttribute("TiltX") :: number?) or 0
					local tiltZ = (m:GetAttribute("TiltZ") :: number?) or 0
					local phase = (m:GetAttribute("Phase") :: number?) or 0
					local hover = if bobAmp > 0 then math.sin(showcaseElapsed * bobSpeed + phase) * bobAmp else 0
					local angle = showcaseElapsed * spinSpeed + phase
					m:PivotTo(
						CFrame.new(bx, by + hover, bz)
							* CFrame.Angles(0, baseYaw, 0)
							* CFrame.Angles(tiltX, 0, tiltZ)
							* CFrame.Angles(0, angle, 0)
					)
				end
			end
		end
	end

	if cachedFusionChamber == nil or cachedFusionChamber.Parent == nil then
		if now >= nextFusionSearchAt then
			nextFusionSearchAt = now + 1.0
			local world = Workspace:FindFirstChild("DropADrillWorld")
			local fc = (world and world:FindFirstChild("FusionChamber", true)) or Workspace:FindFirstChild("FusionChamber", true)
			if fc and fc:IsA("Model") then
				cachedFusionChamber = fc
			end
		end
	end
	local fusionMult = 1
	if now < fusionSurgeEndAt then
		local surgeAlpha = math.clamp((now - fusionSurgeStartAt) / math.max(0.1, fusionSurgeEndAt - fusionSurgeStartAt), 0, 1)
		fusionMult = 1 + surgeAlpha * surgeAlpha * 5.0
	end
	fusionSpinAccum += dt * fusionMult

	local chamber = cachedFusionChamber
	if chamber and chamber.Parent then
		local chBase = chamber:FindFirstChild("ChamberBase") :: BasePart?
		if not chBase or (hrp.Position - chBase.Position).Magnitude <= 140 then
			for _, m in ipairs(chamber:GetChildren()) do
				if m:IsA("Model") and m:GetAttribute("FusionFloatSpin") == true then
					local bx = (m:GetAttribute("BaseX") :: number?) or 0
					local by = (m:GetAttribute("BaseY") :: number?) or 0
					local bz = (m:GetAttribute("BaseZ") :: number?) or 0
					local baseYaw = (m:GetAttribute("BaseYaw") :: number?) or 0
					local spinSpeed = (m:GetAttribute("SpinSpeed") :: number?) or 0.8
					local bobAmp = (m:GetAttribute("BobAmp") :: number?) or 0
					local bobSpeed = (m:GetAttribute("BobSpeed") :: number?) or 2.0
					local tiltX = (m:GetAttribute("TiltX") :: number?) or 0
					local tiltZ = (m:GetAttribute("TiltZ") :: number?) or 0
					local phase = (m:GetAttribute("Phase") :: number?) or 0
					local hover = if bobAmp > 0 then math.sin(showcaseElapsed * bobSpeed + phase) * bobAmp else 0
					local angle = fusionSpinAccum * spinSpeed + phase
					m:PivotTo(
						CFrame.new(bx, by + hover, bz)
							* CFrame.Angles(0, baseYaw, 0)
							* CFrame.Angles(tiltX, 0, tiltZ)
							* CFrame.Angles(0, angle, 0)
					)
				end
			end
		end
	end
end)
