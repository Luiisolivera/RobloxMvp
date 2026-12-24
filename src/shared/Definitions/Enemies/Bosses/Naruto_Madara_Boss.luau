--!strict
-- Jefe Final de la Etapa 9 del arco de Naruto (Campo de Guerra): Madara Uchiha.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Naruto_Madara_Boss: Types.EnemyArchetypeDef = {
	Id = "Naruto_Madara_Boss",
	Name = "Madara Uchiha",
	Universe = "Naruto",
	Tier = "FinalBoss",
	TemplateName = "CommonEnemy",
	BaseHealth = 2150,
	BaseDamage = 46,
	DamageType = "Special",
	WalkSpeed = 15.5,
	AttackRange = 18.0,
	AttackCooldown = 1.25,
	GoldReward = 280,
	FragmentReward = 45,
	PrimaryColor = Color3.fromRGB(205, 30, 55),
}

return Naruto_Madara_Boss
