--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local config = require(ReplicatedStorage.Shared.Configs.GalleryConfig)
local GalleryMeshes = require(script.Parent.GalleryMeshes)
local VettoPlayback = require(script.Parent.GalleryVetto)
local Gallery = {}

local function part(parent: Instance, name: string, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local function prompt(p: BasePart, action: string, object: string): ProximityPrompt
	local q = Instance.new("ProximityPrompt")
	q.ActionText = action
	q.ObjectText = object
	q.HoldDuration = 0.2
	q.MaxActivationDistance = 12
	q.Parent = p
	return q
end

local function move(player: Player, target: CFrame)
	local character = player.Character
	if character and character:FindFirstChild("HumanoidRootPart") then
		character:PivotTo(target)
	end
end

local function sign(p: BasePart, text: string, height: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 44)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = 65
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(235, 224, 255)
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
end

function Gallery.Build(lobby: Instance, lobbyCenter: Vector3, parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Gallery"
	folder:SetAttribute("Selected", 1)
	folder.Parent = parent
	local c = config.Center
	local nativeDisplay: Model? = nil
	local playback: any = nil
	local motionLabel: TextLabel? = nil
	local motionControls: {BasePart} = {}
	local function showNative(index: number)
		if playback then playback.Destroy(); playback = nil end
		if motionLabel then motionLabel.Text = "" end
		if nativeDisplay then
			if nativeDisplay.Name == "ExhibicionNativa" then
				nativeDisplay:Destroy()
			else
				nativeDisplay.Parent = nil
			end
			nativeDisplay = nil
		end
		local entry = config.Characters[index]
		local asset = if entry.Native then ServerStorage:FindFirstChild(entry.Native) else nil
		if not asset or not asset:IsA("Model") then
			-- Fallback automático a mallas comprimidas en ReplicatedStorage.GalleryModels
			task.defer(function()
				local model = GalleryMeshes.Get(entry.Id)
				if folder:GetAttribute("Selected") ~= index then
					return
				end
				if model then
					model.Parent = folder
					nativeDisplay = model
					if motionLabel then
						motionLabel.Text = ""
					end
				else
					local err = GalleryMeshes.GetLastError(entry.Id) or ""
					if motionLabel then
						if string.find(err, "EditableImage") or string.find(err, "EditableMesh") then
							motionLabel.Text = "Activa Allow Mesh/Image APIs en Security"
						else
							motionLabel.Text = "Modelo no disponible"
						end
					end
					if entry.Native then
						warn("[Galería] Falta el modelo nativo " .. entry.Native .. " y falló el respaldo " .. entry.Id)
					end
				end
			end)
			return
		end
		local template: Instance = asset
		local model = template:Clone()
		model.Name = "ExhibicionNativa"
		for _, child in model:GetDescendants() do
			if child:IsA("BasePart") then
				child.Anchored = true
				child.CanCollide = false
				child.CanTouch = false
				child.CanQuery = false
			end
		end
		for _, child in model:GetDescendants() do
			if child:IsA("BaseScript") or child:IsA("ModuleScript") or (entry.Id ~= "Vetto" and (child:IsA("Humanoid") or child:IsA("AnimationController") or child:IsA("JointInstance") or child:IsA("WeldConstraint"))) then
				child:Destroy()
			end
		end
		local _, size = model:GetBoundingBox()
		if size.Y > 0 then model:ScaleTo(model:GetScale() * (if entry.Id == "Vetto" then 6 else 12) / size.Y) end
		local bounds, scaled = model:GetBoundingBox()
		local target = c + Vector3.new(0, 2.12 + scaled.Y / 2, -5)
		local pivot = model:GetPivot()
		model:PivotTo(CFrame.new(target) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-bounds.Position) * pivot)
		model.Parent = folder
		nativeDisplay = model
		if entry.Id == "Vetto" then
			playback = VettoPlayback.Start(model, function(name)
				if motionLabel then motionLabel.Text = name end
			end)
		end
	end
	local dark = Color3.fromRGB(35, 32, 53)
	local glow = Color3.fromRGB(145, 104, 255)
	local entrance = part(lobby, "GalleryEntrance", Vector3.new(5, 5, 5), lobbyCenter + Vector3.new(-26, 2.5, -7), dark, Enum.Material.Slate)
	sign(entrance, "GALERÍA DE PERSONAJES", 5)
	local enter = prompt(entrance, "Entrar", "Galería de personajes")
	enter.Triggered:Connect(function(player)
		move(player, CFrame.lookAt(c + Vector3.new(13, 5, 23), c + Vector3.new(0, 6, -4)))
	end)
	part(folder, "Suelo", Vector3.new(76, 4, 68), c + Vector3.new(0, -2, 0), dark, Enum.Material.Slate)
	part(folder, "Borde", Vector3.new(78, 1, 70), c + Vector3.new(0, -3.6, 0), glow, Enum.Material.Neon)
	for _, x in ipairs({-35, 35}) do
		part(folder, "Linea", Vector3.new(0.35, 0.08, 62), c + Vector3.new(x, 0.04, 0), glow, Enum.Material.Neon)
	end
	local pedestal = part(folder, "Pedestal", Vector3.new(2, 27, 27), c + Vector3.new(0, 1, -5), dark, Enum.Material.Slate)
	pedestal.Shape = Enum.PartType.Cylinder
	pedestal.CFrame = CFrame.new(pedestal.Position) * CFrame.Angles(0, 0, math.pi / 2)
	local ring = part(folder, "BordePedestal", Vector3.new(0.22, 26.5, 26.5), c + Vector3.new(0, 1.95, -5), glow, Enum.Material.Neon)
	ring.Shape = Enum.PartType.Cylinder
	ring.CFrame = CFrame.new(ring.Position) * CFrame.Angles(0, 0, math.pi / 2)
	ring.CanCollide = false
	local inspect = prompt(pedestal, "Inspeccionar", "Personaje")
	inspect.Name = "InspectGallery"
	inspect.MaxActivationDistance = 18
	inspect:SetAttribute("Focus", c + Vector3.new(0, 8.12, -5))
	local labelPart = part(folder, "Cartel", Vector3.new(1, 1, 1), c + Vector3.new(0, 16, -5), dark, Enum.Material.SmoothPlastic)
	labelPart.Transparency = 1
	labelPart.CanCollide = false
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 55)
	gui.MaxDistance = 90
	gui.Parent = labelPart
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 0.58)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(235, 224, 255)
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = gui
	local motion = Instance.new("TextLabel")
	motion.Size = UDim2.fromScale(1, 0.42)
	motion.Position = UDim2.fromScale(0, 0.58)
	motion.BackgroundTransparency = 1
	motion.TextColor3 = glow
	motion.TextStrokeTransparency = 0.3
	motion.Font = Enum.Font.Gotham
	motion.TextScaled = true
	motion.Text = ""
	motion.Parent = gui
	motionLabel = motion
	local function refresh()
		local entry = config.Characters[folder:GetAttribute("Selected") :: number]
		label.Text = entry.Name
		for _, control in motionControls do
			local visible = entry.Id == "Vetto"
			control.Transparency = if visible then 0 else 1
			control.CanCollide = visible
			local q = control:FindFirstChildOfClass("ProximityPrompt")
			if q then q.Enabled = visible end
			local signGui = control:FindFirstChildOfClass("BillboardGui")
			if signGui then signGui.Enabled = visible end
		end
	end
	refresh()
	for _, direction in ipairs({-1, 1}) do
		local control = part(folder, "Control", Vector3.new(4, 3, 4), c + Vector3.new(direction * 17, 1.5, 15), dark, Enum.Material.Metal)
		sign(control, if direction == 1 then "Siguiente" else "Anterior", 3.5)
		local q = prompt(control, if direction == 1 then "Siguiente" else "Anterior", "Personaje")
		q.Triggered:Connect(function()
			local index = folder:GetAttribute("Selected") :: number
			local nextIndex = (index - 1 + direction) % #config.Characters + 1
			showNative(nextIndex)
			folder:SetAttribute("Selected", nextIndex)
			refresh()
		end)
	end
	for _, direction in ipairs({-1, 1}) do
		local control = part(folder, "Movimiento", Vector3.new(3, 2, 3), c + Vector3.new(direction * 8, 1, 9), dark, Enum.Material.Metal)
		table.insert(motionControls, control)
		sign(control, if direction == 1 then "Movimiento +" else "Movimiento -", 3)
		local q = prompt(control, if direction == 1 then "Siguiente" else "Anterior", "Movimiento de Vetto")
		q.Triggered:Connect(function()
			if playback then
				if direction == 1 then playback.Next() else playback.Previous() end
			end
		end)
	end
	local exit = part(folder, "Salida", Vector3.new(4, 4, 4), c + Vector3.new(30, 2, 25), dark, Enum.Material.Slate)
	sign(exit, "Lobby", 4)
	prompt(exit, "Volver", "Lobby").Triggered:Connect(function(player)
		move(player, CFrame.new(lobbyCenter + Vector3.new(0, 5, -15)))
	end)
	showNative(1)
	refresh()
end

return Gallery
