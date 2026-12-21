--!strict
-- Minijefe de Black Clover: Vetto · La Desesperación (Magia de Bestias).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local BC_Vetto_MiniBoss: Types.EnemyArchetypeDef = {
	Id = "BC_Vetto_MiniBoss",
	Name = "Vetto · La Desesperación (Minijefe)",
	Universe = "BlackClover",
	Tier = "MiniBoss",
	TemplateName = "VettoRig",
	BaseHealth = 3200,
	BaseDamage = 28,
	WalkSpeed = 17.5,
	AttackRange = 12.5,
	AttackCooldown = 3.0,
	GoldReward = 220,
	FragmentReward = 40,
	PrimaryColor = Color3.fromRGB(205, 110, 35),
}

return BC_Vetto_MiniBoss
