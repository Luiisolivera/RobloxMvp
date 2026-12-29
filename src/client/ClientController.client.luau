--!strict
-- Punto de entrada del cliente: orquesta Cámara Isométrica 2.5D adaptativa (PC + Celular),
-- Input desacoplado con auto-apuntado táctil estilo Soul Knight en móvil,
-- HUD responsivo + Minimapa 2.5D (UIController) y efectos visuales en cliente (VFXController).
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio) en coordinación con Rol 2 (Input).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))

local Controllers = script.Parent:WaitForChild("Controllers")
local CameraController = require(Controllers:WaitForChild("CameraController"))
local InputController = require(Controllers:WaitForChild("InputController"))
local UIController = require(Controllers:WaitForChild("UIController"))
local VFXController = require(Controllers:WaitForChild("VFXController"))
local PlayerMovement = require(Controllers:WaitForChild("PlayerMovement"))
local MapAmbientController = require(Controllers:WaitForChild("MapAmbientController"))
local ZabuzaAtmosphereController = require(Controllers:WaitForChild("ZabuzaAtmosphereController"))
PlayerMovement.Start(player)
MapAmbientController.Start()
ZabuzaAtmosphereController.Start()

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local castAbilityRemote = remotes:WaitForChild("CastAbility") :: RemoteEvent
local levelUpAbilityRemote = remotes:WaitForChild("LevelUpAbility") :: RemoteEvent
local abilityEffectRemote = remotes:WaitForChild("AbilityEffect") :: RemoteEvent
local buyShopItemRemote = remotes:WaitForChild("BuyShopItem") :: RemoteEvent
local nextRoundRemote = remotes:WaitForChild("NextRound") :: RemoteEvent
local leavePreviewRemote = remotes:WaitForChild("LeaveDungeonPreview") :: RemoteEvent
local selectCharacterRemote = remotes:WaitForChild("SelectCharacter") :: RemoteEvent
local selectSkinRemote = remotes:WaitForChild("SelectSkin") :: RemoteEvent
local selectUniverseRemote = remotes:WaitForChild("SelectUniverse") :: RemoteEvent
local debugSwitchArcStageRemote = remotes:WaitForChild("DebugSwitchArcStage") :: RemoteEvent
local stateUpdateRemote = remotes:WaitForChild("GameStateUpdate") :: RemoteEvent

--------------------------------------------------------------------
-- 1. CÁMARA CENITAL ISOMÉTRICA Y MARCADOR DE APUNTADO / OBJETIVO
--------------------------------------------------------------------
local MOBILE_AUTO_AIM_RANGE = 68
local currentCamFocus: Vector3? = nil

local aimMarker = Instance.new("Part")
aimMarker.Name = "IsometricAimMarker"
aimMarker.Shape = Enum.PartType.Cylinder
aimMarker.Anchored = true
aimMarker.CanCollide = false
aimMarker.CastShadow = false
aimMarker.Material = Enum.Material.Neon
aimMarker.Color = Color3.fromRGB(90, 220, 255)
aimMarker.Transparency = 0.38
aimMarker.Size = Vector3.new(0.18, 3.4, 3.4)
aimMarker.Parent = workspace

