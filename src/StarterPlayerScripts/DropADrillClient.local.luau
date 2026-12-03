--!strict
-- Client orchestrator for Drop a Drill HUD, world ProximityPrompts, Drill Launches, and Modals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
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
screenGui.Parent = playerGui

-- Toast stack below Top QuickNav
local toastHolder = Instance.new("Frame")
toastHolder.Name = "ToastHolder"
toastHolder.Size = UDim2.fromOffset(440, 160)
toastHolder.Position = UDim2.new(0.5, 0, 0, 68)
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.BackgroundTransparency = 1
toastHolder.Parent = screenGui
local toastLayout = Instance.new("UIListLayout")
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.Padding = UDim.new(0, 6)
toastLayout.Parent = toastHolder

-- 1. Top-Center Quick-Warp Bar (Grow a Garden signature)
local quickNav = Instance.new("Frame")
quickNav.Name = "QuickNav"
quickNav.Size = UDim2.fromOffset(0, 46)
quickNav.AutomaticSize = Enum.AutomaticSize.X
quickNav.Position = UDim2.new(0.5, 0, 0, 12)
quickNav.AnchorPoint = Vector2.new(0.5, 0)
quickNav.BackgroundTransparency = 1
quickNav.Parent = screenGui
local quickLayout = Instance.new("UIListLayout")
quickLayout.FillDirection = Enum.FillDirection.Horizontal
quickLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
quickLayout.VerticalAlignment = Enum.VerticalAlignment.Center
quickLayout.SortOrder = Enum.SortOrder.LayoutOrder
quickLayout.Padding = UDim.new(0, 10)
quickLayout.Parent = quickNav

-- 2. Left-Edge Compact Cozy Menu Rail
local sideRail = Instance.new("Frame")
sideRail.Name = "SideRail"
sideRail.Size = UDim2.fromOffset(66, 0)
sideRail.AutomaticSize = Enum.AutomaticSize.Y
sideRail.Position = UDim2.new(0, 14, 0.5, -12)
sideRail.AnchorPoint = Vector2.new(0, 0.5)
sideRail.BackgroundTransparency = 1
sideRail.Parent = screenGui
local sideLayout = Instance.new("UIListLayout")
sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
sideLayout.Padding = UDim.new(0, 10)
sideLayout.Parent = sideRail

-- 3. Bottom-Left Cozy Currency Stack
local statStack = Instance.new("Frame")
statStack.Name = "StatStack"
statStack.Size = UDim2.fromOffset(0, 0)
statStack.AutomaticSize = Enum.AutomaticSize.XY
statStack.Position = UDim2.new(0, 16, 1, -16)
statStack.AnchorPoint = Vector2.new(0, 1)
statStack.BackgroundTransparency = 1
statStack.Parent = screenGui
local statLayout = Instance.new("UIListLayout")
statLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
statLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
statLayout.SortOrder = Enum.SortOrder.LayoutOrder
statLayout.Padding = UDim.new(0, 8)
statLayout.Parent = statStack

local powerRow = Instance.new("Frame")
powerRow.Name = "PowerRow"
powerRow.Size = UDim2.fromOffset(0, 36)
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

local powerPill = UiKit.makeFrame({
	name = "PowerPill",
	size = UDim2.fromOffset(0, 36),
	color = UiKit.Colors.Power,
	radius = 18,
	gloss = true,
	parent = powerRow,
})
powerPill.AutomaticSize = Enum.AutomaticSize.X
powerPill.LayoutOrder = 1
UiKit.addPadding(powerPill, 0, 12, 0, 6)
local powerInnerLayout = Instance.new("UIListLayout")
powerInnerLayout.FillDirection = Enum.FillDirection.Horizontal
powerInnerLayout.VerticalAlignment = Enum.VerticalAlignment.Center
powerInnerLayout.SortOrder = Enum.SortOrder.LayoutOrder
powerInnerLayout.Padding = UDim.new(0, 7)
powerInnerLayout.Parent = powerPill

local pwrBadge = UiKit.makeFrame({
	size = UDim2.fromOffset(36, 24),
	color = Color3.fromRGB(218, 126, 14),
	radius = 12,
	stroke = false,
	parent = powerPill,
})
pwrBadge.LayoutOrder = 1
UiKit.makeLabel({
	size = UDim2.fromScale(1, 1),
	text = "PWR",
	color = UiKit.Colors.TextOnColor,
	textSize = 11,
	textStroke = true,
	parent = pwrBadge,
})
local powerLbl = Instance.new("TextLabel")
powerLbl.Name = "PowerValue"
powerLbl.Size = UDim2.fromOffset(0, 32)
powerLbl.AutomaticSize = Enum.AutomaticSize.X
powerLbl.BackgroundTransparency = 1
powerLbl.Text = "0"
powerLbl.TextColor3 = UiKit.Colors.TextOnColor
powerLbl.Font = Enum.Font.FredokaOne
powerLbl.TextSize = 19
powerLbl.LayoutOrder = 2
powerLbl.Parent = powerPill
UiKit.addStroke(powerLbl, 1.8, UiKit.Colors.TextStrokeDark, Enum.ApplyStrokeMode.Contextual)

