--!strict
-- Builds the Drop a Drill unified 8-stratum Earth monolith, back player plots, middle shop courtyard on grass,
-- front shared drilling strip, and tall scenic perimeter walls. Idempotent: safe to run in Edit or Runtime.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ModelFactory = require(ReplicatedStorage.Shared.ModelFactory)
local FontTheme = require(ReplicatedStorage.Shared.FontTheme)

local CliffDrillRig = require(script.Parent.CliffDrillRig)
local SignageBuilder = require(script.Parent.SignageBuilder)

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
	lbl.FontFace = FontTheme.Heavy
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = FontTheme.StrokeColor
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = lbl

	return lbl
end

local function configureLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 1.9
	Lighting.Ambient = Color3.fromRGB(118, 130, 148)
	Lighting.OutdoorAmbient = Color3.fromRGB(130, 145, 165)
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25
	Lighting.GeographicLatitude = 35
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo.Density = 0.15
		atmo.Offset = 0.25
		atmo.Color = Color3.fromRGB(185, 218, 250)
		atmo.Decay = Color3.fromRGB(135, 180, 232)
		atmo.Glare = 0.05
		atmo.Haze = 0.5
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
	signLabel.FontFace = FontTheme.Heavy
	signLabel.TextColor3 = Color3.fromRGB(255, 224, 108)
	signLabel.TextScaled = true
	signLabel.Text = "UNCLAIMED MUSEUM " .. plotIndex
	signLabel.Parent = signGui
	local signStroke = Instance.new("UIStroke")
	signStroke.Thickness = 4
	signStroke.Color = FontTheme.StrokeColor
	signStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	signStroke.LineJoinMode = Enum.LineJoinMode.Round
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
	SignageBuilder.ensureQuarrySign(quarryModel)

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
	SignageBuilder.ensureVaultSign(vaultModel)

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
			SignageBuilder.upgradePedestalPlaque(pModel)
			SignageBuilder.updatePedestalPlaque(pModel, { mode = "empty", slot = slotIndex })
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
			titleLbl.FontFace = FontTheme.Heavy
			titleLbl.TextColor3 = Color3.new(1, 1, 1)
			titleLbl.TextSize = 40
			titleLbl.Text = string.upper(stratum.name)
			titleLbl.Parent = card

			local tStroke = Instance.new("UIStroke")
			tStroke.Thickness = 4
			tStroke.Color = FontTheme.StrokeColor
			tStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			tStroke.LineJoinMode = Enum.LineJoinMode.Round
			tStroke.Parent = titleLbl

			local metaLbl = Instance.new("TextLabel")
			metaLbl.Size = UDim2.new(1, -24, 0, 42)
			metaLbl.Position = UDim2.fromOffset(12, 74)
			metaLbl.BackgroundTransparency = 1
			metaLbl.FontFace = FontTheme.Heavy
			metaLbl.TextColor3 = Color3.fromRGB(255, 214, 92)
			metaLbl.TextSize = 28
			metaLbl.Text = string.format("%dm – %dm  •  x%.1f LUCK", stratum.minDepth, stratum.maxDepth, stratum.luckMult)
			metaLbl.Parent = card

			local mStroke = Instance.new("UIStroke")
			mStroke.Thickness = 3
			mStroke.Color = FontTheme.StrokeColor
			mStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			mStroke.LineJoinMode = Enum.LineJoinMode.Round
			mStroke.Parent = metaLbl

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, -28, 0, 56)
			descLbl.Position = UDim2.fromOffset(14, 120)
			descLbl.BackgroundTransparency = 1
			descLbl.FontFace = FontTheme.ExtraBold
			descLbl.TextColor3 = Color3.fromRGB(255, 244, 224)
			descLbl.TextSize = 20
			descLbl.TextWrapped = true
			descLbl.Text = stratum.description
			descLbl.Parent = card

			local dStroke = Instance.new("UIStroke")
			dStroke.Thickness = 2.6
			dStroke.Color = FontTheme.StrokeColor
			dStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			dStroke.LineJoinMode = Enum.LineJoinMode.Round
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

	WorldBuilder.upgradeEarthColumnTransitions(columnModel)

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
	local isRemodeled = bitShop:GetAttribute("RemodeledShop") == true
	local spacingX = math.clamp(deckW * 0.275, 3.6, 6.0)
	local pedDiam = math.clamp(spacingX * 0.48, 2.0, 3.0)
	local deckBackZ = -deckD * 0.5
	local counterBackZ = counterLocalPos.Z - counterSize.Z * 0.5
	local counterTopY = counterLocalPos.Y + counterSize.Y * 0.5

	if isRemodeled then
		local counterTopPart = bitShop:FindFirstChild("CounterTop") :: BasePart?
		local topY = counterTopY
		local topZ = counterLocalPos.Z
		if counterTopPart then
			local localTop = stallCF:PointToObjectSpace(counterTopPart.Position)
			topY = localTop.Y + counterTopPart.Size.Y * 0.5
			topZ = localTop.Z
		end

		local remodeledSpecs = {
			{ bitId = "iron_spiral", localX = -4.6, bitOffset = 1.85, scale = 0.55, glowColor = Color3.fromRGB(165, 225, 255) },
			{ bitId = "void_core", localX = 1.5, bitOffset = 2.10, scale = 0.58, glowColor = Color3.fromRGB(220, 75, 255) },
			{ bitId = "diamond_crown", localX = 4.9, bitOffset = 1.90, scale = 0.55, glowColor = Color3.fromRGB(95, 235, 255) },
		}
		for idx, spec in ipairs(remodeledSpecs) do
			local bitDef = GameConfig.BitsById[spec.bitId]
			if bitDef then
				makePart({
					name = "ShowcasePedestal_" .. spec.bitId,
					size = Vector3.new(2.3, 0.38, 2.1),
					cframe = stallCF * CFrame.new(spec.localX, topY + 0.19, topZ),
					color = Color3.fromRGB(48, 56, 70),
					material = Enum.Material.Plastic,
					parent = bitShop,
				})
				makePart({
					name = "ShowcaseTrim_" .. spec.bitId,
					size = Vector3.new(1.75, 0.12, 1.55),
					cframe = stallCF * CFrame.new(spec.localX, topY + 0.44, topZ),
					color = spec.glowColor,
					material = Enum.Material.Neon,
					parent = bitShop,
				})
				local bitWorldCF = stallCF * CFrame.new(spec.localX, topY + spec.bitOffset, topZ)
				local bitModel = ModelFactory.buildDrillBitModel(
					spec.bitId,
					bitWorldCF * CFrame.Angles(0, math.rad(25), 0),
					{ previewMode = false, includeVfx = true, vfxContext = "Showcase" }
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

		-- Miner Barney standing clearly visible in the left-center window behind the counter
		local npc = Instance.new("Model")
		npc.Name = "ShopkeeperNPC"
		npc.Parent = bitShop
		local npcLocalX = -1.6
		local npcLocalZ = topZ - 2.35
		local deckPart = bitShop:FindFirstChild("ShopDeck") :: BasePart?
		local deckTopY = if deckPart then (stallCF:PointToObjectSpace(deckPart.Position).Y + deckPart.Size.Y * 0.5) else 1.15
		local stoolH = math.max(0.35, topY - deckTopY - 3.35)
		makePart({
			name = "StepStool",
			size = Vector3.new(2.6, stoolH, 1.8),
			cframe = stallCF * CFrame.new(npcLocalX, deckTopY + stoolH * 0.5, npcLocalZ),
			color = Color3.fromRGB(122, 84, 52),
			material = Enum.Material.WoodPlanks,
			canCollide = false,
			parent = npc,
		})
		local npcCF = stallCF * CFrame.new(npcLocalX, deckTopY + stoolH, npcLocalZ)
		local headCol = Color3.fromRGB(248, 240, 224)
		local overallsCol = Color3.fromRGB(255, 198, 36)
		local shirtCol = Color3.fromRGB(255, 224, 128)
		local pantsCol = Color3.fromRGB(218, 152, 24)
		local hatCol = Color3.fromRGB(255, 212, 42)

		makePart({ name = "LegL", size = Vector3.new(0.85, 2.0, 0.9), cframe = npcCF * CFrame.new(-0.5, 1.0, 0), color = pantsCol, canCollide = false, parent = npc })
		makePart({ name = "LegR", size = Vector3.new(0.85, 2.0, 0.9), cframe = npcCF * CFrame.new(0.5, 1.0, 0), color = pantsCol, canCollide = false, parent = npc })
		makePart({ name = "Torso", size = Vector3.new(2.0, 2.0, 1.05), cframe = npcCF * CFrame.new(0, 3.0, 0), color = overallsCol, canCollide = false, parent = npc })
		makePart({ name = "OverallStrapL", size = Vector3.new(0.32, 1.8, 1.12), cframe = npcCF * CFrame.new(-0.55, 3.05, 0), color = pantsCol, canCollide = false, parent = npc })
		makePart({ name = "OverallStrapR", size = Vector3.new(0.32, 1.8, 1.12), cframe = npcCF * CFrame.new(0.55, 3.05, 0), color = pantsCol, canCollide = false, parent = npc })
		makePart({ name = "OverallPocket", size = Vector3.new(0.85, 0.65, 0.14), cframe = npcCF * CFrame.new(0, 2.7, 0.56), color = Color3.fromRGB(255, 222, 85), canCollide = false, parent = npc })
		makePart({ name = "ArmL", size = Vector3.new(0.75, 1.8, 0.85), cframe = npcCF * CFrame.new(-1.42, 3.05, 0.10) * CFrame.Angles(math.rad(-14), 0, math.rad(8)), color = shirtCol, canCollide = false, parent = npc })
		makePart({ name = "ArmR", size = Vector3.new(0.75, 1.8, 0.85), cframe = npcCF * CFrame.new(1.42, 3.15, 0.35) * CFrame.Angles(math.rad(-42), 0, math.rad(-8)), color = shirtCol, canCollide = false, parent = npc })
		local head = makePart({ name = "Head", size = Vector3.new(1.35, 1.28, 1.28), cframe = npcCF * CFrame.new(0, 4.66, 0), color = headCol, canCollide = false, parent = npc })
		makePart({ name = "EyeL", size = Vector3.new(0.18, 0.24, 0.1), cframe = npcCF * CFrame.new(-0.28, 4.74, 0.64), color = Color3.fromRGB(22, 24, 30), canCollide = false, parent = npc })
		makePart({ name = "EyeR", size = Vector3.new(0.18, 0.24, 0.1), cframe = npcCF * CFrame.new(0.28, 4.74, 0.64), color = Color3.fromRGB(22, 24, 30), canCollide = false, parent = npc })
		makePart({ name = "HardHatBrim", size = Vector3.new(1.76, 0.18, 1.84), cframe = npcCF * CFrame.new(0, 5.28, 0.12), color = hatCol, canCollide = false, parent = npc })
		makePart({ name = "HardHatDome", size = Vector3.new(1.46, 0.64, 1.46), cframe = npcCF * CFrame.new(0, 5.58, 0), color = hatCol, canCollide = false, parent = npc })
		makePart({ name = "Headlamp", size = Vector3.new(0.46, 0.34, 0.26), cframe = npcCF * CFrame.new(0, 5.60, 0.74), color = Color3.fromRGB(255, 248, 175), material = Enum.Material.Neon, canCollide = false, parent = npc })
		makeBillboardLabel(head, "NpcTag", Vector3.new(0, 2.15, 0), UDim2.fromOffset(135, 26), "MINER BARNEY", Color3.fromRGB(255, 224, 110), 32)

		bitShop:SetAttribute("ShowcaseVersion", WorldBuilder.WORLD_VERSION)
		return
	end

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
				{ previewMode = false, includeVfx = true, vfxContext = "Showcase" }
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

function WorldBuilder.buildBitShopStall(parent: Instance, baseCF: CFrame): Model
	local bitShop = Instance.new("Model")
	bitShop.Name = "BitShopStall"
	bitShop.Parent = parent

	local SLATE_DARK = Color3.fromRGB(48, 56, 70)
	local STEEL_DARK = Color3.fromRGB(40, 44, 54)
	local GOLD_STUD = Color3.fromRGB(245, 198, 28)
	local WOOD_AMBER = Color3.fromRGB(218, 122, 42)
	local WOOD_FRAME = Color3.fromRGB(168, 92, 34)
	local WOOD_DARK = Color3.fromRGB(110, 62, 28)
	local PILLAR_WHITE = Color3.fromRGB(245, 246, 250)
	local AWNING_CORAL = Color3.fromRGB(242, 102, 68)
	local AWNING_CREAM = Color3.fromRGB(252, 240, 206)
	local LANTERN_GLOW = Color3.fromRGB(255, 238, 150)
	local CYAN_NEON = Color3.fromRGB(85, 235, 255)

	local function addStudPart(
		name: string,
		size: Vector3,
		localCF: CFrame,
		color: Color3,
		allFacesStuds: boolean,
		partParent: Instance?,
		canCollide: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * localCF
		p.Color = color
		p.Material = Enum.Material.Plastic
		p.Anchored = true
		p.CanCollide = if canCollide ~= nil then canCollide else true
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Smooth
		if allFacesStuds then
			p.FrontSurface = Enum.SurfaceType.Studs
			p.BackSurface = Enum.SurfaceType.Studs
			p.LeftSurface = Enum.SurfaceType.Studs
			p.RightSurface = Enum.SurfaceType.Studs
		else
			p.FrontSurface = Enum.SurfaceType.Smooth
			p.BackSurface = Enum.SurfaceType.Smooth
			p.LeftSurface = Enum.SurfaceType.Smooth
			p.RightSurface = Enum.SurfaceType.Smooth
		end
		p.Parent = partParent or bitShop
		return p
	end

	local function addPart(
		name: string,
		size: Vector3,
		localCF: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?,
		canCollide: boolean?,
		partParent: Instance?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * localCF
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		p.Anchored = true
		p.CanCollide = if canCollide ~= nil then canCollide else true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.FrontSurface = Enum.SurfaceType.Smooth
		p.BackSurface = Enum.SurfaceType.Smooth
		p.LeftSurface = Enum.SurfaceType.Smooth
		p.RightSurface = Enum.SurfaceType.Smooth
		p.Parent = partParent or bitShop
		return p
	end

	-- 1. 2-Tier Studded Deck & Gold Studded Border Trim
	addStudPart("ShopDeck", Vector3.new(18.4, 1.15, 10.4), CFrame.new(0, 0.575, 0), SLATE_DARK, false)
	addStudPart("DeckGoldBack", Vector3.new(18.8, 0.58, 0.72), CFrame.new(0, 1.14, -5.04), GOLD_STUD, true)
	addStudPart("DeckGoldL", Vector3.new(0.72, 0.58, 10.8), CFrame.new(-9.04, 1.14, 0), GOLD_STUD, true)
	addStudPart("DeckGoldR", Vector3.new(0.72, 0.58, 10.8), CFrame.new(9.04, 1.14, 0), GOLD_STUD, true)
	addStudPart("DeckGoldFrontL", Vector3.new(5.4, 0.58, 0.72), CFrame.new(-6.70, 1.14, 5.04), GOLD_STUD, true)
	addStudPart("DeckGoldFrontR", Vector3.new(5.4, 0.58, 0.72), CFrame.new(6.70, 1.14, 5.04), GOLD_STUD, true)

	-- 2. Three Wide Front Studded Steps (+Z facing walkway)
	local stepSpecs = {
		{ y = 0.22, z = 6.95 },
		{ y = 0.66, z = 6.08 },
		{ y = 1.10, z = 5.21 },
	}
	for i, s in ipairs(stepSpecs) do
		addStudPart("StepTread_" .. i, Vector3.new(6.8, 0.44, 0.95), CFrame.new(0, s.y, s.z), SLATE_DARK, false)
		addStudPart("StepCapL_" .. i, Vector3.new(0.55, 0.48, 0.98), CFrame.new(-3.675, s.y + 0.02, s.z), GOLD_STUD, true)
		addStudPart("StepCapR_" .. i, Vector3.new(0.55, 0.48, 0.98), CFrame.new(3.675, s.y + 0.02, s.z), GOLD_STUD, true)
	end

	-- 3. Left-Front Props: Wooden Crate & Leaning Golden Gear
	local propsModel = Instance.new("Model")
	propsModel.Name = "WorkshopProps"
	propsModel.Parent = bitShop
	local crateCF = CFrame.new(-7.55, 0.98, 6.45) * CFrame.Angles(0, math.rad(14), 0)
	addPart("CrateCore", Vector3.new(2.05, 1.95, 2.05), crateCF, WOOD_DARK, Enum.Material.WoodPlanks, nil, true, propsModel)
	addPart("CrateTopRim", Vector3.new(2.22, 0.22, 2.22), crateCF * CFrame.new(0, 0.90, 0), WOOD_FRAME, Enum.Material.WoodPlanks, nil, false, propsModel)
	addPart("CrateBotRim", Vector3.new(2.22, 0.22, 2.22), crateCF * CFrame.new(0, -0.88, 0), WOOD_FRAME, Enum.Material.WoodPlanks, nil, false, propsModel)
	addPart("CrateBraceF", Vector3.new(2.35, 0.22, 0.16), crateCF * CFrame.new(0, 0, 1.05) * CFrame.Angles(0, 0, math.rad(42)), WOOD_FRAME, Enum.Material.WoodPlanks, nil, false, propsModel)
	addPart("CrateBraceR", Vector3.new(0.16, 0.22, 2.35), crateCF * CFrame.new(1.05, 0, 0) * CFrame.Angles(math.rad(42), 0, 0), WOOD_FRAME, Enum.Material.WoodPlanks, nil, false, propsModel)

	local gearCF = CFrame.new(-5.78, 1.05, 6.65) * CFrame.Angles(math.rad(-14), math.rad(18), 0)
	addPart("GearHub", Vector3.new(0.34, 1.55, 1.55), gearCF * CFrame.Angles(0, math.rad(90), 0), GOLD_STUD, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false, propsModel)
	addPart("GearHole", Vector3.new(0.40, 0.55, 0.55), gearCF * CFrame.Angles(0, math.rad(90), 0), WOOD_DARK, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false, propsModel)
	for t = 1, 8 do
		local ang = (t - 1) * (math.pi * 2 / 8)
		addPart(
			"GearTooth_" .. t,
			Vector3.new(0.32, 0.34, 0.32),
			gearCF * CFrame.Angles(0, 0, ang) * CFrame.new(0, 0.88, 0),
			GOLD_STUD,
			Enum.Material.SmoothPlastic,
			nil,
			false,
			propsModel
		)
	end

	-- 4. Workshop Counter + Emblem Plaque
	local counter = addPart("ShopCounter", Vector3.new(13.6, 3.30, 2.85), CFrame.new(0, 2.80, 1.75), WOOD_FRAME, Enum.Material.WoodPlanks)
	makePrompt(counter, "Open Bit Shop", "Drill Bit Shop", 14)

	addPart("CounterPanelL", Vector3.new(4.5, 2.15, 0.18), CFrame.new(-3.85, 2.75, 3.16), WOOD_AMBER, Enum.Material.WoodPlanks, nil, false)
	addPart("CounterPanelR", Vector3.new(4.5, 2.15, 0.18), CFrame.new(3.85, 2.75, 3.16), WOOD_AMBER, Enum.Material.WoodPlanks, nil, false)
	addPart("CounterSteelBot", Vector3.new(13.85, 0.34, 3.05), CFrame.new(0, 1.32, 1.75), STEEL_DARK, Enum.Material.Metal, nil, false)
	addPart("CounterCornerL", Vector3.new(0.45, 3.20, 3.05), CFrame.new(-6.68, 2.80, 1.75), STEEL_DARK, Enum.Material.Metal, nil, false)
	addPart("CounterCornerR", Vector3.new(0.45, 3.20, 3.05), CFrame.new(6.68, 2.80, 1.75), STEEL_DARK, Enum.Material.Metal, nil, false)
	addStudPart("CounterGoldApron", Vector3.new(14.0, 0.46, 3.15), CFrame.new(0, 4.35, 1.75), GOLD_STUD, true, nil, false)
	addStudPart("CounterTop", Vector3.new(14.4, 0.52, 3.40), CFrame.new(0, 4.84, 1.75), SLATE_DARK, false)

	-- Center front Drill-and-Gear Emblem Plaque
	addPart("EmblemBack", Vector3.new(2.15, 2.05, 0.22), CFrame.new(0, 2.75, 3.24), WOOD_DARK, Enum.Material.SmoothPlastic, nil, false)
	addPart("EmblemFrameT", Vector3.new(2.32, 0.18, 0.26), CFrame.new(0, 3.74, 3.24), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false)
	addPart("EmblemFrameB", Vector3.new(2.32, 0.18, 0.26), CFrame.new(0, 1.76, 3.24), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false)
	addPart("EmblemFrameL", Vector3.new(0.18, 2.10, 0.26), CFrame.new(-1.08, 2.75, 3.24), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false)
	addPart("EmblemFrameR", Vector3.new(0.18, 2.10, 0.26), CFrame.new(1.08, 2.75, 3.24), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false)
	for g = 1, 8 do
		local ang = (g - 1) * (math.pi * 2 / 8)
		addPart("EmblemGear_" .. g, Vector3.new(0.22, 0.22, 0.14), CFrame.new(0, 2.75, 3.36) * CFrame.Angles(0, 0, ang) * CFrame.new(0, 0.56, 0), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false)
	end
	addPart("EmblemDrill", Vector3.new(0.32, 1.25, 0.18), CFrame.new(0, 2.75, 3.40) * CFrame.Angles(0, 0, math.rad(-42)), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false)

	-- 5. Four White-and-Gold Studded Pillars + Steel Brackets + Hanging Mining Lanterns
	local pillarCoords = {
		{ tag = "FL", x = -7.45, z = 1.75, front = true },
		{ tag = "FR", x = 7.45, z = 1.75, front = true },
		{ tag = "BL", x = -7.45, z = -3.85, front = false },
		{ tag = "BR", x = 7.45, z = -3.85, front = false },
	}
	for _, p in ipairs(pillarCoords) do
		addStudPart("PillarPlinth_" .. p.tag, Vector3.new(1.95, 1.15, 1.95), CFrame.new(p.x, 1.72, p.z), GOLD_STUD, true)
		addStudPart("PillarShaft_" .. p.tag, Vector3.new(1.50, 7.20, 1.50), CFrame.new(p.x, 5.88, p.z), PILLAR_WHITE, true)
		addPart("PillarBand_" .. p.tag, Vector3.new(1.68, 0.65, 1.68), CFrame.new(p.x, 4.55, p.z), STEEL_DARK, Enum.Material.Metal)
		addStudPart("PillarCap_" .. p.tag, Vector3.new(1.95, 0.85, 1.95), CFrame.new(p.x, 9.72, p.z), GOLD_STUD, true)
	end

	addPart("BraceFL", Vector3.new(0.42, 2.8, 0.42), CFrame.new(-6.15, 9.0, 1.75) * CFrame.Angles(0, 0, math.rad(-42)), STEEL_DARK, Enum.Material.Metal, nil, false)
	addPart("BraceFR", Vector3.new(0.42, 2.8, 0.42), CFrame.new(6.15, 9.0, 1.75) * CFrame.Angles(0, 0, math.rad(42)), STEEL_DARK, Enum.Material.Metal, nil, false)

	for _, side in ipairs({ -1, 1 }) do
		local lx = side * 7.45
		local lz = 3.05
		local tag = if side < 0 then "L" else "R"
		addPart("LanternArm_" .. tag, Vector3.new(0.28, 0.28, 1.35), CFrame.new(lx, 9.25, 2.45), STEEL_DARK, Enum.Material.Metal, nil, false)
		addPart("LanternChain_" .. tag, Vector3.new(0.16, 0.65, 0.16), CFrame.new(lx, 8.88, lz), STEEL_DARK, Enum.Material.Metal, nil, false)
		addPart("LanternCap_" .. tag, Vector3.new(0.95, 0.22, 0.95), CFrame.new(lx, 8.50, lz), STEEL_DARK, Enum.Material.Metal, nil, false)
		local lCore = addPart("LanternCore_" .. tag, Vector3.new(0.62, 0.72, 0.62), CFrame.new(lx, 8.05, lz), LANTERN_GLOW, Enum.Material.Neon, nil, false)
		addPart("LanternBase_" .. tag, Vector3.new(0.88, 0.20, 0.88), CFrame.new(lx, 7.62, lz), STEEL_DARK, Enum.Material.Metal, nil, false)
		for _, cx in ipairs({ -0.34, 0.34 }) do
			for _, cz in ipairs({ -0.34, 0.34 }) do
				addPart("LanternStrut_" .. tag, Vector3.new(0.10, 0.76, 0.10), CFrame.new(lx + cx, 8.05, lz + cz), STEEL_DARK, Enum.Material.Metal, nil, false)
			end
		end
		local pl = Instance.new("PointLight")
		pl.Color = LANTERN_GLOW
		pl.Brightness = 1.2
		pl.Range = 14
		pl.Shadows = false
		pl.Parent = lCore
	end

	-- 6. Coral-and-Cream Striped Awning Roof
	addPart("Canopy", Vector3.new(17.8, 0.55, 9.2), CFrame.new(0, 10.35, -0.55), STEEL_DARK, Enum.Material.Metal)
	addStudPart("RoofBackCap", Vector3.new(17.2, 0.45, 4.4), CFrame.new(0, 12.15, -3.15), SLATE_DARK, false)

	local stripeCount = 11
	local stripeW = 1.56
	local startX = -((stripeCount - 1) * stripeW) * 0.5
	for i = 1, stripeCount do
		local sx = startX + (i - 1) * stripeW
		local col = if i % 2 == 1 then AWNING_CORAL else AWNING_CREAM
		local valH = if i % 2 == 1 then 0.95 else 0.78
		addStudPart("AwningStripe_" .. i, Vector3.new(stripeW, 0.48, 5.6), CFrame.new(sx, 11.45, 1.48) * CFrame.Angles(math.rad(-22), 0, 0), col, false)
		addStudPart("AwningValance_" .. i, Vector3.new(stripeW, valH, 0.46), CFrame.new(sx, 10.12, 4.02), col, false, nil, false)
	end

	-- 7. Framed "DRILL BIT SHOP" Marquee Signboard & Spiral Drill Sculpture (cleared above awning)
	local signZ = 2.62
	local signBack = addPart("ShopSignBacking", Vector3.new(11.6, 2.75, 0.82), CFrame.new(0, 14.35, signZ), SLATE_DARK, Enum.Material.SmoothPlastic)
	addPart("ShopSignCrest", Vector3.new(4.2, 1.45, 0.68), CFrame.new(0, 16.15, signZ), SLATE_DARK, Enum.Material.SmoothPlastic, nil, false)
	addStudPart("SignTrimT", Vector3.new(12.0, 0.34, 0.80), CFrame.new(0, 15.82, signZ), GOLD_STUD, true, nil, false)
	addStudPart("SignTrimB", Vector3.new(12.0, 0.34, 0.80), CFrame.new(0, 12.88, signZ), GOLD_STUD, true, nil, false)
	addStudPart("SignTrimL", Vector3.new(0.36, 3.25, 0.80), CFrame.new(-5.88, 14.35, signZ), GOLD_STUD, true, nil, false)
	addStudPart("SignTrimR", Vector3.new(0.36, 3.25, 0.80), CFrame.new(5.88, 14.35, signZ), GOLD_STUD, true, nil, false)
	addStudPart("CrestTrimT", Vector3.new(4.5, 0.30, 0.76), CFrame.new(0, 16.95, signZ), GOLD_STUD, true, nil, false)
	for _, cx in ipairs({ -5.88, 5.88 }) do
		for _, cy in ipairs({ 12.88, 15.82 }) do
			addPart("SignCorner", Vector3.new(0.56, 0.56, 0.88), CFrame.new(cx, cy, signZ), STEEL_DARK, Enum.Material.Metal, nil, false)
		end
	end

	local signGui = Instance.new("SurfaceGui")
	signGui.Name = "MarqueeSignGui"
	signGui.Face = Enum.NormalId.Back -- +Z local faces front toward the walkway
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	signGui.CanvasSize = Vector2.new(900, 220)
	signGui.LightInfluence = 0
	signGui.ZOffset = 1
	signGui.Parent = signBack

	local signLbl = Instance.new("TextLabel")
	signLbl.Name = "Title"
	signLbl.Size = UDim2.new(1, -36, 1, -24)
	signLbl.Position = UDim2.fromOffset(18, 12)
	signLbl.BackgroundTransparency = 1
	signLbl.FontFace = FontTheme.Heavy
	signLbl.Text = "DRILL BIT SHOP"
	signLbl.TextColor3 = Color3.fromRGB(255, 214, 52)
	signLbl.TextScaled = true
	signLbl.Parent = signGui

	local signStroke = Instance.new("UIStroke")
	signStroke.Thickness = 9
	signStroke.Color = FontTheme.StrokeColor
	signStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	signStroke.LineJoinMode = Enum.LineJoinMode.Round
	signStroke.Parent = signLbl

	-- Roof-Topper Golden & Cyan Spiral Drill Sculpture
	local topperZ = 3.05
	addPart("TopperShank", Vector3.new(0.65, 1.35, 1.35), CFrame.new(0, 17.95, topperZ) * CFrame.Angles(0, 0, math.rad(90)), GOLD_STUD, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	local drillSteps = 7
	local drillTopY = 17.55
	local stepH = 0.34
	for i = 1, drillSteps do
		local t = (i - 1) / (drillSteps - 1)
		local r = 1.15 + (0.20 - 1.15) * t
		local y = drillTopY - (i - 0.5) * stepH
		local isGold = (i % 2 == 1)
		local diam = (if isGold then r else (r * 0.88)) * 2
		addPart(
			"TopperCone_" .. i,
			Vector3.new(stepH + 0.02, diam, diam),
			CFrame.new(0, y, topperZ) * CFrame.Angles(0, 0, math.rad(90)),
			if isGold then GOLD_STUD else CYAN_NEON,
			if isGold then Enum.Material.SmoothPlastic else Enum.Material.Neon,
			Enum.PartType.Cylinder,
			false
		)
	end
	for arm = 0, 1 do
		local armOff = arm * math.pi
		for s = 1, 10 do
			local t = (s - 0.5) / 10
			local y = drillTopY - t * (drillSteps * stepH - 0.15)
			local r = 1.12 + (0.22 - 1.12) * t
			local theta = armOff + t * (math.pi * 2.4)
			local posCF = CFrame.new(0, y, topperZ) * CFrame.Angles(0, theta, 0) * CFrame.new(r, 0, 0)
			addPart("TopperFlute_" .. arm .. "_" .. s, Vector3.new(0.22, 0.26, 0.34 + (1 - t) * 0.25), posCF * CFrame.Angles(math.rad(28), 0, math.rad(18)), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false)
		end
	end

	bitShop:SetAttribute("RemodeledShop", true)
	populateBitShopDisplay(bitShop, baseCF.Position.Y)
	return bitShop
end

WorldBuilder.populateBitShopDisplay = populateBitShopDisplay

local function findBitShopStall(worldFolder: Folder?): Model?
	local byName = (worldFolder and worldFolder:FindFirstChild("BitShopStall", true))
		or Workspace:FindFirstChild("BitShopStall", true)
	if byName and byName:IsA("Model") then
		return byName
	end

	local marker = (worldFolder and (worldFolder:FindFirstChild("ShopCounter", true) or worldFolder:FindFirstChild("ShopDeck", true)))
		or Workspace:FindFirstChild("ShopCounter", true)
		or Workspace:FindFirstChild("ShopDeck", true)
	if marker then
		local model = marker:FindFirstAncestorOfClass("Model")
		if model then
			return model
		end
	end
	return nil
end

function WorldBuilder.getBitShopFrontCFrame(worldFolder: Folder?): CFrame
	local bitShop = findBitShopStall(worldFolder)
	if bitShop then
		local stallCF, _, _, counterLocalPos, counterSize = getBitShopBasis(bitShop, WorldBuilder.DECK_Y)
		local counterFrontZ = counterLocalPos.Z + counterSize.Z * 0.5
		local standPos = (stallCF * CFrame.new(counterLocalPos.X, 3.2, counterFrontZ + 6.0)).Position
		local lookTarget = (stallCF * CFrame.new(counterLocalPos.X, 3.2, counterLocalPos.Z)).Position
		return CFrame.lookAt(standPos, lookTarget)
	end
	return CFrame.lookAt(Vector3.new(-32, WorldBuilder.DECK_Y + 4, -17), Vector3.new(-32, WorldBuilder.DECK_Y + 4, -28))
end

function WorldBuilder.buildRebirthMonument(parent: Instance, baseCF: CFrame): Model
	local monument = Instance.new("Model")
	monument.Name = "RebirthMonument"
	monument.Parent = parent

	local GOLD = Color3.fromRGB(245, 198, 28)
	local NAVY_DARK = Color3.fromRGB(34, 30, 74)
	local SLATE_MID = Color3.fromRGB(64, 72, 92)
	local INDIGO_MID = Color3.fromRGB(76, 54, 152)
	local MAGENTA_NEON = Color3.fromRGB(245, 45, 255)
	local VIOLET_NEON = Color3.fromRGB(185, 45, 255)
	local RING_GOLD = Color3.fromRGB(255, 210, 75)
	local RING_PINK = Color3.fromRGB(255, 115, 235)

	local _, baseYaw, _ = baseCF:ToEulerAnglesYXZ()

	local function addStudPart(
		name: string,
		size: Vector3,
		localCF: CFrame,
		color: Color3,
		allFacesStuds: boolean,
		partParent: Instance
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * localCF
		p.Color = color
		p.Material = Enum.Material.Plastic
		p.Anchored = true
		p.CanCollide = true
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Smooth
		if allFacesStuds then
			p.FrontSurface = Enum.SurfaceType.Studs
			p.BackSurface = Enum.SurfaceType.Studs
			p.LeftSurface = Enum.SurfaceType.Studs
			p.RightSurface = Enum.SurfaceType.Studs
		else
			p.FrontSurface = Enum.SurfaceType.Smooth
			p.BackSurface = Enum.SurfaceType.Smooth
			p.LeftSurface = Enum.SurfaceType.Smooth
			p.RightSurface = Enum.SurfaceType.Smooth
		end
		p.Parent = partParent
		return p
	end

	local function addPart(
		name: string,
		size: Vector3,
		localCF: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?,
		canCollide: boolean?,
		partParent: Instance?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * localCF
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		p.Anchored = true
		p.CanCollide = if canCollide ~= nil then canCollide else true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.FrontSurface = Enum.SurfaceType.Smooth
		p.BackSurface = Enum.SurfaceType.Smooth
		p.LeftSurface = Enum.SurfaceType.Smooth
		p.RightSurface = Enum.SurfaceType.Smooth
		p.Parent = partParent or monument
		return p
	end

	local function addOctagonTier(
		prefix: string,
		width: number,
		height: number,
		centerY: number,
		color: Color3,
		studdedTop: boolean,
		tierParent: Instance
	)
		local chord = width * 0.41421
		for idx = 0, 3 do
			local angleRad = math.rad(idx * 45)
			local h = height - idx * 0.012
			local y = centerY - idx * 0.006
			local slabCF = CFrame.new(0, y, 0) * CFrame.Angles(0, angleRad, 0)
			if studdedTop then
				addStudPart(prefix .. "_" .. idx, Vector3.new(width, h, chord), slabCF, color, false, tierParent)
			else
				addPart(prefix .. "_" .. idx, Vector3.new(width, h, chord), slabCF, color, Enum.Material.SmoothPlastic, nil, true, tierParent)
			end
		end
	end

	local function setAnimAttrs(
		model: Model,
		pivotPart: BasePart,
		worldBaseYaw: number,
		tiltX: number,
		tiltZ: number,
		spinSpeed: number,
		bobAmp: number,
		bobSpeed: number,
		phase: number
	)
		model.PrimaryPart = pivotPart
		model:SetAttribute("MonumentFloatSpin", true)
		model:SetAttribute("BaseX", pivotPart.Position.X)
		model:SetAttribute("BaseY", pivotPart.Position.Y)
		model:SetAttribute("BaseZ", pivotPart.Position.Z)
		model:SetAttribute("BaseYaw", worldBaseYaw)
		model:SetAttribute("TiltX", tiltX)
		model:SetAttribute("TiltZ", tiltZ)
		model:SetAttribute("SpinSpeed", spinSpeed)
		model:SetAttribute("BobAmp", bobAmp)
		model:SetAttribute("BobSpeed", bobSpeed)
		model:SetAttribute("Phase", phase)
	end

	-- 1. Tier 1 Pedestal & Gold Studded Border
	local monumentBase = addStudPart("MonumentBase", Vector3.new(14.8, 0.75, 13.4), CFrame.new(0, 0.375, 0), NAVY_DARK, false, monument)
	makePrompt(monumentBase, "Index & Rebirth", "Core Monument", 14)

	addStudPart("GoldBorderBack", Vector3.new(14.2, 0.70, 1.05), CFrame.new(0, 1.10, -5.90), GOLD, true, monument)
	addStudPart("GoldBorderLeft", Vector3.new(1.05, 0.70, 12.85), CFrame.new(-6.575, 1.10, 0), GOLD, true, monument)
	addStudPart("GoldBorderRight", Vector3.new(1.05, 0.70, 12.85), CFrame.new(6.575, 1.10, 0), GOLD, true, monument)
	addStudPart("GoldBorderFrontL", Vector3.new(4.4, 0.70, 1.05), CFrame.new(-4.90, 1.10, 5.90), GOLD, true, monument)
	addStudPart("GoldBorderFrontR", Vector3.new(4.4, 0.70, 1.05), CFrame.new(4.90, 1.10, 5.90), GOLD, true, monument)

	-- 2. Front Studded Steps (+Z facing walkway)
	addStudPart("Step_1", Vector3.new(4.5, 0.55, 1.15), CFrame.new(0, 0.275, 7.05), SLATE_MID, false, monument)
	addStudPart("Step_2", Vector3.new(4.5, 0.55, 1.15), CFrame.new(0, 0.825, 6.10), SLATE_MID, false, monument)
	addStudPart("Step_3", Vector3.new(4.5, 0.55, 1.15), CFrame.new(0, 1.375, 5.15), SLATE_MID, false, monument)

	-- 3. Tier 2, 3 & 4 Octagonal Pedestal Tiers
	addOctagonTier("SlateTier", 10.6, 1.50, 1.50, SLATE_MID, true, monument)
	addOctagonTier("NavyTier", 7.8, 1.10, 2.80, NAVY_DARK, true, monument)
	addOctagonTier("SocketTier", 5.4, 0.90, 3.80, INDIGO_MID, false, monument)
	addPart("EmitterPad", Vector3.new(0.25, 3.1, 3.1), CFrame.new(0, 4.35, 0) * CFrame.Angles(0, 0, math.rad(90)), MAGENTA_NEON, Enum.Material.Neon, Enum.PartType.Cylinder, false, monument)

	-- 4. Four Corner Crystal Mini-Pillars
	local cornerPositions = {
		{ name = "FL", x = -5.65, z = 4.85 },
		{ name = "FR", x = 5.65, z = 4.85 },
		{ name = "BL", x = -5.65, z = -4.85 },
		{ name = "BR", x = 5.65, z = -4.85 },
	}
	for _, corner in ipairs(cornerPositions) do
		local tag = corner.name
		addStudPart("CornerPlinth_" .. tag, Vector3.new(2.1, 0.65, 2.1), CFrame.new(corner.x, 1.08, corner.z), NAVY_DARK, false, monument)
		addPart("CornerCol_" .. tag, Vector3.new(1.45, 3.15, 1.45), CFrame.new(corner.x, 2.98, corner.z), INDIGO_MID, Enum.Material.SmoothPlastic, nil, true, monument)
		addPart("CornerCap_" .. tag, Vector3.new(1.62, 0.24, 1.62), CFrame.new(corner.x, 4.65, corner.z), GOLD, Enum.Material.SmoothPlastic, nil, true, monument)
		addPart("CornerCrystalBase_" .. tag, Vector3.new(0.90, 1.25, 0.90), CFrame.new(corner.x, 5.40, corner.z) * CFrame.Angles(0, math.rad(45), 0), MAGENTA_NEON, Enum.Material.Neon, nil, false, monument)
		addPart("CornerCrystalMid_" .. tag, Vector3.new(0.64, 0.36, 0.64), CFrame.new(corner.x, 6.18, corner.z) * CFrame.Angles(0, math.rad(45), 0), MAGENTA_NEON, Enum.Material.Neon, nil, false, monument)
		addPart("CornerCrystalTip_" .. tag, Vector3.new(0.36, 0.28, 0.36), CFrame.new(corner.x, 6.46, corner.z) * CFrame.Angles(0, math.rad(45), 0), MAGENTA_NEON, Enum.Material.Neon, nil, false, monument)
	end

	-- 5. Sculpted Beveled Reactor Frame
	addPart("FrameCradle", Vector3.new(4.2, 0.95, 2.45), CFrame.new(0, 4.72, 0), NAVY_DARK, Enum.Material.SmoothPlastic, nil, true, monument)
	for _, side in ipairs({ -1, 1 }) do
		local sName = if side < 0 then "L" else "R"
		addPart("FrameLowerArm_" .. sName, Vector3.new(1.95, 3.35, 2.30), CFrame.new(side * 2.75, 5.70, 0) * CFrame.Angles(0, 0, -side * math.rad(38)), NAVY_DARK, Enum.Material.SmoothPlastic, nil, true, monument)
		addPart("FrameShaft_" .. sName, Vector3.new(1.95, 8.10, 2.25), CFrame.new(side * 3.75, 10.70, 0), NAVY_DARK, Enum.Material.SmoothPlastic, nil, true, monument)
		addPart("FrameConduitF_" .. sName, Vector3.new(0.62, 7.50, 0.22), CFrame.new(side * 3.75, 10.70, 1.12), MAGENTA_NEON, Enum.Material.Neon, nil, false, monument)
		addPart("FrameConduitB_" .. sName, Vector3.new(0.62, 7.50, 0.22), CFrame.new(side * 3.75, 10.70, -1.12), MAGENTA_NEON, Enum.Material.Neon, nil, false, monument)
		addPart("FrameConduitSide_" .. sName, Vector3.new(0.22, 7.50, 0.62), CFrame.new(side * 4.72, 10.70, 0), MAGENTA_NEON, Enum.Material.Neon, nil, false, monument)
		for idx, bandY in ipairs({ 7.15, 10.70, 14.25 }) do
			addStudPart("FrameBand_" .. sName .. "_" .. idx, Vector3.new(2.38, 0.72, 2.66), CFrame.new(side * 3.75, bandY, 0), GOLD, true, monument)
		end
		addPart("FrameUpperArm_" .. sName, Vector3.new(1.95, 3.35, 2.30), CFrame.new(side * 2.75, 15.70, 0) * CFrame.Angles(0, 0, side * math.rad(38)), NAVY_DARK, Enum.Material.SmoothPlastic, nil, true, monument)
	end

	local keystone = addStudPart("CoreObelisk", Vector3.new(4.6, 1.45, 2.55), CFrame.new(0, 16.85, 0), NAVY_DARK, false, monument)
	addPart("CrownNeckRing", Vector3.new(0.48, 3.15, 3.15), CFrame.new(0, 17.78, 0) * CFrame.Angles(0, 0, math.rad(90)), MAGENTA_NEON, Enum.Material.Neon, Enum.PartType.Cylinder, false, monument)

	-- 6. FloatingCoreCrystal (animated child Model)
	local crystalModel = Instance.new("Model")
	crystalModel.Name = "FloatingCoreCrystal"
	crystalModel.Parent = monument

	local corePivot = addPart("CorePivot", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 10.70, 0), MAGENTA_NEON, Enum.Material.Neon, nil, false, crystalModel)
	corePivot.Transparency = 1
	corePivot.CastShadow = false

	addPart("CrystalBodyA", Vector3.new(1.65, 2.15, 1.65), CFrame.new(0, 10.70, 0), VIOLET_NEON, Enum.Material.Neon, nil, false, crystalModel)
	addPart("CrystalBodyB", Vector3.new(1.65, 2.15, 1.65), CFrame.new(0, 10.70, 0) * CFrame.Angles(0, math.rad(45), 0), MAGENTA_NEON, Enum.Material.Neon, nil, false, crystalModel)

	local tipTiers = {
		{ dy = 1.30, w = 1.30, h = 0.50, col = MAGENTA_NEON, rot = 0 },
		{ dy = 1.78, w = 0.85, h = 0.50, col = VIOLET_NEON, rot = 45 },
		{ dy = 2.20, w = 0.42, h = 0.45, col = MAGENTA_NEON, rot = 0 },
	}
	for i, t in ipairs(tipTiers) do
		addPart("CrystalTop_" .. i, Vector3.new(t.w, t.h, t.w), CFrame.new(0, 10.70 + t.dy, 0) * CFrame.Angles(0, math.rad(t.rot), 0), t.col, Enum.Material.Neon, nil, false, crystalModel)
		addPart("CrystalBot_" .. i, Vector3.new(t.w, t.h, t.w), CFrame.new(0, 10.70 - t.dy, 0) * CFrame.Angles(0, math.rad(t.rot), 0), t.col, Enum.Material.Neon, nil, false, crystalModel)
	end

	local coreLight = Instance.new("PointLight")
	coreLight.Color = Color3.fromRGB(235, 70, 255)
	coreLight.Brightness = 2.2
	coreLight.Range = 18
	coreLight.Shadows = false
	coreLight.Parent = corePivot

	local coreSparkles = Instance.new("ParticleEmitter")
	coreSparkles.Name = "CoreSparkles"
	coreSparkles.Color = ColorSequence.new(MAGENTA_NEON, Color3.fromRGB(255, 195, 255))
	coreSparkles.LightEmission = 1
	coreSparkles.Rate = 10
	coreSparkles.Speed = NumberRange.new(1.5, 3.2)
	coreSparkles.Lifetime = NumberRange.new(1.0, 1.8)
	coreSparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.34),
		NumberSequenceKeypoint.new(1, 0),
	})
	coreSparkles.EmissionDirection = Enum.NormalId.Top
	coreSparkles.SpreadAngle = Vector2.new(28, 28)
	coreSparkles.Parent = corePivot

	setAnimAttrs(crystalModel, corePivot, baseYaw, 0, 0, 0.85, 0.42, 2.2, 0)

	-- 7. OrbitRingA & OrbitRingB (counter-rotating tilted rings)
	local function buildOrbitRing(ringName: string, tiltX: number, tiltZ: number, spinSpeed: number)
		local ringModel = Instance.new("Model")
		ringModel.Name = ringName
		ringModel.Parent = monument

		local pivotLocalCF = CFrame.new(0, 10.70, 0) * CFrame.Angles(tiltX, 0, tiltZ)
		local pivot = addPart("RingPivot", Vector3.new(0.4, 0.4, 0.4), pivotLocalCF, RING_GOLD, Enum.Material.SmoothPlastic, nil, false, ringModel)
		pivot.Transparency = 1
		pivot.CastShadow = false

		local segCount = 16
		local radius = 2.55
		local segLen = (2 * math.pi * radius) / segCount
		for i = 1, segCount do
			local theta = (i - 1) * (2 * math.pi / segCount)
			local radialCF = pivotLocalCF * CFrame.Angles(0, theta, 0)
			local outerSeg = addPart("RingGold_" .. i, Vector3.new(0.30, 0.28, segLen + 0.06), radialCF * CFrame.new(radius + 0.08, 0, 0), RING_GOLD, Enum.Material.SmoothPlastic, nil, false, ringModel)
			outerSeg.CastShadow = false
			local innerSeg = addPart("RingGlow_" .. i, Vector3.new(0.18, 0.16, segLen + 0.04), radialCF * CFrame.new(radius - 0.05, 0, 0), RING_PINK, Enum.Material.Neon, nil, false, ringModel)
			innerSeg.CastShadow = false
		end

		setAnimAttrs(ringModel, pivot, baseYaw, tiltX, tiltZ, spinSpeed, 0, 0, 0)
	end

	buildOrbitRing("OrbitRingA", math.rad(28), math.rad(36), 1.35)
	buildOrbitRing("OrbitRingB", math.rad(28), math.rad(-36), -1.15)

	-- 8. DrillCrown (animated child Model)
	local crownModel = Instance.new("Model")
	crownModel.Name = "DrillCrown"
	crownModel.Parent = monument

	local crownPivot = addPart("CrownPivot", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 18.02, 0), GOLD, Enum.Material.SmoothPlastic, nil, false, crownModel)
	crownPivot.Transparency = 1
	crownPivot.CastShadow = false

	addOctagonTier("CrownBaseLower", 3.60, 0.85, 18.45, GOLD, true, crownModel)
	addOctagonTier("CrownBaseUpper", 3.25, 0.75, 19.20, GOLD, true, crownModel)
	for _, p in ipairs(crownModel:GetChildren()) do
		if p:IsA("BasePart") then
			p.CanCollide = false
		end
	end

	-- Tapering spiral fluted drill cone (ly = 19.55 .. 23.07)
	local coneSteps = 8
	local coneBottomY = 19.55
	local stepH = 0.44
	for i = 1, coneSteps do
		local t = (i - 1) / (coneSteps - 1)
		local r = 1.52 + (0.22 - 1.52) * t
		local y = coneBottomY + (i - 0.5) * stepH
		local isGoldLayer = (i % 2 == 1)
		local layerRadius = if isGoldLayer then r else (r * 0.90)
		local diam = layerRadius * 2
		local col = if isGoldLayer then GOLD else MAGENTA_NEON
		local mat = if isGoldLayer then Enum.Material.SmoothPlastic else Enum.Material.Neon
		addPart("DrillCone_" .. i, Vector3.new(stepH + 0.02, diam, diam), CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)), col, mat, Enum.PartType.Cylinder, false, crownModel)
	end

	-- Twin helical spiral gold flute ridges wrapping around the drill cone
	local fluteSegs = 12
	for arm = 0, 1 do
		local armOffset = arm * math.pi
		for s = 1, fluteSegs do
			local t = (s - 0.5) / fluteSegs
			local y = coneBottomY + t * (coneSteps * stepH - 0.15)
			local r = 1.50 + (0.24 - 1.50) * t
			local theta = armOffset + t * (math.pi * 2.5)
			local posCF = CFrame.new(0, y, 0) * CFrame.Angles(0, theta, 0) * CFrame.new(r, 0, 0)
			local ridgeSize = Vector3.new(0.26, 0.30, 0.42 + (1 - t) * 0.35)
			addPart(
				"DrillFlute_" .. arm .. "_" .. s,
				ridgeSize,
				posCF * CFrame.Angles(math.rad(28), 0, math.rad(-18)),
				GOLD,
				Enum.Material.SmoothPlastic,
				nil,
				false,
				crownModel
			)
		end
	end

	addPart("DrillTip", Vector3.new(0.40, 0.45, 0.40), CFrame.new(0, 23.15, 0) * CFrame.Angles(0, math.rad(45), 0), MAGENTA_NEON, Enum.Material.Neon, nil, false, crownModel)
	setAnimAttrs(crownModel, crownPivot, baseYaw, 0, 0, 0.75, 0, 0, 0)

	-- 9. Physical "REBIRTH" Marquee & Front Tablet
	SignageBuilder.ensureRebirthSign(monument)

	return monument
