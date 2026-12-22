--!strict
-- HÉROE #1 COMPLETO (plantilla de referencia para el resto del plantel).
-- Nombre genérico por políticas de propiedad intelectual de Roblox (inspirado en el hechicero de los Seis Ojos).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local JJK_Limitless: Types.CharacterDef = {
	Id = "JJK_Limitless",
	Name = "Hechicero del Infinito",
	Universe = "JJK",
	Rarity = "Mythic",
	SelectorOrder = 1,
	-- La apariencia y modelo 3D base viven separados en Definitions/Skins/JJK_Limitless/Default.luau
	BaseHealth = 115,
	HealthPerLevel = 13,
	BaseWalkSpeed = 20,
	AttackPerLevel = 6,
	BaseMana = 300,
	ManaPerLevel = 25,
	BaseManaRegen = 6,
	ManaRegenPerLevel = 0.5,
	PowerPerLevel = 0.06,
	KitModule = "JJK_Limitless",
	Innate = {
		Id = "SixEyes",
		Name = "Seis Ojos",
		Description = "Percepción absoluta de la energía maldita: reduce el coste de maná de todas tus habilidades. Mejora con cada nivel de héroe.",
		ManaCostReductionBase = 0.10,
		ManaCostReductionPerLevel = 0.0175, -- Nivel 15 = 10% + 14 * 1.75% = 34.5%
		ManaCostReductionMax = 0.345,
	},
	BasicAttack = {
		Id = "CursedPulse",
		Name = "Pulso Maldito",
		Damage = 16,
		DamageType = "Special",
		Cooldown = 0.45,
		Range = 45,
		ProjectileSpeed = 120,
		HitRadius = 4.5,
		Color = Color3.fromRGB(120, 200, 255),
	},
	Passive = {
		Id = "Infinity",
		Slot = "Passive",
		Name = "Infinito",
		Description = "Un aura de espacio infinito te rodea: los enemigos cercanos se mueven y atacan más lento.",
		MaxRank = 4,
		RequiredLevels = { 1, 3, 5, 7 },
		Ranks = {
			{ Radius = 10, SlowPercent = 0.15, AttackSlowPercent = 0.08 },
			{ Radius = 12, SlowPercent = 0.22, AttackSlowPercent = 0.11 },
			{ Radius = 14, SlowPercent = 0.29, AttackSlowPercent = 0.15 },
			{ Radius = 16, SlowPercent = 0.36, AttackSlowPercent = 0.18 },
		},
	},
	Skill1 = {
		Id = "LapseBlue",
		Slot = "Skill1",
		Name = "Azul",
		DamageType = "Special",
		Description = "Crea una singularidad en el cursor que atrae a los enemigos hacia su centro y les inflige daño por segundo.",
		MaxRank = 4,
		RequiredLevels = { 1, 3, 5, 7 },
		Ranks = {
			{ Damage = 12, Duration = 2.5, Radius = 14, PullSpeed = 18, Cooldown = 9.0, ManaCost = 60, Range = 40, TickInterval = 0.5 },
			{ Damage = 18, Duration = 3.0, Radius = 15, PullSpeed = 20, Cooldown = 8.5, ManaCost = 65, Range = 40, TickInterval = 0.5 },
			{ Damage = 24, Duration = 3.5, Radius = 16, PullSpeed = 22, Cooldown = 8.0, ManaCost = 70, Range = 40, TickInterval = 0.5 },
			{ Damage = 30, Duration = 4.0, Radius = 18, PullSpeed = 24, Cooldown = 7.0, ManaCost = 75, Range = 40, TickInterval = 0.5 },
		},
	},
	Skill2 = {
		Id = "ReversalRed",
		Slot = "Skill2",
		Name = "Rojo",
		DamageType = "Special",
		Description = "Dispara una esfera de energía invertida que explota al primer impacto, dañando y repeliendo a los enemigos.",
		MaxRank = 4,
		RequiredLevels = { 1, 3, 5, 7 },
		Ranks = {
			{ Damage = 45, Radius = 10, KnockbackDistance = 12, Cooldown = 8.0, ManaCost = 70, Range = 60, ProjectileSpeed = 90 },
			{ Damage = 70, Radius = 11, KnockbackDistance = 15, Cooldown = 7.5, ManaCost = 80, Range = 60, ProjectileSpeed = 90 },
			{ Damage = 95, Radius = 12, KnockbackDistance = 18, Cooldown = 7.0, ManaCost = 90, Range = 60, ProjectileSpeed = 90 },
			{ Damage = 120, Radius = 14, KnockbackDistance = 22, Cooldown = 6.0, ManaCost = 100, Range = 60, ProjectileSpeed = 90 },
		},
	},
	Ultimate = {
		Id = "HollowPurple",
		Slot = "Ultimate",
		Name = "Púrpura",
		DamageType = "Special",
		Description = "Fusiona Azul y Rojo en una esfera púrpura colosal que arrasa todo a su paso en línea recta.",
		MaxRank = 3,
		RequiredLevels = { 4, 8, 12 },
		Ranks = {
			{ Damage = 220, Radius = 7, Range = 90, ProjectileSpeed = 70, ChargeTime = 0.75, Cooldown = 45, ManaCost = 200 },
			{ Damage = 340, Radius = 8.5, Range = 100, ProjectileSpeed = 75, ChargeTime = 0.75, Cooldown = 40, ManaCost = 225 },
			{ Damage = 480, Radius = 10, Range = 110, ProjectileSpeed = 80, ChargeTime = 0.75, Cooldown = 35, ManaCost = 250 },
		},
	},
}

return JJK_Limitless
