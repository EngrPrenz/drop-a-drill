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
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DrillMath = require(ReplicatedStorage.Shared.DrillMath)
local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)
local DrillVFXConfig = require(ReplicatedStorage.Shared.DrillVFXConfig)
local StratumDeposits = require(ReplicatedStorage.Shared.StratumDeposits)
local UiKit = require(script.Parent.UiKit)
local StratumSignController = require(script.Parent.StratumSignController)
local DrillVFXController = require(script.Parent.DrillVFXController)
local DepositVisuals = require(script.Parent.DepositVisuals)

local CutawayDirector = {}

local DECK_Y = GameConfig.TOTAL_COLUMN_HEIGHT
local savedPreDrillCamType: Enum.CameraType? = nil
local savedPreDrillCamCF: CFrame? = nil
local savedPreDrillCamFov: number? = nil
local clearCinematicTreatment: (() -> ())? = nil
local activeCinematicTreatment: ((number) -> ())? = nil
local activeCinematicAmount: number = 0
local gaugeExitCamCF: CFrame? = nil
local gaugeExitCamFov: number? = nil
local activeRevealBlur: BlurEffect? = nil

function CutawayDirector.restoreCamera()
	if clearCinematicTreatment then
		clearCinematicTreatment()
	end
	if activeRevealBlur then
		activeRevealBlur:Destroy()
		activeRevealBlur = nil
	end
	activeCinematicTreatment = nil
	activeCinematicAmount = 0
	gaugeExitCamCF = nil
	gaugeExitCamFov = nil
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	cam:SetAttribute("InDrillCutaway", nil)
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

local function evaluateMomentumCurve(alpha: number, autoMode: boolean): (number, number)
	local a = math.clamp(alpha, 0, 1)
	local stallStart = if autoMode then 0.66 else 0.60
	local stallExp = if autoMode then 2.2 else 2.8
	local cruiseDrop = 0.22
	local cruiseEndSpeed = 1 - cruiseDrop
	local cruiseArea = stallStart * (1 - cruiseDrop / 2.3)
	local stallArea = cruiseEndSpeed * (1 - stallStart) / (stallExp + 1)
	local totalArea = cruiseArea + stallArea

	if a <= stallStart then
		local u = a / stallStart
		local speed = 1 - cruiseDrop * (u ^ 1.3)
		local area = a - cruiseDrop * (stallStart / 2.3) * (u ^ 2.3)
		return math.clamp(area / totalArea, 0, 1), math.clamp(speed, 0, 1)
	else
		local q = (a - stallStart) / (1 - stallStart)
		local speed = cruiseEndSpeed * ((1 - q) ^ stallExp)
		local area = cruiseArea + cruiseEndSpeed * (1 - stallStart) * (1 - ((1 - q) ^ (stallExp + 1))) / (stallExp + 1)
		return math.clamp(area / totalArea, 0, 1), math.clamp(speed, 0, 1)
	end
end

local function sampleMomentumColor(m: number): Color3
	if m >= 0.55 then
		local t = math.clamp((m - 0.55) / 0.45, 0, 1)
		return GOLD_COLOR:Lerp(GREEN_COLOR, t)
	elseif m >= 0.25 then
		local t = math.clamp((m - 0.25) / 0.30, 0, 1)
		return ORANGE_COLOR:Lerp(GOLD_COLOR, t)
	else
		local t = math.clamp(m / 0.25, 0, 1)
		return CRIMSON_COLOR:Lerp(ORANGE_COLOR, t)
	end
end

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

	if rarityId == "Secret" then
		spawnHit("RevealJackpot", AUDIO_REVEAL_JACKPOT, 0.85, 0.94)
		spawnHit("RevealFanfare", AUDIO_REVEAL_FANFARE, 0.84, 1.12)
		spawnHit("RevealChime", AUDIO_REVEAL_CHIME, 0.72, 1.24, 0.05)
		spawnHit("RevealBling", AUDIO_REVEAL_BLING, 0.72, 1.16, 0.10)
	elseif rarityId == "Legendary" or rarityId == "Mythic" then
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

	if isNewDiscovery and rarityId ~= "Legendary" and rarityId ~= "Mythic" and rarityId ~= "Secret" then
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

type RevealPalette = {
	outer: Color3,
	mid: Color3,
	core: Color3,
	ray: Color3,
	flash: Color3,
	sparkA: Color3,
	sparkB: Color3,
}

type RevealDrama = {
	tierLevel: number,
	totalTicks: number,
	squeezeDuration: number,
	shakePx: number,
	ringCount: number,
	sparkCount: number,
	confettiCount: number,
	canSkip: boolean,
}

local REVEAL_PALETTES: { [string]: RevealPalette } = {
	Common = {
		outer = Color3.fromRGB(228, 232, 240),
		mid = Color3.fromRGB(246, 248, 252),
		core = Color3.fromRGB(255, 255, 255),
		ray = Color3.fromRGB(255, 255, 255),
		flash = Color3.fromRGB(255, 255, 255),
		sparkA = Color3.fromRGB(255, 255, 255),
		sparkB = Color3.fromRGB(235, 238, 246),
	},
	Uncommon = {
		outer = Color3.fromRGB(36, 178, 86),
		mid = Color3.fromRGB(78, 234, 132),
		core = Color3.fromRGB(196, 255, 212),
		ray = Color3.fromRGB(92, 245, 146),
		flash = Color3.fromRGB(182, 255, 206),
		sparkA = Color3.fromRGB(96, 250, 148),
		sparkB = Color3.fromRGB(38, 196, 98),
	},
	Rare = {
		outer = Color3.fromRGB(36, 128, 235),
		mid = Color3.fromRGB(74, 184, 255),
		core = Color3.fromRGB(192, 236, 255),
		ray = Color3.fromRGB(92, 198, 255),
		flash = Color3.fromRGB(178, 232, 255),
		sparkA = Color3.fromRGB(94, 204, 255),
		sparkB = Color3.fromRGB(46, 134, 250),
	},
	Epic = {
		outer = Color3.fromRGB(134, 48, 232),
		mid = Color3.fromRGB(194, 98, 255),
		core = Color3.fromRGB(236, 196, 255),
		ray = Color3.fromRGB(208, 124, 255),
		flash = Color3.fromRGB(228, 182, 255),
		sparkA = Color3.fromRGB(214, 128, 255),
		sparkB = Color3.fromRGB(148, 66, 242),
	},
	Legendary = {
		outer = Color3.fromRGB(245, 168, 24),
		mid = Color3.fromRGB(255, 214, 58),
		core = Color3.fromRGB(255, 248, 176),
		ray = Color3.fromRGB(255, 226, 76),
		flash = Color3.fromRGB(255, 242, 148),
		sparkA = Color3.fromRGB(255, 232, 86),
		sparkB = Color3.fromRGB(255, 166, 32),
	},
	Mythic = {
		outer = Color3.fromRGB(216, 28, 88),
		mid = Color3.fromRGB(255, 76, 138),
		core = Color3.fromRGB(255, 196, 220),
		ray = Color3.fromRGB(255, 96, 156),
		flash = Color3.fromRGB(255, 176, 208),
		sparkA = Color3.fromRGB(255, 92, 152),
		sparkB = Color3.fromRGB(255, 218, 92),
	},
	Secret = {
		outer = Color3.fromRGB(18, 138, 148),
		mid = Color3.fromRGB(48, 228, 214),
		core = Color3.fromRGB(184, 255, 248),
		ray = Color3.fromRGB(56, 245, 224),
		flash = Color3.fromRGB(118, 255, 246),
		sparkA = Color3.fromRGB(56, 245, 224),
		sparkB = Color3.fromRGB(16, 152, 168),
	},
}

local function getRevealPalette(rarityId: string): RevealPalette
	return REVEAL_PALETTES[rarityId] or REVEAL_PALETTES.Common
end

