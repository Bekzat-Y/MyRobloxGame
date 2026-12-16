-- Script (обычный Script): ServerScriptService > ShopService
-- Экономика и магазин: доход с площадки каждую секунду, улучшения фонаря за монеты,
-- платные товары за Robux (привилегии, пачки монет, зелья) и скины фонаря.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

-- ===== НАСТРОЙКИ =====
-- В Studio покупки за Robux выдаются БЕСПЛАТНО, чтобы можно было всё проверить.
-- В настоящей игре (не в Studio) это автоматически отключается, и работают настоящие покупки.
local FREE_TEST_PURCHASES = true
local ACTION_COOLDOWN = 0.15
-- =====================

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

local shopAction = getRemote("ShopAction")   -- клиент -> сервер: "хочу купить / надеть"
local shopUpdate = getRemote("ShopUpdate")   -- сервер -> клиент: что куплено
local notifyRemote = getRemote("Notify")

local syncBagEvent = ServerStorage:WaitForChild("SyncBagEvent") -- создаёт CatchService

-- kind: nil = обычное (красное), "good" = зелёное, "gem" = голубое (алмазы)
local function notify(player: Player, text: string, kind: string?)
	notifyRemote:FireClient(player, text, kind)
end

-- Списать алмазы. Возвращает true, если хватило.
local function spendDiamonds(player: Player, data, amount: number): boolean
	if data.Diamonds < amount then
		notify(player, "Не хватает алмазов!")
		return false
	end
	data.Diamonds -= amount
	return true
end

-- Отправляем клиенту, что у него куплено
local function pushShop(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end

	local skins, passes = {}, {}
	for id in pairs(data.Skins) do
		skins[id] = true
	end
	for id, owned in pairs(data.Passes) do
		passes[id] = owned
	end

	shopUpdate:FireClient(player, {
		Upgrades = data.Upgrades,
		Passes = passes,
		Skins = skins,
		Equipped = data.EquippedSkin,
		LuckLeft = math.max(0, (data.LuckBoostUntil or 0) - os.time()),
		IncomeLeft = math.max(0, (data.IncomeBoostUntil or 0) - os.time()),
	})
end

-- После любой покупки обновляем всё, что от неё зависит
local function refresh(player: Player)
	PlayerData.Publish(player)
	syncBagEvent:Fire(player)
	pushShop(player)
end

-- ===== ВЫДАЧА ТОВАРОВ =====
-- kind: "Pass" | "Product" | "Skin"
local function grantItem(player: Player, kind: string, itemId: string): boolean
	local data = PlayerData.Get(player)
	if not data then
		return false
	end

	if kind == "Pass" then
		local pass = GhostConfig.GetPass(itemId)
		if not pass then
			return false
		end
		data.Passes[itemId] = true
		notify(player, "Куплено: " .. pass.DisplayName, "good")

	elseif kind == "Product" then
		local product = GhostConfig.GetProduct(itemId)
		if not product then
			return false
		end
		if product.Kind == "Coins" then
			local amount = math.max(product.MinCoins, PlayerData.GetIncomePerSec(player) * 60 * product.Minutes)
			data.Money += math.floor(amount)
			notify(player, ("Получено %d монет!"):format(math.floor(amount)), "good")
		elseif product.Kind == "Luck" then
			data.LuckBoostUntil = math.max(os.time(), data.LuckBoostUntil or 0) + product.Minutes * 60
			notify(player, ("Зелье удачи x%d активно %d мин!"):format(product.LuckMult, product.Minutes), "good")
		elseif product.Kind == "Income" then
			data.IncomeBoostUntil = math.max(os.time(), data.IncomeBoostUntil or 0) + product.Minutes * 60
			notify(player, ("Доход x%d на %d мин!"):format(product.IncomeMult, product.Minutes), "good")
		elseif product.Kind == "Diamonds" then
			data.Diamonds += product.Amount
			notify(player, ("Получено %d ◆"):format(product.Amount), "gem")
		end

	elseif kind == "Skin" then
		local skin = GhostConfig.GetSkin(itemId)
		if not skin then
			return false
		end
		data.Skins[itemId] = true
		PlayerData.EquipSkin(player, itemId)
		notify(player, "Скин получен: " .. skin.DisplayName, "good")
	end

	refresh(player)
	return true
end

-- Запрос покупки за Robux
local function purchaseWithRobux(player: Player, kind: string, item)
	if FREE_TEST_PURCHASES and RunService:IsStudio() then
		grantItem(player, kind, item.Id)
		return
	end

	local robloxId = if kind == "Pass" then item.PassId else item.ProductId
	if not robloxId or robloxId == 0 then
		notify(player, "Этот товар ещё не настроен: впиши его ID из Creator Dashboard в GhostConfig.")
		return
	end

	if kind == "Pass" then
		MarketplaceService:PromptGamePassPurchase(player, robloxId)
	else
		MarketplaceService:PromptProductPurchase(player, robloxId)
	end
end

-- Привилегию купили через окно Roblox
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
	if not wasPurchased then
		return
	end
	for _, pass in ipairs(GhostConfig.Passes) do
		if pass.PassId == passId then
			grantItem(player, "Pass", pass.Id)
		end
	end
end)

