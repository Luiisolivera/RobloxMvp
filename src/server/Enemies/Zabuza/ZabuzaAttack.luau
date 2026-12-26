--!strict
-- Lógica autoritativa de los dos impactos del ataque principal de Zabuza (`Zabuza_HeavySpinSlash`):
-- 1) `HitSlash1` (F21): tajo horizontal en cono frontal.
-- 2) `HitSlam2` (F36): corte vertical al suelo con mayor daño y empuje.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local config = require(ReplicatedStorage.Shared.Configs.ZabuzaConfig)
local combat = require(script.Parent.Parent.Parent.Services.Combat.CombatUtil)

local ZabuzaAttack = {}

local function isCasterValid(caster: Model, root: BasePart, humanoid: Humanoid, started: number): boolean
	if not caster:IsDescendantOf(workspace) or humanoid.Health <= 0 or not root:IsDescendantOf(caster) then
		return false
	end
	if (caster:GetAttribute("StunnedUntil") or 0) > started then
		return false
	end
	if (caster:GetAttribute("DisplacedUntil") or 0) > started then
		return false
	end
	return true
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
	local push = flatUnit(dir) * strength + Vector3.new(0, strength * 0.18, 0)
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

-- Golpe 1 (F21): tajo horizontal en arco frontal.
function ZabuzaAttack.ResolveSlash(
	caster: Model,
	root: BasePart,
	humanoid: Humanoid,
	forward: Vector3,
	baseDamage: number,
	started: number
): boolean
	if not isCasterValid(caster, root, humanoid, started) then
		return false
	end
	local facing = flatUnit(forward)
	local minDot = math.cos(math.rad(config.SlashArcDeg * 0.5))
	local dmg = math.max(1, math.round(baseDamage * config.SlashDamageMultiplier))
	local hit = false

	iterateTargets(function(_, targetRoot, targetHum)
		local offset = targetRoot.Position - root.Position
		if math.abs(offset.Y) > config.MaxVerticalDiff then
			return
		end
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local dist = flat.Magnitude
		if dist > config.SlashRadius or not combat.IsInsideArena(targetRoot.Position, 20) then
			return
		end
		if dist > 1.5 and flat.Unit:Dot(facing) < minDot then
			return
		end
		if combat.ApplyEnemyDamage(targetHum, dmg, "Melee") then
			applyKnockback(targetRoot, if dist > 0.1 then flat else facing, config.SlashKnockback)
			hit = true
		end
	end)

	return hit
end

-- Golpe 2 (F36): corte vertical con espada clavada en el suelo frente a Zabuza.
function ZabuzaAttack.ResolveSlam(
	caster: Model,
	root: BasePart,
	humanoid: Humanoid,
	forward: Vector3,
	baseDamage: number,
	started: number
): boolean
	if not isCasterValid(caster, root, humanoid, started) then
		return false
	end
	local facing = flatUnit(forward)
	local center = root.Position + facing * config.SlamForwardOffset
	local dmg = math.max(1, math.round(baseDamage * config.SlamDamageMultiplier))
	local hit = false

	iterateTargets(function(_, targetRoot, targetHum)
		local offset = targetRoot.Position - center
		if math.abs(offset.Y) > config.MaxVerticalDiff then
			return
		end
		local flat = Vector3.new(offset.X, 0, offset.Z)
		if flat.Magnitude > config.SlamRadius or not combat.IsInsideArena(targetRoot.Position, 20) then
			return
		end
		if combat.ApplyEnemyDamage(targetHum, dmg, "Special") then
			applyKnockback(targetRoot, if flat.Magnitude > 0.1 then flat else facing, config.SlamKnockback)
			hit = true
		end
	end)

	return hit
end

-- Oculta todas las piezas visibles y decals del modelo guardando sus transparencias originales.
function ZabuzaAttack.SetInvisible(caster: Model, saved: { [Instance]: number }): { [Instance]: number }
	for _, desc in caster:GetDescendants() do
		if desc:IsA("BasePart") then
			if desc.Name ~= "HumanoidRootPart" then
				if saved[desc] == nil then
					saved[desc] = desc.Transparency
				end
				desc.Transparency = 1
			end
		elseif desc:IsA("Decal") then
			if saved[desc] == nil then
				saved[desc] = desc.Transparency
			end
			desc.Transparency = 1
		end
	end
	return saved
end

