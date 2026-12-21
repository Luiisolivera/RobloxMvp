--!strict
-- Personaje jugable: Hechicera de Resonancia (Universo JJK).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local JJK_StrawDoll: Types.CharacterDef = {
	Id = "JJK_StrawDoll",
	Name = "Hechicera de Resonancia",
	Universe = "JJK",
	Rarity = "Rare",
	BaseHealth = 115,
	HealthPerLevel = 14,
	BaseWalkSpeed = 20,
	AttackPerLevel = 5,
	Passive = {
		Id = "CursedNails",
		Slot = "Passive",
		Name = "Clavos Malditos",
		Description = "Los enemigos golpeados quedan marcados recibiendo daño extra de detonaciones.",
		Cooldown = 0,
		BaseDamage = 0,
	},
	Skill1 = {
		Id = "NailVolley",
		Slot = "Skill1",
		Name = "Ráfaga de Clavos",
		DamageType = "Special",
		Description = "Dispara clavos imbuidos en energía maldita hacia el cursor.",
		Cooldown = 1.8,
		BaseDamage = 28,
		Range = 75,
	},
	Skill2 = {
		Id = "Hairpin",
		Slot = "Skill2",
		Name = "Horquilla Explosiva",
		DamageType = "Special",
		Description = "Detona los clavos cercanos provocando daño en área.",
		Cooldown = 5.5,
		BaseDamage = 52,
		Radius = 18,
	},
	Ultimate = {
		Id = "Resonance",
		Slot = "Ultimate",
		Name = "Resonancia Letal",
		DamageType = "Special",
		Description = "Golpea el núcleo maldito dañando simultáneamente a todos los enemigos marcados.",
		Cooldown = 20.0,
		BaseDamage = 145,
		Radius = 40,
	},
}

return JJK_StrawDoll
