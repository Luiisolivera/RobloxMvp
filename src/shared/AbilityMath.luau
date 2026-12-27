--!strict
-- Fórmulas puras del sistema de héroes (compartidas por Servidor y Cliente).
-- El servidor las usa para validar y aplicar; el cliente solo para mostrar tooltips/HUD coherentes.
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local Types = require(script.Parent:WaitForChild("Types"))
local Config = require(script.Parent:WaitForChild("Config"))
local CharacterAttributesConfig = require(script.Parent:WaitForChild("Configs"):WaitForChild("CharacterAttributesConfig"))

local AbilityMath = {}

local UPGRADABLE_SLOTS: { Types.UpgradableSlot } = { "Passive", "Skill1", "Skill2", "Ultimate" }
AbilityMath.UPGRADABLE_SLOTS = UPGRADABLE_SLOTS

-- Devuelve la definición de habilidad de un slot mejorable
function AbilityMath.GetAbility(charDef: Types.CharacterDef, slot: Types.UpgradableSlot, stance: string?): Types.AbilityDef
	local form = if stance == "Possessed" and charDef.Innate then charDef.Innate.PossessedKit else nil
	if form and slot ~= "Ultimate" then
		return if slot == "Skill1" then form.Skill1 elseif slot == "Skill2" then form.Skill2 else form.Passive
	end
	if slot == "Skill1" then
		return charDef.Skill1
	elseif slot == "Skill2" then
		return charDef.Skill2
	elseif slot == "Ultimate" then
		return charDef.Ultimate
	end
	return charDef.Passive
end

function AbilityMath.GetMaxRank(ability: Types.AbilityDef): number
	if ability.MaxRank then
		return ability.MaxRank
	end
	return if ability.Slot == "Ultimate" then 3 else 4
end

function AbilityMath.GetRequiredLevel(ability: Types.AbilityDef, rank: number): number
	local levels = ability.RequiredLevels
		or (if ability.Slot == "Ultimate" then Config.Hero.UltimateRequiredLevels else Config.Hero.BasicRequiredLevels)
	return levels[rank] or math.huge
end

-- Obtiene los valores de un rango; si el personaje aún usa el formato heredado, genera rangos automáticamente
function AbilityMath.GetRankDef(ability: Types.AbilityDef, rank: number): Types.AbilityRankDef
	local maxRank = AbilityMath.GetMaxRank(ability)
	local r = math.clamp(rank, 1, maxRank)
	if ability.Ranks and ability.Ranks[r] then
		return ability.Ranks[r]
	end

	local isUlt = ability.Slot == "Ultimate"
	local baseDamage = ability.BaseDamage or 0
	local baseCooldown = ability.Cooldown or 0
	return {
		Damage = math.floor(baseDamage * (1 + 0.35 * (r - 1))),
		Cooldown = baseCooldown * (1 - 0.06 * (r - 1)),
		ManaCost = if isUlt then 150 + 25 * r else 40 + 10 * r,
		Range = ability.Range,
		Radius = ability.Radius,
	}
end

-- El HUD y el servidor calculan los mismos valores sin mutar las tablas de los demás jugadores.
function AbilityMath.GetEffectiveRank(
	ability: Types.AbilityDef,
	rank: number,
	hasAugment: (id: string) -> boolean
): Types.AbilityRankDef
	local base = AbilityMath.GetRankDef(ability, rank)
	if ability.Id == "BlackFlashChance" and hasAugment("Vessel_Distortion") then
		local result = table.clone(base)
		result.ProcChance = (base.ProcChance or 0) + 0.01
		return result
	elseif ability.Id == "DivergentFist" and hasAugment("Vessel_Resonance") then
		local result = table.clone(base)
		result.EchoMultiplier = 1.25
		return result
	elseif ability.Id == "VesselPossession" and hasAugment("Vessel_Pact") then
		local result = table.clone(base)
		result.Cooldown = (base.Cooldown or 0) * 0.8
		return result
	elseif ability.Id == "VesselShrine" and hasAugment("Vessel_Sanctuary") then
		local result = table.clone(base)
		result.Duration = (base.Duration or 0) + 2
		return result
	elseif ability.Id == "SylphBlessing" and hasAugment("WindSpirit_ManaTempest") then
		local result = table.clone(base)
		result.Damage = math.floor((base.Damage or 0) * 1.25 + 0.5)
		return result
	elseif ability.Id == "CrescentKamaitachi" and hasAugment("WindSpirit_TwinCrescent") then
		local result = table.clone(base)
		result.Damage = math.floor((base.Damage or 0) * 1.25 + 0.5)
		result.Radius = (base.Radius or 6.5) * 1.25
		return result
	elseif ability.Id == "SpiritDive" and hasAugment("WindSpirit_BoreasArrow") then
		local result = table.clone(base)
		result.Duration = (base.Duration or 10) + 3
		result.FinalArrowDamage = math.floor((base.FinalArrowDamage or 190) * 1.30 + 0.5)
		result.FinalArrowRadius = (base.FinalArrowRadius or 7.5) * 1.2
		return result
	end
	return base