local rebirthChip, rebirthChipLbl = UiKit.makePill({
	name = "RebirthChip",
	height = 30,
	text = "R1",
	color = UiKit.Colors.Purple,
	textColor = UiKit.Colors.TextOnColor,
	strokeColor = UiKit.Colors.Stroke,
	strokeThickness = 2,
	textSize = 13,
	textStroke = true,
	parent = powerRow,
})
rebirthChip.LayoutOrder = 2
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
cashRowLayout.Padding = UDim.new(0, 6)
cashRowLayout.Parent = cashRow

local cashPill = UiKit.makeFrame({
	name = "CashPill",
	size = UDim2.fromOffset(0, 44),
	color = UiKit.Colors.Cash,
	radius = 22,
	gloss = true,
	parent = cashRow,
})
cashPill.AutomaticSize = Enum.AutomaticSize.X
cashPill.LayoutOrder = 1
UiKit.addPadding(cashPill, 0, 14, 0, 6)
local cashInnerLayout = Instance.new("UIListLayout")
cashInnerLayout.FillDirection = Enum.FillDirection.Horizontal
cashInnerLayout.VerticalAlignment = Enum.VerticalAlignment.Center
cashInnerLayout.SortOrder = Enum.SortOrder.LayoutOrder
cashInnerLayout.Padding = UDim.new(0, 8)
cashInnerLayout.Parent = cashPill

local coinBadge = UiKit.makeFrame({
	size = UDim2.fromOffset(30, 30),
	color = Color3.fromRGB(255, 208, 48),
	radius = 15,
	strokeThickness = 2,
	parent = cashPill,
})
coinBadge.LayoutOrder = 1
UiKit.makeLabel({
	size = UDim2.fromScale(1, 1),
	text = "$",
	color = UiKit.Colors.TextOnColor,
	textSize = 18,
	textStroke = true,
	parent = coinBadge,
})
local cashLbl = Instance.new("TextLabel")
cashLbl.Name = "CashValue"
cashLbl.Size = UDim2.fromOffset(0, 40)
cashLbl.AutomaticSize = Enum.AutomaticSize.X
cashLbl.BackgroundTransparency = 1
cashLbl.Text = "$0"
cashLbl.TextColor3 = UiKit.Colors.TextOnColor
cashLbl.Font = Enum.Font.FredokaOne
cashLbl.TextSize = 23
cashLbl.LayoutOrder = 2
cashLbl.Parent = cashPill
UiKit.addStroke(cashLbl, 2, UiKit.Colors.TextStrokeDark, Enum.ApplyStrokeMode.Contextual)

local cpsChip, cpsLbl = UiKit.makePill({
	name = "CpsChip",
	height = 32,
	text = "+$0/s",
	color = UiKit.Colors.PanelBg,
	textColor = UiKit.Colors.CashDark,
	strokeColor = UiKit.Colors.Stroke,
	strokeThickness = 2,
	textSize = 14,
	textStroke = false,
	parent = cashRow,
})
cpsChip.LayoutOrder = 2
cpsChip.Visible = false

-- 4. Bottom-Center Compact Bit & Auto Tray
local bottomTray = Instance.new("Frame")
bottomTray.Name = "BottomTray"
bottomTray.Size = UDim2.fromOffset(0, 46)
bottomTray.AutomaticSize = Enum.AutomaticSize.X
bottomTray.Position = UDim2.new(0.5, 0, 1, -16)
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
bitBtn.Size = UDim2.fromOffset(0, 44)
bitBtn.AutomaticSize = Enum.AutomaticSize.X
bitBtn.BackgroundColor3 = UiKit.Colors.PanelBg
bitBtn.Text = ""
bitBtn.AutoButtonColor = false
bitBtn.BorderSizePixel = 0
bitBtn.LayoutOrder = 1
bitBtn.Parent = bottomTray
UiKit.addCorner(bitBtn, 16)
UiKit.addStroke(bitBtn, 2.5, UiKit.Colors.Stroke)
UiKit.addGloss(bitBtn, 0.1)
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
	radius = 10,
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
	radius = 4,
	stroke = false,
	parent = bitDot,
})

