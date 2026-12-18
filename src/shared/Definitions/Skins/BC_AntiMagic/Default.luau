--!strict
-- Apariencia predeterminada del Anulador de Magia (BC_AntiMagic).
-- Separada de Characters/BC_AntiMagic.luau para desacoplar estética de balance.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Default: Types.SkinDef = {
	Id = "BC_AntiMagic_Default",
	CharacterId = "BC_AntiMagic",
	Name = "Anulador de Magia (Base)",
	Rarity = "Mythic",
	IsDefault = true,
	ModelTemplateName = "BC_AntiMagic",
	Appearance = {
		SkinColor = Color3.fromRGB(235, 206, 184),
		HeadColor = Color3.fromRGB(235, 206, 184),
		TorsoColor = Color3.fromRGB(22, 20, 28),
		LeftArmColor = Color3.fromRGB(230, 228, 236),
		RightArmColor = Color3.fromRGB(24, 22, 30),
		LeftLegColor = Color3.fromRGB(20, 18, 26),
		RightLegColor = Color3.fromRGB(20, 18, 26),
		Hair = {
			Enabled = true,
			BaseColor = Color3.fromRGB(210, 214, 224),
			TipColor = Color3.fromRGB(168, 174, 190),
			SpikeCount = 14,
			SideSpikeBaseLength = 0.78,
			SideSpikeLift = 0.95,
			TopSpikeCount = 5,
		},
		Collar = {
			Enabled = true,
			Color = Color3.fromRGB(20, 18, 26),
			TrimColor = Color3.fromRGB(190, 35, 50),
			Height = 0.55,
			WidthScale = 0.68,
		},
	},
}

return Default
