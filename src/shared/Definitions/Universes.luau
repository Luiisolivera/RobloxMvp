--!strict
-- Catálogo de los 3 universos principales del MVP de SalvandoDimensiones.
-- Define paleta visual para la generación procedural de salas y estructura de la run.
-- [Cambio documentado — decisión de diseño 2026-12] La run pasa de 10 rondas a 5 salas:
-- 4 Antesalas (las salas 2 y 4 terminan con Minijefe) + 1 Sala del Jefe Final.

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
		TotalRounds = 5,
		MiniBossRounds = { 2, 4 },
		FinalBossRound = 5,
	},

	DragonBall = {
		Id = "DragonBall",
		DisplayName = "Planeta Devastado (Dragon Ball)",
		Description = "Mesetas rocosas y cráteres de energía Ki bajo un cielo tormentoso.",
		FloorColor = Color3.fromRGB(68, 84, 72),
		AccentNeonColor = Color3.fromRGB(255, 195, 55),
		PillarColor = Color3.fromRGB(88, 102, 86),
		FogColor = Color3.fromRGB(36, 52, 48),
		TotalRounds = 5,
		MiniBossRounds = { 2, 4 },
		FinalBossRound = 5,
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
		MiniBossRounds = { 4, 8 },
		FinalBossRound = 10,
		Arcs = {
			{
				Id = "BC_Arc1_Elves",
				Order = 1,
				DisplayName = "Arco de los Elfos",
				Description = "La reencarnación de los elfos fractura el Reino del Trébol.",
				BossPool = { "Megicula", "BossReloj", "Vorak", "Vael" },
			},
			{
				Id = "BC_Arc2_Lucifero",
				Order = 2,
				DisplayName = "Arco de Lucifero",
				Description = "Las puertas del inframundo se abren y desatan a los demonios supremos.",
				BossPool = { "Megicula", "BossReloj", "Vorak", "Vael" },
			},
			{
				Id = "BC_Arc3_Lucius",
				Order = 3,
				DisplayName = "Arco de Lucius",
				Description = "El juicio final del tiempo amenaza con reescribir la dimensión.",
				BossPool = { "Megicula", "BossReloj", "Vorak", "Vael" },
			},
		},
	},

	Naruto = {
		Id = "Naruto",
		DisplayName = "Arco Ninja (Naruto)",
		Description = "9 mapas enlazados por portales: Zabuza → Kimimaro → Gaara → Deidara → Hidan/Kakuzu → Pain → Kabuto → Obito → Madara.",
		FloorColor = Color3.fromRGB(58, 52, 42),
		AccentNeonColor = Color3.fromRGB(255, 145, 35),
		PillarColor = Color3.fromRGB(78, 68, 56),
		FogColor = Color3.fromRGB(38, 28, 20),
		TotalRounds = 5,
		MiniBossRounds = {},
		FinalBossRound = 5,
	},
}

return Universes
