--!strict
-- Client orchestrator for Drop a Drill HUD, world ProximityPrompts, Drill Launches, and Modals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local DrillMath = require(ReplicatedStorage.Shared:WaitForChild("DrillMath"))

local ClientModules = script.Parent:WaitForChild("ClientModules")
local UiKit = require(ClientModules:WaitForChild("UiKit"))
local CutawayDirector = require(ClientModules:WaitForChild("CutawayDirector"))
local Modals = require(ClientModules:WaitForChild("Modals"))
local TrainingAnimator = require(ClientModules:WaitForChild("TrainingAnimator"))
local StratumSignController = require(ClientModules:WaitForChild("StratumSignController"))
TrainingAnimator.start()
StratumSignController.start()

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StateSync = Remotes:WaitForChild("StateSync") :: RemoteEvent
local TrainAction = Remotes:WaitForChild("TrainAction") :: RemoteEvent
local LaunchDrill = Remotes:WaitForChild("LaunchDrill") :: RemoteFunction
local ShopAction = Remotes:WaitForChild("ShopAction") :: RemoteFunction
local MuseumAction = Remotes:WaitForChild("MuseumAction") :: RemoteFunction
local MetaAction = Remotes:WaitForChild("MetaAction") :: RemoteFunction

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DropADrillHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Toast stack below Top QuickNav
local toastHolder = Instance.new("Frame")
toastHolder.Name = "ToastHolder"
toastHolder.Size = UDim2.fromOffset(450, 160)
toastHolder.Position = UDim2.new(0.5, 0, 0, 76)
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.BackgroundTransparency = 1
toastHolder.ZIndex = 20
toastHolder.Parent = screenGui
local toastLayout = Instance.new("UIListLayout")
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.Padding = UDim.new(0, 6)
toastLayout.Parent = toastHolder

-- 1. Top-Center Stud QuickNav Bar: [ Buy ] [  Base  ] [ Upgrades ]
local quickNav = Instance.new("Frame")
quickNav.Name = "QuickNav"
quickNav.Size = UDim2.fromOffset(0, 56)
quickNav.AutomaticSize = Enum.AutomaticSize.X
quickNav.Position = UDim2.new(0.5, 0, 0, 12)
quickNav.AnchorPoint = Vector2.new(0.5, 0)
quickNav.BackgroundTransparency = 1
quickNav.ZIndex = 10
quickNav.Parent = screenGui
local quickLayout = Instance.new("UIListLayout")
quickLayout.FillDirection = Enum.FillDirection.Horizontal
quickLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
quickLayout.VerticalAlignment = Enum.VerticalAlignment.Center
quickLayout.SortOrder = Enum.SortOrder.LayoutOrder
quickLayout.Padding = UDim.new(0, 10)
quickLayout.Parent = quickNav

-- 2. Left-Edge 2x3 Square Stud Icon Grid (Rebirth/Museum, Index/Invite, Shop/VIP)
local sideRail = Instance.new("Frame")
sideRail.Name = "SideRail"
sideRail.Size = UDim2.fromOffset(158, 240)
sideRail.Position = UDim2.new(0, 14, 0.5, -18)
sideRail.AnchorPoint = Vector2.new(0, 0.5)
sideRail.BackgroundTransparency = 1
sideRail.ZIndex = 10
sideRail.Parent = screenGui
local sideGrid = Instance.new("UIGridLayout")
sideGrid.CellSize = UDim2.fromOffset(72, 72)
sideGrid.CellPadding = UDim2.fromOffset(10, 10)
sideGrid.FillDirection = Enum.FillDirection.Horizontal
sideGrid.FillDirectionMaxCells = 2
sideGrid.SortOrder = Enum.SortOrder.LayoutOrder
sideGrid.Parent = sideRail

