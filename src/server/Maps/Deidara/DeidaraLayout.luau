--!strict
-- Datos puros de diseño, coordenadas, paleta y perfiles de iluminación para el escenario de Deidara
-- (Cañón de Arcilla Explosiva / Cráteres de la Mesa), basado en DEIDARA1.jpg, DEIDARA2.jpg y DEIDARA3.jpg.
-- Estructura: 4 cámaras previas amplias + Cámara 5 circular (Radio 172 = 344 studs de diámetro)
-- vigilada por el dragón C2 y el ave gigante de arcilla blanca, con el portal alado hacia Hidan y Kakuzu.
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

export type ZoneType = "Corridor" | "Combat" | "Boss"
export type GateStyle = "Combat" | "BossDeidara"
export type VisualPreset = "D1_CanyonMouth" | "D2_BlastPits" | "D3_SculptureRidge" | "D4_MesaRim" | "D5_DeidaraBoss"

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

local DeidaraLayout = {}

-- Origen desplazado lejos de los demás mapas (0, 2000, 4000, 6000, 8000, 10000, 12000, 14000)
DeidaraLayout.DEFAULT_ORIGIN = Vector3.new(16000, 0, 0)

DeidaraLayout.GROUND_Y = 2
DeidaraLayout.SEED = 2081
DeidaraLayout.USE_HUNYUAN_MESHES = true
DeidaraLayout.TOTAL_CHAMBERS = 5
DeidaraLayout.BOSS_ARENA_RADIUS = 172

-- Paleta diurna de cañón ocre/terracota, arcilla blanca, cielo celeste y portal esmeralda-violeta (DEIDARA1–3.jpg)
DeidaraLayout.Palette = {
	SandLight = Color3.fromRGB(224, 178, 122),
	SandMid = Color3.fromRGB(198, 146, 94),
	SandDark = Color3.fromRGB(156, 108, 68),
	MesaLight = Color3.fromRGB(204, 134, 86),
	MesaMid = Color3.fromRGB(172, 104, 66),
	MesaDark = Color3.fromRGB(128, 74, 48),
	CraterAsh = Color3.fromRGB(98, 72, 54),
	CraterScorch = Color3.fromRGB(64, 46, 38),
	ClayWhite = Color3.fromRGB(238, 236, 228),
	ClayShade = Color3.fromRGB(204, 200, 188),
	ClayMound = Color3.fromRGB(226, 214, 184),
	ScrubGrass = Color3.fromRGB(122, 128, 74),
	StoneWall = Color3.fromRGB(192, 158, 118),
	StoneDark = Color3.fromRGB(142, 110, 82),
	-- Sellos y portal alado hacia el bosque de Hidan y Kakuzu (DEIDARA3.jpg)
	SealSealed = Color3.fromRGB(234, 92, 52),
	SealOpen = Color3.fromRGB(94, 228, 194),
	PortalTeal = Color3.fromRGB(82, 228, 206),
	PortalViolet = Color3.fromRGB(156, 112, 228),
	PortalDeep = Color3.fromRGB(36, 96, 92),
	PortalDormant = Color3.fromRGB(64, 58, 54),
}

DeidaraLayout.ChamberOrder = {
	"Deidara_Z1",
	"Deidara_Z2",
	"Deidara_Z3",
	"Deidara_Z4",
	"Deidara_Z5",
}

