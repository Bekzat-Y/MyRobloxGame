-- ModuleScript: ReplicatedStorage > Config > GhostConfig
-- Все числа игры в одном месте, чтобы баланс правился без поиска по скриптам.

local GhostConfig = {}

-- ===== МЕШОК И ПЛОЩАДКА =====
GhostConfig.BagCapacity = 10   -- мест в мешке в начале игры
GhostConfig.PadSlots = 5       -- сколько своих сущностей можно держать на площадке (они приносят монеты)

-- Красивые названия типов для интерфейса. Ключ = имя модели в ServerStorage.GhostTemplates.
GhostConfig.TypeNames = {
	Ordinary = "Обычный призрак",
	Angel = "Ангел",
	Demon = "Демон",
	Snowman = "Снежный дух",
}

-- ===== ЗОНЫ =====
-- Ключ должен совпадать с именем Part в Workspace.Zones.
-- ModelName = имя модели в ServerStorage.GhostTemplates, которая спавнится в этой зоне.
GhostConfig.Zones = {
	Zone1 = {
		DisplayName = "Заброшенный сад",
		ModelName = "Ordinary",    -- обычные призраки
		RequiredSensitivity = 0,
		MaxGhosts = 12,            -- сколько призраков одновременно в зоне
		RespawnTime = 3,           -- раз в сколько секунд появляется новый
		GhostStamina = 20,         -- стойкость призрака (сколько урона лучом нужно)
		IncomeMult = 1,            -- множитель дохода для всех призраков зоны
	},
	Zone2 = {
		DisplayName = "Небесные врата",
		ModelName = "Angel",       -- ангелы
		RequiredSensitivity = 100,
		MaxGhosts = 10,
		RespawnTime = 4,
		GhostStamina = 80,
		IncomeMult = 10,
	},
	Zone3 = {
		DisplayName = "Адская бездна",
		ModelName = "Demon",       -- демоны
		RequiredSensitivity = 1000,
		MaxGhosts = 8,
		RespawnTime = 5,
		GhostStamina = 250,
		IncomeMult = 100,
	},

	-- Сезонная зона: призраки появляются только во время события EventOnly (см. GhostConfig.Events)
	SnowZone = {
		DisplayName = "Снежная долина",
		ModelName = "Snowman",
		EventOnly = "Blizzard",
		RequiredSensitivity = 0,
		MaxGhosts = 10,
		RespawnTime = 3,
		GhostStamina = 100,
		IncomeMult = 50,
		DiamondMult = 3, -- шанс алмазов в этой зоне втрое выше
	},

	-- Площадка выпуска: сюда игроки "бросают" сущностей из мешка, и они приносят монеты.
	-- Сами призраки тут не появляются (AutoSpawn = false). Выпущенных ловить нельзя.
	ReleasePad = {
		DisplayName = "Площадка выпуска",
		AutoSpawn = false,
		RequiredSensitivity = 0,
		GhostStamina = 20,
		IncomeMult = 1,
	},
}

-- ===== ТРЕНИРОВОЧНЫЙ МАНЕКЕН (прокачивает Чувствительность) =====
GhostConfig.Training = {
	DummyName = "TrainingDummy",  -- имя манекена в Workspace (если его нет, WorldSetup создаст)
	GainPerHit = 1,               -- сколько Чувствительности даёт один клик
	MaxHitsPerSecond = 8,         -- защита от автокликеров
	MaxDistance = 30,             -- дальше этого от манекена тренировка отключается
}

-- ===== СОБЫТИЯ =====
-- Расписание одинаково на всех серверах (считается по времени): событие идёт первые Duration секунд
-- каждого цикла длиной Interval. Для проверки поставь, например, Interval = 300, Duration = 120.
GhostConfig.Events = {
	{ Id = "Blizzard", DisplayName = "Метель", Interval = 1800, Duration = 300, LuckMult = 2 },
}

