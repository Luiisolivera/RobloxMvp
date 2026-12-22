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

-- Cantidad total de cámaras del recorrido estándar (4 antecámaras + Cámara 5 = Boss Pain)
NarutoLayout.TOTAL_CHAMBERS = 5
NarutoLayout.BOSS_ARENA_RADIUS = 156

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
	-- Portal de salida hacia la Cueva del Sabio Serpiente (Kabuto)
	PortalEmerald = Color3.fromRGB(86, 242, 212),
	PortalDeep = Color3.fromRGB(48, 36, 98),
	PortalDormant = Color3.fromRGB(52, 48, 60),
}

-- Orden de las 5 cámaras jugables (4 antecámaras + Cámara 5 = Boss Pain)
NarutoLayout.ChamberOrder = {
	"Naruto_Z1",
	"Naruto_Z2",
	"Naruto_Z3",
	"Naruto_Z4",
	"Naruto_Z5",
}

-- Orden secuencial completo de cámaras y pasillos de transición con puertas
NarutoLayout.ZoneOrder = {
	"Naruto_Z1", "Naruto_C1",
	"Naruto_Z2", "Naruto_C2",
	"Naruto_Z3", "Naruto_C3",
	"Naruto_Z4", "Naruto_C4",
	"Naruto_Z5",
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

-- Estructura estándar de 5 cámaras (4 antecámaras amplias + Cámara 5 circular = Boss Pain)
NarutoLayout.Zones = {
	Naruto_Z1 = makeChamber(1, "Cámara 1 – Puerta de Konoha", "Combat", 84, 0, 156, "Z1", nil, 28, "Combat", nil, false, true),
	Naruto_C1 = makeCorridor(1, "Pasaje – Entrada a la Aldea", 17, 156, 208),

	Naruto_Z2 = makeChamber(2, "Cámara 2 – Aldea Asediada", "Combat", 88, 208, 368, "Z2", 28, 28, "Combat"),
	Naruto_C2 = makeCorridor(2, "Pasaje – Sendero del Hokage", 17, 368, 420),

	Naruto_Z3 = makeChamber(3, "Cámara 3 – Plaza del Hokage", "Combat", 94, 420, 588, "Z3", 28, 28, "Combat"),
	Naruto_C3 = makeCorridor(3, "Pasaje – Avenida Devastada", 17, 588, 640),

	Naruto_Z4 = makeChamber(4, "Cámara 4 – Campo Devastado", "Combat", 88, 640, 800, "Z4", 28, 32, "BossPain"),
	Naruto_C4 = makeCorridor(4, "Pasaje – Borde del Cráter", 20, 800, 864),

	-- Cámara 5: Cráter ampliado del Jefe Final — Boss Pain (312 Ø) con portal hacia Kabuto
	Naruto_Z5 = {
		Id = "Naruto_Z5",
		DisplayName = "Cámara 5 – Cráter de Pain",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -NarutoLayout.BOSS_ARENA_RADIUS,
		MaxX = NarutoLayout.BOSS_ARENA_RADIUS,
		MinF = 864,
		MaxF = 864 + NarutoLayout.BOSS_ARENA_RADIUS * 2, -- 1176
		CenterX = 0,
		CenterF = 864 + NarutoLayout.BOSS_ARENA_RADIUS, -- 1020
		Radius = NarutoLayout.BOSS_ARENA_RADIUS,
		EntryWidth = 32,
		ExitWidth = nil,
		ChamberNumber = 5,
		VisualPreset = "Z5",
	},
} :: { [string]: ZoneDef }

NarutoLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 1036 }
NarutoLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 1148 }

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
	Naruto_Z3 = LIGHTING_PRESETS.PlazaOvercast,
	Naruto_Z4 = LIGHTING_PRESETS.DevastatedDusk,
	Naruto_Z5 = LIGHTING_PRESETS.PainCrater,
} :: { [string]: ZoneLightingProfile }

-- Límites totales del Terrain que ocupa el escenario para limpieza segura por bloques
NarutoLayout.TerrainBounds = {
	MinX = -340,
	MaxX = 340,
	MinY = -40,
	MaxY = 120,
	MinF = -180,
	MaxF = 1360,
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
