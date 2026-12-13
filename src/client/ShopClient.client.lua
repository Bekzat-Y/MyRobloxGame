-- LocalScript: StarterPlayer > StarterPlayerScripts > ShopClient
-- Деньги на экране (внизу слева) и магазин с тремя вкладками:
--   "Улучшения" (за монеты), "Платное" (за Robux), "Скины" (за монеты или Robux).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local shopAction = remotes:WaitForChild("ShopAction")
local shopUpdate = remotes:WaitForChild("ShopUpdate")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- То, что сервер присылает о покупках
local state = { Upgrades = {}, Passes = {}, Skins = { Classic = true }, Equipped = "Classic", LuckLeft = 0 }
local currentTab = "Upgrades"

-- ===== Вспомогательное =====
local function formatNumber(n: number): string
	local units = { "", "K", "M", "B", "T", "Qa" }
	local i = 1
	while n >= 1000 and i < #units do
		n /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(math.floor(n))
	end
	return ("%.1f%s"):format(n, units[i])
end

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local GREEN = Color3.fromRGB(60, 160, 90)
local ROBUX_GREEN = Color3.fromRGB(0, 150, 80)
local GRAY = Color3.fromRGB(90, 95, 115)
local BLUE = Color3.fromRGB(45, 70, 130)

-- ===== Интерфейс =====
local screen = Instance.new("ScreenGui")
screen.Name = "ShopGui"
screen.ResetOnSpawn = false
screen.Parent = playerGui

-- Деньги внизу слева
local moneyLabel = Instance.new("TextLabel")
moneyLabel.Position = UDim2.new(0, 14, 1, -92)
moneyLabel.Size = UDim2.fromOffset(260, 44)
moneyLabel.BackgroundTransparency = 1
moneyLabel.Font = Enum.Font.FredokaOne
moneyLabel.TextSize = 36
moneyLabel.TextXAlignment = Enum.TextXAlignment.Left
moneyLabel.TextColor3 = Color3.fromRGB(110, 235, 110)
moneyLabel.TextStrokeTransparency = 0
moneyLabel.Text = "$0"
moneyLabel.Parent = screen

local incomeLabel = Instance.new("TextLabel")
incomeLabel.Position = UDim2.new(0, 14, 1, -48)
incomeLabel.Size = UDim2.fromOffset(260, 28)
incomeLabel.BackgroundTransparency = 1
incomeLabel.Font = Enum.Font.FredokaOne
incomeLabel.TextSize = 22
incomeLabel.TextXAlignment = Enum.TextXAlignment.Left
incomeLabel.TextColor3 = Color3.fromRGB(255, 230, 120)
incomeLabel.TextStrokeTransparency = 0
incomeLabel.Text = "+0/сек"
incomeLabel.Parent = screen

-- Кнопка магазина (слева, над кнопкой мешка)
local openButton = Instance.new("TextButton")
openButton.Size = UDim2.fromOffset(130, 52)
openButton.Position = UDim2.new(0, 12, 0.5, -90)
openButton.BackgroundColor3 = Color3.fromRGB(190, 60, 80)
openButton.Font = Enum.Font.FredokaOne
openButton.TextSize = 22
openButton.TextColor3 = Color3.new(1, 1, 1)
openButton.Text = "Магазин"
openButton.Parent = screen
addCorner(openButton, 10)

-- Панель магазина
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(520, 500)
panel.BackgroundColor3 = Color3.fromRGB(25, 28, 45)
panel.Visible = false
panel.Parent = screen
addCorner(panel, 14)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -60, 0, 40)
title.Position = UDim2.fromOffset(16, 8)
title.BackgroundTransparency = 1
title.Font = Enum.Font.FredokaOne
title.TextSize = 28
title.TextColor3 = Color3.new(1, 1, 1)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Магазин"
title.Parent = panel

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(36, 36)
closeButton.Position = UDim2.new(1, -46, 0, 10)
closeButton.BackgroundColor3 = Color3.fromRGB(190, 60, 60)
closeButton.Font = Enum.Font.FredokaOne
closeButton.TextSize = 20
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.Text = "X"
closeButton.Parent = panel
addCorner(closeButton, 8)

