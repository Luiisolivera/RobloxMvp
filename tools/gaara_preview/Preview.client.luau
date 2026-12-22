--!strict
-- Panel minimalista en cliente para probar las 5 cámaras de Gaara, la escala de Shukaku y el portal 3D.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = ReplicatedStorage:WaitForChild("GaaraPreviewAction") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "GaaraPreviewGui"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 232, 0, 300)
panel.Position = UDim2.new(0, 14, 0, 14)
panel.BackgroundColor3 = Color3.fromRGB(48, 36, 22)
panel.BackgroundTransparency = 0.14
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
title.TextColor3 = Color3.fromRGB(255, 232, 182)
title.Text = "PREVIEW · ARENA GAARA / SHUKAKU"
title.Parent = panel

local function addButton(text: string, color: Color3, onClick: () -> ())
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 26)
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.fromRGB(255, 248, 236)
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
	local label = if i == 5 then "Cámara 5 · Estadio Shukaku" else string.format("Ir a Cámara %d", i)
	local col = if i == 5 then Color3.fromRGB(168, 114, 42) else Color3.fromRGB(92, 68, 42)
	addButton(label, col, function()
		remote:FireServer("JumpChamber", i)
	end)
end

addButton("Probar Fase 2 (Shukaku Gigante)", Color3.fromRGB(132, 92, 38), function()
	remote:FireServer("SpawnShukaku")
end)

addButton("Derrotar Jefe (Activar Portal)", Color3.fromRGB(78, 62, 146), function()
	remote:FireServer("DefeatBoss")
end)

addButton("Reiniciar Gaara (Sellar Portal)", Color3.fromRGB(122, 54, 48), function()
	remote:FireServer("ResetBoss")
end)

local notice = Instance.new("TextLabel")
notice.Size = UDim2.new(1, 0, 0, 24)
notice.BackgroundTransparency = 1
notice.Font = Enum.Font.Gotham
notice.TextSize = 11
notice.TextWrapped = true
notice.TextColor3 = Color3.fromRGB(255, 218, 132)
notice.Text = ""
notice.Parent = panel

remote.OnClientEvent:Connect(function(eventType: string, msg: string)
	if eventType == "PortalEntered" then
		notice.Text = msg
	end
end)