-- 3. Bottom-Left Frameless Outlined Currency Stack (Power above, big green $Cash below)
local statStack = Instance.new("Frame")
statStack.Name = "StatStack"
statStack.Size = UDim2.fromOffset(0, 0)
statStack.AutomaticSize = Enum.AutomaticSize.XY
statStack.Position = UDim2.new(0, 14, 1, -12)
statStack.AnchorPoint = Vector2.new(0, 1)
statStack.BackgroundTransparency = 1
statStack.ZIndex = 10
statStack.Parent = screenGui
local statLayout = Instance.new("UIListLayout")
statLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
statLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
statLayout.SortOrder = Enum.SortOrder.LayoutOrder
statLayout.Padding = UDim.new(0, 2)
statLayout.Parent = statStack

local powerRow = Instance.new("Frame")
powerRow.Name = "PowerRow"
powerRow.Size = UDim2.fromOffset(0, 32)
powerRow.AutomaticSize = Enum.AutomaticSize.X
powerRow.BackgroundTransparency = 1
powerRow.LayoutOrder = 1
powerRow.Parent = statStack
local powerRowLayout = Instance.new("UIListLayout")
powerRowLayout.FillDirection = Enum.FillDirection.Horizontal
powerRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
powerRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
powerRowLayout.Padding = UDim.new(0, 6)
powerRowLayout.Parent = powerRow

local powerIconHolder = Instance.new("Frame")
powerIconHolder.Name = "PowerIcon"
powerIconHolder.Size = UDim2.fromOffset(28, 28)
powerIconHolder.BackgroundTransparency = 1
powerIconHolder.LayoutOrder = 1
powerIconHolder.Parent = powerRow
UiKit.Icons.buildPowerBolt(powerIconHolder)

local powerLbl = Instance.new("TextLabel")
powerLbl.Name = "PowerValue"
powerLbl.Size = UDim2.fromOffset(0, 30)
powerLbl.AutomaticSize = Enum.AutomaticSize.X
powerLbl.BackgroundTransparency = 1
powerLbl.Text = "0 PWR"
powerLbl.TextColor3 = Color3.fromRGB(255, 212, 36)
powerLbl.Font = Enum.Font.GothamBlack
powerLbl.TextSize = 22
powerLbl.LayoutOrder = 2
powerLbl.Parent = powerRow
UiKit.addStroke(powerLbl, 2.6, UiKit.Colors.Stroke, Enum.ApplyStrokeMode.Contextual)

local rebirthChip, rebirthChipLbl = UiKit.makePill({
	name = "RebirthChip",
	height = 24,
	text = "R1",
	color = UiKit.Colors.Purple,
	textColor = UiKit.Colors.TextOnColor,
	strokeColor = UiKit.Colors.Stroke,
	strokeThickness = 2.2,
	textSize = 13,
	textStroke = true,
	radius = 3,
	parent = powerRow,
})
rebirthChip.LayoutOrder = 3
rebirthChip.Visible = false

local cashRow = Instance.new("Frame")
cashRow.Name = "CashRow"
cashRow.Size = UDim2.fromOffset(0, 44)
cashRow.AutomaticSize = Enum.AutomaticSize.X
cashRow.BackgroundTransparency = 1
cashRow.LayoutOrder = 2
cashRow.Parent = statStack
local cashRowLayout = Instance.new("UIListLayout")
cashRowLayout.FillDirection = Enum.FillDirection.Horizontal
cashRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
cashRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
cashRowLayout.Padding = UDim.new(0, 8)
cashRowLayout.Parent = cashRow

local cashIconHolder = Instance.new("Frame")
cashIconHolder.Name = "CashIcon"
cashIconHolder.Size = UDim2.fromOffset(42, 36)
cashIconHolder.BackgroundTransparency = 1
cashIconHolder.LayoutOrder = 1
cashIconHolder.Parent = cashRow
UiKit.Icons.buildCashStack(cashIconHolder)

local cashLbl = Instance.new("TextLabel")
cashLbl.Name = "CashValue"
cashLbl.Size = UDim2.fromOffset(0, 42)
cashLbl.AutomaticSize = Enum.AutomaticSize.X
cashLbl.BackgroundTransparency = 1
cashLbl.Text = "$0"
cashLbl.TextColor3 = Color3.fromRGB(115, 238, 36)
cashLbl.Font = Enum.Font.GothamBlack
cashLbl.TextSize = 38
cashLbl.LayoutOrder = 2
cashLbl.Parent = cashRow
UiKit.addStroke(cashLbl, 3.2, Color3.fromRGB(12, 46, 8), Enum.ApplyStrokeMode.Contextual)

