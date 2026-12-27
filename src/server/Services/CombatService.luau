--!strict
-- Servicio autoritativo de combate: recibe INTENCIONES del cliente (slot + punto de apuntado), valida
-- (vida, run, rango desbloqueado, enfriamiento, maná con Seis Ojos/innata) y despacha al kit del personaje.
-- También ejecuta el ataque básico genérico, la pasiva periódica y el Dash de ítems anime.
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local AbilityMath = require(Shared:WaitForChild("AbilityMath"))
local Items = require(Shared:WaitForChild("Definitions"):WaitForChild("Items"))

local CombatFolder = script.Parent:WaitForChild("Combat")
local KitTypes = require(CombatFolder:WaitForChild("KitTypes"))
local CombatUtil = require(CombatFolder:WaitForChild("CombatUtil"))
local HeroRuntime = require(CombatFolder:WaitForChild("HeroRuntime"))
local StatusEffects = require(CombatFolder:WaitForChild("StatusEffects"))
local KitsFolder = CombatFolder:WaitForChild("Kits")

local CombatService = {}

-- Contexto de run que GameServer provee (evita dependencias circulares)
export type RunContext = {
	InRun: boolean,
	CombatOpen: boolean?,
	DamageMult: number,
	CooldownMult: number,
	PhysicalDamageMult: number?,
	SpecialDamageMult: number?,
	AttackSpeedBonus: number?,
	CritChance: number?,
	CritDamageBonus: number?,
	LifestealPercent: number?,
	ExplosiveProcChance: number?,
	ExplosiveRadius: number?,
	ExplosiveDamageRatio: number?,
	OnHitSlowPercent: number?,
	OnHitSlowDuration: number?,
	DashDistanceBonusMult: number?,
}

local abilityEffectRemote: RemoteEvent? = nil
local getRunContext: ((player: Player) -> RunContext?)? = nil
local getEnemies: () -> { Model } = function()
	return {}
end

local kitCache: { [string]: KitTypes.CharacterKit } = {}
local latestAimDirections: { [Player]: Vector3 } = {}
local castCounter = 0
local passiveTimers: { [Player]: number } = {}

local VALID_CAST_SLOTS: { [string]: Types.CastSlot } = {
	BasicAttack = "BasicAttack",
	Passive = "Passive",
	Skill1 = "Skill1",
	Skill2 = "Skill2",
	Ultimate = "Ultimate",
}

local VALID_UPGRADE_SLOTS: { [string]: Types.UpgradableSlot } = {
	Passive = "Passive",
	Skill1 = "Skill1",
	Skill2 = "Skill2",
	Ultimate = "Ultimate",
}

--------------------------------------------------------------------
-- Utilidades internas
--------------------------------------------------------------------
local function fireAll(kind: string, data: { [string]: any })
	if abilityEffectRemote then
		abilityEffectRemote:FireAllClients(kind, data)
	end
end

local function fireOne(player: Player, kind: string, data: { [string]: any })
	if abilityEffectRemote then
		abilityEffectRemote:FireClient(player, kind, data)
	end
end

local function nextCastId(): number
	castCounter += 1
	return castCounter
end

local function loadKit(charDef: Types.CharacterDef): KitTypes.CharacterKit?
	local moduleName = charDef.KitModule
	if not moduleName then
		return nil
	end
	local cached = kitCache[moduleName]
	if cached then
		return cached
	end
	local moduleScript = KitsFolder:FindFirstChild(moduleName)
	if not moduleScript or not moduleScript:IsA("ModuleScript") then
		warn("[CombatService] No existe el kit: " .. moduleName)
		return nil
	end
	local kit = (require :: any)(moduleScript) :: KitTypes.CharacterKit
	kitCache[moduleName] = kit
	return kit
end

local function isFiniteVector(v: Vector3): boolean
	return v == v and v.Magnitude < 1e5
end

