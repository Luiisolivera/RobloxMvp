--!strict
local shared = game:GetService("ReplicatedStorage").Shared
local Types = require(shared.Types)
local config = require(shared.Configs.HornedFighterConfig)

local fighter: Types.EnemyArchetypeDef = {
	Id = config.Id,
	Name = "Hanami",
	Universe = "JJK",
	Tier = "MiniBoss",
	TemplateName = config.Model,
	BaseHealth = config.Health,
	BaseDamage = config.Damage,
	DamageType = "Physical",
	WalkSpeed = config.WalkSpeed,
	AttackRange = config.AttackRange,
	AttackCooldown = config.AttackCooldown,
	GoldReward = 130,
	FragmentReward = 20,
	PrimaryColor = Color3.fromRGB(218, 190, 145),
}
return fighter
