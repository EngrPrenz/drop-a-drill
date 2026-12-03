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
TrainingAnimator.start()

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

-- Toast stack
local toastHolder = Instance.new("Frame")
toastHolder.Name = "ToastHolder"
toastHolder.Size = UDim2.fromOffset(400, 180)
toastHolder.Position = UDim2.new(0.5, 0, 0, 86)
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.BackgroundTransparency = 1
toastHolder.Parent = screenGui
local toastLayout = Instance.new("UIListLayout")
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.Padding = UDim.new(0, 6)
toastLayout.Parent = toastHolder

-- Top Stats Bar
local topBar = UiKit.makeFrame({
	name = "TopBar",
	size = UDim2.fromOffset(740, 58),
	position = UDim2.new(0.5, 0, 0, 14),
	anchorPoint = Vector2.new(0.5, 0),
	color = UiKit.Colors.PanelBg,
	radius = 16,
	parent = screenGui,
})

local cashLbl = UiKit.makeLabel({
	size = UDim2.fromOffset(175, 50),
	position = UDim2.fromOffset(14, 4),
	text = "$0",
	color = UiKit.Colors.Cash,
	textSize = 21,
	alignX = Enum.TextXAlignment.Left,
	parent = topBar,
})
local powerLbl = UiKit.makeLabel({
	size = UDim2.fromOffset(175, 50),
	position = UDim2.fromOffset(195, 4),
	text = "Power: 0",
	color = UiKit.Colors.Power,
	textSize = 20,
	alignX = Enum.TextXAlignment.Left,
	parent = topBar,
})
local cpsLbl = UiKit.makeLabel({
	size = UDim2.fromOffset(165, 50),
	position = UDim2.fromOffset(375, 4),
	text = "+$0/s",
	color = UiKit.Colors.Luck,
	textSize = 19,
	alignX = Enum.TextXAlignment.Left,
	parent = topBar,
})
local bitLbl = UiKit.makeLabel({
	size = UDim2.fromOffset(185, 50),
	position = UDim2.fromOffset(545, 4),
	text = "Bit: Rust Auger",
	color = UiKit.Colors.TextMain,
	font = Enum.Font.GothamBold,
	textSize = 14,
	alignX = Enum.TextXAlignment.Right,
	parent = topBar,
})

-- Training Indicator Pill
local trainPill = UiKit.makeFrame({
	name = "TrainPill",
	size = UDim2.fromOffset(290, 38),
	position = UDim2.new(0.5, 0, 1, -92),
	anchorPoint = Vector2.new(0.5, 1),
	color = Color3.fromRGB(48, 36, 18),
	radius = 12,
	parent = screenGui,
})
trainPill.Visible = false
local trainPillLbl = UiKit.makeLabel({
	size = UDim2.fromScale(1, 1),
	text = "DRILLING BOULDER... +Power/sec",
	color = UiKit.Colors.Power,
	textSize = 15,
	parent = trainPill,
})

-- Bottom Action Dock
local dock = UiKit.makeFrame({
	name = "BottomDock",
	size = UDim2.fromOffset(844, 62),
	position = UDim2.new(0.5, 0, 1, -16),
	anchorPoint = Vector2.new(0.5, 1),
	color = UiKit.Colors.PanelBg,
	radius = 16,
	parent = screenGui,
})
local dockLayout = Instance.new("UIListLayout")
dockLayout.FillDirection = Enum.FillDirection.Horizontal
dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
dockLayout.VerticalAlignment = Enum.VerticalAlignment.Center
dockLayout.Padding = UDim.new(0, 8)
dockLayout.Parent = dock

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

local function updateHud()
	local profile = clientState.profile
	if not profile then
		return
	end
	cashLbl.Text = "$" .. DrillMath.formatNumber(profile.cash)
	powerLbl.Text = "Power: " .. DrillMath.formatNumber(profile.power)
	cpsLbl.Text = string.format("+$%s/s | R%d", DrillMath.formatNumber(clientState.cashPerSec or 0), profile.rebirths)

	local bitDef = GameConfig.BitsById[profile.equippedBitId] or GameConfig.DRILL_BITS[1]
	local qtyStr = if bitDef.infinite then "Inf" else tostring(profile.bits[bitDef.id] or 0)
	bitLbl.Text = string.format("%s (%s)", bitDef.name, qtyStr)

	if autoBtn then
		if profile.passes.AutoDrill then
			autoBtn.Text = if profile.autoDrill then "Auto: ON" else "Auto: OFF"
			autoBtn.BackgroundColor3 = if profile.autoDrill then UiKit.Colors.Cash else Color3.fromRGB(70, 82, 98)
		else
			autoBtn.Text = "Auto [Lock]"
			autoBtn.BackgroundColor3 = Color3.fromRGB(66, 60, 80)
		end
	end

	trainPill.Visible = clientState.isTraining == true
	if clientState.isTraining then
		local rigDef = GameConfig.RigsByTier[profile.rigTier] or GameConfig.RIG_TIERS[1]
		local mult = DrillMath.getRebirthPowerMultiplier(profile.rebirths) * (if profile.passes.DoublePower then 2 else 1)
		trainPillLbl.Text = string.format("QUARRY TRAINING (+%s Power/s)", DrillMath.formatNumber(rigDef.powerPerSec * mult))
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
		-- Quick visual cutaway without blocking indefinitely in Auto-Drill mode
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

local function addDockButton(label: string, color: Color3, onClick: () -> ())
	local btn = UiKit.makeButton({
		size = UDim2.fromOffset(96, 44),
		text = label,
		color = color,
		textSize = 14,
		radius = 10,
		parent = dock,
	})
	btn.Activated:Connect(onClick)
	return btn
end

addDockButton("My Plot", UiKit.Colors.Accent, function()
	TrainAction:FireServer({ action = "TeleportPlot" })
end)
addDockButton("Bit Shop", Color3.fromRGB(235, 145, 45), function()
	if clientState.profile then
		modalCtrl.open("BitShop", clientState)
	end
end)
addDockButton("Museum", UiKit.Colors.Cash, function()
	if clientState.profile then
		modalCtrl.open("Museum", clientState)
	end
end)
addDockButton("Quarry", Color3.fromRGB(205, 130, 65), function()
	if clientState.profile then
		modalCtrl.open("Quarry", clientState)
	end
end)
addDockButton("Index", UiKit.Colors.Luck, function()
	if clientState.profile then
		modalCtrl.open("Index", clientState)
	end
end)
addDockButton("Rebirth", UiKit.Colors.Purple, function()
	if clientState.profile then
		modalCtrl.open("Rebirth", clientState)
	end
end)
addDockButton("Store", Color3.fromRGB(220, 75, 135), function()
	if clientState.profile then
		modalCtrl.open("Store", clientState)
	end
end)
autoBtn = addDockButton("Auto [Lock]", Color3.fromRGB(66, 60, 80), function()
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

	-- Walk up to see if prompt belongs to a specific Plot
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
		modalCtrl.refresh(clientState)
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
