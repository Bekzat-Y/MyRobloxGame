-- LocalScript: StarterPlayer > StarterPlayerScripts > CatchClient
-- Удерживаешь левую кнопку мыши с фонарём в руке: луч тянется к точке прицела.
-- Когда луч зацепил призрака, он "прилипает", а луч прогибается в сторону курсора.
-- Отведёшь курсор слишком далеко, и захват сорвётся.
-- Тут только визуальная часть. Урон и поимку считает сервер (CatchService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local beamFire = remotes:WaitForChild("BeamFire")
local beamResult = remotes:WaitForChild("BeamResult")
local ghostCaught = remotes:WaitForChild("GhostCaught")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local weapon = GhostConfig.Weapons[GhostConfig.DefaultWeapon]

-- ===== НАСТРОЙКИ =====
local SEND_INTERVAL = 0.1                          -- как часто сообщаем серверу, куда целимся
local BEAM_COLOR = Color3.fromRGB(120, 220, 255)   -- обычный цвет луча
local DANGER_COLOR = Color3.fromRGB(255, 70, 70)   -- цвет луча на грани срыва захвата
local BEAM_SEGMENTS = 14                           -- из скольких кусочков сделан изгиб луча
local BEAM_THICKNESS = 0.25
local BEND_STRENGTH = 1.6                          -- насколько сильно луч прогибается за курсором
local BEND_SMOOTHNESS = 10                         -- упругость изгиба (меньше = лениво "тянется" за мышью)
-- =====================

-- Дальность и устойчивость захвата приходят от сервера (зависят от улучшений фонаря)
local function getRange(): number
	return player:GetAttribute("Range") or weapon.Range
end

local function getBreakAngle(): number
	return player:GetAttribute("BreakAngle") or weapon.BreakAngle
end

-- Цвет луча зависит от надетого скина (у "Радуги" переливается)
local function getBeamColor(now: number): Color3
	local skin = GhostConfig.GetSkin(player:GetAttribute("Skin") or "Classic")
	if skin and skin.Rainbow then
		return Color3.fromHSV((now * 0.4) % 1, 0.75, 1)
	end
	if skin then
		return skin.BeamColor
	end
	return BEAM_COLOR
end

-- На телефоне нет курсора, поэтому целимся центром экрана (там рисуется прицел)
local isTouchAim = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

local function playSound(soundId: string?)
	if not soundId or soundId == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = 0.6
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 6)
end

local firing = false
local lastSend = 0
local targetGhost: Model? = nil
local lastResultTime = 0
local bend = Vector3.zero -- текущий (сглаженный) изгиб луча

-- Оружие, которое сейчас в руке (nil, если ничего нет)
local function getEquippedWeaponTool(): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("WeaponName") then
		return tool
	end
	return nil
end

-- ===== ВВОД (пока только мышь; мобильное управление добавим отдельно) =====
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 and getEquippedWeaponTool() then
		firing = true
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		firing = false
	end
end)

-- Точка в мире под курсором (игнорируя своего персонажа)
local function getAimPoint(): Vector3
	local camera = workspace.CurrentCamera
	local screenPos = if isTouchAim then camera.ViewportSize / 2 else UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }

	local result = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	if result then
		return result.Position
	end
	return ray.Origin + ray.Direction * 500
end

-- Где начинается луч: передний конец фонаря (если нет Handle, то рука)
local function getBeamStart(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root then
		return nil
	end

	local tool = getEquippedWeaponTool()
	local handle = tool and tool:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		return (handle.CFrame * CFrame.new(0, 0, -0.8)).Position
	end

	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm") or root
	return hand.Position
end

-- ===== УПРАВЛЕНИЕ ДЛЯ ТЕЛЕФОНА: кнопка "ЛОВИ" и прицел в центре экрана =====
if UserInputService.TouchEnabled then
	local touchGui = Instance.new("ScreenGui")
	touchGui.Name = "TouchControls"
	touchGui.ResetOnSpawn = false
	touchGui.Parent = playerGui

	local fireButton = Instance.new("TextButton")
	fireButton.AnchorPoint = Vector2.new(1, 1)
	fireButton.Position = UDim2.new(1, -30, 1, -130)
	fireButton.Size = UDim2.fromOffset(110, 110)
	fireButton.BackgroundColor3 = Color3.fromRGB(60, 160, 255)
	fireButton.BackgroundTransparency = 0.15
	fireButton.Font = Enum.Font.FredokaOne
	fireButton.TextSize = 24
	fireButton.TextColor3 = Color3.new(1, 1, 1)
	fireButton.Text = "ЛОВИ"
	fireButton.AutoButtonColor = true
	fireButton.Parent = touchGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = fireButton

	-- Держишь кнопку, пока ловишь
	fireButton.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1) and getEquippedWeaponTool() then
			firing = true
		end
	end)
	fireButton.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
			firing = false
		end
	end)

	-- Прицел в центре экрана
	local crosshair = Instance.new("Frame")
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(34, 34)
	crosshair.BackgroundTransparency = 1
	crosshair.Parent = touchGui

	local ring = Instance.new("UIStroke")
	ring.Color = Color3.fromRGB(255, 255, 255)
	ring.Thickness = 2
	ring.Transparency = 0.2
	ring.Parent = crosshair

	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(1, 0)
	ringCorner.Parent = crosshair
