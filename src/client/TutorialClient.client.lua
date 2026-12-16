-- LocalScript: StarterPlayer > StarterPlayerScripts > TutorialClient  (в проекте Rojo: src/client/TutorialClient.client.lua)
-- Показывает текущее задание сверху экрана, жёлтый треугольник над целью
-- и бегущие по земле жёлтые точки, которые показывают дорогу (как в твоём примере).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local skipRemote = remotes:WaitForChild("TutorialSkip")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local steps = GhostConfig.Tutorial

-- ===== НАСТРОЙКИ =====
local DOT_COUNT = 10        -- сколько точек в дорожке
local DOT_SPACING = 7       -- расстояние между точками (studs)
local DOT_SPEED = 8         -- скорость, с которой точки бегут к цели
local ARRIVE_DISTANCE = 10  -- ближе этого дорожку прячем (игрок уже у цели)
local YELLOW = Color3.fromRGB(255, 215, 40)
-- =====================

-- ===== Интерфейс: задание сверху экрана =====
local screen = Instance.new("ScreenGui")
screen.Name = "TutorialGui"
screen.ResetOnSpawn = false
screen.Enabled = false
screen.Parent = playerGui

local counterLabel = Instance.new("TextLabel")
counterLabel.AnchorPoint = Vector2.new(0.5, 0)
counterLabel.Position = UDim2.new(0.5, 0, 0, 8)
counterLabel.Size = UDim2.fromOffset(500, 22)
counterLabel.BackgroundTransparency = 1
counterLabel.Font = Enum.Font.GothamBold
counterLabel.TextSize = 16
counterLabel.TextColor3 = YELLOW
counterLabel.TextStrokeTransparency = 0.3
counterLabel.Text = ""
counterLabel.Parent = screen

local titleLabel = Instance.new("TextLabel")
titleLabel.AnchorPoint = Vector2.new(0.5, 0)
titleLabel.Position = UDim2.new(0.5, 0, 0, 28)
titleLabel.Size = UDim2.fromOffset(700, 46)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.FredokaOne
titleLabel.TextSize = 40
titleLabel.TextColor3 = Color3.new(1, 1, 1)
titleLabel.TextStrokeTransparency = 0
titleLabel.Text = ""
titleLabel.Parent = screen

local textLabel = Instance.new("TextLabel")
textLabel.AnchorPoint = Vector2.new(0.5, 0)
textLabel.Position = UDim2.new(0.5, 0, 0, 76)
textLabel.Size = UDim2.fromOffset(640, 64)
textLabel.BackgroundTransparency = 1
textLabel.Font = Enum.Font.GothamMedium
textLabel.TextSize = 19
textLabel.TextWrapped = true
textLabel.TextYAlignment = Enum.TextYAlignment.Top
textLabel.TextColor3 = Color3.fromRGB(235, 240, 255)
textLabel.TextStrokeTransparency = 0.3
textLabel.Text = ""
textLabel.Parent = screen

local skipButton = Instance.new("TextButton")
skipButton.AnchorPoint = Vector2.new(0.5, 0)
skipButton.Position = UDim2.new(0.5, 0, 0, 142)
skipButton.Size = UDim2.fromOffset(190, 28)
skipButton.BackgroundColor3 = Color3.fromRGB(40, 44, 70)
skipButton.BackgroundTransparency = 0.25
skipButton.Font = Enum.Font.GothamMedium
skipButton.TextSize = 14
skipButton.TextColor3 = Color3.fromRGB(200, 205, 225)
skipButton.Text = "Пропустить обучение"
skipButton.Parent = screen

local skipCorner = Instance.new("UICorner")
skipCorner.CornerRadius = UDim.new(0, 8)
skipCorner.Parent = skipButton

skipButton.Activated:Connect(function()
	skipRemote:FireServer()
end)

-- ===== Подсказки в мире (видны только тебе) =====
local worldFolder = Instance.new("Folder")
worldFolder.Name = "TutorialWorld"
worldFolder.Parent = workspace

-- Невидимая деталь над целью + жёлтый треугольник "▼"
local targetPart = Instance.new("Part")
targetPart.Name = "TutorialTarget"
targetPart.Anchored = true
targetPart.CanCollide = false
targetPart.CanQuery = false
targetPart.CanTouch = false
targetPart.Transparency = 1
targetPart.Size = Vector3.new(1, 1, 1)
targetPart.Parent = worldFolder

local markerGui = Instance.new("BillboardGui")
markerGui.Size = UDim2.fromOffset(70, 70)
markerGui.AlwaysOnTop = true
markerGui.Enabled = false
markerGui.Adornee = targetPart
markerGui.Parent = targetPart

