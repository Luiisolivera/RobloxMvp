--!strict
-- Apariencia predeterminada del Shinobi del Zorro (NAR_FoxNinja).
-- Separada de Characters/NAR_FoxNinja.luau para desacoplar estética de balance.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Default: Types.SkinDef = {
	Id = "NAR_FoxNinja_Default",
	CharacterId = "NAR_FoxNinja",
	Name = "Shinobi del Zorro (Base)",
	Rarity = "Mythic",
	IsDefault = true,
	ModelTemplateName = "NAR_FoxNinja",
	Appearance = {
		SkinColor = Color3.fromRGB(240, 208, 178),
		HeadColor = Color3.fromRGB(240, 208, 178),
		TorsoColor = Color3.fromRGB(255, 115, 25),
		LeftArmColor = Color3.fromRGB(255, 115, 25),
		RightArmColor = Color3.fromRGB(255, 115, 25),
		LeftLegColor = Color3.fromRGB(24, 24, 30),
		RightLegColor = Color3.fromRGB(24, 24, 30),
		-- Shirt = 0,
		-- Pants = 0,
		-- HairAccessory = "",
		Hair = {
			Enabled = true,
			BaseColor = Color3.fromRGB(250, 210, 65),
			TipColor = Color3.fromRGB(235, 180, 40),
			SpikeCount = 12,
			TopSpikeCount = 4,
		},
	},
}

return Default
