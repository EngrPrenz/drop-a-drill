--!strict
-- 3-Hit Fracture Chain weak-spot clicker minigame during Quarry Training.
-- Spawns clickable glowing fracture targets on camera-facing faces of TestBoulder.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local DrillMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DrillMath"))
local TrainingAnimator = require(script.Parent.TrainingAnimator)
local UiKit = require(script.Parent.UiKit)

local TrainingMinigame = {}

export type Deps = {
	onHit: (hitIndex: number, worldPos: Vector3) -> (),
	isPaused: () -> boolean,
}

type ActiveSpot = {
	marker: Model,
	gui: BillboardGui,
	hitStep: number,
	worldPos: Vector3,
	clicked: boolean,
}

local AUDIO_CRACK = "rbxassetid://9118588165"
local AUDIO_SHATTER = "rbxassetid://9125930310"
local AUDIO_CHIME = "rbxassetid://85343009717356"
local AUDIO_JACKPOT = "rbxassetid://126452360116772"

local rootScreenGui: ScreenGui? = nil
local depsRef: Deps? = nil
local activeBoulder: BasePart? = nil
local loopThread: thread? = nil
local currentSpot: ActiveSpot? = nil
local lastHitWorldPos: Vector3? = nil
local activeBanner: Frame? = nil
local bannerToken = 0

