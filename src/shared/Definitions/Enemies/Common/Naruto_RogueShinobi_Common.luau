--!strict
-- Enemigo común del arco de Naruto: Shinobi Renegado (ataque cuerpo a cuerpo rápido).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Naruto_RogueShinobi_Common: Types.EnemyArchetypeDef = {
	Id = "Naruto_RogueShinobi_Common",
	Name = "Shinobi Renegado",
	Universe = "Naruto",
	Tier = "Common",
	TemplateName = "CommonEnemy",
	BaseHealth = 58,
	BaseDamage = 11,
	DamageType = "Physical",
	WalkSpeed = 14.5,
	AttackRange = 6.5,
	AttackCooldown = 1.0,
	GoldReward = 8,
	FragmentReward = 0,
	PrimaryColor = Color3.fromRGB(185, 55, 55),
}

return Naruto_RogueShinobi_Common
