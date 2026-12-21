--!strict
-- Enemigo común de Black Clover: Clon de Maná Corrupto.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local BC_ManaGolem_Common: Types.EnemyArchetypeDef = {
	Id = "BC_ManaGolem_Common",
	Name = "Clon de Maná Corrupto",
	Universe = "BlackClover",
	Tier = "Common",
	TemplateName = "CommonEnemy",
	BaseHealth = 60,
	BaseDamage = 10,
	DamageType = "Special",
	WalkSpeed = 13.0,
	AttackRange = 16.0,
	AttackCooldown = 1.15,
	GoldReward = 15,
	FragmentReward = 0,
	PrimaryColor = Color3.fromRGB(220, 60, 80),
}

return BC_ManaGolem_Common
