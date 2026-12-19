--!strict
-- Lively procedural boulder-drilling animation, local zone lock-in/exit,
-- and reactive boulder VFX (3D rock chips, contact sparks/dust, highlight pulse).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local DrillMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DrillMath"))
local ModelFactory = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ModelFactory"))
local DrillVFXConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DrillVFXConfig"))
local FontTheme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FontTheme"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local TrainAction = Remotes:WaitForChild("TrainAction") :: RemoteEvent

local TrainingAnimator = {}

type JointInstance = Motor6D | AnimationConstraint

type CachedMotor = {
	motor: JointInstance,
}

type MotorMap = {
	root: JointInstance?,
	waist: JointInstance?,
	neck: JointInstance?,
	rShoulder: JointInstance?,
	lShoulder: JointInstance?,
	rElbow: JointInstance?,
	lElbow: JointInstance?,
	rWrist: JointInstance?,
	lWrist: JointInstance?,
	rHip: JointInstance?,
	lHip: JointInstance?,
	rKnee: JointInstance?,
	lKnee: JointInstance?,
	rAnkle: JointInstance?,
	lAnkle: JointInstance?,
	r6Root: JointInstance?,
	r6Neck: JointInstance?,
	r6RShoulder: JointInstance?,
	r6LShoulder: JointInstance?,
	r6RHip: JointInstance?,
	r6LHip: JointInstance?,
	all: { CachedMotor },
}

type ActiveRigState = {
	player: Player,
	character: Model,
	toolModel: Model,
	handleWeld: Weld,
	bitWeld: Weld?,
	chuckRing: Part?,
	chuckLight: PointLight?,
	boulder: BasePart?,
	boulderRestCF: CFrame?,
	contactAttachment: Attachment?,
	sparks: ParticleEmitter?,
	dust: ParticleEmitter?,
	thudSound: Sound?,
	motors: MotorMap,
	steppedConn: RBXScriptConnection,
	sizeConn: RBXScriptConnection?,
	popupThread: thread?,
	impactAlpha: number,
	impactColor: Color3?,
	camShakeAlpha: number,
	lastChipAt: number,
}

export type StartOptions = {
	onLocalTrainingChanged: ((active: boolean, boulder: BasePart?) -> ())?,
}

local activeByUserId: { [number]: ActiveRigState } = {}
local started = false
local onLocalTrainingChanged: ((active: boolean, boulder: BasePart?) -> ())? = nil

-- Local lock-in state
local localLockActive = false
local localCooldownUntil = 0
local localJumpConn: RBXScriptConnection? = nil
local localSnapToken = 0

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
	p.CanQuery = false
	p.CanTouch = false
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

