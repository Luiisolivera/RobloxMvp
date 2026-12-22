--!strict
local shared = game:GetService("ReplicatedStorage").Shared
local Types = require(shared.Types)
local config = require(shared.Configs.ObitoConfig)

local obito: Types.EnemyArchetypeDef = {
	Id = config.Id,
	Name = "Obito Uchiha",
	Universe = "Naruto",
	Tier = "MiniBoss",
	TemplateName = config.Model,
	BaseHealth = config.Health,
	BaseDamage = config.Damage,
	DamageType = "Special",
	WalkSpeed = config.WalkSpeed,
	AttackRange = config.AttackRange,
	AttackCooldown = config.AttackCooldown,
	GoldReward = 135,
	FragmentReward = 20,
	PrimaryColor = Color3.fromRGB(241, 116, 16),
}
return obito
