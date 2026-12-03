--!strict
-- Builds the Drop a Drill ridge, 6 side-by-side player plots with protruding 8-layer cutaway columns,
-- and the central Bit Shop & Index/Rebirth Plaza. Idempotent: safe to run in Edit or Runtime.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local WorldBuilder = {}

WorldBuilder.DECK_Y = GameConfig.TOTAL_COLUMN_HEIGHT
WorldBuilder.PLOT_XS = { -168, -114, -60, 60, 114, 168 }

local function makePart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?,
	transparency: number?,
	shape: Enum.PartType?,
	parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cframe
	p.Color = props.color
	p.Material = props.material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else true
	p.Transparency = props.transparency or 0
	if props.shape then
		p.Shape = props.shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.parent
	return p
end

local function makePrompt(parent: Instance, actionText: string, objectText: string, maxDist: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = maxDist or 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

local function makeBillboardLabel(parent: Instance, name: string, offset: Vector3, size: UDim2, text: string, color: Color3): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Size = size
	bb.StudsOffset = offset
	bb.AlwaysOnTop = false
	bb.MaxDistance = 90
	bb.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	lbl.BackgroundTransparency = 0.2
	lbl.TextColor3 = color
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = lbl

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(10, 12, 18)
	stroke.Parent = lbl

	return lbl
end

local function configureLighting()
	Lighting.ClockTime = 13.5
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(115, 122, 138)
	Lighting.OutdoorAmbient = Color3.fromRGB(145, 152, 165)
	Lighting.GeographicLatitude = 35
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo.Density = 0.16
	end
end

local function buildPlot(plotIndex: number, plotX: number, parent: Folder)
	local deckY = WorldBuilder.DECK_Y
	local plotModel = Instance.new("Model")
	plotModel.Name = "Plot_" .. plotIndex
	plotModel:SetAttribute("PlotIndex", plotIndex)
	plotModel.Parent = parent

	-- Plot Floor Pad
	makePart({
		name = "PlotFloor",
		size = Vector3.new(46, 1, 56),
		cframe = CFrame.new(plotX, deckY + 0.5, -26),
		color = Color3.fromRGB(196, 206, 214),
		material = Enum.Material.SmoothPlastic,
		parent = plotModel,
	})

	-- Plot Border Trim
	makePart({
		name = "PlotTrimFront",
		size = Vector3.new(46, 1.2, 1.4),
		cframe = CFrame.new(plotX, deckY + 0.6, -54),
		color = Color3.fromRGB(70, 145, 220),
		material = Enum.Material.SmoothPlastic,
		parent = plotModel,
	})

	-- Owner Sign
	local signPost = makePart({
		name = "OwnerSign",
		size = Vector3.new(10, 4.5, 1),
		cframe = CFrame.new(plotX, deckY + 3.2, -54.2),
		color = Color3.fromRGB(36, 42, 56),
		material = Enum.Material.SmoothPlastic,
		parent = plotModel,
	})
	local signGui = Instance.new("SurfaceGui")
	signGui.Name = "SignGui"
	signGui.Face = Enum.NormalId.Back
	signGui.Parent = signPost
	local signLabel = Instance.new("TextLabel")
	signLabel.Name = "OwnerText"
	signLabel.Size = UDim2.fromScale(1, 1)
	signLabel.BackgroundTransparency = 1
	signLabel.Font = Enum.Font.FredokaOne
	signLabel.TextColor3 = Color3.fromRGB(255, 235, 120)
	signLabel.TextScaled = true
	signLabel.Text = "UNCLAIMED PLOT " .. plotIndex
	signLabel.Parent = signGui

	-- Opens seamlessly onto the full-width shared yellow drilling strip at Z = +2..+50

	-- Quarry Training Pad (Left)
	local quarryModel = Instance.new("Model")
	quarryModel.Name = "QuarryPad"
	quarryModel.Parent = plotModel

	local trainPad = makePart({
		name = "TrainZone",
		size = Vector3.new(12, 0.7, 12),
		cframe = CFrame.new(plotX - 13, deckY + 1.05, -8),
		color = Color3.fromRGB(245, 155, 45),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = quarryModel,
	})
	makePart({
		name = "TrainBase",
		size = Vector3.new(13, 0.8, 13),
		cframe = CFrame.new(plotX - 13, deckY + 0.8, -8),
		color = Color3.fromRGB(54, 58, 68),
		material = Enum.Material.Slate,
		parent = quarryModel,
	})
	local boulderHolder = Instance.new("Folder")
	boulderHolder.Name = "BoulderHolder"
	boulderHolder.Parent = quarryModel

	-- Default Sandstone Test Boulder
	local defaultBoulder = makePart({
		name = "TestBoulder",
		size = Vector3.new(5, 4.2, 5),
		cframe = CFrame.new(plotX - 13, deckY + 3.2, -8),
		color = GameConfig.RIG_TIERS[1].color,
		material = GameConfig.RIG_TIERS[1].material,
		parent = boulderHolder,
	})
	makePrompt(defaultBoulder, "Upgrade Boulder", "Quarry Rig", 12)
	makeBillboardLabel(trainPad, "TrainLabel", Vector3.new(0, 7, 0), UDim2.fromOffset(210, 50), "QUARRY TRAIN (+Power)", Color3.fromRGB(255, 195, 70))

	-- Cash Vault Pad (Right)
	local vaultModel = Instance.new("Model")
	vaultModel.Name = "CashVault"
	vaultModel.Parent = plotModel

	makePart({
		name = "VaultFrame",
		size = Vector3.new(12, 0.8, 12),
		cframe = CFrame.new(plotX + 13, deckY + 0.8, -8),
		color = Color3.fromRGB(40, 52, 48),
		material = Enum.Material.Metal,
		parent = vaultModel,
	})
	local vaultPad = makePart({
		name = "VaultPad",
		size = Vector3.new(10.5, 0.5, 10.5),
		cframe = CFrame.new(plotX + 13, deckY + 1.1, -8),
		color = Color3.fromRGB(65, 230, 120),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = vaultModel,
	})
	makeBillboardLabel(vaultPad, "VaultLabel", Vector3.new(0, 5.2, 0), UDim2.fromOffset(220, 62), "VAULT: $0", Color3.fromRGB(110, 255, 150))

	-- 12 Museum Pedestals (3 rows x 4 cols)
	local pedestalsFolder = Instance.new("Folder")
	pedestalsFolder.Name = "Pedestals"
	pedestalsFolder.Parent = plotModel

	local xOffsets = { -13.5, -4.5, 4.5, 13.5 }
	local zOffsets = { -22, -32, -42 }
	local slotIndex = 0
	for _, zOff in ipairs(zOffsets) do
		for _, xOff in ipairs(xOffsets) do
			slotIndex += 1
			local pModel = Instance.new("Model")
			pModel.Name = "Pedestal_" .. slotIndex
			pModel:SetAttribute("SlotIndex", slotIndex)
			pModel.Parent = pedestalsFolder

			local base = makePart({
				name = "Plinth",
				size = Vector3.new(5.2, 1.6, 5.2),
				cframe = CFrame.new(plotX + xOff, deckY + 1.8, zOff),
				color = Color3.fromRGB(228, 232, 240),
				material = Enum.Material.Marble,
				parent = pModel,
			})
			local topTrim = makePart({
				name = "TopTrim",
				size = Vector3.new(4.4, 0.25, 4.4),
				cframe = CFrame.new(plotX + xOff, deckY + 2.7, zOff),
				color = if slotIndex <= GameConfig.DEFAULT_UNLOCKED_SLOTS
					then Color3.fromRGB(90, 185, 255)
					else Color3.fromRGB(185, 75, 75),
				material = Enum.Material.Neon,
				parent = pModel,
			})
			topTrim:SetAttribute("BaseY", deckY + 2.85)
			makePrompt(base, "Inspect Pedestal", "Slot #" .. slotIndex, 8)
			makeBillboardLabel(base, "SlotLabel", Vector3.new(0, 4.2, 0), UDim2.fromOffset(170, 44), "Slot " .. slotIndex, Color3.fromRGB(235, 240, 255))
		end
	end
end

local function buildSharedDrillSite(parent: Folder)
	local deckY = WorldBuilder.DECK_Y
	local site = Instance.new("Model")
	site.Name = "SharedDrillSite"
	site.Parent = parent

	-- Colossal Full-Width 8-Layer Cutaway Earth Monolith (440w x 660h x 48d)
	local columnModel = Instance.new("Model")
	columnModel.Name = "EarthColumn"
	columnModel.Parent = site

	local currentTopY = deckY
	for _, stratum in ipairs(GameConfig.STRATA) do
		local h = stratum.visualHeight
		local layerPart: Part
		if stratum.id == "Topsoil" then
			local grassH = 6
			local dirtH = h - grassH
			makePart({
				name = "GrassCap",
				size = Vector3.new(440, grassH, 48),
				cframe = CFrame.new(0, currentTopY - (grassH * 0.5), 26),
				color = Color3.fromRGB(78, 178, 68),
				material = Enum.Material.Grass,
				parent = columnModel,
			})
			local dirtCenterY = currentTopY - grassH - (dirtH * 0.5)
			layerPart = makePart({
				name = "Stratum_" .. stratum.id,
				size = Vector3.new(440, dirtH, 48),
				cframe = CFrame.new(0, dirtCenterY, 26),
				color = stratum.color,
				material = stratum.material,
				parent = columnModel,
			})
		else
			local centerY = currentTopY - (h * 0.5)
			layerPart = makePart({
				name = "Stratum_" .. stratum.id,
				size = Vector3.new(440, h, 48),
				cframe = CFrame.new(0, centerY, 26),
				color = stratum.color,
				material = stratum.material,
				parent = columnModel,
			})
		end
		layerPart:SetAttribute("StratumId", stratum.id)
		layerPart:SetAttribute("MinDepth", stratum.minDepth)
		layerPart:SetAttribute("MaxDepth", stratum.maxDepth)

		local sGui = Instance.new("SurfaceGui")
		sGui.Name = "DepthLabel"
		sGui.Face = Enum.NormalId.Back -- +Z outward cutaway face visible to drilling camera
		sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sGui.PixelsPerStud = 2.5
		sGui.Parent = layerPart

		local dLbl = Instance.new("TextLabel")
		dLbl.Size = UDim2.fromScale(0.94, 0.82)
		dLbl.Position = UDim2.fromScale(0.5, 0.5)
		dLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		dLbl.BackgroundTransparency = 1
		dLbl.Font = Enum.Font.FredokaOne
		dLbl.TextColor3 = Color3.new(1, 1, 1)
		dLbl.TextTransparency = 0.05
		dLbl.TextScaled = true
		dLbl.Text = string.format("%s  •  %dm  •  x%.1f LUCK", string.upper(stratum.name), stratum.minDepth, stratum.luckMult)
		dLbl.Parent = sGui

		local dStroke = Instance.new("UIStroke")
		dStroke.Thickness = 4
		dStroke.Color = Color3.new(0, 0, 0)
		dStroke.Parent = dLbl

		currentTopY -= h
	end

	-- Full-Width Yellow Drilling Launch Strip across the top of Topsoil (Throw a Seed style)
	makePart({
		name = "WhiteBorderBack",
		size = Vector3.new(440, 0.3, 1.6),
		cframe = CFrame.new(0, deckY + 0.15, 3.5),
		color = Color3.fromRGB(245, 248, 255),
		material = Enum.Material.SmoothPlastic,
		parent = site,
	})
	makePart({
		name = "YellowLaunchStrip",
		size = Vector3.new(440, 0.3, 14),
		cframe = CFrame.new(0, deckY + 0.15, 11.3),
		color = Color3.fromRGB(250, 195, 45),
		material = Enum.Material.SmoothPlastic,
		parent = site,
	})
	makePart({
		name = "WhiteBorderFront",
		size = Vector3.new(440, 0.3, 1.6),
		cframe = CFrame.new(0, deckY + 0.15, 19.1),
		color = Color3.fromRGB(245, 248, 255),
		material = Enum.Material.SmoothPlastic,
		parent = site,
	})
	makePart({
		name = "CliffEdgeGuard",
		size = Vector3.new(440, 1.2, 1.4),
		cframe = CFrame.new(0, deckY + 0.6, 48.5),
		color = Color3.fromRGB(255, 145, 35),
		material = Enum.Material.Neon,
		parent = site,
	})

	-- Grand Shared Drill Rig centerpiece on top of Red Topsoil
	local rigModel = Instance.new("Model")
	rigModel.Name = "DrillRig"
	rigModel.Parent = site

	local rigPad = makePart({
		name = "LaunchPad",
		size = Vector3.new(32, 1.0, 26),
		cframe = CFrame.new(0, deckY + 0.5, 26),
		color = Color3.fromRGB(54, 62, 76),
		material = Enum.Material.Metal,
		parent = rigModel,
	})
	makePart({
		name = "LaunchRing",
		size = Vector3.new(18, 0.35, 18),
		cframe = CFrame.new(0, deckY + 1.05, 26),
		color = Color3.fromRGB(255, 175, 45),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = rigModel,
	})
	makePart({
		name = "GantryPillarL",
		size = Vector3.new(2.2, 18, 2.2),
		cframe = CFrame.new(-13, deckY + 9.5, 26),
		color = Color3.fromRGB(235, 195, 55),
		material = Enum.Material.Metal,
		parent = rigModel,
	})
	makePart({
		name = "GantryPillarR",
		size = Vector3.new(2.2, 18, 2.2),
		cframe = CFrame.new(13, deckY + 9.5, 26),
		color = Color3.fromRGB(235, 195, 55),
		material = Enum.Material.Metal,
		parent = rigModel,
	})
	makePart({
		name = "GantryBeam",
		size = Vector3.new(30, 2.4, 3.2),
		cframe = CFrame.new(0, deckY + 18.2, 26),
		color = Color3.fromRGB(48, 52, 64),
		material = Enum.Material.Metal,
		parent = rigModel,
	})

	makeBillboardLabel(rigPad, "RigLabel", Vector3.new(0, 14, 0), UDim2.fromOffset(300, 62), "CROSS LINE ONTO GRASS TO DRILL", Color3.fromRGB(255, 210, 75))
end

local function buildCentralPlaza(parent: Folder)
	local deckY = WorldBuilder.DECK_Y
	local plaza = Instance.new("Model")
	plaza.Name = "CentralPlaza"
	plaza.Parent = parent

	-- Main Ridge Mass supporting plots + plaza
	makePart({
		name = "RidgeBody",
		size = Vector3.new(440, deckY, 126),
		cframe = CFrame.new(0, deckY * 0.5, -61),
		color = Color3.fromRGB(92, 88, 84),
		material = Enum.Material.Rock,
		parent = plaza,
	})

	-- Bright Top Plaza Walkway
	makePart({
		name = "WalkwayDeck",
		size = Vector3.new(440, 1, 66),
		cframe = CFrame.new(0, deckY + 0.2, -87),
		color = Color3.fromRGB(165, 178, 190),
		material = Enum.Material.SmoothPlastic,
		parent = plaza,
	})

	-- Central Promenade leading directly onto the Shared Planetary Drill Rig
	makePart({
		name = "CentralPromenade",
		size = Vector3.new(64, 1, 60),
		cframe = CFrame.new(0, deckY + 0.5, -26),
		color = Color3.fromRGB(205, 214, 224),
		material = Enum.Material.SmoothPlastic,
		parent = plaza,
	})
	makePart({
		name = "PromenadeTrimL",
		size = Vector3.new(1.5, 1.4, 60),
		cframe = CFrame.new(-31, deckY + 0.8, -26),
		color = Color3.fromRGB(255, 195, 55),
		material = Enum.Material.Neon,
		parent = plaza,
	})
	makePart({
		name = "PromenadeTrimR",
		size = Vector3.new(1.5, 1.4, 60),
		cframe = CFrame.new(31, deckY + 0.8, -26),
		color = Color3.fromRGB(255, 195, 55),
		material = Enum.Material.Neon,
		parent = plaza,
	})

	-- SpawnLocation facing +Z toward the 6 plots
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, deckY + 0.8, -72)
	spawn.Anchored = true
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Color = Color3.fromRGB(85, 175, 255)
	spawn.Duration = 0
	spawn.Parent = plaza

	-- Bit Shop Building (Left-Center)
	local bitShop = Instance.new("Model")
	bitShop.Name = "BitShopStall"
	bitShop.Parent = plaza

	makePart({
		name = "ShopDeck",
		size = Vector3.new(26, 1.2, 18),
		cframe = CFrame.new(-32, deckY + 0.9, -94),
		color = Color3.fromRGB(52, 60, 76),
		material = Enum.Material.SmoothPlastic,
		parent = bitShop,
	})
	local counter = makePart({
		name = "ShopCounter",
		size = Vector3.new(18, 3.5, 4),
		cframe = CFrame.new(-32, deckY + 3.2, -89),
		color = Color3.fromRGB(255, 165, 45),
		material = Enum.Material.SmoothPlastic,
		parent = bitShop,
	})
	makePart({
		name = "Canopy",
		size = Vector3.new(24, 1.5, 14),
		cframe = CFrame.new(-32, deckY + 11.5, -94),
		color = Color3.fromRGB(230, 80, 65),
		material = Enum.Material.SmoothPlastic,
		parent = bitShop,
	})
	makePart({
		name = "PillarL",
		size = Vector3.new(1.5, 10, 1.5),
		cframe = CFrame.new(-42, deckY + 6.5, -88),
		color = Color3.fromRGB(235, 235, 240),
		parent = bitShop,
	})
	makePart({
		name = "PillarR",
		size = Vector3.new(1.5, 10, 1.5),
		cframe = CFrame.new(-22, deckY + 6.5, -88),
		color = Color3.fromRGB(235, 235, 240),
		parent = bitShop,
	})
	makePrompt(counter, "Open Bit Shop", "Drill Bit Shop", 14)
	makeBillboardLabel(counter, "ShopSign", Vector3.new(0, 6.5, 0), UDim2.fromOffset(250, 64), "DRILL BIT SHOP", Color3.fromRGB(255, 220, 80))

	-- Index & Rebirth Monument (Right-Center)
	local monument = Instance.new("Model")
	monument.Name = "RebirthMonument"
	monument.Parent = plaza

	local rebirthPad = makePart({
		name = "MonumentBase",
		size = Vector3.new(22, 1.4, 18),
		cframe = CFrame.new(32, deckY + 0.9, -94),
		color = Color3.fromRGB(54, 46, 78),
		material = Enum.Material.Slate,
		parent = monument,
	})
	local crystal = makePart({
		name = "CoreObelisk",
		size = Vector3.new(5, 12, 5),
		cframe = CFrame.new(32, deckY + 7.5, -95) * CFrame.Angles(0, math.rad(45), 0),
		color = Color3.fromRGB(165, 85, 255),
		material = Enum.Material.Neon,
		parent = monument,
	})
	makePrompt(rebirthPad, "Index & Rebirth", "Core Monument", 14)
	makeBillboardLabel(crystal, "RebirthSign", Vector3.new(0, 8, 0), UDim2.fromOffset(250, 64), "INDEX & REBIRTH", Color3.fromRGB(215, 155, 255))

	-- Ground-level Return Pad (if someone drops to Y=0 to inspect strata up close)
	local returnPad = makePart({
		name = "ReturnToRidgePad",
		size = Vector3.new(26, 0.8, 14),
		cframe = CFrame.new(0, 0.4, 82),
		color = Color3.fromRGB(80, 220, 255),
		material = Enum.Material.Neon,
		parent = plaza,
	})
	makePrompt(returnPad, "Return to Plaza", "Elevator Pad", 14)
	makeBillboardLabel(returnPad, "ElevatorLabel", Vector3.new(0, 4.5, 0), UDim2.fromOffset(210, 48), "ELEVATOR TO PLAZA", Color3.fromRGB(140, 240, 255))
end

function WorldBuilder.ensureWorld(): Folder
	configureLighting()

	-- Remove default SpawnLocation at Y=0 if present
	local defaultSpawn = Workspace:FindFirstChild("SpawnLocation")
	if defaultSpawn and defaultSpawn:IsA("SpawnLocation") then
		defaultSpawn:Destroy()
	end

	local existing = Workspace:FindFirstChild("DropADrillWorld")
	if existing and existing:IsA("Folder") then
		return existing
	end

	local worldFolder = Instance.new("Folder")
	worldFolder.Name = "DropADrillWorld"
	worldFolder.Parent = Workspace

	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = worldFolder

	buildCentralPlaza(worldFolder)
	buildSharedDrillSite(worldFolder)
	for i, plotX in ipairs(WorldBuilder.PLOT_XS) do
		buildPlot(i, plotX, plotsFolder)
	end

	return worldFolder
end

return WorldBuilder
