--!strict
-- Definición declarativa de Kimimaro como Minijefe del universo Naruto.

local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local config = require(Shared.Configs.KimimaroConfig)

local kimimaro: Types.EnemyArchetypeDef = {
	Id = config.Id,
	Name = "Kimimaro",
	Universe = "Naruto",
	Tier = "MiniBoss",
	TemplateName = config.Model,
	BaseHealth = config.Health,
	BaseDamage = config.Damage,
	DamageType = "Physical",
	WalkSpeed = config.WalkSpeed,
	AttackRange = config.AttackRange,
	AttackCooldown = config.AttackCooldown,
	GoldReward = config.GoldReward,
	FragmentReward = config.FragmentReward,
	PrimaryColor = Color3.fromRGB(221, 209, 184),
}

return kimimaro