local function isTouchDevicePreferred(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- Busca el enemigo vivo más cercano en alcance para asistir el apuntado y la visión en celulares
local function findNearestEnemyRoot(originPos: Vector3, maxRange: number): BasePart?
	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if not enemiesFolder then
		return nil
	end

	local bestRoot: BasePart? = nil
	local bestDist = maxRange

	for _, enemy in ipairs(enemiesFolder:GetChildren()) do
		if enemy:IsA("Model") then
			local eHum = enemy:FindFirstChildOfClass("Humanoid")
			local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
			if eRoot and eRoot:IsA("BasePart") and eHum and eHum.Health > 0 then
				local flatDist = Vector3.new(eRoot.Position.X - originPos.X, 0, eRoot.Position.Z - originPos.Z).Magnitude
				if flatDist <= bestDist then
					bestDist = flatDist
					bestRoot = eRoot
				end
			end
		end
	end

	return bestRoot
end

-- Resuelve hacia dónde apunta la acción según el dispositivo (Cursor en PC / Auto-objetivo o Joystick en Celular)
local function resolveActionAimPoint(root: BasePart, hum: Humanoid?, slot: InputController.CastAction): Vector3
	if not isTouchDevicePreferred() then
		return InputController.GetGroundAimPoint(root)
	end

	-- En celular, el Dash impulsa en la dirección actual del joystick de movimiento
	if slot == "ItemDash" then
		if hum and hum.MoveDirection.Magnitude > 0.1 then
			local dir = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
			if dir.Magnitude > 0.01 then
				return root.Position + dir.Unit * 24
			end
		end
		return root.Position + root.CFrame.LookVector * 24
	end

	-- Para ataques y habilidades en celular, fija al enemigo vivo más cercano estilo Soul Knight
	local nearestEnemy = findNearestEnemyRoot(root.Position, MOBILE_AUTO_AIM_RANGE)
	if nearestEnemy then
		return Vector3.new(nearestEnemy.Position.X, root.Position.Y, nearestEnemy.Position.Z)
	end

	if hum and hum.MoveDirection.Magnitude > 0.1 then
		local moveFlat = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
		if moveFlat.Magnitude > 0.01 then
			return root.Position + moveFlat.Unit * 22
		end
	end

	return root.Position + root.CFrame.LookVector * 22
end

local function configureIsometricCamera(char: Model)
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = CameraController.DefaultFieldOfView
	end
	local root = char:WaitForChild("HumanoidRootPart") :: BasePart
	currentCamFocus = root.Position
end

if player.Character then
	configureIsometricCamera(player.Character)
end
player.CharacterAdded:Connect(configureIsometricCamera)

--------------------------------------------------------------------
-- 2. INTENCIONES AL SERVIDOR (EL SERVIDOR VALIDA TODO)
--------------------------------------------------------------------
local hud: UIController.HUDHandle

local function sendCastIntent(slot: InputController.CastAction)
	if hud and hud.IsModalOpen() then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root then
		return
	end
	local aimPoint = resolveActionAimPoint(root, hum, slot)
	castAbilityRemote:FireServer(slot, aimPoint)
end

local function sendRankUpIntent(slot: Types.UpgradableSlot)
	levelUpAbilityRemote:FireServer(slot)
end

--------------------------------------------------------------------
-- 3. MONTAJE DEL HUD RESPONSIVO + MINIMAPA Y CONEXIÓN DE REMOTES
--------------------------------------------------------------------
hud = UIController.Mount(playerGui, {
	OnCastClicked = function(slot: UIController.CastIntentSlot)
		sendCastIntent(slot)
	end,
	OnRankUpClicked = function(slot: Types.UpgradableSlot)
		sendRankUpIntent(slot)
	end,
	OnBuyItem = function(itemId: string)
		buyShopItemRemote:FireServer(itemId)
	end,
	OnNextRound = function()
		nextRoundRemote:FireServer()
	end,
	OnLeavePreview = function()
		leavePreviewRemote:FireServer()
	end,
	OnSelectCharacter = function(characterId: string)
		selectCharacterRemote:FireServer(characterId)
	end,
	OnSelectSkin = function(skinId: string)
		selectSkinRemote:FireServer(skinId)
	end,
	OnSelectUniverse = function(universeId: string)
		selectUniverseRemote:FireServer(universeId)
	end,
	OnSwitchArcStage = function(stageId: string, goToBoss: boolean)
		debugSwitchArcStageRemote:FireServer(stageId, goToBoss)
	end,
	OnCycleVision = function(): string
		return CameraController.CycleVisionPreset()
	end,
	OnToggleSprint = PlayerMovement.ToggleSprint,
})

local holdingBasicAttack = false
local lastAutoBasicSent = 0

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	-- Atajos de calidad de vida en PC: 'M' amplía/contrae el Minimapa y 'V' cambia el modo de Visión
	if input.KeyCode == MovementConfig.SprintKey then
		if not hud.IsModalOpen() then
			hud.SetSprinting(PlayerMovement.ToggleSprint())
		end
		return
	elseif input.KeyCode == Enum.KeyCode.M then
		hud.ToggleMinimapExpanded()
		return
	elseif input.KeyCode == Enum.KeyCode.V then
		local label = CameraController.CycleVisionPreset()
		hud.SetVisionButtonText(label)
		return
	end

	local resolved = InputController.ResolvePCInput(input)
	if not resolved then
		return
	end
	if resolved.Kind == "RankUp" then
		sendRankUpIntent(resolved.Slot)
	else
		if resolved.Slot == "BasicAttack" then
			holdingBasicAttack = true
			lastAutoBasicSent = os.clock()
		end
		sendCastIntent(resolved.Slot)
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or hud.IsModalOpen() then
		return
	end
	-- Rueda del ratón en PC: ajusta suavemente el zoom isométrico sin romper el ángulo 2.5D
	if input.UserInputType == Enum.UserInputType.MouseWheel and math.abs(input.Position.Z) > 0.01 then
		local label = CameraController.AdjustZoom(-input.Position.Z * 0.06)
		hud.SetVisionButtonText(label)
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		holdingBasicAttack = false
	end
end)

