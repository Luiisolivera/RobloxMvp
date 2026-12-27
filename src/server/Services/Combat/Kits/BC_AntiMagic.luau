--!strict
-- Kit del Anulador de Magia (BC_AntiMagic, inspirado en Asta):
--   Innata   — Antimagia: sin maná, +10% + 0.2% de vida máxima por nivel (aplicada en AbilityMath).
--   Básico   — Tajo Antimagia (cuerpo a cuerpo por defecto) / Ráfagas de Antimagia (modo a distancia, menor daño).
--   Passive  — Cambio de Arma (activa con F): alterna entre cuerpo a cuerpo y ráfagas a distancia.
--   Skill1   — Tornado de Antimagia: giro continuo en círculos que inflige daño físico en área.
--   Skill2   — Cuerno de Toro: embiste con su espada arrastrando e incapacitando a enemigos Comunes/Élite (a Jefes solo daña).
--   Ultimate — Unión: potencia habilidades físicas, velocidad y cadencia, e inmuniza contra ataques mágicos (Especiales).
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityMath = require(Shared:WaitForChild("AbilityMath"))

local CombatFolder = script.Parent.Parent
local KitTypes = require(CombatFolder:WaitForChild("KitTypes"))
local CombatUtil = require(CombatFolder:WaitForChild("CombatUtil"))
local StatusEffects = require(CombatFolder:WaitForChild("StatusEffects"))
local UnionAppearance = require(CombatFolder.Parent:WaitForChild("AntiMagicUnionAppearance"))

local AUGMENT_HURRICANE = "AntiMagic_BlackHurricane"
local AUGMENT_RELENTLESS_HORN = "AntiMagic_RelentlessHorn"
local AUGMENT_TRUE_UNION = "AntiMagic_TrueUnion"

local unionTokens: { [Player]: number } = {}

local function rotateFlatDir(dir: Vector3, angleRad: number): Vector3
	local c = math.cos(angleRad)
	local s = math.sin(angleRad)
	local rx = dir.X * c - dir.Z * s
	local rz = dir.X * s + dir.Z * c
	local flat = Vector3.new(rx, 0, rz)
	return if flat.Magnitude > 0.01 then flat.Unit else dir
end

local Kit: KitTypes.CharacterKit = {}

--------------------------------------------------------------------
-- ATAQUE BÁSICO: Cuerpo a cuerpo (por defecto) o Ráfagas a distancia
--------------------------------------------------------------------
function Kit.BasicAttack(ctx: KitTypes.CastContext)
	local basic = AbilityMath.GetBasicAttack(ctx.CharDef)
	local isUnion = ctx.Character:GetAttribute("ActiveBuffId") == "DevilUnion"
	local stance = ctx.GetWeaponStance()

	if stance == "Ranged" then
		local passiveRank = math.max(1, ctx.GetAbilityRank("Passive"))
		local rd = AbilityMath.GetRankDef(ctx.CharDef.Passive, passiveRank)
		local burstCount = rd.BurstCount or 2
		local burstDamage = ctx.ComputeDamage(rd.BurstDamage or 10)
		local range = (rd.Range or 42) + (if isUnion then 6 else 0)
		local speed = rd.ProjectileSpeed or 135
		local hitRadius = 3.2

		task.spawn(function()
			for i = 1, burstCount do
				if not ctx.IsActive() then
					break
				end
				local spreadAngle = (i - (burstCount + 1) * 0.5) * math.rad(6)
				local boltDir = rotateFlatDir(ctx.AimDirection, spreadAngle)
				local origin = ctx.Root.Position + boltDir * 3
				local boltCastId = ctx.CastId * 1000 + i

				ctx.FireEffect("Cast", {
					AbilityId = "AntiMagicBurst",
					CastId = boltCastId,
					CasterUserId = ctx.Player.UserId,
					BurstIndex = i,
					Origin = origin,
					Direction = boltDir,
					Speed = speed,
					Range = range,
					Union = isUnion,
				})

				task.spawn(function()
					local stopPos = CombatUtil.SimulateProjectile(origin, boltDir, speed, range, function(pos: Vector3): boolean
						local targets = CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), pos, hitRadius)
						if #targets > 0 then
							ctx.DealDamage(targets[1], burstDamage)
							return true
						end
						return false
					end)
					ctx.FireEffect("Impact", {
						AbilityId = "AntiMagicBurst",
						CastId = boltCastId,
						Position = stopPos,
					})
				end)

				if i < burstCount then
					task.wait(0.07)
				end
			end
		end)
		return
	end

	-- Modo por defecto: Tajo cuerpo a cuerpo con gran espadón de antimagia
	local range = (basic.Range or 11) + (if isUnion then 2.5 else 0)
	local damage = ctx.ComputeDamage(basic.Damage)

	ctx.FireEffect("Cast", {
		AbilityId = "AntiMagicSlash",
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Origin = ctx.Root.Position,
		Direction = ctx.AimDirection,
		Range = range,
		Union = isUnion,
	})

	for _, enemy in ipairs(ctx.GetEnemies()) do
		if CombatUtil.IsAlive(enemy) then
			local eRoot = CombatUtil.GetRoot(enemy)
			if eRoot then
				local toEnemy = CombatUtil.Flat(eRoot.Position - ctx.Root.Position)
				local dist = toEnemy.Magnitude
				local reach = range + (if CombatUtil.IsBoss(enemy) then CombatUtil.BOSS_HIT_BONUS else 0)
				if dist <= reach then
					if dist <= 4.5 or toEnemy.Unit:Dot(ctx.AimDirection) >= 0.15 then
						ctx.DealDamage(enemy, damage)
					end
				end
			end
		end
	end
