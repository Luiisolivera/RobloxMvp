--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local config = require(ReplicatedStorage.Shared.Configs.GalleryConfig)
local attackProfiles = require(ReplicatedStorage.Shared.Configs.EnemyAttackVFXConfig)
local GalleryMeshes = require(script.Parent.GalleryMeshes)
local R15Builder = require(script.Parent.R15Builder)
local R15Playback = require(script.Parent.R15Playback)
local ObitoBuilder = require(script.Parent.Parent.Parent.Enemies.Obito.ObitoBuilder)
local ZabuzaConfig = require(ReplicatedStorage.Shared.Configs.ZabuzaConfig)
local ZabuzaAttack = require(script.Parent.Parent.Parent.Enemies.Zabuza.ZabuzaAttack)
local KimimaroConfig = require(ReplicatedStorage.Shared.Configs.KimimaroConfig)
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
	local attackPrompt: ProximityPrompt? = nil
	local zabuzaPreviewBusy = false
	local kimimaroPreviewBusy = false
	local function setAttackPreview(id: string?)
		local current = attackPrompt
		if not current then return end
		local profile = if id then attackProfiles[id] else nil
		current.ObjectText = if profile then profile.Name else ""
		current.Enabled = profile ~= nil
	end
	local function resizeDisplay(model: Model, height: number?): number
		local _, size = model:GetBoundingBox()
		if not height or size.Y <= 0 then return 1 end
		local factor = height / size.Y
		model:ScaleTo(model:GetScale() * factor)
		return factor
	end
	local function showNative(index: number, forceNative: boolean?)
		zabuzaPreviewBusy = false
		kimimaroPreviewBusy = false
		setAttackPreview(nil)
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
        if R15Builder.Supports(entry.Id) and not forceNative then
            task.defer(function()
                local model = R15Builder.Create(entry.Id)
                if folder:GetAttribute("Selected") ~= index then
                    if model then model:Destroy() end
                    return
                end
                if not model then
                    warn("[Galería] No se pudo crear R15 de " .. entry.Id)
                    showNative(index, true)
                    return
                end
                resizeDisplay(model, entry.Height)
                local bounds, size = model:GetBoundingBox()
                local target = c + Vector3.new(0, 2.12 + size.Y / 2, -5)
                local center = bounds.Position
                if entry.Id == "Zabuza" then
                    -- La espada sobresale hacia delante. Centrar la figura sobre el pedestal.
                    local torso = model:FindFirstChild("LowerTorso")
                    if torso and torso:IsA("BasePart") then
                        center = Vector3.new(torso.Position.X, center.Y, torso.Position.Z)
                    end
                end
                model:PivotTo(model:GetPivot() + (target - center))
                model.Parent = folder
                nativeDisplay = model
                setAttackPreview(entry.Id)
                playback = R15Playback.Start(model, function(name)
                    if motionLabel then motionLabel.Text = name end
                end)
            end)
            return
        end
		local asset = if entry.Native then ServerStorage:FindFirstChild(entry.Native) else nil
		if not asset or not asset:IsA("Model") or (entry.PreferMesh and not forceNative) then
			-- Las mallas comprimidas pueden ser la variante preferida o el respaldo.
			task.defer(function()
				local model = if entry.Id == "Obito" then ObitoBuilder.Display() else GalleryMeshes.Get(entry.Id)
				if folder:GetAttribute("Selected") ~= index then
					if model and entry.Id == "Obito" then model:Destroy() end
					return
				end
				if model then
					-- La malla reconstruida conserva su escala al volver a seleccionarla.
					if not model:GetAttribute("GallerySized") then
						local originalBounds = model:GetBoundingBox()
						local factor = resizeDisplay(model, entry.Height)
						model:SetAttribute("GalleryVisualScale", factor)
						model:SetAttribute("GallerySourceCenter", originalBounds.Position)
						if entry.Height then
							local bounds = model:GetBoundingBox()
							local target = c + Vector3.new(0, 2.12 + entry.Height / 2, -5)
							model:PivotTo(model:GetPivot() + (target - bounds.Position))
							model:SetAttribute("GalleryTargetCenter", target)
						end
						model:SetAttribute("GallerySized", true)
					end
					model.Parent = folder
					nativeDisplay = model
					setAttackPreview(entry.Id)
					if motionLabel then
						motionLabel.Text = ""
					end
				elseif entry.PreferMesh and asset and asset:IsA("Model") then
					showNative(index, true)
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
		resizeDisplay(model, entry.Height or 12)
		local bounds, scaled = model:GetBoundingBox()
		local target = c + Vector3.new(0, 2.12 + scaled.Y / 2, -5)
		local pivot = model:GetPivot()
		model:PivotTo(CFrame.new(target) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-bounds.Position) * pivot)
		model.Parent = folder
		nativeDisplay = model
		setAttackPreview(entry.Id)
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
	-- El aro decorativo cubre el centro del pedestal.
	inspect.RequiresLineOfSight = false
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
	local demoControl = part(folder, "AttackPreview", Vector3.new(1, 1, 1), c + Vector3.new(0, 1.5, 8), dark, Enum.Material.Metal)
	demoControl.Transparency = 1
	demoControl.CanCollide = false
	demoControl.CanQuery = false
	demoControl.CanTouch = false
	local preview = prompt(demoControl, "Probar ataque", "")
	preview.KeyboardKeyCode = Enum.KeyCode.F
	preview.GamepadKeyCode = Enum.KeyCode.ButtonY
	preview.RequiresLineOfSight = false
	preview.Enabled = false
	attackPrompt = preview
	local lastPreview = setmetatable({} :: { [Player]: number }, { __mode = "k" })
	local nextFire = setmetatable({} :: { [Player]: boolean }, { __mode = "k" })
	local zabuzaPreviewStep = setmetatable({} :: { [Player]: number }, { __mode = "k" })
	local kimimaroPreviewStep = setmetatable({} :: { [Player]: number }, { __mode = "k" })
	preview.Triggered:Connect(function(player)
		local display = nativeDisplay
		local entry = config.Characters[folder:GetAttribute("Selected") :: number]
		if not preview.Enabled or not display or display.Parent ~= folder or not attackProfiles[entry.Id] then return end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then return end
		if (root.Position - demoControl.Position).Magnitude > preview.MaxActivationDistance + 1 then return end
		local now = os.clock()
		if now - (lastPreview[player] or -math.huge) < 2 then return end
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local remote = remotes and remotes:FindFirstChild("EnemyAttackVFX")
		if remote and remote:IsA("UnreliableRemoteEvent") then
			lastPreview[player] = now
			local origin = c + Vector3.new(0, 2.12 + (entry.Height or 12) * 0.54, -5)
			local target = origin + Vector3.new(0, -0.7, 6.3)
			if entry.Id == "Eso" then
				remote:FireClient(player, entry.Id, display:GetPivot(), target, true, true, false, display)
				return
			end
			if entry.Id == "Kimimaro" then
				if kimimaroPreviewBusy then
					return
				end
				kimimaroPreviewBusy = true
				local step = (kimimaroPreviewStep[player] or 0) % 4 + 1
				kimimaroPreviewStep[player] = step
				local originalPivot = display:GetPivot()
				local variant = if step == 4
					then "BrackenDance"
					elseif step == 3
					then "TenFingerBullets"
					elseif step == 2
					then "CamelliaDance"
					else "WillowDance"
				local speed = if step == 4
					then KimimaroConfig.BrackenDanceSpeed
					elseif step == 3
					then KimimaroConfig.TenFingerSpeed
					elseif step == 2
					then KimimaroConfig.CamelliaDanceSpeed
					else KimimaroConfig.WillowDanceSpeed
				local duration = if step == 4
					then KimimaroConfig.BrackenDanceDuration
					elseif step == 3
					then KimimaroConfig.TenFingerDuration
					elseif step == 2
					then KimimaroConfig.CamelliaDuration
					else KimimaroConfig.AnimationDuration
				remote:FireClient(player, entry.Id, originalPivot, target, false, true, variant, display)
				task.spawn(function()
					task.wait(duration / speed + 0.35)
					if display == nativeDisplay and display.Parent == folder then
						display:PivotTo(originalPivot)
					end
					kimimaroPreviewBusy = false
				end)
				return
			end
			if entry.Id == "Zabuza" then
				local step = (zabuzaPreviewStep[player] or 0) % 4 + 1
				zabuzaPreviewStep[player] = step
				if step == 1 then
					remote:FireClient(player, entry.Id, display:GetPivot(), target, false, true, "HeavySpinSlash", display)
					return
				end
				if zabuzaPreviewBusy then
					return
				end
				zabuzaPreviewBusy = true
				local originalPivot = display:GetPivot()
				local bounds, size = display:GetBoundingBox()
				local pivotAboveFeet = originalPivot.Position.Y - (bounds.Position.Y - size.Y * 0.5)
				if step == 4 then
					-- Preview de Dragón de Agua (sellos -> vórtice -> lanzamiento de largo recorrido -> ola final).
					local toPlayer = Vector3.new(root.Position.X - originalPivot.Position.X, 0, root.Position.Z - originalPivot.Position.Z)
					local facing = if toPlayer.Magnitude > 0.5 then toPlayer.Unit else Vector3.new(0, 0, 1)
					local dragonPivot = CFrame.lookAt(
						originalPivot.Position,
						originalPivot.Position + facing * 12.0
					)
					display:PivotTo(dragonPivot)
					local dragonTarget = dragonPivot.Position + facing * ZabuzaConfig.WaterDragonRange
					remote:FireClient(player, entry.Id, dragonPivot, dragonTarget, false, true, "WaterDragon", display)
					task.spawn(function()
						task.wait(ZabuzaConfig.WaterDragonDuration + 1.1)
						if display == nativeDisplay and display.Parent == folder then
							display:PivotTo(originalPivot)
						end
						zabuzaPreviewBusy = false
					end)
					return
				end
				if step == 3 then
					-- Preview de Prisión de Agua (aproximación -> agarre -> esfera de agua 2.2 s -> liberación).
					local toPlayer = Vector3.new(root.Position.X - originalPivot.Position.X, 0, root.Position.Z - originalPivot.Position.Z)
					local facing = if toPlayer.Magnitude > 0.5 then toPlayer.Unit else Vector3.new(0, 0, 1)
					local stepPivot = CFrame.lookAt(
						originalPivot.Position + facing * 1.4,
						originalPivot.Position + facing * 6.0
					)
					display:PivotTo(stepPivot)
					local spherePos = Vector3.new(
						stepPivot.Position.X + facing.X * ZabuzaConfig.WaterPrisonSphereOffset,
						stepPivot.Position.Y + 0.8,
						stepPivot.Position.Z + facing.Z * ZabuzaConfig.WaterPrisonSphereOffset
					)
					remote:FireClient(player, entry.Id, stepPivot, spherePos, false, true, "WaterPrison", display)
					task.spawn(function()
						task.wait(ZabuzaConfig.WaterPrisonGrabTime)
						if display ~= nativeDisplay or display.Parent ~= folder then
							zabuzaPreviewBusy = false
							return
						end
						local holdDuration = 2.2
						display:SetAttribute("ZabuzaPrisonUntil", workspace:GetServerTimeNow() + holdDuration)
						remote:FireClient(player, entry.Id, display:GetPivot(), spherePos, true, true, "WaterPrison", display)
						task.wait(holdDuration)
						if display.Parent then
							display:SetAttribute("ZabuzaPrisonUntil", 0)
						end
						if display == nativeDisplay and display.Parent == folder then
							remote:FireClient(player, entry.Id, display:GetPivot(), spherePos, true, true, "WaterPrisonRelease", display)
						end
						task.wait(ZabuzaConfig.WaterPrisonReleaseTime + 0.15)
						if display == nativeDisplay and display.Parent == folder then
							display:PivotTo(originalPivot)
						end
						zabuzaPreviewBusy = false
					end)
					return
				end
				-- step == 2: SilentKill (Acecho -> desaparición -> teletransporte detrás -> corte diagonal).
				remote:FireClient(player, entry.Id, originalPivot, root.Position, false, true, "SilentKill", display)
				task.spawn(function()
					task.wait(ZabuzaConfig.SilentStalkTime)
					if display ~= nativeDisplay or not display.Parent then
						zabuzaPreviewBusy = false
						return
					end
					-- Fase 2 (Desaparición en niebla)
					local saved = ZabuzaAttack.SetInvisible(display, {})
					task.wait(math.max(0, ZabuzaConfig.SilentReappearTime - ZabuzaConfig.SilentStalkTime))
					if display ~= nativeDisplay or display.Parent ~= folder or not root:IsDescendantOf(workspace) then
						ZabuzaAttack.RestoreVisibility(saved)
						zabuzaPreviewBusy = false
						return
					end
					-- Fase 3 (Teletransporte seguro detrás del jugador dentro del suelo de la Galería)
					local look = root.CFrame.LookVector
					local flatLook = Vector3.new(look.X, 0, look.Z)
					local facing = if flatLook.Magnitude > 1e-4 then flatLook.Unit else Vector3.new(0, 0, -1)
					local rawPos = root.Position - facing * ZabuzaConfig.SilentTeleportDistance
					local clampedX = math.clamp(rawPos.X, c.X - 33, c.X + 33)
					local clampedZ = math.clamp(rawPos.Z, c.Z - 29, c.Z + 29)
					local ambushPos = Vector3.new(clampedX, c.Y + pivotAboveFeet, clampedZ)
					local lookTarget = Vector3.new(root.Position.X, ambushPos.Y, root.Position.Z)
					local ambushCF = if (lookTarget - ambushPos).Magnitude > 0.1
						then CFrame.lookAt(ambushPos, lookTarget)
						else CFrame.new(ambushPos)
					display:PivotTo(ambushCF)
					ZabuzaAttack.RestoreVisibility(saved)
					-- Fase 4 (Reaparición + VFX de corte diagonal detrás del jugador, sin daño)
					remote:FireClient(player, entry.Id, display:GetPivot(), root.Position, true, true, "SilentKill", display)
					task.wait(math.max(0.2, ZabuzaConfig.SilentDuration - ZabuzaConfig.SilentReappearTime + 0.35))
					if display == nativeDisplay and display.Parent == folder then
						display:PivotTo(originalPivot)
					end
					zabuzaPreviewBusy = false
				end)
				return
			end
			if entry.Id == "Obito" or entry.Id == "Kechizu" or entry.Id == "HornedFighter" or entry.Id == "Choso" then
				local fire = nextFire[player] == true
				nextFire[player] = not fire
				remote:FireClient(player, entry.Id, display:GetPivot(), target, true, true, fire, display)
				return
			end
			remote:FireClient(player, entry.Id, CFrame.lookAlong(origin, Vector3.zAxis), target, true, true)
		end
	end)
	local function refresh()
		local entry = config.Characters[folder:GetAttribute("Selected") :: number]
		inspect:SetAttribute("Focus", c + Vector3.new(0, 2.12 + (entry.Height or 12) / 2, -5))
		label.Text = entry.Name
		for _, control in motionControls do
			local visible = entry.Id == "Vetto" or R15Builder.Supports(entry.Id)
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
		local q = prompt(control, if direction == 1 then "Siguiente" else "Anterior", "Movimiento del personaje")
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