local bitLbl = Instance.new("TextLabel")
bitLbl.Name = "BitName"
bitLbl.Size = UDim2.fromOffset(0, 38)
bitLbl.AutomaticSize = Enum.AutomaticSize.X
bitLbl.BackgroundTransparency = 1
bitLbl.Text = "Rust Auger"
bitLbl.TextColor3 = UiKit.Colors.TextMain
bitLbl.Font = Enum.Font.FredokaOne
bitLbl.TextSize = 15
bitLbl.LayoutOrder = 2
bitLbl.Parent = bitBtn

local bitQtyChip, bitQtyLbl = UiKit.makePill({
	name = "BitQty",
	height = 24,
	text = "Inf",
	color = UiKit.Colors.CardTint,
	textColor = UiKit.Colors.TextMuted,
	strokeColor = UiKit.Colors.StrokeSoft,
	strokeThickness = 1.5,
	textSize = 12,
	paddingX = 8,
	parent = bitBtn,
})
bitQtyChip.LayoutOrder = 3

-- Training Indicator Pill above BottomTray
local trainPill = UiKit.makeFrame({
	name = "TrainPill",
	size = UDim2.fromOffset(290, 36),
	position = UDim2.new(0.5, 0, 1, -70),
	anchorPoint = Vector2.new(0.5, 1),
	color = Color3.fromRGB(255, 236, 178),
	radius = 18,
	gloss = true,
	parent = screenGui,
})
trainPill.Visible = false
local trainPillLbl = UiKit.makeLabel({
	size = UDim2.new(1, -16, 1, 0),
	position = UDim2.fromOffset(8, 0),
	text = "QUARRY TRAINING  +2 Power/s",
	color = UiKit.Colors.PowerDark,
	textSize = 14,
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

local autoBtn: TextButton = nil :: any
local indexBadgeLbl: TextLabel? = nil
local rebirthBadgeLbl: TextLabel? = nil

local function updateHud()
	local profile = clientState.profile
	if not profile then
		return
	end
	cashLbl.Text = "$" .. DrillMath.formatNumber(profile.cash)
	powerLbl.Text = DrillMath.formatNumber(profile.power)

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
		bitQtyLbl.TextColor3 = UiKit.Colors.LuckDark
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
			autoBtn.BackgroundColor3 = if profile.autoDrill then UiKit.Colors.Cash else Color3.fromRGB(142, 128, 110)
		else
			autoBtn.Text = "Auto [Lock]"
			autoBtn.BackgroundColor3 = Color3.fromRGB(146, 114, 152)
		end
	end

	trainPill.Visible = clientState.isTraining == true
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
	isDrilling = true
	if modalCtrl and modalCtrl.isOpen() then
		modalCtrl.close()
	end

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
		lastDrillFinishedAt = os.clock()
		isDrilling = false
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
})

bitBtn.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("BitShop", clientState)
	end
end)

-- Populate Top-Center QuickNav (Bits | My Plot | Museum)
local bitsNavBtn = UiKit.makeButton({
	name = "BitsNavBtn",
	size = UDim2.fromOffset(106, 42),
	text = "Bits",
	color = UiKit.Colors.Coral,
	textSize = 16,
	radius = 14,
	parent = quickNav,
})
bitsNavBtn.LayoutOrder = 1
bitsNavBtn.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("BitShop", clientState)
	end
end)

local plotNavBtn = UiKit.makeButton({
	name = "MyPlotNavBtn",
	size = UDim2.fromOffset(116, 44),
	text = "My Plot",
	color = UiKit.Colors.Cash,
	textSize = 17,
	radius = 15,
	parent = quickNav,
})
plotNavBtn.LayoutOrder = 2
plotNavBtn.Activated:Connect(function()
	TrainAction:FireServer({ action = "TeleportPlot" })
end)

local museumNavBtn = UiKit.makeButton({
	name = "MuseumNavBtn",
	size = UDim2.fromOffset(106, 42),
	text = "Museum",
	color = UiKit.Colors.Power,
	textSize = 16,
	radius = 14,
	parent = quickNav,
})
museumNavBtn.LayoutOrder = 3
museumNavBtn.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Museum", clientState)
	end
end)

-- Populate Left SideRail with crisp geometric icon builders (font-safe across all OS/devices)
local quarryTile = UiKit.makeIconTile({
	name = "QuarryTile",
	label = "Quarry",
	color = Color3.fromRGB(235, 146, 56),
	iconBuilder = function(holder)
		local rock = UiKit.makeFrame({
			size = UDim2.fromOffset(22, 16),
			position = UDim2.new(0.5, 0, 1, -2),
			anchorPoint = Vector2.new(0.5, 1),
			color = Color3.fromRGB(255, 226, 178),
			radius = 6,
			strokeThickness = 1.5,
			parent = holder,
		})
		UiKit.makeFrame({
			size = UDim2.fromOffset(8, 12),
			position = UDim2.new(0.5, 0, 0, -4),
			anchorPoint = Vector2.new(0.5, 0),
			color = Color3.fromRGB(255, 248, 232),
			radius = 3,
			strokeThickness = 1.5,
			parent = rock,
		})
	end,
	parent = sideRail,
})
quarryTile.LayoutOrder = 1
quarryTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Quarry", clientState)
	end
