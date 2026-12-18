--!strict
-- Fórmulas puras del sistema de héroes (compartidas por Servidor y Cliente).
-- El servidor las usa para validar y aplicar; el cliente solo para mostrar tooltips/HUD coherentes.
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local Types = require(script.Parent:WaitForChild("Types"))
local Config = require(script.Parent:WaitForChild("Config"))

local AbilityMath = {}

local UPGRADABLE_SLOTS: { Types.UpgradableSlot } = { "Passive", "Skill1", "Skill2", "Ultimate" }
AbilityMath.UPGRADABLE_SLOTS = UPGRADABLE_SLOTS

-- Devuelve la definición de habilidad de un slot mejorable
function AbilityMath.GetAbility(charDef: Types.CharacterDef, slot: Types.UpgradableSlot): Types.AbilityDef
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
	if not levels then
		levels = if ability.Slot == "Ultimate" then Config.Hero.UltimateRequiredLevels else Config.Hero.BasicRequiredLevels
	end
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

-- Multiplicador de poder por nivel de héroe
function AbilityMath.GetPowerMult(charDef: Types.CharacterDef, level: number): number
	local perLevel = charDef.PowerPerLevel or Config.Hero.DefaultPowerPerLevel
	return 1 + perLevel * math.max(0, level - 1)
end

function AbilityMath.ComputeDamage(
	charDef: Types.CharacterDef,
	level: number,
	baseDamage: number,
	damageMult: number
): number
	return math.max(1, math.floor(baseDamage * AbilityMath.GetPowerMult(charDef, level) * damageMult + 0.5))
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

-- Indica si el héroe utiliza maná (los usuarios de Antimagia no poseen ni consumen maná)
function AbilityMath.UsesMana(charDef: Types.CharacterDef): boolean
	if charDef.Innate and charDef.Innate.NoMana == true then
		return false
	end
	local base = charDef.BaseMana or Config.Hero.DefaultBaseMana
	return base > 0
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
	local base = charDef.BaseMana or Config.Hero.DefaultBaseMana
	local perLevel = charDef.ManaPerLevel or Config.Hero.DefaultManaPerLevel
	return base + perLevel * math.max(0, level - 1)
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
	local baseHp = charDef.BaseHealth + charDef.HealthPerLevel * math.max(0, level - 1) + bonus
	local pctBonus = AbilityMath.GetMaxHealthBonusPercent(charDef, level)
	if pctBonus > 0 then
		return math.floor(baseHp * (1 + pctBonus) + 0.5)
	end
	return baseHp
end

function AbilityMath.GetBasicAttack(charDef: Types.CharacterDef?): Types.BasicAttackDef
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
