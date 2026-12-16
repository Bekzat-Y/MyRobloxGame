-- Script (обычный Script): ServerScriptService > TutorialService  (в проекте Rojo: src/server/TutorialService.server.lua)
-- Ведёт игрока по шагам обучения (GhostConfig.Tutorial). Сервер сам проверяет, выполнен ли шаг,
-- и выдаёт награду. Шаг сохраняется: вернувшийся игрок продолжает с того же места.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

local steps = GhostConfig.Tutorial

-- Каналы связи (создаём сами, если ещё нет)
local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end

local function getRemote(name: string): RemoteEvent
	local remote = remotes:FindFirstChild(name)
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remotes
	end
	return remote
end

local notifyRemote = getRemote("Notify")
local skipRemote = getRemote("TutorialSkip") -- клиент -> сервер: "пропустить обучение"

-- Когда шаг считается выполненным (по Id шага из конфига)
local CONDITIONS = {
	Catch = function(data)
		return next(data.Index) ~= nil or #data.Bag > 0 or #data.Pad > 0
	end,
	Release = function(data)
		return #data.Pad > 0
	end,
	Upgrade = function(data)
		for _, level in pairs(data.Upgrades) do
			if level > 0 then
				return true
			end
		end
		return false
	end,
	Train = function(data)
		return (data.Sensitivity or 0) >= 20
	end,
}

-- Продвигает игрока по шагам, пока текущий выполнен. Возвращает список полученных наград.
local function advance(player: Player, data)
	local rewards = {}
	while data.TutorialStep <= #steps do
		local step = steps[data.TutorialStep]
		local condition = CONDITIONS[step.Id]
		if not condition or not condition(data) then
			break
		end
		data.Money += step.Reward
		local gems = step.Diamonds or 0
		data.Diamonds += gems
		table.insert(rewards, { Title = step.Title, Reward = step.Reward, Diamonds = gems })
		data.TutorialStep += 1
	end
	return rewards
end

local function check(player: Player)
	local data = PlayerData.Get(player)
	if not data or data.TutorialStep > #steps then
		return
	end

	local rewards = advance(player, data)
	if #rewards > 0 then
		PlayerData.Publish(player)
		for _, entry in ipairs(rewards) do
			local text = ("Задание выполнено: %s! +%d монет"):format(entry.Title, entry.Reward)
			if entry.Diamonds > 0 then
				text ..= (", +%d ◆"):format(entry.Diamonds)
			end
			notifyRemote:FireClient(player, text, "good")
		end
		if data.TutorialStep > #steps then
			notifyRemote:FireClient(player, "Обучение пройдено! Теперь копи Чувствительность и открывай новые зоны.", "good")
		end
	end
end

skipRemote.OnServerEvent:Connect(function(player)
	local data = PlayerData.Get(player)
	if data and data.TutorialStep <= #steps then
		data.TutorialStep = #steps + 1 -- награды за пропущенные шаги не выдаются
		PlayerData.Publish(player)
	end
end)

while true do
	for _, player in ipairs(Players:GetPlayers()) do
		check(player)
	end
	task.wait(1)
end