local marker = Instance.new("TextLabel")
marker.Size = UDim2.fromScale(1, 1)
marker.BackgroundTransparency = 1
marker.Font = Enum.Font.FredokaOne
marker.TextScaled = true
marker.TextColor3 = YELLOW
marker.TextStrokeTransparency = 0
marker.Text = "▼"
marker.Parent = markerGui

-- Точки, бегущие по земле к цели
local dots = {}
for i = 1, DOT_COUNT do
	local dot = Instance.new("Part")
	dot.Name = "Dot"
	dot.Shape = Enum.PartType.Cylinder
	dot.Anchored = true
	dot.CanCollide = false
	dot.CanQuery = false
	dot.CanTouch = false
	dot.CastShadow = false
	dot.Material = Enum.Material.Neon
	dot.Color = YELLOW
	dot.Size = Vector3.new(0.3, 2, 2) -- толщина, затем диаметр
	dot.Parent = nil
	dots[i] = dot
end

local function hideDots(fromIndex: number)
	for i = fromIndex, DOT_COUNT do
		if dots[i].Parent then
			dots[i].Parent = nil
		end
	end
end

-- ===== Поиск цели =====
local function firstOpenZoneName(): string?
	for _, entry in ipairs(GhostConfig.GetTypeList()) do
		local zone = GhostConfig.Zones[entry.Zone]
		if zone and (zone.RequiredSensitivity or 0) == 0 and not zone.EventOnly then
			return entry.Zone
		end
	end
	return nil
end
local startZoneName = firstOpenZoneName()

local function findNamedPosition(name: string): Vector3?
	local zones = workspace:FindFirstChild("Zones")
	local object = (zones and zones:FindFirstChild(name)) or workspace:FindFirstChild(name)
	if not object then
		return nil
	end
	if object:IsA("BasePart") then
		return object.Position
	end
	if object:IsA("Model") then
		return object:GetPivot().Position
	end
	return nil
end

-- Ближайший свободный призрак стартовой зоны (если их ещё нет, ведём к самой зоне)
local function findNearestGhost(from: Vector3): Vector3?
	local folder = workspace:FindFirstChild("Ghosts")
	local best, bestDistance = nil, math.huge
	if folder then
		for _, ghost in ipairs(folder:GetChildren()) do
			if ghost:IsA("Model") and ghost:GetAttribute("Zone") == startZoneName and not ghost:GetAttribute("Caught") then
				local position = ghost:GetPivot().Position
				local distance = (position - from).Magnitude
				if distance < bestDistance then
					best, bestDistance = position, distance
				end
			end
		end
	end
	if best then
		return best
	end
	return if startZoneName then findNamedPosition(startZoneName) else nil
end

local function resolveTarget(targetName: string?, from: Vector3): Vector3?
	if not targetName then
		return nil
	end
	if targetName == "Ghost" then
		return findNearestGhost(from)
	end
	return findNamedPosition(targetName)
end

-- ===== Обновление =====
local currentStep = 0

local function applyStep()
	local index = player:GetAttribute("TutorialStep") or 1
	currentStep = index
	if index > #steps then
		screen.Enabled = false
		markerGui.Enabled = false
		hideDots(1)
		return
	end
	local step = steps[index]
	counterLabel.Text = ("Обучение %d/%d"):format(index, #steps)
	titleLabel.Text = step.Title
	textLabel.Text = step.Text
	screen.Enabled = true
end

player:GetAttributeChangedSignal("TutorialStep"):Connect(applyStep)
applyStep()

RunService.RenderStepped:Connect(function()
	if currentStep < 1 or currentStep > #steps then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		markerGui.Enabled = false
		hideDots(1)
		return
	end

	local from = root.Position
	local target = resolveTarget(steps[currentStep].Target, from)
	if not target then
		markerGui.Enabled = false
		hideDots(1)
		return
	end

	local now = os.clock()

	-- Треугольник покачивается над целью
	targetPart.Position = target + Vector3.new(0, 9 + math.sin(now * 4) * 0.8, 0)
	markerGui.Enabled = true

	-- Дорожка из точек по земле
	local groundY = from.Y - 2.9
	local flat = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
	local distance = flat.Magnitude
	if distance < ARRIVE_DISTANCE then
		hideDots(1)
		return
	end

	local direction = flat.Unit
	local count = math.min(DOT_COUNT, math.floor((distance - 4) / DOT_SPACING))
	if count < 1 then
		hideDots(1)
		return
	end

	local loopLength = count * DOT_SPACING
	for i = 1, count do
		local along = 3 + (((i - 1) * DOT_SPACING + now * DOT_SPEED) % loopLength)
		local position = Vector3.new(from.X, groundY, from.Z) + direction * along
		local dot = dots[i]
		dot.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
		if dot.Parent ~= worldFolder then
			dot.Parent = worldFolder
		end
	end
	hideDots(count + 1)
end)
