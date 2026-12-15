-- ModuleScript: ServerScriptService > MapBuilder  (в проекте Rojo: src/server/MapBuilder.lua)
-- Строит карту кодом: шахматный пол, дорогу, заборы, входные ворота и декор для каждого уровня.
-- Всё строится в папку Workspace.GeneratedMap. Твои постройки лежат отдельно (например, Workspace.HandBuilt),
-- билдер их не трогает.
--
-- Предпросмотр в редакторе (командная строка: View > Command Bar):
--     require(game.ServerScriptService.MapBuilder).Build(true)
-- Убрать предпросмотр:
--     require(game.ServerScriptService.MapBuilder).Clear()
-- Предпросмотр помечен как "не сохранять", в файл игры он не попадает.
--
-- ЗАПЕКАНИЕ (чтобы править карту руками в редакторе):
--     require(game.ServerScriptService.MapBuilder).Bake()
-- Создаст в игре обычные объекты: Workspace.BakedMap (пол, дорога, заборы, ворота, декор),
-- а также бруски зон и манекен. Они сохраняются в файл игры, их можно двигать, удалять и дополнять.
-- Когда BakedMap есть, при запуске игры карта по коду уже НЕ строится.
-- Пересобрать с нуля (все твои правки BakedMap пропадут!):  .Bake(true)   Убрать:  .RemoveBaked()
--
-- Защита своих участков: поставь в Workspace деталь с именем, которое начинается с
--   NoDecor  (например NoDecor_Castle)  = тут не будет деревьев и прочего декора и забора
--   NoFloor  (например NoFloor_Castle)  = тут не будет плиток пола
-- Деталь можно сделать прозрачной. Не вращай её.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local configFolder = ReplicatedStorage:WaitForChild("Config")
local GhostConfig = require(configFolder:WaitForChild("GhostConfig"))
local MapConfig = require(configFolder:WaitForChild("MapConfig"))

local MapBuilder = {}

local FOLDER_NAME = "GeneratedMap"
local BAKED_NAME = "BakedMap"
local GROUND_Y = 0.05 -- высота верхней грани плиток пола

-- ===== ПРИМИТИВЫ =====

local function box(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3,
	material: Enum.Material?, collide: boolean?, yaw: number?): Part

	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = collide == true
	part.CanQuery = collide == true
	part.CanTouch = false
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, yaw or 0, 0)
	part.Parent = parent
	return part
end

