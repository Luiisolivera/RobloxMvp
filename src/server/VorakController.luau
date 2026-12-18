--!strict
-- Controlador autoritativo de servidor para Vorak, el Soberano de Ceniza.
-- Gestiona HP, fases (sin repeticiones aunque un golpe salte umbrales), objetivos,
-- navegación híbrida (Raycast LOS + PathfindingService cada 0.4-0.6 s), hitboxes con
-- workspace:GetPartBoundsInBox + OverlapParams (daño único por jugador por golpe),
-- poses procedurales por Motor6D y limpieza determinista de hilos/eventos al morir.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VorakConfig = require(Shared:WaitForChild("VorakConfig"))
local VorakBuilder = require(script.Parent:WaitForChild("VorakBuilder"))

export type BossState = "Idle" | "Chase" | "Telegraph" | "Attack" | "Recovery" | "PhaseTransition" | "Dead"

export type CircleArea = {
	Center: Vector3,
	Radius: number,
}

export type SpawnOptions = {
	SpawnPosition: Vector3,
	Parent: Instance?,
	MaxHealthOverride: number?,
	OnPlayerReward: ((player: Player, rewards: { Gold: number, Fragments: number, Xp: number }) -> ())?,
	OnDied: ((model: Model) -> ())?,
}

export type VorakInstance = {
	Model: Model,
	Humanoid: Humanoid,
	GetState: () -> BossState,
	GetPhase: () -> number,
	Destroy: () -> (),
}

local VorakController = {}

local bossRemote: RemoteEvent? = nil

-- Obtiene o crea el RemoteEvent de comunicación unidireccional (Servidor -> Clientes) en ReplicatedStorage
function VorakController.GetRemote(): RemoteEvent
	if bossRemote and bossRemote.Parent then
		return bossRemote
	end
	local existing = ReplicatedStorage:FindFirstChild(VorakConfig.Identity.RemoteEventName)
	if existing and existing:IsA("RemoteEvent") then
		bossRemote = existing
		return existing
	end
	local created = Instance.new("RemoteEvent")
	created.Name = VorakConfig.Identity.RemoteEventName
	created.Parent = ReplicatedStorage
	bossRemote = created
	return created
end

-- Distancia horizontal en el plano XZ
local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Vector unitario horizontal seguro en XZ
local function flatDirection(fromPos: Vector3, toPos: Vector3, fallback: Vector3): Vector3
	local delta = Vector3.new(toPos.X - fromPos.X, 0, toPos.Z - fromPos.Z)
	if delta.Magnitude > 0.05 then
		return delta.Unit
	end
	local flatFallback = Vector3.new(fallback.X, 0, fallback.Z)
	if flatFallback.Magnitude > 0.05 then
		return flatFallback.Unit
	end
	return Vector3.new(0, 0, -1)
end

