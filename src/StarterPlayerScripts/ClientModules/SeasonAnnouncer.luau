--!strict
-- Frameless GFX Center-Screen Season Announcement Splash & End Notice for Drop a Drill!
-- Completely click-through, responsive via UIScale, with bespoke per-season animated VFX.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local FontTheme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FontTheme"))

local SeasonAnnouncer = {}

local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SFX_CHIME = "rbxassetid://85343009717356"
local SFX_FANFARE = "rbxassetid://124020670395643"
local SFX_MYSTICAL = "rbxassetid://135385970610304"

type ThemeSpec = {
	title: string,
	eyebrow: string,
	bonus: string,
	titleSize: number,
	topCol: Color3,
	midCol: Color3,
	botCol: Color3,
	lipCol: Color3,
	eyebrowCol: Color3,
	bonusCol: Color3,
	haloCol: Color3,
	vfxMode: "snow" | "petals" | "gold" | "embers",
	hasRays: boolean,
	rayColor: Color3?,
	hasMoonCrest: boolean,
	stingerId: string,
	stingerVol: number,
	stingerPitch: number,
}

local THEMES: { [string]: ThemeSpec } = {
	Winter = {
		title = "WINTER",
		eyebrow = "❄   SEASON STARTED   ❄",
		bonus = "❄   2× DRILL LUCK   ❄",
		titleSize = 86,
		topCol = Color3.fromRGB(255, 255, 255),
		midCol = Color3.fromRGB(194, 242, 255),
		botCol = Color3.fromRGB(86, 200, 255),
		lipCol = Color3.fromRGB(11, 63, 130),
		eyebrowCol = Color3.fromRGB(224, 248, 255),
		bonusCol = Color3.fromRGB(216, 248, 255),
		haloCol = Color3.fromRGB(214, 246, 255),
		vfxMode = "snow",
		hasRays = false,
		hasMoonCrest = false,
		stingerId = SFX_CHIME,
		stingerVol = 0.42,
		stingerPitch = 1.15,
	},
	Summer = {
		title = "SUMMER",
		eyebrow = "✿   SEASON STARTED   ✿",
		bonus = "✿   1.5× DRILL FIND YIELD   ✿",
		titleSize = 86,
		topCol = Color3.fromRGB(255, 249, 130),
		midCol = Color3.fromRGB(158, 255, 92),
		botCol = Color3.fromRGB(31, 212, 120),
		lipCol = Color3.fromRGB(10, 94, 54),
		eyebrowCol = Color3.fromRGB(255, 252, 198),
		bonusCol = Color3.fromRGB(228, 255, 158),
		haloCol = Color3.fromRGB(255, 246, 178),
		vfxMode = "petals",
		hasRays = true,
		rayColor = Color3.fromRGB(255, 250, 194),
		hasMoonCrest = false,
		stingerId = SFX_CHIME,
		stingerVol = 0.42,
		stingerPitch = 1.06,
	},
	GoldenHour = {
		title = "GOLDEN HOUR",
		eyebrow = "☀   SEASON STARTED   ☀",
		bonus = "☀   2× CASH EARNINGS   ☀",
		titleSize = 78,
		topCol = Color3.fromRGB(255, 247, 178),
		midCol = Color3.fromRGB(255, 208, 54),
		botCol = Color3.fromRGB(255, 126, 26),
		lipCol = Color3.fromRGB(122, 45, 0),
		eyebrowCol = Color3.fromRGB(255, 242, 184),
		bonusCol = Color3.fromRGB(255, 232, 112),
		haloCol = Color3.fromRGB(255, 216, 118),
		vfxMode = "gold",
		hasRays = true,
		rayColor = Color3.fromRGB(255, 230, 140),
		hasMoonCrest = false,
		stingerId = SFX_FANFARE,
		stingerVol = 0.40,
		stingerPitch = 1.05,
	},
	BloodMoon = {
		title = "BLOOD MOON",
		eyebrow = "SEASON STARTED",
		bonus = "3× RARE+ DROP CHANCE",
		titleSize = 80,
		topCol = Color3.fromRGB(255, 212, 218),
		midCol = Color3.fromRGB(255, 66, 94),
		botCol = Color3.fromRGB(184, 15, 48),
		lipCol = Color3.fromRGB(56, 4, 20),
		eyebrowCol = Color3.fromRGB(255, 176, 188),
		bonusCol = Color3.fromRGB(255, 156, 170),
		haloCol = Color3.fromRGB(214, 28, 58),
		vfxMode = "embers",
		hasRays = false,
		hasMoonCrest = true,
		stingerId = SFX_MYSTICAL,
		stingerVol = 0.42,
		stingerPitch = 0.92,
	},
}

