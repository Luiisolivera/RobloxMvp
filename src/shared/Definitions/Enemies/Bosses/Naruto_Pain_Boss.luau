--!strict
-- Jefe de la Etapa 6 del arco de Naruto (Aldea de la Lluvia): Pain (Camino Deva).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Naruto_Pain_Boss: Types.EnemyArchetypeDef = {
	Id = "Naruto_Pain_Boss",
	Name = "Pain (Camino Deva)",
	Universe = "Naruto",
	Tier = "FinalBoss",
	TemplateName = "PainAsset",
	BaseHealth = 1180,
	BaseDamage = 36,
	DamageType = "Special",
	WalkSpeed = 13.5,
	AttackRange = 20.0,
	AttackCooldown = 1.4,
	GoldReward = 145,
	FragmentReward = 25,
	PrimaryColor = Color3.fromRGB(235, 110, 45),
}

return Naruto_Pain_Boss