-- Spawnea e inicia la máquina de estados completa de Vorak
function VorakController.Spawn(options: SpawnOptions): VorakInstance
	local remote = VorakController.GetRemote()
	local rig = VorakBuilder.Build(options.SpawnPosition)
	local model = rig.Model
	local humanoid = rig.Humanoid
	local hrp = rig.HumanoidRootPart

	if options.MaxHealthOverride and options.MaxHealthOverride > 0 then
		humanoid.MaxHealth = options.MaxHealthOverride
		humanoid.Health = options.MaxHealthOverride
	end

	-- Atributos estándar para integración limpia con sistemas de combate y HUD
	model:SetAttribute("IsEnemy", true)
	model:SetAttribute("IsBoss", true)
	model:SetAttribute("IsVorakBoss", true)
	model:SetAttribute("GoldReward", VorakConfig.Stats.Rewards.Gold)

	-- Colocar en workspace antes de fijar NetworkOwner en nil
	model.Parent = options.Parent or workspace

	-- Seguridad y rendimiento: autoridad física 100% del servidor y desactivación de estados innecesarios
	pcall(function()
		hrp:SetNetworkOwner(nil)
	end)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

	--------------------------------------------------------------------
	-- ESTADO INTERNO Y REGISTRO DE LIMPIEZA DETERMINISTA
	--------------------------------------------------------------------
	local spawnOrigin = hrp.Position
	local currentState: BossState = "Idle"
	local currentPhase = 1
	local triggeredPhases: { [number]: boolean } = {
		[1] = true,
		[2] = false,
		[3] = false,
	}

	local isInvulnerable = false
	local invulnerableLockedHp = humanoid.Health
	local activeForceField: ForceField? = nil

	local attackCooldownUntil: { [VorakConfig.AttackId]: number } = {
		BellSlam = 0,
		CrimsonPendulum = 0,
		AshEruption = 0,
	}
	local nextGlobalAttackAllowedAt = 0

	local activeAttackId: VorakConfig.AttackId? = nil
	local attackClockStart = 0
	local pendulumSpinAngle = 0
	local lockedFacingDir = Vector3.new(0, 0, -1)

	-- Registro de hilos, conexiones e instancias temporales para cancelar/limpiar al morir
	local trackedThreads: { thread } = {}
	local connections: { RBXScriptConnection } = {}
	local tempInstances: { Instance } = {}
	local animTracks: { [string]: AnimationTrack } = {}

	local stateActionThread: thread? = nil
	local activeMarkerConn: RBXScriptConnection? = nil
	local rewardedUserIds: { [number]: boolean } = {}
	local cleanedUp = false

	local function registerConnection(conn: RBXScriptConnection): RBXScriptConnection
		table.insert(connections, conn)
		return conn
	end

	local function spawnTracked(fn: () -> ()): thread
		local th: thread
		th = task.spawn(function()
			fn()
			local idx = table.find(trackedThreads, th)
			if idx then
				table.remove(trackedThreads, idx)
			end
		end)
		table.insert(trackedThreads, th)
		return th
	end

	local function cancelActionSubtasks()
		if activeMarkerConn then
			activeMarkerConn:Disconnect()
			activeMarkerConn = nil
		end
		if stateActionThread and stateActionThread ~= coroutine.running() then
			pcall(task.cancel, stateActionThread)
		end
		stateActionThread = nil
	end

	local function setInvulnerable(enabled: boolean)
		isInvulnerable = enabled
		invulnerableLockedHp = math.max(1, humanoid.Health)
		model:SetAttribute("VorakInvulnerable", enabled)

		if enabled then
			if not activeForceField then
				local ff = Instance.new("ForceField")
				ff.Name = "VorakPhaseShield"
				ff.Visible = false
				ff.Parent = model
				activeForceField = ff
				table.insert(tempInstances, ff)
			end
		else
			if activeForceField then
				if activeForceField.Parent then
					activeForceField:Destroy()
				end
				activeForceField = nil
			end
		end
	end

	local function setState(newState: BossState)
		if currentState == "Dead" then
			return
		end
		currentState = newState
		model:SetAttribute("VorakState", newState)
		remote:FireAllClients("StateChanged", {
			Model = model,
			State = newState,
			Phase = currentPhase,
			ServerTime = workspace:GetServerTimeNow(),
		})
	end

	--------------------------------------------------------------------
	-- CONSULTAS DE TERRENO, JUGADORES Y LÍNEA DE VISIÓN
	--------------------------------------------------------------------
	local groundRayParams = RaycastParams.new()
	groundRayParams.FilterType = Enum.RaycastFilterType.Exclude
	groundRayParams.RespectCanCollide = true

	local function refreshGroundFilter()
		local filter: { Instance } = { model }
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character then
				table.insert(filter, p.Character)
			end
		end
		local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
		if enemiesFolder then
			table.insert(filter, enemiesFolder)
		end
		local alliesFolder = workspace:FindFirstChild("ActiveAllies")
		if alliesFolder then
			table.insert(filter, alliesFolder)
		end
		groundRayParams.FilterDescendantsInstances = filter
	end

	local function getGroundY(worldXZ: Vector3): number
		refreshGroundFilter()
		local rayOrigin = Vector3.new(worldXZ.X, hrp.Position.Y + 10, worldXZ.Z)
		local hit = workspace:Raycast(rayOrigin, Vector3.new(0, -45, 0), groundRayParams)
		if hit then
			return hit.Position.Y
		end
		return hrp.Position.Y - (3.05 * VorakConfig.Appearance.Scale)
	end

	-- Obtiene los jugadores vivos dentro de un radio máximo respecto a Vorak
	local function getAlivePlayersInRadius(maxRadius: number): { { Player: Player, Character: Model, Root: BasePart, Humanoid: Humanoid, Distance: number } }
		local list = {}
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local pRoot = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local pHum = char and char:FindFirstChildOfClass("Humanoid")
			if char and pRoot and pHum and pHum.Health > 0 then
				local distFromBoss = flatDistance(hrp.Position, pRoot.Position)
				local distFromSpawn = flatDistance(spawnOrigin, pRoot.Position)
				if distFromBoss <= maxRadius and distFromSpawn <= VorakConfig.Stats.LeashMaxDistanceFromSpawn then
					table.insert(list, {
						Player = player,
						Character = char,
						Root = pRoot,
						Humanoid = pHum,
						Distance = distFromBoss,
					})
				end
			end
		end
		table.sort(list, function(a, b)
			return a.Distance < b.Distance
		end)
		return list
	end

	-- Comprueba si hay línea de visión directa hacia el objetivo sin muros sólidos de por medio
	local function hasLineOfSight(targetChar: Model, targetRoot: BasePart): boolean
		local losParams = RaycastParams.new()
		losParams.FilterType = Enum.RaycastFilterType.Exclude
		losParams.RespectCanCollide = true

		local excludeList: { Instance } = { model, targetChar }
		local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
		if enemiesFolder then
			table.insert(excludeList, enemiesFolder)
		end
		local alliesFolder = workspace:FindFirstChild("ActiveAllies")
		if alliesFolder then
			table.insert(excludeList, alliesFolder)
		end
		losParams.FilterDescendantsInstances = excludeList

		local delta = targetRoot.Position - hrp.Position
		if delta.Magnitude <= 1.5 then
			return true
		end
		local hit = workspace:Raycast(hrp.Position, delta, losParams)
		return hit == nil
	end

	--------------------------------------------------------------------
	-- ANIMACIONES OPCIONALES Y POSES PROCEDURALES CON MOTOR6D
	--------------------------------------------------------------------
	local function playOptionalAnimation(animKey: string): AnimationTrack?
		local animId = (VorakConfig.Assets.Animations :: { [string]: string })[animKey]
		if not animId or animId == "" then
			return nil
		end
		local track = animTracks[animKey]
		if not track then
			local animObj = Instance.new("Animation")
			animObj.Name = "VorakAnim_" .. animKey
			animObj.AnimationId = animId
			animObj.Parent = rig.Animator
			table.insert(tempInstances, animObj)
			local ok, loaded = pcall(function()
				return rig.Animator:LoadAnimation(animObj)
			end)
			if ok and loaded then
				animTracks[animKey] = loaded
				track = loaded
			end
		end
		if track then
			track:Play(0.12)
		end
		return track
	end

	local function lerpMotor(motor: Motor6D, targetOffset: CFrame, alpha: number)
		local base = rig.BaseC0[motor]
		if base then
			motor.C0 = motor.C0:Lerp(base * targetOffset, alpha)
		end
	end

	-- Actualiza la postura del rig R6 y la cadena de Motor6D cada fotograma en servidor
	local walkCycleTime = 0
	local function updateProceduralPose(dt: number)
		if currentState == "Dead" then
			return
		end

		local t = os.clock()
		local poseAlpha = math.clamp(dt * 11, 0, 1)

		local rootOffset = CFrame.identity
		local neckOffset = CFrame.identity
		local rArmOffset = CFrame.identity
		local lArmOffset = CFrame.identity
		local rLegOffset = CFrame.identity
		local lLegOffset = CFrame.identity
		local chainLinkOffset = CFrame.identity
		local bellOffset = CFrame.identity

		if currentState == "Idle" then
			local breath = math.sin(t * 2.0) * 0.05
			rootOffset = CFrame.new(0, breath * 2.0, 0)
			rArmOffset = CFrame.Angles(math.rad(16), 0, math.rad(14))
			lArmOffset = CFrame.Angles(math.rad(-6), 0, math.rad(-10))
			chainLinkOffset = CFrame.Angles(math.sin(t * 1.8) * 0.05, 0, math.rad(4))
		elseif currentState == "Chase" then
			local velFlat = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude
			walkCycleTime += dt * math.max(3.5, velFlat * 0.42)
			local swing = math.sin(walkCycleTime) * 0.52
			local bob = math.abs(math.cos(walkCycleTime)) * 0.35

			rootOffset = CFrame.new(0, bob, 0) * CFrame.Angles(math.rad(-5), math.sin(walkCycleTime) * 0.06, 0)
			rLegOffset = CFrame.Angles(-swing, 0, 0)
			lLegOffset = CFrame.Angles(swing, 0, 0)
			lArmOffset = CFrame.Angles(-swing * 0.65, 0, math.rad(-10))
			-- El brazo derecho arrastra con peso la campana gigante encadenada
			rArmOffset = CFrame.Angles(math.rad(-22) + swing * 0.25, 0, math.rad(18))
			chainLinkOffset = CFrame.Angles(math.rad(-10) - swing * 0.08, 0, math.rad(5))
		elseif currentState == "Telegraph" then
			if activeAttackId == "BellSlam" then
				-- Alza la campana por encima del hombro con ambas manos preparadas para aplastar
				rootOffset = CFrame.Angles(math.rad(14), 0, 0)
				neckOffset = CFrame.Angles(math.rad(-12), 0, 0)
				rArmOffset = CFrame.Angles(math.rad(158), 0, math.rad(12))
				lArmOffset = CFrame.Angles(math.rad(115), 0, math.rad(-18))
				chainLinkOffset = CFrame.Angles(math.rad(-22), 0, 0)
			elseif activeAttackId == "CrimsonPendulum" then
				-- Torsión lateral cargando el péndulo de cadena hacia atrás
				rootOffset = CFrame.Angles(0, math.rad(-58), 0)
				rArmOffset = CFrame.Angles(math.rad(82), 0, math.rad(72))
				lArmOffset = CFrame.Angles(math.rad(35), 0, math.rad(-42))
				chainLinkOffset = CFrame.Angles(0, 0, math.rad(18))
			elseif activeAttackId == "AshEruption" then
				-- Levanta la campana frente al pecho invocando energía maldita antes de clavarla
				local tremor = math.sin(t * 36) * 0.05
				rootOffset = CFrame.Angles(math.rad(18), tremor, 0)
				rArmOffset = CFrame.Angles(math.rad(145), math.rad(-22), 0)
				lArmOffset = CFrame.Angles(math.rad(145), math.rad(22), 0)
				chainLinkOffset = CFrame.Angles(math.rad(-16), 0, 0)
			end
		elseif currentState == "Attack" then
			local elapsed = t - attackClockStart
			if activeAttackId == "BellSlam" then
				-- Golpe vertical violento hacia el suelo frontal
				rootOffset = CFrame.Angles(math.rad(-26), 0, 0)
				rArmOffset = CFrame.Angles(math.rad(52), 0, math.rad(-8))
				lArmOffset = CFrame.Angles(math.rad(35), 0, math.rad(-16))
				chainLinkOffset = CFrame.Angles(math.rad(14), 0, math.rad(-6))
				bellOffset = CFrame.Angles(math.rad(20), 0, 0)
			elseif activeAttackId == "CrimsonPendulum" then
				-- Giro completo de 360° extendiendo la cadena por fuerza centrífuga
				pendulumSpinAngle = math.clamp(elapsed / 0.48, 0, 1) * math.pi * 2
				rootOffset = CFrame.Angles(0, pendulumSpinAngle, 0)
				rArmOffset = CFrame.Angles(math.rad(90), 0, math.rad(86))
				lArmOffset = CFrame.Angles(math.rad(70), 0, math.rad(-70))
				chainLinkOffset = CFrame.Angles(0, 0, math.rad(20))
				poseAlpha = math.clamp(dt * 22, 0, 1)
			elseif activeAttackId == "AshEruption" then
				-- Clava la campana verticalmente contra la tierra
				rootOffset = CFrame.new(0, -1.2, 0) * CFrame.Angles(math.rad(-32), 0, 0)
				rArmOffset = CFrame.Angles(math.rad(42), math.rad(-18), 0)
				lArmOffset = CFrame.Angles(math.rad(42), math.rad(18), 0)
				rLegOffset = CFrame.Angles(math.rad(20), 0, 0)
				lLegOffset = CFrame.Angles(math.rad(-16), 0, 0)
				chainLinkOffset = CFrame.Angles(math.rad(8), 0, 0)
			end
		elseif currentState == "Recovery" then
			-- Pausa pesada post-ataque (ventana clara de castigo para los jugadores)
			rootOffset = CFrame.Angles(math.rad(-16), 0, 0)
			neckOffset = CFrame.Angles(math.rad(-14), 0, 0)
			rArmOffset = CFrame.Angles(math.rad(22), 0, math.rad(10))
			lArmOffset = CFrame.Angles(math.rad(14), 0, math.rad(-12))
			chainLinkOffset = CFrame.Angles(math.rad(4), 0, 0)
		elseif currentState == "PhaseTransition" then
			-- Rugido del Soberano: pecho abierto, cabeza hacia el cielo, brazos desplegados
			local roarPulse = math.sin(t * 24) * 0.06
			rootOffset = CFrame.Angles(math.rad(20), roarPulse, 0)
			neckOffset = CFrame.Angles(math.rad(26), 0, 0)
			rArmOffset = CFrame.Angles(math.rad(65), 0, math.rad(68))
			lArmOffset = CFrame.Angles(math.rad(65), 0, math.rad(-68))
			chainLinkOffset = CFrame.Angles(math.rad(-12), 0, math.rad(15))
		end

		lerpMotor(rig.RootJoint, rootOffset, poseAlpha)
		lerpMotor(rig.Neck, neckOffset, poseAlpha)
		lerpMotor(rig.RightShoulder, rArmOffset, poseAlpha)
		lerpMotor(rig.LeftShoulder, lArmOffset, poseAlpha)
		lerpMotor(rig.RightHip, rLegOffset, poseAlpha)
		lerpMotor(rig.LeftHip, lLegOffset, poseAlpha)
		lerpMotor(rig.BellMotor, bellOffset, poseAlpha)

		for _, cm in ipairs(rig.ChainMotors) do
			lerpMotor(cm, chainLinkOffset, poseAlpha)
		end

		-- Fijar orientación en el plano horizontal durante Telegraph, Attack y Recovery
		if currentState == "Telegraph" or currentState == "Attack" or currentState == "Recovery" then
			local pos = hrp.Position
			hrp.CFrame = CFrame.lookAt(pos, pos + lockedFacingDir)
		end
	end

	--------------------------------------------------------------------
	-- HITBOXES AUTORITATIVAS (GetPartBoundsInBox + OverlapParams)
	--------------------------------------------------------------------
	local function createPlayerOverlapParams(): OverlapParams
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local exclude: { Instance } = { model }
		local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
		if enemiesFolder then
			table.insert(exclude, enemiesFolder)
		end
		params.FilterDescendantsInstances = exclude
		return params
	end

	-- Aplica daño autoritativo garantizando como máximo 1 impacto por jugador en todo el ataque
	local function applyDamageToPlayerCharacter(
		char: Model,
		targetHum: Humanoid,
		damage: number,
		hitRegistry: { [Humanoid]: boolean },
		isRanged: boolean?
	)
		if hitRegistry[targetHum] or targetHum.Health <= 0 then
			return
		end
		hitRegistry[targetHum] = true

		-- Respetar frames de invulnerabilidad, inmunidad a distancia (Unión) o probabilidad de esquiva
		if char:GetAttribute("Invulnerable") == true then
			return
		end
		if isRanged == true and char:GetAttribute("RangedImmune") == true then
			local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
			local effectRemote = remotesFolder and remotesFolder:FindFirstChild("AbilityEffect")
			local tRoot = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if effectRemote and effectRemote:IsA("RemoteEvent") and tRoot then
				effectRemote:FireAllClients("AntiMagicNegate", { Position = tRoot.Position })
			end
			return
		end
		local dodgeChance = (char:GetAttribute("DodgeChance") :: number?) or 0
		if dodgeChance > 0 and math.random() < dodgeChance then
			local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
			local effectRemote = remotesFolder and remotesFolder:FindFirstChild("AbilityEffect")
			local tRoot = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if effectRemote and effectRemote:IsA("RemoteEvent") and tRoot then
				effectRemote:FireAllClients("Dodge", { Position = tRoot.Position })
			end
			return
		end

		targetHum:TakeDamage(damage)
	end

	-- Evalúa una caja 3D usando workspace:GetPartBoundsInBox (con filtro radial opcional para círculos exactos)
	local function evaluateBoxOrCircleHitbox(
		boxCFrame: CFrame,
		boxSize: Vector3,
		damage: number,
		hitRegistry: { [Humanoid]: boolean },
		overlapParams: OverlapParams,
		radialCenter: Vector3?,
		radialRadius: number?,
		isRanged: boolean?
	)
		local parts = workspace:GetPartBoundsInBox(boxCFrame, boxSize, overlapParams)
		for _, part in ipairs(parts) do
			local ancestorModel = part:FindFirstAncestorOfClass("Model")
			if ancestorModel and ancestorModel ~= model then
				local player = Players:GetPlayerFromCharacter(ancestorModel)
				local targetHum = ancestorModel:FindFirstChildOfClass("Humanoid")
				local targetRoot = ancestorModel:FindFirstChild("HumanoidRootPart") :: BasePart?
				if player and targetHum and targetHum.Health > 0 and not hitRegistry[targetHum] then
					local insideShape = true
					if radialCenter and radialRadius then
						-- Validar radio exacto en XZ para que el daño circular coincida 1:1 con el disco rojo mostrado
						local checkPos = if targetRoot then targetRoot.Position else part.Position
						insideShape = flatDistance(checkPos, radialCenter) <= (radialRadius + 1.25)
					end
					if insideShape then
						applyDamageToPlayerCharacter(ancestorModel, targetHum, damage, hitRegistry, isRanged)
					end
				end
			end
		end
	end

	--------------------------------------------------------------------
	-- EJECUCIÓN DE ATAQUES (Telegraph -> Attack -> Recovery)
	--------------------------------------------------------------------
	local function getEffectiveCooldown(baseCooldown: number): number
		local mult = if currentPhase >= 3 then VorakConfig.Phases.Phase3CooldownMultiplier else 1.0
		return baseCooldown * mult
	end

	local function selectReadyAttack(distanceToTarget: number): VorakConfig.AttackConfig?
		local now = os.clock()
		if now < nextGlobalAttackAllowedAt then
			return nil
		end

		for _, attackId in ipairs(VorakConfig.AttackPriority) do
			local cfg = VorakConfig.Attacks[attackId]
			if
				cfg
				and cfg.UnlockPhase <= currentPhase
				and now >= (attackCooldownUntil[attackId] or 0)
				and distanceToTarget <= cfg.TriggerRange
			then
				return cfg
			end
		end
		return nil
	end

	local function startAttackSequence(attackCfg: VorakConfig.AttackConfig, targetRoot: BasePart)
		cancelActionSubtasks()

		activeAttackId = attackCfg.Id
		lockedFacingDir = flatDirection(hrp.Position, targetRoot.Position, hrp.CFrame.LookVector)

		humanoid.AutoRotate = false
		humanoid.WalkSpeed = 0
		humanoid:MoveTo(hrp.Position)
		hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + lockedFacingDir)

		-- Precalcular la geometría exacta que compartirán el telégrafo en cliente y la hitbox en servidor
		local serverNow = workspace:GetServerTimeNow()
		local impactServerTime = serverNow + attackCfg.TelegraphDuration

		local lockedBoxCFrame = CFrame.identity
		local lockedBoxSize = Vector3.zero
		local lockedGroundCFrame = CFrame.identity
		local lockedCircleCenter = Vector3.zero
		local lockedCircleRadius = 0
		local lockedCircles: { CircleArea } = {}
		local hitboxHeight = attackCfg.Height or 12.0

		if attackCfg.Shape == "Box" then
			local boxSize = attackCfg.BoxSize or Vector3.new(13.5, 11.0, 26.0)
			local forwardOffset = attackCfg.ForwardOffset or 14.0
			local centerXZ = hrp.Position + lockedFacingDir * forwardOffset
			local groundY = getGroundY(centerXZ)
			local groundPos = Vector3.new(centerXZ.X, groundY, centerXZ.Z)

			lockedGroundCFrame = CFrame.lookAt(groundPos, groundPos + lockedFacingDir)
			lockedBoxSize = boxSize
			lockedBoxCFrame = CFrame.lookAt(
				groundPos + Vector3.new(0, boxSize.Y * 0.5 - 1.0, 0),
				groundPos + Vector3.new(0, boxSize.Y * 0.5 - 1.0, 0) + lockedFacingDir
			)
		elseif attackCfg.Shape == "Circle" then
			local radius = attackCfg.Radius or 22.5
			local groundY = getGroundY(hrp.Position)
			lockedCircleCenter = Vector3.new(hrp.Position.X, groundY, hrp.Position.Z)
			lockedCircleRadius = radius
		elseif attackCfg.Shape == "MultiCircle" then
			local count = attackCfg.CircleCount or 5
			local cRadius = attackCfg.CircleRadius or 9.5
			local spread = attackCfg.SpreadRadius or 26.0

			-- Colocar círculos bajo cada jugador vivo cercano primero
			local candidates = getAlivePlayersInRadius(attackCfg.TriggerRange + 8)
			for _, entry in ipairs(candidates) do
				if #lockedCircles >= count then
					break
				end
				local pPos = entry.Root.Position
				local gy = getGroundY(pPos)
				table.insert(lockedCircles, {
					Center = Vector3.new(pPos.X, gy, pPos.Z),
					Radius = cRadius,
				})
			end

			-- Completar los círculos restantes alrededor de Vorak / dirección frontal
			local fillIdx = 0
			while #lockedCircles < count do
				fillIdx += 1
				local angle = (fillIdx / count) * math.pi * 2 + math.random() * 0.45
				local dist = 10 + ((fillIdx * 7) % math.max(8, math.floor(spread - 8)))
				local sampleXZ = hrp.Position + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
				local gy = getGroundY(sampleXZ)
				table.insert(lockedCircles, {
					Center = Vector3.new(sampleXZ.X, gy, sampleXZ.Z),
					Radius = cRadius,
				})
			end
		end

		setState("Telegraph")

		-- Enviar advertencia roja al cliente con la hora exacta de impacto sincronizada (GetServerTimeNow)
		remote:FireAllClients("Telegraph", {
			Model = model,
			AttackId = attackCfg.Id,
			Shape = attackCfg.Shape,
			StartTime = serverNow,
			ImpactTime = impactServerTime,
			Duration = attackCfg.TelegraphDuration,
			GroundCFrame = lockedGroundCFrame,
			BoxSize = lockedBoxSize,
			Center = lockedCircleCenter,
			Radius = lockedCircleRadius,
			Circles = lockedCircles,
		})

		stateActionThread = spawnTracked(function()
			-- 1. TELEGRAPH
			task.wait(attackCfg.TelegraphDuration)
			if currentState ~= "Telegraph" then
				return
			end

			-- 2. ATTACK
			attackClockStart = os.clock()
			pendulumSpinAngle = 0
			setState("Attack")

			local hitFired = false
			local function executeHitOnce()
				if hitFired or currentState ~= "Attack" then
					return
				end
				hitFired = true

				local hitRegistry: { [Humanoid]: boolean } = {}
				local overlapParams = createPlayerOverlapParams()

				if attackCfg.Shape == "Box" then
					evaluateBoxOrCircleHitbox(
						lockedBoxCFrame,
						lockedBoxSize,
						attackCfg.Damage,
						hitRegistry,
						overlapParams,
						nil,
						nil
					)
				elseif attackCfg.Shape == "Circle" then
					local boxCF = CFrame.new(lockedCircleCenter + Vector3.new(0, hitboxHeight * 0.5 - 1.0, 0))
					local boxSz = Vector3.new(lockedCircleRadius * 2, hitboxHeight, lockedCircleRadius * 2)
					evaluateBoxOrCircleHitbox(
						boxCF,
						boxSz,
						attackCfg.Damage,
						hitRegistry,
						overlapParams,
						lockedCircleCenter,
						lockedCircleRadius
					)
				elseif attackCfg.Shape == "MultiCircle" then
					for _, circle in ipairs(lockedCircles) do
						local boxCF = CFrame.new(circle.Center + Vector3.new(0, hitboxHeight * 0.5 - 1.0, 0))
						local boxSz = Vector3.new(circle.Radius * 2, hitboxHeight, circle.Radius * 2)
						evaluateBoxOrCircleHitbox(
							boxCF,
							boxSz,
							attackCfg.Damage,
							hitRegistry,
							overlapParams,
							circle.Center,
							circle.Radius,
							true
						)
					end
				end

				-- Notificar impacto a todos los clientes para VFX, sonidos y temblor de cámara
				remote:FireAllClients("AttackImpact", {
					Model = model,
					AttackId = attackCfg.Id,
					Shape = attackCfg.Shape,
					ServerTime = workspace:GetServerTimeNow(),
					GroundCFrame = lockedGroundCFrame,
					BoxSize = lockedBoxSize,
					Center = lockedCircleCenter,
					Radius = lockedCircleRadius,
					Circles = lockedCircles,
					ShakeIntensity = attackCfg.CameraShakeIntensity,
					ShakeDuration = attackCfg.CameraShakeDuration,
				})
			end

			-- Soporte nativo de GetMarkerReachedSignal("Hit") si se asigna AnimationId + task.delay de respaldo
			local track = playOptionalAnimation(attackCfg.Id)
			if track then
				activeMarkerConn = track:GetMarkerReachedSignal("Hit"):Connect(function()
					executeHitOnce()
				end)
			end

			local hitWait = attackCfg.FallbackHitDelay
			task.wait(hitWait)
			executeHitOnce()

			local remainingActive = math.max(0.05, attackCfg.ActiveDuration - hitWait)
			task.wait(remainingActive)

			if activeMarkerConn then
				activeMarkerConn:Disconnect()
				activeMarkerConn = nil
			end

			if currentState ~= "Attack" then
				return
			end

			-- Registrar cooldown del ataque (20% menor en Fase 3)
			local finishNow = os.clock()
			attackCooldownUntil[attackCfg.Id] = finishNow + getEffectiveCooldown(attackCfg.Cooldown)
			nextGlobalAttackAllowedAt = finishNow + VorakConfig.Stats.GlobalAttackCadence

			-- 3. RECOVERY (ventana de castigo)
			setState("Recovery")
			task.wait(attackCfg.RecoveryDuration)
			if currentState ~= "Recovery" then
				return
			end

			activeAttackId = nil
			humanoid.AutoRotate = true
			stateActionThread = nil

			local nearby = getAlivePlayersInRadius(VorakConfig.Stats.DisengageRadius)
			if #nearby > 0 then
				setState("Chase")
			else
				setState("Idle")
			end
		end)
	end

	--------------------------------------------------------------------
	-- TRANSICIÓN DE FASES (UNA SOLA VEZ POR UMBRAL, INCLUSO SI SALTA FASES)
	--------------------------------------------------------------------
	local function applyPhaseVisualUpgrades(phase: number)
		model:SetAttribute("VorakPhase", phase)
		if phase >= 3 then
			local palette = VorakConfig.Appearance.Palette
			rig.CoreLight.Brightness = VorakConfig.Phases.Phase3LightBrightness
			rig.CoreLight.Range = 36
			for _, crack in ipairs(rig.CrackParts) do
				if crack.Parent then
					crack.Transparency = VorakConfig.Phases.Phase3CrackTransparency
					crack.Color = palette.Phase3Neon
				end
			end
		end
	end

	local function enterPhaseTransition(targetPhase: number)
		if currentState == "Dead" or targetPhase <= currentPhase then
			return
		end

		cancelActionSubtasks()
		activeAttackId = nil
		currentPhase = targetPhase
		applyPhaseVisualUpgrades(targetPhase)

		humanoid.WalkSpeed = 0
		humanoid.AutoRotate = false
		humanoid:MoveTo(hrp.Position)
		setInvulnerable(true)
		setState("PhaseTransition")

		playOptionalAnimation("PhaseRoar")

		local duration = VorakConfig.Stats.PhaseTransitionDuration
		local nowServer = workspace:GetServerTimeNow()
		remote:FireAllClients("PhaseTransition", {
			Model = model,
			NewPhase = targetPhase,
			StartTime = nowServer,
			EndTime = nowServer + duration,
			Duration = duration,
		})
		remote:FireAllClients("HealthUpdated", {
			Model = model,
			Health = humanoid.Health,
			MaxHealth = humanoid.MaxHealth,
			Phase = currentPhase,
			Invulnerable = true,
		})

		stateActionThread = spawnTracked(function()
			task.wait(duration)
			if currentState ~= "PhaseTransition" then
				return
			end

			setInvulnerable(false)
			humanoid.AutoRotate = true
			stateActionThread = nil

			remote:FireAllClients("HealthUpdated", {
				Model = model,
				Health = humanoid.Health,
				MaxHealth = humanoid.MaxHealth,
				Phase = currentPhase,
				Invulnerable = false,
			})

			local nearby = getAlivePlayersInRadius(VorakConfig.Stats.DisengageRadius)
			if #nearby > 0 then
				setState("Chase")
			else
				setState("Idle")
			end
		end)
	end

	local function evaluatePhaseThresholds(currentHp: number)
		if currentState == "Dead" or currentHp <= 0 then
			return
		end
		local ratio = currentHp / math.max(1, humanoid.MaxHealth)
		local targetPhase = currentPhase

		-- Comprobar primero el umbral más bajo (25%): si un golpe fuerte salta de Fase 1 directo a <25%,
		-- marca Fase 2 y Fase 3 como consumidas y transiciona directo a Fase 3 una única vez.
		if ratio <= VorakConfig.Phases.Phase3HealthRatio and not triggeredPhases[3] then
			triggeredPhases[2] = true
			triggeredPhases[3] = true
			targetPhase = 3
		elseif ratio <= VorakConfig.Phases.Phase2HealthRatio and not triggeredPhases[2] then
			triggeredPhases[2] = true
			targetPhase = 2
		end

		if targetPhase > currentPhase then
			enterPhaseTransition(targetPhase)
		end
	end

	--------------------------------------------------------------------
	-- MUERTE, RECOMPENSAS ÚNICAS Y LIMPIEZA TOTAL
	--------------------------------------------------------------------
	local function cleanupAllResources()
		if cleanedUp then
			return
		end
		cleanedUp = true

		if activeMarkerConn then
			activeMarkerConn:Disconnect()
			activeMarkerConn = nil
		end

		for _, conn in ipairs(connections) do
			if conn.Connected then
				conn:Disconnect()
			end
		end
		table.clear(connections)

		local running = coroutine.running()
		for _, th in ipairs(trackedThreads) do
			if th ~= running then
				pcall(task.cancel, th)
			end
		end
		table.clear(trackedThreads)
		stateActionThread = nil

		for _, inst in ipairs(tempInstances) do
			if inst and inst.Parent then
				inst:Destroy()
			end
		end
		table.clear(tempInstances)
		activeForceField = nil
	end

	local function enterDead()
		if currentState == "Dead" then
			return
		end

		setInvulnerable(false)
		setState("Dead")
		humanoid.WalkSpeed = 0
		humanoid:MoveTo(hrp.Position)
		playOptionalAnimation("Death")

		-- Cancelar hilos y desconectar eventos activos
		cleanupAllResources()

		-- Otorgar recompensas exactamente UNA vez por jugador presente
		local rewards = VorakConfig.Stats.Rewards
		for _, player in ipairs(Players:GetPlayers()) do
			if not rewardedUserIds[player.UserId] then
				rewardedUserIds[player.UserId] = true
				if options.OnPlayerReward then
					options.OnPlayerReward(player, rewards)
				end
			end
		end

		remote:FireAllClients("BossDied", {
			Model = model,
			Position = hrp.Position,
			ServerTime = workspace:GetServerTimeNow(),
		})

		if options.OnDied then
			options.OnDied(model)
		end

		-- Despawn diferido tras mostrar la muerte del jefe
		task.delay(VorakConfig.Stats.DespawnDelay, function()
			if model and model.Parent then
				model:Destroy()
			end
		end)
	end

	--------------------------------------------------------------------
	-- CONEXIONES DE SALUD Y BUCLE PRINCIPAL (Idle / Chase)
	--------------------------------------------------------------------
	local reentrantHealthGuard = false
	registerConnection(humanoid.HealthChanged:Connect(function(newHp: number)
		if reentrantHealthGuard or currentState == "Dead" then
			return
		end

		-- Garantizar invulnerabilidad estricta durante PhaseTransition incluso ante escrituras directas a Health
		if isInvulnerable and newHp < invulnerableLockedHp then
			reentrantHealthGuard = true
			humanoid.Health = invulnerableLockedHp
			reentrantHealthGuard = false
			return
		end

		if newHp <= 0 then
			enterDead()
			return
		end

		remote:FireAllClients("HealthUpdated", {
			Model = model,
			Health = newHp,
			MaxHealth = humanoid.MaxHealth,
			Phase = currentPhase,
			Invulnerable = isInvulnerable,
		})

		evaluatePhaseThresholds(newHp)
	end))

	registerConnection(humanoid.Died:Connect(function()
		enterDead()
	end))

	registerConnection(model.AncestryChanged:Connect(function(_, newParent)
		if not newParent then
			cleanupAllResources()
		end
	end))

	registerConnection(RunService.Heartbeat:Connect(function(dt: number)
		updateProceduralPose(dt)
	end))

	-- Bucle de navegación y decisión para los estados Idle y Chase
	local cachedWaypoints: { PathWaypoint } = {}
	local currentWaypointIdx = 1
	local nextPathRecalcAt = 0

	spawnTracked(function()
		while model.Parent and currentState ~= "Dead" do
			if currentState == "Idle" then
				humanoid.WalkSpeed = 0
				local aggroTargets = getAlivePlayersInRadius(VorakConfig.Stats.AggroRadius)
				if #aggroTargets > 0 then
					cachedWaypoints = {}
					setState("Chase")
				end
			elseif currentState == "Chase" then
				local speedMult = math.clamp((model:GetAttribute("SpeedMult") :: number?) or 1.0, 0.2, 2.0)
				humanoid.WalkSpeed = VorakConfig.Stats.WalkSpeed * speedMult
				humanoid.AutoRotate = true

				local targets = getAlivePlayersInRadius(VorakConfig.Stats.DisengageRadius)
				if #targets == 0 then
					-- Todos murieron o se alejaron: volver limpiamente a Idle
					cachedWaypoints = {}
					humanoid.WalkSpeed = 0
					humanoid:MoveTo(hrp.Position)
					setState("Idle")
				else
					local primary = targets[1]
					local chosenAttack = selectReadyAttack(primary.Distance)

					if chosenAttack then
						cachedWaypoints = {}
						startAttackSequence(chosenAttack, primary.Root)
					else
						-- Navegación: movimiento directo con línea de visión o PathfindingService cada 0.4-0.6 s
						if hasLineOfSight(primary.Character, primary.Root) then
							cachedWaypoints = {}
							humanoid:MoveTo(primary.Root.Position)
						else
							local now = os.clock()
							if now >= nextPathRecalcAt or #cachedWaypoints == 0 then
								local interval = VorakConfig.Stats.PathRecalcMin
									+ math.random() * (VorakConfig.Stats.PathRecalcMax - VorakConfig.Stats.PathRecalcMin)
								nextPathRecalcAt = now + interval

								local path = PathfindingService:CreatePath({
									AgentRadius = VorakConfig.Stats.PathAgentRadius,
									AgentHeight = VorakConfig.Stats.PathAgentHeight,
									AgentCanJump = false,
								})
								local ok = pcall(function()
									path:ComputeAsync(hrp.Position, primary.Root.Position)
								end)

								if ok and path.Status == Enum.PathStatus.Success then
									cachedWaypoints = path:GetWaypoints()
									currentWaypointIdx = if #cachedWaypoints >= 2 then 2 else 1
								else
									cachedWaypoints = {}
								end
							end

							local wp = cachedWaypoints[currentWaypointIdx]
							if wp then
								if flatDistance(hrp.Position, wp.Position) <= VorakConfig.Stats.WaypointReachDistance then
									currentWaypointIdx += 1
									wp = cachedWaypoints[currentWaypointIdx]
								end
							end

							if wp then
								humanoid:MoveTo(wp.Position)
							else
								humanoid:MoveTo(primary.Root.Position)
							end
						end
					end
				end
			end

			task.wait(VorakConfig.Stats.StateTickInterval)
		end
	end)

	-- Anunciar aparición de Vorak a todos los clientes conectados
	remote:FireAllClients("BossSpawned", {
		Model = model,
		DisplayName = VorakConfig.Identity.DisplayName,
		Phase = currentPhase,
		Health = humanoid.Health,
		MaxHealth = humanoid.MaxHealth,
		ServerTime = workspace:GetServerTimeNow(),
	})

	-- Sincronizar también con jugadores que entren después del spawn
	registerConnection(Players.PlayerAdded:Connect(function(joiningPlayer: Player)
		if currentState ~= "Dead" and model.Parent then
			remote:FireClient(joiningPlayer, "BossSpawned", {
				Model = model,
				DisplayName = VorakConfig.Identity.DisplayName,
				Phase = currentPhase,
				Health = humanoid.Health,
				MaxHealth = humanoid.MaxHealth,
				ServerTime = workspace:GetServerTimeNow(),
			})
		end
	end))

	return {
		Model = model,
		Humanoid = humanoid,
		GetState = function(): BossState
			return currentState
		end,
		GetPhase = function(): number
			return currentPhase
		end,
		Destroy = function()
			cleanupAllResources()
			if model and model.Parent then
				model:Destroy()
			end
		end,
	}
end

return VorakController