type CasterParts = { Character: Model, Root: BasePart, Humanoid: Humanoid }

local function getCasterParts(player: Player): CasterParts?
	local char = player.Character
	if not char then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then
		return nil
	end
	return { Character = char, Root = root, Humanoid = hum }
end

local function dealDamage(player: Player, enemy: Model, amount: number, isSecondaryProc: boolean?): boolean
	if not CombatUtil.IsAlive(enemy) then
		return false
	end
	local hum = enemy:FindFirstChildOfClass("Humanoid")
	local root = CombatUtil.GetRoot(enemy)
	if not hum or not root then
		return false
	end

	local run = getRunContext and getRunContext(player)
	local finalAmount = amount
	local isCrit = false

	-- Crítico por ítems (no se encadena en explosiones secundarias)
	if not isSecondaryProc and run and (run.CritChance or 0) > 0 then
		if math.random() < math.min(0.75, run.CritChance :: number) then
			isCrit = true
			finalAmount *= (1 + math.max(0.25, run.CritDamageBonus or 0.50))
		end
	end

	finalAmount *= (enemy:GetAttribute("HeroDamageScale") :: number?) or 1
	hum:TakeDamage(finalAmount)
	fireAll("Hit", {
		Position = root.Position + Vector3.new(0, 2.5, 0),
		Damage = math.floor(finalAmount + 0.5),
		IsCrit = isCrit,
		CasterUserId = player.UserId,
	})

	-- Robo de vida por ítems (ej. Colmillo de Bestia Maldita)
	if run and (run.LifestealPercent or 0) > 0 then
		local parts = getCasterParts(player)
		if parts and parts.Humanoid.Health > 0 and parts.Humanoid.Health < parts.Humanoid.MaxHealth then
			local heal = finalAmount * math.min(0.35, run.LifestealPercent :: number)
			parts.Humanoid.Health = math.min(parts.Humanoid.MaxHealth, parts.Humanoid.Health + heal)
		end
	end

	-- Efectos al impactar (solo en golpes principales para evitar bucles infinitos)
	if not isSecondaryProc and run then
		local slowPct = run.OnHitSlowPercent or 0
		if slowPct > 0 then
			local slowDur = run.OnHitSlowDuration or 2.0
			StatusEffects.ApplySlow(enemy, "ItemIce_" .. player.UserId, slowPct, slowPct, slowDur)
		end

		local procChance = run.ExplosiveProcChance or 0
		if procChance > 0 and math.random() < math.min(0.60, procChance) then
			local radius = run.ExplosiveRadius or 10
			local ratio = run.ExplosiveDamageRatio or 0.45
			local blastDmg = finalAmount * ratio
			fireAll("ItemExplosion", {
				Position = root.Position,
				Radius = radius,
			})
			for _, nearby in ipairs(CombatUtil.GetEnemiesInRadius(getEnemies(), root.Position, radius)) do
				if nearby ~= enemy and CombatUtil.IsAlive(nearby) then
					dealDamage(player, nearby, blastDmg, true)
				end
			end
		end
	end

	return true
end

local function isActive(player: Player): boolean
	local run = getRunContext and getRunContext(player)
	return run ~= nil and run.InRun and getCasterParts(player) ~= nil
end

--------------------------------------------------------------------
-- Inicialización (llamada por GameServer)
--------------------------------------------------------------------
function CombatService.Init(
	effectRemote: RemoteEvent,
	runContextProvider: (player: Player) -> RunContext?,
	enemiesProvider: () -> { Model }
)
	abilityEffectRemote = effectRemote
	getRunContext = runContextProvider
	getEnemies = enemiesProvider
end

