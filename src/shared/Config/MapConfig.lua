-- ModuleScript: ReplicatedStorage > Config > MapConfig  (в проекте Rojo: src/shared/Config/MapConfig.lua)
-- Всё о карте в одном месте: где стоят зоны, как выглядят уровни (темы), сколько декора.
-- Чтобы добавить новый уровень: 1) запись в GhostConfig.Zones, 2) брусок в ZoneBricks,
-- 3) строка в ZoneAreas (тема и seed), при желании новая тема в Themes.

local MapConfig = {}

MapConfig.TileSize = 8        -- размер плитки шахматного пола (studs)
MapConfig.FloorMargin = 20    -- насколько пол выходит за брусок зоны
MapConfig.GapHalf = 12        -- половина ширины прохода в заборе (вход в зону)
MapConfig.ApplyLighting = true -- MapService настроит свет и небо

-- ===== РАСПОЛОЖЕНИЕ =====
-- Лобби: центр карты со спавном, манекеном и площадкой выпуска.
-- Размеры лучше брать кратными TileSize (8): 200 = 25 плиток, 144 = 18 плиток.
MapConfig.Lobby = {
	Center = Vector3.new(0, 0, 50),
	Size = Vector2.new(200, 144),
	Theme = "Meadow",
	Seed = 1,
	PlazaHalf = Vector2.new(60, 66), -- центральная площадь без деревьев (там спавн, манекен, площадка)
}

-- Бруски зон (WorldSetup создаёт их, если ты не поставил свои; если поставил свои, карта подстроится под них)
-- Зоны стоят в ряд к северу от лобби (по оси -Z), вход в каждую смотрит на лобби.
MapConfig.ZoneBricks = {
	Zone1 = { Position = Vector3.new(-225, 0.5, -114), Size = Vector3.new(80, 1, 80) },
	Zone2 = { Position = Vector3.new(-75, 0.5, -114), Size = Vector3.new(80, 1, 80) },
	Zone3 = { Position = Vector3.new(75, 0.5, -114), Size = Vector3.new(80, 1, 80) },
	SnowZone = { Position = Vector3.new(225, 0.5, -114), Size = Vector3.new(80, 1, 80) },
	ReleasePad = { Position = Vector3.new(0, 0.5, 90), Size = Vector3.new(50, 1, 50) },
}

MapConfig.DummyPosition = Vector3.new(-70, 0, 60) -- где стоит тренировочный манекен

-- Уровни по порядку. Zone = имя из GhostConfig.Zones, Theme = внешний вид, Seed = "зерно" случайности
-- (с тем же Seed декор каждый раз расставляется одинаково, поэтому свои постройки можно выравнивать по нему).
MapConfig.ZoneAreas = {
	{ Zone = "Zone1", Theme = "Garden", Seed = 11 },
	{ Zone = "Zone2", Theme = "Heaven", Seed = 22 },
	{ Zone = "Zone3", Theme = "Hell", Seed = 33 },
	{ Zone = "SnowZone", Theme = "Snow", Seed = 44 },
}

