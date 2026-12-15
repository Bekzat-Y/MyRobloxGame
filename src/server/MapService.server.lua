-- Script (обычный Script): ServerScriptService > MapService  (в проекте Rojo: src/server/MapService.server.lua)
-- При запуске игры строит карту (MapBuilder) и настраивает свет.
-- Твои собственные постройки держи в Workspace.HandBuilt: эту папку скрипт не трогает.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local configFolder = ReplicatedStorage:WaitForChild("Config")
local MapConfig = require(configFolder:WaitForChild("MapConfig"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))

-- Папка для построек, которые ты делаешь руками в редакторе
if not workspace:FindFirstChild("HandBuilt") then
	local folder = Instance.new("Folder")
	folder.Name = "HandBuilt"
	folder.Parent = workspace
end

-- Свет: дневное небо и мягкое освещение
if MapConfig.ApplyLighting then
	local settings = MapConfig.Lighting
	Lighting.ClockTime = settings.ClockTime
	Lighting.Brightness = settings.Brightness
	Lighting.Ambient = settings.Ambient
	Lighting.OutdoorAmbient = settings.OutdoorAmbient
end

if workspace:FindFirstChild("BakedMap") then
	-- Есть запечённая карта (ты правишь её руками), поэтому по коду не строим
	local generated = workspace:FindFirstChild("GeneratedMap")
	if generated then
		generated:Destroy()
	end
	print("MapService: найдена запечённая карта BakedMap, автоматическая генерация отключена.")
else
	MapBuilder.Build(false)
end
