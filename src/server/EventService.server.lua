-- Script (обычный Script): ServerScriptService > EventService
-- Расписание событий (например, "Метель"). Время считается по серверным часам,
-- поэтому событие начинается одновременно на всех серверах.
-- Клиенты видят результат через атрибуты Workspace (ActiveEvent, NextEvent и т.д.).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end
local notifyRemote = remotes:FindFirstChild("Notify")
if not notifyRemote then
	notifyRemote = Instance.new("RemoteEvent")
	notifyRemote.Name = "Notify"
	notifyRemote.Parent = remotes
end

local lastActiveId: string? = nil
local firstRun = true

while true do
	local now = workspace:GetServerTimeNow()

	local active, endsAt = nil, nil
	local nextEvent, nextAt = nil, nil

	for _, event in ipairs(GhostConfig.Events) do
		local phase = now % event.Interval
		if phase < event.Duration then
			if not active then
				active = event
				endsAt = now - phase + event.Duration
			end
		else
			local startsAt = now - phase + event.Interval
			if not nextAt or startsAt < nextAt then
				nextEvent = event
				nextAt = startsAt
			end
		end
	end

	workspace:SetAttribute("ActiveEvent", if active then active.Id else nil)
	workspace:SetAttribute("ActiveEventEndsAt", endsAt)
	workspace:SetAttribute("NextEvent", if nextEvent then nextEvent.Id else nil)
	workspace:SetAttribute("NextEventAt", nextAt)
	workspace:SetAttribute("EventLuck", if active then active.LuckMult else nil)

	local activeId = if active then active.Id else nil
	if activeId ~= lastActiveId then
		if active and not firstRun then
			notifyRemote:FireAllClients(("Началось событие: %s! Удача x%s, открыта особая зона."):format(
				active.DisplayName, tostring(active.LuckMult or 1)), "good")
		end
		lastActiveId = activeId
	end
	firstRun = false

	task.wait(1)
end