local player = Players.LocalPlayer
local hostGui: ScreenGui? = nil
local stageFrame: Frame? = nil
local stageScale: UIScale? = nil
local activeContainer: Frame? = nil
local activeRenderConn: RBXScriptConnection? = nil
local activeTweens: { Tween } = {}
local generation = 0
local rng = Random.new()

local function updateResponsiveScale()
	if not stageScale then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	stageScale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.52, 1.15)
end

local function ensureGui(): (ScreenGui, Frame)
	if hostGui and hostGui.Parent and stageFrame and stageFrame.Parent then
		return hostGui, stageFrame
	end
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "SeasonAnnouncerGui"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 40
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local stage = Instance.new("Frame")
	stage.Name = "AnnouncerStage"
	stage.Size = UDim2.fromOffset(920, 320)
	stage.Position = UDim2.fromScale(0.5, 0.38)
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.BackgroundTransparency = 1
	stage.ClipsDescendants = false
	stage.Active = false
	stage.Selectable = false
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

local function clearCurrentSplash()
	for _, tw in ipairs(activeTweens) do
		tw:Cancel()
	end
	table.clear(activeTweens)
	if activeRenderConn then
		activeRenderConn:Disconnect()
		activeRenderConn = nil
	end
	if activeContainer then
		activeContainer:Destroy()
		activeContainer = nil
	end
end

local function addTween(obj: Instance, info: TweenInfo, props: { [string]: any }): Tween
	local tw = TweenService:Create(obj, info, props)
	table.insert(activeTweens, tw)
	tw:Play()
	return tw
end

local function playStinger(soundId: string, volume: number, pitch: number)
	if SoundService:GetAttribute("MusicMuted") == true then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = pitch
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

local function waitForGameplayEntry(gen: number): boolean
	local playerGui = player:WaitForChild("PlayerGui")
	if SoundService:GetAttribute("GameEntered") ~= true and playerGui:FindFirstChild("DropADrillLoadingScreen") ~= nil then
		while SoundService:GetAttribute("GameEntered") ~= true and playerGui:FindFirstChild("DropADrillLoadingScreen") ~= nil do
			if gen ~= generation then
				return false
			end
			task.wait(0.06)
		end
		if gen ~= generation then
			return false
		end
		task.wait(0.35)
	end
	return gen == generation
end

