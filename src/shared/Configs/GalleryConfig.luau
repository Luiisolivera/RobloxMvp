--!strict
-- Configuración declarativa de la Galería de Personajes y Jefes del Lobby.
type Entry = { Id: string, Name: string, Native: string? }
local characters: { Entry } = {
	{ Id = "Jogo", Name = "Jogo", Native = "JogoAsset" },
	{ Id = "DemonioBlanco", Name = "Demonio blanco" },
	{ Id = "Sukuna", Name = "Sukuna" },
	{ Id = "Pain", Name = "Pain", Native = "PainAsset" },
	{ Id = "Vetto", Name = "Vetto", Native = "VettoRig" },
	{ Id = "Madara", Name = "Madara Uchiha" },
	{ Id = "Fana", Name = "Fana" },
}
return {
	Center = Vector3.new(-120, 0, 0),
	Characters = characters,
}