end

-- ===== ЛУЧ: изогнутая линия из маленьких неоновых кусочков (виден только тебе) =====
local segments = {}
for i = 1, BEAM_SEGMENTS do
	local part = Instance.new("Part")
	part.Name = "BeamSegment"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Transparency = 0.25
	part.Size = Vector3.new(BEAM_THICKNESS, BEAM_THICKNESS, 1)
	segments[i] = part
end

local function hideBeam()
	for _, part in ipairs(segments) do
		if part.Parent then
			part.Parent = nil
		end
	end
end

-- Кривая Безье: начало p0, конец p2, p1 = точка, к которой луч "прогибается"
local function bezier(p0: Vector3, p1: Vector3, p2: Vector3, a: number): Vector3
	local inv = 1 - a
	return p0 * (inv * inv) + p1 * (2 * inv * a) + p2 * (a * a)
end

local highlight = Instance.new("Highlight")
highlight.FillColor = BEAM_COLOR
highlight.FillTransparency = 0.65
highlight.OutlineColor = Color3.new(1, 1, 1)
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
highlight.Enabled = false
highlight.Parent = workspace

local function drawBeam(startPos: Vector3, aimPoint: Vector3, lockedGhost: Model?, dt: number)
	local toAim = aimPoint - startPos
	if toAim.Magnitude < 0.5 then
		hideBeam()
		return
	end
	local aimDir = toAim.Unit

	local endPos: Vector3? = nil
	local targetBend = Vector3.zero
	local baseColor = getBeamColor(os.clock())
	local color = baseColor

	if lockedGhost then
		-- Захват: луч держится за призрака и прогибается в сторону курсора
		local ghostPos = lockedGhost:GetPivot().Position
		local toGhost = ghostPos - startPos
		local distance = toGhost.Magnitude
		if distance > 0.5 then
			local ghostDir = toGhost.Unit
			local sideways = aimDir - ghostDir * aimDir:Dot(ghostDir) -- на сколько курсор уехал вбок
			targetBend = sideways * distance * BEND_STRENGTH

			local angle = math.deg(math.acos(math.clamp(aimDir:Dot(ghostDir), -1, 1)))
			local danger = math.clamp(angle / getBreakAngle(), 0, 1)
			color = baseColor:Lerp(DANGER_COLOR, danger)
			endPos = ghostPos
		end
	end

	if not endPos then
		-- Захвата нет: луч просто тянется к курсору (не дальше дальности оружия)
		endPos = startPos + aimDir * math.min(toAim.Magnitude, getRange())
	end

	-- Изгиб меняется плавно, поэтому луч "тянется" за мышью как упругая верёвка
	bend = bend:Lerp(targetBend, 1 - math.exp(-BEND_SMOOTHNESS * dt))
	local control = (startPos + endPos) / 2 + bend

	local previous = startPos
	for i = 1, BEAM_SEGMENTS do
		local point = bezier(startPos, control, endPos, i / BEAM_SEGMENTS)
		local length = (point - previous).Magnitude
		local part = segments[i]

		if length > 0.001 then
			part.Size = Vector3.new(BEAM_THICKNESS, BEAM_THICKNESS, length)
			part.CFrame = CFrame.lookAt(previous, point) * CFrame.new(0, 0, -length / 2)
			part.Color = color
			if part.Parent ~= workspace then
				part.Parent = workspace
			end
		elseif part.Parent then
			part.Parent = nil
		end
		previous = point
	end

	-- Подсветка захваченного призрака
	if lockedGhost then
		highlight.Adornee = lockedGhost
		highlight.FillColor = color
		highlight.Enabled = true
	else
		highlight.Enabled = false
	end
end

-- ===== ПОЛОСКА СТОЙКОСТИ НАД ПРИЗРАКОМ =====
local barGui = Instance.new("BillboardGui")
barGui.Name = "GhostStaminaBar"
barGui.Size = UDim2.fromOffset(120, 14)
barGui.StudsOffset = Vector3.new(0, 3.5, 0)
barGui.AlwaysOnTop = true
barGui.Enabled = false
barGui.Parent = playerGui

local barBack = Instance.new("Frame")
barBack.Size = UDim2.fromScale(1, 1)
barBack.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
barBack.BorderSizePixel = 0
barBack.Parent = barGui

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(1, 1)
barFill.BackgroundColor3 = BEAM_COLOR
barFill.BorderSizePixel = 0
barFill.Parent = barBack