-- Вкладки
local TABS = {
	{ Id = "Upgrades", Text = "Улучшения" },
	{ Id = "Paid", Text = "Платное" },
	{ Id = "Skins", Text = "Скины" },
}
local tabButtons = {}

for i, tab in ipairs(TABS) do
	local button = Instance.new("TextButton")
	button.Size = UDim2.fromOffset(156, 36)
	button.Position = UDim2.fromOffset(12 + (i - 1) * 166, 56)
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 18
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = tab.Text
	button.Parent = panel
	addCorner(button, 8)
	tabButtons[tab.Id] = button
end

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(12, 102)
list.Size = UDim2.new(1, -24, 1, -114)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

-- ===== Строки =====
-- swatch = цветной квадратик слева (для скинов)
local function makeRow(order: number, nameText: string, nameColor: Color3, infoText: string,
	buttonText: string, buttonColor: Color3, onClick: (() -> ())?, swatch: Color3?)

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 62)
	row.BackgroundColor3 = Color3.fromRGB(40, 44, 70)
	row.LayoutOrder = order
	row.Parent = list
	addCorner(row, 10)

	local leftPad = 12
	if swatch then
		local box = Instance.new("Frame")
		box.Position = UDim2.fromOffset(12, 15)
		box.Size = UDim2.fromOffset(32, 32)
		box.BackgroundColor3 = swatch
		box.Parent = row
		addCorner(box, 8)
		leftPad = 54
	end

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Position = UDim2.fromOffset(leftPad, 5)
	nameLabel.Size = UDim2.new(1, -leftPad - 130, 0, 24)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextSize = 18
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextColor3 = nameColor
	nameLabel.Text = nameText
	nameLabel.Parent = row

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Position = UDim2.fromOffset(leftPad, 30)
	infoLabel.Size = UDim2.new(1, -leftPad - 130, 0, 28)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Font = Enum.Font.GothamMedium
	infoLabel.TextSize = 13
	infoLabel.TextWrapped = true
	infoLabel.TextXAlignment = Enum.TextXAlignment.Left
	infoLabel.TextYAlignment = Enum.TextYAlignment.Top
	infoLabel.TextColor3 = Color3.fromRGB(180, 190, 220)
	infoLabel.Text = infoText
	infoLabel.Parent = row

	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -10, 0.5, 0)
	button.Size = UDim2.fromOffset(112, 38)
	button.BackgroundColor3 = buttonColor
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 16
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = buttonText
	button.Parent = row
	addCorner(button, 8)

	if onClick then
		button.Activated:Connect(onClick)
	end
end

-- ===== Отрисовка вкладок =====
local lastAffordSignature = ""

-- Строка вида "1011": какие покупки за монеты сейчас доступны (чтобы не перерисовывать зря)
local function affordSignature(): string
	local money = player:GetAttribute("Money") or 0
	local parts = {}
	for _, up in ipairs(GhostConfig.Upgrades) do
		local level = state.Upgrades[up.Id] or 0
		table.insert(parts, (level < up.MaxLevel and money >= GhostConfig.UpgradeCost(up, level)) and "1" or "0")
	end
	for _, skin in ipairs(GhostConfig.Skins) do
		if skin.Currency == "coins" and not state.Skins[skin.Id] then
			table.insert(parts, money >= skin.Price and "1" or "0")
		end
	end
	return table.concat(parts)
end

local function renderUpgrades()
	local money = player:GetAttribute("Money") or 0
	for i, up in ipairs(GhostConfig.Upgrades) do
		local level = state.Upgrades[up.Id] or 0
		local nameText = ("%s   ур. %d/%d"):format(up.DisplayName, level, up.MaxLevel)
		local current = up.Format:format(GhostConfig.UpgradeValue(up.Id, level))

		if level >= up.MaxLevel then
			makeRow(i, nameText, Color3.new(1, 1, 1), ("%s\nСейчас: %s"):format(up.Description, current),
				"МАКС", GRAY, nil)
		else
			local nextValue = up.Format:format(GhostConfig.UpgradeValue(up.Id, level + 1))
			local cost = GhostConfig.UpgradeCost(up, level)
			makeRow(i, nameText, Color3.new(1, 1, 1),
				("%s\n%s → %s"):format(up.Description, current, nextValue),
				"$" .. formatNumber(cost), if money >= cost then GREEN else GRAY,
				function()
					shopAction:FireServer("Upgrade", up.Id)
				end)
		end
	end
