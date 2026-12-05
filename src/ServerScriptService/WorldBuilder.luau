--!strict
-- Builds the Drop a Drill unified 8-stratum Earth monolith, back player plots, middle shop courtyard on grass,
-- front shared drilling strip, and tall scenic perimeter walls. Idempotent: safe to run in Edit or Runtime.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)

local WorldBuilder = {}

WorldBuilder.WORLD_VERSION = 9
WorldBuilder.DECK_Y = GameConfig.TOTAL_COLUMN_HEIGHT
WorldBuilder.PLOT_XS = { -168, -114, -60, 60, 114, 168 }
WorldBuilder.PLOT_SPAWN_Z = -66
WorldBuilder.PLAZA_SPAWN_Z = -30

local COLUMN_CENTER_Z = -37
local COLUMN_DEPTH_Z = 174 -- spans Z = -124 .. +50 (keeps +Z cutaway face at Z = +50)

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

local function makeBillboardLabel(parent: Instance, name: string, offset: Vector3, size: UDim2, text: string, color: Color3, maxDist: number?): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Size = size
	bb.StudsOffset = offset
	bb.AlwaysOnTop = false
	bb.MaxDistance = maxDist or 90
	bb.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.BorderSizePixel = 0
	lbl.TextColor3 = color
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(0, 0, 0)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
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

