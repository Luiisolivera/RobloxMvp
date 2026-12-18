local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("BossRelojConfig"))
local remote = ReplicatedStorage:WaitForChild("RelojPreviewAction")
local controllers = script.Parent:WaitForChild("Controllers")
local Camera = require(controllers:WaitForChild("CameraController"))
local VFX = require(controllers:WaitForChild("VFX"):WaitForChild("Enemies"):WaitForChild("BossRelojVFX"))
local touch = UserInputService.TouchEnabled
local names = { Pulso = "Pulso de las Doce", Segundero = "Corte del Segundero",
	Pendulo = "Péndulo", Eco = "Eco inverso", Medianoche = "Medianoche",
	Transicion = "Cambio de fase", Meteoros = "Lluvia de Meteoros Oscuros" }

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "EnsayoBossReloj", false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = if touch then Vector2.new(.5, 0) else Vector2.zero
panel.Position = if touch then UDim2.new(.5, 0, 0, 10) else UDim2.fromOffset(18, 68)
panel.Size, panel.BackgroundColor3 = UDim2.new(.92, 0, 0, 120), Color3.fromRGB(20, 23, 41)
panel.Parent = gui
local clamp = Instance.new("UISizeConstraint", panel)
clamp.MaxSize = Vector2.new(408, 120)
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)

local function label(y, size, font)
	local object = Instance.new("TextLabel", panel)
	object.BackgroundTransparency = 1
	object.Position, object.Size = UDim2.new(0, 6, 0, y), UDim2.new(1, -12, 0, 24)
	object.Font, object.TextSize = font, size
	object.Text, object.TextColor3 = "", Color3.fromRGB(233, 239, 255)
	return object
end
local title = label(5, 17, Enum.Font.GothamBold)
local detail = label(30, 13, Enum.Font.Gotham)

local bar = Instance.new("Frame", panel)
bar.BackgroundTransparency = 1
bar.Position, bar.Size = UDim2.new(0, 8, 0, 65), UDim2.new(1, -16, 0, 44)
local actions = {
	{ "Golpear · Q", "Hit", Enum.KeyCode.Q },
	{ "Fase 2 · P", "Phase", Enum.KeyCode.P },
	{ "Meteoros · M", "Meteors", Enum.KeyCode.M },
	{ "Reiniciar · R", "Reset", Enum.KeyCode.R },
}
for i, action in actions do
	local button = Instance.new("TextButton", bar)
	button.Position, button.Size = UDim2.new((i - 1) / #actions, 2, 0, 0), UDim2.new(1 / #actions, -4, 1, 0)
	button.Font, button.TextSize = Enum.Font.GothamBold, 13
	button.Text = if touch then string.split(action[1], " · ")[1] else action[1]
	button.TextColor3, button.BackgroundColor3 = Color3.fromRGB(237, 244, 255), Color3.fromRGB(55, 66, 112)
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 7)
	button.Activated:Connect(function() remote:FireServer(action[2]) end)
end
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	for _, action in actions do
		if input.KeyCode == action[3] then remote:FireServer(action[2]) end
	end
end)

remote.OnClientEvent:Connect(function(kind, origin)
	if kind == "Death" then
		VFX.Death(origin)
	elseif kind == "HitFx" then
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = workspace.Terrain, workspace.Terrain
		a.WorldPosition, b.WorldPosition = origin, Vector3.new(0, 10, 0)
		local ray = Instance.new("Beam", a)
		ray.Attachment0, ray.Attachment1 = a, b
		ray.Color, ray.Width0, ray.Width1 = ColorSequence.new(Color3.fromRGB(172, 255, 229)), .38, .14
		ray.FaceCamera, ray.LightEmission = true, 1
		TweenService:Create(ray, TweenInfo.new(.18), { Width0 = 0, Width1 = 0 }):Play()
		Debris:AddItem(a, .25)
		Debris:AddItem(b, .25)
	end
end)

local focus = Vector3.new(0, 3, 19)
RunService:BindToRenderStep("RelojCamaraEnsayo", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then focus = focus:Lerp(root.Position:Lerp(Vector3.new(0, 5, 0), .37), 1 - math.exp(-9 * dt)) end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 32
	cam.CFrame = Camera.ComputeCameraCFrame(focus, cam.ViewportSize, touch) * VFX.CameraOffset(dt)
end)

local current, encoded, state
local function checkBoss()
	current = CollectionService:GetTagged(Config.Tag)[1]
	encoded, state = nil, nil
end
CollectionService:GetInstanceAddedSignal(Config.Tag):Connect(checkBoss)
CollectionService:GetInstanceRemovedSignal(Config.Tag):Connect(checkBoss)
checkBoss()
RunService.Heartbeat:Connect(function()
	local enemy = current and current:FindFirstChildOfClass("Humanoid")
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if enemy then
		local nextEncoded = current:GetAttribute(Config.State)
		if encoded ~= nextEncoded then
			encoded = nextEncoded
			state = if encoded then HttpService:JSONDecode(encoded) else nil
		end
		title.Text = string.format("Jefe del Reloj  ·  %d / %d", math.ceil(enemy.Health), enemy.MaxHealth)
		local action = if state then names[state.move] elseif current:GetAttribute("RelojWalking") then "Avanzando" else "En guardia"
		detail.Text = string.format("%s  ·  Tu vida %d", action,
			if hum then math.ceil(hum.Health) else 0)
	else
		title.Text = if workspace:GetAttribute("RelojPreviewVictory") then "Victoria" else "Preparando la arena"
		detail.Text = "Usa Reiniciar para volver a combatir"
	end
end)
