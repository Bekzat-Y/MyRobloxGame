-- LocalScript: StarterPlayer > StarterPlayerScripts > IndexClient
-- Индекс: коллекция всех типов и редкостей. Открытые светятся цветом, закрытые "???".
-- Кнопка слева под мешком. За каждую новую запись игрок получает бонус монет.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local indexUpdate = remotes:WaitForChild("IndexUpdate")
local bagRequest = remotes:WaitForChild("BagRequest")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local discovered = {} -- ключи вида "Angel:Rare"

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

-- ===== Интерфейс =====
local screen = Instance.new("ScreenGui")
screen.Name = "IndexGui"
screen.ResetOnSpawn = false
screen.Parent = playerGui

local openButton = Instance.new("TextButton")
openButton.Size = UDim2.fromOffset(130, 52)
openButton.Position = UDim2.new(0, 12, 0.5, 38)
openButton.BackgroundColor3 = Color3.fromRGB(70, 110, 70)
openButton.Font = Enum.Font.FredokaOne
openButton.TextSize = 22
openButton.TextColor3 = Color3.new(1, 1, 1)
openButton.Text = "Индекс"
openButton.Parent = screen
addCorner(openButton, 10)

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(640, 440)
panel.BackgroundColor3 = Color3.fromRGB(25, 28, 45)
panel.Visible = false
panel.Parent = screen
addCorner(panel, 14)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -60, 0, 40)
title.Position = UDim2.fromOffset(16, 8)
title.BackgroundTransparency = 1
title.Font = Enum.Font.FredokaOne
title.TextSize = 26
title.TextColor3 = Color3.new(1, 1, 1)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Индекс"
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

local hint = Instance.new("TextLabel")
hint.Size = UDim2.new(1, -32, 0, 22)
hint.Position = UDim2.fromOffset(16, 46)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.GothamMedium
hint.TextSize = 14
hint.TextColor3 = Color3.fromRGB(160, 170, 200)
hint.TextXAlignment = Enum.TextXAlignment.Left
hint.Text = "Новая запись = монеты. Редкие записи (от Rare) и полный набор вида дают ещё и алмазы ◆"
hint.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(12, 78)
list.Size = UDim2.new(1, -24, 1, -90)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

-- ===== Отрисовка =====
local function render()
	for _, child in ipairs(list:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local types = GhostConfig.GetTypeList()
	local rarities = GhostConfig.Rarities
	local total = #types * #rarities
	local found = 0

	for order, entry in ipairs(types) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 92)
		row.BackgroundColor3 = Color3.fromRGB(40, 44, 70)
		row.LayoutOrder = order
		row.Parent = list
		addCorner(row, 10)

		local zone = GhostConfig.Zones[entry.Zone]
		local nameText = GhostConfig.TypeNames[entry.Type] or entry.Type
		if zone and zone.EventOnly then
			nameText ..= "  (событие)"
		end

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Position = UDim2.fromOffset(12, 4)
		nameLabel.Size = UDim2.new(1, -24, 0, 24)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Font = Enum.Font.FredokaOne
		nameLabel.TextSize = 18
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextColor3 = Color3.new(1, 1, 1)
		nameLabel.Text = nameText
		nameLabel.Parent = row

		local cellWidth = 94
		for i, rarity in ipairs(rarities) do
			local has = discovered[entry.Type .. ":" .. rarity.Name] == true
			if has then
				found += 1
			end

			local cell = Instance.new("TextLabel")
			cell.Position = UDim2.fromOffset(12 + (i - 1) * (cellWidth + 4), 34)
			cell.Size = UDim2.fromOffset(cellWidth, 48)
			cell.BackgroundColor3 = if has then rarity.Color else Color3.fromRGB(28, 30, 48)
			cell.BackgroundTransparency = if has then 0.15 else 0
			cell.Font = Enum.Font.FredokaOne
			cell.TextSize = 14
			cell.TextWrapped = true
			cell.TextColor3 = if has then Color3.new(0.05, 0.05, 0.1) else Color3.fromRGB(90, 95, 120)
			cell.Text = if has then rarity.DisplayName else "???"
			cell.Parent = row
			addCorner(cell, 8)
		end
	end

	title.Text = ("Индекс  %d/%d"):format(found, total)
	openButton.Text = ("Индекс %d/%d"):format(found, total)
end

indexUpdate.OnClientEvent:Connect(function(index)
	discovered = index or {}
	render()
end)

openButton.Activated:Connect(function()
	panel.Visible = not panel.Visible
end)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)

render()
bagRequest:FireServer() -- просим сервер прислать актуальный индекс