local function makeStroke(parent: GuiObject, thickness: number, color: Color3, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color
	s.Transparency = transparency or 0
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
	return s
end

local function makeCorner(parent: GuiObject, scale: number, offset: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, offset)
	c.Parent = parent
	return c
end

type ParticleSpec = {
	obj: GuiObject,
	x: number,
	y: number,
	vx: number,
	vy: number,
	swayAmp: number,
	swayFreq: number,
	phase: number,
	rotSpeed: number,
	baseTrans: number,
	isImage: boolean,
}

local function buildParticles(parent: Frame, mode: "snow" | "petals" | "gold" | "embers", zBase: number): { ParticleSpec }
	local particles: { ParticleSpec } = {}

	if mode == "snow" then
		for i = 1, 20 do
			local useGlyph = (i % 3 ~= 0)
			local sz = if useGlyph then rng:NextInteger(16, 30) else rng:NextInteger(8, 14)
			local x = rng:NextNumber(-370, 370)
			local y = rng:NextNumber(-130, 75)
			local baseTrans = rng:NextNumber(0.08, 0.36)
			local obj: GuiObject
			if useGlyph then
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.fromOffset(sz, sz)
				lbl.BackgroundTransparency = 1
				lbl.FontFace = FontTheme.Heavy
				lbl.Text = "❄"
				lbl.TextSize = sz
				lbl.TextColor3 = if i % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromRGB(190, 240, 255)
				lbl.TextTransparency = 1
				lbl.Active = false
				lbl.Selectable = false
				lbl.ZIndex = zBase
				makeStroke(lbl, 1.8, Color3.fromRGB(22, 82, 148), 1)
				obj = lbl
			else
				local img = Instance.new("ImageLabel")
				img.Size = UDim2.fromOffset(sz, sz)
				img.BackgroundTransparency = 1
				img.Image = SPARKLE_TEXTURE
				img.ImageColor3 = Color3.fromRGB(224, 248, 255)
				img.ImageTransparency = 1
				img.Active = false
				img.Selectable = false
				img.ZIndex = zBase
				obj = img
			end
			obj.Position = UDim2.fromOffset(460 + x, 160 + y)
			obj.AnchorPoint = Vector2.new(0.5, 0.5)
			obj.Parent = parent
			table.insert(particles, {
				obj = obj,
				x = x,
				y = y,
				vx = rng:NextNumber(-10, 12),
				vy = rng:NextNumber(26, 52),
				swayAmp = rng:NextNumber(14, 28),
				swayFreq = rng:NextNumber(1.6, 2.8),
				phase = rng:NextNumber(0, math.pi * 2),
				rotSpeed = rng:NextNumber(-55, 55),
				baseTrans = baseTrans,
				isImage = not useGlyph,
			})
		end
	elseif mode == "petals" then
		local petalColors = {
			Color3.fromRGB(255, 232, 92),
			Color3.fromRGB(255, 134, 178),
			Color3.fromRGB(132, 255, 176),
			Color3.fromRGB(255, 255, 255),
		}
		for i = 1, 18 do
			local useGlyph = (i % 3 ~= 0)
			local sz = if useGlyph then rng:NextInteger(16, 26) else rng:NextInteger(14, 24)
			local x = rng:NextNumber(-360, 360)
			local y = rng:NextNumber(-85, 125)
			local col = petalColors[(i % #petalColors) + 1]
			local obj: GuiObject
			if useGlyph then
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.fromOffset(sz, sz)
				lbl.BackgroundTransparency = 1
				lbl.FontFace = FontTheme.Heavy
				lbl.Text = "✿"
				lbl.TextSize = sz
				lbl.TextColor3 = col
				lbl.TextTransparency = 1
				lbl.Active = false
				lbl.Selectable = false
				lbl.ZIndex = zBase
				makeStroke(lbl, 1.6, Color3.fromRGB(18, 72, 34), 1)
				obj = lbl
			else
				local img = Instance.new("ImageLabel")
				img.Size = UDim2.fromOffset(sz, sz)
				img.BackgroundTransparency = 1
				img.Image = SPARKLE_TEXTURE
				img.ImageColor3 = col
				img.ImageTransparency = 1
				img.Active = false
				img.Selectable = false
				img.ZIndex = zBase
				obj = img
			end
			obj.Position = UDim2.fromOffset(460 + x, 160 + y)
			obj.AnchorPoint = Vector2.new(0.5, 0.5)
			obj.Parent = parent
			table.insert(particles, {
				obj = obj,
				x = x,
				y = y,
				vx = rng:NextNumber(12, 34),
				vy = rng:NextNumber(-34, -14),
				swayAmp = rng:NextNumber(12, 24),
				swayFreq = rng:NextNumber(1.8, 3.2),
				phase = rng:NextNumber(0, math.pi * 2),
				rotSpeed = rng:NextNumber(-75, 75),
				baseTrans = rng:NextNumber(0.08, 0.34),
				isImage = not useGlyph,
			})
		end
	elseif mode == "gold" then
		for i = 1, 20 do
			local sz = rng:NextInteger(14, 30)
			local x = rng:NextNumber(-370, 370)
			local y = rng:NextNumber(-80, 125)
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.fromOffset(sz, sz)
			img.Position = UDim2.fromOffset(460 + x, 160 + y)
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.BackgroundTransparency = 1
			img.Image = SPARKLE_TEXTURE
			img.ImageColor3 = if i % 2 == 0 then Color3.fromRGB(255, 242, 130) else Color3.fromRGB(255, 194, 72)
			img.ImageTransparency = 1
			img.Active = false
			img.Selectable = false
			img.ZIndex = zBase
			img.Parent = parent
			table.insert(particles, {
				obj = img,
				x = x,
				y = y,
				vx = rng:NextNumber(-10, 10),
				vy = rng:NextNumber(-44, -20),
				swayAmp = rng:NextNumber(8, 18),
				swayFreq = rng:NextNumber(1.8, 3.0),
				phase = rng:NextNumber(0, math.pi * 2),
				rotSpeed = rng:NextNumber(-60, 60),
				baseTrans = rng:NextNumber(0.06, 0.32),
				isImage = true,
			})
		end
	else
		-- Blood Moon rising crimson embers
		for i = 1, 20 do
			local sz = rng:NextInteger(12, 28)
			local x = rng:NextNumber(-370, 370)
			local y = rng:NextNumber(-70, 130)
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.fromOffset(sz, sz)
			img.Position = UDim2.fromOffset(460 + x, 160 + y)
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.BackgroundTransparency = 1
			img.Image = SPARKLE_TEXTURE
			img.ImageColor3 = if i % 2 == 0 then Color3.fromRGB(255, 72, 98) else Color3.fromRGB(255, 162, 174)
			img.ImageTransparency = 1
			img.Active = false
			img.Selectable = false
			img.ZIndex = zBase
			img.Parent = parent
			table.insert(particles, {
				obj = img,
				x = x,
				y = y,
				vx = rng:NextNumber(-14, 14),
				vy = rng:NextNumber(-52, -24),
				swayAmp = rng:NextNumber(10, 22),
				swayFreq = rng:NextNumber(2.2, 3.8),
				phase = rng:NextNumber(0, math.pi * 2),
				rotSpeed = rng:NextNumber(-80, 80),
				baseTrans = rng:NextNumber(0.08, 0.34),
				isImage = true,
			})
		end
	end

	return particles
end

function SeasonAnnouncer.announceStart(seasonId: string, seasonData: any?)
	generation += 1
	local gen = generation
	clearCurrentSplash()

	task.spawn(function()
		if not waitForGameplayEntry(gen) then
			return
		end

		local theme = THEMES[seasonId]
		if not theme then
			local fallbackName = if type(seasonData) == "table" and type(seasonData.Name) == "string" then string.upper(seasonData.Name) else string.upper(seasonId)
			local fallbackBonus = if type(seasonData) == "table" and type(seasonData.Bonus) == "string" then string.upper(seasonData.Bonus) else ""
			local accent = if type(seasonData) == "table" and typeof(seasonData.Accent) == "Color3" then seasonData.Accent else Color3.fromRGB(255, 220, 96)
			theme = {
				title = fallbackName,
				eyebrow = "SEASON STARTED",
				bonus = fallbackBonus,
				titleSize = 80,
				topCol = Color3.new(1, 1, 1),
				midCol = accent,
				botCol = accent:Lerp(Color3.new(0, 0, 0), 0.25),
				lipCol = accent:Lerp(Color3.new(0, 0, 0), 0.65),
				eyebrowCol = Color3.new(1, 1, 1),
				bonusCol = accent:Lerp(Color3.new(1, 1, 1), 0.35),
				haloCol = accent,
				vfxMode = "gold",
				hasRays = false,
				hasMoonCrest = false,
				stingerId = SFX_CHIME,
				stingerVol = 0.40,
				stingerPitch = 1.0,
			}
		end

		local _, stage = ensureGui()
		local container = Instance.new("Frame")
		container.Name = "SeasonStartSplash"
		container.Size = UDim2.fromOffset(920, 320)
		container.Position = UDim2.fromScale(0.5, 0.5)
		container.AnchorPoint = Vector2.new(0.5, 0.5)
		container.BackgroundTransparency = 1
		container.ClipsDescendants = false
		container.Active = false
		container.Selectable = false
		container.ZIndex = 12
		container.Parent = stage
		activeContainer = container

		-- Radial Soft Glow Halos (frameless depth behind typography)
		local haloOuter = Instance.new("Frame")
		haloOuter.Size = UDim2.fromOffset(620, 220)
		haloOuter.Position = UDim2.fromOffset(460, 156)
		haloOuter.AnchorPoint = Vector2.new(0.5, 0.5)
		haloOuter.BackgroundColor3 = theme.haloCol
		haloOuter.BackgroundTransparency = 1
		haloOuter.BorderSizePixel = 0
		haloOuter.Active = false
		haloOuter.ZIndex = 12
		haloOuter.Parent = container
		makeCorner(haloOuter, 1, 0)

		local haloInner = Instance.new("Frame")
		haloInner.Size = UDim2.fromOffset(420, 145)
		haloInner.Position = UDim2.fromOffset(460, 156)
		haloInner.AnchorPoint = Vector2.new(0.5, 0.5)
		haloInner.BackgroundColor3 = Color3.new(1, 1, 1)
		haloInner.BackgroundTransparency = 1
		haloInner.BorderSizePixel = 0
		haloInner.Active = false
		haloInner.ZIndex = 13
		haloInner.Parent = container
		makeCorner(haloInner, 1, 0)

		-- Optional Rotating Soft Rays (Summer / GoldenHour)
		local raysHub: Frame? = nil
		local rayFrames: { Frame } = {}
		if theme.hasRays then
			local hub = Instance.new("Frame")
			hub.Size = UDim2.fromOffset(480, 480)
			hub.Position = UDim2.fromOffset(460, 156)
			hub.AnchorPoint = Vector2.new(0.5, 0.5)
			hub.BackgroundTransparency = 1
			hub.Active = false
			hub.ZIndex = 13
			hub.Parent = container
			raysHub = hub
			for r = 0, 4 do
				local ray = Instance.new("Frame")
				ray.Size = UDim2.fromScale(0.11, 1.0)
				ray.Position = UDim2.fromScale(0.5, 0.5)
				ray.AnchorPoint = Vector2.new(0.5, 0.5)
				ray.Rotation = r * 36
				ray.BackgroundColor3 = theme.rayColor or Color3.fromRGB(255, 248, 190)
				ray.BackgroundTransparency = 1
				ray.BorderSizePixel = 0
				ray.Active = false
				ray.ZIndex = 13
				ray.Parent = hub
				local rg = Instance.new("UIGradient")
				rg.Rotation = 90
				rg.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.28, 0.5),
					NumberSequenceKeypoint.new(0.5, 0.0),
					NumberSequenceKeypoint.new(0.72, 0.5),
					NumberSequenceKeypoint.new(1, 1),
				})
				rg.Parent = ray
				table.insert(rayFrames, ray)
			end
		end

		-- Animated Season VFX Particles
		local particles = buildParticles(container, theme.vfxMode, 15)

		-- Optional Crimson Crescent Moon Crest (Blood Moon)
		local moonDisc: Frame? = nil
		local moonCut: Frame? = nil
		if theme.hasMoonCrest then
			local disc = Instance.new("Frame")
			disc.Size = UDim2.fromOffset(44, 44)
			disc.Position = UDim2.fromOffset(460, 42)
			disc.AnchorPoint = Vector2.new(0.5, 0.5)
			disc.BackgroundColor3 = Color3.fromRGB(255, 92, 114)
			disc.BackgroundTransparency = 1
			disc.BorderSizePixel = 0
			disc.Active = false
			disc.ZIndex = 20
			disc.Parent = container
			makeCorner(disc, 1, 0)
			makeStroke(disc, 3, Color3.new(0, 0, 0), 1)

			local cut = Instance.new("Frame")
			cut.Size = UDim2.fromOffset(26, 26)
			cut.Position = UDim2.fromOffset(18, 2)
			cut.BackgroundColor3 = Color3.fromRGB(64, 16, 28)
			cut.BackgroundTransparency = 1
			cut.BorderSizePixel = 0
			cut.Active = false
			cut.ZIndex = 21
			cut.Parent = disc
			makeCorner(cut, 1, 0)

			moonDisc = disc
			moonCut = cut
		end

		-- Eyebrow Label ("❄ SEASON STARTED ❄")
		local eyebrow = Instance.new("TextLabel")
		eyebrow.Name = "Eyebrow"
		eyebrow.Size = UDim2.fromOffset(720, 32)
		eyebrow.Position = UDim2.fromOffset(460, if theme.hasMoonCrest then 82 else 68)
		eyebrow.AnchorPoint = Vector2.new(0.5, 0.5)
		eyebrow.BackgroundTransparency = 1
		eyebrow.FontFace = FontTheme.Heavy
		eyebrow.Text = theme.eyebrow
		eyebrow.TextSize = 22
		eyebrow.TextColor3 = theme.eyebrowCol
		eyebrow.TextTransparency = 1
		eyebrow.Active = false
		eyebrow.Selectable = false
		eyebrow.ZIndex = 24
		eyebrow.Parent = container
		local eyebrowStroke = makeStroke(eyebrow, 2.8, FontTheme.StrokeColor, 1)

		-- Multi-Layer Hero GFX Title Group
		local titleHolder = Instance.new("Frame")
		titleHolder.Name = "TitleHolder"
		titleHolder.Size = UDim2.fromOffset(860, 116)
		titleHolder.Position = UDim2.fromOffset(460, 142)
		titleHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		titleHolder.BackgroundTransparency = 1
		titleHolder.ClipsDescendants = false
		titleHolder.Active = false
		titleHolder.Selectable = false
		titleHolder.ZIndex = 25
		titleHolder.Parent = container

		local titleScale = Instance.new("UIScale")
		titleScale.Scale = 0.01
		titleScale.Parent = titleHolder

		local titleShadow = Instance.new("TextLabel")
		titleShadow.Size = UDim2.fromScale(1, 1)
		titleShadow.Position = UDim2.fromOffset(6, 9)
		titleShadow.BackgroundTransparency = 1
		titleShadow.FontFace = FontTheme.Heavy
		titleShadow.Text = theme.title
		titleShadow.TextSize = theme.titleSize
		titleShadow.TextColor3 = Color3.fromRGB(6, 12, 28)
		titleShadow.TextTransparency = 1
		titleShadow.Active = false
		titleShadow.ZIndex = 25
		titleShadow.Parent = titleHolder
		local shadowStroke = makeStroke(titleShadow, 5.2, FontTheme.StrokeColor, 1)

		local titleLip = Instance.new("TextLabel")
		titleLip.Size = UDim2.fromScale(1, 1)
		titleLip.Position = UDim2.fromOffset(3, 5)
		titleLip.BackgroundTransparency = 1
		titleLip.FontFace = FontTheme.Heavy
		titleLip.Text = theme.title
		titleLip.TextSize = theme.titleSize
		titleLip.TextColor3 = theme.lipCol
		titleLip.TextTransparency = 1
		titleLip.Active = false
		titleLip.ZIndex = 26
		titleLip.Parent = titleHolder
		local lipStroke = makeStroke(titleLip, 5.5, FontTheme.StrokeColor, 1)

		local titleFace = Instance.new("TextLabel")
		titleFace.Name = "TitleFace"
		titleFace.Size = UDim2.fromScale(1, 1)
		titleFace.Position = UDim2.fromOffset(0, 0)
		titleFace.BackgroundTransparency = 1
		titleFace.FontFace = FontTheme.Heavy
		titleFace.Text = theme.title
		titleFace.TextSize = theme.titleSize
		titleFace.TextColor3 = Color3.new(1, 1, 1)
		titleFace.TextTransparency = 1
		titleFace.Active = false
		titleFace.ZIndex = 27
		titleFace.Parent = titleHolder
		local faceStroke = makeStroke(titleFace, 5.0, FontTheme.StrokeColor, 1)

		local titleGrad = Instance.new("UIGradient")
		titleGrad.Rotation = 90
		titleGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, theme.topCol),
			ColorSequenceKeypoint.new(0.52, theme.midCol),
			ColorSequenceKeypoint.new(1.0, theme.botCol),
		})
		titleGrad.Parent = titleFace

		-- Bonus Subtitle ("❄ 2× DRILL LUCK ❄")
		local bonusLbl = Instance.new("TextLabel")
		bonusLbl.Name = "BonusLabel"
		bonusLbl.Size = UDim2.fromOffset(760, 40)
		bonusLbl.Position = UDim2.fromOffset(460, 214)
		bonusLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		bonusLbl.BackgroundTransparency = 1
		bonusLbl.FontFace = FontTheme.Heavy
		bonusLbl.Text = theme.bonus
		bonusLbl.TextSize = 27
		bonusLbl.TextColor3 = theme.bonusCol
		bonusLbl.TextTransparency = 1
		bonusLbl.Active = false
		bonusLbl.Selectable = false
		bonusLbl.ZIndex = 27
		bonusLbl.Parent = container
		local bonusStroke = makeStroke(bonusLbl, 3.2, FontTheme.StrokeColor, 1)

		-- Play Season Intro Stinger
		playStinger(theme.stingerId, theme.stingerVol, theme.stingerPitch)

		-- Entrance Animation (0.42s)
		local inPop = TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local inFade = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		addTween(titleScale, inPop, { Scale = 1.0 })
		addTween(titleShadow, inFade, { TextTransparency = 0.52 })
		addTween(shadowStroke, inFade, { Transparency = 0.55 })
		addTween(titleLip, inFade, { TextTransparency = 0 })
		addTween(lipStroke, inFade, { Transparency = 0 })
		addTween(titleFace, inFade, { TextTransparency = 0 })
		addTween(faceStroke, inFade, { Transparency = 0 })
		addTween(eyebrow, inFade, { TextTransparency = 0 })
		addTween(eyebrowStroke, inFade, { Transparency = 0 })
		addTween(bonusLbl, inFade, { TextTransparency = 0 })
		addTween(bonusStroke, inFade, { Transparency = 0 })
		addTween(haloOuter, inFade, { BackgroundTransparency = 0.82 })
		addTween(haloInner, inFade, { BackgroundTransparency = 0.88 })
		for _, r in ipairs(rayFrames) do
			addTween(r, inFade, { BackgroundTransparency = 0.84 })
		end
		if moonDisc and moonCut then
			addTween(moonDisc, inFade, { BackgroundTransparency = 0 })
			local ms = moonDisc:FindFirstChildOfClass("UIStroke")
			if ms then
				addTween(ms, inFade, { Transparency = 0 })
			end
			addTween(moonCut, inFade, { BackgroundTransparency = 0.12 })
		end

		-- Particle Animation Loop (Entrance fade-in, continuous motion, exit fade-out)
		local startClock = os.clock()
		local exiting = false
		activeRenderConn = RunService.RenderStepped:Connect(function(dt: number)
			if gen ~= generation then
				return
			end
			local elapsed = os.clock() - startClock
			local alphaIn = math.clamp(elapsed / 0.35, 0, 1)
			local alphaOut = if exiting then math.clamp(1 - (elapsed - 2.87) / 0.55, 0, 1) else 1
			local alpha = alphaIn * alphaOut

			-- Gentle floating hover on title
			local bob = math.sin(elapsed * 2.8) * 4.0
			titleHolder.Position = UDim2.fromOffset(460, 142 + bob)

			if raysHub then
				raysHub.Rotation = (elapsed * 16) % 360
			end

			for _, p in ipairs(particles) do
				p.x += p.vx * dt
				p.y += p.vy * dt
				if theme.vfxMode == "snow" and p.y > 125 then
					p.y = -130
					p.x = rng:NextNumber(-370, 370)
				elseif theme.vfxMode ~= "snow" and p.y < -130 then
					p.y = 125
					p.x = rng:NextNumber(-360, 360)
				end
				local sway = math.sin(elapsed * p.swayFreq + p.phase) * p.swayAmp
				p.obj.Position = UDim2.fromOffset(460 + p.x + sway, 160 + p.y)
				p.obj.Rotation = (p.obj.Rotation + p.rotSpeed * dt) % 360
				local targetTrans = 1 - (1 - p.baseTrans) * alpha
				if p.isImage then
					(p.obj :: ImageLabel).ImageTransparency = targetTrans
				else
					local lbl = p.obj :: TextLabel
					lbl.TextTransparency = targetTrans
					local st = lbl:FindFirstChildOfClass("UIStroke")
					if st then
						st.Transparency = targetTrans
					end
				end
			end
		end)

		-- Hold (~2.45s after 0.42s entrance = 2.87s total)
		task.wait(2.87)
		if gen ~= generation or not container.Parent then
			return
		end

		-- Smooth Fade-Out & Upward Drift (0.65s)
		exiting = true
		local outInfo = TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		addTween(container, outInfo, { Position = UDim2.new(0.5, 0, 0.5, -26) })
		addTween(titleScale, outInfo, { Scale = 1.05 })
		addTween(titleShadow, outInfo, { TextTransparency = 1 })
		addTween(shadowStroke, outInfo, { Transparency = 1 })
		addTween(titleLip, outInfo, { TextTransparency = 1 })
		addTween(lipStroke, outInfo, { Transparency = 1 })
		addTween(titleFace, outInfo, { TextTransparency = 1 })
		addTween(faceStroke, outInfo, { Transparency = 1 })
		addTween(eyebrow, outInfo, { TextTransparency = 1 })
		addTween(eyebrowStroke, outInfo, { Transparency = 1 })
		addTween(bonusLbl, outInfo, { TextTransparency = 1 })
		addTween(bonusStroke, outInfo, { Transparency = 1 })
		addTween(haloOuter, outInfo, { BackgroundTransparency = 1 })
		addTween(haloInner, outInfo, { BackgroundTransparency = 1 })
		for _, r in ipairs(rayFrames) do
			addTween(r, outInfo, { BackgroundTransparency = 1 })
		end
		if moonDisc and moonCut then
			addTween(moonDisc, outInfo, { BackgroundTransparency = 1 })
			local ms = moonDisc:FindFirstChildOfClass("UIStroke")
			if ms then
				addTween(ms, outInfo, { Transparency = 1 })
			end
			addTween(moonCut, outInfo, { BackgroundTransparency = 1 })
		end

		task.wait(0.66)
		if gen == generation then
			clearCurrentSplash()
		end
	end)
