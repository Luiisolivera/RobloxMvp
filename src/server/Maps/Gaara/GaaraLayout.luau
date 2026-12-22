--!strict
-- Datos puros de diseño, coordenadas, paleta y perfiles de iluminación para el escenario de Gaara
-- (Arena de los Exámenes Chunin invadida por el desierto), basado en GAARA1.jpg, GAARA2.jpg y GAARA3.jpg.
-- Estructura: 4 cámaras previas + Cámara 5 AMPLIA (Radio 132 = 264 studs de diámetro) diseñada para
-- la segunda fase gigante (Shukaku), con el portal 3D Hunyuan detrás del jefe.
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

export type ZoneType = "Corridor" | "Combat" | "Boss"
export type GateStyle = "Combat" | "BossGaara"
export type VisualPreset = "G1_Courtyard" | "G2_Bleachers" | "G3_Dunes" | "G4_ColiseumGate" | "G5_GaaraShukakuBoss"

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

local GaaraLayout = {}

-- Origen desplazado lejos de DemoMap (0), Pain (2000), Zabuza (4000) y Kimimaro (6000)
GaaraLayout.DEFAULT_ORIGIN = Vector3.new(8000, 0, 0)

-- Superficie base del Terrain (FillBlock hasta Y=0 con voxel de 4 studs deja la cara superior en Y=2)
GaaraLayout.GROUND_Y = 2
GaaraLayout.BOSS_DAIS_HEIGHT = 2.6

-- Semilla determinista para todos los props procedurales
GaaraLayout.SEED = 2047

-- Habilita el uso de las mallas 3D existentes en ReplicatedStorage.Assets.NarutoPropMeshes
-- (incluyendo 01_rift_portal_arch detrás de Gaara/Shukaku con compensación de escala medida en Studio)
GaaraLayout.USE_HUNYUAN_MESHES = true

-- Total de cámaras jugables: 4 cámaras previas + Cámara 5 amplia para Gaara / Shukaku
GaaraLayout.TOTAL_CHAMBERS = 5

-- Radio amplísimo de la arena final para acomodar a Shukaku gigante y 4 jugadores sin obstrucciones
GaaraLayout.BOSS_ARENA_RADIUS = 210

-- Paleta cálida dorada-ámbar inspirada en GAARA1–3.jpg (Estadio Chunin y desierto)
GaaraLayout.Palette = {
	-- Arenisca y arquitectura del coliseo
	SandstoneLight = Color3.fromRGB(218, 186, 134),
	SandstoneMid = Color3.fromRGB(192, 156, 108),
	SandstoneDark = Color3.fromRGB(148, 114, 76),
	SandstoneShade = Color3.fromRGB(116, 86, 56),
	TileJoint = Color3.fromRGB(122, 92, 60),
	-- Arena del desierto
	SandGolden = Color3.fromRGB(228, 194, 128),
	SandWarm = Color3.fromRGB(214, 174, 108),
	SandWaveCrest = Color3.fromRGB(242, 214, 152),
	SandShadow = Color3.fromRGB(178, 140, 86),
	-- Acentos / metal antiguo
	BronzeDark = Color3.fromRGB(88, 66, 44),
	BannerGold = Color3.fromRGB(224, 166, 68),
	-- Sellos y portal de salida (vórtice ámbar dorado + índigo estrellado de GAARA3.jpg)
	SealSealed = Color3.fromRGB(218, 86, 58),
	SealOpen = Color3.fromRGB(248, 194, 78),
	PortalGold = Color3.fromRGB(255, 200, 82),
	PortalAmber = Color3.fromRGB(232, 142, 42),
	PortalIndigo = Color3.fromRGB(64, 54, 118),
	PortalWhiteGold = Color3.fromRGB(255, 242, 198),
	PortalDormant = Color3.fromRGB(74, 62, 48),
	BrazierFlame = Color3.fromRGB(255, 176, 68),
	DustColor = Color3.fromRGB(238, 202, 138),
}

-- Orden de las 5 cámaras jugables (indexado 1..5)
GaaraLayout.ChamberOrder = {
	"Gaara_Z1",
	"Gaara_Z2",
	"Gaara_Z3",
	"Gaara_Z4",
	"Gaara_Z5",
}

