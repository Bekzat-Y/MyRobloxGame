-- Script (обычный Script): ServerScriptService > GhostSpawner
-- Спавнит призраков в зонах и двигает их по разным траекториям.
-- Модели призраков берутся из ServerStorage > GhostTemplates (любые Model).
-- Если модели нет, используется простой шарик-заглушка.
-- Редкость тут НЕ роллится: она определяется в момент поимки.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))

-- ===== НАСТРОЙКИ МОДЕЛЕЙ =====
local GHOST_SCALE = 0.25             -- размер призрака (1 = как в модели, 2 = вдвое больше)
local MODEL_ROTATION_OFFSET = 0   -- если модель летит боком/задом, поставь 90, 180 или -90
-- ===== НАСТРОЙКИ ДВИЖЕНИЯ =====
local HOVER_MIN = 3           -- минимальная высота полёта над зоной
local HOVER_MAX = 6           -- максимальная высота
local WANDER_SPEED = 7        -- скорость в режиме "блуждание" (studs/сек)
local WAVE_AMPLITUDE = 6      -- ширина "змейки" при блуждании
local BOB_AMPLITUDE = 0.8     -- покачивание вверх-вниз
local SMOOTHNESS = 8          -- плавность следования по траектории (больше = резче)
local SMOOTH_MIN = 1.5        -- плавность в начале смены стиля (мягкий разгон)
local TRANSITION_TIME = 1.5   -- за сколько секунд призрак "выходит" на новую траекторию
local PATTERN_TIME_MIN = 6    -- как долго держится один стиль полёта (сек)
local PATTERN_TIME_MAX = 14
local CIRCLE_RADIUS_MIN = 4   -- радиус кругов
local CIRCLE_RADIUS_MAX = 10
local PATTERNS = { "Orbit", "Figure8", "Wander" }
local LOCKED_SPEED_MULT = 1   -- скорость призрака в захвате (1 = как обычно, 0.5 = вдвое медленнее)
-- ===== НАСТРОЙКИ БРОСКА (выпуск из мешка) =====
local THROW_SPEED = 40        -- скорость полёта брошенной сущности (studs/сек)
local THROW_ARC_HEIGHT = 8    -- высота дуги броска
-- ================================================

local zonesFolder = workspace:WaitForChild("Zones")

local ghostsFolder = Instance.new("Folder")
ghostsFolder.Name = "Ghosts"
ghostsFolder.Parent = workspace

-- Выпущенные игроками сущности живут в отдельной папке, луч их не видит, поэтому поймать их снова нельзя
local ownedFolder = Instance.new("Folder")
ownedFolder.Name = "OwnedGhosts"
ownedFolder.Parent = workspace

local activeGhosts = {}

-- ===== МОДЕЛИ ПРИЗРАКОВ =====

-- Готовим модель из Toolbox: убираем скрипты (в чужих моделях бывают вредоносные),
-- закрепляем все части, отключаем столкновения, задаём PrimaryPart.
local function prepareTemplate(model: Model)
	local biggest: BasePart? = nil
	local biggestVolume = 0

	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Humanoid") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			local volume = d.Size.X * d.Size.Y * d.Size.Z
			if volume > biggestVolume then
				biggestVolume = volume
				biggest = d
			end
		end
	end

	if not model.PrimaryPart and biggest then
		model.PrimaryPart = biggest
	end
end

local templateList = {}
local templatesByName = {} -- [имя модели] = подготовленная копия
local templatesFolder = ServerStorage:FindFirstChild("GhostTemplates")
if templatesFolder then
	for _, child in ipairs(templatesFolder:GetChildren()) do
		if child:IsA("Model") then
			local copy = child:Clone()
			prepareTemplate(copy)
			table.insert(templateList, copy)
			templatesByName[child.Name] = copy
		else
			warn(("GhostSpawner: %s в GhostTemplates пропущен (нужна Model, а не %s)"):format(child.Name, child.ClassName))
		end
	end
end

local foundNames = {}
for name in pairs(templatesByName) do
	table.insert(foundNames, "[" .. name .. "]")
