-- ModuleScript: ServerScriptService > WorldBuilder  (в проекте Rojo: src/server/WorldBuilder.lua)
-- Создаёт папку Zones с брусками зон, площадку выпуска и тренировочный манекен, если их ещё нет.
-- Вызывается при запуске игры (WorldSetup) и при "запекании" карты (MapBuilder.Bake).
-- Если ты сделал свои бруски/манекен с такими же именами, они не трогаются.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))
local MapConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("MapConfig"))

local WorldBuilder = {}

function WorldBuilder.Ensure()
	-- Где появятся бруски (относительно центра карты). Подвинь под свою карту.
	local LAYOUT = {
		Zone1 = { Position = Vector3.new(-100, 0.5, -80), Size = Vector3.new(80, 1, 80), Color = Color3.fromRGB(90, 200, 110) },
		Zone2 = { Position = Vector3.new(0, 0.5, -80), Size = Vector3.new(80, 1, 80), Color = Color3.fromRGB(235, 235, 255) },
		Zone3 = { Position = Vector3.new(100, 0.5, -80), Size = Vector3.new(80, 1, 80), Color = Color3.fromRGB(220, 60, 60) },
		SnowZone = { Position = Vector3.new(200, 0.5, -80), Size = Vector3.new(80, 1, 80), Color = Color3.fromRGB(190, 225, 255) },
		ReleasePad = { Position = Vector3.new(0, 0.5, 80), Size = Vector3.new(50, 1, 50), Color = Color3.fromRGB(80, 140, 255) },
	}

	-- Положение и размер брусков берём из MapConfig, чтобы карта и бруски всегда совпадали
	for name, brick in pairs(MapConfig.ZoneBricks) do
		if LAYOUT[name] then
			LAYOUT[name].Position = brick.Position
			LAYOUT[name].Size = brick.Size
		end
	end

	local zonesFolder = workspace:FindFirstChild("Zones")
	if not zonesFolder then
		zonesFolder = Instance.new("Folder")
		zonesFolder.Name = "Zones"
		zonesFolder.Parent = workspace
	end

	for zoneName, layout in pairs(LAYOUT) do
		local zone = GhostConfig.Zones[zoneName]
		if zone and not zonesFolder:FindFirstChild(zoneName) then
			local part = Instance.new("Part")
			part.Name = zoneName
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.Size = layout.Size
			part.Position = layout.Position
			part.Color = layout.Color
			part.Material = Enum.Material.SmoothPlastic
			part.Transparency = 0.6
			part.Parent = zonesFolder

			-- Табличка с названием над зоной, чтобы было понятно, что это
			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.fromOffset(240, 50)
			gui.StudsOffset = Vector3.new(0, 10, 0)
			gui.AlwaysOnTop = true
			gui.MaxDistance = 250
			gui.Adornee = part
			gui.Parent = part

			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextStrokeTransparency = 0
			label.Text = zone.DisplayName or zoneName
			label.Parent = gui

			print(("WorldSetup: создан брусок %s (%s)"):format(zoneName, zone.DisplayName or ""))
		end
	end

	-- ===== ТРЕНИРОВОЧНЫЙ МАНЕКЕН =====
	-- Если манекена нет, строим простого из деталей. Ты можешь сделать свою модель с таким же именем,
	-- тогда этот скрипт её не тронет (внутри должна быть хотя бы одна деталь).
	local dummyName = GhostConfig.Training.DummyName

	if not workspace:FindFirstChild(dummyName) then
		local model = Instance.new("Model")
		model.Name = dummyName

		local function makePart(name: string, size: Vector3, position: Vector3, color: Color3, shape: Enum.PartType?): Part
			local part = Instance.new("Part")
			part.Name = name
			part.Anchored = true
			part.Size = size
			part.Position = position
			part.Color = color
			part.Material = Enum.Material.Wood
			if shape then
				part.Shape = shape
			end
			part.Parent = model
			return part
		end

		local origin = MapConfig.DummyPosition
		makePart("Base", Vector3.new(4, 0.5, 4), origin + Vector3.new(0, 0.25, 0), Color3.fromRGB(110, 80, 50))
		local body = makePart("Body", Vector3.new(2.5, 4, 1.5), origin + Vector3.new(0, 2.5, 0), Color3.fromRGB(205, 170, 120))
		makePart("Head", Vector3.new(1.8, 1.8, 1.8), origin + Vector3.new(0, 5.4, 0), Color3.fromRGB(205, 170, 120), Enum.PartType.Ball)
		makePart("Arms", Vector3.new(5, 0.8, 0.8), origin + Vector3.new(0, 3.6, 0), Color3.fromRGB(150, 110, 70))
		model.PrimaryPart = body
		model.Parent = workspace

		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(240, 50)
		gui.StudsOffset = Vector3.new(0, 6, 0)
		gui.AlwaysOnTop = true
		gui.MaxDistance = 120
		gui.Adornee = body
		gui.Parent = body

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0
		label.Text = "Манекен: тренировка"
		label.Parent = gui

		print("WorldSetup: создан тренировочный манекен " .. dummyName)
	end
end

return WorldBuilder