local function getRevealDrama(rarityId: string, mutationId: string, sizeId: string, autoMode: boolean): RevealDrama
	if autoMode then
		return {
			tierLevel = 0,
			totalTicks = 6,
			squeezeDuration = 0.08,
			shakePx = 0,
			ringCount = 1,
			sparkCount = 12,
			confettiCount = 0,
			canSkip = false,
		}
	end
	if rarityId == "Mythic" or rarityId == "Secret" or mutationId == "Void" or sizeId == "Colossal" then
		return {
			tierLevel = 3,
			totalTicks = 16,
			squeezeDuration = 0.58,
			shakePx = 20,
			ringCount = 3,
			sparkCount = 36,
			confettiCount = 26,
			canSkip = false,
		}
	elseif rarityId == "Legendary" then
		return {
			tierLevel = 2,
			totalTicks = 14,
			squeezeDuration = 0.38,
			shakePx = 14,
			ringCount = 2,
			sparkCount = 28,
			confettiCount = 18,
			canSkip = false,
		}
	elseif rarityId == "Epic" then
		return {
			tierLevel = 2,
			totalTicks = 14,
			squeezeDuration = 0.34,
			shakePx = 11,
			ringCount = 2,
			sparkCount = 24,
			confettiCount = 14,
			canSkip = true,
		}
	end
	return {
		tierLevel = 1,
		totalTicks = 12,
		squeezeDuration = 0.22,
		shakePx = 6,
		ringCount = 1,
		sparkCount = 18,
		confettiCount = 0,
		canSkip = true,
	}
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
		update = function(dt: number, stratumOrder: number, alpha: number, momentumNorm: number?, stallFactor: number?, timeScale: number?)
			if fadingOut or not folder.Parent then
				return
			end
			local prof = STRATUM_AUDIO[math.clamp(stratumOrder, 1, #STRATUM_AUDIO)]
			local lerpAlpha = math.clamp(dt * 8.5, 0, 1)
			local m = math.clamp(momentumNorm or 0, 0, 1)
			local stall = math.clamp(stallFactor or 0, 0, 1)
			local ts = math.clamp(timeScale or 1, 0.20, 1)
			local slowAmt = math.clamp((1 - ts) / 0.80, 0, 1)
			local slowPitch = 0.56 + 0.44 * ts
			local motorPitchFactor = (0.38 + 0.74 * (m ^ 0.65)) * slowPitch
			local rockPitchFactor = (0.48 + 0.60 * (m ^ 0.70)) * slowPitch
			local volScale = 0.25 + 0.75 * (m ^ 0.5)

			motorSound.Volume += (prof.motorVol * (0.65 + 0.35 * m) * gainScale - motorSound.Volume) * lerpAlpha
			motorSound.PlaybackSpeed += (prof.motorPitch * motorPitchFactor - motorSound.PlaybackSpeed) * lerpAlpha
			eq.HighGain += ((prof.highGain - stall * 8 - slowAmt * 11) - eq.HighGain) * lerpAlpha
			eq.MidGain += (prof.midGain - eq.MidGain) * lerpAlpha
			eq.LowGain += ((prof.lowGain + stall * 3) - eq.LowGain) * lerpAlpha
			dist.Level += (math.clamp(prof.distLevel + stall * 0.24, 0, 0.75) - dist.Level) * lerpAlpha

			soilSound.Volume += (prof.soilVol * volScale * gainScale - soilSound.Volume) * lerpAlpha
			soilSound.PlaybackSpeed += (prof.soilPitch * (0.72 + 0.32 * m) * slowPitch - soilSound.PlaybackSpeed) * lerpAlpha

			rockSound.Volume += (prof.rockVol * volScale * gainScale - rockSound.Volume) * lerpAlpha
			rockSound.PlaybackSpeed += (prof.rockPitch * rockPitchFactor - rockSound.PlaybackSpeed) * lerpAlpha

			local targetRumble = (prof.rumbleVol * (0.45 + 0.55 * m) + stall * 0.14 + slowAmt * 0.12) * gainScale
			rumbleSound.Volume += (targetRumble - rumbleSound.Volume) * lerpAlpha
		end,
		onStallLockIn = function(hardness: number)
			if not folder.Parent then
				return
			end
			rockBreakSound.Volume = (0.52 + hardness * 0.22) * gainScale
			rockBreakSound.PlaybackSpeed = 0.62 - hardness * 0.10
			rockBreakSound:Play()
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

local function createBoreEffectController(
	colX: number,
	wallFaceZ: number,
	deckY: number,
	bitScale: number,
	vfxProfile: DrillVFXConfig.DrillVFXProfile
)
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
		local isNeon = vfxProfile.boring.neonChunkChance > 0 and math.random() < vfxProfile.boring.neonChunkChance
		local chunkMat = if isNeon
			then Enum.Material.Neon
			elseif vfxProfile.boring.chunkStuds then Enum.Material.Plastic
			else material
		local chunkColor = if isNeon
			then (if math.random() < 0.5 then vfxProfile.primaryColor else vfxProfile.secondaryColor)
			else color
		local s = (0.45 + math.random() * 0.55) * sizeScale * vfxProfile.boring.chunkScaleMult * bitScale
		local baseSize = Vector3.new(s * (0.8 + math.random() * 0.5), s * (0.7 + math.random() * 0.5), s * (0.8 + math.random() * 0.5))
		local p = makeVfxPart("DebrisChunk", baseSize, CFrame.new(origin), chunkColor, chunkMat)
		if chunkMat == Enum.Material.Plastic and vfxProfile.boring.chunkStuds then
			p.TopSurface = Enum.SurfaceType.Studs
			p.FrontSurface = Enum.SurfaceType.Studs
			p.BackSurface = Enum.SurfaceType.Studs
			p.LeftSurface = Enum.SurfaceType.Studs
			p.RightSurface = Enum.SurfaceType.Studs
		end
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
			local isHigh = intensity >= 0.5 or vfxProfile.boring.shockwaveScale >= 1.15
			local shardParts: { Part } = {}
			local shardMat = if isHigh then Enum.Material.Neon else stratum.material
			local shardColor = if isHigh then vfxProfile.boring.shockwaveColor else stratum.color:Lerp(Color3.new(1, 1, 1), 0.2)
			local swScale = vfxProfile.boring.shockwaveScale
			for i = 1, 4 do
				local p = makeVfxPart(
					"ImpactShard_" .. i,
					Vector3.new((1.6 + intensity * 0.8) * bitScale * swScale, 0.45 * bitScale * swScale, 0.45 * bitScale * swScale),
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
			local shardMat = if stratum.order >= 6 or vfxProfile.boring.shockwaveScale >= 1.25 then Enum.Material.Neon else stratum.material
			local shardColor = if stratum.order >= 6
				then stratum.color:Lerp(vfxProfile.boring.shockwaveColor, 0.35)
				elseif vfxProfile.boring.shockwaveScale >= 1.25 then vfxProfile.boring.shockwaveColor
				else stratum.color:Lerp(Color3.new(1, 1, 1), 0.25)
			local swScale = vfxProfile.boring.shockwaveScale
			for i = 1, 4 do
				local p = makeVfxPart(
					"BreachShard_" .. i,
					Vector3.new(1.5 * bitScale * swScale, 0.42 * bitScale * swScale, 0.42 * bitScale * swScale),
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
		update = function(dt: number, curY: number, stratum: GameConfig.StratumDef, isDrilling: boolean, momentumNorm: number?)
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
				elseif vfxProfile.boring.tipGlowMaterial == Enum.Material.Neon then
					tipPocket.Material = Enum.Material.Neon
					tipPocket.Color = vfxProfile.primaryColor
				else
					tipPocket.Material = Enum.Material.Slate
					tipPocket.Color = stratum.color:Lerp(Color3.fromRGB(18, 14, 14), 0.65)
				end

				-- Continuous flying soil/rock debris chunks
				if isDrilling then
					local m = math.clamp(momentumNorm or 1, 0, 1)
					local chunkInterval = 0.042 / math.max(0.18, m ^ 0.75)
					local speedScale = 0.45 + 0.55 * m
					chunkSpawnAccum += dt
					while chunkSpawnAccum >= chunkInterval do
						chunkSpawnAccum -= chunkInterval
						local chunkMat = if stratum.material == Enum.Material.Neon then Enum.Material.CrackedLava else stratum.material
						local chunkCol = if stratum.order >= 7 and math.random() < 0.35 then Color3.fromRGB(255, 135, 38) else stratum.color
						spawnFlyingChunk(
							Vector3.new(colX + (math.random() - 0.5) * boreWidth * 0.65, clampedTipY + 0.9, wallFaceZ + 0.85),
							chunkCol,
							chunkMat,
							0.95 + (stratum.order - 1) * 0.06,
							speedScale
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
					local rad = (1.6 + f * 5.2) * bitScale * vfxProfile.boring.shockwaveScale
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

local function makeCinematicTreatment(screenGui: ScreenGui, camera: Camera): (number) -> ()
	if clearCinematicTreatment then
		clearCinematicTreatment()
	end

	local overlay = Instance.new("Frame")
	overlay.Name = "DrillCinematicBars"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundTransparency = 1
	overlay.ZIndex = 12
	overlay.Parent = screenGui

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "DrillCinematicShade"
	grade.Parent = camera

	local bars = {}
	local shadows = {}
	for _, edge in {0, 1} do
		local shadow = Instance.new("Frame")
		shadow.Name = if edge == 0 then "LeftShade" else "RightShade"
		shadow.AnchorPoint = Vector2.new(edge, 0)
		shadow.Position = UDim2.fromScale(edge, 0)
		shadow.Size = UDim2.fromScale(0.27, 1)
		shadow.BackgroundColor3 = Color3.fromRGB(9, 13, 25)
		shadow.BorderSizePixel = 0
		shadow.ZIndex = 12
		shadow.Parent = overlay

		local fade = Instance.new("UIGradient")
		fade.Rotation = edge * 180
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.34, 0.37),
			NumberSequenceKeypoint.new(0.72, 0.82),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = shadow
		table.insert(shadows, shadow)

		local bar = Instance.new("Frame")
		bar.Name = if edge == 0 then "Top" else "Bottom"
		bar.AnchorPoint = Vector2.new(0, edge)
		bar.Position = UDim2.fromScale(0, edge)
		bar.BackgroundColor3 = Color3.fromRGB(8, 11, 20)
		bar.BorderSizePixel = 0
		bar.ZIndex = 13
		bar.Parent = overlay
		table.insert(bars, bar)
	end

	local function clear()
		clearCinematicTreatment = nil
		activeCinematicTreatment = nil
		activeCinematicAmount = 0
		overlay:Destroy()
		grade:Destroy()
	end
	clearCinematicTreatment = clear

	local function setter(amount: number)
		if not overlay.Parent then
			activeCinematicTreatment = nil
			activeCinematicAmount = 0
			return
		end
		if amount <= 0 then
			clear()
			return
		end
		activeCinematicAmount = amount
		for _, bar in bars do
			bar.Size = UDim2.fromScale(1, 0.066 * amount)
		end
		for _, shadow in shadows do
			shadow.BackgroundTransparency = 1 - 0.67 * amount
		end
		grade.Brightness = -0.068 * amount
		grade.Contrast = 0.13 * amount
		grade.Saturation = -0.10 * amount
		grade.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(234, 242, 255), amount)
	end
	activeCinematicTreatment = setter
	return setter
end

local function acquireCinematicTreatment(screenGui: ScreenGui, camera: Camera): (number) -> ()
	if activeCinematicTreatment and screenGui:FindFirstChild("DrillCinematicBars") then
		return activeCinematicTreatment
	end
	return makeCinematicTreatment(screenGui, camera)
end

local function rigGaugeShot(bitPos: Vector3, phase: number, maxProx: number, elapsed: number): (CFrame, number)
	-- Frame from behind & screen-left (+X) of the cliff rig so the hanging bit sits heroically left-of-center,
	-- keeping the right-side Power Gauge unobstructed.
	local swayX = math.sin(elapsed * 1.15) * 0.32
	local swayY = math.cos(elapsed * 0.90) * 0.18
	local pushZ = phase * 0.90 + maxProx * 0.85
	local eye = bitPos + Vector3.new(7.4 + swayX, 1.8 + swayY, -21.2 + pushZ)
	local target = bitPos + Vector3.new(-2.4, -0.35, 0)
	local roll = math.rad(-1.6 - phase * 1.1)
	local fov = 58 - phase * 3.8 - maxProx * 2.2
	return CFrame.lookAt(eye, target) * CFrame.Angles(0, 0, roll), fov
end

function CutawayDirector.runPowerGauge(
	screenGui: ScreenGui,
	bitId: string,
	currentStreak: number?,
	cliffRig: {
		beginGaugePreview: (string) -> {
			model: Model,
			baseScale: number,
			basePivot: CFrame,
			holderPos: Vector3,
			rig: Instance,
		}?,
		endGaugePreview: () -> (),
	}?
): number?
	local sweetY = 0.14 + math.random() * 0.72
	local streakCount = currentStreak or 0
	local bitDef = GameConfig.BitsById[bitId] or GameConfig.DRILL_BITS[1]

	local cam = Workspace.CurrentCamera
	local camEntryStartCF: CFrame? = nil
	local camEntryStartFov: number = 70
	if cam then
		if savedPreDrillCamType == nil then
			savedPreDrillCamType = cam.CameraType
			savedPreDrillCamCF = cam.CFrame
			savedPreDrillCamFov = cam.FieldOfView
		end
		camEntryStartCF = cam.CFrame
		camEntryStartFov = cam.FieldOfView
		cam.CameraType = Enum.CameraType.Scriptable
	end

	local preview = if cliffRig and cliffRig.beginGaugePreview then cliffRig.beginGaugePreview(bitId) else nil
	local setCinematic = if cam then acquireCinematicTreatment(screenGui, cam) else nil
	if setCinematic then
		setCinematic(0.25)
	end

	-- Fallback player-pan if rig preview isn't ready yet
	if not preview and cam then
		local player = Players.LocalPlayer
		local char = player and player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local pos = hrp.Position
			local panCF = CFrame.lookAt(
				pos + Vector3.new(-7.5, 5.2, -10.5),
				pos + Vector3.new(2.2, 0.8, 3.5)
			)
			TweenService:Create(cam, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = panCF }):Play()
		end
	end

	-- Temporary 3D VFX attached to the hanging drill bit during the Power Gauge pulse
	local gaugeVfxFolder: Folder? = nil
	local bitGlow: Highlight? = nil
	local pulseRing: Part? = nil
	local chargeSparks: ParticleEmitter? = nil
	if preview then
		local vfxFolder = Instance.new("Folder")
		vfxFolder.Name = "PowerGaugeVFX"
		vfxFolder.Parent = Workspace
		gaugeVfxFolder = vfxFolder

		local hl = Instance.new("Highlight")
		hl.Name = "DrillGaugeGlow"
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = GREEN_COLOR
		hl.OutlineColor = Color3.new(1, 1, 1)
		hl.FillTransparency = 0.88
		hl.OutlineTransparency = 0.30
		hl.Adornee = preview.model
		hl.Parent = preview.model
		bitGlow = hl

		local ring = Instance.new("Part")
		ring.Name = "GaugePulseRing"
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.26, 3.2, 3.2)
		ring.Color = GREEN_COLOR
		ring.Material = Enum.Material.Neon
		ring.Transparency = 0.68
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanTouch = false
		ring.CanQuery = false
		ring.CastShadow = false
		ring.CFrame = CFrame.new(preview.basePivot.Position) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = vfxFolder
		pulseRing = ring

		local sparkHost = (preview.model:FindFirstChild("TipAnchor") :: BasePart?) or preview.model.PrimaryPart
		if sparkHost then
			local pe = Instance.new("ParticleEmitter")
			pe.Name = "GaugeChargeSparks"
			pe.Rate = 8
			pe.Speed = NumberRange.new(5, 13)
			pe.Lifetime = NumberRange.new(0.25, 0.55)
			pe.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.55),
				NumberSequenceKeypoint.new(1, 0),
			})
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Color = ColorSequence.new(GREEN_COLOR, Color3.new(1, 1, 1))
			if DrillVFXConfig.TEXTURES.SparkStar ~= "" then
				pe.Texture = DrillVFXConfig.TEXTURES.SparkStar
			end
			pe.Parent = sparkHost
			chargeSparks = pe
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

	-- Reactive neon side edge glow + subtle anime speed lines (kept behind meter & bit card)
	local edgeGlows: { Frame } = {}
	for _, side in { 0, 1 } do
		local glow = Instance.new("Frame")
		glow.Name = if side == 0 then "EdgeGlowLeft" else "EdgeGlowRight"
		glow.AnchorPoint = Vector2.new(side, 0)
		glow.Position = UDim2.fromScale(side, 0)
		glow.Size = UDim2.fromScale(0.14, 1)
		glow.BackgroundColor3 = GREEN_COLOR
		glow.BackgroundTransparency = 0.88
		glow.BorderSizePixel = 0
		glow.ZIndex = 15
		glow.Parent = clickLayer

		local grad = Instance.new("UIGradient")
		grad.Rotation = side * 180
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(0.45, 0.65),
			NumberSequenceKeypoint.new(1, 1),
		})
		grad.Parent = glow
		table.insert(edgeGlows, glow)
	end

	local speedLines: { { frame: Frame, side: number, baseX: number, baseW: number, idx: number } } = {}
	if not GuiService.ReducedMotionEnabled then
		local lineOffsetsY = { 0.18, 0.34, 0.50, 0.66, 0.82 }
		for _, side in { 0, 1 } do
			for idx, yFrac in ipairs(lineOffsetsY) do
				local line = Instance.new("Frame")
				line.Name = string.format("SpeedLine_%d_%d", side, idx)
				local w = 52 + (idx % 3) * 26
				local baseX = if side == 0 then (18 + (idx % 2) * 14) else (-18 - (idx % 2) * 14)
				line.AnchorPoint = Vector2.new(side, 0.5)
				line.Position = UDim2.new(side, baseX, yFrac, 0)
				line.Size = UDim2.fromOffset(w, 2)
				line.Rotation = if side == 0 then -8 + (idx - 3) * 3 else 8 - (idx - 3) * 3
				line.BackgroundColor3 = Color3.new(1, 1, 1)
				line.BackgroundTransparency = 0.92
				line.BorderSizePixel = 0
				line.ZIndex = 15
				line.Parent = clickLayer
				table.insert(speedLines, { frame = line, side = side, baseX = baseX, baseW = w, idx = idx })
			end
		end
	end

	-- Bottom-left Equipped Bit Hero Card (sits cleanly above bottom letterbox bar)
	local bitCard = UiKit.makeFrame({
		name = "EquippedBitCard",
		size = UDim2.fromOffset(274, 78),
		position = UDim2.new(0, 22, 1, -24),
		anchorPoint = Vector2.new(0, 1),
		color = Color3.fromRGB(26, 28, 36),
		transparency = 0.08,
		radius = 6,
		strokeColor = UiKit.Colors.Stroke,
		strokeThickness = 3.0,
		gloss = false,
		parent = clickLayer,
	})
	bitCard.ClipsDescendants = true
	bitCard.ZIndex = 18

	local bitCardScale = Instance.new("UIScale")
	bitCardScale.Parent = bitCard
	UiKit.bindResponsive(bitCard, function(vp: Vector2)
		local s = UiKit.fitScale(290, 96, 0.52, 0.24, 0.58, 1.05, vp)
		bitCardScale.Scale = s
		local leftPad = if vp.X < 620 then 10 else 22
		local botPad = if vp.X < 620 then 14 else 24
		bitCard.Position = UDim2.new(0, leftPad, 1, -botPad)
	end)

	local accentBar = Instance.new("Frame")
	accentBar.Name = "AccentStripe"
	accentBar.Size = UDim2.new(0, 7, 1, 0)
	accentBar.BackgroundColor3 = bitDef.color
	accentBar.BorderSizePixel = 0
	accentBar.ZIndex = 19
	accentBar.Parent = bitCard

	local bitNameLbl = UiKit.makeLabel({
		name = "BitName",
		size = UDim2.new(1, -22, 0, 26),
		position = UDim2.fromOffset(15, 7),
		text = string.upper(bitDef.name),
		color = UiKit.Colors.TextOnColor,
		fontFace = UiKit.Fonts.Heavy,
		textSize = 17,
		alignX = Enum.TextXAlignment.Left,
		textStroke = true,
		textStrokeThickness = 2.2,
		truncate = true,
		parent = bitCard,
	})
	bitNameLbl.ZIndex = 19

	local bitStatsLbl = UiKit.makeLabel({
		name = "BitStats",
		size = UDim2.new(1, -22, 0, 18),
		position = UDim2.fromOffset(15, 32),
		text = string.format("%.1fx LUCK  •  %.2fx DEPTH", bitDef.luckMult, bitDef.depthMult),
		color = Color3.fromRGB(200, 212, 228),
		fontFace = UiKit.Fonts.ExtraBold,
		textSize = 11,
		alignX = Enum.TextXAlignment.Left,
		textStroke = true,
		textStrokeThickness = 1.6,
		truncate = true,
		parent = bitCard,
	})
	bitStatsLbl.ZIndex = 19

	local chargeStatusLbl = UiKit.makeLabel({
		name = "ChargeStatus",
		size = UDim2.new(1, -22, 0, 20),
		position = UDim2.fromOffset(15, 52),
		text = "CHARGE 50%",
		color = GREEN_COLOR,
		fontFace = UiKit.Fonts.Heavy,
		textSize = 12,
		alignX = Enum.TextXAlignment.Left,
		textStroke = true,
		textStrokeThickness = 1.8,
		parent = bitCard,
	})
	chargeStatusLbl.ZIndex = 19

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
	meterScale.Parent = meterGroup
	local targetMeterScale = 1
	UiKit.bindResponsive(meterGroup, function(vp: Vector2)
		local s = UiKit.fitScale(195, 435, 0.46, 0.84, 0.52, 1.12, vp)
		targetMeterScale = s
		meterScale.Scale = s
		local rightPad = if vp.X < 620 then 10 else 24
		meterGroup.Position = UDim2.new(1, -rightPad, 0.5, 0)
	end)
	meterScale.Scale = targetMeterScale * 0.88
	TweenService:Create(meterScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetMeterScale }):Play()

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
		fontFace = UiKit.Fonts.Heavy,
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
	local spinAngle = 0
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

		if preview and gaugeVfxFolder and gaugeVfxFolder.Parent then
			if chargeSparks and chargeSparks.Parent then
				chargeSparks:Emit(if isPerfect then 36 else 18)
			end
			local shock = Instance.new("Part")
			shock.Name = "GaugeTapShockwave"
			shock.Shape = Enum.PartType.Cylinder
			shock.Size = Vector3.new(0.28, 2.4, 2.4)
			shock.Color = hitColor
			shock.Material = Enum.Material.Neon
			shock.Transparency = 0.16
			shock.Anchored = true
			shock.CanCollide = false
			shock.CanTouch = false
			shock.CanQuery = false
			shock.CastShadow = false
			shock.CFrame = CFrame.new(preview.basePivot.Position) * CFrame.Angles(0, 0, math.rad(90))
			shock.Parent = gaugeVfxFolder
			local endDiam = if isPerfect then 15 else 9.5
			TweenService:Create(shock, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.18, endDiam, endDiam),
				Transparency = 1,
			}):Play()
		end
		if cam then
			local punchFov = cam.FieldOfView - (if isPerfect then 4.5 else 2.0)
			TweenService:Create(cam, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = punchFov }):Play()
		end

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
			fontFace = UiKit.Fonts.Heavy,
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
		local maxProx = math.clamp(1 - (dist / 0.14), 0, 1)
		local gaugeColor = sampleGaugeColor(dist)
		fillBar.BackgroundColor3 = gaugeColor
		if chargeHum.Parent then
			chargeHum.PlaybackSpeed = 0.85 + phase * 0.60
		end
		currentScore = if dist <= 0.055 then 1.0 else math.clamp(1 - ((dist - 0.055) / 0.52), 0, 1)

		if setCinematic then
			local cinAmt = math.min(0.72, 0.25 + (elapsed / 0.32) * 0.47)
			setCinematic(cinAmt)
		end

		if preview and preview.model.Parent then
			spinAngle += dt * (2.5 + phase * 18 + maxProx * 14)
			local pulseScale = preview.baseScale * (1 + phase * 0.085 + maxProx * 0.095)
			preview.model:ScaleTo(pulseScale)
			local bobY = math.sin(elapsed * 7.5) * 0.14 * (0.3 + phase)
			local curBaseCF = preview.basePivot * CFrame.new(0, bobY, 0)
			preview.model:PivotTo(curBaseCF * CFrame.Angles(0, spinAngle, 0))
			ModelFactory.updateDrillBitAnimation(preview.model, curBaseCF, spinAngle, elapsed)

			if bitGlow then
				local glowColor = if maxProx > 0.6 then gaugeColor:Lerp(Color3.fromRGB(165, 255, 130), (maxProx - 0.6) / 0.4) else gaugeColor
				bitGlow.FillColor = glowColor
				bitGlow.OutlineColor = if maxProx > 0.65 then Color3.fromRGB(255, 240, 120) else Color3.new(1, 1, 1)
				bitGlow.FillTransparency = 0.88 - phase * 0.16 - maxProx * 0.22
				bitGlow.OutlineTransparency = 0.25 - maxProx * 0.22
			end
			if pulseRing then
				local ringDiam = 3.0 + phase * 2.8 + maxProx * 1.4
				pulseRing.Size = Vector3.new(0.24, ringDiam, ringDiam)
				pulseRing.Color = gaugeColor
				pulseRing.Transparency = math.clamp(0.72 - phase * 0.28 - maxProx * 0.28, 0.14, 0.82)
				pulseRing.CFrame = CFrame.new(curBaseCF.Position) * CFrame.Angles(math.sin(elapsed * 2.8) * 0.10, 0, math.rad(90))
			end
			if chargeSparks then
				chargeSparks.Rate = 6 + phase * 24 + maxProx * 22
				chargeSparks.Color = ColorSequence.new(gaugeColor, Color3.new(1, 1, 1))
			end

			if cam then
				local targetCF, targetFov = rigGaugeShot(preview.basePivot.Position, phase, maxProx, elapsed)
				local entryAlpha = math.clamp(elapsed / 0.34, 0, 1)
				local ease = 1 - (1 - entryAlpha) * (1 - entryAlpha)
				if camEntryStartCF and entryAlpha < 1 then
					cam.CFrame = camEntryStartCF:Lerp(targetCF, ease)
					cam.FieldOfView = camEntryStartFov + (targetFov - camEntryStartFov) * ease
				else
					cam.CFrame = targetCF
					cam.FieldOfView = targetFov
				end
			end
		end

		-- Reactive neon edge glow + anime speed lines + Equipped Bit charge readout
		for _, glow in ipairs(edgeGlows) do
			glow.BackgroundColor3 = gaugeColor
			glow.BackgroundTransparency = math.clamp(0.90 - phase * 0.14 - maxProx * 0.24, 0.48, 0.92)
		end
		for _, sl in ipairs(speedLines) do
			local wave = 0.5 + 0.5 * math.sin(elapsed * 9.0 + sl.idx * 1.1)
			sl.frame.BackgroundColor3 = if maxProx > 0.65 then gaugeColor else Color3.new(1, 1, 1)
			sl.frame.BackgroundTransparency = math.clamp(0.94 - phase * 0.18 - maxProx * 0.20 - wave * 0.06, 0.48, 0.96)
			local push = (phase * 10 + maxProx * 10) * (if sl.side == 0 then 1 else -1)
			sl.frame.Position = UDim2.new(sl.side, sl.baseX + push, sl.frame.Position.Y.Scale, 0)
			sl.frame.Size = UDim2.fromOffset(sl.baseW + phase * 18 + maxProx * 22, if maxProx > 0.65 then 3 else 2)
		end

		local pct = math.floor(phase * 100 + 0.5)
		if maxProx > 0.65 then
			chargeStatusLbl.Text = string.format("MAX ZONE!  •  %d%%", pct)
			chargeStatusLbl.TextColor3 = Color3.fromRGB(115, 255, 130)
		else
			chargeStatusLbl.Text = string.format("CHARGE %d%%", pct)
			chargeStatusLbl.TextColor3 = gaugeColor
		end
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

	if resultScore ~= nil and cam then
		gaugeExitCamCF = cam.CFrame
		gaugeExitCamFov = cam.FieldOfView
	end

	if bitGlow then
		bitGlow:Destroy()
	end
	if chargeSparks then
		chargeSparks:Destroy()
	end
	if gaugeVfxFolder then
		gaugeVfxFolder:Destroy()
	end
	if cliffRig and cliffRig.endGaugePreview then
		cliffRig.endGaugePreview()
	end

	clickLayer:Destroy()
	if resultScore == nil then
		CutawayDirector.restoreCamera()
	end
	return resultScore