local function buildJackhammer(bitId: string): (Model, BasePart, Weld, Part, PointLight)
	local model = Instance.new("Model")
	model.Name = "QuarryJackhammer"

	local handle = makePart({
		name = "Handle",
		size = Vector3.new(1.36, 0.24, 0.24),
		color = Color3.fromRGB(45, 48, 58),
		material = Enum.Material.Metal,
		parent = model,
	})
	model.PrimaryPart = handle

	local housing = makePart({
		name = "Housing",
		size = Vector3.new(0.76, 1.38, 0.76),
		color = Color3.fromRGB(245, 175, 40),
		material = Enum.Material.SmoothPlastic,
		parent = model,
	})
	weldParts(handle, housing, CFrame.new(0, -0.75, 0))

	local gripL = makePart({
		name = "GripL",
		size = Vector3.new(0.36, 0.20, 0.20),
		color = Color3.fromRGB(32, 34, 42),
		parent = model,
	})
	weldParts(handle, gripL, CFrame.new(-0.74, 0, 0))

	local gripR = makePart({
		name = "GripR",
		size = Vector3.new(0.36, 0.20, 0.20),
		color = Color3.fromRGB(32, 34, 42),
		parent = model,
	})
	weldParts(handle, gripR, CFrame.new(0.74, 0, 0))

	local chuck = makePart({
		name = "Chuck",
		size = Vector3.new(0.46, 0.45, 0.46),
		color = Color3.fromRGB(165, 172, 185),
		material = Enum.Material.Metal,
		parent = model,
	})
	weldParts(handle, chuck, CFrame.new(0, -1.6, 0))

	local vfxProfile = DrillVFXConfig.getProfile(bitId)

	local chuckRing = makePart({
		name = "ChuckGlowRing",
		size = Vector3.new(0.54, 0.14, 0.54),
		color = vfxProfile.primaryColor,
		material = Enum.Material.Neon,
		parent = model,
	})
	weldParts(handle, chuckRing, CFrame.new(0, -1.82, 0))

	local chuckLight = Instance.new("PointLight")
	chuckLight.Color = vfxProfile.secondaryColor
	chuckLight.Range = 7
	chuckLight.Brightness = 0.8
	chuckLight.Parent = chuckRing

	local bitModel = ModelFactory.buildDrillBitModel(bitId, CFrame.new(), {
		previewMode = true,
		includeVfx = false,
	})
	bitModel:ScaleTo(0.24)
	bitModel:SetAttribute("BitId", bitId)
	bitModel:SetAttribute("VFXContext", "Training")
	CollectionService:AddTag(bitModel, "DrillVFXTarget")
	local bitPrimary = bitModel.PrimaryPart
	for _, desc in ipairs(bitModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.Massless = true
			if bitPrimary and desc ~= bitPrimary then
				local wc = Instance.new("WeldConstraint")
				wc.Part0 = bitPrimary
				wc.Part1 = desc
				wc.Parent = bitPrimary
			end
		end
	end
	bitModel.Parent = model

	local bitWeldTarget: BasePart = bitPrimary :: BasePart
	if not bitWeldTarget then
		bitWeldTarget = makePart({
			name = "BitConeFallback",
			size = Vector3.new(0.28, 1.2, 0.28),
			color = Color3.fromRGB(255, 200, 95),
			material = Enum.Material.Neon,
			parent = model,
		})
	end
	local bitWeld = weldParts(handle, bitWeldTarget, CFrame.new(0, -2.38, 0))

	return model, handle, bitWeld, chuckRing, chuckLight
end

local function findQuarryPadForPlayer(player: Player): Instance?
	local plotIdx = player:GetAttribute("TrainingPlotIndex")
	if type(plotIdx) ~= "number" then
		return nil
	end
	local world = Workspace:FindFirstChild("DropADrillWorld")
	local plots = world and world:FindFirstChild("Plots")
	local plotModel = plots and plots:FindFirstChild("Plot_" .. plotIdx)
	return plotModel and plotModel:FindFirstChild("QuarryPad")
end

local function findBoulderForPlayer(player: Player): BasePart?
	local quarryPad = findQuarryPadForPlayer(player)
	local holder = quarryPad and quarryPad:FindFirstChild("BoulderHolder")
	return holder and (holder:FindFirstChild("TestBoulder") :: BasePart?)
end

local function computeRestBoulderCFrame(boulder: BasePart, refCF: CFrame): CFrame
	local holder = boulder.Parent
	local quarryPad = holder and holder.Parent
	local trainZone = quarryPad and quarryPad:FindFirstChild("TrainZone") :: BasePart?
	if trainZone then
		local topY = trainZone.Position.Y + trainZone.Size.Y * 0.5
		return CFrame.new(refCF.Position.X, topY + boulder.Size.Y * 0.5, refCF.Position.Z)
	end
	local trainBase = quarryPad and quarryPad:FindFirstChild("TrainBase") :: BasePart?
	if trainBase then
		local topY = trainBase.Position.Y + trainBase.Size.Y * 0.5
		return CFrame.new(refCF.Position.X, topY + boulder.Size.Y * 0.5, refCF.Position.Z)
	end
	return refCF
end

local function ensureContactVfx(boulder: BasePart, bitId: string?): (Attachment, ParticleEmitter, ParticleEmitter)
	local vfxProfile = DrillVFXConfig.getProfile(bitId or "rust_auger")
	local att = boulder:FindFirstChild("DrillContactFx") :: Attachment?
	if not att then
		att = Instance.new("Attachment")
		att.Name = "DrillContactFx"
		att.Parent = boulder
	end

	local sparks = att:FindFirstChild("DrillSparks") :: ParticleEmitter?
	if not sparks then
		sparks = Instance.new("ParticleEmitter")
		sparks.Name = "DrillSparks"
		sparks.Speed = NumberRange.new(8, 16)
		sparks.Lifetime = NumberRange.new(0.24, 0.48)
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.36),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.SpreadAngle = Vector2.new(65, 65)
		sparks.Acceleration = Vector3.new(0, -28, 0)
		sparks.Rate = 38
		sparks.Enabled = false
		sparks.Parent = att
	end
	sparks.Rate = math.floor(38 * vfxProfile.boring.sparkRateMult)
	sparks.Color = vfxProfile.boring.sparkColor

	local dust = att:FindFirstChild("DrillDust") :: ParticleEmitter?
	if not dust then
		dust = Instance.new("ParticleEmitter")
		dust.Name = "DrillDust"
		dust.Speed = NumberRange.new(3, 7)
		dust.Lifetime = NumberRange.new(0.35, 0.65)
		dust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.6, 1.05),
			NumberSequenceKeypoint.new(1, 0.2),
		})
		dust.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		dust.SpreadAngle = Vector2.new(80, 80)
		dust.Acceleration = Vector3.new(0, 4, 0)
		dust.Rate = 16
		dust.Enabled = false
		dust.Parent = att
	end
	dust.Color = ColorSequence.new(boulder.Color:Lerp(Color3.new(1, 1, 1), 0.25))

	return att, sparks, dust
