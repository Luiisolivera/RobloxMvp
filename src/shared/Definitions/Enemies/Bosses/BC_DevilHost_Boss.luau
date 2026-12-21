--!strict
-- Jefe Final de Black Clover: Portador Demoníaco.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local BC_DevilHost_Boss: Types.EnemyArchetypeDef = {
	Id = "BC_DevilHost_Boss",
	Name = "Portador Demoníaco (Jefe Final)",
	Universe = "BlackClover",
	Tier = "FinalBoss",
	TemplateName = "CommonEnemy",
	BaseHealth = 800,
	BaseDamage = 33,
	DamageType = "Special",
	WalkSpeed = 16.5,
	AttackRange = 10.0,
	AttackCooldown = 1.2,
	GoldReward = 200,
	FragmentReward = 75,
	PrimaryColor = Color3.fromRGB(190, 20, 50),
}

return BC_DevilHost_Boss
