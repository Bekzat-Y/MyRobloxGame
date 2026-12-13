-- Script (обычный Script): ServerScriptService > WorldSetup  (в проекте Rojo: src/server/WorldSetup.server.lua)
-- При запуске игры сам создаёт папку Zones и бруски зон/площадки, если их ещё нет.
-- Если ты сделал свои бруски с такими же именами, скрипт их не трогает.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GhostConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("GhostConfig"))

-- Где появятся бруски (относительно центра карты). Подвинь под свою карту.
local LAYOUT = {
	Zone1 = { Position = Vector3.new(-100, 0.5, -80), Size = Vector3.new(80, 1, 80), Color = Color3.fromRGB(90, 200, 110) },
	Zone2 = { Position = Vector3.new(0, 0.5, -80), Size = Vector3.new(80, 1, 80), Color = Color3.fromRGB(235, 235, 255) },
	Zone3 = { Position = Vector3.new(100, 0.5, -80), Size = Vector3.new(80, 1, 80), Color = Color3.fromRGB(220, 60, 60) },
	ReleasePad = { Position = Vector3.new(0, 0.5, 80), Size = Vector3.new(50, 1, 50), Color = Color3.fromRGB(80, 140, 255) },
}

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