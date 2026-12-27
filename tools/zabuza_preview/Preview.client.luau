--!strict
-- Panel de preview para probar los 11 escenarios distintos de Zabuza, re-tirar 1–3 puertas
-- aleatorias con carteles de habilidad y comprobar el portal 3D del minijefe.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = ReplicatedStorage:WaitForChild("ZabuzaPreviewAction") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "ZabuzaPreviewGui"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local panel = Instance.new("ScrollingFrame")
panel.Size = UDim2.new(0, 232, 0, 420)
panel.Position = UDim2.new(0, 12, 0, 12)
panel.BackgroundColor3 = Color3.fromRGB(20, 30, 40)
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
title.TextColor3 = Color3.fromRGB(190, 232, 248)
title.Text = "PREVIEW · ZABUZA (NO LINEAL)"
title.Parent = panel

local notice = Instance.new("TextLabel")
notice.LayoutOrder = nextOrder()
notice.Size = UDim2.new(1, 0, 0, 34)
notice.BackgroundTransparency = 1
notice.Font = Enum.Font.Gotham
notice.TextSize = 11
notice.TextWrapped = true
notice.TextColor3 = Color3.fromRGB(130, 240, 255)
notice.Text = "Listo para probar"
notice.Parent = panel

local function addButton(text: string, color: Color3, onClick: () -> ())
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = nextOrder()
	btn.Size = UDim2.new(1, 0, 0, 24)
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.fromRGB(238, 248, 255)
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

addButton("🎲 Re-tirar 1–3 Puertas aquí", Color3.fromRGB(48, 104, 148), function()
	remote:FireServer("RerollDoors")
end)

addButton("🔄 Nueva Run (Antesala 1/7)", Color3.fromRGB(64, 92, 120), function()
	remote:FireServer("ResetRun")
end)

local templates = {
	{ "Combat_MuelleBastion", "⚔ Muelle del Puente", Color3.fromRGB(44, 62, 78) },
	{ "Combat_AndamiosAlameda", "⚔ Pasarela de Andamios", Color3.fromRGB(44, 62, 78) },
	{ "Combat_PatioCarga", "⚔ Patio de Carga (Grande)", Color3.fromRGB(44, 62, 78) },
	{ "Combat_RotondaPilares", "⚔ Rotonda Circular", Color3.fromRGB(44, 62, 78) },
	{ "Combat_RuinaQuebrada", "⚔ Tramo Fracturado", Color3.fromRGB(44, 62, 78) },
	{ "Combat_EsclusaTorii", "⚔ Esclusa Torii Elevada", Color3.fromRGB(44, 62, 78) },
	{ "Event_Mercader", "✦ Vacía · Mercader", Color3.fromRGB(122, 92, 42) },
	{ "Event_RefugioAliado", "✦ Vacía · Refugio Aliado", Color3.fromRGB(122, 82, 48) },
	{ "Event_SantuarioNiebla", "✦ Vacía · Santuario", Color3.fromRGB(48, 102, 114) },
	{ "Event_AlmacenReliquias", "✦ Vacía · Bodega Evento", Color3.fromRGB(76, 84, 96) },
	{ "Boss_ZabuzaAltar", "☠ Cámara 8 · Zabuza + Portal", Color3.fromRGB(62, 54, 112) },
}

for _, entry in ipairs(templates) do
	local id, label, col = entry[1], entry[2], entry[3]
	addButton(label :: string, col :: Color3, function()
		remote:FireServer("LoadTemplate", id)
	end)
end

addButton("Derrotar Zabuza (Activar Portal)", Color3.fromRGB(32, 134, 146), function()
	remote:FireServer("DefeatZabuza")
end)

addButton("Reiniciar Zabuza (Sellar Portal)", Color3.fromRGB(118, 56, 56), function()
	remote:FireServer("ResetBoss")
end)

remote.OnClientEvent:Connect(function(eventType: string, msg: string)
	if eventType == "Notice" then
		notice.Text = msg
	end
end)
