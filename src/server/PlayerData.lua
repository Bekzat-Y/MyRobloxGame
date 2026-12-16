-- ModuleScript: ServerScriptService > PlayerData
-- Данные игроков: монеты, улучшения, скины, мешок, площадка. Загрузка и сохранение (DataStore).
-- Другие скрипты берут данные через PlayerData.Get(player).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))

local STORE_NAME = "GhostHunters_v1" -- если поменять имя, у всех игроков начнётся прогресс с нуля
local AUTOSAVE_INTERVAL = 60
-- В Studio сохранение по умолчанию выключено: тест запускается сразу, без ожидания и предупреждений.
-- Чтобы проверить сохранение: включи Game Settings > Security > Enable Studio Access to API Services,
-- сохрани игру в Roblox и поставь true.
local USE_DATASTORE_IN_STUDIO = false
-- В Studio (без сохранения) игрок начинает с таким числом алмазов, чтобы можно было проверить покупки.
-- На настоящем сервере не действует. Поставь 0, чтобы выключить.
local STUDIO_TEST_DIAMONDS = 100
-- Что сохраняется между заходами (остальное живёт только в текущей сессии)
local PERSISTENT_KEYS = { "Money", "Upgrades", "Skins", "EquippedSkin", "Bag", "Pad", "NextId", "Receipts", "Sensitivity", "Index", "TutorialStep", "Diamonds" }

local store = DataStoreService:GetDataStore(STORE_NAME)

local PlayerData = {}
local profiles = {}

local function defaultPersistent()
	local upgrades = {}
	for _, up in ipairs(GhostConfig.Upgrades) do
		upgrades[up.Id] = 0
	end
	return {
		Money = 0,
		Upgrades = upgrades,
		Skins = { Classic = true },
		EquippedSkin = "Classic",
		Bag = {},      -- сущности в мешке
		Pad = {},      -- сущности на площадке (приносят монеты)
		NextId = 1,
		Sensitivity = 0, -- "Чувствительность": качается на манекене, открывает дальние зоны
		Index = {},      -- что уже поймано: ключи вида "Angel:Rare"
		Diamonds = 0,    -- алмазы: вторая валюта, добыть трудно
		TutorialStep = 1, -- на каком шаге обучения игрок (после последнего шага обучение закончено)
		Receipts = {}, -- номера обработанных покупок за Robux (защита от двойной выдачи)
	}
end

local function loadProfile(player: Player)
	local key = "Player_" .. player.UserId
	local skipStore = RunService:IsStudio() and not USE_DATASTORE_IN_STUDIO
	local ok, result = false, nil
	if not skipStore then
		for _ = 1, 3 do
			ok, result = pcall(function()
				return store:GetAsync(key)
			end)
			if ok then
				break
			end
			task.wait(1.5)
		end
	end

	local data = defaultPersistent()
	if ok and type(result) == "table" then
		for _, k in ipairs(PERSISTENT_KEYS) do
			if result[k] ~= nil then
				data[k] = result[k]
			end
		end
		-- Дополняем старое сохранение новыми улучшениями и скином по умолчанию
		for _, up in ipairs(GhostConfig.Upgrades) do
			if data.Upgrades[up.Id] == nil then
				data.Upgrades[up.Id] = 0
			end
		end
		data.Skins.Classic = true
	end

	if not ok and not skipStore then
		warn(("PlayerData: не удалось загрузить данные %s (%s). Сохранение для него отключено, чтобы не затереть прогресс. "
			.. "Для теста в Studio включи Game Settings > Security > Enable Studio Access to API Services и сохрани игру в Roblox.")
			:format(player.Name, tostring(result)))
	end

	-- Это не сохраняется, живёт только в сессии
	data.CanSave = ok
	data.Weapon = GhostConfig.DefaultWeapon
	data.Passes = {}          -- купленные привилегии (проверяются при входе)
	data.LuckBoostUntil = 0   -- до какого времени (os.time) действует зелье удачи
	data.IncomeBoostUntil = 0 -- до какого времени действует двойной доход
	if skipStore then
		data.Diamonds = STUDIO_TEST_DIAMONDS
	end
	return data
end

function PlayerData.Get(player: Player)
	return profiles[player]
end

-- Ждёт, пока данные игрока загрузятся (nil, если игрок вышел)
function PlayerData.Wait(player: Player)
	while player.Parent == Players and not profiles[player] do
		task.wait(0.1)
	end
	return profiles[player]
end

function PlayerData.Save(player: Player): boolean
	local data = profiles[player]
	if not data or not data.CanSave then
		return false
	end

	local snapshot = {}
	for _, k in ipairs(PERSISTENT_KEYS) do
		snapshot[k] = data[k]
	end

	local key = "Player_" .. player.UserId
	for _ = 1, 3 do
		local ok = pcall(function()
			store:SetAsync(key, snapshot)
		end)
		if ok then
			return true
		end
		task.wait(1.5)
	end
	warn("PlayerData: не удалось сохранить данные " .. player.Name)
	return false
