--!strict
-- Handles the right-side frameless Power Gauge minigame with camera pan,
-- cutaway Earth Column plunge camera + VFX, and frameless silhouette RNG reveal
-- with glowing golden-yellow sunburst aura.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)
local StratumDeposits = require(ReplicatedStorage.Shared.StratumDeposits)
local UiKit = require(script.Parent.UiKit)
local StratumSignController = require(script.Parent.StratumSignController)
local DepositVisuals = require(script.Parent.DepositVisuals)

local CutawayDirector = {}

local DECK_Y = GameConfig.TOTAL_COLUMN_HEIGHT
local savedPreDrillCamType: Enum.CameraType? = nil
local savedPreDrillCamCF: CFrame? = nil
local savedPreDrillCamFov: number? = nil

function CutawayDirector.restoreCamera()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if savedPreDrillCamType ~= nil then
		cam.CameraType = if savedPreDrillCamType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else savedPreDrillCamType
		if savedPreDrillCamCF then
			cam.CFrame = savedPreDrillCamCF
		end
	elseif cam.CameraType == Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Custom
	end
	if savedPreDrillCamFov ~= nil then
		cam.FieldOfView = savedPreDrillCamFov
	else
		cam.FieldOfView = 70
	end
	savedPreDrillCamType = nil
	savedPreDrillCamCF = nil
	savedPreDrillCamFov = nil
end

local function depthToWorldY(depthMeters: number): number
	local topY = DECK_Y
	for _, s in ipairs(GameConfig.STRATA) do
		local bottomY = topY - s.visualHeight
		if depthMeters <= s.maxDepth then
			local span = math.max(1, s.maxDepth - s.minDepth)
			local alpha = math.clamp((depthMeters - s.minDepth) / span, 0, 1)
			return topY - alpha * s.visualHeight
		end
		topY = bottomY
	end
	return 2
end

local function worldYToDepth(worldY: number): number
	local topY = DECK_Y
	for _, s in ipairs(GameConfig.STRATA) do
		local bottomY = topY - s.visualHeight
		if worldY >= bottomY then
			local alpha = math.clamp((topY - worldY) / math.max(1, s.visualHeight), 0, 1)
			return math.floor(s.minDepth + alpha * (s.maxDepth - s.minDepth) + 0.5)
		end
		topY = bottomY
	end
	return GameConfig.MAX_DEPTH
end

local GREEN_COLOR = Color3.fromRGB(65, 245, 125)
local GOLD_COLOR = Color3.fromRGB(250, 215, 55)
local ORANGE_COLOR = Color3.fromRGB(255, 125, 45)
local CRIMSON_COLOR = Color3.fromRGB(225, 55, 65)

local function sampleGaugeColor(dist: number): Color3
	if dist <= 0.055 then
		return GREEN_COLOR
	elseif dist <= 0.16 then
		return GREEN_COLOR:Lerp(GOLD_COLOR, (dist - 0.055) / (0.16 - 0.055))
	elseif dist <= 0.34 then
		return GOLD_COLOR:Lerp(ORANGE_COLOR, (dist - 0.16) / (0.34 - 0.16))
	else
		local t = math.clamp((dist - 0.34) / (0.58 - 0.34), 0, 1)
		return ORANGE_COLOR:Lerp(CRIMSON_COLOR, t)
	end
end

local AUDIO_MOTOR = "rbxassetid://9125450626"
local AUDIO_SOIL = "rbxassetid://9118771226"
local AUDIO_ROCK_GRIND = "rbxassetid://9113807243"
local AUDIO_DEEP_RUMBLE = "rbxassetid://1843827784"
local AUDIO_ENTRY_DIRT = "rbxassetid://9114099903"
local AUDIO_ROCK_BREAK = "rbxassetid://9118588165"
local AUDIO_SHATTER = "rbxassetid://9125930310"

local AUDIO_REVEAL_TICK = "rbxassetid://9126029394"
local AUDIO_REVEAL_COMMON = "rbxassetid://96659579913194"
local AUDIO_REVEAL_BLING = "rbxassetid://4612374036"
local AUDIO_REVEAL_RARE = "rbxassetid://80777027985562"
local AUDIO_REVEAL_CHIME = "rbxassetid://85343009717356"
local AUDIO_REVEAL_JACKPOT = "rbxassetid://126452360116772"
local AUDIO_REVEAL_FANFARE = "rbxassetid://124020670395643"
local AUDIO_REVEAL_MUTATION = "rbxassetid://135385970610304"
local AUDIO_GAUGE_PERFECT = "rbxassetid://9126073001"
local AUDIO_RECORD_CHIME = "rbxassetid://85343009717356"

