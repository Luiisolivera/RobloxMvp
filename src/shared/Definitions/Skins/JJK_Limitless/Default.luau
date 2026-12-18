--!strict
-- Apariencia predeterminada del Hechicero del Infinito (JJK_Limitless).
-- Separada de Characters/JJK_Limitless.luau para desacoplar estética de balance.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Default: Types.SkinDef = {
	Id = "JJK_Limitless_Default",
	CharacterId = "JJK_Limitless",
	Name = "Hechicero del Infinito (Base)",
	Rarity = "Mythic",
	IsDefault = true,
	ModelTemplateName = "JJK_Limitless",
	Appearance = {
		SkinColor = Color3.fromRGB(234, 200, 160),
		HeadColor = Color3.fromRGB(234, 200, 160),
		TorsoColor = Color3.fromRGB(22, 18, 30),
		LeftArmColor = Color3.fromRGB(22, 18, 30),
		RightArmColor = Color3.fromRGB(22, 18, 30),
		LeftLegColor = Color3.fromRGB(16, 14, 24),
		RightLegColor = Color3.fromRGB(16, 14, 24),
		-- Shirt = 0,
		-- Pants = 0,
		-- HairAccessory = "",
		-- FaceAccessory = "",
		Hair = {
			Enabled = true,
			BaseColor = Color3.fromRGB(245, 245, 255),
			TipColor = Color3.fromRGB(205, 195, 235),
			SpikeCount = 14,
			SideSpikeBaseLength = 0.8,
			SideSpikeLengthStep = 0.25,
			SideSpikeLift = 1.1,
			TopSpikeCount = 5,
			TopSpikeBaseLength = 1.0,
			SpikeThickness = 0.22,
		},
		Blindfold = {
			Enabled = true,
			Color = Color3.fromRGB(15, 15, 15),
			HeightScale = 0.34,
		},
		Collar = {
			Enabled = true,
			Color = Color3.fromRGB(22, 18, 30),
			TrimColor = Color3.fromRGB(110, 60, 170),
			Height = 0.55,
			WidthScale = 0.62,
		},
	},
}

return Default
