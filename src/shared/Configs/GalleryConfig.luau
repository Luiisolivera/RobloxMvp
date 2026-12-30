--!strict
-- Configuración declarativa de la Galería de Personajes y Jefes del Lobby.
type Entry = { Id: string, Name: string, Native: string?, Height: number?, PreferMesh: boolean? }
local bossHeights = { DemonioBlanco = 15, Sukuna = 15, Licht = 15 }
local characters: { Entry } = {
	{ Id = "Jogo", Name = "Jogo", Native = "JogoAsset", Height = 9 },
	{ Id = "DemonioBlanco", Name = "Demonio blanco", Native = "DemonioBlancoAsset", Height = bossHeights.DemonioBlanco },
	{ Id = "Sukuna", Name = "Sukuna", Native = "SukunaAsset", Height = bossHeights.Sukuna },
	{ Id = "Pain", Name = "Pain", Native = "PainAsset", Height = 10.5, PreferMesh = true },
	{ Id = "Vetto", Name = "Vetto", Native = "VettoRig", Height = 9 },
	{ Id = "Madara", Name = "Madara Uchiha", Native = "MadaraAsset", Height = 9 },
	{ Id = "Fana", Name = "Fana", Native = "FanaAsset", Height = 9 },
	{ Id = "Vanica", Name = "Vanica Zogratis", Height = 9 },
	{ Id = "Licht", Name = "Licht (Jefe Final)", Native = "LichtAsset", Height = bossHeights.Licht, PreferMesh = true },
	{ Id = "Zenon", Name = "Zenon Zogratis", Height = 9 },
	{ Id = "Obito", Name = "Obito Uchiha (R15)", Height = 9 },
	{ Id = "Zabuza", Name = "Zabuza Momochi", Height = 9 },
	{ Id = "Kimimaro", Name = "Kimimaro", Height = 9 },
	{ Id = "Kakuzu", Name = "Kakuzu", Height = 9 },
	{ Id = "Hidan", Name = "Hidan", Height = 9 },
	{ Id = "Deidara", Name = "Deidara", Height = 9 },
	{ Id = "Kabuto", Name = "Kabuto · Modo sabio (R15)", Height = 9 },
	{ Id = "Eso", Name = "Eso · Jujutsu Kaisen (R15)", Height = 9 },
	{ Id = "Kechizu", Name = "Kechizu · Jujutsu Kaisen (R15)", Height = 9 },
	{ Id = "HornedFighter", Name = "Hanami · Jujutsu Kaisen (R15)", Height = 9 },
	{ Id = "Choso", Name = "Choso · Jujutsu Kaisen (R15)", Height = 9 },
	{ Id = "Uraume", Name = "Uraume · Jujutsu Kaisen (R15)", Height = 9 },
	{ Id = "JJK_Vessel", Name = "Recipiente maldito", Height = 9 },
	{ Id = "BC_AntiMagic", Name = "Anulador de Magia · Capa negra", Height = 9 },
	{ Id = "BC_AntiMagic_AlterForm", Name = "Anulador de Magia · Forma de antimagia", Height = 9 },
	{ Id = "NAR_FoxNinja", Name = "Shinobi del Zorro" },
	{ Id = "BC_WindSpirit", Name = "Elegido del Viento", Height = 9 },
	{ Id = "Bc_WindSpirit_AlternateForm", Name = "Elegido del Viento · Inmersión Espiritual", Height = 9 },
	{ Id = "OP_StrawHat", Name = "Sombrero de Paja", Height = 9 },
	{ Id = "BC_DarkCaptain", Name = "Capitán oscuro", Height = 9 },
}
return {
	Center = Vector3.new(-120, 0, 0),
	Characters = characters,
	BossHeights = bossHeights,
}
