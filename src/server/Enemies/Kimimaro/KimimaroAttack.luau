--!strict
-- Resolución autoritativa de los cuatro ataques de Kimimaro.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local config = require(ReplicatedStorage.Shared.Configs.KimimaroConfig)
local arena = require(ReplicatedStorage.Shared.ArenaMath)
local combat = require(script.Parent.Parent.Parent.Services.Combat.CombatUtil)

local KimimaroAttack = {}

local function isCasterValid(caster: Model, root: BasePart, humanoid: Humanoid, started: number): boolean
	if not caster:IsDescendantOf(workspace) or humanoid.Health <= 0 or not root:IsDescendantOf(caster) then
		return false
	end
	if caster:GetAttribute("KimimaroPhase2") ~= true and humanoid.MaxHealth > 0
		and humanoid.Health <= humanoid.MaxHealth * config.Phase2HealthThreshold then
		return false
	end
	local stunnedUntil = caster:GetAttribute("StunnedUntil")
	if typeof(stunnedUntil) == "number" and stunnedUntil > started then
		return false
	end
	local displacedUntil = caster:GetAttribute("DisplacedUntil")
	if typeof(displacedUntil) == "number" and displacedUntil > started then
		return false
	end
	return true
end

type ArenaBounds = config.ArenaBounds

function KimimaroAttack.ResolveArenaBounds(injected: ArenaBounds?): ArenaBounds
	local fallback = config.ArenaBounds
	local bounds: ArenaBounds = table.clone(injected or combat.GetArenaBounds())
	bounds.FloorY = bounds.FloorY or (if not injected and bounds.Center == fallback.Center
		then fallback.FloorY else bounds.Center.Y - config.ZoneCenterHeight)
	if bounds.Shape == "Rect" then
		bounds.HalfSizeX = bounds.HalfSizeX or fallback.Radius
		bounds.HalfSizeZ = bounds.HalfSizeZ or fallback.Radius
	else
		bounds.Radius = bounds.Radius or fallback.Radius
	end
	return bounds
end

-- Un reloj absoluto evita acumular el exceso de cada task.wait entre marcadores.
local function waitUntil(deadline: number, valid: () -> boolean, step: ((number) -> ())?): boolean
	while valid() do
		local remaining = deadline - os.clock()
		if remaining <= 0 then return true end
		local dt = math.min(0.04, remaining)
		if step then step(dt) end
		task.wait(dt)
	end
	return false
end

-- Las últimas balas y zonas pueden sobrevivir a la liberación del movimiento.
-- Cada lanzamiento mantiene su propio cierre y solo avisa una vez.
local function castGuard(caster: Model, root: BasePart, humanoid: Humanoid, started: number,
	onCancel: (() -> ())?): () -> boolean
	local phase = caster:GetAttribute("KimimaroPhase2") == true
	local cancelled = false
	return function()
		if cancelled then return false end
		if isCasterValid(caster, root, humanoid, started)
			and (caster:GetAttribute("KimimaroPhase2") == true) == phase then
			return true
		end
		cancelled = true
		if onCancel then onCancel() end
		return false
	end
end

