--!strict
-- Kit del Elegido del Viento (BC_WindSpirit, inspirado en Yuno de Black Clover):
--   Innata   — Amado por el maná: regeneración superior, potenciada en el aire y zonas abiertas (HeroRuntime).
--   Básico   — Saeta de Viento: proyectil rápido de viento esmeralda (carga Bendición de Sylph).
--   Passive  — Bendición de Sylph: cada 3 ataques o habilidades acertados, Bell dispara una ráfaga extra que empuja.
--   Skill1   — Media luna Kamaitachi (CD 6 s): arco creciente que atraviesa enemigos y rompe obstáculos frágiles.
--   Skill2   — Halcón Blanco (CD 12 s): vuelo rápido sobre un halcón pasando por encima de obstáculos y dañando al paso.
--   Ultimate — Inmersión Espiritual (10 s): fusión con Sylph (Bc_WindSpirit_AlternateForm), vuelo libre,
--              velocidad extra, recarga 2x y disparo de una gran flecha perforante al terminar (o al reactivar R).
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityMath = require(Shared:WaitForChild("AbilityMath"))

local CombatFolder = script.Parent.Parent
local KitTypes = require(CombatFolder:WaitForChild("KitTypes"))
local CombatUtil = require(CombatFolder:WaitForChild("CombatUtil"))
local StatusEffects = require(CombatFolder:WaitForChild("StatusEffects"))
local DiveAppearance = require(CombatFolder.Parent:WaitForChild("WindSpiritDiveAppearance"))

local DEFAULT_DIVE_FLIGHT_HEIGHT = 3.8

type DiveSession = {
	Token: number,
	StartedAt: number,
	Fired: boolean,
	TriggerFinale: (overrideDir: Vector3?) -> (),
	CancelSilent: () -> (),
}

type SavedCollisionMap = { [BasePart]: boolean }

local sylphStacks: { [Player]: number } = {}
local flightHeightApplied: { [Model]: number } = {}
local savedCollisions: { [Model]: SavedCollisionMap } = {}
local moveBuffApplied: { [Model]: number } = {}
local hawkTokens: { [Player]: number } = {}
local diveTokenCounter = 0
local activeDives: { [Player]: DiveSession } = {}

local Kit: KitTypes.CharacterKit = {}

--------------------------------------------------------------------
-- Utilidades de vuelo, velocidad y obstáculos frágiles
--------------------------------------------------------------------
local function setLimbCollisionBypass(character: Model, bypass: boolean)
	if bypass then
		if savedCollisions[character] then
			return
		end
		local map: SavedCollisionMap = {}
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
				map[child] = child.CanCollide
				child.CanCollide = false
			end
		end
		savedCollisions[character] = map
	else
		local map = savedCollisions[character]
		if not map then
			return
		end
		savedCollisions[character] = nil
		for part, wasCollidable in pairs(map) do
			if part.Parent then
				part.CanCollide = wasCollidable
			end
		end
	end
end

local function setFlightState(character: Model, humanoid: Humanoid, active: boolean, targetHeight: number)
	local currentApplied = flightHeightApplied[character] or 0
	if active then
		local desired = math.max(0, targetHeight)
		local delta = desired - currentApplied
		if math.abs(delta) > 0.001 then
			humanoid.HipHeight = math.max(0, humanoid.HipHeight + delta)
			flightHeightApplied[character] = desired
		end
		character:SetAttribute("WindFlightActive", true)
		character:SetAttribute("FlightGroundOffset", desired)
		setLimbCollisionBypass(character, true)
	else
		if currentApplied > 0 then
			humanoid.HipHeight = math.max(0, humanoid.HipHeight - currentApplied)
		end
		flightHeightApplied[character] = nil
		character:SetAttribute("WindFlightActive", nil)
		character:SetAttribute("FlightGroundOffset", nil)
		setLimbCollisionBypass(character, false)
	end
end