end
print(("GhostSpawner: моделей призраков найдено: %d %s"):format(#templateList, table.concat(foundNames, " ")))

-- Призрак-заглушка, пока нет настоящих моделей
local function buildPlaceholder(): Model
	local model = Instance.new("Model")
	model.Name = "Ghost"

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(3, 3, 3)
	body.Material = Enum.Material.Neon
	body.Color = Color3.fromRGB(235, 245, 255)
	body.Transparency = 0.25
	body.Anchored = true
	body.CanCollide = false
	body.Parent = model

	for _, x in ipairs({ -0.6, 0.6 }) do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(0.5, 0.5, 0.5)
		eye.Color = Color3.new(0, 0, 0)
		eye.Anchored = true
		eye.CanCollide = false
		eye.CFrame = body.CFrame * CFrame.new(x, 0.3, -1.3)
		eye.Parent = model
	end

	model.PrimaryPart = body
	return model
end

-- ===== ТРАЕКТОРИИ =====

-- Случайная точка на верхней грани зоны (inset = отступ от краёв).
-- Зону лучше не вращать.
local function randomPoint(zonePart: BasePart, inset: number): Vector3
	local size = zonePart.Size
	local pos = zonePart.Position
	local hx = math.max(size.X / 2 - inset, 0)
	local hz = math.max(size.Z / 2 - inset, 0)
	return Vector3.new(
		pos.X + (math.random() * 2 - 1) * hx,
		pos.Y + size.Y / 2,
		pos.Z + (math.random() * 2 - 1) * hz
	)
end

-- Выбираем новый стиль полёта
local function startPattern(data, currentPos: Vector3)
	data.Pattern = PATTERNS[math.random(#PATTERNS)]
	data.Timer = PATTERN_TIME_MIN + math.random() * (PATTERN_TIME_MAX - PATTERN_TIME_MIN)
	data.Angle = math.random() * math.pi * 2
	-- направление вращения случайное: по или против часовой
	data.AngularSpeed = (if math.random() < 0.5 then -1 else 1) * (0.6 + math.random() * 0.8)
	data.Blend = 0 -- начинаем мягкий переход на новую траекторию

	local up = Vector3.new(0, data.Height, 0)
	if data.Pattern == "Wander" then
		data.BasePos = currentPos
		data.Target = randomPoint(data.ZonePart, 4) + up
	else
		data.Radius = CIRCLE_RADIUS_MIN + math.random() * (CIRCLE_RADIUS_MAX - CIRCLE_RADIUS_MIN)
		data.Center = randomPoint(data.ZonePart, data.Radius + 2) + up
	end
end

-- Где призрак должен быть сейчас по своей траектории
local function computeDesired(data, dt: number, t: number): Vector3
	local desired
	if data.Pattern == "Orbit" then
		data.Angle += data.AngularSpeed * dt
		desired = data.Center
			+ Vector3.new(math.cos(data.Angle) * data.Radius, 0, math.sin(data.Angle) * data.Radius)
	elseif data.Pattern == "Figure8" then
		data.Angle += data.AngularSpeed * 0.7 * dt
		desired = data.Center
			+ Vector3.new(math.sin(data.Angle) * data.Radius, 0, math.sin(data.Angle * 2) * data.Radius * 0.5)
	else -- Wander: летит к цели "змейкой"
		local toTarget = data.Target - data.BasePos
		local dir = if toTarget.Magnitude > 0.01 then toTarget.Unit else Vector3.zAxis
		if toTarget.Magnitude < 1 then
			data.Target = randomPoint(data.ZonePart, 4) + Vector3.new(0, data.Height, 0)
		else
			data.BasePos += dir * math.min(WANDER_SPEED * dt, toTarget.Magnitude)
		end
		local side = dir:Cross(Vector3.yAxis)
		desired = data.BasePos + side * math.sin(t * 1.8 + data.Phase) * WAVE_AMPLITUDE
	end

	-- Покачивание вверх-вниз для всех стилей
	return desired + Vector3.new(0, math.sin(t * 2 + data.Phase) * BOB_AMPLITUDE, 0)
end

-- ===== СПАВН =====

local function countAlive(zoneName: string): number
	local count = 0
	for _, data in pairs(activeGhosts) do
		if data.Zone == zoneName then
			count += 1
		end
	end
	return count
end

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

-- Подпись над сущностью на площадке: сколько монет в секунду она приносит и чья она
local function addIncomeLabel(ghost: Model)
	local anchor = ghost.PrimaryPart
	if not anchor then
		return
	end

	local color = Color3.new(1, 1, 1)
	for _, rarity in ipairs(GhostConfig.Rarities) do
		if rarity.Name == ghost:GetAttribute("Rarity") then
			color = rarity.Color
			break
		end
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "IncomeLabel"
	gui.Size = UDim2.fromOffset(160, 46)
	gui.StudsOffset = Vector3.new(0, 2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 90
	gui.Adornee = anchor
	gui.Parent = anchor

	local incomeLabel = Instance.new("TextLabel")
	incomeLabel.Size = UDim2.new(1, 0, 0.6, 0)
	incomeLabel.BackgroundTransparency = 1
	incomeLabel.Font = Enum.Font.FredokaOne
	incomeLabel.TextScaled = true
	incomeLabel.TextColor3 = color
	incomeLabel.TextStrokeTransparency = 0
	incomeLabel.Text = ("+%s/сек"):format(formatNumber(ghost:GetAttribute("Income") or 0))
	incomeLabel.Parent = gui

	local ownerLabel = Instance.new("TextLabel")
	ownerLabel.Position = UDim2.fromScale(0, 0.6)
	ownerLabel.Size = UDim2.new(1, 0, 0.4, 0)
	ownerLabel.BackgroundTransparency = 1
	ownerLabel.Font = Enum.Font.GothamMedium
	ownerLabel.TextScaled = true
	ownerLabel.TextColor3 = Color3.fromRGB(220, 225, 240)
	ownerLabel.TextStrokeTransparency = 0.5
	ownerLabel.Text = tostring(ghost:GetAttribute("OwnerName") or "")
	ownerLabel.Parent = gui
end

-- Зона, в которой "родом" этот тип (по ModelName). Нужна, чтобы у выпущенного
-- из мешка демона была стойкость демона, а не площадки.
local function zoneForType(typeName: string)
	for _, zone in pairs(GhostConfig.Zones) do
		if zone.ModelName == typeName then
			return zone
		end
	end
	return nil
end

-- options (необязательно): Type = имя модели, Attributes = готовые атрибуты
-- (редкость и т.д. у выпущенных из мешка), ThrowFrom = откуда бросили
local function spawnGhost(zoneName: string, zone, zonePart: BasePart, options)
	options = options or {}
	local typeName = options.Type or zone.ModelName

	local template
	if typeName then
		template = templatesByName[typeName]
	elseif #templateList > 0 then
		template = templateList[math.random(#templateList)]
	end
	local ghost: Model = if template then template:Clone() else buildPlaceholder()
	if GHOST_SCALE ~= 1 then
		ghost:ScaleTo(GHOST_SCALE)
	end

	local staminaZone = (typeName and zoneForType(typeName)) or zone
	ghost:SetAttribute("Zone", zoneName)
	ghost:SetAttribute("Type", typeName or "Ghost")
	ghost:SetAttribute("MaxStamina", staminaZone.GhostStamina)
	ghost:SetAttribute("Stamina", staminaZone.GhostStamina)
	if options.Attributes then
		for key, value in pairs(options.Attributes) do
			ghost:SetAttribute(key, value)
		end
	end
	CollectionService:AddTag(ghost, "Ghost")

	local lookAngle = math.random() * math.pi * 2
	local data = {
		Zone = zoneName,
		ZonePart = zonePart,
		Height = HOVER_MIN + math.random() * (HOVER_MAX - HOVER_MIN),
		Phase = math.random() * math.pi * 2, -- чтобы призраки качались не синхронно
		Look = Vector3.new(math.cos(lookAngle), 0, math.sin(lookAngle)),
		Vel = Vector3.zero,
	}

	-- Сначала выбираем траекторию, потом ставим призрака ПРЯМО НА неё:
	-- так при появлении его ничего не "дёргает".
	local roughStart = randomPoint(zonePart, 4) + Vector3.new(0, data.Height, 0)
	startPattern(data, roughStart)
	data.Blend = 1
	local startPos = computeDesired(data, 0, os.clock())

	if options.ThrowFrom then
		-- Брошенная сущность летит по дуге от игрока к своей траектории
		local distance = (startPos - options.ThrowFrom).Magnitude
		data.Throw = {
			From = options.ThrowFrom,
			To = startPos,
			Start = os.clock(),
			Duration = math.clamp(distance / THROW_SPEED, 0.8, 2.5),
		}
		ghost:PivotTo(CFrame.new(options.ThrowFrom))
	else
		ghost:PivotTo(CFrame.new(startPos))
	end

	local isOwned = ghost:GetAttribute("OwnerId") ~= nil
	ghost.Parent = if isOwned then ownedFolder else ghostsFolder
	if isOwned then
		addIncomeLabel(ghost)
	end
	activeGhosts[ghost] = data

	ghost.Destroying:Connect(function()
		activeGhosts[ghost] = nil
	end)
end

-- Запрос на выпуск сущности из мешка (шлёт CatchService)
local spawnEvent = Instance.new("BindableEvent")
spawnEvent.Name = "SpawnGhostEvent"
spawnEvent.Parent = ServerStorage

spawnEvent.Event:Connect(function(zoneName, typeName, throwFrom, attributes)
	local zone = GhostConfig.Zones[zoneName]
	local zonePart = zonesFolder:FindFirstChild(zoneName)
	if not zone or not zonePart then
		warn(("GhostSpawner: не могу выпустить сущность, нет зоны/бруска %s"):format(tostring(zoneName)))
		return
	end
	spawnGhost(zoneName, zone, zonePart, {
		Type = typeName,
		ThrowFrom = throwFrom,
		Attributes = attributes,
	})
end)

-- ===== ДВИЖЕНИЕ: все призраки в одном цикле =====
local rotationOffset = CFrame.Angles(0, math.rad(MODEL_ROTATION_OFFSET), 0)

RunService.Heartbeat:Connect(function(rawDt)
	local dt = math.max(rawDt, 1 / 240)
	local t = os.clock()

	for ghost, data in pairs(activeGhosts) do
		local pos = ghost:GetPivot().Position

		-- Пойманный призрак (его сейчас затягивает в фонарь) не двигаем
		if ghost:GetAttribute("Caught") then
			continue
		end

		-- Бросок из мешка: летит по дуге, потом переходит на обычную траекторию
		if data.Throw then
			local throw = data.Throw
			local alpha = math.min((t - throw.Start) / throw.Duration, 1)
			local flat = throw.From:Lerp(throw.To, alpha)
			local newPos = flat + Vector3.new(0, math.sin(alpha * math.pi) * THROW_ARC_HEIGHT, 0)

			local dir = throw.To - throw.From
			local flatDir = Vector3.new(dir.X, 0, dir.Z)
			if flatDir.Magnitude > 0.01 then
				data.Look = flatDir.Unit
			end
			ghost:PivotTo(CFrame.lookAt(newPos, newPos + data.Look) * rotationOffset)

			if alpha >= 1 then
				data.Throw = nil
				data.Blend = 0
			end
			continue
		end

		-- В захвате призрак продолжает двигаться (скорость можно изменить через LOCKED_SPEED_MULT)
		local pathDt = if ghost:GetAttribute("LockedBy") then dt * LOCKED_SPEED_MULT else dt

		data.Timer -= pathDt
		if data.Timer <= 0 then
			startPattern(data, pos)
		end
		data.Blend = math.min(data.Blend + dt / TRANSITION_TIME, 1)

		local desired = computeDesired(data, pathDt, t)

		-- В начале нового стиля призрак движется мягко, потом набирает "резкость"
		local ease = data.Blend * data.Blend
		local rate = SMOOTH_MIN + (SMOOTHNESS - SMOOTH_MIN) * ease
		local newPos = pos:Lerp(desired, 1 - math.exp(-rate * dt))

		-- Направление взгляда считаем по сглаженной скорости, чтобы не дрожало
		local velocity = (newPos - pos) / dt
		data.Vel = data.Vel:Lerp(velocity, 1 - math.exp(-5 * dt))
		local flatVel = Vector3.new(data.Vel.X, 0, data.Vel.Z)
		if flatVel.Magnitude > 0.5 then
			local blended = data.Look:Lerp(flatVel.Unit, 1 - math.exp(-6 * dt))
			if blended.Magnitude > 0.01 then
				data.Look = blended.Unit
			end
		end

		-- Лёгкий наклон набок для живости
		local sway = CFrame.Angles(0, 0, math.sin(t * 2.5 + data.Phase) * 0.12)
		ghost:PivotTo(CFrame.lookAt(newPos, newPos + data.Look) * sway * rotationOffset)
	end
end)

-- ===== ЦИКЛ СПАВНА ДЛЯ КАЖДОЙ ЗОНЫ =====
for zoneName, zone in pairs(GhostConfig.Zones) do
	local zonePart = zonesFolder:FindFirstChild(zoneName)
	if not zonePart then
		warn(("GhostSpawner: в Workspace.Zones нет Part с именем %s"):format(zoneName))
		continue
	end
	if zone.ModelName and not templatesByName[zone.ModelName] then
		warn(("GhostSpawner: для %s нужна модель %q в ServerStorage.GhostTemplates, пока будет шарик-заглушка"):format(zoneName, zone.ModelName))
	end
	if zone.AutoSpawn == false then
		continue -- например, площадка выпуска: призраки там сами не появляются
	end

	task.spawn(function()
		while true do
			-- Зоны события работают, только пока идёт это событие
			local open = not zone.EventOnly or workspace:GetAttribute("ActiveEvent") == zone.EventOnly
			if open then
				if countAlive(zoneName) < zone.MaxGhosts then
					spawnGhost(zoneName, zone, zonePart)
				end
			else
				-- Событие закончилось: свободные призраки исчезают (выпущенные игроками остаются)
				for ghost, data in pairs(activeGhosts) do
					if data.Zone == zoneName then
						ghost:Destroy()
					end
				end
			end
			task.wait(zone.RespawnTime)
		end
	end)
end
