--!strict
-- Minijefe de Black Clover: Mago del Tercer Ojo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local BC_MidnightEye_MiniBoss: Types.EnemyArchetypeDef = {
	Id = "BC_MidnightEye_MiniBoss",
	Name = "Mago del Tercer Ojo (Minijefe)",
	Universe = "BlackClover",
	Tier = "MiniBoss",
	TemplateName = "CommonEnemy",
	BaseHealth = 330,
	BaseDamage = 22,
	DamageType = "Special",
	WalkSpeed = 15.0,
	AttackRange = 8.5,
	AttackCooldown = 1.3,
	GoldReward = 85,
	FragmentReward = 20,
	PrimaryColor = Color3.fromRGB(255, 95, 95),
}

return BC_MidnightEye_MiniBoss