local function playOneShotSfx(name: string, soundId: string, volume: number, speed: number, maxLifeSec: number?)
	local s = Instance.new("Sound")
	s.Name = name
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
	task.delay(maxLifeSec or 5.0, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

local function playRevealTick(progress: number, autoMode: boolean)
	local s = Instance.new("Sound")
	s.Name = "RevealTick"
	s.SoundId = AUDIO_REVEAL_TICK
	s.Volume = if autoMode then 0.26 else 0.42
	s.PlaybackSpeed = 0.92 + math.clamp(progress, 0, 1) * 0.62
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		if s.Parent then
			s:Destroy()
		end
	end)
	task.delay(1.0, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

local function playExcavatedSfx(rarityId: string, mutationId: string, isNewDiscovery: boolean, autoMode: boolean)
	local existing = SoundService:FindFirstChild("PlungeRevealAudio")
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "PlungeRevealAudio"
	folder.Parent = SoundService

	local gain = if autoMode then 0.65 else 1.0
	local function spawnHit(name: string, soundId: string, volume: number, speed: number, delaySec: number?)
		local function trigger()
			if not folder.Parent then
				return
			end
			local s = Instance.new("Sound")
			s.Name = name
			s.SoundId = soundId
			s.Volume = volume * gain
			s.PlaybackSpeed = speed
			s.Parent = folder
			s:Play()
		end
		if delaySec and delaySec > 0 then
			task.delay(delaySec, trigger)
		else
			trigger()
		end
	end

	if rarityId == "Legendary" or rarityId == "Mythic" then
		local isMythic = rarityId == "Mythic"
		spawnHit("RevealJackpot", AUDIO_REVEAL_JACKPOT, 0.78, if isMythic then 1.08 else 1.0)
		spawnHit("RevealFanfare", AUDIO_REVEAL_FANFARE, 0.76, if isMythic then 1.06 else 1.0)
		spawnHit("RevealBling", AUDIO_REVEAL_BLING, 0.62, 1.08)
	elseif rarityId == "Rare" or rarityId == "Epic" then
		local isEpic = rarityId == "Epic"
		spawnHit("RevealBurst", AUDIO_REVEAL_RARE, 0.76, if isEpic then 1.08 else 1.0)
		spawnHit("RevealChime", AUDIO_REVEAL_CHIME, 0.60, if isEpic then 1.12 else 1.0)
		spawnHit("RevealBling", AUDIO_REVEAL_BLING, 0.52, 1.02)
	else
		local isUncommon = rarityId == "Uncommon"
		spawnHit("RevealUpbeat", AUDIO_REVEAL_COMMON, 0.72, if isUncommon then 1.08 else 1.0)
		spawnHit("RevealBling", AUDIO_REVEAL_BLING, 0.45, if isUncommon then 1.06 else 0.98)
	end

	if isNewDiscovery and rarityId ~= "Legendary" and rarityId ~= "Mythic" then
		spawnHit("DiscoveryPop", AUDIO_REVEAL_CHIME, 0.50, 1.18, 0.04)
	end

	if mutationId ~= "Normal" then
		local mutPitch = if mutationId == "Crystalline"
			then 1.14
			elseif mutationId == "Molten" then 0.90
			elseif mutationId == "Void" then 0.82
			else 1.0
		spawnHit("MutationShimmer", AUDIO_REVEAL_MUTATION, 0.56, mutPitch, 0.06)
	end

	task.delay(4.5, function()
		if folder.Parent then
			folder:Destroy()
		end
	end)
end

type StratumAudioProfile = {
	motorVol: number,
	motorPitch: number,
	highGain: number,
	midGain: number,
	lowGain: number,
	distLevel: number,
	soilVol: number,
	soilPitch: number,
	rockVol: number,
	rockPitch: number,
	rumbleVol: number,
}

local STRATUM_AUDIO: { [number]: StratumAudioProfile } = {
	[1] = { motorVol = 0.24, motorPitch = 0.84, highGain = -16, midGain = -5, lowGain = 4, distLevel = 0.00, soilVol = 0.62, soilPitch = 1.00, rockVol = 0.00, rockPitch = 0.90, rumbleVol = 0.08 },
	[2] = { motorVol = 0.30, motorPitch = 0.90, highGain = -11, midGain = -2, lowGain = 3, distLevel = 0.04, soilVol = 0.52, soilPitch = 0.92, rockVol = 0.14, rockPitch = 0.95, rumbleVol = 0.12 },
	[3] = { motorVol = 0.38, motorPitch = 1.00, highGain = -4, midGain = 2, lowGain = 2, distLevel = 0.12, soilVol = 0.22, soilPitch = 0.88, rockVol = 0.36, rockPitch = 1.02, rumbleVol = 0.18 },
	[4] = { motorVol = 0.44, motorPitch = 1.08, highGain = 1, midGain = 4, lowGain = 2, distLevel = 0.20, soilVol = 0.06, soilPitch = 0.85, rockVol = 0.50, rockPitch = 1.12, rumbleVol = 0.24 },
	[5] = { motorVol = 0.48, motorPitch = 0.98, highGain = 3, midGain = 5, lowGain = 4, distLevel = 0.28, soilVol = 0.00, soilPitch = 0.80, rockVol = 0.60, rockPitch = 0.96, rumbleVol = 0.34 },
	[6] = { motorVol = 0.54, motorPitch = 0.92, highGain = 4, midGain = 6, lowGain = 6, distLevel = 0.36, soilVol = 0.00, soilPitch = 0.80, rockVol = 0.68, rockPitch = 0.88, rumbleVol = 0.44 },
	[7] = { motorVol = 0.56, motorPitch = 0.88, highGain = 2, midGain = 5, lowGain = 8, distLevel = 0.42, soilVol = 0.00, soilPitch = 0.80, rockVol = 0.58, rockPitch = 0.82, rumbleVol = 0.56 },
	[8] = { motorVol = 0.60, motorPitch = 1.02, highGain = 5, midGain = 6, lowGain = 9, distLevel = 0.48, soilVol = 0.00, soilPitch = 0.80, rockVol = 0.54, rockPitch = 0.78, rumbleVol = 0.64 },
}

local function createDrillAudioController(autoMode: boolean)
	local existing = SoundService:FindFirstChild("PlungeDrillAudio")
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "PlungeDrillAudio"
	folder.Parent = SoundService

	local gainScale = if autoMode then 0.65 else 1.0

	local function makeSound(name: string, soundId: string, looped: boolean, volume: number, speed: number): Sound
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = soundId
		s.Looped = looped
		s.Volume = volume * gainScale
		s.PlaybackSpeed = speed
		s.Parent = folder
		return s
	end

	local motorSound = makeSound("MotorLoop", AUDIO_MOTOR, true, 0.24, 0.84)
	local eq = Instance.new("EqualizerSoundEffect")
	eq.Priority = 1
	eq.LowGain = 4
	eq.MidGain = -5
	eq.HighGain = -16
	eq.Parent = motorSound

	local dist = Instance.new("DistortionSoundEffect")
	dist.Priority = 2
	dist.Level = 0
	dist.Enabled = true
	dist.Parent = motorSound

	local soilSound = makeSound("SoilLoop", AUDIO_SOIL, true, 0.55, 1.0)
	local rockSound = makeSound("RockGrindLoop", AUDIO_ROCK_GRIND, true, 0.0, 0.95)
	local rumbleSound = makeSound("DeepRumbleLoop", AUDIO_DEEP_RUMBLE, true, 0.08, 0.88)

	local entryDirtSound = makeSound("EntryDirt", AUDIO_ENTRY_DIRT, false, 0.72, 1.0)
	local rockBreakSound = makeSound("RockBreak", AUDIO_ROCK_BREAK, false, 0.75, 1.0)
	local shatterSound = makeSound("RockShatter", AUDIO_SHATTER, false, 0.50, 1.0)

	local fadingOut = false

	return {
		start = function()
			motorSound:Play()
			soilSound:Play()
			rockSound:Play()
			rumbleSound:Play()
		end,
		startWindup = function()
			if not folder.Parent then
				return
			end
			motorSound.Volume = 0.06 * gainScale
			motorSound.PlaybackSpeed = 0.50
			eq.HighGain = -18
			eq.MidGain = -6
			eq.LowGain = 2
			dist.Level = 0
			rumbleSound.Volume = 0.03 * gainScale
			rumbleSound.PlaybackSpeed = 0.72
			soilSound.Volume = 0
			rockSound.Volume = 0
			motorSound:Play()
			rumbleSound:Play()
		end,
		updateWindup = function(progress: number, intensity: number)
			if fadingOut or not folder.Parent then
				return
			end
			local p = math.clamp(progress, 0, 1)
			local easedP = p ^ 1.35
			motorSound.Volume = (0.06 + (0.28 + 0.14 * intensity) * easedP) * gainScale
			motorSound.PlaybackSpeed = 0.50 + (0.58 + 0.26 * intensity) * easedP
			rumbleSound.Volume = (0.03 + (0.13 + 0.18 * intensity) * easedP) * gainScale
			rumbleSound.PlaybackSpeed = 0.72 + 0.24 * easedP
			eq.HighGain = -18 + (14 + 6 * intensity) * easedP
			dist.Level = 0.12 * intensity * easedP
		end,
		onImpactSlam = function(intensity: number)
			if not folder.Parent then
				return
			end
			if not motorSound.IsPlaying then
				motorSound:Play()
			end
			if not rumbleSound.IsPlaying then
				rumbleSound:Play()
			end
			soilSound.Volume = 0.55 * gainScale
			soilSound:Play()
			rockSound.Volume = 0.08 * gainScale
			rockSound:Play()
			entryDirtSound.Volume = (0.74 + 0.20 * intensity) * gainScale
			entryDirtSound.PlaybackSpeed = 0.94 + math.random() * 0.14
			entryDirtSound:Play()
			if intensity >= 0.35 then
				rockBreakSound.Volume = (0.42 + 0.40 * intensity) * gainScale
				rockBreakSound.PlaybackSpeed = 1.12 - 0.25 * intensity
				rockBreakSound:Play()
			end
		end,
		update = function(dt: number, stratumOrder: number, alpha: number, speedNorm: number?, timeScale: number?)
			if fadingOut or not folder.Parent then
				return
			end
			local prof = STRATUM_AUDIO[math.clamp(stratumOrder, 1, #STRATUM_AUDIO)]
			local lerpAlpha = math.clamp(dt * 8.5, 0, 1)
			local spd = math.clamp(speedNorm or 0, 0, 1)
			local ts = math.clamp(timeScale or 1, 0.20, 1)
			local slowAmt = math.clamp((1 - ts) / 0.80, 0, 1)
			local slowPitch = 0.56 + 0.44 * ts
			local speedFactor = ((1 - alpha * 0.24) + spd * 0.12) * slowPitch

			motorSound.Volume += (prof.motorVol * gainScale - motorSound.Volume) * lerpAlpha
			motorSound.PlaybackSpeed += (prof.motorPitch * speedFactor - motorSound.PlaybackSpeed) * lerpAlpha
			eq.HighGain += ((prof.highGain - slowAmt * 11) - eq.HighGain) * lerpAlpha
			eq.MidGain += (prof.midGain - eq.MidGain) * lerpAlpha
			eq.LowGain += (prof.lowGain - eq.LowGain) * lerpAlpha
			dist.Level += (prof.distLevel - dist.Level) * lerpAlpha

			soilSound.Volume += (prof.soilVol * gainScale - soilSound.Volume) * lerpAlpha
			soilSound.PlaybackSpeed += (prof.soilPitch * (0.95 + (1 - alpha) * 0.1) * slowPitch - soilSound.PlaybackSpeed) * lerpAlpha

			rockSound.Volume += (prof.rockVol * gainScale - rockSound.Volume) * lerpAlpha
			rockSound.PlaybackSpeed += (prof.rockPitch * speedFactor - rockSound.PlaybackSpeed) * lerpAlpha

			local targetRumble = (prof.rumbleVol + spd * 0.08 + slowAmt * 0.12) * gainScale
			rumbleSound.Volume += (targetRumble - rumbleSound.Volume) * lerpAlpha
		end,
		onSurfaceEntry = function()
			if not folder.Parent then
				return
			end
			entryDirtSound.PlaybackSpeed = 0.95 + math.random() * 0.14
			entryDirtSound:Play()
		end,
		onStratumBreach = function(stratumOrder: number)
			if not folder.Parent then
				return
			end
			local hardness = math.clamp((stratumOrder - 1) / 7, 0, 1)
			rockBreakSound.Volume = (0.45 + hardness * 0.45) * gainScale
			rockBreakSound.PlaybackSpeed = 1.15 - hardness * 0.35
			rockBreakSound:Play()
			if stratumOrder >= 4 then
				shatterSound.Volume = (0.32 + hardness * 0.30) * gainScale
				shatterSound.PlaybackSpeed = 1.05 - hardness * 0.22
				shatterSound:Play()
				task.delay(0.85, function()
					if shatterSound.Parent then
						shatterSound:Stop()
					end
				end)
			end
		end,
		fadeOut = function(durationSec: number)
			fadingOut = true
			if not folder.Parent then
				return
			end
			local ti = TweenInfo.new(durationSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(motorSound, ti, { Volume = 0, PlaybackSpeed = 0.45 }):Play()
			TweenService:Create(soilSound, ti, { Volume = 0 }):Play()
			TweenService:Create(rockSound, ti, { Volume = 0 }):Play()
			TweenService:Create(rumbleSound, ti, { Volume = 0 }):Play()
		end,
		destroy = function()
			for _, child in ipairs(folder:GetChildren()) do
				if child:IsA("Sound") then
					child:Stop()
				end
			end
			folder:Destroy()
		end,
	}
end

type BoreChunk = {
	part: Part,
	pos: Vector3,
	vel: Vector3,
	rot: Vector3,
	spin: Vector3,
	baseSize: Vector3,
	age: number,
	life: number,
}

type BoreRing = {
	parts: { Part },
	origin: Vector3,
	age: number,
	life: number,
}

local function createBoreEffectController(colX: number, wallFaceZ: number, deckY: number, bitScale: number)
	local existing = Workspace:FindFirstChild("PlungeBoreVFX")
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "PlungeBoreVFX"
	folder.Parent = Workspace

	local boreWidth = 5.4 * bitScale
	local tipOffset = 5.2 * bitScale
	local rimSpacing = 4.8
	local maxRimChips = 90
	local maxChunks = 28

	local function makeVfxPart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = folder
		return p
	end

	local tipPocket = makeVfxPart(
		"TipPocket",
		Vector3.new(boreWidth * 1.18, 2.2 * bitScale, 0.56),
		CFrame.new(colX, deckY + 2, wallFaceZ + 0.28),
		Color3.fromRGB(45, 32, 22),
		Enum.Material.Slate
	)
	tipPocket.Transparency = 1

	local activeSegOrder = -1
	local activeSegTopY = deckY
	local activeCavity: Part? = nil
	local activeWallL: Part? = nil
	local activeWallR: Part? = nil
	local nextChipY = deckY - 1.5
	local rimChipCount = 0
	local chunkSpawnAccum = 0

	local chunks: { BoreChunk } = {}
	local rings: { BoreRing } = {}

	local function spawnFlyingChunk(origin: Vector3, color: Color3, material: Enum.Material, sizeScale: number, speedMult: number)
		if #chunks >= maxChunks then
			local oldest = table.remove(chunks, 1)
			if oldest and oldest.part.Parent then
				oldest.part:Destroy()
			end
		end
		local s = (0.45 + math.random() * 0.55) * sizeScale * bitScale
		local baseSize = Vector3.new(s * (0.8 + math.random() * 0.5), s * (0.7 + math.random() * 0.5), s * (0.8 + math.random() * 0.5))
		local p = makeVfxPart("DebrisChunk", baseSize, CFrame.new(origin), color, material)
		local sideSign = if math.random() < 0.5 then -1 else 1
		local vx = sideSign * (7 + math.random() * 14) * speedMult
		local vy = (11 + math.random() * 16) * speedMult
		local vz = (8 + math.random() * 13) * speedMult
		table.insert(chunks, {
			part = p,
			pos = origin,
			vel = Vector3.new(vx, vy, vz),
			rot = Vector3.new(math.random() * 6, math.random() * 6, math.random() * 6),
			spin = Vector3.new((math.random() - 0.5) * 14, (math.random() - 0.5) * 14, (math.random() - 0.5) * 14),
			baseSize = baseSize,
			age = 0,
			life = 0.52 + math.random() * 0.30,
		})
	end

	local function startSegment(stratum: GameConfig.StratumDef, topY: number)
		activeSegOrder = stratum.order
		activeSegTopY = topY
		local cavityColor = stratum.color:Lerp(Color3.fromRGB(14, 10, 14), 0.72)
		local cavityMat = if stratum.material == Enum.Material.Neon then Enum.Material.CrackedLava else stratum.material
		local rimColor = stratum.color:Lerp(Color3.new(0, 0, 0), 0.28)
		local rimMat = if stratum.material == Enum.Material.Neon then Enum.Material.CrackedLava else stratum.material

		activeCavity = makeVfxPart(
			"BoreCavity_" .. stratum.id,
			Vector3.new(boreWidth, 0.2, 0.28),
			CFrame.new(colX, topY - 0.1, wallFaceZ + 0.14),
			cavityColor,
			cavityMat
		)
		activeWallL = makeVfxPart(
			"BoreWallL_" .. stratum.id,
			Vector3.new(0.85 * bitScale, 0.2, 0.72),
			CFrame.new(colX - boreWidth * 0.52, topY - 0.1, wallFaceZ + 0.36),
			rimColor,
			rimMat
		)
		activeWallR = makeVfxPart(
			"BoreWallR_" .. stratum.id,
			Vector3.new(0.85 * bitScale, 0.2, 0.72),
			CFrame.new(colX + boreWidth * 0.52, topY - 0.1, wallFaceZ + 0.36),
			rimColor,
			rimMat
		)
	end

	return {
		triggerSurfaceEntry = function(stratum: GameConfig.StratumDef)
			local grassCol = Color3.fromRGB(86, 188, 72)
			local dirtCol = stratum.color:Lerp(Color3.new(0, 0, 0), 0.22)
			for i = 1, 8 do
				local side = if i <= 4 then -1 else 1
				local idx = if i <= 4 then i else (i - 4)
				local xOff = side * (boreWidth * 0.42 + idx * 0.65 * bitScale)
				local clodSize = Vector3.new(1.1 + (idx % 2) * 0.4, 0.75 + math.random() * 0.45, 1.05) * bitScale
				local clodColor = if idx % 2 == 0 then grassCol else dirtCol
				local clodMat = if idx % 2 == 0 then Enum.Material.Grass else stratum.material
				makeVfxPart(
					"SurfaceClod_" .. i,
					clodSize,
					CFrame.new(colX + xOff, deckY + clodSize.Y * 0.35, wallFaceZ + 0.65)
						* CFrame.Angles(math.rad((math.random() - 0.5) * 28), math.rad(math.random() * 45), math.rad(side * (16 + idx * 5))),
					clodColor,
					clodMat
				)
			end
			for _ = 1, 8 do
				spawnFlyingChunk(Vector3.new(colX + (math.random() - 0.5) * boreWidth * 0.6, deckY + 0.4, wallFaceZ + 0.8), dirtCol, stratum.material, 1.15, 1.1)
			end
		end,
		triggerImpactShockwave = function(stratum: GameConfig.StratumDef, intensity: number)
			local ringOrigin = Vector3.new(colX, deckY + 0.6, wallFaceZ + 0.75)
			local isHigh = intensity >= 0.5
			local shardParts: { Part } = {}
			local shardMat = if isHigh then Enum.Material.Neon else stratum.material
			local shardColor = if isHigh then Color3.fromRGB(255, 212, 65) else stratum.color:Lerp(Color3.new(1, 1, 1), 0.2)
			for i = 1, 4 do
				local p = makeVfxPart(
					"ImpactShard_" .. i,
					Vector3.new((1.6 + intensity * 0.8) * bitScale, 0.45 * bitScale, 0.45 * bitScale),
					CFrame.new(ringOrigin),
					shardColor,
					shardMat
				)
				table.insert(shardParts, p)
			end
			table.insert(rings, {
				parts = shardParts,
				origin = ringOrigin,
				age = 0,
				life = 0.46,
			})
			local extraChunks = math.floor(6 + intensity * 10)
			local speedMult = 1.15 + intensity * 0.45
			for _ = 1, extraChunks do
				spawnFlyingChunk(
					Vector3.new(colX + (math.random() - 0.5) * boreWidth * 0.75, deckY + 0.5, wallFaceZ + 0.85),
					stratum.color,
					stratum.material,
					1.2 + intensity * 0.25,
					speedMult
				)
			end
		end,
		triggerStratumBreach = function(stratum: GameConfig.StratumDef, curY: number)
			local curTipY = math.min(deckY, curY - tipOffset)
			local ringOrigin = Vector3.new(colX, curTipY + 0.5, wallFaceZ + 0.58)
			local shardParts: { Part } = {}
			local shardMat = if stratum.order >= 6 then Enum.Material.Neon else stratum.material
			local shardColor = if stratum.order >= 6 then stratum.color else stratum.color:Lerp(Color3.new(1, 1, 1), 0.25)
			for i = 1, 4 do
				local p = makeVfxPart(
					"BreachShard_" .. i,
					Vector3.new(1.5 * bitScale, 0.42 * bitScale, 0.42 * bitScale),
					CFrame.new(ringOrigin),
					shardColor,
					shardMat
				)
				table.insert(shardParts, p)
			end
			table.insert(rings, {
				parts = shardParts,
				origin = ringOrigin,
				age = 0,
				life = 0.42,
			})
			for _ = 1, 8 do
				spawnFlyingChunk(
					Vector3.new(colX + (math.random() - 0.5) * boreWidth * 0.7, curTipY + 0.8, wallFaceZ + 0.75),
					stratum.color,
					if stratum.material == Enum.Material.Neon then Enum.Material.CrackedLava else stratum.material,
					1.35,
					1.25
				)
			end
		end,
		update = function(dt: number, curY: number, stratum: GameConfig.StratumDef, isDrilling: boolean)
			local curTipY = curY - tipOffset

			if curTipY < deckY then
				local clampedTipY = math.min(deckY - 0.1, curTipY)
				if activeSegOrder ~= stratum.order then
					local segTop = if activeSegOrder == -1 then deckY else math.max(clampedTipY + 0.2, activeSegTopY)
					if activeCavity then
						-- Anchor previous segment cleanly at transition Y before opening next stratum segment
						local prevEndY = clampedTipY
						local prevH = math.max(0.2, activeSegTopY - prevEndY)
						local prevMidY = activeSegTopY - prevH * 0.5
						activeCavity.Size = Vector3.new(boreWidth, prevH, 0.28)
						activeCavity.CFrame = CFrame.new(colX, prevMidY, wallFaceZ + 0.14)
						if activeWallL then
							activeWallL.Size = Vector3.new(0.85 * bitScale, prevH, 0.72)
							activeWallL.CFrame = CFrame.new(colX - boreWidth * 0.52, prevMidY, wallFaceZ + 0.36)
						end
						if activeWallR then
							activeWallR.Size = Vector3.new(0.85 * bitScale, prevH, 0.72)
							activeWallR.CFrame = CFrame.new(colX + boreWidth * 0.52, prevMidY, wallFaceZ + 0.36)
						end
						segTop = prevEndY
					end
					startSegment(stratum, segTop)
				end

				local h = math.max(0.2, activeSegTopY - clampedTipY)
				local midY = activeSegTopY - h * 0.5
				if activeCavity then
					activeCavity.Size = Vector3.new(boreWidth, h, 0.28)
					activeCavity.CFrame = CFrame.new(colX, midY, wallFaceZ + 0.14)
				end
				if activeWallL then
					activeWallL.Size = Vector3.new(0.85 * bitScale, h, 0.72)
					activeWallL.CFrame = CFrame.new(colX - boreWidth * 0.52, midY, wallFaceZ + 0.36)
				end
				if activeWallR then
					activeWallR.Size = Vector3.new(0.85 * bitScale, h, 0.72)
					activeWallR.CFrame = CFrame.new(colX + boreWidth * 0.52, midY, wallFaceZ + 0.36)
				end

				-- Chipped sidewall rubble along bore edges
				while nextChipY >= clampedTipY + 0.8 and rimChipCount < maxRimChips do
					local chipColor = stratum.color:Lerp(Color3.new(0, 0, 0), 0.22)
					local chipMat = if stratum.material == Enum.Material.Neon then Enum.Material.CrackedLava else stratum.material
					for _, side in ipairs({ -1, 1 }) do
						local cw = (0.75 + math.random() * 0.65) * bitScale
						local ch = (1.1 + math.random() * 1.1) * bitScale
						local xPos = colX + side * (boreWidth * 0.54 + (math.random() - 0.3) * 0.35)
						makeVfxPart(
							"RimChip",
							Vector3.new(cw, ch, 0.82),
							CFrame.new(xPos, nextChipY, wallFaceZ + 0.48) * CFrame.Angles(0, 0, math.rad((math.random() - 0.5) * 32)),
							chipColor,
							chipMat
						)
						rimChipCount += 1
					end
					nextChipY -= rimSpacing
				end

				-- Active cutting tip pocket glow/crater
				tipPocket.Transparency = if isDrilling then 0.08 else 0.35
				tipPocket.CFrame = CFrame.new(colX, clampedTipY + 0.75 * bitScale, wallFaceZ + 0.28)
				if stratum.order >= 5 then
					tipPocket.Material = Enum.Material.Neon
					tipPocket.Color = if stratum.order >= 7 then Color3.fromRGB(255, 130, 35) else Color3.fromRGB(255, 168, 72)
				else
					tipPocket.Material = Enum.Material.Slate
					tipPocket.Color = stratum.color:Lerp(Color3.fromRGB(18, 14, 14), 0.65)
				end

				-- Continuous flying soil/rock debris chunks
				if isDrilling then
					chunkSpawnAccum += dt
					while chunkSpawnAccum >= 0.042 do
						chunkSpawnAccum -= 0.042
						local chunkMat = if stratum.material == Enum.Material.Neon then Enum.Material.CrackedLava else stratum.material
						local chunkCol = if stratum.order >= 7 and math.random() < 0.35 then Color3.fromRGB(255, 135, 38) else stratum.color
						spawnFlyingChunk(
							Vector3.new(colX + (math.random() - 0.5) * boreWidth * 0.65, clampedTipY + 0.9, wallFaceZ + 0.85),
							chunkCol,
							chunkMat,
							0.95 + (stratum.order - 1) * 0.06,
							1.0
						)
					end
				end
			end

			-- Integrate ballistic debris chunks
			for i = #chunks, 1, -1 do
				local c = chunks[i]
				c.age += dt
				if c.age >= c.life then
					if c.part.Parent then
						c.part:Destroy()
					end
					table.remove(chunks, i)
				else
					c.vel = Vector3.new(c.vel.X, c.vel.Y - 82 * dt, c.vel.Z)
					c.pos += c.vel * dt
					c.rot += c.spin * dt
					local lifeFrac = c.age / c.life
					local shrink = math.max(0.15, 1 - lifeFrac * 0.72)
					c.part.Size = c.baseSize * shrink
					c.part.Transparency = math.clamp((lifeFrac - 0.55) / 0.45, 0, 1)
					c.part.CFrame = CFrame.new(c.pos) * CFrame.Angles(c.rot.X, c.rot.Y, c.rot.Z)
				end
			end

			-- Integrate stratum breach rings
			for i = #rings, 1, -1 do
				local r = rings[i]
				r.age += dt
				if r.age >= r.life then
					for _, p in ipairs(r.parts) do
						if p.Parent then
							p:Destroy()
						end
					end
					table.remove(rings, i)
				else
					local f = r.age / r.life
					local rad = (1.6 + f * 5.2) * bitScale
					for idx, p in ipairs(r.parts) do
						local ang = (idx - 1) * (math.pi * 0.5) + f * 0.8
						p.Transparency = f
						p.CFrame = CFrame.new(r.origin + Vector3.new(math.cos(ang) * rad, math.sin(ang) * rad * 0.45, 0))
							* CFrame.Angles(0, 0, ang + math.pi * 0.5)
					end
				end
			end
		end,
		destroy = function()
			folder:Destroy()
		end,
		getFolder = function(): Folder
			return folder
		end,
	}
end

function CutawayDirector.runPowerGauge(screenGui: ScreenGui, _bitId: string, currentStreak: number?): number?
	local sweetY = 0.14 + math.random() * 0.72
	local streakCount = currentStreak or 0

	-- Smoothly pan camera to frame the player character on the left-center while meter sits on the right
	local cam = Workspace.CurrentCamera
	if cam then
		if savedPreDrillCamType == nil then
			savedPreDrillCamType = cam.CameraType
			savedPreDrillCamCF = cam.CFrame
			savedPreDrillCamFov = cam.FieldOfView
		end
		local player = Players.LocalPlayer
		local char = player and player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			cam.CameraType = Enum.CameraType.Scriptable
			local pos = hrp.Position
			local panCF = CFrame.lookAt(
				pos + Vector3.new(-7.5, 5.2, -10.5),
				pos + Vector3.new(2.2, 0.8, 3.5)
			)
			TweenService:Create(cam, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = panCF }):Play()
		end
	end

	-- Invisible full-screen tap/click catcher (no dark dim overlay, no card background!)
	local clickLayer = Instance.new("TextButton")
	clickLayer.Name = "PowerGaugeOverlay"
	clickLayer.Size = UDim2.fromScale(1, 1)
	clickLayer.BackgroundTransparency = 1
	clickLayer.Text = ""
	clickLayer.AutoButtonColor = false
	clickLayer.BorderSizePixel = 0
	clickLayer.Modal = true
	clickLayer.ZIndex = 16
	clickLayer.Parent = screenGui

	-- Right-side frameless meter container (auto-scales to fit phones, tablets & laptops)
	local meterGroup = Instance.new("Frame")
	meterGroup.Name = "RightMeterGroup"
	meterGroup.Size = UDim2.fromOffset(170, 410)
	meterGroup.Position = UDim2.new(1, -24, 0.5, 0)
	meterGroup.AnchorPoint = Vector2.new(1, 0.5)
	meterGroup.BackgroundTransparency = 1
	meterGroup.ZIndex = 17
	meterGroup.Parent = clickLayer

	local meterScale = Instance.new("UIScale")
	local targetMeterScale = UiKit.fitScale(195, 435, 0.46, 0.84, 0.52, 1.12)
	meterScale.Scale = targetMeterScale * 0.88
	meterScale.Parent = meterGroup
	TweenService:Create(meterScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetMeterScale }):Play()
	UiKit.bindResponsive(meterGroup, function(vp: Vector2)
		local s = UiKit.fitScale(195, 435, 0.46, 0.84, 0.52, 1.12, vp)
		targetMeterScale = s
		meterScale.Scale = s
		local rightPad = if vp.X < 620 then 10 else 24
		meterGroup.Position = UDim2.new(1, -rightPad, 0.5, 0)
	end)

	-- Small X cancel button cleanly above the meter bar
	local cancelBtn = UiKit.makeButton({
		name = "CancelBtn",
		size = UDim2.fromOffset(32, 32),
		position = UDim2.new(0.5, 22, 0, 2),
		anchorPoint = Vector2.new(0.5, 0),
		text = "X",
		gradient = UiKit.Gradients.Danger,
		textSize = 18,
		radius = 4,
		strokeThickness = 2.6,
		parent = meterGroup,
	})
	cancelBtn.ZIndex = 24

	-- Vertical segmented stud meter bar (matching reference screenshot)
	local barHeight = 316
	local trackBezel = UiKit.makeFrame({
		name = "TrackBezel",
		size = UDim2.fromOffset(54, barHeight),
		position = UDim2.new(0.5, 22, 0, 42),
		anchorPoint = Vector2.new(0.5, 0),
		color = Color3.fromRGB(224, 226, 232),
		radius = 10,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 3.5,
		parent = meterGroup,
	})
	trackBezel.ClipsDescendants = true
	trackBezel.ZIndex = 18
	trackBezel:SetAttribute("SweetY", sweetY)

	-- Rising animated fill from the bottom of the bar (sits BELOW the green MAX zone & stud overlay so studs never squish!)
	local fillBar = Instance.new("Frame")
	fillBar.Name = "FillBar"
	fillBar.Size = UDim2.fromScale(1, 0)
	fillBar.Position = UDim2.fromScale(0, 1)
	fillBar.AnchorPoint = Vector2.new(0, 1)
	fillBar.BackgroundColor3 = GREEN_COLOR
	fillBar.BorderSizePixel = 0
	fillBar.ZIndex = 19
	fillBar.Parent = trackBezel

	-- Bright Green MAX sweet-spot zone ALWAYS visible on top of fillBar!
	local sweetBand = UiKit.makeFrame({
		name = "SweetSpotBand",
		size = UDim2.new(1, 0, 0.11, 0),
		position = UDim2.fromScale(0, sweetY),
		anchorPoint = Vector2.new(0, 0.5),
		color = Color3.fromRGB(58, 242, 74),
		transparency = 0.08,
		radius = 0,
		stroke = false,
		parent = trackBezel,
	})
	sweetBand.ZIndex = 20

	-- Crisp top & bottom boundary lines framing the Green MAX zone
	local sweetTopLine = Instance.new("Frame")
	sweetTopLine.Size = UDim2.new(1, 0, 0, 2)
	sweetTopLine.Position = UDim2.fromScale(0, 0)
	sweetTopLine.BackgroundColor3 = Color3.fromRGB(16, 98, 24)
	sweetTopLine.BorderSizePixel = 0
	sweetTopLine.ZIndex = 21
	sweetTopLine.Parent = sweetBand

	local sweetBotLine = Instance.new("Frame")
	sweetBotLine.Size = UDim2.new(1, 0, 0, 2)
	sweetBotLine.Position = UDim2.new(0, 0, 1, 0)
	sweetBotLine.AnchorPoint = Vector2.new(0, 1)
	sweetBotLine.BackgroundColor3 = Color3.fromRGB(16, 98, 24)
	sweetBotLine.BorderSizePixel = 0
	sweetBotLine.ZIndex = 21
	sweetBotLine.Parent = sweetBand

	-- Single crisp static stud pattern overlaid across the whole bar (never squishes!)
	UiKit.addStudPattern(trackBezel, 3, 14, 21)

	-- 4 crisp horizontal black divider lines creating 5 classic segments
	for seg = 1, 4 do
		local div = Instance.new("Frame")
		div.Name = "Segment_" .. seg
		div.Size = UDim2.new(1, 0, 0, 3)
		div.Position = UDim2.fromScale(0, seg / 5)
		div.AnchorPoint = Vector2.new(0, 0.5)
		div.BackgroundColor3 = UiKit.Colors.Stroke
		div.BorderSizePixel = 0
		div.ZIndex = 22
		div.Parent = trackBezel
	end

	-- White horizontal needle indicator spanning across the bar
	local needleHolder = Instance.new("Frame")
	needleHolder.Name = "NeedleHolder"
	needleHolder.Size = UDim2.fromOffset(54, barHeight)
	needleHolder.Position = UDim2.new(0.5, 22, 0, 42)
	needleHolder.AnchorPoint = Vector2.new(0.5, 0)
	needleHolder.BackgroundTransparency = 1
	needleHolder.ZIndex = 23
	needleHolder.Parent = meterGroup

	local marker = UiKit.makeFrame({
		name = "Needle",
		size = UDim2.new(1, 16, 0, 11),
		position = UDim2.new(0.5, 0, 1, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.new(1, 1, 1),
		radius = 3,
		strokeThickness = 2.8,
		parent = needleHolder,
	})
	marker.ZIndex = 24

	-- Dynamic MAX! pointer tag on the LEFT side of the right-edge meter (spaced cleanly clear of needle)
	local maxPill = UiKit.makePill({
		name = "MaxZoneLabel",
		height = 26,
		position = UDim2.new(0.5, -22, 0, 42 + sweetY * barHeight),
		anchorPoint = Vector2.new(1, 0.5),
		text = "MAX! ►",
		color = UiKit.Colors.CashDark,
		textColor = UiKit.Colors.TextOnColor,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 2.4,
		textSize = 13,
		textStroke = true,
		radius = 3,
		paddingX = 8,
		parent = meterGroup,
	})
	maxPill.ZIndex = 25

	-- Bold outlined "Tap to Drill!" label directly below the bar
	local tapPrompt = UiKit.makeLabel({
		name = "TapPromptLabel",
		size = UDim2.new(1, 20, 0, 34),
		position = UDim2.new(0.5, 22, 0, 42 + barHeight + 10),
		anchorPoint = Vector2.new(0.5, 0),
		text = "Tap to Drill!",
		color = UiKit.Colors.TextOnColor,
		font = Enum.Font.GothamBlack,
		textSize = 22,
		textStroke = true,
		textStrokeThickness = 3,
		parent = meterGroup,
	})
	tapPrompt.ZIndex = 22

	if streakCount >= 1 then
		local needMore = math.max(0, 3 - streakCount)
		local streakText = if needMore == 0
			then "OVERDRIVE ACTIVE!"
			elseif needMore == 1 then string.format("STREAK x%d • 1 TO OVERDRIVE!", streakCount)
			else string.format("STREAK x%d • %d TO OVERDRIVE", streakCount, needMore)
		local streakPill = UiKit.makePill({
			name = "StreakPill",
			height = 24,
			position = UDim2.new(0.5, 22, 0, -28),
			anchorPoint = Vector2.new(0.5, 0),
			text = streakText,
			color = if needMore == 0 then UiKit.Colors.Orange else UiKit.Colors.Gold,
			textColor = UiKit.Colors.TextOnColor,
			strokeColor = UiKit.Colors.Stroke,
			strokeThickness = 2.2,
			textSize = 11,
			textStroke = true,
			radius = 3,
			paddingX = 10,
			parent = meterGroup,
		})
		streakPill.ZIndex = 25
	end

	local chargeHum = Instance.new("Sound")
	chargeHum.Name = "PowerGaugeHum"
	chargeHum.SoundId = AUDIO_DEEP_RUMBLE
	chargeHum.Looped = true
	chargeHum.Volume = 0.14
	chargeHum.PlaybackSpeed = 0.85
	chargeHum.Parent = SoundService
	chargeHum:Play()

	local resolved = false
	local resultScore: number? = nil
	local elapsed = 0
	local currentScore = 0.5

	local connRender: RBXScriptConnection
	local connInput: RBXScriptConnection

	local function playGaugeFeedback(score: number)
		local isPerfect = score >= 0.99
		local isGreat = score >= 0.65
		local hitText = if isPerfect
			then (if streakCount + 1 >= 3 then "OVERDRIVE x3!" else "MAX! PERFECT!")
			elseif isGreat then "GREAT!"
			else "OK!"
		local hitColor = if isPerfect then Color3.fromRGB(255, 225, 65) elseif isGreat then GREEN_COLOR else Color3.fromRGB(220, 225, 235)

		if isPerfect then
			trackBezel.BackgroundColor3 = Color3.fromRGB(255, 238, 120)
			local isOverdriveHit = (streakCount + 1) >= 3
			playOneShotSfx("GaugePerfectDing", AUDIO_GAUGE_PERFECT, 0.62, if isOverdriveHit then 1.14 else 1.04, 3.0)
			task.delay(0.045, function()
				playOneShotSfx("GaugePerfectBling", AUDIO_REVEAL_BLING, 0.48, if isOverdriveHit then 1.32 else 1.22, 3.0)
			end)
			if isOverdriveHit then
				task.delay(0.09, function()
					playOneShotSfx("GaugeOverdriveChime", AUDIO_REVEAL_CHIME, 0.42, 1.30, 3.0)
				end)
			end
		else
			playOneShotSfx("GaugeHitTick", AUDIO_REVEAL_TICK, 0.42, if isGreat then 1.2 else 0.82, 2.0)
		end

		local popLbl = UiKit.makeLabel({
			name = "GaugeHitPop",
			size = UDim2.fromOffset(220, 40),
			position = UDim2.new(0.5, -18, 0, 42 + sweetY * barHeight),
			anchorPoint = Vector2.new(1, 0.5),
			text = hitText,
			color = hitColor,
			font = Enum.Font.GothamBlack,
			textSize = if isPerfect then 24 else 20,
			textStroke = true,
			textStrokeThickness = 3,
			parent = meterGroup,
		})
		popLbl.ZIndex = 28
		TweenService:Create(popLbl, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, -24, 0, 26 + sweetY * barHeight),
		}):Play()
		task.wait(if isPerfect then 0.28 else 0.14)
	end

	local function finish(score: number?)
		if resolved then
			return
		end
		resolved = true
		resultScore = score
		if connRender then
			connRender:Disconnect()
		end
		if connInput then
			connInput:Disconnect()
		end
		if chargeHum.Parent then
			TweenService:Create(chargeHum, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = 0 }):Play()
			task.delay(0.14, function()
				if chargeHum.Parent then
					chargeHum:Stop()
					chargeHum:Destroy()
				end
			end)
		end
		if score ~= nil then
			playGaugeFeedback(score)
		end
	end

	local SWEEP_SPEED = 2.15
	connRender = RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		local cycle = (elapsed * SWEEP_SPEED) % 2
		local phase = if cycle <= 1 then cycle else (2 - cycle)
		local needleY = 1 - phase
		marker.Position = UDim2.new(0.5, 0, needleY, 0)
		fillBar.Size = UDim2.fromScale(1, phase)
		local dist = math.abs(needleY - sweetY)
		fillBar.BackgroundColor3 = sampleGaugeColor(dist)
		if chargeHum.Parent then
			chargeHum.PlaybackSpeed = 0.85 + phase * 0.60
		end
		currentScore = if dist <= 0.055 then 1.0 else math.clamp(1 - ((dist - 0.055) / 0.52), 0, 1)
	end)

	clickLayer.Activated:Connect(function()
		finish(currentScore)
	end)

	cancelBtn.Activated:Connect(function()
		finish(nil)
	end)

	connInput = UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if gp then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space then
			finish(currentScore)
		elseif input.KeyCode == Enum.KeyCode.Escape then
			finish(nil)
		end
	end)

	while not resolved do
		task.wait()
	end

	clickLayer:Destroy()
	if resultScore == nil then
		CutawayDirector.restoreCamera()
	end
	return resultScore
