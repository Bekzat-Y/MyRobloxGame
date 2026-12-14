-- LocalScript: StarterPlayer > StarterPlayerScripts > EventClient
-- Таймер события в правом нижнем углу: "МЕТЕЛЬ через 24:55" или "МЕТЕЛЬ идёт! ещё 04:10".
-- Данные приходят от EventService через атрибуты Workspace.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screen = Instance.new("ScreenGui")
screen.Name = "EventGui"
screen.ResetOnSpawn = false
screen.Parent = playerGui

local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(1, 1)
label.Position = UDim2.new(1, -14, 1, -14)
label.Size = UDim2.fromOffset(340, 34)
label.BackgroundTransparency = 1
label.Font = Enum.Font.FredokaOne
label.TextSize = 24
label.TextXAlignment = Enum.TextXAlignment.Right
label.TextColor3 = Color3.fromRGB(150, 210, 255)
label.TextStrokeTransparency = 0
label.Text = ""
label.Parent = screen

local function findEvent(id: string?)
	for _, event in ipairs(GhostConfig.Events) do
		if event.Id == id then
			return event
		end
	end
	return nil
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return ("%02d:%02d"):format(seconds // 60, seconds % 60)
end

local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator < 0.25 then
		return
	end
	accumulator = 0

	local now = workspace:GetServerTimeNow()
	local activeId = workspace:GetAttribute("ActiveEvent")
	local nextId = workspace:GetAttribute("NextEvent")

	if activeId then
		local event = findEvent(activeId)
		local endsAt = workspace:GetAttribute("ActiveEventEndsAt") or now
		label.TextColor3 = Color3.fromRGB(120, 255, 160)
		label.Text = ("%s идёт! ещё %s"):format((event and event.DisplayName or "Событие"), formatTime(endsAt - now))
	elseif nextId then
		local event = findEvent(nextId)
		local startsAt = workspace:GetAttribute("NextEventAt") or now
		label.TextColor3 = Color3.fromRGB(150, 210, 255)
		label.Text = ("%s через %s"):format((event and event.DisplayName or "Событие"), formatTime(startsAt - now))
	else
		label.Text = ""
	end
end)
