local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.SeasonConfig)

local SeasonService = {}
local defaults = table.freeze({cash = 1, yield = 1, luck = 1, rare = 1})
local rng = Random.new()
local nextId
local activeId
local startsAt = 0
local endsAt = 0
local nextAt = 0
local sequence = 0
local timer
local started = false
local cashWindows = {}

local function now()
	return workspace:GetServerTimeNow()
end

local function choose(exclude)
	local total = 0
	for _, id in Config.Order do
		if id ~= exclude then total += math.max(0, Config.Events[id].Weight) end
	end
	local roll = rng:NextNumber() * total
	for _, id in Config.Order do
		local weight = math.max(0, Config.Events[id].Weight)
		if id ~= exclude and weight > 0 then
			roll -= weight
			if roll <= 0 then return id end
		end
	end
	for _, id in Config.Order do
		if id ~= exclude and Config.Events[id].Weight > 0 then return id end
	end
	return exclude
end

local function snapshot()
	return {active = activeId or "", nextId = nextId, startsAt = startsAt, endsAt = endsAt, nextAt = nextAt, sequence = sequence}
end

local function publish()
	ReplicatedStorage:SetAttribute(Config.StateAttribute, HttpService:JSONEncode(snapshot()))
end

local function finish(at)
	local last = cashWindows[#cashWindows]
	if last and last.start == startsAt then last.finish = math.min(last.finish, at) end
	activeId = nil
end

local function begin(id, at, durationOverride)
	if activeId then finish(at) end
	local duration = if type(durationOverride) == "number" and durationOverride > 0
		then math.clamp(math.floor(durationOverride + 0.5), 15, 7200)
		else Config.Duration
	activeId = id
	startsAt = at
	endsAt = at + duration
	nextAt = math.max(at + Config.RotationInterval, endsAt + 30)
	nextId = choose(id)
	sequence += 1
	local cash = Config.Events[id].Multipliers.cash or 1
	if cash ~= 1 then
		table.insert(cashWindows, {start = at, finish = endsAt, multiplier = cash})
	end
	return duration
end

local function advance(at)
	if not started then return end
	local changed = false
	if activeId and at >= endsAt then
		finish(endsAt)
		changed = true
	end
	while at >= nextAt do
		begin(nextId, nextAt)
		if at >= endsAt then finish(endsAt) end
		changed = true
	end
	if changed then publish() end
end

local function schedule()
	local deadline = if activeId then endsAt else nextAt
	timer = task.delay(math.max(0.01, deadline - now()), function()
		timer = nil
		advance(now())
		schedule()
	end)
end

local function publishAndReschedule()
	if timer then task.cancel(timer) end
	publish()
	schedule()
end

local function formatDuration(seconds: number): string
	local s = math.max(0, math.floor(seconds + 0.5))
	local m = math.floor(s / 60)
	local rem = s % 60
	if m > 0 and rem > 0 then
		return string.format("%dm %ds", m, rem)
	elseif m > 0 then
		return string.format("%dm", m)
	end
	return string.format("%ds", rem)
end

function SeasonService.startNow(id: string, durationSec: number?): (boolean, string)
	local event = Config.Events[id]
	if not started or not event then
		return false, "Season unavailable."
	end

	local at = now()
	advance(at)
	local actualDur = begin(id, at, durationSec)
	publishAndReschedule()
	return true, string.format("%s started for %s!", event.Name, formatDuration(actualDur))
end

function SeasonService.stopNow(): (boolean, string)
	if not started then
		return false, "Season system unavailable."
	end
	local at = now()
	advance(at)
	if not activeId then
		return false, "No season is currently active."
	end
	local prevName = (Config.Events[activeId] and Config.Events[activeId].Name) or activeId
	finish(at)
	publishAndReschedule()
	return true, prevName .. " ended."
end

function SeasonService.getMultipliers()
	advance(now())
	local mult = activeId and Config.Events[activeId].Multipliers or defaults
	return {cash = mult.cash or 1, yield = mult.yield or 1, luck = mult.luck or 1, rare = mult.rare or 1}
end

function SeasonService.getCashWeightedSeconds(step)
	local at = now()
	advance(at)
	local from = at - step
	local result = step
	for i = #cashWindows, 1, -1 do
		local window = cashWindows[i]
		if window.finish <= from then
			table.remove(cashWindows, i)
		else
			local overlap = math.max(0, math.min(window.finish, at) - math.max(window.start, from))
			result += overlap * (window.multiplier - 1)
		end
	end
	return result
end

function SeasonService.start()
	if started then return end
	assert(Config.Duration > 0 and Config.Duration < Config.RotationInterval, "Invalid seasonal event timing")
	local enabled = 0
	for _, id in Config.Order do
		if Config.Events[id].Weight > 0 then enabled += 1 end
	end
	assert(enabled >= 2, "Enable at least two seasons to rotate without repeats")
	started = true
	nextId = choose(nil)
	nextAt = now() + Config.RotationInterval
	publish()
	schedule()

	if RunService:IsStudio() then
		local controls = Instance.new("BindableFunction")
		controls.Name = "SeasonStudio"
		controls.OnInvoke = function(command, id)
			local at = now()
			advance(at)
			if command == "Start" and type(id) == "string" and Config.Events[id] then
				SeasonService.startNow(id)
			elseif command == "Skip" then
				SeasonService.startNow(nextId)
			elseif command == "End" or command == "Restore" then
				if activeId then finish(at) end
				publishAndReschedule()
			elseif command ~= "Status" then
				return nil, "Use Start <eventId>, Skip, End, Restore, or Status"
			end
			return snapshot(), SeasonService.getMultipliers()
		end
		controls.Parent = game:GetService("ServerStorage")
	end
end

return SeasonService