end

function CutawayDirector.playPlunge(
	screenGui: ScreenGui,
	plotIndex: number,
	plungeData: { [string]: any },
	onAction: (action: string, findUid: string) -> (),
	autoMode: boolean?,
	launchX: number?
)
	local world = Workspace:FindFirstChild("DropADrillWorld")
	local sharedSite = world and world:FindFirstChild("SharedDrillSite")
	local column = sharedSite and sharedSite:FindFirstChild("EarthColumn")
	if not column then
		CutawayDirector.restoreCamera()
		return
	end

	local topPart = column:FindFirstChild("Stratum_Topsoil") :: BasePart?
	if not topPart then
		CutawayDirector.restoreCamera()
		return
	end
	local colX = if type(launchX) == "number" then math.clamp(launchX, -185, 185) else ((plotIndex - 3.5) * 30)
	local wallFaceZ = topPart.Position.Z + topPart.Size.Z * 0.5
	local frontZ = wallFaceZ + 1.15

	local cam = Workspace.CurrentCamera
	if savedPreDrillCamType == nil then
		savedPreDrillCamType = cam.CameraType
		savedPreDrillCamCF = cam.CFrame
		savedPreDrillCamFov = cam.FieldOfView
	end
	cam.CameraType = Enum.CameraType.Scriptable
	local baseFov = savedPreDrillCamFov or cam.FieldOfView

	local targetDepth = plungeData.depth :: number
	local targetY = depthToWorldY(targetDepth)
	local startY = DECK_Y + 2
	local visualFrac = math.clamp((startY - targetY) / math.max(1, GameConfig.TOTAL_COLUMN_HEIGHT), 0, 1)
	local targetStratum = DrillMath.getDeepestStratum(targetDepth)
	local isSupercharged = plungeData.isSupercharged == true
	local depthOrderFrac = math.clamp((targetStratum.order - 1) / 7, 0, 1)
	local dramaIntensity = math.clamp(
		depthOrderFrac * 0.68 + visualFrac * 0.32 + (if plungeData.isOverdrive == true then 0.22 else 0) + (if isSupercharged then 0.35 else 0),
		0,
		1
	)
	local bitDef = GameConfig.BitsById[plungeData.bitId]
	local hoverBaseY = DECK_Y + 8.5

	-- Spawn visual spinning drill hovering above surface for ignition build-up
	local bitScale = ModelFactory.getDrillBitScale(plungeData.bitId)
	local drillModel = ModelFactory.buildDrillBitModel(plungeData.bitId, CFrame.new(colX, hoverBaseY, frontZ))
	drillModel:ScaleTo(1.65 * bitScale)
	drillModel.Parent = Workspace

	local boreCtrl = createBoreEffectController(colX, wallFaceZ, DECK_Y, bitScale)
	DepositVisuals.buildVoidlessBackdrop(boreCtrl.getFolder(), column, colX)
	local atmoCtrl = DepositVisuals.createAtmosphereController(boreCtrl.getFolder(), colX, frontZ, autoMode)
	local depositField = DepositVisuals.createPlungeField(
		boreCtrl.getFolder(),
		if type(plungeData.depositSeed) == "number" then plungeData.depositSeed else nil,
		colX,
		wallFaceZ,
		targetDepth,
		bitScale,
		if type(plungeData.depositHits) == "table" then plungeData.depositHits else nil,
		autoMode,
		column
	)
	local audioCtrl = createDrillAudioController(autoMode == true)

	local sparkHost = (drillModel:FindFirstChild("TipAnchor") :: BasePart?) or (drillModel.PrimaryPart :: BasePart)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 12
	sparks.Speed = NumberRange.new(12, 26)
	sparks.Lifetime = NumberRange.new(0.30, 0.70)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.05),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.SpreadAngle = Vector2.new(75, 75)
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 195, 95))
	sparks.Parent = sparkHost

	local dustEmitter = Instance.new("ParticleEmitter")
	dustEmitter.Name = "BoreDust"
	dustEmitter.Rate = 0
	dustEmitter.Speed = NumberRange.new(5, 14)
	dustEmitter.Lifetime = NumberRange.new(0.45, 0.95)
	dustEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.3),
		NumberSequenceKeypoint.new(0.4, 2.6),
		NumberSequenceKeypoint.new(1, 3.8),
	})
	dustEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(1, 1),
	})
	dustEmitter.SpreadAngle = Vector2.new(85, 85)
	dustEmitter.Drag = 3.5
	dustEmitter.Color = ColorSequence.new(GameConfig.STRATA[1].color)
	dustEmitter.Parent = sparkHost

	local critFire: Fire? = nil
	local critBurst: ParticleEmitter? = nil
	if isSupercharged and drillModel.PrimaryPart then
		local f = Instance.new("Fire")
		f.Heat = 18
		f.Size = 4.5
		f.Color = Color3.fromRGB(255, 145, 40)
		f.SecondaryColor = Color3.fromRGB(255, 225, 85)
		f.Parent = drillModel.PrimaryPart
		critFire = f

		local ce = Instance.new("ParticleEmitter")
		ce.Rate = 75
		ce.Speed = NumberRange.new(16, 30)
		ce.Lifetime = NumberRange.new(0.35, 0.7)
		ce.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0) })
		ce.SpreadAngle = Vector2.new(85, 85)
		ce.Color = ColorSequence.new(Color3.fromRGB(255, 185, 45), Color3.fromRGB(255, 75, 35))
		ce.Parent = drillModel.PrimaryPart
		critBurst = ce
	end

	-- Floating boxless HUD banner during plunge (auto-scales to fit narrow phones & tablets)
	local banner = Instance.new("Frame")
	banner.Name = "PlungeBanner"
	banner.Size = UDim2.fromOffset(480, 96)
	banner.Position = UDim2.new(0.5, 0, 0, 18)
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.BackgroundTransparency = 1
	banner.BorderSizePixel = 0
	banner.Parent = screenGui

	local bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner
	UiKit.bindResponsive(banner, function(vp: Vector2)
		local topY = if vp.X < 720 then (UiKit.getSafeTopInset() + 6) else 16
		banner.Position = UDim2.new(0.5, 0, 0, topY)
		bannerScale.Scale = UiKit.fitScale(480, 96, 0.90, 0.24, 0.56, 1.08, vp)
	end)

	if isSupercharged then
		local critPill = UiKit.makePill({
			name = "SuperchargedCritBadge",
			height = 34,
			position = UDim2.new(0.5, 0, 0, 126),
			anchorPoint = Vector2.new(0.5, 0),
			text = "SUPERCHARGED CRIT! +35% DEPTH!",
			color = Color3.fromRGB(255, 118, 32),
			textColor = UiKit.Colors.TextOnColor,
			strokeColor = Color3.fromRGB(255, 228, 100),
			strokeThickness = 2.8,
			textSize = 16,
			textStroke = true,
			radius = 4,
			paddingX = 16,
			parent = screenGui,
		})
		critPill.ZIndex = 28
		task.delay(1.6, function()
			if critPill.Parent then
				critPill:Destroy()
			end
		end)
	end
	local depthLbl = UiKit.makeLabel({
		size = UDim2.new(1, -16, 0, 36),
		position = UDim2.fromOffset(8, 4),
		text = "0m",
		color = UiKit.Colors.Gold,
		textSize = 30,
		textStroke = true,
		textStrokeThickness = 2.8,
		parent = banner,
	})
	local stratumLbl = UiKit.makeLabel({
		size = UDim2.new(1, -16, 0, 22),
		position = UDim2.fromOffset(8, 40),
		text = "Dirt & Topsoil  •  x1.0 Luck",
		color = UiKit.Colors.Luck,
		font = Enum.Font.GothamBlack,
		textSize = 15,
		textStroke = true,
		textStrokeThickness = 2.2,
		parent = banner,
	})
	local descLbl = UiKit.makeLabel({
		size = UDim2.new(1, -24, 0, 24),
		position = UDim2.fromOffset(12, 66),
		text = GameConfig.STRATA[1].description,
		color = Color3.fromRGB(245, 248, 255),
		font = Enum.Font.GothamBold,
		textSize = 13,
		textStroke = true,
		textStrokeThickness = 2.0,
		truncate = true,
		parent = banner,
	})

	-- Live deposit bonus tally row directly under the plunge banner
	local bonusTallyRow = Instance.new("Frame")
	bonusTallyRow.Name = "BonusTallyRow"
	bonusTallyRow.Size = UDim2.new(1, 140, 0, 26)
	bonusTallyRow.Position = UDim2.new(0.5, 0, 0, 94)
	bonusTallyRow.AnchorPoint = Vector2.new(0.5, 0)
	bonusTallyRow.BackgroundTransparency = 1
	bonusTallyRow.Parent = banner

	local tallyLayout = Instance.new("UIListLayout")
	tallyLayout.FillDirection = Enum.FillDirection.Horizontal
	tallyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tallyLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tallyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tallyLayout.Padding = UDim.new(0, 8)
	tallyLayout.Parent = bonusTallyRow

	local runningTotals = {
		Luck = 0,
		Mutation = 0,
		Size = 0,
		Cash = 0,
		Power = 0,
		Depth = 0,
	}
	local tallyPills: { [string]: { frame: Frame, label: TextLabel, scale: UIScale } } = {}
	local tallyOrder: { [string]: number } = { Luck = 1, Mutation = 2, Size = 3, Cash = 4, Power = 5, Depth = 6 }
	local tallyColors: { [string]: Color3 } = {
		Luck = Color3.fromRGB(70, 210, 255),
		Mutation = Color3.fromRGB(215, 105, 255),
		Size = Color3.fromRGB(255, 195, 60),
		Cash = Color3.fromRGB(95, 238, 95),
		Power = Color3.fromRGB(255, 150, 45),
		Depth = Color3.fromRGB(255, 95, 130),
	}

	local function formatTallyText(kind: string, val: number): string
		if kind == "Luck" then
			local capped = math.min(StratumDeposits.CAPS.maxLuckBonus, val)
			return string.format("+%d%% LUCK", math.floor(capped * 100 + 0.5))
		elseif kind == "Mutation" then
			local capped = math.min(StratumDeposits.CAPS.maxMutationBonus, val)
			return string.format("+%d%% MUT", math.floor(capped * 100 + 0.5))
		elseif kind == "Size" then
			local capped = math.min(StratumDeposits.CAPS.maxSizeShift, val)
			return string.format("+%d%% SIZE", math.floor(capped * 100 + 0.5))
		elseif kind == "Cash" then
			return "+$" .. DrillMath.formatNumber(val)
		elseif kind == "Power" then
			return "+" .. DrillMath.formatNumber(val) .. " PWR"
		else
			return "+" .. DrillMath.formatMeters(val)
		end
	end

	local BONUS_EXPLAIN: { [string]: string } = {
		Luck = "Rarer finds unlocked this drill!",
		Mutation = "Higher Golden, Crystal & Void odds!",
		Size = "Bigger Giant & Colossal find odds!",
		Depth = "Drilling deeper into rarer layers!",
		Cash = "Instant cash added to wallet!",
		Power = "Instant drill power added!",
	}

	local hitSpotlight = Instance.new("Frame")
	hitSpotlight.Name = "HitSpotlight"
	hitSpotlight.Size = UDim2.fromOffset(520, 108)
	hitSpotlight.Position = UDim2.new(0.5, 0, 0.74, 0)
	hitSpotlight.AnchorPoint = Vector2.new(0.5, 0.5)
	hitSpotlight.BackgroundTransparency = 1
	hitSpotlight.BorderSizePixel = 0
	hitSpotlight.Visible = false
	hitSpotlight.ZIndex = 29
	hitSpotlight.Parent = screenGui

	local spotlightFitScale = Instance.new("UIScale")
	spotlightFitScale.Parent = hitSpotlight
	UiKit.bindResponsive(hitSpotlight, function(vp: Vector2)
		spotlightFitScale.Scale = UiKit.fitScale(520, 108, 0.90, 0.24, 0.62, 1.08, vp)
	end)

	local hitSpotlightInner = Instance.new("Frame")
	hitSpotlightInner.Name = "Inner"
	hitSpotlightInner.Size = UDim2.fromScale(1, 1)
	hitSpotlightInner.Position = UDim2.fromScale(0.5, 0.5)
	hitSpotlightInner.AnchorPoint = Vector2.new(0.5, 0.5)
	hitSpotlightInner.BackgroundTransparency = 1
	hitSpotlightInner.BorderSizePixel = 0
	hitSpotlightInner.ZIndex = 29
	hitSpotlightInner.Parent = hitSpotlight

	local spotlightAnimScale = Instance.new("UIScale")
	spotlightAnimScale.Parent = hitSpotlightInner

	local spotTagLbl = UiKit.makeLabel({
		name = "TagLabel",
		size = UDim2.new(1, 0, 0, 24),
		position = UDim2.fromOffset(0, 0),
		text = "",
		color = Color3.fromRGB(255, 224, 72),
		font = Enum.Font.GothamBlack,
		textSize = 15,
		textStroke = true,
		textStrokeThickness = 2.6,
		parent = hitSpotlightInner,
	})
	spotTagLbl.ZIndex = 29

	local spotBonusLbl = UiKit.makeLabel({
		name = "BonusLabel",
		size = UDim2.new(1, 0, 0, 46),
		position = UDim2.fromOffset(0, 24),
		text = "",
		color = Color3.new(1, 1, 1),
		font = Enum.Font.FredokaOne,
		textSize = 36,
		textStroke = true,
		textStrokeThickness = 4.0,
		parent = hitSpotlightInner,
	})
	spotBonusLbl.ZIndex = 29

	local spotSubLbl = UiKit.makeLabel({
		name = "SubLabel",
		size = UDim2.new(1, 0, 0, 24),
		position = UDim2.fromOffset(0, 72),
		text = "",
		color = Color3.fromRGB(245, 248, 255),
		font = Enum.Font.GothamBlack,
		textSize = 14,
		textStroke = true,
		textStrokeThickness = 2.4,
		parent = hitSpotlightInner,
	})
	spotSubLbl.ZIndex = 29

	local spotlightToken = 0
	local function showHitSpotlight(hit: StratumDeposits.ResolvedHit, isFeverTrigger: boolean, isJackpot: boolean, holdSeconds: number)
		if not hitSpotlight.Parent then
			return
		end
		spotlightToken += 1
		local myToken = spotlightToken

		local kind = hit.bonusKind
		local upperName = string.upper(hit.name)
		if isJackpot then
			spotTagLbl.Text = "★ JACKPOT VEIN • " .. upperName .. " ★"
			spotTagLbl.TextColor3 = Color3.fromRGB(255, 224, 72)
		elseif isFeverTrigger then
			spotTagLbl.Text = "🔥 VEIN FEVER • " .. upperName
			spotTagLbl.TextColor3 = Color3.fromRGB(255, 195, 55)
		else
			spotTagLbl.Text = "MAJOR HIT • " .. upperName
			spotTagLbl.TextColor3 = tallyColors[kind] or Color3.fromRGB(255, 235, 160)
		end

		spotBonusLbl.Text = hit.popupText
		spotBonusLbl.TextColor3 = if isJackpot then Color3.fromRGB(255, 228, 72) else (tallyColors[kind] or Color3.new(1, 1, 1))
		spotSubLbl.Text = if isFeverTrigger and not isJackpot then "ALL VEIN BONUSES +25%!" else (BONUS_EXPLAIN[kind] or "Deposit bonus applied!")
		spotSubLbl.TextColor3 = Color3.fromRGB(245, 248, 255)

		for _, lbl in ipairs({ spotTagLbl, spotBonusLbl, spotSubLbl }) do
			lbl.TextTransparency = 0
			local st = lbl:FindFirstChildOfClass("UIStroke")
			if st then
				st.Transparency = 0
			end
		end

		hitSpotlight.Visible = true
		spotlightAnimScale.Scale = 0.64
		TweenService:Create(spotlightAnimScale, TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

		task.delay(holdSeconds, function()
			if spotlightToken ~= myToken or not hitSpotlight.Parent then
				return
			end
			local fadeInfo = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			for _, lbl in ipairs({ spotTagLbl, spotBonusLbl, spotSubLbl }) do
				TweenService:Create(lbl, fadeInfo, { TextTransparency = 1 }):Play()
				local st = lbl:FindFirstChildOfClass("UIStroke")
				if st then
					TweenService:Create(st, fadeInfo, { Transparency = 1 }):Play()
				end
			end
			task.delay(0.25, function()
				if spotlightToken == myToken and hitSpotlight.Parent then
					hitSpotlight.Visible = false
				end
			end)
		end)
	end

	local hitCombo = 0
	local feverShown = false
	local comboBadge: { frame: Frame, label: TextLabel, scale: UIScale }? = nil
	local pendingDepositPunch = 0

	local slowMoActive = false
	local slowMoElapsed = 0
	local slowMoHold = 0
	local slowMoRecover = 0
	local slowMoMinScale = 1
	local slowMoZoomFovTarget = 0
	local slowMoZoomDistTarget = 0
	local slowMoCooldown = 0
	local slowMoTriggerCount = 0
	local MAX_SLOWMO_TRIGGERS = 6
	local curSlowMoFov = 0
	local curSlowMoDist = 0

	local function triggerHitSlowMo(minScale: number, holdDur: number, recoverDur: number, zoomFov: number, zoomDist: number, flashCol: Color3?)
		if autoMode or GuiService.ReducedMotionEnabled then
			return
		end
		slowMoActive = true
		slowMoElapsed = 0
		slowMoHold = holdDur
		slowMoRecover = recoverDur
		slowMoMinScale = minScale
		slowMoZoomFovTarget = zoomFov
		slowMoZoomDistTarget = zoomDist
		slowMoTriggerCount += 1

		if flashCol then
			local flash = UiKit.makeFrame({
				name = "SlowMoTintFlash",
				size = UDim2.fromScale(1, 1),
				color = flashCol,
				transparency = 0.88,
				stroke = false,
				parent = screenGui,
			})
			flash.ZIndex = 25
			local ft = TweenService:Create(flash, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
			ft:Play()
			ft.Completed:Connect(function()
				if flash.Parent then
					flash:Destroy()
				end
			end)
		end
	end

	local function onDepositHit(hit: StratumDeposits.ResolvedHit)
		hitCombo += 1
		if hitCombo >= 2 then
			local isFever = hitCombo >= StratumDeposits.FEVER_THRESHOLD
			local comboText = if isFever then string.format("🔥 x%d FEVER!", hitCombo) else string.format("x%d COMBO", hitCombo)
			local comboCol = if isFever then Color3.fromRGB(255, 224, 58) else Color3.fromRGB(255, 178, 72)
			if not comboBadge then
				local cp, cl = UiKit.makePill({
					name = "ComboBadge",
					height = 24,
					text = comboText,
					dotColor = comboCol,
					textColor = comboCol,
					textSize = 13,
					textStroke = true,
					parent = bonusTallyRow,
				})
				cp.LayoutOrder = 0
				local csc = Instance.new("UIScale")
				csc.Parent = cp
				comboBadge = { frame = cp, label = cl, scale = csc }
			else
				comboBadge.label.Text = comboText
				comboBadge.label.TextColor3 = comboCol
			end
			comboBadge.scale.Scale = if isFever then 1.32 else 1.22
			TweenService:Create(comboBadge.scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end

		if hitCombo == StratumDeposits.FEVER_THRESHOLD and not feverShown and not autoMode then
			feverShown = true
			local feverPopup, feverLbl = UiKit.makePill({
				name = "VeinFeverPopup",
				height = 34,
				position = UDim2.new(0.5, 0, 0, 178),
				anchorPoint = Vector2.new(0.5, 0),
				text = "🔥 VEIN FEVER! +25% VEIN BONUSES! 🔥",
				color = Color3.fromRGB(255, 192, 32),
				textColor = UiKit.Colors.TextOnColor,
				strokeColor = UiKit.Colors.Stroke,
				strokeThickness = 2.8,
				textSize = 16,
				textStroke = true,
				radius = 4,
				paddingX = 16,
				parent = screenGui,
			})
			feverPopup.ZIndex = 28
			local fs = Instance.new("UIScale")
			fs.Scale = 0.72
			fs.Parent = feverPopup
			TweenService:Create(fs, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.06 }):Play()
			task.delay(1.1, function()
				if feverPopup.Parent then
					local fadeInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					local ft = TweenService:Create(feverLbl, fadeInfo, { TextTransparency = 1 })
					ft:Play()
					ft.Completed:Connect(function()
						if feverPopup.Parent then
							feverPopup:Destroy()
						end
					end)
				end
			end)
		end

		local kind = hit.bonusKind
		runningTotals[kind] = (runningTotals[kind] or 0) + hit.grantedValue
		local entry = tallyPills[kind]
		if not entry then
			local pill, lbl = UiKit.makePill({
				name = "Tally_" .. kind,
				height = 24,
				text = formatTallyText(kind, runningTotals[kind]),
				dotColor = tallyColors[kind] or Color3.new(1, 1, 1),
				textColor = tallyColors[kind] or Color3.new(1, 1, 1),
				textSize = 13,
				textStroke = true,
				parent = bonusTallyRow,
			})
			pill.LayoutOrder = tallyOrder[kind] or 9
			local sc = Instance.new("UIScale")
			sc.Parent = pill
			entry = { frame = pill, label = lbl, scale = sc }
			tallyPills[kind] = entry
		else
			entry.label.Text = formatTallyText(kind, runningTotals[kind])
		end

		entry.scale.Scale = 1.24
		TweenService:Create(entry.scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		pendingDepositPunch = math.max(pendingDepositPunch, if hit.isJackpot then 0.32 elseif kind == "Depth" then 0.24 else 0.12)

		if not autoMode then
			local isJackpot = hit.isJackpot == true
			local isFeverHit = (hitCombo == StratumDeposits.FEVER_THRESHOLD)
			local isMajorKind = (
				kind == "Mutation"
				or kind == "Depth"
				or kind == "Size"
				or (kind == "Luck" and hit.grantedValue >= 0.18)
				or (hitCombo == 1 and targetDepth < 1200)
			)
			if isJackpot and slowMoTriggerCount < MAX_SLOWMO_TRIGGERS then
				triggerHitSlowMo(0.14, 0.42, 0.28, 5.5, 4.0, Color3.fromRGB(255, 224, 90))
				slowMoCooldown = 0.55
				showHitSpotlight(hit, isFeverHit, true, 1.05)
			elseif isFeverHit and slowMoTriggerCount < MAX_SLOWMO_TRIGGERS then
				triggerHitSlowMo(0.18, 0.36, 0.24, 4.5, 3.2, Color3.fromRGB(255, 195, 55))
				slowMoCooldown = 0.65
				showHitSpotlight(hit, true, false, 1.00)
			elseif isMajorKind and slowMoCooldown <= 0 and slowMoTriggerCount < (MAX_SLOWMO_TRIGGERS - 1) then
				triggerHitSlowMo(0.24, 0.28, 0.22, 3.2, 2.4, tallyColors[kind])
				slowMoCooldown = 1.05
				showHitSpotlight(hit, false, false, 0.82)
			end
		end
	end

	-- Compact proportional vertical Depth Rail on the right edge (responsive scale for phones)
	local depthRail = UiKit.makeFrame({
		name = "DepthRail",
		size = UDim2.fromOffset(28, 320),
		position = UDim2.new(1, -20, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Color3.fromRGB(48, 48, 54),
		radius = 3,
		strokeThickness = 2.8,
		parent = screenGui,
	})
	local railScale = Instance.new("UIScale")
	railScale.Parent = depthRail
	UiKit.bindResponsive(depthRail, function(vp: Vector2)
		railScale.Scale = UiKit.fitScale(44, 320, 0.14, 0.68, 0.54, 1.08, vp)
		local rightPad = if vp.X < 620 then 10 else 20
		depthRail.Position = UDim2.new(1, -rightPad, 0.5, 0)
	end)
	local railTrack = UiKit.makeFrame({
		name = "RailTrack",
		size = UDim2.new(1, -8, 1, -8),
		position = UDim2.fromOffset(4, 4),
		color = UiKit.Colors.CardTint,
		radius = 2,
		stroke = false,
		parent = depthRail,
	})
	railTrack.ClipsDescendants = true
	local railLayout = Instance.new("UIListLayout")
	railLayout.SortOrder = Enum.SortOrder.LayoutOrder
	railLayout.Padding = UDim.new(0, 0)
	railLayout.Parent = railTrack

	for idx, s in ipairs(GameConfig.STRATA) do
		local band = UiKit.makeFrame({
			name = "Band_" .. s.id,
			size = UDim2.fromScale(1, s.visualHeight / math.max(1, GameConfig.TOTAL_COLUMN_HEIGHT)),
			color = s.color,
			stroke = false,
			parent = railTrack,
		})
		band.LayoutOrder = idx
	end

	local pointerLayer = Instance.new("Frame")
	pointerLayer.Name = "PointerLayer"
	pointerLayer.Size = UDim2.new(1, -8, 1, -8)
	pointerLayer.Position = UDim2.fromOffset(4, 4)
	pointerLayer.BackgroundTransparency = 1
	pointerLayer.ZIndex = 3
	pointerLayer.Parent = depthRail

	local railPointer = UiKit.makeFrame({
		name = "Pointer",
		size = UDim2.new(1, 10, 0, 8),
		position = UDim2.new(0.5, 0, 0, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.new(1, 1, 1),
		radius = 2,
		strokeThickness = 2.4,
		parent = pointerLayer,
	})
	railPointer.ZIndex = 4

	-- Phase 1 & 2: Surface Ignition Wind-up -> Ground-Slam Impact
	local camOffsetX = if colX > 60 then -10 else 10
	StratumSignController.setPlungeFocus(colX, DECK_Y)
	local camStartCF = cam.CFrame
	local windupTargetCamCF = CFrame.lookAt(
		Vector3.new(colX + camOffsetX * 0.85, DECK_Y + 4, frontZ + 52 - dramaIntensity * 6),
		Vector3.new(colX, DECK_Y + 1, frontZ - 2)
	)
	local startCamCF = CFrame.lookAt(Vector3.new(colX + camOffsetX, DECK_Y - 12, frontZ + 56), Vector3.new(colX, DECK_Y - 22, frontZ - 2))

	if not autoMode then
		depthLbl.Text = if isSupercharged then "SUPERCHARGED!" elseif plungeData.isOverdrive == true then "OVERDRIVE!" else "IGNITING..."
		stratumLbl.Text = (if bitDef then bitDef.name else "Drill") .. "  •  Spinning Up"
	end

	local chargeRing = Instance.new("Part")
	chargeRing.Name = "ChargeRing"
	chargeRing.Shape = Enum.PartType.Cylinder
	local ringStartDiam = (7.2 + dramaIntensity * 2.4) * bitScale
	chargeRing.Size = Vector3.new(0.42, ringStartDiam, ringStartDiam)
	chargeRing.Color = if dramaIntensity >= 0.45 or isSupercharged
		then Color3.fromRGB(255, 195, 55)
		elseif bitDef then bitDef.accentColor
		else Color3.fromRGB(255, 210, 95)
	chargeRing.Material = Enum.Material.Neon
	chargeRing.Transparency = 0.55
	chargeRing.Anchored = true
	chargeRing.CanCollide = false
	chargeRing.CanTouch = false
	chargeRing.CanQuery = false
	chargeRing.CastShadow = false
	chargeRing.CFrame = CFrame.new(colX, hoverBaseY - 3.6 * bitScale, frontZ) * CFrame.Angles(0, 0, math.rad(90))
	chargeRing.Parent = boreCtrl.getFolder()

	local spinAngle = 0
	local windupDuration = if autoMode then 0.25 else (0.76 + dramaIntensity * 0.22)
	local windupElapsed = 0
	local peakHoverY = hoverBaseY
	audioCtrl.startWindup()

	while windupElapsed < windupDuration do
		local dt = RunService.RenderStepped:Wait()
		windupElapsed += dt
		local u = math.clamp(windupElapsed / windupDuration, 0, 1)

		local spinSpeed = 4 + (34 + 18 * dramaIntensity) * (u ^ 1.7)
		spinAngle += dt * spinSpeed

		local lift = 1.5 * math.sin(u * math.pi * 0.5)
		local microShake = (0.05 + dramaIntensity * 0.26) * (u ^ 2)
		local jitterX = (math.random() - 0.5) * microShake * 0.8
		local jitterY = (math.random() - 0.5) * microShake * 0.5
		peakHoverY = hoverBaseY + lift

		local drillBaseCF = CFrame.new(colX + jitterX, peakHoverY + jitterY, frontZ)
		drillModel:PivotTo(drillBaseCF * CFrame.Angles(0, spinAngle, 0))
		ModelFactory.updateDrillBitAnimation(drillModel, drillBaseCF, spinAngle, windupElapsed)

		sparks.Rate = 12 + (53 + dramaIntensity * 95) * (u ^ 1.4)
		audioCtrl.updateWindup(u, dramaIntensity)

		local ringDiam = ringStartDiam * (1 - 0.62 * (u ^ 1.25)) + math.sin(u * 26) * 0.35 * bitScale
		chargeRing.Size = Vector3.new(0.42, math.max(1.2 * bitScale, ringDiam), math.max(1.2 * bitScale, ringDiam))
		chargeRing.Transparency = 0.55 - 0.35 * u
		chargeRing.CFrame = CFrame.new(colX + jitterX, peakHoverY + jitterY - 3.6 * bitScale, frontZ) * CFrame.Angles(0, 0, math.rad(90))

		local camEase = 1 - (1 - u) ^ 2
		local shakeVec = Vector3.new(math.sin(windupElapsed * 56) * microShake, math.cos(windupElapsed * 49) * microShake * 0.6, 0)
		cam.CFrame = camStartCF:Lerp(windupTargetCamCF, camEase) * CFrame.new(shakeVec)
		cam.FieldOfView = baseFov - (3.5 + dramaIntensity * 5.0) * (u ^ 1.4)
	end

	if chargeRing.Parent then
		chargeRing:Destroy()
	end

	-- Phase 2: Ground-Slam Impact
	local slamDuration = if autoMode then 0.05 else 0.11
	local slamElapsed = 0
	local slamStartCamCF = cam.CFrame
	while slamElapsed < slamDuration do
		local dt = RunService.RenderStepped:Wait()
		slamElapsed += dt
		local u = math.clamp(slamElapsed / slamDuration, 0, 1)
		local slamEase = u * u
		local curSlamY = peakHoverY + (startY - peakHoverY) * slamEase
		spinAngle += dt * (38 + 18 * dramaIntensity)
		local drillBaseCF = CFrame.new(colX, curSlamY, frontZ)
		drillModel:PivotTo(drillBaseCF * CFrame.Angles(0, spinAngle, 0))
		ModelFactory.updateDrillBitAnimation(drillModel, drillBaseCF, spinAngle, windupElapsed + slamElapsed)
		cam.CFrame = slamStartCamCF:Lerp(startCamCF, slamEase)
	end

	boreCtrl.triggerSurfaceEntry(GameConfig.STRATA[1])
	boreCtrl.triggerImpactShockwave(GameConfig.STRATA[1], dramaIntensity)
	audioCtrl.onImpactSlam(dramaIntensity)
	dustEmitter.Rate = 42

	local enteredSurface = true
	local breachPunch = 0.34 + dramaIntensity * 0.34
	cam.FieldOfView = baseFov + 5 + dramaIntensity * 5

	if not autoMode and (dramaIntensity >= 0.45 or isSupercharged) then
		local slamFlash = UiKit.makeFrame({
			name = "SlamImpactFlash",
			size = UDim2.fromScale(1, 1),
			color = if isSupercharged then Color3.fromRGB(255, 224, 110) else Color3.fromRGB(255, 248, 220),
			transparency = 0.74,
			stroke = false,
			parent = screenGui,
		})
		slamFlash.ZIndex = 26
		local ft = TweenService:Create(slamFlash, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
		ft:Play()
		ft.Completed:Connect(function()
			if slamFlash.Parent then
				slamFlash:Destroy()
			end
		end)
	end

	local duration = if autoMode then 1.2 else math.clamp(1.75 + visualFrac * 5.35, 1.75, 7.1)

	-- Temporary Depth Milestone Flags on the cutaway face (Personal Best & Server Record)
	local prevBestDepth = if type(plungeData.prevBestDepth) == "number" then plungeData.prevBestDepth else 0
	local serverBestDepth = if type(plungeData.serverBestDepth) == "number" then plungeData.serverBestDepth else 0
	local serverBestHolder = if type(plungeData.serverBestHolder) == "string" and plungeData.serverBestHolder ~= "" then plungeData.serverBestHolder else "Top Miner"

	local function makeDepthFlag(depthM: number, labelText: string, flagColor: Color3, xSide: number): (Part, TextLabel, boolean)
		local y = depthToWorldY(depthM)
		local bar = Instance.new("Part")
		bar.Name = "DepthFlagBar"
		bar.Size = Vector3.new(18, 0.55, 0.5)
		bar.CFrame = CFrame.new(colX, y, wallFaceZ + 0.55)
		bar.Color = flagColor
		bar.Material = Enum.Material.Neon
		bar.Anchored = true
		bar.CanCollide = false
		bar.CastShadow = false
		bar.Parent = boreCtrl.getFolder()

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(230, 32)
		bb.StudsOffset = Vector3.new(xSide * 13, 0, 1.2)
		bb.AlwaysOnTop = true
		bb.Parent = bar

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextColor3 = flagColor
		lbl.TextSize = 15
		lbl.Text = labelText
		lbl.Parent = bb
		UiKit.addStroke(lbl, 2.4, Color3.new(0, 0, 0), Enum.ApplyStrokeMode.Contextual)
		return bar, lbl, false
	end

	local pbBar: Part?, pbLbl: TextLabel?, pbBroken = nil, nil, false
	if prevBestDepth >= 10 then
		pbBar, pbLbl, pbBroken = makeDepthFlag(prevBestDepth, "★ BEST: " .. DrillMath.formatMeters(prevBestDepth), Color3.fromRGB(80, 235, 255), -1)
	end
	local srvBar: Part?, srvLbl: TextLabel?, srvBroken = nil, nil, false
	if serverBestDepth >= 10 and math.abs(serverBestDepth - prevBestDepth) >= 15 then
		srvBar, srvLbl, srvBroken = makeDepthFlag(serverBestDepth, string.format("👑 RECORD: %s (%s)", DrillMath.formatMeters(serverBestDepth), serverBestHolder), Color3.fromRGB(255, 200, 65), 1)
	end

	local elapsed = 0
	local realElapsed = 0
	local tipOffset = 5.2 * bitScale
	local lastStratumOrder = 1
	while elapsed < duration do
		local dt = RunService.RenderStepped:Wait()
		realElapsed += dt
		slowMoCooldown = math.max(0, slowMoCooldown - dt)
		local simTimeScale = 1.0
		local slowMoBlend = 0
		if slowMoActive then
			slowMoElapsed += dt
			if slowMoElapsed <= slowMoHold then
				simTimeScale = slowMoMinScale
				slowMoBlend = 1
			else
				local recU = math.clamp((slowMoElapsed - slowMoHold) / math.max(0.01, slowMoRecover), 0, 1)
				local easeOut = recU * recU * (3 - 2 * recU)
				simTimeScale = slowMoMinScale + (1 - slowMoMinScale) * easeOut
				slowMoBlend = 1 - easeOut
				if recU >= 1 then
					slowMoActive = false
					simTimeScale = 1.0
					slowMoBlend = 0
				end
			end
		end
		elapsed = math.min(duration, elapsed + dt * simTimeScale)
		local alpha = math.clamp(elapsed / duration, 0, 1)
		-- Accelerating bite-in out of slam, peak velocity mid-plunge, weighty slowdown at final depth
		local w = alpha ^ 0.82
		local eased = w * w * (3 - 2 * w)
		local speedNorm = math.clamp((alpha ^ 0.64) * (1 - w) * 3.8, 0, 1)

		local curY = startY + (targetY - startY) * eased
		local curDepth = math.min(targetDepth, worldYToDepth(curY))
		local stratum = DrillMath.getDeepestStratum(curDepth)
		local hardness = math.clamp((stratum.order - 1) / 7, 0, 1)

		StratumSignController.setPlungeFocus(colX, curY)

		if not enteredSurface and (curY - tipOffset) <= DECK_Y then
			enteredSurface = true
			boreCtrl.triggerSurfaceEntry(stratum)
			audioCtrl.onSurfaceEntry()
		end
		if stratum.order > lastStratumOrder then
			lastStratumOrder = stratum.order
			boreCtrl.triggerStratumBreach(stratum, curY)
			audioCtrl.onStratumBreach(stratum.order)
			breachPunch = 0.26 + hardness * 0.34

			if stratum.order >= 5 and not autoMode then
				local breachPulse = UiKit.makeFrame({
					name = "DeepBreachPulse",
					size = UDim2.fromScale(1, 1),
					color = stratum.color,
					transparency = 0.84,
					stroke = false,
					parent = screenGui,
				})
				breachPulse.ZIndex = 26
				local pt = TweenService:Create(breachPulse, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
				pt:Play()
				pt.Completed:Connect(function()
					if breachPulse.Parent then
						breachPulse:Destroy()
					end
				end)
			end

			local breachPopup, breachLbl = UiKit.makePill({
				name = "BreachLuckPopup",
				height = 30,
				position = UDim2.new(0.5, 0, 0, 144),
				anchorPoint = Vector2.new(0.5, 0),
				text = string.format("BREACHED %s!  •  x%.1f LUCK!", string.upper(stratum.name), stratum.luckMult),
				color = stratum.color,
				textColor = UiKit.Colors.TextOnColor,
				strokeColor = UiKit.Colors.Stroke,
				strokeThickness = 2.6,
				textSize = 15,
				textStroke = true,
				radius = 4,
				paddingX = 14,
				parent = screenGui,
			})
			breachPopup.ZIndex = 27
			local bScale = Instance.new("UIScale")
			bScale.Scale = 0.72
			bScale.Parent = breachPopup
			TweenService:Create(bScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.05 }):Play()
			task.delay(0.85, function()
				if breachPopup.Parent then
					local fadeInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					local ft = TweenService:Create(breachLbl, fadeInfo, { TextTransparency = 1 })
					local bStroke = breachLbl:FindFirstChildOfClass("UIStroke")
					if bStroke then
						TweenService:Create(bStroke, fadeInfo, { Transparency = 1 }):Play()
					end
					ft:Play()
					ft.Completed:Connect(function()
						if breachPopup.Parent then
							breachPopup:Destroy()
						end
					end)
				end
			end)

			local bs = Instance.new("Sound")
			bs.SoundId = AUDIO_RECORD_CHIME
			bs.Volume = 0.38
			bs.PlaybackSpeed = 0.88 + stratum.order * 0.08
			bs.Parent = SoundService
			bs:Play()
			task.delay(1.8, function()
				if bs.Parent then
					bs:Destroy()
				end
			end)
		end

		local fxDt = dt * math.max(0.18, simTimeScale)
		spinAngle += fxDt * (12 + 24 * speedNorm + 8 * hardness)
		local drillBaseCF = CFrame.new(colX, curY, frontZ)
		drillModel:PivotTo(drillBaseCF * CFrame.Angles(0, spinAngle, 0))
		ModelFactory.updateDrillBitAnimation(drillModel, drillBaseCF, spinAngle, realElapsed)
		boreCtrl.update(fxDt, curY, stratum, true)
		depositField.update(curY - tipOffset, dt, onDepositHit, simTimeScale)
		atmoCtrl.update(curY, stratum.order)
		if pendingDepositPunch > 0 then
			breachPunch = math.max(breachPunch, pendingDepositPunch)
			pendingDepositPunch = 0
		end
		audioCtrl.update(dt, stratum.order, alpha, speedNorm, simTimeScale)

		sparks.Rate = 32 + hardness * 105
		sparks.Color = ColorSequence.new(if stratum.order >= 3 then Color3.fromRGB(255, 195, 95) else stratum.color, stratum.color)
		dustEmitter.Rate = 55 - hardness * 20
		dustEmitter.Color = ColorSequence.new(stratum.color)

		depthLbl.Text = DrillMath.formatMeters(curDepth)
		stratumLbl.Text = string.format("%s  •  x%.1f Luck", stratum.name, stratum.luckMult)
		stratumLbl.TextColor3 = stratum.color
		if isSupercharged then
			descLbl.Text = "SUPERCHARGED MOLTEN PLUNGE! +35% DEPTH"
			descLbl.TextColor3 = Color3.fromRGB(255, 168, 55)
		elseif plungeData.isOverdrive == true then
			descLbl.Text = "OVERDRIVE ACTIVE! +15% Depth & +25% Luck"
			descLbl.TextColor3 = Color3.fromRGB(255, 195, 65)
		else
			descLbl.Text = stratum.description
		end

		if pbBar and pbLbl and not pbBroken and curDepth > prevBestDepth then
			pbBroken = true
			pbBar.Color = Color3.fromRGB(255, 220, 65)
			pbLbl.Text = "★ NEW PERSONAL BEST!"
			pbLbl.TextColor3 = Color3.fromRGB(255, 220, 65)
			local s = Instance.new("Sound")
			s.SoundId = AUDIO_RECORD_CHIME
			s.Volume = 0.55
			s.PlaybackSpeed = 1.15
			s.Parent = SoundService
			s:Play()
			task.delay(2.6, function()
				if s.Parent then s:Destroy() end
			end)
		end
		if srvBar and srvLbl and not srvBroken and curDepth > serverBestDepth then
			srvBroken = true
			srvBar.Color = Color3.fromRGB(255, 115, 255)
			srvLbl.Text = "👑 NEW SERVER RECORD!"
			srvLbl.TextColor3 = Color3.fromRGB(255, 115, 255)
			local s = Instance.new("Sound")
			s.SoundId = AUDIO_RECORD_CHIME
			s.Volume = 0.65
			s.PlaybackSpeed = 1.25
			s.Parent = SoundService
			s:Play()
			task.delay(2.6, function()
				if s.Parent then s:Destroy() end
			end)
		end

		local railAlpha = math.clamp((DECK_Y - curY) / math.max(1, GameConfig.TOTAL_COLUMN_HEIGHT), 0, 1)
		railPointer.Position = UDim2.new(0.5, 0, railAlpha, 0)

		breachPunch = math.max(0, breachPunch - dt * 1.1)
		local critShakeMult = if isSupercharged then 1.45 else 1.0
		local baseShake = (0.18 + hardness * 0.24 + breachPunch) * critShakeMult * (1 - alpha * 0.55)
		local shake = math.sin(realElapsed * 48) * baseShake
		curSlowMoFov += (slowMoZoomFovTarget * slowMoBlend - curSlowMoFov) * math.clamp(dt * 10, 0, 1)
		curSlowMoDist += (slowMoZoomDistTarget * slowMoBlend - curSlowMoDist) * math.clamp(dt * 10, 0, 1)
		local targetFov = math.clamp(baseFov + speedNorm * (4.5 + dramaIntensity * 6.5) + hardness * 5.5 + breachPunch * 7.0 - curSlowMoFov, baseFov - 8, baseFov + 22)
		cam.FieldOfView += (targetFov - cam.FieldOfView) * math.clamp(dt * 9, 0, 1)
		cam.CFrame = CFrame.lookAt(
			Vector3.new(colX + camOffsetX + shake, curY + 10, frontZ + 56 + hardness * 6 - breachPunch * 4 - curSlowMoDist),
			Vector3.new(colX, curY - 6, frontZ - 2)
		)
	end

	sparks.Rate = 0
	dustEmitter.Rate = 0
	if critFire then
		critFire.Enabled = false
	end
	if critBurst then
		critBurst.Rate = 0
	end
	for _, desc in ipairs(drillModel:GetDescendants()) do
		if desc:IsA("ParticleEmitter") then
			desc.Enabled = false
		end
	end
	audioCtrl.fadeOut(0.45)
	depthLbl.Text = "FINAL DEPTH: " .. DrillMath.formatMeters(targetDepth)

	local finalStratum = DrillMath.getDeepestStratum(targetDepth)
	local windElapsed = 0
	while windElapsed < 0.45 do
		local dt = RunService.RenderStepped:Wait()
		windElapsed += dt
		local windAlpha = math.clamp(windElapsed / 0.45, 0, 1)
		spinAngle += dt * 14 * (1 - windAlpha)
		local drillBaseCF = CFrame.new(colX, targetY, frontZ)
		drillModel:PivotTo(drillBaseCF * CFrame.Angles(0, spinAngle, 0))
		ModelFactory.updateDrillBitAnimation(drillModel, drillBaseCF, spinAngle, realElapsed + windElapsed)
		boreCtrl.update(dt, targetY, finalStratum, false)
		depositField.update(targetY - tipOffset, dt, onDepositHit)
		curSlowMoDist += (0 - curSlowMoDist) * math.clamp(dt * 12, 0, 1)
		cam.FieldOfView += (baseFov - cam.FieldOfView) * math.clamp(dt * 10, 0, 1)
	end
	cam.FieldOfView = baseFov

	StratumSignController.clearPlungeFocus()
	banner:Destroy()
	if hitSpotlight.Parent then
		hitSpotlight:Destroy()
	end
	depthRail:Destroy()
	boreCtrl.destroy()
	audioCtrl.destroy()
	drillModel:Destroy()

	-- =========================================================================
	-- FRAMELESS SILHOUETTE RNG REVEAL + GLOWING YELLOW SUNBURST BACKGROUND
	-- (No card background, no viewport box!)
	-- =========================================================================
	local findInst = plungeData.find
	local findDef = GameConfig.FindsById[findInst.findId]
	local mutDef = GameConfig.MUTATIONS[findInst.mutationId] or GameConfig.MUTATIONS.Normal
	local rarityDef = if findDef then (GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common) else GameConfig.RARITIES.Common
	local baseOneIn = plungeData.oneIn or DrillMath.computeBaseOneIn(findInst.findId, findInst.mutationId)
	local effOneIn = plungeData.effectiveOneIn or baseOneIn

	local modal = Instance.new("TextButton")
	modal.Name = "RevealModal"
	modal.Size = UDim2.fromScale(1, 1)
	modal.BackgroundTransparency = 1
	modal.Text = ""
	modal.AutoButtonColor = false
	modal.BorderSizePixel = 0
	modal.Active = true
	modal.Modal = true
	modal.ZIndex = 16
	modal.Parent = screenGui

	-- Centered transparent vertical stack (auto-scales to viewport height so elements NEVER overlap!)
	local stage = Instance.new("Frame")
	stage.Name = "RevealStage"
	stage.Size = UDim2.fromOffset(520, 536)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.BackgroundTransparency = 1
	stage.BorderSizePixel = 0
	stage.ZIndex = 17
	stage.Parent = modal

	local stageFitScale = Instance.new("UIScale")
	stageFitScale.Parent = stage
	UiKit.bindResponsive(stage, function(vp: Vector2)
		-- Fit full width (including the 614px bottom ActionButtons row) AND height across phones, tablets & desktops
		stageFitScale.Scale = UiKit.fitScale(628, 556, 0.94, 0.90, 0.50, 1.08, vp)
	end)

	local stageLayout = Instance.new("UIListLayout")
	stageLayout.FillDirection = Enum.FillDirection.Vertical
	stageLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stageLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	stageLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stageLayout.Padding = UDim.new(0, 6)
	stageLayout.Parent = stage

	-- 1. Floating top banner text (hidden during silhouette-only roll)
	local headerLbl = UiKit.makeLabel({
		name = "HeaderLabel",
		size = UDim2.fromOffset(480, 36),
		text = "",
		color = UiKit.Colors.Gold,
		font = Enum.Font.GothamBlack,
		textSize = 30,
		textStroke = true,
		textStrokeThickness = 3.2,
		parent = stage,
	})
	headerLbl.LayoutOrder = 1
	headerLbl.Visible = false
	headerLbl.ZIndex = 24

	-- 2. Center artifact slot holding the glowing yellow sunburst + transparent 3D viewport
	local artSlot = Instance.new("Frame")
	artSlot.Name = "ArtifactSlot"
	artSlot.Size = UDim2.fromOffset(300, 260)
	artSlot.BackgroundTransparency = 1
	artSlot.BorderSizePixel = 0
	artSlot.ClipsDescendants = false
	artSlot.LayoutOrder = 2
	artSlot.ZIndex = 18
	artSlot.Parent = stage

	-- Glowing Golden-Yellow Sunburst & Concentric Halo Aura behind the artifact
	local glowAnchor = Instance.new("Frame")
	glowAnchor.Name = "YellowGlowAura"
	glowAnchor.Size = UDim2.fromOffset(360, 360)
	glowAnchor.Position = UDim2.fromScale(0.5, 0.5)
	glowAnchor.AnchorPoint = Vector2.new(0.5, 0.5)
	glowAnchor.BackgroundTransparency = 1
	glowAnchor.ZIndex = 17
	glowAnchor.Parent = artSlot

	local glowPulseScale = Instance.new("UIScale")
	glowPulseScale.Scale = 1
	glowPulseScale.Parent = glowAnchor

	local haloOuter = UiKit.makeFrame({
		name = "HaloOuter",
		size = UDim2.fromOffset(350, 350),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.fromRGB(255, 212, 32),
		transparency = 0.80,
		radius = 175,
		stroke = false,
		parent = glowAnchor,
	})
	haloOuter.ZIndex = 17

	local haloMid = UiKit.makeFrame({
		name = "HaloMid",
		size = UDim2.fromOffset(260, 260),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.fromRGB(255, 232, 68),
		transparency = 0.58,
		radius = 130,
		stroke = false,
		parent = glowAnchor,
	})
	haloMid.ZIndex = 18

	local haloCore = UiKit.makeFrame({
		name = "HaloCore",
		size = UDim2.fromOffset(175, 175),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.fromRGB(255, 248, 148),
		transparency = 0.28,
		radius = 88,
		stroke = false,
		parent = glowAnchor,
	})
	haloCore.ZIndex = 19

	local raysHolder = Instance.new("Frame")
	raysHolder.Name = "SunburstRays"
	raysHolder.Size = UDim2.fromScale(1, 1)
	raysHolder.Position = UDim2.fromScale(0.5, 0.5)
	raysHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	raysHolder.BackgroundTransparency = 1
	raysHolder.ZIndex = 18
	raysHolder.Parent = glowAnchor

	local RAY_COUNT = 12
	for r = 1, RAY_COUNT do
		local ray = Instance.new("Frame")
		ray.Name = "Ray_" .. r
		ray.Size = UDim2.fromOffset(22, 330)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Rotation = (r - 1) * (180 / RAY_COUNT)
		ray.BackgroundColor3 = Color3.fromRGB(255, 236, 86)
		ray.BackgroundTransparency = 0.52
		ray.BorderSizePixel = 0
		ray.ZIndex = 18
		ray.Parent = raysHolder

		local rayGrad = Instance.new("UIGradient")
		rayGrad.Rotation = 90
		rayGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.45),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(0.75, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		rayGrad.Parent = ray
	end

	-- Completely transparent 3D ViewportFrame (NO box background, NO border!)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "ArtifactViewport"
	vp.Size = UDim2.fromOffset(270, 250)
	vp.Position = UDim2.fromScale(0.5, 0.5)
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.BackgroundTransparency = 1
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(205, 208, 215)
	vp.LightColor = Color3.fromRGB(255, 252, 244)
	-- Pure black silhouette during RNG rolling!
	vp.ImageColor3 = Color3.new(0, 0, 0)
	vp.ZIndex = 22
	vp.Parent = artSlot

	local vpScale = Instance.new("UIScale")
	vpScale.Scale = 1
	vpScale.Parent = vp

	local vpCam = Instance.new("Camera")
	vpCam.FieldOfView = 45
	vpCam.CFrame = CFrame.lookAt(Vector3.new(0, 1.45, -2.95), Vector3.new(0, 0.95, 0))
	vpCam.Parent = vp
	vp.CurrentCamera = vpCam

	local previewModel: Model? = nil
	local previewBasePivot = CFrame.new()
	local previewSpinAngle = 0
	local function setPreviewModel(fId: string, mId: string)
		if (ModelFactory :: any).frameModelInViewport then
			local m, _, basePivot = (ModelFactory :: any).frameModelInViewport(vp, fId, mId, previewSpinAngle)
			previewBasePivot = basePivot
			previewModel = m
		else
			if previewModel then
				previewModel:Destroy()
				previewModel = nil
			end
			local m = ModelFactory.buildFindModel(fId, mId, CFrame.new())
			m.Parent = vp
			previewBasePivot = m:GetPivot()
			m:PivotTo(CFrame.Angles(0, previewSpinAngle, 0) * previewBasePivot)
			previewModel = m
		end
	end

	local glowElapsed = 0
	local rotConn = RunService.RenderStepped:Connect(function(dt: number)
		glowElapsed += dt
		raysHolder.Rotation = (raysHolder.Rotation + dt * 28) % 360
		glowPulseScale.Scale = 1 + math.sin(glowElapsed * 4.5) * 0.045
		if previewModel and previewModel.Parent then
			previewSpinAngle += dt * 1.9
			previewModel:PivotTo(CFrame.Angles(0, previewSpinAngle, 0) * previewBasePivot)
			if (ModelFactory :: any).animateTierAccents then
				(ModelFactory :: any).animateTierAccents(previewModel, glowElapsed)
			end
		end
	end)

	-- 3. Floating Artifact Name
	local nameLbl = UiKit.makeLabel({
		name = "FindNameLabel",
		size = UDim2.fromOffset(480, 34),
		text = "",
		color = UiKit.Colors.TextOnColor,
		font = Enum.Font.GothamBlack,
		textSize = 28,
		textStroke = true,
		textStrokeThickness = 3,
		parent = stage,
	})
	nameLbl.LayoutOrder = 3
	nameLbl.Visible = false
	nameLbl.ZIndex = 24

	-- 4. Floating Boxless Rarity Line
	local rarityPill = Instance.new("Frame")
	rarityPill.Name = "RarityPill"
	rarityPill.Size = UDim2.fromOffset(480, 28)
	rarityPill.BackgroundTransparency = 1
	rarityPill.BorderSizePixel = 0
	rarityPill.LayoutOrder = 4
	rarityPill.Visible = false
	rarityPill.ZIndex = 24
	rarityPill.Parent = stage
	local rarityPillLbl = UiKit.makeLabel({
		size = UDim2.fromScale(1, 1),
		text = "",
		color = UiKit.Colors.TextOnColor,
		font = Enum.Font.GothamBlack,
		textSize = 16,
		textStroke = true,
		textStrokeThickness = 2.4,
		parent = rarityPill,
	})
	rarityPillLbl.ZIndex = 25

	local rebirthMult = plungeData.rebirthMult or 1
	local mutMult = plungeData.mutationMult or mutDef.cashMult
	local totalMult = plungeData.totalMult or (mutMult * rebirthMult)

	-- 5. Floating Metrics Line (cleanly ABOVE the buttons, zero overlap!)
	local metricsLbl = UiKit.makeLabel({
		name = "MetricsLabel",
		size = UDim2.fromOffset(480, 26),
		text = "",
		color = UiKit.Colors.Cash,
		font = Enum.Font.GothamBlack,
		textSize = 18,
		textStroke = true,
		textStrokeThickness = 2.4,
		parent = stage,
	})
	metricsLbl.LayoutOrder = 5
	metricsLbl.Visible = false
	metricsLbl.ZIndex = 24

	-- Stage A: Build RNG Roulette sequence (pure black silhouette over glowing yellow aura!)
	local pool: { string } = {}
	if type(plungeData.rollPool) == "table" and #plungeData.rollPool > 0 then
		for _, id in ipairs(plungeData.rollPool) do
			if GameConfig.FindsById[id] then
				table.insert(pool, id)
			end
		end
	end
	if #pool == 0 then
		for _, f in ipairs(GameConfig.FINDS) do
			table.insert(pool, f.id)
		end
	end

	local mutKeys = { "Normal", "Normal", "Normal", "Golden", "Crystalline", "Molten", "Void" }
	local totalTicks = if autoMode then 6 else 16
	local tickSequence: { { findId: string, mutId: string } } = {}
	local prevId = ""
	for i = 1, totalTicks do
		if i == totalTicks then
			table.insert(tickSequence, { findId = findInst.findId, mutId = findInst.mutationId })
		else
			local pick = pool[math.random(1, #pool)]
			if #pool > 1 and pick == prevId then
				for _, alt in ipairs(pool) do
					if alt ~= prevId then
						pick = alt
						break
					end
				end
			end
			prevId = pick
			local mutPick = mutKeys[math.random(1, #mutKeys)]
			table.insert(tickSequence, { findId = pick, mutId = mutPick })
		end
	end

	for i, entry in ipairs(tickSequence) do
		local tDef = GameConfig.FindsById[entry.findId] or GameConfig.FINDS[1]
		local tMut = GameConfig.MUTATIONS[entry.mutId] or GameConfig.MUTATIONS.Normal

		setPreviewModel(tDef.id, tMut.id)
		-- Pure black silhouette during RNG rolling ticks
		vp.ImageColor3 = Color3.new(0, 0, 0)

		if i < totalTicks then
			vpScale.Scale = 1.12
			TweenService:Create(vpScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
			local progress = (i - 1) / math.max(1, totalTicks - 2)
			playRevealTick(progress, autoMode == true)
			local delaySec = if autoMode
				then (0.05 + 0.09 * (progress ^ 2))
				else (0.045 + 0.315 * (progress ^ 3))
			task.wait(delaySec)
		end
	end

	-- Stage B: Impact Climax & Silhouette -> Full-Color Reveal over Glowing Yellow Sunburst!
	playExcavatedSfx(rarityDef.id, findInst.mutationId, plungeData.isNewDiscovery == true, autoMode == true)
	local impactFlash = UiKit.makeFrame({
		name = "ImpactFlash",
		size = UDim2.fromScale(1, 1),
		color = Color3.fromRGB(255, 240, 110),
		transparency = 0.22,
		stroke = false,
		parent = modal,
	})
	impactFlash.ZIndex = 30
	local flashTween = TweenService:Create(impactFlash, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	flashTween:Play()
	flashTween.Completed:Connect(function()
		if impactFlash.Parent then
			impactFlash:Destroy()
		end
	end)

	-- Reveal silhouette into full color + punchy size-weighted pop
	local sizeId = findInst.sizeId or plungeData.sizeId or "Normal"
	local sizeDef = DrillMath.getSizeDef(sizeId)
	local targetRevealScale = math.clamp(0.88 + (sizeDef.order - 1) * 0.065, 0.88, 1.14)
	TweenService:Create(vp, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageColor3 = Color3.new(1, 1, 1) }):Play()
	vpScale.Scale = targetRevealScale * 1.32
	TweenService:Create(vpScale, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetRevealScale }):Play()

	-- Golden-yellow radial burst sparkles behind the unveiled artifact (parented to artSlot so UIListLayout ignores them!)
	for s = 1, 16 do
		local angle = (s / 16) * math.pi * 2
		local spark = UiKit.makeFrame({
			name = "RevealSpark",
			size = UDim2.fromOffset(12, 12),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = if s % 2 == 0 then Color3.fromRGB(255, 242, 92) else Color3.fromRGB(255, 204, 28),
			radius = 6,
			stroke = false,
			parent = artSlot,
		})
		spark.ZIndex = 23
		local dist = 145 + (s % 3) * 35
		local targetPos = UDim2.new(0.5, math.cos(angle) * dist, 0.5, math.sin(angle) * dist)
		local stw = TweenService:Create(spark, TweenInfo.new(0.55, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Position = targetPos,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(4, 4),
		})
		stw:Play()
		stw.Completed:Connect(function()
			if spark.Parent then
				spark:Destroy()
			end
		end)
	end

	headerLbl.Visible = true
	headerLbl.Text = if plungeData.isNewDiscovery then "NEW DISCOVERY!" else "EXCAVATED!"
	headerLbl.TextColor3 = if plungeData.isNewDiscovery then UiKit.Colors.Gold else UiKit.Colors.Luck

	local sizePrefix = if sizeId ~= "Normal" then ("[" .. string.upper(sizeDef.name) .. "] ") else ""
	local mutPrefix = if findInst.mutationId ~= "Normal" then ("[" .. mutDef.name .. "] ") else ""
	nameLbl.Visible = true
	nameLbl.Text = sizePrefix .. mutPrefix .. (if findDef then findDef.name else findInst.findId)
	nameLbl.TextColor3 = if findInst.mutationId == "Normal" then (if sizeId ~= "Normal" then sizeDef.color else UiKit.Colors.TextOnColor) else mutDef.color

	local weightKg = findInst.weightKg or plungeData.weightKg
	local sizeTag = string.upper(sizeDef.name) .. (if weightKg then (" (" .. DrillMath.formatWeight(weightKg) .. ")  •  ") else "  •  ")
	rarityPill.Size = UDim2.fromOffset(500, 28)
	rarityPill.Visible = true
	rarityPillLbl.TextColor3 = rarityDef.color
	rarityPillLbl.Text = string.format("%s%s  •  %s  (Luck %s)", sizeTag, string.upper(rarityDef.name), DrillMath.formatOneIn(baseOneIn), DrillMath.formatOneIn(effOneIn))

	metricsLbl.Visible = true
	metricsLbl.Text = string.format(
		"$%s/s   •   Sell $%s   •   %s",
		DrillMath.formatNumber(plungeData.cashPerSec),
		DrillMath.formatNumber(plungeData.sellValue),
		DrillMath.formatMultiplier(totalMult)
	)

	local depositSummary = plungeData.depositSummary :: StratumDeposits.PlungeDepositSummary?
	if type(depositSummary) == "table" and (depositSummary.hitCount or 0) > 0 then
		local partsSummary: { string } = { string.format("⛏ %d VEINS HIT", depositSummary.hitCount) }
		if (depositSummary.luckBonus or 0) > 0 then
			table.insert(partsSummary, string.format("+%d%% LUCK", math.floor(depositSummary.luckBonus * 100 + 0.5)))
		end
		if (depositSummary.mutationBonus or 0) > 0 then
			table.insert(partsSummary, string.format("+%d%% MUT", math.floor(depositSummary.mutationBonus * 100 + 0.5)))
		end
		if (depositSummary.sizeBonus or 0) > 0 then
			table.insert(partsSummary, string.format("+%d%% SIZE", math.floor(depositSummary.sizeBonus * 100 + 0.5)))
		end
		if (depositSummary.bonusCash or 0) > 0 then
			table.insert(partsSummary, "+$" .. DrillMath.formatNumber(depositSummary.bonusCash))
		end
		if (depositSummary.bonusPower or 0) > 0 then
			table.insert(partsSummary, "+" .. DrillMath.formatNumber(depositSummary.bonusPower) .. " PWR")
		end
		if (depositSummary.bonusDepth or 0) > 0 then
			table.insert(partsSummary, "+" .. DrillMath.formatMeters(depositSummary.bonusDepth))
		end
		if depositSummary.feverTriggered == true then
			table.insert(partsSummary, "🔥 FEVER")
		end
		local depositPill, depositPillLbl = UiKit.makePill({
			name = "DepositBonusSummary",
			height = 24,
			text = table.concat(partsSummary, "  •  "),
			dotColor = UiKit.Colors.Luck,
			textColor = Color3.fromRGB(165, 238, 255),
			textSize = 13,
			textStroke = true,
			parent = stage,
		})
		depositPill.LayoutOrder = 6
		depositPill.ZIndex = 24
		depositPillLbl.ZIndex = 25
	end

	local milestoneLbl: TextLabel? = nil
	if type(plungeData.unlockedMilestones) == "table" and #plungeData.unlockedMilestones > 0 then
		milestoneLbl = UiKit.makeLabel({
			name = "MilestoneBanner",
			size = UDim2.fromOffset(500, 24),
			text = "MILESTONE: " .. table.concat(plungeData.unlockedMilestones, " • "),
			color = UiKit.Colors.Gold,
			font = Enum.Font.GothamBlack,
			textSize = 14,
			textStroke = true,
			textStrokeThickness = 2,
			truncate = true,
			parent = stage,
		})
		milestoneLbl.LayoutOrder = 7
		milestoneLbl.ZIndex = 24
	end

	local closed = false
	local function close(choice: string)
		if closed then
			return
		end
		closed = true
		rotConn:Disconnect()
		if previewModel then
			previewModel:Destroy()
			previewModel = nil
		end
		modal:Destroy()
		CutawayDirector.restoreCamera()
		onAction(choice, findInst.uid)
	end

	task.wait(0.3)

	-- 6. Floating action buttons inside the vertical stack (guaranteed zero overlap with metrics!)
	local btnRow = Instance.new("Frame")
	btnRow.Name = "ActionButtons"
	btnRow.Size = UDim2.fromOffset(614, 52)
	btnRow.BackgroundTransparency = 1
	btnRow.LayoutOrder = 8
	btnRow.ZIndex = 26
	btnRow.Parent = stage

	local btnLayout = Instance.new("UIListLayout")
	btnLayout.FillDirection = Enum.FillDirection.Horizontal
	btnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	btnLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	btnLayout.SortOrder = Enum.SortOrder.LayoutOrder
	btnLayout.Padding = UDim.new(0, 10)
	btnLayout.Parent = btnRow

	local placeBtn = UiKit.makeButton({
		name = "PlaceBestBtn",
		size = UDim2.fromOffset(172, 46),
		text = "Auto-Place Best",
		gradient = UiKit.Gradients.Green,
		textSize = 16,
		radius = 3,
		strokeThickness = 3,
		parent = btnRow,
	})
	placeBtn.LayoutOrder = 1
	placeBtn.Activated:Connect(function()
		close("PlaceBest")
	end)

	local sellBtn = UiKit.makeButton({
		name = "QuickSellBtn",
		size = UDim2.fromOffset(142, 46),
		text = "Quick Sell",
		gradient = UiKit.Gradients.Danger,
		textSize = 16,
		radius = 3,
		strokeThickness = 3,
		parent = btnRow,
	})
	sellBtn.LayoutOrder = 2
	sellBtn.Activated:Connect(function()
		close("SellFind")
	end)

	local keepBtn = UiKit.makeButton({
		name = "KeepInBagBtn",
		size = UDim2.fromOffset(152, 46),
		text = "Keep in Bag",
		gradient = UiKit.Gradients.Cyan,
		textSize = 16,
		radius = 3,
		strokeThickness = 3,
		parent = btnRow,
	})
	keepBtn.LayoutOrder = 3
	keepBtn.Activated:Connect(function()
		close("Keep")
	end)

	local holdBtn = UiKit.makeButton({
		name = "HoldBtn",
		size = UDim2.fromOffset(112, 46),
		text = "Hold",
		gradient = UiKit.Gradients.Purple,
		textSize = 16,
		radius = 3,
		strokeThickness = 3,
		parent = btnRow,
	})
	holdBtn.LayoutOrder = 4
	holdBtn.Activated:Connect(function()
		close("Hold")
	end)

	if autoMode then
		task.delay(1.6, function()
			close("Keep")
		end)
	end

	while not closed do
		task.wait()
	end
end

return CutawayDirector
