-- LocalScript: StarterPlayer > StarterPlayerScripts > BagClient
-- Мешок для сущностей: кнопка слева (или клавиша B).
-- Секция "Мешок": кнопка "Выпустить" бросает сущность на площадку (ReleasePad).
-- Секция "На площадке": эти сущности приносят монеты. Кнопка "Забрать" возвращает в мешок.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local bagUpdate = remotes:WaitForChild("BagUpdate")
local bagRequest = remotes:WaitForChild("BagRequest")
local releaseGhost = remotes:WaitForChild("ReleaseGhost")
local takeBackGhost = remotes:WaitForChild("TakeBackGhost")
local notifyRemote = remotes:WaitForChild("Notify")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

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

-- ===== Интерфейс =====
local screen = Instance.new("ScreenGui")
screen.Name = "BagGui"
screen.ResetOnSpawn = false
screen.Parent = playerGui

-- Кнопка открытия (слева по центру)
local openButton = Instance.new("TextButton")
openButton.Size = UDim2.fromOffset(130, 52)
openButton.Position = UDim2.new(0, 12, 0.5, -26)
openButton.BackgroundColor3 = Color3.fromRGB(45, 70, 130)
openButton.Font = Enum.Font.FredokaOne
openButton.TextSize = 20
openButton.TextColor3 = Color3.new(1, 1, 1)
openButton.Text = "Мешок 0/0"
openButton.Parent = screen
addCorner(openButton, 10)

-- Панель со списком
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(440, 460)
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
title.Text = "Мешок сущностей"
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
hint.Text = "Выпущенные на площадку сущности приносят монеты (клавиша B)"
hint.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(12, 76)
list.Size = UDim2.new(1, -24, 1, -88)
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

-- ===== Строки списка =====
local function makeHeader(text: string, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -8, 0, 28)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 20
	label.TextColor3 = Color3.fromRGB(190, 200, 235)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = text
	label.LayoutOrder = order
	label.Parent = list
	return label
end

local function makeEmpty(text: string, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -8, 0, 30)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 14
	label.TextColor3 = Color3.fromRGB(140, 150, 180)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = text
	label.LayoutOrder = order
	label.Parent = list
	return label
end

local function makeRow(item, order: number, buttonText: string, buttonColor: Color3, onClick: () -> ())
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 52)
	row.BackgroundColor3 = Color3.fromRGB(40, 44, 70)
	row.LayoutOrder = order
	row.Parent = list
	addCorner(row, 10)

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Position = UDim2.fromOffset(12, 4)
	nameLabel.Size = UDim2.new(1, -130, 0, 24)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextSize = 18
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextColor3 = item.Color
	nameLabel.Text = ("%s  •  %s"):format(item.TypeName or "Призрак", item.RarityName)
	nameLabel.Parent = row

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Position = UDim2.fromOffset(12, 28)
	infoLabel.Size = UDim2.new(1, -130, 0, 20)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Font = Enum.Font.GothamMedium
	infoLabel.TextSize = 14
	infoLabel.TextXAlignment = Enum.TextXAlignment.Left
	infoLabel.TextColor3 = Color3.fromRGB(255, 220, 90)
	local modifierText = if item.ModifierName then item.ModifierName .. "  •  " else ""
	infoLabel.Text = ("%s%s монет/сек"):format(modifierText, formatNumber(item.Income))
	infoLabel.Parent = row

	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -10, 0.5, 0)
	button.Size = UDim2.fromOffset(104, 34)
	button.BackgroundColor3 = buttonColor
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 16
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = buttonText
	button.Parent = row
	addCorner(button, 8)

	button.Activated:Connect(onClick)
end

-- ===== Отрисовка =====
local function render(bagItems, capacity, padItems, padSlots)
	for _, child in ipairs(list:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	makeHeader(("Мешок  %d/%d"):format(#bagItems, capacity), 0)
	if #bagItems == 0 then
		makeEmpty("Пусто. Поймай призрака фонарём!", 1)
	end
	for i, item in ipairs(bagItems) do
		makeRow(item, i, "Выпустить", Color3.fromRGB(60, 160, 90), function()
			releaseGhost:FireServer(item.Id)
		end)
	end

	makeHeader(("На площадке  %d/%d"):format(#padItems, padSlots), 1000)
	if #padItems == 0 then
		makeEmpty("Пусто. Выпусти сущность из мешка, и она начнёт приносить монеты.", 1001)
	end
	for i, item in ipairs(padItems) do
		makeRow(item, 1001 + i, "Забрать", Color3.fromRGB(200, 130, 50), function()
			takeBackGhost:FireServer(item.Id)
		end)
	end

	openButton.Text = ("Мешок %d/%d"):format(#bagItems, capacity)
end

bagUpdate.OnClientEvent:Connect(render)

-- ===== Открытие и закрытие =====
local function togglePanel()
	panel.Visible = not panel.Visible
end

openButton.Activated:Connect(togglePanel)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.B then
		togglePanel()
	end
end)

-- ===== Короткие сообщения сверху экрана ("Мешок полон!" и т.п.) =====
local toast = Instance.new("TextLabel")
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 70)
toast.Size = UDim2.fromOffset(620, 40)
toast.BackgroundTransparency = 1
toast.Font = Enum.Font.FredokaOne
toast.TextSize = 26
toast.TextColor3 = Color3.fromRGB(255, 120, 120)
toast.TextTransparency = 1
toast.TextStrokeTransparency = 1
toast.Parent = screen

local toastToken = 0

notifyRemote.OnClientEvent:Connect(function(text, kind)
	toastToken += 1
	local myToken = toastToken

	toast.Text = text
	if kind == "good" then
		toast.TextColor3 = Color3.fromRGB(120, 255, 160)
	elseif kind == "gem" then
		toast.TextColor3 = Color3.fromRGB(130, 210, 255)
	else
		toast.TextColor3 = Color3.fromRGB(255, 120, 120)
	end
	toast.TextTransparency = 0
	toast.TextStrokeTransparency = 0

	task.delay(2.5, function()
		if myToken ~= toastToken then
			return
		end
		TweenService:Create(toast, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end)

-- Просим сервер прислать актуальный мешок (при входе в игру)
bagRequest:FireServer()
