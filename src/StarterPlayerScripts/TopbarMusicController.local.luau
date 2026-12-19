--!strict
-- Top-left Topbar Music Icon + Draggable Volume Slider Popover for Drop a Drill!
-- Sits right next to Roblox's native Topbar Chat/Mic pill using GuiService.TopbarInset
-- and stays synced with SoundService attributes and AudioHelper.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local FontTheme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FontTheme"))

local STUD_TEXTURE_ID = "rbxassetid://6372755229"
local SFX_CLICK = "rbxassetid://9126029394"

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Wait until loading screen finishes & player enters gameplay
task.wait(0.6)
while SoundService:GetAttribute("GameEntered") ~= true and playerGui:FindFirstChild("DropADrillLoadingScreen") ~= nil do
	task.wait(0.08)
end

local AudioHelper: any = nil
task.spawn(function()
	local scripts = player:WaitForChild("PlayerScripts", 10)
	local modules = scripts and scripts:WaitForChild("ClientModules", 10)
	local mod = modules and modules:WaitForChild("AudioHelper", 10)
	if mod and mod:IsA("ModuleScript") then
		AudioHelper = require(mod) :: any
	end
end)

local function addCorner(inst: GuiObject, scale: number, offset: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, offset)
	c.Parent = inst
	return c
end