-- ===== АЛМАЗЫ (вторая валюта, добыть трудно) =====
-- 1) Выпадают при поимке: Chance = шанс (0.01 = 1%), сколько штук от Min до Max.
--    В зонах с DiamondMult (например, снежная в событие) шанс умножается.
GhostConfig.DiamondDrops = {
	Uncommon = { Chance = 0.002, Min = 1, Max = 1 },
	Rare = { Chance = 0.01, Min = 1, Max = 1 },
	Epic = { Chance = 0.06, Min = 1, Max = 1 },
	Legendary = { Chance = 0.3, Min = 1, Max = 3 },
	Mythic = { Chance = 1, Min = 3, Max = 6 },
}
-- 2) За первую запись в Индексе (по редкости) и за полный набор одного вида
GhostConfig.DiscoveryDiamonds = { Rare = 1, Epic = 3, Legendary = 8, Mythic = 20 }
GhostConfig.TypeCompleteDiamonds = 30
-- 3) Награда за шаги обучения (см. Diamonds у шага) и покупка за Robux (Products, Kind = "Diamonds")

-- ===== ОБУЧЕНИЕ =====
-- Шаги идут по порядку. Target: куда ведут стрелки ("Ghost" = ближайший призрак первой зоны,
-- либо имя бруска или модели в Workspace). Reward = монеты за выполнение шага.
-- Условия выполнения шагов описаны в TutorialService (по Id).
GhostConfig.Tutorial = {
	{ Id = "Catch", Title = "Поймай призрака",
		Text = "Иди в Заброшенный сад (стрелки покажут дорогу), наведи фонарь на призрака и зажми левую кнопку мыши. На телефоне держи кнопку «ЛОВИ».",
		Target = "Ghost", Reward = 100 },
	{ Id = "Release", Title = "Выпусти его на площадку",
		Text = "Открой мешок (клавиша B или кнопка слева) и нажми «Выпустить». Призрак полетит на синюю площадку и начнёт приносить монеты.",
		Target = "ReleasePad", Reward = 150 },
	{ Id = "Upgrade", Title = "Купи улучшение",
		Text = "Монеты пошли! Открой «Магазин» слева и купи первое улучшение фонаря.",
		Reward = 300 },
	{ Id = "Train", Title = "Потренируйся на манекене",
		Text = "Подойди к манекену, зажми E и кликай по экрану. Чувствительность открывает новые зоны: ангелы с 100, демоны с 1000.",
		Target = "TrainingDummy", Reward = 500, Diamonds = 5 },
}

-- ===== ИНДЕКС =====
-- За каждую НОВУЮ запись (тип + редкость) игрок получает: доход редкости * это число монет
GhostConfig.DiscoveryRewardMult = 30

-- ===== ЗВУКИ =====
-- Вставь сюда ID звуков из Creator Store (в виде "rbxassetid://123456"). Пока пусто, звуков нет.
GhostConfig.Sounds = {
	Roll = "",    -- когда крутится ролл редкости
	Reveal = "",  -- когда показан результат
}

-- ===== ОРУЖИЕ =====
-- Damage = урон по стойкости в секунду, Range = дальность луча (studs),
-- Radius = толщина луча при наведении, BreakAngle = на сколько градусов можно
-- отвести прицел от пойманной цели, прежде чем захват сорвётся.
GhostConfig.DefaultWeapon = "Flashlight"
GhostConfig.Weapons = {
	Flashlight = { DisplayName = "Фонарь-ловушка", Damage = 6, Range = 35, Radius = 2.5, BreakAngle = 22, Price = 0 },
	-- позже: Пылесос духов, Протонное ружьё, Святой арбалет, Спектральная пушка
}