local function setDiveMoveBuff(humanoid: Humanoid, bonus: number)
	local old = moveBuffApplied[humanoid.Parent :: Model] or 0
	local char = humanoid.Parent
	if not char or not char:IsA("Model") then
		return
	end
	local delta = bonus - old
	if math.abs(delta) < 0.001 then
		return
	end
	local currentAttr = (humanoid:GetAttribute("MoveBuff") :: number?) or 0
	local nextAttr = currentAttr + delta
	humanoid:SetAttribute("MoveBuff", if math.abs(nextAttr) > 0.001 then nextAttr else nil)
	if bonus > 0 then
		moveBuffApplied[char] = bonus
	else
		moveBuffApplied[char] = nil
	end
end

local function writeSylphStacks(player: Player, character: Model?, value: number)
	sylphStacks[player] = value
	player:SetAttribute("SylphStacks", value)
	if character and character.Parent then
		character:SetAttribute("SylphStacks", value)
	end
end

local function breakObstaclesAndNotify(ctx: KitTypes.CastContext, pos: Vector3, radius: number)
	local broken = CombatUtil.BreakFragileObstacles(pos, radius)
	for _, info in ipairs(broken) do
		ctx.FireEffect("FragileBreak", {
			Position = info.Position,
			Color = info.Color,
		})
	end
end

-- Carga Bendición de Sylph al acertar básicos o habilidades (Q / E / flecha final)
local function recordLandedAttack(ctx: KitTypes.CastContext, primaryTarget: Model)
	local passiveRank = ctx.GetAbilityRank("Passive")
	if passiveRank <= 0 then
		return
	end
	local rd = AbilityMath.GetEffectiveRank(ctx.CharDef.Passive, passiveRank, ctx.HasAugment)
	local needed = rd.HitsRequired or 3
	local nextStacks = (sylphStacks[ctx.Player] or 0) + 1

	if nextStacks >= needed then
		writeSylphStacks(ctx.Player, ctx.Character, 0)
		local targetRoot = CombatUtil.GetRoot(primaryTarget)
		if not targetRoot then
			return
		end
		local targetPos = targetRoot.Position
		local gustRadius = rd.Radius or 6.0
		local gustDamage = ctx.ComputeDamage(rd.Damage or 24, "Special")
		local knockback = rd.KnockbackDistance or 5

		ctx.FireEffect("Cast", {
			AbilityId = "SylphGust",
			CastId = ctx.CastId,
			CasterUserId = ctx.Player.UserId,
			Origin = ctx.Root.Position,
			Position = targetPos,
			Radius = gustRadius,
			SpiritDive = ctx.Character:GetAttribute("ActiveBuffId") == "SpiritDive",
		})

		for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), targetPos, gustRadius)) do
			ctx.DealDamage(enemy, gustDamage)
			if CombatUtil.IsAlive(enemy) then
				StatusEffects.Knockback(enemy, ctx.Root.Position, knockback, 0.18)
			end
		end
	else
		writeSylphStacks(ctx.Player, ctx.Character, nextStacks)
	end
end

--------------------------------------------------------------------
-- Limpieza por fin de sala o fin de run
--------------------------------------------------------------------
function Kit.Reset(player: Player, endRun: boolean)
	local dive = activeDives[player]
	if dive then
		dive.CancelSilent()
	end
	hawkTokens[player] = (hawkTokens[player] or 0) + 1

	local char = player.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			setFlightState(char, hum, false, 0)
			setDiveMoveBuff(hum, 0)
		else
			flightHeightApplied[char] = nil
			setLimbCollisionBypass(char, false)
			moveBuffApplied[char] = nil
		end
		if char:GetAttribute("ActiveBuffId") == "SpiritDive" then
			char:SetAttribute("ActiveBuffId", nil)
		end
	end

	if endRun then
		writeSylphStacks(player, char, 0)
		sylphStacks[player] = nil
		hawkTokens[player] = nil
	end
end