-- Restaura de forma segura las transparencias guardadas (aunque el personaje haya muerto o recibido stun).
function ZabuzaAttack.RestoreVisibility(saved: { [Instance]: number })
	for inst, transparency in saved do
		if inst and inst.Parent then
			if inst:IsA("BasePart") or inst:IsA("Decal") then
				inst.Transparency = transparency
			end
		end
	end
end

-- Predice la posición futura horizontal del objetivo considerando anticipación y vuelo del proyectil.
function ZabuzaAttack.PredictTargetPosition(
	casterPos: Vector3,
	targetRoot: BasePart,
	windupSeconds: number,
	projectileSpeed: number?,
	maxLead: number
): Vector3
	local rawVel = targetRoot.AssemblyLinearVelocity
	local vel = Vector3.new(rawVel.X, 0, rawVel.Z)
	if vel.Magnitude < 2.0 then
		return targetRoot.Position
	end
	local flightTime = if projectileSpeed and projectileSpeed > 0
		then math.min((targetRoot.Position - casterPos).Magnitude / projectileSpeed, 0.85)
		else 0
	local leadTime = windupSeconds * 0.78 + flightTime * 0.60
	return targetRoot.Position + vel.Unit * math.min(vel.Magnitude * leadTime, maxLead)
end

-- Calcula un CFrame seguro para emboscar: si el objetivo corre, le corta el paso delante; si está quieto, detrás.
function ZabuzaAttack.ComputeAmbushCFrame(targetRoot: BasePart, casterRoot: BasePart): CFrame
	local dist = config.SilentTeleportDistance
	local backLook = flatUnit(targetRoot.CFrame.LookVector)
	local right = backLook:Cross(Vector3.yAxis).Unit
	local rawVel = targetRoot.AssemblyLinearVelocity
	local vel = Vector3.new(rawVel.X, 0, rawVel.Z)

	local candidates: { Vector3 }
	local facePoint = targetRoot.Position

	if vel.Magnitude >= 5.0 then
		local dir = vel.Unit
		local side = dir:Cross(Vector3.yAxis).Unit
		local predicted = targetRoot.Position + dir * math.min(vel.Magnitude * config.SilentInterceptLeadSeconds, 8.0)
		local frontOffset = config.SilentInterceptFrontOffset
		facePoint = targetRoot.Position
		candidates = {
			predicted + dir * frontOffset,
			predicted + side * frontOffset,
			predicted - side * frontOffset,
			targetRoot.Position - backLook * dist,
		}
	else
		candidates = {
			targetRoot.Position - backLook * dist,
			targetRoot.Position + right * dist,
			targetRoot.Position - right * dist,
			targetRoot.Position + backLook * dist,
		}
	end

	for _, pos in candidates do
		local grounded = Vector3.new(pos.X, casterRoot.Position.Y, pos.Z)
		if combat.IsInsideArena(grounded, 20) then
			local lookTarget = Vector3.new(facePoint.X, grounded.Y, facePoint.Z)
			if (lookTarget - grounded).Magnitude < 0.5 then
				lookTarget = grounded - backLook
			end
			return CFrame.lookAt(grounded, lookTarget)
		end
	end
	return casterRoot.CFrame
end

-- Segundo ataque (F29): corte diagonal rápido hombro derecho -> cadera izquierda.
function ZabuzaAttack.ResolveSilentSlash(
	caster: Model,
	root: BasePart,
	humanoid: Humanoid,
	forward: Vector3,
	baseDamage: number,
	started: number
): boolean
	if not isCasterValid(caster, root, humanoid, started) then
		return false
	end
	local facing = flatUnit(forward)
	local minDot = math.cos(math.rad(config.SilentSlashArcDeg * 0.5))
	local dmg = math.max(1, math.round(baseDamage * config.SilentDamageMultiplier))
	local hit = false

	iterateTargets(function(_, targetRoot, targetHum)
		local offset = targetRoot.Position - root.Position
		if math.abs(offset.Y) > config.MaxVerticalDiff then
			return
		end
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local dist = flat.Magnitude
		if dist > config.SilentSlashRadius or not combat.IsInsideArena(targetRoot.Position, 20) then
			return
		end
		if dist > 1.5 and flat.Unit:Dot(facing) < minDot then
			return
		end
		if combat.ApplyEnemyDamage(targetHum, dmg, "Special") then
			applyKnockback(targetRoot, if dist > 0.1 then flat else facing, config.SilentKnockback)
			hit = true
		end
	end)

	return hit
end

