--!strict
-- Cliente: Cámara en 3ra persona, control de la habilidad única, VFX y HUD

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local castAbilityRemote = remotes:WaitForChild("CastAbility") :: RemoteEvent
local abilityEffectRemote = remotes:WaitForChild("AbilityEffect") :: RemoteEvent
local buyShopItemRemote = remotes:WaitForChild("BuyShopItem") :: RemoteEvent
local nextRoundRemote = remotes:WaitForChild("NextRound") :: RemoteEvent
local stateUpdateRemote = remotes:WaitForChild("GameStateUpdate") :: RemoteEvent

--------------------------------------------------------------------
-- 1. CÁMARA CENITAL ISOMÉTRICA (2.5D ESTILO HADES / DOTA 2)
--------------------------------------------------------------------
local ISO_OFFSET = Vector3.new(42, 58, 42)
local ISO_FOV = 32
local CAM_SMOOTHNESS = 10
local currentCamFocus: Vector3? = nil

-- Indicador visual en el suelo de hacia dónde apunta el mouse
local aimMarker = Instance.new("Part")
aimMarker.Name = "IsometricAimMarker"
aimMarker.Shape = Enum.PartType.Cylinder
aimMarker.Anchored = true
aimMarker.CanCollide = false
aimMarker.Material = Enum.Material.Neon
aimMarker.Color = Color3.fromRGB(90, 220, 255)
aimMarker.Transparency = 0.35
aimMarker.Size = Vector3.new(0.2, 3.6, 3.6)
aimMarker.Parent = workspace

local function configureIsometricCamera(char: Model)
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = ISO_FOV
	end
	local root = char:WaitForChild("HumanoidRootPart") :: BasePart
	currentCamFocus = root.Position
end

if player.Character then
	configureIsometricCamera(player.Character)
end
player.CharacterAdded:Connect(configureIsometricCamera)

--------------------------------------------------------------------
-- 2. INTERFAZ (HUD + TIENDA ENTRE SALAS + DERROTA)
--------------------------------------------------------------------
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RiftDemoHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.Parent = playerGui

local function addCorner(inst: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

-- Barra superior (Ronda y progreso / Jefe)
local topFrame = Instance.new("Frame")
topFrame.Name = "TopBar"
topFrame.Size = UDim2.new(0, 420, 0, 68)
topFrame.Position = UDim2.new(0.5, -210, 0, 12)
topFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 30)
topFrame.BackgroundTransparency = 0.2
topFrame.BorderSizePixel = 0
topFrame.Parent = screenGui
addCorner(topFrame, 10)

local phaseLabel = Instance.new("TextLabel")
phaseLabel.Size = UDim2.new(1, -16, 0, 28)
phaseLabel.Position = UDim2.new(0, 8, 0, 6)
phaseLabel.BackgroundTransparency = 1
phaseLabel.Text = "LOBBY — Acércate a la Grieta para comenzar"
phaseLabel.TextColor3 = Color3.fromRGB(240, 235, 255)
phaseLabel.Font = Enum.Font.GothamBold
phaseLabel.TextSize = 16
phaseLabel.Parent = topFrame

local progressBg = Instance.new("Frame")
progressBg.Size = UDim2.new(1, -24, 0, 18)
progressBg.Position = UDim2.new(0, 12, 0, 40)
progressBg.BackgroundColor3 = Color3.fromRGB(35, 35, 52)
progressBg.BorderSizePixel = 0
progressBg.Parent = topFrame
addCorner(progressBg, 6)

local progressFill = Instance.new("Frame")
progressFill.Size = UDim2.fromScale(0, 1)
progressFill.BackgroundColor3 = Color3.fromRGB(140, 80, 255)
progressFill.BorderSizePixel = 0
progressFill.Parent = progressBg
addCorner(progressFill, 6)

local progressText = Instance.new("TextLabel")
progressText.Size = UDim2.fromScale(1, 1)
progressText.BackgroundTransparency = 1
progressText.Text = ""
progressText.TextColor3 = Color3.fromRGB(255, 255, 255)
progressText.Font = Enum.Font.GothamBold
progressText.TextSize = 12
progressText.Parent = progressBg