local function addStroke(
	inst: GuiObject,
	thickness: number,
	color: Color3,
	transparency: number?,
	mode: Enum.ApplyStrokeMode?
): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color
	s.Transparency = transparency or 0
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function playClickSfx(pitch: number?)
	if SoundService:GetAttribute("MusicMuted") == true then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = SFX_CLICK
	s.Volume = 0.34
	s.PlaybackSpeed = pitch or 1.12
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		if s.Parent then
			s:Destroy()
		end
	end)
	task.delay(3, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

-- ScreenGui Setup
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TopbarMusicGui"
screenGui.IgnoreGuiInset = true
screenGui.ScreenInsets = Enum.ScreenInsets.None
screenGui.DisplayOrder = 120
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- ============================================================================
-- 1. TOP-LEFT TOPBAR MUSIC ICON BUTTON (44x44 circle beside Chat/Mic pill)
-- ============================================================================
local iconBtn = Instance.new("TextButton")
iconBtn.Name = "TopbarMusicButton"
iconBtn.Size = UDim2.fromOffset(44, 44)
iconBtn.Position = UDim2.fromOffset(216, 12)
iconBtn.BackgroundColor3 = Color3.fromRGB(18, 20, 24)
iconBtn.BackgroundTransparency = 0.14
iconBtn.BorderSizePixel = 0
iconBtn.Text = ""
iconBtn.AutoButtonColor = false
iconBtn.ZIndex = 10
iconBtn.Parent = screenGui
addCorner(iconBtn, 1, 0)
addStroke(iconBtn, 1.5, Color3.new(1, 1, 1), 0.84)

local iconScale = Instance.new("UIScale")
iconScale.Scale = 0.01
iconScale.Parent = iconBtn

local noteLabel = Instance.new("TextLabel")
noteLabel.Name = "NoteGlyph"
noteLabel.Size = UDim2.fromScale(1, 1)
noteLabel.Position = UDim2.fromOffset(0, -1)
noteLabel.BackgroundTransparency = 1
noteLabel.FontFace = FontTheme.Heavy
noteLabel.Text = "♪"
noteLabel.TextSize = 24
noteLabel.TextColor3 = Color3.new(1, 1, 1)
noteLabel.ZIndex = 11
noteLabel.Parent = iconBtn

local muteSlash = Instance.new("Frame")
muteSlash.Name = "MuteSlash"
muteSlash.Size = UDim2.fromOffset(24, 3)
muteSlash.Position = UDim2.fromScale(0.5, 0.5)
muteSlash.AnchorPoint = Vector2.new(0.5, 0.5)
muteSlash.Rotation = -45
muteSlash.BackgroundColor3 = Color3.fromRGB(235, 92, 92)
muteSlash.BorderSizePixel = 0
muteSlash.Visible = false
muteSlash.ZIndex = 12
muteSlash.Parent = iconBtn
addCorner(muteSlash, 1, 0)

local openDot = Instance.new("Frame")
openDot.Name = "OpenDot"
openDot.Size = UDim2.fromOffset(9, 9)
openDot.Position = UDim2.new(1, -4, 1, -4)
openDot.AnchorPoint = Vector2.new(1, 1)
openDot.BackgroundColor3 = Color3.fromRGB(255, 233, 59)
openDot.BorderSizePixel = 0
openDot.Visible = false
openDot.ZIndex = 13
openDot.Parent = iconBtn
addCorner(openDot, 1, 0)
addStroke(openDot, 1.5, Color3.new(0, 0, 0))

-- ============================================================================
-- 2. COMPACT DRAGGABLE VOLUME SLIDER POPOVER
-- ============================================================================
local popoverHolder = Instance.new("Frame")
popoverHolder.Name = "VolumePopoverHolder"
popoverHolder.Size = UDim2.fromOffset(248, 82)
popoverHolder.Position = UDim2.fromOffset(216, 62)
popoverHolder.BackgroundTransparency = 1
popoverHolder.ClipsDescendants = false
popoverHolder.Visible = false
popoverHolder.ZIndex = 20
popoverHolder.Parent = screenGui

local popoverScale = Instance.new("UIScale")
popoverScale.Scale = 0.85
popoverScale.Parent = popoverHolder

local cardLip = Instance.new("Frame")
cardLip.Name = "CardLip"
cardLip.Size = UDim2.fromOffset(248, 76)
cardLip.Position = UDim2.fromOffset(0, 5)
cardLip.BackgroundColor3 = Color3.fromRGB(8, 14, 30)
cardLip.BorderSizePixel = 0
cardLip.ZIndex = 20
cardLip.Parent = popoverHolder
addCorner(cardLip, 0, 12)
addStroke(cardLip, 3, Color3.new(0, 0, 0))

local card = Instance.new("Frame")
card.Name = "VolumeCard"
card.Size = UDim2.fromOffset(248, 76)
card.Position = UDim2.fromOffset(0, 0)
card.BackgroundColor3 = Color3.fromRGB(20, 34, 62)
card.BorderSizePixel = 0
card.ClipsDescendants = true
card.ZIndex = 21
card.Parent = popoverHolder
addCorner(card, 0, 12)
addStroke(card, 3, Color3.new(0, 0, 0))

local cardStuds = Instance.new("ImageLabel")
cardStuds.Size = UDim2.fromScale(1, 1)
cardStuds.BackgroundTransparency = 1
cardStuds.Image = STUD_TEXTURE_ID
cardStuds.ImageTransparency = 0.88
cardStuds.ScaleType = Enum.ScaleType.Tile
cardStuds.TileSize = UDim2.fromOffset(32, 32)
cardStuds.ZIndex = 22
cardStuds.Parent = card

local titleLbl = Instance.new("TextLabel")
titleLbl.Name = "TitleLabel"
titleLbl.Size = UDim2.fromOffset(162, 22)
titleLbl.Position = UDim2.fromOffset(12, 8)
titleLbl.BackgroundTransparency = 1
titleLbl.FontFace = FontTheme.Heavy
titleLbl.Text = "♪ MUSIC VOLUME"
titleLbl.TextSize = 14
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.TextColor3 = Color3.new(1, 1, 1)
titleLbl.ZIndex = 23
titleLbl.Parent = card
addStroke(titleLbl, 2.2, FontTheme.StrokeColor, 0, Enum.ApplyStrokeMode.Contextual)

local pctLbl = Instance.new("TextLabel")
pctLbl.Name = "PercentLabel"
pctLbl.Size = UDim2.fromOffset(62, 22)
pctLbl.Position = UDim2.fromOffset(236, 8)
pctLbl.AnchorPoint = Vector2.new(1, 0)
pctLbl.BackgroundTransparency = 1
pctLbl.FontFace = FontTheme.Heavy
pctLbl.Text = "40%"
pctLbl.TextSize = 17
pctLbl.TextXAlignment = Enum.TextXAlignment.Right
pctLbl.TextColor3 = Color3.fromRGB(255, 233, 59)
pctLbl.ZIndex = 23
pctLbl.Parent = card
addStroke(pctLbl, 2.4, FontTheme.StrokeColor, 0, Enum.ApplyStrokeMode.Contextual)

-- Quick Mute Toggle Button (28x28)
local quickMuteBtn = Instance.new("TextButton")
quickMuteBtn.Name = "QuickMuteButton"
quickMuteBtn.Size = UDim2.fromOffset(28, 28)
quickMuteBtn.Position = UDim2.fromOffset(12, 37)
quickMuteBtn.BackgroundColor3 = Color3.fromRGB(36, 62, 108)
quickMuteBtn.BorderSizePixel = 0
quickMuteBtn.Text = ""
quickMuteBtn.AutoButtonColor = false
quickMuteBtn.ZIndex = 24
quickMuteBtn.Parent = card
addCorner(quickMuteBtn, 0, 8)
addStroke(quickMuteBtn, 2, Color3.new(0, 0, 0))

local quickMuteText = Instance.new("TextLabel")
quickMuteText.Size = UDim2.fromScale(1, 1)
quickMuteText.BackgroundTransparency = 1
quickMuteText.FontFace = FontTheme.Heavy
quickMuteText.Text = "♪"
quickMuteText.TextSize = 16
quickMuteText.TextColor3 = Color3.new(1, 1, 1)
quickMuteText.ZIndex = 25
quickMuteText.Parent = quickMuteBtn
addStroke(quickMuteText, 2.0, FontTheme.StrokeColor, 0, Enum.ApplyStrokeMode.Contextual)

-- Interactive Horizontal Slider Hit-Box (190x28)
local sliderHitbox = Instance.new("TextButton")
sliderHitbox.Name = "VolumeSliderHitbox"
sliderHitbox.Size = UDim2.fromOffset(190, 28)
sliderHitbox.Position = UDim2.fromOffset(48, 37)
sliderHitbox.BackgroundTransparency = 1
sliderHitbox.Text = ""
sliderHitbox.AutoButtonColor = false
sliderHitbox.ZIndex = 24
sliderHitbox.Parent = card

local sliderTrack = Instance.new("Frame")
sliderTrack.Name = "SliderTrack"
sliderTrack.Size = UDim2.new(1, 0, 0, 14)
sliderTrack.Position = UDim2.fromScale(0, 0.5)
sliderTrack.AnchorPoint = Vector2.new(0, 0.5)
sliderTrack.BackgroundColor3 = Color3.fromRGB(13, 27, 54)
sliderTrack.BorderSizePixel = 0
sliderTrack.ClipsDescendants = true
sliderTrack.ZIndex = 24
sliderTrack.Parent = sliderHitbox
addCorner(sliderTrack, 1, 0)
addStroke(sliderTrack, 2, Color3.new(0, 0, 0))

local sliderFill = Instance.new("Frame")
sliderFill.Name = "SliderFill"
sliderFill.Size = UDim2.fromScale(0.4, 1)
sliderFill.Position = UDim2.fromScale(0, 0)
sliderFill.BackgroundColor3 = Color3.new(1, 1, 1)
sliderFill.BorderSizePixel = 0
sliderFill.ClipsDescendants = true
sliderFill.ZIndex = 25
sliderFill.Parent = sliderTrack
addCorner(sliderFill, 1, 0)

local fillGrad = Instance.new("UIGradient")
fillGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 242, 72)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 51)),
})
fillGrad.Parent = sliderFill

