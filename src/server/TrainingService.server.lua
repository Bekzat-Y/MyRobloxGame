-- Script (обычный Script): ServerScriptService > TrainingService
-- Тренировочный манекен: подходишь, жмёшь E, и каждый клик качает Чувствительность.
-- Чувствительность открывает дальние зоны (ангелы и демоны), как "Дальность" в твоём примере.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

local cfg = GhostConfig.Training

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

local trainingHit = getRemote("TrainingHit")    -- клиент -> сервер: один удар по манекену
local trainingExit = getRemote("TrainingExit")  -- клиент -> сервер: "хочу уйти"
local notifyRemote = getRemote("Notify")

-- Манекен: модель или просто деталь с именем из конфига (создаёт WorldSetup, если его нет)
local dummy = workspace:WaitForChild(cfg.DummyName)

local function findAnchor(): BasePart?
	if dummy:IsA("BasePart") then
		return dummy
	end
	if dummy:IsA("Model") and dummy.PrimaryPart then
		return dummy.PrimaryPart
	end
	return dummy:FindFirstChildWhichIsA("BasePart", true)
end

local anchor = findAnchor()
if not anchor then
	warn("TrainingService: у манекена нет ни одной детали")
	return
end

local prompt = anchor:FindFirstChildOfClass("ProximityPrompt")
if not prompt then
	prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Тренироваться"
	prompt.ObjectText = "Манекен"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
end

-- ===== ВХОД И ВЫХОД =====
local function exitTraining(player: Player)
	local data = PlayerData.Get(player)
	if not data or not data.Training then
		return
	end
	local saved = data.Training
	data.Training = nil
	player:SetAttribute("Training", false)

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = saved.WalkSpeed
		humanoid.JumpPower = saved.JumpPower
		humanoid.JumpHeight = saved.JumpHeight
		-- Возвращаем фонарь в руку
		local backpack = player:FindFirstChild("Backpack")
		local tool = backpack and backpack:FindFirstChildWhichIsA("Tool")
		if tool then
			humanoid:EquipTool(tool)
		end
	end
end

local function enterTraining(player: Player)
	local data = PlayerData.Get(player)
	if not data or data.Training then
		return
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end

	data.Training = {
		WalkSpeed = humanoid.WalkSpeed,
		JumpPower = humanoid.JumpPower,
		JumpHeight = humanoid.JumpHeight,
		LastHit = 0,
	}

	humanoid:UnequipTools()
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0

	-- Поворачиваем лицом к манекену
	local lookAt = Vector3.new(anchor.Position.X, root.Position.Y, anchor.Position.Z)
	if (lookAt - root.Position).Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(root.Position, lookAt)
	end

	player:SetAttribute("Training", true)
end

prompt.Triggered:Connect(enterTraining)
trainingExit.OnServerEvent:Connect(exitTraining)

-- При возрождении режим тренировки сбрасывается
local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function()
		local data = PlayerData.Get(player)
		if data then
			data.Training = nil
		end
		player:SetAttribute("Training", false)
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

-- ===== УДАР ПО МАНЕКЕНУ =====
trainingHit.OnServerEvent:Connect(function(player)
	local data = PlayerData.Get(player)
	if not data or not data.Training then
		return
	end

	local now = os.clock()
	if now - data.Training.LastHit < 1 / cfg.MaxHitsPerSecond then
		return
	end
	data.Training.LastHit = now

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - anchor.Position).Magnitude > cfg.MaxDistance then
		exitTraining(player)
		return
	end

	local before = data.Sensitivity or 0
	data.Sensitivity = before + cfg.GainPerHit
	PlayerData.Publish(player)

	-- Сообщаем, когда открылась новая зона
	for _, zone in pairs(GhostConfig.Zones) do
		local needed = zone.RequiredSensitivity or 0
		if needed > 0 and before < needed and data.Sensitivity >= needed then
			notifyRemote:FireClient(player, "Открыта зона: " .. (zone.DisplayName or "?") .. "!", "good")
		end
	end
end)
