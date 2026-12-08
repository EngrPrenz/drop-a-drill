--!strict
-- Handcrafted Classic Roblox Stud GFX Loading Screen for Drop a Drill!
-- Runs immediately in ReplicatedFirst, preloads real assets via ContentProvider,
-- starts joyful background music seamlessly, and transitions smoothly into gameplay.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local STUD_TEXTURE_ID = "rbxassetid://6372755229"
local SPARKLE_TEXTURE_ID = "rbxasset://textures/particles/sparkles_main.dds"
local MUSIC_FALLBACK_ID = "rbxassetid://1836039989"
local LOADING_MUSIC_VOLUME = 0.28
local INGAME_MUSIC_SCALE = 0.40 -- 60% volume reduction upon entering gameplay (0.28 -> 0.112)
local SFX_CLICK = "rbxassetid://9126029394"
local FONT_HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Normal)
local FONT_EXTRABOLD = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold, Enum.FontStyle.Normal)
local TEXT_STROKE_INK = Color3.fromRGB(12, 20, 34)
local SFX_READY_CHIME = "rbxassetid://85343009717356"
local MIN_DISPLAY_SECONDS = 2.8

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

SoundService:SetAttribute("MusicMaxVolume", LOADING_MUSIC_VOLUME)
SoundService:SetAttribute("MusicVolumeScale", 1.0)
SoundService:SetAttribute("GameEntered", false)

-- Tracked runtime references for clean teardown
local activeMusicSound: Sound? = nil
local activeFadeTween: Tween? = nil
local isMuted = SoundService:GetAttribute("MusicMuted") == true
local isClosed = false
local playButtonReady = false
local playClicked = false
local isPlayHovered = false
local isPlayPressed = false

local function playUiSfx(soundId: string, volume: number, pitch: number?)
	if isMuted then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = pitch or 1.0
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		if s.Parent then
			s:Destroy()
		end
	end)
	task.delay(4, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

-- Joyful Music Bootstrap & Seamless Handoff to AudioHelper
task.spawn(function()
	local bgmFolder = SoundService:WaitForChild("BackgroundMusic", 4)
	local theme: Sound? = nil
	if bgmFolder then
		local found = bgmFolder:WaitForChild("MainTheme", 3)
		if found and found:IsA("Sound") then
			theme = found
		end
	end

	if not theme then
		-- Fallback standalone sound if folder hasn't replicated yet
		local fallback = Instance.new("Sound")
		fallback.Name = "LoadingThemeFallback"
		fallback.SoundId = MUSIC_FALLBACK_ID
		fallback.Looped = true
		fallback.Volume = 0
		fallback.Parent = SoundService
		theme = fallback
	end

	if not theme or isClosed then
		return
	end

	activeMusicSound = theme
	if theme.SoundId == "" then
		local custom = theme:GetAttribute("CustomSoundId")
		if type(custom) == "string" and custom ~= "" then
			theme.SoundId = custom
		else
			theme.SoundId = MUSIC_FALLBACK_ID
		end
	end
	theme.Looped = true
	theme:SetAttribute("BaseVolume", LOADING_MUSIC_VOLUME)
	theme:SetAttribute("LoadingFadeActive", true)

	if isMuted then
		theme.Volume = 0
	else
		theme.Volume = 0
	end

	if not theme.IsPlaying then
		theme:Play()
	end

	if not isMuted then
		local fadeTween = TweenService:Create(
			theme,
			TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Volume = LOADING_MUSIC_VOLUME }
		)
		activeFadeTween = fadeTween
		fadeTween:Play()
		fadeTween.Completed:Connect(function()
			if activeFadeTween == fadeTween then
				activeFadeTween = nil
			end
			if theme and theme.Parent then
				theme:SetAttribute("LoadingFadeActive", false)
			end
		end)
	else
		theme:SetAttribute("LoadingFadeActive", false)
	end
end)

-- ScreenGui Setup
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DropADrillLoadingScreen"
screenGui.IgnoreGuiInset = true
screenGui.ScreenInsets = Enum.ScreenInsets.None
screenGui.DisplayOrder = 1000
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local function addCorner(inst: GuiObject, scale: number, offset: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, offset)
	c.Parent = inst
	return c
end

local function addStroke(
	inst: GuiObject,
	thickness: number,
	color: Color3?,
	transparency: number?,
	mode: Enum.ApplyStrokeMode?
): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or Color3.new(0, 0, 0)
	s.Transparency = transparency or 0
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- ============================================================================
-- 1. LAYERED GFX BACKDROP
-- ============================================================================
local backdrop = Instance.new("Frame")
backdrop.Name = "Backdrop"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.Position = UDim2.fromScale(0.5, 0.5)
backdrop.AnchorPoint = Vector2.new(0.5, 0.5)
backdrop.BackgroundColor3 = Color3.new(1, 1, 1)
backdrop.BorderSizePixel = 0
backdrop.ClipsDescendants = true
backdrop.ZIndex = 1
backdrop.Parent = screenGui

local skyGrad = Instance.new("UIGradient")
skyGrad.Rotation = 90
skyGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(22, 138, 255)),
	ColorSequenceKeypoint.new(0.58, Color3.fromRGB(46, 206, 255)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(132, 244, 255)),
})
skyGrad.Parent = backdrop

-- Soft Rotating Sunburst Rays
local sunburstHub = Instance.new("Frame")
sunburstHub.Name = "SunburstHub"
sunburstHub.Size = UDim2.fromScale(2.5, 2.5)
sunburstHub.Position = UDim2.fromScale(0.5, 0.44)
sunburstHub.AnchorPoint = Vector2.new(0.5, 0.5)
sunburstHub.BackgroundTransparency = 1
sunburstHub.ZIndex = 2
sunburstHub.Parent = backdrop

local sunAspect = Instance.new("UIAspectRatioConstraint")
sunAspect.AspectRatio = 1
sunAspect.Parent = sunburstHub

for i = 0, 5 do
	local ray = Instance.new("Frame")
	ray.Name = "Ray" .. tostring(i + 1)
	ray.Size = UDim2.fromScale(0.11, 1.0)
	ray.Position = UDim2.fromScale(0.5, 0.5)
	ray.AnchorPoint = Vector2.new(0.5, 0.5)
	ray.Rotation = i * 30
	ray.BackgroundColor3 = Color3.fromRGB(255, 252, 224)
	ray.BorderSizePixel = 0
	ray.ZIndex = 2
	ray.Parent = sunburstHub

	local rayGrad = Instance.new("UIGradient")
	rayGrad.Rotation = 90
	rayGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.22, 0.90),
		NumberSequenceKeypoint.new(0.5, 0.85),
		NumberSequenceKeypoint.new(0.78, 0.90),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	rayGrad.Parent = ray
end

-- Scrolling Classic Roblox Stud Texture
local studScroller = Instance.new("ImageLabel")
studScroller.Name = "StudScroller"
studScroller.Size = UDim2.new(1, 144, 1, 144)
studScroller.Position = UDim2.fromOffset(-72, -72)
studScroller.BackgroundTransparency = 1
studScroller.BorderSizePixel = 0
studScroller.Image = STUD_TEXTURE_ID
studScroller.ImageColor3 = Color3.new(1, 1, 1)
studScroller.ImageTransparency = 0.72
studScroller.ScaleType = Enum.ScaleType.Tile
studScroller.TileSize = UDim2.fromOffset(72, 72)
studScroller.ZIndex = 3
studScroller.Parent = backdrop

-- Subtle Top & Bottom Cinematic Edge Tint
local topTint = Instance.new("Frame")
topTint.Size = UDim2.new(1, 0, 0.22, 0)
topTint.Position = UDim2.fromScale(0, 0)
topTint.BackgroundColor3 = Color3.fromRGB(8, 56, 136)
topTint.BackgroundTransparency = 0.72
topTint.BorderSizePixel = 0
topTint.ZIndex = 4
topTint.Parent = backdrop
local topTintGrad = Instance.new("UIGradient")
topTintGrad.Rotation = 90
topTintGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.45),
	NumberSequenceKeypoint.new(1, 1),
})
topTintGrad.Parent = topTint

local botTint = Instance.new("Frame")
botTint.Size = UDim2.new(1, 0, 0.24, 0)
botTint.Position = UDim2.fromScale(0, 1)
botTint.AnchorPoint = Vector2.new(0, 1)
botTint.BackgroundColor3 = Color3.fromRGB(16, 126, 210)
botTint.BackgroundTransparency = 0.72
botTint.BorderSizePixel = 0
botTint.ZIndex = 4
botTint.Parent = backdrop
local botTintGrad = Instance.new("UIGradient")
botTintGrad.Rotation = 90
botTintGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(1, 0.4),
})
botTintGrad.Parent = botTint

