--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Config = require(ReplicatedStorage.Shared.Configs.SukunaConfig)

local definition: Types.EnemyArchetypeDef = {
	Id = "Sukuna",
	Name = Config.DisplayName,
	Universe = "JJK",
	Tier = "FinalBoss",
	TemplateName = "",
	BaseHealth = Config.Health,
	BaseDamage = Config.Damage,
	WalkSpeed = Config.WalkSpeed,
	AttackRange = Config.AttackRange,
	AttackCooldown = Config.AttackCooldown,
	GoldReward = Config.Gold,
	FragmentReward = 80,
	PrimaryColor = Color3.fromRGB(153, 42, 255),
}
return definition