-- ===== ТЕМЫ =====
-- Decor: список {Kind = вид декора, Count = сколько, Spacing = минимальное расстояние между ними}.
-- Виды: Tree, Bush, Flower, Rock, Lamp, Gravestone, Column, Cloud, Spike, LavaPool, Pillar, Pine, Snowman.
MapConfig.Themes = {
	Meadow = {
		Tile1 = Color3.fromRGB(112, 205, 84), Tile2 = Color3.fromRGB(96, 190, 70),
		TrunkColor = Color3.fromRGB(120, 84, 52),
		LeafColors = { Color3.fromRGB(76, 170, 60), Color3.fromRGB(92, 190, 70), Color3.fromRGB(60, 150, 50) },
		FlowerColors = { Color3.fromRGB(255, 120, 160), Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 180, 255) },
		RockColor = Color3.fromRGB(150, 150, 160),
		FenceColor = Color3.fromRGB(150, 110, 70), GateColor = Color3.fromRGB(150, 110, 70), Accent = Color3.fromRGB(255, 220, 90),
		LampColor = Color3.fromRGB(255, 230, 150),
		Decor = {
			{ Kind = "Tree", Count = 16, Spacing = 9 },
			{ Kind = "Bush", Count = 12, Spacing = 6 },
			{ Kind = "Flower", Count = 30, Spacing = 3 },
			{ Kind = "Rock", Count = 5, Spacing = 8 },
			{ Kind = "Lamp", Count = 6, Spacing = 14 },
		},
	},
	Garden = {
		Tile1 = Color3.fromRGB(88, 170, 72), Tile2 = Color3.fromRGB(74, 150, 60),
		TrunkColor = Color3.fromRGB(100, 72, 48),
		LeafColors = { Color3.fromRGB(60, 140, 55), Color3.fromRGB(80, 160, 70), Color3.fromRGB(50, 120, 50) },
		FlowerColors = { Color3.fromRGB(190, 150, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 130, 170) },
		RockColor = Color3.fromRGB(130, 135, 145),
		FenceColor = Color3.fromRGB(120, 100, 80), GateColor = Color3.fromRGB(110, 90, 70), Accent = Color3.fromRGB(110, 235, 110),
		LampColor = Color3.fromRGB(190, 255, 190),
		Decor = {
			{ Kind = "Tree", Count = 10, Spacing = 10 },
			{ Kind = "Bush", Count = 12, Spacing = 6 },
			{ Kind = "Flower", Count = 14, Spacing = 3 },
			{ Kind = "Gravestone", Count = 8, Spacing = 7 },
			{ Kind = "Rock", Count = 4, Spacing = 8 },
			{ Kind = "Lamp", Count = 4, Spacing = 16 },
		},
	},
	Heaven = {
		Tile1 = Color3.fromRGB(250, 250, 255), Tile2 = Color3.fromRGB(230, 236, 250),
		TrunkColor = Color3.fromRGB(255, 255, 255), LeafColors = { Color3.fromRGB(255, 255, 255) },
		FlowerColors = { Color3.fromRGB(255, 240, 180) },
		RockColor = Color3.fromRGB(235, 235, 245),
		FenceColor = Color3.fromRGB(255, 235, 170), GateColor = Color3.fromRGB(245, 215, 120), Accent = Color3.fromRGB(255, 225, 120),
		LampColor = Color3.fromRGB(255, 245, 190),
		Decor = {
			{ Kind = "Column", Count = 8, Spacing = 12 },
			{ Kind = "Cloud", Count = 10, Spacing = 14 },
			{ Kind = "Lamp", Count = 6, Spacing = 14 },
			{ Kind = "Rock", Count = 4, Spacing = 9 },
		},
	},
	Hell = {
		Tile1 = Color3.fromRGB(62, 30, 32), Tile2 = Color3.fromRGB(46, 22, 26),
		TrunkColor = Color3.fromRGB(40, 25, 25), LeafColors = { Color3.fromRGB(80, 30, 30) },
		FlowerColors = { Color3.fromRGB(255, 100, 40) },
		RockColor = Color3.fromRGB(50, 40, 44),
		FenceColor = Color3.fromRGB(35, 22, 24), GateColor = Color3.fromRGB(95, 28, 28), Accent = Color3.fromRGB(255, 110, 40),
		LampColor = Color3.fromRGB(255, 120, 50),
		Decor = {
			{ Kind = "Spike", Count = 14, Spacing = 8 },
			{ Kind = "LavaPool", Count = 6, Spacing = 12 },
			{ Kind = "Pillar", Count = 6, Spacing = 12 },
			{ Kind = "Rock", Count = 8, Spacing = 7 },
		},
	},
	Snow = {
		Tile1 = Color3.fromRGB(245, 250, 255), Tile2 = Color3.fromRGB(220, 235, 250),
		TrunkColor = Color3.fromRGB(100, 72, 48),
		LeafColors = { Color3.fromRGB(40, 110, 80), Color3.fromRGB(50, 130, 90) },
		FlowerColors = { Color3.fromRGB(180, 220, 255) },
		RockColor = Color3.fromRGB(170, 190, 215),
		FenceColor = Color3.fromRGB(210, 220, 235), GateColor = Color3.fromRGB(120, 160, 200), Accent = Color3.fromRGB(150, 210, 255),
		LampColor = Color3.fromRGB(190, 225, 255),
		Decor = {
			{ Kind = "Pine", Count = 16, Spacing = 9 },
			{ Kind = "Snowman", Count = 5, Spacing = 14 },
			{ Kind = "Rock", Count = 5, Spacing = 8 },
			{ Kind = "Lamp", Count = 5, Spacing = 16 },
		},
	},
	-- Дорога между лобби и зонами
	Road = {
		Tile1 = Color3.fromRGB(205, 185, 140), Tile2 = Color3.fromRGB(190, 170, 125),
		Decor = {},
	},
}

-- ===== СВЕТ =====
MapConfig.Lighting = {
	ClockTime = 14,
	Brightness = 3,
	Ambient = Color3.fromRGB(110, 110, 135),
	OutdoorAmbient = Color3.fromRGB(150, 150, 170),
}

return MapConfig