-- Studio Glow Halo behind center hero lockup
local haloOuter = Instance.new("Frame")
haloOuter.Name = "HaloOuter"
haloOuter.Size = UDim2.fromScale(0.56, 0.74)
haloOuter.Position = UDim2.fromScale(0.5, 0.43)
haloOuter.AnchorPoint = Vector2.new(0.5, 0.5)
haloOuter.BackgroundColor3 = Color3.fromRGB(255, 252, 232)
haloOuter.BackgroundTransparency = 0.88
haloOuter.BorderSizePixel = 0
haloOuter.ZIndex = 4
haloOuter.Parent = backdrop
local haloOuterAspect = Instance.new("UIAspectRatioConstraint")
haloOuterAspect.AspectRatio = 1
haloOuterAspect.Parent = haloOuter
addCorner(haloOuter, 1, 0)

local haloInner = Instance.new("Frame")
haloInner.Name = "HaloInner"
haloInner.Size = UDim2.fromScale(0.36, 0.48)
haloInner.Position = UDim2.fromScale(0.5, 0.42)
haloInner.AnchorPoint = Vector2.new(0.5, 0.5)
haloInner.BackgroundColor3 = Color3.fromRGB(255, 255, 245)
haloInner.BackgroundTransparency = 0.80
haloInner.BorderSizePixel = 0
haloInner.ZIndex = 4
haloInner.Parent = backdrop
local haloInnerAspect = Instance.new("UIAspectRatioConstraint")
haloInnerAspect.AspectRatio = 1
haloInnerAspect.Parent = haloInner
addCorner(haloInner, 1, 0)

-- Playful Horizon Stud-Clouds along bottom corners
type BobItem = {
	frame: Frame,
	basePos: UDim2,
	baseRot: number,
	ampY: number,
	ampRot: number,
	speed: number,
	phase: number,
}
local bobItems: { BobItem } = {}

local function createCloudCluster(xScale: number, yScale: number, scaleFactor: number, phase: number)
	local cluster = Instance.new("Frame")
	cluster.Name = "CloudCluster"
	cluster.Size = UDim2.fromOffset(math.round(280 * scaleFactor), math.round(120 * scaleFactor))
	cluster.Position = UDim2.fromScale(xScale, yScale)
	cluster.AnchorPoint = Vector2.new(0.5, 0.5)
	cluster.BackgroundTransparency = 1
	cluster.ZIndex = 5
	cluster.Parent = backdrop

	local puffs = {
		{ x = 0.22, y = 0.62, w = 0.42, h = 0.56 },
		{ x = 0.48, y = 0.44, w = 0.52, h = 0.72 },
		{ x = 0.76, y = 0.60, w = 0.40, h = 0.54 },
	}
	for _, p in ipairs(puffs) do
		local shadow = Instance.new("Frame")
		shadow.Size = UDim2.fromScale(p.w, p.h)
		shadow.Position = UDim2.fromScale(p.x, p.y + 0.08)
		shadow.AnchorPoint = Vector2.new(0.5, 0.5)
		shadow.BackgroundColor3 = Color3.fromRGB(142, 214, 255)
		shadow.BackgroundTransparency = 0.15
		shadow.BorderSizePixel = 0
		shadow.ZIndex = 5
		shadow.Parent = cluster
		addCorner(shadow, 1, 0)

		local puff = Instance.new("Frame")
		puff.Size = UDim2.fromScale(p.w, p.h)
		puff.Position = UDim2.fromScale(p.x, p.y)
		puff.AnchorPoint = Vector2.new(0.5, 0.5)
		puff.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		puff.BackgroundTransparency = 0.04
		puff.BorderSizePixel = 0
		puff.ZIndex = 6
		puff.Parent = cluster
		addCorner(puff, 1, 0)
	end

	table.insert(bobItems, {
		frame = cluster,
		basePos = cluster.Position,
		baseRot = 0,
		ampY = 8,
		ampRot = 0,
		speed = 0.9,
		phase = phase,
	})
end

createCloudCluster(0.11, 0.90, 1.15, 0.2)
createCloudCluster(0.89, 0.91, 1.10, 2.1)
createCloudCluster(0.06, 0.17, 0.72, 1.3)
createCloudCluster(0.93, 0.21, 0.68, 3.6)

-- Floating Classic Colorful Roblox Mini Stud Bricks in outer margins
local brickDefs = {
	{ x = 0.065, y = 0.30, size = 48, rot = -16, top = Color3.fromRGB(255, 92, 92), bot = Color3.fromRGB(224, 24, 38), phase = 0.4 },
	{ x = 0.125, y = 0.45, size = 38, rot = 14, top = Color3.fromRGB(255, 232, 68), bot = Color3.fromRGB(245, 162, 10), phase = 1.1 },
	{ x = 0.055, y = 0.60, size = 54, rot = -10, top = Color3.fromRGB(118, 255, 72), bot = Color3.fromRGB(24, 188, 34), phase = 2.0 },
	{ x = 0.135, y = 0.74, size = 42, rot = 18, top = Color3.fromRGB(108, 235, 255), bot = Color3.fromRGB(14, 146, 245), phase = 2.9 },
	{ x = 0.085, y = 0.10, size = 34, rot = 22, top = Color3.fromRGB(204, 114, 255), bot = Color3.fromRGB(122, 34, 230), phase = 3.7 },
	{ x = 0.155, y = 0.21, size = 32, rot = -24, top = Color3.fromRGB(255, 168, 52), bot = Color3.fromRGB(235, 92, 12), phase = 4.4 },

	{ x = 0.935, y = 0.32, size = 50, rot = 15, top = Color3.fromRGB(255, 232, 68), bot = Color3.fromRGB(245, 162, 10), phase = 0.8 },
	{ x = 0.875, y = 0.47, size = 40, rot = -18, top = Color3.fromRGB(255, 104, 212), bot = Color3.fromRGB(214, 24, 148), phase = 1.7 },
	{ x = 0.945, y = 0.62, size = 52, rot = 11, top = Color3.fromRGB(108, 235, 255), bot = Color3.fromRGB(14, 146, 245), phase = 2.6 },
	{ x = 0.865, y = 0.75, size = 42, rot = -14, top = Color3.fromRGB(255, 92, 92), bot = Color3.fromRGB(224, 24, 38), phase = 3.5 },
	{ x = 0.805, y = 0.12, size = 36, rot = -20, top = Color3.fromRGB(118, 255, 72), bot = Color3.fromRGB(24, 188, 34), phase = 4.2 },
	{ x = 0.845, y = 0.24, size = 32, rot = 24, top = Color3.fromRGB(204, 114, 255), bot = Color3.fromRGB(122, 34, 230), phase = 5.0 },
}

for idx, bd in ipairs(brickDefs) do
	local brick = Instance.new("Frame")
	brick.Name = "StudBrick" .. tostring(idx)
	brick.Size = UDim2.fromOffset(bd.size, bd.size)
	brick.Position = UDim2.fromScale(bd.x, bd.y)
	brick.AnchorPoint = Vector2.new(0.5, 0.5)
	brick.Rotation = bd.rot
	brick.BackgroundColor3 = Color3.new(1, 1, 1)
	brick.BorderSizePixel = 0
	brick.ZIndex = 6
	brick.Parent = backdrop
	addCorner(brick, 0, 7)
	addStroke(brick, 3, Color3.new(0, 0, 0), 0.08)

	local bGrad = Instance.new("UIGradient")
	bGrad.Rotation = 90
	bGrad.Color = ColorSequence.new(bd.top, bd.bot)
	bGrad.Parent = brick

	-- Mini 2x2 embossed stud dots
	for r = 0, 1 do
		for c = 0, 1 do
			local dot = Instance.new("Frame")
			dot.Size = UDim2.fromScale(0.28, 0.28)
			dot.Position = UDim2.fromScale(0.29 + c * 0.42, 0.29 + r * 0.42)
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.BackgroundColor3 = Color3.new(1, 1, 1)
			dot.BackgroundTransparency = 0.62
			dot.BorderSizePixel = 0
			dot.ZIndex = 7
			dot.Parent = brick
			addCorner(dot, 1, 0)
			addStroke(dot, 1.5, Color3.new(0, 0, 0), 0.72)
		end
	end

	table.insert(bobItems, {
		frame = brick,
		basePos = brick.Position,
		baseRot = bd.rot,
		ampY = 10,
		ampRot = 7,
		speed = 1.35 + (idx % 3) * 0.22,
		phase = bd.phase,
	})
end

-- ============================================================================
-- 2. RESPONSIVE CENTER STAGE (UIScale)
-- ============================================================================
local stage = Instance.new("Frame")
stage.Name = "Stage"
stage.Size = UDim2.fromOffset(1080, 660)
stage.Position = UDim2.fromScale(0.5, 0.5)
stage.AnchorPoint = Vector2.new(0.5, 0.5)
stage.BackgroundTransparency = 1
stage.ClipsDescendants = false
stage.ZIndex = 10
stage.Parent = screenGui

local stageScale = Instance.new("UIScale")
stageScale.Scale = 1
stageScale.Parent = stage

