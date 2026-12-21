--!strict
-- Minijefe de Jujutsu Kaisen: Portador del Dedo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local JJK_FingerBearer_MiniBoss: Types.EnemyArchetypeDef = {
	Id = "JJK_FingerBearer_MiniBoss",
	Name = "Portador del Dedo (Minijefe)",
	Universe = "JJK",
	Tier = "MiniBoss",
	TemplateName = "CommonEnemy",
	BaseHealth = 320,
	BaseDamage = 22,
	DamageType = "Special",
	WalkSpeed = 15,
	AttackRange = 8.0,
	AttackCooldown = 1.3,
	GoldReward = 85,
	FragmentReward = 20,
	PrimaryColor = Color3.fromRGB(200, 75, 255),
}

return JJK_FingerBearer_MiniBoss
