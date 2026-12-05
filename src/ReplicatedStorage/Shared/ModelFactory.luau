--!strict
-- Procedural 3D model builders & Studio AI mesh template loader for Drill Bits,
-- Fossils, Crystals, and Relics.

local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(script.Parent.GameConfig)

local ModelFactory = {}

export type DrillBitBuildOptions = {
	previewMode: boolean?,
	includeVfx: boolean?,
}

local function getTierMaterial(variantName: string, fallback: Enum.Material): (Enum.Material, string)
	local mv = MaterialService:FindFirstChild(variantName)
	if mv and mv:IsA("MaterialVariant") then
		return mv.BaseMaterial, mv.Name
	end
	return fallback, ""
end

local function colorDistSq(a: Color3, b: Color3): number
	local dr = a.R - b.R
	local dg = a.G - b.G
	local db = a.B - b.B
	return dr * dr + dg * dg + db * db
end

local function tagProceduralAccents(model: Model, primary: BasePart, c1: Color3, c2: Color3)
	local hasDistinctAccent = colorDistSq(c1, c2) > 0.005
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc ~= primary then
			if desc.Material == Enum.Material.Neon then
				desc:SetAttribute("IsAccent", true)
			elseif hasDistinctAccent and colorDistSq(desc.Color, c2) < colorDistSq(desc.Color, c1) then
				desc:SetAttribute("IsAccent", true)
			else
				desc:SetAttribute("IsAccent", false)
			end
		end
	end
end

local function makePart(props: {
	name: string?,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	parent: Instance,
	anchored: boolean?,
	canCollide: boolean?,
	transparency: number?,
	reflectance: number?,
	castShadow: boolean?,
	className: string?,
}): BasePart
	local p = Instance.new(props.className or "Part") :: BasePart
	p.Name = props.name or "Part"
	p.Size = props.size
	p.CFrame = props.cframe
	p.Color = props.color
	p.Material = props.material or Enum.Material.SmoothPlastic
	if p:IsA("Part") and props.shape then
		p.Shape = props.shape
	end
	p.Anchored = if props.anchored ~= nil then props.anchored else true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.Transparency = props.transparency or 0
	p.Reflectance = props.reflectance or 0
	if props.castShadow ~= nil then
		p.CastShadow = props.castShadow
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.parent
	return p
end

local function makeWedge(props: {
	name: string?,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	parent: Instance,
	transparency: number?,
}): BasePart
	return makePart({
		name = props.name,
		size = props.size,
		cframe = props.cframe,
		color = props.color,
		material = props.material,
		parent = props.parent,
		transparency = props.transparency,
		className = "WedgePart",
	})
end

local function makeRing(
	baseCF: CFrame,
	centerY: number,
	radius: number,
	thickness: number,
	segments: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	tiltAngles: Vector3?,
	prefix: string?
)
	local tilt = if tiltAngles then CFrame.Angles(tiltAngles.X, tiltAngles.Y, tiltAngles.Z) else CFrame.identity
	local segLen = (2 * math.pi * radius) / segments * 1.12
	local tag = prefix or "RingSeg"
	for i = 1, segments do
		local a = (i - 1) * (2 * math.pi / segments)
		local localCF = CFrame.new(0, centerY, 0) * tilt * CFrame.Angles(0, a, 0) * CFrame.new(radius, 0, 0)
		makePart({
			name = tag .. i,
			size = Vector3.new(thickness, thickness, segLen),
			cframe = baseCF * localCF,
			color = color,
			material = material,
			parent = parent,
		})
	end
end

local function tryAttachStudioTemplate(model: Model, findId: string, baseCF: CFrame): boolean
	local folder = ReplicatedStorage:FindFirstChild("FindModels")
	if not folder then
		return false
	end
	local template = folder:FindFirstChild(findId)
	if not template then
		return false
	end

	local wrapper = Instance.new("Model")
	wrapper.Name = "MeshTemplate"

	if template:IsA("Model") then
		local cloned = template:Clone()
		for _, desc in ipairs(cloned:GetDescendants()) do
			if desc:IsA("BaseScript") or desc:IsA("Sound") or desc:IsA("Humanoid") or desc:IsA("ParticleEmitter") or desc:IsA("Light") then
				desc:Destroy()
			elseif desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanTouch = false
				desc.CanQuery = false
				desc.Massless = true
			end
		end
		cloned.Parent = wrapper
	elseif template:IsA("BasePart") then
		local clonedPart = template:Clone()
		for _, desc in ipairs(clonedPart:GetDescendants()) do
			if desc:IsA("BaseScript") or desc:IsA("Sound") or desc:IsA("ParticleEmitter") or desc:IsA("Light") then
				desc:Destroy()
			end
		end
		clonedPart.Anchored = true
		clonedPart.CanCollide = false
		clonedPart.CanTouch = false
		clonedPart.CanQuery = false
		clonedPart.Massless = true
		clonedPart.Parent = wrapper
	else
		wrapper:Destroy()
		return false
	end

	local _, rawSize = wrapper:GetBoundingBox()
	if rawSize.Magnitude < 1e-3 then
		wrapper:Destroy()
		return false
	end

	local maxXZ = math.max(rawSize.X, rawSize.Z, 0.01)
	local maxY = math.max(rawSize.Y, 0.01)
	local scaleFactor = math.min(2.35 / maxXZ, 2.55 / maxY)
	local okScale = pcall(function()
		wrapper:ScaleTo(scaleFactor)
	end)
	if not okScale then
		wrapper:Destroy()
		return false
	end

	local bbCF, bbSize = wrapper:GetBoundingBox()
	local bottomCenter = bbCF.Position - Vector3.new(0, bbSize.Y * 0.5, 0)
	local shift = Vector3.new(0, 0.28, 0) - bottomCenter

	for _, desc in ipairs(wrapper:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.CFrame = baseCF * CFrame.new(shift) * desc.CFrame
		end
	end

	wrapper.Parent = model
	return true
end

local function cleanupTierAppearanceFolders(model: Model)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc.Name == "TierAppearances" and desc:IsA("Folder") then
			desc:Destroy()
		end
	end
end

local function buildTierAccents(model: Model, primary: BasePart, mutationId: string, baseCF: CFrame)
	local accents = Instance.new("Model")
	accents.Name = "TierAccents"
	accents.Parent = model

	if mutationId == "Golden" then
		primary.Color = Color3.fromRGB(64, 52, 36)
		primary.Material = Enum.Material.Metal
		primary.Reflectance = 0.2

		local goldMat, goldVar = getTierMaterial("MutGold_PBR", Enum.Material.Metal)
		for i = 1, 12 do
			local a = (i - 1) * (math.pi * 2 / 12)
			local seg = makePart({
				name = "GoldTrim_" .. i,
				size = Vector3.new(0.14, 0.16, 0.56),
				cframe = baseCF * CFrame.new(math.cos(a) * 0.98, 0.16, math.sin(a) * 0.98) * CFrame.Angles(0, -a, 0),
				color = Color3.fromRGB(255, 212, 68),
				material = goldMat,
				reflectance = 0.24,
				parent = accents,
			})
			seg.MaterialVariant = goldVar
		end

		for i = 1, 4 do
			local phase = (i - 1) * (math.pi * 0.5)
			local orbitR = 1.15
			local orbitY = 0.95 + ((i - 1) % 2) * 0.55
			local mote = makePart({
				name = "GoldMote_" .. i,
				size = Vector3.new(0.18, 0.18, 0.18),
				cframe = baseCF * CFrame.new(math.cos(phase) * orbitR, orbitY, math.sin(phase) * orbitR) * CFrame.Angles(math.rad(45), phase, math.rad(45)),
				color = Color3.fromRGB(255, 236, 128),
				material = Enum.Material.Neon,
				parent = accents,
			})
			mote:SetAttribute("OrbitRadius", orbitR)
			mote:SetAttribute("OrbitY", orbitY)
			mote:SetAttribute("OrbitSpeed", 1.2)
			mote:SetAttribute("OrbitPhase", phase)
		end
	elseif mutationId == "Crystalline" then
		local cryMat, cryVar = getTierMaterial("MutCrystal_PBR", Enum.Material.Ice)
		primary.Color = Color3.fromRGB(84, 178, 218)
		primary.Material = cryMat
		primary.MaterialVariant = cryVar
		primary.Reflectance = 0.18

		for i = 1, 6 do
			local a = (i - 1) * (math.pi * 2 / 6)
			local h = 0.48 + (i % 3) * 0.16
			local px, pz = math.cos(a) * 0.92, math.sin(a) * 0.92
			local tilt = CFrame.Angles(math.sin(a) * math.rad(28), -a, -math.cos(a) * math.rad(28))
			local shardCF = baseCF * CFrame.new(px, 0.22 + h * 0.36, pz) * tilt
			makePart({
				name = "FrostShard_" .. i,
				size = Vector3.new(0.22, h, 0.22),
				cframe = shardCF,
				color = Color3.fromRGB(110, 238, 255),
				material = Enum.Material.Glass,
				reflectance = 0.28,
				transparency = 0.15,
				parent = accents,
			})
			makePart({
				name = "FrostTip_" .. i,
				size = Vector3.new(0.12, 0.18, 0.12),
				cframe = shardCF * CFrame.new(0, h * 0.48, 0),
				color = Color3.fromRGB(195, 252, 255),
				material = Enum.Material.Neon,
				parent = accents,
			})
		end

		for i = 1, 4 do
			local phase = (i - 1) * (math.pi * 0.5) + 0.4
			local orbitR = 1.22
			local orbitY = 1.0 + ((i - 1) % 2) * 0.65
			local shard = makePart({
				name = "CryOrbit_" .. i,
				size = Vector3.new(0.14, 0.32, 0.14),
				cframe = baseCF * CFrame.new(math.cos(phase) * orbitR, orbitY, math.sin(phase) * orbitR) * CFrame.Angles(math.rad(18), phase, math.rad(18)),
				color = Color3.fromRGB(130, 245, 255),
				material = Enum.Material.Neon,
				parent = accents,
			})
			shard:SetAttribute("OrbitRadius", orbitR)
			shard:SetAttribute("OrbitY", orbitY)
			shard:SetAttribute("OrbitSpeed", 1.45)
			shard:SetAttribute("OrbitPhase", phase)
		end
	elseif mutationId == "Molten" then
		local molMat, molVar = getTierMaterial("MutMolten_PBR", Enum.Material.CrackedLava)
		primary.Color = Color3.fromRGB(48, 36, 34)
		primary.Material = molMat
		primary.MaterialVariant = molVar

		for i = 1, 12 do
			local a = (i - 1) * (math.pi * 2 / 12)
			makePart({
				name = "LavaCollar_" .. i,
				size = Vector3.new(0.16, 0.16, 0.56),
				cframe = baseCF * CFrame.new(math.cos(a) * 0.98, 0.18, math.sin(a) * 0.98) * CFrame.Angles(0, -a, 0),
				color = Color3.fromRGB(255, 112, 28),
				material = Enum.Material.Neon,
				parent = accents,
			})
		end

		for i = 1, 5 do
			local phase = (i - 1) * (math.pi * 2 / 5)
			local orbitR = 1.26
			local orbitY = 0.85 + (i % 3) * 0.45
			local chunk = makePart({
				name = "EmberChunk_" .. i,
				size = Vector3.new(0.24, 0.20, 0.22),
				cframe = baseCF * CFrame.new(math.cos(phase) * orbitR, orbitY, math.sin(phase) * orbitR) * CFrame.Angles(math.rad(25 * i), phase, math.rad(15 * i)),
				color = if i % 2 == 0 then Color3.fromRGB(255, 118, 32) else Color3.fromRGB(215, 95, 48),
				material = if i % 2 == 0 then Enum.Material.Neon else molMat,
				parent = accents,
			})
			if i % 2 ~= 0 then
				chunk.MaterialVariant = molVar
			end
			chunk:SetAttribute("OrbitRadius", orbitR)
			chunk:SetAttribute("OrbitY", orbitY)
			chunk:SetAttribute("OrbitSpeed", 1.65)
			chunk:SetAttribute("OrbitPhase", phase)
		end
	elseif mutationId == "Void" then
		local voidMat, voidVar = getTierMaterial("MutVoid_PBR", Enum.Material.Basalt)
		primary.Color = Color3.fromRGB(32, 22, 48)
		primary.Material = voidMat
		primary.MaterialVariant = voidVar

		makePart({
			name = "VoidRiftDisc",
			size = Vector3.new(0.06, 1.65, 1.65),
			cframe = baseCF * CFrame.new(0, 0.27, 0) * CFrame.Angles(0, 0, math.rad(90)),
			color = Color3.fromRGB(145, 58, 255),
			material = Enum.Material.Neon,
			shape = Enum.PartType.Cylinder,
			parent = accents,
		})

		local ringConfigs = {
			{ prefix = "VoidRingA_", segs = 14, radius = 1.28, tiltX = math.rad(26), tiltZ = math.rad(14), speed = 0.9, col = Color3.fromRGB(190, 92, 255) },
			{ prefix = "VoidRingB_", segs = 12, radius = 1.12, tiltX = math.rad(-28), tiltZ = math.rad(-20), speed = -1.25, col = Color3.fromRGB(245, 120, 255) },
		}
		for _, rc in ipairs(ringConfigs) do
			local segLen = (2 * math.pi * rc.radius) / rc.segs * 1.12
			local tilt = CFrame.Angles(rc.tiltX, 0, rc.tiltZ)
			for i = 1, rc.segs do
				local a = (i - 1) * (math.pi * 2 / rc.segs)
				local localCF = CFrame.new(0, 1.35, 0) * tilt * CFrame.Angles(0, a, 0) * CFrame.new(rc.radius, 0, 0)
				local seg = makePart({
					name = rc.prefix .. i,
					size = Vector3.new(0.09, 0.09, segLen),
					cframe = baseCF * localCF,
					color = rc.col,
					material = Enum.Material.Neon,
					parent = accents,
				})
				seg:SetAttribute("RingRadius", rc.radius)
				seg:SetAttribute("RingTiltX", rc.tiltX)
				seg:SetAttribute("RingTiltZ", rc.tiltZ)
				seg:SetAttribute("RingSpeed", rc.speed)
				seg:SetAttribute("RingCenterY", 1.35)
				seg:SetAttribute("RingAngle", a)
			end
		end

		for i = 1, 6 do
			local phase = (i - 1) * (math.pi * 2 / 6)
			local orbitR = 1.32
			local orbitY = 0.75 + (i % 3) * 0.55
			local shard = makePart({
				name = "VoidShard_" .. i,
				size = Vector3.new(0.16, 0.34, 0.16),
				cframe = baseCF * CFrame.new(math.cos(phase) * orbitR, orbitY, math.sin(phase) * orbitR) * CFrame.Angles(math.rad(22), phase, math.rad(-16)),
				color = if i % 2 == 0 then Color3.fromRGB(224, 112, 255) else Color3.fromRGB(118, 68, 212),
				material = if i % 2 == 0 then Enum.Material.Neon else voidMat,
				parent = accents,
			})
			if i % 2 ~= 0 then
				shard.MaterialVariant = voidVar
			end
			shard:SetAttribute("OrbitRadius", orbitR)
			shard:SetAttribute("OrbitY", orbitY)
			shard:SetAttribute("OrbitSpeed", -1.9)
			shard:SetAttribute("OrbitPhase", phase)
		end
	end
end

local function applyMutationEffects(model: Model, primary: BasePart, mutationId: string, baseCF: CFrame)
	local mutDef = GameConfig.MUTATIONS[mutationId]
	if not mutDef or mutationId == "Normal" then
		cleanupTierAppearanceFolders(model)
		return
	end

	local goldMat, goldVar = getTierMaterial("MutGold_PBR", Enum.Material.Metal)
	local cryMat, cryVar = getTierMaterial("MutCrystal_PBR", Enum.Material.Ice)
	local molMat, molVar = getTierMaterial("MutMolten_PBR", Enum.Material.CrackedLava)
	local voidMat, voidVar = getTierMaterial("MutVoid_PBR", Enum.Material.Basalt)

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc ~= primary then
			if desc:IsA("MeshPart") then
				if mutationId == "Golden" or mutationId == "Crystalline" then
					-- Keep original painted TextureID intact and layer PBR SurfaceAppearance preset
					for _, child in ipairs(desc:GetChildren()) do
						if child:IsA("SurfaceAppearance") then
							child:Destroy()
						end
					end
					local tierFolder = desc:FindFirstChild("TierAppearances")
					local preset = if tierFolder then tierFolder:FindFirstChild(mutationId) else nil
					if preset and preset:IsA("SurfaceAppearance") then
						local sa = preset:Clone()
						sa.Parent = desc
					else
						if mutationId == "Golden" then
							desc.Color = Color3.fromRGB(255, 224, 112)
							desc.Material = goldMat
							desc.MaterialVariant = goldVar
						else
							desc.Color = Color3.fromRGB(132, 238, 255)
							desc.Material = cryMat
							desc.MaterialVariant = cryVar
						end
					end
					if tierFolder then
						tierFolder:Destroy()
					end
					desc.Reflectance = if mutationId == "Golden" then 0.24 else 0.20
				else
					-- Molten / Void: swap onto rich AI PBR CrackedLava / Basalt MaterialVariants
					for _, child in ipairs(desc:GetChildren()) do
						if child:IsA("SurfaceAppearance") or (child.Name == "TierAppearances" and child:IsA("Folder")) then
							child:Destroy()
						end
					end
					pcall(function()
						desc.TextureID = ""
					end)
					if mutationId == "Molten" then
						desc.Color = Color3.fromRGB(255, 138, 72)
						desc.Material = molMat
						desc.MaterialVariant = molVar
						desc.Reflectance = 0.08
					else
						desc.Color = Color3.fromRGB(168, 118, 255)
						desc.Material = voidMat
						desc.MaterialVariant = voidVar
						desc.Reflectance = 0.14
					end
				end
			else
				-- Procedural Part / WedgePart: preserve primary vs accent contrast
				local isAccent = desc:GetAttribute("IsAccent") == true
				if mutationId == "Golden" then
					if isAccent then
						desc.Color = Color3.fromRGB(255, 240, 155)
						desc.Material = Enum.Material.Neon
						desc.MaterialVariant = ""
					else
						desc.Color = Color3.fromRGB(248, 204, 72)
						desc.Material = goldMat
						desc.MaterialVariant = goldVar
						desc.Reflectance = 0.28
					end
				elseif mutationId == "Crystalline" then
					if isAccent then
						desc.Color = Color3.fromRGB(215, 252, 255)
						desc.Material = Enum.Material.Neon
						desc.MaterialVariant = ""
					else
						desc.Color = Color3.fromRGB(115, 232, 255)
						desc.Material = cryMat
						desc.MaterialVariant = cryVar
						desc.Reflectance = 0.24
					end
				elseif mutationId == "Molten" then
					if isAccent then
						desc.Color = Color3.fromRGB(255, 136, 36)
						desc.Material = Enum.Material.Neon
						desc.MaterialVariant = ""
					else
						desc.Color = Color3.fromRGB(230, 112, 60)
						desc.Material = molMat
						desc.MaterialVariant = molVar
						desc.Reflectance = 0.08
					end
				elseif mutationId == "Void" then
					if isAccent then
						desc.Color = Color3.fromRGB(224, 112, 255)
						desc.Material = Enum.Material.Neon
						desc.MaterialVariant = ""
					else
						desc.Color = Color3.fromRGB(130, 82, 220)
						desc.Material = voidMat
						desc.MaterialVariant = voidVar
						desc.Reflectance = 0.14
					end
				end
			end
		end
	end

	cleanupTierAppearanceFolders(model)
	buildTierAccents(model, primary, mutationId, baseCF)

	-- Tier-tailored ParticleEmitter, PointLight, and Rim Highlight
	local rate = if mutationId == "Void" then 16 elseif mutationId == "Molten" then 14 elseif mutationId == "Crystalline" then 11 else 9
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "MutationSparkles"
	emitter.Color = ColorSequence.new(mutDef.color)
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(0.65, 1.25)
	emitter.Speed = NumberRange.new(1.0, 2.2)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.26),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.LightEmission = 0.85
	emitter.Parent = primary

	local light = Instance.new("PointLight")
	light.Name = "TierLight"
	light.Color = mutDef.color
	light.Range = if mutationId == "Void" then 10 elseif mutationId == "Molten" then 9 else 7.5
	light.Brightness = if mutationId == "Void" or mutationId == "Molten" then 2.0 else 1.35
	light.Parent = primary

	local highlight = Instance.new("Highlight")
	highlight.Name = "TierHighlight"
	highlight.Adornee = model
	highlight.FillColor = mutDef.color
	highlight.FillTransparency = 0.92
	highlight.OutlineColor = mutDef.color
	highlight.OutlineTransparency = 0.30
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model
end