-- ===== УЛУЧШЕНИЯ ФОНАРЯ (за монеты) =====
-- Стоимость уровня: BaseCost * CostGrowth ^ текущий_уровень
-- DiamondBase/DiamondGrowth: цена того же уровня в алмазах (альтернатива монетам).
-- PerLevel: Damage = +доля от базового урона за уровень (0.3 = +30%), остальные = прибавка за уровень.
GhostConfig.Upgrades = {
	{ Id = "Damage", DiamondBase = 3, DiamondGrowth = 1.35, DisplayName = "Урон фонаря",        Description = "Быстрее ловит сущностей", MaxLevel = 25, BaseCost = 100, CostGrowth = 1.45, PerLevel = 0.3, Format = "%.1f урона/сек" },
	{ Id = "Range",  DiamondBase = 2, DiamondGrowth = 1.4, DisplayName = "Дальность луча",     Description = "Дотягивается дальше",     MaxLevel = 10, BaseCost = 150, CostGrowth = 1.6,  PerLevel = 4,   Format = "%.0f м" },
	{ Id = "Grip",   DiamondBase = 3, DiamondGrowth = 1.4, DisplayName = "Устойчивость захвата", Description = "Труднее сорвать, можно сильнее отводить мышь", MaxLevel = 10, BaseCost = 200, CostGrowth = 1.6, PerLevel = 2, Format = "%.0f°" },
	{ Id = "Bag",    DiamondBase = 4, DiamondGrowth = 1.45, DisplayName = "Размер мешка",       Description = "Больше сущностей с собой", MaxLevel = 10, BaseCost = 250, CostGrowth = 1.7,  PerLevel = 2,   Format = "%.0f мест" },
	{ Id = "Pad",    DiamondBase = 6, DiamondGrowth = 1.5, DisplayName = "Слоты площадки",     Description = "Больше сущностей приносят монеты", MaxLevel = 15, BaseCost = 400, CostGrowth = 1.8, PerLevel = 1, Format = "%.0f мест" },
}

-- ===== ПЛАТНЫЕ ТОВАРЫ (Robux) =====
-- PassId / ProductId нужно создать в Creator Dashboard (страница игры, раздел Монетизация)
-- и вписать сюда. Пока стоит 0, товар "не настроен" (в Studio работает тестовая бесплатная выдача).

-- Игровые привилегии (покупаются один раз, навсегда)
GhostConfig.Passes = {
	{ Id = "DoubleMoney", DisplayName = "Двойные монеты", Description = "Весь доход с сущностей x2",       PassId = 0, Price = 299, IncomeMult = 2 },
	{ Id = "Lucky",       DisplayName = "Удача x2",       Description = "Редкие сущности выпадают чаще",    PassId = 0, Price = 199, LuckMult = 2 },
	{ Id = "BigBag",      DisplayName = "Большой мешок",  Description = "+10 мест в мешке навсегда",        PassId = 0, Price = 149, ExtraBag = 10 },
}

-- Разовые покупки (можно покупать много раз)
GhostConfig.Products = {
	{ Id = "CoinPack",   DisplayName = "Пачка монет",     Description = "Сразу 15 минут твоего дохода (минимум 5000)", ProductId = 0, Price = 49, Kind = "Coins", Minutes = 15, MinCoins = 5000 },
	{ Id = "LuckPotion", DisplayName = "Зелье удачи x5",  Description = "Удача x5 на 10 минут",                        ProductId = 0, Price = 79, DiamondPrice = 25, Kind = "Luck", Minutes = 10, LuckMult = 5 },
	{ Id = "CoinBoost",  DisplayName = "Двойной доход",   Description = "Доход со всех сущностей x2 на 15 минут",      ProductId = 0, Price = 59, DiamondPrice = 20, Kind = "Income", Minutes = 15, IncomeMult = 2 },
	{ Id = "Diamonds50", DisplayName = "50 алмазов",      Description = "Алмазы для улучшений, скинов и бонусов",      ProductId = 0, Price = 79,  Kind = "Diamonds", Amount = 50 },
	{ Id = "Diamonds200", DisplayName = "200 алмазов",    Description = "Выгоднее: на 25% больше за Robux",             ProductId = 0, Price = 239, Kind = "Diamonds", Amount = 200 },
}