-- Orden secuencial completo de cámaras y pasillos de arena
GaaraLayout.ZoneOrder = {
	"Gaara_Z1", "Gaara_C1",
	"Gaara_Z2", "Gaara_C2",
	"Gaara_Z3", "Gaara_C3",
	"Gaara_Z4", "Gaara_C4",
	"Gaara_Z5",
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
		Id = "Gaara_Z" .. tostring(chamberNum),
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
		Id = "Gaara_C" .. tostring(index),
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

-- 4 cámaras previas ampliadas + Cámara 5 GIGANTE (420 studs de diámetro) para Gaara y Shukaku
GaaraLayout.Zones = {
	Gaara_Z1 = makeChamber(1, "Cámara 1 – Patio de Arenisca", "Combat", 86, 0, 160, "G1_Courtyard", nil, 30, "Combat", true),
	Gaara_C1 = makeCorridor(1, "Pasaje – Columnata del Sol", 18, 160, 216),

	Gaara_Z2 = makeChamber(2, "Cámara 2 – Gradas en Ruinas", "Combat", 92, 216, 384, "G2_Bleachers", 30, 30, "Combat"),
	Gaara_C2 = makeCorridor(2, "Galería – Viento de Arena", 18, 384, 440),

	Gaara_Z3 = makeChamber(3, "Cámara 3 – Plaza de las Dunas", "Combat", 98, 440, 612, "G3_Dunes", 30, 30, "Combat"),
	Gaara_C3 = makeCorridor(3, "Umbral – Tormenta Dorada", 18, 612, 668),

	Gaara_Z4 = makeChamber(4, "Cámara 4 – Antesala del Coliseo", "Combat", 92, 668, 836, "G4_ColiseumGate", 30, 36, "BossGaara"),
	-- Pasillo 4: Avenida monumental de pilares que desemboca en la enorme arena de Shukaku
	Gaara_C4 = makeCorridor(4, "Avenida del Coliseo", 22, 836, 912),

	-- Cámara 5: Arena CIRCULAR GIGANTE (Radio 210 = 420 studs de diámetro) para Gaara (Fase 1) y Shukaku (Fase 2)
	Gaara_Z5 = {
		Id = "Gaara_Z5",
		DisplayName = "Cámara 5 – Estadio Chunin (Gaara / Shukaku)",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -GaaraLayout.BOSS_ARENA_RADIUS,
		MaxX = GaaraLayout.BOSS_ARENA_RADIUS,
		MinF = 912,
		MaxF = 912 + GaaraLayout.BOSS_ARENA_RADIUS * 2, -- 1332
		CenterX = 0,
		CenterF = 912 + GaaraLayout.BOSS_ARENA_RADIUS, -- 1122
		Radius = GaaraLayout.BOSS_ARENA_RADIUS,
		EntryWidth = 36,
		ExitWidth = nil, -- La salida es el portal 3D detrás del altar al vencer a Gaara/Shukaku
		ChamberNumber = 5,
		VisualPreset = "G5_GaaraShukakuBoss",
	},
} :: { [string]: ZoneDef }

-- Altar del jefe y espacio amplio frontal para Shukaku gigante; portal 3D detrás del jefe en el borde norte
GaaraLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 1152 }
GaaraLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 1296 } -- 144 studs detrás del altar, bien despejado para Shukaku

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

-- Atardecer dorado del desierto cada vez más cálido e intenso al llegar al Estadio Chunin
local LIGHTING_PRESETS: { [string]: ZoneLightingProfile } = {
	DesertAfternoon = {
		ClockTime = 16.0,
		Brightness = 2.75,
		Ambient = Color3.fromRGB(134, 114, 86),
		OutdoorAmbient = Color3.fromRGB(178, 150, 112),
		FogColor = Color3.fromRGB(240, 210, 158),
		AtmosphereDensity = 0.28,
		AtmosphereHaze = 1.6,
		CloudCover = 0.30,
	},
	SandHaze = {
		ClockTime = 16.8,
		Brightness = 2.65,
		Ambient = Color3.fromRGB(138, 112, 82),
		OutdoorAmbient = Color3.fromRGB(182, 148, 106),
		FogColor = Color3.fromRGB(242, 202, 142),
		AtmosphereDensity = 0.34,
		AtmosphereHaze = 2.1,
		CloudCover = 0.36,
	},
	ShukakuSunset = {
		ClockTime = 17.3,
		Brightness = 2.55,
		Ambient = Color3.fromRGB(142, 108, 76),
		OutdoorAmbient = Color3.fromRGB(186, 142, 98),
		FogColor = Color3.fromRGB(244, 194, 128),
		AtmosphereDensity = 0.38,
		AtmosphereHaze = 2.4,
		CloudCover = 0.42,
	},
}

GaaraLayout.ZoneLightingProfiles = {
	Gaara_Z1 = LIGHTING_PRESETS.DesertAfternoon,
	Gaara_Z2 = LIGHTING_PRESETS.DesertAfternoon,
	Gaara_Z3 = LIGHTING_PRESETS.SandHaze,
	Gaara_Z4 = LIGHTING_PRESETS.SandHaze,
	Gaara_Z5 = LIGHTING_PRESETS.ShukakuSunset,
} :: { [string]: ZoneLightingProfile }

-- Límites del Terrain (desierto exterior y cañón de arenisca alrededor del estadio gigante)
GaaraLayout.TerrainBounds = {
	MinX = -480,
	MaxX = 480,
	MinY = -28,
	MaxY = 140,
	MinF = -220,
	MaxF = 1600,
}

function GaaraLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function GaaraLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = GaaraLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return GaaraLayout
