--!strict
-- Client-side seamless voidless cutaway wings, wide geological striations, half-embedded ModelFactory 3D deposits,
-- real PointLight wall glow, Jackpot beacons, radial impact shockwaves, ascending combo SFX, and staggered 2-line popups.

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local DrillMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DrillMath"))
local ModelFactory = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ModelFactory"))
local StratumDeposits = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StratumDeposits"))

local DepositVisuals = {}

local SFX_CHIME = "rbxassetid://85343009717356"
local SFX_BLING = "rbxassetid://4612374036"
local SFX_MUTATION = "rbxassetid://135385970610304"
local SFX_CRACK = "rbxassetid://9118588165"
local SFX_SHATTER = "rbxassetid://9125930310"

type StratumVisualStyle = {
	color: Color3,
	material: Enum.Material,
	matVariant: string,
}

type ShatterShard = {
	part: Part,
	pos: Vector3,
	vel: Vector3,
	rot: Vector3,
	spin: Vector3,
	baseSize: Vector3,
	age: number,
	life: number,
}

type ShockwaveRing = {
	parts: { Part },
	origin: Vector3,
	maxRadius: number,
	age: number,
	life: number,
}

type FloatingPopup = {
	part: Part,
	label: TextLabel,
	stroke: UIStroke,
	subLabel: TextLabel,
	subStroke: UIStroke,
	startPos: Vector3,
	age: number,
	life: number,
}

type ActiveDepositNode = {
	hit: StratumDeposits.ResolvedHit,
	container: Folder,
	origin: Vector3,
	color: Color3,
	accentColor: Color3,
	material: Enum.Material,
	isJackpot: boolean,
	triggered: boolean,
}

local function makeDecoPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	transparency: number?,
	matVariant: string?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if matVariant and matVariant ~= "" then
		p.MaterialVariant = matVariant
	end
	if shape then
		p.Shape = shape
	end
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makeDecoWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?,
	matVariant: string?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	if matVariant and matVariant ~= "" then
		w.MaterialVariant = matVariant
	end
	w.Transparency = transparency or 0
	w.Anchored = true
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.CastShadow = false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = parent
	return w
end

local function extractStratumStyles(earthColumn: Instance?): { [string]: StratumVisualStyle }
	local styles: { [string]: StratumVisualStyle } = {}
	for _, s in ipairs(GameConfig.STRATA) do
		local livePart = if earthColumn then earthColumn:FindFirstChild("Stratum_" .. s.id) else nil
		if livePart and livePart:IsA("BasePart") then
			styles[s.id] = {
				color = livePart.Color,
				material = livePart.Material,
				matVariant = livePart.MaterialVariant,
			}
		else
			styles[s.id] = {
				color = s.color,
				material = s.material,
				matVariant = "",
			}
		end
	end
	return styles
end