local function buildCastContext(
	player: Player,
	st: HeroRuntime.HeroState,
	parts: CasterParts,
	run: RunContext,
	slot: Types.CastSlot,
	abilityId: string,
	rank: number,
	rankDef: Types.AbilityRankDef,
	aimPoint: Vector3,
	dir: Vector3,
	manaSpent: number
): KitTypes.CastContext
	local charDef = st.CharDef
	local damageMult = run.DamageMult
	local equippedSkinId = (player:GetAttribute("EquippedSkinId") :: string?) or ""
	local defaultDamageType: Types.DamageType = "Special"
	if slot == "BasicAttack" then
		local basic = AbilityMath.GetBasicAttack(charDef, st.WeaponStance)
		defaultDamageType = AbilityMath.GetBasicAttackDamageType(basic)
	else
		local upgradeSlot = VALID_UPGRADE_SLOTS[slot]
		if upgradeSlot then
			local ability = AbilityMath.GetAbility(charDef, upgradeSlot, st.WeaponStance)
			defaultDamageType = AbilityMath.GetAbilityDamageType(ability)
		end
	end
	return {
		Player = player,
		Character = parts.Character,
		Root = parts.Root,
		Humanoid = parts.Humanoid,
		CharDef = charDef,
		Level = st.Level,
		Rank = rank,
		RankDef = rankDef,
		GetEnemies = getEnemies,
		FireEffect = function(kind: string, data: { [string]: any })
			if data.SkinId == nil then
				data.SkinId = equippedSkinId
			end
			if data.Slot == nil then
				data.Slot = slot
			end
			if kind == "AttackMotion" then
				fireOne(player, kind, data)
			else
				fireAll(kind, data)
			end
		end,
		HasAugment = function(augmentId: string): boolean
			return HeroRuntime.HasAugment(st, augmentId)
		end,
		AbilityId = abilityId,
		CastId = nextCastId(),
		AimPoint = aimPoint,
		AimDirection = dir,
		ManaSpent = manaSpent,
		ComputeDamage = function(baseDamage: number, damageTypeOverride: Types.DamageType?): number
			local resolvedType = damageTypeOverride or defaultDamageType
			local typeMult = if resolvedType == "Physical"
				then (run.PhysicalDamageMult or 1)
				else (run.SpecialDamageMult or 1)
			local liveMult = damageMult * typeMult * HeroRuntime.GetPowerBuffMult(st)
			return AbilityMath.ComputeDamage(charDef, st.Level, baseDamage, liveMult, resolvedType)
		end,
		GetBasicAttackDamage = function(): number
			local basic = AbilityMath.GetBasicAttack(charDef, st.WeaponStance)
			local basicType = AbilityMath.GetBasicAttackDamageType(basic)
			local typeMult = if basicType == "Physical"
				then (run.PhysicalDamageMult or 1)
				else (run.SpecialDamageMult or 1)
			local liveMult = damageMult * typeMult * HeroRuntime.GetPowerBuffMult(st)
			return AbilityMath.ComputeDamage(
				charDef,
				st.Level,
				basic.Damage,
				liveMult,
				basicType
			)
		end,
		ApplyPowerBuff = function(
			duration: number,
			powerBoost: number,
			attackSpeedBoost: number,
			healthRegenMult: number
		)
			HeroRuntime.ApplyPowerBuff(st, duration, powerBoost, attackSpeedBoost, healthRegenMult)
		end,
		ApplyCooldownAcceleration = function(rateMult: number, duration: number)
			local updated = HeroRuntime.ApplyCooldownAcceleration(st, rateMult, duration)
			for slotKey, newRem in pairs(updated) do
				fireOne(player, "Cooldown", { Slot = slotKey, Duration = newRem })
			end
		end,
		EndCooldownAcceleration = function()
			local updated = HeroRuntime.EndCooldownAcceleration(st)
			for slotKey, newRem in pairs(updated) do
				fireOne(player, "Cooldown", { Slot = slotKey, Duration = newRem })
			end
		end,
		GetLatestAimDirection = function(): Vector3
			local saved = latestAimDirections[player]
			if saved and saved.Magnitude > 0.05 then
				return saved.Unit
			end
			local look = CombatUtil.Flat(parts.Root.CFrame.LookVector)
			return if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
		end,
		DealDamage = function(enemy: Model, amount: number): boolean
			return dealDamage(player, enemy, amount)
		end,
		RestoreMana = function(amount: number)
			HeroRuntime.RestoreMana(st, amount)
		end,
		IsActive = function(): boolean
			if HeroRuntime.Get(player) ~= st or player.Character ~= parts.Character then
				return false
			end
			if charDef.Innate and charDef.Innate.PossessedKit then
				local live = getRunContext and getRunContext(player)
				return live ~= nil and live.InRun and live.CombatOpen == true and parts.Humanoid.Health > 0
					and parts.Root.Parent == parts.Character and CombatUtil.IsInsideArena(parts.Root.Position, 10)
			end
			return isActive(player)
		end,
		GetAbilityRank = function(targetSlot: Types.UpgradableSlot): number
			return st.Ranks[targetSlot] or 0
		end,
		GetWeaponStance = function(): string
			return HeroRuntime.GetWeaponStance(st)
		end,
		SetWeaponStance = function(stance: string)
			HeroRuntime.SetWeaponStance(st, stance)
		end,
	}