end)

local indexTile, idxBadge = UiKit.makeIconTile({
	name = "IndexTile",
	label = "Index",
	color = UiKit.Colors.Luck,
	badgeText = "0/" .. #GameConfig.FINDS,
	iconBuilder = function(holder)
		local pageL = UiKit.makeFrame({
			size = UDim2.fromOffset(12, 18),
			position = UDim2.new(0.5, -5, 0.5, 0),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = UiKit.Colors.PanelBg,
			radius = 3,
			strokeThickness = 1.5,
			parent = holder,
		})
		pageL.Rotation = -6
		local pageR = UiKit.makeFrame({
			size = UDim2.fromOffset(12, 18),
			position = UDim2.new(0.5, 5, 0.5, 0),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = UiKit.Colors.PanelBg,
			radius = 3,
			strokeThickness = 1.5,
			parent = holder,
		})
		pageR.Rotation = 6
	end,
	parent = sideRail,
})
indexBadgeLbl = idxBadge
indexTile.LayoutOrder = 2
indexTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Index", clientState)
	end
end)

local rebirthTile, rebBadge = UiKit.makeIconTile({
	name = "RebirthTile",
	label = "Rebirth",
	color = UiKit.Colors.Purple,
	badgeText = "!",
	iconBuilder = function(holder)
		local gem = UiKit.makeFrame({
			size = UDim2.fromOffset(16, 16),
			position = UDim2.fromScale(0.5, 0.5),
			anchorPoint = Vector2.new(0.5, 0.5),
			color = Color3.fromRGB(246, 224, 255),
			radius = 4,
			strokeThickness = 1.5,
			parent = holder,
		})
		gem.Rotation = 45
	end,
	parent = sideRail,
})
rebirthBadgeLbl = rebBadge
rebirthTile.LayoutOrder = 3
if rebirthBadgeLbl and rebirthBadgeLbl.Parent then
	local badgeFrame = rebirthBadgeLbl.Parent :: GuiObject
	badgeFrame.BackgroundColor3 = UiKit.Colors.Cash
	badgeFrame.Size = UDim2.fromOffset(20, 20)
	badgeFrame.Visible = false
	rebirthBadgeLbl.TextColor3 = UiKit.Colors.TextOnColor
end
rebirthTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Rebirth", clientState)
	end
end)

local storeTile = UiKit.makeIconTile({
	name = "StoreTile",
	label = "Store",
	color = UiKit.Colors.Pink,
	iconBuilder = function(holder)
		local box = UiKit.makeFrame({
			size = UDim2.fromOffset(20, 16),
			position = UDim2.new(0.5, 0, 1, -2),
			anchorPoint = Vector2.new(0.5, 1),
			color = UiKit.Colors.PanelBg,
			radius = 4,
			strokeThickness = 1.5,
			parent = holder,
		})
		UiKit.makeFrame({
			size = UDim2.fromOffset(24, 5),
			position = UDim2.new(0.5, 0, 0, -3),
			anchorPoint = Vector2.new(0.5, 0),
			color = UiKit.Colors.Power,
			radius = 2,
			strokeThickness = 1.5,
			parent = box,
		})
	end,
	parent = sideRail,
})
storeTile.LayoutOrder = 4
storeTile.Activated:Connect(function()
	if clientState.profile then
		modalCtrl.open("Store", clientState)
	end
end)

-- Auto-Drill toggle in BottomTray
autoBtn = UiKit.makeButton({
	name = "AutoDrillBtn",
	size = UDim2.fromOffset(102, 44),
	text = "Auto [Lock]",
	color = Color3.fromRGB(146, 114, 152),
	textSize = 14,
	radius = 16,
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
	if triggeredBy ~= player or not clientState.profile then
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
		Modals.showOfflineWelcome(screenGui, payload.offlineEarned, payload.offlineSeconds or 0, function()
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

	if onLaunchZone and not wasOnStrip and not isDrilling and clientState.profile ~= nil and (os.clock() - lastDrillFinishedAt) > 0.45 then
		wasOnStrip = true
		task.spawn(triggerDrillFlow, false)
	elseif not isDrilling then
		wasOnStrip = onLaunchZone
	end
end)
