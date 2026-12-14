-- LocalScript: StarterPlayer > StarterPlayerScripts > TrainingClient
-- Показывает Чувствительность на экране и экран тренировки у манекена:
-- камера за плечом, клик (или удержание) по экрану = удар, кнопка "УЙТИ".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local trainingHit = remotes:WaitForChild("TrainingHit")
local trainingExit = remotes:WaitForChild("TrainingExit")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local cfg = GhostConfig.Training
local HIT_INTERVAL = 1 / cfg.MaxHitsPerSecond + 0.01

local training = false
local holding = false
local lastHit = 0

-- ===== Интерфейс =====
local screen = Instance.new("ScreenGui")
screen.Name = "TrainingGui"
screen.ResetOnSpawn = false
screen.Parent = playerGui

-- Чувствительность внизу слева (над деньгами)
local sensLabel = Instance.new("TextLabel")
sensLabel.Position = UDim2.new(0, 14, 1, -132)
sensLabel.Size = UDim2.fromOffset(300, 32)
sensLabel.BackgroundTransparency = 1
sensLabel.Font = Enum.Font.FredokaOne
sensLabel.TextSize = 24
sensLabel.TextXAlignment = Enum.TextXAlignment.Left
sensLabel.TextColor3 = Color3.fromRGB(255, 110, 110)
sensLabel.TextStrokeTransparency = 0
sensLabel.Text = "Чувствительность: 0"
sensLabel.Parent = screen

local function updateSensitivity()
	sensLabel.Text = ("Чувствительность: %d"):format(player:GetAttribute("Sensitivity") or 0)
end
player:GetAttributeChangedSignal("Sensitivity"):Connect(updateSensitivity)
updateSensitivity()

-- Экран тренировки
local trainingFrame = Instance.new("Frame")
trainingFrame.Size = UDim2.fromScale(1, 1)
trainingFrame.BackgroundTransparency = 1
trainingFrame.Visible = false
trainingFrame.Parent = screen

local hintLabel = Instance.new("TextLabel")
hintLabel.AnchorPoint = Vector2.new(0.5, 0)
hintLabel.Position = UDim2.new(0.5, 0, 0, 60)
hintLabel.Size = UDim2.fromOffset(520, 80)
hintLabel.BackgroundTransparency = 1
hintLabel.Font = Enum.Font.FredokaOne
hintLabel.TextSize = 34
hintLabel.TextColor3 = Color3.new(1, 1, 1)
hintLabel.TextStrokeTransparency = 0
hintLabel.TextWrapped = true
hintLabel.Text = "Кликай или держи, чтобы бить по манекену!"
hintLabel.Parent = trainingFrame

local exitButton = Instance.new("TextButton")
exitButton.AnchorPoint = Vector2.new(0.5, 1)
exitButton.Position = UDim2.new(0.5, 0, 1, -40)
exitButton.Size = UDim2.fromOffset(260, 64)
exitButton.BackgroundColor3 = Color3.fromRGB(225, 60, 60)
exitButton.Font = Enum.Font.FredokaOne
exitButton.TextSize = 30
exitButton.TextColor3 = Color3.new(1, 1, 1)
exitButton.Text = "УЙТИ"
exitButton.Parent = trainingFrame

local exitCorner = Instance.new("UICorner")
exitCorner.CornerRadius = UDim.new(0, 12)
exitCorner.Parent = exitButton

exitButton.Activated:Connect(function()
	trainingExit:FireServer()
end)

-- Всплывающее "+1"
local function popGain()
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.new(0.5, math.random(-60, 60), 0.45, math.random(-20, 20))
	label.Size = UDim2.fromOffset(120, 50)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 36
	label.TextColor3 = Color3.fromRGB(255, 110, 110)
	label.TextStrokeTransparency = 0
	label.Text = "+" .. cfg.GainPerHit
	label.Parent = trainingFrame

	TweenService:Create(label, TweenInfo.new(0.7), {
		Position = label.Position - UDim2.fromOffset(0, 80),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(0.8, function()
		label:Destroy()
	end)
end

-- ===== Камера за плечом =====
local function findDummyPosition(): Vector3?
	local dummy = workspace:FindFirstChild(cfg.DummyName)
	if not dummy then
		return nil
	end
	if dummy:IsA("BasePart") then
		return dummy.Position
	end
	if dummy:IsA("Model") then
		return dummy:GetPivot().Position
	end
	return nil
end

local function setTraining(on: boolean)
	training = on
	holding = false
	trainingFrame.Visible = on

	local camera = workspace.CurrentCamera
	if on then
		camera.CameraType = Enum.CameraType.Scriptable
	else
		camera.CameraType = Enum.CameraType.Custom
	end
end

player:GetAttributeChangedSignal("Training"):Connect(function()
	setTraining(player:GetAttribute("Training") == true)
end)

RunService:BindToRenderStep("TrainingCamera", Enum.RenderPriority.Camera.Value + 1, function()
	if not training then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local dummyPos = findDummyPosition()
	if not root or not dummyPos then
		return
	end

	-- Камера позади и чуть правее персонажа, смотрит на манекен
	local away = root.Position - dummyPos
	local flat = Vector3.new(away.X, 0, away.Z)
	if flat.Magnitude < 0.1 then
		return
	end
	local back = flat.Unit
	local right = back:Cross(Vector3.yAxis)
	local camPos = root.Position + back * 9 + right * 3 + Vector3.new(0, 4, 0)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(camPos, dummyPos + Vector3.new(0, 3, 0))
end)

-- ===== Удары: клик, тап или удержание =====
local function tryHit()
	local now = os.clock()
	if now - lastHit < HIT_INTERVAL then
		return
	end
	lastHit = now
	trainingHit:FireServer()
	popGain()
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not training then
		return
	end
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
		holding = true
		tryHit()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
		holding = false
	end
end)

RunService.Heartbeat:Connect(function()
	if training and holding then
		tryHit()
	end
end)
