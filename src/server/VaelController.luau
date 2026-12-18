--!strict
-- Controlador autoritativo de servidor para Vael, el Soberano del Abismo.
-- Gestiona HP, fases únicas, objetivos, navegación híbrida (Raycast LOS + PathfindingService),
-- 4 ataques exclusivos (Attack_Domain, Attack_HeavyPunch, Attack_Singularity, Ultimate_AbyssJudgment),
-- hitboxes con workspace:GetPartBoundsInBox + OverlapParams y limpieza determinista al morir.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VaelConfig = require(Shared:WaitForChild("VaelConfig"))
local VaelBuilder = require(script.Parent:WaitForChild("VaelBuilder"))

export type BossState = "Idle" | "Chase" | "Telegraph" | "Attack" | "Recovery" | "PhaseTransition" | "Dead"

export type SpawnOptions = {
	SpawnPosition: Vector3,
	Parent: Instance?,
	MaxHealthOverride: number?,
	OnPlayerReward: ((player: Player, rewards: { Gold: number, Fragments: number, Xp: number }) -> ())?,
	OnDied: ((model: Model) -> ())?,
}

export type VaelInstance = {
	Model: Model,
	Humanoid: Humanoid,
	GetState: () -> BossState,
	GetPhase: () -> number,
	Destroy: () -> (),
}

local VaelController = {}
local bossRemote: RemoteEvent? = nil

function VaelController.GetRemote(): RemoteEvent
	if bossRemote and bossRemote.Parent then
		return bossRemote
	end
	local existing = ReplicatedStorage:FindFirstChild(VaelConfig.RemoteEventName)
	if existing and existing:IsA("RemoteEvent") then
		bossRemote = existing
		return existing
	end
	local created = Instance.new("RemoteEvent")
	created.Name = VaelConfig.RemoteEventName
	created.Parent = ReplicatedStorage
	bossRemote = created
	return created
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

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

