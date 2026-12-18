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
local KitsFolder = CombatFolder:WaitForChild("Kits")

local CombatService = {}

-- Contexto de run que GameServer provee (evita dependencias circulares)
export type RunContext = {
	InRun: boolean,
	DamageMult: number,
	CooldownMult: number,
}

local abilityEffectRemote: RemoteEvent? = nil
local getRunContext: ((player: Player) -> RunContext?)? = nil
local getEnemies: () -> { Model } = function()
	return {}
end

local kitCache: { [string]: KitTypes.CharacterKit } = {}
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

local function dealDamage(player: Player, enemy: Model, amount: number): boolean
	if not CombatUtil.IsAlive(enemy) then
		return false
	end
	local hum = enemy:FindFirstChildOfClass("Humanoid")
	local root = CombatUtil.GetRoot(enemy)
	if not hum or not root then
		return false
	end
	amount *= (enemy:GetAttribute("HeroDamageScale") :: number?) or 1
	hum:TakeDamage(amount)
	fireAll("Hit", {
		Position = root.Position + Vector3.new(0, 2.5, 0),
		Damage = amount,
		CasterUserId = player.UserId,
	})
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
			fireAll(kind, data)
		end,
		HasAugment = function(augmentId: string): boolean
			return HeroRuntime.HasAugment(st, augmentId)
		end,
		AbilityId = abilityId,
		CastId = nextCastId(),
		AimPoint = aimPoint,
		AimDirection = dir,
		ManaSpent = manaSpent,
		ComputeDamage = function(baseDamage: number): number
			local liveMult = damageMult * HeroRuntime.GetPowerBuffMult(st)
			return AbilityMath.ComputeDamage(charDef, st.Level, baseDamage, liveMult)
		end,
		GetBasicAttackDamage = function(): number
			local basic = AbilityMath.GetBasicAttack(charDef)
			local liveMult = damageMult * HeroRuntime.GetPowerBuffMult(st)
			return AbilityMath.ComputeDamage(charDef, st.Level, basic.Damage, liveMult)
		end,
		ApplyPowerBuff = function(
			duration: number,
			powerBoost: number,
			attackSpeedBoost: number,
			healthRegenMult: number
		)
			HeroRuntime.ApplyPowerBuff(st, duration, powerBoost, attackSpeedBoost, healthRegenMult)
		end,
		DealDamage = function(enemy: Model, amount: number): boolean
			return dealDamage(player, enemy, amount)
		end,
		RestoreMana = function(amount: number)
			HeroRuntime.RestoreMana(st, amount)
		end,
		IsActive = function(): boolean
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
local function castBasicAttack(
	player: Player,
	st: HeroRuntime.HeroState,
	parts: CasterParts,
	run: RunContext,
	aimPoint: Vector3,
	dir: Vector3
)
	local basic = AbilityMath.GetBasicAttack(st.CharDef)
	local key = "BasicAttack"
	if not HeroRuntime.IsReady(st, key) then
		return
	end
	local cooldown = AbilityMath.ComputeCooldown(basic.Cooldown * HeroRuntime.GetBasicCooldownMult(st), run.CooldownMult)
	HeroRuntime.StartCooldown(st, key, cooldown)
	fireOne(player, "Cooldown", { Slot = key, Duration = cooldown })

	local kit = loadKit(st.CharDef)
	if kit and kit.BasicAttack then
		parts.Root.CFrame = CFrame.lookAt(parts.Root.Position, parts.Root.Position + dir)
		local ctx = buildCastContext(player, st, parts, run, "BasicAttack", basic.Id, 1, {}, aimPoint, dir, 0)
		local basicFn = kit.BasicAttack
		task.spawn(function()
			local ok, err = pcall(basicFn, ctx)
			if not ok then
				warn(string.format("[CombatService] Error en %s.BasicAttack: %s", st.CharDef.Id, tostring(err)))
			end
		end)
		return
	end

	local castId = nextCastId()
	local origin = parts.Root.Position + dir * 3
	local buffMult = HeroRuntime.GetPowerBuffMult(st)
	local damage = AbilityMath.ComputeDamage(st.CharDef, st.Level, basic.Damage, run.DamageMult * buffMult)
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

	local flat = Vector3.new(aimPoint.X - parts.Root.Position.X, 0, aimPoint.Z - parts.Root.Position.Z)
	local dir = if flat.Magnitude > 0.1 then flat.Unit else CombatUtil.Flat(parts.Root.CFrame.LookVector).Unit

	if slot == "BasicAttack" then
		castBasicAttack(player, st, parts, run, aimPoint, dir)
		return
	end

	local upgradeSlot = VALID_UPGRADE_SLOTS[slot] :: Types.UpgradableSlot
	local ability = AbilityMath.GetAbility(st.CharDef, upgradeSlot)
	if slot == "Passive" and ability.IsActive ~= true then
		return
	end

	local rank = st.Ranks[upgradeSlot] or 0
	if rank <= 0 then
		fireOne(player, "Rejected", { Slot = slot, Reason = "Habilidad bloqueada: asigna un punto (Ctrl + tecla)" })
		return
	end
	if not HeroRuntime.IsReady(st, slot) then
		return
	end

	local rankDef = AbilityMath.GetRankDef(ability, rank)
	local kit = loadKit(st.CharDef)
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

	local cooldown = AbilityMath.ComputeCooldown(rankDef.Cooldown or 1, run.CooldownMult)
	HeroRuntime.StartCooldown(st, slot, cooldown)
	fireOne(player, "Cooldown", { Slot = slot, Duration = cooldown })

	local charDef = st.CharDef
	local ctx = buildCastContext(player, st, parts, run, slot, ability.Id, rank, rankDef, aimPoint, dir, manaCost)

	fireOne(player, "AttackMotion", { Direction = dir, Character = player.Character })

	task.spawn(function()
		local ok, err = pcall(castFn, ctx)
		if not ok then
			warn(string.format("[CombatService] Error en %s.%s: %s", charDef.Id, slot, tostring(err)))
		end
	end)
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
		if char:GetAttribute("ActiveBuffId") ~= nil then
			char:SetAttribute("ActiveBuffId", nil)
		end
		if char:GetAttribute("RangedImmune") ~= nil then
			char:SetAttribute("RangedImmune", nil)
		end
		if char:GetAttribute("WeaponStance") ~= nil then
			char:SetAttribute("WeaponStance", nil)
		end
	end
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
function CombatService.TryExecuteItemDash(player: Player, equippedItems: { string }, flatDirection: Vector3): boolean
	if flatDirection.Magnitude < 0.01 then
		return false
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
		return false
	end

	local st = HeroRuntime.Get(player)
	local key = "ItemDash_" .. dashItem.Id
	if st then
		if not HeroRuntime.IsReady(st, key) then
			return false
		end
		HeroRuntime.StartCooldown(st, key, dashItem.Cooldown or 3.0)
	end

	local parts = getCasterParts(player)
	if not parts then
		return false
	end
	local distance = (dashItem.StatModifiers and dashItem.StatModifiers.DashDistance) or 20
	local unitDir = Vector3.new(flatDirection.X, 0, flatDirection.Z).Unit
	parts.Root.AssemblyLinearVelocity = unitDir * (distance * 3.2) + Vector3.new(0, parts.Root.AssemblyLinearVelocity.Y, 0)
	return true
end

function CombatService.CleanupPlayer(player: Player)
	passiveTimers[player] = nil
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
end)

return CombatService