-- ===== СКИНЫ ФОНАРЯ =====
-- Currency: "free" (бесплатный), "coins" (за монеты), "robux" (за Robux, нужен ProductId), "diamonds" (только за алмазы).
-- DiamondPrice (необязательно): то же можно купить за алмазы.
GhostConfig.Skins = {
	{ Id = "Classic", DisplayName = "Классика", Currency = "free",
		BodyColor = Color3.fromRGB(60, 65, 80), BodyMaterial = Enum.Material.Metal,
		LensColor = Color3.fromRGB(120, 220, 255), BeamColor = Color3.fromRGB(120, 220, 255) },
	{ Id = "Emerald", DisplayName = "Изумруд", Currency = "coins", Price = 2000, DiamondPrice = 8,
		BodyColor = Color3.fromRGB(20, 90, 60), BodyMaterial = Enum.Material.SmoothPlastic,
		LensColor = Color3.fromRGB(80, 255, 150), BeamColor = Color3.fromRGB(80, 255, 150) },
	{ Id = "Lava", DisplayName = "Лава", Currency = "coins", Price = 25000, DiamondPrice = 40,
		BodyColor = Color3.fromRGB(60, 20, 10), BodyMaterial = Enum.Material.Basalt,
		LensColor = Color3.fromRGB(255, 120, 30), BeamColor = Color3.fromRGB(255, 130, 40) },
	{ Id = "Gold", DisplayName = "Золото", Currency = "robux", Price = 99, DiamondPrice = 120, ProductId = 0,
		BodyColor = Color3.fromRGB(205, 165, 45), BodyMaterial = Enum.Material.Metal,
		LensColor = Color3.fromRGB(255, 235, 130), BeamColor = Color3.fromRGB(255, 225, 100) },
	{ Id = "Galaxy", DisplayName = "Космос", Currency = "robux", Price = 149, DiamondPrice = 200, ProductId = 0,
		BodyColor = Color3.fromRGB(30, 20, 70), BodyMaterial = Enum.Material.SmoothPlastic,
		LensColor = Color3.fromRGB(190, 120, 255), BeamColor = Color3.fromRGB(190, 120, 255) },
	{ Id = "Rainbow", DisplayName = "Радуга", Currency = "robux", Price = 249, DiamondPrice = 350, ProductId = 0, Rainbow = true,
		BodyColor = Color3.fromRGB(240, 240, 250), BodyMaterial = Enum.Material.SmoothPlastic,
		LensColor = Color3.fromRGB(255, 120, 200), BeamColor = Color3.fromRGB(255, 120, 200) },
	-- Скины только за алмазы
	{ Id = "Crystal", DisplayName = "Кристалл", Currency = "diamonds", Price = 60,
		BodyColor = Color3.fromRGB(170, 225, 255), BodyMaterial = Enum.Material.Glass,
		LensColor = Color3.fromRGB(120, 230, 255), BeamColor = Color3.fromRGB(120, 230, 255) },
	{ Id = "Amethyst", DisplayName = "Аметист", Currency = "diamonds", Price = 150,
		BodyColor = Color3.fromRGB(120, 60, 190), BodyMaterial = Enum.Material.Glass,
		LensColor = Color3.fromRGB(215, 130, 255), BeamColor = Color3.fromRGB(215, 130, 255) },
}

-- ===== РЕДКОСТИ =====
-- Ролл происходит в момент поимки.
-- Chance: относительный вес (в сумме 100). Income: монет в секунду в зоне 1
-- (умножается на IncomeMult зоны и модификатора). Именно столько сущность приносит на площадке.
GhostConfig.Rarities = {
	{ Name = "Common",    DisplayName = "Обычный",     Chance = 60,  Income = 1,    Color = Color3.fromRGB(200, 200, 200) },
	{ Name = "Uncommon",  DisplayName = "Необычный",   Chance = 25,  Income = 3,    Color = Color3.fromRGB(90, 220, 110) },
	{ Name = "Rare",      DisplayName = "Редкий",      Chance = 10,  Income = 10,   Color = Color3.fromRGB(70, 140, 255) },
	{ Name = "Epic",      DisplayName = "Эпический",   Chance = 4,   Income = 40,   Color = Color3.fromRGB(170, 80, 255) },
	{ Name = "Legendary", DisplayName = "Легендарный", Chance = 0.9, Income = 200,  Color = Color3.fromRGB(255, 190, 40) },
	{ Name = "Mythic",    DisplayName = "Мифический",  Chance = 0.1, Income = 1000, Color = Color3.fromRGB(255, 60, 90) },
}

