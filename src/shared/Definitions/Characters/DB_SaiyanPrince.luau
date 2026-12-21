--!strict
-- Personaje jugable: Príncipe Orgulloso (Universo Dragon Ball).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local DB_SaiyanPrince: Types.CharacterDef = {
	Id = "DB_SaiyanPrince",
	Name = "Príncipe Orgulloso",
	Universe = "DragonBall",
	Rarity = "Legendary",
	BaseHealth = 125,
	HealthPerLevel = 15,
	BaseWalkSpeed = 21,
	AttackPerLevel = 6,
	Passive = {
		Id = "RoyalPride",
		Slot = "Passive",
		Name = "Orgullo Real",
		Description = "Derrotar élites o jefes otorga bonificación temporal de ataque.",
		Cooldown = 0,
		BaseDamage = 0,
	},
	Skill1 = {
		Id = "GalickWave",
		Slot = "Skill1",
		Name = "Cañón Púrpura",
		DamageType = "Special",
		Description = "Proyectil perforante de energía púrpura de alta velocidad.",
		Cooldown = 2.4,
		BaseDamage = 38,
		Range = 85,
	},
	Skill2 = {
		Id = "BigBangSphere",
		Slot = "Skill2",
		Name = "Esfera Explosiva",
		DamageType = "Special",
		Description = "Lanza un orbe condensado que detona en un gran radio al impactar.",
		Cooldown = 6.0,
		BaseDamage = 58,
		Radius = 20,
	},
	Ultimate = {
		Id = "FinalFlashBeam",
		Slot = "Ultimate",
		Name = "Destello Final",
		DamageType = "Special",
		Description = "Descarga dorada devastadora que barre toda la sala frente al jugador.",
		Cooldown = 23.0,
		BaseDamage = 180,
		Range = 100,
	},
}

return DB_SaiyanPrince
