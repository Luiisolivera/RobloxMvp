--!strict
-- Panel de preview para probar los 11 escenarios distintos de Kimimaro, re-tirar 1–3 puertas
-- aleatorias con carteles de habilidad y comprobar el portal 3D dorado hacia Gaara.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = ReplicatedStorage:WaitForChild("KimimaroPreviewAction") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "KimimaroPreviewGui"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local panel = Instance.new("ScrollingFrame")
panel.Size = UDim2.new(0, 232, 0, 420)
panel.Position = UDim2.new(0, 12, 0, 12)
panel.BackgroundColor3 = Color3.fromRGB(28, 42, 30)
panel.BackgroundTransparency = 0.14
panel.BorderSizePixel = 0
panel.CanvasSize = UDim2.new(0, 0, 0, 0)
panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
panel.ScrollBarThickness = 5
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 5)
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Top
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = panel

local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 8)
pad.PaddingBottom = UDim.new(0, 8)
pad.PaddingLeft = UDim.new(0, 8)
pad.PaddingRight = UDim.new(0, 10)
pad.Parent = panel

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local title = Instance.new("TextLabel")
title.LayoutOrder = nextOrder()
title.Size = UDim2.new(1, 0, 0, 22)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextColor3 = Color3.fromRGB(238, 246, 226)
title.Text = "PREVIEW · KIMIMARO (NO LINEAL)"
title.Parent = panel

local notice = Instance.new("TextLabel")
notice.LayoutOrder = nextOrder()
notice.Size = UDim2.new(1, 0, 0, 34)
notice.BackgroundTransparency = 1
notice.Font = Enum.Font.Gotham
notice.TextSize = 11
notice.TextWrapped = true
notice.TextColor3 = Color3.fromRGB(255, 224, 132)
notice.Text = "Listo para probar"
notice.Parent = panel

local function addButton(text: string, color: Color3, onClick: () -> ())
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = nextOrder()
	btn.Size = UDim2.new(1, 0, 0, 24)
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.fromRGB(246, 252, 242)
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 11
	btn.Text = text
	btn.BorderSizePixel = 0
	btn.Parent = panel

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 5)
	c.Parent = btn

	btn.Activated:Connect(onClick)
end

addButton("🎲 Re-tirar 1–3 Puertas aquí", Color3.fromRGB(58, 114, 68), function()
	remote:FireServer("RerollDoors")
end)

addButton("🔄 Nueva Run (Antesala 1/7)", Color3.fromRGB(72, 98, 66), function()
	remote:FireServer("ResetRun")
end)

local templates = {
	{ "Combat_ClaroFlores", "⚔ Claro de las Flores", Color3.fromRGB(52, 76, 52) },
	{ "Combat_AvenidaCostillas", "⚔ Avenida de Costillas", Color3.fromRGB(52, 76, 52) },
	{ "Combat_SantuarioHuesos", "⚔ Santuario de Fémures", Color3.fromRGB(52, 76, 52) },
	{ "Combat_RotondaColmillos", "⚔ Rotonda Circular", Color3.fromRGB(52, 76, 52) },
	{ "Combat_BarrancoQuebrado", "⚔ Barranco de Espinas", Color3.fromRGB(52, 76, 52) },
	{ "Combat_ArboledaBambu", "⚔ Arboleda de Bambú", Color3.fromRGB(52, 76, 52) },
	{ "Event_Mercader", "✦ Vacía · Mercader", Color3.fromRGB(122, 92, 42) },
	{ "Event_RefugioAliado", "✦ Vacía · Refugio Aliado", Color3.fromRGB(122, 82, 48) },
	{ "Event_SantuarioHelecho", "✦ Vacía · Santuario", Color3.fromRGB(54, 104, 86) },
	{ "Event_ClaroReliquias", "✦ Vacía · Claro Reliquias", Color3.fromRGB(80, 88, 68) },
	{ "Boss_KimimaroAltar", "☠ Cámara 8 · Kimimaro + Portal", Color3.fromRGB(82, 74, 46) },
}

for _, entry in ipairs(templates) do
	local id, label, col = entry[1], entry[2], entry[3]
	addButton(label :: string, col :: Color3, function()
		remote:FireServer("LoadTemplate", id)
	end)
end

addButton("Derrotar Kimimaro (Activar Portal)", Color3.fromRGB(168, 122, 42), function()
	remote:FireServer("DefeatKimimaro")
end)

addButton("Reiniciar Kimimaro (Sellar Portal)", Color3.fromRGB(118, 56, 56), function()
	remote:FireServer("ResetBoss")
end)

remote.OnClientEvent:Connect(function(eventType: string, msg: string)
	if eventType == "Notice" then
		notice.Text = msg
	end
end)