local topRightHolder = Instance.new("Frame")
topRightHolder.Name = "TopRightControls"
topRightHolder.Size = UDim2.fromOffset(170, 60)
topRightHolder.Position = UDim2.new(1, -18, 0, 18)
topRightHolder.AnchorPoint = Vector2.new(1, 0)
topRightHolder.BackgroundTransparency = 1
topRightHolder.ZIndex = 50
topRightHolder.Parent = screenGui

local topRightScale = Instance.new("UIScale")
topRightScale.Scale = 1
topRightScale.Parent = topRightHolder

local function updateResponsiveScale()
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local s = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.45, 1.15)
	stageScale.Scale = s
	topRightScale.Scale = math.clamp(s, 0.72, 1.08)
end
updateResponsiveScale()

local vpConn: RBXScriptConnection? = nil
local function bindCameraViewport()
	if vpConn then
		vpConn:Disconnect()
		vpConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
	end
	updateResponsiveScale()
end
bindCameraViewport()
local camChangedConn = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)

-- ============================================================================
-- 3. HERO 3D CLASSIC STUD DRILL MEDALLION (ViewportFrame)
-- ============================================================================
local heroGroup = Instance.new("Frame")
heroGroup.Name = "HeroLogoGroup"
heroGroup.Size = UDim2.fromOffset(920, 480)
heroGroup.Position = UDim2.fromOffset(540, 240)
heroGroup.AnchorPoint = Vector2.new(0.5, 0.5)
heroGroup.BackgroundTransparency = 1
heroGroup.ClipsDescendants = false
heroGroup.ZIndex = 12
heroGroup.Parent = stage

local heroScale = Instance.new("UIScale")
heroScale.Scale = 1
heroScale.Parent = heroGroup

local medallionLip = Instance.new("Frame")
medallionLip.Name = "MedallionLip"
medallionLip.Size = UDim2.fromOffset(172, 172)
medallionLip.Position = UDim2.fromOffset(460, 90)
medallionLip.AnchorPoint = Vector2.new(0.5, 0.5)
medallionLip.BackgroundColor3 = Color3.fromRGB(168, 84, 0)
medallionLip.BorderSizePixel = 0
medallionLip.ZIndex = 12
medallionLip.Parent = heroGroup
addCorner(medallionLip, 1, 0)
addStroke(medallionLip, 4.5, Color3.new(0, 0, 0))

local medallion = Instance.new("Frame")
medallion.Name = "Medallion"
medallion.Size = UDim2.fromOffset(172, 172)
medallion.Position = UDim2.fromOffset(460, 82)
medallion.AnchorPoint = Vector2.new(0.5, 0.5)
medallion.BackgroundColor3 = Color3.new(1, 1, 1)
medallion.BorderSizePixel = 0
medallion.ClipsDescendants = true
medallion.ZIndex = 13
medallion.Parent = heroGroup
addCorner(medallion, 1, 0)
addStroke(medallion, 4.5, Color3.new(0, 0, 0))

local medGrad = Instance.new("UIGradient")
medGrad.Rotation = 90
medGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 248, 118)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 198, 28)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 134, 12)),
})
medGrad.Parent = medallion

local medStud = Instance.new("ImageLabel")
medStud.Size = UDim2.fromScale(1, 1)
medStud.BackgroundTransparency = 1
medStud.Image = STUD_TEXTURE_ID
medStud.ImageTransparency = 0.78
medStud.ScaleType = Enum.ScaleType.Tile
medStud.TileSize = UDim2.fromOffset(46, 46)
medStud.ZIndex = 14
medStud.Parent = medallion

local medGloss = Instance.new("Frame")
medGloss.Size = UDim2.fromScale(0.78, 0.42)
medGloss.Position = UDim2.fromScale(0.5, 0.10)
medGloss.AnchorPoint = Vector2.new(0.5, 0)
medGloss.BackgroundColor3 = Color3.new(1, 1, 1)
medGloss.BackgroundTransparency = 0.65
medGloss.BorderSizePixel = 0
medGloss.ZIndex = 14
medGloss.Parent = medallion
addCorner(medGloss, 1, 0)

-- Orbiting Ring of Sparkle Dots around Medallion
local medallionRing = Instance.new("Frame")
medallionRing.Name = "MedallionRing"
medallionRing.Size = UDim2.fromOffset(202, 202)
medallionRing.Position = UDim2.fromOffset(460, 82)
medallionRing.AnchorPoint = Vector2.new(0.5, 0.5)
medallionRing.BackgroundTransparency = 1
medallionRing.ZIndex = 13
medallionRing.Parent = heroGroup

for i = 1, 8 do
	local ang = (i - 1) * (math.pi * 2 / 8)
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(if i % 2 == 0 then 12 else 9, if i % 2 == 0 then 12 else 9)
	dot.Position = UDim2.fromScale(0.5 + math.cos(ang) * 0.48, 0.5 + math.sin(ang) * 0.48)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = if i % 2 == 0 then Color3.fromRGB(255, 245, 92) else Color3.fromRGB(118, 245, 255)
	dot.BorderSizePixel = 0
	dot.ZIndex = 13
	dot.Parent = medallionRing
	addCorner(dot, 1, 0)
	addStroke(dot, 2, Color3.new(0, 0, 0))
end

-- ViewportFrame with Procedural Classic Stud Drill
local drillViewport = Instance.new("ViewportFrame")
drillViewport.Name = "DrillViewport"
drillViewport.Size = UDim2.fromOffset(206, 206)
drillViewport.Position = UDim2.fromOffset(460, 80)
drillViewport.AnchorPoint = Vector2.new(0.5, 0.5)
drillViewport.BackgroundTransparency = 1
drillViewport.LightColor = Color3.fromRGB(255, 250, 232)
drillViewport.Ambient = Color3.fromRGB(170, 205, 248)
drillViewport.LightDirection = Vector3.new(-0.65, -1, -0.55)
drillViewport.ZIndex = 16
drillViewport.Parent = heroGroup

local worldModel = Instance.new("WorldModel")
worldModel.Parent = drillViewport

local vpCamera = Instance.new("Camera")
vpCamera.FieldOfView = 36
vpCamera.CFrame = CFrame.lookAt(Vector3.new(0, 0.55, 7.6), Vector3.new(0, -0.05, 0))
vpCamera.Parent = drillViewport
drillViewport.CurrentCamera = vpCamera

local drillModel = Instance.new("Model")
drillModel.Name = "ClassicStudDrill"
drillModel.Parent = worldModel

