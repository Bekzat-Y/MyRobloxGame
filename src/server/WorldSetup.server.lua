-- Script (обычный Script): ServerScriptService > WorldSetup  (в проекте Rojo: src/server/WorldSetup.server.lua)
-- При запуске игры создаёт то, чего ещё нет: бруски зон, площадку выпуска и манекен.
-- Вся работа в модуле WorldBuilder (его же использует "запекание" карты).

local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

WorldBuilder.Ensure()
