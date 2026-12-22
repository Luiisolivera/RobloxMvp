--!strict
-- Datos puros de diseño, coordenadas, paletas y definiciones de las 14 cámaras
-- estilo Hades I para el escenario de Naruto (sin requerir mallas de Blender por ahora).
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

export type ZoneType = "Antesala" | "Corridor" | "Combat" | "Event" | "Boss"
export type EventType = "CharonShop" | "Sisyphus" | "Fountain" | "MiniBoss"
export type GateStyle = "Combat" | "CharonShop" | "Sisyphus" | "Fountain" | "MiniBoss" | "BossPain"
export type VisualPreset = "Z1" | "Z2" | "Z3" | "Z4" | "Z5" | "LightCombat" | "Event"

export type ZoneDef = {
	Id: string,
	DisplayName: string,
	ZoneType: ZoneType,
	Shape: "Rect" | "Circle",
	MinX: number,
	MaxX: number,
	MinF: number,
	MaxF: number,
	CenterX: number,
	CenterF: number,
	Radius: number?,
	EntryWidth: number?,
	ExitWidth: number?,
	ChamberNumber: number?,
	EventType: EventType?,
	AllowsThanatos: boolean?,
	VisualPreset: VisualPreset?,
	ExitGateStyle: GateStyle?,
	FirstRewardChamber: boolean?,
}

local NarutoLayout = {}

-- Origen por defecto desplazado lejos del Baseplate (0,0,0) y del DemoMap
NarutoLayout.DEFAULT_ORIGIN = Vector3.new(2000, 0, 0)

-- Altura real de la superficie del Terrain al rellenar bloques hasta Y=0 (grilla de 4 studs)
NarutoLayout.GROUND_Y = 2

-- Semilla determinista para todos los props procedurales
NarutoLayout.SEED = 2026

-- Habilita los hitos y modelos 3D importados del mapa de Acevedo
NarutoLayout.USE_BLENDER_LANDMARKS = true

-- Cantidad total de cámaras del recorrido estilo Hades I (Cámara 14 = Boss Pain)
NarutoLayout.TOTAL_CHAMBERS = 14

-- Paleta de colores inspirada en Konoha, templos shinobi y la invasión de Pain
NarutoLayout.Palette = {
	Dirt = Color3.fromRGB(200, 165, 115),
	DirtDark = Color3.fromRGB(165, 130, 88),
	DirtWarm = Color3.fromRGB(218, 188, 142),
	DirtTrod = Color3.fromRGB(175, 138, 94),
	DirtShadow = Color3.fromRGB(125, 92, 62),
	Grass = Color3.fromRGB(110, 145, 70),
	GrassDark = Color3.fromRGB(78, 112, 50),
	GrassBright = Color3.fromRGB(128, 164, 78),
	GrassOlive = Color3.fromRGB(132, 138, 72),
	Rock = Color3.fromRGB(170, 140, 100),
	RockDark = Color3.fromRGB(130, 105, 76),
	LightStone = Color3.fromRGB(190, 185, 175),
	StoneBright = Color3.fromRGB(206, 198, 184),
	StoneMid = Color3.fromRGB(184, 172, 148),
	StoneShadow = Color3.fromRGB(148, 138, 122),
	StoneJoint = Color3.fromRGB(96, 82, 68),
	LintelStone = Color3.fromRGB(210, 200, 180),
	CobbleLight = Color3.fromRGB(200, 185, 155),
	CobbleDark = Color3.fromRGB(180, 165, 135),
	Wood = Color3.fromRGB(120, 85, 55),
	WoodDark = Color3.fromRGB(105, 70, 45),
	WoodDeep = Color3.fromRGB(86, 56, 36),
	WoodLight = Color3.fromRGB(150, 112, 74),
	HouseWall = Color3.fromRGB(230, 215, 185),
	StuccoLight = Color3.fromRGB(234, 220, 192),
	StuccoShade = Color3.fromRGB(208, 190, 160),
	RoofRed = Color3.fromRGB(175, 60, 45),
	RoofBlue = Color3.fromRGB(60, 90, 150),
	RoofOrange = Color3.fromRGB(190, 120, 60),
	GreenTile = Color3.fromRGB(60, 120, 80),
	GreenTileDark = Color3.fromRGB(42, 92, 62),
	HokageRed = Color3.fromRGB(185, 75, 60),
	BlackSteel = Color3.fromRGB(35, 35, 40),
	RustedMetal = Color3.fromRGB(140, 90, 60),
	CrackDark = Color3.fromRGB(90, 70, 50),
	Brick = Color3.fromRGB(155, 82, 66),
	Concrete = Color3.fromRGB(162, 158, 150),
	WindowGlass = Color3.fromRGB(62, 76, 94),
	ForceFieldBlue = Color3.fromRGB(80, 170, 255),
	LanternGlow = Color3.fromRGB(255, 224, 152),
	-- Acentos temáticos para puertas ninja y sellos Fuinjutsu
	ToriiRed = Color3.fromRGB(196, 48, 42),
	ToriiRedDark = Color3.fromRGB(132, 28, 28),
	SealGold = Color3.fromRGB(255, 198, 72),
	SealSealed = Color3.fromRGB(255, 88, 52),
	SealOpen = Color3.fromRGB(86, 240, 164),
	SealPaper = Color3.fromRGB(246, 232, 190),
	RinneganViolet = Color3.fromRGB(168, 112, 255),
	AkatsukiCrimson = Color3.fromRGB(215, 38, 56),
	FountainCyan = Color3.fromRGB(78, 215, 240),
}

