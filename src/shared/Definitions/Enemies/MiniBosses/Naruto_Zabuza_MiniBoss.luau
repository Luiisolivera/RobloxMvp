--!strict
-- Definición declarativa de Zabuza Momochi como Minijefe del universo Naruto.

local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local config = require(Shared.Configs.ZabuzaConfig)

local zabuza: Types.EnemyArchetypeDef = {
	Id = config.Id,
	Name = "Zabuza Momochi",
	Universe = "Naruto",
	Tier = "MiniBoss",
	TemplateName = config.Model,
	BaseHealth = config.Health,
	BaseDamage = config.Damage,
	DamageType = "Physical",
	WalkSpeed = config.WalkSpeed,
	AttackRange = config.AttackRange,
	AttackCooldown = config.AttackCooldown,
	GoldReward = 140,
	FragmentReward = 20,
	PrimaryColor = Color3.fromRGB(129, 206, 233),
}

return zabuza
