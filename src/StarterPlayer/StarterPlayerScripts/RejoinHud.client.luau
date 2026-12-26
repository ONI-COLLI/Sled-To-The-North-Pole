--!strict
-- Вылетел из забега и зашёл снова: маленькая плашка сверху «вернуться к группе» (RejoinService)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ui = require(ReplicatedStorage.Shared.Ui)
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Rejoin", 60) :: RemoteEvent?
if not remote then return end
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui"); gui.Name = "RejoinHud"; gui.ResetOnSpawn = false; gui.DisplayOrder = 6; gui.Enabled = false
Ui.autoScale(gui)
local box = Ui.pill(gui, UDim2.fromOffset(380, 104), UDim2.new(0.5, 0, 0, 84), Vector2.new(0.5, 0))
local head = Ui.label(box, "Your run is waiting", 20, { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 8), TextXAlignment = Enum.TextXAlignment.Left })
local info = Ui.label(box, "", 15, { Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 32), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.Colors.Grey })
local go = Ui.button(box, "Return", Ui.Colors.Green, { Size = UDim2.fromOffset(236, 38), Position = UDim2.fromOffset(12, 58), TextSize = 17 })
local no = Ui.button(box, "Leave it", nil, { Size = UDim2.fromOffset(110, 38), Position = UDim2.fromOffset(258, 58), TextSize = 17 })
gui.Parent = player:WaitForChild("PlayerGui")

remote.OnClientEvent:Connect(function(what: string, meters: number?, people: number?)
	if what ~= "offer" then gui.Enabled = false return end
	while player:GetAttribute("LoaderDone") ~= true do task.wait(0.2) end
	local n = people or 0
	info.Text = ("%.1f km  ·  %s"):format((meters or 0) / 1000, if n > 1 then n .. " players in the sled" elseif n == 1 then "1 player in the sled" else "starts where you stopped")
	go.Text = "Return"
	gui.Enabled = true
end)
go.Activated:Connect(function()
	go.Text = "Returning..."
	remote:FireServer("go")
	task.delay(4, function() if go.Text == "Returning..." then gui.Enabled = false end end)
end)
no.Activated:Connect(function() gui.Enabled = false; remote:FireServer("no") end)
_ = head
