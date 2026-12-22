--!strict
local shared = game:GetService("ReplicatedStorage").Shared
local Types = require(shared.Types)
local config = require(shared.Configs.KabutoConfig)

local kabuto: Types.EnemyArchetypeDef = {
	Id = config.Id,
	Name = "Kabuto · Modo sabio",
	Universe = "Naruto",
	Tier = "MiniBoss",
	TemplateName = config.Model,
	BaseHealth = config.Health,
	BaseDamage = config.Damage,
	DamageType = "Physical",
	WalkSpeed = config.WalkSpeed,
	AttackRange = config.AttackRange,
	AttackCooldown = config.AttackCooldown,
	GoldReward = 135,
	FragmentReward = 20,
	PrimaryColor = Color3.fromRGB(152, 84, 204),
}

return kabuto
