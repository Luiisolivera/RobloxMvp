--!strict
-- Inspección local de las estatuas de la galería.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local player = Players.LocalPlayer
local Inspection = {}

local focus: Vector3? = nil
local gui: ScreenGui? = nil
local yaw, pitch, distance = 0, 0.12, 23
local dragging: InputObject? = nil
local lastTouch = Vector2.zero
local controls: any = nil
local started = false

local function close()
	focus = nil
	dragging = nil
	if gui then
		gui:Destroy()
		gui = nil
	end
	if controls then controls:Enable() end
end

local function reset()
	yaw, pitch, distance = 0, 0.12, 23
end

local function zoom(delta: number)
	distance = math.clamp(distance + delta, 7, 40)
end

local function open(position: Vector3)
	if focus then close() end
	focus = position
	reset()
	if controls then controls:Disable() end
	local screen = Instance.new("ScreenGui")
	screen.Name = "GalleryInspection"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 80
	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
	local surface = Instance.new("Frame")
	surface.Size = UDim2.fromScale(1, 1)
	surface.BackgroundTransparency = 1
	surface.Active = true
	surface.Parent = screen
	surface.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			lastTouch = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -24)
	panel.Size = UDim2.new(0.9, 0, 0, 94)
	panel.BackgroundColor3 = Color3.fromRGB(27, 23, 43)
	panel.BackgroundTransparency = 0.12
	panel.Parent = screen
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(520, 94)
	limit.Parent = panel
	Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 12)
	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.new(1, -12, 0, 36)
	hint.Position = UDim2.fromOffset(6, 2)
	hint.BackgroundTransparency = 1
	hint.Text = "Arrastra para girar · Rueda o + / − para acercar"
	hint.TextColor3 = Color3.fromRGB(240, 232, 255)
	hint.Font = Enum.Font.GothamMedium
	hint.TextScaled = true
	hint.Parent = panel
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 16
	textLimit.Parent = hint
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.new(0, 8, 0, 42)
	row.Size = UDim2.new(1, -16, 0, 42)
	row.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = row
	for _, entry in ipairs({
		{ "−", function() zoom(3) end },
		{ "+", function() zoom(-3) end },
		{ "Frente", reset },
		{ "Cerrar", close },
	}) do
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(0.23, -5, 1, 0)
		button.BackgroundColor3 = Color3.fromRGB(72, 48, 112)
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Font = Enum.Font.GothamBold
		button.TextScaled = true
		button.Text = entry[1] :: string
		button.Parent = row
		Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
		button.Activated:Connect(entry[2] :: () -> ())
	end
end

function Inspection.Start()
	if started then return end
	started = true
	task.spawn(function()
		local scripts = player:WaitForChild("PlayerScripts")
		local module = scripts:WaitForChild("PlayerModule", 10)
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(function() return require(module):GetControls() end)
			if ok then controls = result end
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who == player and prompt.Name == "InspeccionarGaleria" then
			local position = prompt:GetAttribute("Focus")
			if typeof(position) == "Vector3" then open(position) end
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not focus then return end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom(-input.Position.Z * 2)
		elseif dragging and input.UserInputType == Enum.UserInputType.MouseMovement
			and dragging.UserInputType == Enum.UserInputType.MouseButton1 then
			yaw -= input.Delta.X * 0.009
			pitch = math.clamp(pitch + input.Delta.Y * 0.009, -1.25, 1.25)
		elseif dragging == input and input.UserInputType == Enum.UserInputType.Touch then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			local delta = p - lastTouch
			lastTouch = p
			yaw -= delta.X * 0.009
			pitch = math.clamp(pitch + delta.Y * 0.009, -1.25, 1.25)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = nil end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if focus and (input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.Escape) then close() end
	end)
	player.CharacterAdded:Connect(close)
end

function Inspection.IsActive(): boolean
	return focus ~= nil
end

function Inspection.Update(): boolean
	local target = focus
	if not target then return false end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or (root.Position - target).Magnitude > 45 then
		close()
		return false
	end
	local camera = workspace.CurrentCamera
	if camera then
		local offset = Vector3.new(math.sin(yaw)*math.cos(pitch), math.sin(pitch), math.cos(yaw)*math.cos(pitch)) * distance
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 40
		camera.CFrame = CFrame.lookAt(target + offset, target)
	end
	return true
end

return Inspection
