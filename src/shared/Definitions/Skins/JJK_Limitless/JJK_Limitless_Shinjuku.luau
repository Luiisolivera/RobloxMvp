--!strict
-- Skin Rara para Hechicero del Infinito (JJK_Limitless): Traje Shinjuku.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local JJK_Limitless_Shinjuku: Types.SkinDef = {
	Id = "JJK_Limitless_Shinjuku",
	CharacterId = "JJK_Limitless",
	Name = "Shinjuku",
	Rarity = "Rare",
	FragmentCost = 120,
	ModelTemplateName = "JJK_Limitless_Shinjuku",
	-- Sobreescribe solo lo que cambia respecto a Skins/JJK_Limitless/Default.luau
	Appearance = {
		TorsoColor = Color3.fromRGB(235, 238, 245),
		LeftArmColor = Color3.fromRGB(22, 24, 32),
		RightArmColor = Color3.fromRGB(22, 24, 32),
		LeftLegColor = Color3.fromRGB(18, 20, 26),
		RightLegColor = Color3.fromRGB(18, 20, 26),
		Blindfold = {
			Enabled = false,
		},
		Collar = {
			Color = Color3.fromRGB(235, 238, 245),
			TrimColor = Color3.fromRGB(45, 45, 60),
		},
		-- Shirt = 0,
		-- Pants = 0,
	},
	AbilityVisuals = {
		BasicAttack = {
			PrimaryColor = Color3.fromRGB(175, 230, 255),
		},
	},
}

return JJK_Limitless_Shinjuku
