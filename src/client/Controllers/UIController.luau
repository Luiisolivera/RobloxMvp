--!strict
-- Controlador modular de interfaz de usuario (textos siempre en español).
-- Punto de expansión para: Selector de Salas Públicas/Privadas (4 jugadores), Selección de los 10+ Personajes,
-- HUD de 4 habilidades + Nivel de Piso, Tienda de Ítems Anime y Menú de Gacha/Skins/Mascotas en el Lobby.
-- Propietario sugerido: Rol 4 (Especialista de UI, Cámara, VFX, Animaciones y Audio).

local UIController = {}

-- Paleta visual compartida para mantener consistencia estética entre pantallas
UIController.Theme = {
	PanelBackground = Color3.fromRGB(18, 18, 30),
	CardBackground = Color3.fromRGB(34, 34, 54),
	AccentPrimary = Color3.fromRGB(130, 75, 255),
	GoldText = Color3.fromRGB(255, 215, 75),
	FragmentText = Color3.fromRGB(115, 225, 255),
	HealthFill = Color3.fromRGB(70, 220, 120),
	DangerFill = Color3.fromRGB(235, 55, 75),
}

return UIController