end

function WorldBuilder.buildFusionChamber(parent: Instance, baseCF: CFrame): Model
	local chamber = Instance.new("Model")
	chamber.Name = "FusionChamber"
	chamber:SetAttribute("ChamberVersion", 2)
	chamber.Parent = parent

	local NAVY_DARK = Color3.fromRGB(34, 30, 74)
	local SLATE_MID = Color3.fromRGB(64, 72, 92)
	local INDIGO_MID = Color3.fromRGB(58, 46, 128)
	local MARQUEE_BG = Color3.fromRGB(32, 26, 58)
	local STEEL_DARK = Color3.fromRGB(36, 40, 50)
	local GOLD_STUD = Color3.fromRGB(245, 198, 28)
	local CYAN_NEON = Color3.fromRGB(80, 240, 255)
	local MAGENTA_NEON = Color3.fromRGB(245, 92, 255)
	local VIOLET_CORE = Color3.fromRGB(165, 72, 255)
	local GLASS_TINT = Color3.fromRGB(185, 240, 255)

	local _, baseYaw, _ = baseCF:ToEulerAnglesYXZ()

	local function addStudPart(
		name: string,
		size: Vector3,
		localCF: CFrame,
		color: Color3,
		allFacesStuds: boolean,
		partParent: Instance?,
		canCollide: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * localCF
		p.Color = color
		p.Material = Enum.Material.Plastic
		p.Anchored = true
		p.CanCollide = if canCollide ~= nil then canCollide else true
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Smooth
		if allFacesStuds then
			p.FrontSurface = Enum.SurfaceType.Studs
			p.BackSurface = Enum.SurfaceType.Studs
			p.LeftSurface = Enum.SurfaceType.Studs
			p.RightSurface = Enum.SurfaceType.Studs
		else
			p.FrontSurface = Enum.SurfaceType.Smooth
			p.BackSurface = Enum.SurfaceType.Smooth
			p.LeftSurface = Enum.SurfaceType.Smooth
			p.RightSurface = Enum.SurfaceType.Smooth
		end
		p.Parent = partParent or chamber
		return p
	end

	local function addPart(
		name: string,
		size: Vector3,
		localCF: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?,
		canCollide: boolean?,
		partParent: Instance?,
		transparency: number?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * localCF
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		p.Anchored = true
		p.CanCollide = if canCollide ~= nil then canCollide else true
		p.Transparency = transparency or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.FrontSurface = Enum.SurfaceType.Smooth
		p.BackSurface = Enum.SurfaceType.Smooth
		p.LeftSurface = Enum.SurfaceType.Smooth
		p.RightSurface = Enum.SurfaceType.Smooth
		p.Parent = partParent or chamber
		return p
	end

	local function addOctagonTier(
		prefix: string,
		width: number,
		height: number,
		centerY: number,
		color: Color3,
		studdedTop: boolean
	)
		local chord = width * 0.41421
		for idx = 0, 3 do
			local angleRad = math.rad(idx * 45)
			local h = height - idx * 0.012
			local y = centerY - idx * 0.006
			local slabCF = CFrame.new(0, y, 0) * CFrame.Angles(0, angleRad, 0)
			if studdedTop then
				addStudPart(prefix .. "_" .. idx, Vector3.new(width, h, chord), slabCF, color, false, chamber, true)
			else
				addPart(prefix .. "_" .. idx, Vector3.new(width, h, chord), slabCF, color, Enum.Material.SmoothPlastic, nil, true, chamber)
			end
		end
	end

	local function setSpinAttrs(
		model: Model,
		pivotPart: BasePart,
		tiltX: number,
		tiltZ: number,
		spinSpeed: number,
		bobAmp: number,
		bobSpeed: number,
		phase: number
	)
		model.PrimaryPart = pivotPart
		model:SetAttribute("FusionFloatSpin", true)
		model:SetAttribute("BaseX", pivotPart.Position.X)
		model:SetAttribute("BaseY", pivotPart.Position.Y)
		model:SetAttribute("BaseZ", pivotPart.Position.Z)
		model:SetAttribute("BaseYaw", baseYaw)
		model:SetAttribute("TiltX", tiltX)
		model:SetAttribute("TiltZ", tiltZ)
		model:SetAttribute("SpinSpeed", spinSpeed)
		model:SetAttribute("BobAmp", bobAmp)
		model:SetAttribute("BobSpeed", bobSpeed)
		model:SetAttribute("Phase", phase)
	end

	local function makeSignGui(facePart: BasePart, guiName: string, titleText: string, titleColor: Color3, strokeThickness: number)
		local sg = Instance.new("SurfaceGui")
		sg.Name = guiName
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(450, 110)
		sg.LightInfluence = 0
		sg.ZOffset = 1
		sg.ClipsDescendants = true
		sg.Parent = facePart

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Title"
		lbl.Size = UDim2.fromScale(0.94, 0.84)
		lbl.Position = UDim2.fromScale(0.03, 0.08)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.Text = titleText
		lbl.TextColor3 = titleColor
		lbl.TextScaled = true
		lbl.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = strokeThickness
		stroke.Color = Color3.fromRGB(16, 12, 28)
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Parent = lbl
	end

	-- 1. Grand Base Plinth & Gold Stud Border (matches RebirthMonument 14.8 x 13.4 footprint)
	local basePart = addStudPart("ChamberBase", Vector3.new(14.8, 0.75, 13.4), CFrame.new(0, 0.375, 0), NAVY_DARK, false, chamber, true)
	chamber.PrimaryPart = basePart
	makePrompt(basePart, "Open Fusion", "Fusion Chamber", 14)

	addStudPart("GoldBorderBack", Vector3.new(14.2, 0.70, 1.05), CFrame.new(0, 1.10, -5.90), GOLD_STUD, true, chamber, true)
	addStudPart("GoldBorderLeft", Vector3.new(1.05, 0.70, 12.85), CFrame.new(-6.575, 1.10, 0), GOLD_STUD, true, chamber, true)
	addStudPart("GoldBorderRight", Vector3.new(1.05, 0.70, 12.85), CFrame.new(6.575, 1.10, 0), GOLD_STUD, true, chamber, true)
	addStudPart("GoldBorderFrontL", Vector3.new(4.4, 0.70, 1.05), CFrame.new(-4.90, 1.10, 5.90), GOLD_STUD, true, chamber, true)
	addStudPart("GoldBorderFrontR", Vector3.new(4.4, 0.70, 1.05), CFrame.new(4.90, 1.10, 5.90), GOLD_STUD, true, chamber, true)

	-- 2. Three Front Studded Steps (+Z approach side)
	addStudPart("Step_1", Vector3.new(4.5, 0.55, 1.15), CFrame.new(0, 0.275, 7.05), SLATE_MID, false, chamber, true)
	addStudPart("Step_2", Vector3.new(4.5, 0.55, 1.15), CFrame.new(0, 0.825, 6.10), SLATE_MID, false, chamber, true)
	addStudPart("Step_3", Vector3.new(4.5, 0.55, 1.15), CFrame.new(0, 1.375, 5.15), SLATE_MID, false, chamber, true)

	-- 3. Octagonal Stepped Reactor Pedestal & Glowing Emitter Pad (hosts FusionBurst VFX)
	addOctagonTier("SlateTier", 10.6, 1.35, 1.42, SLATE_MID, true)
	addOctagonTier("NavyTier", 8.2, 1.05, 2.60, NAVY_DARK, true)
	local emitterPad = addPart("FusionEmitterPad", Vector3.new(0.32, 6.4, 6.4), CFrame.new(0, 3.22, 0) * CFrame.Angles(0, 0, math.rad(90)), CYAN_NEON, Enum.Material.Neon, Enum.PartType.Cylinder, false, chamber)

	local burstLight = Instance.new("PointLight")
	burstLight.Name = "FusionBurstLight"
	burstLight.Color = CYAN_NEON
	burstLight.Brightness = 2.0
	burstLight.Range = 24
	burstLight.Shadows = false
	burstLight.Parent = emitterPad

	local burstEmitter = Instance.new("ParticleEmitter")
	burstEmitter.Name = "FusionBurstEmitter"
	burstEmitter.Color = ColorSequence.new(CYAN_NEON, MAGENTA_NEON)
	burstEmitter.Rate = 0
	burstEmitter.Enabled = true
	burstEmitter.Speed = NumberRange.new(10, 22)
	burstEmitter.Lifetime = NumberRange.new(0.65, 1.3)
	burstEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.70),
		NumberSequenceKeypoint.new(1, 0),
	})
	burstEmitter.SpreadAngle = Vector2.new(85, 85)
	burstEmitter.EmissionDirection = Enum.NormalId.Top
	burstEmitter.LightEmission = 1
	burstEmitter.Parent = emitterPad

	local ambientSparkles = Instance.new("ParticleEmitter")
	ambientSparkles.Name = "AmbientFusionMotes"
	ambientSparkles.Color = ColorSequence.new(CYAN_NEON, MAGENTA_NEON)
	ambientSparkles.Rate = 10
	ambientSparkles.Speed = NumberRange.new(1.5, 3.4)
	ambientSparkles.Lifetime = NumberRange.new(1.3, 2.2)
	ambientSparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.30),
		NumberSequenceKeypoint.new(1, 0),
	})
	ambientSparkles.EmissionDirection = Enum.NormalId.Top
	ambientSparkles.SpreadAngle = Vector2.new(28, 28)
	ambientSparkles.LightEmission = 0.9
	ambientSparkles.Parent = emitterPad

	-- 4. Huge Translucent Cylindrical Containment Vat (Y = 3.4 .. 15.8)
	local vatGlass = addPart("FusionVatGlass", Vector3.new(12.4, 6.8, 6.8), CFrame.new(0, 9.6, 0) * CFrame.Angles(0, 0, math.rad(90)), GLASS_TINT, Enum.Material.Glass, Enum.PartType.Cylinder, false, chamber, 0.78)
	vatGlass.CanQuery = false
	vatGlass.CastShadow = false

	-- 5. Four Tall Corner Energy Pylons (rising to Y = 16.5)
	local pylonCoords = {
		{ name = "FL", x = -5.35, z = 4.65 },
		{ name = "FR", x = 5.35, z = 4.65 },
		{ name = "BL", x = -5.35, z = -4.65 },
		{ name = "BR", x = 5.35, z = -4.65 },
	}
	for idx, c in ipairs(pylonCoords) do
		local tag = c.name
		local neonCol = if idx % 2 == 0 then MAGENTA_NEON else CYAN_NEON
		local altNeon = if idx % 2 == 0 then CYAN_NEON else MAGENTA_NEON
		addStudPart("PylonPlinth_" .. tag, Vector3.new(2.1, 0.85, 2.1), CFrame.new(c.x, 1.15, c.z), NAVY_DARK, false, chamber, true)
		addPart("PylonShaft_" .. tag, Vector3.new(1.45, 13.6, 1.45), CFrame.new(c.x, 8.35, c.z), INDIGO_MID, Enum.Material.SmoothPlastic, nil, true, chamber)
		addPart("PylonConduitIn_" .. tag, Vector3.new(0.42, 12.8, 0.42), CFrame.new(c.x * 0.86, 8.35, c.z * 0.86), neonCol, Enum.Material.Neon, nil, false, chamber)
		addPart("PylonConduitOut_" .. tag, Vector3.new(0.38, 12.8, 0.22), CFrame.new(c.x, 8.35, c.z + (if c.z > 0 then 0.74 else -0.74)), neonCol, Enum.Material.Neon, nil, false, chamber)
		for bIdx, bandY in ipairs({ 4.6, 8.8, 13.0 }) do
			addStudPart("PylonBand_" .. tag .. "_" .. bIdx, Vector3.new(1.85, 0.65, 1.85), CFrame.new(c.x, bandY, c.z), GOLD_STUD, true, chamber, true)
		end
		addStudPart("PylonCap_" .. tag, Vector3.new(1.75, 0.45, 1.75), CFrame.new(c.x, 15.35, c.z), GOLD_STUD, true, chamber, true)
		addPart("PylonCrystal_" .. tag, Vector3.new(0.95, 1.55, 0.95), CFrame.new(c.x, 16.45, c.z) * CFrame.Angles(0, math.rad(45), 0), altNeon, Enum.Material.Neon, nil, false, chamber)
	end

	-- 6. Heavy Crown Canopy & Upper Keystone (Y = 15.8 .. 18.4)
	addPart("ChamberTopRing", Vector3.new(0.35, 7.6, 7.6), CFrame.new(0, 15.85, 0) * CFrame.Angles(0, 0, math.rad(90)), MAGENTA_NEON, Enum.Material.Neon, Enum.PartType.Cylinder, false, chamber)
	addPart("ChamberCrown", Vector3.new(1.4, 10.6, 10.6), CFrame.new(0, 16.7, 0) * CFrame.Angles(0, 0, math.rad(90)), NAVY_DARK, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, true, chamber)
	addPart("ChamberCrownTrim", Vector3.new(0.5, 11.2, 11.2), CFrame.new(0, 16.7, 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD_STUD, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false, chamber)
	addStudPart("FusionKeystone", Vector3.new(6.8, 1.8, 3.2), CFrame.new(0, 17.5, 0), NAVY_DARK, false, chamber, true)
	addPart("CrownNeckRing", Vector3.new(0.48, 3.3, 3.3), CFrame.new(0, 18.55, 0) * CFrame.Angles(0, 0, math.rad(90)), CYAN_NEON, Enum.Material.Neon, Enum.PartType.Cylinder, false, chamber)

	-- 7. Physical 3D "FUSION" Marquee + Angled Front Base Tablet (matches Shop & Rebirth)
	local marquee = Instance.new("Model")
	marquee.Name = "FusionMarquee"
	marquee.Parent = chamber

	local mw, mh = 8.8, 2.4
	local my, mz = 17.25, 4.95
	addPart("Backing", Vector3.new(mw, mh, 0.72), CFrame.new(0, my, mz), MARQUEE_BG, Enum.Material.SmoothPlastic, nil, false, marquee)
	addPart("TrimT", Vector3.new(mw + 0.46, 0.30, 0.80), CFrame.new(0, my + mh * 0.5 + 0.10, mz), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false, marquee)
	addPart("TrimB", Vector3.new(mw + 0.46, 0.30, 0.80), CFrame.new(0, my - mh * 0.5 - 0.10, mz), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false, marquee)
	addPart("TrimL", Vector3.new(0.32, mh + 0.50, 0.80), CFrame.new(-mw * 0.5 - 0.10, my, mz), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false, marquee)
	addPart("TrimR", Vector3.new(0.32, mh + 0.50, 0.80), CFrame.new(mw * 0.5 + 0.10, my, mz), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false, marquee)
	for _, cxOff in ipairs({ -mw * 0.5 - 0.10, mw * 0.5 + 0.10 }) do
		for _, cyOff in ipairs({ -mh * 0.5 - 0.10, mh * 0.5 + 0.10 }) do
			addPart("CornerBolt", Vector3.new(0.50, 0.50, 0.86), CFrame.new(cxOff, my + cyOff, mz), STEEL_DARK, Enum.Material.Metal, nil, false, marquee)
		end
	end
	local marqueeFace = addPart("SignFace", Vector3.new(mw - 0.55, mh - 0.48, 0.10), CFrame.new(0, my, mz + 0.37), MARQUEE_BG, Enum.Material.SmoothPlastic, nil, false, marquee)
	marqueeFace.CastShadow = false
	makeSignGui(marqueeFace, "FusionMarqueeGui", "FUSION", Color3.fromRGB(115, 245, 255), 4.5)

	local basePlaque = Instance.new("Model")
	basePlaque.Name = "FusionBasePlaque"
	basePlaque.Parent = chamber
	local bpx, bpy, bpz = 0, 2.55, 4.35
	local tiltCF = CFrame.new(bpx, bpy, bpz) * CFrame.Angles(math.rad(-28), 0, 0)
	addPart("Pedestal", Vector3.new(5.5, 0.44, 0.44), CFrame.new(bpx, bpy - 0.48, bpz - 0.20), MARQUEE_BG, Enum.Material.SmoothPlastic, nil, false, basePlaque)
	addPart("Frame", Vector3.new(6.1, 1.56, 0.22), tiltCF, GOLD_STUD, Enum.Material.Metal, nil, false, basePlaque)
	local bFace = addPart("SignFace", Vector3.new(5.76, 1.24, 0.16), tiltCF * CFrame.new(0, 0, 0.06), MARQUEE_BG, Enum.Material.SmoothPlastic, nil, false, basePlaque)
	bFace.CastShadow = false
	makeSignGui(bFace, "FusionBaseGui", "FUSION", GOLD_STUD, 3.5)

	-- 8. Floating Animated Core Prism & Counter-Rotating Rings inside Vat (Y = 9.8)
	local coreModel = Instance.new("Model")
	coreModel.Name = "FusionCoreCrystal"
	coreModel.Parent = chamber
	local corePivot = addPart("CorePivot", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 9.8, 0), VIOLET_CORE, Enum.Material.Neon, nil, false, coreModel, 1)
	corePivot.CastShadow = false
	addPart("CoreBodyA", Vector3.new(2.1, 2.9, 2.1), CFrame.new(0, 9.8, 0), CYAN_NEON, Enum.Material.Neon, nil, false, coreModel)
	addPart("CoreBodyB", Vector3.new(2.1, 2.9, 2.1), CFrame.new(0, 9.8, 0) * CFrame.Angles(0, math.rad(45), 0), MAGENTA_NEON, Enum.Material.Neon, nil, false, coreModel)
	addPart("CoreTipTop", Vector3.new(1.15, 1.15, 1.15), CFrame.new(0, 11.65, 0) * CFrame.Angles(0, math.rad(45), 0), Color3.new(1, 1, 1), Enum.Material.Neon, nil, false, coreModel)
	addPart("CoreTipBot", Vector3.new(1.15, 1.15, 1.15), CFrame.new(0, 7.95, 0) * CFrame.Angles(0, math.rad(45), 0), Color3.new(1, 1, 1), Enum.Material.Neon, nil, false, coreModel)
	local coreLight = Instance.new("PointLight")
	coreLight.Color = CYAN_NEON
	coreLight.Brightness = 2.2
	coreLight.Range = 22
	coreLight.Shadows = false
	coreLight.Parent = corePivot
	setSpinAttrs(coreModel, corePivot, 0, 0, 1.15, 0.45, 2.2, 0)

	local function buildVatRing(ringName: string, tiltX: number, tiltZ: number, spinSpeed: number, col: Color3)
		local rm = Instance.new("Model")
		rm.Name = ringName
		rm.Parent = chamber
		local pivotCF = CFrame.new(0, 9.8, 0) * CFrame.Angles(tiltX, 0, tiltZ)
		local pv = addPart("RingPivot", Vector3.new(0.4, 0.4, 0.4), pivotCF, col, Enum.Material.Neon, nil, false, rm, 1)
		pv.CastShadow = false
		local segs = 16
		local r = 3.05
		local segLen = (2 * math.pi * r) / segs * 1.08
		for i = 1, segs do
			local a = (i - 1) * (2 * math.pi / segs)
			addPart("Seg_" .. i, Vector3.new(0.26, 0.24, segLen), pivotCF * CFrame.Angles(0, a, 0) * CFrame.new(r, 0, 0), col, Enum.Material.Neon, nil, false, rm)
		end
		setSpinAttrs(rm, pv, tiltX, tiltZ, spinSpeed, 0, 0, 0)
	end
	buildVatRing("FusionRingA", math.rad(24), math.rad(30), 1.4, CYAN_NEON)
	buildVatRing("FusionRingB", math.rad(-24), math.rad(-30), -1.25, MAGENTA_NEON)

	-- 9. Spinning Top Finial reaching ~23.4 studs (matches RebirthMonument height)
	local finialModel = Instance.new("Model")
	finialModel.Name = "FusionCrownSpire"
	finialModel.Parent = chamber
	local finialPivot = addPart("FinialPivot", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 18.8, 0), GOLD_STUD, Enum.Material.SmoothPlastic, nil, false, finialModel, 1)
	finialPivot.CastShadow = false
	for idx = 0, 3 do
		addStudPart("FinialCollar_" .. idx, Vector3.new(3.5, 0.75, 1.45), CFrame.new(0, 19.15, 0) * CFrame.Angles(0, math.rad(idx * 45), 0), GOLD_STUD, true, finialModel, false)
	end
	local spireSteps = 7
	for s = 1, spireSteps do
		local t = (s - 1) / (spireSteps - 1)
		local w = 2.4 + (0.45 - 2.4) * t
		local y = 19.8 + (s - 1) * 0.50
		local isCyan = (s % 2 == 1)
		addPart("SpireTier_" .. s, Vector3.new(w, 0.48, w), CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(s * 22.5), 0), if isCyan then CYAN_NEON else MAGENTA_NEON, Enum.Material.Neon, nil, false, finialModel)
	end
	addPart("SpireTip", Vector3.new(0.45, 0.55, 0.45), CFrame.new(0, 23.15, 0) * CFrame.Angles(0, math.rad(45), 0), Color3.new(1, 1, 1), Enum.Material.Neon, nil, false, finialModel)
	setSpinAttrs(finialModel, finialPivot, 0, 0, 0.80, 0, 0, 0)

	return chamber