local function flatUnit(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 1e-4 then
		return Vector3.new(0, 0, -1)
	end
	return f.Unit
end

local function applyKnockback(targetRoot: BasePart, dir: Vector3, strength: number)
	if strength <= 0 then
		return
	end
	local push = flatUnit(dir) * strength + Vector3.new(0, strength * 0.16, 0)
	targetRoot.AssemblyLinearVelocity = push
end

local function iterateTargets(callback: (Model, BasePart, Humanoid) -> ())
	local function check(model: Model)
		local part = model:FindFirstChild("HumanoidRootPart")
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not part or not part:IsA("BasePart") or not hum or hum.Health <= 0 then
			return
		end
		callback(model, part, hum)
	end

	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and character:IsDescendantOf(workspace) then
			check(character)
		end
	end

	local allies = workspace:FindFirstChild("ActiveAllies")
	if allies then
		for _, ally in allies:GetChildren() do
			if ally:IsA("Model") and not Players:GetPlayerFromCharacter(ally) then
				check(ally)
			end
		end
	end
end

local function findNearestTarget(origin: Vector3, preferred: BasePart?): BasePart?
	if preferred and preferred:IsDescendantOf(workspace) then
		local pModel = preferred.Parent
		local pHum = if pModel then pModel:FindFirstChildOfClass("Humanoid") else nil
		if pHum and pHum.Health > 0 then
			return preferred
		end
	end
	local bestPart: BasePart? = nil
	local bestDist = math.huge
	iterateTargets(function(_, part, _)
		local flat = (part.Position - origin) * Vector3.new(1, 0, 1)
		local d = flat.Magnitude
		if d < bestDist then
			bestDist = d
			bestPart = part
		end
	end)
	return bestPart
end

-- Proyecta ligeramente la posición futura de un objetivo en movimiento (acotada a 32 studs/s).
local function predictPosition(target: BasePart, leadSec: number): Vector3
	local v = target.AssemblyLinearVelocity
	local flatVel = Vector3.new(v.X, 0, v.Z)
	if flatVel.Magnitude > 32 then
		flatVel = flatVel.Unit * 32
	end
	return target.Position + flatVel * leadSec
end

-- Re-orienta hacia el punto predicho y da un paso marcial corto manteniendo distancia mínima.
-- Si no hay objetivo o escapó más allá de `maxTrackDist`, conserva la dirección actual sin cancelar el ataque.
local function stepTowardPredicted(
	root: BasePart,
	preferredTarget: BasePart?,
	stepDist: number,
	maxTrackDist: number,
	stopDist: number,
	leadSec: number
): Vector3
	local target = findNearestTarget(root.Position, preferredTarget)
	if not target then
		return flatUnit(root.CFrame.LookVector)
	end
	local realDelta = (target.Position - root.Position) * Vector3.new(1, 0, 1)
	if realDelta.Magnitude > maxTrackDist then
		return flatUnit(root.CFrame.LookVector)
	end
	local aimPos = predictPosition(target, leadSec)
	local delta = (aimPos - root.Position) * Vector3.new(1, 0, 1)
	local dist = delta.Magnitude
	local dir = if dist > 0.05 then delta.Unit else flatUnit(root.CFrame.LookVector)
	local nextPos = root.Position
	if dist > stopDist and stepDist > 0 then
		local advance = math.min(stepDist, dist - (stopDist - 0.3))
		local candidate = Vector3.new(
			root.Position.X + dir.X * advance,
			root.Position.Y,
			root.Position.Z + dir.Z * advance
		)
		if combat.IsInsideArena(candidate, 20) then
			nextPos = candidate
		end
	end
	root.CFrame = CFrame.lookAlong(nextPos, dir)
	return dir
end

-- Avanza continuamente hacia el objetivo predicho mientras espera el siguiente marker de golpe.
-- Solo retorna `nil` si Kimimaro muere, es aturdido o desplazado; alejarse nunca cancela la animación ni el audio.
local function pursueWait(
	caster: Model,
	root: BasePart,
	humanoid: Humanoid,
	preferredTarget: BasePart?,
	started: number,
	marker: number,
	speed: number,
	chaseRate: number,
	stopDist: number,
	maxTrackDist: number,
	leadSec: number
): Vector3?
	local lastDir = flatUnit(root.CFrame.LookVector)
	local ready = waitUntil(started + marker / speed, function()
		return isCasterValid(caster, root, humanoid, started)
	end, function(dt)
		lastDir = stepTowardPredicted(root, preferredTarget, chaseRate * dt, maxTrackDist, stopDist, leadSec)
	end)
	if not ready then return nil end
	return lastDir
end

-- Resuelve un golpe con tabla `hitTargets` propia para garantizar máximo 1 daño por golpe y por jugador.
function KimimaroAttack.ResolveHit(
	caster: Model,
	root: BasePart,
	humanoid: Humanoid,
	forward: Vector3,
	baseDamage: number,
	started: number,
	radius: number,
	arcDeg: number,
	damageMultiplier: number,
	knockback: number,
	maxRange: number?
): boolean
	if not isCasterValid(caster, root, humanoid, started) then
		return false
	end
	local facing = flatUnit(forward)
	local clampedRadius = math.min(radius, maxRange or config.WillowDanceRange)
	local fullCircle = arcDeg >= 359
	local minDot = math.cos(math.rad(arcDeg * 0.5))
	local dmg = math.max(1, math.round(baseDamage * damageMultiplier))
	local hitTargets: { [Humanoid]: boolean } = {}
	local landed = false

	iterateTargets(function(_, targetRoot, targetHum)
		if hitTargets[targetHum] then
			return
		end
		local offset = targetRoot.Position - root.Position
		if math.abs(offset.Y) > config.MaxVerticalDiff then
			return
		end
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local dist = flat.Magnitude
		if dist > clampedRadius or not combat.IsInsideArena(targetRoot.Position, 20) then
			return
		end
		if not fullCircle and dist > 1.0 and flat.Unit:Dot(facing) < minDot then
			return
		end
		hitTargets[targetHum] = true
		if combat.ApplyEnemyDamage(targetHum, dmg, "Physical") then
			applyKnockback(targetRoot, if dist > 0.1 then flat else facing, knockback)
			landed = true
		end
	end)

	return landed
end

function KimimaroAttack.ResolveRightThrust(
	caster: Model, root: BasePart, humanoid: Humanoid, forward: Vector3, baseDamage: number, started: number
): boolean
	return KimimaroAttack.ResolveHit(
		caster, root, humanoid, forward, baseDamage, started,
		config.Hit1Radius, config.Hit1ArcDeg, config.Hit1DamageMultiplier, config.Hit1Knockback
	)
end

function KimimaroAttack.ResolveLeftCrossSlash(
	caster: Model, root: BasePart, humanoid: Humanoid, forward: Vector3, baseDamage: number, started: number
): boolean
	return KimimaroAttack.ResolveHit(
		caster, root, humanoid, forward, baseDamage, started,
		config.Hit2Radius, config.Hit2ArcDeg, config.Hit2DamageMultiplier, config.Hit2Knockback
	)
end

function KimimaroAttack.ResolveSpinStrike(
	caster: Model, root: BasePart, humanoid: Humanoid, forward: Vector3, baseDamage: number, started: number
): boolean
	return KimimaroAttack.ResolveHit(
		caster, root, humanoid, forward, baseDamage, started,
		config.Hit3Radius, config.Hit3ArcDeg, config.Hit3DamageMultiplier, config.Hit3Knockback
	)
end

function KimimaroAttack.ResolveFullSpin(
	caster: Model, root: BasePart, humanoid: Humanoid, forward: Vector3, baseDamage: number, started: number
): boolean
	return KimimaroAttack.ResolveHit(
		caster, root, humanoid, forward, baseDamage, started,
		config.Hit4Radius, config.Hit4ArcDeg, config.Hit4DamageMultiplier, config.Hit4Knockback
	)
end

function KimimaroAttack.ResolveCamelliaThrust(
	caster: Model, root: BasePart, humanoid: Humanoid, forward: Vector3, baseDamage: number, started: number
): boolean
	return KimimaroAttack.ResolveHit(
		caster, root, humanoid, forward, baseDamage, started,
		config.CamelliaThrustRadius, config.CamelliaThrustArcDeg, config.CamelliaThrustDamageMultiplier, config.CamelliaThrustKnockback,
		config.CamelliaThrustRadius
	)
end

function KimimaroAttack.ResolveCamelliaCrescent(
	caster: Model, root: BasePart, humanoid: Humanoid, forward: Vector3, baseDamage: number, started: number
): boolean
	return KimimaroAttack.ResolveHit(
		caster, root, humanoid, forward, baseDamage, started,
		config.CamelliaCrescentRadius, config.CamelliaCrescentArcDeg, config.CamelliaCrescentDamageMultiplier, config.CamelliaCrescentKnockback,
		config.CamelliaCrescentRadius
	)
end

-- Ejecuta la secuencia completa de "Danza del Sauce" v2 respetando `WillowDanceSpeed`.
-- Si el jugador escapa más lejos de `ComboMaxTrackDistance` o Kimimaro muere/es aturdido,
-- cancela limpiamente el combo y dispara `onCancel`.
function KimimaroAttack.ExecuteWillowDance(
	caster: Model,
	root: BasePart,
	humanoid: Humanoid,
	forward: Vector3,
	baseDamage: number,
	started: number,
	speedOverride: number?,
	onCancel: (() -> ())?,
	targetRoot: BasePart?
): boolean
	local speed = math.clamp(speedOverride or config.WillowDanceSpeed, 0.25, 3.0)
	local dir = flatUnit(forward)
	local trackDist = config.ComboMaxTrackDistance
	caster:SetAttribute("KimimaroCastClip", "WillowDance")
	caster:SetAttribute("KimimaroAttackSpeed", speed)
	caster:SetAttribute("KimimaroVulnerableUntil", 0)
	humanoid.WalkSpeed = 0
	humanoid:MoveTo(root.Position)

	local function cancel(): boolean
		if caster.Parent then
			caster:SetAttribute("KimimaroVulnerableUntil", 0)
		end
		if onCancel then
			onCancel()
		end
		return false
	end

	local function waitStep(marker: number): boolean
		return waitUntil(started + marker / speed, function()
			return isCasterValid(caster, root, humanoid, started)
		end)
	end

	-- Fase 1 (F0..F15): Aviso + extracción de huesos avanzando agresivamente hacia el objetivo.
	local dir1 = pursueWait(caster, root, humanoid, targetRoot, started, config.Hit1Time, speed, 22, 3.5, trackDist, 0.14)
	if not dir1 then
		return cancel()
	end
	dir = dir1
	KimimaroAttack.ResolveRightThrust(caster, root, humanoid, dir, baseDamage, started)

	-- Fase 3 (F28): Corte cruzado izquierdo con persecución continua.
	local dir2 = pursueWait(caster, root, humanoid, targetRoot, started, config.Hit2Time, speed, 18, 3.4, trackDist, 0.12)
	if not dir2 then
		return cancel()
	end
	dir = dir2
	KimimaroAttack.ResolveLeftCrossSlash(caster, root, humanoid, dir, baseDamage, started)

	-- Fase 4 (F43): Golpe girando siguiendo la trayectoria.
	local dir3 = pursueWait(caster, root, humanoid, targetRoot, started, config.Hit3Time, speed, 18, 3.4, trackDist, 0.12)
	if not dir3 then
		return cancel()
	end
	dir = dir3
	KimimaroAttack.ResolveSpinStrike(caster, root, humanoid, dir, baseDamage, started)

	-- Fase 5 (F56): Giro completo 360°.
	local dir4 = pursueWait(caster, root, humanoid, targetRoot, started, config.Hit4Time, speed, 18, 3.4, trackDist, 0.12)
	if not dir4 then
		return cancel()
	end
	dir = dir4
	KimimaroAttack.ResolveFullSpin(caster, root, humanoid, dir, baseDamage, started)

	-- Salida inmediata tras concluir el giro 360° (F66) para correr o encadenar otro ataque sin pausa muerta.
	if not waitStep(config.WillowReleaseTime) then
		return cancel()
	end
	if caster.Parent then
		caster:SetAttribute("KimimaroVulnerableUntil", 0)
	end
	return true
end

-- Ejecuta la secuencia completa de "Danza de la Camelia" (Tsubaki no Mai):
-- extracción del hombro -> desenvaine -> embestida + estocada perforante -> corte en media luna -> pausa vulnerable.
function KimimaroAttack.ExecuteCamelliaDance(
	caster: Model,
	root: BasePart,
	humanoid: Humanoid,
	forward: Vector3,
	baseDamage: number,
	started: number,
	speedOverride: number?,
	onCancel: (() -> ())?,
	targetRoot: BasePart?
): boolean
	local speed = math.clamp(speedOverride or config.CamelliaDanceSpeed, 0.25, 3.0)
	local dir = flatUnit(forward)
	local trackDist = config.CamelliaMaxTrackDistance
	caster:SetAttribute("KimimaroCastClip", "CamelliaDance")
	caster:SetAttribute("KimimaroAttackSpeed", speed)
	caster:SetAttribute("KimimaroVulnerableUntil", 0)

	local function cancel(): boolean
		if caster.Parent then
			caster:SetAttribute("KimimaroVulnerableUntil", 0)
		end
		if onCancel then
			onCancel()
		end
		return false
	end

	local function waitStep(marker: number): boolean
		return waitUntil(started + marker / speed, function()
			return isCasterValid(caster, root, humanoid, started)
		end)
	end

	-- Fase 1 y 2 (F0..F36): corre/avanza hacia el objetivo mientras saca la espada del hombro.
	-- Si el jugador escapa más lejos de `trackDist`, detiene el avance pero completa el ataque naturalmente.
	humanoid.WalkSpeed = config.WalkSpeed * 0.96
	local drawEnd = started + config.CamelliaSwordDrawnTime / speed
	while os.clock() < drawEnd do
		if not isCasterValid(caster, root, humanoid, started) then
			return cancel()
		end
		local tgt = findNearestTarget(root.Position, targetRoot)
		if tgt then
			local flatDelta = (tgt.Position - root.Position) * Vector3.new(1, 0, 1)
			if flatDelta.Magnitude <= trackDist then
				local leadPos = predictPosition(tgt, 0.22)
				if combat.IsInsideArena(leadPos, 20) then
					humanoid:MoveTo(leadPos)
				else
					humanoid:MoveTo(tgt.Position)
				end
			else
				humanoid:MoveTo(root.Position)
			end
		else
			humanoid:MoveTo(root.Position)
		end
		task.wait(math.clamp(drawEnd - os.clock(), 0, 0.06))
	end

	-- Fase 3 (F36..F48): embestida/lunge progresiva hasta cubrir CamelliaLungeDistance antes de la estocada.
	humanoid.WalkSpeed = 0
	humanoid:MoveTo(root.Position)
	local lungeSpan = config.CamelliaThrustTime - config.CamelliaSwordDrawnTime
	local lungeRate = config.CamelliaLungeDistance / math.max(0.08, lungeSpan / speed)
	local thrustDir = pursueWait(caster, root, humanoid, targetRoot, started, config.CamelliaThrustTime, speed, lungeRate, 3.6, trackDist, 0.14)
	if not thrustDir then
		return cancel()
	end
	dir = thrustDir
	KimimaroAttack.ResolveCamelliaThrust(caster, root, humanoid, dir, baseDamage, started)

	-- Fase 4 (F48..F72): preparación baja cruzada (F64) y gran corte media luna (F72) persiguiendo al objetivo.
	local windupDir = pursueWait(
		caster, root, humanoid, targetRoot, started,
		config.CamelliaCrescentWindupTime, speed, 17, 3.5, trackDist, 0.10
	)
	if not windupDir then
		return cancel()
	end
	dir = windupDir

	local crescentDir = pursueWait(
		caster, root, humanoid, targetRoot, started,
		config.CamelliaCrescentTime, speed, 14, 3.5, trackDist, 0.10
	)
	if not crescentDir then
		return cancel()
	end
	dir = crescentDir
	KimimaroAttack.ResolveCamelliaCrescent(caster, root, humanoid, dir, baseDamage, started)

	-- Salida inmediata al retraer la espada (F84) sin congelarlo hasta F96.
	if not waitStep(config.CamelliaReleaseTime) then
		return cancel()
	end
	if caster.Parent then
		caster:SetAttribute("KimimaroVulnerableUntil", 0)
	end
	return true
end

-- Rota un vector horizontal (XZ) alrededor del eje Y según `angleDeg`.
local function rotateDirXZ(forward: Vector3, angleDeg: number): Vector3
	local f = flatUnit(forward)
	local rad = math.rad(angleDeg)
	local c = math.cos(rad)
	local s = math.sin(rad)
	return Vector3.new(f.X * c - f.Z * s, 0, f.X * s + f.Z * c).Unit
end

-- Cada dirección del abanico termina en su propio borde. La boca tampoco cruza la pared.
function KimimaroAttack.PlanTenFingerVolley(origin: Vector3, forward: Vector3, angles: {number},
	bounds: ArenaBounds): (Vector3?, {number})
	local flat = Vector3.new(forward.X, 0, forward.Z)
	if not (flat.Magnitude > 1e-4 and flat.Magnitude < math.huge) or not arena.Inside(bounds, origin) then
		return nil, {}
	end
	local facing = flat.Unit
	local muzzle = origin + facing * arena.Distance(bounds, origin, facing, config.TenFingerMuzzleOffset)
	local distances = {}
	for i, angle in angles do
		distances[i] = arena.Distance(bounds, muzzle, rotateDirXZ(facing, angle), config.TenFingerRange)
	end
	return muzzle, distances
end

-- Barrido continuo hasta el último tramo. Cada bala consume el primer contacto
-- válido y las cinco comparten el registro de humanoides de esta ráfaga.
local function fireVolley(muzzle: Vector3, facing: Vector3, angles: {number}, distances: {number},
	bounds: ArenaBounds, damage: number, knockback: number, valid: () -> boolean)
	local hitTargets: {[Humanoid]: boolean} = {}
	local bullets: {{Dir: Vector3, Limit: number}} = {}
	for i, angle in angles do
		if distances[i] > 0 then
			table.insert(bullets, {Dir = rotateDirXZ(facing, angle), Limit = distances[i]})
		end
	end
	task.spawn(function()
		local traveled = 0
		while #bullets > 0 do
			local dt = RunService.Heartbeat:Wait()
			if not valid() then return end
			local nextDistance = traveled + config.TenFingerBulletSpeed * dt
			for i = #bullets, 1, -1 do
				local bullet = bullets[i]
				local finish = math.min(nextDistance, bullet.Limit)
				local nearest = math.huge
				local victim: Humanoid? = nil
				local part: BasePart? = nil
				iterateTargets(function(_, targetRoot, hum)
					if hitTargets[hum] or not arena.Inside(bounds, targetRoot.Position) then return end
					local d = targetRoot.Position - muzzle
					if math.abs(d.Y) > config.MaxVerticalDiff then return end
					local along = d:Dot(bullet.Dir)
					local lateral = d.X * bullet.Dir.Z - d.Z * bullet.Dir.X
					local reach = config.TenFingerBulletHitRadius ^ 2 - lateral ^ 2
					if reach < 0 then return end
					local half = math.sqrt(reach)
					local contact = math.max(traveled, along - half)
					if along + half >= traveled and contact <= finish and contact < nearest then
						nearest, victim, part = contact, hum, targetRoot
					end
				end)
				if victim and part then
					if not valid() then return end
					hitTargets[victim] = true
					if combat.ApplyEnemyDamage(victim, damage, "Physical") then
						applyKnockback(part, bullet.Dir, knockback)
					end
				end
				if victim or finish >= bullet.Limit then table.remove(bullets, i) end
			end
			traveled = nextDistance
		end
	end)
end

-- Entrada directa conservada para disparar una ráfaga aislada.
function KimimaroAttack.FireTenFingerVolley(
	caster: Model, root: BasePart, humanoid: Humanoid, forward: Vector3, baseDamage: number,
	started: number, angles: {number}, multiplier: number, knockback: number, injected: ArenaBounds?
)
	local bounds = KimimaroAttack.ResolveArenaBounds(injected)
	local valid = castGuard(caster, root, humanoid, started, nil)
	local muzzle, distances = KimimaroAttack.PlanTenFingerVolley(root.Position, forward, angles, bounds)
	if muzzle and valid() then
		fireVolley(muzzle, flatUnit(forward), angles, distances, bounds,
			math.max(1, math.round(baseDamage * multiplier)), knockback, valid)
	end
end

function KimimaroAttack.ExecuteTenFingerBullets(
	caster: Model, root: BasePart, humanoid: Humanoid, forward: Vector3, baseDamage: number,
	started: number, speedOverride: number?, onCancel: (() -> ())?, targetRoot: BasePart?,
	injected: ArenaBounds?, onLock: ((number, CFrame, {number}, number) -> ())?
): boolean
	local speed = math.clamp(speedOverride or config.TenFingerSpeed, 0.25, 3)
	local bounds = KimimaroAttack.ResolveArenaBounds(injected)
	local valid = castGuard(caster, root, humanoid, started, onCancel)
	local dir = flatUnit(forward)
	root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
	humanoid.WalkSpeed = 0
	humanoid:MoveTo(root.Position)

	local function volley(index: number, lock: number, fire: number, angles: {number}, mult: number, knockback: number): boolean
		if not waitUntil(started + lock / speed, valid, function()
			dir = stepTowardPredicted(root, targetRoot, 0, config.TenFingerMaxTrackDistance, 0, if index == 1 then 0.16 else 0.14)
		end) then return false end
		local muzzle, distances = KimimaroAttack.PlanTenFingerVolley(root.Position, dir, angles, bounds)
		if muzzle and onLock then onLock(index, CFrame.lookAlong(muzzle, dir), distances, fire / speed) end
		if not waitUntil(started + fire / speed, valid) then return false end
		if muzzle then
			fireVolley(muzzle, dir, angles, distances, bounds, math.max(1, math.round(baseDamage * mult)), knockback, valid)
		end
		return true
	end

	return volley(1, config.TenFingerVolley1LockTime, config.TenFingerVolley1Time,
			config.TenFingerVolley1Angles, config.TenFingerVolley1DamageMultiplier, config.TenFingerVolley1Knockback)
		and volley(2, config.TenFingerVolley2LockTime, config.TenFingerVolley2Time,
			config.TenFingerVolley2Angles, config.TenFingerVolley2DamageMultiplier, config.TenFingerVolley2Knockback)
		and volley(3, config.TenFingerVolley3LockTime, config.TenFingerVolley3Time,
			config.TenFingerVolley3Angles, config.TenFingerVolley3DamageMultiplier, config.TenFingerVolley3Knockback)
		and waitUntil(started + config.TenFingerReleaseTime / speed, valid)
end

-- Aplica daño de una erupción del Bosque de Huesos en `center` respetando `BrackenMaxHitsPerPlayer`.
local function applyBrackenDamageAt(
	center: Vector3,
	radius: number,
	baseDamage: number,
	mult: number,
	hitCounts: { [Humanoid]: number },
	waveHits: { [Humanoid]: boolean },
	bounds: ArenaBounds,
	valid: () -> boolean,
	innerRadius: number?
): boolean
	local dmg = math.max(1, math.round(baseDamage * mult))
	local knockback = config.BrackenKnockback
	local maxHits = config.BrackenMaxHitsPerPlayer
	local landed = false

	iterateTargets(function(_, targetRoot, targetHum)
		if not valid() or waveHits[targetHum] or (hitCounts[targetHum] or 0) >= maxHits then
			return
		end
		if math.abs(targetRoot.Position.Y - center.Y) > config.MaxVerticalDiff + 3.0 then
			return
		end
		local flat = Vector3.new(targetRoot.Position.X - center.X, 0, targetRoot.Position.Z - center.Z)
		local dist = flat.Magnitude
		if dist < (innerRadius or 0) or dist > radius or not arena.Inside(bounds, targetRoot.Position) then
			return
		end
		waveHits[targetHum] = true
		hitCounts[targetHum] = (hitCounts[targetHum] or 0) + 1
		if combat.ApplyEnemyDamage(targetHum, dmg, "Physical") then
			local dir = if dist > 0.1 then flat.Unit else Vector3.new(0, 0, -1)
			targetRoot.AssemblyLinearVelocity = dir * knockback + Vector3.new(0, knockback * 0.45, 0)
			landed = true
		end
	end)

	return landed
end

-- Los consumidores del anillo aislado comparten el registro de objetivos entre llamadas.
function KimimaroAttack.ResolveBrackenWave(
	caster: Model, root: BasePart, humanoid: Humanoid, baseDamage: number, started: number,
	innerRadius: number, outerRadius: number, hitTargets: {[Humanoid]: boolean}, injected: ArenaBounds?
): boolean
	local bounds = KimimaroAttack.ResolveArenaBounds(injected)
	local valid = castGuard(caster, root, humanoid, started, nil)
	return valid() and arena.Inside(bounds, root.Position) and applyBrackenDamageAt(root.Position,
		outerRadius, baseDamage, config.BrackenDamageMultiplier, {}, hitTargets, bounds, valid, innerRadius)
end

-- La palma y el anillo se escalan con la fase. Los avisos dirigidos siempre
-- conceden el mismo tiempo real para esquivar, incluso después de F96.
function KimimaroAttack.ExecuteBrackenDance(
	caster: Model, root: BasePart, humanoid: Humanoid, forward: Vector3, baseDamage: number,
	started: number, speedOverride: number?, onCancel: (() -> ())?,
	onTargetZone: ((Vector3, number, number, number) -> ())?, injected: ArenaBounds?
): boolean
	local speed = math.clamp(speedOverride or config.BrackenDanceSpeed, 0.25, 3)
	local bounds = KimimaroAttack.ResolveArenaBounds(injected)
	local valid = castGuard(caster, root, humanoid, started, onCancel)
	root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
	root.CFrame = CFrame.lookAlong(root.Position, flatUnit(forward))
	humanoid.WalkSpeed = 0
	humanoid:MoveTo(root.Position)

	local palm = Vector3.new(root.Position.X, bounds.FloorY or root.Position.Y, root.Position.Z)
	local palmAt = started + config.BrackenPalmSlamTime / speed
	if not waitUntil(palmAt, valid) then return false end
	local hitCounts: {[Humanoid]: number} = {}
	task.delay(math.max(0, started + config.BrackenWave1Time / speed - os.clock()), function()
		if valid() and arena.Inside(bounds, palm) then
			applyBrackenDamageAt(palm, config.BrackenCenterRadius, baseDamage,
				config.BrackenCenterDamageMultiplier, hitCounts, {}, bounds, valid)
		end
	end)

	local zoneId = 0
	task.spawn(function()
		for wave = 1, config.BrackenTargetWaves do
			local warningAt = palmAt + config.BrackenFirstTargetDelay + (wave - 1) * config.BrackenTargetWaveInterval
			if not waitUntil(warningAt, valid) then return end
			local zones: {Vector3} = {}
			local radius = config.BrackenTargetRadius
			local impact = workspace:GetServerTimeNow() + config.BrackenTargetTelegraphTime
			iterateTargets(function(_, targetRoot, _)
				if not arena.Inside(bounds, targetRoot.Position) then return end
				local center, fitted = arena.FitZone(bounds, predictPosition(targetRoot, config.BrackenTargetLeadSeconds), radius)
				if fitted <= 0 or table.find(zones, center) then return end
				radius = fitted
				table.insert(zones, center)
				zoneId += 1
				if onTargetZone then onTargetZone(center, radius, zoneId, impact) end
			end)
			if #zones > 0 then
				task.delay(config.BrackenTargetTelegraphTime, function()
					if not valid() then return end
					local waveHits: {[Humanoid]: boolean} = {}
					for _, center in zones do
						applyBrackenDamageAt(center, radius, baseDamage, config.BrackenTargetDamageMultiplier,
							hitCounts, waveHits, bounds, valid)
					end
				end)
			end
		end
	end)
	return waitUntil(started + config.BrackenReleaseTime / speed, valid)
end

return KimimaroAttack
