--!strict
-- Minijefe de la Etapa 5 del arco de Naruto (Bosque de Jashin): Hidan y Kakuzu.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Naruto_HidanKakuzu_MiniBoss: Types.EnemyArchetypeDef = {
	Id = "Naruto_HidanKakuzu_MiniBoss",
	Name = "Hidan y Kakuzu",
	Universe = "Naruto",
	Tier = "MiniBoss",
	TemplateName = "CommonEnemy",
	BaseHealth = 980,
	BaseDamage = 32,
	DamageType = "Physical",
	WalkSpeed = 13.5,
	AttackRange = 10.0,
	AttackCooldown = 1.3,
	GoldReward = 110,
	FragmentReward = 18,
	PrimaryColor = Color3.fromRGB(190, 35, 55),
}

return Naruto_HidanKakuzu_MiniBoss