local fillStuds = Instance.new("ImageLabel")
fillStuds.Size = UDim2.fromOffset(200, 14)
fillStuds.BackgroundTransparency = 1
fillStuds.Image = STUD_TEXTURE_ID
fillStuds.ImageTransparency = 0.72
fillStuds.ScaleType = Enum.ScaleType.Tile
fillStuds.TileSize = UDim2.fromOffset(18, 18)
fillStuds.ZIndex = 26
fillStuds.Parent = sliderFill

local sliderThumb = Instance.new("Frame")
sliderThumb.Name = "SliderThumb"
sliderThumb.Size = UDim2.fromOffset(22, 22)
sliderThumb.Position = UDim2.fromScale(0.4, 0.5)
sliderThumb.AnchorPoint = Vector2.new(0.5, 0.5)
sliderThumb.BackgroundColor3 = Color3.new(1, 1, 1)
sliderThumb.BorderSizePixel = 0
sliderThumb.ZIndex = 28
sliderThumb.Parent = sliderHitbox
addCorner(sliderThumb, 1, 0)
addStroke(sliderThumb, 2.5, Color3.new(0, 0, 0))

local thumbCenter = Instance.new("Frame")
thumbCenter.Size = UDim2.fromOffset(8, 8)
thumbCenter.Position = UDim2.fromScale(0.5, 0.5)
thumbCenter.AnchorPoint = Vector2.new(0.5, 0.5)
thumbCenter.BackgroundColor3 = Color3.fromRGB(255, 212, 32)
thumbCenter.BorderSizePixel = 0
thumbCenter.ZIndex = 29
thumbCenter.Parent = sliderThumb
addCorner(thumbCenter, 1, 0)

