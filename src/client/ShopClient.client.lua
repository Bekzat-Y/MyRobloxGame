-- LocalScript: StarterPlayer > StarterPlayerScripts > ShopClient
-- Деньги и алмазы на экране (внизу слева) и магазин с тремя вкладками:
--   "Улучшения" (за монеты $ или алмазы ◆), "Платное" (за Robux, часть бонусов за алмазы), "Скины".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local shopAction = remotes:WaitForChild("ShopAction")
local shopUpdate = remotes:WaitForChild("ShopUpdate")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- То, что сервер присылает о покупках
local state = { Upgrades = {}, Passes = {}, Skins = { Classic = true }, Equipped = "Classic", LuckLeft = 0, IncomeLeft = 0 }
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
local GEM_BLUE = Color3.fromRGB(50, 125, 225)
local GEM_TEXT = Color3.fromRGB(130, 210, 255)
local GRAY = Color3.fromRGB(90, 95, 115)
local BLUE = Color3.fromRGB(45, 70, 130)

local function money(): number
	return player:GetAttribute("Money") or 0
end
local function diamonds(): number
	return player:GetAttribute("Diamonds") or 0
end

-- Кнопки оплаты: каждая = { Text, Color, OnClick }
local function coinButton(cost: number, onClick: () -> ())
	return { Text = "$" .. formatNumber(cost), Color = if money() >= cost then GREEN else GRAY, OnClick = onClick }
end
local function gemButton(cost: number, onClick: () -> ())
	return { Text = "◆ " .. formatNumber(cost), Color = if diamonds() >= cost then GEM_BLUE else GRAY, OnClick = onClick }
end
local function robuxButton(price: number, onClick: () -> ())
	return { Text = "R$ " .. price, Color = ROBUX_GREEN, OnClick = onClick }
end

-- ===== Интерфейс =====
local screen = Instance.new("ScreenGui")
screen.Name = "ShopGui"
screen.ResetOnSpawn = false
screen.Parent = playerGui

local function hudLabel(yOffset: number, height: number, textSize: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Position = UDim2.new(0, 14, 1, yOffset)
	label.Size = UDim2.fromOffset(260, height)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = textSize
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Parent = screen
	return label
end

-- Внизу слева: алмазы, деньги, доход (Чувствительность над ними рисует TrainingClient)
local diamondLabel = hudLabel(-172, 34, 28, GEM_TEXT)
local moneyLabel = hudLabel(-92, 44, 36, Color3.fromRGB(110, 235, 110))
local incomeLabel = hudLabel(-48, 28, 22, Color3.fromRGB(255, 230, 120))
diamondLabel.Text = "◆ 0"
moneyLabel.Text = "$0"
incomeLabel.Text = "+0/сек"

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
panel.Size = UDim2.fromOffset(540, 520)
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
	{ Id = "Paid", Text = "Бонусы" },
	{ Id = "Skins", Text = "Скины" },
}
local tabButtons = {}

for i, tab in ipairs(TABS) do
	local button = Instance.new("TextButton")
	button.Size = UDim2.fromOffset(160, 36)
	button.Position = UDim2.fromOffset(12 + (i - 1) * 170, 52)
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 18
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = tab.Text
	button.Parent = panel
	addCorner(button, 8)
	tabButtons[tab.Id] = button
end

-- Подсказка про алмазы
local hint = Instance.new("TextLabel")
hint.Position = UDim2.fromOffset(16, 92)
hint.Size = UDim2.new(1, -32, 0, 20)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.GothamMedium
hint.TextSize = 13
hint.TextXAlignment = Enum.TextXAlignment.Left
hint.TextColor3 = GEM_TEXT
hint.Text = "◆ Алмазы добыть трудно: редкие призраки, новые записи Индекса, события. Их можно тратить вместо монет."
hint.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(12, 118)
list.Size = UDim2.new(1, -24, 1, -130)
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

