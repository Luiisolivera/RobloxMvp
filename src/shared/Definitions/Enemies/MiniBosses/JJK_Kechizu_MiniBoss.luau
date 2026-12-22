--!strict
local shared = game:GetService("ReplicatedStorage").Shared
local Types = require(shared.Types)
local config = require(shared.Configs.KechizuConfig)

local kechizu: Types.EnemyArchetypeDef = {
	Id = config.Id,
	Name = "Kechizu",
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
	PrimaryColor = Color3.fromRGB(82, 149, 150),
}
return kechizu