-- Monedas (Esquina superior derecha)
local currencyFrame = Instance.new("Frame")
currencyFrame.Size = UDim2.new(0, 210, 0, 68)
currencyFrame.Position = UDim2.new(1, -224, 0, 12)
currencyFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 30)
currencyFrame.BackgroundTransparency = 0.2
currencyFrame.BorderSizePixel = 0
currencyFrame.Parent = screenGui
addCorner(currencyFrame, 10)

local goldLabel = Instance.new("TextLabel")
goldLabel.Size = UDim2.new(1, -16, 0, 28)
goldLabel.Position = UDim2.new(0, 10, 0, 6)
goldLabel.BackgroundTransparency = 1
goldLabel.TextXAlignment = Enum.TextXAlignment.Left
goldLabel.Text = "Oro (Run): 0"
goldLabel.TextColor3 = Color3.fromRGB(255, 215, 75)
goldLabel.Font = Enum.Font.GothamBold
goldLabel.TextSize = 15
goldLabel.Parent = currencyFrame

local fragLabel = Instance.new("TextLabel")
fragLabel.Size = UDim2.new(1, -16, 0, 28)
fragLabel.Position = UDim2.new(0, 10, 0, 34)
fragLabel.BackgroundTransparency = 1
fragLabel.TextXAlignment = Enum.TextXAlignment.Left
fragLabel.Text = "Fragmentos (Perm): 0"
fragLabel.TextColor3 = Color3.fromRGB(115, 225, 255)
fragLabel.Font = Enum.Font.GothamBold
fragLabel.TextSize = 15
fragLabel.Parent = currencyFrame

-- Banner temporal de anuncios
local bannerLabel = Instance.new("TextLabel")
bannerLabel.Size = UDim2.new(0, 560, 0, 38)
bannerLabel.Position = UDim2.new(0.5, -280, 0, 88)
bannerLabel.BackgroundColor3 = Color3.fromRGB(25, 18, 45)
bannerLabel.BackgroundTransparency = 1
bannerLabel.TextTransparency = 1
bannerLabel.Text = ""
bannerLabel.TextColor3 = Color3.fromRGB(255, 235, 130)
bannerLabel.TextStrokeTransparency = 0.3
bannerLabel.Font = Enum.Font.GothamBold
bannerLabel.TextSize = 18
bannerLabel.Parent = screenGui
addCorner(bannerLabel, 8)

-- Panel inferior (Vida del jugador + Única Habilidad)
local bottomFrame = Instance.new("Frame")
bottomFrame.Size = UDim2.new(0, 340, 0, 92)
bottomFrame.Position = UDim2.new(0.5, -170, 1, -108)
bottomFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 30)
bottomFrame.BackgroundTransparency = 0.2
bottomFrame.BorderSizePixel = 0
bottomFrame.Parent = screenGui
addCorner(bottomFrame, 12)

local hpBarBg = Instance.new("Frame")
hpBarBg.Size = UDim2.new(1, -24, 0, 20)
hpBarBg.Position = UDim2.new(0, 12, 0, 10)
hpBarBg.BackgroundColor3 = Color3.fromRGB(45, 25, 30)
hpBarBg.BorderSizePixel = 0
hpBarBg.Parent = bottomFrame
addCorner(hpBarBg, 6)

local hpBarFill = Instance.new("Frame")
hpBarFill.Size = UDim2.fromScale(1, 1)
hpBarFill.BackgroundColor3 = Color3.fromRGB(70, 220, 120)
hpBarFill.BorderSizePixel = 0
hpBarFill.Parent = hpBarBg
addCorner(hpBarFill, 6)

local hpText = Instance.new("TextLabel")
hpText.Size = UDim2.fromScale(1, 1)
hpText.BackgroundTransparency = 1
hpText.Text = "HP: 120 / 120"
hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
hpText.Font = Enum.Font.GothamBold
hpText.TextSize = 13
hpText.Parent = hpBarBg