-- Open-air classical Museum Pavilions in the back row (Z = -116 .. -62) facing +Z toward the courtyard
local function buildPlot(plotIndex: number, plotX: number, parent: Folder)
	local deckY = WorldBuilder.DECK_Y
	local plotModel = Instance.new("Model")
	plotModel.Name = "Plot_" .. plotIndex
	plotModel:SetAttribute("PlotIndex", plotIndex)
	plotModel.Parent = parent

	-- Warm cream marble museum terrace sitting on top of the green grass
	makePart({
		name = "PlotFloor",
		size = Vector3.new(46, 0.8, 54),
		cframe = CFrame.new(plotX, deckY + 0.4, -89),
		color = Color3.fromRGB(244, 236, 220),
		material = Enum.Material.Marble,
		parent = plotModel,
	})

	-- Front entrance marble step connecting onto BackBoulevard
	makePart({
		name = "EntranceStep",
		size = Vector3.new(22, 0.45, 2.2),
		cframe = CFrame.new(plotX, deckY + 0.22, -61.2),
		color = Color3.fromRGB(232, 222, 204),
		material = Enum.Material.Marble,
		parent = plotModel,
	})

	-- Royal burgundy gallery carpet runner with golden trim along center aisle
	local carpet = makePart({
		name = "GalleryCarpet",
		size = Vector3.new(4.6, 0.08, 51.5),
		cframe = CFrame.new(plotX, deckY + 0.84, -88.5),
		color = Color3.fromRGB(168, 48, 56),
		material = Enum.Material.Fabric,
		canCollide = false,
		parent = plotModel,
	})
	carpet.CanQuery = false
	for _, xSide in ipairs({ -2.45, 2.45 }) do
		local trim = makePart({
			name = "CarpetGoldTrim",
			size = Vector3.new(0.32, 0.09, 51.5),
			cframe = CFrame.new(plotX + xSide, deckY + 0.845, -88.5),
			color = Color3.fromRGB(224, 180, 74),
			material = Enum.Material.SmoothPlastic,
			canCollide = false,
			parent = plotModel,
		})
		trim.CanQuery = false
	end

	-- Open-air Museum Exterior (entrance archway, low side balustrades, back gallery feature wall; open sky & sides)
	local exterior = Instance.new("Model")
	exterior.Name = "MuseumExterior"
	exterior.Parent = plotModel

	local marbleCol = Color3.fromRGB(248, 242, 230)
	local trimCol = Color3.fromRGB(218, 174, 78)
	local sandstoneCol = Color3.fromRGB(236, 222, 194)

	-- Front Entrance Classical Columns (4 columns framing a wide open 19-stud entrance)
	for idx, xOff in ipairs({ -21.5, -10.5, 10.5, 21.5 }) do
		local isInner = math.abs(xOff) < 15
		local colH = if isInner then 11.0 else 6.0
		makePart({
			name = "ColumnBase_" .. idx,
			size = Vector3.new(2.8, 0.8, 2.8),
			cframe = CFrame.new(plotX + xOff, deckY + 1.2, -62.2),
			color = sandstoneCol,
			material = Enum.Material.SmoothPlastic,
			parent = exterior,
		})
		makePart({
			name = "ColumnShaft_" .. idx,
			size = Vector3.new(colH, 2.1, 2.1),
			cframe = CFrame.new(plotX + xOff, deckY + 1.6 + colH * 0.5, -62.2) * CFrame.Angles(0, 0, math.rad(90)),
			color = marbleCol,
			material = Enum.Material.Marble,
			shape = Enum.PartType.Cylinder,
			parent = exterior,
		})
		makePart({
			name = "ColumnCap_" .. idx,
			size = Vector3.new(2.7, 0.7, 2.7),
			cframe = CFrame.new(plotX + xOff, deckY + 1.95 + colH, -62.2),
			color = trimCol,
			material = Enum.Material.SmoothPlastic,
			parent = exterior,
		})
	end

	-- Overhead Entrance Archway Beam & Pediment
	makePart({
		name = "ArchEntablature",
		size = Vector3.new(25.5, 2.8, 2.5),
		cframe = CFrame.new(plotX, deckY + 14.3, -62.2),
		color = sandstoneCol,
		material = Enum.Material.SmoothPlastic,
		parent = exterior,
	})
	makePart({
		name = "ArchCornice",
		size = Vector3.new(26.8, 0.55, 3.0),
		cframe = CFrame.new(plotX, deckY + 15.95, -62.2),
		color = trimCol,
		material = Enum.Material.SmoothPlastic,
		parent = exterior,
	})
	makePart({
		name = "ArchPediment",
		size = Vector3.new(17.5, 1.4, 2.2),
		cframe = CFrame.new(plotX, deckY + 16.9, -62.2),
		color = marbleCol,
		material = Enum.Material.Marble,
		parent = exterior,
	})

	-- Owner Sign mounted overhead on the Entrance Arch facing +Z toward the courtyard
	local signPost = makePart({
		name = "OwnerSign",
		size = Vector3.new(18, 2.3, 0.5),
		cframe = CFrame.new(plotX, deckY + 14.3, -60.6),
		color = Color3.fromRGB(48, 34, 24),
		material = Enum.Material.SmoothPlastic,
		transparency = 1,
		canCollide = false,
		parent = plotModel,
	})
	signPost.CastShadow = false
	local signGui = Instance.new("SurfaceGui")
	signGui.Name = "SignGui"
	signGui.Face = Enum.NormalId.Back
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	signGui.CanvasSize = Vector2.new(900, 115)
	signGui.LightInfluence = 0
	signGui.Parent = signPost
	local signLabel = Instance.new("TextLabel")
	signLabel.Name = "OwnerText"
	signLabel.Size = UDim2.new(1, -24, 1, -12)
	signLabel.Position = UDim2.fromOffset(12, 6)
	signLabel.BackgroundTransparency = 1
	signLabel.Font = Enum.Font.GothamBlack
	signLabel.TextColor3 = Color3.fromRGB(255, 224, 108)
	signLabel.TextScaled = true
	signLabel.Text = "UNCLAIMED MUSEUM " .. plotIndex
	signLabel.Parent = signGui
	local signStroke = Instance.new("UIStroke")
	signStroke.Thickness = 4
	signStroke.Color = Color3.fromRGB(0, 0, 0)
	signStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	signStroke.Parent = signLabel

	-- Waist-high Side Balustrades (keep sides open so showcases & rare oversized artifacts stay visible!)
	for _, xSide in ipairs({ -22.2, 22.2 }) do
		local sideTag = if xSide < 0 then "L" else "R"
		makePart({
			name = "BalustradeWall_" .. sideTag,
			size = Vector3.new(0.9, 2.2, 52.8),
			cframe = CFrame.new(plotX + xSide, deckY + 1.9, -88.8),
			color = marbleCol,
			material = Enum.Material.Marble,
			parent = exterior,
		})
		makePart({
			name = "BalustradeRail_" .. sideTag,
			size = Vector3.new(1.3, 0.36, 53.2),
			cframe = CFrame.new(plotX + xSide, deckY + 3.15, -88.8),
			color = trimCol,
			material = Enum.Material.SmoothPlastic,
			parent = exterior,
		})
		for pIdx, zPost in ipairs({ -78, -96, -114.5 }) do
			makePart({
				name = "BalustradePost_" .. sideTag .. "_" .. pIdx,
				size = Vector3.new(1.8, 3.6, 1.8),
				cframe = CFrame.new(plotX + xSide, deckY + 2.6, zPost),
				color = sandstoneCol,
				material = Enum.Material.SmoothPlastic,
				parent = exterior,
			})
		end
	end

	-- Back Gallery Feature Wall (frames the museum against the cliff without blocking front/side sightlines)
	makePart({
		name = "BackGalleryWall",
		size = Vector3.new(46, 10.5, 1.2),
		cframe = CFrame.new(plotX, deckY + 6.05, -115.4),
		color = Color3.fromRGB(244, 234, 214),
		material = Enum.Material.SmoothPlastic,
		parent = exterior,
	})
	makePart({
		name = "BackGalleryCornice",
		size = Vector3.new(46.8, 0.9, 1.8),
		cframe = CFrame.new(plotX, deckY + 11.75, -115.4),
		color = trimCol,
		material = Enum.Material.SmoothPlastic,
		parent = exterior,
	})
	for wIdx, xPanel in ipairs({ -15.5, -5.5, 5.5, 15.5 }) do
		makePart({
			name = "GalleryPanel_" .. wIdx,
			size = Vector3.new(7.4, 6.2, 0.3),
			cframe = CFrame.new(plotX + xPanel, deckY + 6.4, -114.7),
			color = Color3.fromRGB(224, 206, 174),
			material = Enum.Material.SmoothPlastic,
			parent = exterior,
		})
	end
	for sIdx, xSconce in ipairs({ -10.5, 0, 10.5 }) do
		makePart({
			name = "WallSconce_" .. sIdx,
			size = Vector3.new(1.1, 1.8, 0.5),
			cframe = CFrame.new(plotX + xSconce, deckY + 7.2, -114.5),
			color = Color3.fromRGB(255, 224, 148),
			material = Enum.Material.Neon,
			canCollide = false,
			parent = exterior,
		})
	end

	-- Quarry Training Pad (Front-Left Forecourt Wing, Z = -71)
	local quarryModel = Instance.new("Model")
	quarryModel.Name = "QuarryPad"
	quarryModel.Parent = plotModel

	local trainPad = makePart({
		name = "TrainZone",
		size = Vector3.new(11.5, 0.7, 11.5),
		cframe = CFrame.new(plotX - 13.5, deckY + 1.0, -71),
		color = Color3.fromRGB(245, 155, 45),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = quarryModel,
	})
	makePart({
		name = "TrainBase",
		size = Vector3.new(12.8, 0.8, 12.8),
		cframe = CFrame.new(plotX - 13.5, deckY + 0.75, -71),
		color = Color3.fromRGB(54, 58, 68),
		material = Enum.Material.Slate,
		parent = quarryModel,
	})
	local boulderHolder = Instance.new("Folder")
	boulderHolder.Name = "BoulderHolder"
	boulderHolder.Parent = quarryModel

	local defaultBoulder = makePart({
		name = "TestBoulder",
		size = Vector3.new(5, 4.2, 5),
		cframe = CFrame.new(plotX - 13.5, deckY + 3.15, -71),
		color = GameConfig.RIG_TIERS[1].color,
		material = GameConfig.RIG_TIERS[1].material,
		parent = boulderHolder,
	})
	makeBillboardLabel(trainPad, "TrainLabel", Vector3.new(0, 7, 0), UDim2.fromOffset(210, 50), "QUARRY TRAIN (+Power)", Color3.fromRGB(255, 195, 70))

	-- Cash Vault Pad (Front-Right Forecourt Wing, Z = -71)
	local vaultModel = Instance.new("Model")
	vaultModel.Name = "CashVault"
	vaultModel.Parent = plotModel

	makePart({
		name = "VaultFrame",
		size = Vector3.new(12.2, 0.8, 12.2),
		cframe = CFrame.new(plotX + 13.5, deckY + 0.75, -71),
		color = Color3.fromRGB(40, 52, 48),
		material = Enum.Material.Metal,
		parent = vaultModel,
	})
	local vaultPad = makePart({
		name = "VaultPad",
		size = Vector3.new(10.5, 0.5, 10.5),
		cframe = CFrame.new(plotX + 13.5, deckY + 1.05, -71),
		color = Color3.fromRGB(65, 230, 120),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = vaultModel,
	})
	makeBillboardLabel(vaultPad, "VaultLabel", Vector3.new(0, 5.2, 0), UDim2.fromOffset(220, 62), "VAULT", Color3.fromRGB(110, 255, 150))

	-- 12 Museum Showcase Pedestals with Brass-Framed Glass Vitrines (3 rows x 4 cols)
	local pedestalsFolder = Instance.new("Folder")
	pedestalsFolder.Name = "Pedestals"
	pedestalsFolder.Parent = plotModel

	local xOffsets = { -14.8, -5.8, 5.8, 14.8 }
	local zOffsets = { -86, -97, -108 }
	local defaultCaseH = 4.8
	local glassColor = Color3.fromRGB(205, 238, 255)
	local brassColor = Color3.fromRGB(214, 174, 78)

	local slotIndex = 0
	for _, zOff in ipairs(zOffsets) do
		for _, xOff in ipairs(xOffsets) do
			slotIndex += 1
			local pModel = Instance.new("Model")
			pModel.Name = "Pedestal_" .. slotIndex
			pModel:SetAttribute("SlotIndex", slotIndex)
			pModel.Parent = pedestalsFolder

			local cx = plotX + xOff
			local cz = zOff

			makePart({
				name = "PlinthBase",
				size = Vector3.new(5.4, 0.45, 5.4),
				cframe = CFrame.new(cx, deckY + 1.0, cz),
				color = sandstoneCol,
				material = Enum.Material.SmoothPlastic,
				parent = pModel,
			})
			local base = makePart({
				name = "Plinth",
				size = Vector3.new(4.6, 1.8, 4.6),
				cframe = CFrame.new(cx, deckY + 2.1, cz),
				color = Color3.fromRGB(246, 240, 228),
				material = Enum.Material.Marble,
				parent = pModel,
			})
			makePart({
				name = "NamePlaque",
				size = Vector3.new(2.4, 0.65, 0.14),
				cframe = CFrame.new(cx, deckY + 2.1, cz + 2.34),
				color = trimCol,
				material = Enum.Material.Metal,
				canCollide = false,
				parent = pModel,
			})
			local topTrim = makePart({
				name = "TopTrim",
				size = Vector3.new(4.3, 0.24, 4.3),
				cframe = CFrame.new(cx, deckY + 3.12, cz),
				color = if slotIndex <= GameConfig.DEFAULT_UNLOCKED_SLOTS
					then Color3.fromRGB(90, 185, 255)
					else Color3.fromRGB(185, 75, 75),
				material = Enum.Material.Neon,
				parent = pModel,
			})
			local caseBaseY = deckY + 3.24
			topTrim:SetAttribute("BaseY", caseBaseY)

			-- Individual Brass-Framed Glass Enclosure (non-blocking SmoothPlastic panes keep Neon/particles crisp)
			local glassCase = Instance.new("Model")
			glassCase.Name = "GlassCase"
			glassCase:SetAttribute("CenterX", cx)
			glassCase:SetAttribute("CenterZ", cz)
			glassCase:SetAttribute("BaseY", caseBaseY)
			glassCase:SetAttribute("DefaultHeight", defaultCaseH)
			glassCase.Parent = pModel

			local function makeCasePart(name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, transp: number, refl: number)
				local part = makePart({
					name = name,
					size = size,
					cframe = cf,
					color = col,
					material = mat,
					transparency = transp,
					canCollide = false,
					parent = glassCase,
				})
				part.CanQuery = false
				part.CastShadow = false
				part.Reflectance = refl
				return part
			end

			local halfSpan = 2.12
			local strutOffsets = {
				{ -halfSpan, -halfSpan },
				{ halfSpan, -halfSpan },
				{ -halfSpan, halfSpan },
				{ halfSpan, halfSpan },
			}
			for sIdx, off in ipairs(strutOffsets) do
				makeCasePart(
					"CornerStrut_" .. sIdx,
					Vector3.new(0.16, defaultCaseH, 0.16),
					CFrame.new(cx + off[1], caseBaseY + defaultCaseH * 0.5, cz + off[2]),
					brassColor,
					Enum.Material.Metal,
					0,
					0.15
				)
			end

			local topY = caseBaseY + defaultCaseH
			local topBars = {
				{ Vector3.new(4.4, 0.16, 0.16), Vector3.new(0, topY, -halfSpan) },
				{ Vector3.new(4.4, 0.16, 0.16), Vector3.new(0, topY, halfSpan) },
				{ Vector3.new(0.16, 0.16, 4.4), Vector3.new(-halfSpan, topY, 0) },
				{ Vector3.new(0.16, 0.16, 4.4), Vector3.new(halfSpan, topY, 0) },
			}
			for bIdx, bar in ipairs(topBars) do
				makeCasePart(
					"TopBar_" .. bIdx,
					bar[1],
					CFrame.new(cx + bar[2].X, bar[2].Y, cz + bar[2].Z),
					brassColor,
					Enum.Material.Metal,
					0,
					0.15
				)
			end

			local paneSpecs = {
				{ "GlassPane_Front", Vector3.new(4.12, defaultCaseH, 0.10), Vector3.new(0, caseBaseY + defaultCaseH * 0.5, halfSpan) },
				{ "GlassPane_Back", Vector3.new(4.12, defaultCaseH, 0.10), Vector3.new(0, caseBaseY + defaultCaseH * 0.5, -halfSpan) },
				{ "GlassPane_Left", Vector3.new(0.10, defaultCaseH, 4.12), Vector3.new(-halfSpan, caseBaseY + defaultCaseH * 0.5, 0) },
				{ "GlassPane_Right", Vector3.new(0.10, defaultCaseH, 4.12), Vector3.new(halfSpan, caseBaseY + defaultCaseH * 0.5, 0) },
				{ "GlassPane_Top", Vector3.new(4.24, 0.10, 4.24), Vector3.new(0, topY + 0.04, 0) },
			}
			for _, spec in ipairs(paneSpecs) do
				makeCasePart(
					spec[1],
					spec[2],
					CFrame.new(cx + spec[3].X, spec[3].Y, cz + spec[3].Z),
					glassColor,
					Enum.Material.SmoothPlastic,
					0.82,
					0.18
				)
			end

			makePrompt(base, "Inspect Pedestal", "Slot #" .. slotIndex, 8)
			makeBillboardLabel(base, "SlotLabel", Vector3.new(0, 6.9, 0), UDim2.fromOffset(145, 36), "Slot " .. slotIndex, Color3.fromRGB(235, 240, 255), 38)
		end
	end
