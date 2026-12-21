--!strict
-- Jefe Final de Dragon Ball: Emperador Galáctico.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local DB_GalacticTyrant_Boss: Types.EnemyArchetypeDef = {
	Id = "DB_GalacticTyrant_Boss",
	Name = "Emperador Galáctico (Jefe Final)",
	Universe = "DragonBall",
	Tier = "FinalBoss",
	TemplateName = "CommonEnemy",
	BaseHealth = 820,
	BaseDamage = 34,
	DamageType = "Special",
	WalkSpeed = 17.0,
	AttackRange = 10.5,
	AttackCooldown = 1.15,
	GoldReward = 200,
	FragmentReward = 75,
	PrimaryColor = Color3.fromRGB(210, 70, 255),
}

return DB_GalacticTyrant_Boss