local function ball(parent: Instance, name: string, diameter: number, position: Vector3, color: Color3, collide: boolean?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = collide == true
	part.CanQuery = collide == true
	part.CanTouch = false
	part.Size = Vector3.new(diameter, diameter, diameter)
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Position = position
	part.Parent = parent
	return part
end

local function newModel(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

-- ===== ДЕКОР =====
-- Каждая функция строит один предмет. ground = точка на полу (Y уже на уровне пола).

local DECOR = {}

function DECOR.Tree(parent, ground: Vector3, rng: Random, theme)
	local model = newModel(parent, "Tree")
	local trunkHeight = rng:NextInteger(5, 7)
	local leaf = theme.LeafColors[rng:NextInteger(1, #theme.LeafColors)]
	box(model, "Trunk", Vector3.new(2, trunkHeight, 2), ground + Vector3.new(0, trunkHeight / 2, 0), theme.TrunkColor, Enum.Material.Wood, true)
	local top = ground.Y + trunkHeight
	box(model, "Leaves", Vector3.new(7, 3, 7), Vector3.new(ground.X, top + 1, ground.Z), leaf)
	box(model, "Leaves", Vector3.new(5, 3, 5), Vector3.new(ground.X, top + 3.5, ground.Z), leaf)
	box(model, "Leaves", Vector3.new(3, 2, 3), Vector3.new(ground.X, top + 6, ground.Z), leaf)
end

function DECOR.Bush(parent, ground: Vector3, rng: Random, theme)
	local model = newModel(parent, "Bush")
	local leaf = theme.LeafColors[rng:NextInteger(1, #theme.LeafColors)]
	local yaw = rng:NextNumber(0, math.pi)
	box(model, "Bush", Vector3.new(3.5, 2.5, 3.5), ground + Vector3.new(0, 1.25, 0), leaf, nil, false, yaw)
	box(model, "Bush", Vector3.new(2, 1.6, 2), ground + Vector3.new(0.4, 3, 0.3), leaf, nil, false, yaw)
end

function DECOR.Flower(parent, ground: Vector3, rng: Random, theme)
	local model = newModel(parent, "Flower")
	local color = theme.FlowerColors[rng:NextInteger(1, #theme.FlowerColors)]
	box(model, "Stem", Vector3.new(0.3, 1.6, 0.3), ground + Vector3.new(0, 0.8, 0), Color3.fromRGB(70, 160, 70))
	box(model, "Head", Vector3.new(1, 1, 1), ground + Vector3.new(0, 1.8, 0), color, nil, false, rng:NextNumber(0, math.pi))
end

function DECOR.Rock(parent, ground: Vector3, rng: Random, theme)
	local size = Vector3.new(rng:NextNumber(2, 5), rng:NextNumber(1.5, 3.5), rng:NextNumber(2, 5))
	local model = newModel(parent, "Rock")
	box(model, "Rock", size, ground + Vector3.new(0, size.Y / 2, 0), theme.RockColor, nil, true, rng:NextNumber(0, math.pi))
end

function DECOR.Lamp(parent, ground: Vector3, _rng: Random, theme)
	local model = newModel(parent, "Lamp")
	box(model, "Post", Vector3.new(0.6, 7, 0.6), ground + Vector3.new(0, 3.5, 0), Color3.fromRGB(50, 52, 62), nil, true)
	local head = box(model, "Light", Vector3.new(1.6, 1.6, 1.6), ground + Vector3.new(0, 7.6, 0), theme.LampColor, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Range = 18
	light.Brightness = 1.5
	light.Color = theme.LampColor
	light.Parent = head
end

function DECOR.Gravestone(parent, ground: Vector3, rng: Random, theme)
	local model = newModel(parent, "Gravestone")
	local yaw = rng:NextNumber(-0.3, 0.3)
	box(model, "Stone", Vector3.new(2.4, 3.2, 0.8), ground + Vector3.new(0, 1.6, 0), Color3.fromRGB(150, 155, 165), nil, true, yaw)
	box(model, "Top", Vector3.new(1.6, 0.8, 0.8), ground + Vector3.new(0, 3.6, 0), Color3.fromRGB(150, 155, 165), nil, false, yaw)
end

function DECOR.Column(parent, ground: Vector3, _rng: Random, _theme)
	local model = newModel(parent, "Column")
	local white = Color3.fromRGB(250, 250, 255)
	local gold = Color3.fromRGB(240, 200, 90)
	box(model, "Base", Vector3.new(4, 1, 4), ground + Vector3.new(0, 0.5, 0), white, nil, true)
	box(model, "Shaft", Vector3.new(2.4, 10, 2.4), ground + Vector3.new(0, 6, 0), white, nil, true)
	box(model, "Cap", Vector3.new(4, 1, 4), ground + Vector3.new(0, 11.5, 0), gold, Enum.Material.Metal)
end

function DECOR.Cloud(parent, ground: Vector3, rng: Random, _theme)
	local model = newModel(parent, "Cloud")
	local height = rng:NextNumber(14, 22)
	for _ = 1, rng:NextInteger(4, 6) do
		local part = box(model, "Puff",
			Vector3.new(rng:NextNumber(6, 10), rng:NextNumber(2, 3), rng:NextNumber(5, 8)),
			Vector3.new(ground.X + rng:NextNumber(-5, 5), ground.Y + height + rng:NextNumber(-1, 1), ground.Z + rng:NextNumber(-5, 5)),
			Color3.fromRGB(255, 255, 255))
		part.Transparency = 0.05
	end
end

function DECOR.Spike(parent, ground: Vector3, rng: Random, _theme)
	local model = newModel(parent, "Spike")
	local yaw = rng:NextNumber(0, math.pi)
	local dark = Color3.fromRGB(55, 22, 26)
	box(model, "Spike", Vector3.new(3.2, 3, 3.2), ground + Vector3.new(0, 1.5, 0), dark, nil, true, yaw)
	box(model, "Spike", Vector3.new(2.2, 3, 2.2), ground + Vector3.new(0, 4.5, 0), dark, nil, false, yaw)
	box(model, "Spike", Vector3.new(1.2, 3, 1.2), ground + Vector3.new(0, 7.5, 0), dark, nil, false, yaw)
	box(model, "Tip", Vector3.new(0.6, 0.8, 0.6), ground + Vector3.new(0, 9.4, 0), Color3.fromRGB(255, 110, 40), Enum.Material.Neon, false, yaw)
end

function DECOR.LavaPool(parent, ground: Vector3, rng: Random, _theme)
	local model = newModel(parent, "LavaPool")
	local yaw = rng:NextNumber(0, math.pi)
	local lava = box(model, "Lava", Vector3.new(rng:NextNumber(6, 10), 0.3, rng:NextNumber(5, 8)),
		ground + Vector3.new(0, 0.15, 0), Color3.fromRGB(255, 110, 30), Enum.Material.Neon, false, yaw)
	local light = Instance.new("PointLight")
	light.Range = 20
	light.Brightness = 1
	light.Color = Color3.fromRGB(255, 120, 40)
	light.Parent = lava
end

function DECOR.Pillar(parent, ground: Vector3, _rng: Random, _theme)
	local model = newModel(parent, "Pillar")
	box(model, "Pillar", Vector3.new(3, 12, 3), ground + Vector3.new(0, 6, 0), Color3.fromRGB(30, 20, 24), nil, true)
	box(model, "Vein", Vector3.new(0.6, 10, 0.3), ground + Vector3.new(0, 6, 1.6), Color3.fromRGB(255, 110, 40), Enum.Material.Neon)
end

function DECOR.Pine(parent, ground: Vector3, rng: Random, theme)
	local model = newModel(parent, "Pine")
	local leaf = theme.LeafColors[rng:NextInteger(1, #theme.LeafColors)]
	box(model, "Trunk", Vector3.new(1.6, 3, 1.6), ground + Vector3.new(0, 1.5, 0), theme.TrunkColor, Enum.Material.Wood, true)
	local widths = { 7.5, 6, 4.5, 3 }
	local y = ground.Y + 3
	for _, width in ipairs(widths) do
		box(model, "Layer", Vector3.new(width, 2.2, width), Vector3.new(ground.X, y + 1.1, ground.Z), leaf)
		y += 2.2
	end
	box(model, "Snow", Vector3.new(2, 1, 2), Vector3.new(ground.X, y + 0.5, ground.Z), Color3.fromRGB(255, 255, 255))
end

function DECOR.Snowman(parent, ground: Vector3, _rng: Random, _theme)
	local model = newModel(parent, "Snowman")
	local white = Color3.fromRGB(250, 252, 255)
	ball(model, "Bottom", 5, ground + Vector3.new(0, 2.5, 0), white, true)
	ball(model, "Middle", 3.5, ground + Vector3.new(0, 6, 0), white)
	ball(model, "Head", 2.4, ground + Vector3.new(0, 8.6, 0), white)
	ball(model, "Eye", 0.4, ground + Vector3.new(-0.5, 8.9, -1.05), Color3.new(0, 0, 0))
	ball(model, "Eye", 0.4, ground + Vector3.new(0.5, 8.9, -1.05), Color3.new(0, 0, 0))
	box(model, "Nose", Vector3.new(0.4, 0.4, 1.2), ground + Vector3.new(0, 8.5, -1.5), Color3.fromRGB(255, 140, 40))
end

-- ===== ГЕОМЕТРИЯ И ИСКЛЮЧЕНИЯ =====

-- Прямоугольник на земле: { MinX, MaxX, MinZ, MaxZ }
local function rectFromCenter(center: Vector3, sizeX: number, sizeZ: number)
	return {
		MinX = center.X - sizeX / 2, MaxX = center.X + sizeX / 2,
		MinZ = center.Z - sizeZ / 2, MaxZ = center.Z + sizeZ / 2,
	}
end

local function inflate(rect, amount: number)
	return { MinX = rect.MinX - amount, MaxX = rect.MaxX + amount, MinZ = rect.MinZ - amount, MaxZ = rect.MaxZ + amount }
end

local function insideAny(rects, x: number, z: number): boolean
	for _, rect in ipairs(rects) do
		if x >= rect.MinX and x <= rect.MaxX and z >= rect.MinZ and z <= rect.MaxZ then
			return true
		end
	end
	return false
end

-- Участки, которые игрок защитил своими деталями NoDecor* и NoFloor*
local function collectExclusions()
	local noDecor, noFloor = {}, {}
	for _, descendant in ipairs(workspace:GetDescendants()) do
		if descendant:IsA("BasePart") then
			local prefix = string.sub(descendant.Name, 1, 7)
			if prefix == "NoDecor" then
				table.insert(noDecor, rectFromCenter(descendant.Position, descendant.Size.X, descendant.Size.Z))
			elseif prefix == "NoFloor" then
				table.insert(noFloor, rectFromCenter(descendant.Position, descendant.Size.X, descendant.Size.Z))
			end
		end
	end
	return noDecor, noFloor
end

-- Брусок зоны: берём настоящий из Workspace.Zones (если ты поставил свой), иначе положение из MapConfig
local function getZoneBrick(zoneName: string)
	local zones = workspace:FindFirstChild("Zones")
	local part = zones and zones:FindFirstChild(zoneName)
	if part and part:IsA("BasePart") then
		return part.Position, part.Size
	end
	local default = MapConfig.ZoneBricks[zoneName]
	if default then
		return default.Position, default.Size
	end
	return nil, nil
end

-- ===== ПОЛ, ЗАБОР, ВОРОТА =====

local function buildFloor(parent: Instance, rect, theme, noFloor)
	local tile = MapConfig.TileSize
	local countX = math.ceil((rect.MaxX - rect.MinX) / tile - 0.001)
	local countZ = math.ceil((rect.MaxZ - rect.MinZ) / tile - 0.001)
	local made = 0

	for i = 0, countX - 1 do
		for j = 0, countZ - 1 do
			local cx = rect.MinX + (i + 0.5) * tile
			local cz = rect.MinZ + (j + 0.5) * tile
			if not insideAny(noFloor, cx, cz) then
				local color = if (i + j) % 2 == 0 then theme.Tile1 else theme.Tile2
				local part = box(parent, "Tile", Vector3.new(tile, 1, tile), Vector3.new(cx, GROUND_Y - 0.5, cz), color, nil, true)
				part.CastShadow = false
				made += 1
			end
		end
	end
	return made
end

local function buildFence(parent: Instance, rect, gapCenter: Vector3?, theme, noDecor)
	local inset = 2
	local x0, x1 = rect.MinX + inset, rect.MaxX - inset
	local z0, z1 = rect.MinZ + inset, rect.MaxZ - inset
	local corners = {
		Vector3.new(x0, GROUND_Y, z0), Vector3.new(x1, GROUND_Y, z0),
		Vector3.new(x1, GROUND_Y, z1), Vector3.new(x0, GROUND_Y, z1),
	}
	local step = 8
	local made = 0

	for edge = 1, 4 do
		local a = corners[edge]
		local b = corners[edge % 4 + 1]
		local segments = math.max(1, math.floor((b - a).Magnitude / step + 0.5))

		for k = 0, segments - 1 do
			local p1 = a:Lerp(b, k / segments)
			local p2 = a:Lerp(b, (k + 1) / segments)
			local mid = (p1 + p2) / 2
			local inGap = gapCenter ~= nil and (mid - gapCenter).Magnitude < MapConfig.GapHalf
			local blocked = insideAny(noDecor, mid.X, mid.Z)

			if not inGap and not blocked then
				local postGap = gapCenter ~= nil and (p1 - gapCenter).Magnitude < MapConfig.GapHalf
				if not postGap then
					box(parent, "Post", Vector3.new(0.8, 3, 0.8), p1 + Vector3.new(0, 1.5, 0), theme.FenceColor, Enum.Material.Wood, true)
					made += 1
				end
				local length = (p2 - p1).Magnitude
				local rail = box(parent, "Rail", Vector3.new(0.4, 0.5, length), mid + Vector3.new(0, 2.3, 0), theme.FenceColor, Enum.Material.Wood)
				rail.CFrame = CFrame.lookAt(mid + Vector3.new(0, 2.3, 0), p2 + Vector3.new(0, 2.3, 0))
				made += 1
			end
		end
	end
	return made
end

-- Ворота: два столба, балка и табличка с названием уровня. Лицом к лобби (front = -Z локально).
local function buildGate(parent: Instance, position: Vector3, facing: Vector3, zoneName: string, theme)
	local model = newModel(parent, "Gate_" .. zoneName)
	local origin = CFrame.lookAt(position, position + facing)
	local half = MapConfig.GapHalf + 0.5

	local function place(name: string, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material?, collide: boolean?): Part
		local part = box(model, name, size, position, color, material, collide)
		part.CFrame = origin * CFrame.new(offset)
		return part
	end

	place("PillarL", Vector3.new(2, 10, 2), Vector3.new(-half, 5, 0), theme.GateColor, Enum.Material.Wood, true)
	place("PillarR", Vector3.new(2, 10, 2), Vector3.new(half, 5, 0), theme.GateColor, Enum.Material.Wood, true)
	place("Beam", Vector3.new(half * 2 + 2, 1.6, 2), Vector3.new(0, 10.8, 0), theme.GateColor, Enum.Material.Wood)
	place("Glow", Vector3.new(half * 2 - 1, 0.3, 0.4), Vector3.new(0, 9.9, -0.8), theme.Accent, Enum.Material.Neon)

	local sign = place("Sign", Vector3.new(20, 4.2, 0.6), Vector3.new(0, 7.4, 0), Color3.fromRGB(25, 28, 45))

	local zone = GhostConfig.Zones[zoneName]
	local title = (zone and zone.DisplayName) or zoneName
	local requirement
	if zone and zone.EventOnly then
		requirement = "Только во время события"
	elseif zone and (zone.RequiredSensitivity or 0) > 0 then
		requirement = ("Нужна Чувствительность: %d"):format(zone.RequiredSensitivity)
	else
		requirement = "Вход свободный"
	end

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = sign

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.fromScale(1, 0.6)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.TextScaled = true
	titleLabel.TextColor3 = Color3.new(1, 1, 1)
	titleLabel.Text = title
	titleLabel.Parent = gui

	local reqLabel = Instance.new("TextLabel")
	reqLabel.Position = UDim2.fromScale(0, 0.6)
	reqLabel.Size = UDim2.fromScale(1, 0.34)
	reqLabel.BackgroundTransparency = 1
	reqLabel.Font = Enum.Font.GothamMedium
	reqLabel.TextScaled = true
	reqLabel.TextColor3 = theme.Accent
	reqLabel.Text = requirement
	reqLabel.Parent = gui
end

-- ===== РАССТАНОВКА ДЕКОРА =====
local function scatter(parent: Instance, rect, theme, rng: Random, exclusions)
	local placed = {}
	local total = 0

	for _, entry in ipairs(theme.Decor) do
		local build = DECOR[entry.Kind]
		if build then
			local spacing = entry.Spacing or 7
			local made, attempts = 0, 0
			while made < entry.Count and attempts < entry.Count * 30 do
				attempts += 1
				local x = rng:NextNumber(rect.MinX + 5, rect.MaxX - 5)
				local z = rng:NextNumber(rect.MinZ + 5, rect.MaxZ - 5)

				local free = not insideAny(exclusions, x, z)
				if free then
					for _, other in ipairs(placed) do
						local dx, dz = other.X - x, other.Z - z
						if dx * dx + dz * dz < spacing * spacing then
							free = false
							break
						end
					end
				end

				if free then
					table.insert(placed, { X = x, Z = z })
					build(parent, Vector3.new(x, GROUND_Y, z), rng, theme)
					made += 1
					total += 1
				end
			end
		else
			warn("MapBuilder: нет такого вида декора: " .. tostring(entry.Kind))
		end
	end
	return total
end

-- ===== МАРКЕРЫ ДЛЯ ПРЕДПРОСМОТРА =====
local function addMarker(parent: Instance, name: string, position: Vector3)
	local marker = Instance.new("Part")
	marker.Name = "Marker_" .. name
	marker.Shape = Enum.PartType.Ball
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.Size = Vector3.new(3, 3, 3)
	marker.Color = Color3.fromRGB(255, 60, 200)
	marker.Material = Enum.Material.Neon
	marker.Transparency = 0.3
	marker.Position = position + Vector3.new(0, 4, 0)
	marker.Parent = parent

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 30)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = marker
	gui.Parent = marker

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = name
	label.Parent = gui
end

-- ===== ГЛАВНЫЕ ФУНКЦИИ =====

function MapBuilder.Clear()
	local old = workspace:FindFirstChild(FOLDER_NAME)
	if old then
		old:Destroy()
	end
end

local function buildMap(folderName: string, preview: boolean)
	local previous = workspace:FindFirstChild(folderName)
	if previous then
		previous:Destroy()
	end

	local root = Instance.new("Folder")
	root.Name = folderName
	if preview then
		root.Archivable = false -- предпросмотр не сохраняется в файл игры
	end

	local noDecor, noFloor = collectExclusions()
	local markers = {}
	local tiles, decor, fences = 0, 0, 0

	-- 1. Лобби
	local lobby = MapConfig.Lobby
	local lobbyTheme = MapConfig.Themes[lobby.Theme]
	local lobbyFolder = newModel(root, "Lobby")
	local lobbyRect = rectFromCenter(lobby.Center, lobby.Size.X, lobby.Size.Y)

	tiles += buildFloor(lobbyFolder, lobbyRect, lobbyTheme, noFloor)

	local plaza = rectFromCenter(lobby.Center, lobby.PlazaHalf.X * 2, lobby.PlazaHalf.Y * 2)
	local lobbyExclusions = { plaza }
	for _, rect in ipairs(noDecor) do
		table.insert(lobbyExclusions, rect)
	end
	decor += scatter(lobbyFolder, lobbyRect, lobbyTheme, Random.new(lobby.Seed), lobbyExclusions)
	table.insert(markers, { "Lobby_Center", lobby.Center })

	-- 2. Уровни (зоны)
	local zoneRects = {}
	local zoneNames = {}
	for _, area in ipairs(MapConfig.ZoneAreas) do
		local brickPos, brickSize = getZoneBrick(area.Zone)
		local theme = MapConfig.Themes[area.Theme]
		if brickPos and theme then
			local folder = newModel(root, "Area_" .. area.Zone)
			local margin = MapConfig.FloorMargin
			local floorRect = rectFromCenter(brickPos, brickSize.X + margin * 2, brickSize.Z + margin * 2)
			table.insert(zoneRects, floorRect)
			table.insert(zoneNames, area.Zone)

			tiles += buildFloor(folder, floorRect, theme, noFloor)

			-- Вход смотрит на лобби (по ближайшей оси)
			local toLobby = lobby.Center - brickPos
			local facing
			if math.abs(toLobby.Z) >= math.abs(toLobby.X) then
				facing = Vector3.new(0, 0, if toLobby.Z >= 0 then 1 else -1)
			else
				facing = Vector3.new(if toLobby.X >= 0 then 1 else -1, 0, 0)
			end
			local halfSize = if facing.X ~= 0 then floorRect.MaxX - brickPos.X else floorRect.MaxZ - brickPos.Z
			local gapCenter = Vector3.new(brickPos.X, GROUND_Y, brickPos.Z) + facing * (halfSize - 2)

			fences += buildFence(folder, floorRect, gapCenter, theme, noDecor)
			buildGate(folder, gapCenter, facing, area.Zone, theme)

			-- Декор не ставим на сам брусок зоны (там летают призраки) и в проход к воротам
			local exclusions = { inflate(rectFromCenter(brickPos, brickSize.X, brickSize.Z), 6) }
			table.insert(exclusions, rectFromCenter(gapCenter - facing * 14, 30, 30))
			for _, rect in ipairs(noDecor) do
				table.insert(exclusions, rect)
			end
			decor += scatter(folder, floorRect, theme, Random.new(area.Seed), exclusions)

			table.insert(markers, { area.Zone .. "_Center", brickPos })
			table.insert(markers, { area.Zone .. "_Gate", gapCenter })
		else
			warn("MapBuilder: пропускаю уровень " .. tostring(area.Zone) .. " (нет бруска или темы " .. tostring(area.Theme) .. ")")
		end
	end

	-- Предупреждаем, если полы уровней (или лобби) налезают друг на друга: тогда плитки мерцают
	local function overlaps(a, b): boolean
		return a.MinX < b.MaxX - 0.5 and b.MinX < a.MaxX - 0.5 and a.MinZ < b.MaxZ - 0.5 and b.MinZ < a.MaxZ - 0.5
	end
	local allRects = { lobbyRect }
	local allNames = { "Lobby" }
	for i, rect in ipairs(zoneRects) do
		table.insert(allRects, rect)
		table.insert(allNames, zoneNames[i])
	end
	for i = 1, #allRects do
		for j = i + 1, #allRects do
			if overlaps(allRects[i], allRects[j]) then
				warn(("MapBuilder: полы %s и %s накладываются друг на друга. Подвинь бруски зон (или поправь MapConfig.ZoneBricks): "
					.. "между зонами нужно не меньше %d studs."):format(allNames[i], allNames[j], MapConfig.FloorMargin * 2 + 10))
			end
		end
	end

	-- 3. Дорога между лобби и рядом зон (предполагаем, что зоны севернее лобби по оси Z)
	if #zoneRects > 0 then
		local minX, maxX = math.huge, -math.huge
		local nearestZ = -math.huge
		for _, rect in ipairs(zoneRects) do
			minX = math.min(minX, rect.MinX)
			maxX = math.max(maxX, rect.MaxX)
			nearestZ = math.max(nearestZ, rect.MaxZ)
		end
		if lobbyRect.MinZ - nearestZ > 1 then
			local roadFolder = newModel(root, "Road")
			local roadRect = { MinX = minX, MaxX = maxX, MinZ = nearestZ, MaxZ = lobbyRect.MinZ }
			tiles += buildFloor(roadFolder, roadRect, MapConfig.Themes.Road, noFloor)
		end
	end

	root.Parent = workspace

	-- 4. Маркеры (только предпросмотр)
	if preview then
		local markerFolder = Instance.new("Folder")
		markerFolder.Name = "Markers"
		markerFolder.Parent = root
		for _, marker in ipairs(markers) do
			addMarker(markerFolder, marker[1], marker[2])
		end
	end

	print(("MapBuilder: готово (%s). Плиток: %d, предметов декора: %d, частей забора: %d%s"):format(
		folderName, tiles, decor, fences, if preview then ", предпросмотр" else ""))
end

-- Карта по коду: при запуске игры и для предпросмотра в редакторе
function MapBuilder.Build(preview: boolean?)
	buildMap(FOLDER_NAME, preview == true)
end

-- Запекание: превращает карту в обычные объекты, которые можно править руками
function MapBuilder.Bake(force: boolean?)
	if workspace:FindFirstChild(BAKED_NAME) and not force then
		warn("MapBuilder: папка BakedMap уже есть, поэтому ничего не сделано. "
			.. "Bake(true) пересоздаст её, но все твои ручные правки пропадут. Чтобы убрать запечённую карту: RemoveBaked().")
		return
	end

	MapBuilder.Clear() -- убираем предпросмотр, чтобы не было двойной карты
	require(script.Parent:WaitForChild("WorldBuilder")).Ensure() -- бруски зон и манекен тоже становятся обычными объектами
	buildMap(BAKED_NAME, false)
	print("MapBuilder: карта запечена в Workspace.BakedMap. Правь её как обычные детали, при запуске игры она будет использоваться как есть.")
end

function MapBuilder.RemoveBaked()
	local baked = workspace:FindFirstChild(BAKED_NAME)
	if baked then
		baked:Destroy()
		print("MapBuilder: BakedMap удалена, при запуске игры карта снова строится кодом.")
	end
end

return MapBuilder
