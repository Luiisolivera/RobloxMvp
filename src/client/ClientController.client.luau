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
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local Pets = require(Shared:WaitForChild("Definitions"):WaitForChild("Pets"))

local Controllers = script.Parent:WaitForChild("Controllers")
local CameraController = require(Controllers:WaitForChild("CameraController"))
local GalleryInspection = require(Controllers:WaitForChild("GalleryInspection"))
if Config.Gallery.Enabled then
	GalleryInspection.Start()
end
local InputController = require(Controllers:WaitForChild("InputController"))
local UIController = require(Controllers:WaitForChild("UIController"))
local VFXController = require(Controllers:WaitForChild("VFXController"))
local HeroAnimationController = require(Controllers:WaitForChild("HeroAnimationController"))
local PlayerMovement = require(Controllers:WaitForChild("PlayerMovement"))
local AudioController = require(Controllers:WaitForChild("AudioController"))
local MapAmbientController = require(Controllers:WaitForChild("MapAmbientController"))
PlayerMovement.Start(player)
HeroAnimationController.Start()
AudioController.Init()
MapAmbientController.Start()

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local castAbilityRemote = remotes:WaitForChild("CastAbility") :: RemoteEvent
local levelUpAbilityRemote = remotes:WaitForChild("LevelUpAbility") :: RemoteEvent
local abilityEffectRemote = remotes:WaitForChild("AbilityEffect") :: RemoteEvent
do
	local enemyAttackVFXRemote = remotes:WaitForChild("EnemyAttackVFX") :: UnreliableRemoteEvent
	enemyAttackVFXRemote.OnClientEvent:Connect(VFXController.PlayEnemyAttack)
end
local buyShopItemRemote = remotes:WaitForChild("BuyShopItem") :: RemoteEvent
local rerollShopRemote = remotes:WaitForChild("RerollShop") :: RemoteEvent
local nextRoundRemote = remotes:WaitForChild("NextRound") :: RemoteEvent
local leavePreviewRemote = remotes:WaitForChild("LeaveDungeonPreview") :: RemoteEvent
local selectCharacterRemote = remotes:WaitForChild("SelectCharacter") :: RemoteEvent
local selectSkinRemote = remotes:WaitForChild("SelectSkin") :: RemoteEvent
local selectUniverseRemote = remotes:WaitForChild("SelectUniverse") :: RemoteEvent
local openRiftSelectorRemote = remotes:WaitForChild("OpenRiftSelector") :: RemoteEvent
local openMerchantShopRemote = remotes:WaitForChild("OpenMerchantShop") :: RemoteEvent
local confirmRiftEntryRemote = remotes:WaitForChild("ConfirmRiftEntry") :: RemoteEvent
local debugSwitchArcStageRemote = remotes:WaitForChild("DebugSwitchArcStage") :: RemoteEvent
local stateUpdateRemote = remotes:WaitForChild("GameStateUpdate") :: RemoteEvent
local partyActionRemote = remotes:WaitForChild("PartyAction") :: RemoteEvent
local lobbyStoreActionRemote = remotes:WaitForChild("LobbyStoreAction") :: RemoteEvent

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

local function getGroundPlaneY(char: Model?, root: BasePart): number
	local offset = if char then ((char:GetAttribute("FlightGroundOffset") :: number?) or 0) else 0
	return root.Position.Y - offset
end

-- Resuelve hacia dónde apunta la acción según el dispositivo (Cursor en PC / Auto-objetivo o Joystick en Celular)
local function resolveActionAimPoint(root: BasePart, hum: Humanoid?, slot: InputController.CastAction): Vector3
	local groundY = getGroundPlaneY(player.Character, root)
	if not isTouchDevicePreferred() then
		return InputController.GetGroundAimPoint(root, groundY)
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
	if (hud and hud.IsModalOpen()) or GalleryInspection.IsActive() then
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
	OnRerollShop = function()
		rerollShopRemote:FireServer()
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
	OnConfirmRiftEntry = function(universeId: string, characterId: string, skinId: string, arcId: string?, difficultyId: string?)
		confirmRiftEntryRemote:FireServer(universeId, characterId, skinId, arcId, difficultyId)
	end,
	OnSwitchArcStage = function(stageId: string, goToBoss: boolean)
		debugSwitchArcStageRemote:FireServer(stageId, goToBoss)
	end,
	OnCycleVision = function(): string
		return CameraController.CycleVisionPreset()
	end,
	OnToggleSprint = PlayerMovement.ToggleSprint,
	OnPartyAction = function(action: string, arg1: string?)
		partyActionRemote:FireServer(action, arg1)
	end,
	OnLobbyStoreAction = function(action: string, arg1: string?, arg2: string?)
		lobbyStoreActionRemote:FireServer(action, arg1, arg2)
	end,
	OnToggleAudio = function(): boolean
		return AudioController.ToggleMute()
	end,
})

