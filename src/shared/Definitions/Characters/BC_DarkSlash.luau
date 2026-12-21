--!strict
-- Personaje jugable: Capitán de la Oscuridad (Universo Black Clover).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local BC_DarkSlash: Types.CharacterDef = {
	Id = "BC_DarkSlash",
	Name = "Capitán de la Oscuridad",
	Universe = "BlackClover",
	Rarity = "Mythic",
	BaseHealth = 135,
	HealthPerLevel = 16,
	BaseWalkSpeed = 20,
	AttackPerLevel = 6,
	Passive = {
		Id = "KiDetection",
		Slot = "Passive",
		Name = "Lectura de Ki",
		Description = "Aumenta la probabilidad de esquivar o mitigar golpes cuerpo a cuerpo.",
		Cooldown = 0,
		BaseDamage = 0,
	},
	Skill1 = {
		Id = "DarkCloakedLightlessSlash",
		Slot = "Skill1",
		Name = "Tajo Oscuro",
		DamageType = "Special",
		Description = "Onda veloz de magia de oscuridad que corta a distancia.",
		Cooldown = 1.5,
		BaseDamage = 35,
		Range = 85,
	},
	Skill2 = {
		Id = "BlackHoleZone",
		Slot = "Skill2",
		Name = "Agujero Negro",
		DamageType = "Special",
		Description = "Coloca una singularidad oscura que absorbe y paraliza brevemente enemigos cercanos.",
		Cooldown = 7.0,
		BaseDamage = 45,
		Radius = 16,
	},
	Ultimate = {
		Id = "DimensionSlashEquinox",
		Slot = "Ultimate",
		Name = "Corte Dimensional: Equinoccio",
		DamageType = "Special",
		Description = "Un tajo que corta el espacio mismo infligiendo daño masivo instantáneo en línea.",
		Cooldown = 24.0,
		BaseDamage = 195,
		Range = 100,
	},
}

return BC_DarkSlash
