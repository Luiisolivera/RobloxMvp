--!strict
-- Jefe Final de Naruto: Vael, el Soberano del Abismo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Naruto_AbyssSovereign_Boss: Types.EnemyArchetypeDef = {
	Id = "Naruto_AbyssSovereign_Boss",
	Name = "Vael, el Soberano del Abismo (Jefe Final)",
	Universe = "Naruto",
	Tier = "FinalBoss",
	TemplateName = "VaelProcedural",
	BaseHealth = 2400,
	BaseDamage = 45,
	DamageType = "Special",
	WalkSpeed = 10,
	AttackRange = 30,
	AttackCooldown = 4,
	GoldReward = 350,
	FragmentReward = 35,
	PrimaryColor = Color3.fromRGB(125, 55, 210),
}

return Naruto_AbyssSovereign_Boss
