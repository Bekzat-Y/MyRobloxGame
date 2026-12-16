-- Script (обычный Script): ServerScriptService > CatchService
-- Сервер сам проверяет попадания, держит захват, считает урон, кладёт пойманных в мешок,
-- выпускает их на площадку (там они приносят монеты) и забирает обратно.
-- Клиент только присылает "куда целюсь".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

-- ===== НАСТРОЙКИ =====
local REQUIRE_SENSITIVITY = true  -- true = нельзя ловить в зоне, пока не хватает Чувствительности
                                   -- (её качают на тренировочном манекене)
local PAD_NAME = "ReleasePad"     -- имя бруска-площадки в Workspace.Zones
local MIN_FIRE_INTERVAL = 0.07    -- защита от спама запросами (сек)
local MAX_TICK_GAP = 0.3          -- пауза дольше этой = луч включили заново
local FIRST_TICK = 0.1            -- сколько "времени урона" даём за первый запрос луча
local LOCK_TIMEOUT = 0.5          -- если луч молчит дольше (отпустил кнопку), захват снимается
local LOCK_RANGE_MULT = 1.25      -- захват рвётся, если цель дальше дальности луча * это число
local MIN_EFFICIENCY = 0.5        -- на грани срыва захвата урон падает до этой доли (в центре = 100%)
local REGEN_PER_SEC = 0.15        -- какую долю стойкости в секунду восстанавливает призрак без захвата
-- =====================

-- Каналы связи клиент <-> сервер (создаём сами, вручную ничего делать не нужно)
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

local beamFire = getRemote("BeamFire")           -- клиент -> сервер: "луч включён, целюсь сюда"
local beamResult = getRemote("BeamResult")       -- сервер -> клиент: "захвачен этот призрак" / nil
local ghostCaught = getRemote("GhostCaught")     -- сервер -> клиент: результат ролла при поимке
local bagRequest = getRemote("BagRequest")       -- клиент -> сервер: "пришли мне содержимое мешка"
local bagUpdate = getRemote("BagUpdate")         -- сервер -> клиент: мешок и площадка
local releaseRemote = getRemote("ReleaseGhost")  -- клиент -> сервер: "брось сущность из мешка на площадку"
local takeBackRemote = getRemote("TakeBackGhost") -- клиент -> сервер: "забери сущность с площадки в мешок"
local notifyRemote = getRemote("Notify")         -- сервер -> клиент: короткое сообщение на экран
local indexUpdate = getRemote("IndexUpdate")     -- сервер -> клиент: что открыто в Индексе

-- Другие скрипты (магазин) просят обновить мешок через это событие
local syncBagEvent = Instance.new("BindableEvent")
syncBagEvent.Name = "SyncBagEvent"
syncBagEvent.Parent = ServerStorage

local ghostsFolder = workspace:WaitForChild("Ghosts")             -- свободные призраки (их можно ловить)
local ownedFolder = workspace:WaitForChild("OwnedGhosts")         -- уже пойманные игроками (ловить НЕЛЬЗЯ)
local zonesFolder = workspace:WaitForChild("Zones")
local spawnEvent = ServerStorage:WaitForChild("SpawnGhostEvent")  -- создаёт GhostSpawner

-- Луч видит только свободных призраков, поэтому выпущенных на площадку поймать нельзя
local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Include
raycastParams.FilterDescendantsInstances = { ghostsFolder }

-- ===== ВСПОМОГАТЕЛЬНОЕ =====
local function findByName(list, name)
	for _, item in ipairs(list) do
		if item.Name == name then
			return item
		end
	end
	return nil
end

-- kind: nil = обычное (красное, для ошибок), "good" = зелёное, "gem" = голубое (алмазы)
local function notify(player: Player, text: string, kind: string?)
	notifyRemote:FireClient(player, text, kind)
end

-- Чтобы одно и то же сообщение не спамило каждые 0.1 сек
local function notifyThrottled(player: Player, data, text: string)
	local now = os.clock()
	if now - (data.LastNotice or 0) < 2 then
		return
	end
	data.LastNotice = now
	notify(player, text)
end

-- Описание сущности для интерфейса
local function describe(entry)
	local rarity = findByName(GhostConfig.Rarities, entry.Rarity)
	local modifier = if entry.Modifier then findByName(GhostConfig.Modifiers, entry.Modifier) else nil
	return {
		Id = entry.Id,
		TypeName = GhostConfig.TypeNames[entry.Type] or entry.Type,
		RarityName = if rarity then rarity.DisplayName else entry.Rarity,
		Color = if rarity then rarity.Color else Color3.new(1, 1, 1),
		ModifierName = if modifier then modifier.DisplayName else nil,
		Income = entry.Income,
	}
