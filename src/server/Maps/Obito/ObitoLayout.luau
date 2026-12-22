--!strict
-- Datos puros de diseño, coordenadas, paleta y perfiles de iluminación para el escenario de Obito
-- (Dimensión Kamui), basado en OBITO1.jpg, OBITO2.jpg y OBITO3.jpg.
-- Estructura: 4 plataformas flotantes amplias + Cámara 5 (Radio 160 = 320 studs de diámetro)
-- rodeada de monolitos cúbicos flotantes y el portal 3D fragmentado hacia Madara detrás del jefe.
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

export type ZoneType = "Corridor" | "Combat" | "Boss"
export type GateStyle = "Combat" | "BossObito"
export type VisualPreset = "O1_EntrySlab" | "O2_PillarField" | "O3_SuspendedBlocks" | "O4_KamuiEdge" | "O5_ObitoBoss"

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

local ObitoLayout = {}

-- Origen desplazado lejos de DemoMap (0), Pain (2000), Zabuza (4000), Kimimaro (6000), Gaara (8000) y Kabuto (10000)
ObitoLayout.DEFAULT_ORIGIN = Vector3.new(12000, 0, 0)

-- Plataformas flotando sobre el vacío (sin Terrain debajo para reforzar el efecto Kamui)
ObitoLayout.DECK_Y = 24
ObitoLayout.SEED = 2061
ObitoLayout.USE_HUNYUAN_MESHES = true
ObitoLayout.TOTAL_CHAMBERS = 5
ObitoLayout.BOSS_ARENA_RADIUS = 160

-- Paleta de piedra oscura basáltica, neblina púrpura y portal carmesí (OBITO1–3.jpg)
ObitoLayout.Palette = {
	BlockTop = Color3.fromRGB(108, 114, 124),
	BlockSide = Color3.fromRGB(78, 84, 96),
	BlockDark = Color3.fromRGB(54, 58, 70),
	BlockJoint = Color3.fromRGB(36, 40, 50),
	RimViolet = Color3.fromRGB(156, 102, 224),
	MistPurple = Color3.fromRGB(116, 98, 152),
	MistGrey = Color3.fromRGB(132, 142, 162),
	-- Sellos y portal carmesí/magenta hacia Madara (OBITO3.jpg)
	SealSealed = Color3.fromRGB(224, 86, 86),
	SealOpen = Color3.fromRGB(178, 112, 255),
	PortalCrimson = Color3.fromRGB(238, 72, 92),
	PortalMagenta = Color3.fromRGB(186, 62, 162),
	PortalCoreHot = Color3.fromRGB(255, 198, 164),
	PortalDormant = Color3.fromRGB(48, 44, 56),
}

ObitoLayout.ChamberOrder = {
	"Obito_Z1",
	"Obito_Z2",
	"Obito_Z3",
	"Obito_Z4",
	"Obito_Z5",
}

ObitoLayout.ZoneOrder = {
	"Obito_Z1", "Obito_C1",
	"Obito_Z2", "Obito_C2",
	"Obito_Z3", "Obito_C3",
	"Obito_Z4", "Obito_C4",
	"Obito_Z5",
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
		Id = "Obito_Z" .. tostring(chamberNum),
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
		Id = "Obito_C" .. tostring(index),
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

ObitoLayout.Zones = {
	Obito_Z1 = makeChamber(1, "Cámara 1 – Plataforma del Vacío", "Combat", 84, 0, 160, "O1_EntrySlab", nil, 28, "Combat", true),
	Obito_C1 = makeCorridor(1, "Puente – Bloques Flotantes", 17, 160, 214),

	Obito_Z2 = makeChamber(2, "Cámara 2 – Laberinto de Monolitos", "Combat", 88, 214, 378, "O2_PillarField", 28, 28, "Combat"),
	Obito_C2 = makeCorridor(2, "Puente – Prisma Suspendido", 17, 378, 432),

	Obito_Z3 = makeChamber(3, "Cámara 3 – Cubos en Órbita", "Combat", 94, 432, 600, "O3_SuspendedBlocks", 28, 28, "Combat"),
	Obito_C3 = makeCorridor(3, "Puente – Grieta Violeta", 17, 600, 654),

	Obito_Z4 = makeChamber(4, "Cámara 4 – Borde de Kamui", "Combat", 90, 654, 818, "O4_KamuiEdge", 28, 32, "BossObito"),
	Obito_C4 = makeCorridor(4, "Calzada de Obito", 20, 818, 886),

	Obito_Z5 = {
		Id = "Obito_Z5",
		DisplayName = "Cámara 5 – Núcleo de Kamui (Obito)",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -ObitoLayout.BOSS_ARENA_RADIUS,
		MaxX = ObitoLayout.BOSS_ARENA_RADIUS,
		MinF = 886,
		MaxF = 886 + ObitoLayout.BOSS_ARENA_RADIUS * 2, -- 1206
		CenterX = 0,
		CenterF = 886 + ObitoLayout.BOSS_ARENA_RADIUS, -- 1046
		Radius = ObitoLayout.BOSS_ARENA_RADIUS,
		EntryWidth = 32,
		ExitWidth = nil,
		ChamberNumber = 5,
		VisualPreset = "O5_ObitoBoss",
	},
} :: { [string]: ZoneDef }

ObitoLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 1054 }
ObitoLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 1172 }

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

local LIGHTING_PRESETS: { [string]: ZoneLightingProfile } = {
	KamuiDusk = {
		ClockTime = 21.0,
		Brightness = 1.4,
		Ambient = Color3.fromRGB(78, 80, 102),
		OutdoorAmbient = Color3.fromRGB(102, 100, 128),
		FogColor = Color3.fromRGB(64, 58, 92),
		AtmosphereDensity = 0.40,
		AtmosphereHaze = 2.4,
		CloudCover = 0.72,
	},
	KamuiVoid = {
		ClockTime = 22.4,
		Brightness = 1.25,
		Ambient = Color3.fromRGB(70, 68, 96),
		OutdoorAmbient = Color3.fromRGB(92, 86, 120),
		FogColor = Color3.fromRGB(52, 42, 78),
		AtmosphereDensity = 0.46,
		AtmosphereHaze = 2.8,
		CloudCover = 0.78,
	},
}

ObitoLayout.ZoneLightingProfiles = {
	Obito_Z1 = LIGHTING_PRESETS.KamuiDusk,
	Obito_Z2 = LIGHTING_PRESETS.KamuiDusk,
	Obito_Z3 = LIGHTING_PRESETS.KamuiVoid,
	Obito_Z4 = LIGHTING_PRESETS.KamuiVoid,
	Obito_Z5 = LIGHTING_PRESETS.KamuiVoid,
} :: { [string]: ZoneLightingProfile }

function ObitoLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function ObitoLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = ObitoLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return ObitoLayout