end

local function updateContactAttachmentPosition(att: Attachment, boulder: BasePart, character: Model)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local delta = hrp.Position - boulder.Position
	local flat = Vector3.new(delta.X, 0, delta.Z)
	if flat.Magnitude < 0.05 then
		flat = Vector3.new(0, 0, 1)
	else
		flat = flat.Unit
	end
	local radius = math.max(boulder.Size.X, boulder.Size.Z) * 0.48
	local localPos = boulder.CFrame:PointToObjectSpace(boulder.Position + flat * radius + Vector3.new(0, 0.2, 0))
	att.Position = localPos
	att.CFrame = CFrame.lookAt(localPos, localPos + flat)
end

local function spawnRockChips(boulder: BasePart, originWorldPos: Vector3, outwardDir: Vector3, count: number, accentColor: Color3?)
	if not boulder.Parent then
		return
	end
	local safeDir = if outwardDir.Magnitude > 0.01 then outwardDir.Unit else Vector3.new(0, 0.5, 1).Unit
	for i = 1, count do
		local chip = Instance.new("Part")
		chip.Name = "BoulderRockChip"
		local s = 0.22 + math.random() * 0.26
		chip.Size = Vector3.new(s, s * 0.78, s * 0.9)
		chip.Color = if accentColor and i % 2 == 0 then accentColor else boulder.Color
		chip.Material = if accentColor and i % 2 == 0 then Enum.Material.Neon else boulder.Material
		chip.Anchored = true
		chip.CanCollide = false
		chip.CanQuery = false
		chip.CanTouch = false
		chip.CastShadow = false
		chip.CFrame = CFrame.new(originWorldPos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		chip.Parent = Workspace

		local spread = Vector3.new((math.random() - 0.5) * 1.4, 0.55 + math.random() * 1.1, (math.random() - 0.5) * 1.4)
		local vel = (safeDir * (7 + math.random() * 7)) + spread * 4.5
		local spin = Vector3.new((math.random() - 0.5) * 14, (math.random() - 0.5) * 14, (math.random() - 0.5) * 14)

		task.spawn(function()
			local pos = originWorldPos
			local rot = Vector3.new(math.random() * 3, math.random() * 3, math.random() * 3)
			local lifetime = 0.42
			local elapsed = 0
			local baseSize = chip.Size
			while elapsed < lifetime and chip.Parent do
				local dt = RunService.Heartbeat:Wait()
				elapsed += dt
				vel += Vector3.new(0, -34 * dt, 0)
				pos += vel * dt
				rot += spin * dt
				local alpha = math.clamp(elapsed / lifetime, 0, 1)
				chip.Size = baseSize * (1 - alpha * 0.75)
				chip.Transparency = alpha * alpha
				chip.CFrame = CFrame.new(pos) * CFrame.Angles(rot.X, rot.Y, rot.Z)
			end
			if chip.Parent then
				chip:Destroy()
			end
		end)
	end
end

local function spawnShockwaveRing(worldPos: Vector3, normalDir: Vector3, color: Color3, maxScale: number)
	local ring = Instance.new("Part")
	ring.Name = "DrillFractureWave"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.14, 1.0, 1.0)
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Transparency = 0.15
	local look = CFrame.lookAt(worldPos, worldPos + (if normalDir.Magnitude > 0.01 then normalDir.Unit else Vector3.new(0, 1, 0)))
	ring.CFrame = look * CFrame.Angles(0, math.rad(90), 0)
	ring.Parent = Workspace

	local tw = TweenService:Create(ring, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.08, maxScale, maxScale),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function flashBoulderHighlight(boulder: BasePart, color: Color3)
	local existing = boulder:FindFirstChild("DrillBonusHighlight")
	if existing then
		existing:Destroy()
	end
	local hl = Instance.new("Highlight")
	hl.Name = "DrillBonusHighlight"
	hl.Adornee = boulder
	hl.FillColor = color
	hl.OutlineColor = Color3.new(1, 1, 1)
	hl.FillTransparency = 0.45
	hl.OutlineTransparency = 0.05
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = boulder

	local tw = TweenService:Create(hl, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if hl.Parent then
			hl:Destroy()
		end
	end)
end

