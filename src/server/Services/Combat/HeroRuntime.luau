--!strict
-- Estado autoritativo del héroe durante una run: nivel (1 -> 15), XP, puntos de habilidad (estilo Dota),
-- rangos por slot, maná + regeneración, enfriamientos y aumentos comprados.
-- El maná se replica al cliente mediante atributos del Player ("Mana", "MaxMana") para no saturar Remotes.
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Config = require(Shared:WaitForChild("Config"))
local AbilityMath = require(Shared:WaitForChild("AbilityMath"))
local Characters = require(Shared:WaitForChild("Definitions"):WaitForChild("Characters"))
local Augments = require(Shared:WaitForChild("Definitions"):WaitForChild("Augments"))

local HeroRuntime = {}

export type HeroState = {
	Player: Player,
	CharacterId: string,
	CharDef: Types.CharacterDef,
	Level: number,
	Xp: number,
	SkillPoints: number,
	Ranks: { [string]: number },
	Mana: number,
	CooldownEnds: { [string]: number },
	CooldownRateMult: number,
	CooldownRateEndsAt: number,
	InnateAirborne: boolean,
	InnateOpenZone: boolean,
	Augments: { [string]: boolean },
	BuffEndsAt: number,
	BuffPowerBoost: number,
	BuffAttackSpeedBoost: number,
	BuffHealthRegenMult: number,
	WeaponStance: string,
}

local states: { [Player]: HeroState } = {}

local changedCallback: ((player: Player) -> ())? = nil
local levelUpCallback: ((player: Player, newLevel: number, oldLevel: number) -> ())? = nil

-- GameServer registra aquí cómo reenviar el estado al cliente cuando cambia
function HeroRuntime.SetChangedCallback(callback: (player: Player) -> ())
	changedCallback = callback
end

function HeroRuntime.SetLevelUpCallback(callback: (player: Player, newLevel: number, oldLevel: number) -> ())
	levelUpCallback = callback
end

local function notifyChanged(player: Player)
	if changedCallback then
		changedCallback(player)
	end
end

function HeroRuntime.GetMaxMana(st: HeroState): number
	local base = AbilityMath.GetMaxMana(st.CharDef, st.Level)
	if base <= 0 then
		return 0
	end
	local bonus = math.max(0, (st.Player:GetAttribute("ItemMaxManaBonus") :: number?) or 0)
	return base + bonus
end

function HeroRuntime.GetRegenBonus(st: HeroState): number
	local bonus = ((st.Player:GetAttribute("ManaRegenBoost") :: number?) or 0)
		+ ((st.Player:GetAttribute("ItemManaRegenBonus") :: number?) or 0)
		+ AbilityMath.GetInnateManaRegenBonus(st.CharDef, st.Level, st.InnateAirborne, st.InnateOpenZone)
	for augmentId in pairs(st.Augments) do
		local def = Augments.ById[augmentId]
		if def and def.ManaRegenBonus then
			bonus += def.ManaRegenBonus
		end
	end
	return bonus
end

-- Evalúa si el héroe está en el aire y/o en zona abierta para innatas condicionales (ej. Amado por el maná)
local function evaluateWindEnvironment(st: HeroState)
	local innate = st.CharDef.Innate
	if not innate or (not innate.AirborneManaRegenBonus and not innate.OpenZoneManaRegenBonus) then
		return
	end

	local char = st.Player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local airborne = false
	local openZone = false

	if char and hum and root and root:IsA("BasePart") and hum.Health > 0 then
		airborne = (char:GetAttribute("WindFlightActive") == true) or (hum.FloorMaterial == Enum.Material.Air)

		local ignoreList: { Instance } = { char }
		for _, folderName in ipairs({ "ClientVFX", "ActiveEnemies", "ActiveAllies" }) do
			local folder = workspace:FindFirstChild(folderName)
			if folder then
				table.insert(ignoreList, folder)
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignoreList
		params.RespectCanCollide = true

		local upHit = workspace:Raycast(root.Position, Vector3.new(0, 60, 0), params)
		local skyOpen = (upHit == nil) or (upHit.Instance.Transparency >= 0.9)
		if skyOpen then
			local blockedDirs = 0
			local dirs = {
				Vector3.new(8, 0, 0),
				Vector3.new(-8, 0, 0),
				Vector3.new(0, 0, 8),
				Vector3.new(0, 0, -8),
			}
			for _, dirVec in ipairs(dirs) do
				local hit = workspace:Raycast(root.Position + Vector3.new(0, 1.0, 0), dirVec, params)
				if hit and hit.Instance.Transparency < 0.9 then
					blockedDirs += 1
				end
			end
			openZone = blockedDirs < 2
		end
	end

	if st.InnateAirborne ~= airborne then
		st.InnateAirborne = airborne
		st.Player:SetAttribute("InnateAirborne", airborne)
	end
	if st.InnateOpenZone ~= openZone then
		st.InnateOpenZone = openZone
		st.Player:SetAttribute("InnateOpenZone", openZone)
	end
