--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remote = ReplicatedStorage:WaitForChild("HidanKakuzuPreviewAction") :: RemoteEvent
local gui = Instance.new("ScreenGui"); gui.Name = "HidanKakuzuPreviewGui"; gui.ResetOnSpawn = false; gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local panel = Instance.new("Frame"); panel.Size = UDim2.new(0, 232, 0, 268); panel.Position = UDim2.new(0, 14, 0, 14); panel.BackgroundColor3 = Color3.fromRGB(28, 42, 44); panel.BackgroundTransparency = 0.14; panel.BorderSizePixel = 0; panel.Parent = gui
local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = panel
local lay = Instance.new("UIListLayout"); lay.Padding = UDim.new(0, 6); lay.HorizontalAlignment = Enum.HorizontalAlignment.Center; lay.Parent = panel
local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 8); pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 8); pad.Parent = panel
local t = Instance.new("TextLabel"); t.Size = UDim2.new(1, 0, 0, 22); t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBold; t.TextSize = 12; t.TextColor3 = Color3.fromRGB(224, 238, 240); t.Text = "PREVIEW · HIDAN Y KAKUZU"; t.Parent = panel
local function btn(text: string, col: Color3, fn: () -> ())
	local b = Instance.new("TextButton"); b.Size = UDim2.new(1, 0, 0, 26); b.BackgroundColor3 = col; b.TextColor3 = Color3.fromRGB(240, 248, 250); b.Font = Enum.Font.GothamMedium; b.TextSize = 12; b.Text = text; b.BorderSizePixel = 0; b.Parent = panel
	local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 5); bc.Parent = b
	b.Activated:Connect(fn)
end
for i = 1, 5 do btn(if i == 5 then "Cámara 5 · Hidan/Kakuzu + Portal" else string.format("Ir a Cámara %d", i), if i == 5 then Color3.fromRGB(132, 46, 50) else Color3.fromRGB(48, 72, 74), function() remote:FireServer("JumpChamber", i) end) end
btn("Derrotar Hidan/Kakuzu (Activar Portal)", Color3.fromRGB(58, 128, 158), function() remote:FireServer("DefeatBoss") end)
btn("Reiniciar Jefe (Sellar Portal)", Color3.fromRGB(118, 52, 52), function() remote:FireServer("ResetBoss") end)
local n = Instance.new("TextLabel"); n.Size = UDim2.new(1, 0, 0, 24); n.BackgroundTransparency = 1; n.Font = Enum.Font.Gotham; n.TextSize = 11; n.TextWrapped = true; n.TextColor3 = Color3.fromRGB(142, 212, 244); n.Text = ""; n.Parent = panel
remote.OnClientEvent:Connect(function(ev: string, msg: string) if ev == "PortalEntered" then n.Text = msg end end)
