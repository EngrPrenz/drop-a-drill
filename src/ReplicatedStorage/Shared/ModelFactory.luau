--!strict
-- Procedural 3D model builders for Drill Bits, Fossils, Crystals, Relics, and Quarry Boulders.

local GameConfig = require(script.Parent.GameConfig)

local ModelFactory = {}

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
}): Part
	local p = Instance.new("Part")
	p.Name = props.name or "Part"
	p.Size = props.size
	p.CFrame = props.cframe
	p.Color = props.color
	p.Material = props.material or Enum.Material.SmoothPlastic
	if props.shape then
		p.Shape = props.shape
	end
	p.Anchored = if props.anchored ~= nil then props.anchored else true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else false
	p.Transparency = props.transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.parent
	return p
end

local function applyMutationEffects(model: Model, primary: BasePart, mutationId: string)
	local mutDef = GameConfig.MUTATIONS[mutationId]
	if not mutDef or mutationId == "Normal" then
		return
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			if mutationId == "Golden" then
				desc.Color = desc.Color:Lerp(Color3.fromRGB(255, 212, 59), 0.72)
				desc.Material = Enum.Material.Metal
				desc.Reflectance = 0.25
			elseif mutationId == "Crystalline" then
				desc.Color = desc.Color:Lerp(Color3.fromRGB(80, 235, 255), 0.65)
				desc.Material = Enum.Material.Glass
				desc.Reflectance = 0.35
			elseif mutationId == "Molten" then
				desc.Color = desc.Color:Lerp(Color3.fromRGB(255, 105, 35), 0.72)
				desc.Material = Enum.Material.Neon
			elseif mutationId == "Void" then
				desc.Color = desc.Color:Lerp(Color3.fromRGB(165, 65, 255), 0.75)
				desc.Material = Enum.Material.Neon
			end
		end
	end

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "MutationSparkles"
	emitter.Color = ColorSequence.new(mutDef.color)
	emitter.Rate = 8
	emitter.Lifetime = NumberRange.new(0.6, 1.1)
	emitter.Speed = NumberRange.new(0.8, 1.8)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.LightEmission = 0.8
	emitter.Parent = primary
end

