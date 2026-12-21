--!strict
-- Personaje jugable: Guerrero Saiyajin (Universo Dragon Ball).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local DB_SaiyanWarrior: Types.CharacterDef = {
	Id = "DB_SaiyanWarrior",
	Name = "Guerrero Saiyajin",
	Universe = "DragonBall",
	Rarity = "Legendary",
	BaseHealth = 130,
	HealthPerLevel = 16,
	BaseWalkSpeed = 21,
	AttackPerLevel = 5,
	Passive = {
		Id = "ZenkaiSpirit",
		Slot = "Passive",
		Name = "Espíritu Saiyajin",
		Description = "Aumenta tu daño cuanto menor sea tu porcentaje de vida actual.",
		Cooldown = 0,
		BaseDamage = 0,
	},
	Skill1 = {
		Id = "KiBlastVolley",
		Slot = "Skill1",
		Name = "Ráfaga de Ki",
		DamageType = "Special",
		Description = "Dispara esferas veloces de energía Ki a media distancia.",
		Cooldown = 1.6,
		BaseDamage = 30,
		Range = 80,
	},
	Skill2 = {
		Id = "DragonSmash",
		Slot = "Skill2",
		Name = "Impacto Meteoro",
		DamageType = "Physical",
		Description = "Avanza rápidamente propinando un golpe cargado de Ki.",
		Cooldown = 5.0,
		BaseDamage = 48,
		Range = 24,
	},
	Ultimate = {
		Id = "KameBeam",
		Slot = "Ultimate",
		Name = "Onda Tortuga Suprema",
		DamageType = "Special",
		Description = "Canaliza un poderoso haz continuo de energía azul en línea recta.",
		Cooldown = 21.0,
		BaseDamage = 175,
		Range = 95,
	},
}

return DB_SaiyanWarrior
