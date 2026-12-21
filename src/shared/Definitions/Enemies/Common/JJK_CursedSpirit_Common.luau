--!strict
-- Enemigo común de Jujutsu Kaisen: Maldición Menor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local JJK_CursedSpirit_Common: Types.EnemyArchetypeDef = {
	Id = "JJK_CursedSpirit_Common",
	Name = "Maldición Menor",
	Universe = "JJK",
	Tier = "Common",
	TemplateName = "CommonEnemy",
	BaseHealth = 55,
	BaseDamage = 10,
	DamageType = "Special",
	WalkSpeed = 13.5,
	AttackRange = 16.0,
	AttackCooldown = 1.1,
	GoldReward = 15,
	FragmentReward = 0,
	PrimaryColor = Color3.fromRGB(155, 55, 255),
}

return JJK_CursedSpirit_Common