--------------------------------------------------------------------
-- ATAQUE BÁSICO: Saeta de Viento (proyectil rápido esmeralda)
--------------------------------------------------------------------
function Kit.BasicAttack(ctx: KitTypes.CastContext)
	local basic = AbilityMath.GetBasicAttack(ctx.CharDef)
	local isDive = ctx.Character:GetAttribute("ActiveBuffId") == "SpiritDive"
	local range = (basic.Range or 48) + (if isDive then 6 else 0)
	local speed = basic.ProjectileSpeed or 140
	local hitRadius = basic.HitRadius or 4.2
	local damage = ctx.ComputeDamage(basic.Damage, "Special")
	local origin = ctx.Root.Position + ctx.AimDirection * 2.8

	ctx.FireEffect("Cast", {
		AbilityId = "WindArrow",
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Origin = origin,
		Direction = ctx.AimDirection,
		Speed = speed,
		Range = range,
		SpiritDive = isDive,
	})

	task.spawn(function()
		local hitTarget: Model? = nil
		local stopPos = CombatUtil.SimulateProjectile(origin, ctx.AimDirection, speed, range, function(pos: Vector3): boolean
			local targets = CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), pos, hitRadius)
			if #targets > 0 then
				hitTarget = targets[1]
				return true
			end
			return false
		end)

		if hitTarget and ctx.IsActive() then
			if ctx.DealDamage(hitTarget, damage) then
				recordLandedAttack(ctx, hitTarget)
			end
		end

		ctx.FireEffect("Impact", {
			AbilityId = "WindArrow",
			CastId = ctx.CastId,
			Position = stopPos,
			SpiritDive = isDive,
		})
	end)
end

--------------------------------------------------------------------
-- SKILL1 (Q): Media luna Kamaitachi (CD 6 s — perfora y rompe obstáculos frágiles)
--------------------------------------------------------------------
function Kit.Skill1(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local range = rd.Range or 64
	local radius = rd.Radius or 6.5
	local speed = rd.ProjectileSpeed or 115
	local damage = ctx.ComputeDamage(rd.Damage or 48, "Special")
	local isDive = ctx.Character:GetAttribute("ActiveBuffId") == "SpiritDive"
	local dir = ctx.AimDirection
	local origin = ctx.Root.Position + dir * 3.0

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Origin = origin,
		Direction = dir,
		Range = range,
		Radius = radius,
		Speed = speed,
		SpiritDive = isDive,
	})

	task.spawn(function()
		local hitSet: { [Model]: boolean } = {}
		local chargedSylph = false

		local stopPos = CombatUtil.SimulateProjectile(origin, dir, speed, range, function(pos: Vector3): boolean
			breakObstaclesAndNotify(ctx, pos, radius)
			for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), pos, radius)) do
				if not hitSet[enemy] then
					hitSet[enemy] = true
					if ctx.DealDamage(enemy, damage) then
						if not chargedSylph then
							chargedSylph = true
							recordLandedAttack(ctx, enemy)
						end
						local eRoot = CombatUtil.GetRoot(enemy)
						if eRoot then
							ctx.FireEffect("Impact", {
								AbilityId = ctx.AbilityId,
								CastId = ctx.CastId,
								Position = eRoot.Position,
								SpiritDive = isDive,
							})
						end
					end
				end
			end
			return false -- Atraviesa a todos los enemigos y obstáculos frágiles
		end)

		breakObstaclesAndNotify(ctx, stopPos, radius)
	end)
end