end

--------------------------------------------------------------------
-- Ataque básico (personalizado en el kit o proyectil genérico por defecto)
--------------------------------------------------------------------
local function executeKit(callback: (KitTypes.CastContext) -> (), ctx: KitTypes.CastContext, slot: string)
	local result = table.pack(pcall(callback, ctx))
	if not result[1] then
		warn(string.format("[CombatService] Error en %s.%s: %s", ctx.CharDef.Id, slot, tostring(result[2])))
	end
end

local function castBasicAttack(
	player: Player,
	st: HeroRuntime.HeroState,
	parts: CasterParts,
	run: RunContext,
	aimPoint: Vector3,
	dir: Vector3
)
	local basic = AbilityMath.GetBasicAttack(st.CharDef, st.WeaponStance)
	local key = "BasicAttack"
	if not HeroRuntime.IsReady(st, key) then
		return
	end
	local atkSpeedBonus = math.max(0, run.AttackSpeedBonus or 0)
	local cooldown = AbilityMath.ComputeBasicAttackCooldown(
		st.CharDef,
		st.Level,
		basic.Cooldown,
		HeroRuntime.GetBasicCooldownMult(st) / (1 + atkSpeedBonus),
		run.CooldownMult
	)
	HeroRuntime.StartCooldown(st, key, cooldown)
	fireOne(player, "Cooldown", {
		Slot = key, Duration = cooldown,
		ReadyAt = if st.CharDef.Id == "JJK_Vessel" then workspace:GetServerTimeNow() + cooldown else nil,
	})

	local kit = loadKit(st.CharDef)
	if kit and kit.BasicAttack then
		parts.Root.CFrame = CFrame.lookAt(parts.Root.Position, parts.Root.Position + dir)
		local ctx = buildCastContext(player, st, parts, run, "BasicAttack", basic.Id, 1, {}, aimPoint, dir, 0)
		task.spawn(executeKit, kit.BasicAttack, ctx, "BasicAttack")
		return
	end

	local castId = nextCastId()
	local origin = parts.Root.Position + dir * 3
	local buffMult = HeroRuntime.GetPowerBuffMult(st)
	local basicType = AbilityMath.GetBasicAttackDamageType(basic)
	local typeMult = if basicType == "Physical"
		then (run.PhysicalDamageMult or 1)
		else (run.SpecialDamageMult or 1)
	local damage = AbilityMath.ComputeDamage(
		st.CharDef,
		st.Level,
		basic.Damage,
		run.DamageMult * typeMult * buffMult,
		basicType
	)
	local boltColor = if buffMult > 1.01 then Color3.fromRGB(255, 205, 55) else basic.Color
	fireOne(player, "AttackMotion", { Direction = dir, Character = player.Character })

	local equippedSkinId = (player:GetAttribute("EquippedSkinId") :: string?) or ""
	fireAll("Cast", {
		AbilityId = basic.Id,
		Slot = "BasicAttack",
		SkinId = equippedSkinId,
		Kind = "BasicAttack",
		CastId = castId,
		Origin = origin,
		Direction = dir,
		Speed = basic.ProjectileSpeed,
		Range = basic.Range,
		Color = boltColor,
	})

	task.spawn(function()
		local stopPos = CombatUtil.SimulateProjectile(origin, dir, basic.ProjectileSpeed, basic.Range, function(pos: Vector3): boolean
			local targets = CombatUtil.GetEnemiesInRadius(getEnemies(), pos, basic.HitRadius)
			if #targets > 0 then
				dealDamage(player, targets[1], damage)
				return true
			end
			return false
		end)
		fireAll("Impact", { AbilityId = basic.Id, CastId = castId, Position = stopPos, Radius = 2 })
	end)
