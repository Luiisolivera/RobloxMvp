--!strict
-- Minijefe de Dragon Ball: Comandante de Fuerzas Especiales.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local DB_EliteForce_MiniBoss: Types.EnemyArchetypeDef = {
	Id = "DB_EliteForce_MiniBoss",
	Name = "Comandante de Fuerzas Especiales (Minijefe)",
	Universe = "DragonBall",
	Tier = "MiniBoss",
	TemplateName = "CommonEnemy",
	BaseHealth = 340,
	BaseDamage = 23,
	DamageType = "Physical",
	WalkSpeed = 15.5,
	AttackRange = 8.0,
	AttackCooldown = 1.25,
	GoldReward = 85,
	FragmentReward = 20,
	PrimaryColor = Color3.fromRGB(255, 175, 45),
}

return DB_EliteForce_MiniBoss