end

function SeasonAnnouncer.announceEnd(seasonId: string, seasonData: any?)
	generation += 1
	local gen = generation
	clearCurrentSplash()

	task.spawn(function()
		if not waitForGameplayEntry(gen) then
			return
		end

		local theme = THEMES[seasonId]
		local seasonName = if theme
			then theme.title
			elseif type(seasonData) == "table" and type(seasonData.Name) == "string" then string.upper(seasonData.Name)
			else string.upper(seasonId)
		local accent = if theme
			then theme.midCol
			elseif type(seasonData) == "table" and typeof(seasonData.Accent) == "Color3" then seasonData.Accent
			else Color3.fromRGB(220, 236, 255)

		local _, stage = ensureGui()
		local container = Instance.new("Frame")
		container.Name = "SeasonEndNotice"
		container.Size = UDim2.fromOffset(720, 140)
		container.Position = UDim2.fromScale(0.5, 0.45)
		container.AnchorPoint = Vector2.new(0.5, 0.5)
		container.BackgroundTransparency = 1
		container.ClipsDescendants = false
		container.Active = false
		container.Selectable = false
		container.ZIndex = 12
		container.Parent = stage
		activeContainer = container

		local glow = Instance.new("Frame")
		glow.Size = UDim2.fromOffset(440, 96)
		glow.Position = UDim2.fromOffset(360, 70)
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.BackgroundColor3 = accent
		glow.BackgroundTransparency = 1
		glow.BorderSizePixel = 0
		glow.Active = false
		glow.ZIndex = 12
		glow.Parent = container
		makeCorner(glow, 1, 0)

		local endTitle = Instance.new("TextLabel")
		endTitle.Name = "EndTitle"
		endTitle.Size = UDim2.fromOffset(680, 48)
		endTitle.Position = UDim2.fromOffset(360, 52)
		endTitle.AnchorPoint = Vector2.new(0.5, 0.5)
		endTitle.BackgroundTransparency = 1
		endTitle.FontFace = FontTheme.Heavy
		endTitle.Text = seasonName .. " HAS ENDED"
		endTitle.TextSize = 38
		endTitle.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.55)
		endTitle.TextTransparency = 1
		endTitle.Active = false
		endTitle.Selectable = false
		endTitle.ZIndex = 20
		endTitle.Parent = container
		local endTitleStroke = makeStroke(endTitle, 3.5, FontTheme.StrokeColor, 1)

		local endSub = Instance.new("TextLabel")
		endSub.Name = "EndSub"
		endSub.Size = UDim2.fromOffset(620, 30)
		endSub.Position = UDim2.fromOffset(360, 92)
		endSub.AnchorPoint = Vector2.new(0.5, 0.5)
		endSub.BackgroundTransparency = 1
		endSub.FontFace = FontTheme.ExtraBold
		endSub.Text = "Everything is returning to normal..."
		endSub.TextSize = 20
		endSub.TextColor3 = Color3.fromRGB(240, 248, 255)
		endSub.TextTransparency = 1
		endSub.Active = false
		endSub.Selectable = false
		endSub.ZIndex = 20
		endSub.Parent = container
		local endSubStroke = makeStroke(endSub, 2.4, FontTheme.StrokeColor, 1)

		local inInfo = TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		addTween(glow, inInfo, { BackgroundTransparency = 0.88 })
		addTween(endTitle, inInfo, { TextTransparency = 0 })
		addTween(endTitleStroke, inInfo, { Transparency = 0 })
		addTween(endSub, inInfo, { TextTransparency = 0 })
		addTween(endSubStroke, inInfo, { Transparency = 0 })

		task.wait(1.85)
		if gen ~= generation or not container.Parent then
			return
		end

		local outInfo = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		addTween(container, outInfo, { Position = UDim2.new(0.5, 0, 0.45, -18) })
		addTween(glow, outInfo, { BackgroundTransparency = 1 })
		addTween(endTitle, outInfo, { TextTransparency = 1 })
		addTween(endTitleStroke, outInfo, { Transparency = 1 })
		addTween(endSub, outInfo, { TextTransparency = 1 })
		addTween(endSubStroke, outInfo, { Transparency = 1 })

		task.wait(0.56)
		if gen == generation then
			clearCurrentSplash()
		end
	end)
end

return SeasonAnnouncer