local holdingBasicAttack = false
local lastAutoBasicSent = 0
local nextVesselBasic: number? = nil

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or GalleryInspection.IsActive() then
		return
	end

	-- Cerrar la tienda del Mercader Dimensional con Escape o botón B en mando
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
		hud.CloseMerchantShop()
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
	if gameProcessed or hud.IsModalOpen() or GalleryInspection.IsActive() then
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
		if data.Slot == "BasicAttack" then
			nextVesselBasic = data.ReadyAt
		end
		hud.StartCooldown(tostring(data.Slot or ""), tonumber(data.Duration) or 1)
	elseif kind == "Rejected" then
		if data.Reason then
			hud.ShowBanner(tostring(data.Reason))
		end
	else
		local sfxPos = if typeof(data.Position) == "Vector3"
			then (data.Position :: Vector3)
			elseif typeof(data.Origin) == "Vector3" then (data.Origin :: Vector3)
			else nil
		if kind == "Hit" then
			AudioController.PlaySFX(if data.Crit == true then "CritHit" else "Hit", sfxPos)
		elseif kind == "Dash" then
			AudioController.PlaySFX("Dash", sfxPos)
		elseif kind == "Dodge" then
			AudioController.PlaySFX("Dodge", sfxPos)
		elseif kind == "ExtraLifeRevive" then
			AudioController.PlaySFX("Revive", sfxPos)
		elseif kind == "Cast" then
			local slotName = tostring(data.Slot or "")
			if slotName == "Ultimate" then
				AudioController.PlaySFX("UltimateCast", sfxPos)
			elseif slotName == "BasicAttack" or data.Kind == "BasicAttack" then
				AudioController.PlaySFX("BasicCast", sfxPos)
			else
				AudioController.PlaySFX("SkillCast", sfxPos)
			end
		end
		VFXController.HandleEffect(kind, data)
		HeroAnimationController.HandleEffect(kind, data)
	end
end)

local lastKnownPhase = ""
local lastKnownLevel = 0

stateUpdateRemote.OnClientEvent:Connect(function(state: { [string]: any })
	if not state.InRun or state.CharacterId ~= "JJK_Vessel" then
		nextVesselBasic = nil
	end
	local newPhase = tostring(state.Phase or "Lobby")
	if newPhase ~= lastKnownPhase then
		lastKnownPhase = newPhase
		AudioController.SetMusicPhase(newPhase)
		if newPhase == "Boss" then
			AudioController.PlaySFX("BossAlert")
		elseif newPhase == "RoomCleared" then
			AudioController.PlaySFX("RoomClear")
		end
	end
	if state.DefeatNotice then
		AudioController.PlaySFX(if state.DefeatNotice.Victory then "Victory" else "Defeat")
	end
	local heroSnap = state.Hero :: Types.HeroSnapshot?
	if heroSnap and heroSnap.Level then
		if lastKnownLevel > 0 and heroSnap.Level > lastKnownLevel then
			AudioController.PlaySFX("LevelUp")
		end
		lastKnownLevel = heroSnap.Level
	elseif not state.InRun then
		lastKnownLevel = 0
	end
	hud.ApplyServerState(state)
end)

-- Seguidor visual ligero de la Mascota equipada sobre el hombro del personaje
local activePetVisual: Part? = nil
local activePetVisualId = ""
local activePetTime = 0