local cpsChip, cpsLbl = UiKit.makePill({
	name = "CpsChip",
	height = 26,
	text = "+$0/s",
	color = Color3.fromRGB(48, 52, 56),
	textColor = Color3.fromRGB(124, 246, 52),
	strokeColor = UiKit.Colors.Stroke,
	strokeThickness = 2.2,
	textSize = 13,
	textStroke = true,
	radius = 3,
	parent = cashRow,
})
cpsChip.LayoutOrder = 3
cpsChip.Visible = false

-- 4. Bottom-Center Compact Bit & Auto Tray (Stud-Simulator style)
local bottomTray = Instance.new("Frame")
bottomTray.Name = "BottomTray"
bottomTray.Size = UDim2.fromOffset(0, 44)
bottomTray.AutomaticSize = Enum.AutomaticSize.X
bottomTray.Position = UDim2.new(0.5, 0, 1, -14)
bottomTray.AnchorPoint = Vector2.new(0.5, 1)
bottomTray.BackgroundTransparency = 1
bottomTray.Parent = screenGui
local trayLayout = Instance.new("UIListLayout")
trayLayout.FillDirection = Enum.FillDirection.Horizontal
trayLayout.VerticalAlignment = Enum.VerticalAlignment.Center
trayLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
trayLayout.SortOrder = Enum.SortOrder.LayoutOrder
trayLayout.Padding = UDim.new(0, 8)
trayLayout.Parent = bottomTray

local bitBtn = Instance.new("TextButton")
bitBtn.Name = "EquippedBitBtn"
bitBtn.Size = UDim2.fromOffset(0, 42)
bitBtn.AutomaticSize = Enum.AutomaticSize.X
bitBtn.BackgroundColor3 = Color3.fromRGB(74, 74, 80)
bitBtn.Text = ""
bitBtn.AutoButtonColor = false
bitBtn.BorderSizePixel = 0
bitBtn.LayoutOrder = 1
bitBtn.Parent = bottomTray
UiKit.addCorner(bitBtn, 3)
UiKit.addStroke(bitBtn, 2.8, UiKit.Colors.Stroke)
UiKit.applyPreset(bitBtn, UiKit.Gradients.Dark)
UiKit.addPadding(bitBtn, 0, 10, 0, 10)
UiKit.attachSpring(bitBtn)

local bitLayout = Instance.new("UIListLayout")
bitLayout.FillDirection = Enum.FillDirection.Horizontal
bitLayout.VerticalAlignment = Enum.VerticalAlignment.Center
bitLayout.SortOrder = Enum.SortOrder.LayoutOrder
bitLayout.Padding = UDim.new(0, 8)
bitLayout.Parent = bitBtn

local bitDot = UiKit.makeFrame({
	name = "BitDot",
	size = UDim2.fromOffset(20, 20),
	color = GameConfig.DRILL_BITS[1].color,
	radius = 3,
	strokeThickness = 2,
	parent = bitBtn,
})
bitDot.LayoutOrder = 1
local bitInnerDot = UiKit.makeFrame({
	name = "BitCore",
	size = UDim2.fromOffset(8, 8),
	position = UDim2.fromScale(0.5, 0.5),
	anchorPoint = Vector2.new(0.5, 0.5),
	color = GameConfig.DRILL_BITS[1].accentColor,
	radius = 2,
	stroke = false,
	parent = bitDot,
})

local bitLbl = Instance.new("TextLabel")
bitLbl.Name = "BitName"
bitLbl.Size = UDim2.fromOffset(0, 36)
bitLbl.AutomaticSize = Enum.AutomaticSize.X
bitLbl.BackgroundTransparency = 1
bitLbl.Text = "Rust Auger"
bitLbl.TextColor3 = UiKit.Colors.TextOnColor
bitLbl.Font = Enum.Font.GothamBlack
bitLbl.TextSize = 15
bitLbl.LayoutOrder = 2
bitLbl.Parent = bitBtn
UiKit.addStroke(bitLbl, 2, UiKit.Colors.Stroke, Enum.ApplyStrokeMode.Contextual)

