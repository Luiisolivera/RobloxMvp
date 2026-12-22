--!strict
-- Jefe Final de Jujutsu Kaisen: Vorak, el Soberano de Ceniza.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local JJK_KingOfCurses_Boss: Types.EnemyArchetypeDef = {
	Id = "JJK_KingOfCurses_Boss",
	Name = "Vorak, el Soberano de Ceniza (Jefe Final)",
	Universe = "JJK",
	Tier = "FinalBoss",
	TemplateName = "VorakProcedural",
	BaseHealth = 2070,
	BaseDamage = 35,
	DamageType = "Physical",
	WalkSpeed = 16.5,
	AttackRange = 25.0,
	AttackCooldown = 3.4,
	GoldReward = 250,
	FragmentReward = 80,
	PrimaryColor = Color3.fromRGB(255, 40, 50),
}

return JJK_KingOfCurses_Boss
