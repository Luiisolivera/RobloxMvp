--!strict
local shared = game:GetService("ReplicatedStorage").Shared
local Types = require(shared.Types)
local config = require(shared.Configs.ChosoConfig)

local choso: Types.EnemyArchetypeDef = {
	Id = config.Id,
	Name = "Choso",
	Universe = "JJK",
	Tier = "MiniBoss",
	TemplateName = config.Model,
	BaseHealth = config.Health,
	BaseDamage = config.Damage,
	DamageType = "Special",
	WalkSpeed = config.WalkSpeed,
	AttackRange = config.AttackRange,
	AttackCooldown = config.AttackCooldown,
	GoldReward = 130,
	FragmentReward = 20,
	PrimaryColor = Color3.fromRGB(187, 9, 44),
}
return choso