-- Orden de las 14 cámaras jugables (indexado 1..14 por número de cámara)
NarutoLayout.ChamberOrder = {
	"Naruto_Z1",
	"Naruto_Z2",
	"Naruto_Z3",
	"Naruto_Z4",
	"Naruto_Z5",
	"Naruto_Z6",
	"Naruto_Z7",
	"Naruto_Z8",
	"Naruto_Z9",
	"Naruto_Z10",
	"Naruto_Z11",
	"Naruto_Z12",
	"Naruto_Z13",
	"Naruto_Z14",
}

-- Orden secuencial completo de cámaras y pasillos de transición con puertas
NarutoLayout.ZoneOrder = {
	"Naruto_Z1", "Naruto_C1",
	"Naruto_Z2", "Naruto_C2",
	"Naruto_Z3", "Naruto_C3",
	"Naruto_Z4", "Naruto_C4",
	"Naruto_Z5", "Naruto_C5",
	"Naruto_Z6", "Naruto_C6",
	"Naruto_Z7", "Naruto_C7",
	"Naruto_Z8", "Naruto_C8",
	"Naruto_Z9", "Naruto_C9",
	"Naruto_Z10", "Naruto_C10",
	"Naruto_Z11", "Naruto_C11",
	"Naruto_Z12", "Naruto_C12",
	"Naruto_Z13", "Naruto_C13",
	"Naruto_Z14",
}

local function makeChamber(
	chamberNum: number,
	displayName: string,
	zoneType: ZoneType,
	halfWidth: number,
	minF: number,
	maxF: number,
	visualPreset: VisualPreset,
	entryWidth: number?,
	exitWidth: number?,
	exitGateStyle: GateStyle?,
	eventType: EventType?,
	allowsThanatos: boolean?,
	firstReward: boolean?
): ZoneDef
	return {
		Id = "Naruto_Z" .. tostring(chamberNum),
		DisplayName = displayName,
		ZoneType = zoneType,
		Shape = "Rect",
		MinX = -halfWidth,
		MaxX = halfWidth,
		MinF = minF,
		MaxF = maxF,
		CenterX = 0,
		CenterF = (minF + maxF) * 0.5,
		EntryWidth = entryWidth,
		ExitWidth = exitWidth,
		ChamberNumber = chamberNum,
		EventType = eventType,
		AllowsThanatos = allowsThanatos,
		VisualPreset = visualPreset,
		ExitGateStyle = exitGateStyle,
		FirstRewardChamber = firstReward,
	}
end

local function makeCorridor(index: number, displayName: string, halfWidth: number, minF: number, maxF: number): ZoneDef
	return {
		Id = "Naruto_C" .. tostring(index),
		DisplayName = displayName,
		ZoneType = "Corridor",
		Shape = "Rect",
		MinX = -halfWidth,
		MaxX = halfWidth,
		MinF = minF,
		MaxF = maxF,
		CenterX = 0,
		CenterF = (minF + maxF) * 0.5,
		EntryWidth = halfWidth * 2,
		ExitWidth = halfWidth * 2,
	}
end