end

local function writeManaAttributes(st: HeroState)
	st.Player:SetAttribute("Mana", math.floor(st.Mana))
	st.Player:SetAttribute("MaxMana", HeroRuntime.GetMaxMana(st))
end

-- Sincroniza atributos de maná cuando un ítem altera MaxManaBonus durante la run
function HeroRuntime.SyncManaAttributes(player: Player, addDelta: number?)
	local st = states[player]
	if not st then
		return
	end
	local maxMana = HeroRuntime.GetMaxMana(st)
	if addDelta and addDelta > 0 and maxMana > 0 then
		st.Mana = math.min(maxMana, st.Mana + addDelta)
	else
		st.Mana = math.min(maxMana, st.Mana)
	end
	writeManaAttributes(st)
end

local function writeWeaponStanceAttributes(st: HeroState)
	st.Player:SetAttribute("WeaponStance", st.WeaponStance)
	local char = st.Player.Character
	if char then
		char:SetAttribute("WeaponStance", st.WeaponStance)
	end
end

-- Inicia un héroe nuevo para la run (nivel 1 con 1 punto de habilidad)
function HeroRuntime.Start(player: Player, characterId: string): HeroState?
	local charDef = Characters[characterId]
	if not charDef then
		warn("[HeroRuntime] Personaje desconocido: " .. characterId)
		return nil
	end
	local st: HeroState = {
		Player = player,
		CharacterId = characterId,
		CharDef = charDef,
		Level = 1,
		Xp = 0,
		SkillPoints = 1,
		Ranks = { Passive = 0, Skill1 = 0, Skill2 = 0, Ultimate = 0 },
		Mana = 0,
		CooldownEnds = {},
		CooldownRateMult = 1,
		CooldownRateEndsAt = 0,
		InnateAirborne = false,
		InnateOpenZone = false,
		Augments = {},
		BuffEndsAt = 0,
		BuffPowerBoost = 0,
		BuffAttackSpeedBoost = 0,
		BuffHealthRegenMult = 1,
		WeaponStance = "Melee",
	}
	st.Mana = HeroRuntime.GetMaxMana(st)
	states[player] = st
	writeManaAttributes(st)
	writeWeaponStanceAttributes(st)
	notifyChanged(player)
	return st
end

function HeroRuntime.Get(player: Player): HeroState?
	return states[player]
end

function HeroRuntime.Stop(player: Player)
	states[player] = nil
	player:SetAttribute("Mana", nil)
	player:SetAttribute("MaxMana", nil)
	player:SetAttribute("WeaponStance", nil)
	player:SetAttribute("InnateAirborne", nil)
	player:SetAttribute("InnateOpenZone", nil)
	local char = player.Character
	if char then
		char:SetAttribute("WeaponStance", nil)
	end
end

local function grantLevel(st: HeroState)
	local oldMax = HeroRuntime.GetMaxMana(st)
	st.Level += 1
	st.SkillPoints += 1
	-- El maná máximo extra se suma también al maná actual
	st.Mana += HeroRuntime.GetMaxMana(st) - oldMax
end

local function applyLevels(st: HeroState, oldLevel: number)
	if st.Level ~= oldLevel then
		writeManaAttributes(st)
		if levelUpCallback then
			levelUpCallback(st.Player, st.Level, oldLevel)
		end
	end
	notifyChanged(st.Player)
end

-- Suma experiencia y sube de nivel las veces necesarias. Devuelve los niveles ganados.
function HeroRuntime.AddXp(player: Player, amount: number): number
	local st = states[player]
	if not st or amount <= 0 then
		return 0
	end
	local oldLevel = st.Level
	st.Xp += amount
	while st.Level < Config.Hero.MaxLevel do
		local need = AbilityMath.GetXpToNext(st.Level)
		if st.Xp < need then
			break
		end
		st.Xp -= need
		grantLevel(st)
	end
	if st.Level >= Config.Hero.MaxLevel then
		st.Xp = 0
	end
	applyLevels(st, oldLevel)
	return st.Level - oldLevel
end

-- Garantiza un nivel mínimo (calibración de la run: nivel 15 al entrar al Jefe Final)
function HeroRuntime.EnsureMinLevel(player: Player, minLevel: number)
	local st = states[player]
	if not st then
		return
	end
	local target = math.min(minLevel, Config.Hero.MaxLevel)
	if st.Level >= target then
		return
	end
	local oldLevel = st.Level
	while st.Level < target do
		grantLevel(st)
	end
	st.Xp = 0
	applyLevels(st, oldLevel)
end