end

local function buildSharedDrillSite(parent: Folder)
	local deckY = WorldBuilder.DECK_Y
	local site = Instance.new("Model")
	site.Name = "SharedDrillSite"
	site.Parent = parent

	-- Unified Full-Depth 8-Layer Earth Monolith (440w x 3200h x 174d, Z = -124..+50)
	local columnModel = Instance.new("Model")
	columnModel.Name = "EarthColumn"
	columnModel.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	columnModel.Parent = site

	local function addStaticEditCards(layerPart: Part, stratum: GameConfig.StratumDef)
		local sGui = Instance.new("SurfaceGui")
		sGui.Name = "StaticDepthLabel"
		sGui.Face = Enum.NormalId.Back -- +Z outward cutaway face visible in Edit mode
		sGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sGui.CanvasSize = Vector2.new(4400, math.max(240, math.floor(layerPart.Size.Y * 10)))
		sGui.LightInfluence = 0
		sGui.Parent = layerPart

		for _, xScale in ipairs({ 0.17, 0.50, 0.83 }) do
			local card = Instance.new("Frame")
			card.Size = UDim2.fromOffset(620, 190)
			card.Position = UDim2.new(xScale, 0, 0, 30)
			card.AnchorPoint = Vector2.new(0.5, 0)
			card.BackgroundTransparency = 1
			card.BorderSizePixel = 0
			card.Parent = sGui

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Size = UDim2.new(1, -24, 0, 62)
			titleLbl.Position = UDim2.fromOffset(12, 12)
			titleLbl.BackgroundTransparency = 1
			titleLbl.Font = Enum.Font.GothamBlack
			titleLbl.TextColor3 = Color3.new(1, 1, 1)
			titleLbl.TextSize = 40
			titleLbl.Text = string.upper(stratum.name)
			titleLbl.Parent = card

			local tStroke = Instance.new("UIStroke")
			tStroke.Thickness = 4
			tStroke.Color = Color3.new(0, 0, 0)
			tStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			tStroke.Parent = titleLbl

			local metaLbl = Instance.new("TextLabel")
			metaLbl.Size = UDim2.new(1, -24, 0, 42)
			metaLbl.Position = UDim2.fromOffset(12, 74)
			metaLbl.BackgroundTransparency = 1
			metaLbl.Font = Enum.Font.GothamBlack
			metaLbl.TextColor3 = Color3.fromRGB(255, 214, 92)
			metaLbl.TextSize = 28
			metaLbl.Text = string.format("%dm – %dm  •  x%.1f LUCK", stratum.minDepth, stratum.maxDepth, stratum.luckMult)
			metaLbl.Parent = card

			local mStroke = Instance.new("UIStroke")
			mStroke.Thickness = 3
			mStroke.Color = Color3.new(0, 0, 0)
			mStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			mStroke.Parent = metaLbl

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, -28, 0, 56)
			descLbl.Position = UDim2.fromOffset(14, 120)
			descLbl.BackgroundTransparency = 1
			descLbl.Font = Enum.Font.GothamBold
			descLbl.TextColor3 = Color3.fromRGB(255, 244, 224)
			descLbl.TextSize = 20
			descLbl.TextWrapped = true
			descLbl.Text = stratum.description
			descLbl.Parent = card

			local dStroke = Instance.new("UIStroke")
			dStroke.Thickness = 2.6
			dStroke.Color = Color3.new(0, 0, 0)
			dStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			dStroke.Parent = descLbl
		end
	end

	local currentTopY = deckY
	for _, stratum in ipairs(GameConfig.STRATA) do
		local h = stratum.visualHeight
		local layerPart: Part
		if stratum.id == "Topsoil" then
			local grassH = 6
			local dirtH = h - grassH
			makePart({
				name = "GrassCap",
				size = Vector3.new(440, grassH, COLUMN_DEPTH_Z),
				cframe = CFrame.new(0, currentTopY - (grassH * 0.5), COLUMN_CENTER_Z),
				color = Color3.fromRGB(86, 188, 72),
				material = Enum.Material.Grass,
				parent = columnModel,
			})
			local dirtCenterY = currentTopY - grassH - (dirtH * 0.5)
			layerPart = makePart({
				name = "Stratum_" .. stratum.id,
				size = Vector3.new(440, dirtH, COLUMN_DEPTH_Z),
				cframe = CFrame.new(0, dirtCenterY, COLUMN_CENTER_Z),
				color = stratum.color,
				material = stratum.material,
				parent = columnModel,
			})
		else
			makePart({
				name = "StratumSeam_" .. stratum.id,
				size = Vector3.new(440.6, 2, COLUMN_DEPTH_Z + 0.6),
				cframe = CFrame.new(0, currentTopY - 1, COLUMN_CENTER_Z),
				color = stratum.color:Lerp(Color3.new(0, 0, 0), 0.35),
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				parent = columnModel,
			})
			local centerY = currentTopY - (h * 0.5)
			layerPart = makePart({
				name = "Stratum_" .. stratum.id,
				size = Vector3.new(440, h, COLUMN_DEPTH_Z),
				cframe = CFrame.new(0, centerY, COLUMN_CENTER_Z),
				color = stratum.color,
				material = stratum.material,
				parent = columnModel,
			})
		end
		layerPart:SetAttribute("StratumId", stratum.id)
		layerPart:SetAttribute("MinDepth", stratum.minDepth)
		layerPart:SetAttribute("MaxDepth", stratum.maxDepth)

		addStaticEditCards(layerPart, stratum)

		currentTopY -= h
	end

	-- Full-Width Yellow Drilling Launch Strip at the front edge (Z = +3.5..+50)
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

	-- Grand Shared Drill Rig centerpiece on the front grass launch zone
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