-- Estructura fiel a Hades I (14 cámaras):
--  1: Combate inicial + primera recompensa
--  2..13: Combates normales mezclados con eventos vacíos (Caronte x2, Sísifo, Fuente, Minijefe) y slot Thanatos (11)
--  14: Cráter del Jefe Final (Boss Pain)
NarutoLayout.Zones = {
	Naruto_Z1 = makeChamber(1, "Cámara 1 – Puerta de Konoha", "Combat", 65, 0, 110, "Z1", nil, 24, "Combat", nil, false, true),
	Naruto_C1 = makeCorridor(1, "Pasillo – Entrada a la Aldea", 12, 110, 150),

	Naruto_Z2 = makeChamber(2, "Cámara 2 – Aldea Asediada", "Combat", 70, 150, 280, "Z2", 24, 24, "Combat"),
	Naruto_C2 = makeCorridor(2, "Pasillo – Sendero del Patio", 12, 280, 320),

	Naruto_Z3 = makeChamber(3, "Cámara 3 – Patio Shinobi", "Combat", 65, 320, 436, "LightCombat", 24, 24, "Sisyphus"),
	Naruto_C3 = makeCorridor(3, "Pasillo – Camino de Sísifo", 12, 436, 476),

	-- Evento vacío por ahora: Cámara de Sísifo (sin combate)
	Naruto_Z4 = makeChamber(4, "Cámara 4 – Cámara de Sísifo (Vacía)", "Event", 48, 476, 568, "Event", 24, 24, "Combat", "Sisyphus"),
	Naruto_C4 = makeCorridor(4, "Pasillo – Avenida del Hokage", 12, 568, 608),

	Naruto_Z5 = makeChamber(5, "Cámara 5 – Avenida del Hokage", "Combat", 68, 608, 732, "LightCombat", 24, 24, "CharonShop"),
	Naruto_C5 = makeCorridor(5, "Pasillo – Callejón del Mercader", 12, 732, 772),

	-- Evento vacío por ahora: Tienda de Caronte (mitad de zona)
	Naruto_Z6 = makeChamber(6, "Cámara 6 – Tienda de Caronte (Vacía)", "Event", 50, 772, 868, "Event", 24, 24, "Combat", "CharonShop"),
	Naruto_C6 = makeCorridor(6, "Pasillo – Escalón de la Plaza", 12, 868, 908),

	Naruto_Z7 = makeChamber(7, "Cámara 7 – Plaza del Hokage", "Combat", 75, 908, 1048, "Z3", 24, 24, "MiniBoss"),
	Naruto_C7 = makeCorridor(7, "Pasillo – Umbral del Minijefe", 12, 1048, 1088),

	-- Evento vacío por ahora: Cámara del Minijefe
	Naruto_Z8 = makeChamber(8, "Cámara 8 – Minijefe (Vacía)", "Event", 58, 1088, 1200, "Event", 24, 24, "Fountain", "MiniBoss"),
	Naruto_C8 = makeCorridor(8, "Pasillo – Jardín del Manantial", 12, 1200, 1240),

	-- Evento vacío por ahora: Cámara con fuente de curación
	Naruto_Z9 = makeChamber(9, "Cámara 9 – Fuente de Curación (Vacía)", "Event", 46, 1240, 1328, "Event", 24, 24, "Combat", "Fountain"),
	Naruto_C9 = makeCorridor(9, "Pasillo – Puente sobre la Grieta", 12, 1328, 1368),

	Naruto_Z10 = makeChamber(10, "Cámara 10 – Campo Devastado", "Combat", 75, 1368, 1508, "Z4", 24, 26, "Combat"),
	Naruto_C10 = makeCorridor(10, "Pasillo – Brecha del Distrito", 13, 1508, 1552),

	-- Combate normal que en Hades I admite el reto de Thanatos sin sumar cámara adicional
	Naruto_Z11 = makeChamber(11, "Cámara 11 – Distrito en Ruinas", "Combat", 68, 1552, 1676, "LightCombat", 26, 26, "Combat", nil, true),
	Naruto_C11 = makeCorridor(11, "Pasillo – Muralla Norte", 13, 1676, 1720),

	Naruto_Z12 = makeChamber(12, "Cámara 12 – Muralla Quebrada", "Combat", 68, 1720, 1844, "LightCombat", 26, 26, "CharonShop"),
	Naruto_C12 = makeCorridor(12, "Pasillo – Antesala del Jefe", 13, 1844, 1888),

	-- Evento vacío por ahora: Tienda de Caronte previa al Boss Pain
	Naruto_Z13 = makeChamber(13, "Cámara 13 – Tienda de Caronte (Vacía)", "Event", 50, 1888, 1984, "Event", 26, 26, "BossPain", "CharonShop"),
	Naruto_C13 = makeCorridor(13, "Pasillo – Borde del Cráter", 13, 1984, 2040),

	-- Cámara 14: Cráter del Jefe Final — Boss Pain
	Naruto_Z14 = {
		Id = "Naruto_Z14",
		DisplayName = "Cráter de Pain",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -95,
		MaxX = 95,
		MinF = 2040,
		MaxF = 2230,
		CenterX = 0,
		CenterF = 2135,
		Radius = 95,
		EntryWidth = 26,
		ExitWidth = nil,
		ChamberNumber = 14,
		VisualPreset = "Z5",
	},
} :: { [string]: ZoneDef }