-- Gasta un punto de habilidad en un slot (validado con las reglas de nivel estilo Dota)
function HeroRuntime.TryRankUp(player: Player, slot: Types.UpgradableSlot): (boolean, string?)
	local st = states[player]
	if not st then
		return false, "No estás en una run"
	end
	local ok, reason = AbilityMath.CanRankUp(st.CharDef, st.Ranks, slot, st.Level, st.SkillPoints)
	if not ok then
		return false, reason
	end
	st.Ranks[slot] = (st.Ranks[slot] or 0) + 1
	st.SkillPoints -= 1
	notifyChanged(player)
	return true, nil
end

-- Mejora directamente +1 nivel una habilidad específica (recompensa de puerta roguelike).
-- Ignora puntos y nivel mínimo requerido, respetando siempre MaxRank.
-- Devuelve (mejoro, nuevoRango, motivoSiFallo).
function HeroRuntime.GrantAbilityLevelBonus(player: Player, slot: Types.UpgradableSlot): (boolean, number, string?)
	local st = states[player]
	if not st then
		return false, 0, "No estás en una run"
	end
	local ability = AbilityMath.GetAbility(st.CharDef, slot)
	local current = st.Ranks[slot] or 0
	local maxRank = AbilityMath.GetMaxRank(ability)
	if current >= maxRank then
		return false, current, "Ya está al máximo"
	end
	local newRank = current + 1
	st.Ranks[slot] = newRank
	notifyChanged(player)
	return true, newRank, nil
end

-- Otorga puntos de habilidad extra (respaldo si la habilidad de la puerta ya está al máximo)
function HeroRuntime.GrantSkillPoint(player: Player, amount: number?)
	local st = states[player]
	if not st then
		return
	end
	st.SkillPoints += math.max(1, amount or 1)
	notifyChanged(player)
end

function HeroRuntime.IsReady(st: HeroState, key: string): boolean
	local endsAt = st.CooldownEnds[key]
	-- Los dos juegos de habilidades del Recipiente usan plazos completos, incluso con autoataque.
	local tolerance = if st.CharDef.Innate and st.CharDef.Innate.PossessedKit then 0 else 0.08
	return endsAt == nil or os.clock() >= endsAt - tolerance
end

function HeroRuntime.StartCooldown(st: HeroState, key: string, duration: number)
	st.CooldownEnds[key] = os.clock() + duration
end

local function isCooldownAcceleratable(key: string): boolean
	return key ~= "Ultimate" and key ~= "BasicAttack" and string.sub(key, 1, 9) ~= "ItemDash_"
end

-- Normaliza enfriamientos pendientes al terminar (o cancelar anticipadamente) una aceleración de recarga
function HeroRuntime.EndCooldownAcceleration(st: HeroState): { [string]: number }
	local updated: { [string]: number } = {}
	local now = os.clock()
	if st.CooldownRateMult <= 1 or now >= st.CooldownRateEndsAt then
		st.CooldownRateMult = 1
		st.CooldownRateEndsAt = 0
		return updated
	end
	local mult = st.CooldownRateMult
	local rateEnd = st.CooldownRateEndsAt
	st.CooldownRateMult = 1
	st.CooldownRateEndsAt = 0

	for key, endsAt in pairs(st.CooldownEnds) do
		if isCooldownAcceleratable(key) and endsAt > now then
			local overlap = math.max(0, math.min(endsAt, rateEnd) - now)
			local newRem = (endsAt - now) + (mult - 1) * overlap
			st.CooldownEnds[key] = now + newRem
			updated[key] = newRem
		end
	end
	return updated
end

-- Acelera la recarga de habilidades no definitivas (ej. 2x durante Inmersión Espiritual)
function HeroRuntime.ApplyCooldownAcceleration(st: HeroState, rateMult: number, duration: number): { [string]: number }
	local now = os.clock()
	if st.CooldownRateMult > 1 and now < st.CooldownRateEndsAt then
		HeroRuntime.EndCooldownAcceleration(st)
	end

	local mult = math.max(1, rateMult)
	st.CooldownRateMult = mult
	st.CooldownRateEndsAt = now + duration

	local updated: { [string]: number } = {}
	if mult <= 1 then
		return updated
	end

	local maxBurn = mult * duration
	for key, endsAt in pairs(st.CooldownEnds) do
		if isCooldownAcceleratable(key) and endsAt > now then
			local rem = endsAt - now
			local newRem = if rem <= maxBurn then rem / mult else duration + (rem - maxBurn)
			st.CooldownEnds[key] = now + newRem
			updated[key] = newRem
		end
	end
	return updated
end