end

--------------------------------------------------------------------
-- Lanzamiento de habilidades (Remote CastAbility)
--------------------------------------------------------------------
function CombatService.HandleCast(player: Player, rawSlot: unknown, rawAim: unknown)
	if typeof(rawSlot) ~= "string" or typeof(rawAim) ~= "Vector3" then
		return
	end
	local slot = VALID_CAST_SLOTS[rawSlot :: string]
	local aimPoint = rawAim :: Vector3
	if not slot or not isFiniteVector(aimPoint) then
		return
	end

	local run = getRunContext and getRunContext(player)
	if not run or not run.InRun then
		return
	end
	local st = HeroRuntime.Get(player)
	local parts = getCasterParts(player)
	if not st or not parts then
		return
	end

	local hasForms = st.CharDef.Innate and st.CharDef.Innate.PossessedKit ~= nil
	if hasForms and (run.CombatOpen ~= true or not CombatUtil.IsInsideArena(parts.Root.Position, 10)) then
		return
	end
	local flat = CombatUtil.Flat(aimPoint - parts.Root.Position)
	if flat.Magnitude <= 0.1 then
		flat = CombatUtil.Flat(parts.Root.CFrame.LookVector)
	end
	if not isFiniteVector(flat) or flat.Magnitude < 0.001 then
		return
	end
	local dir = flat.Unit
	latestAimDirections[player] = dir

	if slot == "BasicAttack" then
		castBasicAttack(player, st, parts, run, aimPoint, dir)
		return
	end

	local upgradeSlot = VALID_UPGRADE_SLOTS[slot] :: Types.UpgradableSlot
	if slot == "Ultimate" and st.WeaponStance == "Possessed" then
		return
	end
	local ability = AbilityMath.GetAbility(st.CharDef, upgradeSlot, st.WeaponStance)
	if slot == "Passive" and ability.IsActive ~= true then
		return
	end

	local rank = st.Ranks[upgradeSlot] or 0
	if rank <= 0 then
		fireOne(player, "Rejected", { Slot = slot, Reason = "Habilidad bloqueada: asigna un punto (Ctrl + tecla)" })
		return
	end

	local kit = loadKit(st.CharDef)
	if slot == "Ultimate" and kit and kit.TryRecastUltimate and kit.TryRecastUltimate(player, parts.Character, aimPoint, dir) then
		fireOne(player, "AttackMotion", { Direction = dir, Character = player.Character })
		return
	end

	local cooldownKey = AbilityMath.GetCooldownKey(slot, st.WeaponStance)
	if not HeroRuntime.IsReady(st, cooldownKey) then
		return
	end

	local rankDef = AbilityMath.GetEffectiveRank(ability, rank, function(id: string): boolean
		return HeroRuntime.HasAugment(st, id)
	end)
	local castFn: ((KitTypes.CastContext) -> ())? = nil
	if kit then
		if slot == "Passive" then
			castFn = kit.Passive
		elseif slot == "Skill1" then
			castFn = kit.Skill1
		elseif slot == "Skill2" then
			castFn = kit.Skill2
		elseif slot == "Ultimate" then
			castFn = kit.Ultimate
		end
	end
	if not castFn then
		fireOne(player, "Rejected", { Slot = slot, Reason = "Este héroe aún no tiene esta habilidad implementada" })
		return
	end

	local manaCost = AbilityMath.ComputeManaCost(st.CharDef, st.Level, rankDef.ManaCost or 0)
	if not HeroRuntime.TrySpendMana(st, manaCost) then
		fireOne(player, "Rejected", { Slot = slot, Reason = "Maná insuficiente" })
		return
	end

	local baseCooldown = AbilityMath.ComputeCooldown(rankDef.Cooldown or 1, run.CooldownMult)
	local cooldown = HeroRuntime.ComputeAcceleratedCooldown(st, cooldownKey, baseCooldown)
	HeroRuntime.StartCooldown(st, cooldownKey, cooldown)
	fireOne(player, "Cooldown", { Slot = cooldownKey, Duration = cooldown })

	local ctx = buildCastContext(player, st, parts, run, slot, ability.Id, rank, rankDef, aimPoint, dir, manaCost)
	fireOne(player, "AttackMotion", { Direction = dir, Character = player.Character })
	task.spawn(executeKit, castFn, ctx, slot)