local bitQtyChip, bitQtyLbl = UiKit.makePill({
	name = "BitQty",
	height = 24,
	text = "Inf",
	color = Color3.fromRGB(42, 44, 48),
	textColor = UiKit.Colors.TextMuted,
	strokeColor = UiKit.Colors.Stroke,
	strokeThickness = 2,
	textSize = 12,
	paddingX = 8,
	radius = 3,
	parent = bitBtn,
})
bitQtyChip.LayoutOrder = 3

-- Training Indicator Pill above BottomTray
local trainPill = UiKit.makeFrame({
	name = "TrainPill",
	size = UDim2.fromOffset(300, 36),
	position = UDim2.new(0.5, 0, 1, -64),
	anchorPoint = Vector2.new(0.5, 1),
	gradient = UiKit.Gradients.Orange,
	radius = 3,
	strokeThickness = 2.8,
	parent = screenGui,
})
trainPill.Visible = false
local trainPillLbl = UiKit.makeLabel({
	size = UDim2.new(1, -16, 1, 0),
	position = UDim2.fromOffset(8, 0),
	text = "QUARRY TRAINING  +2 Power/s",
	color = UiKit.Colors.TextOnColor,
	textSize = 14,
	textStroke = true,
	textStrokeThickness = 2.2,
	parent = trainPill,
})

local clientState: { [string]: any } = {
	profile = nil,
	plotIndex = 1,
	cashPerSec = 0,
	isTraining = false,
	shop = { stock = {}, secondsLeft = 240 },
	uniqueIndexCount = 0,
	vaultCash = 0,
}

local isDrilling = false
local lastDrillFinishedAt = 0
local wasOnStrip = false
local modalCtrl: any = nil
local isModalOpen = false
local isOfflineModalOpen = false

local autoBtn: TextButton = nil :: any
local indexBadgeLbl: TextLabel? = nil
local rebirthBadgeLbl: TextLabel? = nil

local function syncHudVisibility()
	local showHud = not isModalOpen and not isOfflineModalOpen and not isDrilling
	quickNav.Visible = showHud
	sideRail.Visible = showHud
	statStack.Visible = showHud
	bottomTray.Visible = showHud
	trainPill.Visible = showHud and (clientState.isTraining == true)
end

local function isAnyWindowOpen(): boolean
	return isModalOpen or isOfflineModalOpen or isDrilling
end