-- ============================================================================
-- 3. TOPBAR POSITIONING & VOLUME STATE SYNC
-- ============================================================================
local function updateTopbarAlignment()
	local ok, inset = pcall(function()
		return (GuiService :: any).TopbarInset :: Rect
	end)
	local iconX = 216
	local iconY = 12
	if ok and typeof(inset) == "Rect" and inset.Max.Y > 0 then
		iconX = math.max(inset.Min.X, 16) + 8
		iconY = math.max(inset.Max.Y - 44 - 2, 12)
	else
		local tl, _ = GuiService:GetGuiInset()
		iconX = math.max(tl.X, 196) + 12
		iconY = math.max(tl.Y - 44 - 2, 12)
	end
	iconBtn.Position = UDim2.fromOffset(iconX, iconY)
	popoverHolder.Position = UDim2.fromOffset(iconX, iconY + 50)
end
updateTopbarAlignment()
pcall(function()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(updateTopbarAlignment)
end)

local lastNonZeroScale = 0.40
local initScaleAttr = SoundService:GetAttribute("MusicVolumeScale")
if type(initScaleAttr) == "number" and initScaleAttr > 0.01 then
	lastNonZeroScale = math.clamp(initScaleAttr, 0, 1)
end

local function getEffectiveScale(): number
	if SoundService:GetAttribute("MusicMuted") == true then
		return 0
	end
	local s = SoundService:GetAttribute("MusicVolumeScale")
	if type(s) == "number" then
		return math.clamp(s, 0, 1)
	end
	return lastNonZeroScale
end

local function applyThemeVolumeDirect(scale: number, muted: boolean)
	local bgmFolder = SoundService:FindFirstChild("BackgroundMusic")
	local theme = bgmFolder and bgmFolder:FindFirstChild("MainTheme")
	if theme and theme:IsA("Sound") then
		theme:SetAttribute("LoadingFadeActive", false)
		if AudioHelper == nil then
			local maxAttr = SoundService:GetAttribute("MusicMaxVolume")
			local baseAttr = theme:GetAttribute("BaseVolume")
			local maxVol = if type(maxAttr) == "number"
				then maxAttr
				elseif type(baseAttr) == "number" then baseAttr
				else 0.28
			theme.Volume = if muted then 0 else math.clamp(maxVol * scale, 0, 1)
		end
	end
end

local function refreshVisuals()
	local muted = SoundService:GetAttribute("MusicMuted") == true
	local effScale = getEffectiveScale()
	local isSilent = muted or effScale <= 0.005

	if not muted and effScale > 0.01 then
		lastNonZeroScale = effScale
	end

	sliderFill.Size = UDim2.fromScale(effScale, 1)
	sliderThumb.Position = UDim2.fromScale(math.clamp(effScale, 0.04, 0.96), 0.5)
	pctLbl.Text = string.format("%d%%", math.round(effScale * 100))

	if isSilent then
		noteLabel.TextColor3 = Color3.fromRGB(208, 122, 122)
		muteSlash.Visible = true
		quickMuteText.Text = "✕"
		quickMuteBtn.BackgroundColor3 = Color3.fromRGB(168, 48, 56)
	else
		noteLabel.TextColor3 = Color3.new(1, 1, 1)
		muteSlash.Visible = false
		quickMuteText.Text = "♪"
		quickMuteBtn.BackgroundColor3 = Color3.fromRGB(36, 62, 108)
	end
end
refreshVisuals()

