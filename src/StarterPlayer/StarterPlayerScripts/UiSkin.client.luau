--!strict
-- Доводит все экраны игрока до общего стиля (Ui.skin). Свои экраны не создаёт.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ui = require(ReplicatedStorage.Shared.Ui)

-- полноэкранные эффекты погоды не трогаем
local SKIP = {WeatherFX = true, WhiteOut = true}

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local function take(g: Instance)
	if g:IsA("ScreenGui") and not SKIP[g.Name] then Ui.skin(g) end
end
for _, g in playerGui:GetChildren() do take(g) end
playerGui.ChildAdded:Connect(take)