-- Tercer ataque: busca el objetivo más cercano al alcance y dentro del cono frontal de la mano derecha.
function ZabuzaAttack.FindWaterPrisonTarget(
	caster: Model,
	root: BasePart,
	humanoid: Humanoid,
	forward: Vector3,
	started: number
): (Model?, BasePart?, Humanoid?)
	if not isCasterValid(caster, root, humanoid, started) then
		return nil, nil, nil
	end
	local facing = flatUnit(forward)
	local minDot = math.cos(math.rad(config.WaterPrisonGrabArcDeg * 0.5))
	local bestModel: Model? = nil
	local bestRoot: BasePart? = nil
	local bestHum: Humanoid? = nil
	local bestDist = math.huge

	iterateTargets(function(targetModel, targetRoot, targetHum)
		local immuneUntil = (targetModel:GetAttribute("ZabuzaPrisonImmuneUntil") :: number?) or 0
		if immuneUntil > os.clock() then
			return
		end
		local invulnUntil = (targetModel:GetAttribute("InvulnerableUntil") :: number?) or 0
		if invulnUntil > os.clock() then
			return
		end
		local offset = targetRoot.Position - root.Position
		if math.abs(offset.Y) > config.MaxVerticalDiff then
			return
		end
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local dist = flat.Magnitude
		if dist > config.WaterPrisonGrabRange or not combat.IsInsideArena(targetRoot.Position, 20) then
			return
		end
		if dist > 1.5 and flat.Unit:Dot(facing) < minDot then
			return
		end
		if dist < bestDist then
			bestDist = dist
			bestModel = targetModel
			bestRoot = targetRoot
			bestHum = targetHum
		end
	end)

	return bestModel, bestRoot, bestHum
end

-- Mantiene inmovilizado al rival dentro de la esfera de agua (2.4 s) y restaura siempre su estado al terminar.
function ZabuzaAttack.HoldWaterPrison(
	caster: Model,
	root: BasePart,
	humanoid: Humanoid,
	targetModel: Model,
	targetRoot: BasePart,
	targetHum: Humanoid,
	forward: Vector3,
	baseDamage: number,
	started: number,
	onStart: (Vector3) -> (),
	onRelease: (Vector3, boolean) -> (),
	onTick: ((Vector3) -> ())?
): boolean
	if not isCasterValid(caster, root, humanoid, started) then
		return false
	end
	if not targetModel.Parent or not targetRoot:IsDescendantOf(workspace) or targetHum.Health <= 0 then
		return false
	end

	local facing = flatUnit(forward)
	local spherePos = Vector3.new(
		root.Position.X + facing.X * config.WaterPrisonSphereOffset,
		root.Position.Y + 1.4,
		root.Position.Z + facing.Z * config.WaterPrisonSphereOffset
	)

	-- Guardar estado original del objetivo y de Zabuza
	local prevWalk = targetHum.WalkSpeed
	local prevJumpPower = targetHum.JumpPower
	local prevJumpHeight = targetHum.JumpHeight
	local prevAutoRotate = targetHum.AutoRotate
	local prevAnchored = targetRoot.Anchored
	local prevCasterWalk = humanoid.WalkSpeed
	local duration = config.WaterPrisonDuration
	local prevStunAttr = targetModel:GetAttribute("StunnedUntil")

	targetRoot.CFrame = CFrame.new(spherePos.X, targetRoot.Position.Y, spherePos.Z) * targetRoot.CFrame.Rotation
	targetRoot.AssemblyLinearVelocity = Vector3.zero
	targetRoot.Anchored = true
	targetHum.WalkSpeed = 0
	targetHum.JumpPower = 0
	targetHum.JumpHeight = 0
	targetHum.AutoRotate = false
	targetModel:SetAttribute("StunnedUntil", os.clock() + duration)
	targetModel:SetAttribute("ZabuzaWaterPrison", true)
	humanoid.WalkSpeed = 0
	humanoid:MoveTo(root.Position)

	onStart(spherePos)

	local tickCount = math.max(1, config.WaterPrisonTickCount)
	local tickInterval = duration / tickCount
	local tickDmg = math.max(1, math.round(baseDamage * config.WaterPrisonTickDamageMultiplier))
	local t0 = os.clock()
	local nextTick = t0 + tickInterval * 0.65
	local ticksDone = 0
	local interrupted = false

	while os.clock() - t0 < duration do
		task.wait(0.05)
		if not isCasterValid(caster, root, humanoid, started) then
			interrupted = true
			break
		end
		if not targetModel.Parent or not targetRoot:IsDescendantOf(workspace) or targetHum.Health <= 0 then
			break
		end
		local now = os.clock()
		if ticksDone < tickCount and now >= nextTick then
			ticksDone += 1
			nextTick += tickInterval
			combat.ApplyEnemyDamage(targetHum, tickDmg, "Special")
			if onTick then
				onTick(spherePos)
			end
		end
	end

	-- Restauración garantizada del rival y de Zabuza
	if targetRoot.Parent then
		targetRoot.Anchored = prevAnchored
	end
	if targetHum.Parent then
		targetHum.WalkSpeed = prevWalk
		targetHum.JumpPower = prevJumpPower
		targetHum.JumpHeight = prevJumpHeight
		targetHum.AutoRotate = prevAutoRotate
	end
	if targetModel.Parent then
		targetModel:SetAttribute("ZabuzaWaterPrison", nil)
		if typeof(prevStunAttr) == "number" then
			targetModel:SetAttribute("StunnedUntil", prevStunAttr)
		else
			targetModel:SetAttribute("StunnedUntil", nil)
		end
		-- Inmunidad breve tras salir de la esfera para evitar encadenamiento injusto.
		targetModel:SetAttribute("ZabuzaPrisonImmuneUntil", os.clock() + config.WaterPrisonImmunitySeconds)
	end
	if humanoid.Parent then
		humanoid.WalkSpeed = prevCasterWalk
	end

	onRelease(spherePos, interrupted)
	return true
