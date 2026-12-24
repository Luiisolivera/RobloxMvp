--!strict
-- Enemigo común del arco de Naruto: Ninja del Sonido (ataques de chakra a distancia).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Naruto_SoundNinja_Common: Types.EnemyArchetypeDef = {
	Id = "Naruto_SoundNinja_Common",
	Name = "Ninja del Sonido",
	Universe = "Naruto",
	Tier = "Common",
	TemplateName = "CommonEnemy",
	BaseHealth = 52,
	BaseDamage = 13,
	DamageType = "Special",
	WalkSpeed = 13.5,
	AttackRange = 16.0,
	AttackCooldown = 1.25,
	GoldReward = 9,
	FragmentReward = 0,
	PrimaryColor = Color3.fromRGB(150, 85, 210),
}

return Naruto_SoundNinja_Common