-- ===== Строка с одной или двумя кнопками оплаты (swatch = цветной квадрат слева) =====
local function makeRow(order: number, nameText: string, nameColor: Color3, infoText: string, buttons, swatch: Color3?)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 66)
	row.BackgroundColor3 = Color3.fromRGB(40, 44, 70)
	row.LayoutOrder = order
	row.Parent = list
	addCorner(row, 10)

	local leftPad = 12
	if swatch then
		local box = Instance.new("Frame")
		box.Position = UDim2.fromOffset(12, 17)
		box.Size = UDim2.fromOffset(32, 32)
		box.BackgroundColor3 = swatch
		box.Parent = row
		addCorner(box, 8)
		leftPad = 54
	end

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Position = UDim2.fromOffset(leftPad, 5)
	nameLabel.Size = UDim2.new(1, -leftPad - 136, 0, 24)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextSize = 18
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextColor3 = nameColor
	nameLabel.Text = nameText
	nameLabel.Parent = row

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Position = UDim2.fromOffset(leftPad, 30)
	infoLabel.Size = UDim2.new(1, -leftPad - 136, 0, 32)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Font = Enum.Font.GothamMedium
	infoLabel.TextSize = 13
	infoLabel.TextWrapped = true
	infoLabel.TextXAlignment = Enum.TextXAlignment.Left
	infoLabel.TextYAlignment = Enum.TextYAlignment.Top
	infoLabel.TextColor3 = Color3.fromRGB(180, 190, 220)
	infoLabel.Text = infoText
	infoLabel.Parent = row

	-- Одна кнопка по центру, две кнопки друг над другом
	local count = #buttons
	for i, info in ipairs(buttons) do
		local button = Instance.new("TextButton")
		button.AnchorPoint = Vector2.new(1, 0)
		button.Size = UDim2.fromOffset(120, if count == 1 then 40 else 28)
		button.Position = if count == 1 then UDim2.new(1, -10, 0.5, -20) else UDim2.new(1, -10, 0, 4 + (i - 1) * 32)
		button.BackgroundColor3 = info.Color
		button.Font = Enum.Font.FredokaOne
		button.TextSize = if count == 1 then 16 else 14
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Text = info.Text
		button.Parent = row
		addCorner(button, 8)
		if info.OnClick then
			button.Activated:Connect(info.OnClick)
		end
	end
end

local function disabledButton(text: string)
	return { Text = text, Color = GRAY }
end

local function send(action: string, id: string)
	return function()
		shopAction:FireServer(action, id)
	end
end

-- ===== Отрисовка вкладок =====
local lastAffordSignature = ""

-- Строка вида "1011": что из покупок за монеты и алмазы сейчас доступно (чтобы не перерисовывать зря)
local function affordSignature(): string
	local parts = {}
	for _, up in ipairs(GhostConfig.Upgrades) do
		local level = state.Upgrades[up.Id] or 0
		table.insert(parts, (level < up.MaxLevel and money() >= GhostConfig.UpgradeCost(up, level)) and "1" or "0")
		table.insert(parts, (level < up.MaxLevel and diamonds() >= GhostConfig.UpgradeDiamondCost(up, level)) and "1" or "0")
	end
	for _, skin in ipairs(GhostConfig.Skins) do
		if not state.Skins[skin.Id] then
			table.insert(parts, (skin.Currency == "coins" and money() >= skin.Price) and "1" or "0")
			local gemPrice = if skin.Currency == "diamonds" then skin.Price else skin.DiamondPrice
			table.insert(parts, (gemPrice and diamonds() >= gemPrice) and "1" or "0")
		end
	end
	for _, product in ipairs(GhostConfig.Products) do
		table.insert(parts, (product.DiamondPrice and diamonds() >= product.DiamondPrice) and "1" or "0")
	end
	return table.concat(parts)
end