local function playSfx(soundId: string, volume: number, speed: number)
	local s = Instance.new("Sound")
	s.Name = "TrainingMinigameSfx"
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		if s.Parent then
			s:Destroy()
		end
	end)
	task.delay(3.0, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

local function destroyActiveSpot()
	local spot = currentSpot
	currentSpot = nil
	if not spot then
		return
	end
	if spot.gui and spot.gui.Parent then
		spot.gui:Destroy()
	end
	if spot.marker and spot.marker.Parent then
		spot.marker:Destroy()
	end
end

local function pickWeakSpotWorldPos(boulder: BasePart, prevPos: Vector3?): (Vector3, Vector3)
	local cf = boulder.CFrame
	local half = boulder.Size * 0.5
	local cam = Workspace.CurrentCamera
	local toCam = if cam then (cam.CFrame.Position - boulder.Position) else Vector3.new(0, 0.3, 1)
	local toCamDir = if toCam.Magnitude > 0.01 then toCam.Unit else Vector3.new(0, 0.3, 1).Unit

	local faces = {
		{ axis = "X", sign = 1, normal = cf.RightVector, pref = 1.0 },
		{ axis = "X", sign = -1, normal = -cf.RightVector, pref = 1.0 },
		{ axis = "Z", sign = 1, normal = -cf.LookVector, pref = 1.0 },
		{ axis = "Z", sign = -1, normal = cf.LookVector, pref = 1.0 },
		{ axis = "Y", sign = 1, normal = cf.UpVector, pref = 0.9 },
	}

	local eligible: { { axis: string, sign: number, normal: Vector3, weight: number } } = {}
	local bestFace = faces[1]
	local bestDot = -2
	local totalWeight = 0

	for _, f in ipairs(faces) do
		local d = f.normal:Dot(toCamDir)
		if d > bestDot then
			bestDot = d
			bestFace = f
		end
		if d > 0.22 then
			local w = d * f.pref
			totalWeight += w
			table.insert(eligible, { axis = f.axis, sign = f.sign, normal = f.normal, weight = w })
		end
	end

	if #eligible == 0 then
		table.insert(eligible, { axis = bestFace.axis, sign = bestFace.sign, normal = bestFace.normal, weight = 1.0 })
		totalWeight = 1.0
	end

	-- Gather local avatar torso/head viewport positions so spawns avoid sitting behind the player
	local avatarViewportPts: { Vector2 } = {}
	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	if cam and char then
		for _, partName in ipairs({ "UpperTorso", "Head", "Torso" }) do
			local p = char:FindFirstChild(partName)
			if p and p:IsA("BasePart") then
				local vp, onScreen = cam:WorldToViewportPoint(p.Position)
				if onScreen and vp.Z > 0 then
					table.insert(avatarViewportPts, Vector2.new(vp.X, vp.Y))
				end
			end
		end
	end

	local bestWorld = cf:PointToWorldSpace(Vector3.new(0, half.Y + 0.06, 0))
	local bestNormal = cf.UpVector
	local bestScore = -1e9

	for _ = 1, 16 do
		local r = math.random() * totalWeight
		local acc = 0
		local picked = eligible[1]
		for _, cand in ipairs(eligible) do
			acc += cand.weight
			if r <= acc then
				picked = cand
				break
			end
		end

		local u = (math.random() * 2 - 1) * 0.72
		local localPt: Vector3
		if picked.axis == "X" then
			local v = -0.15 + math.random() * 0.93
			localPt = Vector3.new(picked.sign * (half.X + 0.06), v * half.Y, u * half.Z)
		elseif picked.axis == "Z" then
			local v = -0.15 + math.random() * 0.93
			localPt = Vector3.new(u * half.X, v * half.Y, picked.sign * (half.Z + 0.06))
		else
			local v = (math.random() * 2 - 1) * 0.72
			localPt = Vector3.new(u * half.X, picked.sign * (half.Y + 0.06), v * half.Z)
		end

		local worldPt = cf:PointToWorldSpace(localPt)
		local score = 0

		if prevPos then
			local prevDist = (worldPt - prevPos).Magnitude
			if prevDist < 1.4 then
				score -= 500
			else
				score += math.min(prevDist, 6) * 10
			end
		end

		if cam then
			local vp, onScreen = cam:WorldToViewportPoint(worldPt)
			if not onScreen or vp.Z <= 0 then
				score -= 1000
			else
				local pt2D = Vector2.new(vp.X, vp.Y)
				local minAvatarDist = 9999
				for _, avPt in ipairs(avatarViewportPts) do
					local d = (pt2D - avPt).Magnitude
					if d < minAvatarDist then
						minAvatarDist = d
					end
				end
				if minAvatarDist < 85 then
					score -= (85 - minAvatarDist) * 10
				else
					score += math.min(minAvatarDist, 260) * 0.5
				end
			end
		end

		if score > bestScore then
			bestScore = score
			bestWorld = worldPt
			bestNormal = picked.normal
		end
	end

	return bestWorld, bestNormal
end

local function buildCrackModel(worldPos: Vector3, faceNormal: Vector3, coreColor: Color3, isFinisher: boolean): (Model, Part)
	local model = Instance.new("Model")
	model.Name = "BoulderWeakSpot"

	local safeNormal = if faceNormal.Magnitude > 0.01 then faceNormal.Unit else Vector3.new(0, 1, 0)
	local faceCF = CFrame.lookAt(worldPos, worldPos + safeNormal)

	local core = Instance.new("Part")
	core.Name = "CoreCrack"
	core.Size = if isFinisher then Vector3.new(0.48, 0.48, 0.12) else Vector3.new(0.42, 0.42, 0.12)
	core.Color = coreColor
	core.Material = Enum.Material.Neon
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.CFrame = faceCF * CFrame.Angles(0, 0, math.rad(45))
	core.Parent = model
	model.PrimaryPart = core

	local rayCount = 5
	for i = 1, rayCount do
		local angle = (i - 1) * (math.pi * 2 / rayCount) + (math.random() - 0.5) * 0.45
		local len = (if isFinisher then 0.9 else 0.75) + math.random() * 0.60
		local ray = Instance.new("Part")
		ray.Name = "CrackRay_" .. i
		ray.Size = Vector3.new(0.10, len, 0.08)
		ray.Color = coreColor
		ray.Material = Enum.Material.Neon
		ray.Anchored = true
		ray.CanCollide = false
		ray.CanQuery = false
		ray.CanTouch = false
		ray.CastShadow = false
		ray.CFrame = faceCF * CFrame.Angles(0, 0, angle) * CFrame.new(0, len * 0.42, 0)
		ray.Parent = model
	end

	local light = Instance.new("PointLight")
	light.Color = coreColor
	light.Range = 6.5
	light.Brightness = 1.6
	light.Parent = core

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "WeakSpotSparks"
	sparks.Color = ColorSequence.new(Color3.new(1, 1, 1), coreColor)
	sparks.Speed = NumberRange.new(1.5, 4)
	sparks.Lifetime = NumberRange.new(0.25, 0.5)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.SpreadAngle = Vector2.new(60, 60)
	sparks.Rate = 10
	sparks.Parent = core

	model.Parent = Workspace
	return model, core
end

local function spawnWeakSpot(boulder: BasePart, step: number, chainLen: number): ActiveSpot?
	local lp = Players.LocalPlayer
	local playerGui = lp and lp:FindFirstChildOfClass("PlayerGui")
	if not playerGui or not boulder.Parent then
		return nil
	end

	local worldPos, faceNormal = pickWeakSpotWorldPos(boulder, lastHitWorldPos)
	local isFinisher = (step >= chainLen)
	local coreColor = if isFinisher then Color3.fromRGB(75, 240, 255) else Color3.fromRGB(255, 205, 58)
	local ringColor = if isFinisher then Color3.fromRGB(255, 224, 65) else Color3.fromRGB(255, 245, 170)

	local markerModel, corePart = buildCrackModel(worldPos, faceNormal, coreColor, isFinisher)

	-- Interactive BillboardGui MUST live in PlayerGui with Adornee for clicks/taps to fire reliably
	local gui = Instance.new("BillboardGui")
	gui.Name = "FractureSpotGui"
	gui.Adornee = corePart
	gui.Size = UDim2.fromOffset(108, 124)
	gui.AlwaysOnTop = true
	gui.Active = true
	gui.MaxDistance = 80
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = gui

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 0.6
	uiScale.Parent = root
	TweenService:Create(uiScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	local btn = Instance.new("TextButton")
	btn.Name = "WeakSpotBtn"
	btn.Size = UDim2.fromOffset(96, 96)
	btn.Position = UDim2.new(0.5, 0, 0, 48)
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	btn.BackgroundTransparency = 1
	btn.AutoButtonColor = false
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.Parent = root

	-- Outer shrinking countdown ring
	local ring = Instance.new("Frame")
	ring.Name = "CountdownRing"
	ring.Size = UDim2.fromOffset(94, 94)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Parent = btn
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(1, 0)
	ringCorner.Parent = ring
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Thickness = 3.0
	ringStroke.Color = ringColor
	ringStroke.Parent = ring

	-- Translucent bullseye ring so the 3D crack shines through
	local bullseye = Instance.new("Frame")
	bullseye.Name = "BullseyeRing"
	bullseye.Size = UDim2.fromOffset(50, 50)
	bullseye.Position = UDim2.fromScale(0.5, 0.5)
	bullseye.AnchorPoint = Vector2.new(0.5, 0.5)
	bullseye.BackgroundColor3 = coreColor
	bullseye.BackgroundTransparency = 0.80
	bullseye.BorderSizePixel = 0
	bullseye.Parent = btn
	local bullCorner = Instance.new("UICorner")
	bullCorner.CornerRadius = UDim.new(1, 0)
	bullCorner.Parent = bullseye
	local bullStroke = Instance.new("UIStroke")
	bullStroke.Thickness = 3.2
	bullStroke.Color = coreColor
	bullStroke.Parent = bullseye

	-- 4 sharp crosshair ticks (N, S, E, W)
	local tickSpecs = {
		{ size = UDim2.fromOffset(4, 14), pos = UDim2.new(0.5, 0, 0.5, -26) },
		{ size = UDim2.fromOffset(4, 14), pos = UDim2.new(0.5, 0, 0.5, 26) },
		{ size = UDim2.fromOffset(14, 4), pos = UDim2.new(0.5, -26, 0.5, 0) },
		{ size = UDim2.fromOffset(14, 4), pos = UDim2.new(0.5, 26, 0.5, 0) },
	}
	for idx, spec in ipairs(tickSpecs) do
		local tick = Instance.new("Frame")
		tick.Name = "Tick_" .. idx
		tick.Size = spec.size
		tick.Position = spec.pos
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.BackgroundColor3 = Color3.new(1, 1, 1)
		tick.BorderSizePixel = 0
		tick.Parent = btn
		local tc = Instance.new("UICorner")
		tc.CornerRadius = UDim.new(0, 2)
		tc.Parent = tick
		local ts = Instance.new("UIStroke")
		ts.Thickness = 1.4
		ts.Color = Color3.fromRGB(16, 16, 20)
		ts.Parent = tick
	end

	-- Crisp center bullseye dot
	local centerDot = Instance.new("Frame")
	centerDot.Name = "CenterDot"
	centerDot.Size = UDim2.fromOffset(12, 12)
	centerDot.Position = UDim2.fromScale(0.5, 0.5)
	centerDot.AnchorPoint = Vector2.new(0.5, 0.5)
	centerDot.BackgroundColor3 = Color3.new(1, 1, 1)
	centerDot.BorderSizePixel = 0
	centerDot.Parent = btn
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = centerDot
	local dotStroke = Instance.new("UIStroke")
	dotStroke.Thickness = 1.6
	dotStroke.Color = Color3.fromRGB(16, 16, 20)
	dotStroke.Parent = centerDot

	-- Crisp dark pill below the crosshair with white outlined text
	local tagPill = Instance.new("Frame")
	tagPill.Name = "TagPill"
	tagPill.Size = UDim2.fromOffset(92, 22)
	tagPill.Position = UDim2.new(0.5, 0, 1, -2)
	tagPill.AnchorPoint = Vector2.new(0.5, 1)
	tagPill.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
	tagPill.BackgroundTransparency = 0.12
	tagPill.BorderSizePixel = 0
	tagPill.Parent = root
	local tagCorner = Instance.new("UICorner")
	tagCorner.CornerRadius = UDim.new(0, 6)
	tagCorner.Parent = tagPill
	local tagStroke = Instance.new("UIStroke")
	tagStroke.Thickness = 2.0
	tagStroke.Color = coreColor
	tagStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tagStroke.Parent = tagPill

	local tagLbl = Instance.new("TextLabel")
	tagLbl.Name = "TagLabel"
	tagLbl.Size = UDim2.fromScale(1, 1)
	tagLbl.BackgroundTransparency = 1
	tagLbl.Font = Enum.Font.GothamBlack
	tagLbl.Text = if isFinisher then "FINISHER!" else string.format("CLICK! %d/%d", step, chainLen)
	tagLbl.TextSize = 12
	tagLbl.TextColor3 = Color3.new(1, 1, 1)
	tagLbl.Parent = tagPill
	local lblStroke = Instance.new("UIStroke")
	lblStroke.Thickness = 1.5
	lblStroke.Color = Color3.fromRGB(0, 0, 0)
	lblStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	lblStroke.Parent = tagLbl

	local hoverInfo = TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	btn.MouseEnter:Connect(function()
		TweenService:Create(uiScale, hoverInfo, { Scale = 1.08 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, hoverInfo, { Scale = 1.0 }):Play()
	end)

	local spot: ActiveSpot = {
		marker = markerModel,
		gui = gui,
		hitStep = step,
		worldPos = worldPos,
		clicked = false,
	}
	currentSpot = spot

	local winSec = GameConfig.TRAINING_MINIGAME.spotWindowSec
	TweenService:Create(ring, TweenInfo.new(winSec, Enum.EasingStyle.Linear), {
		Size = UDim2.fromOffset(48, 48),
	}):Play()

	btn.Activated:Connect(function()
		if spot.clicked or currentSpot ~= spot then
			return
		end
		spot.clicked = true
		lastHitWorldPos = spot.worldPos
		destroyActiveSpot()
		playSfx(AUDIO_CRACK, 0.42, 1.15 + (step - 1) * 0.15)
		if depsRef then
			depsRef.onHit(step, spot.worldPos)
		end
	end)

	return spot
end

local function showChainCallout(tierName: string, multiplier: number, powerAwarded: number, color: Color3)
	if not rootScreenGui then
		return
	end
	if activeBanner and activeBanner.Parent then
		activeBanner:Destroy()
	end
	bannerToken += 1
	local myToken = bannerToken

	local banner = UiKit.makeFrame({
		name = "TrainingBonusBanner",
		size = UDim2.fromOffset(320, 42),
		position = UDim2.new(0.5, 0, 1, -196),
		anchorPoint = Vector2.new(0.5, 1),
		color = Color3.fromRGB(32, 34, 42),
		radius = 4,
		strokeColor = color,
		strokeThickness = 3,
		parent = rootScreenGui,
	})
	banner.ZIndex = 16
	activeBanner = banner

	local multText = if multiplier > 1 then string.format("%s (%dx)  +%s PWR", tierName, multiplier, DrillMath.formatNumber(powerAwarded)) else string.format("%s  +%s PWR", tierName, DrillMath.formatNumber(powerAwarded))
	local lbl = UiKit.makeLabel({
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.fromOffset(8, 0),
		text = multText,
		color = color,
		textSize = if multiplier >= 4 then 16 else 14,
		textStroke = true,
		textStrokeThickness = 2.4,
		truncate = true,
		parent = banner,
	})
	lbl.ZIndex = 17

	local scale = Instance.new("UIScale")
	scale.Scale = 0.72
	scale.Parent = banner
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	task.delay(2.0, function()
		if bannerToken ~= myToken or not banner.Parent then
			return
		end
		local tw = TweenService:Create(banner, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			BackgroundTransparency = 1,
		})
		TweenService:Create(lbl, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			TextTransparency = 1,
		}):Play()
		tw:Play()
		tw.Completed:Connect(function()
			if banner.Parent then
				banner:Destroy()
			end
		end)
	end)
end

local function randomRoundDelay(): number
	local minSec = GameConfig.TRAINING_MINIGAME.roundIntervalMinSec
	local maxSec = GameConfig.TRAINING_MINIGAME.roundIntervalMaxSec
	return minSec + math.random() * (maxSec - minSec)
end

function TrainingMinigame.init(screenGui: ScreenGui, deps: Deps)
	rootScreenGui = screenGui
	depsRef = deps
end

function TrainingMinigame.start(boulder: BasePart)
	TrainingMinigame.stop()
	activeBoulder = boulder
	lastHitWorldPos = nil

	loopThread = task.spawn(function()
		local cfg = GameConfig.TRAINING_MINIGAME
		-- Initial delay so player settles into drilling stance before first weak spot appears
		task.wait(1.6)

		while activeBoulder == boulder and boulder.Parent do
			if depsRef and depsRef.isPaused() then
				task.wait(0.35)
				continue
			end

			local completedChain = true
			for step = 1, cfg.chainLength do
				if activeBoulder ~= boulder or not boulder.Parent then
					completedChain = false
					break
				end
				if depsRef and depsRef.isPaused() then
					completedChain = false
					break
				end

				local spot = spawnWeakSpot(boulder, step, cfg.chainLength)
				if not spot then
					completedChain = false
					break
				end

				local deadline = os.clock() + cfg.spotWindowSec
				while os.clock() < deadline and not spot.clicked and activeBoulder == boulder and boulder.Parent do
					if depsRef and depsRef.isPaused() then
						destroyActiveSpot()
						completedChain = false
						break
					end
					task.wait(0.05)
				end

				if not spot.clicked then
					destroyActiveSpot()
					completedChain = false
					break
				end

				if step < cfg.chainLength then
					task.wait(0.22)
				end
			end

			local waitTime = if completedChain then randomRoundDelay() else randomRoundDelay()
			task.wait(waitTime)
		end
	end)
end

function TrainingMinigame.stop()
	activeBoulder = nil
	lastHitWorldPos = nil
	if loopThread then
		task.cancel(loopThread)
		loopThread = nil
	end
	destroyActiveSpot()
	if activeBanner and activeBanner.Parent then
		activeBanner:Destroy()
		activeBanner = nil
	end
end

function TrainingMinigame.onServerHitResult(result: any)
	if type(result) ~= "table" then
		return
	end
	local lp = Players.LocalPlayer
	if not lp then
		return
	end

	local powerAwarded = tonumber(result.powerAwarded) or 0
	local multiplier = tonumber(result.multiplier) or 1
	local tierName = if type(result.tierName) == "string" then result.tierName else "CRACK!"
	local isComplete = (result.isChainComplete == true)
	local cTable = result.color
	local color = if type(cTable) == "table" and #cTable >= 3
		then Color3.fromRGB(cTable[1], cTable[2], cTable[3])
		else Color3.fromRGB(255, 205, 72)

	if isComplete then
		local intensity = if multiplier >= 8 then 1.75 elseif multiplier >= 4 then 1.45 elseif multiplier >= 2 then 1.2 else 0.9
		if multiplier >= 4 then
			playSfx(AUDIO_JACKPOT, 0.56, 1.05)
			playSfx(AUDIO_SHATTER, 0.48, 0.95)
		elseif multiplier >= 2 then
			playSfx(AUDIO_CHIME, 0.52, 1.12)
			playSfx(AUDIO_SHATTER, 0.44, 1.05)
		else
			playSfx(AUDIO_SHATTER, 0.36, 1.1)
		end
		local label = if multiplier >= 2 then tierName else "CHAIN!"
		TrainingAnimator.triggerHitImpact(lp, intensity, color, lastHitWorldPos, label, powerAwarded)
		showChainCallout(tierName, multiplier, powerAwarded, color)
	else
		TrainingAnimator.triggerHitImpact(lp, 0.65, color, lastHitWorldPos, nil, powerAwarded)
	end
end

return TrainingMinigame
