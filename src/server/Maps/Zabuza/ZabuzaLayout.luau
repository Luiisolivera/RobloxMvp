--!strict
-- Datos puros de diseño, coordenadas, paleta y perfiles de iluminación para el escenario de Zabuza
-- (Gran Puente de la Tierra de las Olas), basado en las referencias ZABUZA1.jpg, ZABUSA2.jpg y ZABUSA3.jpg.
-- Estructura: 4 cámaras previas + Cámara 5 (Altar de la Niebla — Zabuza) con el portal 3D detrás del jefe.
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

export type ZoneType = "Corridor" | "Combat" | "Boss"
export type GateStyle = "Combat" | "BossZabuza"
export type VisualPreset = "Z1_Apron" | "Z2_Scaffolding" | "Z3_Cargo" | "Z4_Approach" | "Z5_ZabuzaBoss"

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
	VisualPreset: VisualPreset?,
	ExitGateStyle: GateStyle?,
	FirstRewardChamber: boolean?,
}

local ZabuzaLayout = {}

-- Origen desplazado lejos de DemoMap (0,0,0) y NarutoStage/Pain (2000,0,0)
ZabuzaLayout.DEFAULT_ORIGIN = Vector3.new(4000, 0, 0)

-- Nivel de la superficie del agua del mar y de la cubierta del puente
ZabuzaLayout.WATER_Y = -2
ZabuzaLayout.DECK_Y = 8
ZabuzaLayout.BOSS_DAIS_HEIGHT = 2.2

-- Semilla determinista para todos los props procedurales del puente
ZabuzaLayout.SEED = 2031

-- Habilita el uso de las mallas 3D de Hunyuan ya existentes en ReplicatedStorage.Assets.NarutoPropMeshes
-- (ej. 01_rift_portal_arch detrás de Zabuza, cajas, barriles, faroles y barricadas)
ZabuzaLayout.USE_HUNYUAN_MESHES = true

-- Total de cámaras jugables: 4 cámaras antes de Zabuza + 5.ª cámara para Zabuza
ZabuzaLayout.TOTAL_CHAMBERS = 5

-- Paleta fría y brumosa inspirada en ZABUZA1–3.jpg (Tierra de las Olas)
ZabuzaLayout.Palette = {
	-- Piedra y concreto del puente
	StoneDeck = Color3.fromRGB(168, 174, 176),
	StoneDeckWarm = Color3.fromRGB(178, 176, 168),
	StoneSlabLight = Color3.fromRGB(186, 190, 189),
	StoneSlabDark = Color3.fromRGB(134, 142, 146),
	StoneJoint = Color3.fromRGB(88, 96, 102),
	StonePillar = Color3.fromRGB(142, 150, 154),
	StonePillarDark = Color3.fromRGB(98, 108, 114),
	StoneWet = Color3.fromRGB(78, 92, 100),
	Concrete = Color3.fromRGB(152, 158, 160),
	-- Madera envejecida de andamios, grúas y barreras
	WoodLight = Color3.fromRGB(152, 122, 86),
	WoodMid = Color3.fromRGB(122, 94, 64),
	WoodDark = Color3.fromRGB(88, 66, 44),
	Rope = Color3.fromRGB(168, 146, 108),
	-- Metal / herrajes
	DarkIron = Color3.fromRGB(48, 56, 62),
	RustedIron = Color3.fromRGB(108, 86, 70),
	-- Agua y costa lejana
	SeaWater = Color3.fromRGB(92, 126, 142),
	CoastGrass = Color3.fromRGB(102, 126, 106),
	CoastCliff = Color3.fromRGB(116, 126, 128),
	-- Niebla y acentos de sellos / portal
	MistColor = Color3.fromRGB(188, 210, 222),
	MistDense = Color3.fromRGB(162, 188, 204),
	SealSealed = Color3.fromRGB(228, 96, 72),
	SealOpen = Color3.fromRGB(96, 232, 214),
	PortalCyan = Color3.fromRGB(84, 224, 255),
	PortalTurquoise = Color3.fromRGB(62, 198, 212),
	PortalWhite = Color3.fromRGB(226, 250, 255),
	PortalDormant = Color3.fromRGB(44, 58, 68),
	LanternWarm = Color3.fromRGB(255, 222, 168),
	BrazierCyan = Color3.fromRGB(112, 222, 240),
}

-- Orden de las 5 cámaras jugables (indexado 1..5)
ZabuzaLayout.ChamberOrder = {
	"Zabuza_Z1",
	"Zabuza_Z2",
	"Zabuza_Z3",
	"Zabuza_Z4",
	"Zabuza_Z5",
}

-- Orden secuencial completo de cámaras y pasillos de puente
ZabuzaLayout.ZoneOrder = {
	"Zabuza_Z1", "Zabuza_C1",
	"Zabuza_Z2", "Zabuza_C2",
	"Zabuza_Z3", "Zabuza_C3",
	"Zabuza_Z4", "Zabuza_C4",
	"Zabuza_Z5",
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
	firstReward: boolean?
): ZoneDef
	return {
		Id = "Zabuza_Z" .. tostring(chamberNum),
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
		VisualPreset = visualPreset,
		ExitGateStyle = exitGateStyle,
		FirstRewardChamber = firstReward,
	}
end