local function makeDrillPart(
	name: string,
	size: Vector3,
	relCF: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	studs: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = relCF
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = if studs then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = drillModel
	return p
end

-- Top Studded Cap & Drive Hub (Red + Gold + Cyan Neon)
makeDrillPart("TopStudBlock", Vector3.new(1.5, 0.45, 1.5), CFrame.new(0, 1.48, 0), Color3.fromRGB(235, 36, 48), Enum.Material.Plastic, Enum.PartType.Block, true)
makeDrillPart("DriveCollar", Vector3.new(0.55, 1.75, 1.75), CFrame.new(0, 1.10, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(255, 204, 24), Enum.Material.Plastic, Enum.PartType.Cylinder, false)
makeDrillPart("NeonPowerBand", Vector3.new(0.24, 1.88, 1.88), CFrame.new(0, 0.78, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(56, 242, 255), Enum.Material.Neon, Enum.PartType.Cylinder, false)
makeDrillPart("MidGuardBlock", Vector3.new(1.36, 0.36, 1.36), CFrame.new(0, 0.52, 0), Color3.fromRGB(36, 128, 255), Enum.Material.Plastic, Enum.PartType.Block, true)

-- Multi-Tier Tapered Drill Cone (Golden-Orange & Cyan Spiral)
local coneTiers = {
	{ y = 0.18, h = 0.42, d = 1.42, col = Color3.fromRGB(255, 178, 18) },
	{ y = -0.22, h = 0.42, d = 1.14, col = Color3.fromRGB(255, 124, 14) },
	{ y = -0.60, h = 0.40, d = 0.86, col = Color3.fromRGB(255, 186, 26) },
	{ y = -0.96, h = 0.38, d = 0.58, col = Color3.fromRGB(56, 224, 255) },
	{ y = -1.28, h = 0.34, d = 0.30, col = Color3.fromRGB(240, 252, 255) },
}
for idx, t in ipairs(coneTiers) do
	makeDrillPart(
		"ConeTier" .. tostring(idx),
		Vector3.new(t.h, t.d, t.d),
		CFrame.new(0, t.y, 0) * CFrame.Angles(0, 0, math.pi / 2),
		t.col,
		if idx == #coneTiers then Enum.Material.Neon else Enum.Material.Plastic,
		Enum.PartType.Cylinder,
		false
	)
end

-- Spiral Flute Fins wrapping the cone
for f = 0, 5 do
	local t = f / 5
	local y = 0.25 - t * 1.30
	local rad = 0.74 - t * 0.48
	local ang = f * 1.05
	local finCF = CFrame.new(math.cos(ang) * rad, y, math.sin(ang) * rad)
		* CFrame.Angles(0, -ang, 0)
		* CFrame.Angles(0.32, 0, -0.35)
	makeDrillPart(
		"SpiralFin" .. tostring(f),
		Vector3.new(0.24, 0.38, 0.36),
		finCF,
		if f % 2 == 0 then Color3.fromRGB(255, 242, 72) else Color3.fromRGB(56, 232, 255),
		Enum.Material.Plastic,
		Enum.PartType.Block,
		true
	)
end

-- 4 Colorful Orbiting Classic Studded Mini-Bricks around the Drill
local orbitColors = {
	Color3.fromRGB(255, 62, 78),
	Color3.fromRGB(68, 235, 72),
	Color3.fromRGB(255, 224, 42),
	Color3.fromRGB(238, 72, 238),
}
type OrbitBrick = { part: Part, angleOffset: number, radius: number, yOffset: number }
local orbitBricks: { OrbitBrick } = {}
for i, col in ipairs(orbitColors) do
	local ob = makeDrillPart(
		"OrbitBrick" .. tostring(i),
		Vector3.new(0.38, 0.38, 0.38),
		CFrame.new(0, 0, 0),
		col,
		Enum.Material.Plastic,
		Enum.PartType.Block,
		true
	)
	table.insert(orbitBricks, {
		part = ob,
		angleOffset = (i - 1) * (math.pi * 2 / #orbitColors),
		radius = 1.62,
		yOffset = if i % 2 == 0 then 0.35 else -0.35,
	})
end

-- Snapshot each drill part's local offset relative to drill center so we can spin cleanly
type DrillPartOffset = { part: Part, localCF: CFrame }
local drillPartOffsets: { DrillPartOffset } = {}
for _, child in ipairs(drillModel:GetChildren()) do
	if child:IsA("Part") and not string.find(child.Name, "^OrbitBrick") then
		table.insert(drillPartOffsets, {
			part = child,
			localCF = child.CFrame,
		})
	end
end

-- ============================================================================
-- 4. RAINBOW OLD-ROBLOX-LOGO WORDMARK ("DROP A DRILL!")
-- ============================================================================
type LetterSpec = {
	char: string,
	w: number,
	h: number,
	textSize: number,
	rot: number,
	topCol: Color3,
	midCol: Color3,
	botCol: Color3,
	lipCol: Color3,
	advance: number,
	yOffset: number,
	glint: boolean,
}

local row1Specs: { LetterSpec } = {
	{ char = "D", w = 86, h = 98, textSize = 86, rot = -7, topCol = Color3.fromRGB(255, 136, 146), midCol = Color3.fromRGB(255, 52, 68), botCol = Color3.fromRGB(214, 16, 32), lipCol = Color3.fromRGB(122, 9, 18), advance = 74, yOffset = 2, glint = true },
	{ char = "R", w = 84, h = 98, textSize = 86, rot = 4, topCol = Color3.fromRGB(255, 206, 84), midCol = Color3.fromRGB(255, 134, 18), botCol = Color3.fromRGB(224, 82, 0), lipCol = Color3.fromRGB(132, 42, 0), advance = 72, yOffset = -3, glint = false },
	{ char = "O", w = 88, h = 98, textSize = 86, rot = -11, topCol = Color3.fromRGB(255, 248, 118), midCol = Color3.fromRGB(255, 206, 20), botCol = Color3.fromRGB(242, 148, 0), lipCol = Color3.fromRGB(142, 86, 0), advance = 76, yOffset = 3, glint = true },
	{ char = "P", w = 82, h = 98, textSize = 86, rot = 5, topCol = Color3.fromRGB(152, 255, 98), midCol = Color3.fromRGB(58, 224, 48), botCol = Color3.fromRGB(18, 174, 34), lipCol = Color3.fromRGB(10, 102, 20), advance = 72, yOffset = -2, glint = true },
	{ char = " ", w = 28, h = 98, textSize = 86, rot = 0, topCol = Color3.new(1, 1, 1), midCol = Color3.new(1, 1, 1), botCol = Color3.new(1, 1, 1), lipCol = Color3.new(0, 0, 0), advance = 26, yOffset = 0, glint = false },
	{ char = "A", w = 88, h = 98, textSize = 86, rot = -8, topCol = Color3.fromRGB(128, 246, 255), midCol = Color3.fromRGB(28, 184, 255), botCol = Color3.fromRGB(0, 128, 242), lipCol = Color3.fromRGB(0, 68, 146), advance = 76, yOffset = 1, glint = true },
}

local row2Specs: { LetterSpec } = {
	{ char = "D", w = 110, h = 124, textSize = 112, rot = -5, topCol = Color3.fromRGB(122, 186, 255), midCol = Color3.fromRGB(46, 122, 255), botCol = Color3.fromRGB(22, 74, 232), lipCol = Color3.fromRGB(11, 38, 138), advance = 92, yOffset = 2, glint = true },
	{ char = "R", w = 108, h = 124, textSize = 112, rot = 4, topCol = Color3.fromRGB(216, 142, 255), midCol = Color3.fromRGB(156, 68, 255), botCol = Color3.fromRGB(112, 32, 222), lipCol = Color3.fromRGB(60, 14, 132), advance = 92, yOffset = -3, glint = false },
	{ char = "I", w = 68, h = 124, textSize = 112, rot = -4, topCol = Color3.fromRGB(255, 142, 238), midCol = Color3.fromRGB(255, 58, 194), botCol = Color3.fromRGB(212, 22, 146), lipCol = Color3.fromRGB(122, 10, 84), advance = 58, yOffset = 2, glint = true },
	{ char = "L", w = 98, h = 124, textSize = 112, rot = 5, topCol = Color3.fromRGB(255, 134, 96), midCol = Color3.fromRGB(255, 62, 42), botCol = Color3.fromRGB(224, 22, 22), lipCol = Color3.fromRGB(132, 10, 10), advance = 82, yOffset = -2, glint = false },
	{ char = "L", w = 98, h = 124, textSize = 112, rot = -5, topCol = Color3.fromRGB(255, 246, 102), midCol = Color3.fromRGB(255, 194, 18), botCol = Color3.fromRGB(244, 138, 0), lipCol = Color3.fromRGB(144, 78, 0), advance = 84, yOffset = 3, glint = true },
	{ char = "!", w = 74, h = 132, textSize = 122, rot = 12, topCol = Color3.fromRGB(116, 255, 184), midCol = Color3.fromRGB(24, 228, 128), botCol = Color3.fromRGB(0, 174, 86), lipCol = Color3.fromRGB(0, 98, 48), advance = 62, yOffset = -4, glint = true },
}

type AnimatedLetter = {
	container: Frame,
	scale: UIScale,
	basePos: UDim2,
	baseRot: number,
	waveIndex: number,
}
local animatedLetters: { AnimatedLetter } = {}

local function makeGfxLetter(parent: Frame, spec: LetterSpec, xCenter: number, yCenter: number, zBase: number, waveIdx: number)
	if spec.char == " " then
		return
	end

	local container = Instance.new("Frame")
	container.Name = "Char_" .. spec.char
	container.Size = UDim2.fromOffset(spec.w, spec.h)
	container.Position = UDim2.fromOffset(xCenter, yCenter + spec.yOffset)
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Rotation = spec.rot
	container.BackgroundTransparency = 1
	container.ClipsDescendants = false
	container.ZIndex = zBase
	container.Parent = parent

	local cScale = Instance.new("UIScale")
	cScale.Scale = 0.01
	cScale.Parent = container

	-- Layer 1: Deep Cast Drop Shadow
	local shadow = Instance.new("TextLabel")
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.Position = UDim2.fromOffset(6, 9)
	shadow.BackgroundTransparency = 1
	shadow.FontFace = FONT_HEAVY
	shadow.Text = spec.char
	shadow.TextSize = spec.textSize
	shadow.TextColor3 = Color3.fromRGB(8, 18, 42)
	shadow.TextTransparency = 0.48
	shadow.ZIndex = zBase
	shadow.Parent = container
	local sStroke = Instance.new("UIStroke")
	sStroke.Thickness = 5
	sStroke.Color = TEXT_STROKE_INK
	sStroke.Transparency = 0.55
	sStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	sStroke.LineJoinMode = Enum.LineJoinMode.Round
	sStroke.Parent = shadow

	-- Layer 2: 3D Extruded Plastic Lip
	local lip = Instance.new("TextLabel")
	lip.Size = UDim2.fromScale(1, 1)
	lip.Position = UDim2.fromOffset(3, 5)
	lip.BackgroundTransparency = 1
	lip.FontFace = FONT_HEAVY
	lip.Text = spec.char
	lip.TextSize = spec.textSize
	lip.TextColor3 = spec.lipCol
	lip.ZIndex = zBase + 1
	lip.Parent = container
	local lStroke = Instance.new("UIStroke")
	lStroke.Thickness = 5.5
	lStroke.Color = TEXT_STROKE_INK
	lStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	lStroke.LineJoinMode = Enum.LineJoinMode.Round
	lStroke.Parent = lip

	-- Layer 3: Vibrant Rainbow Face
	local face = Instance.new("TextLabel")
	face.Size = UDim2.fromScale(1, 1)
	face.Position = UDim2.fromOffset(0, 0)
	face.BackgroundTransparency = 1
	face.FontFace = FONT_HEAVY
	face.Text = spec.char
	face.TextSize = spec.textSize
	face.TextColor3 = Color3.new(1, 1, 1)
	face.ZIndex = zBase + 2
	face.Parent = container
	local fStroke = Instance.new("UIStroke")
	fStroke.Thickness = 4.8
	fStroke.Color = TEXT_STROKE_INK
	fStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	fStroke.LineJoinMode = Enum.LineJoinMode.Round
	fStroke.Parent = face

	local fGrad = Instance.new("UIGradient")
	fGrad.Rotation = 90
	fGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, spec.topCol),
		ColorSequenceKeypoint.new(0.52, spec.midCol),
		ColorSequenceKeypoint.new(1.0, spec.botCol),
	})
	fGrad.Parent = face

	-- Layer 4: Top Specular Glint
	if spec.glint then
		local glint = Instance.new("Frame")
		glint.Size = UDim2.fromOffset(math.round(spec.w * 0.22), math.round(spec.h * 0.09))
		glint.Position = UDim2.fromScale(0.32, 0.20)
		glint.AnchorPoint = Vector2.new(0.5, 0.5)
		glint.Rotation = -22
		glint.BackgroundColor3 = Color3.new(1, 1, 1)
		glint.BackgroundTransparency = 0.34
		glint.BorderSizePixel = 0
		glint.ZIndex = zBase + 3
		glint.Parent = container
		addCorner(glint, 1, 0)
	end

	table.insert(animatedLetters, {
		container = container,
		scale = cScale,
		basePos = container.Position,
		baseRot = spec.rot,
		waveIndex = waveIdx,
	})
end

local function layoutWordRow(specs: { LetterSpec }, yCenter: number, startWaveIdx: number): number
	local totalAdvance = 0
	for _, s in ipairs(specs) do
		totalAdvance += s.advance
	end
	local cursorX = 460 - totalAdvance * 0.5
	local wIdx = startWaveIdx
	for i, s in ipairs(specs) do
		local xCenter = cursorX + s.advance * 0.5
		local z = 20 + (i % 2 == 1 and 4 or 0)
		makeGfxLetter(heroGroup, s, xCenter, yCenter, z, wIdx)
		cursorX += s.advance
		if s.char ~= " " then
			wIdx += 1
		end
	end
	return wIdx
end

local nextWave = layoutWordRow(row1Specs, 244, 1)
layoutWordRow(row2Specs, 348, nextWave)

-- Staggered Back.Out elastic pop-in for every letter
for i, item in ipairs(animatedLetters) do
	task.delay(0.06 + (i - 1) * 0.045, function()
		if isClosed or not item.scale.Parent then
			return
		end
		TweenService:Create(
			item.scale,
			TweenInfo.new(0.46, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
	end)
end

-- Twinkling 4-Point Sparkles around Wordmark
type SparkleItem = { img: ImageLabel, baseSize: number, phase: number, speed: number }
local sparkles: { SparkleItem } = {}
local sparkleCoords = {
	{ x = 228, y = 200, size = 28, phase = 0.0 },
	{ x = 685, y = 196, size = 32, phase = 1.2 },
	{ x = 164, y = 330, size = 34, phase = 2.3 },
	{ x = 758, y = 324, size = 36, phase = 0.7 },
	{ x = 350, y = 92, size = 26, phase = 3.1 },
	{ x = 572, y = 86, size = 28, phase = 4.0 },
	{ x = 250, y = 398, size = 24, phase = 1.9 },
	{ x = 668, y = 396, size = 26, phase = 2.8 },
}
for i, sc in ipairs(sparkleCoords) do
	local sp = Instance.new("ImageLabel")
	sp.Name = "Sparkle" .. tostring(i)
	sp.Size = UDim2.fromOffset(sc.size, sc.size)
	sp.Position = UDim2.fromOffset(sc.x, sc.y)
	sp.AnchorPoint = Vector2.new(0.5, 0.5)
	sp.BackgroundTransparency = 1
	sp.Image = SPARKLE_TEXTURE_ID
	sp.ImageColor3 = if i % 2 == 0 then Color3.fromRGB(255, 248, 128) else Color3.new(1, 1, 1)
	sp.ZIndex = 32
	sp.Parent = heroGroup
	table.insert(sparkles, {
		img = sp,
		baseSize = sc.size,
		phase = sc.phase,
		speed = 2.6 + (i % 3) * 0.6,
	})
end

-- Classic Stud Subtitle Ribbon
local ribbonLip = Instance.new("Frame")
ribbonLip.Name = "SubtitleRibbonLip"
ribbonLip.Size = UDim2.fromOffset(500, 44)
ribbonLip.Position = UDim2.fromOffset(460, 444)
ribbonLip.AnchorPoint = Vector2.new(0.5, 0.5)
ribbonLip.BackgroundColor3 = Color3.fromRGB(218, 134, 8)
ribbonLip.BorderSizePixel = 0
ribbonLip.ZIndex = 24
ribbonLip.Parent = heroGroup
addCorner(ribbonLip, 1, 0)
addStroke(ribbonLip, 3.5, Color3.new(0, 0, 0))

local ribbon = Instance.new("Frame")
ribbon.Name = "SubtitleRibbon"
ribbon.Size = UDim2.fromOffset(500, 44)
ribbon.Position = UDim2.fromOffset(460, 438)
ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
ribbon.BackgroundColor3 = Color3.new(1, 1, 1)
ribbon.BorderSizePixel = 0
ribbon.ClipsDescendants = true
ribbon.ZIndex = 25
ribbon.Parent = heroGroup
addCorner(ribbon, 1, 0)
addStroke(ribbon, 3.5, Color3.new(0, 0, 0))

local ribGrad = Instance.new("UIGradient")
ribGrad.Rotation = 90
ribGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 236, 178)),
})
ribGrad.Parent = ribbon

