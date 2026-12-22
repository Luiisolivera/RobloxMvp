--!strict
-- Datos puros de diseño, coordenadas, paleta y perfiles de iluminación para el escenario de Kabuto
-- (Cueva del Dragón / Santuario de las Serpientes), basado en KABUTO1.jpg, KABUTO2.jpg y KABUTO3.jpg.
-- Estructura: 4 cámaras previas amplias + Cámara 5 circular (Radio 148 = 296 studs de diámetro)
-- con el portal 3D Hunyuan hacia la dimensión Kamui de Obito detrás del jefe.
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

export type ZoneType = "Corridor" | "Combat" | "Boss"
export type GateStyle = "Combat" | "BossKabuto"
export type VisualPreset = "K1_Hall" | "K2_Pools" | "K3_Colonnade" | "K4_SanctumEntry" | "K5_KabutoBoss"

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

local KabutoLayout = {}

-- Origen desplazado lejos de DemoMap (0), Pain (2000), Zabuza (4000), Kimimaro (6000) y Gaara (8000)
KabutoLayout.DEFAULT_ORIGIN = Vector3.new(10000, 0, 0)

KabutoLayout.GROUND_Y = 2
KabutoLayout.BOSS_DAIS_HEIGHT = 1.6
KabutoLayout.SEED = 2053
KabutoLayout.USE_HUNYUAN_MESHES = true
KabutoLayout.TOTAL_CHAMBERS = 5
KabutoLayout.BOSS_ARENA_RADIUS = 148

-- Paleta húmeda de caverna antigua, piedra musgosa, agua turquesa-esmeralda y portal violeta (KABUTO1–3.jpg)
KabutoLayout.Palette = {
	-- Piedra tallada de caverna
	CaveStoneLight = Color3.fromRGB(168, 166, 146),
	CaveStoneMid = Color3.fromRGB(128, 130, 114),
	CaveStoneDark = Color3.fromRGB(82, 90, 82),
	CaveRock = Color3.fromRGB(64, 74, 72),
	CaveCeiling = Color3.fromRGB(48, 56, 56),
	MossAccent = Color3.fromRGB(92, 128, 66),
	TileJoint = Color3.fromRGB(62, 68, 60),
	-- Serpientes esculpidas
	SerpentLight = Color3.fromRGB(162, 168, 144),
	SerpentMid = Color3.fromRGB(122, 132, 112),
	SerpentDark = Color3.fromRGB(84, 94, 82),
	SerpentEye = Color3.fromRGB(96, 250, 206),
	-- Agua y runas subterráneas
	PoolWater = Color3.fromRGB(64, 186, 174),
	PoolGlow = Color3.fromRGB(86, 242, 212),
	RuneCyan = Color3.fromRGB(108, 252, 224),
	-- Sellos y portal hacia Obito (vórtice violeta oscuro de KABUTO3.jpg)
	SealSealed = Color3.fromRGB(224, 92, 68),
	SealOpen = Color3.fromRGB(88, 238, 198),
	PortalViolet = Color3.fromRGB(132, 74, 218),
	PortalDeep = Color3.fromRGB(62, 34, 118),
	PortalGlow = Color3.fromRGB(206, 152, 255),
	PortalDormant = Color3.fromRGB(48, 54, 58),
}

KabutoLayout.ChamberOrder = {
	"Kabuto_Z1",
	"Kabuto_Z2",
	"Kabuto_Z3",
	"Kabuto_Z4",
	"Kabuto_Z5",
}