end

-- Multiplicador de poder por nivel de héroe (conservado por compatibilidad con módulos heredados)
function AbilityMath.GetPowerMult(charDef: Types.CharacterDef, level: number): number
	local perLevel = charDef.PowerPerLevel or Config.Hero.DefaultPowerPerLevel
	return 1 + perLevel * math.max(0, level - 1)
end

-- Indica si el héroe utiliza maná (los usuarios de Antimagia no poseen ni consumen maná)
function AbilityMath.UsesMana(charDef: Types.CharacterDef): boolean
	if charDef.Innate and charDef.Innate.NoMana == true then
		return false
	end
	local base = charDef.BaseMana or Config.Hero.DefaultBaseMana
	return base > 0
end

-- Calcula los atributos primarios y derivados del héroe en un nivel dado
function AbilityMath.GetCharacterAttributes(charDef: Types.CharacterDef, level: number): Types.DerivedAttributes
	local attrDef = charDef.Attributes
		or CharacterAttributesConfig.ByCharacterId[charDef.Id]
		or CharacterAttributesConfig.DefaultAttributes
	local conv = CharacterAttributesConfig.Conversion
	local defaults = CharacterAttributesConfig.DefaultBaseStats
	local base = attrDef.BaseStats

	local levelsGained = math.max(0, level - 1)
	local strength = attrDef.Strength + attrDef.StrengthPerLevel * levelsGained
	local agility = attrDef.Agility + attrDef.AgilityPerLevel * levelsGained
	local intelligence = attrDef.Intelligence + attrDef.IntelligencePerLevel * levelsGained

	local baseHealth = if base and base.Health ~= nil then base.Health else defaults.Health
	local baseMana = if base and base.Mana ~= nil then base.Mana else defaults.Mana
	local basePhysAtk = if base and base.PhysicalAttack ~= nil then base.PhysicalAttack else defaults.PhysicalAttack
	local baseSpecAtk = if base and base.SpecialAttack ~= nil then base.SpecialAttack else defaults.SpecialAttack
	local baseDef = if base and base.Defense ~= nil then base.Defense else defaults.Defense
	local baseSpecDef = if base and base.SpecialDefense ~= nil then base.SpecialDefense else defaults.SpecialDefense
	local baseMoveSpeed = if base and base.MoveSpeed ~= nil then base.MoveSpeed else defaults.MoveSpeed
	local baseAtkSpeed = if base and base.AttackSpeed ~= nil then base.AttackSpeed else defaults.AttackSpeed

	local maxMana = if AbilityMath.UsesMana(charDef)
		then math.floor(baseMana + intelligence * conv.ManaPerIntelligence + 0.5)
		else 0

	return {
		Strength = strength,
		Agility = agility,
		Intelligence = intelligence,
		MaxHealth = math.floor(baseHealth + strength * conv.HealthPerStrength + 0.5),
		MaxMana = maxMana,
		PhysicalAttack = basePhysAtk + strength * conv.PhysicalAttackPerStrength + agility * conv.PhysicalAttackPerAgility,
		SpecialAttack = baseSpecAtk + intelligence * conv.SpecialAttackPerIntelligence,
		Defense = baseDef + strength * conv.DefensePerStrength,
		SpecialDefense = baseSpecDef + intelligence * conv.SpecialDefensePerIntelligence,
		MoveSpeedBonusPercent = baseMoveSpeed + agility * conv.MoveSpeedPerAgility,
		AttackSpeedBonusPercent = baseAtkSpeed + agility * conv.AttackSpeedPerAgility,
	}