end

-- Отправляем клиенту актуальные мешок и площадку
local function syncBag(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local stats = PlayerData.GetStats(player)

	local bagItems, padItems = {}, {}
	for _, entry in ipairs(data.Bag) do
		table.insert(bagItems, describe(entry))
	end
	for _, entry in ipairs(data.Pad) do
		table.insert(padItems, describe(entry))
	end
	bagUpdate:FireClient(player, bagItems, stats.BagCapacity, padItems, stats.PadSlots)
	indexUpdate:FireClient(player, data.Index)
end

syncBagEvent.Event:Connect(syncBag)
bagRequest.OnServerEvent:Connect(syncBag)

-- Выпускаем сущность на площадку (визуально). Она принадлежит игроку и ловле не подлежит.
local function spawnPadGhost(player: Player, entry, throwFrom: Vector3?)
	spawnEvent:Fire(PAD_NAME, entry.Type, throwFrom, {
		Rarity = entry.Rarity,
		Modifier = entry.Modifier,
		Income = entry.Income,
		OwnerId = player.UserId,
		OwnerName = player.DisplayName,
		EntryId = entry.Id,
	})
end

-- ===== ОРУЖИЕ В РУКАХ (Tool) =====

-- Необязательно: свою модель оружия из Toolbox можно положить в
-- ServerStorage > WeaponTemplates под именем оружия (например "Flashlight").
-- Это должен быть Tool с деталью Handle.
local weaponTemplates = ServerStorage:FindFirstChild("WeaponTemplates")

-- Простой фонарь из деталей (если своей модели нет). Передний конец = -Z.
local function buildDefaultFlashlight(): Tool
	local tool = Instance.new("Tool")
	tool.RequiresHandle = true

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.45, 0.45, 1.5)
	handle.Color = Color3.fromRGB(60, 65, 80)
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Parent = tool

	local lens = Instance.new("Part")
	lens.Name = "Lens"
	lens.Shape = Enum.PartType.Cylinder
	lens.Size = Vector3.new(0.2, 0.8, 0.8) -- X = толщина, Y и Z = диаметр
	lens.Color = Color3.fromRGB(120, 220, 255)
	lens.Material = Enum.Material.Neon
	lens.CanCollide = false
	lens.Massless = true
	lens.CFrame = handle.CFrame * CFrame.new(0, 0, -0.8) * CFrame.Angles(0, math.rad(90), 0)
	lens.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = lens
	weld.Parent = handle

	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Range = 18
	light.Angle = 55
	light.Brightness = 2
	light.Color = lens.Color
	light.Parent = handle

	return tool
end