local ribStud = Instance.new("ImageLabel")
ribStud.Size = UDim2.fromScale(1, 1)
ribStud.BackgroundTransparency = 1
ribStud.Image = STUD_TEXTURE_ID
ribStud.ImageColor3 = Color3.fromRGB(255, 200, 92)
ribStud.ImageTransparency = 0.84
ribStud.ScaleType = Enum.ScaleType.Tile
ribStud.TileSize = UDim2.fromOffset(36, 36)
ribStud.ZIndex = 26
ribStud.Parent = ribbon

local ribText = Instance.new("TextLabel")
ribText.Size = UDim2.fromScale(1, 1)
ribText.BackgroundTransparency = 1
ribText.FontFace = FONT_HEAVY
ribText.Text = "★   DIG DEEP  •  FIND RARE TREASURES!   ★"
ribText.TextSize = 21
ribText.TextColor3 = Color3.fromRGB(18, 48, 108)
ribText.ZIndex = 27
ribText.Parent = ribbon

-- ============================================================================
-- 5. BOTTOM FUNCTIONAL LOADING DOCK
-- ============================================================================
local dock = Instance.new("Frame")
dock.Name = "LoadingDock"
dock.Size = UDim2.fromOffset(600, 126)
dock.Position = UDim2.fromOffset(540, 566)
dock.AnchorPoint = Vector2.new(0.5, 0.5)
dock.BackgroundTransparency = 1
dock.ClipsDescendants = false
dock.ZIndex = 30
dock.Parent = stage

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "StatusLabel"
statusLabel.Size = UDim2.fromOffset(440, 30)
statusLabel.Position = UDim2.fromOffset(6, 0)
statusLabel.BackgroundTransparency = 1
statusLabel.FontFace = FONT_HEAVY
statusLabel.Text = "Connecting to Drop a Drill!..."
statusLabel.TextSize = 20
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.TextColor3 = Color3.new(1, 1, 1)
statusLabel.ZIndex = 31
statusLabel.Parent = dock
addStroke(statusLabel, 2.8, TEXT_STROKE_INK, 0, Enum.ApplyStrokeMode.Contextual)

local pctLabel = Instance.new("TextLabel")
pctLabel.Name = "PercentLabel"
pctLabel.Size = UDim2.fromOffset(140, 32)
pctLabel.Position = UDim2.fromOffset(594, 0)
pctLabel.AnchorPoint = Vector2.new(1, 0)
pctLabel.BackgroundTransparency = 1
pctLabel.FontFace = FONT_HEAVY
pctLabel.Text = "0%"
pctLabel.TextSize = 26
pctLabel.TextXAlignment = Enum.TextXAlignment.Right
pctLabel.TextColor3 = Color3.fromRGB(255, 233, 59)
pctLabel.ZIndex = 31
pctLabel.Parent = dock
addStroke(pctLabel, 3.2, TEXT_STROKE_INK, 0, Enum.ApplyStrokeMode.Contextual)

