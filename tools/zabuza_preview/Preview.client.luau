--!strict
-- Panel minimalista en cliente para probar las 5 cámaras de Zabuza y la activación del portal 3D.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = ReplicatedStorage:WaitForChild("ZabuzaPreviewAction") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "ZabuzaPreviewGui"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 210, 0, 268)
panel.Position = UDim2.new(0, 14, 0, 14)
panel.BackgroundColor3 = Color3.fromRGB(22, 32, 42)
panel.BackgroundTransparency = 0.15
panel.BorderSizePixel = 0
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Top
layout.Parent = panel

local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 8)
pad.PaddingLeft = UDim.new(0, 8)
pad.PaddingRight = UDim.new(0, 8)
pad.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 22)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextColor3 = Color3.fromRGB(190, 232, 248)
title.Text = "PREVIEW · PUENTE ZABUZA"
title.Parent = panel

local function addButton(text: string, color: Color3, onClick: () -> ())
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 26)
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.fromRGB(238, 248, 255)
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 12
	btn.Text = text
	btn.BorderSizePixel = 0
	btn.Parent = panel

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = btn

	btn.Activated:Connect(onClick)
end

for i = 1, 5 do
	local label = if i == 5 then "Cámara 5 · Zabuza + Portal" else string.format("Ir a Cámara %d", i)
	local col = if i == 5 then Color3.fromRGB(48, 96, 122) else Color3.fromRGB(42, 58, 72)
	addButton(label, col, function()
		remote:FireServer("JumpChamber", i)
	end)
end

addButton("Derrotar Zabuza (Activar Portal)", Color3.fromRGB(32, 134, 146), function()
	remote:FireServer("DefeatZabuza")
end)

addButton("Reiniciar Zabuza (Sellar Portal)", Color3.fromRGB(118, 56, 56), function()
	remote:FireServer("ResetBoss")
end)

local notice = Instance.new("TextLabel")
notice.Size = UDim2.new(1, 0, 0, 24)
notice.BackgroundTransparency = 1
notice.Font = Enum.Font.Gotham
notice.TextSize = 11
notice.TextWrapped = true
notice.TextColor3 = Color3.fromRGB(130, 240, 255)
notice.Text = ""
notice.Parent = panel

remote.OnClientEvent:Connect(function(eventType: string, msg: string)
	if eventType == "PortalEntered" then
		notice.Text = msg
	end
end)
