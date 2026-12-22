--!strict
-- Datos puros de diseño, coordenadas, paleta y perfiles de iluminación para el escenario de Madara
-- (Campo de la Cuarta Guerra / Cráter del Tsukuyomi Infinito), basado en MADARA1–3.jpg.
-- Estructura: 4 cámaras previas amplias + Cámara 5 GIGANTE (Radio 200 = 400 studs de diámetro)
-- bajo la Luna Carmesí, con meteoros ardientes y el portal 3D dorado hacia el siguiente arco detrás del jefe.
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

export type ZoneType = "Corridor" | "Combat" | "Boss"
export type GateStyle = "Combat" | "BossMadara"
export type VisualPreset = "M1_ScorchedPlain" | "M2_SwordField" | "M3_MeteorRidge" | "M4_CrimsonRim" | "M5_MadaraBoss"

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

local MadaraLayout = {}

-- Origen desplazado lejos de los demás mapas (0, 2000, 4000, 6000, 8000, 10000, 12000)
MadaraLayout.DEFAULT_ORIGIN = Vector3.new(14000, 0, 0)

MadaraLayout.GROUND_Y = 2
MadaraLayout.SEED = 2071
MadaraLayout.USE_HUNYUAN_MESHES = true
MadaraLayout.TOTAL_CHAMBERS = 5
MadaraLayout.BOSS_ARENA_RADIUS = 200

-- Paleta de roca quemada, lava de meteoros, raíces oscuras, Luna Carmesí y portal dorado (MADARA1–3.jpg)
MadaraLayout.Palette = {
	GroundScorched = Color3.fromRGB(128, 102, 82),
	GroundAsh = Color3.fromRGB(96, 80, 68),
	CliffRock = Color3.fromRGB(112, 84, 64),
	CliffDark = Color3.fromRGB(72, 54, 44),
	CraterFissure = Color3.fromRGB(224, 64, 92),
	MeteorRock = Color3.fromRGB(64, 48, 44),
	MeteorMagma = Color3.fromRGB(255, 118, 38),
	RootWood = Color3.fromRGB(74, 54, 42),
	BladeSteel = Color3.fromRGB(192, 198, 208),
	BladeHilt = Color3.fromRGB(98, 72, 48),
	BloodMoon = Color3.fromRGB(238, 92, 92),
	-- Sellos y portal dorado hacia las islas flotantes (MADARA3.jpg)
	SealSealed = Color3.fromRGB(232, 68, 72),
	SealOpen = Color3.fromRGB(255, 198, 84),
	PortalGold = Color3.fromRGB(255, 208, 92),
	PortalSky = Color3.fromRGB(124, 198, 255),
	PortalWhite = Color3.fromRGB(255, 246, 214),
	PortalDormant = Color3.fromRGB(58, 50, 44),
}

MadaraLayout.ChamberOrder = {
	"Madara_Z1",
	"Madara_Z2",
	"Madara_Z3",
	"Madara_Z4",
	"Madara_Z5",
}

MadaraLayout.ZoneOrder = {
	"Madara_Z1", "Madara_C1",
	"Madara_Z2", "Madara_C2",
	"Madara_Z3", "Madara_C3",
	"Madara_Z4", "Madara_C4",
	"Madara_Z5",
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
		Id = "Madara_Z" .. tostring(chamberNum),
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
		Id = "Madara_C" .. tostring(index),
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

MadaraLayout.Zones = {
	Madara_Z1 = makeChamber(1, "Cámara 1 – Llanura Calcinada", "Combat", 88, 0, 162, "M1_ScorchedPlain", nil, 30, "Combat", true),
	Madara_C1 = makeCorridor(1, "Cañón – Tierra Partida", 18, 162, 218),

	Madara_Z2 = makeChamber(2, "Cámara 2 – Campo de Espadas", "Combat", 92, 218, 386, "M2_SwordField", 30, 30, "Combat"),
	Madara_C2 = makeCorridor(2, "Cañón – Ceniza del Frente", 18, 386, 442),

	Madara_Z3 = makeChamber(3, "Cámara 3 – Cresta de los Meteoros", "Combat", 98, 442, 614, "M3_MeteorRidge", 30, 30, "Combat"),
	Madara_C3 = makeCorridor(3, "Cañón – Raíces del Dios", 18, 614, 670),

	Madara_Z4 = makeChamber(4, "Cámara 4 – Borde del Tsukuyomi", "Combat", 94, 670, 838, "M4_CrimsonRim", 30, 34, "BossMadara"),
	Madara_C4 = makeCorridor(4, "Avenida del Cráter Final", 22, 838, 912),

	Madara_Z5 = {
		Id = "Madara_Z5",
		DisplayName = "Cámara 5 – Cráter de la Luna Carmesí (Madara)",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -MadaraLayout.BOSS_ARENA_RADIUS,
		MaxX = MadaraLayout.BOSS_ARENA_RADIUS,
		MinF = 912,
		MaxF = 912 + MadaraLayout.BOSS_ARENA_RADIUS * 2, -- 1312
		CenterX = 0,
		CenterF = 912 + MadaraLayout.BOSS_ARENA_RADIUS, -- 1112
		Radius = MadaraLayout.BOSS_ARENA_RADIUS,
		EntryWidth = 34,
		ExitWidth = nil,
		ChamberNumber = 5,
		VisualPreset = "M5_MadaraBoss",
	},
} :: { [string]: ZoneDef }

MadaraLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 1138 }
MadaraLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 1278 }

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
	WarDusk = {
		ClockTime = 17.8,
		Brightness = 2.0,
		Ambient = Color3.fromRGB(118, 82, 66),
		OutdoorAmbient = Color3.fromRGB(154, 102, 76),
		FogColor = Color3.fromRGB(186, 106, 72),
		AtmosphereDensity = 0.36,
		AtmosphereHaze = 2.2,
		CloudCover = 0.58,
	},
	BloodMoonSky = {
		ClockTime = 20.6,
		Brightness = 1.65,
		Ambient = Color3.fromRGB(108, 70, 82),
		OutdoorAmbient = Color3.fromRGB(144, 88, 96),
		FogColor = Color3.fromRGB(142, 74, 86),
		AtmosphereDensity = 0.42,
		AtmosphereHaze = 2.5,
		CloudCover = 0.64,
	},
}

MadaraLayout.ZoneLightingProfiles = {
	Madara_Z1 = LIGHTING_PRESETS.WarDusk,
	Madara_Z2 = LIGHTING_PRESETS.WarDusk,
	Madara_Z3 = LIGHTING_PRESETS.WarDusk,
	Madara_Z4 = LIGHTING_PRESETS.BloodMoonSky,
	Madara_Z5 = LIGHTING_PRESETS.BloodMoonSky,
} :: { [string]: ZoneLightingProfile }

MadaraLayout.TerrainBounds = {
	MinX = -460,
	MaxX = 460,
	MinY = -28,
	MaxY = 140,
	MinF = -200,
	MaxF = 1560,
}

function MadaraLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function MadaraLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = MadaraLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return MadaraLayout