end

function WorldBuilder.ensureFusionChamber(worldFolder: Folder): Model
	local existing = worldFolder:FindFirstChild("FusionChamber", true)
	if existing and existing:IsA("Model") then
		if existing:GetAttribute("ChamberVersion") == 2 then
			return existing
		end
		existing:Destroy()
	end

	local deckY = (worldFolder:GetAttribute("DeckY") :: number?) or WorldBuilder.DECK_Y
	local bitShop = findBitShopStall(worldFolder)
	local targetCF: CFrame
	local parentInst: Instance = worldFolder

	if bitShop then
		local stallCF, deckW = getBitShopBasis(bitShop, deckY)
		local deckPart = bitShop:FindFirstChild("ShopDeck") :: BasePart?
		local groundY = if deckPart then (deckPart.Position.Y - deckPart.Size.Y * 0.5) else deckY

		local lateralDist = deckW * 0.5 + 18.7
		local localZ = 0
		local rebirth = worldFolder:FindFirstChild("RebirthMonument", true)
		local rebirthBase = if rebirth then (rebirth:FindFirstChild("MonumentBase") or (if rebirth:IsA("Model") then rebirth.PrimaryPart else nil)) :: BasePart? else nil
		if rebirthBase then
			local rel = stallCF:PointToObjectSpace(rebirthBase.Position)
			lateralDist = math.max(lateralDist, math.abs(rel.X))
			if math.abs(rel.Z) <= 4 then
				localZ = rel.Z
			end
		end

		local leftWorld = (stallCF * CFrame.new(-lateralDist, 0, localZ)).Position
		targetCF = CFrame.new(leftWorld.X, groundY, leftWorld.Z) * (stallCF - stallCF.Position)
		parentInst = bitShop.Parent or worldFolder
	else
		local plaza = worldFolder:FindFirstChild("CentralPlaza")
		parentInst = plaza or worldFolder
		targetCF = CFrame.new(-60.1, deckY, -30)
	end

	return WorldBuilder.buildFusionChamber(parentInst, targetCF)
