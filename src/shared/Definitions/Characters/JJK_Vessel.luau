--!strict
-- Personaje jugable: Recipiente Maldito (Universo JJK).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local JJK_Vessel: Types.CharacterDef = {
	Id = "JJK_Vessel",
	Name = "Recipiente Maldito",
	Universe = "JJK",
	Rarity = "Rare",
	BaseHealth = 135,
	HealthPerLevel = 16,
	BaseWalkSpeed = 21,
	AttackPerLevel = 4,
	Passive = {
		Id = "BlackFlashChance",
		Slot = "Passive",
		Name = "Destello Negro",
		Description = "Tus habilidades tienen probabilidad de asestar un impacto crítico de energía maldita.",
		Cooldown = 0,
		BaseDamage = 0,
	},
	Skill1 = {
		Id = "DivergentFist",
		Slot = "Skill1",
		Name = "Puño Divergente",
		Description = "Golpe frontal con un segundo impacto retardado de energía maldita.",
		Cooldown = 2.0,
		BaseDamage = 32,
		Range = 14,
	},
	Skill2 = {
		Id = "CursedShockwave",
		Slot = "Skill2",
		Name = "Onda de Impacto",
		Description = "Golpea el suelo liberando una onda corta que empuja enemigos cercanos.",
		Cooldown = 5.5,
		BaseDamage = 44,
		Radius = 16,
	},
	Ultimate = {
		Id = "BlackFlashBarrage",
		Slot = "Ultimate",
		Name = "Ráfaga de Destello Negro",
		Description = "Desata una serie de golpes concentrados de altísimo daño frente a ti.",
		Cooldown = 18.0,
		BaseDamage = 130,
		Range = 22,
	},
}

return JJK_Vessel