-- Сервер сообщает, кого держит луч (nil = никого)
beamResult.OnClientEvent:Connect(function(ghost)
	targetGhost = ghost
	lastResultTime = os.clock()
end)

-- ===== ОКНО РЕЗУЛЬТАТА ПОИМКИ =====
local popupGui = Instance.new("ScreenGui")
popupGui.Name = "CatchPopup"
popupGui.ResetOnSpawn = false
popupGui.IgnoreGuiInset = true
popupGui.Parent = playerGui

local holder = Instance.new("Frame")
holder.AnchorPoint = Vector2.new(0.5, 0.5)
holder.Position = UDim2.fromScale(0.5, 0.3)
holder.Size = UDim2.fromOffset(460, 170)
holder.BackgroundTransparency = 1
holder.Parent = popupGui

local popupScale = Instance.new("UIScale")
popupScale.Parent = holder

local function makeLabel(yScale: number, heightScale: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Position = UDim2.fromScale(0, yScale)
	label.Size = UDim2.fromScale(1, heightScale)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 1
	label.TextTransparency = 1
	label.Parent = holder
	return label
end

local oddsLabel = makeLabel(0, 0.42)
local nameLabel = makeLabel(0.42, 0.32)
local modifierLabel = makeLabel(0.74, 0.26)

local popupToken = 0

local function setLabel(label: TextLabel, text: string, color: Color3)
	label.Text = text
	label.TextColor3 = color
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0
end

local ROLL_TIME = 1.3 -- сколько секунд "крутится" ролл

ghostCaught.OnClientEvent:Connect(function(info)
	popupToken += 1
	local myToken = popupToken

	playSound(GhostConfig.Sounds.Roll)

	-- Прокрутка: названия редкостей быстро сменяют друг друга
	popupScale.Scale = 0.6
	TweenService:Create(popupScale, TweenInfo.new(0.2), { Scale = 1 }):Play()
	modifierLabel.TextTransparency = 1
	modifierLabel.TextStrokeTransparency = 1
	setLabel(oddsLabel, "[1 в ?]", Color3.fromRGB(200, 160, 255))

	local rollEnd = os.clock() + ROLL_TIME
	while os.clock() < rollEnd do
		if myToken ~= popupToken then
			return
		end
		local random = GhostConfig.Rarities[math.random(#GhostConfig.Rarities)]
		setLabel(nameLabel, random.DisplayName, random.Color)
		task.wait(0.07)
	end
	if myToken ~= popupToken then
		return
	end

	-- Результат
	playSound(GhostConfig.Sounds.Reveal)
	setLabel(oddsLabel, ("[1 в %d]"):format(info.Odds), Color3.fromRGB(200, 160, 255))
	setLabel(nameLabel, info.RarityName, info.Color)
	if info.ModifierName then
		setLabel(modifierLabel, info.ModifierName, Color3.fromRGB(255, 220, 90))
	end

	-- Эффект "выпрыгивания"
	popupScale.Scale = 0.5
	TweenService:Create(popupScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	-- Через пару секунд плавно прячем (если за это время не выпал новый призрак)
	task.delay(2.5, function()
		if myToken ~= popupToken then
			return
		end
		for _, label in ipairs({ oddsLabel, nameLabel, modifierLabel }) do
			TweenService:Create(label, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end)

-- ===== ГЛАВНЫЙ ЦИКЛ КЛИЕНТА =====
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()

	-- Убрал фонарь из руки (клавиша слота) или умер: огонь прекращается
	if firing and not getEquippedWeaponTool() then
		firing = false
	end

	-- Захват действует, пока сервер его подтверждает
	local ghost = targetGhost
	local locked = firing and ghost ~= nil and ghost.Parent ~= nil and now - lastResultTime < 0.35

	if firing then
		local aimPoint = getAimPoint()
		local startPos = getBeamStart()
		if startPos then
			drawBeam(startPos, aimPoint, if locked then ghost else nil, dt)
		else
			hideBeam()
		end

		if now - lastSend >= SEND_INTERVAL then
			lastSend = now
			beamFire:FireServer(aimPoint)
		end
	else
		hideBeam()
		highlight.Enabled = false
		bend = Vector3.zero
	end

	-- Полоска стойкости над захваченным призраком
	if locked and ghost and ghost.PrimaryPart then
		local maxStamina = ghost:GetAttribute("MaxStamina") or 1
		local stamina = ghost:GetAttribute("Stamina") or 0
		barGui.Adornee = ghost.PrimaryPart
		barFill.Size = UDim2.fromScale(math.clamp(stamina / maxStamina, 0, 1), 1)
		barGui.Enabled = true
	else
		barGui.Enabled = false
	end
end)