-- Таблица "ID разового товара в Roblox" -> что это у нас (пачка, зелье, скин)
local productLookup = {}
for _, product in ipairs(GhostConfig.Products) do
	if product.ProductId ~= 0 then
		productLookup[product.ProductId] = { Kind = "Product", Id = product.Id }
	end
end
for _, skin in ipairs(GhostConfig.Skins) do
	if skin.ProductId and skin.ProductId ~= 0 then
		productLookup[skin.ProductId] = { Kind = "Skin", Id = skin.Id }
	end
end

-- Roblox вызывает это после оплаты разового товара. Выдаём товар и сохраняем.
MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = PlayerData.Wait(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local purchaseId = tostring(receiptInfo.PurchaseId)
	if table.find(data.Receipts, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- уже выдавали
	end

	local target = productLookup[receiptInfo.ProductId]
	if not target then
		warn("ShopService: неизвестный товар " .. tostring(receiptInfo.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if not grantItem(player, target.Kind, target.Id) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	table.insert(data.Receipts, purchaseId)
	if #data.Receipts > 100 then
		table.remove(data.Receipts, 1)
	end
	PlayerData.Save(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- ===== ДЕЙСТВИЯ ИЗ МАГАЗИНА =====
local lastAction = {}

shopAction.OnServerEvent:Connect(function(player, action, id)
	if typeof(action) ~= "string" then
		return
	end
	local data = PlayerData.Get(player)
	if not data then
		return
	end

	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < ACTION_COOLDOWN then
		return
	end
	lastAction[player] = now

	if action == "Request" then
		pushShop(player)
		return
	end
	if typeof(id) ~= "string" then
		return
	end

	if action == "Upgrade" then
		local upgrade = GhostConfig.GetUpgrade(id)
		if not upgrade then
			return
		end
		local level = data.Upgrades[id] or 0
		if level >= upgrade.MaxLevel then
			notify(player, "Максимальный уровень!")
			return
		end
		local cost = GhostConfig.UpgradeCost(upgrade, level)
		if data.Money < cost then
			notify(player, "Не хватает монет!")
			return
		end
		data.Money -= cost
		data.Upgrades[id] = level + 1
		refresh(player)

	elseif action == "BuyPass" then
		local pass = GhostConfig.GetPass(id)
		if not pass or data.Passes[id] then
			return
		end
		purchaseWithRobux(player, "Pass", pass)

	elseif action == "BuyProduct" then
		local product = GhostConfig.GetProduct(id)
		if product then
			purchaseWithRobux(player, "Product", product)
		end

	elseif action == "BuySkin" then
		local skin = GhostConfig.GetSkin(id)
		if not skin or data.Skins[id] then
			return
		end
		if skin.Currency == "coins" then
			if data.Money < skin.Price then
				notify(player, "Не хватает монет!")
				return
			end
			data.Money -= skin.Price
			grantItem(player, "Skin", id)
		elseif skin.Currency == "robux" then
			purchaseWithRobux(player, "Skin", skin)
		elseif skin.Currency == "diamonds" then
			if spendDiamonds(player, data, skin.Price) then
				grantItem(player, "Skin", id)
			end
		end

	-- ===== ПОКУПКИ ЗА АЛМАЗЫ =====
	elseif action == "UpgradeDiamonds" then
		local upgrade = GhostConfig.GetUpgrade(id)
		if not upgrade then
			return
		end
		local level = data.Upgrades[id] or 0
		if level >= upgrade.MaxLevel then
			notify(player, "Максимальный уровень!")
			return
		end
		if spendDiamonds(player, data, GhostConfig.UpgradeDiamondCost(upgrade, level)) then
			data.Upgrades[id] = level + 1
			refresh(player)
		end

	elseif action == "BuySkinDiamonds" then
		local skin = GhostConfig.GetSkin(id)
		if not skin or data.Skins[id] or not skin.DiamondPrice then
			return
		end
		if spendDiamonds(player, data, skin.DiamondPrice) then
			grantItem(player, "Skin", id)
		end

	elseif action == "BuyProductDiamonds" then
		local product = GhostConfig.GetProduct(id)
		if not product or not product.DiamondPrice then
			return
		end
		if spendDiamonds(player, data, product.DiamondPrice) then
			grantItem(player, "Product", id)
		end

	elseif action == "EquipSkin" then
		if data.Skins[id] then
			PlayerData.EquipSkin(player, id)
			refresh(player)
		end
	end
end)

-- ===== ИГРОКИ =====
-- При входе проверяем, какие привилегии у игрока уже куплены
local function onPlayerAdded(player: Player)
	task.spawn(function()
		local data = PlayerData.Wait(player)
		if not data then
			return
		end

		for _, pass in ipairs(GhostConfig.Passes) do
			if pass.PassId ~= 0 then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.PassId)
				end)
				if ok and owns then
					data.Passes[pass.Id] = true
				end
			end
		end

		refresh(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	lastAction[player] = nil
end)

-- ===== ДОХОД: каждую секунду сущности на площадке приносят монеты =====
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in ipairs(Players:GetPlayers()) do
			local data = PlayerData.Get(player)
			if data then
				data.Money += PlayerData.GetIncomePerSec(player)
				PlayerData.Publish(player)
			end
		end
	end
end)