local function spawnPowerPopup(boulder: BasePart, amount: number, customText: string?, customColor: Color3?, scaleBoost: number?)
	if amount <= 0 or not boulder.Parent then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "PowerPopupAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.CFrame = boulder.CFrame * CFrame.new((math.random() - 0.5) * 2.4, boulder.Size.Y * 0.5 + 0.9, (math.random() - 0.5) * 2.4)
	anchor.Parent = Workspace

	local s = scaleBoost or 1.0
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(math.floor(175 * s), math.floor(44 * s))
	bb.AlwaysOnTop = true
	bb.MaxDistance = 90
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = FontTheme.Heavy
	local basePowerText = "+" .. DrillMath.formatNumber(amount) .. " Power"
	lbl.Text = if customText and customText ~= "" then (customText .. " " .. basePowerText) else basePowerText
	lbl.TextColor3 = customColor or Color3.fromRGB(255, 195, 65)
	lbl.TextScaled = true
	lbl.Parent = bb

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.6
	stroke.Color = FontTheme.StrokeColor
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = lbl

	local dur = if s > 1.05 then 1.1 else 0.85
	local rise = TweenService:Create(anchor, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = anchor.CFrame + Vector3.new(0, 3.8 * s, 0),
	})
	local fade = TweenService:Create(lbl, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
	})
	local fadeStroke = TweenService:Create(stroke, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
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

local function findMotor(character: Model, jointName: string): JointInstance?
	for _, desc in ipairs(character:GetDescendants()) do
		if (desc:IsA("Motor6D") or desc:IsA("AnimationConstraint")) and desc.Name == jointName then
			return desc :: JointInstance
		end
	end
	return nil
end

local function collectMotors(character: Model): MotorMap
	local all: { CachedMotor } = {}
	local function grab(name: string): JointInstance?
		local m = findMotor(character, name)
		if m then
			table.insert(all, { motor = m })
		end
		return m
	end

	return {
		root = grab("Root"),
		waist = grab("Waist"),
		neck = grab("Neck"),
		rShoulder = grab("RightShoulder"),
		lShoulder = grab("LeftShoulder"),
		rElbow = grab("RightElbow"),
		lElbow = grab("LeftElbow"),
		rWrist = grab("RightWrist"),
		lWrist = grab("LeftWrist"),
		rHip = grab("RightHip"),
		lHip = grab("LeftHip"),
		rKnee = grab("RightKnee"),
		lKnee = grab("LeftKnee"),
		rAnkle = grab("RightAnkle"),
		lAnkle = grab("LeftAnkle"),
		r6Root = grab("RootJoint"),
		r6Neck = grab("Neck"),
		r6RShoulder = grab("Right Shoulder"),
		r6LShoulder = grab("Left Shoulder"),
		r6RHip = grab("Right Hip"),
		r6LHip = grab("Left Hip"),
		all = all,
	}
end

local function resetMotors(motors: MotorMap)
	for _, entry in ipairs(motors.all) do
		if entry.motor and entry.motor.Parent then
			entry.motor.Transform = CFrame.identity
		end
	end
end

local function releaseLocalLockInternal(didJump: boolean, sendLeaveRemote: boolean)
	localSnapToken += 1
	local wasLocked = localLockActive
	localLockActive = false

	if localJumpConn then
		localJumpConn:Disconnect()
		localJumpConn = nil
	end

	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if hrp and hrp.Parent then
		hrp.Anchored = false
	end
	if hum and hum.Parent then
		hum.AutoRotate = true
		hum.CameraOffset = Vector3.zero
		if didJump then
			hum.Jump = true
		end
	end

	if wasLocked then
		localCooldownUntil = os.clock() + GameConfig.TRAINING_MINIGAME.reentryCooldownSec
		if sendLeaveRemote then
			TrainAction:FireServer({ action = "LeaveTraining" })
		end
		if onLocalTrainingChanged then
			onLocalTrainingChanged(false, nil)
		end
	end
end

local function stopTrainingFor(player: Player)
	local state = activeByUserId[player.UserId]
	if player == Players.LocalPlayer then
		releaseLocalLockInternal(false, false)
	end
	if not state then
		return
	end
	activeByUserId[player.UserId] = nil
	state.steppedConn:Disconnect()
	if state.sizeConn then
		state.sizeConn:Disconnect()
	end
	if state.popupThread then
		task.cancel(state.popupThread)
	end
	resetMotors(state.motors)
	if state.boulder and state.boulder.Parent and state.boulderRestCF then
		state.boulder.CFrame = state.boulderRestCF
	end
	if state.toolModel and state.toolModel.Parent then
		state.toolModel:Destroy()
	end
	if state.sparks and state.sparks.Parent then
		state.sparks.Enabled = false
	end
	if state.dust and state.dust.Parent then
		state.dust.Enabled = false
	end
	if state.thudSound and state.thudSound.Parent then
		state.thudSound:Stop()
		state.thudSound:Destroy()
	end
end

local function snapLocalPlayerToBoulder(player: Player, boulder: BasePart)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hrp or not hum then
		return
	end

	localSnapToken += 1
	local myToken = localSnapToken

	local bPos = boulder.Position
	local delta = Vector3.new(hrp.Position.X - bPos.X, 0, hrp.Position.Z - bPos.Z)
	local dir = if delta.Magnitude > 0.1 then delta.Unit else Vector3.new(0.45, 0, 0.89).Unit
	local standDist = math.max(boulder.Size.X, boulder.Size.Z) * 0.5 + 3.45

	local holder = boulder.Parent
	local quarryPad = holder and holder.Parent
	local trainBase = quarryPad and quarryPad:FindFirstChild("TrainBase") :: BasePart?
	local floorTopY = if trainBase
		then (trainBase.Position.Y + trainBase.Size.Y * 0.5)
		else (bPos.Y - boulder.Size.Y * 0.5)
	local standY = floorTopY + hum.HipHeight + hrp.Size.Y * 0.5
	local snapPos = Vector3.new(bPos.X + dir.X * standDist, standY, bPos.Z + dir.Z * standDist)
	local targetCF = CFrame.lookAt(snapPos, Vector3.new(bPos.X, standY, bPos.Z))

	hum.AutoRotate = false
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero

	local startCF = hrp.CFrame
	task.spawn(function()
		local elapsed = 0
		local duration = 0.14
		while elapsed < duration do
			if not localLockActive or localSnapToken ~= myToken or not hrp.Parent then
				return
			end
			elapsed += RunService.Heartbeat:Wait()
			local alpha = math.clamp(elapsed / duration, 0, 1)
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = startCF:Lerp(targetCF, alpha)
		end
		if localLockActive and localSnapToken == myToken and hrp.Parent then
			hrp.CFrame = targetCF
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.Anchored = true
		end
	end)
end

local function startTrainingFor(player: Player)
	stopTrainingFor(player)

	local char = player.Character
	if not char or not char.Parent then
		return
	end

	local mountPart = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not mountPart then
		return
	end

	local stale = char:FindFirstChild("QuarryJackhammer")
	if stale then
		stale:Destroy()
	end

	local equippedBitId = (player:GetAttribute("EquippedBitId") :: string?) or "rust_auger"
	local toolModel, handle, bitWeld, chuckRing, chuckLight = buildJackhammer(equippedBitId)
	toolModel.Parent = char

	-- Rotate +72 deg around X so the jackhammer's local -Y bit points forward (-Z) & slightly down into the boulder
	local baseHandleC0 = CFrame.new(0, -0.12, -1.28) * CFrame.Angles(math.rad(72), 0, 0)
	local handleWeld = weldParts(mountPart, handle, baseHandleC0)

	local boulder = findBoulderForPlayer(player)
	local boulderRestCF = if boulder then computeRestBoulderCFrame(boulder, boulder.CFrame) else nil
	local contactAttachment: Attachment? = nil
	local sparks: ParticleEmitter? = nil
	local dust: ParticleEmitter? = nil
	if boulder then
		local att, sp, du = ensureContactVfx(boulder, equippedBitId)
		contactAttachment = att
		sparks = sp
		dust = du
		updateContactAttachmentPosition(att, boulder, char)
		sp.Enabled = true
		du.Enabled = true
	end

	local motors = collectMotors(char)
	local hum = char:FindFirstChildOfClass("Humanoid")

	local isLocal = (player == Players.LocalPlayer)
	local enteredAt = os.clock()
	local hasReleasedMove = if hum then (hum.MoveDirection.Magnitude < 0.12) else true
	local moveHoldSec = 0
	local continuousMoveSec = 0

	if isLocal then
		localLockActive = true
		if boulder then
			snapLocalPlayerToBoulder(player, boulder)
		end
		if localJumpConn then
			localJumpConn:Disconnect()
			localJumpConn = nil
		end
		if onLocalTrainingChanged then
			onLocalTrainingChanged(true, boulder)
		end
	end

	local thudSound: Sound? = nil
	local popupThread: thread? = nil
	if isLocal and boulder then
		local ts = Instance.new("Sound")
		ts.Name = "JackhammerThud"
		ts.SoundId = "rbxassetid://9118588165"
		ts.Volume = 0.14
		ts.PlaybackSpeed = 1.45
		ts.Parent = SoundService
		thudSound = ts

		popupThread = task.spawn(function()
			local beat = 0
			local tickInterval = GameConfig.TRAINING_TICK_INTERVAL_SEC or 1.0
			local thudInterval = tickInterval / 4
			while activeByUserId[player.UserId] do
				task.wait(thudInterval)
				if not activeByUserId[player.UserId] then
					break
				end
				beat += 1
				if ts.Parent then
					ts.PlaybackSpeed = 1.38 + (beat % 3) * 0.08
					ts:Play()
				end
				if beat % 4 == 0 then
					local rate = player:GetAttribute("TrainingPowerRate")
					if type(rate) == "number" and rate > 0 then
						spawnPowerPopup(boulder, rate * tickInterval)
					end
				end
			end
		end)
	end

	local state: ActiveRigState = {
		player = player,
		character = char,
		toolModel = toolModel,
		handleWeld = handleWeld,
		bitWeld = bitWeld,
		chuckRing = chuckRing,
		chuckLight = chuckLight,
		boulder = boulder,
		boulderRestCF = boulderRestCF,
		contactAttachment = contactAttachment,
		sparks = sparks,
		dust = dust,
		thudSound = thudSound,
		motors = motors,
		steppedConn = nil :: any,
		sizeConn = nil,
		popupThread = popupThread,
		impactAlpha = 0,
		impactColor = nil,
		camShakeAlpha = 0,
		lastChipAt = os.clock(),
	}

	if boulder then
		state.sizeConn = boulder:GetPropertyChangedSignal("Size"):Connect(function()
			if activeByUserId[player.UserId] ~= state then
				return
			end
			task.defer(function()
				if activeByUserId[player.UserId] ~= state or not boulder.Parent then
					return
				end
				state.boulderRestCF = computeRestBoulderCFrame(boulder, boulder.CFrame)
				if state.contactAttachment then
					updateContactAttachmentPosition(state.contactAttachment, boulder, char)
				end
				if isLocal and localLockActive then
					snapLocalPlayerToBoulder(player, boulder)
				end
			end)
		end)
	end

	local startTime = os.clock()
	local lastFrameTime = startTime

	state.steppedConn = RunService.Stepped:Connect(function()
		if not char.Parent or not toolModel.Parent then
			return
		end

		local now = os.clock()
		local dt = math.clamp(now - lastFrameTime, 0.001, 0.05)
		lastFrameTime = now
		local t = now - startTime

		if state.impactAlpha > 0 then
			state.impactAlpha = math.max(0, state.impactAlpha - dt * 3.8)
		end
		if state.camShakeAlpha > 0 then
			state.camShakeAlpha = math.max(0, state.camShakeAlpha - dt * 4.5)
		end

		-- Local WASD / thumbstick exit detection
		if isLocal and localLockActive and hum and hum.Parent then
			local moveMag = hum.MoveDirection.Magnitude
			if not hasReleasedMove then
				if moveMag < 0.12 then
					hasReleasedMove = true
					moveHoldSec = 0
				else
					continuousMoveSec += dt
					if continuousMoveSec > 0.65 then
						TrainingAnimator.requestUnlock(false)
						return
					end
				end
			else
				if moveMag > 0.15 then
					moveHoldSec += dt
					if moveHoldSec >= 0.08 then
						TrainingAnimator.requestUnlock(false)
						return
					end
				else
					moveHoldSec = 0
				end
			end

			if state.camShakeAlpha > 0.01 then
				local s = state.camShakeAlpha * 0.16
				hum.CameraOffset = Vector3.new((math.random() - 0.5) * s, (math.random() - 0.5) * s, 0)
			elseif hum.CameraOffset.Magnitude > 0.001 then
				hum.CameraOffset = Vector3.zero
			end
		end

		-- Dual-frequency pneumatic drive + hit lunge
		local chatter = math.sin(t * 42)
		local drive = math.sin(t * 7.5)
		local lunge = math.sin(math.min(1, state.impactAlpha) * math.pi) * state.impactAlpha * 0.42
		local thrust = 0.08 * chatter + 0.12 * drive + lunge

		-- Jackhammer thrust straight along UpperTorso -Z into the boulder
		if handleWeld.Parent then
			handleWeld.C0 = CFrame.new(0, -0.12 + chatter * 0.02, -1.28 - thrust)
				* CFrame.Angles(math.rad(72) + chatter * 0.04, 0, chatter * 0.025)
		end
		if bitWeld and bitWeld.Parent then
			bitWeld.C0 = CFrame.new(0, -2.38 + chatter * 0.05, 0) * CFrame.Angles(0, t * 28, 0)
		end

		-- Chuck glow pulse
		if chuckLight.Parent then
			chuckLight.Brightness = 0.8 + state.impactAlpha * 2.4 + math.max(0, chatter) * 0.35
			if state.impactColor and state.impactAlpha > 0.05 then
				chuckLight.Color = state.impactColor
				chuckRing.Color = state.impactColor
			else
				chuckLight.Color = Color3.fromRGB(255, 195, 80)
				chuckRing.Color = Color3.fromRGB(255, 195, 65)
			end
		end

		-- Full-body R15 braced drilling pose
		local braceBob = -0.22 + drive * 0.05 + chatter * 0.018 - lunge * 0.18
		local torsoLean = math.rad(-18) + drive * 0.06 + chatter * 0.025 - lunge * 0.28

		if motors.root then
			motors.root.Transform = CFrame.new(0, braceBob, -0.06 + lunge * 0.25) * CFrame.Angles(math.rad(-6), 0, 0)
		end
		if motors.waist then
			motors.waist.Transform = CFrame.Angles(torsoLean, math.sin(t * 3.75) * 0.04, 0)
		end
		if motors.neck then
			motors.neck.Transform = CFrame.Angles(math.rad(12) - drive * 0.04, 0, 0)
		end
		-- Two-handed outstretched grip onto GripL / GripR
		local reachPitch = math.rad(36) + chatter * 0.05 + lunge * 0.24 + drive * 0.08
		local elbowBend = math.rad(54) - chatter * 0.04 - lunge * 0.15 - drive * 0.06
		if motors.rShoulder then
			motors.rShoulder.Transform = CFrame.Angles(0, 0, math.rad(-8)) * CFrame.Angles(reachPitch, math.rad(8), 0)
		end
		if motors.lShoulder then
			motors.lShoulder.Transform = CFrame.Angles(0, 0, math.rad(8)) * CFrame.Angles(reachPitch, math.rad(-8), 0)
		end
		if motors.rElbow then
			motors.rElbow.Transform = CFrame.Angles(elbowBend, 0, math.rad(-6))
		end
		if motors.lElbow then
			motors.lElbow.Transform = CFrame.Angles(elbowBend, 0, math.rad(6))
		end
		if motors.rWrist then
			motors.rWrist.Transform = CFrame.Angles(math.rad(-14), math.rad(6), 0)
		end
		if motors.lWrist then
			motors.lWrist.Transform = CFrame.Angles(math.rad(-14), math.rad(-6), 0)
		end

		-- Athletic split stance (front right leg braced, back left leg anchored)
		if motors.rHip then
			motors.rHip.Transform = CFrame.Angles(math.rad(26) - drive * 0.06, math.rad(-6), math.rad(-5))
		end
		if motors.rKnee then
			motors.rKnee.Transform = CFrame.Angles(math.rad(-42) + drive * 0.08, 0, 0)
		end
		if motors.rAnkle then
			motors.rAnkle.Transform = CFrame.Angles(math.rad(16), 0, 0)
		end
		if motors.lHip then
			motors.lHip.Transform = CFrame.Angles(math.rad(-18) + drive * 0.05, math.rad(6), math.rad(5))
		end
		if motors.lKnee then
			motors.lKnee.Transform = CFrame.Angles(math.rad(-24) - drive * 0.06, 0, 0)
		end
		if motors.lAnkle then
			motors.lAnkle.Transform = CFrame.Angles(math.rad(30), 0, 0)
		end

		-- R6 fallback pose
		if motors.r6RShoulder then
			motors.r6RShoulder.Transform = CFrame.Angles(0, 0, math.rad(72) + chatter * 0.08 + lunge * 0.4)
		end
		if motors.r6LShoulder then
			motors.r6LShoulder.Transform = CFrame.Angles(0, 0, math.rad(-72) - chatter * 0.08 - lunge * 0.4)
		end
		if motors.r6RHip then
			motors.r6RHip.Transform = CFrame.Angles(0, 0, math.rad(16))
		end
		if motors.r6LHip then
			motors.r6LHip.Transform = CFrame.Angles(0, 0, math.rad(-14))
		end

		-- Reactive boulder micro-shudder + periodic 3D rock chips
		if boulder and boulder.Parent and state.boulderRestCF then
			local shakeScale = 0.035 + state.impactAlpha * 0.14
			local jx = (math.random() - 0.5) * shakeScale
			local jy = (math.random() - 0.5) * shakeScale * 0.55
			local jz = (math.random() - 0.5) * shakeScale
			local rotScale = 0.008 + state.impactAlpha * 0.025
			boulder.CFrame = state.boulderRestCF
				* CFrame.new(jx, jy, jz)
				* CFrame.Angles((math.random() - 0.5) * rotScale, (math.random() - 0.5) * rotScale, (math.random() - 0.5) * rotScale)

			if contactAttachment and contactAttachment.Parent then
				updateContactAttachmentPosition(contactAttachment, boulder, char)
				if now - state.lastChipAt >= 0.36 then
					state.lastChipAt = now
					local outDir = (contactAttachment.WorldPosition - boulder.Position)
					spawnRockChips(boulder, contactAttachment.WorldPosition, outDir, 2, nil)
				end
			end
		end
	end)

	activeByUserId[player.UserId] = state
end

local function refreshPlayer(player: Player)
	if player:GetAttribute("IsTraining") == true and player.Character then
		if player == Players.LocalPlayer and os.clock() < localCooldownUntil then
			return
		end
		startTrainingFor(player)
	else
		stopTrainingFor(player)
	end
end

local function parseTrainingPulse(raw: any): (number, string, number, number)
	if type(raw) ~= "string" then
		return 0, "", 1, 0
	end
	local parts = string.split(raw, "|")
	local seq = tonumber(parts[1]) or 0
	local tierId = parts[2] or ""
	local mult = tonumber(parts[3]) or 1
	local amt = tonumber(parts[4]) or 0
	return seq, tierId, mult, amt
end

local function watchPlayer(player: Player)
	player:GetAttributeChangedSignal("IsTraining"):Connect(function()
		refreshPlayer(player)
	end)
	player:GetAttributeChangedSignal("EquippedBitId"):Connect(function()
		if player:GetAttribute("IsTraining") == true then
			refreshPlayer(player)
		end
	end)
	player:GetAttributeChangedSignal("TrainingHitPulse"):Connect(function()
		if player == Players.LocalPlayer then
			return
		end
		local _, tierId, mult, amt = parseTrainingPulse(player:GetAttribute("TrainingHitPulse"))
		if amt > 0 then
			local intensity = if mult >= 8 then 1.7 elseif mult >= 4 then 1.4 elseif mult >= 2 then 1.15 else 0.7
			local tierColor: Color3? = nil
			local labelText: string? = nil
			for _, tDef in ipairs(GameConfig.TRAINING_MINIGAME.bonusTiers) do
				if tDef.id == tierId then
					tierColor = tDef.color
					if tDef.multiplier >= 2 then
						labelText = tDef.name
					end
					break
				end
			end
			TrainingAnimator.triggerHitImpact(player, intensity, tierColor, nil, labelText, amt)
		end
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

function TrainingAnimator.triggerHitImpact(
	player: Player,
	intensity: number,
	color: Color3?,
	hitWorldPos: Vector3?,
	labelText: string?,
	powerAmount: number?
)
	local state = activeByUserId[player.UserId]
	if not state then
		return
	end

	local clamped = math.clamp(intensity, 0.35, 1.8)
	state.impactAlpha = math.max(state.impactAlpha, clamped)
	if color then
		state.impactColor = color
	end
	if player == Players.LocalPlayer then
		state.camShakeAlpha = math.max(state.camShakeAlpha, clamped)
	end

	local boulder = state.boulder
	if not boulder or not boulder.Parent then
		return
	end

	if state.sparks and state.sparks.Parent then
		state.sparks:Emit(math.floor(14 * clamped))
	end
	if state.dust and state.dust.Parent then
		state.dust:Emit(math.floor(7 * clamped))
	end

	local fxPos = hitWorldPos
		or (if state.contactAttachment and state.contactAttachment.Parent then state.contactAttachment.WorldPosition else boulder.Position)
	local outDir = fxPos - boulder.Position
	local chipCount = math.clamp(math.floor(4 + clamped * 5), 4, 14)
	spawnRockChips(boulder, fxPos, outDir, chipCount, color)

	if clamped >= 1.05 and color then
		flashBoulderHighlight(boulder, color)
		spawnShockwaveRing(fxPos, outDir, color, 4.5 + clamped * 2.8)
	elseif color then
		spawnShockwaveRing(fxPos, outDir, color, 3.2)
	end

	if powerAmount and powerAmount > 0 then
		local scaleBoost = if clamped >= 1.5 then 1.45 elseif clamped >= 1.1 then 1.28 else 1.05
		spawnPowerPopup(boulder, powerAmount, labelText, color, scaleBoost)
	end
end

function TrainingAnimator.requestUnlock(didJump: boolean?)
	if not localLockActive then
		return
	end
	local lp = Players.LocalPlayer
	releaseLocalLockInternal(didJump == true, true)
	if lp then
		stopTrainingFor(lp)
	end
end

function TrainingAnimator.isLocalLocked(): boolean
	return localLockActive
end

function TrainingAnimator.start(opts: StartOptions?)
	if opts and opts.onLocalTrainingChanged then
		onLocalTrainingChanged = opts.onLocalTrainingChanged
	end
	if started then
		return
	end
	started = true

	for _, p in ipairs(Players:GetPlayers()) do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(stopTrainingFor)
end

return TrainingAnimator