end

function AbilityMath.GetAttackStat(
	charDef: Types.CharacterDef,
	level: number,
	damageType: Types.DamageType?
): number
	local attrs = AbilityMath.GetCharacterAttributes(charDef, level)
	if (damageType or "Special") == "Physical" then
		return attrs.PhysicalAttack
	end
	return attrs.SpecialAttack
end

function AbilityMath.GetAbilityDamageType(ability: Types.AbilityDef): Types.DamageType
	return ability.DamageType or "Special"
end

function AbilityMath.GetBasicAttackDamageType(basic: Types.BasicAttackDef): Types.DamageType
	return basic.DamageType or "Physical"
end

function AbilityMath.ComputeDamage(
	charDef: Types.CharacterDef,
	level: number,
	baseDamage: number,
	damageMult: number,
	damageType: Types.DamageType?
): number
	local attackStat = AbilityMath.GetAttackStat(charDef, level, damageType)
	local scale = 1 + math.max(0, attackStat) / CharacterAttributesConfig.Conversion.AttackScaleDivisor
	return math.max(1, math.floor(baseDamage * scale * damageMult + 0.5))
end

-- Calcula el enfriamiento del ataque básico considerando la velocidad de ataque derivada de Agilidad
function AbilityMath.ComputeBasicAttackCooldown(
	charDef: Types.CharacterDef,
	level: number,
	baseCooldown: number,
	buffCooldownMult: number,
	runCooldownMult: number
): number
	local attrs = AbilityMath.GetCharacterAttributes(charDef, level)
	local speedMult = 1 + math.max(0, attrs.AttackSpeedBonusPercent) / 100
	local adjusted = (baseCooldown / speedMult) * buffCooldownMult
	return math.max(0.1, adjusted * runCooldownMult)
end

-- Mitiga el daño recibido aplicando defensa plana (Def/DefEspecial) y bono porcentual (DefenseBonus)
function AbilityMath.ComputeMitigatedDamage(rawDamage: number, flatDefense: number, defenseBonus: number?): number
	local divisor = CharacterAttributesConfig.Conversion.DefenseScaleDivisor
	local flatFactor = divisor / (divisor + math.max(0, flatDefense))
	local bonusFactor = 1 / (1 + math.max(0, defenseBonus or 0))
	return math.max(0, rawDamage * flatFactor * bonusFactor)
end

-- Reducción de coste de maná otorgada por la habilidad innata (ej. Seis Ojos)
function AbilityMath.GetManaCostReduction(charDef: Types.CharacterDef, level: number): number
	local innate = charDef.Innate
	if not innate or not innate.ManaCostReductionBase then
		return 0
	end
	local perLevel = innate.ManaCostReductionPerLevel or 0
	local maxReduction = innate.ManaCostReductionMax or 0.9
	return math.clamp(innate.ManaCostReductionBase + perLevel * math.max(0, level - 1), 0, maxReduction)
end

-- Regeneración de vida por segundo otorgada por la habilidad innata (ej. Vitalidad del Zorro)
function AbilityMath.GetHealthRegen(charDef: Types.CharacterDef, level: number, mult: number?): number
	local innate = charDef.Innate
	if not innate or not innate.HealthRegenBase then
		return 0
	end
	local perLevel = innate.HealthRegenPerLevel or 0
	local baseRegen = innate.HealthRegenBase + perLevel * math.max(0, level - 1)
	return math.max(0, baseRegen * (mult or 1))
end

-- Bono porcentual de vida máxima otorgado por la habilidad innata (ej. Antimagia: 10% + 0.2% por nivel)
function AbilityMath.GetMaxHealthBonusPercent(charDef: Types.CharacterDef, level: number): number
	local innate = charDef.Innate
	if not innate or not innate.MaxHealthBonusBase then
		return 0
	end
	local perLevel = innate.MaxHealthBonusPerLevel or 0
	return math.max(0, innate.MaxHealthBonusBase + perLevel * math.max(0, level))
end

