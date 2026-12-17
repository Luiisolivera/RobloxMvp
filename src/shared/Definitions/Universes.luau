--!strict
-- Catálogo de los 3 universos principales del MVP de SalvandoDimensiones.
-- Define paleta visual para la generación procedural de salas y estructura de las 10 rondas.

local Types = require(script.Parent.Parent:WaitForChild("Types"))

local Universes: { [Types.UniverseId]: Types.UniverseThemeDef } = {
	JJK = {
		Id = "JJK",
		DisplayName = "Dominio Maldito (Jujutsu Kaisen)",
		Description = "Ruinas urbanas distorsionadas por energía maldita y barreras de dominio.",
		FloorColor = Color3.fromRGB(34, 30, 48),
		AccentNeonColor = Color3.fromRGB(145, 55, 255),
		PillarColor = Color3.fromRGB(48, 44, 66),
		FogColor = Color3.fromRGB(22, 16, 40),
		TotalRounds = 10,
		MiniBossRounds = { 4, 7 },
		FinalBossRound = 10,
	},

	DragonBall = {
		Id = "DragonBall",
		DisplayName = "Planeta Devastado (Dragon Ball)",
		Description = "Mesetas rocosas y cráteres de energía Ki bajo un cielo tormentoso.",
		FloorColor = Color3.fromRGB(68, 84, 72),
		AccentNeonColor = Color3.fromRGB(255, 195, 55),
		PillarColor = Color3.fromRGB(88, 102, 86),
		FogColor = Color3.fromRGB(36, 52, 48),
		TotalRounds = 10,
		MiniBossRounds = { 4, 7 },
		FinalBossRound = 10,
	},

	BlackClover = {
		Id = "BlackClover",
		DisplayName = "Mazmorra de Maná (Black Clover)",
		Description = "Cámaras antiguas de piedra rúnica, cristales de maná y antimagia.",
		FloorColor = Color3.fromRGB(46, 50, 60),
		AccentNeonColor = Color3.fromRGB(215, 45, 75),
		PillarColor = Color3.fromRGB(64, 68, 82),
		FogColor = Color3.fromRGB(30, 22, 28),
		TotalRounds = 10,
		MiniBossRounds = { 4, 7 },
		FinalBossRound = 10,
	},
}

return Universes
