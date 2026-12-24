--!strict
-- Jefe de la Etapa 3 del arco de Naruto (Estadio Chunin): Gaara / Shukaku.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Naruto_Gaara_Boss: Types.EnemyArchetypeDef = {
	Id = "Naruto_Gaara_Boss",
	Name = "Gaara / Shukaku",
	Universe = "Naruto",
	Tier = "FinalBoss",
	TemplateName = "CommonEnemy",
	BaseHealth = 780,
	BaseDamage = 28,
	DamageType = "Special",
	WalkSpeed = 12.5,
	AttackRange = 18.0,
	AttackCooldown = 1.45,
	GoldReward = 110,
	FragmentReward = 20,
	PrimaryColor = Color3.fromRGB(215, 170, 95),
}

return Naruto_Gaara_Boss
