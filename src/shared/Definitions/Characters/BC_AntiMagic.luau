--!strict
-- HÉROE #3 COMPLETO: Anulador de Magia (inspirado en Asta, Universo Black Clover).
-- Innata Antimagia: sin maná, +10% + 0.2% de vida máxima por nivel de héroe.
-- Tercera habilidad activa en el slot Passive (F): Cambio de Arma (Cuerpo a Cuerpo por defecto <-> Ráfagas a distancia).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local BC_AntiMagic: Types.CharacterDef = {
	Id = "BC_AntiMagic",
	Name = "Anulador de Magia",
	Universe = "BlackClover",
	Rarity = "Mythic",
	SelectorOrder = 3,
	-- La apariencia y modelo 3D base viven separados en Definitions/Skins/BC_AntiMagic/Default.luau
	BaseHealth = 140,
	HealthPerLevel = 17,
	BaseWalkSpeed = 22,
	AttackPerLevel = 6,
	BaseMana = 0,
	ManaPerLevel = 0,
	BaseManaRegen = 0,
	ManaRegenPerLevel = 0,
	PowerPerLevel = 0.065,
	KitModule = "BC_AntiMagic",
	Innate = {
		Id = "AntiMagic",
		Name = "Antimagia",
		Description = "Careces por completo de maná, pero tu cuerpo entrenado con antimagia aumenta tu vida máxima en un 10% + 0.2% por cada nivel de héroe.",
		NoMana = true,
		MaxHealthBonusBase = 0.10,
		MaxHealthBonusPerLevel = 0.002,
	},
	BasicAttack = {
		Id = "AntiMagicSlash",
		Name = "Tajo Antimagia",
		Damage = 30,
		DamageType = "Physical",
		Cooldown = 0.48,
		Range = 11,
		ProjectileSpeed = 135,
		HitRadius = 4.0,
		Color = Color3.fromRGB(220, 35, 55),
	},
	-- Reemplaza la pasiva tradicional por la tercera habilidad activa: Cambio de Arma (F)
	Passive = {
		Id = "WeaponSwap",
		Slot = "Passive",
		IsActive = true,
		Name = "Cambio de Arma",
		DamageType = "Physical",
		Description = "Alterna tu ataque básico entre cuerpo a cuerpo (espada pesada, por defecto) y a distancia (menor daño, pero dispara rápidas ráfagas de antimagia).",
		MaxRank = 4,
		RequiredLevels = { 1, 3, 5, 7 },
		Ranks = {
			{ Cooldown = 1.4, ManaCost = 0, BurstCount = 2, BurstDamage = 11, Range = 42, ProjectileSpeed = 135 },
			{ Cooldown = 1.1, ManaCost = 0, BurstCount = 2, BurstDamage = 12, Range = 45, ProjectileSpeed = 140 },
			{ Cooldown = 0.85, ManaCost = 0, BurstCount = 3, BurstDamage = 9, Range = 48, ProjectileSpeed = 145 },
			{ Cooldown = 0.6, ManaCost = 0, BurstCount = 3, BurstDamage = 10, Range = 52, ProjectileSpeed = 150 },
		},
	},
	Skill1 = {
		Id = "AntiMagicTornado",
		Slot = "Skill1",
		Name = "Tornado de Antimagia",
		DamageType = "Physical",
		Description = "Giras velozmente con tu espadón envuelto en un torbellino negro absoluto que te acompaña al moverte durante varios segundos, infligiendo daño físico continuo y repeliendo a los enemigos cercanos.",
		MaxRank = 4,
		RequiredLevels = { 1, 3, 5, 7 },
		Ranks = {
			{ Damage = 36, Duration = 3.5, Radius = 11.0, TickInterval = 0.25, KnockbackDistance = 6, Cooldown = 8.5, ManaCost = 0 },
			{ Damage = 52, Duration = 4.0, Radius = 12.0, TickInterval = 0.25, KnockbackDistance = 7, Cooldown = 8.0, ManaCost = 0 },
			{ Damage = 68, Duration = 4.5, Radius = 13.0, TickInterval = 0.25, KnockbackDistance = 8, Cooldown = 7.5, ManaCost = 0 },
			{ Damage = 76, Duration = 5.0, Radius = 14.5, TickInterval = 0.25, KnockbackDistance = 9, Cooldown = 6.5, ManaCost = 0 },
		},
	},
	Skill2 = {
		Id = "BullThrust",
		Slot = "Skill2",
		Name = "Cuerno de Toro",
		DamageType = "Physical",
		Description = "Cargas hacia adelante con tu espada arrollando a los enemigos comunes y de élite a tu paso y dejándolos incapacitados. A minijefes y jefes solo les inflige daño.",
		MaxRank = 4,
		RequiredLevels = { 1, 3, 5, 7 },
		Ranks = {
			{ Damage = 60, Range = 28, Radius = 7.5, StunDuration = 1.4, Cooldown = 8.0, ManaCost = 0 },
			{ Damage = 90, Range = 30, Radius = 8.0, StunDuration = 1.7, Cooldown = 7.5, ManaCost = 0 },
			{ Damage = 120, Range = 33, Radius = 8.5, StunDuration = 2.0, Cooldown = 7.0, ManaCost = 0 },
			{ Damage = 155, Range = 36, Radius = 9.5, StunDuration = 2.4, Cooldown = 6.0, ManaCost = 0 },
		},
	},
	Ultimate = {
		Id = "DevilUnion",
		Slot = "Ultimate",
		Name = "Unión",
		Description = "Te fusionas con la antimagia: potencia todas tus habilidades físicas, aumenta tu velocidad y cadencia, y anula por completo el daño de ataques mágicos (Especiales) mientras dura.",
		MaxRank = 3,
		RequiredLevels = { 4, 8, 12 },
		Ranks = {
			{ PowerBoost = 0.35, AttackSpeedBoost = 0.25, WalkSpeedBonus = 5, Duration = 10.0, Cooldown = 44.0, ManaCost = 0 },
			{ PowerBoost = 0.50, AttackSpeedBoost = 0.35, WalkSpeedBonus = 7, Duration = 12.0, Cooldown = 40.0, ManaCost = 0 },
			{ PowerBoost = 0.72, AttackSpeedBoost = 0.45, WalkSpeedBonus = 9, Duration = 14.0, Cooldown = 36.0, ManaCost = 0 },
		},
	},
}

return BC_AntiMagic
