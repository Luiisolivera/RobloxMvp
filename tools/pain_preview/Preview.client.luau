--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remote = ReplicatedStorage:WaitForChild("PainPreviewAction") :: RemoteEvent
local gui = Instance.new("ScreenGui"); gui.Name = "PainPreviewGui"; gui.ResetOnSpawn = false; gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local panel = Instance.new("Frame"); panel.Size = UDim2.new(0, 232, 0, 268); panel.Position = UDim2.new(0, 14, 0, 14); panel.BackgroundColor3 = Color3.fromRGB(48, 36, 56); panel.BackgroundTransparency = 0.14; panel.BorderSizePixel = 0; panel.Parent = gui
local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = panel
local lay = Instance.new("UIListLayout"); lay.Padding = UDim.new(0, 6); lay.HorizontalAlignment = Enum.HorizontalAlignment.Center; lay.Parent = panel
local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 8); pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 8); pad.Parent = panel
local t = Instance.new("TextLabel"); t.Size = UDim2.new(1, 0, 0, 22); t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBold; t.TextSize = 13; t.TextColor3 = Color3.fromRGB(238, 224, 255); t.Text = "PREVIEW · CRÁTER PAIN"; t.Parent = panel
local function btn(text: string, col: Color3, fn: () -> ())
	local b = Instance.new("TextButton"); b.Size = UDim2.new(1, 0, 0, 26); b.BackgroundColor3 = col; b.TextColor3 = Color3.fromRGB(246, 242, 252); b.Font = Enum.Font.GothamMedium; b.TextSize = 12; b.Text = text; b.BorderSizePixel = 0; b.Parent = panel
	local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 5); bc.Parent = b
	b.Activated:Connect(fn)
end
for _, entry in ipairs({
	{ 1, "Cámara 1 · Puerta Konoha" },
	{ 2, "Cámara 2 · Aldea Asediada" },
	{ 3, "Cámara 3 · Plaza del Hokage" },
	{ 4, "Cámara 4 · Campo Devastado" },
	{ 5, "Cámara 5 · Pain + Portal" },
}) do
	local idx = entry[1] :: number
	local lbl = entry[2] :: string
	btn(lbl, if idx == 5 then Color3.fromRGB(122, 68, 178) else Color3.fromRGB(76, 54, 88), function() remote:FireServer("JumpChamber", idx) end)
end
btn("Derrotar Pain (Activar Portal)", Color3.fromRGB(48, 138, 122), function() remote:FireServer("DefeatBoss") end)
btn("Reiniciar Pain (Sellar Portal)", Color3.fromRGB(128, 52, 56), function() remote:FireServer("ResetBoss") end)
local n = Instance.new("TextLabel"); n.Size = UDim2.new(1, 0, 0, 24); n.BackgroundTransparency = 1; n.Font = Enum.Font.Gotham; n.TextSize = 11; n.TextWrapped = true; n.TextColor3 = Color3.fromRGB(118, 248, 222); n.Text = ""; n.Parent = panel
remote.OnClientEvent:Connect(function(ev: string, msg: string) if ev == "PortalEntered" then n.Text = msg end end)
