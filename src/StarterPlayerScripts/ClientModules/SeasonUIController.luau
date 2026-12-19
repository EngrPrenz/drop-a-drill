--!strict
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.SeasonConfig)
local FontTheme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FontTheme"))
local AudioHelper = require(script.Parent.AudioHelper)
local Effects = require(script.Parent.SeasonEffectsController)
local SeasonAnnouncer = require(script.Parent.SeasonAnnouncer)

local SeasonUI = {}

local DETAILS: {[string]: string} = {
	GoldenHour = "Doubles museum cash earnings and eligible cash rewards.",
	Summer = "Each drill run has a 50% chance of finding one extra item.",
	Winter = "Doubles effective drill luck when the game rolls your find.",
	BloodMoon = "Triples the chance of a Rare, Epic, Legendary, Mythic, or Secret find from the layers you reach, up to 100%.",
}

type SeasonState = {
	active: string?,
	nextId: string,
	startsAt: number,
	endsAt: number,
	nextAt: number,
	sequence: number,
}

local function outline(parent: GuiObject, color: Color3): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1
	stroke.Parent = parent
	return stroke
end

local function round(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function label(parent: GuiObject, name: string, size: UDim2, position: UDim2, fontFace: Font, textSize: number, color: Color3): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.Size = size
	text.Position = position
	text.BackgroundTransparency = 1
	text.FontFace = fontFace
	text.TextSize = textSize
	text.TextColor3 = color
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.ZIndex = parent.ZIndex + 1
	text.Parent = parent
	return text
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

function SeasonUI.create(screenGui: ScreenGui)
	local ink = Color3.fromRGB(36, 43, 52)
	local frame = Instance.new("Frame")
	frame.Name = "SeasonalEvent"
	frame.AnchorPoint = Vector2.new(1, 1)
	frame.Position = UDim2.new(1, -18, 1, -16)
	frame.Size = UDim2.fromOffset(36, 36)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.ZIndex = 22
	frame.Parent = screenGui

	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local badge = Instance.new("TextButton")
	badge.Name = "SeasonBadge"
	badge.Size = UDim2.fromScale(1, 1)
	badge.Text = ""
	badge.BackgroundColor3 = Color3.fromRGB(41, 52, 63)
	badge.AutoButtonColor = false
	badge.Selectable = true
	badge.ZIndex = 23
	badge.Parent = frame
	round(badge, 8)
	local rim = outline(badge, Color3.fromRGB(204, 211, 217))
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Thickness = 1.4

	local glyph = label(badge, "SeasonIcon", UDim2.fromScale(1, 1), UDim2.fromOffset(0, -1), FontTheme.Heavy, 25, Color3.new(1, 1, 1))
	glyph.TextXAlignment = Enum.TextXAlignment.Center
	local moon = Instance.new("Frame")
	moon.Name = "CrimsonMoon"
	moon.Position = UDim2.fromOffset(8, 8)
	moon.Size = UDim2.fromOffset(20, 20)
	moon.BorderSizePixel = 0
	moon.ZIndex = 24
	moon.Visible = false
	moon.Parent = badge
	round(moon, 10)
	local moonShadow = Instance.new("Frame")
	moonShadow.Position = UDim2.fromOffset(8, 0)
	moonShadow.Size = UDim2.fromOffset(12, 12)
	moonShadow.BackgroundColor3 = Color3.fromRGB(73, 43, 57)
	moonShadow.BorderSizePixel = 0
	moonShadow.ZIndex = 25
	moonShadow.Parent = moon
	round(moonShadow, 6)

	local liveDot = Instance.new("Frame")
	liveDot.Name = "ActiveDot"
	liveDot.AnchorPoint = Vector2.new(1, 0)
	liveDot.Position = UDim2.new(1, 2, 0, -2)
	liveDot.Size = UDim2.fromOffset(8, 8)
	liveDot.BorderSizePixel = 0
	liveDot.ZIndex = 26
	liveDot.Visible = false
	liveDot.Parent = badge
	round(liveDot, 4)
	outline(liveDot, ink)

	local tip = Instance.new("Frame")
	tip.Name = "SeasonTooltip"
	tip.AnchorPoint = Vector2.new(1, 1)
	tip.Position = UDim2.new(1, 0, 0, -9)
	tip.Size = UDim2.fromOffset(228, 111)
	tip.BackgroundColor3 = Color3.fromRGB(248, 246, 227)
	tip.BorderSizePixel = 0
	tip.ZIndex = 24
	tip.Visible = false
	tip.Parent = frame
	round(tip, 8)
	outline(tip, Color3.fromRGB(52, 66, 73))

	local title = label(tip, "Title", UDim2.new(1, -24, 0, 19), UDim2.fromOffset(12, 8), FontTheme.Heavy, 16, ink)
	local benefit = label(tip, "Benefit", UDim2.new(1, -24, 0, 16), UDim2.fromOffset(12, 30), FontTheme.ExtraBold, 12, ink)
	local description = label(tip, "Description", UDim2.new(1, -24, 0, 38), UDim2.fromOffset(12, 48), FontTheme.Bold, 11, ink)
	description.TextWrapped = true
	description.TextYAlignment = Enum.TextYAlignment.Top
	local clock = label(tip, "Countdown", UDim2.new(1, -24, 0, 15), UDim2.fromOffset(12, 89), FontTheme.Bold, 11, Color3.fromRGB(77, 90, 96))

	local state: SeasonState? = nil
	local activeKey: number? = nil
	local lastActiveId: string? = nil
	local renderedId: string? = nil
	local allowed = true
	local hovered = false
	local focused = false
	local pinned = false

	local function updateTip()
		tip.Visible = frame.Visible and (hovered or focused or pinned)
		badge.BackgroundColor3 = if tip.Visible then Color3.fromRGB(57, 71, 84) else Color3.fromRGB(41, 52, 63)
	end

	badge.MouseEnter:Connect(function()
		if UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch then
			hovered = true
			updateTip()
		end
	end)
	badge.MouseLeave:Connect(function()
		hovered = false
		updateTip()
	end)
	badge.SelectionGained:Connect(function()
		focused = true
		updateTip()
	end)
	badge.SelectionLost:Connect(function()
		focused = false
		updateTip()
	end)
	badge.Activated:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			hovered = false
		end
		pinned = not pinned
		updateTip()
	end)

	local dismiss = UserInputService.InputBegan:Connect(function(input)
		if not pinned then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			pinned = false
			updateTip()
		elseif input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			local point = Vector2.new(input.Position.X, input.Position.Y)
			local a, b = badge.AbsolutePosition, badge.AbsolutePosition + badge.AbsoluteSize
			if point.X < a.X or point.X > b.X or point.Y < a.Y or point.Y > b.Y then
				pinned = false
				updateTip()
			end
		end
	end)

	local function update()
		local snapshot = state
		if not snapshot then
			return
		end
		local now = workspace:GetServerTimeNow()
		local activeId = if now >= snapshot.startsAt and now < snapshot.endsAt then snapshot.active else nil
		local active = if activeId then Config.Events[activeId] else nil
		local id = if active then activeId else snapshot.nextId
		if not id then
			return
		end
		local season = Config.Events[id]
		if not season then
			return
		end

		local key = if active then snapshot.sequence else nil
		if key ~= activeKey then
			activeKey = key
			task.defer(Effects.apply, active)
			if active and activeId then
				lastActiveId = activeId
				SeasonAnnouncer.announceStart(activeId, active)
				local musicCfg = (active :: any).Music
				local targetKey = key
				task.spawn(function()
					local lp = Players.LocalPlayer
					local pg = lp and lp:FindFirstChild("PlayerGui")
					while SoundService:GetAttribute("GameEntered") ~= true and pg and pg:FindFirstChild("DropADrillLoadingScreen") ~= nil do
						if activeKey ~= targetKey then
							return
						end
						task.wait(0.06)
					end
					if activeKey ~= targetKey then
						return
					end
					AudioHelper.setSeasonMusic(
						if musicCfg then musicCfg.Id else nil,
						if musicCfg then (musicCfg.Name or active.Name) else active.Name,
						if musicCfg then (musicCfg.VolumeMult or 1.0) else 1.0,
						2.0
					)
				end)
			else
				if lastActiveId ~= nil then
					local endedId = lastActiveId
					local endedData = Config.Events[endedId]
					lastActiveId = nil
					SeasonAnnouncer.announceEnd(endedId, endedData)
					AudioHelper.setSeasonMusic(nil, nil, nil, 2.0)
				end
			end
		end
		if id ~= renderedId then
			renderedId = id
			local isMoon = season.Icon == "Moon"
			moon.Visible = isMoon
			moon.BackgroundColor3 = season.Accent
			glyph.Visible = not isMoon
			glyph.Text = season.Icon
			glyph.TextColor3 = season.Accent
			liveDot.BackgroundColor3 = season.Accent
			rim.Color = season.Accent
			title.Text = season.Name
			benefit.Text = season.Bonus
			benefit.TextColor3 = season.Accent:Lerp(ink, 0.68)
			description.Text = DETAILS[id] or ""
		end
		liveDot.Visible = active ~= nil
		local deadline = if active then snapshot.endsAt else snapshot.nextAt
		local timeText = (if active then "Ends in " else "Starts in ") .. formatTime(deadline - now)
		if clock.Text ~= timeText then
			clock.Text = timeText
		end
		if frame.Visible ~= allowed then
			frame.Visible = allowed
			updateTip()
		end
	end

	local function readState()
		local encoded = ReplicatedStorage:GetAttribute(Config.StateAttribute)
		if type(encoded) ~= "string" then
			return
		end
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, encoded)
		if ok and type(decoded) == "table" then
			state = decoded
			update()
		end
	end

	local signal = ReplicatedStorage:GetAttributeChangedSignal(Config.StateAttribute):Connect(readState)
	local elapsed = 0
	local ticker = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= 0.15 then
			elapsed = 0
			update()
		end
	end)
	frame.Destroying:Once(function()
		signal:Disconnect()
		ticker:Disconnect()
		dismiss:Disconnect()
		Effects.apply(nil)
		AudioHelper.setSeasonMusic(nil, nil, nil, 0.5)
	end)
	readState()

	return {
		setLayout = function(rightInset: number, bottomInset: number, hudScale: number)
			frame.Position = UDim2.new(1, -rightInset, 1, -bottomInset)
			scale.Scale = hudScale
		end,
		setVisible = function(visible: boolean)
			allowed = visible
			frame.Visible = visible and state ~= nil
			if not visible then
				hovered, focused, pinned = false, false, false
			end
			updateTip()
		end,
	}
end

return SeasonUI
