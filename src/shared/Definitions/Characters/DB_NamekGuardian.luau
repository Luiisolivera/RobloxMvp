--!strict
-- Personaje jugable: Guardián Namekiano (Universo Dragon Ball).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local DB_NamekGuardian: Types.CharacterDef = {
	Id = "DB_NamekGuardian",
	Name = "Guardián Namekiano",
	Universe = "DragonBall",
	Rarity = "Epic",
	BaseHealth = 145,
	HealthPerLevel = 18,
	BaseWalkSpeed = 19,
	AttackPerLevel = 4,
	Passive = {
		Id = "NamekRegen",
		Slot = "Passive",
		Name = "Regeneración Namekiana",
		Description = "Regenera una pequeña cantidad de vida de forma constante durante el combate.",
		Cooldown = 0,
		BaseDamage = 0,
	},
	Skill1 = {
		Id = "DemonHand",
		Slot = "Skill1",
		Name = "Golpe Elástico",
		DamageType = "Physical",
		Description = "Ataque físico de alcance medio que atrae ligeramente al enemigo.",
		Cooldown = 2.5,
		BaseDamage = 34,
		Range = 36,
	},
	Skill2 = {
		Id = "ExplosiveDemonWave",
		Slot = "Skill2",
		Name = "Onda Explosiva",
		DamageType = "Special",
		Description = "Libera un escudo explosivo de Ki alrededor del personaje.",
		Cooldown = 6.5,
		BaseDamage = 46,
		Radius = 18,
	},
	Ultimate = {
		Id = "SpecialBeamCannon",
		Slot = "Ultimate",
		Name = "Taladro de Luz",
		DamageType = "Special",
		Description = "Rayo espiral hiperconcentrado que ignora defensas y atraviesa todo.",
		Cooldown = 20.0,
		BaseDamage = 165,
		Range = 100,
	},
}

return DB_NamekGuardian
