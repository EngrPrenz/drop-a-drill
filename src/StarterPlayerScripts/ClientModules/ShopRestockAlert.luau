--!strict
-- Classic-Stud "SHOP HAS RESTOCKED!" Alert Notification for Drop a Drill!
-- Plays SoundService.SFX.ShopRestockBell, animates a swinging vector shop bell,
-- shows rare item callouts, and offers a one-click shortcut to open the Bit Shop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local FontTheme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FontTheme"))

local ShopRestockAlert = {}

local STUD_TEXTURE = "rbxassetid://6372755229"
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local FALLBACK_BELL_ID = "rbxassetid://9119642864"

local player = Players.LocalPlayer
local hostGui: ScreenGui? = nil
local stageFrame: Frame? = nil
local stageScale: UIScale? = nil
local activeHolder: Frame? = nil
local activeRenderConn: RBXScriptConnection? = nil
local activeTweens: { Tween } = {}
local generation = 0

local function makeCorner(parent: GuiObject, scale: number, offset: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, offset)
	c.Parent = parent
	return c
end

local function makeStroke(
	parent: GuiObject,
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
	s.Parent = parent
	return s
end

local function updateResponsiveScale()
	if not stageScale then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	stageScale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.62, 1.12)
end

local function ensureGui(): (ScreenGui, Frame)
	if hostGui and hostGui.Parent and stageFrame and stageFrame.Parent then
		return hostGui, stageFrame
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ShopRestockAlertGui"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 45
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local stage = Instance.new("Frame")
	stage.Name = "AlertStage"
	stage.Size = UDim2.fromOffset(520, 96)
	stage.Position = UDim2.new(0.5, 0, 0, 82)
	stage.AnchorPoint = Vector2.new(0.5, 0)
	stage.BackgroundTransparency = 1
	stage.ClipsDescendants = false
	stage.ZIndex = 10
	stage.Parent = gui

	local sc = Instance.new("UIScale")
	sc.Scale = 1
	sc.Parent = stage

	hostGui = gui
	stageFrame = stage
	stageScale = sc

	updateResponsiveScale()
	local vpConn: RBXScriptConnection? = nil
	local function bindCam()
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
	bindCam()
	local camConn = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCam)
	gui.Destroying:Once(function()
		camConn:Disconnect()
		if vpConn then
			vpConn:Disconnect()
		end
	end)

	return gui, stage
end

local function clearCurrentAlert()
	for _, tw in ipairs(activeTweens) do
		tw:Cancel()
	end
	table.clear(activeTweens)
	if activeRenderConn then
		activeRenderConn:Disconnect()
		activeRenderConn = nil
	end
	if activeHolder then
		activeHolder:Destroy()
		activeHolder = nil
	end
end

local function addTween(obj: Instance, info: TweenInfo, props: { [string]: any }): Tween
	local tw = TweenService:Create(obj, info, props)
	table.insert(activeTweens, tw)
	tw:Play()
	return tw
end