--------------------------------------------------------------------
-- SKILL2 (E): Halcón Blanco (CD 12 s — vuelo veloz sobre obstáculos dañando al paso)
--------------------------------------------------------------------
function Kit.Skill2(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local range = rd.Range or 36
	local sweepRadius = rd.Radius or 6.5
	local duration = rd.Duration or 0.68
	local flightH = rd.FlightHeight or 4.0
	local knockback = rd.KnockbackDistance or 4
	local damage = ctx.ComputeDamage(rd.Damage or 62, "Special")
	local isDive = ctx.Character:GetAttribute("ActiveBuffId") == "SpiritDive"
	local dir = ctx.AimDirection

	local myToken = (hawkTokens[ctx.Player] or 0) + 1
	hawkTokens[ctx.Player] = myToken

	local startPos = ctx.Root.Position
	local targetEndPos = CombatUtil.ClampToArena(startPos + dir * range, 4)

	local priorOffset = flightHeightApplied[ctx.Character] or 0
	setFlightState(ctx.Character, ctx.Humanoid, true, math.max(flightH, priorOffset))

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Origin = startPos,
		Direction = dir,
		Duration = duration,
		Radius = sweepRadius,
		SpiritDive = isDive,
	})

	local hitSet: { [Model]: boolean } = {}
	local chargedSylph = false
	local elapsed = 0
	local currentPos = startPos

	while elapsed < duration and ctx.IsActive() and hawkTokens[ctx.Player] == myToken do
		local dt = RunService.Heartbeat:Wait()
		elapsed += dt
		local alpha = math.clamp(elapsed / duration, 0, 1)
		local eased = 1 - (1 - alpha) * (1 - alpha) * 0.35
		local nextFlat = startPos:Lerp(targetEndPos, math.clamp(alpha * 0.65 + eased * 0.35, 0, 1))
		currentPos = Vector3.new(nextFlat.X, ctx.Root.Position.Y, nextFlat.Z)

		ctx.Root.AssemblyLinearVelocity = Vector3.zero
		ctx.Root.CFrame = CFrame.lookAt(currentPos, currentPos + dir)

		breakObstaclesAndNotify(ctx, currentPos, sweepRadius)

		for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), currentPos, sweepRadius)) do
			if not hitSet[enemy] then
				hitSet[enemy] = true
				if ctx.DealDamage(enemy, damage) then
					if not chargedSylph then
						chargedSylph = true
						recordLandedAttack(ctx, enemy)
					end
					if CombatUtil.IsAlive(enemy) then
						StatusEffects.Knockback(enemy, currentPos, knockback, 0.16)
					end
				end
			end
		end
	end

	-- Restaura la altura de vuelo correspondiente (sigue volando si Inmersión Espiritual está activa)
	if ctx.Character.Parent and ctx.Humanoid.Parent then
		if ctx.Character:GetAttribute("ActiveBuffId") == "SpiritDive" then
			setFlightState(ctx.Character, ctx.Humanoid, true, DEFAULT_DIVE_FLIGHT_HEIGHT)
		else
			setFlightState(ctx.Character, ctx.Humanoid, false, 0)
		end
	end

	ctx.FireEffect("Impact", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Position = currentPos,
		SpiritDive = ctx.Character:GetAttribute("ActiveBuffId") == "SpiritDive",
	})
end

--------------------------------------------------------------------
-- ULTIMATE (R): Inmersión Espiritual (10 s) + Gran Flecha de Viento al terminar o reactivar R
--------------------------------------------------------------------
function Kit.TryRecastUltimate(player: Player, _character: Model, _aimPoint: Vector3, aimDirection: Vector3): boolean
	local session = activeDives[player]
	if not session or session.Fired then
		return false
	end
	if os.clock() - session.StartedAt < 0.45 then
		return false
	end
	task.spawn(session.TriggerFinale, aimDirection)
	return true
end

