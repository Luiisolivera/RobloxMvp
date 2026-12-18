--!strict
-- Personaje jugable: Caballero de Antimagia (Universo Black Clover).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local BC_AntiMagic: Types.CharacterDef = {
	Id = "BC_AntiMagic",
	Name = "Caballero de Antimagia",
	Universe = "BlackClover",
	Rarity = "Legendary",
	BaseHealth = 140,
	HealthPerLevel = 17,
	BaseWalkSpeed = 22,
	AttackPerLevel = 5,
	Passive = {
		Id = "ZeroManaGrit",
		Slot = "Passive",
		Name = "Determinación Sin Maná",
		Description = "Inmune a penalizaciones mágicas de reducción de enfriamiento y mayor tenacidad.",
		Cooldown = 0,
		BaseDamage = 0,
	},
	Skill1 = {
		Id = "BlackSlash",
		Slot = "Skill1",
		Name = "Corte de Antimagia",
		Description = "Lanza una media luna oscura que corta proyectiles y enemigos.",
		Cooldown = 1.4,
		BaseDamage = 32,
		Range = 75,
	},
	Skill2 = {
		Id = "BullThrust",
		Slot = "Skill2",
		Name = "Embestida del Toro Negro",
		Description = "Se lanza hacia adelante con ambas espadas atravesando enemigos.",
		Cooldown = 5.0,
		BaseDamage = 50,
		Range = 28,
	},
	Ultimate = {
		Id = "BlackDivider",
		Slot = "Ultimate",
		Name = "Divisor Negro",
		Description = "Agrandamiento colosal de la espada que parte el campo de batalla en dos.",
		Cooldown = 22.0,
		BaseDamage = 175,
		Range = 45,
	},
}

return BC_AntiMagic
