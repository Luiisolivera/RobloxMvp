--!strict
-- El brazo marfil y el borde turquesa permiten reconocer al luchador desde arriba.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local defaultSkin: Types.SkinDef = {
	Id = "JJK_Vessel_Default",
	CharacterId = "JJK_Vessel",
	Name = "Recipiente Maldito (Base)",
	Rarity = "Rare",
	IsDefault = true,
	ModelTemplateName = "JJK_Vessel",
	Appearance = {
		SkinColor = Color3.fromRGB(156, 101, 78),
		TorsoColor = Color3.fromRGB(23, 47, 56),
		LeftArmColor = Color3.fromRGB(18, 28, 39),
		RightArmColor = Color3.fromRGB(232, 218, 190),
		LeftLegColor = Color3.fromRGB(22, 25, 36),
		RightLegColor = Color3.fromRGB(22, 25, 36),
		GraphicTShirt = 0,
		Hair = {
			Enabled = true,
			BaseColor = Color3.fromRGB(23, 27, 46),
			TipColor = Color3.fromRGB(72, 148, 161),
			SpikeCount = 9, SideSpikeBaseLength = 0.52, SideSpikeLift = 0.65, TopSpikeCount = 3,
		},
		Collar = {
			Enabled = true, Height = 0.48, WidthScale = 0.76,
			Color = Color3.fromRGB(17, 28, 36), TrimColor = Color3.fromRGB(94, 214, 255),
		},
	},
}

return defaultSkin