end

local function renderPaid()
	local order = 0
	for _, pass in ipairs(GhostConfig.Passes) do
		order += 1
		if state.Passes[pass.Id] then
			makeRow(order, pass.DisplayName, Color3.fromRGB(255, 220, 90), pass.Description, "Куплено", GRAY, nil)
		else
			makeRow(order, pass.DisplayName, Color3.fromRGB(255, 220, 90), pass.Description,
				"R$ " .. pass.Price, ROBUX_GREEN,
				function()
					shopAction:FireServer("BuyPass", pass.Id)
				end)
		end
	end
	for _, product in ipairs(GhostConfig.Products) do
		order += 1
		local info = product.Description
		if product.Kind == "Luck" and state.LuckLeft > 0 then
			info ..= (" (активно ещё ~%d мин)"):format(math.ceil(state.LuckLeft / 60))
		end
		makeRow(order, product.DisplayName, Color3.fromRGB(120, 220, 255), info,
			"R$ " .. product.Price, ROBUX_GREEN,
			function()
				shopAction:FireServer("BuyProduct", product.Id)
			end)
	end
end

local function renderSkins()
	local money = player:GetAttribute("Money") or 0
	for i, skin in ipairs(GhostConfig.Skins) do
		local owned = state.Skins[skin.Id]
		local infoText
		if owned then
			infoText = "Куплено"
		elseif skin.Currency == "coins" then
			infoText = "Цена: $" .. formatNumber(skin.Price)
		else
			infoText = "Цена: R$ " .. skin.Price
		end

		if state.Equipped == skin.Id then
			makeRow(i, skin.DisplayName, skin.BeamColor, "Надето сейчас", "Надето", GRAY, nil, skin.BeamColor)
		elseif owned then
			makeRow(i, skin.DisplayName, skin.BeamColor, infoText, "Надеть", BLUE,
				function()
					shopAction:FireServer("EquipSkin", skin.Id)
				end, skin.BeamColor)
		else
			local isRobux = skin.Currency == "robux"
			local buttonText = if isRobux then "R$ " .. skin.Price else "$" .. formatNumber(skin.Price)
			local buttonColor = if isRobux then ROBUX_GREEN elseif money >= skin.Price then GREEN else GRAY
			makeRow(i, skin.DisplayName, skin.BeamColor, infoText, buttonText, buttonColor,
				function()
					shopAction:FireServer("BuySkin", skin.Id)
				end, skin.BeamColor)
		end
	end
end

local function render()
	for _, child in ipairs(list:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	if currentTab == "Upgrades" then
		renderUpgrades()
	elseif currentTab == "Paid" then
		renderPaid()
	else
		renderSkins()
	end

	for _, tab in ipairs(TABS) do
		tabButtons[tab.Id].BackgroundColor3 = if tab.Id == currentTab then Color3.fromRGB(190, 60, 80) else Color3.fromRGB(55, 60, 90)
	end
	lastAffordSignature = affordSignature()
end

for _, tab in ipairs(TABS) do
	tabButtons[tab.Id].Activated:Connect(function()
		currentTab = tab.Id
		render()
	end)
end

-- ===== События =====
shopUpdate.OnClientEvent:Connect(function(newState)
	state = newState
	if panel.Visible then
		render()
	end
end)

local function updateMoneyHud()
	moneyLabel.Text = "$" .. formatNumber(player:GetAttribute("Money") or 0)
	incomeLabel.Text = ("+%s/сек"):format(formatNumber(player:GetAttribute("IncomePerSec") or 0))
end

player:GetAttributeChangedSignal("Money"):Connect(function()
	updateMoneyHud()
	-- Перерисовываем магазин, только если изменилось, что можно купить
	if panel.Visible and affordSignature() ~= lastAffordSignature then
		render()
	end
end)
player:GetAttributeChangedSignal("IncomePerSec"):Connect(updateMoneyHud)
updateMoneyHud()

openButton.Activated:Connect(function()
	panel.Visible = not panel.Visible
	if panel.Visible then
		render()
	end
end)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)

-- Просим сервер прислать, что уже куплено
shopAction:FireServer("Request")