function Kit.Ultimate(ctx: KitTypes.CastContext)
	local existing = activeDives[ctx.Player]
	if existing then
		existing.CancelSilent()
	end

	local rd = ctx.RankDef
	local duration = rd.Duration or 10.0
	local cdMult = rd.CooldownSpeedMult or 2.0
	local speedBonus = rd.WalkSpeedBonus or 6
	local powerBoost = rd.PowerBoost or 0.20
	local atkSpeedBoost = rd.AttackSpeedBoost or 0.15
	local flightH = rd.FlightHeight or DEFAULT_DIVE_FLIGHT_HEIGHT
	local arrowRange = rd.FinalArrowRange or 100
	local arrowRadius = rd.FinalArrowRadius or 7.5
	local arrowSpeed = rd.FinalArrowSpeed or 135
	local arrowKnockback = rd.KnockbackDistance or 12
	local arrowBaseDamage = rd.FinalArrowDamage or 190
	local chargeTime = 0.28

	diveTokenCounter += 1
	local myToken = diveTokenCounter

	ctx.ApplyPowerBuff(duration, powerBoost, atkSpeedBoost, 1.0)
	ctx.ApplyCooldownAcceleration(cdMult, duration)
	ctx.Character:SetAttribute("ActiveBuffId", "SpiritDive")
	setFlightState(ctx.Character, ctx.Humanoid, true, flightH)
	setDiveMoveBuff(ctx.Humanoid, speedBonus)
	task.spawn(DiveAppearance.Apply, ctx.Character)

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Position = ctx.Root.Position,
		Duration = duration,
	})

	local session: DiveSession
	local function cleanupTransform()
		if ctx.Humanoid.Parent then
			setDiveMoveBuff(ctx.Humanoid, 0)
			if ctx.Character.Parent then
				setFlightState(ctx.Character, ctx.Humanoid, false, 0)
			end
		end
		if ctx.Character.Parent and ctx.Character:GetAttribute("ActiveBuffId") == "SpiritDive" then
			ctx.Character:SetAttribute("ActiveBuffId", nil)
		end
		ctx.FireEffect("End", {
			AbilityId = ctx.AbilityId,
			CastId = ctx.CastId,
			CasterUserId = ctx.Player.UserId,
		})
	end

	session = {
		Token = myToken,
		StartedAt = os.clock(),
		Fired = false,
		CancelSilent = function()
			if session.Fired then
				return
			end
			session.Fired = true
			if activeDives[ctx.Player] == session then
				activeDives[ctx.Player] = nil
			end
			ctx.EndCooldownAcceleration()
			cleanupTransform()
		end,
		TriggerFinale = function(overrideDir: Vector3?)
			if session.Fired then
				return
			end
			session.Fired = true
			if activeDives[ctx.Player] == session then
				activeDives[ctx.Player] = nil
			end
			ctx.EndCooldownAcceleration()

			if ctx.IsActive() then
				local arrowDir = if overrideDir and overrideDir.Magnitude > 0.05
					then overrideDir.Unit
					else ctx.GetLatestAimDirection()

				ctx.Root.CFrame = CFrame.lookAt(ctx.Root.Position, ctx.Root.Position + arrowDir)
				ctx.Humanoid:SetAttribute("MoveCastScale", 0.35)
				ctx.FireEffect("Charge", {
					AbilityId = "SpiritStormArrow",
					CastId = ctx.CastId,
					CasterUserId = ctx.Player.UserId,
					Position = ctx.Root.Position,
					Direction = arrowDir,
					Duration = chargeTime,
				})

				task.wait(chargeTime)
				if ctx.Humanoid.Parent then
					ctx.Humanoid:SetAttribute("MoveCastScale", nil)
				end

				if ctx.IsActive() then
					local finalDir = ctx.GetLatestAimDirection()
					if overrideDir and overrideDir.Magnitude > 0.05 then
						finalDir = overrideDir.Unit
					end
					local origin = ctx.Root.Position + finalDir * 3.5
					local finalDamage = ctx.ComputeDamage(arrowBaseDamage, "Special")

					ctx.FireEffect("Cast", {
						AbilityId = "SpiritStormArrow",
						CastId = ctx.CastId,
						CasterUserId = ctx.Player.UserId,
						Origin = origin,
						Direction = finalDir,
						Range = arrowRange,
						Radius = arrowRadius,
						Speed = arrowSpeed,
					})

					task.spawn(function()
						local hitSet: { [Model]: boolean } = {}
						local chargedSylph = false
						local stopPos = CombatUtil.SimulateProjectile(origin, finalDir, arrowSpeed, arrowRange, function(pos: Vector3): boolean
							breakObstaclesAndNotify(ctx, pos, arrowRadius)
							for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), pos, arrowRadius)) do
								if not hitSet[enemy] then
									hitSet[enemy] = true
									if ctx.DealDamage(enemy, finalDamage) then
										if not chargedSylph then
											chargedSylph = true
											recordLandedAttack(ctx, enemy)
										end
										if CombatUtil.IsAlive(enemy) then
											StatusEffects.Knockback(enemy, pos, arrowKnockback, 0.25)
										end
									end
								end
							end
							return false -- Gran flecha perforante de línea recta
						end)
						breakObstaclesAndNotify(ctx, stopPos, arrowRadius)
					end)
				end
			end

			cleanupTransform()
		end,
	}

	activeDives[ctx.Player] = session

	-- Disparo automático al finalizar los 10 s (restando el breve tensado del arco)
	task.delay(math.max(0.1, duration - chargeTime), function()
		if activeDives[ctx.Player] == session and not session.Fired then
			session.TriggerFinale(nil)
		end
	end)
end

return Kit