local function updateHud()
	local profile = clientState.profile
	if not profile then
		return
	end
	cashLbl.Text = "$" .. DrillMath.formatNumber(profile.cash)
	powerLbl.Text = DrillMath.formatNumber(profile.power) .. " PWR"

	local cps = clientState.cashPerSec or 0
	cpsChip.Visible = cps > 0
	cpsLbl.Text = "+$" .. DrillMath.formatNumber(cps) .. "/s"

	rebirthChip.Visible = profile.rebirths > 0
	rebirthChipLbl.Text = "R" .. tostring(profile.rebirths)

	local bitDef = GameConfig.BitsById[profile.equippedBitId] or GameConfig.DRILL_BITS[1]
	bitLbl.Text = bitDef.name
	bitDot.BackgroundColor3 = bitDef.color
	bitInnerDot.BackgroundColor3 = bitDef.accentColor
	if bitDef.infinite then
		bitQtyLbl.Text = "Inf"
		bitQtyLbl.TextColor3 = UiKit.Colors.TextMuted
	else
		bitQtyLbl.Text = "x" .. tostring(profile.bits[bitDef.id] or 0)
		bitQtyLbl.TextColor3 = UiKit.Colors.Luck
	end

	if indexBadgeLbl then
		indexBadgeLbl.Text = string.format("%d/%d", clientState.uniqueIndexCount or 0, #GameConfig.FINDS)
	end

	if rebirthBadgeLbl and rebirthBadgeLbl.Parent then
		local cost = DrillMath.getRebirthCost(profile.rebirths)
		local ready = profile.cash >= cost and profile.bestDepth >= GameConfig.REBIRTH.minBestDepth
		local badgeFrame = rebirthBadgeLbl.Parent :: GuiObject
		badgeFrame.Visible = ready
	end

	if autoBtn then
		if profile.passes.AutoDrill then
			autoBtn.Text = if profile.autoDrill then "Auto ON" else "Auto OFF"
			autoBtn.BackgroundColor3 = if profile.autoDrill then UiKit.Colors.Cash else Color3.fromRGB(110, 110, 118)
		else
			autoBtn.Text = "Auto [Lock]"
			autoBtn.BackgroundColor3 = UiKit.Colors.Purple
		end
	end

	trainPill.Visible = (not isAnyWindowOpen()) and (clientState.isTraining == true)
	if clientState.isTraining then
		local rigDef = GameConfig.RigsByTier[profile.rigTier] or GameConfig.RIG_TIERS[1]
		local mult = DrillMath.getRebirthPowerMultiplier(profile.rebirths) * (if profile.passes.DoublePower then 2 else 1)
		trainPillLbl.Text = string.format("QUARRY TRAINING  +%s Power/s", DrillMath.formatNumber(rigDef.powerPerSec * mult))
	end
end

local function triggerDrillFlow(autoMode: boolean)
	if isDrilling or not clientState.profile then
		return
	end
	if isModalOpen or isOfflineModalOpen then
		if autoMode then
			return
		end
		if modalCtrl and modalCtrl.isOpen() then
			modalCtrl.close()
		end
	end
	isDrilling = true
	syncHudVisibility()

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local launchX: number? = if hrp then hrp.Position.X else nil

	local savedWalkSpeed: number? = nil
	local savedJumpPower: number? = nil
	local savedJumpHeight: number? = nil
	if not autoMode and hum then
		savedWalkSpeed = hum.WalkSpeed
		savedJumpPower = hum.JumpPower
		savedJumpHeight = hum.JumpHeight
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
	end

	local function restoreMovement()
		if hum and hum.Parent and savedWalkSpeed ~= nil then
			hum.WalkSpeed = savedWalkSpeed
			hum.JumpPower = savedJumpPower :: number
			hum.JumpHeight = savedJumpHeight :: number
		end
		CutawayDirector.restoreCamera()
		lastDrillFinishedAt = os.clock()
		isDrilling = false
		syncHudVisibility()
	end

	local bitId = clientState.profile.equippedBitId or "rust_auger"
	local timingScore: number?
	if autoMode then
		timingScore = 0.85
	else
		timingScore = CutawayDirector.runPowerGauge(screenGui, bitId)
	end

	if not timingScore then
		restoreMovement()
		return
	end

	local res = LaunchDrill:InvokeServer({
		bitId = bitId,
		timingScore = timingScore,
	})

	if type(res) ~= "table" or not res.ok then
		UiKit.popToast(toastHolder, if res and res.message then res.message else "Drill launch failed.", UiKit.Colors.Danger)
		restoreMovement()
		return
	end

	if autoMode then
		task.spawn(function()
			CutawayDirector.playPlunge(screenGui, clientState.plotIndex, res, function(choice, uid)
				if choice == "PlaceBest" then
					MuseumAction:InvokeServer({ action = "PlaceBest" })
				elseif choice == "SellFind" then
					MuseumAction:InvokeServer({ action = "SellFind", findUid = uid })
				end
				restoreMovement()
			end, true, launchX)
		end)
	else
		CutawayDirector.playPlunge(screenGui, clientState.plotIndex, res, function(choice, uid)
			if choice == "PlaceBest" then
				MuseumAction:InvokeServer({ action = "PlaceBest" })
			elseif choice == "SellFind" then
				MuseumAction:InvokeServer({ action = "SellFind", findUid = uid })
			end
			restoreMovement()
		end, false, launchX)
	end
end

modalCtrl = Modals.createController(screenGui, {
	buyBit = function(bitId, qty)
		local res = ShopAction:InvokeServer({ action = "BuyBit", bitId = bitId, qty = qty })
		if res and not res.ok and res.message then
			UiKit.popToast(toastHolder, res.message, UiKit.Colors.Danger)
		end
	end,
	selectBit = function(bitId)
		TrainAction:FireServer({ action = "SelectBit", bitId = bitId })
	end,
	buyRig = function()
		TrainAction:FireServer({ action = "BuyRig" })
	end,
	museum = function(payload)
		local res = MuseumAction:InvokeServer(payload)
		if res and not res.ok and res.message then
			UiKit.popToast(toastHolder, res.message, UiKit.Colors.Danger)
		end
	end,
	meta = function(payload)
		local res = MetaAction:InvokeServer(payload)
		if res and not res.ok and res.message then
			UiKit.popToast(toastHolder, res.message, UiKit.Colors.Danger)
		end
	end,
	teleportPlot = function()
		TrainAction:FireServer({ action = "TeleportPlot" })
	end,
	onModalVisibilityChanged = function(openState: boolean)
		isModalOpen = openState
		syncHudVisibility()
	end,
})

bitBtn.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("BitShop", clientState)
	end
end)

