--!strict
-- Personaje jugable: Elegido del Viento (Universo Black Clover).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local BC_WindSpirit: Types.CharacterDef = {
	Id = "BC_WindSpirit",
	Name = "Elegido del Viento",
	Universe = "BlackClover",
	Rarity = "Epic",
	BaseHealth = 115,
	HealthPerLevel = 13,
	BaseWalkSpeed = 22,
	AttackPerLevel = 5,
	Passive = {
		Id = "SylphBlessing",
		Slot = "Passive",
		Name = "Bendición de Bell",
		Description = "Otorga velocidad de movimiento adicional constante y proyectiles más veloces.",
		Cooldown = 0,
		BaseDamage = 0,
	},
	Skill1 = {
		Id = "CrescentKamaitachi",
		Slot = "Skill1",
		Name = "Hoz de Viento",
		DamageType = "Special",
		Description = "Dispara ráfagas cortantes de viento esmeralda en abanico.",
		Cooldown = 1.8,
		BaseDamage = 31,
		Range = 85,
	},
	Skill2 = {
		Id = "ToweringTornado",
		Slot = "Skill2",
		Name = "Tornado Ascendente",
		DamageType = "Special",
		Description = "Invoca un remolino que levanta y empuja a los enemigos cercanos.",
		Cooldown = 6.0,
		BaseDamage = 48,
		Radius = 18,
	},
	Ultimate = {
		Id = "SpiritStorm",
		Slot = "Ultimate",
		Name = "Tormenta Espiritual",
		DamageType = "Special",
		Description = "Dispara una lanza colosal de maná de viento que perfora toda la arena.",
		Cooldown = 21.0,
		BaseDamage = 168,
		Range = 105,
	},
}

return BC_WindSpirit