-- Ajusta el enfriamiento efectivo de una habilidad lanzada durante una aceleración activa
function HeroRuntime.ComputeAcceleratedCooldown(st: HeroState, key: string, baseCooldown: number): number
	if not isCooldownAcceleratable(key) or st.CooldownRateMult <= 1 then
		return baseCooldown
	end
	local remWindow = st.CooldownRateEndsAt - os.clock()
	if remWindow <= 0 then
		st.CooldownRateMult = 1
		st.CooldownRateEndsAt = 0
		return baseCooldown
	end
	local mult = st.CooldownRateMult
	local maxBurn = mult * remWindow
	local newCd = if baseCooldown <= maxBurn then baseCooldown / mult else remWindow + (baseCooldown - maxBurn)
	return math.max(0.1, newCd)
end

function HeroRuntime.TrySpendMana(st: HeroState, cost: number): boolean
	if st.Mana + 0.001 < cost then
		return false
	end
	st.Mana -= cost
	writeManaAttributes(st)
	return true
end

function HeroRuntime.RestoreMana(st: HeroState, amount: number)
	st.Mana = math.min(HeroRuntime.GetMaxMana(st), st.Mana + amount)
	writeManaAttributes(st)
end

function HeroRuntime.HasAugment(st: HeroState, augmentId: string): boolean
	return st.Augments[augmentId] == true
end

function HeroRuntime.GrantAugment(player: Player, augmentId: string)
	local st = states[player]
	if not st then
		return
	end
	st.Augments[augmentId] = true
	notifyChanged(player)
end

-- Activa una transformación temporal de poder (ej. Modo Kurama)
function HeroRuntime.ApplyPowerBuff(
	st: HeroState,
	duration: number,
	powerBoost: number,
	attackSpeedBoost: number,
	healthRegenMult: number
)
	st.BuffEndsAt = os.clock() + duration
	st.BuffPowerBoost = math.max(0, powerBoost)
	st.BuffAttackSpeedBoost = math.clamp(attackSpeedBoost, 0, 0.75)
	st.BuffHealthRegenMult = math.max(1, healthRegenMult)
end

function HeroRuntime.GetPowerBuffMult(st: HeroState): number
	if os.clock() < st.BuffEndsAt then
		return 1 + st.BuffPowerBoost
	end
	return 1
end

function HeroRuntime.GetBasicCooldownMult(st: HeroState): number
	if os.clock() < st.BuffEndsAt then
		return 1 - st.BuffAttackSpeedBoost
	end
	return 1
end

function HeroRuntime.GetWeaponStance(st: HeroState): string
	return st.WeaponStance
end

function HeroRuntime.SetWeaponStance(st: HeroState, stance: string)
	st.WeaponStance = stance
	writeWeaponStanceAttributes(st)
	notifyChanged(st.Player)
end

function HeroRuntime.GetAllStates(): { [Player]: HeroState }
	return states
end

-- Copia serializable del estado para el cliente (GameStateUpdate)
function HeroRuntime.Snapshot(player: Player): Types.HeroSnapshot?
	local st = states[player]
	if not st then
		return nil
	end
	local augmentList: { string } = {}
	for id in pairs(st.Augments) do
		table.insert(augmentList, id)
	end
	return {
		CharacterId = st.CharacterId,
		Level = st.Level,
		Xp = st.Xp,
		XpToNext = if st.Level >= Config.Hero.MaxLevel then 0 else AbilityMath.GetXpToNext(st.Level),
		SkillPoints = st.SkillPoints,
		AbilityRanks = table.clone(st.Ranks),
		MaxMana = HeroRuntime.GetMaxMana(st),
		Augments = augmentList,
		WeaponStance = st.WeaponStance,
	}
end

-- Regeneración de maná y regeneración de vida innata (servidor, 5 veces por segundo)
local regenAccumulator = 0
RunService.Heartbeat:Connect(function(dt: number)
	regenAccumulator += dt
	if regenAccumulator < 0.2 then
		return
	end
	local step = regenAccumulator
	regenAccumulator = 0
	local now = os.clock()
	for player, st in pairs(states) do
		evaluateWindEnvironment(st)
		local maxMana = HeroRuntime.GetMaxMana(st)
		if st.Mana < maxMana then
			local regen = AbilityMath.GetManaRegen(st.CharDef, st.Level, HeroRuntime.GetRegenBonus(st))
			st.Mana = math.min(maxMana, st.Mana + regen * step)
			writeManaAttributes(st)
		end

		local hpRegenMult = if now < st.BuffEndsAt then st.BuffHealthRegenMult else 1
		local itemHpRegen = math.max(0, (player:GetAttribute("ItemHealthRegenFlat") :: number?) or 0)
		local hpRegen = AbilityMath.GetHealthRegen(st.CharDef, st.Level, hpRegenMult) + itemHpRegen
		if hpRegen > 0 then
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and hum.Health < hum.MaxHealth then
				hum.Health = math.min(hum.MaxHealth, hum.Health + hpRegen * step)
			end
		end
	end
end)

return HeroRuntime