-- Populate Top-Center Stud QuickNav: [ Buy ] [ Base ] [ Upgrades ]
local buyNavBtn = UiKit.makeButton({
	name = "BuyNavBtn",
	size = UDim2.fromOffset(146, 40),
	text = "Buy",
	gradient = UiKit.Gradients.Green,
	textSize = 20,
	radius = 3,
	strokeThickness = 3,
	studs = { cols = 7, rows = 2 },
	parent = quickNav,
})
buyNavBtn.LayoutOrder = 1
buyNavBtn.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("BitShop", clientState)
	end
end)

local baseNavBtn = UiKit.makeButton({
	name = "BaseNavBtn",
	size = UDim2.fromOffset(178, 54),
	text = "Base",
	gradient = UiKit.Gradients.Orange,
	textSize = 28,
	radius = 3,
	strokeThickness = 3.2,
	studs = { cols = 8, rows = 3 },
	parent = quickNav,
})
baseNavBtn.LayoutOrder = 2
baseNavBtn.Activated:Connect(function()
	TrainAction:FireServer({ action = "TeleportPlot" })
end)

local upgradesNavBtn = UiKit.makeButton({
	name = "UpgradesNavBtn",
	size = UDim2.fromOffset(146, 40),
	text = "Upgrades",
	gradient = UiKit.Gradients.Cyan,
	textSize = 20,
	radius = 3,
	strokeThickness = 3,
	studs = { cols = 7, rows = 2 },
	parent = quickNav,
})
upgradesNavBtn.LayoutOrder = 3
upgradesNavBtn.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Quarry", clientState)
	end
end)

-- Populate Left 2x3 Square Stud Icon Grid (matching reference layout & color scheme)
-- Row 1, Col 1: Rebirth (Cyan)
local rebirthTile, rebBadge = UiKit.makeIconTile({
	name = "RebirthTile",
	label = "Rebirth",
	gradient = UiKit.Gradients.Cyan,
	badgeText = "!",
	iconBuilder = UiKit.Icons.buildRebirth,
	parent = sideRail,
})
rebirthBadgeLbl = rebBadge
rebirthTile.LayoutOrder = 1
if rebirthBadgeLbl and rebirthBadgeLbl.Parent then
	local badgeFrame = rebirthBadgeLbl.Parent :: GuiObject
	badgeFrame.BackgroundColor3 = UiKit.Colors.Cash
	badgeFrame.Size = UDim2.fromOffset(22, 22)
	badgeFrame.Visible = false
	rebirthBadgeLbl.TextColor3 = UiKit.Colors.TextOnColor
end
rebirthTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Rebirth", clientState)
	end
end)

-- Row 1, Col 2: Museum (Red-Orange)
local museumTile = UiKit.makeIconTile({
	name = "MuseumTile",
	label = "Museum",
	gradient = UiKit.Gradients.Red,
	iconBuilder = UiKit.Icons.buildMuseum,
	parent = sideRail,
})
museumTile.LayoutOrder = 2
museumTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Museum", clientState)
	end
end)