SoundService:GetAttributeChangedSignal("MusicVolumeScale"):Connect(refreshVisuals)
SoundService:GetAttributeChangedSignal("MusicMuted"):Connect(refreshVisuals)

-- ============================================================================
-- 4. POPOVER TOGGLE & DRAGGABLE SLIDER INTERACTION
-- ============================================================================
local isPopoverOpen = false
local isDragging = false

local function setPopoverOpen(open: boolean)
	if isPopoverOpen == open then
		return
	end
	isPopoverOpen = open
	openDot.Visible = open
	if open then
		popoverHolder.Visible = true
		popoverScale.Scale = 0.82
		TweenService:Create(
			popoverScale,
			TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
	else
		local tOut = TweenService:Create(
			popoverScale,
			TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Scale = 0.85 }
		)
		tOut:Play()
		tOut.Completed:Connect(function()
			if not isPopoverOpen then
				popoverHolder.Visible = false
			end
		end)
	end
end

iconBtn.MouseEnter:Connect(function()
	TweenService:Create(iconBtn, TweenInfo.new(0.12), { BackgroundTransparency = 0.04 }):Play()
end)
iconBtn.MouseLeave:Connect(function()
	TweenService:Create(iconBtn, TweenInfo.new(0.12), { BackgroundTransparency = 0.14 }):Play()
end)

iconBtn.Activated:Connect(function()
	playClickSfx(1.12)
	setPopoverOpen(not isPopoverOpen)
end)

quickMuteBtn.Activated:Connect(function()
	local currentlyMuted = SoundService:GetAttribute("MusicMuted") == true or getEffectiveScale() <= 0.005
	if currentlyMuted then
		local restore = if lastNonZeroScale > 0.01 then lastNonZeroScale else 0.40
		SoundService:SetAttribute("MusicMuted", false)
		SoundService:SetAttribute("MusicVolumeScale", restore)
		applyThemeVolumeDirect(restore, false)
		if AudioHelper then
			AudioHelper.setMuted(false)
			AudioHelper.setMusicScale(restore)
		end
		playClickSfx(1.18)
	else
		SoundService:SetAttribute("MusicMuted", true)
		applyThemeVolumeDirect(0, true)
		if AudioHelper then
			AudioHelper.setMuted(true)
		end
	end
	refreshVisuals()
end)

local function setScaleFromScreenX(screenX: number)
	local width = sliderTrack.AbsoluteSize.X
	if width <= 1 then
		return
	end
	local raw = math.clamp((screenX - sliderTrack.AbsolutePosition.X) / width, 0, 1)
	if raw <= 0.01 then
		SoundService:SetAttribute("MusicVolumeScale", 0)
		SoundService:SetAttribute("MusicMuted", true)
		applyThemeVolumeDirect(0, true)
		if AudioHelper then
			AudioHelper.setMusicScale(0)
			AudioHelper.setMuted(true)
		end
	else
		lastNonZeroScale = raw
		SoundService:SetAttribute("MusicMuted", false)
		SoundService:SetAttribute("MusicVolumeScale", raw)
		applyThemeVolumeDirect(raw, false)
		if AudioHelper then
			AudioHelper.setMuted(false)
			AudioHelper.setMusicScale(raw)
		end
	end
	refreshVisuals()
end

sliderHitbox.InputBegan:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isDragging = true
		setScaleFromScreenX(input.Position.X)
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
	if not isDragging then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		setScaleFromScreenX(input.Position.X)
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isDragging = false
	end
end)

-- Close popover when clicking outside icon & card
local function isPointInGui(gui: GuiObject, pos: Vector2): boolean
	local ap = gui.AbsolutePosition
	local as = gui.AbsoluteSize
	return pos.X >= ap.X and pos.X <= ap.X + as.X and pos.Y >= ap.Y and pos.Y <= ap.Y + as.Y
end

UserInputService.InputBegan:Connect(function(input: InputObject, _gameProcessed: boolean)
	if not isPopoverOpen or isDragging then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local p = Vector2.new(input.Position.X, input.Position.Y)
		if not isPointInGui(iconBtn, p) and not isPointInGui(popoverHolder, p) then
			setPopoverOpen(false)
		end
	end
end)

-- Entrance pop-in for Topbar Music Icon
TweenService:Create(
	iconScale,
	TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	{ Scale = 1 }
):Play()