local function createWeaponTool(weaponName: string, skinId: string): Tool
	local weapon = GhostConfig.Weapons[weaponName]
	local template = weaponTemplates and weaponTemplates:FindFirstChild(weaponName)

	local tool: Tool
	if template and template:IsA("Tool") then
		tool = template:Clone()
		-- Скрипты из чужих моделей убираем
		for _, d in ipairs(tool:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
	else
		tool = buildDefaultFlashlight()
	end

	tool.Name = weapon.DisplayName -- это название видно в хотбаре
	tool.CanBeDropped = false
	tool.ToolTip = weapon.DisplayName
	tool:SetAttribute("WeaponName", weaponName)
	PlayerData.ApplySkin(tool, skinId)
	return tool
end

-- Выдаём оружие при каждом появлении персонажа и сразу берём в руку
local function giveWeapon(player: Player, character: Model)
	local data = PlayerData.Get(player)
	if not data then
		return
	end

	local backpack = player:WaitForChild("Backpack")
	local humanoid = character:WaitForChild("Humanoid")
	if not character.Parent or not PlayerData.Get(player) then
		return
	end

	local tool = createWeaponTool(data.Weapon, data.EquippedSkin)
	tool.Parent = backpack
	humanoid:EquipTool(tool)
end

-- ===== ЗАХВАТ И ПОИМКА =====

-- Снять захват с призрака (reason: "break" = сорвался, "range" = далеко, nil = тихо)
local function releaseLock(player: Player, data, reason: string?)
	local ghost = data.Lock
	data.Lock = nil
	if ghost and ghost.Parent then
		ghost:SetAttribute("LockedBy", nil)
	end
	if reason then
		beamResult:FireClient(player, nil, reason)
		if reason == "break" then
			notify(player, "Захват сорван! Держи курсор ближе к цели.")
		elseif reason == "range" then
			notify(player, "Цель слишком далеко!")
		end
	end
end

-- Из любой детали призрака находим саму модель призрака (прямой потомок папки Ghosts)
local function getGhost(part: Instance): Model?
	local current: Instance? = part
	while current and current.Parent ~= ghostsFolder do
		current = current.Parent
	end
	if current and current:IsA("Model") then
		return current
	end
	return nil
end

-- Эффект поимки: призрак уменьшается и улетает в линзу фонаря, потом исчезает
local function suckIn(ghost: Model, target: BasePart?)
	task.spawn(function()
		local steps = 8
		local startPivot = ghost:GetPivot()
		local rotation = startPivot.Rotation
		local startPos = startPivot.Position
		local baseScale = ghost:GetScale()

		for i = 1, steps do
			if not ghost.Parent then
				return
			end
			local alpha = i / steps
			local goal = if target and target.Parent then target.Position else startPos
			ghost:PivotTo(CFrame.new(startPos:Lerp(goal, alpha * alpha)) * rotation)
			ghost:ScaleTo(math.max(baseScale * (1 - alpha), 0.01))
			task.wait(0.04)
		end
		ghost:Destroy()
	end)
end

-- Призрак пойман: роллим редкость и модификатор (с учётом удачи) и кладём в мешок
local function catchGhost(player: Player, ghost: Model)
	if ghost:GetAttribute("Caught") then
		return
	end

	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local stats = PlayerData.GetStats(player)

	if #data.Bag >= stats.BagCapacity then
		releaseLock(player, data, nil)
		ghost:SetAttribute("Stamina", 1)
		notify(player, "Мешок полон! Выпусти кого-нибудь (клавиша B).")
		return
	end

	ghost:SetAttribute("Caught", true)
	releaseLock(player, data, nil)

	local rarity = GhostConfig.RollRarity(stats.Luck)
	local modifier = GhostConfig.RollModifier(stats.Luck)

	-- Индекс: первая поимка этого типа и редкости даёт бонус
	local typeName = ghost:GetAttribute("Type") or "Ghost"
	local indexKey = typeName .. ":" .. rarity.Name
	local isNew = not data.Index[indexKey]
	if isNew then
		data.Index[indexKey] = true
		local reward = math.floor(rarity.Income * GhostConfig.DiscoveryRewardMult)
		data.Money += reward

		-- Алмазы за редкую запись и за полный набор вида
		local gems = GhostConfig.DiscoveryDiamonds[rarity.Name] or 0
		local complete = true
		for _, r in ipairs(GhostConfig.Rarities) do
			if not data.Index[typeName .. ":" .. r.Name] then
				complete = false
				break
			end
		end
		if complete then
			gems += GhostConfig.TypeCompleteDiamonds
		end
		data.Diamonds += gems
		PlayerData.Publish(player)

		local text = ("Новая запись в Индексе! +%d монет"):format(reward)
		if gems > 0 then
			text ..= (", +%d ◆"):format(gems)
		end
		if complete then
			text ..= " (полный набор вида!)"
		end
		notify(player, text, if gems > 0 then "gem" else "good")
	end

	local zone = GhostConfig.Zones[ghost:GetAttribute("Zone")]

	-- Алмазы: редкая добыча при поимке (в событийных зонах шанс выше)
	local drop = GhostConfig.DiamondDrops[rarity.Name]
	if drop then
		local chance = drop.Chance * (if zone and zone.DiamondMult then zone.DiamondMult else 1)
		if math.random() < chance then
			local amount = math.random(drop.Min, drop.Max)
			data.Diamonds += amount
			PlayerData.Publish(player)
			notify(player, ("Выпали алмазы! +%d ◆"):format(amount), "gem")
		end
	end

	local income = rarity.Income
		* (if zone then zone.IncomeMult else 1)
		* (if modifier then modifier.IncomeMult else 1)

	table.insert(data.Bag, {
		Id = data.NextId,
		Type = ghost:GetAttribute("Type") or "Ghost",
		Rarity = rarity.Name,
		Modifier = if modifier then modifier.Name else nil,
		Income = income,
	})
	data.NextId += 1

	ghostCaught:FireClient(player, {
		Type = ghost:GetAttribute("Type"),
		RarityName = rarity.DisplayName,
		Color = rarity.Color,
		-- Шансы заданы в процентах (в сумме 100), поэтому "1 из N" = 100 / шанс
		Odds = math.max(1, math.floor(100 / rarity.Chance + 0.5)),
		ModifierName = if modifier then modifier.DisplayName else nil,
		Income = income,
		IsNew = isNew,
	})
	syncBag(player)

	-- Втягиваем призрака в линзу фонаря (спавнер заметит исчезновение и создаст нового)
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local lens = tool and (tool:FindFirstChild("Lens") or tool:FindFirstChild("Handle"))
	suckIn(ghost, if lens and lens:IsA("BasePart") then lens else nil)
end

-- ===== ИГРОКИ =====
local function onPlayerAdded(player: Player)
	task.spawn(function()
		local data = PlayerData.Wait(player) -- ждём загрузки сохранения
		if not data then
			return
		end

		player.CharacterAdded:Connect(function(character)
			giveWeapon(player, character)
		end)
		if player.Character then
			task.spawn(giveWeapon, player, player.Character)
		end

		-- Возвращаем на площадку сущностей, которые игрок оставил там в прошлый раз
		for _, entry in ipairs(data.Pad) do
			spawnPadGhost(player, entry, nil)
		end
		syncBag(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	local data = PlayerData.Get(player)
	if data then
		releaseLock(player, data, nil)
	end
	-- Убираем с площадки сущностей вышедшего игрока (в сохранении они остаются)
	for _, ghost in ipairs(ownedFolder:GetChildren()) do
		if ghost:GetAttribute("OwnerId") == player.UserId then
			ghost:Destroy()
		end
	end
end)

-- ===== ОБРАБОТКА ЛУЧА =====
beamFire.OnServerEvent:Connect(function(player, aimPoint)
	local data = PlayerData.Get(player)
	if not data then
		return
	end

	-- Проверяем, что нам прислали нормальную точку, а не мусор
	if typeof(aimPoint) ~= "Vector3" or not (aimPoint.Magnitude < 100000) then
		return
	end

	local now = os.clock()
	if data.LastFire and now - data.LastFire < MIN_FIRE_INTERVAL then
		return
	end
	-- Время урона = сколько реально прошло с прошлого запроса (но не больше MAX_TICK_GAP)
	local dt = if data.LastFire and now - data.LastFire <= MAX_TICK_GAP then now - data.LastFire else FIRST_TICK
	data.LastFire = now

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	-- Стрелять можно только если оружие сейчас в руке
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("WeaponName") ~= data.Weapon then
		return
	end

	local weapon = GhostConfig.Weapons[data.Weapon]
	local stats = PlayerData.GetStats(player) -- урон, дальность и устойчивость с учётом улучшений
	if not weapon or not stats then
		return
	end

	-- Луч идёт от персонажа в сторону точки прицела, сервер сам считает попадание
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local offset = aimPoint - origin
	if offset.Magnitude < 0.5 then
		return
	end

	local ghost = data.Lock
	if ghost and (not ghost.Parent or ghost:GetAttribute("Caught")) then
		data.Lock = nil
		ghost = nil
	end

	local efficiency = 1

	if ghost then
		-- ЗАХВАТ УЖЕ ЕСТЬ: проверяем, не увёл ли игрок прицел слишком далеко от цели
		local toGhost = ghost:GetPivot().Position - origin
		if toGhost.Magnitude > stats.Range * LOCK_RANGE_MULT then
			releaseLock(player, data, "range")
			return
		end
		if toGhost.Magnitude > 0.1 then
			local angle = math.deg(math.acos(math.clamp(offset.Unit:Dot(toGhost.Unit), -1, 1)))
			if angle > stats.BreakAngle then
				releaseLock(player, data, "break")
				return
			end
			-- Чем точнее прицел, тем быстрее идёт захват
			efficiency = 1 - (1 - MIN_EFFICIENCY) * (angle / stats.BreakAngle)
		end
	else
		-- ЗАХВАТА НЕТ: пробуем поймать призрака лучом
		local result = workspace:Spherecast(origin, weapon.Radius, offset.Unit * stats.Range, raycastParams)
		local hit = if result then getGhost(result.Instance) else nil

		if not hit or hit:GetAttribute("Caught") or hit:GetAttribute("LockedBy") then
			beamResult:FireClient(player, nil)
			return
		end

		if #data.Bag >= stats.BagCapacity then
			notifyThrottled(player, data, "Мешок полон! Выпусти кого-нибудь (клавиша B).")
			beamResult:FireClient(player, nil)
			return
		end

		-- Зона может требовать прокачанную Чувствительность
		local zone = GhostConfig.Zones[hit:GetAttribute("Zone")]
		if REQUIRE_SENSITIVITY and zone and (data.Sensitivity or 0) < (zone.RequiredSensitivity or 0) then
			notifyThrottled(player, data, ("Нужна Чувствительность %d (у тебя %d). Потренируйся на манекене!")
				:format(zone.RequiredSensitivity, data.Sensitivity or 0))
			beamResult:FireClient(player, nil)
			return
		end

		hit:SetAttribute("LockedBy", player.UserId)
		data.Lock = hit
		ghost = hit
	end

	local stamina = (ghost:GetAttribute("Stamina") or 0) - stats.Damage * dt * efficiency
	ghost:SetAttribute("Stamina", math.max(stamina, 0))
	beamResult:FireClient(player, ghost)

	if stamina <= 0 then
		catchGhost(player, ghost)
	end
end)

-- ===== ВЫПУСК ИЗ МЕШКА НА ПЛОЩАДКУ =====
releaseRemote.OnServerEvent:Connect(function(player, id)
	local data = PlayerData.Get(player)
	if not data or typeof(id) ~= "number" then
		return
	end

	local now = os.clock()
	if data.LastRelease and now - data.LastRelease < 0.4 then
		return
	end
	data.LastRelease = now

	local index
	for i, entry in ipairs(data.Bag) do
		if entry.Id == id then
			index = i
			break
		end
	end
	if not index then
		return
	end

	if not zonesFolder:FindFirstChild(PAD_NAME) or not GhostConfig.Zones[PAD_NAME] then
		notify(player, ("На карте нет площадки выпуска (брусок %s в Workspace.Zones)."):format(PAD_NAME))
		return
	end

	local stats = PlayerData.GetStats(player)
	if #data.Pad >= stats.PadSlots then
		notify(player, "На площадке нет свободных мест! Улучши слоты в магазине.")
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	local entry = table.remove(data.Bag, index)
	table.insert(data.Pad, entry)

	local throwFrom = root.Position + Vector3.new(0, 2, 0) + root.CFrame.LookVector * 2
	spawnPadGhost(player, entry, throwFrom)
	PlayerData.Publish(player) -- обновляем доход в секунду
	syncBag(player)
end)

-- ===== ВОЗВРАТ С ПЛОЩАДКИ В МЕШОК =====
takeBackRemote.OnServerEvent:Connect(function(player, id)
	local data = PlayerData.Get(player)
	if not data or typeof(id) ~= "number" then
		return
	end

	local index
	for i, entry in ipairs(data.Pad) do
		if entry.Id == id then
			index = i
			break
		end
	end
	if not index then
		return
	end

	local stats = PlayerData.GetStats(player)
	if #data.Bag >= stats.BagCapacity then
		notify(player, "В мешке нет места!")
		return
	end

	local entry = table.remove(data.Pad, index)
	table.insert(data.Bag, entry)

	for _, ghost in ipairs(ownedFolder:GetChildren()) do
		if ghost:GetAttribute("OwnerId") == player.UserId and ghost:GetAttribute("EntryId") == id then
			ghost:Destroy()
		end
	end

	PlayerData.Publish(player)
	syncBag(player)
end)

-- ===== ФОНОВЫЙ ЦИКЛ: снятие забытых захватов и восстановление стойкости =====
task.spawn(function()
	local step = 0.25
	while true do
		task.wait(step)
		local now = os.clock()

		for _, player in ipairs(Players:GetPlayers()) do
			local data = PlayerData.Get(player)
			if data and data.Lock and now - (data.LastFire or 0) > LOCK_TIMEOUT then
				releaseLock(player, data, "released")
			end
		end

		for _, ghost in ipairs(ghostsFolder:GetChildren()) do
			if not ghost:GetAttribute("LockedBy") and not ghost:GetAttribute("Caught") then
				local stamina = ghost:GetAttribute("Stamina")
				local maxStamina = ghost:GetAttribute("MaxStamina")
				if stamina and maxStamina and stamina < maxStamina then
					ghost:SetAttribute("Stamina", math.min(maxStamina, stamina + maxStamina * REGEN_PER_SEC * step))
				end
			end
		end
	end
end)