-- Middle Courtyard & Shops sitting on lush GrassCap (Z = -58 .. +2)
local function getBitShopBasis(bitShop: Model, deckY: number): (CFrame, number, number, Vector3, Vector3, number)
	local deck = bitShop:FindFirstChild("ShopDeck") :: BasePart?
	local counter = bitShop:FindFirstChild("ShopCounter") :: BasePart?
	local canopy = bitShop:FindFirstChild("Canopy") :: BasePart?

	local stallCF: CFrame
	local deckW = 26
	local deckD = 18

	if deck and deck:IsA("BasePart") then
		deckW = deck.Size.X
		deckD = deck.Size.Z
		local deckTopY = deck.Position.Y + deck.Size.Y * 0.5
		local origin = Vector3.new(deck.Position.X, deckTopY, deck.Position.Z)
		local frontDir = Vector3.new(-deck.CFrame.LookVector.X, 0, -deck.CFrame.LookVector.Z)
		if frontDir.Magnitude < 1e-4 then
			frontDir = Vector3.new(0, 0, 1)
		else
			frontDir = frontDir.Unit
		end
		if counter and counter:IsA("BasePart") then
			local toCounter = counter.Position - deck.Position
			local flatToCounter = Vector3.new(toCounter.X, 0, toCounter.Z)
			if flatToCounter:Dot(frontDir) < 0 then
				frontDir = -frontDir
			end
		end
		stallCF = CFrame.lookAt(origin, origin - frontDir)
	else
		stallCF = CFrame.new(-32, deckY + 1.2, -30)
	end

	local counterLocalPos = Vector3.new(0, 1.75, 5)
	local counterSize = Vector3.new(18, 3.5, 4)
	if counter and counter:IsA("BasePart") then
		counterLocalPos = stallCF:PointToObjectSpace(counter.Position)
		counterSize = counter.Size
	end

	local canopyBottomLocalY = 9.25
	if canopy and canopy:IsA("BasePart") then
		canopyBottomLocalY = stallCF:PointToObjectSpace(canopy.Position).Y - canopy.Size.Y * 0.5
	end

	return stallCF, deckW, deckD, counterLocalPos, counterSize, canopyBottomLocalY