abilityEffectRemote.OnClientEvent:Connect(function(kind: string, data: { [string]: any })
	if kind == "AttackMotion" then
		if data.Character == player.Character and typeof(data.Direction) == "Vector3" then
			PlayerMovement.Attack(data.Direction)
		end
	elseif kind == "Cooldown" then
		hud.StartCooldown(tostring(data.Slot or ""), tonumber(data.Duration) or 1)
	elseif kind == "Rejected" then
		if data.Reason then
			hud.ShowBanner(tostring(data.Reason))
		end
	else
		VFXController.HandleEffect(kind, data)
	end
end)

stateUpdateRemote.OnClientEvent:Connect(function(state: { [string]: any })
	hud.ApplyServerState(state)
	ZabuzaAtmosphereController.ApplyServerState(state)
end)

--------------------------------------------------------------------
-- 4. BUCLE DE RENDERIZADO (Cámara Adaptativa, Marcador, Minimapa y Auto-Ataque)
--------------------------------------------------------------------
RunService.RenderStepped:Connect(function(dt: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	local isTouch = isTouchDevicePreferred()

	if root and cam then
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		cam.FieldOfView = CameraController.DefaultFieldOfView

		local targetFocus = root.Position
		if not currentCamFocus then
			currentCamFocus = targetFocus
		else
			local alpha = math.clamp(dt * CameraController.Smoothness, 0, 1)
			currentCamFocus = currentCamFocus:Lerp(targetFocus, alpha)
		end

		-- En PC el look-ahead sigue suavemente al cursor; en Celular anticipa hacia el enemigo más cercano
		local lookAheadTarget: Vector3? = nil
		if isTouch then
			local nearestEnemy = findNearestEnemyRoot(root.Position, MOBILE_AUTO_AIM_RANGE)
			if nearestEnemy then
				lookAheadTarget = nearestEnemy.Position
				aimMarker.Color = Color3.fromRGB(255, 115, 115)
				aimMarker.Transparency = 0.28
				aimMarker.CFrame = CFrame.new(
					Vector3.new(nearestEnemy.Position.X, root.Position.Y - 2.65, nearestEnemy.Position.Z)
				) * CFrame.Angles(0, 0, math.rad(90))
			else
				aimMarker.Transparency = 1
			end
		else
			local groundPoint = InputController.GetGroundAimPoint(root, root.Position.Y - 2.8)
			lookAheadTarget = if not hud.IsModalOpen() then groundPoint else nil
			aimMarker.Color = Color3.fromRGB(90, 220, 255)
			aimMarker.Transparency = if hud.IsModalOpen() then 1 else 0.38
			aimMarker.CFrame = CFrame.new(groundPoint + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
		end

		CameraController.UpdateLookAhead(dt, root.Position, lookAheadTarget, isTouch)
		cam.CFrame = CameraController.ComputeCameraCFrame(currentCamFocus :: Vector3, cam.ViewportSize, isTouch)
			* VFXController.BossRelojCameraOffset(dt)
	end

	-- Mantener click izquierdo (PC) o botón ATQ (Celular) dispara ataques básicos al salir de cooldown
	local wantsAutoAttack = holdingBasicAttack or hud.IsHoldingMobileAttack()
	if wantsAutoAttack and not hud.IsModalOpen() and os.clock() - lastAutoBasicSent >= 0.46 then
		lastAutoBasicSent = os.clock()
		sendCastIntent("BasicAttack")
	end

	local hp = if hum then hum.Health else 0
	local maxHp = if hum then hum.MaxHealth else 100
	local mana = (player:GetAttribute("Mana") :: number?) or 0
	local maxMana = (player:GetAttribute("MaxMana") :: number?) or 300
	hud.UpdateFrame(hp, maxHp, mana, maxMana, root)
end)