local function playBellSound()
	if SoundService:GetAttribute("SfxMuted") == true then
		return
	end
	local sfxScale = SoundService:GetAttribute("SfxVolumeScale")
	if type(sfxScale) == "number" and sfxScale <= 0.005 then
		return
	end
	local sfxFolder = SoundService:FindFirstChild("SFX")
	local template = sfxFolder and sfxFolder:FindFirstChild("ShopRestockBell")
	local sound: Sound
	if template and template:IsA("Sound") and template.SoundId ~= "" then
		sound = template:Clone()
	else
		sound = Instance.new("Sound")
		sound.SoundId = FALLBACK_BELL_ID
		sound.Volume = 0.52
		sound.PlaybackSpeed = 1.05
	end
	local sfxGroup = SoundService:FindFirstChild("SFXSoundGroup")
	if sfxGroup and sfxGroup:IsA("SoundGroup") then
		sound.SoundGroup = sfxGroup
	else
		local scale = if type(sfxScale) == "number" then math.clamp(sfxScale, 0, 1) else 1.0
		sound.Volume = sound.Volume * scale
	end
	sound.Looped = false
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Connect(function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
	task.delay(6.5, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local function buildVectorBell(parent: Frame, zBase: number): Frame
	local pivot = Instance.new("Frame")
	pivot.Name = "BellPivot"
	pivot.Size = UDim2.fromOffset(30, 32)
	pivot.Position = UDim2.fromScale(0.5, 0.5)
	pivot.AnchorPoint = Vector2.new(0.5, 0.5)
	pivot.BackgroundTransparency = 1
	pivot.ZIndex = zBase
	pivot.Parent = parent

	-- Top loop knob
	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(7, 7)
	knob.Position = UDim2.fromScale(0.5, 0.14)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = Color3.fromRGB(255, 248, 170)
	knob.BorderSizePixel = 0
	knob.ZIndex = zBase + 1
	knob.Parent = pivot
	makeCorner(knob, 1, 0)
	makeStroke(knob, 2, Color3.new(0, 0, 0))

	-- Clapper ball peeking under rim
	local clapper = Instance.new("Frame")
	clapper.Size = UDim2.fromOffset(8, 8)
	clapper.Position = UDim2.fromScale(0.5, 0.84)
	clapper.AnchorPoint = Vector2.new(0.5, 0.5)
	clapper.BackgroundColor3 = Color3.fromRGB(235, 118, 12)
	clapper.BorderSizePixel = 0
	clapper.ZIndex = zBase + 1
	clapper.Parent = pivot
	makeCorner(clapper, 1, 0)
	makeStroke(clapper, 2, Color3.new(0, 0, 0))

	-- Upper bell dome
	local dome = Instance.new("Frame")
	dome.Size = UDim2.fromOffset(18, 18)
	dome.Position = UDim2.fromScale(0.5, 0.44)
	dome.AnchorPoint = Vector2.new(0.5, 0.5)
	dome.BackgroundColor3 = Color3.new(1, 1, 1)
	dome.BorderSizePixel = 0
	dome.ZIndex = zBase + 2
	dome.Parent = pivot
	makeCorner(dome, 0.45, 0)
	makeStroke(dome, 2.2, Color3.new(0, 0, 0))
	local domeGrad = Instance.new("UIGradient")
	domeGrad.Rotation = 90
	domeGrad.Color = ColorSequence.new(Color3.fromRGB(255, 252, 210), Color3.fromRGB(255, 198, 42))
	domeGrad.Parent = dome

	-- Flared lower rim
	local rim = Instance.new("Frame")
	rim.Size = UDim2.fromOffset(25, 7)
	rim.Position = UDim2.fromScale(0.5, 0.69)
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.BackgroundColor3 = Color3.new(1, 1, 1)
	rim.BorderSizePixel = 0
	rim.ZIndex = zBase + 3
	rim.Parent = pivot
	makeCorner(rim, 1, 0)
	makeStroke(rim, 2.2, Color3.new(0, 0, 0))
	local rimGrad = Instance.new("UIGradient")
	rimGrad.Rotation = 90
	rimGrad.Color = ColorSequence.new(Color3.fromRGB(255, 245, 160), Color3.fromRGB(244, 156, 12))
	rimGrad.Parent = rim

	return pivot
end

local function dismissAlert(gen: number, stage: Frame, holder: Frame, popScale: UIScale)
	if gen ~= generation or not holder.Parent then
		return
	end
	generation += 1
	local outInfo = TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	addTween(stage, outInfo, { Position = UDim2.new(0.5, 0, 0, 56) })
	addTween(popScale, outInfo, { Scale = 0.88 })
	for _, desc in ipairs(holder:GetDescendants()) do
		if desc:IsA("TextLabel") then
			addTween(desc, outInfo, { TextTransparency = 1 })
		elseif desc:IsA("ImageLabel") then
			addTween(desc, outInfo, { ImageTransparency = 1 })
		elseif desc:IsA("UIStroke") then
			addTween(desc, outInfo, { Transparency = 1 })
		elseif desc:IsA("GuiObject") and desc.BackgroundTransparency < 1 then
			addTween(desc, outInfo, { BackgroundTransparency = 1 })
		end
	end
	task.delay(0.44, function()
		if activeHolder == holder then
			clearCurrentAlert()
		elseif holder.Parent then
			holder:Destroy()
		end
	end)
end

function ShopRestockAlert.show(featuredBitName: string?, onOpenShop: (() -> ())?)
	local playerGui = player:WaitForChild("PlayerGui")
	if SoundService:GetAttribute("GameEntered") ~= true and playerGui:FindFirstChild("DropADrillLoadingScreen") ~= nil then
		return
	end

	generation += 1
	local gen = generation
	clearCurrentAlert()

	local _, stage = ensureGui()
	stage.Position = UDim2.new(0.5, 0, 0, 42)

	local holder = Instance.new("Frame")
	holder.Name = "AlertHolder"
	holder.Size = UDim2.fromOffset(470, 76)
	holder.Position = UDim2.fromScale(0.5, 0)
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = false
	holder.ZIndex = 12
	holder.Parent = stage
	activeHolder = holder

	local popScale = Instance.new("UIScale")
	popScale.Scale = 0.72
	popScale.Parent = holder

	-- 3D Emerald Bottom Lip
	local lip = Instance.new("Frame")
	lip.Name = "AlertLip"
	lip.Size = UDim2.fromOffset(470, 70)
	lip.Position = UDim2.fromOffset(0, 6)
	lip.BackgroundColor3 = Color3.fromRGB(11, 102, 26)
	lip.BorderSizePixel = 0
	lip.ZIndex = 12
	lip.Parent = holder
	makeCorner(lip, 0, 14)
	makeStroke(lip, 3.5, Color3.new(0, 0, 0))

	-- Main Clickable Stud Card
	local alertBtn = Instance.new("TextButton")
	alertBtn.Name = "AlertButton"
	alertBtn.Size = UDim2.fromOffset(470, 70)
	alertBtn.Position = UDim2.fromOffset(0, 0)
	alertBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	alertBtn.BorderSizePixel = 0
	alertBtn.Text = ""
	alertBtn.AutoButtonColor = false
	alertBtn.ClipsDescendants = true
	alertBtn.ZIndex = 13
	alertBtn.Parent = holder
	makeCorner(alertBtn, 0, 14)
	makeStroke(alertBtn, 3.5, Color3.new(0, 0, 0))

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 90
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(132, 255, 82)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(34, 201, 56)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(15, 163, 44)),
	})
	bgGrad.Parent = alertBtn

	local studOverlay = Instance.new("ImageLabel")
	studOverlay.Size = UDim2.fromScale(1, 1)
	studOverlay.BackgroundTransparency = 1
	studOverlay.Image = STUD_TEXTURE
	studOverlay.ImageTransparency = 0.74
	studOverlay.ScaleType = Enum.ScaleType.Tile
	studOverlay.TileSize = UDim2.fromOffset(32, 32)
	studOverlay.ZIndex = 14
	studOverlay.Parent = alertBtn

	local gloss = Instance.new("Frame")
	gloss.Size = UDim2.new(0.95, 0, 0.36, 0)
	gloss.Position = UDim2.fromScale(0.5, 0.06)
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.62
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 15
	gloss.Parent = alertBtn
	makeCorner(gloss, 1, 0)

	-- Left Animated Golden Bell Crest
	local bellBadge = Instance.new("Frame")
	bellBadge.Name = "BellBadge"
	bellBadge.Size = UDim2.fromOffset(46, 46)
	bellBadge.Position = UDim2.fromOffset(12, 35)
	bellBadge.AnchorPoint = Vector2.new(0, 0.5)
	bellBadge.BackgroundColor3 = Color3.new(1, 1, 1)
	bellBadge.BorderSizePixel = 0
	bellBadge.ZIndex = 16
	bellBadge.Parent = alertBtn
	makeCorner(bellBadge, 1, 0)
	makeStroke(bellBadge, 2.8, Color3.new(0, 0, 0))
	local badgeGrad = Instance.new("UIGradient")
	badgeGrad.Rotation = 90
	badgeGrad.Color = ColorSequence.new(Color3.fromRGB(255, 244, 122), Color3.fromRGB(255, 176, 20))
	badgeGrad.Parent = bellBadge

	local bellPivot = buildVectorBell(bellBadge, 17)

	-- Headline & Subtitle
	local headline = Instance.new("TextLabel")
	headline.Name = "Headline"
	headline.Size = UDim2.fromOffset(312, 28)
	headline.Position = UDim2.fromOffset(68, 11)
	headline.BackgroundTransparency = 1
	headline.FontFace = FontTheme.Heavy
	headline.Text = "SHOP HAS RESTOCKED!"
	headline.TextSize = 22
	headline.TextXAlignment = Enum.TextXAlignment.Left
	headline.TextColor3 = Color3.new(1, 1, 1)
	headline.ZIndex = 17
	headline.Parent = alertBtn
	makeStroke(headline, 3.2, FontTheme.StrokeColor, 0, Enum.ApplyStrokeMode.Contextual)

	local subText = if type(featuredBitName) == "string" and featuredBitName ~= ""
		then ("Rare in stock: " .. featuredBitName .. "!")
		else "Fresh drill bits are now in stock!"
	local subtitle = Instance.new("TextLabel")
	subtitle.Name = "Subtitle"
	subtitle.Size = UDim2.fromOffset(312, 20)
	subtitle.Position = UDim2.fromOffset(68, 41)
	subtitle.BackgroundTransparency = 1
	subtitle.FontFace = FontTheme.ExtraBold
	subtitle.Text = subText
	subtitle.TextSize = 14
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.TextTruncate = Enum.TextTruncate.AtEnd
	subtitle.TextColor3 = Color3.fromRGB(255, 246, 168)
	subtitle.ZIndex = 17
	subtitle.Parent = alertBtn
	makeStroke(subtitle, 2.2, FontTheme.StrokeColor, 0, Enum.ApplyStrokeMode.Contextual)

	-- Right "OPEN >" Pill
	local openLip = Instance.new("Frame")
	openLip.Size = UDim2.fromOffset(72, 30)
	openLip.Position = UDim2.fromOffset(386, 24)
	openLip.BackgroundColor3 = Color3.fromRGB(168, 78, 0)
	openLip.BorderSizePixel = 0
	openLip.ZIndex = 16
	openLip.Parent = alertBtn
	makeCorner(openLip, 1, 0)
	makeStroke(openLip, 2.5, Color3.new(0, 0, 0))

	local openPill = Instance.new("Frame")
	openPill.Size = UDim2.fromOffset(72, 30)
	openPill.Position = UDim2.fromOffset(386, 20)
	openPill.BackgroundColor3 = Color3.new(1, 1, 1)
	openPill.BorderSizePixel = 0
	openPill.ZIndex = 17
	openPill.Parent = alertBtn
	makeCorner(openPill, 1, 0)
	makeStroke(openPill, 2.5, Color3.new(0, 0, 0))
	local openGrad = Instance.new("UIGradient")
	openGrad.Rotation = 90
	openGrad.Color = ColorSequence.new(Color3.fromRGB(255, 224, 74), Color3.fromRGB(255, 150, 20))
	openGrad.Parent = openPill

	local openText = Instance.new("TextLabel")
	openText.Size = UDim2.fromScale(1, 1)
	openText.BackgroundTransparency = 1
	openText.FontFace = FontTheme.Heavy
	openText.Text = "OPEN >"
	openText.TextSize = 14
	openText.TextColor3 = Color3.new(1, 1, 1)
	openText.ZIndex = 18
	openText.Parent = openPill
	makeStroke(openText, 2.2, FontTheme.StrokeColor, 0, Enum.ApplyStrokeMode.Contextual)

	-- 4 Twinkling Golden Sparkles around outer corners
	type SparkleNode = { img: ImageLabel, baseSize: number, phase: number }
	local sparkles: { SparkleNode } = {}
	local corners = {
		{ x = -8, y = 4, size = 22, phase = 0.0 },
		{ x = 478, y = 6, size = 24, phase = 1.3 },
		{ x = 22, y = 74, size = 20, phase = 2.4 },
		{ x = 458, y = 72, size = 22, phase = 0.8 },
	}
	for i, c in ipairs(corners) do
		local sp = Instance.new("ImageLabel")
		sp.Size = UDim2.fromOffset(c.size, c.size)
		sp.Position = UDim2.fromOffset(c.x, c.y)
		sp.AnchorPoint = Vector2.new(0.5, 0.5)
		sp.BackgroundTransparency = 1
		sp.Image = SPARKLE_TEXTURE
		sp.ImageColor3 = if i % 2 == 0 then Color3.fromRGB(255, 248, 128) else Color3.new(1, 1, 1)
		sp.ZIndex = 20
		sp.Parent = holder
		table.insert(sparkles, { img = sp, baseSize = c.size, phase = c.phase })
	end

	-- Play Shop Bell Alert Sound
	playBellSound()

	-- Entrance Animation (0.38s)
	addTween(stage, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 82),
	})
	addTween(popScale, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	})

	-- Click interaction: open BitShop & dismiss banner
	local clicked = false
	alertBtn.MouseEnter:Connect(function()
		if not clicked then
			addTween(popScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.03 })
		end
	end)
	alertBtn.MouseLeave:Connect(function()
		if not clicked then
			addTween(popScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 })
		end
	end)
	alertBtn.Activated:Connect(function()
		if clicked then
			return
		end
		clicked = true
		if onOpenShop then
			onOpenShop()
		end
		dismissAlert(gen, stage, holder, popScale)
	end)

	-- Bell pendulum ring & sparkle twinkle loop
	local startTime = os.clock()
	activeRenderConn = RunService.RenderStepped:Connect(function()
		if gen ~= generation or not holder.Parent then
			return
		end
		local t = os.clock() - startTime
		if t <= 1.6 then
			bellPivot.Rotation = math.sin(t * 22) * 18 * math.exp(-t * 2.2)
		else
			bellPivot.Rotation = 0
		end
		for _, sp in ipairs(sparkles) do
			local pulse = 0.5 + 0.5 * math.sin(t * 4.2 + sp.phase)
			local sz = math.round(sp.baseSize * (0.55 + 0.55 * pulse))
			sp.img.Size = UDim2.fromOffset(sz, sz)
			sp.img.ImageTransparency = 0.08 + (1 - pulse) * 0.65
			sp.img.Rotation = (t * 45 + sp.phase * 40) % 360
		end
	end)

	-- Auto-dismiss after ~4.08s hold + 0.42s fade = ~4.5s total
	task.delay(4.08, function()
		if not clicked and gen == generation and holder.Parent then
			dismissAlert(gen, stage, holder, popScale)
		end
	end)
end

return ShopRestockAlert
