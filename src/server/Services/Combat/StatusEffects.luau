--!strict
-- Efectos de estado autoritativos sobre enemigos: lentitud (movimiento/ataque), atracción y empuje.
-- Comunica el estado a la IA de EnemyService mediante atributos del modelo:
--   SpeedMult (0..1), AttackSpeedMult (0..1), DisplacedUntil (os.clock del servidor).
-- Regla de apilamiento: entre varias lentitudes gana la más fuerte (no se suman).
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CombatUtil = require(script.Parent:WaitForChild("CombatUtil"))

local StatusEffects = {}

export type CCTier = "Common" | "Elite" | "Boss"

type SlowEntry = {
	Move: number,
	Attack: number,
	ExpiresAt: number,
}

local slowsByEnemy: { [Model]: { [string]: SlowEntry } } = {}
local pulls: { [Model]: { Drive: LinearVelocity, Until: number } } = {}

function StatusEffects.GetTier(enemy: Model): CCTier
	if enemy:GetAttribute("IsBoss") == true then
		return "Boss"
	elseif enemy:GetAttribute("IsElite") == true then
		return "Elite"
	end
	return "Common"
end

local function getResist(enemy: Model): { Slow: number, Pull: number, Knockback: number }
	local cc = Config.Hero.CrowdControl
	local tier = StatusEffects.GetTier(enemy)
	if tier == "Boss" then
		return cc.Boss
	elseif tier == "Elite" then
		return cc.Elite
	end
	return cc.Common
end

local function markDisplaced(enemy: Model, duration: number)
	local now = os.clock()
	local current = (enemy:GetAttribute("DisplacedUntil") :: number?) or 0
	enemy:SetAttribute("DisplacedUntil", math.max(current, now + duration))
end

-- Recalcula los multiplicadores finales del enemigo a partir de sus lentitudes activas
local function recompute(enemy: Model)
	local entries = slowsByEnemy[enemy]
	if not entries then
		return
	end
	local now = os.clock()
	local maxMove, maxAttack = 0, 0
	local any = false
	for key, entry in pairs(entries) do
		if entry.ExpiresAt <= now then
			entries[key] = nil
		else
			any = true
			maxMove = math.max(maxMove, entry.Move)
			maxAttack = math.max(maxAttack, entry.Attack)
		end
	end
	if enemy.Parent then
		enemy:SetAttribute("SpeedMult", 1 - maxMove)
		enemy:SetAttribute("AttackSpeedMult", 1 - maxAttack)
	end
	if not any then
		slowsByEnemy[enemy] = nil
	end
end

-- Aplica (o renueva) una lentitud identificada por `sourceKey` (ej. "Infinity_12345")
function StatusEffects.ApplySlow(enemy: Model, sourceKey: string, movePct: number, attackPct: number, duration: number)
	if not enemy.Parent then
		return
	end
	local resist = getResist(enemy).Slow
	local entries = slowsByEnemy[enemy]
	if not entries then
		entries = {}
		slowsByEnemy[enemy] = entries
	end
	entries[sourceKey] = {
		Move = math.clamp(movePct * resist, 0, 0.9),
		Attack = math.clamp(attackPct * resist, 0, 0.9),
		ExpiresAt = os.clock() + duration,
	}
	recompute(enemy)
end

-- Atrae un enemigo hacia `center` durante un paso de tiempo `dt`
function StatusEffects.Pull(enemy: Model, center: Vector3, speed: number, dt: number)
	local mult = getResist(enemy).Pull
	if mult <= 0 then
		return
	end
	local root = CombatUtil.GetRoot(enemy)
	if not root then
		return
	end
	local offset = Vector3.new(center.X - root.Position.X, 0, center.Z - root.Position.Z)
	local dist = offset.Magnitude
	markDisplaced(enemy, 0.2)
	local pull = pulls[enemy]
	if not pull or pull.Drive.Parent ~= root then
		if pull then
			pull.Drive:Destroy()
		end
		pull = { Drive = CombatUtil.CreateHorizontalDrive(root, "PullDrive"), Until = 0 }
		pulls[enemy] = pull
	end
	pull.Until = os.clock() + math.max(dt * 1.5, 0.14)
	local rate = math.min(speed * mult, math.max(0, dist - 1.5) / math.max(dt, 0.016))
	local velocity = if rate > 0 then offset.Unit * rate else Vector3.zero
	pull.Drive.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
end

-- Empuja un enemigo lejos de `fromPos` una distancia (studs) durante `duration` segundos
function StatusEffects.Knockback(enemy: Model, fromPos: Vector3, distance: number, duration: number)
	local mult = getResist(enemy).Knockback
	local finalDistance = distance * mult
	if finalDistance < 0.5 then
		return
	end
	local root = CombatUtil.GetRoot(enemy)
	if not root then
		return
	end
	local dir = Vector3.new(root.Position.X - fromPos.X, 0, root.Position.Z - fromPos.Z)
	if dir.Magnitude < 0.1 then
		local angle = math.random() * math.pi * 2
		dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	end
	dir = dir.Unit

	local startPos = root.Position
	local targetPos = CombatUtil.ClampToArena(startPos + dir * finalDistance, 4)
	markDisplaced(enemy, duration + 0.1)
	local pull = pulls[enemy]
	if pull then
		pull.Drive:Destroy()
		pulls[enemy] = nil
	end

	task.spawn(function()
		local drive = CombatUtil.CreateHorizontalDrive(root, "KnockbackDrive")
		local delta = targetPos - startPos
		local elapsed = 0
		while elapsed < duration and root.Parent and CombatUtil.IsAlive(enemy) do
			local alpha = math.clamp(elapsed / duration, 0, 1)
			local velocity = delta * (2 * (1 - alpha) / duration)
			drive.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
			elapsed += RunService.Heartbeat:Wait()
		end
		drive:Destroy()
	end)
end

-- Limpieza periódica de lentitudes expiradas
-- Incapacita (aturde) a enemigos Comunes y de Élite; minijefes y jefes finales son inmunes
function StatusEffects.ApplyStun(enemy: Model, duration: number): boolean
	if not enemy.Parent or StatusEffects.GetTier(enemy) == "Boss" then
		return false
	end
	local now = os.clock()
	local currentStun = (enemy:GetAttribute("StunnedUntil") :: number?) or 0
	enemy:SetAttribute("StunnedUntil", math.max(currentStun, now + duration))
	markDisplaced(enemy, duration)

	local hum = enemy:FindFirstChildOfClass("Humanoid")
	local root = CombatUtil.GetRoot(enemy)
	if hum and root then
		hum:MoveTo(root.Position)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	return true
end

local accumulator = 0
RunService.Heartbeat:Connect(function(dt: number)
	accumulator += dt
	if accumulator < 0.1 then
		return
	end
	accumulator = 0
	local now = os.clock()
	for enemy, pull in pairs(pulls) do
		if now >= pull.Until or not CombatUtil.IsAlive(enemy) then
			pull.Drive:Destroy()
			pulls[enemy] = nil
		end
	end
	for enemy in pairs(slowsByEnemy) do
		if not enemy.Parent then
			slowsByEnemy[enemy] = nil
		else
			recompute(enemy)
		end
	end
end)

return StatusEffects
