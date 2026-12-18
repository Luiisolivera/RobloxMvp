-- Runs only in the dedicated inspection place.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local model = Workspace:WaitForChild("BossReloj_Estudio")
local clip = ReplicatedStorage:WaitForChild("ReposoBossReloj")
local motors = {}
for _, child in model:GetDescendants() do
	if child:IsA("Motor6D") then
		motors[child.Part1.Name] = child
	end
end

local keys = clip:GetKeyframes()
table.sort(keys, function(a, b)
	return a.Time < b.Time
end)

local frames = {}
for _, key in keys do
	local poses = {}
	for _, pose in key:GetDescendants() do
		local joint = motors[pose.Name]
		if pose:IsA("Pose") and joint then
			poses[joint] = pose.CFrame
		end
	end
	table.insert(frames, { time = key.Time, poses = poses })
end

local duration = frames[#frames].time
local index = 1
RunService.PreSimulation:Connect(function()
	local time = Workspace:GetServerTimeNow() % duration
	if time < frames[index].time then
		index = 1
	end
	while frames[index + 1].time <= time do
		index += 1
	end
	local current, following = frames[index], frames[index + 1]
	local fraction = (time - current.time) / (following.time - current.time)
	for joint, pose in current.poses do
		joint.Transform = pose:Lerp(following.poses[joint], fraction)
	end
end)

local views = {
	{ "Frente", Vector3.new(1, 9.9, -67), Vector3.new(1, 9.2, 0) },
	{ "Perfil", Vector3.new(-61, 11.6, 0.4), Vector3.new(0, 9.2, 0) },
	{ "Espalda", Vector3.new(-1, 10.4, 66), Vector3.new(0, 9.2, 0) },
	{ "Detalle", Vector3.new(-0.7, 15.2, -24), Vector3.new(0, 14.35, 0) },
}
local selected = 1
local function applyCamera()
	local camera = Workspace.CurrentCamera
	if camera then
		local view = views[selected]
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(view[2], view[3])
		camera.Focus = CFrame.new(view[3])
		camera.FieldOfView = if camera.ViewportSize.X < camera.ViewportSize.Y then 39 else 21
	end
end
RunService:BindToRenderStep("CamaraPruebaReloj", Enum.RenderPriority.Camera.Value + 1, applyCamera)

local gui = Instance.new("ScreenGui")
gui.Name = "SalaDePrueba"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local bar = Instance.new("Frame")
bar.Name = "Vistas"
bar.BackgroundTransparency = 1
bar.Size = UDim2.new(0.95, 0, 0, 46)
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.new(0.5, 0, 1, -12)
bar.Parent = gui

local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MaxSize = Vector2.new(430, 46)
sizeLimit.Parent = bar

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 6)
layout.Parent = bar

local buttons = {}
local function updateButtons()
	for i, button in buttons do
		button.BackgroundColor3 = if i == selected then Color3.fromRGB(174, 187, 230)
			else Color3.fromRGB(39, 41, 60)
		button.TextColor3 = if i == selected then Color3.fromRGB(18, 20, 34)
			else Color3.fromRGB(235, 235, 250)
	end
end
for i, view in views do
	local button = Instance.new("TextButton")
	button.Name = view[1]
	button.Text = view[1]
	button.Size = UDim2.new(0.25, -5, 1, 0)
	button.LayoutOrder = i
	button.Font = Enum.Font.GothamMedium
	button.TextSize = 14
	button.Parent = bar
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = button
	button.Activated:Connect(function()
		selected = i
		updateButtons()
	end)
	buttons[i] = button
end
updateButtons()

task.spawn(function()
	local joints = { motors.WingRootL, motors.HairBack, motors.RuedaMayorL }
	local before = {}
	local moved = {}
	for i, joint in joints do
		before[i] = joint.Part0.CFrame:ToObjectSpace(joint.Part1.CFrame)
	end
	for _ = 1, 6 do
		task.wait(0.32)
		for i, joint in joints do
			local current = joint.Part0.CFrame:ToObjectSpace(joint.Part1.CFrame)
			local _, radians = before[i]:ToObjectSpace(current):ToAxisAngle()
			moved[i] = moved[i] or math.abs(radians) > 0.0003
		end
	end
	for i, joint in joints do
		assert(moved[i], joint.Name .. " no se mueve en el cliente")
	end
	print("[BossRelojSala] Reposo visible en el cliente. Alas, melena y engranaje verificados.")
end)