-- Extends seamless cutaway side wings & deep bottom bedrock using the live EarthColumn's colors/materials
-- so the plunge camera never exposes empty sky/void on the left, right, or bottom.
function DepositVisuals.buildVoidlessBackdrop(parentFolder: Folder, earthColumn: Instance, colX: number)
	local backdrop = Instance.new("Folder")
	backdrop.Name = "VoidlessBackdrop"
	backdrop.Parent = parentFolder

	local orderedLayers: { BasePart } = {}
	local grassCap = earthColumn:FindFirstChild("GrassCap")
	if grassCap and grassCap:IsA("BasePart") then
		table.insert(orderedLayers, grassCap)
	end
	for _, s in ipairs(GameConfig.STRATA) do
		local layerPart = earthColumn:FindFirstChild("Stratum_" .. s.id)
		if layerPart and layerPart:IsA("BasePart") then
			table.insert(orderedLayers, layerPart)
		end
	end
	if #orderedLayers == 0 then
		return
	end

	local wingWidth = 380
	local wingDepth = 60
	local lowestY = math.huge
	local lowestPart = orderedLayers[#orderedLayers]
	local refFrontZ = lowestPart.Position.Z + lowestPart.Size.Z * 0.5

	for _, layerPart in ipairs(orderedLayers) do
		local frontZ = layerPart.Position.Z + layerPart.Size.Z * 0.5
		refFrontZ = frontZ
		local leftEdge = layerPart.Position.X - layerPart.Size.X * 0.5
		local rightEdge = layerPart.Position.X + layerPart.Size.X * 0.5
		local botY = layerPart.Position.Y - layerPart.Size.Y * 0.5
		if botY < lowestY then
			lowestY = botY
			lowestPart = layerPart
		end

		makeDecoPart(
			backdrop,
			"WingL_" .. layerPart.Name,
			Vector3.new(wingWidth, layerPart.Size.Y, wingDepth),
			CFrame.new(leftEdge - wingWidth * 0.5 + 0.5, layerPart.Position.Y, frontZ - wingDepth * 0.5),
			layerPart.Color,
			layerPart.Material,
			nil,
			0,
			layerPart.MaterialVariant
		)
		makeDecoPart(
			backdrop,
			"WingR_" .. layerPart.Name,
			Vector3.new(wingWidth, layerPart.Size.Y, wingDepth),
			CFrame.new(rightEdge + wingWidth * 0.5 - 0.5, layerPart.Position.Y, frontZ - wingDepth * 0.5),
			layerPart.Color,
			layerPart.Material,
			nil,
			0,
			layerPart.MaterialVariant
		)
	end

	-- Extend 3D WedgePart slopes + stepped blocks + shadow undercuts onto the inner 160 studs of both wings
	local wingSpanSteps = 160
	for pairIdx = 1, #orderedLayers - 1 do
		local upperPart = orderedLayers[pairIdx]
		local lowerPart = orderedLayers[pairIdx + 1]
		local isGrassBoundary = upperPart.Name == "GrassCap"
		local shadowColor = lowerPart.Color:Lerp(Color3.new(0, 0, 0), 0.62)

		local upperBotY = upperPart.Position.Y - upperPart.Size.Y * 0.5
		local lowerTopY = lowerPart.Position.Y + lowerPart.Size.Y * 0.5
		local seamY = (upperBotY + lowerTopY) * 0.5
		local frontZ = math.max(
			upperPart.Position.Z + upperPart.Size.Z * 0.5,
			lowerPart.Position.Z + lowerPart.Size.Z * 0.5
		)
		local leftEdge = math.min(
			upperPart.Position.X - upperPart.Size.X * 0.5,
			lowerPart.Position.X - lowerPart.Size.X * 0.5
		)
		local rightEdge = math.max(
			upperPart.Position.X + upperPart.Size.X * 0.5,
			lowerPart.Position.X + lowerPart.Size.X * 0.5
		)

		for sideSign, edgeX in ipairs({ leftEdge, rightEdge }) do
			local dir = if sideSign == 1 then -1 else 1
			local rng = Random.new(5000 + pairIdx * 3571 + sideSign * 131)
			local cursor = 0
			local idx = 0
			while cursor < wingSpanSteps do
				idx += 1
				local stepW = math.min(if isGrassBoundary then rng:NextNumber(8, 15) else rng:NextNumber(12, 24), wingSpanSteps - cursor)
				if stepW < 1 then
					break
				end
				local segX = edgeX + dir * (cursor + stepW * 0.5)
				local zJitter = (idx % 4) * 0.045
				local useSlope = rng:NextNumber() < 0.48
				if rng:NextNumber() < 0.52 then
					local dipH = if isGrassBoundary then rng:NextNumber(2.2, 6.0) else rng:NextNumber(3.8, 12.5)
					if useSlope then
						local yaw = if rng:NextNumber() < 0.5 then math.rad(90) else math.rad(-90)
						makeDecoWedge(
							backdrop,
							"WingSlope",
							Vector3.new(1.5, dipH, stepW + 0.25),
							CFrame.new(segX, seamY - dipH * 0.5, frontZ + 0.16 + zJitter)
								* CFrame.Angles(0, yaw, 0)
								* CFrame.Angles(math.rad(180), 0, 0),
							upperPart.Color,
							upperPart.Material,
							0,
							upperPart.MaterialVariant
						)
					else
						makeDecoPart(
							backdrop,
							"WingStep",
							Vector3.new(stepW + 0.25, dipH, 1.5),
							CFrame.new(segX, seamY - dipH * 0.5, frontZ + 0.16 + zJitter),
							upperPart.Color,
							upperPart.Material,
							nil,
							0,
							upperPart.MaterialVariant
						)
						local sh = if isGrassBoundary then 0.85 else 1.3
						makeDecoPart(
							backdrop,
							"WingShadow",
							Vector3.new(stepW + 0.1, sh, 0.5),
							CFrame.new(segX, seamY - dipH - sh * 0.45, frontZ + 0.08 + zJitter * 0.5),
							shadowColor,
							lowerPart.Material,
							nil,
							0,
							lowerPart.MaterialVariant
						)
					end
				else
					local riseH = if isGrassBoundary then rng:NextNumber(1.4, 3.2) else rng:NextNumber(3.8, 12.5)
					if useSlope then
						local yaw = if rng:NextNumber() < 0.5 then math.rad(90) else math.rad(-90)
						makeDecoWedge(
							backdrop,
							"WingSlope",
							Vector3.new(1.5, riseH, stepW + 0.25),
							CFrame.new(segX, seamY + riseH * 0.5, frontZ + 0.16 + zJitter)
								* CFrame.Angles(0, yaw, 0),
							lowerPart.Color,
							lowerPart.Material,
							0,
							lowerPart.MaterialVariant
						)
					else
						makeDecoPart(
							backdrop,
							"WingStep",
							Vector3.new(stepW + 0.25, riseH, 1.5),
							CFrame.new(segX, seamY + riseH * 0.5, frontZ + 0.16 + zJitter),
							lowerPart.Color,
							lowerPart.Material,
							nil,
							0,
							lowerPart.MaterialVariant
						)
					end
				end
				cursor += stepW
			end
		end
	end

	-- Deep bedrock floor below Earth's Core so looking down at max depth never shows sky
	if lowestY < math.huge then
		makeDecoPart(
			backdrop,
			"CoreBedrockCap",
			Vector3.new(1240, 360, wingDepth),
			CFrame.new(colX, lowestY - 179.5, refFrontZ - wingDepth * 0.5),
			lowestPart.Color,
			lowestPart.Material,
			nil,
			0,
			lowestPart.MaterialVariant
		)
	end
end

-- Generates wide horizontal geological rock bands and recessed cavern cutouts / magma channels per stratum.
local function buildGeologicalWallDepth(
	parent: Instance,
	seed: number,
	stratum: GameConfig.StratumDef,
	style: StratumVisualStyle,
	colX: number,
	wallFaceZ: number
)
	local rng = Random.new(seed * 41 + stratum.order * 6151)
	local topY, bottomY = StratumDeposits.getStratumBounds(stratum.id)
	local usableTop = topY - (if stratum.order == 1 then 18 else 16)
	local usableBot = bottomY + 16
	if usableTop <= usableBot then
		return
	end

	-- 4-6 wide horizontal sedimentary/volcanic striations spanning across the camera width
	local bandCount = math.clamp(math.floor(stratum.visualHeight / 85 + 0.5), 3, 6)
	local bandSpacing = (usableTop - usableBot) / bandCount
	for b = 1, bandCount do
		local yCenter = usableTop - (b - 0.5) * bandSpacing + rng:NextNumber(-bandSpacing * 0.22, bandSpacing * 0.22)
		local bandW = rng:NextNumber(52, 118)
		local bandH = rng:NextNumber(6.5, 14.5)
		local bandX = colX + rng:NextNumber(-70, 70)
		local lighten = rng:NextNumber() < 0.45
		local tintAmt = rng:NextNumber(0.14, 0.24)
		local bandCol = if lighten
			then style.color:Lerp(Color3.new(1, 1, 1), tintAmt * 0.7)
			else style.color:Lerp(Color3.new(0, 0, 0), tintAmt)
		local zPos = wallFaceZ + 0.05 + (b % 3) * 0.02

		makeDecoPart(
			parent,
			"GeoBand_" .. stratum.id .. "_" .. b,
			Vector3.new(bandW, bandH, 0.22),
			CFrame.new(bandX, yCenter, zPos),
			bandCol,
			style.material,
			nil,
			0,
			style.matVariant
		)
		-- Tapered WedgePart ends so the rock band blends organically into the wall
		local taperW = rng:NextNumber(8, 16)
		makeDecoWedge(
			parent,
			"GeoBandTaperL",
			Vector3.new(0.22, bandH, taperW),
			CFrame.new(bandX - bandW * 0.5 - taperW * 0.5, yCenter, zPos) * CFrame.Angles(0, math.rad(90), 0),
			bandCol,
			style.material,
			0,
			style.matVariant
		)
		makeDecoWedge(
			parent,
			"GeoBandTaperR",
			Vector3.new(0.22, bandH, taperW),
			CFrame.new(bandX + bandW * 0.5 + taperW * 0.5, yCenter, zPos) * CFrame.Angles(0, math.rad(-90), 0),
			bandCol,
			style.material,
			0,
			style.matVariant
		)
	end

	-- Recessed dark cavern alcoves (Cavern / DeepSlate) or glowing lava/core veins (Basalt / EarthsCore)
	if stratum.order >= 5 then
		local alcoveCount = rng:NextInteger(2, 3)
		local isMolten = stratum.order >= 7
		local alcoveColor = if stratum.order == 8
			then Color3.fromRGB(255, 224, 96)
			elseif stratum.order == 7 then Color3.fromRGB(255, 92, 24)
			else Color3.fromRGB(14, 15, 20)
		local alcoveMat = if isMolten then Enum.Material.Neon else Enum.Material.Slate
		local overhangCol = style.color:Lerp(Color3.new(0, 0, 0), 0.28)

		for a = 1, alcoveCount do
			local side = if a % 2 == 0 then 1 else -1
			local ax = colX + side * rng:NextNumber(34, 96)
			local ay = rng:NextNumber(usableBot + 10, usableTop - 10)
			local aw = rng:NextNumber(16, 30)
			local ah = rng:NextNumber(6, 12)
			local zA = wallFaceZ + 0.12

			makeDecoPart(
				parent,
				"GeoAlcove_" .. stratum.id .. "_" .. a,
				Vector3.new(aw, ah, 0.24),
				CFrame.new(ax, ay, zA),
				alcoveColor,
				alcoveMat
			)
			-- Overhanging sloped rock lip framing the alcove
			makeDecoWedge(
				parent,
				"AlcoveLipTop",
				Vector3.new(0.75, ah * 0.45, aw * 0.9),
				CFrame.new(ax, ay + ah * 0.48, zA + 0.18) * CFrame.Angles(0, math.rad(if side > 0 then 90 else -90), 0) * CFrame.Angles(math.rad(180), 0, 0),
				overhangCol,
				style.material,
				0,
				style.matVariant
			)
		end
	end
end

local function buildSceneryPiece(parent: Instance, sc: StratumDeposits.SpawnedScenery, colX: number, wallFaceZ: number, idx: number)
	local x = colX + sc.relX
	local y = sc.worldY
	local rot = math.rad(sc.rotDeg)
	local zOffset = 0.16 + (idx % 4) * 0.04

	if sc.style == "Root" then
		makeDecoPart(
			parent,
			"SceneryRoot",
			Vector3.new(sc.width, sc.height, 0.55),
			CFrame.new(x, y, wallFaceZ + zOffset) * CFrame.Angles(0, 0, rot),
			sc.color,
			sc.material
		)
		makeDecoPart(
			parent,
			"SceneryRootBranchA",
			Vector3.new(sc.width * 0.72, sc.height * 0.48, 0.48),
			CFrame.new(x + sc.width * 1.3, y - sc.height * 0.20, wallFaceZ + zOffset + 0.03) * CFrame.Angles(0, 0, rot + math.rad(30)),
			sc.color,
			sc.material
		)
		makeDecoPart(
			parent,
			"SceneryRootBranchB",
			Vector3.new(sc.width * 0.62, sc.height * 0.40, 0.44),
			CFrame.new(x - sc.width * 1.1, y - sc.height * 0.12, wallFaceZ + zOffset + 0.03) * CFrame.Angles(0, 0, rot - math.rad(28)),
			sc.color,
			sc.material
		)
	elseif sc.style == "Pebble" then
		makeDecoPart(
			parent,
			"SceneryPebbleA",
			Vector3.new(sc.width, sc.height, 0.72),
			CFrame.new(x, y, wallFaceZ + zOffset + 0.06) * CFrame.Angles(0, 0, rot),
			sc.color,
			sc.material
		)
		makeDecoPart(
			parent,
			"SceneryPebbleB",
			Vector3.new(sc.width * 0.68, sc.height * 0.68, 0.64),
			CFrame.new(x + sc.width * 0.54, y - sc.height * 0.24, wallFaceZ + zOffset + 0.09) * CFrame.Angles(0, 0, -rot),
			sc.color:Lerp(Color3.new(0, 0, 0), 0.15),
			sc.material
		)
	elseif sc.style == "Crack" or sc.style == "CaveCrack" then
		makeDecoPart(
			parent,
			"SceneryCrackA",
			Vector3.new(sc.width, sc.height, 0.34),
			CFrame.new(x, y, wallFaceZ + zOffset) * CFrame.Angles(0, 0, rot),
			sc.color,
			sc.material
		)
		makeDecoPart(
			parent,
			"SceneryCrackB",
			Vector3.new(sc.width * 0.85, sc.height * 0.58, 0.30),
			CFrame.new(x + sc.width * 0.75, y - sc.height * 0.36, wallFaceZ + zOffset + 0.02) * CFrame.Angles(0, 0, rot - math.rad(28)),
			sc.color,
			sc.material
		)
	elseif sc.style == "EmberCrack" or sc.style == "CorePulse" then
		makeDecoPart(
			parent,
			"SceneryEmberA",
			Vector3.new(sc.width, sc.height, 0.40),
			CFrame.new(x, y, wallFaceZ + zOffset) * CFrame.Angles(0, 0, rot),
			sc.color,
			sc.material
		)
		makeDecoPart(
			parent,
			"SceneryEmberB",
			Vector3.new(sc.width * 0.65, sc.height * 0.82, 0.36),
			CFrame.new(x + sc.width * 0.52, y - sc.height * 0.32, wallFaceZ + zOffset + 0.03) * CFrame.Angles(0, 0, rot + math.rad(24)),
			sc.color,
			sc.material
		)
	else
		makeDecoPart(
			parent,
			"SceneryStreakA",
			Vector3.new(sc.width, sc.height, 0.44),
			CFrame.new(x, y, wallFaceZ + zOffset) * CFrame.Angles(0, 0, rot),
			sc.color,
			sc.material
		)
	end
end

-- Builds a stratum-matched recessed rocky crevice (dark pocket interior + angled WedgePart stone lips)
local function buildStratumCrevice(
	container: Folder,
	style: StratumVisualStyle,
	worldX: number,
	worldY: number,
	wallFaceZ: number,
	radius: number
)
	local pocketCol = style.color:Lerp(Color3.new(0, 0, 0), 0.58)
	local lipCol = style.color:Lerp(Color3.new(0, 0, 0), 0.16)

	makeDecoPart(
		container,
		"CreviceInterior",
		Vector3.new(radius * 2.1, radius * 1.75, 0.28),
		CFrame.new(worldX, worldY, wallFaceZ + 0.14) * CFrame.Angles(0, 0, math.rad(7)),
		pocketCol,
		Enum.Material.Slate
	)
	-- Angled stone lips framing the crevice so the deposit looks buried inside fractured rock
	makeDecoWedge(
		container,
		"CreviceLipTop",
		Vector3.new(radius * 0.48, radius * 0.55, radius * 1.9),
		CFrame.new(worldX - radius * 0.08, worldY + radius * 0.85, wallFaceZ + 0.42)
			* CFrame.Angles(0, math.rad(90), 0)
			* CFrame.Angles(math.rad(180), 0, 0),
		lipCol,
		style.material,
		0,
		style.matVariant
	)
	makeDecoWedge(
		container,
		"CreviceLipBot",
		Vector3.new(radius * 0.52, radius * 0.55, radius * 1.95),
		CFrame.new(worldX + radius * 0.10, worldY - radius * 0.85, wallFaceZ + 0.44)
			* CFrame.Angles(0, math.rad(-90), 0),
		style.color,
		style.material,
		0,
		style.matVariant
	)
	makeDecoWedge(
		container,
		"CreviceLipSide",
		Vector3.new(radius * 0.46, radius * 1.15, radius * 0.65),
		CFrame.new(worldX - radius * 1.02, worldY - radius * 0.05, wallFaceZ + 0.36)
			* CFrame.Angles(0, math.rad(90), 0),
		lipCol,
		style.material,
		0,
		style.matVariant
	)
end

local function attachWallLightAndShimmer(
	container: Folder,
	origin: Vector3,
	lightColor: Color3,
	accentColor: Color3,
	isJackpot: boolean,
	isHitTarget: boolean,
	autoMode: boolean
)
	local anchor = makeDecoPart(
		container,
		"LightAnchor",
		Vector3.new(0.4, 0.4, 0.4),
		CFrame.new(origin + Vector3.new(0, 0, 2.2)),
		lightColor,
		Enum.Material.SmoothPlastic,
		nil,
		1
	)

	if isHitTarget or isJackpot then
		local pl = Instance.new("PointLight")
		pl.Color = lightColor
		pl.Brightness = if isJackpot then 2.6 else 1.6
		pl.Range = if isJackpot then 34 else 22
		pl.Shadows = false
		pl.Parent = anchor
	end

	if not autoMode or isJackpot then
		local pe = Instance.new("ParticleEmitter")
		pe.Rate = if isJackpot then 16 else 6
		pe.Speed = NumberRange.new(2, 6)
		pe.Lifetime = NumberRange.new(0.45, 0.90)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if isJackpot then 0.95 else 0.55),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.LightEmission = 0.85
		pe.Color = ColorSequence.new(accentColor, Color3.new(1, 1, 1))
		pe.Parent = anchor
	end

	-- Jackpot target telegraph: glowing golden halo + floating approach beacon
	if isJackpot and isHitTarget then
		local goldCol = Color3.fromRGB(255, 224, 72)
		local haloR = 5.4
		for i = 1, 6 do
			local ang = (i - 1) * (math.pi * 2 / 6)
			local segCF = CFrame.new(origin.X + math.cos(ang) * haloR, origin.Y + math.sin(ang) * haloR, origin.Z + 0.15)
				* CFrame.Angles(0, 0, ang + math.pi * 0.5)
			makeDecoPart(container, "JackpotHalo_" .. i, Vector3.new(3.6, 0.34, 0.34), segCF, goldCol, Enum.Material.Neon, nil, 0.18)
		end

		local bb = Instance.new("BillboardGui")
		bb.Name = "JackpotBeacon"
		bb.Size = UDim2.fromOffset(210, 34)
		bb.StudsOffset = Vector3.new(0, 6.2, 1.5)
		bb.MaxDistance = 240
		bb.AlwaysOnTop = false
		bb.Parent = anchor

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextColor3 = goldCol
		lbl.TextScaled = true
		lbl.Text = "★ JACKPOT VEIN ★"
		lbl.Parent = bb

		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = Color3.new(0, 0, 0)
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		st.Parent = lbl
	end