end

-- Distancia 2D de un punto al segmento [a, b] en el plano XZ (evita tunneling a alta velocidad).
local function pointToSegmentDistXZ(p: Vector3, a: Vector3, b: Vector3): number
	local ax, az = a.X, a.Z
	local bx, bz = b.X, b.Z
	local dx, dz = bx - ax, bz - az
	local lenSq = dx * dx + dz * dz
	if lenSq < 1e-6 then
		local px, pz = p.X - ax, p.Z - az
		return math.sqrt(px * px + pz * pz)
	end
	local t = math.clamp(((p.X - ax) * dx + (p.Z - az) * dz) / lenSq, 0, 1)
	local cx = ax + dx * t
	local cz = az + dz * t
	local rx, rz = p.X - cx, p.Z - cz
	return math.sqrt(rx * rx + rz * rz)
end

type ArenaBounds = config.ArenaBounds
type DragonPayload = config.DragonPayload
local nextAttackId = 0

-- CombatUtil no almacena FloorY. Adaptar su estructura sin escribir en la
-- tabla de la sala ni exigir un cambio en los demás consumidores.
function ZabuzaAttack.ResolveArenaBounds(injected: ArenaBounds?): ArenaBounds
	if injected then return table.clone(injected) end
	local active = combat.GetArenaBounds()
	local fallback = config.ArenaBounds
	local floor = if active.Center == fallback.Center then fallback.FloorY else nil
	return {
		Center = active.Center,
		Shape = active.Shape,
		FloorY = floor or (active.Center.Y - config.ZoneCenterHeight),
		Radius = active.Radius or fallback.Radius,
		HalfSizeX = active.HalfSizeX or fallback.Radius,
		HalfSizeZ = active.HalfSizeZ or fallback.Radius,
	}
end

local function inside(bounds: ArenaBounds, point: Vector3): boolean
	local d = point - bounds.Center
	if bounds.Shape == "Rect" then
		return math.abs(d.X) <= (bounds.HalfSizeX or 0) and math.abs(d.Z) <= (bounds.HalfSizeZ or 0)
	end
	return d.X * d.X + d.Z * d.Z <= (bounds.Radius or 0) ^ 2
end

local function axisExit(offset: number, direction: number, halfSize: number): number
	if direction == 0 then return math.huge end
	return (math.sign(direction) * halfSize - offset) / direction
end