KabutoLayout.ZoneOrder = {
	"Kabuto_Z1", "Kabuto_C1",
	"Kabuto_Z2", "Kabuto_C2",
	"Kabuto_Z3", "Kabuto_C3",
	"Kabuto_Z4", "Kabuto_C4",
	"Kabuto_Z5",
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
		Id = "Kabuto_Z" .. tostring(chamberNum),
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
		Id = "Kabuto_C" .. tostring(index),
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

-- 4 cámaras amplias dentro de la caverna + Cámara 5 circular (296 Ø) para Kabuto y el portal hacia Obito
KabutoLayout.Zones = {
	Kabuto_Z1 = makeChamber(1, "Cámara 1 – Vestíbulo de la Cueva", "Combat", 84, 0, 156, "K1_Hall", nil, 28, "Combat", true),
	Kabuto_C1 = makeCorridor(1, "Pasaje – Galería Húmeda", 17, 156, 208),

	Kabuto_Z2 = makeChamber(2, "Cámara 2 – Estanques Esmeralda", "Combat", 88, 208, 368, "K2_Pools", 28, 28, "Combat"),
	Kabuto_C2 = makeCorridor(2, "Pasaje – Arcos de Piedra", 17, 368, 420),

	Kabuto_Z3 = makeChamber(3, "Cámara 3 – Columnata de las Serpientes", "Combat", 94, 420, 588, "K3_Colonnade", 28, 28, "Combat"),
	Kabuto_C3 = makeCorridor(3, "Pasaje – Conducto del Sabio", 17, 588, 640),

	Kabuto_Z4 = makeChamber(4, "Cámara 4 – Antesala de Ryuchi", "Combat", 88, 640, 800, "K4_SanctumEntry", 28, 32, "BossKabuto"),
	Kabuto_C4 = makeCorridor(4, "Avenida de las Faucies", 20, 800, 864),

	Kabuto_Z5 = {
		Id = "Kabuto_Z5",
		DisplayName = "Cámara 5 – Cueva del Sabio Serpiente (Kabuto)",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -KabutoLayout.BOSS_ARENA_RADIUS,
		MaxX = KabutoLayout.BOSS_ARENA_RADIUS,
		MinF = 864,
		MaxF = 864 + KabutoLayout.BOSS_ARENA_RADIUS * 2, -- 1160
		CenterX = 0,
		CenterF = 864 + KabutoLayout.BOSS_ARENA_RADIUS, -- 1012
		Radius = KabutoLayout.BOSS_ARENA_RADIUS,
		EntryWidth = 32,
		ExitWidth = nil,
		ChamberNumber = 5,
		VisualPreset = "K5_KabutoBoss",
	},
} :: { [string]: ZoneDef }

KabutoLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 1020 }
KabutoLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 1126 }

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
	CavernSoft = {
		ClockTime = 19.5,
		Brightness = 1.45,
		Ambient = Color3.fromRGB(72, 98, 92),
		OutdoorAmbient = Color3.fromRGB(92, 120, 114),
		FogColor = Color3.fromRGB(48, 86, 84),
		AtmosphereDensity = 0.42,
		AtmosphereHaze = 2.2,
		CloudCover = 0.85,
	},
	CavernDeep = {
		ClockTime = 20.2,
		Brightness = 1.35,
		Ambient = Color3.fromRGB(64, 92, 90),
		OutdoorAmbient = Color3.fromRGB(84, 112, 108),
		FogColor = Color3.fromRGB(42, 78, 82),
		AtmosphereDensity = 0.46,
		AtmosphereHaze = 2.5,
		CloudCover = 0.90,
	},
	RyuchiBoss = {
		ClockTime = 20.5,
		Brightness = 1.50,
		Ambient = Color3.fromRGB(70, 96, 98),
		OutdoorAmbient = Color3.fromRGB(96, 126, 122),
		FogColor = Color3.fromRGB(46, 82, 88),
		AtmosphereDensity = 0.44,
		AtmosphereHaze = 2.3,
		CloudCover = 0.88,
	},
}

KabutoLayout.ZoneLightingProfiles = {
	Kabuto_Z1 = LIGHTING_PRESETS.CavernSoft,
	Kabuto_Z2 = LIGHTING_PRESETS.CavernSoft,
	Kabuto_Z3 = LIGHTING_PRESETS.CavernDeep,
	Kabuto_Z4 = LIGHTING_PRESETS.CavernDeep,
	Kabuto_Z5 = LIGHTING_PRESETS.RyuchiBoss,
} :: { [string]: ZoneLightingProfile }

KabutoLayout.TerrainBounds = {
	MinX = -380,
	MaxX = 380,
	MinY = -28,
	MaxY = 120,
	MinF = -180,
	MaxF = 1360,
}

function KabutoLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function KabutoLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = KabutoLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return KabutoLayout
