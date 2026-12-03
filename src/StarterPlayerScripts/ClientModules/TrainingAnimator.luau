--!strict
-- Procedural boulder-drilling training animation replicated via Player attributes.
-- Attaches a massless handheld jackhammer, animates upper-body Motor6D.Transform recoil,
-- emits rock-chip particles from the TestBoulder, and shows floating +Power popups locally.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DrillMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DrillMath"))

local TrainingAnimator = {}

type ActiveRigState = {
	player: Player,
	character: Model,
	toolModel: Model,
	bitWeld: Weld?,
	boulder: BasePart?,
	sparks: ParticleEmitter?,
	steppedConn: RBXScriptConnection,
	popupThread: thread?,
}

local activeByUserId: { [number]: ActiveRigState } = {}

local function makePart(props: {
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.Color = props.color
	p.Material = props.material or Enum.Material.SmoothPlastic
	if props.shape then
		p.Shape = props.shape
	end
	p.Anchored = false
	p.CanCollide = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = props.parent
	return p
end

local function weldParts(p0: BasePart, p1: BasePart, c0: CFrame): Weld
	local w = Instance.new("Weld")
	w.Part0 = p0
	w.Part1 = p1
	w.C0 = c0
	w.Parent = p0
	return w
end

local function buildJackhammer(): (Model, BasePart, Weld)
	local model = Instance.new("Model")
	model.Name = "QuarryJackhammer"

	local handle = makePart({
		name = "Handle",
		size = Vector3.new(0.28, 0.28, 0.9),
		color = Color3.fromRGB(45, 48, 58),
		material = Enum.Material.Metal,
		parent = model,
	})
	model.PrimaryPart = handle

	local housing = makePart({
		name = "Housing",
		size = Vector3.new(0.72, 1.35, 0.72),
		color = Color3.fromRGB(245, 175, 40),
		material = Enum.Material.SmoothPlastic,
		parent = model,
	})
	weldParts(handle, housing, CFrame.new(0, -0.75, 0))

	local gripL = makePart({
		name = "GripL",
		size = Vector3.new(0.45, 0.16, 0.16),
		color = Color3.fromRGB(32, 34, 42),
		parent = model,
	})
	weldParts(handle, gripL, CFrame.new(-0.42, 0.04, 0))

	local gripR = makePart({
		name = "GripR",
		size = Vector3.new(0.45, 0.16, 0.16),
		color = Color3.fromRGB(32, 34, 42),
		parent = model,
	})
	weldParts(handle, gripR, CFrame.new(0.42, 0.04, 0))

	local chuck = makePart({
		name = "Chuck",
		size = Vector3.new(0.44, 0.45, 0.44),
		color = Color3.fromRGB(165, 172, 185),
		material = Enum.Material.Metal,
		parent = model,
	})
	weldParts(handle, chuck, CFrame.new(0, -1.6, 0))

	local bitCone = makePart({
		name = "BitCone",
		size = Vector3.new(0.26, 1.15, 0.26),
		color = Color3.fromRGB(255, 200, 95),
		material = Enum.Material.Neon,
		parent = model,
	})
	local bitWeld = weldParts(handle, bitCone, CFrame.new(0, -2.3, 0))

	return model, handle, bitWeld
end

local function findBoulderForPlayer(player: Player): BasePart?
	local plotIdx = player:GetAttribute("TrainingPlotIndex")
	if type(plotIdx) ~= "number" then
		return nil
	end
	local world = Workspace:FindFirstChild("DropADrillWorld")
	local plots = world and world:FindFirstChild("Plots")
	local plotModel = plots and plots:FindFirstChild("Plot_" .. plotIdx)
	local quarryPad = plotModel and plotModel:FindFirstChild("QuarryPad")
	local holder = quarryPad and quarryPad:FindFirstChild("BoulderHolder")
	return holder and (holder:FindFirstChild("TestBoulder") :: BasePart?)
end

local function ensureSparks(boulder: BasePart): ParticleEmitter
	local existing = boulder:FindFirstChild("DrillSparks")
	if existing and existing:IsA("ParticleEmitter") then
		existing.Color = ColorSequence.new(boulder.Color, Color3.fromRGB(255, 215, 120))
		return existing
	end
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "DrillSparks"
	sparks.Color = ColorSequence.new(boulder.Color, Color3.fromRGB(255, 215, 120))
	sparks.Speed = NumberRange.new(7, 14)
	sparks.Lifetime = NumberRange.new(0.28, 0.55)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.38),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.SpreadAngle = Vector2.new(75, 75)
	sparks.Acceleration = Vector3.new(0, -26, 0)
	sparks.Rate = 32
	sparks.Enabled = false
	sparks.Parent = boulder
	return sparks
end

local function spawnPowerPopup(boulder: BasePart, amount: number)
	if amount <= 0 or not boulder.Parent then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "PowerPopupAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.CFrame = boulder.CFrame * CFrame.new((math.random() - 0.5) * 2.4, boulder.Size.Y * 0.5 + 0.8, (math.random() - 0.5) * 2.4)
	anchor.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(140, 36)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 80
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = "+" .. DrillMath.formatNumber(amount) .. " Power"
	lbl.TextColor3 = Color3.fromRGB(255, 195, 65)
	lbl.TextScaled = true
	lbl.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(18, 12, 6)
	stroke.Parent = lbl

	local rise = TweenService:Create(anchor, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = anchor.CFrame + Vector3.new(0, 3.6, 0),
	})
	local fade = TweenService:Create(lbl, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
	})
	local fadeStroke = TweenService:Create(stroke, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
	})
	rise:Play()
	fade:Play()
	fadeStroke:Play()
	rise.Completed:Connect(function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function findMotor(character: Model, jointName: string): Motor6D?
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("Motor6D") and desc.Name == jointName then
			return desc
		end
	end
	return nil
end

local function stopTrainingFor(player: Player)
	local state = activeByUserId[player.UserId]
	if not state then
		return
	end
	activeByUserId[player.UserId] = nil
	state.steppedConn:Disconnect()
	if state.popupThread then
		task.cancel(state.popupThread)
	end
	if state.toolModel and state.toolModel.Parent then
		state.toolModel:Destroy()
	end
	if state.sparks and state.sparks.Parent then
		state.sparks.Enabled = false
	end
end

local function startTrainingFor(player: Player)
	stopTrainingFor(player)

	local char = player.Character
	if not char or not char.Parent then
		return
	end

	local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then
		return
	end

	local stale = char:FindFirstChild("QuarryJackhammer")
	if stale then
		stale:Destroy()
	end

	local toolModel, handle, bitWeld = buildJackhammer()
	toolModel.Parent = char
	weldParts(hand, handle, CFrame.new(0, -0.35, -0.35) * CFrame.Angles(math.rad(-25), 0, 0))

	local boulder = findBoulderForPlayer(player)
	local sparks = if boulder then ensureSparks(boulder) else nil
	if sparks then
		sparks.Enabled = true
	end

	-- Cache Motor6D references for both R15 and R6 rigs
	local rShoulder = findMotor(char, "RightShoulder")
	local lShoulder = findMotor(char, "LeftShoulder")
	local rElbow = findMotor(char, "RightElbow")
	local lElbow = findMotor(char, "LeftElbow")
	local waist = findMotor(char, "Waist")
	local r6RShoulder = findMotor(char, "Right Shoulder")
	local r6LShoulder = findMotor(char, "Left Shoulder")

	local startTime = os.clock()
	local steppedConn = RunService.Stepped:Connect(function()
		if not char.Parent or not toolModel.Parent then
			return
		end
		local t = os.clock() - startTime
		local recoil = math.sin(t * 38) * 0.08
		local bob = math.sin(t * 38) * 0.05

		if rShoulder then
			rShoulder.Transform = CFrame.Angles(math.rad(68) + recoil, math.rad(-10), math.rad(-12))
		end
		if lShoulder then
			lShoulder.Transform = CFrame.Angles(math.rad(65) + recoil, math.rad(14), math.rad(14))
		end
		if rElbow then
			rElbow.Transform = CFrame.Angles(math.rad(28) - recoil * 0.8, 0, 0)
		end
		if lElbow then
			lElbow.Transform = CFrame.Angles(math.rad(32) - recoil * 0.8, 0, 0)
		end
		if waist then
			waist.Transform = CFrame.Angles(math.rad(-12) + bob, 0, 0)
		end
		if r6RShoulder then
			r6RShoulder.Transform = CFrame.Angles(0, 0, math.rad(65) + recoil)
		end
		if r6LShoulder then
			r6LShoulder.Transform = CFrame.Angles(0, 0, math.rad(-65) - recoil)
		end

		if bitWeld and bitWeld.Parent then
			bitWeld.C0 = CFrame.new(0, -2.3 + bob * 0.6, 0) * CFrame.Angles(0, t * 24, 0)
		end
	end)

	local popupThread: thread? = nil
	if player == Players.LocalPlayer and boulder then
		popupThread = task.spawn(function()
			while activeByUserId[player.UserId] do
				local rate = player:GetAttribute("TrainingPowerRate")
				if type(rate) == "number" and rate > 0 then
					spawnPowerPopup(boulder, rate * 0.55)
				end
				task.wait(0.55)
			end
		end)
	end

	activeByUserId[player.UserId] = {
		player = player,
		character = char,
		toolModel = toolModel,
		bitWeld = bitWeld,
		boulder = boulder,
		sparks = sparks,
		steppedConn = steppedConn,
		popupThread = popupThread,
	}
end

local function refreshPlayer(player: Player)
	if player:GetAttribute("IsTraining") == true and player.Character then
		startTrainingFor(player)
	else
		stopTrainingFor(player)
	end
end

local function watchPlayer(player: Player)
	player:GetAttributeChangedSignal("IsTraining"):Connect(function()
		refreshPlayer(player)
	end)
	player.CharacterAdded:Connect(function()
		task.wait(0.2)
		refreshPlayer(player)
	end)
	player.CharacterRemoving:Connect(function()
		stopTrainingFor(player)
	end)
	refreshPlayer(player)
end

function TrainingAnimator.start()
	for _, p in ipairs(Players:GetPlayers()) do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(stopTrainingFor)
end

return TrainingAnimator