-- Row 2, Col 1: Index (Lime Green)
local indexTile, idxBadge = UiKit.makeIconTile({
	name = "IndexTile",
	label = "Index",
	gradient = UiKit.Gradients.Green,
	badgeText = "0/" .. #GameConfig.FINDS,
	iconBuilder = UiKit.Icons.buildIndex,
	parent = sideRail,
})
indexBadgeLbl = idxBadge
indexTile.LayoutOrder = 3
if indexBadgeLbl and indexBadgeLbl.Parent then
	local badgeFrame = indexBadgeLbl.Parent :: GuiObject
	badgeFrame.BackgroundColor3 = Color3.fromRGB(48, 52, 58)
end
indexTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Index", clientState)
	end
end)

-- Row 2, Col 2: Invite (Purple)
local inviteTile = UiKit.makeIconTile({
	name = "InviteTile",
	label = "Invite",
	gradient = UiKit.Gradients.Purple,
	iconBuilder = UiKit.Icons.buildInvite,
	parent = sideRail,
})
inviteTile.LayoutOrder = 4
inviteTile.Activated:Connect(function()
	local ok, canInvite = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if ok and canInvite then
		pcall(function()
			SocialService:PromptGameInvite(player)
		end)
	else
		UiKit.popToast(toastHolder, "Invite friends to drill deeper together!", UiKit.Colors.Purple)
	end
end)

-- Row 3, Col 1: Shop (Magenta)
local shopTile = UiKit.makeIconTile({
	name = "ShopTile",
	label = "Shop",
	gradient = UiKit.Gradients.Magenta,
	iconBuilder = UiKit.Icons.buildShop,
	parent = sideRail,
})
shopTile.LayoutOrder = 5
shopTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Store", clientState)
	end
end)

-- Row 3, Col 2: VIP (Gold)
local vipTile = UiKit.makeIconTile({
	name = "VipTile",
	label = "VIP",
	gradient = UiKit.Gradients.Gold,
	iconBuilder = UiKit.Icons.buildVip,
	parent = sideRail,
})
vipTile.LayoutOrder = 6
vipTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Store", clientState)
	end
end)

-- Auto-Drill toggle in BottomTray
autoBtn = UiKit.makeButton({
	name = "AutoDrillBtn",
	size = UDim2.fromOffset(112, 42),
	text = "Auto [Lock]",
	color = UiKit.Colors.Purple,
	textSize = 14,
	radius = 3,
	strokeThickness = 2.8,
	parent = bottomTray,
})
autoBtn.LayoutOrder = 2
autoBtn.Activated:Connect(function()
	if not clientState.profile then
		return
	end
	if not clientState.profile.passes.AutoDrill then
		modalCtrl.open("Store", clientState)
		return
	end
	MetaAction:InvokeServer({ action = "ToggleAutoDrill" })
end)

-- World ProximityPrompt routing
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, triggeredBy: Player)
	if triggeredBy ~= player or not clientState.profile or isAnyWindowOpen() then
		return
	end
	local parent = prompt.Parent
	if not parent then
		return
	end

	local cur: Instance? = parent
	local plotIdx: number? = nil
	while cur and cur ~= workspace do
		local attr = cur:GetAttribute("PlotIndex")
		if type(attr) == "number" then
			plotIdx = attr
			break
		end
		cur = cur.Parent
	end

	if plotIdx ~= nil and plotIdx ~= clientState.plotIndex then
		UiKit.popToast(toastHolder, "That belongs to Plot #" .. plotIdx .. "! Visit your own Plot #" .. clientState.plotIndex .. ".", UiKit.Colors.Danger)
		return
	end

	if prompt.ActionText == "Launch Drill" then
		triggerDrillFlow(false)
	elseif prompt.ActionText == "Upgrade Boulder" then
		modalCtrl.open("Quarry", clientState)
	elseif prompt.ActionText == "Open Bit Shop" then
		modalCtrl.open("BitShop", clientState)
	elseif prompt.ActionText == "Index & Rebirth" then
		modalCtrl.open("Rebirth", clientState)
	elseif parent.Name == "Plinth" and parent.Parent then
		local slotIdx = parent.Parent:GetAttribute("SlotIndex")
		if type(slotIdx) == "number" then
			if slotIdx > clientState.profile.unlockedSlots then
				MuseumAction:InvokeServer({ action = "UnlockSlot" })
			else
				modalCtrl.open("Museum", clientState, slotIdx)
			end
		end
	end
