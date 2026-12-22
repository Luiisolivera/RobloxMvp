--!strict
-- Configuración declarativa de la Galería de Personajes y Jefes del Lobby.
type Entry = { Id: string, Name: string, Native: string? }
local characters: { Entry } = {
	{ Id = "Jogo", Name = "Jogo", Native = "JogoAsset" },
	{ Id = "DemonioBlanco", Name = "Demonio blanco", Native = "DemonioBlancoAsset" },
	{ Id = "Sukuna", Name = "Sukuna", Native = "SukunaAsset" },
	{ Id = "Pain", Name = "Pain", Native = "PainAsset" },
	{ Id = "Vetto", Name = "Vetto", Native = "VettoRig" },
	{ Id = "Madara", Name = "Madara Uchiha", Native = "MadaraAsset" },
	{ Id = "Fana", Name = "Fana", Native = "FanaAsset" },
	{ Id = "JJK_Vessel", Name = "Recipiente maldito" },
	{ Id = "JJK_VesselCloak", Name = "Recipiente maldito · Capa negra" },
	{ Id = "NAR_FoxNinja", Name = "Shinobi del Zorro" },
}
return {
	Center = Vector3.new(-120, 0, 0),
	Characters = characters,
}