-- Chunky Classic Stud Progress Bar
local barLip = Instance.new("Frame")
barLip.Name = "BarLip"
barLip.Size = UDim2.fromOffset(600, 38)
barLip.Position = UDim2.fromOffset(0, 39)
barLip.BackgroundColor3 = Color3.fromRGB(9, 21, 46)
barLip.BorderSizePixel = 0
barLip.ZIndex = 30
barLip.Parent = dock
addCorner(barLip, 0, 12)
addStroke(barLip, 4, Color3.new(0, 0, 0))

local barTrack = Instance.new("Frame")
barTrack.Name = "BarTrack"
barTrack.Size = UDim2.fromOffset(600, 38)
barTrack.Position = UDim2.fromOffset(0, 33)
barTrack.BackgroundColor3 = Color3.fromRGB(18, 42, 78)
barTrack.BorderSizePixel = 0
barTrack.ClipsDescendants = true
barTrack.ZIndex = 31
barTrack.Parent = dock
addCorner(barTrack, 0, 12)
addStroke(barTrack, 4, Color3.new(0, 0, 0))

local barFill = Instance.new("Frame")
barFill.Name = "BarFill"
barFill.Size = UDim2.fromScale(0.02, 1)
barFill.Position = UDim2.fromScale(0, 0)
barFill.BackgroundColor3 = Color3.new(1, 1, 1)
barFill.BorderSizePixel = 0
barFill.ClipsDescendants = true
barFill.ZIndex = 32
barFill.Parent = barTrack
addCorner(barFill, 0, 10)

local fillGrad = Instance.new("UIGradient")
fillGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(54, 242, 72)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(196, 255, 58)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 214, 28)),
})
fillGrad.Parent = barFill

local fillStuds = Instance.new("ImageLabel")
fillStuds.Name = "FillStuds"
fillStuds.Size = UDim2.new(0, 680, 1, 0)
fillStuds.Position = UDim2.fromOffset(0, 0)
fillStuds.BackgroundTransparency = 1
fillStuds.Image = STUD_TEXTURE_ID
fillStuds.ImageColor3 = Color3.new(1, 1, 1)
fillStuds.ImageTransparency = 0.68
fillStuds.ScaleType = Enum.ScaleType.Tile
fillStuds.TileSize = UDim2.fromOffset(38, 38)
fillStuds.ZIndex = 33
fillStuds.Parent = barFill

local fillGloss = Instance.new("Frame")
fillGloss.Size = UDim2.new(1, 0, 0.38, 0)
fillGloss.Position = UDim2.fromScale(0, 0.06)
fillGloss.BackgroundColor3 = Color3.new(1, 1, 1)
fillGloss.BackgroundTransparency = 0.58
fillGloss.BorderSizePixel = 0
fillGloss.ZIndex = 34
fillGloss.Parent = barFill

-- Spinning Golden Star-Sparkle Marker riding the leading edge of barFill
local edgeStar = Instance.new("ImageLabel")
edgeStar.Name = "LeadingSparkle"
edgeStar.Size = UDim2.fromOffset(38, 38)
edgeStar.Position = UDim2.fromScale(0.02, 0.5)
edgeStar.AnchorPoint = Vector2.new(0.5, 0.5)
edgeStar.BackgroundTransparency = 1
edgeStar.Image = SPARKLE_TEXTURE_ID
edgeStar.ImageColor3 = Color3.fromRGB(255, 248, 128)
edgeStar.ZIndex = 36
edgeStar.Parent = barTrack

-- Rotating Helpful Tips Pill (centered across dock)
local tipPill = Instance.new("Frame")
tipPill.Name = "TipPill"
tipPill.Size = UDim2.fromOffset(580, 34)
tipPill.Position = UDim2.fromOffset(10, 86)
tipPill.BackgroundColor3 = Color3.fromRGB(11, 36, 78)
tipPill.BackgroundTransparency = 0.36
tipPill.BorderSizePixel = 0
tipPill.ZIndex = 31
tipPill.Parent = dock
addCorner(tipPill, 1, 0)
addStroke(tipPill, 2, Color3.fromRGB(118, 224, 255), 0.45)

local tipLabel = Instance.new("TextLabel")
tipLabel.Name = "TipLabel"
tipLabel.Size = UDim2.new(1, -24, 1, 0)
tipLabel.Position = UDim2.fromScale(0.5, 0.5)
tipLabel.AnchorPoint = Vector2.new(0.5, 0.5)
tipLabel.BackgroundTransparency = 1
tipLabel.FontFace = FONT_EXTRABOLD
tipLabel.Text = "TIP: Upgrade your Drill Bits in the Shop to dig deeper strata!"
tipLabel.TextSize = 15
tipLabel.TextColor3 = Color3.new(1, 1, 1)
tipLabel.TextTruncate = Enum.TextTruncate.AtEnd
tipLabel.ZIndex = 32
tipLabel.Parent = tipPill
addStroke(tipLabel, 2.0, TEXT_STROKE_INK, 0.1, Enum.ApplyStrokeMode.Contextual)

-- Juicy Classic-Stud "PLAY!" Button (Revealed when loading hits 100%)
local playContainer = Instance.new("Frame")
playContainer.Name = "PlayButtonContainer"
playContainer.Size = UDim2.fromOffset(296, 76)
playContainer.Position = UDim2.fromOffset(300, 38)
playContainer.AnchorPoint = Vector2.new(0.5, 0.5)
playContainer.BackgroundTransparency = 1
playContainer.ClipsDescendants = false
playContainer.Visible = false
playContainer.ZIndex = 38
playContainer.Parent = dock

local playScale = Instance.new("UIScale")
playScale.Scale = 0.01
playScale.Parent = playContainer

local playLip = Instance.new("Frame")
playLip.Name = "PlayLip"
playLip.Size = UDim2.fromOffset(296, 68)
playLip.Position = UDim2.fromOffset(0, 8)
playLip.BackgroundColor3 = Color3.fromRGB(11, 110, 24)
playLip.BorderSizePixel = 0
playLip.ZIndex = 38
playLip.Parent = playContainer
addCorner(playLip, 0, 16)
addStroke(playLip, 4.5, Color3.new(0, 0, 0))

local playBtn = Instance.new("TextButton")
playBtn.Name = "PlayButton"
playBtn.Size = UDim2.fromOffset(296, 68)
playBtn.Position = UDim2.fromOffset(0, 0)
playBtn.BackgroundColor3 = Color3.new(1, 1, 1)
playBtn.BorderSizePixel = 0
playBtn.Text = ""
playBtn.AutoButtonColor = false
playBtn.ClipsDescendants = true
playBtn.ZIndex = 39
playBtn.Parent = playContainer
addCorner(playBtn, 0, 16)
addStroke(playBtn, 4.5, Color3.new(0, 0, 0))

local playGrad = Instance.new("UIGradient")
playGrad.Rotation = 90
playGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromRGB(158, 255, 69)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(36, 207, 48)),
	ColorSequenceKeypoint.new(1.0, Color3.fromRGB(18, 168, 36)),
})
playGrad.Parent = playBtn

local playStuds = Instance.new("ImageLabel")
playStuds.Size = UDim2.fromScale(1, 1)
playStuds.BackgroundTransparency = 1
playStuds.Image = STUD_TEXTURE_ID
playStuds.ImageTransparency = 0.72
playStuds.ScaleType = Enum.ScaleType.Tile
playStuds.TileSize = UDim2.fromOffset(36, 36)
playStuds.ZIndex = 40
playStuds.Parent = playBtn

local playGloss = Instance.new("Frame")
playGloss.Size = UDim2.new(0.92, 0, 0.36, 0)
playGloss.Position = UDim2.fromScale(0.5, 0.08)
playGloss.AnchorPoint = Vector2.new(0.5, 0)
playGloss.BackgroundColor3 = Color3.new(1, 1, 1)
playGloss.BackgroundTransparency = 0.60
playGloss.BorderSizePixel = 0
playGloss.ZIndex = 41
playGloss.Parent = playBtn
addCorner(playGloss, 1, 0)

local playTextShadow = Instance.new("TextLabel")
playTextShadow.Size = UDim2.fromScale(1, 1)
playTextShadow.Position = UDim2.fromOffset(3, 5)
playTextShadow.BackgroundTransparency = 1
playTextShadow.FontFace = FONT_HEAVY
playTextShadow.Text = "PLAY!"
playTextShadow.TextSize = 44
playTextShadow.TextColor3 = Color3.fromRGB(8, 56, 16)
playTextShadow.TextTransparency = 0.35
playTextShadow.ZIndex = 42
playTextShadow.Parent = playBtn