local function updateEquippedPetVisual(dt: number, root: BasePart?)
	local petId = tostring(player:GetAttribute("EquippedPetId") or "")
	local petDef = if petId ~= "" then Pets.GetById(petId) else nil
	if not petDef or not root then
		if activePetVisual then
			activePetVisual:Destroy()
			activePetVisual = nil
			activePetVisualId = ""
		end
		return
	end
	if not activePetVisual or activePetVisualId ~= petId or not activePetVisual.Parent then
		if activePetVisual then
			activePetVisual:Destroy()
		end
		local orb = Instance.new("Part")
		orb.Name = "EquippedPetOrb"
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.new(1.15, 1.15, 1.15)
		orb.Anchored = true
		orb.CanCollide = false
		orb.CastShadow = false
		orb.Material = Enum.Material.Neon
		orb.Color = petDef.PrimaryColor
		orb.Parent = workspace
		local light = Instance.new("PointLight")
		light.Color = petDef.AccentColor
		light.Brightness = 1.4
		light.Range = 9
		light.Parent = orb
		activePetVisual = orb
		activePetVisualId = petId
	end
	activePetTime += dt
	local bob = math.sin(activePetTime * 3.1) * 0.45
	local targetPos = root.CFrame:PointToWorldSpace(Vector3.new(2.6, 2.3 + bob, 1.2))
	activePetVisual.Position = activePetVisual.Position:Lerp(targetPos, math.clamp(dt * 9, 0, 1))
end

openRiftSelectorRemote.OnClientEvent:Connect(function(payload: { [string]: any })
	hud.OpenRiftSelector(payload)
end)

openMerchantShopRemote.OnClientEvent:Connect(function(offer: Types.ShopOfferState?)
	hud.OpenMerchantShop(offer)
end)

--------------------------------------------------------------------
-- 4. BUCLE DE RENDERIZADO (Cámara Adaptativa, Marcador, Minimapa y Auto-Ataque)
--------------------------------------------------------------------
RunService.RenderStepped:Connect(function(dt: number)
	if GalleryInspection.Update() then
		aimMarker.Transparency = 1
		holdingBasicAttack = false
		return
	end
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
			local groundPlaneY = getGroundPlaneY(char, root)
			local groundPoint = InputController.GetGroundAimPoint(root, groundPlaneY - 2.8)
			lookAheadTarget = if not hud.IsModalOpen() then groundPoint else nil
			aimMarker.Color = Color3.fromRGB(90, 220, 255)
			aimMarker.Transparency = if hud.IsModalOpen() then 1 else 0.38
			aimMarker.CFrame = CFrame.new(groundPoint + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
		end

		CameraController.UpdateLookAhead(dt, root.Position, lookAheadTarget, isTouch)
		CameraController.UpdateShake(dt, isTouch)
		cam.CFrame = CameraController.ComputeCameraCFrame(currentCamFocus :: Vector3, cam.ViewportSize, isTouch)
			* VFXController.BossRelojCameraOffset(dt)
			* VFXController.VesselCameraOffset(dt)
	end
	updateEquippedPetVisual(dt, root)

	-- Mantener click izquierdo (PC) o botón ATQ (Celular) dispara ataques básicos al salir de cooldown
	local wantsAutoAttack = holdingBasicAttack or hud.IsHoldingMobileAttack()
	-- El básico de 0,55 s no cabe en el intervalo fijo de 0,46 s. El servidor sigue validando cada intento.
	local elapsed = os.clock() - lastAutoBasicSent
	local ready = if nextVesselBasic then workspace:GetServerTimeNow() >= nextVesselBasic and elapsed >= 0.12 else elapsed >= 0.46
	if wantsAutoAttack and not hud.IsModalOpen() and ready then
		lastAutoBasicSent = os.clock()
		nextVesselBasic = nil
		sendCastIntent("BasicAttack")
	end

	local hp = if hum then hum.Health else 0
	local maxHp = if hum then hum.MaxHealth else 100
	local mana = (player:GetAttribute("Mana") :: number?) or 0
	local maxMana = (player:GetAttribute("MaxMana") :: number?) or 300
	hud.UpdateFrame(hp, maxHp, mana, maxMana, root)
end)