end

local function rigSpinupShot(anchor: Vector3, progress: number): (CFrame, number)
	-- Stay on the gap side. Let the pulley and bit share the frame for the whole wind-up.
	local drift = progress * progress * (3 - 2 * progress)
	local eye = anchor + Vector3.new(29 - 8 * drift, 5.7 - 3.1 * drift, 18 + 4.8 * drift)
	local target = anchor + Vector3.new(0, 3.1 - 1.1 * drift, -1.8)
	local roll = math.rad(3.4 - 2.2 * drift)
	return CFrame.lookAt(eye, target) * CFrame.Angles(0, 0, roll), 59 - 5 * drift
end

local function playTrueToSizeCinematic(
	screenGui: ScreenGui,
	cam: Camera,
	colX: number,
	finalCamY: number,
	frontZ: number,
	finalCamCF: CFrame,
	plungeFov: number,
	findInst: { [string]: any },
	findDef: GameConfig.FindDef?,
	mutDef: GameConfig.MutationDef,
	sizeDef: GameConfig.SizeDef,
	rarityDef: GameConfig.RarityDef,
	palette: { outer: Color3, mid: Color3, core: Color3, ray: Color3, sparkA: Color3, sparkB: Color3, flash: Color3 },
	isNewDiscovery: boolean,
	autoMode: boolean,
	reducedMotion: boolean,
	onRevealShown: (() -> ())?
): boolean
	if sizeDef.order < 3 then
		return false
	end

	local isColossal = sizeDef.order >= 5
	local isHuge = sizeDef.order == 4
	local accentCol = if isColossal
		then Color3.fromRGB(255, 76, 154)
		elseif isHuge then Color3.fromRGB(255, 206, 48)
		else Color3.fromRGB(98, 232, 138)

	-- Auto-drill or reduced motion: brief celebratory badge flash, skip full camera hijack
	if autoMode or reducedMotion then
		if not isHuge and not isColossal then
			return false
		end
		local quickOverlay = Instance.new("Frame")
		quickOverlay.Name = "TrueSizeQuickFlash"
		quickOverlay.Size = UDim2.fromScale(1, 1)
		quickOverlay.BackgroundTransparency = 1
		quickOverlay.ZIndex = 34
		quickOverlay.Parent = screenGui

		local banner = UiKit.makeLabel({
			name = "QuickTitle",
			size = UDim2.fromOffset(520, 64),
			position = UDim2.fromScale(0.5, 0.24),
			anchorPoint = Vector2.new(0.5, 0.5),
			text = if isColossal then "COLOSSAL EXCAVATION!" else "HUGE EXCAVATION!",
			color = accentCol,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 36,
			textStroke = true,
			textStrokeThickness = 4,
			parent = quickOverlay,
		})
		local sc = Instance.new("UIScale")
		sc.Scale = 0.6
		sc.Parent = banner
		TweenService:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.05 }):Play()
		task.wait(0.55)
		if quickOverlay.Parent then
			quickOverlay:Destroy()
		end
		return false
	end

	-- Big (order 3): snappy 0.68s anime speedlines + FOV punch + banner streak, then flow to standard reveal
	if not isHuge and not isColossal then
		local bigOverlay = Instance.new("Frame")
		bigOverlay.Name = "BigHypeOverlay"
		bigOverlay.Size = UDim2.fromScale(1, 1)
		bigOverlay.BackgroundTransparency = 1
		bigOverlay.ZIndex = 34
		bigOverlay.Parent = screenGui

		local speedHolder = Instance.new("Frame")
		speedHolder.Size = UDim2.fromScale(1, 1)
		speedHolder.BackgroundTransparency = 1
		speedHolder.Parent = bigOverlay
		for s = 1, 16 do
			local ang = (s - 1) * (360 / 16)
			local line = Instance.new("Frame")
			line.Size = UDim2.fromOffset(3, 520)
			line.Position = UDim2.fromScale(0.5, 0.5)
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.Rotation = ang
			line.BackgroundColor3 = accentCol
			line.BackgroundTransparency = 0.45
			line.BorderSizePixel = 0
			line.Parent = speedHolder
		end

		local streak = Instance.new("Frame")
		streak.Size = UDim2.new(1.2, 0, 0, 56)
		streak.Position = UDim2.fromScale(0.5, 0.5)
		streak.AnchorPoint = Vector2.new(0.5, 0.5)
		streak.Rotation = -4
		streak.BackgroundColor3 = Color3.fromRGB(16, 22, 32)
		streak.BackgroundTransparency = 0.18
		streak.BorderSizePixel = 0
		streak.ZIndex = 35
		streak.Parent = bigOverlay

		local streakStroke = Instance.new("UIStroke")
		streakStroke.Color = accentCol
		streakStroke.Thickness = 3
		streakStroke.Parent = streak

		UiKit.makeLabel({
			size = UDim2.fromScale(1, 1),
			text = "BIG FIND!",
			color = accentCol,
			fontFace = UiKit.Fonts.Heavy,
			textSize = 36,
			textStroke = true,
			textStrokeThickness = 3.5,
			parent = streak,
		}).ZIndex = 36

		TweenService:Create(cam, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FieldOfView = math.max(50, plungeFov - 10),
		}):Play()
		task.wait(0.42)
		TweenService:Create(cam, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FieldOfView = plungeFov,
		}):Play()
		task.wait(0.26)
		if bigOverlay.Parent then
			bigOverlay:Destroy()
		end
		return false
	end

	-- Huge (order 4) & Colossal (order 5): Full Skippable Pet-Sim-Titanic / Anime Dramatic POV Cinematic
	local overlay = Instance.new("TextButton")
	overlay.Name = "TitanicAnimeOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundTransparency = 1
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.BorderSizePixel = 0
	overlay.Active = true
	overlay.ZIndex = 34
	overlay.Parent = screenGui

	local tintBg = Instance.new("Frame")
	tintBg.Size = UDim2.fromScale(1, 1)
	tintBg.BackgroundColor3 = if isColossal then Color3.fromRGB(18, 6, 28) else Color3.fromRGB(8, 12, 22)
	tintBg.BackgroundTransparency = 0.62
	tintBg.BorderSizePixel = 0
	tintBg.ZIndex = 34
	tintBg.Parent = overlay

	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0.11, 0)
	topBar.Position = UDim2.fromScale(0, -0.12)
	topBar.BackgroundColor3 = Color3.new(0, 0, 0)
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 38
	topBar.Parent = overlay

	local botBar = Instance.new("Frame")
	botBar.Size = UDim2.new(1, 0, 0.11, 0)
	botBar.Position = UDim2.fromScale(0, 1.02)
	botBar.BackgroundColor3 = Color3.new(0, 0, 0)
	botBar.BorderSizePixel = 0
	botBar.ZIndex = 38
	botBar.Parent = overlay

	TweenService:Create(topBar, TweenInfo.new(0.25, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0, 0) }):Play()
	TweenService:Create(botBar, TweenInfo.new(0.25, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0, 0.89) }):Play()

	local speedRing = Instance.new("Frame")
	speedRing.Size = UDim2.fromScale(1.4, 1.4)
	speedRing.Position = UDim2.fromScale(0.5, 0.5)
	speedRing.AnchorPoint = Vector2.new(0.5, 0.5)
	speedRing.BackgroundTransparency = 1
	speedRing.ZIndex = 35
	speedRing.Parent = overlay
	for s = 1, 20 do
		local line = Instance.new("Frame")
		line.Size = UDim2.fromOffset(if s % 2 == 0 then 4 else 2, 700)
		line.Position = UDim2.fromScale(0.5, 0.5)
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Rotation = (s - 1) * (360 / 20)
		line.BackgroundColor3 = if s % 2 == 0 then accentCol else palette.core
		line.BackgroundTransparency = 0.58
		line.BorderSizePixel = 0
		line.ZIndex = 35
		line.Parent = speedRing
	end

	local skipHint = UiKit.makeLabel({
		name = "TitanicSkipHint",
		size = UDim2.fromOffset(260, 22),
		position = UDim2.new(0.5, 0, 0.945, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		text = "Tap or Space to skip",
		color = Color3.fromRGB(220, 228, 240),
		fontFace = UiKit.Fonts.ExtraBold,
		textSize = 13,
		textStroke = true,
		textStrokeThickness = 2,
		parent = overlay,
	})
	skipHint.ZIndex = 39

	local skipRequested = false
	local skipClickConn = overlay.Activated:Connect(function()
		skipRequested = true
	end)
	local skipKeyConn = UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if not gp and input.KeyCode == Enum.KeyCode.Space then
			skipRequested = true
		end
	end)

	local rumbleSfx = Instance.new("Sound")
	rumbleSfx.Name = "TitanicRumbleSfx"
	rumbleSfx.SoundId = AUDIO_DEEP_RUMBLE
	rumbleSfx.Looped = true
	rumbleSfx.Volume = 0.34
	rumbleSfx.PlaybackSpeed = 0.85
	rumbleSfx.Parent = SoundService
	rumbleSfx:Play()

	-- Phase 1 (0.0 - 0.72s): Anime Tension Cut-In Warning Ribbon
	local warnRibbon = Instance.new("Frame")
	warnRibbon.Size = UDim2.new(1.25, 0, 0, 62)
	warnRibbon.Position = UDim2.fromScale(0.5, 0.5)
	warnRibbon.AnchorPoint = Vector2.new(0.5, 0.5)
	warnRibbon.Rotation = -5
	warnRibbon.BackgroundColor3 = Color3.fromRGB(14, 14, 22)
	warnRibbon.BackgroundTransparency = 0.10
	warnRibbon.BorderSizePixel = 0
	warnRibbon.ZIndex = 37
	warnRibbon.Parent = overlay

	local warnStroke = Instance.new("UIStroke")
	warnStroke.Color = accentCol
	warnStroke.Thickness = 3.5
	warnStroke.Parent = warnRibbon

	UiKit.makeLabel({
		size = UDim2.fromScale(1, 1),
		text = if isColossal then "COLOSSAL TITAN DETECTED" else "MASSIVE SIGNAL DETECTED",
		color = accentCol,
		fontFace = UiKit.Fonts.Heavy,
		textSize = 34,
		textStroke = true,
		textStrokeThickness = 3.5,
		parent = warnRibbon,
	}).ZIndex = 38

	local p1Elapsed = 0
	while p1Elapsed < 0.72 and not skipRequested do
		local dt = RunService.RenderStepped:Wait()
		p1Elapsed += dt
		speedRing.Rotation = (speedRing.Rotation + dt * 160) % 360
		local amp = 4 + p1Elapsed * 10
		cam.CFrame = finalCamCF * CFrame.new((math.random() - 0.5) * amp * 0.15, (math.random() - 0.5) * amp * 0.15, 0)
	end
	if warnRibbon.Parent then
		warnRibbon:Destroy()
	end

	-- Phase 2 & 3 Setup: World-Space True-to-Size Relic Stage
	local titanicStage = Instance.new("Folder")
	titanicStage.Name = "TitanicRevealStage"
	titanicStage.Parent = Workspace

	local stagePos = Vector3.new(colX, finalCamY - 3.5, frontZ + 14)
	local relicModel = ModelFactory.buildFindModel(findInst.findId, findInst.mutationId, CFrame.new(stagePos), sizeDef.id, true)
	relicModel.Name = "TitanicHeroRelic"
	relicModel.Parent = titanicStage

	local savedVisuals: { { part: BasePart, color: Color3, mat: Enum.Material } } = {}
	for _, desc in ipairs(relicModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			table.insert(savedVisuals, { part = desc, color = desc.Color, mat = desc.Material })
			desc.Color = Color3.fromRGB(16, 18, 28)
			desc.Material = Enum.Material.SmoothPlastic
		end
	end

	local _, relicSize = relicModel:GetBoundingBox()
	local heroCenter = stagePos + Vector3.new(0, relicSize.Y * 0.45, 0)

	local beam = Instance.new("Part")
	beam.Name = "TitanLightBeam"
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(140, if isColossal then 13 else 9.5, if isColossal then 13 else 9.5)
	beam.CFrame = CFrame.new(stagePos + Vector3.new(0, 55, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beam.Color = accentCol
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.45
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CastShadow = false
	beam.Parent = titanicStage

	local shockRings: { Part } = {}
	for r = 1, 3 do
		local ring = Instance.new("Part")
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.45, 4, 4)
		ring.CFrame = CFrame.new(stagePos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Color = if r % 2 == 1 then accentCol else palette.core
		ring.Material = Enum.Material.Neon
		ring.Transparency = 0.25
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CastShadow = false
		ring.Parent = titanicStage
		table.insert(shockRings, ring)
	end

	-- Phase 2 (0.72 - 2.15s): Low-angle upward Anime POV zoom into silhouette
	local p2Dur = 1.42
	local p2Elapsed = 0
	while p2Elapsed < p2Dur and not skipRequested do
		local dt = RunService.RenderStepped:Wait()
		p2Elapsed += dt
		local u = math.clamp(p2Elapsed / p2Dur, 0, 1)
		local uEase = 1 - (1 - u) ^ 2
		speedRing.Rotation = (speedRing.Rotation + dt * (180 + u * 180)) % 360

		local dist = 24 - 7.5 * uEase
		local eye = heroCenter + Vector3.new(-8 + 3 * uEase, -3.5 - 1.0 * uEase, dist)
		local shake = (1 + u * 2.2) * 0.22
		local shakeOff = Vector3.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
		cam.CFrame = CFrame.lookAt(eye + shakeOff, heroCenter) * CFrame.Angles(0, 0, math.rad(6.5 * (1 - u * 0.35)))
		cam.FieldOfView = 72 - 20 * uEase

		if rumbleSfx.Parent then
			rumbleSfx.PlaybackSpeed = 0.90 + u * 0.85
		end
		for idx, sr in ipairs(shockRings) do
			local rProg = ((p2Elapsed * 1.4 + (idx - 1) * 0.33) % 1)
			local diam = 4 + rProg * (if isColossal then 28 else 22)
			sr.Size = Vector3.new(0.45, diam, diam)
			sr.Transparency = 0.20 + rProg * 0.80
		end
	end

	if rumbleSfx.Parent then
		rumbleSfx:Stop()
		rumbleSfx:Destroy()
	end

	-- Phase 3: Anime Impact Frames + Color Burst + Slow-Mo Hero Orbit
	if not skipRequested then
		local impactFrame = Instance.new("Frame")
		impactFrame.Size = UDim2.fromScale(1, 1)
		impactFrame.BorderSizePixel = 0
		impactFrame.ZIndex = 40
		impactFrame.Parent = overlay

		local frameCols = if isColossal
			then { Color3.new(1, 1, 1), Color3.new(0, 0, 0), accentCol }
			else { Color3.new(1, 1, 1), Color3.new(0, 0, 0) }
		for _, fc in ipairs(frameCols) do
			if skipRequested then break end
			impactFrame.BackgroundColor3 = fc
			impactFrame.BackgroundTransparency = 0.05
			task.wait(0.055)
		end
		if impactFrame.Parent then
			impactFrame:Destroy()
		end
	end

	-- Restore full true relic colors & fire celebratory audio
	for _, entry in ipairs(savedVisuals) do
		if entry.part.Parent then
			entry.part.Color = entry.color
			entry.part.Material = entry.mat
		end
	end
	if beam.Parent then
		beam.Transparency = 0.68
	end
	if onRevealShown then
		onRevealShown()
	end
	playExcavatedSfx(rarityDef.id, findInst.mutationId, isNewDiscovery, false)

	-- Hero Typography Banner Slam
	local titleHolder = Instance.new("Frame")
	titleHolder.Size = UDim2.new(0.9, 0, 0, 96)
	titleHolder.Position = UDim2.fromScale(0.5, 0.77)
	titleHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	titleHolder.BackgroundTransparency = 1
	titleHolder.ZIndex = 39
	titleHolder.Parent = overlay

	local titleScale = Instance.new("UIScale")
	titleScale.Scale = 1.65
	titleScale.Parent = titleHolder
	TweenService:Create(titleScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	UiKit.makeLabel({
		size = UDim2.new(1, 0, 0, 56),
		position = UDim2.fromScale(0.5, 0.25),
		anchorPoint = Vector2.new(0.5, 0.5),
		text = if isColossal then "COLOSSAL!" else "HUGE!",
		color = accentCol,
		fontFace = UiKit.Fonts.Heavy,
		textSize = if isColossal then 52 else 46,
		textStroke = true,
		textStrokeThickness = 4.5,
		parent = titleHolder,
	}).ZIndex = 39

	local mutPrefix = if findInst.mutationId ~= "Normal" then ("[" .. mutDef.name .. "] ") else ""
	local wtStr = if findInst.weightKg then (" • " .. DrillMath.formatWeight(findInst.weightKg)) else ""
	UiKit.makeLabel({
		size = UDim2.new(1, 0, 0, 32),
		position = UDim2.fromScale(0.5, 0.78),
		anchorPoint = Vector2.new(0.5, 0.5),
		text = mutPrefix .. (if findDef then findDef.name else findInst.findId) .. wtStr,
		color = if findInst.mutationId ~= "Normal" then mutDef.color else Color3.new(1, 1, 1),
		fontFace = UiKit.Fonts.Heavy,
		textSize = 24,
		textStroke = true,
		textStrokeThickness = 3,
		parent = titleHolder,
	}).ZIndex = 39

	local orbitDur = if isColossal then 2.1 else 1.25
	local orbitElapsed = 0
	while orbitElapsed < orbitDur and not skipRequested do
		local dt = RunService.RenderStepped:Wait()
		orbitElapsed += dt
		local u = math.clamp(orbitElapsed / orbitDur, 0, 1)
		speedRing.Rotation = (speedRing.Rotation + dt * 55) % 360
		local orbitAngle = -0.35 + u * (if isColossal then 1.35 else 0.90)
		local rDist = if isColossal then 21 else 17.5
		local eye = heroCenter + Vector3.new(math.sin(orbitAngle) * rDist, -1.5 + u * 2.5, math.cos(orbitAngle) * rDist)
		cam.CFrame = CFrame.lookAt(eye, heroCenter)
		cam.FieldOfView = 54 + 14 * math.min(1, u * 2.5)
		if (ModelFactory :: any).animateTierAccents then
			(ModelFactory :: any).animateTierAccents(relicModel, orbitElapsed)
		end
	end

	-- Cleanup & restore camera cleanly before stats card
	skipClickConn:Disconnect()
	skipKeyConn:Disconnect()
	if titanicStage.Parent then
		titanicStage:Destroy()
	end
	if overlay.Parent then
		overlay:Destroy()
	end
	cam.CFrame = finalCamCF
	cam.FieldOfView = plungeFov
	return true
end

local function getPlungeRoute(column: Instance, topPart: BasePart, model: Model, fullScale: number, launch: Vector3?)
	local pivot = model:GetPivot()
	local bounds, size = model:GetBoundingBox()
	local center = pivot:PointToObjectSpace(bounds.Position)
	local corner = Vector2.new(math.abs(center.X) + size.X * 0.5, math.abs(center.Z) + size.Z * 0.5)
	local radius = corner.Magnitude * fullScale / model:GetScale()

	local wallZ = topPart.Position.Z + topPart.Size.Z * 0.5
	for _, part in column:GetChildren() do
		if part:IsA("BasePart") and (part.Name:match("^Stratum_") or part.Name:match("^StratumSeam_")) then
			wallZ = math.max(wallZ, part.Position.Z + part.Size.Z * 0.5)
		end
	end

	local margin = math.max(0, topPart.Size.X * 0.5 - radius - 0.75)
	local x = if launch then math.clamp(launch.X, topPart.Position.X - margin, topPart.Position.X + margin) else topPart.Position.X
	-- Keep the spinning bit partly in the cutaway face so the release stays close to the rig.
	local frontZ = wallZ + 0.45
	if launch then
		frontZ = math.max(launch.Z, frontZ)
	end
	local edgeY = math.max(DECK_Y, topPart.Position.Y + topPart.Size.Y * 0.5)
	local clearY = edgeY + math.max(0, size.Y * 0.5 - center.Y) + 0.5
	return {
		launch = launch or Vector3.new(x, math.max(DECK_Y + 5.5, clearY), frontZ),
		entry = Vector3.new(x, DECK_Y + 2, frontZ),
		clearY = clearY,
	}
end

local function makeBloodMoonDrillLight(host: BasePart): PointLight
	local light = Instance.new("PointLight")
	light.Name = "BloodMoonDrillLight"
	light.Color = Color3.fromRGB(255, 247, 235)
	light.Brightness = 0.6
	light.Range = 8
	light.Shadows = false
	light.Enabled = false
	light.Parent = host
	return light
end

function CutawayDirector.playPlunge(
	screenGui: ScreenGui,
	plotIndex: number,
	plungeData: { [string]: any },
	onAction: (action: string, findUid: string) -> (),
	autoMode: boolean?,
	takeStagedBit: ((string) -> {
		model: Model,
		moveHolder: (Vector3) -> (),
		release: () -> (),
	}?)?,
	isBloodMoonActive: () -> boolean,
	onRevealShown: (() -> ())?
)
	local world = Workspace:FindFirstChild("DropADrillWorld")
	local sharedSite = world and world:FindFirstChild("SharedDrillSite")
	local column = sharedSite and sharedSite:FindFirstChild("EarthColumn")
	if not column then
		onAction("Dismiss", "")
		return
	end

	local topPart = column:FindFirstChild("Stratum_Topsoil") :: BasePart?
	if not topPart then
		onAction("Dismiss", "")
		return
	end
	local stagedBit = if takeStagedBit then takeStagedBit(plungeData.bitId) else nil
	local stagedPosition = if stagedBit then stagedBit.model:GetPivot().Position else nil
	local wallFaceZ = topPart.Position.Z + topPart.Size.Z * 0.5

	local cam = Workspace.CurrentCamera
	if savedPreDrillCamType == nil then
		savedPreDrillCamType = cam.CameraType
		savedPreDrillCamCF = cam.CFrame
		savedPreDrillCamFov = cam.FieldOfView
	end
	cam:SetAttribute("InDrillCutaway", true)
	cam.CameraType = Enum.CameraType.Scriptable
	local baseFov = savedPreDrillCamFov or cam.FieldOfView
	local plungeFov = math.clamp(baseFov + 7, 70, 84)
	cam.FieldOfView = plungeFov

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
	local vfxProfile = DrillVFXConfig.getProfile(plungeData.bitId)

	local bitScale = ModelFactory.getDrillBitScale(plungeData.bitId)
	local boreScale = bitScale * 0.84
	local fullDrillScale = 1.35 * bitScale
	local drillModel: Model
	if stagedBit then
		drillModel = stagedBit.model
	else
		drillModel = ModelFactory.buildDrillBitModel(plungeData.bitId, CFrame.identity, {
			vfxContext = "Plunge",
		})
		drillModel:ScaleTo(fullDrillScale)
	end
	local stagedScale = drillModel:GetScale()
	local route = getPlungeRoute(column, topPart, drillModel, fullDrillScale, stagedPosition)
	local colX, frontZ = route.entry.X, route.entry.Z
	local hoverBaseY = route.launch.Y
	if not stagedBit then
		drillModel:PivotTo(CFrame.new(route.launch))
		drillModel.Parent = Workspace
	end

	local boreCtrl = createBoreEffectController(colX, wallFaceZ, DECK_Y, boreScale, vfxProfile)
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
	local dropBeam = DrillVFXController.createPlungeDropBeam(drillModel, plungeData.bitId, DECK_Y, colX, frontZ, boreCtrl.getFolder())
	local audioCtrl = createDrillAudioController(autoMode == true)

	local sparkHost = (drillModel:FindFirstChild("TipAnchor") :: BasePart?) or (drillModel.PrimaryPart :: BasePart)
	local bloodMoonLight = makeBloodMoonDrillLight(sparkHost)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 12 * vfxProfile.boring.sparkRateMult
	sparks.Speed = NumberRange.new(12, 26)
	sparks.Lifetime = NumberRange.new(0.30, 0.70)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.05),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.SpreadAngle = Vector2.new(75, 75)
	sparks.Color = vfxProfile.boring.sparkColor
	if DrillVFXConfig.TEXTURES.SparkStar ~= "" then
		sparks.Texture = DrillVFXConfig.TEXTURES.SparkStar
	end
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
	local LAYER_DEPTH_SCALES = { 0.52, 0.65, 0.79, 0.94, 1.10, 1.26, 1.43, 1.62 }
	local LAYER_LUCK_SCALES = { 0.56, 0.68, 0.82, 0.96, 1.12, 1.28, 1.44, 1.62 }
	local LAYER_DEPTH_HEIGHTS = { 48, 58, 70, 84, 98, 114, 130, 148 }
	local LAYER_MILESTONE_STEPS = { 50, 100, 200, 500, 1000, 2000, 4000, 8000 }
	local function getDepthScaleForLayer(order: number): number
		local idx = math.max(1, math.floor(order))
		return LAYER_DEPTH_SCALES[idx] or math.min(2.05, 1.62 + (idx - 8) * 0.16)
	end
	local function getLuckScaleForLayer(order: number): number
		local idx = math.max(1, math.floor(order))
		return LAYER_LUCK_SCALES[idx] or math.min(1.95, 1.62 + (idx - 8) * 0.14)
	end
	local function getDepthHeightForLayer(order: number): number
		local idx = math.max(1, math.floor(order))
		return LAYER_DEPTH_HEIGHTS[idx] or math.min(168, 132 + (idx - 8) * 14)
	end
	local function getDepthStepForLayer(order: number): number
		local idx = math.max(1, math.floor(order))
		return LAYER_MILESTONE_STEPS[idx] or 10000
	end

	local currentBannerTopY = 16
	local currentBannerScale = 1
	local currentDepthSlotH = getDepthHeightForLayer(1)
	local BASE_BANNER_REST_H = 112
	local function getBelowBannerY(extraOffset: number): number
		local totalH = currentDepthSlotH + BASE_BANNER_REST_H
		return math.floor(currentBannerTopY + totalH * currentBannerScale + extraOffset + 0.5)
	end

	local banner = Instance.new("Frame")
	banner.Name = "PlungeBanner"
	banner.Size = UDim2.fromOffset(520, 0)
	banner.AutomaticSize = Enum.AutomaticSize.Y
	banner.Position = UDim2.new(0.5, 0, 0, 16)
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.BackgroundTransparency = 1
	banner.BorderSizePixel = 0
	banner.ClipsDescendants = false
	banner.Parent = screenGui

	local bannerLayout = Instance.new("UIListLayout")
	bannerLayout.FillDirection = Enum.FillDirection.Vertical
	bannerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bannerLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bannerLayout.Padding = UDim.new(0, 3)
	bannerLayout.Parent = banner

	local bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner
	UiKit.bindResponsive(banner, function(vp: Vector2)
		local topY = if vp.X < 720 then (UiKit.getSafeTopInset() + 6) else 16
		currentBannerTopY = topY
		banner.Position = UDim2.new(0.5, 0, 0, topY)
		currentBannerScale = UiKit.fitScale(560, 236, 0.92, 0.38, 0.54, 1.08, vp)
		bannerScale.Scale = currentBannerScale
	end)

	local depthSlot = Instance.new("Frame")
	depthSlot.Name = "DepthSlot"
	depthSlot.Size = UDim2.new(1, 0, 0, currentDepthSlotH)
	depthSlot.BackgroundTransparency = 1
	depthSlot.BorderSizePixel = 0
	depthSlot.ClipsDescendants = false
	depthSlot.LayoutOrder = 1
	depthSlot.ZIndex = 24
	depthSlot.Parent = banner

	local depthAnchor = Instance.new("Frame")
	depthAnchor.Name = "DepthAnchor"
	depthAnchor.Size = UDim2.fromOffset(960, 92)
	depthAnchor.Position = UDim2.fromScale(0.5, 0.5)
	depthAnchor.AnchorPoint = Vector2.new(0.5, 0.5)
	depthAnchor.BackgroundTransparency = 1
	depthAnchor.BorderSizePixel = 0
	depthAnchor.ClipsDescendants = false
	depthAnchor.ZIndex = 24
	depthAnchor.Parent = depthSlot

	local depthScale = Instance.new("UIScale")
	depthScale.Scale = getDepthScaleForLayer(1)
	depthScale.Parent = depthAnchor

	local depthShadowLbl = Instance.new("TextLabel")
	depthShadowLbl.Name = "DepthShadow"
	depthShadowLbl.Size = UDim2.fromScale(1, 1)
	depthShadowLbl.Position = UDim2.fromOffset(0, 6)
	depthShadowLbl.BackgroundTransparency = 1
	depthShadowLbl.Text = "0m"
	depthShadowLbl.TextColor3 = Color3.fromRGB(0, 0, 0)
	depthShadowLbl.TextTransparency = 0.45
	depthShadowLbl.FontFace = UiKit.Fonts.Heavy
	depthShadowLbl.TextSize = 72
	depthShadowLbl.TextWrapped = false
	depthShadowLbl.TextXAlignment = Enum.TextXAlignment.Center
	depthShadowLbl.TextYAlignment = Enum.TextYAlignment.Center
	depthShadowLbl.ZIndex = 24
	depthShadowLbl.Parent = depthAnchor

	local depthLbl = UiKit.makeLabel({
		name = "DepthLabel",
		size = UDim2.fromScale(1, 1),
		position = UDim2.fromOffset(0, 0),
		text = "0m",
		color = Color3.new(1, 1, 1),
		fontFace = UiKit.Fonts.Heavy,
		textSize = 72,
		textStroke = true,
		textStrokeThickness = 5.4,
		textStrokeColor = UiKit.Fonts.StrokeColor,
		parent = depthAnchor,
	})
	depthLbl.TextWrapped = false
	depthLbl.ZIndex = 25

	local depthTargetScale = getDepthScaleForLayer(1)
	local depthVisualScale = depthTargetScale
	local depthBreachKick = 0
	local depthBreachWave = 0
	local depthTickKick = 0
	local depthTiltDeg = 0
	local lastDepthMilestone = 0
	local depthReducedMotion = GuiService.ReducedMotionEnabled

	local function setDepthText(text: string)
		depthLbl.Text = text
		depthShadowLbl.Text = text
	end

	local function spawnDepthShockwave(text: string, baseScale: number)
		if depthReducedMotion or not depthSlot.Parent then
			return
		end
		local echo = Instance.new("TextLabel")
		echo.Name = "DepthShockwave"
		echo.Size = UDim2.fromOffset(960, 92)
		echo.Position = UDim2.fromScale(0.5, 0.5)
		echo.AnchorPoint = Vector2.new(0.5, 0.5)
		echo.BackgroundTransparency = 1
		echo.Text = text
		echo.TextColor3 = Color3.new(1, 1, 1)
		echo.FontFace = UiKit.Fonts.Heavy
		echo.TextSize = 72
		echo.TextWrapped = false
		echo.TextTransparency = 0.22
		echo.TextXAlignment = Enum.TextXAlignment.Center
		echo.TextYAlignment = Enum.TextYAlignment.Center
		echo.ZIndex = 23
		echo.Parent = depthSlot

		local echoStroke = Instance.new("UIStroke")
		echoStroke.Thickness = 4.2
		echoStroke.Color = Color3.new(1, 1, 1)
		echoStroke.Transparency = 0.35
		echoStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		echoStroke.LineJoinMode = Enum.LineJoinMode.Round
		echoStroke.Parent = echo

		local echoScale = Instance.new("UIScale")
		echoScale.Scale = baseScale * 1.04
		echoScale.Parent = echo

		local info = TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(echoScale, info, { Scale = baseScale * 1.72 }):Play()
		TweenService:Create(echoStroke, info, { Transparency = 1 }):Play()
		local tw = TweenService:Create(echo, info, { TextTransparency = 1 })
		tw:Play()
		tw.Completed:Connect(function()
			if echo.Parent then
				echo:Destroy()
			end
		end)
	end

	local stratumLbl = UiKit.makeLabel({
		size = UDim2.new(1, -16, 0, 22),
		text = "Dirt & Topsoil",
		color = Color3.new(1, 1, 1),
		fontFace = UiKit.Fonts.Heavy,
		textSize = 15,
		textStroke = true,
		textStrokeThickness = 2.2,
		parent = banner,
	})
	stratumLbl.LayoutOrder = 2
	stratumLbl.ZIndex = 22
	local descLbl = UiKit.makeLabel({
		size = UDim2.new(1, -24, 0, 22),
		text = GameConfig.STRATA[1].description,
		color = Color3.fromRGB(245, 248, 255),
		fontFace = UiKit.Fonts.ExtraBold,
		textSize = 13,
		textStroke = true,
		textStrokeThickness = 2.0,
		truncate = true,
		parent = banner,
	})
	descLbl.LayoutOrder = 3
	descLbl.ZIndex = 22

	local momentumRow = Instance.new("Frame")
	momentumRow.Name = "MomentumRow"
	momentumRow.Size = UDim2.new(1, -24, 0, 26)
	momentumRow.BackgroundTransparency = 1
	momentumRow.BorderSizePixel = 0
	momentumRow.LayoutOrder = 4
	momentumRow.ZIndex = 22
	momentumRow.Parent = banner

	local momentumTrack = UiKit.makeFrame({
		name = "MomentumBar",
		size = UDim2.fromOffset(250, 14),
		position = UDim2.new(0.5, -52, 0.5, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Color3.fromRGB(28, 30, 38),
		radius = 7,
		strokeThickness = 2.4,
		parent = momentumRow,
	})
	momentumTrack.ClipsDescendants = true

	local momentumTrackScale = Instance.new("UIScale")
	momentumTrackScale.Parent = momentumTrack

	local momentumFill = Instance.new("Frame")
	momentumFill.Name = "Fill"
	momentumFill.Size = UDim2.fromScale(1, 1)
	momentumFill.BackgroundColor3 = GREEN_COLOR
	momentumFill.BorderSizePixel = 0
	momentumFill.Parent = momentumTrack

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 7)
	fillCorner.Parent = momentumFill

	local speedLbl = UiKit.makeLabel({
		name = "SpeedLabel",
		size = UDim2.fromOffset(128, 24),
		position = UDim2.new(0.5, 84, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		text = "--- m/s",
		color = GREEN_COLOR,
		fontFace = UiKit.Fonts.Heavy,
		textSize = 15,
		textStroke = true,
		textStrokeThickness = 2.2,
		alignX = Enum.TextXAlignment.Left,
		parent = momentumRow,
	})

	-- Live deposit bonus tally row directly below MomentumRow
	local bonusTallyRow = Instance.new("Frame")
	bonusTallyRow.Name = "BonusTallyRow"
	bonusTallyRow.Size = UDim2.new(1, 140, 0, 26)
	bonusTallyRow.BackgroundTransparency = 1
	bonusTallyRow.BorderSizePixel = 0
	bonusTallyRow.LayoutOrder = 5
	bonusTallyRow.ZIndex = 22
	bonusTallyRow.Parent = banner

	local tallyLayout = Instance.new("UIListLayout")
	tallyLayout.FillDirection = Enum.FillDirection.Horizontal
	tallyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tallyLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tallyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tallyLayout.Padding = UDim.new(0, 8)
	tallyLayout.Parent = bonusTallyRow

	-- Single non-overlapping Stratum Breach indicator directly below BonusTallyRow (replaces text on each breach)
	local breachRow = Instance.new("Frame")
	breachRow.Name = "BreachIndicatorRow"
	breachRow.Size = UDim2.new(1, 120, 0, 34)
	breachRow.BackgroundTransparency = 1
	breachRow.BorderSizePixel = 0
	breachRow.LayoutOrder = 6
	breachRow.ZIndex = 24
	breachRow.Visible = false
	breachRow.Parent = banner

	local breachLbl = UiKit.makeLabel({
		name = "BreachIndicatorLabel",
		size = UDim2.fromScale(1, 1),
		text = "",
		color = Color3.new(1, 1, 1),
		fontFace = UiKit.Fonts.Heavy,
		textSize = 21,
		textStroke = true,
		textStrokeThickness = 3.2,
		textStrokeColor = UiKit.Fonts.StrokeColor,
		parent = breachRow,
	})
	breachLbl.ZIndex = 25
	local breachAnimScale = Instance.new("UIScale")
	breachAnimScale.Scale = 1
	breachAnimScale.Parent = breachLbl
	local breachToken = 0

	-- Single non-overlapping Event Alert row below BreachIndicatorRow (for Supercharged Crit & Vein Fever — never overlaps breach text!)
	local eventAlertRow = Instance.new("Frame")
	eventAlertRow.Name = "EventAlertRow"
	eventAlertRow.Size = UDim2.new(1, 140, 0, 28)
	eventAlertRow.BackgroundTransparency = 1
	eventAlertRow.BorderSizePixel = 0
	eventAlertRow.LayoutOrder = 7
	eventAlertRow.ZIndex = 24
	eventAlertRow.Visible = false
	eventAlertRow.Parent = banner

	local eventAlertLbl = UiKit.makeLabel({
		name = "EventAlertLabel",
		size = UDim2.fromScale(1, 1),
		text = "",
		color = Color3.fromRGB(255, 214, 72),
		fontFace = UiKit.Fonts.Heavy,
		textSize = 17,
		textStroke = true,
		textStrokeThickness = 2.8,
		textStrokeColor = UiKit.Fonts.StrokeColor,
		parent = eventAlertRow,
	})
	eventAlertLbl.ZIndex = 25
	local eventAlertScale = Instance.new("UIScale")
	eventAlertScale.Scale = 1
	eventAlertScale.Parent = eventAlertLbl
	local eventAlertToken = 0

	local function showEventAlert(text: string, color: Color3, holdSec: number)
		if not eventAlertRow.Parent then
			return
		end
		eventAlertToken += 1
		local myToken = eventAlertToken
		eventAlertLbl.Text = text
		eventAlertLbl.TextColor3 = color
		eventAlertLbl.TextTransparency = 0
		local st = eventAlertLbl:FindFirstChildOfClass("UIStroke")
		if st then
			st.Transparency = 0
		end
		eventAlertRow.Visible = true
		if not depthReducedMotion then
			eventAlertScale.Scale = 1.24
			TweenService:Create(eventAlertScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		else
			eventAlertScale.Scale = 1.0
		end
		task.delay(holdSec, function()
			if eventAlertToken ~= myToken or not eventAlertRow.Parent then
				return
			end
			local fadeInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			local ft = TweenService:Create(eventAlertLbl, fadeInfo, { TextTransparency = 1 })
			local st2 = eventAlertLbl:FindFirstChildOfClass("UIStroke")
			if st2 then
				TweenService:Create(st2, fadeInfo, { Transparency = 1 }):Play()
			end
			ft:Play()
			ft.Completed:Connect(function()
				if eventAlertToken == myToken and eventAlertRow.Parent then
					eventAlertRow.Visible = false
				end
			end)
		end)
	end

	-- Dedicated Left-Side 45-Degree Luck Indicator (grows progressively bigger on every breached layer like the depth meter!)
	local leftLuckHolder = Instance.new("Frame")
	leftLuckHolder.Name = "LeftLuckIndicator"
	leftLuckHolder.Size = UDim2.fromOffset(220, 110)
	leftLuckHolder.Position = UDim2.new(0.165, 0, 0.42, 0)
	leftLuckHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	leftLuckHolder.BackgroundTransparency = 1
	leftLuckHolder.BorderSizePixel = 0
	leftLuckHolder.ClipsDescendants = false
	leftLuckHolder.ZIndex = 27
	leftLuckHolder.Parent = screenGui

	local leftLuckRespScale = Instance.new("UIScale")
	leftLuckRespScale.Scale = 1
	leftLuckRespScale.Parent = leftLuckHolder
	UiKit.bindResponsive(leftLuckHolder, function(vp: Vector2)
		local isNarrow = vp.X < 720
		leftLuckHolder.Position = UDim2.new(if isNarrow then 0.20 else 0.165, 0, if isNarrow then 0.36 else 0.42, 0)
		leftLuckRespScale.Scale = UiKit.fitScale(280, 160, if isNarrow then 0.34 else 0.25, 0.24, 0.50, 1.02, vp)
	end)

	local leftLuckRot = Instance.new("Frame")
	leftLuckRot.Name = "LuckTiltFrame"
	leftLuckRot.Size = UDim2.fromScale(1, 1)
	leftLuckRot.Position = UDim2.fromScale(0.5, 0.5)
	leftLuckRot.AnchorPoint = Vector2.new(0.5, 0.5)
	leftLuckRot.Rotation = -15
	leftLuckRot.BackgroundTransparency = 1
	leftLuckRot.BorderSizePixel = 0
	leftLuckRot.ClipsDescendants = false
	leftLuckRot.ZIndex = 27
	leftLuckRot.Parent = leftLuckHolder

	local leftLuckLayerScale = Instance.new("UIScale")
	leftLuckLayerScale.Scale = getLuckScaleForLayer(1)
	leftLuckLayerScale.Parent = leftLuckRot

	local leftLuckShadow = Instance.new("TextLabel")
	leftLuckShadow.Name = "LuckValueShadow"
	leftLuckShadow.Size = UDim2.new(1, 0, 0, 68)
	leftLuckShadow.Position = UDim2.fromOffset(0, 10)
	leftLuckShadow.BackgroundTransparency = 1
	leftLuckShadow.Text = "x1.0"
	leftLuckShadow.TextColor3 = Color3.fromRGB(0, 0, 0)
	leftLuckShadow.TextTransparency = 0.45
	leftLuckShadow.FontFace = UiKit.Fonts.Heavy
	leftLuckShadow.TextSize = 62
	leftLuckShadow.TextWrapped = false
	leftLuckShadow.TextXAlignment = Enum.TextXAlignment.Center
	leftLuckShadow.TextYAlignment = Enum.TextYAlignment.Center
	leftLuckShadow.ZIndex = 27
	leftLuckShadow.Parent = leftLuckRot

	local leftLuckValLbl = UiKit.makeLabel({
		name = "LuckValueLabel",
		size = UDim2.new(1, 0, 0, 68),
		position = UDim2.fromOffset(0, 4),
		text = "x1.0",
		color = Color3.fromRGB(82, 248, 96),
		fontFace = UiKit.Fonts.Heavy,
		textSize = 62,
		textStroke = true,
		textStrokeThickness = 5.2,
		textStrokeColor = UiKit.Fonts.StrokeColor,
		parent = leftLuckRot,
	})
	leftLuckValLbl.TextWrapped = false
	leftLuckValLbl.ZIndex = 28

	local leftLuckSubLbl = UiKit.makeLabel({
		name = "LuckTagLabel",
		size = UDim2.new(1, 0, 0, 28),
		position = UDim2.fromOffset(0, 70),
		text = "LUCK",
		color = Color3.new(1, 1, 1),
		fontFace = UiKit.Fonts.Heavy,
		textSize = 24,
		textStroke = true,
		textStrokeThickness = 3.6,
		textStrokeColor = UiKit.Fonts.StrokeColor,
		parent = leftLuckRot,
	})
	leftLuckSubLbl.TextWrapped = false
	leftLuckSubLbl.ZIndex = 28

	local leftLuckTween: Tween? = nil
	local function updateLeftLuckForStratum(stratum: GameConfig.StratumDef, punch: boolean)
		local multText = string.format("x%.1f", stratum.luckMult)
		leftLuckValLbl.Text = multText
		leftLuckShadow.Text = multText

		local luckColor = if stratum.order >= 7
			then Color3.fromRGB(72, 255, 88)
			elseif stratum.order >= 5 then Color3.fromRGB(76, 248, 92)
			elseif stratum.order >= 3 then Color3.fromRGB(88, 250, 104)
			else Color3.fromRGB(108, 255, 122)
		leftLuckValLbl.TextColor3 = luckColor

		local targetLuckScale = getLuckScaleForLayer(stratum.order)
		if leftLuckTween then
			leftLuckTween:Cancel()
			leftLuckTween = nil
		end
		if punch and not depthReducedMotion then
			leftLuckLayerScale.Scale = targetLuckScale * 1.32
			leftLuckTween = TweenService:Create(
				leftLuckLayerScale,
				TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = targetLuckScale }
			)
			leftLuckTween:Play()
		else
			leftLuckLayerScale.Scale = targetLuckScale
		end
	end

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
		fontFace = UiKit.Fonts.Heavy,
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
		fontFace = UiKit.Fonts.Heavy,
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
		fontFace = UiKit.Fonts.Heavy,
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
			spotTagLbl.Text = "JACKPOT VEIN • " .. upperName
			spotTagLbl.TextColor3 = Color3.fromRGB(255, 224, 72)
		elseif isFeverTrigger then
			spotTagLbl.Text = "VEIN FEVER • " .. upperName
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
	local pendingDepositDrag = 0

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
			local comboText = if isFever then string.format("x%d FEVER!", hitCombo) else string.format("x%d COMBO", hitCombo)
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
			showEventAlert("VEIN FEVER! +25% VEIN BONUSES!", Color3.fromRGB(255, 212, 62), 1.35)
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
		pendingDepositDrag = math.max(pendingDepositDrag, if hit.isJackpot then 0.24 else 0.08)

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
	local CAM_DIST = 58
	local PLUNGE_CAM_Y_OFFSET = -6
	local PLUNGE_TOP_CAM_Y = DECK_Y - 28
	local PLUNGE_BOTTOM_CAM_Y = 48
	StratumSignController.setPlungeFocus(colX, DECK_Y)
	local windupTargetCamCF = CFrame.lookAt(
		route.launch + Vector3.new(22, 10, 23),
		route.launch + Vector3.new(0, 1, 0)
	)
	local startCamY = math.clamp(startY + PLUNGE_CAM_Y_OFFSET, PLUNGE_BOTTOM_CAM_Y, PLUNGE_TOP_CAM_Y)
	local startCamCF = CFrame.lookAt(
		Vector3.new(colX, startCamY, frontZ + CAM_DIST),
		Vector3.new(colX, startCamY - 2, frontZ - 2)
	)
	local orbitStartCF = gaugeExitCamCF
	local orbitStartFov = gaugeExitCamFov
	gaugeExitCamCF = nil
	gaugeExitCamFov = nil

	local cinematic = stagedPosition ~= nil and not autoMode and not GuiService.ReducedMotionEnabled
	local setCinematicTreatment: ((number) -> ())? = nil
	local startCinematicAmt = math.max(0.35, activeCinematicAmount)
	if stagedPosition and cinematic then
		setCinematicTreatment = acquireCinematicTreatment(screenGui, cam)
		setCinematicTreatment(startCinematicAmt)
		if orbitStartCF then
			cam.CFrame = orbitStartCF
			cam.FieldOfView = orbitStartFov or 58
		else
			local shot, fov = rigSpinupShot(stagedPosition, 0)
			cam.CFrame = shot
			cam.FieldOfView = fov
		end
		banner.Visible = false
		depthRail.Visible = false
		leftLuckHolder.Visible = false
	else
		if clearCinematicTreatment then
			clearCinematicTreatment()
		end
		cam.CFrame = windupTargetCamCF
		cam.FieldOfView = plungeFov
	end

	if not autoMode then
		setDepthText(if isSupercharged then "SUPERCHARGED!" elseif plungeData.isOverdrive == true then "OVERDRIVE!" else "IGNITING...")
		stratumLbl.Text = (if bitDef then bitDef.name else "Drill") .. "  •  Spinning Up"
	end

	local chargeRing = Instance.new("Part")
	chargeRing.Name = "ChargeRing"
	chargeRing.Shape = Enum.PartType.Cylinder
	local ringStartDiam = (7.2 + dramaIntensity * 2.4) * boreScale
	chargeRing.Size = Vector3.new(0.42, ringStartDiam, ringStartDiam)
	chargeRing.Color = if isSupercharged
		then Color3.fromRGB(255, 195, 55)
		else vfxProfile.primaryColor
	chargeRing.Material = Enum.Material.Neon
	chargeRing.Transparency = 0.55
	chargeRing.Anchored = true
	chargeRing.CanCollide = false
	chargeRing.CanTouch = false
	chargeRing.CanQuery = false
	chargeRing.CastShadow = false
	chargeRing.CFrame = CFrame.new(route.launch - Vector3.new(0, 2.95 * bitScale, 0)) * CFrame.Angles(0, 0, math.rad(90))
	chargeRing.Parent = boreCtrl.getFolder()

	local spinAngle = 0
	local windupDuration = if cinematic then (1.68 + dramaIntensity * 0.24) elseif autoMode then 0.25 else (0.76 + dramaIntensity * 0.22)
	local windupElapsed = 0
	local peakHoverY = hoverBaseY
	audioCtrl.startWindup()

	while windupElapsed < windupDuration do
		local dt = RunService.RenderStepped:Wait()
		windupElapsed += dt
		local u = math.clamp(windupElapsed / windupDuration, 0, 1)

		local spinSpeed = 4 + (34 + 18 * dramaIntensity) * (u ^ 1.7)
		spinAngle += dt * spinSpeed

		local lift = 1.1 * math.sin(u * math.pi * 0.5)
		local microShake = (0.05 + dramaIntensity * 0.26) * (u ^ 2)
		local jitterX = (math.random() - 0.5) * microShake * 0.8
		local jitterY = (math.random() - 0.5) * microShake * 0.5
		peakHoverY = hoverBaseY + lift

		local drillBaseCF = CFrame.new(route.launch.X + jitterX, peakHoverY + jitterY, route.launch.Z)
		drillModel:PivotTo(drillBaseCF * CFrame.Angles(0, spinAngle, 0))
		ModelFactory.updateDrillBitAnimation(drillModel, drillBaseCF, spinAngle, windupElapsed)
		if stagedBit then
			stagedBit.moveHolder(drillBaseCF.Position)
		end

		sparks.Rate = (12 + (53 + dramaIntensity * 95) * (u ^ 1.4)) * vfxProfile.boring.sparkRateMult
		dropBeam.setIntensity(u * 0.85)
		audioCtrl.updateWindup(u, dramaIntensity)

		local ringDiam = ringStartDiam * (1 - 0.62 * (u ^ 1.25)) + math.sin(u * 26) * 0.35 * boreScale
		chargeRing.Size = Vector3.new(0.42, math.max(1.2 * boreScale, ringDiam), math.max(1.2 * boreScale, ringDiam))
		chargeRing.Transparency = 0.55 - 0.35 * u
		chargeRing.CFrame = CFrame.new(drillBaseCF.Position - Vector3.new(0, 2.95 * bitScale, 0)) * CFrame.Angles(0, 0, math.rad(90))

		local shakeVec = Vector3.new(math.sin(windupElapsed * 56) * microShake, math.cos(windupElapsed * 49) * microShake * 0.6, 0)
		if stagedPosition and setCinematicTreatment then
			local shot, fov = rigSpinupShot(stagedPosition, u)
			if orbitStartCF and windupElapsed < 0.48 then
				local t = math.clamp(windupElapsed / 0.48, 0, 1)
				local ease = t * t * (3 - 2 * t)
				local arcOffset = Vector3.new(0, math.sin(t * math.pi) * 2.2, 0)
				cam.CFrame = (orbitStartCF:Lerp(shot, ease) + arcOffset) * CFrame.new(shakeVec * 0.55)
				cam.FieldOfView = (orbitStartFov or fov) + (fov - (orbitStartFov or fov)) * ease
			else
				cam.CFrame = shot * CFrame.new(shakeVec * 0.55)
				cam.FieldOfView = fov
			end
			setCinematicTreatment(math.min(1, startCinematicAmt + u * 2.5))
		else
			cam.CFrame = windupTargetCamCF * CFrame.new(shakeVec)
			cam.FieldOfView = plungeFov
		end
	end

	if chargeRing.Parent then
		chargeRing:Destroy()
	end

	-- Phase 2: Ground-Slam Impact
	local slamDuration = if cinematic then 1.26 elseif stagedBit then (if autoMode then 0.32 else 0.62) else (if autoMode then 0.12 else 0.22)
	local releasePoint = if cinematic then 0.46 else 0.38
	local releasePosition = Vector3.new(route.launch.X, math.max(route.clearY, hoverBaseY - 1.8), route.launch.Z)
	local edgePosition = Vector3.new(colX, releasePosition.Y, frontZ)
	local needsHandoff = (Vector2.new(releasePosition.X, releasePosition.Z) - Vector2.new(colX, frontZ)).Magnitude > 0.05
	local handoffEnd = if needsHandoff then 0.73 else releasePoint
	local released = false
	local slamElapsed = 0
	local slamStartCamCF = cam.CFrame
	local slamStartFov = cam.FieldOfView
	local windupPosition = drillModel:GetPivot().Position
	bloodMoonLight.Enabled = isBloodMoonActive()
	while slamElapsed < slamDuration do
		local dt = RunService.RenderStepped:Wait()
		slamElapsed += dt
		local u = math.clamp(slamElapsed / slamDuration, 0, 1)
		local dropProgress = math.clamp((u - handoffEnd) / (1 - handoffEnd), 0, 1)
		local position: Vector3
		if u < releasePoint then
			local payout = u / releasePoint
			position = windupPosition:Lerp(releasePosition, payout * payout)
		elseif u < handoffEnd then
			local cross = (u - releasePoint) / (handoffEnd - releasePoint)
			position = releasePosition:Lerp(edgePosition, cross * cross * (3 - 2 * cross))
		else
			position = edgePosition:Lerp(route.entry, dropProgress * dropProgress)
		end

		if stagedBit then
			if u < releasePoint then
				stagedBit.moveHolder(position)
			else
				if not released then
					stagedBit.moveHolder(releasePosition)
					stagedBit.release()
					released = true
				end
				drillModel:ScaleTo(stagedScale + (fullDrillScale - stagedScale) * dropProgress)
			end
		end
		spinAngle += dt * (38 + 18 * dramaIntensity)
		local drillBaseCF = CFrame.new(position)
		drillModel:PivotTo(drillBaseCF * CFrame.Angles(0, spinAngle, 0))
		ModelFactory.updateDrillBitAnimation(drillModel, drillBaseCF, spinAngle, windupElapsed + slamElapsed)
		bloodMoonLight.Enabled = isBloodMoonActive()

		-- Both shots move with the bit so the camera can blend during the drop.
		local blend = dropProgress * dropProgress * (3 - 2 * dropProgress)
		local releaseShot = slamStartCamCF + (position - windupPosition)
		local columnShot = startCamCF + (position - route.entry)
		cam.CFrame = releaseShot:Lerp(columnShot, blend)
		cam.FieldOfView = slamStartFov + (plungeFov - slamStartFov) * blend
		if setCinematicTreatment and u < 1 then
			setCinematicTreatment(1 - 0.99 * blend * blend)
		end
	end
	if setCinematicTreatment then
		setCinematicTreatment(0)
		banner.Visible = true
		depthRail.Visible = true
		leftLuckHolder.Visible = true
	end
	if isSupercharged then
		showEventAlert("SUPERCHARGED CRIT! +35% DEPTH!", Color3.fromRGB(255, 168, 52), 1.65)
	end

	boreCtrl.triggerSurfaceEntry(GameConfig.STRATA[1])
	boreCtrl.triggerImpactShockwave(GameConfig.STRATA[1], dramaIntensity)
	dropBeam.setIntensity(1.0)
	audioCtrl.onImpactSlam(dramaIntensity)
	dustEmitter.Rate = 42

	local enteredSurface = true
	local breachPunch = 0.34 + dramaIntensity * 0.34
	cam.FieldOfView = plungeFov

	if not autoMode and (dramaIntensity >= 0.45 or isSupercharged) then
		local slamFlash = UiKit.makeFrame({
			name = "SlamImpactFlash",
			size = UDim2.fromScale(1, 1),
			color = if isSupercharged then Color3.fromRGB(255, 224, 110) else vfxProfile.primaryColor:Lerp(Color3.new(1, 1, 1), 0.55),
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

	local duration = if autoMode then 1.35 else math.clamp(2.1 + visualFrac * 5.2, 2.1, 7.3)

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
		lbl.FontFace = UiKit.Fonts.Heavy
		lbl.TextColor3 = flagColor
		lbl.TextSize = 15
		lbl.Text = labelText
		lbl.Parent = bb
		UiKit.addStroke(lbl, 2.6, UiKit.Fonts.StrokeColor, Enum.ApplyStrokeMode.Contextual)
		return bar, lbl, false
	end

	local pbBar: Part?, pbLbl: TextLabel?, pbBroken = nil, nil, false
	if prevBestDepth >= 10 then
		pbBar, pbLbl, pbBroken = makeDepthFlag(prevBestDepth, "BEST: " .. DrillMath.formatMeters(prevBestDepth), Color3.fromRGB(80, 235, 255), -1)
	end
	local srvBar: Part?, srvLbl: TextLabel?, srvBroken = nil, nil, false
	if serverBestDepth >= 10 and math.abs(serverBestDepth - prevBestDepth) >= 15 then
		srvBar, srvLbl, srvBroken = makeDepthFlag(serverBestDepth, string.format("RECORD: %s (%s)", DrillMath.formatMeters(serverBestDepth), serverBestHolder), Color3.fromRGB(255, 200, 65), 1)
	end

	local simElapsed = 0
	local realElapsed = 0
	local breachDrag = 0
	local prevDepth = 0
	local smoothedMps = 0
	local tipOffset = 4.35 * bitScale
	local lastStratumOrder = 1
	while simElapsed < duration do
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
		breachDrag = math.max(0, breachDrag - dt * 1.4)
		local dragMult = if autoMode then 1 else (1 - breachDrag * 0.45)
		simElapsed = math.min(duration, simElapsed + dt * dragMult * simTimeScale)
		local alpha = math.clamp(simElapsed / duration, 0, 1)
		local progress, baseMomentum = evaluateMomentumCurve(alpha, autoMode == true)
		local momentumNorm = math.clamp(baseMomentum * (if autoMode then 1 else (1 - breachDrag * 0.55)), 0, 1)
		local stallFactor = math.clamp((0.30 - momentumNorm) / 0.30, 0, 1) * math.clamp(momentumNorm / 0.03, 0, 1)

		local curY = startY + (targetY - startY) * progress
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
			if not autoMode then
				breachDrag = math.max(breachDrag, 0.22 + hardness * 0.28)
			end

			-- Grow the white depth meter progressively every time a layer is passed
			depthTargetScale = getDepthScaleForLayer(stratum.order)
			currentDepthSlotH = getDepthHeightForLayer(stratum.order)
			if depthSlot.Parent then
				TweenService:Create(
					depthSlot,
					TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Size = UDim2.new(1, 0, 0, currentDepthSlotH) }
				):Play()
			end
			if not depthReducedMotion then
				depthBreachKick = math.max(depthBreachKick, 0.42 - hardness * 0.12)
				depthBreachWave = 1.0
				local tiltDir = if (stratum.order % 2 == 0) then 1 else -1
				depthTiltDeg = tiltDir * (6.5 + hardness * 4.5)
				spawnDepthShockwave(DrillMath.formatMeters(curDepth), depthTargetScale)
			else
				depthVisualScale = depthTargetScale
				depthScale.Scale = depthTargetScale
			end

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

			-- Update the single non-overlapping Breach indicator (replaces previous breach text)
			breachToken += 1
			local myBreachToken = breachToken
			breachLbl.Text = string.format("BREACHED %s!", string.upper(stratum.name))
			breachLbl.TextColor3 = stratum.color:Lerp(Color3.new(1, 1, 1), 0.25)
			breachLbl.TextTransparency = 0
			local bStroke = breachLbl:FindFirstChildOfClass("UIStroke")
			if bStroke then
				bStroke.Transparency = 0
			end
			breachRow.Visible = true
			breachAnimScale.Scale = 1.28
			TweenService:Create(breachAnimScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
			task.delay(1.35, function()
				if breachToken ~= myBreachToken or not breachRow.Parent then
					return
				end
				local fadeInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				local ft = TweenService:Create(breachLbl, fadeInfo, { TextTransparency = 1 })
				local st = breachLbl:FindFirstChildOfClass("UIStroke")
				if st then
					TweenService:Create(st, fadeInfo, { Transparency = 1 }):Play()
				end
				ft:Play()
				ft.Completed:Connect(function()
					if breachToken == myBreachToken and breachRow.Parent then
						breachRow.Visible = false
					end
				end)
			end)

			-- Grow and punch the separate left-side 45-degree Luck indicator
			updateLeftLuckForStratum(stratum, true)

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

		local spinRate = 1.5 + 34 * (momentumNorm ^ 0.75) + 4 * hardness * momentumNorm
		local fxDt = dt * math.max(0.18, simTimeScale)
		spinAngle += fxDt * spinRate
		local tremorX = math.sin(realElapsed * 74) * 0.18 * stallFactor * bitScale
		local tremorY = math.cos(realElapsed * 63) * 0.11 * stallFactor * bitScale
		local drillBaseCF = CFrame.new(colX + tremorX, curY + tremorY, frontZ)
		drillModel:PivotTo(drillBaseCF * CFrame.Angles(0, spinAngle, 0))
		ModelFactory.updateDrillBitAnimation(drillModel, drillBaseCF, spinAngle, realElapsed)
		bloodMoonLight.Enabled = isBloodMoonActive()
		boreCtrl.update(fxDt, curY, stratum, true, momentumNorm)
		depositField.update(curY - tipOffset, dt, onDepositHit, simTimeScale)
		atmoCtrl.update(curY, stratum.order)
		if pendingDepositPunch > 0 then
			breachPunch = math.max(breachPunch, pendingDepositPunch)
			pendingDepositPunch = 0
		end
		if pendingDepositDrag > 0 and not autoMode then
			breachDrag = math.max(breachDrag, pendingDepositDrag)
			pendingDepositDrag = 0
		end
		audioCtrl.update(dt, stratum.order, alpha, momentumNorm, stallFactor, simTimeScale)

		sparks.Rate = (6 + (32 + hardness * 105) * (momentumNorm ^ 0.75)) * vfxProfile.boring.sparkRateMult
		sparks.Color = if stratum.order >= 3 then vfxProfile.boring.sparkColor else ColorSequence.new(vfxProfile.primaryColor, stratum.color)
		dropBeam.setIntensity(math.max(0, 1 - alpha / 0.38))
		dustEmitter.Rate = 8 + (55 - hardness * 20) * (momentumNorm ^ 0.65)
		dustEmitter.Color = ColorSequence.new(stratum.color)

		local instantMps = math.max(0, (curDepth - prevDepth) / math.max(dt, 1 / 120))
		prevDepth = curDepth
		smoothedMps = if realElapsed <= dt * 2
			then instantMps
			else (smoothedMps + (instantMps - smoothedMps) * math.clamp(dt * 12, 0, 1))
		local mCol = sampleMomentumColor(momentumNorm)
		momentumFill.Size = UDim2.fromScale(math.clamp(momentumNorm, 0, 1), 1)
		momentumFill.BackgroundColor3 = mCol
		speedLbl.TextColor3 = mCol
		if not autoMode and momentumNorm < 0.14 and momentumNorm > 0.005 then
			speedLbl.Text = string.format("%d m/s  STALL!", math.floor(smoothedMps + 0.5))
		else
			speedLbl.Text = string.format("%d m/s", math.floor(smoothedMps + 0.5))
		end
		momentumTrackScale.Scale = if momentumNorm < 0.25 then (1 + math.sin(realElapsed * 22) * 0.045) else 1

		local depthText = DrillMath.formatMeters(curDepth)
		setDepthText(depthText)
		local stepMeters = getDepthStepForLayer(stratum.order)
		local curMilestone = math.floor(curDepth / stepMeters)
		if curMilestone > lastDepthMilestone then
			lastDepthMilestone = curMilestone
			if not depthReducedMotion then
				depthTickKick = math.max(depthTickKick, 0.10 + hardness * 0.04)
				local miniTiltDir = if (curMilestone % 2 == 0) then 1 else -1
				depthTiltDeg += miniTiltDir * (2.2 + hardness * 1.4)
			end
		end
		if depthReducedMotion then
			depthVisualScale += (depthTargetScale - depthVisualScale) * math.clamp(dt * 12, 0, 1)
			depthScale.Scale = depthVisualScale
			depthAnchor.Rotation = 0
			depthAnchor.Position = UDim2.fromScale(0.5, 0.5)
		else
			depthVisualScale += (depthTargetScale - depthVisualScale) * math.clamp(dt * 14, 0, 1)
			depthBreachKick = math.max(0, depthBreachKick - dt * 2.0)
			depthBreachWave = math.max(0, depthBreachWave - dt * 3.2)
			depthTickKick = math.max(0, depthTickKick - dt * 4.8)
			depthTiltDeg *= math.exp(-dt * 10.5)
			local breachBounce = depthBreachKick * (1 + math.sin((1 - depthBreachWave) * math.pi * 2.2) * 0.16)
			local speedSwell = momentumNorm * (0.045 + hardness * 0.065)
			depthScale.Scale = depthVisualScale * (1 + breachBounce + depthTickKick + speedSwell)
			local rumbleAngle = math.sin(realElapsed * 36) * (0.6 + hardness * 1.4) * momentumNorm
			depthAnchor.Rotation = math.clamp(depthTiltDeg + rumbleAngle, -14, 14)
			local jitterAmp = ((1.2 + hardness * 3.0) * momentumNorm + breachPunch * 5.0 + depthBreachKick * 6.0) * (1 - alpha * 0.35)
			local jx = math.sin(realElapsed * 67) * jitterAmp
			local jy = math.cos(realElapsed * 53) * jitterAmp * 0.65
			depthAnchor.Position = UDim2.new(0.5, jx, 0.5, jy)
		end
		stratumLbl.Text = stratum.name
		stratumLbl.TextColor3 = Color3.new(1, 1, 1)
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
			pbLbl.Text = "NEW PERSONAL BEST!"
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
			srvLbl.Text = "NEW SERVER RECORD!"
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
		local momentumShakeScale = 0.35 + 0.65 * momentumNorm
		local baseShake = ((0.12 + hardness * 0.16) * momentumShakeScale + breachPunch * 0.65) * critShakeMult * vfxProfile.boring.shakeMult * (1 - alpha * 0.55)
		local shakeX = math.sin(realElapsed * 48) * baseShake
		local shakeY = math.cos(realElapsed * 41) * baseShake * 0.45
		local camY = math.clamp(curY + PLUNGE_CAM_Y_OFFSET, math.min(PLUNGE_BOTTOM_CAM_Y, curY + 26), PLUNGE_TOP_CAM_Y)
		curSlowMoFov += (slowMoZoomFovTarget * slowMoBlend - curSlowMoFov) * math.clamp(dt * 10, 0, 1)
		curSlowMoDist += (slowMoZoomDistTarget * slowMoBlend - curSlowMoDist) * math.clamp(dt * 10, 0, 1)
		cam.FieldOfView = plungeFov - curSlowMoFov
		cam.CFrame = CFrame.lookAt(
			Vector3.new(colX + shakeX, camY + shakeY, frontZ + CAM_DIST - breachPunch * 1.5 - curSlowMoDist),
			Vector3.new(colX, camY - 2, frontZ - 2)
		)
	end

	local finalStratum = DrillMath.getDeepestStratum(targetDepth)
	audioCtrl.onStallLockIn(math.clamp((finalStratum.order - 1) / 7, 0, 1))
	momentumFill.Size = UDim2.fromScale(0, 1)
	speedLbl.Text = "0 m/s"
	speedLbl.TextColor3 = CRIMSON_COLOR
	momentumTrackScale.Scale = 1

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
	local finalMetersText = DrillMath.formatMeters(targetDepth)
	setDepthText(finalMetersText)
	stratumLbl.Text = string.format("FINAL DEPTH  •  %s", finalStratum.name)
	updateLeftLuckForStratum(finalStratum, true)
	depthAnchor.Rotation = 0
	depthAnchor.Position = UDim2.fromScale(0.5, 0.5)
	local finalScale = getDepthScaleForLayer(finalStratum.order)
	currentDepthSlotH = getDepthHeightForLayer(finalStratum.order)
	if depthSlot.Parent then
		depthSlot.Size = UDim2.new(1, 0, 0, currentDepthSlotH)
	end
	if not depthReducedMotion then
		depthScale.Scale = finalScale * 1.24
		TweenService:Create(
			depthScale,
			TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = finalScale }
		):Play()
		spawnDepthShockwave(finalMetersText, finalScale)
	else
		depthScale.Scale = finalScale
	end

	local windDuration = if autoMode then 0.15 else 0.30
	local finalCamY = math.clamp(targetY + PLUNGE_CAM_Y_OFFSET, math.min(PLUNGE_BOTTOM_CAM_Y, targetY + 26), PLUNGE_TOP_CAM_Y)
	local finalCamCF = CFrame.lookAt(
		Vector3.new(colX, finalCamY, frontZ + CAM_DIST),
		Vector3.new(colX, finalCamY - 2, frontZ - 2)
	)
	local windElapsed = 0
	while windElapsed < windDuration do
		local dt = RunService.RenderStepped:Wait()
		windElapsed += dt
		local windAlpha = math.clamp(windElapsed / windDuration, 0, 1)
		spinAngle += dt * 4 * (1 - windAlpha)
		local drillBaseCF = CFrame.new(colX, targetY, frontZ)
		drillModel:PivotTo(drillBaseCF * CFrame.Angles(0, spinAngle, 0))
		ModelFactory.updateDrillBitAnimation(drillModel, drillBaseCF, spinAngle, realElapsed + windElapsed)
		bloodMoonLight.Enabled = isBloodMoonActive()
		boreCtrl.update(dt, targetY, finalStratum, false, 0)
		depositField.update(targetY - tipOffset, dt, onDepositHit)
		curSlowMoFov += (0 - curSlowMoFov) * math.clamp(dt * 12, 0, 1)
		curSlowMoDist += (0 - curSlowMoDist) * math.clamp(dt * 12, 0, 1)
		cam.CFrame = CFrame.lookAt(
			Vector3.new(colX, finalCamY, frontZ + CAM_DIST - curSlowMoDist),
			Vector3.new(colX, finalCamY - 2, frontZ - 2)
		)
		cam.FieldOfView = plungeFov - curSlowMoFov
	end
	cam.CFrame = finalCamCF
	cam.FieldOfView = plungeFov

	StratumSignController.clearPlungeFocus()
	banner:Destroy()
	if leftLuckHolder.Parent then
		leftLuckHolder:Destroy()
	end
	if hitSpotlight.Parent then
		hitSpotlight:Destroy()
	end
	depthRail:Destroy()
	dropBeam.destroy()
	boreCtrl.destroy()
	audioCtrl.destroy()
	drillModel:Destroy()

	-- =========================================================================
	-- PET-SIM-STYLE DRAMATIC RNG HATCH REVEAL (Wobble -> Squeeze -> Explode!)
	-- =========================================================================
	local findInst = plungeData.find
	local findDef = GameConfig.FindsById[findInst.findId]
	local mutDef = GameConfig.MUTATIONS[findInst.mutationId] or GameConfig.MUTATIONS.Normal
	local rarityDef = if findDef then (GameConfig.RARITIES[findDef.rarity] or GameConfig.RARITIES.Common) else GameConfig.RARITIES.Common
	local baseOneIn = plungeData.oneIn or DrillMath.computeBaseOneIn(findInst.findId, findInst.mutationId)
	local effOneIn = plungeData.effectiveOneIn or baseOneIn
	local sizeId = findInst.sizeId or plungeData.sizeId or "Normal"
	local sizeDef = DrillMath.getSizeDef(sizeId)
	local reducedMotion = GuiService.ReducedMotionEnabled
	local drama = getRevealDrama(rarityDef.id, findInst.mutationId, sizeId, autoMode == true)
	local palette = getRevealPalette(rarityDef.id)

	local revealNotified = false
	local function notifyRevealOnce()
		if revealNotified then
			return
		end
		revealNotified = true
		if onRevealShown then
			onRevealShown()
		end
	end

	local playedTitanicCinematic = playTrueToSizeCinematic(
		screenGui,
		cam,
		colX,
		finalCamY,
		frontZ,
		finalCamCF,
		plungeFov,
		findInst,
		findDef,
		mutDef,
		sizeDef,
		rarityDef,
		palette,
		plungeData.isNewDiscovery == true,
		autoMode == true,
		reducedMotion,
		notifyRevealOnce
	)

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

	-- Spotlight cavern dark backdrop + background BlurEffect + continuous vignette/bars
	local dimBg = Instance.new("Frame")
	dimBg.Name = "RevealDim"
	dimBg.Size = UDim2.fromScale(1, 1)
	dimBg.BackgroundColor3 = Color3.fromRGB(6, 10, 18)
	dimBg.BackgroundTransparency = 1
	dimBg.BorderSizePixel = 0
	dimBg.ZIndex = 16
	dimBg.Parent = modal

	local revealCinematic: ((number) -> ())? = nil
	if not autoMode then
		revealCinematic = acquireCinematicTreatment(screenGui, cam)
		if activeRevealBlur then
			activeRevealBlur:Destroy()
			activeRevealBlur = nil
		end
		local blur = Instance.new("BlurEffect")
		blur.Name = "RevealStageBlur"
		blur.Size = 0
		blur.Parent = Lighting
		activeRevealBlur = blur
		TweenService:Create(blur, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = 14 }):Play()
		TweenService:Create(dimBg, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.56 }):Play()
	else
		dimBg.BackgroundTransparency = 0.65
	end

	-- Centered transparent vertical stack (auto-scales to viewport height so elements NEVER overlap!)
	local stage = Instance.new("Frame")
	stage.Name = "RevealStage"
	stage.Size = UDim2.fromOffset(520, 536)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.BackgroundTransparency = 1
	stage.BorderSizePixel = 0
	stage.ZIndex = 18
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
		fontFace = UiKit.Fonts.Heavy,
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
		color = Color3.fromRGB(255, 224, 118),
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
		color = Color3.fromRGB(255, 236, 152),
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
		color = Color3.fromRGB(255, 248, 206),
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

	local sunburstRays: { Frame } = {}
	local RAY_COUNT = 12
	for r = 1, RAY_COUNT do
		local ray = Instance.new("Frame")
		ray.Name = "Ray_" .. r
		ray.Size = UDim2.fromOffset(22, 330)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Rotation = (r - 1) * (180 / RAY_COUNT)
		ray.BackgroundColor3 = Color3.fromRGB(255, 240, 156)
		ray.BackgroundTransparency = 0.52
		ray.BorderSizePixel = 0
		ray.ZIndex = 18
		ray.Parent = raysHolder
		table.insert(sunburstRays, ray)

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
	local raysSpinSpeed = 28
	local revealBaseGlowScale = 0.90
	local stageShakeAmp = 0
	local rotConn = RunService.RenderStepped:Connect(function(dt: number)
		glowElapsed += dt
		if revealCinematic then
			revealCinematic(math.min(0.78, glowElapsed / 0.28 * 0.78))
		end
		raysHolder.Rotation = (raysHolder.Rotation + dt * raysSpinSpeed) % 360
		glowPulseScale.Scale = revealBaseGlowScale + math.sin(glowElapsed * 5.0) * 0.045
		if stageShakeAmp > 0.2 and not reducedMotion then
			local sx = (math.random() - 0.5) * 2 * stageShakeAmp
			local sy = (math.random() - 0.5) * 2 * stageShakeAmp
			stage.Position = UDim2.new(0.5, sx, 0.5, sy)
			stageShakeAmp = math.max(0, stageShakeAmp - dt * 65)
		elseif stageShakeAmp > 0 then
			stageShakeAmp = 0
			stage.Position = UDim2.fromScale(0.5, 0.5)
		end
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
		fontFace = UiKit.Fonts.Heavy,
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
		fontFace = UiKit.Fonts.Heavy,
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
		fontFace = UiKit.Fonts.Heavy,
		textSize = 18,
		textStroke = true,
		textStrokeThickness = 2.4,
		parent = stage,
	})
	metricsLbl.LayoutOrder = 5
	metricsLbl.Visible = false
	metricsLbl.ZIndex = 24

	-- Beat 1: Pet-Sim Wobble Roulette (neutral mystery glow, bouncy tilt wobbles + smart tap-to-skip)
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
	local totalTicks = drama.totalTicks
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

	local skipRequested = playedTitanicCinematic
	local skipHintLbl: TextLabel? = nil
	local skipModalConn: RBXScriptConnection? = nil
	local skipKeyConn: RBXScriptConnection? = nil
	if drama.canSkip and not skipRequested then
		local hint = UiKit.makeLabel({
			name = "SkipHintLabel",
			size = UDim2.fromOffset(260, 24),
			position = UDim2.new(0.5, 0, 1, -46),
			anchorPoint = Vector2.new(0.5, 1),
			text = "Tap or Space to skip",
			color = Color3.fromRGB(220, 228, 240),
			fontFace = UiKit.Fonts.ExtraBold,
			textSize = 13,
			textStroke = true,
			textStrokeThickness = 2,
			parent = modal,
		})
		hint.ZIndex = 24
		skipHintLbl = hint

		skipModalConn = modal.Activated:Connect(function()
			skipRequested = true
		end)
		skipKeyConn = UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
			if not gp and input.KeyCode == Enum.KeyCode.Space then
				skipRequested = true
			end
		end)
	end

	local pushFovTarget = math.max(54, plungeFov - 14)
	if not skipRequested then
		for i, entry in ipairs(tickSequence) do
			if skipRequested then
				break
			end
			local tDef = GameConfig.FindsById[entry.findId] or GameConfig.FINDS[1]
			local tMut = GameConfig.MUTATIONS[entry.mutId] or GameConfig.MUTATIONS.Normal

			setPreviewModel(tDef.id, tMut.id)
			vp.ImageColor3 = Color3.new(0, 0, 0)

			if i < totalTicks then
				local progress = (i - 1) / math.max(1, totalTicks - 2)
				local tiltDir = if i % 2 == 0 then 1 else -1
				local tiltDeg = if reducedMotion then 0 else (7 + progress * 9) * tiltDir
				vpScale.Scale = 1.16 + progress * 0.06
				vp.Rotation = tiltDeg
				TweenService:Create(vpScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.97 }):Play()
				TweenService:Create(vp, TweenInfo.new(0.11, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 0 }):Play()

				raysSpinSpeed = 28 + progress * 125
				revealBaseGlowScale = 0.88 + progress * 0.28
				if not autoMode then
					cam.FieldOfView = plungeFov + (pushFovTarget - plungeFov) * progress
				end

				playRevealTick(progress, autoMode == true)
				local delaySec = if autoMode
					then (0.045 + 0.065 * (progress ^ 2))
					else (0.045 + 0.255 * (progress ^ 2.6))
				local waited = 0
				while waited < delaySec and not skipRequested do
					waited += task.wait()
				end
			end
		end
	end

	if skipModalConn then
		skipModalConn:Disconnect()
		skipModalConn = nil
	end
	if skipKeyConn then
		skipKeyConn:Disconnect()
		skipKeyConn = nil
	end
	if skipHintLbl and skipHintLbl.Parent then
		skipHintLbl:Destroy()
	end

	-- Load winning silhouette for Beat 2 & Beat 3
	setPreviewModel(findInst.findId, findInst.mutationId)
	vp.ImageColor3 = Color3.new(0, 0, 0)

	-- Beat 2: Anticipation Squeeze & Rarity Light-Cracks (skipped on fast skip or reduced in Auto-Drill)
	if not skipRequested and not autoMode then
		local crackCount = if drama.tierLevel == 3 then 10 elseif drama.tierLevel == 2 then 8 else 6
		local crackBeams: { { frame: Frame, angle: number, baseLen: number } } = {}
		for c = 1, crackCount do
			local beam = Instance.new("Frame")
			beam.Name = "CrackBeam_" .. c
			local angle = (c - 1) * (360 / crackCount) + math.random(-8, 8)
			beam.Size = UDim2.fromOffset(if c % 2 == 0 then 5 else 3, 40)
			beam.Position = UDim2.fromScale(0.5, 0.5)
			beam.AnchorPoint = Vector2.new(0.5, 0.5)
			beam.Rotation = angle
			beam.BackgroundColor3 = if c % 2 == 0 then palette.core else palette.ray
			beam.BackgroundTransparency = 0.85
			beam.BorderSizePixel = 0
			beam.ZIndex = 21
			beam.Parent = artSlot
			table.insert(crackBeams, { frame = beam, angle = angle, baseLen = 240 + (c % 3) * 40 })
		end

		local squeezeSfx = Instance.new("Sound")
		squeezeSfx.Name = "HatchSqueezeRumble"
		squeezeSfx.SoundId = AUDIO_DEEP_RUMBLE
		squeezeSfx.Looped = true
		squeezeSfx.Volume = 0.24
		squeezeSfx.PlaybackSpeed = 0.90
		squeezeSfx.Parent = SoundService
		squeezeSfx:Play()

		local sqDur = drama.squeezeDuration
		local sqElapsed = 0
		local sqStartFov = cam.FieldOfView
		local sqTargetFov = math.max(48, sqStartFov - 6)
		local dimTarget = if drama.tierLevel == 3 then 0.34 else 0.46
		while sqElapsed < sqDur do
			local dt = RunService.RenderStepped:Wait()
			sqElapsed += dt
			local u = math.clamp(sqElapsed / sqDur, 0, 1)
			local uSq = u * u
			vpScale.Scale = 1.0 - 0.30 * uSq
			if not reducedMotion then
				local vibAmp = 4 + u * drama.shakePx * 0.55
				vp.Position = UDim2.new(0.5, (math.random() - 0.5) * 2 * vibAmp, 0.5, (math.random() - 0.5) * 2 * vibAmp)
				vp.Rotation = math.sin(sqElapsed * 54) * (6 + u * 12)
			end
			dimBg.BackgroundTransparency = 0.56 + (dimTarget - 0.56) * uSq
			cam.FieldOfView = sqStartFov + (sqTargetFov - sqStartFov) * uSq
			raysSpinSpeed = 155 + u * 95
			revealBaseGlowScale = 1.15 - 0.12 * u
			haloCore.BackgroundColor3 = Color3.fromRGB(255, 248, 206):Lerp(palette.core, u)
			if squeezeSfx.Parent then
				squeezeSfx.PlaybackSpeed = 0.90 + u * 0.85
			end
			for _, cb in ipairs(crackBeams) do
				local len = 40 + (cb.baseLen - 40) * uSq
				cb.frame.Size = UDim2.fromOffset(if u > 0.6 then 6 else 4, len)
				cb.frame.BackgroundTransparency = 0.85 - 0.72 * u
			end
		end

		if squeezeSfx.Parent then
			squeezeSfx:Stop()
			squeezeSfx:Destroy()
		end
		for _, cb in ipairs(crackBeams) do
			if cb.frame.Parent then
				cb.frame:Destroy()
			end
		end
	elseif autoMode then
		vpScale.Scale = 0.82
		task.wait(drama.squeezeDuration)
	end

	-- Beat 3: Explosive Pet-Sim Hatch Pop & Rarity-Matched Finale!
	vp.Position = UDim2.fromScale(0.5, 0.5)
	vp.Rotation = 0
	haloOuter.BackgroundColor3 = palette.outer
	haloMid.BackgroundColor3 = palette.mid
	haloCore.BackgroundColor3 = palette.core
	for _, ray in ipairs(sunburstRays) do
		ray.BackgroundColor3 = palette.ray
	end
	raysSpinSpeed = if drama.tierLevel == 3 then 48 else 32
	revealBaseGlowScale = 1.06
	glowPulseScale.Scale = if reducedMotion then 1.06 else 1.38
	stageShakeAmp = if reducedMotion then 0 else drama.shakePx

	if not autoMode then
		TweenService:Create(dimBg, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.58 }):Play()
		TweenService:Create(cam, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = math.max(58, plungeFov - 6) }):Play()
	end

	notifyRevealOnce()
	if not playedTitanicCinematic then
		playExcavatedSfx(rarityDef.id, findInst.mutationId, plungeData.isNewDiscovery == true, autoMode == true)
	end
	local impactFlash = UiKit.makeFrame({
		name = "ImpactFlash",
		size = UDim2.fromScale(1, 1),
		color = palette.flash,
		transparency = if drama.tierLevel == 3 then 0.10 else 0.22,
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
	if drama.tierLevel == 3 and not reducedMotion then
		task.delay(0.11, function()
			if modal.Parent then
				local flash2 = UiKit.makeFrame({
					name = "ImpactFlashSecondary",
					size = UDim2.fromScale(1, 1),
					color = palette.core,
					transparency = 0.42,
					stroke = false,
					parent = modal,
				})
				flash2.ZIndex = 30
				local ft2 = TweenService:Create(flash2, TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
				ft2:Play()
				ft2.Completed:Connect(function()
					if flash2.Parent then
						flash2:Destroy()
					end
				end)
			end
		end)
	end

	-- Reveal silhouette into full color + punchy size-weighted overshoot pop
	local targetRevealScale = math.clamp(0.88 + (sizeDef.order - 1) * 0.065, 0.88, 1.14)
	TweenService:Create(vp, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageColor3 = Color3.new(1, 1, 1) }):Play()
	vpScale.Scale = targetRevealScale * 1.44
	TweenService:Create(vpScale, TweenInfo.new(0.44, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetRevealScale }):Play()

	-- Expanding Shockwave Rings
	for rIdx = 1, drama.ringCount do
		local ringDelay = (rIdx - 1) * 0.08
		task.delay(ringDelay, function()
			if not artSlot.Parent then
				return
			end
			local ring = Instance.new("Frame")
			ring.Name = "ShockwaveRing_" .. rIdx
			ring.Size = UDim2.fromOffset(76, 76)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.BackgroundTransparency = 1
			ring.ZIndex = 23
			ring.Parent = artSlot

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = ring

			local stroke = Instance.new("UIStroke")
			stroke.Color = if rIdx % 2 == 1 then palette.core else palette.ray
			stroke.Thickness = if drama.tierLevel == 3 then 6 else 4.5
			stroke.Transparency = 0.05
			stroke.Parent = ring

			local endSz = 420 + rIdx * 65
			TweenService:Create(ring, TweenInfo.new(0.48, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
				Size = UDim2.fromOffset(endSz, endSz),
			}):Play()
			local stw = TweenService:Create(stroke, TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
				Thickness = 1,
			})
			stw:Play()
			stw.Completed:Connect(function()
				if ring.Parent then
					ring:Destroy()
				end
			end)
		end)
	end

	-- Radial burst sparkles behind the unveiled artifact (parented to artSlot so UIListLayout ignores them!)
	for s = 1, drama.sparkCount do
		local angle = (s / drama.sparkCount) * math.pi * 2
		local spark = UiKit.makeFrame({
			name = "RevealSpark",
			size = UDim2.fromOffset(12, 12),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = if s % 2 == 0 then palette.sparkA else palette.sparkB,
			radius = 6,
			stroke = false,
			parent = artSlot,
		})
		spark.ZIndex = 23
		local dist = 155 + (s % 4) * 32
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

	-- Rotating confetti ribbons for Epic+ pulls
	if drama.confettiCount > 0 and not reducedMotion then
		local confettiColors = { palette.core, palette.ray, palette.sparkB, Color3.new(1, 1, 1) }
		for c = 1, drama.confettiCount do
			local rib = Instance.new("Frame")
			rib.Name = "Confetti_" .. c
			rib.Size = UDim2.fromOffset(math.random(8, 13), math.random(4, 7))
			rib.Position = UDim2.fromScale(0.5, 0.5)
			rib.AnchorPoint = Vector2.new(0.5, 0.5)
			rib.Rotation = math.random(-180, 180)
			rib.BackgroundColor3 = confettiColors[((c - 1) % #confettiColors) + 1]
			rib.BorderSizePixel = 0
			rib.ZIndex = 24
			rib.Parent = artSlot

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 2)
			corner.Parent = rib

			local ang = math.rad(math.random(0, 359))
			local spread = math.random(140, 285)
			local endX = math.cos(ang) * spread
			local endY = math.sin(ang) * spread * 0.72 + math.random(35, 95)
			local ctw = TweenService:Create(rib, TweenInfo.new(0.82, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.new(0.5, endX, 0.5, endY),
				Rotation = rib.Rotation + math.random(-280, 280),
				BackgroundTransparency = 1,
			})
			ctw:Play()
			ctw.Completed:Connect(function()
				if rib.Parent then
					rib:Destroy()
				end
			end)
		end
	end

	local function popRevealElement(elem: GuiObject, delaySec: number)
		local sc = Instance.new("UIScale")
		sc.Scale = if reducedMotion then 1 else 0.72
		sc.Parent = elem
		local function runPop()
			if not elem.Parent then
				return
			end
			elem.Visible = true
			if not reducedMotion then
				TweenService:Create(sc, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
		end
		if delaySec > 0 then
			task.delay(delaySec, runPop)
		else
			runPop()
		end
	end

	local isSecretReveal = rarityDef.id == "Secret"
	headerLbl.Text = if isSecretReveal
		then (if plungeData.isNewDiscovery then "SECRET DISCOVERED!" else "SECRET EXCAVATED!")
		elseif plungeData.isNewDiscovery then "NEW DISCOVERY!"
		else "EXCAVATED!"
	headerLbl.TextColor3 = Color3.new(1, 1, 1)
	popRevealElement(headerLbl, 0)

	local sizePrefix = if sizeId ~= "Normal" then ("[" .. string.upper(sizeDef.name) .. "] ") else ""
	local mutPrefix = if findInst.mutationId ~= "Normal" then ("[" .. mutDef.name .. "] ") else ""
	nameLbl.Text = sizePrefix .. mutPrefix .. (if findDef then findDef.name else findInst.findId)
	nameLbl.TextColor3 = rarityDef.color
	popRevealElement(nameLbl, 0.05)

	local weightKg = findInst.weightKg or plungeData.weightKg
	local sizeTag = string.upper(sizeDef.name) .. (if weightKg then (" (" .. DrillMath.formatWeight(weightKg) .. ")  •  ") else "  •  ")
	rarityPill.Size = UDim2.fromOffset(500, 28)
	rarityPillLbl.TextColor3 = rarityDef.color
	rarityPillLbl.Text = string.format("%s%s  •  %s  (Luck %s)", sizeTag, string.upper(rarityDef.name), DrillMath.formatOneIn(baseOneIn), DrillMath.formatOneIn(effOneIn))
	popRevealElement(rarityPill, 0.10)

	metricsLbl.Text = string.format(
		"$%s/s   •   Sell $%s   •   %s",
		DrillMath.formatNumber(plungeData.cashPerSec),
		DrillMath.formatNumber(plungeData.sellValue),
		DrillMath.formatMultiplier(totalMult)
	)
	popRevealElement(metricsLbl, 0.15)

	local milestoneLbl: TextLabel? = nil
	if type(plungeData.unlockedMilestones) == "table" and #plungeData.unlockedMilestones > 0 then
		milestoneLbl = UiKit.makeLabel({
			name = "MilestoneBanner",
			size = UDim2.fromOffset(500, 24),
			text = "MILESTONE: " .. table.concat(plungeData.unlockedMilestones, " • "),
			color = UiKit.Colors.Gold,
			fontFace = UiKit.Fonts.Heavy,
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
		if activeRevealBlur then
			activeRevealBlur:Destroy()
			activeRevealBlur = nil
		end
		modal:Destroy()
		CutawayDirector.restoreCamera()
		onAction(choice, findInst.uid)
	end

	task.wait(0.22)

	-- 6. Floating action buttons inside the vertical stack (guaranteed zero overlap with metrics!)
	local btnRow = Instance.new("Frame")
	btnRow.Name = "ActionButtons"
	btnRow.Size = UDim2.fromOffset(614, 52)
	btnRow.BackgroundTransparency = 1
	btnRow.LayoutOrder = 8
	btnRow.ZIndex = 26
	btnRow.Parent = stage
	local btnScale = Instance.new("UIScale")
	btnScale.Scale = if reducedMotion then 1 else 0.78
	btnScale.Parent = btnRow
	if not reducedMotion then
		TweenService:Create(btnScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end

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