end

function WorldBuilder.getFusionChamberFrontCFrame(worldFolder: Folder?): CFrame
	local chamber = (worldFolder and worldFolder:FindFirstChild("FusionChamber", true))
		or Workspace:FindFirstChild("FusionChamber", true)
	if chamber and chamber:IsA("Model") then
		local base = (chamber:FindFirstChild("ChamberBase") or chamber.PrimaryPart) :: BasePart?
		if base then
			local frontPos = (base.CFrame * CFrame.new(0, 3.2, 11.5)).Position
			local lookPos = (base.CFrame * CFrame.new(0, 3.2, 0)).Position
			return CFrame.lookAt(frontPos, lookPos)
		end
	end
	return WorldBuilder.getBitShopFrontCFrame(worldFolder)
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
	WorldBuilder.buildBitShopStall(plaza, CFrame.new(-32, deckY, -30))

	-- Index & Rebirth Monument (Middle-Right at X = +32, Z = -30)
	WorldBuilder.buildRebirthMonument(plaza, CFrame.new(32, deckY, -30))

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

local function makeTransitionBlock(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	sourcePart: BasePart,
	overrideColor: Color3?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = overrideColor or sourcePart.Color
	p.Material = sourcePart.Material
	p.MaterialVariant = sourcePart.MaterialVariant
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makeTransitionWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	sourcePart: BasePart
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = sourcePart.Color
	w.Material = sourcePart.Material
	w.MaterialVariant = sourcePart.MaterialVariant
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = parent
	return w
end

-- Replaces flat StratumSeam dividers with 3D interlocking stepped blocks, angled WedgePart rock slopes,
-- and darkened shadow undercuts. Reads live Color/Material/MaterialVariant/Position/Size from Workspace.
function WorldBuilder.upgradeEarthColumnTransitions(columnModel: Model)
	for _, child in ipairs(columnModel:GetChildren()) do
		if child:IsA("BasePart") and string.sub(child.Name, 1, 12) == "StratumSeam_" then
			child:Destroy()
		elseif child.Name == "StratumTransitions" then
			child:Destroy()
		end
	end

	local orderedLayers: { BasePart } = {}
	local grassCap = columnModel:FindFirstChild("GrassCap")
	if grassCap and grassCap:IsA("BasePart") then
		table.insert(orderedLayers, grassCap)
	end
	for _, stratum in ipairs(GameConfig.STRATA) do
		local layerPart = columnModel:FindFirstChild("Stratum_" .. stratum.id)
		if layerPart and layerPart:IsA("BasePart") then
			table.insert(orderedLayers, layerPart)
		end
	end
	if #orderedLayers < 2 then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "StratumTransitions"
	folder.Parent = columnModel

	for pairIdx = 1, #orderedLayers - 1 do
		local upperPart = orderedLayers[pairIdx]
		local lowerPart = orderedLayers[pairIdx + 1]
		local isGrassBoundary = upperPart.Name == "GrassCap"
		local shadowColor = lowerPart.Color:Lerp(Color3.new(0, 0, 0), 0.62)

		local upperBotY = upperPart.Position.Y - upperPart.Size.Y * 0.5
		local lowerTopY = lowerPart.Position.Y + lowerPart.Size.Y * 0.5
		local seamY = (upperBotY + lowerTopY) * 0.5

		local centerX = (upperPart.Position.X + lowerPart.Position.X) * 0.5
		local colW = math.min(upperPart.Size.X, lowerPart.Size.X)
		local frontZ = math.max(
			upperPart.Position.Z + upperPart.Size.Z * 0.5,
			lowerPart.Position.Z + lowerPart.Size.Z * 0.5
		)

		local rng = Random.new(1000 + pairIdx * 7919)
		local xCursor = -colW * 0.5
		local xEnd = colW * 0.5
		local segIdx = 0

		while xCursor < xEnd do
			segIdx += 1
			local rawStepW = if isGrassBoundary then rng:NextNumber(7.5, 15.0) else rng:NextNumber(11.0, 24.0)
			local stepW = math.min(rawStepW, xEnd - xCursor)
			if stepW < 1.0 then
				break
			end
			local segCenterX = centerX + xCursor + stepW * 0.5
			local zJitter = (segIdx % 4) * 0.045

			-- Alternate upper overhang dipping down (with shadow undercut) and lower rock slope stepping up
			local upperDipsDown = rng:NextNumber() < 0.52
			local useSlope = rng:NextNumber() < 0.48
			if upperDipsDown then
				local dipH = if isGrassBoundary
					then rng:NextNumber(2.4, 6.2)
					else rng:NextNumber(4.0, math.min(14.0, lowerPart.Size.Y * 0.16))
				local depthZ = rng:NextNumber(1.3, 2.1)
				if useSlope then
					local yaw = if rng:NextNumber() < 0.5 then math.rad(90) else math.rad(-90)
					makeTransitionWedge(
						folder,
						string.format("Slope_%d_%d_Down", pairIdx, segIdx),
						Vector3.new(depthZ, dipH, stepW + 0.25),
						CFrame.new(segCenterX, seamY - dipH * 0.5, frontZ + 0.16 + zJitter)
							* CFrame.Angles(0, yaw, 0)
							* CFrame.Angles(math.rad(180), 0, 0),
						upperPart
					)
				else
					makeTransitionBlock(
						folder,
						string.format("Step_%d_%d_Down", pairIdx, segIdx),
						Vector3.new(stepW + 0.25, dipH, depthZ),
						CFrame.new(segCenterX, seamY - dipH * 0.5, frontZ + 0.16 + zJitter),
						upperPart
					)
					-- Darkened shadow undercut immediately beneath overhanging upper slab
					local shadowH = if isGrassBoundary then 0.85 else rng:NextNumber(1.1, 1.8)
					makeTransitionBlock(
						folder,
						string.format("Shadow_%d_%d", pairIdx, segIdx),
						Vector3.new(stepW + 0.1, shadowH, 0.55),
						CFrame.new(segCenterX, seamY - dipH - shadowH * 0.45, frontZ + 0.08 + zJitter * 0.5),
						lowerPart,
						shadowColor
					)
				end
			else
				local maxUpH = math.max(1.8, upperPart.Size.Y * (if isGrassBoundary then 0.55 else 0.16))
				local riseH = if isGrassBoundary
					then rng:NextNumber(1.4, math.min(3.4, maxUpH))
					else rng:NextNumber(4.0, math.min(14.0, maxUpH))
				local depthZ = rng:NextNumber(1.3, 2.1)
				if useSlope then
					local yaw = if rng:NextNumber() < 0.5 then math.rad(90) else math.rad(-90)
					makeTransitionWedge(
						folder,
						string.format("Slope_%d_%d_Up", pairIdx, segIdx),
						Vector3.new(depthZ, riseH, stepW + 0.25),
						CFrame.new(segCenterX, seamY + riseH * 0.5, frontZ + 0.16 + zJitter)
							* CFrame.Angles(0, yaw, 0),
						lowerPart
					)
				else
					makeTransitionBlock(
						folder,
						string.format("Step_%d_%d_Up", pairIdx, segIdx),
						Vector3.new(stepW + 0.25, riseH, depthZ),
						CFrame.new(segCenterX, seamY + riseH * 0.5, frontZ + 0.16 + zJitter),
						lowerPart
					)
				end
			end

			-- Secondary protruding rocky boulder or angled wedge shelf along the frontier
			if rng:NextNumber() < (if isGrassBoundary then 0.58 else 0.68) then
				local ledgeW = stepW * rng:NextNumber(0.45, 0.82)
				local ledgeH = if isGrassBoundary then rng:NextNumber(1.6, 3.6) else rng:NextNumber(3.0, 7.8)
				local ledgeZ = rng:NextNumber(1.0, 1.7)
				local useUpper = rng:NextNumber() < 0.5
				local src = if useUpper then upperPart else lowerPart
				local yBias = if useUpper then -ledgeH * 0.25 else ledgeH * 0.25
				local ledgeX = segCenterX + rng:NextNumber(-stepW * 0.15, stepW * 0.15)
				if rng:NextNumber() < 0.45 then
					local yaw = if rng:NextNumber() < 0.5 then math.rad(90) else math.rad(-90)
					local flip = if useUpper then CFrame.Angles(math.rad(180), 0, 0) else CFrame.new()
					makeTransitionWedge(
						folder,
						string.format("LedgeSlope_%d_%d", pairIdx, segIdx),
						Vector3.new(ledgeZ, ledgeH, ledgeW),
						CFrame.new(ledgeX, seamY + yBias, frontZ + 0.44 + zJitter)
							* CFrame.Angles(0, yaw, 0)
							* flip,
						src
					)
				else
					makeTransitionBlock(
						folder,
						string.format("Ledge_%d_%d", pairIdx, segIdx),
						Vector3.new(ledgeW, ledgeH, ledgeZ),
						CFrame.new(ledgeX, seamY + yBias, frontZ + 0.44 + zJitter),
						src
					)
				end
			end

			xCursor += stepW
		end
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
			local bitShop = findBitShopStall(existing)
			if bitShop then
				local deckY = (existing:GetAttribute("DeckY") :: number?) or WorldBuilder.DECK_Y
				populateBitShopDisplay(bitShop, deckY)
			end
			local sharedSite = existing:FindFirstChild("SharedDrillSite")
			if sharedSite then
				CliffDrillRig.ensure(sharedSite)
			end
			local earthColumn = sharedSite and sharedSite:FindFirstChild("EarthColumn")
			if earthColumn and earthColumn:IsA("Model") then
				WorldBuilder.upgradeEarthColumnTransitions(earthColumn)
			end
			local plots = existing:FindFirstChild("Plots")
			if plots then
				for _, plotModel in ipairs(plots:GetChildren()) do
					local quarryPad = plotModel:FindFirstChild("QuarryPad")
					local holder = quarryPad and quarryPad:FindFirstChild("BoulderHolder")
					local legacyStuds = holder and holder:FindFirstChild("OreGemStuds")
					if legacyStuds then
						legacyStuds:Destroy()
					end
					local boulder = holder and holder:FindFirstChild("TestBoulder")
					local stalePrompt = boulder and boulder:FindFirstChildOfClass("ProximityPrompt")
					if stalePrompt then
						stalePrompt:Destroy()
					end
				end
			end
			WorldBuilder.ensureFusionChamber(existing)
			SignageBuilder.ensureAllWorldSigns(existing)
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
	WorldBuilder.ensureFusionChamber(worldFolder)
	buildSharedDrillSite(worldFolder)
	CliffDrillRig.ensure(worldFolder.SharedDrillSite)
	buildPerimeterWalls(worldFolder)
	for i, plotX in ipairs(WorldBuilder.PLOT_XS) do
		buildPlot(i, plotX, plotsFolder)
	end

	return worldFolder
end

return WorldBuilder