local function renderUpgrades()
	for i, up in ipairs(GhostConfig.Upgrades) do
		local level = state.Upgrades[up.Id] or 0
		local nameText = ("%s   ур. %d/%d"):format(up.DisplayName, level, up.MaxLevel)
		local current = up.Format:format(GhostConfig.UpgradeValue(up.Id, level))

		if level >= up.MaxLevel then
			makeRow(i, nameText, Color3.new(1, 1, 1), ("%s\nСейчас: %s"):format(up.Description, current),
				{ disabledButton("МАКС") })
		else
			local nextValue = up.Format:format(GhostConfig.UpgradeValue(up.Id, level + 1))
			makeRow(i, nameText, Color3.new(1, 1, 1), ("%s\n%s → %s"):format(up.Description, current, nextValue), {
				coinButton(GhostConfig.UpgradeCost(up, level), send("Upgrade", up.Id)),
				gemButton(GhostConfig.UpgradeDiamondCost(up, level), send("UpgradeDiamonds", up.Id)),
			})
		end
	end
end

local function renderPaid()
	local order = 0
	for _, pass in ipairs(GhostConfig.Passes) do
		order += 1
		if state.Passes[pass.Id] then
			makeRow(order, pass.DisplayName, Color3.fromRGB(255, 220, 90), pass.Description, { disabledButton("Куплено") })
		else
			makeRow(order, pass.DisplayName, Color3.fromRGB(255, 220, 90), pass.Description,
				{ robuxButton(pass.Price, send("BuyPass", pass.Id)) })
		end
	end

	for _, product in ipairs(GhostConfig.Products) do
		order += 1
		local info = product.Description
		if product.Kind == "Luck" and state.LuckLeft > 0 then
			info ..= (" (активно ещё ~%d мин)"):format(math.ceil(state.LuckLeft / 60))
		elseif product.Kind == "Income" and state.IncomeLeft > 0 then
			info ..= (" (активно ещё ~%d мин)"):format(math.ceil(state.IncomeLeft / 60))
		end

		local color = if product.Kind == "Diamonds" then GEM_TEXT else Color3.fromRGB(120, 220, 255)
		local buttons = { robuxButton(product.Price, send("BuyProduct", product.Id)) }
		if product.DiamondPrice then
			table.insert(buttons, gemButton(product.DiamondPrice, send("BuyProductDiamonds", product.Id)))
		end
		makeRow(order, product.DisplayName, color, info, buttons)
	end
end

local function renderSkins()
	for i, skin in ipairs(GhostConfig.Skins) do
		local owned = state.Skins[skin.Id]

		if state.Equipped == skin.Id then
			makeRow(i, skin.DisplayName, skin.BeamColor, "Надето сейчас", { disabledButton("Надето") }, skin.BeamColor)
		elseif owned then
			makeRow(i, skin.DisplayName, skin.BeamColor, "Куплено", { { Text = "Надеть", Color = BLUE, OnClick = send("EquipSkin", skin.Id) } }, skin.BeamColor)
		else
			local buttons = {}
			if skin.Currency == "coins" then
				table.insert(buttons, coinButton(skin.Price, send("BuySkin", skin.Id)))
			elseif skin.Currency == "robux" then
				table.insert(buttons, robuxButton(skin.Price, send("BuySkin", skin.Id)))
			elseif skin.Currency == "diamonds" then
				table.insert(buttons, gemButton(skin.Price, send("BuySkin", skin.Id)))
			end
			if skin.DiamondPrice then
				table.insert(buttons, gemButton(skin.DiamondPrice, send("BuySkinDiamonds", skin.Id)))
			end
			makeRow(i, skin.DisplayName, skin.BeamColor, "Скин для фонаря: меняет цвет фонаря и луча", buttons, skin.BeamColor)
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

local function updateHud()
	diamondLabel.Text = "◆ " .. formatNumber(diamonds())
	moneyLabel.Text = "$" .. formatNumber(money())
	incomeLabel.Text = ("+%s/сек"):format(formatNumber(player:GetAttribute("IncomePerSec") or 0))
end

local function onBalanceChanged()
	updateHud()
	-- Перерисовываем магазин, только если изменилось, что можно купить
	if panel.Visible and affordSignature() ~= lastAffordSignature then
		render()
	end
end

player:GetAttributeChangedSignal("Money"):Connect(onBalanceChanged)
player:GetAttributeChangedSignal("Diamonds"):Connect(onBalanceChanged)
player:GetAttributeChangedSignal("IncomePerSec"):Connect(updateHud)
updateHud()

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