local abilityBtn = Instance.new("TextButton")
abilityBtn.Size = UDim2.new(1, -24, 0, 46)
abilityBtn.Position = UDim2.new(0, 12, 0, 38)
abilityBtn.BackgroundColor3 = Color3.fromRGB(95, 55, 220)
abilityBtn.BorderSizePixel = 0
abilityBtn.AutoButtonColor = true
abilityBtn.Text = "[" .. Config.Ability.KeyHint .. "]  " .. Config.Ability.Name
abilityBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
abilityBtn.Font = Enum.Font.GothamBold
abilityBtn.TextSize = 16
abilityBtn.Parent = bottomFrame
addCorner(abilityBtn, 8)

local cdOverlay = Instance.new("Frame")
cdOverlay.Size = UDim2.fromScale(0, 1)
cdOverlay.BackgroundColor3 = Color3.fromRGB(12, 12, 20)
cdOverlay.BackgroundTransparency = 0.35
cdOverlay.BorderSizePixel = 0
cdOverlay.ZIndex = 2
cdOverlay.Parent = abilityBtn
addCorner(cdOverlay, 8)

-- Panel de Tienda Entre Salas (aparece al derrotar al jefe)
local shopFrame = Instance.new("Frame")
shopFrame.Name = "ShopPanel"
shopFrame.Size = UDim2.new(0, 520, 0, 270)
shopFrame.Position = UDim2.new(0.5, -260, 0.5, -135)
shopFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 34)
shopFrame.BackgroundTransparency = 0.08
shopFrame.BorderSizePixel = 0
shopFrame.Visible = false
shopFrame.Parent = screenGui
addCorner(shopFrame, 14)

local shopTitle = Instance.new("TextLabel")
shopTitle.Size = UDim2.new(1, -24, 0, 38)
shopTitle.Position = UDim2.new(0, 12, 0, 10)
shopTitle.BackgroundTransparency = 1
shopTitle.Text = "TIENDA ENTRE SALAS (Mejoras temporales de esta run)"
shopTitle.TextColor3 = Color3.fromRGB(255, 220, 100)
shopTitle.Font = Enum.Font.GothamBold
shopTitle.TextSize = 17
shopTitle.Parent = shopFrame

