--!strict
-- Minijefe de la Etapa 4 del arco de Naruto (Cañón de Arcilla): Deidara.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Naruto_Deidara_MiniBoss: Types.EnemyArchetypeDef = {
	Id = "Naruto_Deidara_MiniBoss",
	Name = "Deidara",
	Universe = "Naruto",
	Tier = "MiniBoss",
	TemplateName = "CommonEnemy",
	BaseHealth = 820,
	BaseDamage = 30,
	DamageType = "Special",
	WalkSpeed = 13.5,
	AttackRange = 20.0,
	AttackCooldown = 1.5,
	GoldReward = 95,
	FragmentReward = 16,
	PrimaryColor = Color3.fromRGB(245, 195, 55),
}

return Naruto_Deidara_MiniBoss
