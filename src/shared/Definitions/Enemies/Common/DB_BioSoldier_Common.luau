--!strict
-- Enemigo común de Dragon Ball: Bio-Soldado Invasor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local DB_BioSoldier_Common: Types.EnemyArchetypeDef = {
	Id = "DB_BioSoldier_Common",
	Name = "Bio-Soldado Invasor",
	Universe = "DragonBall",
	Tier = "Common",
	TemplateName = "CommonEnemy",
	BaseHealth = 58,
	BaseDamage = 11,
	DamageType = "Physical",
	WalkSpeed = 14.0,
	AttackRange = 6.0,
	AttackCooldown = 1.05,
	GoldReward = 15,
	FragmentReward = 0,
	PrimaryColor = Color3.fromRGB(115, 235, 95),
}

return DB_BioSoldier_Common