for idx, item in ipairs(Config.ShopItems) do
	local card = Instance.new("TextButton")
	card.Size = UDim2.new(0, 152, 0, 140)
	card.Position = UDim2.new(0, 18 + (idx - 1) * 166, 0, 58)
	card.BackgroundColor3 = Color3.fromRGB(36, 36, 58)
	card.BorderSizePixel = 0
	card.Text = ""
	card.Parent = shopFrame
	addCorner(card, 10)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -12, 0, 30)
	title.Position = UDim2.new(0, 6, 0, 8)
	title.BackgroundTransparency = 1
	title.Text = item.Name
	title.TextColor3 = Color3.fromRGB(240, 240, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 15
	title.Parent = card

	local desc = Instance.new("TextLabel")
	desc.Size = UDim2.new(1, -14, 0, 60)
	desc.Position = UDim2.new(0, 7, 0, 40)
	desc.BackgroundTransparency = 1
	desc.Text = item.Description
	desc.TextColor3 = Color3.fromRGB(190, 195, 220)
	desc.Font = Enum.Font.Gotham
	desc.TextSize = 13
	desc.TextWrapped = true
	desc.Parent = card

	local price = Instance.new("TextLabel")
	price.Size = UDim2.new(1, -12, 0, 26)
	price.Position = UDim2.new(0, 6, 1, -32)
	price.BackgroundTransparency = 1
	price.Text = item.Cost .. " Oro"
	price.TextColor3 = Color3.fromRGB(255, 215, 75)
	price.Font = Enum.Font.GothamBold
	price.TextSize = 15
	price.Parent = card

	card.MouseButton1Click:Connect(function()
		buyShopItemRemote:FireServer(item.Id)
	end)
end

local nextRoundBtn = Instance.new("TextButton")
nextRoundBtn.Size = UDim2.new(0, 240, 0, 42)
nextRoundBtn.Position = UDim2.new(0.5, -120, 1, -54)
nextRoundBtn.BackgroundColor3 = Color3.fromRGB(55, 200, 130)
nextRoundBtn.BorderSizePixel = 0
nextRoundBtn.Text = "Siguiente Ronda  →"
nextRoundBtn.TextColor3 = Color3.fromRGB(15, 25, 20)
nextRoundBtn.Font = Enum.Font.GothamBold
nextRoundBtn.TextSize = 16
nextRoundBtn.Parent = shopFrame
addCorner(nextRoundBtn, 8)

nextRoundBtn.MouseButton1Click:Connect(function()
	nextRoundRemote:FireServer()
end)

-- Panel de Derrota
local defeatFrame = Instance.new("Frame")
defeatFrame.Size = UDim2.new(0, 400, 0, 190)
defeatFrame.Position = UDim2.new(0.5, -200, 0.5, -95)
defeatFrame.BackgroundColor3 = Color3.fromRGB(30, 16, 24)
defeatFrame.BorderSizePixel = 0
defeatFrame.Visible = false
defeatFrame.Parent = screenGui
addCorner(defeatFrame, 14)

local defeatText = Instance.new("TextLabel")
defeatText.Size = UDim2.new(1, -24, 0, 118)
defeatText.Position = UDim2.new(0, 12, 0, 12)
defeatText.BackgroundTransparency = 1
defeatText.TextColor3 = Color3.fromRGB(255, 225, 225)
defeatText.Font = Enum.Font.GothamBold
defeatText.TextSize = 15
defeatText.TextWrapped = true
defeatText.Parent = defeatFrame

local closeDefeatBtn = Instance.new("TextButton")
closeDefeatBtn.Size = UDim2.new(0, 160, 0, 38)
closeDefeatBtn.Position = UDim2.new(0.5, -80, 1, -50)
closeDefeatBtn.BackgroundColor3 = Color3.fromRGB(130, 75, 255)
closeDefeatBtn.BorderSizePixel = 0
closeDefeatBtn.Text = "Volver al Lobby"
closeDefeatBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeDefeatBtn.Font = Enum.Font.GothamBold
closeDefeatBtn.TextSize = 15
closeDefeatBtn.Parent = defeatFrame
addCorner(closeDefeatBtn, 8)

closeDefeatBtn.MouseButton1Click:Connect(function()
	defeatFrame.Visible = false
end)

--------------------------------------------------------------------
-- 3. INPUT DE LA HABILIDAD ÚNICA (APUNTADO EN 3RA PERSONA)
--------------------------------------------------------------------
local cooldownEndsAt = 0
local currentCooldownDuration = Config.Ability.BaseCooldown

local function getAimDirection(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = workspace.CurrentCamera
	if not root or not cam then
		return nil
	end

	-- Proyectar el rayo del mouse sobre el plano horizontal del jugador
	local mousePos = UserInputService:GetMouseLocation()
	local unitRay = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
	if math.abs(unitRay.Direction.Y) > 0.001 then
		local t = (root.Position.Y - unitRay.Origin.Y) / unitRay.Direction.Y
		if t > 0 and t < 500 then
			local hitPoint = unitRay.Origin + unitRay.Direction * t
			local diff = Vector3.new(hitPoint.X - root.Position.X, 0, hitPoint.Z - root.Position.Z)
			if diff.Magnitude > 0.5 then
				return diff.Unit
			end
		end
	end

	-- Respaldo: dirección hacia donde mira la cámara
	local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	return look.Magnitude > 0.01 and look.Unit or root.CFrame.LookVector
end

local function tryCastAbility()
	if shopFrame.Visible or defeatFrame.Visible then
		return
	end
	if os.clock() < cooldownEndsAt then
		return
	end

	local dir = getAimDirection()
	if not dir then
		return
	end

	-- Girar brevemente al personaje hacia donde lanza la habilidad
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
	end

	castAbilityRemote:FireServer(dir)
end

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1 then
		tryCastAbility()
	end
end)

abilityBtn.MouseButton1Click:Connect(tryCastAbility)

--------------------------------------------------------------------
-- 4. EFECTOS VISUALES (ONDA DE ENERGÍA Y NÚMEROS DE DAÑO)
--------------------------------------------------------------------
local function spawnSlashVfx(origin: Vector3, dir: Vector3, range: number, speed: number)
	local slash = Instance.new("Part")
	slash.Name = "RiftSlashVFX"
	slash.Anchored = true
	slash.CanCollide = false
	slash.Material = Enum.Material.Neon
	slash.Color = Color3.fromRGB(90, 210, 255)
	slash.Size = Vector3.new(7.5, 1.2, 2.2)
	slash.CFrame = CFrame.lookAt(origin, origin + dir)
	slash.Parent = workspace

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(90, 210, 255)
	light.Brightness = 3
	light.Range = 14
	light.Parent = slash

	local duration = range / math.max(1, speed)
	local targetCF = CFrame.lookAt(origin + dir * range, origin + dir * (range + 5))

	local tween = TweenService:Create(
		slash,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ CFrame = targetCF, Transparency = 0.85, Size = Vector3.new(9.5, 0.5, 1.4) }
	)
	tween:Play()
	tween.Completed:Connect(function()
		slash:Destroy()
	end)
