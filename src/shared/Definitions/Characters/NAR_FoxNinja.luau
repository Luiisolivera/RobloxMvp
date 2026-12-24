--!strict
-- HÉROE #2 COMPLETO: Shinobi del Zorro (Universo Naruto).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local NAR_FoxNinja: Types.CharacterDef = {
	Id = "NAR_FoxNinja",
	Name = "Shinobi del Zorro",
	Universe = "Naruto",
	Rarity = "Mythic",
	SelectorOrder = 2,
	-- La apariencia y modelo 3D base viven separados en Definitions/Skins/NAR_FoxNinja/Default.luau
	BaseHealth = 135,
	HealthPerLevel = 16,
	BaseWalkSpeed = 21,
	AttackPerLevel = 6,
	BaseMana = 260,
	ManaPerLevel = 22,
	BaseManaRegen = 5.5,
	ManaRegenPerLevel = 0.45,
	PowerPerLevel = 0.065,
	KitModule = "NAR_FoxNinja",
	Innate = {
		Id = "NineTailsVitality",
		Name = "Vitalidad del Zorro",
		Description = "El chakra sellado regenera tu vida de forma constante. Mejora automáticamente con cada nivel de héroe.",
		HealthRegenBase = 2.0,
		HealthRegenPerLevel = 0.55, -- Nivel 15 = 2.0 + 14 * 0.55 = 9.7 HP/s
	},
	BasicAttack = {
		Id = "ChakraKunai",
		Name = "Kunai de Chakra",
		Damage = 21,
		DamageType = "Physical",
		Cooldown = 0.42,
		Range = 42,
		ProjectileSpeed = 125,
		HitRadius = 4.5,
		Color = Color3.fromRGB(255, 165, 45),
	},
	Passive = {
		Id = "SubstitutionJutsu",
		Slot = "Passive",
		Name = "Sustitución",
		Description = "Reemplaza tu cuerpo por un tronco en el último instante, otorgando probabilidad de esquivar por completo los ataques enemigos.",
		MaxRank = 4,
		RequiredLevels = { 1, 3, 5, 7 },
		Ranks = {
			{ DodgeChance = 0.05 },
			{ DodgeChance = 0.10 },
			{ DodgeChance = 0.12 },
			{ DodgeChance = 0.16 },
		},
	},
	Skill1 = {
		Id = "ShadowClones",
		Slot = "Skill1",
		Name = "Clones de Sombra",
		DamageType = "Physical",
		Description = "Invoca 1/2/3/4 clones que persiguen y golpean enemigos. Cada clon tiene 10% de tu Vida Máxima e inflige 20% de tu ataque actual (escala con nivel y Modo Kurama).",
		MaxRank = 4,
		RequiredLevels = { 1, 3, 5, 7 },
		Ranks = {
			{ CloneCount = 1, CloneDamageRatio = 0.20, CloneHealthRatio = 0.10, Duration = 8.0, Cooldown = 11.0, ManaCost = 55 },
			{ CloneCount = 2, CloneDamageRatio = 0.20, CloneHealthRatio = 0.10, Duration = 9.0, Cooldown = 10.5, ManaCost = 65 },
			{ CloneCount = 3, CloneDamageRatio = 0.20, CloneHealthRatio = 0.10, Duration = 10.0, Cooldown = 10.0, ManaCost = 75 },
			{ CloneCount = 4, CloneDamageRatio = 0.20, CloneHealthRatio = 0.10, Duration = 11.0, Cooldown = 11.5, ManaCost = 85 },
		},
	},
	Skill2 = {
		Id = "Rasengan",
		Slot = "Skill2",
		Name = "Rasengan",
		DamageType = "Special",
		Description = "Embiste hacia el cursor y, al chocar con el primer enemigo, desata una onda expansiva de chakra que daña y empuja a los enemigos cercanos.",
		MaxRank = 4,
		RequiredLevels = { 1, 3, 5, 7 },
		Ranks = {
			{ Damage = 55, Range = 26, Radius = 9.0, KnockbackDistance = 10, Cooldown = 8.0, ManaCost = 65 },
			{ Damage = 85, Range = 28, Radius = 9.5, KnockbackDistance = 11, Cooldown = 7.5, ManaCost = 75 },
			{ Damage = 115, Range = 30, Radius = 10.0, KnockbackDistance = 12, Cooldown = 7.0, ManaCost = 85 },
			{ Damage = 145, Range = 32, Radius = 11.0, KnockbackDistance = 14, Cooldown = 6.0, ManaCost = 95 },
		},
	},
	Ultimate = {
		Id = "KuramaMode",
		Slot = "Ultimate",
		Name = "Modo Kurama",
		Description = "Desata el manto dorado de nueve colas: aumenta masivamente el daño de tus poderes, clones y básicos, tu cadencia de ataque básico y tu velocidad.",
		MaxRank = 3,
		RequiredLevels = { 4, 8, 12 },
		Ranks = {
			{ PowerBoost = 0.30, AttackSpeedBoost = 0.25, WalkSpeedBonus = 4, Duration = 10.0, Cooldown = 42.0, ManaCost = 120 },
			{ PowerBoost = 0.48, AttackSpeedBoost = 0.35, WalkSpeedBonus = 6, Duration = 12.0, Cooldown = 38.0, ManaCost = 140 },
			{ PowerBoost = 0.68, AttackSpeedBoost = 0.50, WalkSpeedBonus = 8, Duration = 14.0, Cooldown = 34.0, ManaCost = 160 },
		},
	},
}

return NAR_FoxNinja