end

local function buildDepositContainer(
	parent: Instance,
	def: StratumDeposits.DepositDef,
	stratumStyle: StratumVisualStyle,
	worldX: number,
	worldY: number,
	wallFaceZ: number,
	scale: number,
	bitScale: number,
	isJackpot: boolean,
	isHitTarget: boolean,
	autoMode: boolean
): Folder
	local container = Instance.new("Folder")
	container.Name = "Deposit_" .. def.id
	container.Parent = parent

	local jackpotMult = if isJackpot then StratumDeposits.JACKPOT_SCALE_MULT else 1.0
	local bitBoost = 1.0 + math.clamp(bitScale - 1, 0, 0.6) * 0.35
	local creviceRadius = (if isHitTarget then 3.5 else 3.0) * scale * bitBoost * (if isJackpot then 1.32 else 1.0)

	buildStratumCrevice(container, stratumStyle, worldX, worldY, wallFaceZ, creviceRadius)

	local usedFindModel = false
	if def.modelFindId and GameConfig.FindsById[def.modelFindId] then
		local mutId = def.modelMutationId or (if isJackpot then "Golden" else "Normal")
		local okBuild, builtModel = pcall(function()
			return ModelFactory.buildFindModel(def.modelFindId :: string, mutId, CFrame.new(), "Normal")
		end)
		if okBuild and builtModel and builtModel:IsA("Model") then
			local root = builtModel:FindFirstChild("Root")
			if root and root:IsA("BasePart") then
				root.Transparency = 1
			end
			for _, desc in ipairs(builtModel:GetDescendants()) do
				if desc:IsA("BasePart") then
					desc.Anchored = true
					desc.CanCollide = false
					desc.CanTouch = false
					desc.CanQuery = false
					desc.CastShadow = false
				elseif desc:IsA("ProximityPrompt") or desc:IsA("BillboardGui") then
					desc:Destroy()
				end
			end

			local ext = builtModel:GetExtentsSize()
			local maxDim = math.max(0.5, ext.X, ext.Y, ext.Z)
			local targetSpan = (if isJackpot then 10.6 else 6.8) * scale * bitBoost * (if isHitTarget then 1.08 else 0.92)
			local scaleFactor = math.clamp(targetSpan / maxDim, 0.35, 4.5)
			builtModel:ScaleTo(builtModel:GetScale() * scaleFactor)

			local tiltYaw = ((math.floor(math.abs(worldX * 7 + worldY)) % 5) - 2) * 14
			local tiltRoll = ((math.floor(math.abs(worldY * 3)) % 5) - 2) * 11
			builtModel:PivotTo(
				CFrame.new(worldX, worldY, wallFaceZ + (if isJackpot then 1.15 else 0.85))
					* CFrame.Angles(math.rad(-14), math.rad(tiltYaw), math.rad(tiltRoll))
			)
			builtModel.Parent = container
			usedFindModel = true
		end
	end

	if not usedFindModel then
		local baseZ = wallFaceZ + (if isHitTarget then 0.72 else 0.50)
		local s = scale * (2.35 + math.clamp(bitScale - 1, 0, 0.6) * 0.6) * jackpotMult * (if isHitTarget then 1.06 else 0.92)
		local darkMatrix = stratumStyle.color:Lerp(Color3.new(0, 0, 0), 0.55)

		local function add(name: string, size: Vector3, offset: Vector3, rotDeg: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
			local cf = CFrame.new(worldX + offset.X, worldY + offset.Y, baseZ + offset.Z)
				* CFrame.Angles(math.rad(rotDeg.X), math.rad(rotDeg.Y), math.rad(rotDeg.Z))
			makeDecoPart(container, name, size, cf, color, mat, shape)
		end
		local function addWedge(name: string, size: Vector3, offset: Vector3, rotDeg: Vector3, color: Color3, mat: Enum.Material)
			local cf = CFrame.new(worldX + offset.X, worldY + offset.Y, baseZ + offset.Z)
				* CFrame.Angles(math.rad(rotDeg.X), math.rad(rotDeg.Y), math.rad(rotDeg.Z))
			makeDecoWedge(container, name, size, cf, color, mat)
		end

		if def.style == "CrystalCluster" or def.style == "CoreShard" then
			local spireSpecs = {
				{ 0, 0.25, 0.24, 2, 0.88, 2.30, def.color, def.accentColor },
				{ -0.78, -0.05, 0.16, 24, 0.70, 1.80, def.accentColor, def.color },
				{ 0.80, -0.10, 0.16, -26, 0.68, 1.72, def.color, def.accentColor },
				{ -1.36, -0.42, 0.10, 44, 0.52, 1.22, def.color, def.accentColor },
				{ 1.38, -0.45, 0.10, -46, 0.50, 1.18, def.accentColor, def.color },
			}
			for i, sp in ipairs(spireSpecs) do
				local ox, oy, oz, rz, w, h, col, tipCol = sp[1] * s, sp[2] * s, sp[3] * s, sp[4], sp[5] * s, sp[6] * s, sp[7], sp[8]
				add("Spire_" .. i, Vector3.new(w, h, w), Vector3.new(ox, oy, oz), Vector3.new(0, 0, rz), col, def.material)
				local radZ = math.rad(rz)
				local tipH = w * 0.95
				local dist = h * 0.5 + tipH * 0.5
				addWedge("SpireTip_" .. i, Vector3.new(w, tipH, w), Vector3.new(ox - math.sin(radZ) * dist, oy + math.cos(radZ) * dist, oz + 0.02), Vector3.new(0, 0, rz), tipCol, def.material)
			end
		elseif def.style == "MushroomCluster" then
			local stemCol = Color3.fromRGB(235, 230, 218)
			add("StemC", Vector3.new(0.58 * s, 1.60 * s, 0.58 * s), Vector3.new(0, -0.35 * s, 0.14 * s), Vector3.new(0, 0, 4), stemCol, Enum.Material.SmoothPlastic)
			add("CapC", Vector3.new(2.20 * s, 0.92 * s, 0.92 * s), Vector3.new(-0.05 * s, 0.56 * s, 0.22 * s), Vector3.new(0, 0, 4), def.color, def.material)
			add("StemL", Vector3.new(0.42 * s, 1.10 * s, 0.42 * s), Vector3.new(-1.02 * s, -0.50 * s, 0.10 * s), Vector3.new(0, 0, 20), stemCol, Enum.Material.SmoothPlastic)
			add("CapL", Vector3.new(1.42 * s, 0.65 * s, 0.72 * s), Vector3.new(-1.18 * s, 0.12 * s, 0.16 * s), Vector3.new(0, 0, 20), def.accentColor, def.material)
			add("StemR", Vector3.new(0.40 * s, 1.00 * s, 0.40 * s), Vector3.new(1.02 * s, -0.55 * s, 0.10 * s), Vector3.new(0, 0, -22), stemCol, Enum.Material.SmoothPlastic)
			add("CapR", Vector3.new(1.32 * s, 0.60 * s, 0.70 * s), Vector3.new(1.18 * s, 0.02 * s, 0.16 * s), Vector3.new(0, 0, -22), def.color, def.material)
		elseif def.style == "AmberNode" then
			add("AmberCore", Vector3.new(2.45 * s, 2.65 * s, 1.08 * s), Vector3.new(0, 0, 0.18 * s), Vector3.new(0, 0, 12), def.color, def.material, Enum.PartType.Ball)
			add("AmberFacet", Vector3.new(1.50 * s, 1.80 * s, 0.98 * s), Vector3.new(-0.35 * s, 0.20 * s, 0.24 * s), Vector3.new(14, 10, 24), def.accentColor, def.material)
			add("BugCore", Vector3.new(0.62 * s, 0.92 * s, 1.18 * s), Vector3.new(0, 0.05 * s, 0.30 * s), Vector3.new(0, 0, -18), darkMatrix, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		elseif def.style == "CoinCache" then
			add("ChestBody", Vector3.new(2.8 * s, 1.7 * s, 0.92 * s), Vector3.new(0, -0.32 * s, 0.12 * s), Vector3.new(0, 0, 0), def.color, def.material)
			add("ChestBand", Vector3.new(2.95 * s, 0.30 * s, 1.02 * s), Vector3.new(0, -0.22 * s, 0.18 * s), Vector3.new(0, 0, 0), def.accentColor, Enum.Material.Metal)
			for cIdx, co in ipairs({ { -0.9, 0.55 }, { -0.3, 0.72 }, { 0.34, 0.68 }, { 0.92, 0.50 }, { 0, 1.12 } }) do
				add("Coin_" .. cIdx, Vector3.new(0.84 * s, 0.84 * s, 0.92 * s), Vector3.new(co[1] * s, co[2] * s, 0.24 * s), Vector3.new(90, 0, 0), def.accentColor, Enum.Material.Neon, Enum.PartType.Cylinder)
			end
		elseif def.style == "MagmaPocket" or def.style == "GasPocket" or def.style == "VoidRift" then
			add("Cavity", Vector3.new(3.3 * s, 2.4 * s, 0.65 * s), Vector3.new(0, 0, 0.10 * s), Vector3.new(0, 0, -10), def.color, def.material)
			add("CoreOrb", Vector3.new(1.75 * s, 1.55 * s, 0.92 * s), Vector3.new(0, 0, 0.22 * s), Vector3.new(0, 0, 14), def.accentColor, Enum.Material.Neon, Enum.PartType.Ball)
			add("Fissure1", Vector3.new(3.8 * s, 0.40 * s, 0.94 * s), Vector3.new(0, 0, 0.26 * s), Vector3.new(0, 0, 22), def.accentColor, Enum.Material.Neon)
			add("Fissure2", Vector3.new(3.4 * s, 0.34 * s, 0.94 * s), Vector3.new(0, 0, 0.26 * s), Vector3.new(0, 0, -34), def.accentColor, Enum.Material.Neon)
			add("Fissure3", Vector3.new(0.36 * s, 2.8 * s, 0.92 * s), Vector3.new(0.1 * s, 0, 0.25 * s), Vector3.new(0, 0, 8), Color3.new(1, 1, 1), Enum.Material.Neon)
		else
			-- OreVein: fractured stratum-matched boulder studded with protruding metallic nuggets & facet wedges
			add("NuggetA", Vector3.new(1.38 * s, 1.28 * s, 0.98 * s), Vector3.new(-0.75 * s, 0.40 * s, 0.22 * s), Vector3.new(14, 18, -16), def.color, def.material)
			add("NuggetB", Vector3.new(1.26 * s, 1.18 * s, 0.98 * s), Vector3.new(0.74 * s, -0.34 * s, 0.22 * s), Vector3.new(-10, -14, 22), def.accentColor, def.material)
			add("NuggetC", Vector3.new(1.06 * s, 1.06 * s, 1.02 * s), Vector3.new(0.14 * s, 0.56 * s, 0.26 * s), Vector3.new(20, -10, 12), def.accentColor, def.material)
			add("NuggetD", Vector3.new(0.96 * s, 0.92 * s, 0.95 * s), Vector3.new(-0.54 * s, -0.56 * s, 0.20 * s), Vector3.new(-18, 14, -24), def.color, def.material)
			addWedge("OreFacet", Vector3.new(1.0 * s, 1.18 * s, 0.92 * s), Vector3.new(0.96 * s, 0.46 * s, 0.24 * s), Vector3.new(0, 0, -32), def.color, def.material)
		end
	end

	-- Real PointLight wall glow + subtle shimmer particles on glowing veins & all Jackpots
	if def.glows == true or isJackpot then
		local lightCol = if isJackpot then Color3.fromRGB(255, 224, 92) else def.accentColor
		attachWallLightAndShimmer(
			container,
			Vector3.new(worldX, worldY, wallFaceZ + 0.8),
			lightCol,
			def.accentColor,
			isJackpot,
			isHitTarget,
			autoMode
		)
	end

	return container
end

local function playDepositHitSfx(kind: StratumDeposits.BonusKind, comboCount: number, isJackpot: boolean, autoMode: boolean)
	local pitchLift = math.min(0.60, math.max(0, comboCount - 1) * 0.06)
	local s = Instance.new("Sound")
	s.Name = "DepositHitSfx"
	s.Volume = if autoMode then 0.28 else (if isJackpot then 0.68 else 0.52)
	if kind == "Luck" then
		s.SoundId = SFX_CHIME
		s.PlaybackSpeed = 1.02 + pitchLift
	elseif kind == "Mutation" then
		s.SoundId = SFX_MUTATION
		s.PlaybackSpeed = 0.98 + pitchLift
	elseif kind == "Size" or kind == "Cash" then
		s.SoundId = SFX_BLING
		s.PlaybackSpeed = 1.00 + pitchLift
	elseif kind == "Depth" then
		s.SoundId = SFX_SHATTER
		s.PlaybackSpeed = 0.92 + pitchLift * 0.5
	else
		s.SoundId = SFX_CRACK
		s.PlaybackSpeed = 1.02 + pitchLift * 0.8
	end
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		if s.Parent then
			s:Destroy()
		end
	end)
	task.delay(1.8, function()
		if s.Parent then
			s:Destroy()
		end
	end)

	-- Layered golden bling on Jackpot strikes
	if isJackpot and not autoMode then
		local jb = Instance.new("Sound")
		jb.Name = "JackpotBlingSfx"
		jb.SoundId = SFX_BLING
		jb.Volume = 0.56
		jb.PlaybackSpeed = 1.18 + pitchLift * 0.4
		jb.Parent = SoundService
		jb:Play()
		jb.Ended:Connect(function()
			if jb.Parent then
				jb:Destroy()
			end
		end)
		task.delay(1.8, function()
			if jb.Parent then
				jb:Destroy()
			end
		end)
	end
end

function DepositVisuals.createPlungeField(
	parentFolder: Folder,
	seed: number?,
	colX: number,
	wallFaceZ: number,
	targetDepth: number,
	bitScale: number,
	serverHits: { StratumDeposits.ResolvedHit }?,
	autoMode: boolean?,
	earthColumn: Instance?
)
	local fieldFolder = Instance.new("Folder")
	fieldFolder.Name = "PlungeDepositField"
	fieldFolder.Parent = parentFolder

	local geoFolder = Instance.new("Folder")
	geoFolder.Name = "GeologicalStriations"
	geoFolder.Parent = fieldFolder

	local sceneryFolder = Instance.new("Folder")
	sceneryFolder.Name = "AmbientScenery"
	sceneryFolder.Parent = fieldFolder

	local flankFolder = Instance.new("Folder")
	flankFolder.Name = "FlankingDeposits"
	flankFolder.Parent = fieldFolder

	local targetFolder = Instance.new("Folder")
	targetFolder.Name = "TargetDeposits"
	targetFolder.Parent = fieldFolder

	local stratumStyles = extractStratumStyles(earthColumn)
	local activeNodes: { ActiveDepositNode } = {}
	local shards: { ShatterShard } = {}
	local rings: { ShockwaveRing } = {}
	local popups: { FloatingPopup } = {}
	local comboCount = 0

	if type(seed) == "number" and seed > 0 then
		local deepestOrder = DrillMath.getDeepestStratum(targetDepth).order
		local maxRenderOrder = math.min(#GameConfig.STRATA, deepestOrder + 1)

		for i = 1, maxRenderOrder do
			local stratum = GameConfig.STRATA[i]
			local style = stratumStyles[stratum.id] or {
				color = stratum.color,
				material = stratum.material,
				matVariant = "",
			}

			buildGeologicalWallDepth(geoFolder, seed, stratum, style, colX, wallFaceZ)

			local scList = StratumDeposits.generateStratumScenery(seed, stratum)
			for idx, sc in ipairs(scList) do
				buildSceneryPiece(sceneryFolder, sc, colX, wallFaceZ, idx)
			end

			local depGen = StratumDeposits.generateStratumDeposits(seed, stratum, bitScale)
			for _, fDep in ipairs(depGen.flanking) do
				local def = StratumDeposits.DepositsById[fDep.defId]
				if def then
					buildDepositContainer(
						flankFolder,
						def,
						style,
						colX + fDep.relX,
						fDep.worldY,
						wallFaceZ,
						fDep.scale,
						bitScale,
						fDep.isJackpot == true,
						false,
						autoMode == true
					)
				end
			end
		end
	end

	if type(serverHits) == "table" then
		for _, hit in ipairs(serverHits) do
			local def = StratumDeposits.DepositsById[hit.defId]
			if def then
				local style = stratumStyles[def.stratumId] or {
					color = GameConfig.STRATA[1].color,
					material = GameConfig.STRATA[1].material,
					matVariant = "",
				}
				local isJackpot = hit.isJackpot == true
				local container = buildDepositContainer(
					targetFolder,
					def,
					style,
					colX + hit.relX,
					hit.worldY,
					wallFaceZ,
					hit.scale,
					bitScale,
					isJackpot,
					true,
					autoMode == true
				)
				table.insert(activeNodes, {
					hit = hit,
					container = container,
					origin = Vector3.new(colX + hit.relX, hit.worldY, wallFaceZ + 0.95),
					color = Color3.fromRGB(hit.color[1] or 255, hit.color[2] or 255, hit.color[3] or 255),
					accentColor = def.accentColor,
					material = def.material,
					isJackpot = isJackpot,
					triggered = false,
				})
			end
		end
	end

	local function spawnHitExplosion(node: ActiveDepositNode, currentCombo: number)
		if node.container.Parent then
			node.container:Destroy()
		end

		-- Expanding radial shockwave ring flat against the cutaway wall
		local ringParts: { Part } = {}
		local ringCol = if node.isJackpot then Color3.fromRGB(255, 224, 72) else node.color
		local barCount = 6
		for b = 1, barCount do
			local barLen = if node.isJackpot then 4.2 else 2.8
			local barThick = if node.isJackpot then 0.58 else 0.40
			local rp = makeDecoPart(
				fieldFolder,
				"HitShockBar_" .. b,
				Vector3.new(barLen, barThick, barThick),
				CFrame.new(node.origin),
				ringCol,
				Enum.Material.Neon
			)
			table.insert(ringParts, rp)
		end
		table.insert(rings, {
			parts = ringParts,
			origin = node.origin + Vector3.new(0, 0, 0.4),
			maxRadius = if node.isJackpot then 17.5 else 11.5,
			age = 0,
			life = if node.isJackpot then 0.44 else 0.36,
		})

		-- Meaty ballistic shatter chunks
		local shardCount = if autoMode then 6 elseif node.isJackpot then 16 else 10
		for i = 1, shardCount do
			local sz = (if node.isJackpot then 1.35 else 1.1) + math.random() * 1.05
			local baseSize = Vector3.new(sz, sz * (0.7 + math.random() * 0.5), sz * 0.85)
			local col = if i % 2 == 0 then node.accentColor else node.color
			local mat = if i % 3 == 0 then Enum.Material.Neon else node.material
			local sp = makeDecoPart(fieldFolder, "DepositShard", baseSize, CFrame.new(node.origin), col, mat)
			local sideSign = if i % 2 == 0 then 1 else -1
			local spdMult = if node.isJackpot then 1.35 else 1.0
			local vx = sideSign * (11 + math.random() * 18) * spdMult
			local vy = (12 + math.random() * 20) * spdMult
			local vz = (8 + math.random() * 14) * spdMult
			table.insert(shards, {
				part = sp,
				pos = node.origin,
				vel = Vector3.new(vx, vy, vz),
				rot = Vector3.new(math.random() * 6, math.random() * 6, math.random() * 6),
				spin = Vector3.new((math.random() - 0.5) * 16, (math.random() - 0.5) * 16, (math.random() - 0.5) * 16),
				baseSize = baseSize,
				age = 0,
				life = 0.56 + math.random() * 0.24,
			})
		end

		-- Staggered 2-line floating bonus popup so consecutive hits never overlap
		local xStagger = if currentCombo % 2 == 0 then 6.5 else -6.5
		local popPart = makeDecoPart(
			fieldFolder,
			"BonusPopup",
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(node.origin + Vector3.new(xStagger, 2.2, 2.4)),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic,
			nil,
			1
		)
		local bb = Instance.new("BillboardGui")
		bb.Size = if node.isJackpot then UDim2.fromOffset(330, 76) else UDim2.fromOffset(290, 68)
		bb.AlwaysOnTop = true
		bb.Parent = popPart

		local lbl = Instance.new("TextLabel")
		lbl.Name = "BonusValue"
		lbl.Size = UDim2.fromScale(1, 0.62)
		lbl.Position = UDim2.fromScale(0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextColor3 = if node.isJackpot then Color3.fromRGB(255, 232, 76) else node.color
		lbl.TextScaled = true
		lbl.Text = node.hit.popupText
		lbl.Parent = bb

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = if node.isJackpot then 4.0 else 3.5
		stroke.Color = Color3.new(0, 0, 0)
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		stroke.Parent = lbl

		local subLabel = Instance.new("TextLabel")
		subLabel.Name = "DepositName"
		subLabel.Size = UDim2.fromScale(1, 0.38)
		subLabel.Position = UDim2.fromScale(0, 0.62)
		subLabel.BackgroundTransparency = 1
		subLabel.Font = Enum.Font.GothamBlack
		subLabel.TextColor3 = Color3.new(1, 1, 1)
		subLabel.TextScaled = true
		subLabel.Text = if node.isJackpot then ("★ JACKPOT • " .. string.upper(node.hit.name)) else string.upper(node.hit.name)
		subLabel.Parent = bb

		local subStroke = Instance.new("UIStroke")
		subStroke.Thickness = 2.6
		subStroke.Color = Color3.new(0, 0, 0)
		subStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		subStroke.Parent = subLabel

		table.insert(popups, {
			part = popPart,
			label = lbl,
			stroke = stroke,
			subLabel = subLabel,
			subStroke = subStroke,
			startPos = popPart.Position,
			age = 0,
			life = if node.isJackpot then 1.40 else 1.18,
		})
	end

	return {
		update = function(curTipY: number, dt: number, onHit: ((hit: StratumDeposits.ResolvedHit, comboCount: number) -> ())?, fxTimeScale: number?)
			for _, node in ipairs(activeNodes) do
				local triggerReach = (if node.isJackpot then 6.2 else 4.5) * node.hit.scale
				if not node.triggered and curTipY <= node.hit.worldY + triggerReach then
					node.triggered = true
					comboCount += 1
					spawnHitExplosion(node, comboCount)
					playDepositHitSfx(node.hit.bonusKind, comboCount, node.isJackpot, autoMode == true)
					if onHit then
						onHit(node.hit, comboCount)
					end
				end
			end

			local ts = math.clamp(fxTimeScale or 1, 0.14, 1)
			local vfxDt = dt * ts
			local popDt = dt * (0.45 + 0.55 * ts)

			for i = #rings, 1, -1 do
				local r = rings[i]
				r.age += vfxDt
				if r.age >= r.life then
					for _, p in ipairs(r.parts) do
						if p.Parent then
							p:Destroy()
						end
					end
					table.remove(rings, i)
				else
					local f = r.age / r.life
					local ease = 1 - (1 - f) ^ 2
					local rad = 2.0 + ease * r.maxRadius
					local barCount = #r.parts
					for idx, p in ipairs(r.parts) do
						local ang = (idx - 1) * (math.pi * 2 / barCount) + f * 0.55
						p.Transparency = math.clamp(f ^ 0.9, 0, 1)
						p.CFrame = CFrame.new(r.origin.X + math.cos(ang) * rad, r.origin.Y + math.sin(ang) * rad, r.origin.Z)
							* CFrame.Angles(0, 0, ang + math.pi * 0.5)
					end
				end
			end

			for i = #shards, 1, -1 do
				local c = shards[i]
				c.age += vfxDt
				if c.age >= c.life then
					if c.part.Parent then
						c.part:Destroy()
					end
					table.remove(shards, i)
				else
					c.vel = Vector3.new(c.vel.X, c.vel.Y - 78 * vfxDt, c.vel.Z)
					c.pos += c.vel * vfxDt
					c.rot += c.spin * vfxDt
					local f = c.age / c.life
					c.part.Size = c.baseSize * math.max(0.2, 1 - f * 0.7)
					c.part.Transparency = math.clamp((f - 0.5) / 0.5, 0, 1)
					c.part.CFrame = CFrame.new(c.pos) * CFrame.Angles(c.rot.X, c.rot.Y, c.rot.Z)
				end
			end

			for i = #popups, 1, -1 do
				local pop = popups[i]
				pop.age += popDt
				if pop.age >= pop.life then
					if pop.part.Parent then
						pop.part:Destroy()
					end
					table.remove(popups, i)
				else
					local f = pop.age / pop.life
					local easeUp = 1 - (1 - f) ^ 2
					pop.part.CFrame = CFrame.new(pop.startPos + Vector3.new(0, easeUp * 12.5, 0))
					local fade = math.clamp((f - 0.58) / 0.42, 0, 1)
					pop.label.TextTransparency = fade
					pop.stroke.Transparency = fade
					pop.subLabel.TextTransparency = fade
					pop.subStroke.Transparency = fade
				end
			end
		end,
	}
end

-- Lightweight camera-following ambient atmosphere particles that shift smoothly per stratum
function DepositVisuals.createAtmosphereController(parentFolder: Folder, colX: number, frontZ: number, autoMode: boolean?)
	local host = makeDecoPart(
		parentFolder,
		"PlungeAtmoHost",
		Vector3.new(96, 24, 16),
		CFrame.new(colX, GameConfig.TOTAL_COLUMN_HEIGHT - 20, frontZ + 12),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		nil,
		1
	)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "LayerAtmosphere"
	emitter.Rate = if autoMode then 10 else 24
	emitter.Speed = NumberRange.new(1.5, 4.5)
	emitter.Lifetime = NumberRange.new(1.2, 2.4)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.4, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.35, 0.22),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = host

	local lastOrder = -1
	return {
		update = function(camY: number, stratumOrder: number)
			host.CFrame = CFrame.new(colX, camY, frontZ + 14)
			if stratumOrder ~= lastOrder then
				lastOrder = stratumOrder
				if stratumOrder <= 2 then
					-- Topsoil / Shale: warm drifting earth dust motes
					emitter.Color = ColorSequence.new(Color3.fromRGB(224, 196, 152), Color3.fromRGB(165, 128, 92))
					emitter.LightEmission = 0.1
					emitter.Acceleration = Vector3.new(0, -1.5, 0)
					emitter.Rate = if autoMode then 8 else 18
				elseif stratumOrder <= 4 then
					-- Sandstone / Quartz: sunlit mineral & crystal flecks
					emitter.Color = ColorSequence.new(Color3.fromRGB(255, 224, 160), Color3.fromRGB(255, 160, 205))
					emitter.LightEmission = 0.65
					emitter.Acceleration = Vector3.new(0, 1.5, 0)
					emitter.Rate = if autoMode then 10 else 22
				elseif stratumOrder <= 6 then
					-- Cavern / Deep Slate: drifting bioluminescent emerald & sapphire spores
					emitter.Color = ColorSequence.new(Color3.fromRGB(85, 245, 175), Color3.fromRGB(100, 185, 255))
					emitter.LightEmission = 0.85
					emitter.Acceleration = Vector3.new(0, 2.5, 0)
					emitter.Rate = if autoMode then 12 else 28
				elseif stratumOrder == 7 then
					-- Volcanic Basalt / Molten Mantle: rising glowing orange-red embers
					emitter.Color = ColorSequence.new(Color3.fromRGB(255, 185, 55), Color3.fromRGB(255, 68, 25))
					emitter.LightEmission = 1.0
					emitter.Acceleration = Vector3.new(0, 14, 0)
					emitter.Rate = if autoMode then 14 else 36
				else
					-- Earth's Core: radiant golden & violet primordial sparks
					emitter.Color = ColorSequence.new(Color3.fromRGB(255, 238, 110), Color3.fromRGB(205, 95, 255))
					emitter.LightEmission = 1.0
					emitter.Acceleration = Vector3.new(0, 18, 0)
					emitter.Rate = if autoMode then 16 else 42
				end
			end
		end,
	}
end

return DepositVisuals