-- Модификаторы. Odds = 1 из N. Проверяются от самого редкого к частому.
GhostConfig.Modifiers = {
	{ Name = "Rainbow", DisplayName = "Радужный", Odds = 1000, IncomeMult = 10 },
	{ Name = "Golden",  DisplayName = "Золотой",  Odds = 100,  IncomeMult = 5 },
	{ Name = "Big",     DisplayName = "Большой",  Odds = 10,   IncomeMult = 2 },
}

-- ===== ФУНКЦИИ =====

local function findById(list, id)
	for _, item in ipairs(list) do
		if item.Id == id then
			return item
		end
	end
	return nil
end

function GhostConfig.GetUpgrade(id: string) return findById(GhostConfig.Upgrades, id) end
function GhostConfig.GetPass(id: string) return findById(GhostConfig.Passes, id) end
function GhostConfig.GetProduct(id: string) return findById(GhostConfig.Products, id) end
function GhostConfig.GetSkin(id: string) return findById(GhostConfig.Skins, id) end

-- Цена следующего уровня улучшения (level = текущий уровень)
function GhostConfig.UpgradeCost(upgrade, level: number): number
	return math.floor(upgrade.BaseCost * upgrade.CostGrowth ^ level + 0.5)
end

-- Цена следующего уровня улучшения в алмазах
function GhostConfig.UpgradeDiamondCost(upgrade, level: number): number
	return math.max(1, math.floor(upgrade.DiamondBase * upgrade.DiamondGrowth ^ level + 0.5))
end

-- Значение характеристики на заданном уровне улучшения
function GhostConfig.UpgradeValue(id: string, level: number): number
	local weapon = GhostConfig.Weapons[GhostConfig.DefaultWeapon]
	local up = GhostConfig.GetUpgrade(id)
	if not up then
		return 0
	end
	if id == "Damage" then
		return weapon.Damage * (1 + up.PerLevel * level)
	elseif id == "Range" then
		return weapon.Range + up.PerLevel * level
	elseif id == "Grip" then
		return weapon.BreakAngle + up.PerLevel * level
	elseif id == "Bag" then
		return GhostConfig.BagCapacity + up.PerLevel * level
	elseif id == "Pad" then
		return GhostConfig.PadSlots + up.PerLevel * level
	end
	return 0
end

-- Типы сущностей по порядку (для Индекса): обычные зоны по возрастанию сложности, потом событийные
function GhostConfig.GetTypeList()
	local list = {}
	for zoneName, zone in pairs(GhostConfig.Zones) do
		if zone.ModelName then
			table.insert(list, {
				Type = zone.ModelName,
				Zone = zoneName,
				Order = (if zone.EventOnly then 100000 else 0) + (zone.RequiredSensitivity or 0),
			})
		end
	end
	table.sort(list, function(a, b)
		if a.Order ~= b.Order then
			return a.Order < b.Order
		end
		return a.Type < b.Type
	end)
	return list
end

-- Ролл редкости. luck = множитель удачи (1 = без бонуса).
-- Удача увеличивает вес всех редкостей, кроме первой (обычной).
function GhostConfig.RollRarity(luck: number?)
	luck = luck or 1

	local weights = {}
	local total = 0
	for i, rarity in ipairs(GhostConfig.Rarities) do
		local weight = rarity.Chance
		if i > 1 then
			weight *= luck
		end
		weights[i] = weight
		total += weight
	end

	local roll = math.random() * total
	for i, rarity in ipairs(GhostConfig.Rarities) do
		roll -= weights[i]
		if roll <= 0 then
			return rarity
		end
	end
	return GhostConfig.Rarities[1]
end

-- Ролл модификатора. Возвращает таблицу модификатора или nil.
function GhostConfig.RollModifier(luck: number?)
	luck = luck or 1
	for _, modifier in ipairs(GhostConfig.Modifiers) do
		if math.random() < luck / modifier.Odds then
			return modifier
		end
	end
	return nil
end

return GhostConfig