end

--------------------------------------------------------------------
-- Subir rango de habilidad (Remote LevelUpAbility)
--------------------------------------------------------------------
function CombatService.HandleLevelUp(player: Player, rawSlot: unknown)
	if typeof(rawSlot) ~= "string" then
		return
	end
	local slot = VALID_UPGRADE_SLOTS[rawSlot :: string]
	if not slot then
		return
	end
	local ok, reason = HeroRuntime.TryRankUp(player, slot)
	if not ok then
		fireOne(player, "Rejected", { Slot = slot, Reason = reason or "No se puede subir" })
	end
end

--------------------------------------------------------------------
-- Pasivas periódicas (ej. Infinito)
--------------------------------------------------------------------
local function clearPassiveAura(player: Player)
	local char = player.Character
	if char then
		if char:GetAttribute("PassiveAuraId") ~= nil then
			char:SetAttribute("PassiveAuraId", nil)
			char:SetAttribute("PassiveAuraRadius", nil)
		end
		if char:GetAttribute("DodgeChance") ~= nil then
			char:SetAttribute("DodgeChance", nil)
		end
		if char:GetAttribute("ItemDodgeChance") ~= nil then
			char:SetAttribute("ItemDodgeChance", nil)
		end
		if char:GetAttribute("InvulnerableUntil") ~= nil then
			char:SetAttribute("InvulnerableUntil", nil)
		end
		if char:GetAttribute("ActiveBuffId") ~= nil then
			char:SetAttribute("ActiveBuffId", nil)
		end
		if char:GetAttribute("MagicImmune") ~= nil then
			char:SetAttribute("MagicImmune", nil)
		end
		if char:GetAttribute("WeaponStance") ~= nil then
			char:SetAttribute("WeaponStance", nil)
		end
		if char:GetAttribute("WindFlightActive") ~= nil then
			char:SetAttribute("WindFlightActive", nil)
		end
		if char:GetAttribute("FlightGroundOffset") ~= nil then
			char:SetAttribute("FlightGroundOffset", nil)
		end
		if char:GetAttribute("SylphStacks") ~= nil then
			char:SetAttribute("SylphStacks", nil)
		end
		if char:GetAttribute("WindSpiritDiveModel") ~= nil then
			char:SetAttribute("WindSpiritDiveModel", nil)
		end
	end
	player:SetAttribute("SylphStacks", nil)
end

