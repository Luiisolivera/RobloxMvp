--!strict
-- Kit del Hechicero del Infinito (JJK_Limitless).
--   Innata  — Seis Ojos: reducción de coste de maná por nivel (se aplica en CombatService vía AbilityMath).
--   Pasiva  — Infinito: aura que ralentiza movimiento y ataque de enemigos cercanos.
--   Skill1  — Azul: singularidad en el cursor que atrae y daña por segundo.
--   Skill2  — Rojo: proyectil que explota al primer impacto, daña y repele.
--   Ultimate — Púrpura: esfera colosal que atraviesa todo en línea recta.
-- Aumentos: Limitless_SixEyesEfficiency (reembolso de maná), Limitless_Convergence (Rojo dentro de Azul).
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local RunService = game:GetService("RunService")

local CombatFolder = script.Parent.Parent
local KitTypes = require(CombatFolder:WaitForChild("KitTypes"))
local CombatUtil = require(CombatFolder:WaitForChild("CombatUtil"))
local StatusEffects = require(CombatFolder:WaitForChild("StatusEffects"))

local AUGMENT_EFFICIENCY = "Limitless_SixEyesEfficiency"
local AUGMENT_CONVERGENCE = "Limitless_Convergence"
local EFFICIENCY_MIN_HITS = 3
local EFFICIENCY_REFUND = 0.15
local CONVERGENCE_DAMAGE_MULT = 1.25
local CONVERGENCE_RADIUS_MULT = 1.2

type BlueZone = { Center: Vector3, Radius: number, EndsAt: number }

-- Zonas de Azul activas por jugador (para el aumento de Convergencia)
local activeBlues: { [Player]: { BlueZone } } = {}

local function countKeys(t: { [Model]: boolean }): number
	local n = 0
	for _ in pairs(t) do
		n += 1
	end
	return n
end

local function tryEfficiencyRefund(ctx: KitTypes.CastContext, uniqueHits: number)
	if uniqueHits >= EFFICIENCY_MIN_HITS and ctx.HasAugment(AUGMENT_EFFICIENCY) then
		ctx.RestoreMana(ctx.ManaSpent * EFFICIENCY_REFUND)
	end
end

local function isInsideOwnBlue(player: Player, pos: Vector3): boolean
	local zones = activeBlues[player]
	if not zones then
		return false
	end
	local now = os.clock()
	for _, zone in ipairs(zones) do
		if zone.EndsAt > now and CombatUtil.FlatDistance(zone.Center, pos) <= zone.Radius then
			return true
		end
	end
	return false
end

local Kit: KitTypes.CharacterKit = {}

--------------------------------------------------------------------
-- PASIVA: INFINITO
--------------------------------------------------------------------
Kit.PassiveTickInterval = 0.2

function Kit.PassiveTick(ctx: KitTypes.PassiveContext)
	local rd = ctx.RankDef
	local radius = rd.Radius or 10
	local slow = rd.SlowPercent or 0
	local attackSlow = rd.AttackSlowPercent or 0
	local sourceKey = "Infinity_" .. tostring(ctx.Player.UserId)

	for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), ctx.Root.Position, radius)) do
		StatusEffects.ApplySlow(enemy, sourceKey, slow, attackSlow, 0.35)
	end

	-- Atributos que VFXController usa para dibujar el aura en todos los clientes
	if ctx.Character:GetAttribute("PassiveAuraRadius") ~= radius then
		ctx.Character:SetAttribute("PassiveAuraId", "Infinity")
		ctx.Character:SetAttribute("PassiveAuraRadius", radius)
	end
end