function VaelController.Spawn(options: SpawnOptions): VaelInstance
	local remote = VaelController.GetRemote()
	local rig = VaelBuilder.Build(options.SpawnPosition)
	local model = rig.Model
	local humanoid = rig.Humanoid
	local hrp = rig.HumanoidRootPart

	if options.MaxHealthOverride and options.MaxHealthOverride > 0 then
		humanoid.MaxHealth = options.MaxHealthOverride
		humanoid.Health = options.MaxHealthOverride
	end

	model:SetAttribute("IsEnemy", true)
	model:SetAttribute("IsBoss", true)
	model:SetAttribute("IsVaelBoss", true)
	model:SetAttribute("GoldReward", VaelConfig.Rewards.Gold)

	model.Parent = options.Parent or workspace
	pcall(function()
		hrp:SetNetworkOwner(nil)
	end)

	-- Estado interno del boss
	local state: BossState = "Idle"
	local currentPhase = 1
	local phase2Triggered = false
	local phase3Triggered = false
	local ultimateUsesThisPhase = 0
	local destroyed = false
	local isInvulnerable = false
	local invulnerableLockedHp = humanoid.Health
	local activeForceField: ForceField? = nil

	local cooldownUntil: { [string]: number } = {
		Domain = 0,
		HeavyPunch = 0,
		Singularity = 0,
		Ultimate = 0,
	}
	local globalLockoutUntil = 0

	-- Gestión determinista de tareas, conexiones y daños
	local activeThreads: { thread } = {}
	local attackThreads: { thread } = {}
	local connections: { RBXScriptConnection } = {}
	local participants: { [Player]: boolean } = {}
	local activeSlows: { [Humanoid]: number } = {}
	local slowTokens: { [Humanoid]: number } = {}
	local activeTempInstances: { Instance } = {}

	-- Navegación
	local currentWaypoints: { PathWaypoint } = {}
	local waypointIndex = 1
	local nextPathTime = 0
	local computingPath = false

	-- Pose procedural (interpolación suave de Motor6D)
	local wingOpenAmount = 0
	local targetWingOpen = 0
	local currentPose = "Idle"

	local function removeThread(list: { thread }, th: thread)
		local idx = table.find(list, th)
		if idx then
			table.remove(list, idx)
		end
	end

	local function safeDelay(seconds: number, fn: () -> ()): thread
		local th: thread
		th = task.delay(seconds, function()
			removeThread(activeThreads, th)
			if not destroyed and state ~= "Dead" then
				fn()
			end
		end)
		table.insert(activeThreads, th)
		return th
	end

	local function safeAttackDelay(seconds: number, fn: () -> ()): thread
		local th: thread
		th = task.delay(seconds, function()
			removeThread(attackThreads, th)
			if not destroyed and state ~= "Dead" then
				fn()
			end
		end)
		table.insert(attackThreads, th)
		return th
	end

	local function cancelAttackThreads()
		local running = coroutine.running()
		for _, t in ipairs(attackThreads) do
			if t ~= running then
				pcall(task.cancel, t)
			end
		end
		table.clear(attackThreads)
	end

	local function setInvulnerable(enabled: boolean)
		isInvulnerable = enabled
		invulnerableLockedHp = math.max(1, humanoid.Health)
		model:SetAttribute("VaelInvulnerable", enabled)

		if enabled then
			if not activeForceField then
				local ff = Instance.new("ForceField")
				ff.Name = "VaelPhaseShield"
				ff.Visible = false
				ff.Parent = model
				activeForceField = ff
				table.insert(activeTempInstances, ff)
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

	local function broadcast(eventType: string, payload: { [string]: any }?)
		local data = payload or {}
		data.BossModel = model
		data.EventType = eventType
		data.ServerTime = workspace:GetServerTimeNow()
		data.Phase = currentPhase
		data.State = state
		remote:FireAllClients(data)
	end

	local function setCoreIntensity(isUsingGravity: boolean)
		local coreCfg = VaelConfig.Visuals.Core
		local targetBrightness = if currentPhase >= 3
			then coreCfg.Phase3Brightness
			elseif isUsingGravity then coreCfg.GravityBrightness
			else coreCfg.IdleBrightness
		local targetRange = if currentPhase >= 3
			then coreCfg.Phase3Range
			elseif isUsingGravity then coreCfg.GravityRange
			else coreCfg.IdleRange

		TweenService:Create(rig.CoreLight, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Brightness = targetBrightness,
			Range = targetRange,
		}):Play()
	end

	local function applyPhaseVisuals(phase: number)
		if phase >= 3 then
			for _, part in ipairs(rig.SecondaryCrownParts) do
				part.Transparency = 0
			end
			for _, ring in ipairs(rig.Phase3RingParts) do
				ring.Transparency = 0.25
			end
			targetWingOpen = 0.85
		elseif phase == 2 then
			targetWingOpen = 0.35
		end
		setCoreIntensity(false)
	end

	local function getAlivePlayersInRadius(origin: Vector3, radius: number): { { Player: Player, HRP: BasePart, Humanoid: Humanoid, Distance: number } }
		local results = {}
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			if char then
				local pHrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local pHum = char:FindFirstChildOfClass("Humanoid")
				if pHrp and pHum and pHum.Health > 0 then
					local dist = flatDistance(origin, pHrp.Position)
					if dist <= radius then
						table.insert(results, {
							Player = player,
							HRP = pHrp,
							Humanoid = pHum,
							Distance = dist,
						})
					end
				end
			end
		end
		table.sort(results, function(a, b)
			return a.Distance < b.Distance
		end)
		return results
	end

	local function facePosition(targetPos: Vector3)
		local dir = flatDirection(hrp.Position, targetPos, hrp.CFrame.LookVector)
		hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + dir)
	end

	local losParams = RaycastParams.new()
	losParams.FilterType = Enum.RaycastFilterType.Exclude

	local groundRayParams = RaycastParams.new()
	groundRayParams.FilterType = Enum.RaycastFilterType.Exclude
	groundRayParams.RespectCanCollide = true

	local function buildWorldExcludeFilter(): { Instance }
		local excludeList: { Instance } = { model }
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character then
				table.insert(excludeList, p.Character)
			end
		end
		for _, folderName in ipairs({ "ActiveEnemies", "ActiveAllies", "VaelClientEffects" }) do
			local f = workspace:FindFirstChild(folderName)
			if f then
				table.insert(excludeList, f)
			end
		end
		return excludeList
	end

	local function getGroundY(worldXZ: Vector3): number
		groundRayParams.FilterDescendantsInstances = buildWorldExcludeFilter()
		local rayOrigin = Vector3.new(worldXZ.X, hrp.Position.Y + 12, worldXZ.Z)
		local hit = workspace:Raycast(rayOrigin, Vector3.new(0, -45, 0), groundRayParams)
		if hit then
			return hit.Position.Y
		end
		return hrp.Position.Y - (3.30 * VaelConfig.Scale)
	end

	local function registerNearbyParticipants()
		for _, entry in ipairs(getAlivePlayersInRadius(hrp.Position, VaelConfig.DeaggroRadius)) do
			participants[entry.Player] = true
		end
	end

	local function hasLineOfSight(targetPos: Vector3): boolean
		local origin = hrp.Position + Vector3.new(0, 4, 0)
		local direction = targetPos - origin
		losParams.FilterDescendantsInstances = buildWorldExcludeFilter()
		local result = workspace:Raycast(origin, direction, losParams)
		return result == nil
	end

	-- Hitbox autoritativa en servidor usando workspace:GetPartBoundsInBox + OverlapParams
	local function applyBoxHitbox(
		boxCFrame: CFrame,
		boxSize: Vector3,
		damage: number,
		onHitPlayer: ((player: Player, char: Model, pHrp: BasePart, pHum: Humanoid) -> ())?,
		maxFlatRadius: number?,
		radiusCenter: Vector3?,
		isRanged: boolean?
	): { Player }
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model }

		local parts = workspace:GetPartBoundsInBox(boxCFrame, boxSize, params)
		local hitPlayersMap: { [Player]: boolean } = {}
		local hitList: { Player } = {}
		local checkCenter = radiusCenter or boxCFrame.Position

		for _, part in ipairs(parts) do
			local char = part:FindFirstAncestorOfClass("Model")
			if char and char ~= model then
				local player = Players:GetPlayerFromCharacter(char)
				if player and not hitPlayersMap[player] then
					local pHum = char:FindFirstChildOfClass("Humanoid")
					local pHrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
					if pHum and pHrp and pHum.Health > 0 then
						if maxFlatRadius and flatDistance(checkCenter, pHrp.Position) > maxFlatRadius then
							continue
						end
						if char:GetAttribute("Invulnerable") == true then
							continue
						end
						if isRanged == true and char:GetAttribute("RangedImmune") == true then
							hitPlayersMap[player] = true
							participants[player] = true
							local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
							local effectRemote = remotesFolder and remotesFolder:FindFirstChild("AbilityEffect")
							if effectRemote and effectRemote:IsA("RemoteEvent") then
								effectRemote:FireAllClients("AntiMagicNegate", { Position = pHrp.Position })
							end
							continue
						end

						hitPlayersMap[player] = true
						participants[player] = true

						local dodgeChance = (char:GetAttribute("DodgeChance") :: number?) or 0
						if dodgeChance > 0 and math.random() < dodgeChance then
							local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
							local effectRemote = remotesFolder and remotesFolder:FindFirstChild("AbilityEffect")
							if effectRemote and effectRemote:IsA("RemoteEvent") then
								effectRemote:FireAllClients("Dodge", { Position = pHrp.Position })
							end
							continue
						end

						table.insert(hitList, player)
						pHum:TakeDamage(damage)
						if onHitPlayer then
							onHitPlayer(player, char, pHrp, pHum)
						end
					end
				end
			end
		end

		return hitList
	end

	local function applySlowToHumanoid(pHum: Humanoid, slowFactor: number, duration: number)
		local originalSpeed = activeSlows[pHum] or pHum.WalkSpeed
		if not activeSlows[pHum] then
			activeSlows[pHum] = originalSpeed
		end
		local myToken = (slowTokens[pHum] or 0) + 1
		slowTokens[pHum] = myToken
		pHum.WalkSpeed = math.max(2, originalSpeed * (1 - slowFactor))

		task.delay(duration, function()
			if slowTokens[pHum] ~= myToken then
				return
			end
			if pHum.Parent and activeSlows[pHum] then
				pHum.WalkSpeed = activeSlows[pHum]
			end
			activeSlows[pHum] = nil
			slowTokens[pHum] = nil
		end)
	end

	local function enterRecovery(duration: number)
		if destroyed or state == "Dead" then
			return
		end
		state = "Recovery"
		currentPose = "Idle"
		setCoreIntensity(false)
		safeAttackDelay(duration, function()
			if state == "Recovery" then
				state = "Chase"
			end
		end)
	end

	--------------------------------------------------------------------
	-- LOS 4 ATAQUES EXCLUSIVOS DE VAEL
	--------------------------------------------------------------------

	-- ATAQUE 1 — "Dominio del Soberano"
	local function Attack_Domain()
		local cfg = VaelConfig.Attacks.Domain
		local radius = cfg.Radius or 30
		local cdMult = VaelConfig.PhaseModifiers[currentPhase].CooldownMultiplier
		local atkSpeedMult = math.clamp((model:GetAttribute("AttackSpeedMult") :: number?) or 1, 0.4, 2)
		cooldownUntil.Domain = os.clock() + (cfg.Cooldown * cdMult) / atkSpeedMult
		globalLockoutUntil = os.clock() + VaelConfig.Navigation.GlobalAttackLockout

		state = "Telegraph"
		currentPose = "DomainTelegraph"
		humanoid:MoveTo(hrp.Position)
		setCoreIntensity(true)

		local impactTime = workspace:GetServerTimeNow() + cfg.Telegraph
		local centerPos = hrp.Position
		local groundY = getGroundY(centerPos)
		broadcast("AttackTelegraph", {
			AttackId = "Domain",
			Center = centerPos,
			GroundY = groundY,
			Radius = radius,
			TelegraphDuration = cfg.Telegraph,
			ImpactTime = impactTime,
		})

		safeAttackDelay(cfg.Telegraph, function()
			if state == "Dead" or destroyed then
				return
			end
			state = "Attack"
			currentPose = "DomainImpact"

			local boxSize = Vector3.new(radius * 2, 22, radius * 2)
			applyBoxHitbox(CFrame.new(centerPos), boxSize, cfg.Damage, function(_player, _char, pHrp, pHum)
				applySlowToHumanoid(pHum, cfg.SlowFactor or 0.65, cfg.SlowDuration or 1.5)
				pHrp.AssemblyLinearVelocity = Vector3.new(pHrp.AssemblyLinearVelocity.X * 0.25, -45, pHrp.AssemblyLinearVelocity.Z * 0.25)
			end, radius, centerPos)

			broadcast("AttackImpact", {
				AttackId = "Domain",
				Center = centerPos,
				GroundY = groundY,
				Radius = radius,
				ShakeIntensity = cfg.CameraShakeIntensity,
				ShakeDuration = cfg.CameraShakeDuration,
			})

			safeAttackDelay(cfg.ActiveDuration, function()
				enterRecovery(cfg.RecoveryDuration)
			end)
		end)
	end

	-- ATAQUE 2 — "Puño de Masa Absoluta"
	local function Attack_HeavyPunch(targetPos: Vector3)
		local cfg = VaelConfig.Attacks.HeavyPunch
		local boxSize = cfg.BoxSize or Vector3.new(12, 12, 18)
		local forwardOffset = cfg.ForwardOffset or 10
		local cdMult = VaelConfig.PhaseModifiers[currentPhase].CooldownMultiplier
		local atkSpeedMult = math.clamp((model:GetAttribute("AttackSpeedMult") :: number?) or 1, 0.4, 2)
		cooldownUntil.HeavyPunch = os.clock() + (cfg.Cooldown * cdMult) / atkSpeedMult
		globalLockoutUntil = os.clock() + VaelConfig.Navigation.GlobalAttackLockout

		state = "Telegraph"
		currentPose = "PunchWindup"
		humanoid:MoveTo(hrp.Position)
		facePosition(targetPos)
		setCoreIntensity(true)

		local aimCFrame = hrp.CFrame
		local hitboxCFrame = aimCFrame * CFrame.new(0, 0, -forwardOffset)
		local groundY = getGroundY(hitboxCFrame.Position)
		local impactTime = workspace:GetServerTimeNow() + cfg.Telegraph

		broadcast("AttackTelegraph", {
			AttackId = "HeavyPunch",
			HitboxCFrame = hitboxCFrame,
			GroundY = groundY,
			BoxSize = boxSize,
			TelegraphDuration = cfg.Telegraph,
			ImpactTime = impactTime,
		})

		safeAttackDelay(cfg.Telegraph, function()
			if state == "Dead" or destroyed then
				return
			end
			state = "Attack"
			currentPose = "PunchStrike"

			local knockForce = cfg.KnockbackForce or 95
			applyBoxHitbox(hitboxCFrame, boxSize, cfg.Damage, function(_player, _char, pHrp, _pHum)
				local pushDir = flatDirection(hrp.Position, pHrp.Position, aimCFrame.LookVector)
				pHrp.AssemblyLinearVelocity = pushDir * knockForce + Vector3.new(0, 32, 0)
			end)

			broadcast("AttackImpact", {
				AttackId = "HeavyPunch",
				HitboxCFrame = hitboxCFrame,
				GroundY = groundY,
				BoxSize = boxSize,
				ShakeIntensity = cfg.CameraShakeIntensity,
				ShakeDuration = cfg.CameraShakeDuration,
			})

			safeAttackDelay(cfg.ActiveDuration, function()
				enterRecovery(cfg.RecoveryDuration)
			end)
		end)
	end

	-- ATAQUE 3 — "Singularidad Abisal"
	local function Attack_Singularity(targetPos: Vector3)
		local cfg = VaelConfig.Attacks.Singularity
		local radius = cfg.Radius or 14
		local cdMult = VaelConfig.PhaseModifiers[currentPhase].CooldownMultiplier
		local atkSpeedMult = math.clamp((model:GetAttribute("AttackSpeedMult") :: number?) or 1, 0.4, 2)
		cooldownUntil.Singularity = os.clock() + (cfg.Cooldown * cdMult) / atkSpeedMult
		globalLockoutUntil = os.clock() + VaelConfig.Navigation.GlobalAttackLockout

		state = "Telegraph"
		currentPose = "SingularityCast"
		humanoid:MoveTo(hrp.Position)
		facePosition(targetPos)
		setCoreIntensity(true)

		local spawnPos = (hrp.CFrame * CFrame.new(2.2, 2.5, -4.5)).Position
		local destGroundY = getGroundY(targetPos)
		local destination = Vector3.new(targetPos.X, destGroundY + 2.0, targetPos.Z)
		local travelDist = (destination - spawnPos).Magnitude
		local speed = cfg.ProjectileSpeed or 38
		local travelTime = math.clamp(travelDist / speed, 0.35, 1.35)
		local impactTime = workspace:GetServerTimeNow() + cfg.Telegraph + travelTime

		broadcast("AttackTelegraph", {
			AttackId = "Singularity",
			StartPos = spawnPos,
			TargetPos = destination,
			GroundY = destGroundY,
			Radius = radius,
			TelegraphDuration = cfg.Telegraph,
			TravelDuration = travelTime,
			ImpactTime = impactTime,
		})

		safeAttackDelay(cfg.Telegraph, function()
			if state == "Dead" or destroyed then
				return
			end
			state = "Attack"

			safeAttackDelay(travelTime, function()
				if state == "Dead" or destroyed then
					return
				end
				local boxSize = Vector3.new(radius * 2, 20, radius * 2)
				local knockForce = cfg.KnockbackForce or 55
				applyBoxHitbox(CFrame.new(destination), boxSize, cfg.Damage, function(_player, _char, pHrp, _pHum)
					local outDir = flatDirection(destination, pHrp.Position, Vector3.new(0, 0, -1))
					pHrp.AssemblyLinearVelocity = outDir * knockForce + Vector3.new(0, 26, 0)
				end, radius, destination, true)

				broadcast("AttackImpact", {
					AttackId = "Singularity",
					Center = destination,
					GroundY = destGroundY,
					Radius = radius,
					ShakeIntensity = cfg.CameraShakeIntensity,
					ShakeDuration = cfg.CameraShakeDuration,
				})

				enterRecovery(cfg.RecoveryDuration)
			end)
		end)
	end

	-- ATAQUE ESPECIAL — "Juicio del Abismo"
	local function Ultimate_AbyssJudgment()
		local cfg = VaelConfig.Attacks.Ultimate
		local radius = cfg.Radius or 55
		local cdMult = VaelConfig.PhaseModifiers[currentPhase].CooldownMultiplier
		local atkSpeedMult = math.clamp((model:GetAttribute("AttackSpeedMult") :: number?) or 1, 0.4, 2)
		cooldownUntil.Ultimate = os.clock() + (cfg.Cooldown * cdMult) / atkSpeedMult
		ultimateUsesThisPhase += 1
		globalLockoutUntil = os.clock() + cfg.Telegraph + cfg.RecoveryDuration

		state = "Telegraph"
		currentPose = "UltimateCharge"
		humanoid:MoveTo(hrp.Position)
		targetWingOpen = 1.0
		setCoreIntensity(true)

		local centerPos = hrp.Position
		local groundY = getGroundY(centerPos)
		local impactTime = workspace:GetServerTimeNow() + cfg.Telegraph

		broadcast("AttackTelegraph", {
			AttackId = "Ultimate",
			Center = centerPos,
			GroundY = groundY,
			Radius = radius,
			TelegraphDuration = cfg.Telegraph,
			ImpactTime = impactTime,
		})

		safeAttackDelay(cfg.Telegraph, function()
			if state == "Dead" or destroyed then
				return
			end
			state = "Attack"
			currentPose = "UltimateImpact"

			local boxSize = Vector3.new(radius * 2, 32, radius * 2)
			local knockForce = cfg.KnockbackForce or 120
			applyBoxHitbox(CFrame.new(centerPos), boxSize, cfg.Damage, function(_player, _char, pHrp, _pHum)
				local outDir = flatDirection(centerPos, pHrp.Position, Vector3.new(0, 0, -1))
				pHrp.AssemblyLinearVelocity = outDir * knockForce + Vector3.new(0, 44, 0)
			end, radius, centerPos)

			broadcast("AttackImpact", {
				AttackId = "Ultimate",
				Center = centerPos,
				GroundY = groundY,
				Radius = radius,
				ShakeIntensity = cfg.CameraShakeIntensity,
				ShakeDuration = cfg.CameraShakeDuration,
			})

			-- Ventana de recuperación inmóvil de 2 segundos para castigo
			safeAttackDelay(cfg.ActiveDuration, function()
				enterRecovery(cfg.RecoveryDuration)
			end)
		end)
	end

	--------------------------------------------------------------------
	-- TRANSICIONES DE FASE (UNA SOLA VEZ POR FASE)
	--------------------------------------------------------------------
	local function checkPhaseTransitions()
		if state == "Dead" or destroyed then
			return
		end
		if isInvulnerable and humanoid.Health < invulnerableLockedHp and humanoid.Health > 0 then
			humanoid.Health = invulnerableLockedHp
			return
		end

		registerNearbyParticipants()
		local ratio = humanoid.Health / math.max(1, humanoid.MaxHealth)

		if not phase2Triggered and ratio <= VaelConfig.Phase2Health then
			phase2Triggered = true
			currentPhase = 2
			ultimateUsesThisPhase = 0
			applyPhaseVisuals(2)
			broadcast("PhaseChanged", {
				NewPhase = 2,
				Title = VaelConfig.PhaseTitles[2],
			})
		end

		if not phase3Triggered and ratio <= VaelConfig.Phase3Health then
			phase3Triggered = true
			currentPhase = 3
			ultimateUsesThisPhase = 0
			cancelAttackThreads()
			state = "PhaseTransition"
			currentPose = "Phase3Awaken"
			humanoid:MoveTo(hrp.Position)
			setInvulnerable(true)
			applyPhaseVisuals(3)
			broadcast("PhaseChanged", {
				NewPhase = 3,
				Title = VaelConfig.PhaseTitles[3],
			})

			safeDelay(1.1, function()
				setInvulnerable(false)
				if state == "PhaseTransition" then
					state = "Chase"
					currentPose = "Idle"
				end
			end)
		end
	end

	table.insert(connections, humanoid.HealthChanged:Connect(function()
		checkPhaseTransitions()
	end))

	--------------------------------------------------------------------
	-- LIMPIEZA DETERMINISTA AL MORIR
	--------------------------------------------------------------------
	local function cleanupAndDestroy()
		if destroyed then
			return
		end
		destroyed = true
		state = "Dead"
		setInvulnerable(false)
		cancelAttackThreads()

		for _, t in ipairs(activeThreads) do
			pcall(task.cancel, t)
		end
		table.clear(activeThreads)

		for _, conn in ipairs(connections) do
			conn:Disconnect()
		end
		table.clear(connections)

		for pHum, origSpeed in pairs(activeSlows) do
			if pHum.Parent then
				pHum.WalkSpeed = origSpeed
			end
		end
		table.clear(activeSlows)
		table.clear(slowTokens)

		for _, inst in ipairs(activeTempInstances) do
			if inst.Parent then
				inst:Destroy()
			end
		end
		table.clear(activeTempInstances)

		if model.Parent then
			model:Destroy()
		end
	end

	table.insert(connections, model.AncestryChanged:Connect(function(_, parent)
		if not parent and not destroyed then
			cleanupAndDestroy()
		end
	end))

	table.insert(connections, humanoid.Died:Connect(function()
		if state == "Dead" then
			return
		end
		state = "Dead"
		currentPose = "Dead"
		setInvulnerable(false)
		cancelAttackThreads()
		humanoid:MoveTo(hrp.Position)
		registerNearbyParticipants()

		-- Entregar recompensas una sola vez por jugador participante
		for player, _ in pairs(participants) do
			if player.Parent and options.OnPlayerReward then
				options.OnPlayerReward(player, VaelConfig.Rewards)
			end
		end
		table.clear(participants)

		broadcast("BossDied", {})

		if options.OnDied then
			options.OnDied(model)
		end

		local cleanupThread = task.delay(VaelConfig.Visuals.DeathCleanupDelay, cleanupAndDestroy)
		table.insert(activeThreads, cleanupThread)
	end))

	--------------------------------------------------------------------
	-- LOOP PRINCIPAL: IA + NAVEGACIÓN HÍBRIDA + ANIMACIÓN PROCEDURAL
	--------------------------------------------------------------------
	local function updateProceduralRig(dt: number, now: number)
		wingOpenAmount += (targetWingOpen - wingOpenAmount) * math.min(1, dt * 3.5)

		local breath = math.sin(now * 1.8) * 0.04
		local lShoulderOffset = CFrame.new()
		local rShoulderOffset = CFrame.new()
		local rootOffset = CFrame.new(0, breath, 0)

		if currentPose == "DomainTelegraph" then
			rShoulderOffset = CFrame.Angles(math.rad(135), 0, math.rad(18))
			lShoulderOffset = CFrame.Angles(math.rad(15), 0, math.rad(-10))
		elseif currentPose == "DomainImpact" then
			rShoulderOffset = CFrame.Angles(math.rad(-25), 0, math.rad(10))
			rootOffset = CFrame.new(0, -0.35, 0)
		elseif currentPose == "PunchWindup" then
			rShoulderOffset = CFrame.Angles(math.rad(-45), math.rad(-25), math.rad(25))
			rootOffset = CFrame.Angles(0, math.rad(-25), 0)
		elseif currentPose == "PunchStrike" then
			rShoulderOffset = CFrame.Angles(math.rad(95), 0, math.rad(-10))
			rootOffset = CFrame.Angles(0, math.rad(28), 0)
		elseif currentPose == "SingularityCast" then
			rShoulderOffset = CFrame.Angles(math.rad(82), 0, math.rad(12))
		elseif currentPose == "UltimateCharge" or currentPose == "Phase3Awaken" then
			lShoulderOffset = CFrame.Angles(math.rad(145), 0, math.rad(-24))
			rShoulderOffset = CFrame.Angles(math.rad(145), 0, math.rad(24))
			rootOffset = CFrame.new(0, 0.55 + math.sin(now * 6) * 0.08, 0)
		elseif currentPose == "UltimateImpact" then
			lShoulderOffset = CFrame.Angles(math.rad(-30), 0, math.rad(-40))
			rShoulderOffset = CFrame.Angles(math.rad(-30), 0, math.rad(40))
		end

		local poseAlpha = math.min(1, dt * 10)
		rig.RootJoint.C0 = rig.RootJoint.C0:Lerp(rig.BaseC0[rig.RootJoint] * rootOffset, poseAlpha)
		rig.LeftShoulder.C0 = rig.LeftShoulder.C0:Lerp(rig.BaseC0[rig.LeftShoulder] * lShoulderOffset, poseAlpha)
		rig.RightShoulder.C0 = rig.RightShoulder.C0:Lerp(rig.BaseC0[rig.RightShoulder] * rShoulderOffset, poseAlpha)
		rig.LeftWingMotor.C0 = rig.LeftWingMotor.C0:Lerp(
			rig.BaseC0[rig.LeftWingMotor] * CFrame.Angles(0, -wingOpenAmount * 0.65, -wingOpenAmount * 0.25),
			poseAlpha
		)
		rig.RightWingMotor.C0 = rig.RightWingMotor.C0:Lerp(
			rig.BaseC0[rig.RightWingMotor] * CFrame.Angles(0, wingOpenAmount * 0.65, wingOpenAmount * 0.25),
			poseAlpha
		)
	end

	local function selectAndRunAttack(targetHrp: BasePart, dist: number): boolean
		local now = os.clock()
		if now < globalLockoutUntil then
			return false
		end

		-- Prioridad: Ataque Especial en Fase 3 si está disponible
		if currentPhase >= VaelConfig.Attacks.Ultimate.UnlockPhase
			and ultimateUsesThisPhase < (VaelConfig.Attacks.Ultimate.MaxUsesPerPhase or 1)
			and now >= cooldownUntil.Ultimate
			and dist <= VaelConfig.Attacks.Ultimate.TriggerRange
		then
			Ultimate_AbyssJudgment()
			return true
		end

		if currentPhase >= VaelConfig.Attacks.Singularity.UnlockPhase
			and now >= cooldownUntil.Singularity
			and dist <= VaelConfig.Attacks.Singularity.TriggerRange
			and dist >= 18
		then
			Attack_Singularity(targetHrp.Position)
			return true
		end

		if now >= cooldownUntil.HeavyPunch and dist <= VaelConfig.Attacks.HeavyPunch.TriggerRange then
			Attack_HeavyPunch(targetHrp.Position)
			return true
		end

		if now >= cooldownUntil.Domain and dist <= VaelConfig.Attacks.Domain.TriggerRange then
			Attack_Domain()
			return true
		end

		return false
	end

	table.insert(connections, RunService.Heartbeat:Connect(function(dt: number)
		if destroyed or state == "Dead" then
			return
		end

		local now = os.clock()
		updateProceduralRig(dt, now)

		if state == "Telegraph" or state == "Attack" or state == "Recovery" or state == "PhaseTransition" then
			return
		end

		local displacedUntil = (model:GetAttribute("DisplacedUntil") :: number?) or 0
		if now < displacedUntil then
			return
		end

		local nearby = getAlivePlayersInRadius(hrp.Position, VaelConfig.DeaggroRadius)
		if #nearby == 0 then
			if state ~= "Idle" then
				state = "Idle"
				humanoid:MoveTo(hrp.Position)
				broadcast("StateChanged", { State = "Idle" })
			end
			return
		end

		registerNearbyParticipants()

		if state == "Idle" then
			if nearby[1].Distance <= VaelConfig.AggroRadius then
				state = "Chase"
				broadcast("BossEngaged", { Title = VaelConfig.PhaseTitles[currentPhase] })
			else
				return
			end
		end

		-- Chase: persecución lenta e imponente respetando StatusEffects
		local targetEntry = nearby[1]
		local targetHrp = targetEntry.HRP
		local dist = targetEntry.Distance

		local phaseSpeedMult = VaelConfig.PhaseModifiers[currentPhase].WalkSpeedMultiplier
		local statusSpeedMult = math.clamp((model:GetAttribute("SpeedMult") :: number?) or 1, 0.25, 2)
		humanoid.WalkSpeed = VaelConfig.WalkSpeed * phaseSpeedMult * statusSpeedMult

		facePosition(targetHrp.Position)

		if selectAndRunAttack(targetHrp, dist) then
			return
		end

		if hasLineOfSight(targetHrp.Position) then
			humanoid:MoveTo(targetHrp.Position)
		else
			if now >= nextPathTime and not computingPath then
				nextPathTime = now + VaelConfig.Navigation.PathRecalculateInterval
				computingPath = true
				local startPos = hrp.Position
				local goalPos = targetHrp.Position
				task.spawn(function()
					local path = PathfindingService:CreatePath({
						AgentRadius = VaelConfig.Navigation.PathAgentRadius,
						AgentHeight = VaelConfig.Navigation.PathAgentHeight,
						AgentCanJump = false,
					})
					local ok = pcall(function()
						path:ComputeAsync(startPos, goalPos)
					end)
					if not destroyed and state ~= "Dead" then
						if ok and path.Status == Enum.PathStatus.Success then
							currentWaypoints = path:GetWaypoints()
							waypointIndex = 2
						else
							currentWaypoints = {}
						end
					end
					computingPath = false
				end)
			end

			if #currentWaypoints > 0 and waypointIndex <= #currentWaypoints then
				local wp = currentWaypoints[waypointIndex]
				humanoid:MoveTo(wp.Position)
				if flatDistance(hrp.Position, wp.Position) <= VaelConfig.Navigation.WaypointReachedDistance then
					waypointIndex += 1
				end
			else
				humanoid:MoveTo(targetHrp.Position)
			end
		end
	end))

	broadcast("BossSpawned", { Title = VaelConfig.PhaseTitles[1] })

	return {
		Model = model,
		Humanoid = humanoid,
		GetState = function()
			return state
		end,
		GetPhase = function()
			return currentPhase
		end,
		Destroy = cleanupAndDestroy,
	}
end

return VaelController