DeidaraLayout.ZoneOrder = {
	"Deidara_Z1", "Deidara_C1",
	"Deidara_Z2", "Deidara_C2",
	"Deidara_Z3", "Deidara_C3",
	"Deidara_Z4", "Deidara_C4",
	"Deidara_Z5",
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
		Id = "Deidara_Z" .. tostring(chamberNum),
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
		Id = "Deidara_C" .. tostring(index),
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

-- 4 cámaras amplias entre paredes de arenisca roja + Cámara 5 circular (344 Ø) para Deidara
DeidaraLayout.Zones = {
	Deidara_Z1 = makeChamber(1, "Cámara 1 – Entrada del Cañón de Arcilla", "Combat", 84, 0, 156, "D1_CanyonMouth", nil, 28, "Combat", true),
	Deidara_C1 = makeCorridor(1, "Pasaje – Garganta Ocre", 17, 156, 208),

	Deidara_Z2 = makeChamber(2, "Cámara 2 – Cráteres de Arcilla C1", "Combat", 88, 208, 368, "D2_BlastPits", 28, 28, "Combat"),
	Deidara_C2 = makeCorridor(2, "Pasaje – Falla del Desierto", 17, 368, 420),

	Deidara_Z3 = makeChamber(3, "Cámara 3 – Risco de las Esculturas", "Combat", 94, 420, 588, "D3_SculptureRidge", 28, 28, "Combat"),
	Deidara_C3 = makeCorridor(3, "Pasaje – Cañón del Dragón", 17, 588, 640),

	Deidara_Z4 = makeChamber(4, "Cámara 4 – Borde de la Mesa", "Combat", 88, 640, 800, "D4_MesaRim", 28, 32, "BossDeidara"),
	Deidara_C4 = makeCorridor(4, "Sendero de la Explosión", 20, 800, 864),

	Deidara_Z5 = {
		Id = "Deidara_Z5",
		DisplayName = "Cámara 5 – Cráter de Deidara",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -DeidaraLayout.BOSS_ARENA_RADIUS,
		MaxX = DeidaraLayout.BOSS_ARENA_RADIUS,
		MinF = 864,
		MaxF = 864 + DeidaraLayout.BOSS_ARENA_RADIUS * 2, -- 1208
		CenterX = 0,
		CenterF = 864 + DeidaraLayout.BOSS_ARENA_RADIUS, -- 1036
		Radius = DeidaraLayout.BOSS_ARENA_RADIUS,
		EntryWidth = 32,
		ExitWidth = nil,
		ChamberNumber = 5,
		VisualPreset = "D5_DeidaraBoss",
	},
} :: { [string]: ZoneDef }

DeidaraLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 1044 }
DeidaraLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 1178 }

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
	CanyonDay = {
		ClockTime = 13.8,
		Brightness = 2.85,
		Ambient = Color3.fromRGB(132, 114, 96),
		OutdoorAmbient = Color3.fromRGB(178, 152, 124),
		FogColor = Color3.fromRGB(194, 218, 240),
		AtmosphereDensity = 0.24,
		AtmosphereHaze = 1.4,
		CloudCover = 0.42,
	},
	CanyonHighNoon = {
		ClockTime = 12.6,
		Brightness = 3.0,
		Ambient = Color3.fromRGB(140, 120, 98),
		OutdoorAmbient = Color3.fromRGB(186, 160, 128),
		FogColor = Color3.fromRGB(184, 216, 244),
		AtmosphereDensity = 0.22,
		AtmosphereHaze = 1.2,
		CloudCover = 0.36,
	},
	CanyonBoss = {
		ClockTime = 14.4,
		Brightness = 2.95,
		Ambient = Color3.fromRGB(136, 112, 94),
		OutdoorAmbient = Color3.fromRGB(182, 148, 118),
		FogColor = Color3.fromRGB(198, 220, 238),
		AtmosphereDensity = 0.26,
		AtmosphereHaze = 1.6,
		CloudCover = 0.48,
	},
}

DeidaraLayout.ZoneLightingProfiles = {
	Deidara_Z1 = LIGHTING_PRESETS.CanyonDay,
	Deidara_Z2 = LIGHTING_PRESETS.CanyonHighNoon,
	Deidara_Z3 = LIGHTING_PRESETS.CanyonHighNoon,
	Deidara_Z4 = LIGHTING_PRESETS.CanyonDay,
	Deidara_Z5 = LIGHTING_PRESETS.CanyonBoss,
} :: { [string]: ZoneLightingProfile }

DeidaraLayout.TerrainBounds = {
	MinX = -420,
	MaxX = 420,
	MinY = -28,
	MaxY = 140,
	MinF = -180,
	MaxF = 1420,
}

function DeidaraLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function DeidaraLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = DeidaraLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return DeidaraLayout
