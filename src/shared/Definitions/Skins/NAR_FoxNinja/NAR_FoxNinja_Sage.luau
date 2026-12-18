--!strict
-- Skin Épica para Shinobi del Zorro (NAR_FoxNinja): Modo Sabio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local NAR_FoxNinja_Sage: Types.SkinDef = {
	Id = "NAR_FoxNinja_Sage",
	CharacterId = "NAR_FoxNinja",
	Name = "Modo Sabio",
	Rarity = "Epic",
	FragmentCost = 200,
	ModelTemplateName = "NAR_FoxNinja_Sage",
	Appearance = {
		TorsoColor = Color3.fromRGB(185, 32, 42),
		LeftArmColor = Color3.fromRGB(185, 32, 42),
		RightArmColor = Color3.fromRGB(185, 32, 42),
		LeftLegColor = Color3.fromRGB(28, 28, 36),
		RightLegColor = Color3.fromRGB(28, 28, 36),
	},
	AbilityVisuals = {
		BasicAttack = {
			PrimaryColor = Color3.fromRGB(255, 215, 70),
		},
	},
}

return NAR_FoxNinja_Sage