--------------------------------------------------------------------
-- SKILL1: AZUL
--------------------------------------------------------------------
function Kit.Skill1(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local range = rd.Range or 40
	local radius = rd.Radius or 14
	local duration = rd.Duration or 2.5
	local pullSpeed = rd.PullSpeed or 18
	local tickInterval = rd.TickInterval or 0.5
	local tickDamage = ctx.ComputeDamage((rd.Damage or 0) * tickInterval)

	local center = CombatUtil.ClampToRange(ctx.Root.Position, ctx.AimPoint, range)
	local zone: BlueZone = { Center = center, Radius = radius, EndsAt = os.clock() + duration }
	local zones = activeBlues[ctx.Player] or {}
	activeBlues[ctx.Player] = zones
	table.insert(zones, zone)

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		Position = center,
		Radius = radius,
		Duration = duration,
	})

	local uniqueHits: { [Model]: boolean } = {}
	local elapsed = 0
	local tickTimer = 0
	while elapsed < duration do
		local dt = RunService.Heartbeat:Wait()
		elapsed += dt
		tickTimer += dt

		local inside = CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), center, radius)
		for _, enemy in ipairs(inside) do
			StatusEffects.Pull(enemy, center, pullSpeed, dt)
		end

		if tickTimer >= tickInterval then
			tickTimer -= tickInterval
			for _, enemy in ipairs(inside) do
				if ctx.DealDamage(enemy, tickDamage) then
					uniqueHits[enemy] = true
				end
			end
		end
	end

	local idx = table.find(zones, zone)
	if idx then
		table.remove(zones, idx)
	end
	if #zones == 0 then
		activeBlues[ctx.Player] = nil
	end

	tryEfficiencyRefund(ctx, countKeys(uniqueHits))
end

--------------------------------------------------------------------
-- SKILL2: ROJO
--------------------------------------------------------------------
function Kit.Skill2(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local range = rd.Range or 60
	local speed = rd.ProjectileSpeed or 90
	local baseRadius = rd.Radius or 10
	local knockback = rd.KnockbackDistance or 12
	local contactRadius = 3.5
	local origin = ctx.Root.Position + ctx.AimDirection * 3

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		Origin = origin,
		Direction = ctx.AimDirection,
		Speed = speed,
		Range = range,
	})

	local explodePos = CombatUtil.SimulateProjectile(origin, ctx.AimDirection, speed, range, function(pos: Vector3): boolean
		return #CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), pos, contactRadius) > 0
	end)

	-- Aumento de Convergencia: Rojo dentro de un Azul activo
	local damageMult, radius = 1, baseRadius
	local converged = ctx.HasAugment(AUGMENT_CONVERGENCE) and isInsideOwnBlue(ctx.Player, explodePos)
	if converged then
		damageMult = CONVERGENCE_DAMAGE_MULT
		radius = baseRadius * CONVERGENCE_RADIUS_MULT
	end
	local damage = ctx.ComputeDamage((rd.Damage or 0) * damageMult)

	ctx.FireEffect("Impact", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		Position = explodePos,
		Radius = radius,
		Converged = converged,
	})

	local hits = 0
	for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), explodePos, radius)) do
		if ctx.DealDamage(enemy, damage) then
			hits += 1
			StatusEffects.Knockback(enemy, explodePos, knockback, 0.3)
		end
	end

	tryEfficiencyRefund(ctx, hits)
end

--------------------------------------------------------------------
-- ULTIMATE: PÚRPURA
--------------------------------------------------------------------
function Kit.Ultimate(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local range = rd.Range or 90
	local speed = rd.ProjectileSpeed or 70
	local radius = rd.Radius or 7
	local chargeTime = rd.ChargeTime or 0.75
	local damage = ctx.ComputeDamage(rd.Damage or 0)
	local direction = ctx.AimDirection

	ctx.FireEffect("Charge", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		Position = ctx.Root.Position,
		Direction = direction,
		Duration = chargeTime,
		CasterUserId = ctx.Player.UserId,
	})

	-- Durante la carga el lanzador se mueve al 30% de su velocidad
	local hum = ctx.Humanoid
	local originalSpeed = hum.WalkSpeed
	hum.WalkSpeed = originalSpeed * 0.3
	task.wait(chargeTime)
	if hum.Parent and hum.WalkSpeed < originalSpeed then
		hum.WalkSpeed = originalSpeed
	end
	if not ctx.IsActive() then
		return
	end

	local origin = ctx.Root.Position + direction * 4
	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		Origin = origin,
		Direction = direction,
		Speed = speed,
		Range = range,
		Radius = radius,
	})

	local hitEnemies: { [Model]: boolean } = {}
	local hits = 0
	CombatUtil.SimulateProjectile(origin, direction, speed, range, function(pos: Vector3): boolean
		for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), pos, radius)) do
			if not hitEnemies[enemy] then
				hitEnemies[enemy] = true
				if ctx.DealDamage(enemy, damage) then
					hits += 1
				end
			end
		end
		return false -- Atraviesa todo: nunca se detiene antes del alcance máximo
	end)

	tryEfficiencyRefund(ctx, hits)
end

return Kit
