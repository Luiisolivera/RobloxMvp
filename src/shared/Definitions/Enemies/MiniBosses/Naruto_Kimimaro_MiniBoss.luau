--!strict
-- Minijefe de la Etapa 2 del arco de Naruto (Bosque de Helechos): Kimimaro Kaguya.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Naruto_Kimimaro_MiniBoss: Types.EnemyArchetypeDef = {
	Id = "Naruto_Kimimaro_MiniBoss",
	Name = "Kimimaro Kaguya",
	Universe = "Naruto",
	Tier = "MiniBoss",
	TemplateName = "CommonEnemy",
	BaseHealth = 640,
	BaseDamage = 25,
	DamageType = "Physical",
	WalkSpeed = 15.5,
	AttackRange = 8.5,
	AttackCooldown = 1.2,
	GoldReward = 80,
	FragmentReward = 14,
	PrimaryColor = Color3.fromRGB(220, 210, 235),
}

return Naruto_Kimimaro_MiniBoss