local function makeCorridor(index: number, displayName: string, halfWidth: number, minF: number, maxF: number): ZoneDef
	return {
		Id = "Zabuza_C" .. tostring(index),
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

-- 4 cámaras previas de combate sobre el Gran Puente + Cámara 5 (Zabuza + Portal 3D detrás)
ZabuzaLayout.Zones = {
	-- Cámara 1: Plataforma ancha de entrada inspirada en ZABUZA1.jpg
	Zabuza_Z1 = makeChamber(1, "Cámara 1 – Muelle del Gran Puente", "Combat", 56, 0, 108, "Z1_Apron", nil, 24, "Combat", true),
	Zabuza_C1 = makeCorridor(1, "Pasillo – Tramo de Construcción", 13, 108, 152),

	-- Cámara 2: Sección con torres de andamios y grúas de madera
	Zabuza_Z2 = makeChamber(2, "Cámara 2 – Cubierta de Andamios", "Combat", 52, 152, 264, "Z2_Scaffolding", 24, 24, "Combat"),
	Zabuza_C2 = makeCorridor(2, "Pasillo – Paso entre Pilares", 13, 264, 308),

	-- Cámara 3: Patio de carga con bloques de piedra, cajas y barricadas
	Zabuza_Z3 = makeChamber(3, "Cámara 3 – Patio de Carga", "Combat", 58, 308, 424, "Z3_Cargo", 24, 24, "Combat"),
	Zabuza_C3 = makeCorridor(3, "Pasillo – Corredor de la Niebla", 13, 424, 468),

	-- Cámara 4: Antesala recta con pilares y pórticos de madera (previa a Zabuza)
	Zabuza_Z4 = makeChamber(4, "Cámara 4 – Antesala del Gran Puente", "Combat", 50, 468, 578, "Z4_Approach", 24, 26, "BossZabuza"),
	-- Pasillo 4: Avenida en perspectiva fiel a ZABUSA2.jpg hacia la plataforma elevada de Zabuza
	Zabuza_C4 = makeCorridor(4, "Pasillo – Avenida del Altar", 14, 578, 636),

	-- Cámara 5: Altar circular de la niebla — Zabuza y el portal 3D Hunyuan (01_rift_portal_arch) detrás
	Zabuza_Z5 = {
		Id = "Zabuza_Z5",
		DisplayName = "Cámara 5 – Altar de la Niebla (Zabuza)",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -72,
		MaxX = 72,
		MinF = 636,
		MaxF = 780,
		CenterX = 0,
		CenterF = 708,
		Radius = 72,
		EntryWidth = 26,
		ExitWidth = nil, -- La salida es el portal 3D detrás de Zabuza que se activa al vencerlo
		ChamberNumber = 5,
		VisualPreset = "Z5_ZabuzaBoss",
	},
} :: { [string]: ZoneDef }

-- Posición local del altar central de Zabuza y del portal 3D detrás de él (mirando al jugador en -F)
ZabuzaLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 708 }
ZabuzaLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 758 } -- 50 studs detrás del spawn de Zabuza, dentro del arco del puente

export type ZoneLightingProfile = {
	ClockTime: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	FogColor: Color3,
	AtmosphereDensity: number,
	AtmosphereHaze: number,
	CloudCover: number,
}

-- Progresión atmosférica: de mañana nublada costera (Z1) a niebla espesa azul-plata (Z5)
local LIGHTING_PRESETS: { [string]: ZoneLightingProfile } = {
	BridgeOvercast = {
		ClockTime = 13.8,
		Brightness = 2.0,
		Ambient = Color3.fromRGB(118, 132, 142),
		OutdoorAmbient = Color3.fromRGB(148, 166, 178),
		FogColor = Color3.fromRGB(184, 204, 214),
		AtmosphereDensity = 0.38,
		AtmosphereHaze = 2.1,
		CloudCover = 0.72,
	},
	BridgeMistRising = {
		ClockTime = 14.5,
		Brightness = 1.85,
		Ambient = Color3.fromRGB(108, 124, 136),
		OutdoorAmbient = Color3.fromRGB(136, 156, 170),
		FogColor = Color3.fromRGB(172, 194, 208),
		AtmosphereDensity = 0.44,
		AtmosphereHaze = 2.4,
		CloudCover = 0.78,
	},
	BridgeDenseFog = {
		ClockTime = 15.2,
		Brightness = 1.65,
		Ambient = Color3.fromRGB(96, 114, 128),
		OutdoorAmbient = Color3.fromRGB(124, 146, 162),
		FogColor = Color3.fromRGB(158, 184, 200),
		AtmosphereDensity = 0.50,
		AtmosphereHaze = 2.8,
		CloudCover = 0.84,
	},
	ZabuzaBossMist = {
		ClockTime = 15.8,
		Brightness = 1.55,
		Ambient = Color3.fromRGB(88, 108, 124),
		OutdoorAmbient = Color3.fromRGB(116, 140, 158),
		FogColor = Color3.fromRGB(148, 178, 196),
		AtmosphereDensity = 0.54,
		AtmosphereHaze = 3.1,
		CloudCover = 0.88,
	},
}

ZabuzaLayout.ZoneLightingProfiles = {
	Zabuza_Z1 = LIGHTING_PRESETS.BridgeOvercast,
	Zabuza_Z2 = LIGHTING_PRESETS.BridgeMistRising,
	Zabuza_Z3 = LIGHTING_PRESETS.BridgeMistRising,
	Zabuza_Z4 = LIGHTING_PRESETS.BridgeDenseFog,
	Zabuza_Z5 = LIGHTING_PRESETS.ZabuzaBossMist,
} :: { [string]: ZoneLightingProfile }

-- Límites del Terrain (mar y costa lejana) para limpieza segura por bloques
ZabuzaLayout.TerrainBounds = {
	MinX = -460,
	MaxX = 460,
	MinY = -36,
	MaxY = 110,
	MinF = -220,
	MaxF = 1040,
}

-- Convierte coordenadas locales (x derecha, y arriba sobre origen, f avance) a posición mundial
function ZabuzaLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

-- Convierte coordenadas locales + rotación yaw en grados a CFrame mundial
function ZabuzaLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = ZabuzaLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return ZabuzaLayout