function ModelFactory.buildFindModel(findId: string, mutationId: string?, origin: CFrame?): Model
	local findDef = GameConfig.FindsById[findId] or GameConfig.FINDS[1]
	local mutId = mutationId or "Normal"
	local baseCF = origin or CFrame.new()

	local model = Instance.new("Model")
	model.Name = findDef.id

	local root = makePart({
		name = "Root",
		size = Vector3.new(1.8, 0.25, 1.8),
		cframe = baseCF * CFrame.new(0, 0.125, 0),
		color = Color3.fromRGB(70, 72, 82),
		material = Enum.Material.Slate,
		shape = Enum.PartType.Cylinder,
		parent = model,
	})
	root.Orientation = Vector3.new(0, 0, 90)
	root.CFrame = baseCF * CFrame.new(0, 0.125, 0) * CFrame.Angles(0, 0, math.rad(90))
	model.PrimaryPart = root

	local c1 = findDef.primaryColor
	local c2 = findDef.accentColor
	local style = findDef.shapeStyle

	if style == "Cluster" then
		for i = 1, 5 do
			local angle = (i - 1) * (math.pi * 2 / 5)
			local tilt = if i == 1 then 0 else math.rad(22)
			local h = if i == 1 then 2.4 else 1.45 + (i % 2) * 0.35
			local offset = if i == 1 then Vector3.zero else Vector3.new(math.cos(angle) * 0.45, 0, math.sin(angle) * 0.45)
			makePart({
				name = "CrystalShard" .. i,
				size = Vector3.new(0.45, h, 0.45),
				cframe = baseCF * CFrame.new(offset + Vector3.new(0, h * 0.48, 0)) * CFrame.Angles(math.sin(angle) * tilt, angle, math.cos(angle) * tilt),
				color = if i % 2 == 0 then c2 else c1,
				material = Enum.Material.Neon,
				parent = model,
			})
		end
	elseif style == "Orb" then
		makePart({
			name = "CoreOrb",
			size = Vector3.new(1.4, 1.4, 1.4),
			cframe = baseCF * CFrame.new(0, 1.35, 0),
			color = c1,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			parent = model,
		})
		makePart({
			name = "RingA",
			size = Vector3.new(2.0, 0.16, 2.0),
			cframe = baseCF * CFrame.new(0, 1.35, 0) * CFrame.Angles(math.rad(25), 0, math.rad(15)),
			color = c2,
			material = Enum.Material.Metal,
			parent = model,
		})
	elseif style == "Crown" then
		makePart({
			name = "Band",
			size = Vector3.new(1.5, 0.55, 1.5),
			cframe = baseCF * CFrame.new(0, 0.55, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		for i = 1, 4 do
			local a = (i - 1) * math.pi * 0.5
			makePart({
				name = "Spike" .. i,
				size = Vector3.new(0.35, 0.75, 0.35),
				cframe = baseCF * CFrame.new(math.cos(a) * 0.55, 1.15, math.sin(a) * 0.55),
				color = c2,
				material = Enum.Material.Neon,
				parent = model,
			})
		end
	elseif style == "Chalice" then
		makePart({
			name = "Stem",
			size = Vector3.new(0.4, 0.9, 0.4),
			cframe = baseCF * CFrame.new(0, 0.7, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Cup",
			size = Vector3.new(1.2, 0.85, 1.2),
			cframe = baseCF * CFrame.new(0, 1.45, 0),
			color = c1,
			material = Enum.Material.Metal,
			parent = model,
		})
		makePart({
			name = "Rim",
			size = Vector3.new(1.32, 0.16, 1.32),
			cframe = baseCF * CFrame.new(0, 1.9, 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
	elseif style == "Spiral" then
		for i = 1, 6 do
			local a = i * 0.9
			local r = 0.15 + i * 0.08
			makePart({
				name = "Whorl" .. i,
				size = Vector3.new(0.55, 0.55, 0.55),
				cframe = baseCF * CFrame.new(math.cos(a) * r, 0.65 + i * 0.18, math.sin(a) * r) * CFrame.Angles(0, a, 0),
				color = if i % 2 == 0 then c2 else c1,
				material = Enum.Material.SmoothPlastic,
				shape = Enum.PartType.Ball,
				parent = model,
			})
		end
	elseif style == "Skull" then
		makePart({
			name = "Cranium",
			size = Vector3.new(1.35, 1.1, 1.55),
			cframe = baseCF * CFrame.new(0, 1.05, 0.1),
			color = c1,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		makePart({
			name = "Jaw",
			size = Vector3.new(1.0, 0.55, 0.9),
			cframe = baseCF * CFrame.new(0, 0.6, -0.55),
			color = c1,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
		makePart({
			name = "EyeL",
			size = Vector3.new(0.28, 0.28, 0.28),
			cframe = baseCF * CFrame.new(-0.4, 1.15, -0.62),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
		makePart({
			name = "EyeR",
			size = Vector3.new(0.28, 0.28, 0.28),
			cframe = baseCF * CFrame.new(0.4, 1.15, -0.62),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
	elseif style == "Blade" then
		makePart({
			name = "BladeBody",
			size = Vector3.new(0.32, 1.7, 0.72),
			cframe = baseCF * CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(14)),
			color = c1,
			material = Enum.Material.Slate,
			parent = model,
		})
		makePart({
			name = "Hilt",
			size = Vector3.new(0.85, 0.24, 0.34),
			cframe = baseCF * CFrame.new(-0.15, 0.55, 0) * CFrame.Angles(0, 0, math.rad(14)),
			color = c2,
			material = Enum.Material.Wood,
			parent = model,
		})
	elseif style == "Idol" then
		makePart({
			name = "Torso",
			size = Vector3.new(1.1, 1.35, 0.85),
			cframe = baseCF * CFrame.new(0, 0.95, 0),
			color = c1,
			material = Enum.Material.Slate,
			parent = model,
		})
		makePart({
			name = "Crest",
			size = Vector3.new(1.45, 0.35, 0.45),
			cframe = baseCF * CFrame.new(0, 1.8, 0),
			color = c2,
			material = Enum.Material.Neon,
			parent = model,
		})
	elseif style == "Slab" then
		makePart({
			name = "RockSlab",
			size = Vector3.new(1.5, 1.35, 0.45),
			cframe = baseCF * CFrame.new(0, 0.95, 0) * CFrame.Angles(math.rad(-12), 0, 0),
			color = c1,
			material = Enum.Material.Slate,
			parent = model,
		})
		makePart({
			name = "Imprint",
			size = Vector3.new(0.85, 0.85, 0.14),
			cframe = baseCF * CFrame.new(0, 0.98, -0.22) * CFrame.Angles(math.rad(-12), 0, math.rad(25)),
			color = c2,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
	else -- "Gem" fallback
		makePart({
			name = "GemCore",
			size = Vector3.new(1.15, 1.55, 1.15),
			cframe = baseCF * CFrame.new(0, 1.05, 0) * CFrame.Angles(math.rad(20), math.rad(35), 0),
			color = c1,
			material = Enum.Material.Glass,
			parent = model,
		})
		makePart({
			name = "Inclusion",
			size = Vector3.new(0.45, 0.45, 0.45),
			cframe = baseCF * CFrame.new(0, 1.05, 0),
			color = c2,
			material = Enum.Material.SmoothPlastic,
			parent = model,
		})
	end

	applyMutationEffects(model, root, mutId)
	return model
end

function ModelFactory.buildDrillBitModel(bitId: string, origin: CFrame?): Model
	local bitDef = GameConfig.BitsById[bitId] or GameConfig.DRILL_BITS[1]
	local baseCF = origin or CFrame.new()

	local model = Instance.new("Model")
	model.Name = "DrillBit_" .. bitDef.id

	local collar = makePart({
		name = "Collar",
		size = Vector3.new(3.0, 1.2, 3.0),
		cframe = baseCF * CFrame.new(0, 2.2, 0),
		color = bitDef.accentColor,
		material = Enum.Material.Metal,
		parent = model,
	})
	model.PrimaryPart = collar

	local segments = {
		{ y = 1.1, w = 2.6, h = 1.2 },
		{ y = 0.0, w = 2.0, h = 1.2 },
		{ y = -1.1, w = 1.4, h = 1.2 },
		{ y = -2.1, w = 0.75, h = 1.1 },
	}
	for i, seg in ipairs(segments) do
		makePart({
			name = "ConeSeg" .. i,
			size = Vector3.new(seg.w, seg.h, seg.w),
			cframe = baseCF * CFrame.new(0, seg.y, 0) * CFrame.Angles(0, math.rad(i * 22), 0),
			color = if i % 2 == 0 then bitDef.accentColor else bitDef.color,
			material = if i == 4 then Enum.Material.Neon else Enum.Material.Metal,
			parent = model,
		})
	end

	return model
end

return ModelFactory
