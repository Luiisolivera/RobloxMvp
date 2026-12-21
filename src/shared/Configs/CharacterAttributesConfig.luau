--!strict
-- Tabla centralizada y fácil de editar para los atributos primarios y derivados de cada héroe.
-- Conversión oficial por cada punto de atributo primario:
--   Fuerza:       +10 Ps, +1 AtqFisico, +1 Def
--   Agilidad:     +0.5% Velocidad de ataque, +1 AtqFisico, +1% Velocidad de movimiento
--   Inteligencia: +10 Mana, +1 AtqEspecial, +1 DefEspecial

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local CharacterAttributesConfig = {}

-- Factores globales de conversión y escalado de combate
CharacterAttributesConfig.Conversion = {
	HealthPerStrength = 10,
	PhysicalAttackPerStrength = 1,
	DefensePerStrength = 1,

	AttackSpeedPerAgility = 0.5,
	PhysicalAttackPerAgility = 1,
	MoveSpeedPerAgility = 1,

	ManaPerIntelligence = 10,
	SpecialAttackPerIntelligence = 1,
	SpecialDefensePerIntelligence = 1,

	-- Escalado de daño: baseDamage * (1 + Atq / AttackScaleDivisor)
	AttackScaleDivisor = 100,
	-- Mitigación de defensa: rawDamage * (DefenseScaleDivisor / (DefenseScaleDivisor + Def))
	DefenseScaleDivisor = 100,
}

-- Valores base por defecto de los atributos derivados (antes de sumar Fuerza, Agilidad e Inteligencia)
CharacterAttributesConfig.DefaultBaseStats = {
	Health = 50,
	Mana = 50,
	PhysicalAttack = 0,
	SpecialAttack = 0,
	Defense = 0,
	SpecialDefense = 0,
	MoveSpeed = 0,
	AttackSpeed = 0,
}

-- Atributos primarios de respaldo si un héroe nuevo aún no figura en ByCharacterId
CharacterAttributesConfig.DefaultAttributes = {
	Strength = 10,
	Agility = 10,
	Intelligence = 10,
	StrengthPerLevel = 1.5,
	AgilityPerLevel = 1.5,
	IntelligencePerLevel = 1.5,
} :: Types.CharacterAttributesDef

-- Distribución editable de atributos primarios (nivel 1 + crecimiento por nivel) para los 11 héroes
CharacterAttributesConfig.ByCharacterId = {
	JJK_Limitless = {
		Strength = 8,
		Agility = 10,
		Intelligence = 22,
		StrengthPerLevel = 1.2,
		AgilityPerLevel = 1.2,
		IntelligencePerLevel = 3.5,
		BaseStats = { Health = 50, Mana = 80 },
	},
	NAR_FoxNinja = {
		Strength = 10,
		Agility = 15,
		Intelligence = 16,
		StrengthPerLevel = 1.4,
		AgilityPerLevel = 2.0,
		IntelligencePerLevel = 2.2,
		BaseStats = { Health = 50, Mana = 80 },
	},
	BC_AntiMagic = {
		Strength = 14,
		Agility = 12,
		Intelligence = 4,
		StrengthPerLevel = 2.1,
		AgilityPerLevel = 1.7,
		IntelligencePerLevel = 0.5,
		BaseStats = { Health = 50, Mana = 0 },
	},
	JJK_Vessel = {
		Strength = 13,
		Agility = 11,
		Intelligence = 6,
		StrengthPerLevel = 2.0,
		AgilityPerLevel = 1.6,
		IntelligencePerLevel = 0.8,
		BaseStats = { Health = 50, Mana = 50 },
	},
	BC_DarkSlash = {
		Strength = 12,
		Agility = 11,
		Intelligence = 14,
		StrengthPerLevel = 1.8,
		AgilityPerLevel = 1.5,
		IntelligencePerLevel = 2.2,
		BaseStats = { Health = 50, Mana = 60 },
	},
	BC_WindSpirit = {
		Strength = 7,
		Agility = 16,
		Intelligence = 18,
		StrengthPerLevel = 1.1,
		AgilityPerLevel = 2.2,
		IntelligencePerLevel = 2.8,
		BaseStats = { Health = 50, Mana = 70 },
	},
	DB_NamekGuardian = {
		Strength = 16,
		Agility = 8,
		Intelligence = 14,
		StrengthPerLevel = 2.3,
		AgilityPerLevel = 1.0,
		IntelligencePerLevel = 2.0,
		BaseStats = { Health = 50, Mana = 60 },
	},
	DB_SaiyanWarrior = {
		Strength = 12,
		Agility = 12,
		Intelligence = 13,
		StrengthPerLevel = 1.8,
		AgilityPerLevel = 1.7,
		IntelligencePerLevel = 2.0,
		BaseStats = { Health = 50, Mana = 60 },
	},
	DB_SaiyanPrince = {
		Strength = 10,
		Agility = 13,
		Intelligence = 17,
		StrengthPerLevel = 1.5,
		AgilityPerLevel = 1.8,
		IntelligencePerLevel = 2.6,
		BaseStats = { Health = 50, Mana = 70 },
	},
	JJK_Shadows = {
		Strength = 9,
		Agility = 13,
		Intelligence = 16,
		StrengthPerLevel = 1.3,
		AgilityPerLevel = 1.8,
		IntelligencePerLevel = 2.5,
		BaseStats = { Health = 50, Mana = 70 },
	},
	JJK_StrawDoll = {
		Strength = 8,
		Agility = 12,
		Intelligence = 18,
		StrengthPerLevel = 1.2,
		AgilityPerLevel = 1.6,
		IntelligencePerLevel = 2.8,
		BaseStats = { Health = 50, Mana = 70 },
	},
} :: { [string]: Types.CharacterAttributesDef }

return CharacterAttributesConfig