local function buildProceduralGeometry(model: Model, style: string, c1: Color3, c2: Color3, baseCF: CFrame)
	if style == "Cluster" then
		-- Matrix stone base with 7 angled crystal prisms
		makePart({
			name = "MatrixRock",
			size = Vector3.new(1.5, 0.35, 1.4),
			cframe = baseCF * CFrame.new(0, 0.42, 0) * CFrame.Angles(0, math.rad(15), 0),
			color = Color3.fromRGB(78, 76, 84),
			material = Enum.Material.Slate,
			parent = model,
		})
		for i = 1, 7 do
			local angle = (i - 1) * (math.pi * 2 / 6)
			local isCenter = (i == 1)
			local tilt = if isCenter then 0 else math.rad(24)
			local h = if isCenter then 2.25 else 1.25 + (i % 3) * 0.22
			local w = if isCenter then 0.48 else 0.32
			local r = if isCenter then 0 else 0.52
			local offset = Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
			local shardCF = baseCF * CFrame.new(offset + Vector3.new(0, 0.38 + h * 0.46, 0)) * CFrame.Angles(math.sin(angle) * tilt, angle, math.cos(angle) * tilt)
			makePart({
				name = "ShardBody" .. i,
				size = Vector3.new(w, h, w),
				cframe = shardCF,
				color = if i % 2 == 0 then c2 else c1,
				material = Enum.Material.Neon,
				parent = model,
			})
			makeWedge({
				name = "ShardTip" .. i,
				size = Vector3.new(w, w * 0.85, w),
				cframe = shardCF * CFrame.new(0, h * 0.5 + w * 0.42, 0),
				color = if i % 2 == 0 then c2 else c1,
				material = Enum.Material.Neon,
				parent = model,
			})
		end
	elseif style == "Orb" then
		makePart({
			name = "Cradle",
			size = Vector3.new(0.85, 0.32, 0.85),
			cframe = baseCF * CFrame.new(0, 0.42, 0),
			color = c2,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "CoreOrb",
			size = Vector3.new(1.25, 1.25, 1.25),
			cframe = baseCF * CFrame.new(0, 1.42, 0),
			color = c1,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makeRing(baseCF, 1.42, 0.96, 0.12, 12, c2, Enum.Material.Metal, model, Vector3.new(math.rad(28), 0, math.rad(16)), "RingA")
		makeRing(baseCF, 1.42, 0.84, 0.10, 10, c2, Enum.Material.Metal, model, Vector3.new(math.rad(-32), 0, math.rad(-24)), "RingB")
	elseif style == "Crown" then
		makePart({
			name = "Cushion",
			size = Vector3.new(1.15, 0.48, 1.15),
			cframe = baseCF * CFrame.new(0, 0.52, 0),
			color = Color3.fromRGB(98, 34, 48),
			material = Enum.Material.Fabric,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makeRing(baseCF, 0.72, 0.68, 0.28, 10, c1, Enum.Material.Metal, model, nil, "BandSeg")
		for i = 1, 6 do
			local a = (i - 1) * (math.pi * 2 / 6)
			local px, pz = math.cos(a) * 0.66, math.sin(a) * 0.66
			makePart({
				name = "CrownProng" .. i,
				size = Vector3.new(0.22, 0.75, 0.22),
				cframe = baseCF * CFrame.new(px, 1.15, pz) * CFrame.Angles(0, -a, math.rad(-10)),
				color = c1,
				material = Enum.Material.Metal,
				parent = model,
			})
			makePart({
				name = "CrownGem" .. i,
				size = Vector3.new(0.24, 0.24, 0.24),
				cframe = baseCF * CFrame.new(px * 1.06, 1.56, pz * 1.06),
				color = c2,
				material = Enum.Material.Neon,
				shape = Enum.PartType.Ball,
				parent = model,
			})
		end
	elseif style == "Chalice" then
		makePart({
			name = "Foot",
			size = Vector3.new(1.05, 0.24, 1.05),
			cframe = baseCF * CFrame.new(0, 0.40, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Stem",
			size = Vector3.new(0.36, 0.78, 0.36),
			cframe = baseCF * CFrame.new(0, 0.88, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Knop",
			size = Vector3.new(0.55, 0.26, 0.55),
			cframe = baseCF * CFrame.new(0, 0.92, 0),
			color = c2,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makePart({
			name = "CupLower",
			size = Vector3.new(0.92, 0.45, 0.92),
			cframe = baseCF * CFrame.new(0, 1.42, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "CupUpper",
			size = Vector3.new(1.22, 0.55, 1.22),
			cframe = baseCF * CFrame.new(0, 1.80, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makeRing(baseCF, 2.08, 0.60, 0.14, 10, c2, Enum.Material.Neon, model, nil, "RimSeg")
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				name = "Handle",
				size = Vector3.new(0.18, 0.65, 0.16),
				cframe = baseCF * CFrame.new(side * 0.72, 1.68, 0) * CFrame.Angles(0, 0, math.rad(side * 12)),
				color = c2,
				material = Enum.Material.Metal,
				parent = model,
			})
		end
	elseif style == "Spiral" then
		for i = 1, 10 do
			local a = i * 0.72
			local r = 0.08 + i * 0.075
			local sz = 0.28 + i * 0.045
			makePart({
				name = "Whorl" .. i,
				size = Vector3.new(sz, sz * 0.92, sz),
				cframe = baseCF * CFrame.new(math.cos(a) * r, 0.58 + i * 0.14, math.sin(a) * r) * CFrame.Angles(0, a, 0),
				color = if i % 2 == 0 then c2 else c1,
				material = Enum.Material.SmoothPlastic,
				shape = Enum.PartType.Ball,
				parent = model,
			})
		end
	elseif style == "Skull" then
		makePart({
			name = "Cranium",
			size = Vector3.new(1.32, 1.05, 1.42),
			cframe = baseCF * CFrame.new(0, 1.18, 0.14),
			color = c1,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		makePart({
			name = "BrowRidge",
			size = Vector3.new(1.38, 0.24, 0.45),
			cframe = baseCF * CFrame.new(0, 1.38, -0.46),
			color = c1,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		makePart({
			name = "Snout",
			size = Vector3.new(0.92, 0.46, 0.86),
			cframe = baseCF * CFrame.new(0, 0.90, -0.58),
			color = c1,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		makePart({
			name = "Jaw",
			size = Vector3.new(0.84, 0.26, 0.80),
			cframe = baseCF * CFrame.new(0, 0.52, -0.45) * CFrame.Angles(math.rad(-14), 0, 0),
			color = c1,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				name = "Eye",
				size = Vector3.new(0.28, 0.28, 0.28),
				cframe = baseCF * CFrame.new(side * 0.42, 1.18, -0.60),
				color = c2,
				material = Enum.Material.Neon,
				shape = Enum.PartType.Ball,
				parent = model,
			})
			makePart({
				name = "Fang",
				size = Vector3.new(0.14, 0.28, 0.14),
				cframe = baseCF * CFrame.new(side * 0.28, 0.66, -0.92),
				color = Color3.fromRGB(245, 242, 232),
				material = Enum.Material.SmoothPlastic,
				parent = model,
			})
		end
	elseif style == "Blade" then
		makePart({
			name = "StoneMount",
			size = Vector3.new(1.0, 0.40, 0.85),
			cframe = baseCF * CFrame.new(0, 0.46, 0),
			color = Color3.fromRGB(85, 82, 78),
			material = Enum.Material.Slate,
			parent = model,
		})
		local tilt = CFrame.Angles(0, 0, math.rad(14))
		makePart({
			name = "Hilt",
			size = Vector3.new(0.86, 0.22, 0.30),
			cframe = baseCF * CFrame.new(-0.18, 0.68, 0) * tilt,
			color = c2,
			material = Enum.Material.Wood,
			parent = model,
		})
		makePart({
			name = "BladeBody",
			size = Vector3.new(0.58, 1.35, 0.22),
			cframe = baseCF * CFrame.new(0.02, 1.42, 0) * tilt,
			color = c1,
			material = Enum.Material.Slate,
			parent = model,
		})
		makeWedge({
			name = "BladeTip",
			size = Vector3.new(0.22, 0.62, 0.58),
			cframe = baseCF * CFrame.new(0.24, 2.34, 0) * tilt * CFrame.Angles(0, math.rad(90), 0),
			color = c1,
			material = Enum.Material.Slate,
			parent = model,
		})
	elseif style == "Idol" then
		makePart({
			name = "Plinth",
			size = Vector3.new(1.25, 0.28, 1.05),
			cframe = baseCF * CFrame.new(0, 0.40, 0),
			color = c1,
			material = Enum.Material.Slate,
			parent = model,
		})
		makePart({
			name = "Torso",
			size = Vector3.new(0.98, 1.15, 0.78),
			cframe = baseCF * CFrame.new(0, 1.10, 0),
			color = c1,
			material = Enum.Material.Slate,
			parent = model,
		})
		makePart({
			name = "Head",
			size = Vector3.new(0.86, 0.58, 0.76),
			cframe = baseCF * CFrame.new(0, 1.92, 0),
			color = c1,
			material = Enum.Material.Slate,
			parent = model,
		})
		makePart({
			name = "Crest",
			size = Vector3.new(1.48, 0.32, 0.36),
			cframe = baseCF * CFrame.new(0, 2.34, 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				name = "Eye",
				size = Vector3.new(0.18, 0.16, 0.14),
				cframe = baseCF * CFrame.new(side * 0.22, 1.94, -0.38),
				color = c2,
				material = Enum.Material.Neon,
				parent = model,
			})
		end
	elseif style == "Slab" then
		local tilt = CFrame.Angles(math.rad(-14), 0, 0)
		makePart({
			name = "StandL",
			size = Vector3.new(0.24, 0.55, 0.65),
			cframe = baseCF * CFrame.new(-0.55, 0.52, 0.12),
			color = Color3.fromRGB(64, 62, 68),
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "StandR",
			size = Vector3.new(0.24, 0.55, 0.65),
			cframe = baseCF * CFrame.new(0.55, 0.52, 0.12),
			color = Color3.fromRGB(64, 62, 68),
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "RockSlab",
			size = Vector3.new(1.58, 1.48, 0.42),
			cframe = baseCF * CFrame.new(0, 1.15, 0) * tilt,
			color = c1,
			material = Enum.Material.Slate,
			parent = model,
		})
		makePart({
			name = "ImprintCore",
			size = Vector3.new(0.92, 0.92, 0.14),
			cframe = baseCF * CFrame.new(0, 1.18, -0.22) * tilt * CFrame.Angles(0, 0, math.rad(25)),
			color = c2,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		makePart({
			name = "ImprintRib",
			size = Vector3.new(0.38, 1.08, 0.16),
			cframe = baseCF * CFrame.new(0, 1.18, -0.24) * tilt,
			color = c2,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
	elseif style == "Coin" then
		makePart({
			name = "CoinDisc",
			size = Vector3.new(0.26, 1.42, 1.42),
			cframe = baseCF * CFrame.new(0, 1.18, 0) * CFrame.Angles(0, math.rad(90), 0),
			color = c1,
			material = Enum.Material.Metal,
			shape = Enum.PartType.Cylinder,
			parent = model,
		})
		makePart({
			name = "CoinFace",
			size = Vector3.new(0.30, 0.92, 0.92),
			cframe = baseCF * CFrame.new(0, 1.18, 0) * CFrame.Angles(0, math.rad(90), 0),
			color = c2,
			material = Enum.Material.Metal,
			shape = Enum.PartType.Cylinder,
			parent = model,
		})
		makePart({
			name = "Emblem",
			size = Vector3.new(0.45, 0.45, 0.34),
			cframe = baseCF * CFrame.new(0, 1.18, 0) * CFrame.Angles(0, 0, math.rad(45)),
			color = c1,
			material = Enum.Material.Neon,
			parent = model,
		})
	elseif style == "Geode" then
		makePart({
			name = "ShellBack",
			size = Vector3.new(1.55, 1.45, 0.78),
			cframe = baseCF * CFrame.new(0, 1.08, 0.25),
			color = Color3.fromRGB(92, 86, 82),
			material = Enum.Material.Rock,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makePart({
			name = "InnerCavity",
			size = Vector3.new(1.22, 1.16, 0.45),
			cframe = baseCF * CFrame.new(0, 1.08, 0.04),
			color = c2,
			material = Enum.Material.SmoothPlastic,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		for i = 1, 6 do
			local a = (i - 1) * (math.pi * 2 / 6)
			makePart({
				name = "Druzy" .. i,
				size = Vector3.new(0.26, 0.42, 0.26),
				cframe = baseCF * CFrame.new(math.cos(a) * 0.32, 1.08 + math.sin(a) * 0.32, -0.18) * CFrame.Angles(math.rad(-55), a, 0),
				color = c1,
				material = Enum.Material.Neon,
				parent = model,
			})
		end
	elseif style == "Acorn" then
		makePart({
			name = "NutBody",
			size = Vector3.new(1.08, 1.32, 1.08),
			cframe = baseCF * CFrame.new(0, 1.02, 0),
			color = c1,
			material = Enum.Material.SmoothPlastic,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makePart({
			name = "Cap",
			size = Vector3.new(1.26, 0.56, 1.26),
			cframe = baseCF * CFrame.new(0, 1.56, 0),
			color = c2,
			material = Enum.Material.Rock,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makePart({
			name = "Stem",
			size = Vector3.new(0.20, 0.44, 0.20),
			cframe = baseCF * CFrame.new(0.06, 1.98, 0) * CFrame.Angles(0, 0, math.rad(-18)),
			color = c2,
			material = Enum.Material.Wood,
			parent = model,
		})
	elseif style == "Compass" then
		makePart({
			name = "Case",
			size = Vector3.new(0.28, 1.48, 1.48),
			cframe = baseCF * CFrame.new(0, 1.18, 0) * CFrame.Angles(0, math.rad(90), math.rad(15)),
			color = c1,
			material = Enum.Material.Metal,
			shape = Enum.PartType.Cylinder,
			parent = model,
		})
		makePart({
			name = "Dial",
			size = Vector3.new(0.32, 1.12, 1.12),
			cframe = baseCF * CFrame.new(0, 1.18, 0) * CFrame.Angles(0, math.rad(90), math.rad(15)),
			color = Color3.fromRGB(244, 236, 214),
			material = Enum.Material.SmoothPlastic,
			shape = Enum.PartType.Cylinder,
			parent = model,
		})
		makePart({
			name = "Needle",
			size = Vector3.new(0.16, 0.88, 0.36),
			cframe = baseCF * CFrame.new(0, 1.18, -0.04) * CFrame.Angles(0, 0, math.rad(35)),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
	elseif style == "Lantern" then
		makePart({
			name = "Base",
			size = Vector3.new(1.05, 0.24, 1.05),
			cframe = baseCF * CFrame.new(0, 0.40, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "GlowCore",
			size = Vector3.new(0.72, 1.05, 0.72),
			cframe = baseCF * CFrame.new(0, 1.04, 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
		for _, sx in ipairs({ -0.44, 0.44 }) do
			for _, sz in ipairs({ -0.44, 0.44 }) do
				makePart({
					name = "Strut",
					size = Vector3.new(0.14, 1.14, 0.14),
					cframe = baseCF * CFrame.new(sx, 1.06, sz),
					color = c1,
					material = Enum.Material.Metal,
					parent = model,
				})
			end
		end
		makePart({
			name = "Cap",
			size = Vector3.new(1.18, 0.26, 1.18),
			cframe = baseCF * CFrame.new(0, 1.72, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "HandleLoop",
			size = Vector3.new(0.56, 0.34, 0.14),
			cframe = baseCF * CFrame.new(0, 2.02, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
	elseif style == "CubeCluster" then
		makePart({
			name = "HostRock",
			size = Vector3.new(1.42, 0.42, 1.32),
			cframe = baseCF * CFrame.new(0, 0.46, 0),
			color = c2,
			material = Enum.Material.Slate,
			parent = model,
		})
		local cubes = {
			{ pos = Vector3.new(0, 1.18, 0), sz = 0.88, rot = Vector3.new(12, 24, 10) },
			{ pos = Vector3.new(-0.48, 0.96, -0.25), sz = 0.56, rot = Vector3.new(-15, 40, 18) },
			{ pos = Vector3.new(0.46, 1.02, 0.22), sz = 0.62, rot = Vector3.new(20, -25, -12) },
			{ pos = Vector3.new(0.22, 1.66, -0.18), sz = 0.46, rot = Vector3.new(32, 15, 28) },
		}
		for i, c in ipairs(cubes) do
			makePart({
				name = "Cube" .. i,
				size = Vector3.new(c.sz, c.sz, c.sz),
				cframe = baseCF * CFrame.new(c.pos) * CFrame.Angles(math.rad(c.rot.X), math.rad(c.rot.Y), math.rad(c.rot.Z)),
				color = c1,
				material = Enum.Material.Metal,
				reflectance = 0.22,
				parent = model,
			})
		end
	elseif style == "Spine" then
		makePart({
			name = "SlabBase",
			size = Vector3.new(1.38, 0.35, 1.18),
			cframe = baseCF * CFrame.new(0, 0.42, 0),
			color = c1,
			material = Enum.Material.Slate,
			parent = model,
		})
		for i = 1, 5 do
			local y = 0.72 + (i - 1) * 0.34
			local w = 0.92 - i * 0.08
			makePart({
				name = "Vertebra" .. i,
				size = Vector3.new(0.42, 0.24, 0.42),
				cframe = baseCF * CFrame.new(math.sin(i * 0.5) * 0.08, y, 0),
				color = c2,
				material = Enum.Material.SmoothPlastic,
				parent = model,
			})
			makePart({
				name = "Rib" .. i,
				size = Vector3.new(w, 0.14, 0.20),
				cframe = baseCF * CFrame.new(math.sin(i * 0.5) * 0.08, y, 0) * CFrame.Angles(0, math.rad(i * 12), 0),
				color = c2,
				material = Enum.Material.SmoothPlastic,
				parent = model,
			})
		end
	elseif style == "Scarab" then
		makePart({
			name = "Carapace",
			size = Vector3.new(1.12, 0.58, 1.48),
			cframe = baseCF * CFrame.new(0, 0.68, 0),
			color = c1,
			material = Enum.Material.Glass,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makePart({
			name = "Head",
			size = Vector3.new(0.68, 0.42, 0.48),
			cframe = baseCF * CFrame.new(0, 0.62, -0.78),
			color = c2,
			material = Enum.Material.Metal,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makePart({
			name = "WingSeam",
			size = Vector3.new(0.10, 0.18, 1.18),
			cframe = baseCF * CFrame.new(0, 0.94, 0.12),
			color = c2,
			material = Enum.Material.Metal,
			parent = model,
		})
		for _, side in ipairs({ -1, 1 }) do
			for leg = 1, 3 do
				makePart({
					name = "Leg",
					size = Vector3.new(0.44, 0.12, 0.14),
					cframe = baseCF * CFrame.new(side * 0.66, 0.48, -0.45 + leg * 0.35) * CFrame.Angles(0, 0, math.rad(side * -20)),
					color = c2,
					material = Enum.Material.Metal,
					parent = model,
				})
			end
		end
	elseif style == "Obelisk" then
		makePart({
			name = "StepA",
			size = Vector3.new(1.45, 0.28, 1.45),
			cframe = baseCF * CFrame.new(0, 0.42, 0),
			color = c1,
			material = Enum.Material.Sandstone,
			parent = model,
		})
		makePart({
			name = "Shaft",
			size = Vector3.new(0.76, 1.65, 0.76),
			cframe = baseCF * CFrame.new(0, 1.38, 0),
			color = c1,
			material = Enum.Material.Sandstone,
			parent = model,
		})
		makePart({
			name = "GlyphBand",
			size = Vector3.new(0.82, 0.24, 0.82),
			cframe = baseCF * CFrame.new(0, 1.42, 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
		makePart({
			name = "Pyramidion",
			size = Vector3.new(0.68, 0.45, 0.68),
			cframe = baseCF * CFrame.new(0, 2.38, 0) * CFrame.Angles(0, math.rad(45), 0),
			color = c2,
			material = Enum.Material.Metal,
			parent = model,
		})
	elseif style == "Spire" then
		makePart({
			name = "Base",
			size = Vector3.new(1.25, 0.32, 1.25),
			cframe = baseCF * CFrame.new(0, 0.42, 0),
			color = Color3.fromRGB(82, 78, 86),
			material = Enum.Material.Slate,
			parent = model,
		})
		makePart({
			name = "Pillar",
			size = Vector3.new(0.72, 1.85, 0.72),
			cframe = baseCF * CFrame.new(0, 1.44, 0) * CFrame.Angles(0, math.rad(22), 0),
			color = c1,
			material = Enum.Material.Glass,
			parent = model,
		})
		makeWedge({
			name = "Tip",
			size = Vector3.new(0.72, 0.56, 0.72),
			cframe = baseCF * CFrame.new(0, 2.62, 0) * CFrame.Angles(0, math.rad(22), 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
	elseif style == "Horn" then
		makePart({
			name = "Mount",
			size = Vector3.new(1.05, 0.28, 1.05),
			cframe = baseCF * CFrame.new(0, 0.40, 0),
			color = c2,
			material = Enum.Material.Slate,
			parent = model,
		})
		for i = 1, 6 do
			local t = (i - 1) / 5
			local sz = 0.58 - t * 0.40
			makePart({
				name = "HornSeg" .. i,
				size = Vector3.new(sz, 0.44, sz),
				cframe = baseCF * CFrame.new(t * 0.35, 0.68 + i * 0.28, -t * 0.25) * CFrame.Angles(math.rad(-10 - t * 18), 0, math.rad(-t * 28)),
				color = if i == 1 then c2 else c1,
				material = Enum.Material.SmoothPlastic,
				shape = Enum.PartType.Ball,
				parent = model,
			})
		end
	elseif style == "Ankh" then
		makePart({
			name = "Base",
			size = Vector3.new(1.10, 0.26, 0.90),
			cframe = baseCF * CFrame.new(0, 0.40, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "VerticalBar",
			size = Vector3.new(0.28, 1.25, 0.24),
			cframe = baseCF * CFrame.new(0, 1.15, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "CrossBar",
			size = Vector3.new(1.18, 0.26, 0.24),
			cframe = baseCF * CFrame.new(0, 1.48, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makeRing(baseCF, 2.02, 0.40, 0.18, 10, c1, Enum.Material.Metal, model, Vector3.new(math.rad(90), 0, 0), "AnkhLoop")
		makePart({
			name = "Gem",
			size = Vector3.new(0.32, 0.32, 0.32),
			cframe = baseCF * CFrame.new(0, 1.48, -0.06),
			color = c2,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			parent = model,
		})
	elseif style == "Hourglass" then
		makePart({
			name = "CapBottom",
			size = Vector3.new(1.22, 0.22, 1.22),
			cframe = baseCF * CFrame.new(0, 0.40, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "CapTop",
			size = Vector3.new(1.22, 0.22, 1.22),
			cframe = baseCF * CFrame.new(0, 2.34, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		for _, a in ipairs({ 0, math.rad(120), math.rad(240) }) do
			makePart({
				name = "Pillar",
				size = Vector3.new(0.14, 1.85, 0.14),
				cframe = baseCF * CFrame.new(math.cos(a) * 0.50, 1.37, math.sin(a) * 0.50),
				color = c1,
				material = Enum.Material.Metal,
				parent = model,
			})
		end
		makePart({
			name = "LowerBulb",
			size = Vector3.new(0.84, 0.88, 0.84),
			cframe = baseCF * CFrame.new(0, 0.92, 0),
			color = c2,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makePart({
			name = "UpperBulb",
			size = Vector3.new(0.84, 0.88, 0.84),
			cframe = baseCF * CFrame.new(0, 1.82, 0),
			color = c2,
			material = Enum.Material.Glass,
			shape = Enum.PartType.Ball,
			transparency = 0.25,
			parent = model,
		})
	elseif style == "Egg" then
		makePart({
			name = "Nest",
			size = Vector3.new(1.36, 0.34, 1.36),
			cframe = baseCF * CFrame.new(0, 0.42, 0),
			color = Color3.fromRGB(68, 62, 58),
			material = Enum.Material.Rock,
			parent = model,
		})
		makePart({
			name = "Shell",
			size = Vector3.new(1.18, 1.62, 1.18),
			cframe = baseCF * CFrame.new(0, 1.24, 0),
			color = c1,
			material = Enum.Material.SmoothPlastic,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		for i = 1, 5 do
			local a = (i - 1) * (math.pi * 2 / 5)
			makePart({
				name = "Crack" .. i,
				size = Vector3.new(0.14, 0.68, 0.28),
				cframe = baseCF * CFrame.new(math.cos(a) * 0.52, 1.24 + (i % 2) * 0.14, math.sin(a) * 0.52) * CFrame.Angles(0, -a, math.rad(18)),
				color = c2,
				material = Enum.Material.Neon,
				parent = model,
			})
		end
	elseif style == "Key" then
		makePart({
			name = "Shaft",
			size = Vector3.new(0.24, 1.48, 0.24),
			cframe = baseCF * CFrame.new(0, 1.15, 0),
			color = c1,
			material = Enum.Material.Glass,
			parent = model,
		})
		makePart({
			name = "Bow",
			size = Vector3.new(0.86, 0.86, 0.26),
			cframe = baseCF * CFrame.new(0, 2.02, 0) * CFrame.Angles(0, 0, math.rad(45)),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
		makePart({
			name = "ToothA",
			size = Vector3.new(0.46, 0.18, 0.20),
			cframe = baseCF * CFrame.new(0.28, 0.58, 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
		makePart({
			name = "ToothB",
			size = Vector3.new(0.36, 0.18, 0.20),
			cframe = baseCF * CFrame.new(0.24, 0.86, 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
	elseif style == "Hammer" then
		local tilt = CFrame.Angles(0, 0, math.rad(18))
		makePart({
			name = "Handle",
			size = Vector3.new(0.26, 1.85, 0.26),
			cframe = baseCF * CFrame.new(-0.18, 1.18, 0) * tilt,
			color = Color3.fromRGB(115, 76, 48),
			material = Enum.Material.Wood,
			parent = model,
		})
		makePart({
			name = "HammerHead",
			size = Vector3.new(1.48, 0.72, 0.72),
			cframe = baseCF * CFrame.new(0.08, 1.88, 0) * tilt,
			color = c1,
			material = Enum.Material.Granite,
			parent = model,
		})
		makePart({
			name = "RuneCore",
			size = Vector3.new(0.44, 0.44, 0.78),
			cframe = baseCF * CFrame.new(0.08, 1.88, 0) * tilt,
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
	elseif style == "Statue" then
		makePart({
			name = "Base",
			size = Vector3.new(1.15, 0.26, 1.15),
			cframe = baseCF * CFrame.new(0, 0.40, 0),
			color = c1,
			material = Enum.Material.Glass,
			parent = model,
		})
		makePart({
			name = "Body",
			size = Vector3.new(0.95, 1.15, 0.85),
			cframe = baseCF * CFrame.new(0, 1.08, 0),
			color = c1,
			material = Enum.Material.Glass,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makePart({
			name = "Head",
			size = Vector3.new(0.76, 0.66, 0.72),
			cframe = baseCF * CFrame.new(0, 1.82, 0),
			color = c1,
			material = Enum.Material.Glass,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				name = "Wing",
				size = Vector3.new(0.26, 0.88, 0.56),
				cframe = baseCF * CFrame.new(side * 0.54, 1.18, 0.08) * CFrame.Angles(0, 0, math.rad(side * -14)),
				color = c2,
				material = Enum.Material.Neon,
				parent = model,
			})
			makePart({
				name = "Eye",
				size = Vector3.new(0.18, 0.18, 0.18),
				cframe = baseCF * CFrame.new(side * 0.20, 1.86, -0.34),
				color = c2,
				material = Enum.Material.Neon,
				shape = Enum.PartType.Ball,
				parent = model,
			})
		end
	elseif style == "Mushroom" then
		makePart({
			name = "Stalk",
			size = Vector3.new(0.52, 1.25, 0.52),
			cframe = baseCF * CFrame.new(0, 0.92, 0),
			color = c2,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		makePart({
			name = "Cap",
			size = Vector3.new(1.56, 0.78, 1.56),
			cframe = baseCF * CFrame.new(0, 1.66, 0),
			color = c1,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		for i = 1, 4 do
			local a = (i - 1) * (math.pi * 0.5)
			makePart({
				name = "Spot" .. i,
				size = Vector3.new(0.26, 0.22, 0.26),
				cframe = baseCF * CFrame.new(math.cos(a) * 0.48, 1.92, math.sin(a) * 0.48),
				color = c2,
				material = Enum.Material.Neon,
				shape = Enum.PartType.Ball,
				parent = model,
			})
		end
	elseif style == "Tome" then
		local tilt = CFrame.Angles(math.rad(-22), math.rad(12), 0)
		makePart({
			name = "Cover",
			size = Vector3.new(1.26, 1.58, 0.34),
			cframe = baseCF * CFrame.new(0, 1.15, 0) * tilt,
			color = c1,
			material = Enum.Material.Leather,
			parent = model,
		})
		makePart({
			name = "Pages",
			size = Vector3.new(1.16, 1.46, 0.26),
			cframe = baseCF * CFrame.new(0.04, 1.15, 0) * tilt,
			color = Color3.fromRGB(238, 228, 198),
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		makePart({
			name = "Sigil",
			size = Vector3.new(0.54, 0.54, 0.38),
			cframe = baseCF * CFrame.new(0, 1.18, -0.02) * tilt * CFrame.Angles(0, 0, math.rad(45)),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
	elseif style == "Harp" then
		makePart({
			name = "Base",
			size = Vector3.new(1.18, 0.26, 0.68),
			cframe = baseCF * CFrame.new(0, 0.40, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Pillar",
			size = Vector3.new(0.22, 1.75, 0.22),
			cframe = baseCF * CFrame.new(-0.46, 1.32, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Neck",
			size = Vector3.new(1.15, 0.24, 0.24),
			cframe = baseCF * CFrame.new(0.05, 2.08, 0) * CFrame.Angles(0, 0, math.rad(-14)),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		for i = 1, 5 do
			local x = -0.24 + (i - 1) * 0.16
			makePart({
				name = "String" .. i,
				size = Vector3.new(0.05, 1.48 - i * 0.08, 0.05),
				cframe = baseCF * CFrame.new(x, 1.25 - i * 0.04, 0),
				color = c2,
				material = Enum.Material.Neon,
				parent = model,
			})
		end
	elseif style == "Trident" then
		makePart({
			name = "Shaft",
			size = Vector3.new(0.22, 1.42, 0.22),
			cframe = baseCF * CFrame.new(0, 0.98, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Crossbar",
			size = Vector3.new(1.18, 0.20, 0.22),
			cframe = baseCF * CFrame.new(0, 1.62, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		for _, sx in ipairs({ -0.48, 0, 0.48 }) do
			local h = if sx == 0 then 0.95 else 0.72
			makePart({
				name = "Prong",
				size = Vector3.new(0.16, h, 0.16),
				cframe = baseCF * CFrame.new(sx, 1.68 + h * 0.5, 0),
				color = c2,
				material = Enum.Material.Neon,
				parent = model,
			})
		end
	elseif style == "Sword" then
		makePart({
			name = "Stand",
			size = Vector3.new(0.95, 0.34, 0.78),
			cframe = baseCF * CFrame.new(0, 0.42, 0),
			color = Color3.fromRGB(54, 52, 62),
			material = Enum.Material.Slate,
			parent = model,
		})
		makePart({
			name = "Blade",
			size = Vector3.new(0.32, 1.56, 0.14),
			cframe = baseCF * CFrame.new(0, 1.42, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "EdgeGlow",
			size = Vector3.new(0.10, 1.48, 0.18),
			cframe = baseCF * CFrame.new(0, 1.42, 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
		makePart({
			name = "Crossguard",
			size = Vector3.new(1.06, 0.20, 0.26),
			cframe = baseCF * CFrame.new(0, 2.20, 0),
			color = c2,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Grip",
			size = Vector3.new(0.18, 0.42, 0.18),
			cframe = baseCF * CFrame.new(0, 2.46, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
	elseif style == "Orrery" then
		makePart({
			name = "Stand",
			size = Vector3.new(0.28, 0.92, 0.28),
			cframe = baseCF * CFrame.new(0, 0.72, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Sun",
			size = Vector3.new(0.56, 0.56, 0.56),
			cframe = baseCF * CFrame.new(0, 1.48, 0),
			color = c2,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makeRing(baseCF, 1.48, 0.88, 0.08, 12, c1, Enum.Material.Metal, model, Vector3.new(math.rad(20), 0, 0), "OrbitA")
		makeRing(baseCF, 1.48, 0.64, 0.08, 10, c1, Enum.Material.Metal, model, Vector3.new(math.rad(-25), 0, math.rad(18)), "OrbitB")
		makePart({
			name = "Planet",
			size = Vector3.new(0.24, 0.24, 0.24),
			cframe = baseCF * CFrame.new(0.86, 1.62, 0.12),
			color = c2,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			parent = model,
		})
	elseif style == "Feather" then
		local tilt = CFrame.Angles(0, 0, math.rad(16))
		makePart({
			name = "Quill",
			size = Vector3.new(0.14, 1.98, 0.14),
			cframe = baseCF * CFrame.new(0, 1.24, 0) * tilt,
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
		for i = 1, 5 do
			local y = 0.78 + i * 0.24
			local w = 0.84 - math.abs(i - 3) * 0.16
			makePart({
				name = "Vane" .. i,
				size = Vector3.new(w, 0.22, 0.12),
				cframe = baseCF * CFrame.new(-0.08 + i * 0.02, y, 0) * tilt,
				color = if i % 2 == 0 then c2 else c1,
				material = Enum.Material.Neon,
				parent = model,
			})
		end
	elseif style == "DragonSkull" then
		makePart({
			name = "Skull",
			size = Vector3.new(1.18, 0.82, 1.36),
			cframe = baseCF * CFrame.new(0, 1.06, 0.12),
			color = c1,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		makePart({
			name = "Snout",
			size = Vector3.new(0.76, 0.48, 0.96),
			cframe = baseCF * CFrame.new(0, 0.86, -0.78),
			color = c1,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				name = "Horn",
				size = Vector3.new(0.24, 0.92, 0.24),
				cframe = baseCF * CFrame.new(side * 0.56, 1.56, 0.52) * CFrame.Angles(math.rad(-32), 0, math.rad(side * -22)),
				color = c2,
				material = Enum.Material.Neon,
				parent = model,
			})
			makePart({
				name = "Eye",
				size = Vector3.new(0.24, 0.22, 0.24),
				cframe = baseCF * CFrame.new(side * 0.42, 1.14, -0.46),
				color = c2,
				material = Enum.Material.Neon,
				shape = Enum.PartType.Ball,
				parent = model,
			})
		end
	elseif style == "Anvil" then
		makePart({
			name = "Foot",
			size = Vector3.new(1.22, 0.34, 0.88),
			cframe = baseCF * CFrame.new(0, 0.44, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Waist",
			size = Vector3.new(0.78, 0.48, 0.58),
			cframe = baseCF * CFrame.new(0, 0.82, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Face",
			size = Vector3.new(1.52, 0.42, 0.84),
			cframe = baseCF * CFrame.new(0, 1.24, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makeWedge({
			name = "Horn",
			size = Vector3.new(0.56, 0.34, 0.54),
			cframe = baseCF * CFrame.new(-0.96, 1.28, 0) * CFrame.Angles(0, math.rad(-90), 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
	elseif style == "Scepter" then
		makePart({
			name = "Rod",
			size = Vector3.new(0.22, 1.56, 0.22),
			cframe = baseCF * CFrame.new(0, 1.04, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Cradle",
			size = Vector3.new(0.68, 0.36, 0.68),
			cframe = baseCF * CFrame.new(0, 1.82, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Orb",
			size = Vector3.new(0.72, 0.72, 0.72),
			cframe = baseCF * CFrame.new(0, 2.18, 0),
			color = c2,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			parent = model,
		})
	elseif style == "Monolith" then
		makePart({
			name = "Pillar",
			size = Vector3.new(0.96, 2.02, 0.96),
			cframe = baseCF * CFrame.new(0, 1.32, 0) * CFrame.Angles(0, math.rad(25), 0),
			color = c1,
			material = Enum.Material.Neon,
			parent = model,
		})
		makeRing(baseCF, 1.35, 0.86, 0.12, 10, c2, Enum.Material.Metal, model, Vector3.new(math.rad(18), 0, math.rad(-14)), "Halo")
	else -- "Gem" fallback (cut multi-facet gemstone)
		makePart({
			name = "PedestalCup",
			size = Vector3.new(0.95, 0.24, 0.95),
			cframe = baseCF * CFrame.new(0, 0.40, 0),
			color = Color3.fromRGB(78, 76, 84),
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "GemCore",
			size = Vector3.new(1.12, 1.38, 1.12),
			cframe = baseCF * CFrame.new(0, 1.24, 0) * CFrame.Angles(math.rad(20), math.rad(35), 0),
			color = c1,
			material = Enum.Material.Glass,
			parent = model,
		})
		makePart({
			name = "Inclusion",
			size = Vector3.new(0.46, 0.46, 0.46),
			cframe = baseCF * CFrame.new(0, 1.24, 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
	end
end

function ModelFactory.buildFindModel(findId: string, mutationId: string?, origin: CFrame?, sizeId: string?): Model
	local findDef = GameConfig.FindsById[findId] or GameConfig.FINDS[1]
	local mutId = mutationId or "Normal"
	local baseCF = origin or CFrame.new()

	local model = Instance.new("Model")
	model.Name = findDef.id

	local root = makePart({
		name = "Root",
		size = Vector3.new(0.25, 1.85, 1.85),
		cframe = baseCF * CFrame.new(0, 0.125, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color = Color3.fromRGB(70, 72, 82),
		material = Enum.Material.Slate,
		shape = Enum.PartType.Cylinder,
		parent = model,
	})
	model.PrimaryPart = root

	local usedTemplate = tryAttachStudioTemplate(model, findDef.id, baseCF)
	if not usedTemplate then
		buildProceduralGeometry(model, findDef.shapeStyle, findDef.primaryColor, findDef.accentColor, baseCF)
		tagProceduralAccents(model, root, findDef.primaryColor, findDef.accentColor)
	end

	applyMutationEffects(model, root, mutId, baseCF)
	if sizeId and sizeId ~= "Normal" and GameConfig.SizesById then
		local szDef = GameConfig.SizesById[sizeId]
		if szDef and math.abs(szDef.visualScale - 1.0) > 1e-3 then
			model.WorldPivot = baseCF
			model:ScaleTo(szDef.visualScale)
		end
	end
	return model
end

local TIER_VIEWPORT_LIGHTING: { [string]: { ambient: Color3, light: Color3, dir: Vector3 } } = {
	Normal = {
		ambient = Color3.fromRGB(185, 190, 200),
		light = Color3.fromRGB(255, 252, 244),
		dir = Vector3.new(-1, -1.3, -1),
	},
	Golden = {
		ambient = Color3.fromRGB(205, 185, 140),
		light = Color3.fromRGB(255, 232, 168),
		dir = Vector3.new(-0.8, -1.4, -1.0),
	},
	Crystalline = {
		ambient = Color3.fromRGB(165, 212, 235),
		light = Color3.fromRGB(220, 248, 255),
		dir = Vector3.new(-1.1, -1.2, -0.9),
	},
	Molten = {
		ambient = Color3.fromRGB(165, 108, 92),
		light = Color3.fromRGB(255, 178, 118),
		dir = Vector3.new(-0.9, -1.1, -1.1),
	},
	Void = {
		ambient = Color3.fromRGB(152, 128, 205),
		light = Color3.fromRGB(226, 175, 255),
		dir = Vector3.new(-1.0, -1.3, -0.8),
	},
}

function ModelFactory.animateTierAccents(model: Model, elapsed: number)
	local primary = model.PrimaryPart
	local accents = model:FindFirstChild("TierAccents")
	if not primary or not accents then
		return
	end
	local originPos = primary.Position - Vector3.new(0, 0.125, 0)
	local originCF = CFrame.new(originPos)

	for _, child in ipairs(accents:GetChildren()) do
		if child:IsA("BasePart") then
			local orbitR = child:GetAttribute("OrbitRadius") :: number?
			if orbitR then
				local orbitY = (child:GetAttribute("OrbitY") :: number?) or 1.2
				local speed = (child:GetAttribute("OrbitSpeed") :: number?) or 1.2
				local phase = (child:GetAttribute("OrbitPhase") :: number?) or 0
				local angle = phase + elapsed * speed
				local bob = math.sin(elapsed * 2.2 + phase) * 0.10
				child.CFrame = originCF
					* CFrame.new(math.cos(angle) * orbitR, orbitY + bob, math.sin(angle) * orbitR)
					* CFrame.Angles(elapsed * 1.4 + phase, angle, elapsed * 0.9)
			else
				local ringR = child:GetAttribute("RingRadius") :: number?
				if ringR then
					local tiltX = (child:GetAttribute("RingTiltX") :: number?) or 0
					local tiltZ = (child:GetAttribute("RingTiltZ") :: number?) or 0
					local speed = (child:GetAttribute("RingSpeed") :: number?) or 1.0
					local centerY = (child:GetAttribute("RingCenterY") :: number?) or 1.35
					local baseAngle = (child:GetAttribute("RingAngle") :: number?) or 0
					local a = baseAngle + elapsed * speed
					child.CFrame = originCF
						* CFrame.new(0, centerY, 0)
						* CFrame.Angles(tiltX, 0, tiltZ)
						* CFrame.Angles(0, a, 0)
						* CFrame.new(ringR, 0, 0)
				end
			end
		end
	end
end

function ModelFactory.frameModelInViewport(
	viewport: ViewportFrame,
	findId: string,
	mutationId: string?,
	yawRad: number?
): (Model, Camera, CFrame)
	for _, child in ipairs(viewport:GetChildren()) do
		if child:IsA("Model") or child:IsA("BasePart") then
			child:Destroy()
		end
	end

	local mutId = mutationId or "Normal"
	local lightPreset = TIER_VIEWPORT_LIGHTING[mutId] or TIER_VIEWPORT_LIGHTING.Normal

	local cam = viewport:FindFirstChildOfClass("Camera")
	if not cam then
		cam = Instance.new("Camera")
		cam.Parent = viewport
	end
	cam.FieldOfView = 42
	viewport.CurrentCamera = cam
	viewport.Ambient = lightPreset.ambient
	viewport.LightColor = lightPreset.light
	viewport.LightDirection = lightPreset.dir

	local model = ModelFactory.buildFindModel(findId, mutId, CFrame.new())
	model.Parent = viewport

	local bbCF, bbSize = model:GetBoundingBox()
	local center = bbCF.Position
	local radius = math.max(0.8, bbSize.Magnitude * 0.5)
	local dist = math.max(2.7, (radius / math.sin(math.rad(21))) * 0.94)
	cam.CFrame = CFrame.lookAt(
		center + Vector3.new(dist * 0.34, dist * 0.30, -dist * 0.89),
		center
	)

	local basePivot = model:GetPivot()
	if yawRad and yawRad ~= 0 then
		model:PivotTo(CFrame.Angles(0, yawRad, 0) * basePivot)
	end

	return model, cam, basePivot
end

function ModelFactory.buildHeldFindModel(findId: string, mutationId: string?, sizeId: string?): Model
	local model = ModelFactory.buildFindModel(findId, mutationId, CFrame.new())
	local visualScale = 1.0
	if sizeId and GameConfig.SizesById and GameConfig.SizesById[sizeId] then
		visualScale = GameConfig.SizesById[sizeId].visualScale
	end
	local heldScale = math.clamp(0.85 * (visualScale ^ 0.7), 0.72, 1.45)
	pcall(function()
		model:ScaleTo(heldScale)
	end)

	local primary = model.PrimaryPart
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.Massless = true
			if primary and desc ~= primary then
				local wc = Instance.new("WeldConstraint")
				wc.Part0 = primary
				wc.Part1 = desc
				wc.Parent = primary
			end
		end
	end

	return model
end

local function makeVerticalCylinder(
	parent: Instance,
	baseCF: CFrame,
	localPos: Vector3,
	height: number,
	diameter: number,
	color: Color3,
	material: Enum.Material,
	name: string,
	transparency: number?,
	castShadow: boolean?
): BasePart
	return makePart({
		name = name,
		size = Vector3.new(height, diameter, diameter),
		cframe = baseCF * CFrame.new(localPos) * CFrame.Angles(0, 0, math.rad(90)),
		color = color,
		material = material,
		shape = Enum.PartType.Cylinder,
		transparency = transparency,
		castShadow = castShadow,
		parent = parent,
	})
end

local function makeDrillRing(
	parent: Instance,
	centerCF: CFrame,
	radius: number,
	tubeWidth: number,
	tubeHeight: number,
	segments: number,
	color: Color3,
	material: Enum.Material,
	namePrefix: string,
	castShadow: boolean?,
	transparency: number?
)
	local segLen = 2 * radius * math.tan(math.pi / segments) * 1.14
	for i = 1, segments do
		local angle = (i - 1) * (math.pi * 2 / segments)
		makePart({
			name = namePrefix .. "_" .. i,
			size = Vector3.new(segLen, tubeHeight, tubeWidth),
			cframe = centerCF * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, radius),
			color = color,
			material = material,
			transparency = transparency,
			castShadow = castShadow,
			parent = parent,
		})
	end
end

type HelixFluteParams = {
	fluteCount: number,
	steps: number,
	yTop: number,
	yBottom: number,
	rTop: number,
	rBottom: number,
	turns: number,
	bladeOut: number,
	bladeThick: number,
	color: Color3,
	material: Enum.Material,
	castShadow: boolean?,
	namePrefix: string?,
}

local function makeHelixFlutes(parent: Instance, baseCF: CFrame, params: HelixFluteParams)
	local steps = math.max(2, params.steps)
	local prefix = params.namePrefix or "Flute"
	local totalAngle = params.turns * math.pi * 2

	for f = 1, params.fluteCount do
		local phaseOffset = (f - 1) * (math.pi * 2 / params.fluteCount)
		for i = 0, steps - 1 do
			local t0 = i / steps
			local t1 = (i + 1) / steps
			local y0 = params.yTop + (params.yBottom - params.yTop) * t0
			local y1 = params.yTop + (params.yBottom - params.yTop) * t1
			local r0 = math.max(0.12, params.rTop + (params.rBottom - params.rTop) * t0)
			local r1 = math.max(0.12, params.rTop + (params.rBottom - params.rTop) * t1)
			local a0 = phaseOffset + t0 * totalAngle
			local a1 = phaseOffset + t1 * totalAngle

			local p0 = Vector3.new(math.cos(a0) * r0, y0, math.sin(a0) * r0)
			local p1 = Vector3.new(math.cos(a1) * r1, y1, math.sin(a1) * r1)
			local diff = p1 - p0
			local segLen = diff.Magnitude
			if segLen > 1e-4 then
				local mid = (p0 + p1) * 0.5
				local forward = diff.Unit
				local radial = Vector3.new(mid.X, 0, mid.Z)
				local outward = if radial.Magnitude > 1e-4 then radial.Unit else Vector3.new(1, 0, 0)
				local vZ = -forward
				local crossOut = vZ:Cross(outward)
				local vY = if crossOut.Magnitude > 1e-4 then crossOut.Unit else Vector3.new(0, 1, 0)
				local vX = vY:Cross(vZ).Unit
				local pos = mid + vX * (params.bladeOut * 0.32)

				makePart({
					name = string.format("%s_%d_%d", prefix, f, i + 1),
					size = Vector3.new(params.bladeOut, params.bladeThick, segLen * 1.22),
					cframe = baseCF * CFrame.fromMatrix(pos, vX, vY, vZ),
					color = params.color,
					material = params.material,
					castShadow = params.castShadow,
					parent = parent,
				})
			end
		end
	end
end

local function makeAnimGroup(
	animFolder: Folder,
	name: string,
	baseCF: CFrame,
	offsetY: number,
	spinMult: number,
	tiltX: number,
	tiltZ: number,
	pulseAmp: number?,
	pulseFreq: number?,
	pulsePhase: number?
): (Model, BasePart)
	local group = Instance.new("Model")
	group.Name = name
	local groupRoot = makePart({
		name = "GroupRoot",
		size = Vector3.new(0.2, 0.2, 0.2),
		cframe = baseCF * CFrame.new(0, offsetY, 0) * CFrame.Angles(tiltX, 0, tiltZ),
		color = Color3.new(1, 1, 1),
		transparency = 1,
		castShadow = false,
		parent = group,
	})
	group.PrimaryPart = groupRoot
	group:SetAttribute("OffsetY", offsetY)
	group:SetAttribute("SpinMult", spinMult)
	group:SetAttribute("TiltX", tiltX)
	group:SetAttribute("TiltZ", tiltZ)
	group:SetAttribute("PulseAmp", pulseAmp or 0)
	group:SetAttribute("PulseFreq", pulseFreq or 0)
	group:SetAttribute("PulsePhase", pulsePhase or 0)
	group.Parent = animFolder
	return group, groupRoot
end

local function buildSharedTopAssembly(
	model: Model,
	baseCF: CFrame,
	collarColor: Color3,
	trimColor: Color3,
	shankColor: Color3,
	collarMat: Enum.Material,
	castShadow: boolean,
	tierScale: number?
)
	local s = tierScale or 1.0
	local yBase = 1.15 * s
	makeVerticalCylinder(model, baseCF, Vector3.new(0, yBase + 1.45 * s, 0), 0.90 * s, 1.08 * s, shankColor, collarMat, "DriveShank", nil, castShadow)
	makeVerticalCylinder(model, baseCF, Vector3.new(0, yBase + 1.98 * s, 0), 0.16 * s, 0.84 * s, trimColor, Enum.Material.Metal, "ShankCap", nil, castShadow)
	makeVerticalCylinder(model, baseCF, Vector3.new(0, yBase + 1.38 * s, 0), 0.14 * s, 1.24 * s, trimColor, Enum.Material.Metal, "RetainerRing", nil, castShadow)

	makeVerticalCylinder(model, baseCF, Vector3.new(0, yBase + 0.60 * s, 0), 0.82 * s, 2.38 * s, collarColor, collarMat, "ChuckCollar", nil, castShadow)
	makeVerticalCylinder(model, baseCF, Vector3.new(0, yBase + 0.08 * s, 0), 0.24 * s, 2.74 * s, trimColor, Enum.Material.Metal, "CollarFlange", nil, castShadow)

	local boltCount = if s >= 1.25 then 8 elseif s <= 0.85 then 4 else 6
	for i = 1, boltCount do
		local angle = (i - 1) * (math.pi * 2 / boltCount)
		makePart({
			name = "CollarBolt_" .. i,
			size = Vector3.new(0.24 * s, 0.24 * s, 0.28 * s),
			cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(0, yBase + 0.60 * s, 1.21 * s),
			color = trimColor,
			material = Enum.Material.Metal,
			castShadow = castShadow,
			parent = model,
		})
	end
end

local function buildTaperedCore(
	model: Model,
	baseCF: CFrame,
	yTop: number,
	yBottom: number,
	dTop: number,
	dBottom: number,
	steps: number,
	color: Color3,
	material: Enum.Material,
	castShadow: boolean
)
	local totalH = yTop - yBottom
	local stepH = (totalH / steps) * 1.06
	for i = 1, steps do
		local frac = (i - 0.5) / steps
		local y = yTop - totalH * frac
		local d = dTop + (dBottom - dTop) * frac
		makeVerticalCylinder(model, baseCF, Vector3.new(0, y, 0), stepH, d, color, material, "CoreSeg_" .. i, nil, castShadow)
	end
end

local function buildPointedTip(
	model: Model,
	baseCF: CFrame,
	yTop: number,
	yBottom: number,
	dTop: number,
	color: Color3,
	material: Enum.Material,
	castShadow: boolean
)
	local h = yTop - yBottom
	local steps = 3
	local stepH = (h / steps) * 1.08
	for i = 1, steps do
		local frac = (i - 0.5) / steps
		local y = yTop - h * frac
		local d = math.max(0.18, dTop * (1 - frac * 0.86))
		makeVerticalCylinder(model, baseCF, Vector3.new(0, y, 0), stepH, d, color, material, "TipSeg_" .. i, nil, castShadow)
	end
end

local function addPlungeVfx(
	root: BasePart,
	tipAnchor: BasePart,
	bitDef: GameConfig.DrillBitDef
)
	local order = bitDef.order

	if order >= 2 then
		local rimRadius = if order >= 5 then 1.35 else 1.25
		local attCollar = Instance.new("Attachment")
		attCollar.Name = "TrailCollar"
		attCollar.Position = Vector3.new(rimRadius, 1.15, 0)
		attCollar.Parent = root

		local attTip = Instance.new("Attachment")
		attTip.Name = "TrailTip"
		attTip.Position = Vector3.new(0, 0.25, 0)
		attTip.Parent = tipAnchor

		local trail = Instance.new("Trail")
		trail.Name = "DrillEdgeTrail"
		trail.Attachment0 = attCollar
		trail.Attachment1 = attTip
		trail.Color = ColorSequence.new(bitDef.accentColor, bitDef.color)
		trail.Lifetime = if order >= 6 then 0.24 else 0.16
		trail.LightEmission = if order >= 4 then 0.85 else 0.35
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if order >= 5 then 0.25 else 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.7),
			NumberSequenceKeypoint.new(1, 0.1),
		})
		trail.Parent = root
	end

	if order >= 3 then
		local attCollarB = Instance.new("Attachment")
		attCollarB.Name = "TrailCollarB"
		attCollarB.Position = Vector3.new(-1.25, 1.15, 0)
		attCollarB.Parent = root

		local attTipB = Instance.new("Attachment")
		attTipB.Name = "TrailTipB"
		attTipB.Position = Vector3.new(0, 0.45, 0)
		attTipB.Parent = tipAnchor

		local trailB = Instance.new("Trail")
		trailB.Name = "DrillEdgeTrailB"
		trailB.Attachment0 = attCollarB
		trailB.Attachment1 = attTipB
		trailB.Color = ColorSequence.new(bitDef.color, bitDef.accentColor)
		trailB.Lifetime = if order >= 6 then 0.22 else 0.14
		trailB.LightEmission = if order >= 5 then 0.9 else 0.45
		trailB.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		})
		trailB.Parent = root
	end

	if order >= 3 then
		local light = Instance.new("PointLight")
		light.Name = "DrillGlow"
		light.Color = if order >= 5 then bitDef.color else bitDef.accentColor
		light.Range = 14 + (order - 2) * 3
		light.Brightness = 1.1 + (order - 2) * 0.35
		light.Shadows = false
		light.Parent = tipAnchor
	end

	if order >= 4 then
		local aura = Instance.new("ParticleEmitter")
		aura.Name = "BitAura"
		aura.Color = ColorSequence.new(bitDef.color, bitDef.accentColor)
		aura.Rate = 14 + (order - 4) * 8
		aura.Lifetime = NumberRange.new(0.35, 0.75)
		aura.Speed = NumberRange.new(2.5, 6.5)
		aura.SpreadAngle = Vector2.new(180, 180)
		aura.LightEmission = 0.85
		aura.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.32 + (order - 4) * 0.05),
			NumberSequenceKeypoint.new(1, 0),
		})
		aura.Parent = tipAnchor
	end
end

local DRILL_BIT_SCALES: { [string]: number } = {
	rust_auger = 0.78,
	iron_spiral = 0.90,
	tungsten_bore = 1.02,
	diamond_crown = 1.14,
	laser_cone = 1.26,
	seismic_lance = 1.38,
	chrono_drill = 1.50,
	void_core = 1.64,
	prismatic_bit = 1.68,
	titan_bit = 1.78,
	deep_drop_charge = 1.88,
}

function ModelFactory.getDrillBitScale(bitId: string): number
	local bitDef = GameConfig.BitsById[bitId] or GameConfig.DRILL_BITS[1]
	return DRILL_BIT_SCALES[bitDef.id] or (0.78 + math.clamp(bitDef.order - 1, 0, 10) * 0.11)
end

function ModelFactory.updateDrillBitAnimation(model: Model, baseCFrame: CFrame, spinAngle: number, elapsed: number)
	local animFolder = model:FindFirstChild("AnimGroups")
	if not animFolder then
		return
	end
	local scale = model:GetScale()
	for _, group in ipairs(animFolder:GetChildren()) do
		if group:IsA("Model") then
			local offsetY = (group:GetAttribute("OffsetY") :: number?) or 0
			local spinMult = (group:GetAttribute("SpinMult") :: number?) or 1
			local tiltX = (group:GetAttribute("TiltX") :: number?) or 0
			local tiltZ = (group:GetAttribute("TiltZ") :: number?) or 0
			local pulseAmp = (group:GetAttribute("PulseAmp") :: number?) or 0
			local pulseFreq = (group:GetAttribute("PulseFreq") :: number?) or 0
			local pulsePhase = (group:GetAttribute("PulsePhase") :: number?) or 0

			local pulse = if pulseAmp ~= 0 then math.sin(elapsed * pulseFreq + pulsePhase) * pulseAmp else 0
			group:PivotTo(
				baseCFrame
					* CFrame.new(0, (offsetY + pulse) * scale, 0)
					* CFrame.Angles(tiltX, spinAngle * spinMult + pulsePhase, tiltZ)
			)
		end
	end
end

function ModelFactory.buildDrillBitModel(bitId: string, origin: CFrame?, options: DrillBitBuildOptions?): Model
	local bitDef = GameConfig.BitsById[bitId] or GameConfig.DRILL_BITS[1]
	local baseCF = origin or CFrame.new()
	local previewMode = if options and options.previewMode then true else false
	local includeVfx = if previewMode then false elseif options and options.includeVfx ~= nil then options.includeVfx else true
	local castShadow = not previewMode

	local model = Instance.new("Model")
	model.Name = "DrillBit_" .. bitDef.id

	local root = makePart({
		name = "Root",
		size = Vector3.new(0.4, 0.4, 0.4),
		cframe = baseCF,
		color = bitDef.color,
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = root

	local c1 = bitDef.color
	local c2 = bitDef.accentColor
	local id = bitDef.id
	local tipY = -3.15

	local animFolder = Instance.new("Folder")
	animFolder.Name = "AnimGroups"
	animFolder.Parent = model

	if id == "rust_auger" then
		-- T1: Humble, compact, weathered scrapyard corkscrew auger
		tipY = -2.45
		local darkRust = Color3.fromRGB(92, 54, 38)
		local wornIron = Color3.fromRGB(142, 128, 118)
		buildSharedTopAssembly(model, baseCF, darkRust, wornIron, c1, Enum.Material.CorrodedMetal, castShadow, 0.76)
		buildTaperedCore(model, baseCF, 0.85, -1.85, 0.86, 0.40, 5, darkRust, Enum.Material.CorrodedMetal, castShadow)
		makeHelixFlutes(model, baseCF, {
			fluteCount = 1,
			steps = 14,
			yTop = 0.78,
			yBottom = -1.80,
			rTop = 0.48,
			rBottom = 0.18,
			turns = 2.0,
			bladeOut = 0.50,
			bladeThick = 0.18,
			color = c1,
			material = Enum.Material.CorrodedMetal,
			castShadow = castShadow,
			namePrefix = "AugerBlade",
		})
		buildPointedTip(model, baseCF, -1.85, tipY, 0.46, c2, Enum.Material.Metal, castShadow)
	elseif id == "iron_spiral" then
		-- T2: Clean forged-steel double-helix workshop drill
		tipY = -3.05
		local gunmetal = Color3.fromRGB(74, 82, 96)
		buildSharedTopAssembly(model, baseCF, gunmetal, c2, c1, Enum.Material.Metal, castShadow, 0.92)
		buildTaperedCore(model, baseCF, 1.04, -2.25, 1.24, 0.54, 5, gunmetal, Enum.Material.Metal, castShadow)
		makeHelixFlutes(model, baseCF, {
			fluteCount = 2,
			steps = 14,
			yTop = 0.98,
			yBottom = -2.20,
			rTop = 0.68,
			rBottom = 0.24,
			turns = 1.9,
			bladeOut = 0.62,
			bladeThick = 0.22,
			color = c1,
			material = Enum.Material.Metal,
			castShadow = castShadow,
			namePrefix = "TwistFlute",
		})
		buildPointedTip(model, baseCF, -2.25, tipY, 0.62, c2, Enum.Material.Metal, castShadow)
	elseif id == "tungsten_bore" then
		-- T3: Chunky armored heavy-carbide bore with hazard bands & oversized saw teeth
		tipY = -3.38
		local darkSlate = Color3.fromRGB(48, 54, 66)
		buildSharedTopAssembly(model, baseCF, darkSlate, c2, c1, Enum.Material.Metal, castShadow, 1.08)
		makeVerticalCylinder(model, baseCF, Vector3.new(0, 1.62, 0), 0.24, 2.74, c2, Enum.Material.Neon, "HeatBand", nil, castShadow)
		-- Armored shoulder plates around the collar
		for i = 1, 6 do
			local a = (i - 1) * (math.pi * 2 / 6)
			makePart({
				name = "ArmorPlate_" .. i,
				size = Vector3.new(0.46, 0.92, 0.34),
				cframe = baseCF * CFrame.Angles(0, a, 0) * CFrame.new(1.42, 1.42, 0) * CFrame.Angles(0, 0, math.rad(-14)),
				color = c1,
				material = Enum.Material.Metal,
				castShadow = castShadow,
				parent = model,
			})
		end
		buildTaperedCore(model, baseCF, 1.18, -2.52, 1.72, 0.74, 5, darkSlate, Enum.Material.Metal, castShadow)
		makeHelixFlutes(model, baseCF, {
			fluteCount = 3,
			steps = 10,
			yTop = 1.12,
			yBottom = -2.42,
			rTop = 0.88,
			rBottom = 0.36,
			turns = 1.2,
			bladeOut = 0.62,
			bladeThick = 0.26,
			color = c1,
			material = Enum.Material.Metal,
			castShadow = castShadow,
			namePrefix = "BoreRib",
		})
		for f = 1, 3 do
			local phase = (f - 1) * (math.pi * 2 / 3)
			for k = 1, 4 do
				local frac = (k - 0.3) / 4.1
				local y = 1.02 - frac * 3.18
				local r = 0.96 - frac * 0.48 + 0.40
				local a = phase + frac * 1.2 * math.pi * 2
				makePart({
					name = string.format("CarbideTooth_%d_%d", f, k),
					size = Vector3.new(0.44, 0.44, 0.30),
					cframe = baseCF * CFrame.Angles(0, -a, 0) * CFrame.new(r, y, 0) * CFrame.Angles(0, 0, math.rad(-28)),
					color = c2,
					material = if k >= 3 then Enum.Material.Neon else Enum.Material.Metal,
					castShadow = castShadow,
					parent = model,
				})
			end
		end
		buildPointedTip(model, baseCF, -2.52, tipY, 0.82, c2, Enum.Material.Neon, castShadow)
	elseif id == "diamond_crown" then
		-- T4: Jeweled multi-spiked crystalline diamond crown & radiant faceted core
		tipY = -3.62
		local chromeDark = Color3.fromRGB(44, 76, 98)
		buildSharedTopAssembly(model, baseCF, chromeDark, c1, c2, Enum.Material.Metal, castShadow, 1.16)
		makeVerticalCylinder(model, baseCF, Vector3.new(0, 1.72, 0), 0.24, 2.95, c1, Enum.Material.Neon, "CrownTrim", nil, castShadow)
		-- Dramatic 6-prong crystal crown spikes flaring outward from the collar
		for i = 1, 6 do
			local a = (i - 1) * (math.pi * 2 / 6)
			makePart({
				name = "CrownSpike_" .. i,
				size = Vector3.new(0.36, 1.28, 0.36),
				cframe = baseCF * CFrame.Angles(0, a, 0) * CFrame.new(1.56, 2.08, 0) * CFrame.Angles(0, math.rad(45), math.rad(-26)),
				color = if i % 2 == 0 then c2 else c1,
				material = Enum.Material.Neon,
				castShadow = castShadow,
				parent = model,
			})
		end
		buildTaperedCore(model, baseCF, 1.25, -2.68, 1.66, 0.70, 5, c1, Enum.Material.Glass, castShadow)
		makeHelixFlutes(model, baseCF, {
			fluteCount = 3,
			steps = 9,
			yTop = 1.18,
			yBottom = -2.55,
			rTop = 0.86,
			rBottom = 0.34,
			turns = 1.3,
			bladeOut = 0.54,
			bladeThick = 0.22,
			color = Color3.fromRGB(185, 238, 255),
			material = Enum.Material.Metal,
			castShadow = castShadow,
			namePrefix = "CrownRidge",
		})
		for f = 1, 3 do
			local phase = (f - 1) * (math.pi * 2 / 3)
			for k = 1, 4 do
				local frac = (k - 0.28) / 4.1
				local y = 1.05 - frac * 3.30
				local r = 0.90 - frac * 0.45 + 0.42
				local a = phase + frac * 1.3 * math.pi * 2
				makePart({
					name = string.format("DiamondTooth_%d_%d", f, k),
					size = Vector3.new(0.40, 0.40, 0.40),
					cframe = baseCF * CFrame.Angles(0, -a, 0) * CFrame.new(r, y, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0),
					color = if k % 2 == 0 then c2 else c1,
					material = if k >= 2 then Enum.Material.Neon else Enum.Material.Glass,
					reflectance = 0.3,
					castShadow = castShadow,
					parent = model,
				})
			end
		end
		buildPointedTip(model, baseCF, -2.68, tipY, 0.86, c1, Enum.Material.Neon, castShadow)
		local crownHalo, crownHaloRoot = makeAnimGroup(animFolder, "DiamondHalo", baseCF, 0.15, -1.2, math.rad(12), 0)
		makeDrillRing(crownHalo, crownHaloRoot.CFrame, 1.68, 0.14, 0.14, 10, c2, Enum.Material.Neon, "DiaRing", castShadow)
	elseif id == "laser_cone" then
		-- T5: Sci-fi Plasma Cannon Drill with 4 wide emitter jaws & triple counter-rotating neon coils
		tipY = -3.98
		local emitterDark = Color3.fromRGB(40, 32, 52)
		buildSharedTopAssembly(model, baseCF, emitterDark, c2, Color3.fromRGB(108, 96, 128), Enum.Material.Metal, castShadow, 1.24)
		makeVerticalCylinder(model, baseCF, Vector3.new(0, 1.85, 0), 0.26, 3.10, c1, Enum.Material.Neon, "ReactorRing", nil, castShadow)
		buildTaperedCore(model, baseCF, 1.30, -2.90, 1.42, 0.48, 5, c1, Enum.Material.Neon, castShadow)
		buildPointedTip(model, baseCF, -2.90, tipY, 0.56, c2, Enum.Material.Neon, castShadow)
		for i = 1, 4 do
			local angle = (i - 1) * (math.pi * 0.5)
			local strutCF = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.12, -0.62, 0) * CFrame.Angles(0, 0, math.rad(18))
			makePart({
				name = "EmitterStrut_" .. i,
				size = Vector3.new(0.32, 3.85, 0.34),
				cframe = strutCF,
				color = emitterDark,
				material = Enum.Material.Metal,
				castShadow = castShadow,
				parent = model,
			})
			makePart({
				name = "EmitterFin_" .. i,
				size = Vector3.new(0.20, 2.35, 0.56),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.48, 0.22, 0) * CFrame.Angles(0, 0, math.rad(20)),
				color = c2,
				material = Enum.Material.Neon,
				castShadow = castShadow,
				parent = model,
			})
		end
		makeDrillRing(model, baseCF * CFrame.new(0, -2.25, 0), 0.90, 0.24, 0.26, 10, emitterDark, Enum.Material.Metal, "FocusRing", castShadow)
		local coil1, coil1Root = makeAnimGroup(animFolder, "ThermalCoil1", baseCF, 0.45, -1.9, math.rad(14), 0)
		makeDrillRing(coil1, coil1Root.CFrame, 1.82, 0.18, 0.18, 12, c2, Enum.Material.Neon, "CoilA", castShadow)
		local coil2, coil2Root = makeAnimGroup(animFolder, "ThermalCoil2", baseCF, -0.75, 1.7, math.rad(-14), 0)
		makeDrillRing(coil2, coil2Root.CFrame, 1.54, 0.17, 0.17, 12, c1, Enum.Material.Neon, "CoilB", castShadow)
		local coil3, coil3Root = makeAnimGroup(animFolder, "ThermalCoil3", baseCF, -1.90, -2.2, math.rad(10), 0)
		makeDrillRing(coil3, coil3Root.CFrame, 1.22, 0.15, 0.15, 10, c2, Enum.Material.Neon, "CoilC", castShadow)
	elseif id == "seismic_lance" then
		-- T6: Colossal Tectonic Pile-Driver with huge flared pistons & 4 pumping shockwave rings
		tipY = -4.25
		local armorDark = Color3.fromRGB(52, 44, 46)
		buildSharedTopAssembly(model, baseCF, armorDark, c1, Color3.fromRGB(122, 112, 114), Enum.Material.Metal, castShadow, 1.32)
		makeVerticalCylinder(model, baseCF, Vector3.new(0, 1.98, 0), 0.30, 3.35, c2, Enum.Material.Neon, "SeismicCrownGlow", nil, castShadow)
		buildTaperedCore(model, baseCF, 1.38, -3.15, 1.56, 0.52, 6, armorDark, Enum.Material.Metal, castShadow)
		for i = 1, 4 do
			local angle = (i - 1) * (math.pi * 0.5)
			-- Massive flared hydraulic piston arms
			makePart({
				name = "PistonHousing_" .. i,
				size = Vector3.new(0.54, 1.65, 0.54),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.48, 1.15, 0) * CFrame.Angles(0, 0, math.rad(-16)),
				color = armorDark,
				material = Enum.Material.Metal,
				castShadow = castShadow,
				parent = model,
			})
			makePart({
				name = "KineticFinUpper_" .. i,
				size = Vector3.new(0.88, 2.35, 0.28),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.06, 0.18, 0) * CFrame.Angles(0, 0, math.rad(14)),
				color = c1,
				material = Enum.Material.Metal,
				castShadow = castShadow,
				parent = model,
			})
			makePart({
				name = "KineticFinLower_" .. i,
				size = Vector3.new(0.62, 1.85, 0.24),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(0.68, -1.75, 0) * CFrame.Angles(0, 0, math.rad(15)),
				color = c2,
				material = Enum.Material.Neon,
				castShadow = castShadow,
				parent = model,
			})
		end
		buildPointedTip(model, baseCF, -3.15, tipY, 0.62, c2, Enum.Material.Neon, castShadow)
		local ringSpecs = {
			{ y = 0.55, r = 2.02, spin = -1.7, phase = 0.0 },
			{ y = -0.45, r = 1.76, spin = 1.6, phase = 1.5 },
			{ y = -1.45, r = 1.46, spin = -1.9, phase = 3.0 },
			{ y = -2.40, r = 1.14, spin = 2.1, phase = 4.5 },
		}
		for idx, spec in ipairs(ringSpecs) do
			local grp, grpRoot = makeAnimGroup(animFolder, "SonicRing_" .. idx, baseCF, spec.y, spec.spin, 0, 0, 0.22, 4.6, spec.phase)
			makeDrillRing(grp, grpRoot.CFrame, spec.r, 0.20, 0.20, 12, if idx % 2 == 0 then c2 else c1, Enum.Material.Neon, "SonicSeg", castShadow)
		end
	elseif id == "chrono_drill" then
		-- T7: Arcane Time-Crystal Astrolabe with 8 levitating monoliths & triple intersecting gyroscopic rings
		tipY = -4.35
		local alloySlate = Color3.fromRGB(40, 66, 72)
		buildSharedTopAssembly(model, baseCF, alloySlate, c2, c1, Enum.Material.Metal, castShadow, 1.38)
		makeVerticalCylinder(model, baseCF, Vector3.new(0, 2.05, 0), 0.28, 3.45, c1, Enum.Material.Neon, "ChronoCollarGlow", nil, castShadow)
		buildTaperedCore(model, baseCF, 1.45, -3.20, 1.56, 0.48, 5, c1, Enum.Material.Glass, castShadow)
		for i = 1, 4 do
			local angle = (i - 1) * (math.pi * 0.5)
			makePart({
				name = "PrismRib_" .. i,
				size = Vector3.new(0.36, 3.85, 0.28),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(0.74, -0.78, 0) * CFrame.Angles(0, 0, math.rad(13)),
				color = c2,
				material = Enum.Material.Neon,
				castShadow = castShadow,
				parent = model,
			})
		end
		buildPointedTip(model, baseCF, -3.20, tipY, 0.56, c2, Enum.Material.Neon, castShadow)
		local shardOrbit, shardOrbitRoot = makeAnimGroup(animFolder, "ChronoShards", baseCF, -0.55, -1.7, 0, 0, 0.16, 3.2, 0.4)
		for i = 1, 8 do
			local a = (i - 1) * (math.pi * 2 / 8)
			local yOff = if i % 2 == 0 then 0.72 else -0.72
			makePart({
				name = "OrbitShard_" .. i,
				size = Vector3.new(0.34, 1.32, 0.34),
				cframe = shardOrbitRoot.CFrame * CFrame.Angles(0, a, 0) * CFrame.new(1.88, yOff, 0) * CFrame.Angles(math.rad(22), 0, math.rad(-18)),
				color = if i % 2 == 0 then c2 else c1,
				material = Enum.Material.Neon,
				castShadow = castShadow,
				parent = shardOrbit,
			})
		end
		local halo1, halo1Root = makeAnimGroup(animFolder, "ChronoHalo1", baseCF, -0.25, 1.6, math.rad(28), math.rad(18))
		makeDrillRing(halo1, halo1Root.CFrame, 2.22, 0.16, 0.16, 14, c2, Enum.Material.Neon, "HaloA", castShadow)
		local halo2, halo2Root = makeAnimGroup(animFolder, "ChronoHalo2", baseCF, -0.95, -1.9, math.rad(-26), math.rad(-20))
		makeDrillRing(halo2, halo2Root.CFrame, 1.90, 0.16, 0.16, 12, c1, Enum.Material.Neon, "HaloB", castShadow)
		local halo3, halo3Root = makeAnimGroup(animFolder, "ChronoHalo3", baseCF, -1.75, 2.3, math.rad(18), math.rad(-24))
		makeDrillRing(halo3, halo3Root.CFrame, 1.48, 0.14, 0.14, 10, c2, Enum.Material.Neon, "HaloC", castShadow)
	elseif id == "prismatic_bit" then
		-- T9 Special (GUARANTEED MUTATION): Radiant 6-Wing Rainbow Crystal Star
		tipY = -4.30
		local darkPrism = Color3.fromRGB(48, 34, 78)
		buildSharedTopAssembly(model, baseCF, darkPrism, c2, c1, Enum.Material.Metal, castShadow, 1.34)
		makeVerticalCylinder(model, baseCF, Vector3.new(0, 2.00, 0), 0.28, 3.38, c2, Enum.Material.Neon, "PrismCrownGlow", nil, castShadow)
		buildTaperedCore(model, baseCF, 1.42, -3.15, 1.56, 0.50, 5, Color3.fromRGB(240, 248, 255), Enum.Material.Glass, castShadow)
		local bladeColors = {
			Color3.fromRGB(85, 245, 255),
			Color3.fromRGB(255, 80, 230),
			Color3.fromRGB(255, 224, 65),
			Color3.fromRGB(95, 255, 130),
			Color3.fromRGB(165, 105, 255),
			Color3.fromRGB(255, 115, 85),
		}
		for i = 1, 6 do
			local angle = (i - 1) * (math.pi * 2 / 6)
			makePart({
				name = "PrismBlade_" .. i,
				size = Vector3.new(0.32, 3.75, 1.05),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.12, -0.55, 0) * CFrame.Angles(0, 0, math.rad(20)),
				color = bladeColors[i],
				material = Enum.Material.Neon,
				castShadow = castShadow,
				parent = model,
			})
		end
		buildPointedTip(model, baseCF, -3.15, tipY, 0.58, c2, Enum.Material.Neon, castShadow)
		local pRing1, pRing1Root = makeAnimGroup(animFolder, "PrismHalo1", baseCF, -0.20, -1.9, math.rad(26), math.rad(16))
		makeDrillRing(pRing1, pRing1Root.CFrame, 2.18, 0.16, 0.16, 12, c1, Enum.Material.Neon, "PrismOrbA", castShadow)
		local pRing2, pRing2Root = makeAnimGroup(animFolder, "PrismHalo2", baseCF, -0.90, 2.1, math.rad(-24), math.rad(-18))
		makeDrillRing(pRing2, pRing2Root.CFrame, 1.82, 0.15, 0.15, 12, c2, Enum.Material.Neon, "PrismOrbB", castShadow)
	elseif id == "titan_bit" then
		-- T10 Special (GUARANTEED HUGE+): Massive Ultra-Wide Heavyweight Juggernaut Bore
		tipY = -4.25
		local ironDark = Color3.fromRGB(48, 50, 62)
		buildSharedTopAssembly(model, baseCF, ironDark, c1, c2, Enum.Material.Metal, castShadow, 1.54)
		makeVerticalCylinder(model, baseCF, Vector3.new(0, 2.28, 0), 0.36, 4.05, c1, Enum.Material.Neon, "TitanAnvilBand", nil, castShadow)
		buildTaperedCore(model, baseCF, 1.60, -3.05, 2.38, 0.96, 5, ironDark, Enum.Material.Metal, castShadow)
		for i = 1, 6 do
			local angle = (i - 1) * (math.pi * 2 / 6)
			makePart({
				name = "TitanFlange_" .. i,
				size = Vector3.new(0.64, 3.65, 1.15),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.42, -0.58, 0) * CFrame.Angles(0, 0, math.rad(16)),
				color = c1,
				material = Enum.Material.Metal,
				castShadow = castShadow,
				parent = model,
			})
			makePart({
				name = "TitanTrim_" .. i,
				size = Vector3.new(0.24, 2.40, 0.34),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.78, -0.35, 0) * CFrame.Angles(0, 0, math.rad(16)),
				color = c2,
				material = Enum.Material.Neon,
				castShadow = castShadow,
				parent = model,
			})
		end
		buildPointedTip(model, baseCF, -3.05, tipY, 1.04, c2, Enum.Material.Neon, castShadow)
		local gRing1, gRing1Root = makeAnimGroup(animFolder, "TitanGravityRing1", baseCF, -0.35, 1.4, math.rad(-14), 0, 0.18, 3.0, 0)
		makeDrillRing(gRing1, gRing1Root.CFrame, 2.38, 0.26, 0.22, 14, c1, Enum.Material.Neon, "TitanOrbA", castShadow)
		local gRing2, gRing2Root = makeAnimGroup(animFolder, "TitanGravityRing2", baseCF, -1.65, -1.6, math.rad(14), 0, 0.16, 3.4, 2.2)
		makeDrillRing(gRing2, gRing2Root.CFrame, 1.92, 0.22, 0.18, 12, c2, Enum.Material.Neon, "TitanOrbB", castShadow)
	elseif id == "deep_drop_charge" then
		-- T11 Special (+4,500m DEPTH): Orbital Rocket-Boosted Warhead Drill
		tipY = -4.60
		local hullDark = Color3.fromRGB(46, 28, 30)
		buildSharedTopAssembly(model, baseCF, hullDark, c2, c1, Enum.Material.Metal, castShadow, 1.42)
		makeVerticalCylinder(model, baseCF, Vector3.new(0, 2.15, 0), 0.30, 3.55, c2, Enum.Material.Neon, "WarheadBand", nil, castShadow)
		buildTaperedCore(model, baseCF, 1.48, -3.35, 1.76, 0.60, 5, hullDark, Enum.Material.Metal, castShadow)
		for i = 1, 4 do
			local angle = (i - 1) * (math.pi * 0.5)
			-- Strapped-on rocket booster pods with glowing top afterburners
			makeVerticalCylinder(
				model,
				baseCF * CFrame.Angles(0, angle, 0),
				Vector3.new(1.52, 0.72, 0),
				2.35,
				0.78,
				c1,
				Enum.Material.Metal,
				"BoosterPod_" .. i,
				nil,
				castShadow
			)
			makeVerticalCylinder(
				model,
				baseCF * CFrame.Angles(0, angle, 0),
				Vector3.new(1.52, 2.02, 0),
				0.55,
				0.64,
				c2,
				Enum.Material.Neon,
				"BoosterFlame_" .. i,
				nil,
				castShadow
			)
			makePart({
				name = "ThrusterFin_" .. i,
				size = Vector3.new(0.28, 3.10, 1.25),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.22, -0.45, 0) * CFrame.Angles(0, 0, math.rad(20)),
				color = c1,
				material = Enum.Material.Metal,
				castShadow = castShadow,
				parent = model,
			})
			makePart({
				name = "ThrusterVent_" .. i,
				size = Vector3.new(0.20, 2.10, 0.44),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.30, -0.15, 0) * CFrame.Angles(0, 0, math.rad(20)),
				color = c2,
				material = Enum.Material.Neon,
				castShadow = castShadow,
				parent = model,
			})
		end
		buildPointedTip(model, baseCF, -3.35, tipY, 0.72, c2, Enum.Material.Neon, castShadow)
		local dRing1, dRing1Root = makeAnimGroup(animFolder, "RocketRing1", baseCF, 0.35, -2.5, math.rad(18), math.rad(-14))
		makeDrillRing(dRing1, dRing1Root.CFrame, 2.22, 0.20, 0.20, 12, c1, Enum.Material.Neon, "RocketPlasmaA", castShadow)
		local dRing2, dRing2Root = makeAnimGroup(animFolder, "RocketRing2", baseCF, -1.25, 2.8, math.rad(-16), math.rad(12))
		makeDrillRing(dRing2, dRing2Root.CFrame, 1.72, 0.18, 0.18, 12, c2, Enum.Material.Neon, "RocketPlasmaB", castShadow)
	else -- "void_core" (T8 Mythic: Reality-Tearing Black Hole Singularity Spire)
		tipY = -4.55
		local obsidian = Color3.fromRGB(24, 16, 38)
		buildSharedTopAssembly(model, baseCF, obsidian, c2, Color3.fromRGB(78, 46, 130), Enum.Material.Metal, castShadow, 1.46)
		makeVerticalCylinder(model, baseCF, Vector3.new(0, 2.20, 0), 0.30, 3.68, c2, Enum.Material.Neon, "VoidCollarGlow", nil, castShadow)
		-- 6 towering curved obsidian claws surrounding the singularity
		for i = 1, 6 do
			local angle = (i - 1) * (math.pi * 2 / 6)
			makePart({
				name = "VoidProng_" .. i,
				size = Vector3.new(0.36, 3.15, 0.38),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.52, 0.15, 0) * CFrame.Angles(0, 0, math.rad(16)),
				color = obsidian,
				material = Enum.Material.Metal,
				castShadow = castShadow,
				parent = model,
			})
			makePart({
				name = "VoidClawEdge_" .. i,
				size = Vector3.new(0.16, 2.15, 0.18),
				cframe = baseCF * CFrame.Angles(0, angle, 0) * CFrame.new(1.68, 0.35, 0) * CFrame.Angles(0, 0, math.rad(16)),
				color = c2,
				material = Enum.Material.Neon,
				castShadow = castShadow,
				parent = model,
			})
		end
		makePart({
			name = "SingularityCore",
			size = Vector3.new(1.65, 1.65, 1.65),
			cframe = baseCF * CFrame.new(0, -0.15, 0),
			color = Color3.fromRGB(10, 4, 20),
			material = Enum.Material.SmoothPlastic,
			shape = Enum.PartType.Ball,
			castShadow = castShadow,
			parent = model,
		})
		makePart({
			name = "SingularityShell",
			size = Vector3.new(2.15, 2.15, 2.15),
			cframe = baseCF * CFrame.new(0, -0.15, 0),
			color = c1,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			transparency = 0.38,
			castShadow = false,
			parent = model,
		})
		buildTaperedCore(model, baseCF, -1.25, -3.35, 1.24, 0.42, 4, obsidian, Enum.Material.Metal, castShadow)
		makeHelixFlutes(model, baseCF, {
			fluteCount = 3,
			steps = 12,
			yTop = 1.20,
			yBottom = -3.35,
			rTop = 1.28,
			rBottom = 0.26,
			turns = 1.85,
			bladeOut = 0.48,
			bladeThick = 0.20,
			color = c2,
			material = Enum.Material.Neon,
			castShadow = castShadow,
			namePrefix = "VoidSpiral",
		})
		buildPointedTip(model, baseCF, -3.35, tipY, 0.56, c2, Enum.Material.Neon, castShadow)
		-- 8 orbiting jagged obsidian shards
		local voidShards, voidShardsRoot = makeAnimGroup(animFolder, "VoidShards", baseCF, -0.15, 1.5, math.rad(10), 0, 0.14, 2.8, 0)
		for i = 1, 8 do
			local a = (i - 1) * (math.pi * 2 / 8)
			local yOff = if i % 2 == 0 then 0.85 else -0.85
			makePart({
				name = "VoidShard_" .. i,
				size = Vector3.new(0.32, 0.95, 0.32),
				cframe = voidShardsRoot.CFrame * CFrame.Angles(0, a, 0) * CFrame.new(2.22, yOff, 0) * CFrame.Angles(math.rad(28), math.rad(45), math.rad(-20)),
				color = if i % 2 == 0 then obsidian else c2,
				material = if i % 2 == 0 then Enum.Material.Metal else Enum.Material.Neon,
				castShadow = castShadow,
				parent = voidShards,
			})
		end
		-- 3 huge intersecting cosmic accretion rings
		local rift1, rift1Root = makeAnimGroup(animFolder, "VoidRift1", baseCF, -0.15, -2.1, math.rad(32), math.rad(20))
		makeDrillRing(rift1, rift1Root.CFrame, 2.48, 0.18, 0.18, 14, c2, Enum.Material.Neon, "RiftA", castShadow)
		local rift2, rift2Root = makeAnimGroup(animFolder, "VoidRift2", baseCF, -0.15, 1.9, math.rad(-30), math.rad(-22))
		makeDrillRing(rift2, rift2Root.CFrame, 2.22, 0.17, 0.17, 14, c1, Enum.Material.Neon, "RiftB", castShadow)
		local rift3, rift3Root = makeAnimGroup(animFolder, "VoidRift3", baseCF, -1.65, -2.5, math.rad(16), math.rad(-18))
		makeDrillRing(rift3, rift3Root.CFrame, 1.72, 0.15, 0.15, 12, c2, Enum.Material.Neon, "RiftC", castShadow)
	end

	local tipAnchor = makePart({
		name = "TipAnchor",
		size = Vector3.new(0.25, 0.25, 0.25),
		cframe = baseCF * CFrame.new(0, tipY, 0),
		color = c2,
		transparency = 1,
		castShadow = false,
		parent = model,
	})

	if includeVfx then
		addPlungeVfx(root, tipAnchor, bitDef)
	end

	return model
end

return ModelFactory