local playTextLabel = Instance.new("TextLabel")
playTextLabel.Name = "PlayTextLabel"
playTextLabel.Size = UDim2.fromScale(1, 1)
playTextLabel.Position = UDim2.fromOffset(0, 1)
playTextLabel.BackgroundTransparency = 1
playTextLabel.FontFace = FONT_HEAVY
playTextLabel.Text = "PLAY!"
playTextLabel.TextSize = 44
playTextLabel.TextColor3 = Color3.new(1, 1, 1)
playTextLabel.ZIndex = 43
playTextLabel.Parent = playBtn
addStroke(playTextLabel, 4.5, TEXT_STROKE_INK, 0, Enum.ApplyStrokeMode.Contextual)

playBtn.MouseEnter:Connect(function()
	if not playButtonReady or playClicked then
		return
	end
	isPlayHovered = true
	TweenService:Create(playScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.06 }):Play()
	TweenService:Create(playBtn, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, -2) }):Play()
end)

playBtn.MouseLeave:Connect(function()
	isPlayHovered = false
	isPlayPressed = false
	if not playButtonReady or playClicked then
		return
	end
	TweenService:Create(playScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	TweenService:Create(playBtn, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
end)

playBtn.MouseButton1Down:Connect(function()
	if not playButtonReady or playClicked then
		return
	end
	isPlayPressed = true
	TweenService:Create(playScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.94 }):Play()
	TweenService:Create(playBtn, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 4) }):Play()
end)