end

--------------------------------------------------------------------
-- TERCERA HABILIDAD (Slot Passive, tecla F): CAMBIO DE ARMA
--------------------------------------------------------------------
function Kit.Passive(ctx: KitTypes.CastContext)
	local current = ctx.GetWeaponStance()
	local nextStance = if current == "Ranged" then "Melee" else "Ranged"
	ctx.SetWeaponStance(nextStance)

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Position = ctx.Root.Position,
		Stance = nextStance,
	})
end

--------------------------------------------------------------------
-- SKILL1: TORNADO DE ANTIMAGIA (giro rápido + tornado móvil que repele)
--------------------------------------------------------------------
function Kit.Skill1(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local hasHurricane = ctx.HasAugment(AUGMENT_HURRICANE)
	local duration = (rd.Duration or 3.5) + (if hasHurricane then 1.2 else 0)
	local baseRadius = (rd.Radius or 11.0) * (if hasHurricane then 1.25 else 1.0)
	local tickInterval = rd.TickInterval or 0.25
	local knockback = rd.KnockbackDistance or 6
	local dps = rd.Damage or 36
	local spinDuration = 0.10

	local isUnion = ctx.Character:GetAttribute("ActiveBuffId") == "DevilUnion"
	local initialRadius = baseRadius * (if isUnion then 1.2 else 1.0)

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Radius = initialRadius,
		StartedAt = workspace:GetServerTimeNow(),
		Duration = duration,
		SpinDuration = spinDuration,
		Union = isUnion,
	})

	local elapsed = 0
	local tickTimer = tickInterval -- Primer corte inmediato al activar el torbellino
	while elapsed < duration and ctx.IsActive() do
		local dt = RunService.Heartbeat:Wait()
		elapsed += dt
		tickTimer += dt

		if tickTimer >= tickInterval then
			tickTimer -= tickInterval
			local liveUnion = ctx.Character:GetAttribute("ActiveBuffId") == "DevilUnion"
			local liveRadius = baseRadius * (if liveUnion then 1.2 else 1.0)
			local tickDamage = ctx.ComputeDamage(dps * tickInterval)
			local pushDist = knockback * (if liveUnion then 1.2 else 1.0)

			for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), ctx.Root.Position, liveRadius)) do
				ctx.DealDamage(enemy, tickDamage)
				if CombatUtil.IsAlive(enemy) then
					StatusEffects.Knockback(enemy, ctx.Root.Position, pushDist, 0.18)
				end
			end
		end
	end
	if elapsed < duration then
		ctx.FireEffect("Cancel", {
			AbilityId = ctx.AbilityId,
			CastId = ctx.CastId,
			CasterUserId = ctx.Player.UserId,
		})
	end
end