export type ZoneLightingProfile = {
	ClockTime: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	FogColor: Color3,
	AtmosphereDensity: number,
	CloudCover: number,
}

local LIGHTING_PRESETS: { [string]: ZoneLightingProfile } = {
	KonohaWarm = {
		ClockTime = 17.2,
		Brightness = 2.6,
		Ambient = Color3.fromRGB(118, 100, 82),
		OutdoorAmbient = Color3.fromRGB(158, 136, 108),
		FogColor = Color3.fromRGB(232, 194, 152),
		AtmosphereDensity = 0.28,
		CloudCover = 0.42,
	},
	VillageBattle = {
		ClockTime = 16.4,
		Brightness = 2.7,
		Ambient = Color3.fromRGB(122, 108, 92),
		OutdoorAmbient = Color3.fromRGB(165, 145, 120),
		FogColor = Color3.fromRGB(235, 206, 170),
		AtmosphereDensity = 0.24,
		CloudCover = 0.36,
	},
	EventCalm = {
		ClockTime = 16.8,
		Brightness = 2.5,
		Ambient = Color3.fromRGB(108, 114, 102),
		OutdoorAmbient = Color3.fromRGB(148, 152, 134),
		FogColor = Color3.fromRGB(210, 214, 192),
		AtmosphereDensity = 0.26,
		CloudCover = 0.34,
	},
	PlazaOvercast = {
		ClockTime = 15.6,
		Brightness = 2.3,
		Ambient = Color3.fromRGB(88, 104, 86),
		OutdoorAmbient = Color3.fromRGB(124, 142, 114),
		FogColor = Color3.fromRGB(178, 196, 168),
		AtmosphereDensity = 0.32,
		CloudCover = 0.50,
	},
	DevastatedDusk = {
		ClockTime = 17.6,
		Brightness = 2.4,
		Ambient = Color3.fromRGB(126, 94, 78),
		OutdoorAmbient = Color3.fromRGB(164, 120, 94),
		FogColor = Color3.fromRGB(228, 168, 126),
		AtmosphereDensity = 0.30,
		CloudCover = 0.44,
	},
	PainCrater = {
		ClockTime = 18.0,
		Brightness = 2.1,
		Ambient = Color3.fromRGB(96, 82, 92),
		OutdoorAmbient = Color3.fromRGB(132, 112, 124),
		FogColor = Color3.fromRGB(184, 152, 164),
		AtmosphereDensity = 0.36,
		CloudCover = 0.58,
	},
}

-- Perfiles de iluminación por cámara (transición visual desde Konoha al atardecer hasta el Cráter de Pain)
NarutoLayout.ZoneLightingProfiles = {
	Naruto_Z1 = LIGHTING_PRESETS.KonohaWarm,
	Naruto_Z2 = LIGHTING_PRESETS.VillageBattle,
	Naruto_Z3 = LIGHTING_PRESETS.VillageBattle,
	Naruto_Z4 = LIGHTING_PRESETS.EventCalm,
	Naruto_Z5 = LIGHTING_PRESETS.VillageBattle,
	Naruto_Z6 = LIGHTING_PRESETS.EventCalm,
	Naruto_Z7 = LIGHTING_PRESETS.PlazaOvercast,
	Naruto_Z8 = LIGHTING_PRESETS.PlazaOvercast,
	Naruto_Z9 = LIGHTING_PRESETS.EventCalm,
	Naruto_Z10 = LIGHTING_PRESETS.DevastatedDusk,
	Naruto_Z11 = LIGHTING_PRESETS.DevastatedDusk,
	Naruto_Z12 = LIGHTING_PRESETS.DevastatedDusk,
	Naruto_Z13 = LIGHTING_PRESETS.PainCrater,
	Naruto_Z14 = LIGHTING_PRESETS.PainCrater,
} :: { [string]: ZoneLightingProfile }

-- Límites totales del Terrain que ocupa el escenario para limpieza segura por bloques
NarutoLayout.TerrainBounds = {
	MinX = -320,
	MaxX = 280,
	MinY = -40,
	MaxY = 120,
	MinF = -180,
	MaxF = 2360,
}

-- Convierte coordenadas locales (x derecha, y arriba, f avance) a posición mundial
function NarutoLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

-- Convierte coordenadas locales + rotación yaw en grados a CFrame mundial
function NarutoLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = NarutoLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return NarutoLayout