end

local function populateBitShopDisplay(bitShop: Model, deckY: number)
	for _, child in ipairs(bitShop:GetChildren()) do
		if string.sub(child.Name, 1, 8) == "Showcase" or child.Name == "ShopkeeperNPC" then
			child:Destroy()
		end
	end

	local stallCF, deckW, deckD, counterLocalPos, counterSize, canopyBottomLocalY = getBitShopBasis(bitShop, deckY)
	local spacingX = math.clamp(deckW * 0.275, 3.6, 6.0)
	local pedDiam = math.clamp(spacingX * 0.48, 2.0, 3.0)
	local deckBackZ = -deckD * 0.5
	local counterBackZ = counterLocalPos.Z - counterSize.Z * 0.5
	local counterTopY = counterLocalPos.Y + counterSize.Y * 0.5
	local pedZ = math.clamp(deckBackZ + pedDiam * 0.5 + 0.55, deckBackZ + pedDiam * 0.5 + 0.25, counterBackZ - pedDiam * 0.5 - 1.4)
	local sidePedH = math.clamp(counterTopY - 1.0, 2.6, 3.8)
	local midPedH = sidePedH + 0.35
	local sideBitY = math.min(sidePedH + 2.25, canopyBottomLocalY - 2.35)
	local midBitY = math.min(midPedH + 2.40, canopyBottomLocalY - 2.35)

	-- Compact Counter Trio Showcase behind the shop counter
	local showcaseSpecs = {
		{ bitId = "iron_spiral", localX = -spacingX, pedH = sidePedH, bitY = sideBitY, scale = 0.68 },
		{ bitId = "void_core", localX = 0, pedH = midPedH, bitY = midBitY, scale = 0.74 },
		{ bitId = "diamond_crown", localX = spacingX, pedH = sidePedH, bitY = sideBitY, scale = 0.68 },
	}
	for idx, spec in ipairs(showcaseSpecs) do
		local bitDef = GameConfig.BitsById[spec.bitId]
		if bitDef then
			makePart({
				name = "ShowcasePedestal_" .. spec.bitId,
				size = Vector3.new(spec.pedH, pedDiam, pedDiam),
				cframe = stallCF * CFrame.new(spec.localX, spec.pedH * 0.5, pedZ) * CFrame.Angles(0, 0, math.rad(90)),
				color = Color3.fromRGB(48, 52, 62),
				material = Enum.Material.Slate,
				shape = Enum.PartType.Cylinder,
				parent = bitShop,
			})
			makePart({
				name = "ShowcaseTrim_" .. spec.bitId,
				size = Vector3.new(0.22, pedDiam + 0.24, pedDiam + 0.24),
				cframe = stallCF * CFrame.new(spec.localX, spec.pedH - 0.14, pedZ) * CFrame.Angles(0, 0, math.rad(90)),
				color = bitDef.color,
				material = Enum.Material.Neon,
				shape = Enum.PartType.Cylinder,
				parent = bitShop,
			})
			local bitWorldCF = stallCF * CFrame.new(spec.localX, spec.bitY, pedZ)
			local bitModel = ModelFactory.buildDrillBitModel(
				spec.bitId,
				bitWorldCF * CFrame.Angles(0, math.rad(25), 0),
				{ previewMode = false, includeVfx = true }
			)
			bitModel.Name = "ShowcaseBit_" .. spec.bitId
			bitModel:SetAttribute("ShowcaseSpin", true)
			bitModel:SetAttribute("BaseX", bitWorldCF.Position.X)
			bitModel:SetAttribute("BaseY", bitWorldCF.Position.Y)
			bitModel:SetAttribute("BaseZ", bitWorldCF.Position.Z)
			bitModel:SetAttribute("Phase", idx * 1.4)
			bitModel:ScaleTo(spec.scale)
			for _, desc in ipairs(bitModel:GetDescendants()) do
				if desc:IsA("Trail") then
					desc.Enabled = false
				end
			end
			bitModel.Parent = bitShop
		end
	end

	-- Stylized Miner Shopkeeper NPC standing behind the counter
	local npc = Instance.new("Model")
	npc.Name = "ShopkeeperNPC"
	npc.Parent = bitShop
	local npcLocalX = -spacingX * 0.5
	local npcLocalZ = counterBackZ - 1.05
	local stoolH = math.clamp(counterTopY - 3.45, 0, 1.6)
	if stoolH >= 0.25 then
		makePart({
			name = "StepStool",
			size = Vector3.new(2.8, stoolH, 2.0),
			cframe = stallCF * CFrame.new(npcLocalX, stoolH * 0.5, npcLocalZ),
			color = Color3.fromRGB(122, 84, 52),
			material = Enum.Material.WoodPlanks,
			canCollide = false,
			parent = npc,
		})
	end
	local npcCF = stallCF * CFrame.new(npcLocalX, stoolH, npcLocalZ)
	local skinCol = Color3.fromRGB(245, 202, 162)
	local vestCol = Color3.fromRGB(255, 138, 34)
	local shirtCol = Color3.fromRGB(58, 72, 92)
	local pantsCol = Color3.fromRGB(48, 54, 68)
	local hatCol = Color3.fromRGB(255, 208, 42)

	makePart({ name = "LegL", size = Vector3.new(0.85, 2.0, 0.9), cframe = npcCF * CFrame.new(-0.5, 1.0, 0), color = pantsCol, canCollide = false, parent = npc })
	makePart({ name = "LegR", size = Vector3.new(0.85, 2.0, 0.9), cframe = npcCF * CFrame.new(0.5, 1.0, 0), color = pantsCol, canCollide = false, parent = npc })
	makePart({ name = "Torso", size = Vector3.new(2.0, 2.0, 1.05), cframe = npcCF * CFrame.new(0, 3.0, 0), color = vestCol, canCollide = false, parent = npc })
	makePart({ name = "VestStripeL", size = Vector3.new(0.24, 1.9, 1.1), cframe = npcCF * CFrame.new(-0.52, 3.0, 0), color = Color3.fromRGB(245, 245, 120), material = Enum.Material.Neon, canCollide = false, parent = npc })
	makePart({ name = "VestStripeR", size = Vector3.new(0.24, 1.9, 1.1), cframe = npcCF * CFrame.new(0.52, 3.0, 0), color = Color3.fromRGB(245, 245, 120), material = Enum.Material.Neon, canCollide = false, parent = npc })
	makePart({ name = "ArmL", size = Vector3.new(0.75, 1.8, 0.85), cframe = npcCF * CFrame.new(-1.42, 3.05, 0.15) * CFrame.Angles(math.rad(-18), 0, math.rad(8)), color = shirtCol, canCollide = false, parent = npc })
	makePart({ name = "ArmR", size = Vector3.new(0.75, 1.8, 0.85), cframe = npcCF * CFrame.new(1.42, 3.2, 0.45) * CFrame.Angles(math.rad(-52), 0, math.rad(-8)), color = shirtCol, canCollide = false, parent = npc })
	makePart({ name = "WrenchHandle", size = Vector3.new(0.22, 1.35, 0.22), cframe = npcCF * CFrame.new(1.45, 3.85, 1.1) * CFrame.Angles(math.rad(15), 0, math.rad(-15)), color = Color3.fromRGB(175, 185, 200), material = Enum.Material.Metal, canCollide = false, parent = npc })
	local head = makePart({ name = "Head", size = Vector3.new(1.3, 1.25, 1.25), cframe = npcCF * CFrame.new(0, 4.65, 0), color = skinCol, canCollide = false, parent = npc })
	makePart({ name = "EyeL", size = Vector3.new(0.18, 0.22, 0.1), cframe = npcCF * CFrame.new(-0.28, 4.75, 0.62), color = Color3.fromRGB(22, 24, 30), canCollide = false, parent = npc })
	makePart({ name = "EyeR", size = Vector3.new(0.18, 0.22, 0.1), cframe = npcCF * CFrame.new(0.28, 4.75, 0.62), color = Color3.fromRGB(22, 24, 30), canCollide = false, parent = npc })
	makePart({ name = "HardHatBrim", size = Vector3.new(1.72, 0.18, 1.82), cframe = npcCF * CFrame.new(0, 5.26, 0.12), color = hatCol, canCollide = false, parent = npc })
	makePart({ name = "HardHatDome", size = Vector3.new(1.42, 0.62, 1.42), cframe = npcCF * CFrame.new(0, 5.56, 0), color = hatCol, canCollide = false, parent = npc })
	makePart({ name = "Headlamp", size = Vector3.new(0.42, 0.32, 0.24), cframe = npcCF * CFrame.new(0, 5.58, 0.72), color = Color3.fromRGB(255, 245, 175), material = Enum.Material.Neon, canCollide = false, parent = npc })
	makeBillboardLabel(head, "NpcTag", Vector3.new(0, 1.9, 0), UDim2.fromOffset(170, 34), "MINER BARNEY", Color3.fromRGB(255, 224, 110))

	bitShop:SetAttribute("ShowcaseVersion", WorldBuilder.WORLD_VERSION)