end

local function spawnDamageNumber(worldPos: Vector3, amount: number)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = worldPos + Vector3.new(math.random(-15, 15) / 10, 0, math.random(-15, 15) / 10)
	anchor.Parent = workspace

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 90, 0, 36)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "-" .. tostring(amount)
	lbl.TextColor3 = Color3.fromRGB(255, 235, 95)
	lbl.TextStrokeTransparency = 0.15
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Parent = gui

	local rise = TweenService:Create(
		anchor,
		TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = anchor.Position + Vector3.new(0, 3.5, 0) }
	)
	local fade = TweenService:Create(
		lbl,
		TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	rise:Play()
	fade:Play()
	rise.Completed:Connect(function()
		anchor:Destroy()
	end)
end

abilityEffectRemote.OnClientEvent:Connect(function(kind: string, data: { [string]: any })
	if kind == "Cast" then
		spawnSlashVfx(data.Origin, data.Direction, data.Range, data.Speed)
		if data.CasterUserId == player.UserId then
			currentCooldownDuration = data.Cooldown or Config.Ability.BaseCooldown
			cooldownEndsAt = os.clock() + currentCooldownDuration
		end
	elseif kind == "Hit" then
		spawnDamageNumber(data.Position, data.Damage)
	end
end)

--------------------------------------------------------------------
-- 5. ACTUALIZACIÓN DE ESTADO Y LOOP DEL HUD
--------------------------------------------------------------------
local bannerToken = 0
local function showBanner(msg: string)
	bannerToken += 1
	local myToken = bannerToken
	bannerLabel.Text = msg
	bannerLabel.TextTransparency = 0
	bannerLabel.BackgroundTransparency = 0.25

	task.delay(3.0, function()
		if bannerToken ~= myToken then
			return
		end
		TweenService:Create(
			bannerLabel,
			TweenInfo.new(0.5),
			{ TextTransparency = 1, BackgroundTransparency = 1 }
		):Play()
	end)
end

stateUpdateRemote.OnClientEvent:Connect(function(state: { [string]: any })
	goldLabel.Text = "Oro (Run): " .. tostring(state.RunGold or 0)
	fragLabel.Text = "Fragmentos (Perm): " .. tostring(state.Fragments or 0)

	if state.BannerMessage then
		showBanner(state.BannerMessage)
	end

	if state.DefeatNotice then
		local d = state.DefeatNotice
		defeatText.Text = string.format(
			"¡HAS CAÍDO EN LA RONDA %d!\n\nPerdiste %d de Oro y tus mejoras de esta run.\nConservas %d Fragmentos Permanentes.",
			d.ReachedRound or 1,
			d.LostGold or 0,
			d.FragmentsKept or 0
		)
		defeatFrame.Visible = true
	end

	local phase = state.Phase or "Lobby"
	shopFrame.Visible = (state.InRun == true and phase == "Shop")

	if not state.InRun or phase == "Lobby" then
		phaseLabel.Text = "LOBBY — Acércate a la Grieta para comenzar"
		progressFill.Size = UDim2.fromScale(0, 1)
		progressText.Text = ""
	elseif phase == "Combat" then
		phaseLabel.Text = "RONDA " .. tostring(state.Round) .. " — Arena Dimensional"
		local total = math.max(1, state.EnemiesToKill or 1)
		local killed = state.EnemiesKilled or 0
		progressFill.BackgroundColor3 = Color3.fromRGB(140, 80, 255)
		progressFill.Size = UDim2.fromScale(math.clamp(killed / total, 0, 1), 1)
		progressText.Text = string.format("Enemigos: %d / %d", killed, total)
	elseif phase == "Boss" then
		phaseLabel.Text = "JEFE — " .. tostring(state.BossName or "Jefe")
		local maxHp = math.max(1, state.BossMaxHealth or 1)
		local hp = state.BossHealth or 0
		progressFill.BackgroundColor3 = Color3.fromRGB(235, 55, 75)
		progressFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
		progressText.Text = string.format("HP Jefe: %d / %d", hp, maxHp)
	elseif phase == "Shop" then
		phaseLabel.Text = "SALA SEGURA — Compra mejoras para la Ronda " .. tostring((state.Round or 1) + 1)
		progressFill.BackgroundColor3 = Color3.fromRGB(70, 225, 155)
		progressFill.Size = UDim2.fromScale(1, 1)
		progressText.Text = "Jefe derrotado"
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera

	-- Actualizar cámara cenital isométrica fija
	if root and cam then
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		cam.FieldOfView = ISO_FOV

		local targetFocus = root.Position
		if not currentCamFocus then
			currentCamFocus = targetFocus
		else
			local alpha = math.clamp(dt * CAM_SMOOTHNESS, 0, 1)
			currentCamFocus = currentCamFocus:Lerp(targetFocus, alpha)
		end

		local focus = currentCamFocus :: Vector3
		cam.CFrame = CFrame.lookAt(focus + ISO_OFFSET, focus)

		-- Actualizar indicador de apuntado en el suelo
		local aimDir = getAimDirection()
		if aimDir then
			local mousePos = UserInputService:GetMouseLocation()
			local unitRay = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
			if math.abs(unitRay.Direction.Y) > 0.001 then
				local t = ((root.Position.Y - 2.8) - unitRay.Origin.Y) / unitRay.Direction.Y
				if t > 0 and t < 500 then
					local groundPoint = unitRay.Origin + unitRay.Direction * t
					aimMarker.CFrame = CFrame.new(groundPoint + Vector3.new(0, 0.15, 0))
						* CFrame.Angles(0, 0, math.rad(90))
				end
			end
		end
	end

	-- Actualizar barra de vida del jugador
	if hum and hum.MaxHealth > 0 then
		local ratio = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
		hpBarFill.Size = UDim2.fromScale(ratio, 1)
		hpText.Text = string.format("HP: %d / %d", math.ceil(hum.Health), math.ceil(hum.MaxHealth))
	end

	-- Actualizar overlay de cooldown de la habilidad
	local remaining = cooldownEndsAt - os.clock()
	if remaining > 0 and currentCooldownDuration > 0 then
		local ratio = math.clamp(remaining / currentCooldownDuration, 0, 1)
		cdOverlay.Size = UDim2.fromScale(ratio, 1)
		abilityBtn.Text = string.format("%s (%.1fs)", Config.Ability.Name, remaining)
	else
		cdOverlay.Size = UDim2.fromScale(0, 1)
		abilityBtn.Text = "[" .. Config.Ability.KeyHint .. "]  " .. Config.Ability.Name
	end
end)