end

-- ===== ХАРАКТЕРИСТИКИ (улучшения + привилегии + бусты) =====
function PlayerData.GetStats(player: Player)
	local data = profiles[player]
	if not data then
		return nil
	end
	local up = data.Upgrades

	local luck, incomeMult, extraBag = 1, 1, 0
	for _, pass in ipairs(GhostConfig.Passes) do
		if data.Passes[pass.Id] then
			luck *= pass.LuckMult or 1
			incomeMult *= pass.IncomeMult or 1
			extraBag += pass.ExtraBag or 0
		end
	end
	if os.time() < (data.LuckBoostUntil or 0) then
		local potion = GhostConfig.GetProduct("LuckPotion")
		luck *= (potion and potion.LuckMult) or 1
	end

	if os.time() < (data.IncomeBoostUntil or 0) then
		local boost = GhostConfig.GetProduct("CoinBoost")
		incomeMult *= (boost and boost.IncomeMult) or 1
	end

	-- Во время события удача растёт у всех (EventService ставит атрибут)
	local eventLuck = workspace:GetAttribute("EventLuck")
	if eventLuck then
		luck *= eventLuck
	end

	return {
		Damage = GhostConfig.UpgradeValue("Damage", up.Damage or 0),
		Range = GhostConfig.UpgradeValue("Range", up.Range or 0),
		BreakAngle = GhostConfig.UpgradeValue("Grip", up.Grip or 0),
		BagCapacity = math.floor(GhostConfig.UpgradeValue("Bag", up.Bag or 0) + extraBag),
		PadSlots = math.floor(GhostConfig.UpgradeValue("Pad", up.Pad or 0)),
		IncomeMult = incomeMult,
		Luck = luck,
	}
end

-- Сколько монет в секунду приносит всё, что стоит на площадке
function PlayerData.GetIncomePerSec(player: Player): number
	local data = profiles[player]
	if not data then
		return 0
	end
	local total = 0
	for _, entry in ipairs(data.Pad) do
		total += entry.Income
	end
	return total * PlayerData.GetStats(player).IncomeMult
end

-- Выкладываем нужные клиенту числа в атрибуты игрока (они сами передаются на клиент)
function PlayerData.Publish(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	local stats = PlayerData.GetStats(player)
	player:SetAttribute("Money", data.Money)
	player:SetAttribute("IncomePerSec", PlayerData.GetIncomePerSec(player))
	player:SetAttribute("Range", stats.Range)
	player:SetAttribute("BreakAngle", stats.BreakAngle)
	player:SetAttribute("Skin", data.EquippedSkin)
	player:SetAttribute("Sensitivity", data.Sensitivity)
	player:SetAttribute("TutorialStep", data.TutorialStep)
	player:SetAttribute("Diamonds", data.Diamonds)
end

-- ===== СКИНЫ =====
function PlayerData.ApplySkin(tool: Tool, skinId: string)
	local skin = GhostConfig.GetSkin(skinId) or GhostConfig.GetSkin("Classic")
	local handle = tool:FindFirstChild("Handle")
	local lens = tool:FindFirstChild("Lens")

	if handle and handle:IsA("BasePart") then
		handle.Color = skin.BodyColor
		handle.Material = skin.BodyMaterial
		local light = handle:FindFirstChildOfClass("SpotLight")
		if light then
			light.Color = skin.LensColor
		end
	end
	if lens and lens:IsA("BasePart") then
		lens.Color = skin.LensColor
	end
end

-- Надеть скин: запоминаем и сразу перекрашиваем фонарь в руке и в мешке
function PlayerData.EquipSkin(player: Player, skinId: string)
	local data = profiles[player]
	if not data then
		return
	end
	data.EquippedSkin = skinId
	player:SetAttribute("Skin", skinId)

	for _, container in ipairs({ player.Character, player:FindFirstChild("Backpack") }) do
		if container then
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("Tool") and child:GetAttribute("WeaponName") then
					PlayerData.ApplySkin(child, skinId)
				end
			end
		end
	end
end

-- ===== ЗАГРУЗКА И СОХРАНЕНИЕ =====
local function onPlayerAdded(player: Player)
	task.spawn(function()
		local data = loadProfile(player)
		if player.Parent ~= Players then
			return
		end
		profiles[player] = data
		PlayerData.Publish(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	PlayerData.Save(player)
	profiles[player] = nil
end)

-- Автосохранение
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(PlayerData.Save, player)
		end
	end
end)

-- Сохранение при выключении сервера
game:BindToClose(function()
	local pending = 0
	for _, player in ipairs(Players:GetPlayers()) do
		pending += 1
		task.spawn(function()
			PlayerData.Save(player)
			pending -= 1
		end)
	end
	local startTime = os.clock()
	while pending > 0 and os.clock() - startTime < 25 do
		task.wait(0.1)
	end
end)

return PlayerData
