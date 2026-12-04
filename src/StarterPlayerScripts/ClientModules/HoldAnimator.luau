-- HoldAnimator.luau
-- Client-side two-handed overhead carry animation while a player is holding a relic.
-- Watches Player attributes `HeldFindUid` and `IsTraining` for all players and
-- overrides only upper-body arm Motor6D.Transform values on RunService.Stepped
-- so walking/running leg animations continue playing cleanly with zero clipping.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local HoldAnimator = {}

-- R15 overhead two-hand carry pose: shoulders raised nearly vertical above the head,
-- elbows bent slightly inward so both hands cradle the left/right sides of the relic.
local R15_RIGHT_SHOULDER_CF = CFrame.Angles(0, 0, math.rad(-10)) * CFrame.Angles(math.rad(172), 0, 0)
local R15_LEFT_SHOULDER_CF = CFrame.Angles(0, 0, math.rad(10)) * CFrame.Angles(math.rad(172), 0, 0)
local R15_RIGHT_ELBOW_CF = CFrame.Angles(0, 0, math.rad(-24)) * CFrame.Angles(math.rad(12), 0, 0)
local R15_LEFT_ELBOW_CF = CFrame.Angles(0, 0, math.rad(24)) * CFrame.Angles(math.rad(12), 0, 0)
local R15_RIGHT_WRIST_CF = CFrame.Angles(math.rad(5), 0, math.rad(-10))
local R15_LEFT_WRIST_CF = CFrame.Angles(math.rad(5), 0, math.rad(10))

-- R6 fallback overhead carry pose (C0 space has Z pointing outward along +/-X).
local R6_RIGHT_SHOULDER_CF = CFrame.Angles(math.rad(14), 0, math.rad(155))
local R6_LEFT_SHOULDER_CF = CFrame.Angles(math.rad(-14), 0, math.rad(-155))

type JointInstance = Motor6D | AnimationConstraint

type MotorEntry = {
	motor: JointInstance,
	baseTransform: CFrame,
}

type PlayerHoldState = {
	player: Player,
	character: Model?,
	motors: { MotorEntry },
	steppedConn: RBXScriptConnection?,
	conns: { RBXScriptConnection },
	isHolding: boolean,
}

local playerStates: { [Player]: PlayerHoldState } = {}
local started = false

local function findMotor(character: Model, jointName: string): JointInstance?
	for _, desc in ipairs(character:GetDescendants()) do
		if (desc:IsA("Motor6D") or desc:IsA("AnimationConstraint")) and desc.Name == jointName then
			return desc :: JointInstance
		end
	end
	return nil
end

local function collectArmMotors(character: Model): { MotorEntry }
	local entries: { MotorEntry } = {}

	-- Try R15 arm joints first
	local r15Joints: { { name: string, cf: CFrame } } = {
		{ name = "RightShoulder", cf = R15_RIGHT_SHOULDER_CF },
		{ name = "LeftShoulder", cf = R15_LEFT_SHOULDER_CF },
		{ name = "RightElbow", cf = R15_RIGHT_ELBOW_CF },
		{ name = "LeftElbow", cf = R15_LEFT_ELBOW_CF },
		{ name = "RightWrist", cf = R15_RIGHT_WRIST_CF },
		{ name = "LeftWrist", cf = R15_LEFT_WRIST_CF },
	}
	for _, spec in ipairs(r15Joints) do
		local m = findMotor(character, spec.name)
		if m then
			table.insert(entries, { motor = m, baseTransform = spec.cf })
		end
	end

	if #entries > 0 then
		return entries
	end

	-- Fallback to R6 arm joints
	local r6Right = findMotor(character, "Right Shoulder")
	if r6Right then
		table.insert(entries, { motor = r6Right, baseTransform = R6_RIGHT_SHOULDER_CF })
	end
	local r6Left = findMotor(character, "Left Shoulder")
	if r6Left then
		table.insert(entries, { motor = r6Left, baseTransform = R6_LEFT_SHOULDER_CF })
	end

	return entries
end

local function stopPose(state: PlayerHoldState)
	if state.steppedConn then
		state.steppedConn:Disconnect()
		state.steppedConn = nil
	end
	if state.isHolding then
		state.isHolding = false
		for _, entry in ipairs(state.motors) do
			if entry.motor and entry.motor.Parent then
				entry.motor.Transform = CFrame.identity
			end
		end
	end
end

local function shouldHold(player: Player): boolean
	if player:GetAttribute("IsTraining") == true then
		return false
	end
	local uid = player:GetAttribute("HeldFindUid")
	return type(uid) == "string" and uid ~= ""
end

local function refreshPose(state: PlayerHoldState)
	local char = state.player.Character
	if not char or not char.Parent then
		stopPose(state)
		state.character = nil
		state.motors = {}
		return
	end

	if state.character ~= char or #state.motors == 0 then
		state.character = char
		state.motors = collectArmMotors(char)
	end

	if not shouldHold(state.player) or #state.motors == 0 then
		stopPose(state)
		return
	end

	if state.isHolding and state.steppedConn then
		return
	end

	state.isHolding = true
	state.steppedConn = RunService.Stepped:Connect(function()
		if not state.isHolding or not state.character or not state.character.Parent then
			stopPose(state)
			return
		end

		-- Subtle breathing / bob sway when running vs standing without ever lowering arms
		local t = os.clock()
		local bob = math.sin(t * 3.5) * math.rad(1.8)
		local bobCf = CFrame.Angles(bob, 0, 0)

		for _, entry in ipairs(state.motors) do
			local m = entry.motor
			if m and m.Parent then
				m.Transform = entry.baseTransform * bobCf
			end
		end
	end)
end

local function cleanupPlayer(player: Player)
	local state = playerStates[player]
	if not state then
		return
	end
	stopPose(state)
	for _, c in ipairs(state.conns) do
		c:Disconnect()
	end
	playerStates[player] = nil
end

local function watchPlayer(player: Player)
	if playerStates[player] then
		return
	end

	local state: PlayerHoldState = {
		player = player,
		character = player.Character,
		motors = {},
		steppedConn = nil,
		conns = {},
		isHolding = false,
	}
	playerStates[player] = state

	table.insert(state.conns, player:GetAttributeChangedSignal("HeldFindUid"):Connect(function()
		refreshPose(state)
	end))

	table.insert(state.conns, player:GetAttributeChangedSignal("IsTraining"):Connect(function()
		refreshPose(state)
	end))

	table.insert(state.conns, player.CharacterAdded:Connect(function(char)
		stopPose(state)
		state.character = char
		state.motors = {}
		-- Wait briefly for rig Motor6Ds to finish assembling
		task.defer(function()
			task.wait(0.1)
			if playerStates[player] == state and state.player.Character == char then
				refreshPose(state)
			end
		end)
	end))

	table.insert(state.conns, player.CharacterRemoving:Connect(function()
		stopPose(state)
		state.character = nil
		state.motors = {}
	end))

	if player.Character then
		task.defer(function()
			if playerStates[player] == state then
				refreshPose(state)
			end
		end)
	end
end

function HoldAnimator.start()
	if started then
		return
	end
	started = true

	for _, player in ipairs(Players:GetPlayers()) do
		watchPlayer(player)
	end

	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(cleanupPlayer)
end

return HoldAnimator