-- Bono porcentual de regeneración de maná otorgado por la innata (ej. Amado por el maná: base + aire + zona abierta)
function AbilityMath.GetInnateManaRegenBonus(
	charDef: Types.CharacterDef,
	level: number,
	isAirborne: boolean?,
	isOpenZone: boolean?
): number
	local innate = charDef.Innate
	if not innate then
		return 0
	end
	if
		not innate.ManaRegenBonusBase
		and not innate.AirborneManaRegenBonus
		and not innate.OpenZoneManaRegenBonus
	then
		return 0
	end
	local base = (innate.ManaRegenBonusBase or 0) + (innate.ManaRegenBonusPerLevel or 0) * math.max(0, level - 1)
	local airborne = if isAirborne then (innate.AirborneManaRegenBonus or 0) else 0
	local openZone = if isOpenZone then (innate.OpenZoneManaRegenBonus or 0) else 0
	return math.max(0, base + airborne + openZone)
end

function AbilityMath.ComputeManaCost(charDef: Types.CharacterDef, level: number, baseCost: number): number
	if not AbilityMath.UsesMana(charDef) then
		return 0
	end
	return math.max(0, math.floor(baseCost * (1 - AbilityMath.GetManaCostReduction(charDef, level)) + 0.5))
end

function AbilityMath.ComputeCooldown(baseCooldown: number, cooldownMult: number): number
	return math.max(0.1, baseCooldown * cooldownMult)
end

function AbilityMath.GetMaxMana(charDef: Types.CharacterDef, level: number): number
	if not AbilityMath.UsesMana(charDef) then
		return 0
	end
	return AbilityMath.GetCharacterAttributes(charDef, level).MaxMana
end

function AbilityMath.GetManaRegen(charDef: Types.CharacterDef, level: number, regenBonus: number): number
	if not AbilityMath.UsesMana(charDef) then
		return 0
	end
	local base = charDef.BaseManaRegen or Config.Hero.DefaultManaRegen
	local perLevel = charDef.ManaRegenPerLevel or Config.Hero.DefaultManaRegenPerLevel
	return (base + perLevel * math.max(0, level - 1)) * (1 + regenBonus)
end

function AbilityMath.GetMaxHealth(charDef: Types.CharacterDef, level: number, bonus: number): number
	local baseHp = AbilityMath.GetCharacterAttributes(charDef, level).MaxHealth + bonus
	local pctBonus = AbilityMath.GetMaxHealthBonusPercent(charDef, level)
	if pctBonus > 0 then
		return math.floor(baseHp * (1 + pctBonus) + 0.5)
	end
	return baseHp
end

-- Q y E tienen dos relojes. El básico y la definitiva conservan su reloj al cambiar de forma.
function AbilityMath.GetCooldownKey(slot: string, stance: string?): string
	if stance == "Possessed" and (slot == "Skill1" or slot == "Skill2") then
		return "Possessed_" .. slot
	end
	return slot
end

function AbilityMath.GetBasicAttack(charDef: Types.CharacterDef?, stance: string?): Types.BasicAttackDef
	if stance == "Possessed" and charDef and charDef.Innate and charDef.Innate.PossessedKit then
		return charDef.Innate.PossessedKit.BasicAttack
	end
	if charDef and charDef.BasicAttack then
		return charDef.BasicAttack
	end
	return Config.DefaultBasicAttack
end

-- XP necesaria para pasar del nivel actual al siguiente
function AbilityMath.GetXpToNext(level: number): number
	return Config.Hero.XpToNextBase + Config.Hero.XpToNextPerLevel * math.max(0, level - 1)
end

-- Verifica si se puede subir un rango (estilo Dota). Devuelve (ok, motivoEnEspañol)
function AbilityMath.CanRankUp(
	charDef: Types.CharacterDef,
	ranks: { [string]: number },
	slot: Types.UpgradableSlot,
	heroLevel: number,
	skillPoints: number
): (boolean, string?)
	if skillPoints <= 0 then
		return false, "No tienes puntos de habilidad"
	end
	local ability = AbilityMath.GetAbility(charDef, slot)
	local current = ranks[slot] or 0
	if current >= AbilityMath.GetMaxRank(ability) then
		return false, "Rango máximo alcanzado"
	end
	local required = AbilityMath.GetRequiredLevel(ability, current + 1)
	if heroLevel < required then
		return false, string.format("Requiere nivel %d", required)
	end
	return true, nil
end

return AbilityMath