-- Congelar la línea al anunciarla. Las tolerancias de selección de objetivos
-- de otros ataques no amplían el recorrido ni el área válida de este proyectil.
function ZabuzaAttack.PlanWaterDragon(origin: Vector3, forward: Vector3, bounds: ArenaBounds): DragonPayload?
	local direction = Vector3.new(forward.X, 0, forward.Z)
	if direction.Magnitude < 1e-4 or not inside(bounds, origin) then return nil end
	direction = direction.Unit
	local d = origin - bounds.Center
	local distance = config.WaterDragonRange
	if bounds.Shape == "Rect" then
		distance = math.min(distance,
			axisExit(d.X, direction.X, bounds.HalfSizeX or 0),
			axisExit(d.Z, direction.Z, bounds.HalfSizeZ or 0))
	else
		local projection = d:Dot(direction)
		local remaining = (bounds.Radius or 0) ^ 2 - d.X * d.X - d.Z * d.Z
		distance = math.min(distance, math.sqrt(math.max(0, projection ^ 2 + remaining)) - projection)
	end
	if distance < 1e-4 or config.WaterDragonSpeed <= 0 then return nil end

	local floorY = bounds.FloorY or (bounds.Center.Y - config.ZoneCenterHeight)
	local now = workspace:GetServerTimeNow()
	nextAttackId += 1
	return {
		AttackId = nextAttackId,
		Origin = origin,
		Direction = direction,
		EndPosition = origin + direction * distance,
		FloorY = floorY,
		StartTime = now,
		LaunchTime = now + config.WaterDragonLaunchTime,
		Speed = config.WaterDragonSpeed,
	}
end

-- Se distingue un fallo de puntería (impacto sin daño) de una cancelación.
function ZabuzaAttack.FireWaterDragon(
	caster: Model,
	root: BasePart,
	humanoid: Humanoid,
	path: DragonPayload,
	bounds: ArenaBounds,
	baseDamage: number,
	started: number
): boolean
	local phase = caster:GetAttribute("ZabuzaPhase2")
	repeat
		task.wait()
		if not isCasterValid(caster, root, humanoid, started) or caster:GetAttribute("ZabuzaPhase2") ~= phase then
			return false
		end
	until workspace:GetServerTimeNow() >= path.LaunchTime

	local facing = path.Direction
	local origin = path.Origin
	local endPos = path.EndPosition
	local maxDist = (endPos - origin).Magnitude
	local hitRadius = config.WaterDragonHitRadius
	local blastRadius = config.WaterDragonEndBlastRadius
	local directDmg = math.max(1, math.round(baseDamage * config.WaterDragonDamageMultiplier))
	local blastDmg = math.max(1, math.round(baseDamage * config.WaterDragonEndBlastMultiplier))
	local hitTargets: { [Humanoid]: boolean } = {}
	local prevPos = origin
	while true do
		-- Tras el lanzamiento, el aturdimiento ya no detiene el proyectil.
		if humanoid.Health <= 0 or not caster:IsDescendantOf(workspace)
			or not root:IsDescendantOf(caster) or caster:GetAttribute("ZabuzaPhase2") ~= phase then
			return false
		end
		local traveled = math.max(0, workspace:GetServerTimeNow() - path.LaunchTime) * path.Speed
		local curPos = if traveled >= maxDist then endPos else origin + facing * traveled

		iterateTargets(function(_, targetRoot, targetHum)
			if hitTargets[targetHum] then
				return
			end
			if math.abs(targetRoot.Position.Y - origin.Y) > config.MaxVerticalDiff + 2.5 then
				return
			end
			if not inside(bounds, targetRoot.Position) then
				return
			end
			if pointToSegmentDistXZ(targetRoot.Position, prevPos, curPos) <= hitRadius then
				hitTargets[targetHum] = true
				if combat.ApplyEnemyDamage(targetHum, directDmg, "Special") then
					applyKnockback(targetRoot, facing, config.WaterDragonKnockback)
				end
			end
		end)

		if traveled >= maxDist then break end
		prevPos = curPos
		task.wait()
	end

	-- Explosión de ola final al terminar el recorrido o chocar con el límite de la arena.
	iterateTargets(function(_, targetRoot, targetHum)
		local offset = targetRoot.Position - endPos
		if math.abs(offset.Y) > config.MaxVerticalDiff + 3.0 then
			return
		end
		local flat = Vector3.new(offset.X, 0, offset.Z)
		if flat.Magnitude > blastRadius or not inside(bounds, targetRoot.Position) then
			return
		end
		local pushDir = if flat.Magnitude > 0.1 then flat.Unit else facing
		if hitTargets[targetHum] then
			applyKnockback(targetRoot, pushDir, config.WaterDragonKnockback * 0.45)
		elseif combat.ApplyEnemyDamage(targetHum, blastDmg, "Special") then
			applyKnockback(targetRoot, pushDir, config.WaterDragonKnockback * 0.85)
		end
	end)

	return true
end

return ZabuzaAttack