playBtn.MouseButton1Up:Connect(function()
	isPlayPressed = false
	if not playButtonReady or playClicked then
		return
	end
	TweenService:Create(playBtn, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
end)

playBtn.Activated:Connect(function()
	if not playButtonReady or playClicked then
		return
	end
	playClicked = true
end)

-- ============================================================================
-- 6. TOP-RIGHT MUSIC TOGGLE BUTTON
-- ============================================================================
local muteLip = Instance.new("Frame")
muteLip.Name = "MuteLip"
muteLip.Size = UDim2.fromOffset(146, 46)
muteLip.Position = UDim2.fromOffset(12, 10)
muteLip.BackgroundColor3 = Color3.fromRGB(168, 80, 0)
muteLip.BorderSizePixel = 0
muteLip.ZIndex = 50
muteLip.Parent = topRightHolder
addCorner(muteLip, 0, 12)
addStroke(muteLip, 3.5, Color3.new(0, 0, 0))

local muteBtn = Instance.new("TextButton")
muteBtn.Name = "MusicToggleButton"
muteBtn.Size = UDim2.fromOffset(146, 46)
muteBtn.Position = UDim2.fromOffset(12, 5)
muteBtn.BackgroundColor3 = Color3.new(1, 1, 1)
muteBtn.BorderSizePixel = 0
muteBtn.FontFace = FONT_HEAVY
muteBtn.Text = if isMuted then "🔇 MUTED" else "🔊 MUSIC"
muteBtn.TextSize = 19
muteBtn.TextColor3 = Color3.new(1, 1, 1)
muteBtn.AutoButtonColor = false
muteBtn.ClipsDescendants = true
muteBtn.ZIndex = 51
muteBtn.Parent = topRightHolder
addCorner(muteBtn, 0, 12)
addStroke(muteBtn, 3.5, Color3.new(0, 0, 0))

local muteGrad = Instance.new("UIGradient")
muteGrad.Rotation = 90
muteGrad.Color = ColorSequence.new(Color3.fromRGB(255, 228, 76), Color3.fromRGB(255, 150, 20))
muteGrad.Parent = muteBtn

local muteStud = Instance.new("ImageLabel")
muteStud.Size = UDim2.fromScale(1, 1)
muteStud.BackgroundTransparency = 1
muteStud.Image = STUD_TEXTURE_ID
muteStud.ImageTransparency = 0.78
muteStud.ScaleType = Enum.ScaleType.Tile
muteStud.TileSize = UDim2.fromOffset(32, 32)
muteStud.ZIndex = 52
muteStud.Parent = muteBtn

local muteTextLabel = Instance.new("TextLabel")
muteTextLabel.Size = UDim2.fromScale(1, 1)
muteTextLabel.BackgroundTransparency = 1
muteTextLabel.FontFace = FONT_HEAVY
muteTextLabel.Text = if isMuted then "✕ MUTED" else "♪ MUSIC"
muteTextLabel.TextSize = 20
muteTextLabel.TextColor3 = Color3.new(1, 1, 1)
muteTextLabel.ZIndex = 53
muteTextLabel.Parent = muteBtn
addStroke(muteTextLabel, 2.6, TEXT_STROKE_INK, 0, Enum.ApplyStrokeMode.Contextual)
muteBtn.Text = ""

local function applyMuteVisuals()
	muteTextLabel.Text = if isMuted then "✕ MUTED" else "♪ MUSIC"
	if isMuted then
		muteGrad.Color = ColorSequence.new(Color3.fromRGB(196, 204, 218), Color3.fromRGB(122, 130, 146))
		muteLip.BackgroundColor3 = Color3.fromRGB(72, 78, 92)
	else
		muteGrad.Color = ColorSequence.new(Color3.fromRGB(255, 228, 76), Color3.fromRGB(255, 150, 20))
		muteLip.BackgroundColor3 = Color3.fromRGB(168, 80, 0)
	end
end
applyMuteVisuals()

muteBtn.MouseButton1Click:Connect(function()
	isMuted = not isMuted
	SoundService:SetAttribute("MusicMuted", isMuted)
	if activeFadeTween then
		activeFadeTween:Cancel()
		activeFadeTween = nil
	end
	if activeMusicSound and activeMusicSound.Parent then
		activeMusicSound:SetAttribute("LoadingFadeActive", false)
		local s = SoundService:GetAttribute("MusicVolumeScale")
		local scale = if type(s) == "number" then s else 1.0
		activeMusicSound.Volume = if isMuted then 0 else math.clamp(LOADING_MUSIC_VOLUME * scale, 0, 1)
	end
	applyMuteVisuals()
	if not isMuted then
		playUiSfx(SFX_CLICK, 0.36, 1.15)
	end
end)

-- ============================================================================
-- 7. RENDERSTEPPED ANIMATION LOOP
-- ============================================================================
local startTime = os.clock()
local targetProgress = 0.08
local visualProgress = 0.02

local renderConn = RunService.RenderStepped:Connect(function(dt: number)
	if isClosed then
		return
	end
	local t = os.clock() - startTime

	-- Smoothly chase targetProgress
	visualProgress += (targetProgress - visualProgress) * math.clamp(dt * 7.5, 0, 1)
	local clamped = math.clamp(visualProgress, 0.02, 1)
	barFill.Size = UDim2.fromScale(clamped, 1)
	edgeStar.Position = UDim2.fromScale(math.clamp(clamped, 0.02, 0.99), 0.5)
	edgeStar.Rotation = (t * 95) % 360
	pctLabel.Text = string.format("%d%%", math.round(clamped * 100))

	-- Scroll progress bar stud texture smoothly rightward
	local barOffset = (t * 48) % 38
	fillStuds.Position = UDim2.fromOffset(-38 + barOffset, 0)

	-- Subtle living pulse on PLAY! button when ready and idle
	if playButtonReady and not playClicked and not isPlayHovered and not isPlayPressed then
		playScale.Scale = 1.0 + math.sin(t * 3.8) * 0.03
	end

	-- Rotate sunburst & medallion ring
	sunburstHub.Rotation = (t * 7) % 360
	medallionRing.Rotation = -(t * 22) % 360

	-- Scroll background classic stud pattern diagonally
	local ox = (t * 18) % 72
	local oy = (t * 14) % 72
	studScroller.Position = UDim2.fromOffset(-72 + ox, -72 + oy)

	-- Animate clouds & floating classic toy bricks
	for _, b in ipairs(bobItems) do
		local dy = math.sin(t * b.speed + b.phase) * b.ampY
		b.frame.Position = UDim2.new(
			b.basePos.X.Scale,
			b.basePos.X.Offset,
			b.basePos.Y.Scale,
			b.basePos.Y.Offset + dy
		)
		if b.ampRot ~= 0 then
			b.frame.Rotation = b.baseRot + math.cos(t * b.speed * 0.8 + b.phase) * b.ampRot
		end
	end

	-- Living wave bob on rainbow letters
	for _, al in ipairs(animatedLetters) do
		local waveY = math.sin(t * 3.1 - al.waveIndex * 0.45) * 3.2
		al.container.Position = UDim2.fromOffset(al.basePos.X.Offset, al.basePos.Y.Offset + waveY)
	end

	-- Twinkle sparkles
	for _, sp in ipairs(sparkles) do
		local pulse = 0.5 + 0.5 * math.sin(t * sp.speed + sp.phase)
		local sz = math.round(sp.baseSize * (0.55 + 0.60 * pulse))
		sp.img.Size = UDim2.fromOffset(sz, sz)
		sp.img.ImageTransparency = 0.08 + (1 - pulse) * 0.65
		sp.img.Rotation = (t * 38 + sp.phase * 45) % 360
	end

	-- Spin 3D Classic Stud Drill + Orbiting Bricks inside ViewportFrame
	local hoverY = math.sin(t * 2.4) * 0.14
	local drillBaseCF = CFrame.new(0, hoverY, 0)
		* CFrame.Angles(0.18, 0, -0.32)
		* CFrame.Angles(0, t * 2.35, 0)
	for _, dp in ipairs(drillPartOffsets) do
		dp.part.CFrame = drillBaseCF * dp.localCF
	end
	for _, ob in ipairs(orbitBricks) do
		local ang = t * 1.85 + ob.angleOffset
		local ox3 = math.cos(ang) * ob.radius
		local oz3 = math.sin(ang) * ob.radius
		local oy3 = ob.yOffset + math.sin(t * 2.8 + ob.angleOffset) * 0.18 + hoverY
		ob.part.CFrame = CFrame.new(ox3, oy3, oz3) * CFrame.Angles(t * 1.4, ang, t * 0.9)
	end
end)

-- Tips rotation loop
local tips = {
	"TIP: Upgrade your Drill Bits in the Shop to dig deeper strata!",
	"TIP: Train your Power on Boulders before launching a big drop!",
	"TIP: Place rare Fossils & Crystals in your Museum for passive $Cash!",
	"TIP: Watch out for rare Golden, Crystal & Void Mutations!",
	"TIP: Reach Depth Milestones to unlock permanent Luck bonuses!",
}
task.spawn(function()
	local idx = 1
	while not isClosed do
		task.wait(2.2)
		if isClosed then
			break
		end
		idx = (idx % #tips) + 1
		local fadeOut = TweenService:Create(tipLabel, TweenInfo.new(0.22), { TextTransparency = 1 })
		fadeOut:Play()
		fadeOut.Completed:Wait()
		if isClosed then
			break
		end
		tipLabel.Text = tips[idx]
		TweenService:Create(tipLabel, TweenInfo.new(0.26), { TextTransparency = 0 }):Play()
	end
end)

-- ============================================================================
-- 8. REAL ASSET PRELOAD PIPELINE & SMOOTH EXIT TRANSITION
-- ============================================================================
task.spawn(function()
	-- Phase 1: Wait for game data model loaded
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	targetProgress = 0.25
	statusLabel.Text = "Polishing classic studs..."

	-- Phase 2: Collect real preload targets
	local readyChimePreload = Instance.new("Sound")
	readyChimePreload.SoundId = SFX_READY_CHIME
	local preloadList: { any } = { STUD_TEXTURE_ID, SPARKLE_TEXTURE_ID, readyChimePreload }
	local bgmFolder = SoundService:FindFirstChild("BackgroundMusic")
	if bgmFolder then
		for _, child in ipairs(bgmFolder:GetChildren()) do
			table.insert(preloadList, child)
		end
	end
	local sfxFolder = SoundService:FindFirstChild("SFX")
	if sfxFolder then
		for _, child in ipairs(sfxFolder:GetChildren()) do
			table.insert(preloadList, child)
		end
	end
	local findModels = ReplicatedStorage:FindFirstChild("FindModels")
	if findModels then
		local count = 0
		for _, m in ipairs(findModels:GetChildren()) do
			count += 1
			if count <= 20 then
				table.insert(preloadList, m)
			else
				break
			end
		end
	end
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	if sharedFolder then
		for _, mod in ipairs(sharedFolder:GetChildren()) do
			table.insert(preloadList, mod)
		end
	end

	local totalAssets = math.max(1, #preloadList)
	local loadedAssets = 0
	local preloadDone = false

	local statusStages = {
		"Tuning joyful soundtrack...",
		"Preloading fossils & treasures...",
		"Warming up the drill rig...",
	}

	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(preloadList, function()
				loadedAssets += 1
				local frac = math.clamp(loadedAssets / totalAssets, 0, 1)
				if frac > 0.72 then
					statusLabel.Text = statusStages[3]
				elseif frac > 0.36 then
					statusLabel.Text = statusStages[2]
				else
					statusLabel.Text = statusStages[1]
				end
				targetProgress = math.max(targetProgress, 0.25 + frac * 0.60)
			end)
		end)
		preloadDone = true
	end)

	local preloadStart = os.clock()
	while not preloadDone and (os.clock() - preloadStart) < 4.5 do
		task.wait(0.05)
	end
	readyChimePreload:Destroy()
	targetProgress = math.max(targetProgress, 0.85)

	-- Phase 3: Wait for character + DropADrillHUD
	statusLabel.Text = "Dropping into the world..."
	local hudWaitStart = os.clock()
	while (os.clock() - hudWaitStart) < 2.5 do
		local hasChar = player.Character ~= nil
		local hasHud = playerGui:FindFirstChild("DropADrillHUD") ~= nil
		if hasChar and hasHud then
			break
		end
		task.wait(0.08)
	end
	targetProgress = math.max(targetProgress, 0.96)

	-- Phase 4: Respect minimum display duration
	while (os.clock() - startTime) < MIN_DISPLAY_SECONDS do
		task.wait(0.05)
	end

	targetProgress = 1.0
	statusLabel.Text = "Ready to Drill!"

	-- Wait briefly until visual bar reaches ~99.5%
	local finishWait = os.clock()
	while visualProgress < 0.992 and (os.clock() - finishWait) < 0.7 do
		task.wait(0.03)
	end
	task.wait(0.25)

	-- Swap progress bar smoothly for the chunky classic-stud "PLAY!" button
	local hideInfo = TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(statusLabel, hideInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(pctLabel, hideInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(barLip, hideInfo, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(barTrack, hideInfo, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(barFill, hideInfo, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(fillStuds, hideInfo, { ImageTransparency = 1 }):Play()
	TweenService:Create(fillGloss, hideInfo, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(edgeStar, hideInfo, { ImageTransparency = 1 }):Play()
	task.wait(0.22)

	statusLabel.Visible = false
	pctLabel.Visible = false
	barLip.Visible = false
	barTrack.Visible = false

	playContainer.Visible = true
	local popTween = TweenService:Create(
		playScale,
		TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1.0 }
	)
	popTween:Play()
	playUiSfx(SFX_CLICK, 0.34, 1.2)
	popTween.Completed:Wait()
	playButtonReady = true

	-- Wait until player clicks PLAY!
	while not playClicked do
		task.wait(0.03)
	end

	-- Phase 5: Turn down music 60% for gameplay & run joyful exit animation
	isClosed = true
	playUiSfx(SFX_READY_CHIME, 0.44, 1.05)
	SoundService:SetAttribute("MusicVolumeScale", INGAME_MUSIC_SCALE)

	if activeFadeTween then
		activeFadeTween:Cancel()
		activeFadeTween = nil
	end
	if activeMusicSound and activeMusicSound.Parent and not isMuted then
		activeMusicSound:SetAttribute("LoadingFadeActive", true)
		local targetInGameVol = LOADING_MUSIC_VOLUME * INGAME_MUSIC_SCALE
		local dipTween = TweenService:Create(
			activeMusicSound,
			TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Volume = targetInGameVol }
		)
		dipTween:Play()
		dipTween.Completed:Connect(function()
			if activeMusicSound and activeMusicSound.Parent then
				activeMusicSound:SetAttribute("LoadingFadeActive", false)
			end
		end)
	end
	SoundService:SetAttribute("GameEntered", true)

	TweenService:Create(
		heroScale,
		TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In),
		{ Scale = 0.05 }
	):Play()
	TweenService:Create(
		heroGroup,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = UDim2.fromOffset(540, 170) }
	):Play()
	TweenService:Create(
		dock,
		TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = UDim2.fromOffset(540, 740) }
	):Play()
	TweenService:Create(
		topRightHolder,
		TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = UDim2.new(1, -18, 0, -80) }
	):Play()

	task.wait(0.14)

	-- Fade out backdrop & remaining elements cleanly
	local fadeInfo = TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	TweenService:Create(backdrop, fadeInfo, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(studScroller, fadeInfo, { ImageTransparency = 1 }):Play()
	TweenService:Create(haloOuter, fadeInfo, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(haloInner, fadeInfo, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(drillViewport, fadeInfo, { ImageTransparency = 1 }):Play()
	for _, desc in ipairs(backdrop:GetDescendants()) do
		if desc:IsA("Frame") then
			TweenService:Create(desc, fadeInfo, { BackgroundTransparency = 1 }):Play()
		elseif desc:IsA("UIStroke") then
			TweenService:Create(desc, fadeInfo, { Transparency = 1 }):Play()
		end
	end

	task.wait(0.45)
	renderConn:Disconnect()
	camChangedConn:Disconnect()
	if vpConn then
		vpConn:Disconnect()
	end
	if screenGui.Parent then
		screenGui:Destroy()
	end
end)