end

WorldBuilder.populateBitShopDisplay = populateBitShopDisplay

function WorldBuilder.getBitShopFrontCFrame(worldFolder: Folder?): CFrame
	local bitShop = (worldFolder and worldFolder:FindFirstChild("BitShopStall", true))
		or Workspace:FindFirstChild("BitShopStall", true)
	if bitShop and bitShop:IsA("Model") then
		local stallCF, _, _, counterLocalPos, counterSize = getBitShopBasis(bitShop, WorldBuilder.DECK_Y)
		local counterFrontZ = counterLocalPos.Z + counterSize.Z * 0.5
		local standPos = (stallCF * CFrame.new(counterLocalPos.X, 3.0, counterFrontZ + 5.5)).Position
		local lookTarget = (stallCF * CFrame.new(counterLocalPos.X, 3.0, counterLocalPos.Z)).Position
		return CFrame.lookAt(standPos, lookTarget)
	end
	return CFrame.lookAt(Vector3.new(-32, WorldBuilder.DECK_Y + 4, -17), Vector3.new(-32, WorldBuilder.DECK_Y + 4, -28))
end

local function buildCentralPlaza(parent: Folder)
	local deckY = WorldBuilder.DECK_Y
	local plaza = Instance.new("Model")
	plaza.Name = "CentralPlaza"
	plaza.Parent = parent

	local pathColor = Color3.fromRGB(224, 206, 172)
	local pathTrimColor = Color3.fromRGB(168, 128, 86)

	-- Sandstone walkways over the grass connecting Back Plots <-> Middle Shops <-> Front Drill Strip
	makePart({
		name = "BackBoulevard",
		size = Vector3.new(392, 0.35, 10),
		cframe = CFrame.new(0, deckY + 0.18, -55),
		color = pathColor,
		material = Enum.Material.Sandstone,
		parent = plaza,
	})
	makePart({
		name = "MiddleCourtyard",
		size = Vector3.new(104, 0.35, 38),
		cframe = CFrame.new(0, deckY + 0.18, -30),
		color = pathColor,
		material = Enum.Material.Sandstone,
		parent = plaza,
	})
	makePart({
		name = "CourtyardTrimL",
		size = Vector3.new(1.5, 0.5, 38),
		cframe = CFrame.new(-52, deckY + 0.25, -30),
		color = pathTrimColor,
		material = Enum.Material.WoodPlanks,
		parent = plaza,
	})
	makePart({
		name = "CourtyardTrimR",
		size = Vector3.new(1.5, 0.5, 38),
		cframe = CFrame.new(52, deckY + 0.25, -30),
		color = pathTrimColor,
		material = Enum.Material.WoodPlanks,
		parent = plaza,
	})
	makePart({
		name = "DrillWalkway",
		size = Vector3.new(28, 0.35, 20),
		cframe = CFrame.new(0, deckY + 0.18, -7),
		color = pathColor,
		material = Enum.Material.Sandstone,
		parent = plaza,
	})

	-- Straight sandstone paths from every back plot forward onto the Yellow Launch Strip
	for idx, plotX in ipairs(WorldBuilder.PLOT_XS) do
		makePart({
			name = "PlotPath_" .. idx,
			size = Vector3.new(12, 0.32, 54),
			cframe = CFrame.new(plotX, deckY + 0.16, -28),
			color = pathColor,
			material = Enum.Material.Sandstone,
			parent = plaza,
		})
	end

	-- Cozy low-poly trees/bushes on the grass gaps between plot paths (never blocking walkways)
	local foliage = Instance.new("Model")
	foliage.Name = "CozyFoliage"
	foliage.Parent = plaza

	local treeSpots = {
		{ x = -202, z = -34 },
		{ x = -141, z = -30 },
		{ x = -87, z = -30 },
		{ x = 87, z = -30 },
		{ x = 141, z = -30 },
		{ x = 202, z = -34 },
	}
	for i, spot in ipairs(treeSpots) do
		makePart({
			name = "Trunk_" .. i,
			size = Vector3.new(2.2, 6.5, 2.2),
			cframe = CFrame.new(spot.x, deckY + 3.25, spot.z),
			color = Color3.fromRGB(116, 74, 44),
			material = Enum.Material.Wood,
			parent = foliage,
		})
		makePart({
			name = "CrownA_" .. i,
			size = Vector3.new(8.5, 7.5, 8.5),
			cframe = CFrame.new(spot.x, deckY + 9.2, spot.z),
			color = Color3.fromRGB(76, 178, 70),
			material = Enum.Material.Grass,
			shape = Enum.PartType.Ball,
			parent = foliage,
		})
		makePart({
			name = "CrownB_" .. i,
			size = Vector3.new(6.2, 5.5, 6.2),
			cframe = CFrame.new(spot.x + 2.5, deckY + 7.2, spot.z + 2),
			color = Color3.fromRGB(98, 202, 82),
			material = Enum.Material.Grass,
			shape = Enum.PartType.Ball,
			parent = foliage,
		})
	end

	-- SpawnLocation in the middle courtyard facing +Z toward the Drill Rig
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Size = Vector3.new(12, 0.8, 12)
	spawn.CFrame = CFrame.new(0, deckY + 0.55, WorldBuilder.PLAZA_SPAWN_Z)
	spawn.Anchored = true
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Color = Color3.fromRGB(85, 175, 255)
	spawn.Duration = 0
	spawn.Parent = plaza

	-- Bit Shop Building (Middle-Left at X = -32, Z = -30)
	local bitShop = Instance.new("Model")
	bitShop.Name = "BitShopStall"
	bitShop.Parent = plaza

	makePart({
		name = "ShopDeck",
		size = Vector3.new(26, 1.0, 18),
		cframe = CFrame.new(-32, deckY + 0.7, -30),
		color = Color3.fromRGB(92, 64, 46),
		material = Enum.Material.WoodPlanks,
		parent = bitShop,
	})
	local counter = makePart({
		name = "ShopCounter",
		size = Vector3.new(18, 3.5, 4),
		cframe = CFrame.new(-32, deckY + 2.95, -25),
		color = Color3.fromRGB(255, 165, 45),
		material = Enum.Material.SmoothPlastic,
		parent = bitShop,
	})
	makePart({
		name = "Canopy",
		size = Vector3.new(24, 1.5, 14),
		cframe = CFrame.new(-32, deckY + 11.2, -30),
		color = Color3.fromRGB(242, 108, 64),
		material = Enum.Material.SmoothPlastic,
		parent = bitShop,
	})
	makePart({
		name = "PillarL",
		size = Vector3.new(1.5, 10, 1.5),
		cframe = CFrame.new(-42, deckY + 6.2, -24),
		color = Color3.fromRGB(244, 232, 206),
		parent = bitShop,
	})
	makePart({
		name = "PillarR",
		size = Vector3.new(1.5, 10, 1.5),
		cframe = CFrame.new(-22, deckY + 6.2, -24),
		color = Color3.fromRGB(244, 232, 206),
		parent = bitShop,
	})
	makePrompt(counter, "Open Bit Shop", "Drill Bit Shop", 14)
	makeBillboardLabel(counter, "ShopSign", Vector3.new(0, 6.5, 0), UDim2.fromOffset(250, 64), "DRILL BIT SHOP", Color3.fromRGB(255, 220, 80))
	populateBitShopDisplay(bitShop, deckY)

	-- Index & Rebirth Monument (Middle-Right at X = +32, Z = -30)
	local monument = Instance.new("Model")
	monument.Name = "RebirthMonument"
	monument.Parent = plaza

	local rebirthPad = makePart({
		name = "MonumentBase",
		size = Vector3.new(22, 1.2, 18),
		cframe = CFrame.new(32, deckY + 0.75, -30),
		color = Color3.fromRGB(68, 56, 94),
		material = Enum.Material.Slate,
		parent = monument,
	})
	local crystal = makePart({
		name = "CoreObelisk",
		size = Vector3.new(5, 12, 5),
		cframe = CFrame.new(32, deckY + 7.2, -31) * CFrame.Angles(0, math.rad(45), 0),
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

local function buildPerimeterWalls(parent: Folder)
	local deckY = WorldBuilder.DECK_Y
	local walls = Instance.new("Model")
	walls.Name = "PerimeterWalls"
	walls.Parent = parent

	local minX, maxX = -219.2, 219.2
	local minZ, maxZ = -121.5, 49.2
	local spanX = 440
	local spanZ = maxZ - minZ + 1.6
	local midZ = (minZ + maxZ) * 0.5

	local stoneColor = Color3.fromRGB(168, 146, 118)
	local cliffColor = Color3.fromRGB(146, 116, 86)
	local grassCrestColor = Color3.fromRGB(78, 178, 68)
	local bushColor = Color3.fromRGB(96, 198, 80)
	local woodColor = Color3.fromRGB(142, 92, 54)
	local postColor = Color3.fromRGB(108, 66, 38)
	local capColor = Color3.fromRGB(228, 206, 174)

	-- Tall 38-stud scenic cliff + cobblestone retaining wall to hide background void completely
	local function addTallScenicWall(namePrefix: string, length: number, centerX: number, centerZ: number, alongX: boolean)
		local lowerSize = if alongX then Vector3.new(length, 10, 3.2) else Vector3.new(3.2, 10, length)
		local ledgeSize = if alongX then Vector3.new(length + 1, 0.8, 3.8) else Vector3.new(3.8, 0.8, length + 1)
		local cliffSize = if alongX then Vector3.new(length + 2, 24, 5.5) else Vector3.new(5.5, 24, length + 2)
		local crestSize = if alongX then Vector3.new(length + 3, 4.2, 6.4) else Vector3.new(6.4, 4.2, length + 3)

		local cliffShift = if alongX then Vector3.new(0, 0, -1.2) else Vector3.new(if centerX < 0 then -1.2 else 1.2, 0, 0)

		makePart({
			name = namePrefix .. "_Cobble",
			size = lowerSize,
			cframe = CFrame.new(centerX, deckY + 5, centerZ),
			color = stoneColor,
			material = Enum.Material.Cobblestone,
			parent = walls,
		})
		makePart({
			name = namePrefix .. "_Ledge",
			size = ledgeSize,
			cframe = CFrame.new(centerX, deckY + 10.4, centerZ),
			color = capColor,
			material = Enum.Material.SmoothPlastic,
			parent = walls,
		})
		makePart({
			name = namePrefix .. "_Cliff",
			size = cliffSize,
			cframe = CFrame.new(Vector3.new(centerX, deckY + 22.4, centerZ) + cliffShift),
			color = cliffColor,
			material = Enum.Material.Rock,
			parent = walls,
		})
		makePart({
			name = namePrefix .. "_GrassCrest",
			size = crestSize,
			cframe = CFrame.new(Vector3.new(centerX, deckY + 36.2, centerZ) + cliffShift),
			color = grassCrestColor,
			material = Enum.Material.Grass,
			parent = walls,
		})

		local half = length * 0.5
		local steps = math.max(1, math.floor(length / 44 + 0.5))
		for i = 0, steps do
			local offset = -half + (i / steps) * length
			local px = if alongX then (centerX + offset) else centerX
			local pz = if alongX then centerZ else (centerZ + offset)
			makePart({
				name = namePrefix .. "_Pilaster_" .. i,
				size = Vector3.new(3.6, 11.2, 3.6),
				cframe = CFrame.new(px, deckY + 5.6, pz),
				color = postColor,
				material = Enum.Material.WoodPlanks,
				parent = walls,
			})
			makePart({
				name = namePrefix .. "_Bush_" .. i,
				size = Vector3.new(11, 7.5, 11),
				cframe = CFrame.new(Vector3.new(px, deckY + 39.2, pz) + cliffShift),
				color = if i % 2 == 0 then bushColor else grassCrestColor,
				material = Enum.Material.Grass,
				shape = Enum.PartType.Ball,
				parent = walls,
			})
		end
	end

	-- Back wall full width, and Left/Right tall walls back from Z = -121.5 .. +16
	addTallScenicWall("Back", spanX + 3, 0, minZ, true)

	local tallSideStartZ, tallSideEndZ = minZ, 16
	local tallSideLen = tallSideEndZ - tallSideStartZ
	local tallSideMidZ = (tallSideStartZ + tallSideEndZ) * 0.5
	addTallScenicWall("LeftTall", tallSideLen, minX, tallSideMidZ, false)
	addTallScenicWall("RightTall", tallSideLen, maxX, tallSideMidZ, false)

	-- Stepped headland transition near the front drilling strip (Z = +16 .. +34 -> +34 .. +49.2)
	for _, side in ipairs({ { name = "Left", x = minX }, { name = "Right", x = maxX } }) do
		makePart({
			name = side.name .. "_StepMidWall",
			size = Vector3.new(3.2, 16, 18),
			cframe = CFrame.new(side.x, deckY + 8, 25),
			color = cliffColor,
			material = Enum.Material.Rock,
			parent = walls,
		})
		makePart({
			name = side.name .. "_StepMidGrass",
			size = Vector3.new(4.2, 3, 19),
			cframe = CFrame.new(side.x, deckY + 17.5, 25),
			color = grassCrestColor,
			material = Enum.Material.Grass,
			parent = walls,
		})
		makePart({
			name = side.name .. "_StepLowWall",
			size = Vector3.new(1.6, 3.8, 15.2),
			cframe = CFrame.new(side.x, deckY + 1.9, 41.6),
			color = woodColor,
			material = Enum.Material.WoodPlanks,
			parent = walls,
		})
		makePart({
			name = side.name .. "_StepLowCap",
			size = Vector3.new(2.1, 0.6, 15.6),
			cframe = CFrame.new(side.x, deckY + 4.1, 41.6),
			color = capColor,
			material = Enum.Material.SmoothPlastic,
			parent = walls,
		})
	end

	-- Open-sightline double-rail timber fence along the Front cliff edge
	for idx, railY in ipairs({ deckY + 1.4, deckY + 3.2 }) do
		makePart({
			name = "FrontRail_" .. idx,
			size = Vector3.new(spanX, 0.55, 0.7),
			cframe = CFrame.new(0, railY, maxZ),
			color = woodColor,
			material = Enum.Material.WoodPlanks,
			parent = walls,
		})
	end
	local frontSteps = math.floor(spanX / 44 + 0.5)
	for i = 0, frontSteps do
		local px = -spanX * 0.5 + (i / frontSteps) * spanX
		makePart({
			name = "FrontPost_" .. i,
			size = Vector3.new(1.6, 4.0, 1.6),
			cframe = CFrame.new(px, deckY + 2.0, maxZ),
			color = postColor,
			material = Enum.Material.WoodPlanks,
			parent = walls,
		})
	end

	-- Tall invisible safety barriers (CanQuery = false so cameras never zoom in)
	local barriers = {
		{ name = "BarrierBack", size = Vector3.new(spanX + 4, 50, 2), pos = Vector3.new(0, deckY + 25, minZ) },
		{ name = "BarrierFront", size = Vector3.new(spanX + 4, 50, 2), pos = Vector3.new(0, deckY + 25, maxZ) },
		{ name = "BarrierLeft", size = Vector3.new(2, 50, spanZ + 4), pos = Vector3.new(minX, deckY + 25, midZ) },
		{ name = "BarrierRight", size = Vector3.new(2, 50, spanZ + 4), pos = Vector3.new(maxX, deckY + 25, midZ) },
	}
	for _, b in ipairs(barriers) do
		local part = makePart({
			name = b.name,
			size = b.size,
			cframe = CFrame.new(b.pos),
			color = Color3.new(1, 1, 1),
			transparency = 1,
			canCollide = true,
			parent = walls,
		})
		part.CanQuery = false
		part.CastShadow = false
	end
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
		if
			existing:GetAttribute("ManualEdit") == true
			or (existing:FindFirstChild("Plots") and existing:FindFirstChild("SharedDrillSite"))
			or (existing:GetAttribute("WorldVersion") == WorldBuilder.WORLD_VERSION and existing:GetAttribute("DeckY") == WorldBuilder.DECK_Y)
		then
			local bitShop = existing:FindFirstChild("BitShopStall", true) or Workspace:FindFirstChild("BitShopStall", true)
			if bitShop and bitShop:IsA("Model") then
				local deckY = (existing:GetAttribute("DeckY") :: number?) or WorldBuilder.DECK_Y
				populateBitShopDisplay(bitShop, deckY)
			end
			local plots = existing:FindFirstChild("Plots")
			if plots then
				for _, plotModel in ipairs(plots:GetChildren()) do
					local quarryPad = plotModel:FindFirstChild("QuarryPad")
					local holder = quarryPad and quarryPad:FindFirstChild("BoulderHolder")
					local boulder = holder and holder:FindFirstChild("TestBoulder")
					local stalePrompt = boulder and boulder:FindFirstChildOfClass("ProximityPrompt")
					if stalePrompt then
						stalePrompt:Destroy()
					end
				end
			end
			return existing
		end
		existing:Destroy()
	end

	local worldFolder = Instance.new("Folder")
	worldFolder.Name = "DropADrillWorld"
	worldFolder:SetAttribute("WorldVersion", WorldBuilder.WORLD_VERSION)
	worldFolder:SetAttribute("DeckY", WorldBuilder.DECK_Y)
	worldFolder.Parent = Workspace

	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = worldFolder

	buildCentralPlaza(worldFolder)
	buildSharedDrillSite(worldFolder)
	buildPerimeterWalls(worldFolder)
	for i, plotX in ipairs(WorldBuilder.PLOT_XS) do
		buildPlot(i, plotX, plotsFolder)
	end

	return worldFolder
end

return WorldBuilder