--------------------------------------------------------------------
-- SKILL2: CUERNO DE TORO (carga con arrastre + incapacitación a Comunes/Élite)
--------------------------------------------------------------------
function Kit.Skill2(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local hasHorn = ctx.HasAugment(AUGMENT_RELENTLESS_HORN)
	local range = rd.Range or 28
	local impactRadius = rd.Radius or 7.5
	local stunDuration = (rd.StunDuration or 1.4) + (if hasHorn then 0.8 else 0)
	local damage = ctx.ComputeDamage((rd.Damage or 60) * (if hasHorn then 1.25 else 1.0))
	local isUnion = ctx.Character:GetAttribute("ActiveBuffId") == "DevilUnion"

	local dir = ctx.AimDirection
	local startPos = ctx.Root.Position
	local targetEndPos = CombatUtil.ClampToArena(startPos + dir * range, 4)
	local chargeDuration = 0.42
	local sweepRadius = 5.5

	local right = dir:Cross(Vector3.new(0, 1, 0))
	if right.Magnitude < 0.05 then
		right = Vector3.new(1, 0, 0)
	else
		right = right.Unit
	end

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Origin = startPos,
		Direction = dir,
		Duration = chargeDuration,
		Union = isUnion,
	})

	local dragged: { Model } = {}
	local draggedSet: { [Model]: boolean } = {}
	local damaged: { [Model]: boolean } = {}
	local elapsed = 0
	local currentPos = startPos

	while elapsed < chargeDuration and ctx.IsActive() do
		local dt = RunService.Heartbeat:Wait()
		elapsed += dt
		local alpha = math.clamp(elapsed / chargeDuration, 0, 1)
		local nextPos = startPos:Lerp(targetEndPos, alpha)
		currentPos = Vector3.new(nextPos.X, ctx.Root.Position.Y, nextPos.Z)

		ctx.Root.AssemblyLinearVelocity = Vector3.zero
		ctx.Root.CFrame = CFrame.lookAt(currentPos, currentPos + dir)

		local hitBoss = false
		for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), currentPos, sweepRadius)) do
			if CombatUtil.IsBoss(enemy) then
				-- A minijefes y jefes finales NO se les arrastra ni incapacita; solo reciben daño una vez
				hitBoss = true
				if not damaged[enemy] then
					damaged[enemy] = true
					ctx.DealDamage(enemy, damage)
				end
			elseif not draggedSet[enemy] then
				draggedSet[enemy] = true
				table.insert(dragged, enemy)
				ctx.FireEffect("BullDrag", {
					Enemy = enemy,
					CasterUserId = ctx.Player.UserId,
					Duration = math.max(0.08, chargeDuration - elapsed),
					Union = isUnion,
				})
			end
		end

		for idx, enemy in ipairs(dragged) do
			if CombatUtil.IsAlive(enemy) then
				local eRoot = CombatUtil.GetRoot(enemy)
				if eRoot then
					local lateral = ((idx - 1) % 3 - 1) * 1.8
					local carryPos = CombatUtil.ClampToArena(currentPos + dir * 4.0 + right * lateral, 3.5)
					enemy:SetAttribute("DisplacedUntil", os.clock() + 0.25)
					eRoot.AssemblyLinearVelocity = Vector3.zero
					local lookTarget = Vector3.new(currentPos.X, eRoot.Position.Y, currentPos.Z)
					local carryFlat = Vector3.new(carryPos.X, eRoot.Position.Y, carryPos.Z)
					if (lookTarget - carryFlat).Magnitude > 0.05 then
						eRoot.CFrame = CFrame.lookAt(carryFlat, lookTarget)
					else
						eRoot.CFrame = CFrame.new(carryFlat) * (eRoot.CFrame - eRoot.CFrame.Position)
					end
				end
			end
		end

		if hitBoss then
			break
		end
	end

	local impactPos = CombatUtil.ClampToArena(currentPos + dir * 2.5, 4)
	ctx.FireEffect("Impact", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Position = impactPos,
		Radius = impactRadius,
		Union = isUnion,
	})

	local stunned: { [Model]: boolean } = {}
	local function applyBullFinish(enemy: Model)
		if not CombatUtil.IsAlive(enemy) then
			return
		end
		if not damaged[enemy] then
			damaged[enemy] = true
			ctx.DealDamage(enemy, damage)
		end
		if CombatUtil.IsAlive(enemy) and not CombatUtil.IsBoss(enemy) and not stunned[enemy] then
			stunned[enemy] = true
			if StatusEffects.ApplyStun(enemy, stunDuration) then
				local eRoot = CombatUtil.GetRoot(enemy)
				if eRoot then
					ctx.FireEffect("Stun", {
						Enemy = enemy,
						Position = eRoot.Position,
						Duration = stunDuration,
					})
				end
			end
		end
	end

	for _, enemy in ipairs(dragged) do
		applyBullFinish(enemy)
	end
	for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), impactPos, impactRadius)) do
		applyBullFinish(enemy)
	end
end

--------------------------------------------------------------------
-- ULTIMATE: UNIÓN (potencia habilidades físicas + inmunidad a ataques mágicos/especiales)
--------------------------------------------------------------------
function Kit.Ultimate(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local hasTrueUnion = ctx.HasAugment(AUGMENT_TRUE_UNION)
	local duration = (rd.Duration or 10.0) + (if hasTrueUnion then 4.0 else 0)
	local powerBoost = (rd.PowerBoost or 0.40) + (if hasTrueUnion then 0.20 else 0)
	local atkSpeedBoost = rd.AttackSpeedBoost or 0.25
	local speedBonus = rd.WalkSpeedBonus or 5

	ctx.ApplyPowerBuff(duration, powerBoost, atkSpeedBoost, 1.0)
	ctx.Character:SetAttribute("ActiveBuffId", "DevilUnion")
	ctx.Character:SetAttribute("MagicImmune", true)
	task.spawn(UnionAppearance.Apply, ctx.Character)

	local myToken = (unionTokens[ctx.Player] or 0) + 1
	unionTokens[ctx.Player] = myToken

	local hum = ctx.Humanoid
	hum.WalkSpeed += speedBonus

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		Position = ctx.Root.Position,
		Duration = duration,
		CasterUserId = ctx.Player.UserId,
	})

	task.delay(duration, function()
		if unionTokens[ctx.Player] ~= myToken then
			return
		end
		if hum.Parent then
			hum.WalkSpeed = math.max(16, hum.WalkSpeed - speedBonus)
		end
		if ctx.Character.Parent then
			if ctx.Character:GetAttribute("ActiveBuffId") == "DevilUnion" then
				ctx.Character:SetAttribute("ActiveBuffId", nil)
			end
			if ctx.Character:GetAttribute("MagicImmune") == true then
				ctx.Character:SetAttribute("MagicImmune", nil)
			end
		end
	end)
end

return Kit
