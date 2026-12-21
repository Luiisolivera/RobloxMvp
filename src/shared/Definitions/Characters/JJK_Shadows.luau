--!strict
-- Personaje jugable: Domador de Diez Sombras (Universo JJK).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local JJK_Shadows: Types.CharacterDef = {
	Id = "JJK_Shadows",
	Name = "Domador de Diez Sombras",
	Universe = "JJK",
	Rarity = "Epic",
	BaseHealth = 120,
	HealthPerLevel = 14,
	BaseWalkSpeed = 20,
	AttackPerLevel = 5,
	Passive = {
		Id = "ShadowStride",
		Slot = "Passive",
		Name = "Paso Sombrío",
		Description = "Aumenta la velocidad de movimiento tras usar cualquier habilidad.",
		Cooldown = 0,
		BaseDamage = 0,
	},
	Skill1 = {
		Id = "DivineDogs",
		Slot = "Skill1",
		Name = "Lobos de Jade",
		DamageType = "Physical",
		Description = "Envía una embestida de sombras que muerde al objetivo frontal.",
		Cooldown = 3.0,
		BaseDamage = 36,
		Range = 45,
	},
	Skill2 = {
		Id = "NueLightning",
		Slot = "Skill2",
		Name = "Descarga de Nue",
		DamageType = "Special",
		Description = "Un ave de sombra cae en picada electrocutando un área.",
		Cooldown = 6.5,
		BaseDamage = 48,
		Radius = 16,
	},
	Ultimate = {
		Id = "ChimeraShadowGarden",
		Slot = "Ultimate",
		Name = "Jardín Quimera Sombrío",
		DamageType = "Special",
		Description = "Inunda el suelo en sombras dañando y ralentizando a todos los enemigos del área.",
		Cooldown = 22.0,
		BaseDamage = 150,
		Radius = 30,
	},
}

return JJK_Shadows
