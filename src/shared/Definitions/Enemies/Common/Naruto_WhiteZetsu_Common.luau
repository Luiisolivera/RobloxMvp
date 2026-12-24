--!strict
-- Enemigo común del arco de Naruto: Zetsu Blanco (resistente en las etapas tardías de la guerra).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Naruto_WhiteZetsu_Common: Types.EnemyArchetypeDef = {
	Id = "Naruto_WhiteZetsu_Common",
	Name = "Zetsu Blanco",
	Universe = "Naruto",
	Tier = "Common",
	TemplateName = "CommonEnemy",
	BaseHealth = 78,
	BaseDamage = 12,
	DamageType = "Physical",
	WalkSpeed = 12.5,
	AttackRange = 7.0,
	AttackCooldown = 1.15,
	GoldReward = 10,
	FragmentReward = 0,
	PrimaryColor = Color3.fromRGB(220, 235, 210),
}

return Naruto_WhiteZetsu_Common