RunService.Heartbeat:Connect(function(dt: number)
	for player, st in pairs(HeroRuntime.GetAllStates()) do
		local rank = st.Ranks.Passive or 0
		local kit = if rank > 0 then loadKit(st.CharDef) else nil
		local tickFn = kit and kit.PassiveTick
		if not kit or not tickFn or not isActive(player) then
			continue
		end
		local interval = kit.PassiveTickInterval or 0.25
		local timer = (passiveTimers[player] or 0) + dt
		if timer < interval then
			passiveTimers[player] = timer
			continue
		end
		passiveTimers[player] = 0

		local parts = getCasterParts(player)
		if not parts then
			continue
		end
		local ctx: KitTypes.PassiveContext = {
			Player = player,
			Character = parts.Character,
			Root = parts.Root,
			Humanoid = parts.Humanoid,
			CharDef = st.CharDef,
			Level = st.Level,
			Rank = rank,
			RankDef = AbilityMath.GetRankDef(st.CharDef.Passive, rank),
			GetEnemies = getEnemies,
			FireEffect = fireAll,
			HasAugment = function(augmentId: string): boolean
				return HeroRuntime.HasAugment(st, augmentId)
			end,
		}
		local ok, err = pcall(tickFn, ctx)
		if not ok then
			warn("[CombatService] Error en pasiva de " .. st.CharDef.Id .. ": " .. tostring(err))
		end
	end
end)

--------------------------------------------------------------------
-- Dash de ítems anime (ej. Equipo de Maniobras 3D de SNK)
--------------------------------------------------------------------
function CombatService.TryExecuteItemDash(player: Player, equippedItems: { string }, flatDirection: Vector3): (boolean, number)
	if flatDirection.Magnitude < 0.01 then
		return false, 0
	end

	local dashItem: Types.AnimeItemDef? = nil
	for _, itemId in ipairs(equippedItems) do
		local def = Items[itemId]
		if def and def.StatModifiers and def.StatModifiers.GrantsDash then
			dashItem = def
			break
		end
	end
	if not dashItem then
		return false, 0
	end

	local st = HeroRuntime.Get(player)
	local key = "ItemDash_" .. dashItem.Id
	if st then
		if not HeroRuntime.IsReady(st, key) then
			return false, 0
		end
		HeroRuntime.StartCooldown(st, key, dashItem.Cooldown or 3.0)
	end

	local parts = getCasterParts(player)
	if not parts then
		return false, 0
	end
	local run = getRunContext and getRunContext(player)
	local bonusMult = 1 + math.max(0, (run and run.DashDistanceBonusMult) or 0)
	local distance = ((dashItem.StatModifiers and dashItem.StatModifiers.DashDistance) or 20) * bonusMult
	local unitDir = Vector3.new(flatDirection.X, 0, flatDirection.Z).Unit
	parts.Root.AssemblyLinearVelocity = unitDir * (distance * 3.2) + Vector3.new(0, parts.Root.AssemblyLinearVelocity.Y, 0)
	return true, distance
end

function CombatService.ResetKit(player: Player, endRun: boolean)
	local st = HeroRuntime.Get(player)
	local kit = if st then loadKit(st.CharDef) else nil
	if kit and kit.Reset then
		kit.Reset(player, endRun)
	end
end

function CombatService.CleanupPlayer(player: Player)
	CombatService.ResetKit(player, true)
	passiveTimers[player] = nil
	latestAimDirections[player] = nil
	clearPassiveAura(player)
	HeroRuntime.Stop(player)
	local alliesFolder = workspace:FindFirstChild("ActiveAllies")
	if alliesFolder then
		for _, ally in ipairs(alliesFolder:GetChildren()) do
			if ally:GetAttribute("OwnerUserId") == player.UserId then
				ally:Destroy()
			end
		end
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	passiveTimers[player] = nil
	latestAimDirections[player] = nil
end)

return CombatService