end)

-- StateSync receiver
local offlineShown = false
StateSync.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then
		return
	end

	local hasStructuralChange = (payload.profile ~= nil)
		or (payload.shop ~= nil)
		or (payload.cashPerSec ~= nil)
		or (payload.uniqueIndexCount ~= nil)

	if payload.profile then
		clientState.profile = payload.profile
	end
	if payload.plotIndex then
		clientState.plotIndex = payload.plotIndex
	end
	if payload.cashPerSec ~= nil then
		clientState.cashPerSec = payload.cashPerSec
	end
	if payload.isTraining ~= nil then
		clientState.isTraining = payload.isTraining
	end
	if payload.shop then
		clientState.shop = payload.shop
	end
	if payload.shopSecondsLeft ~= nil and clientState.shop then
		clientState.shop.secondsLeft = payload.shopSecondsLeft
	end
	if payload.uniqueIndexCount ~= nil then
		clientState.uniqueIndexCount = payload.uniqueIndexCount
	end
	if payload.power ~= nil and clientState.profile then
		clientState.profile.power = payload.power
	end
	if payload.vaultCash ~= nil and clientState.profile then
		clientState.profile.vaultCash = payload.vaultCash
	end
	if payload.toast then
		UiKit.popToast(toastHolder, payload.toast)
	end

	if not offlineShown and payload.offlineEarned and payload.offlineEarned > 0 then
		offlineShown = true
		isOfflineModalOpen = true
		syncHudVisibility()
		Modals.showOfflineWelcome(screenGui, payload.offlineEarned, payload.offlineSeconds or 0, function()
			isOfflineModalOpen = false
			syncHudVisibility()
			TrainAction:FireServer({ action = "TeleportPlot" })
		end)
	end

	updateHud()
	if modalCtrl then
		if hasStructuralChange then
			modalCtrl.refresh(clientState)
		else
			modalCtrl.updateTimer(clientState)
		end
	end
end)

-- Auto-Drill background loop (only runs when AutoDrill pass + toggle active)
task.spawn(function()
	while true do
		task.wait(1.0)
		local p = clientState.profile
		if p and p.passes.AutoDrill and p.autoDrill and not isDrilling then
			triggerDrillFlow(true)
		end
	end
end)

-- Cross past 2nd white line onto Grass surface to auto-trigger drill (edge-triggered so player must step back across to re-launch)
RunService.Heartbeat:Connect(function()
	local world = Workspace:FindFirstChild("DropADrillWorld")
	local site = world and world:FindFirstChild("SharedDrillSite")
	local whiteFront = site and site:FindFirstChild("WhiteBorderFront") :: BasePart?
	local column = site and site:FindFirstChild("EarthColumn")
	local surfacePart = (column and (column:FindFirstChild("GrassCap") or column:FindFirstChild("Stratum_Topsoil"))) :: BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	local onLaunchZone = false
	if whiteFront and surfacePart and hrp then
		local pos = hrp.Position
		local minZ = whiteFront.Position.Z + whiteFront.Size.Z * 0.5
		local maxZ = surfacePart.Position.Z + surfacePart.Size.Z * 0.5
		local topY = surfacePart.Position.Y + surfacePart.Size.Y * 0.5
		if pos.Z > minZ and pos.Z <= maxZ and math.abs(pos.X - surfacePart.Position.X) <= surfacePart.Size.X * 0.5 and math.abs(pos.Y - topY) <= 10 then
			onLaunchZone = true
		end
	end

	if onLaunchZone and not wasOnStrip and not isAnyWindowOpen() and clientState.profile ~= nil and (os.clock() - lastDrillFinishedAt) > 0.45 then
		wasOnStrip = true
		task.spawn(triggerDrillFlow, false)
	elseif not isDrilling then
		wasOnStrip = onLaunchZone
	end
end)
