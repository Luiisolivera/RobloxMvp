--!strict
-- Skin Mítica para Hechicero del Infinito (JJK_Limitless): Despertar Celestial.
-- Cambia tanto su apariencia física como la paleta de energía de sus habilidades.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local JJK_Limitless_Awakened: Types.SkinDef = {
	Id = "JJK_Limitless_Awakened",
	CharacterId = "JJK_Limitless",
	Name = "Despertar Celestial",
	Rarity = "Mythic",
	FragmentCost = 350,
	ModelTemplateName = "JJK_Limitless_Awakened",
	Appearance = {
		HeadColor = Color3.fromRGB(250, 232, 218),
		TorsoColor = Color3.fromRGB(45, 28, 78),
		LeftArmColor = Color3.fromRGB(60, 40, 105),
		RightArmColor = Color3.fromRGB(60, 40, 105),
		LeftLegColor = Color3.fromRGB(24, 18, 42),
		RightLegColor = Color3.fromRGB(24, 18, 42),
		HeightScale = 1.04,
	},
	AbilityVisuals = {
		BasicAttack = {
			PrimaryColor = Color3.fromRGB(255, 215, 95),
		},
		Skill1 = {
			CustomName = "Azul Celestial",
			PrimaryColor = Color3.fromRGB(105, 235, 255),
			SecondaryColor = Color3.fromRGB(255, 225, 130),
		},
		Skill2 = {
			CustomName = "Rojo Carmesí",
			PrimaryColor = Color3.fromRGB(255, 70, 135),
		},
		Ultimate = {
			CustomName = "Púrpura Imperial",
			PrimaryColor = Color3.fromRGB(255, 180, 75),
			SecondaryColor = Color3.fromRGB(190, 85, 255),
		},
	},
}

return JJK_Limitless_Awakened
