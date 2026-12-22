--!strict
-- Datos puros de diseño, coordenadas, paleta y perfiles de iluminación para el escenario de Hidan y Kakuzu
-- (Bosque del Ritual de Jashin / Ruinas del Claro), basado en HIDANYKAKUZU1.jpg, HIDANYKAKUZU2.jpg y HIDANYKAKUZU3.jpg.
-- Estructura: 4 cámaras previas amplias + Cámara 5 circular (Radio 166 = 332 studs de diámetro)
-- con el símbolo ritual de Jashin, muros cubiertos de musgo, pinos altos y el portal Torii hacia Pain.
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

export type ZoneType = "Corridor" | "Combat" | "Boss"
export type GateStyle = "Combat" | "BossHidanKakuzu"
export type VisualPreset = "HK1_ForestEntry" | "HK2_RitualClearing" | "HK3_StoneRuins" | "HK4_ShrineGate" | "HK5_HidanKakuzuBoss"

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

local HidanKakuzuLayout = {}

-- Origen desplazado lejos de los demás mapas (0..16000)
HidanKakuzuLayout.DEFAULT_ORIGIN = Vector3.new(18000, 0, 0)

HidanKakuzuLayout.GROUND_Y = 2
HidanKakuzuLayout.SEED = 2091
HidanKakuzuLayout.USE_HUNYUAN_MESHES = true
HidanKakuzuLayout.TOTAL_CHAMBERS = 5
HidanKakuzuLayout.BOSS_ARENA_RADIUS = 166

-- Paleta de bosque sombrío de pinos, tierra húmeda, ritual carmesí y portal lluvioso hacia Pain (HIDANYKAKUZU1–3.jpg)
HidanKakuzuLayout.Palette = {
	DirtMain = Color3.fromRGB(118, 96, 72),
	DirtDark = Color3.fromRGB(84, 68, 52),
	TerracottaTile = Color3.fromRGB(132, 82, 72),
	GrassDark = Color3.fromRGB(58, 86, 56),
	PineDark = Color3.fromRGB(36, 58, 46),
	PineMid = Color3.fromRGB(48, 76, 58),
	PineLight = Color3.fromRGB(64, 96, 72),
	BarkDark = Color3.fromRGB(68, 50, 38),
	StoneMoss = Color3.fromRGB(124, 128, 114),
	StoneDark = Color3.fromRGB(78, 84, 78),
	MossAccent = Color3.fromRGB(84, 116, 62),
	ToriiRed = Color3.fromRGB(168, 58, 46),
	RopeTan = Color3.fromRGB(162, 138, 98),
	RitualCrimson = Color3.fromRGB(168, 42, 46),
	RuneCoral = Color3.fromRGB(246, 112, 98),
	ClothBand = Color3.fromRGB(92, 78, 66),
	-- Sellos y portal lluvioso hacia la Aldea de la Lluvia / Pain (HIDANYKAKUZU3.jpg)
	SealSealed = Color3.fromRGB(224, 68, 62),
	SealOpen = Color3.fromRGB(92, 198, 224),
	PortalRainBlue = Color3.fromRGB(98, 196, 232),
	PortalDeep = Color3.fromRGB(32, 62, 88),
	PortalMist = Color3.fromRGB(184, 228, 246),
	PortalDormant = Color3.fromRGB(46, 52, 58),
}

HidanKakuzuLayout.ChamberOrder = {
	"HidanKakuzu_Z1",
	"HidanKakuzu_Z2",
	"HidanKakuzu_Z3",
	"HidanKakuzu_Z4",
	"HidanKakuzu_Z5",
}

HidanKakuzuLayout.ZoneOrder = {
	"HidanKakuzu_Z1", "HidanKakuzu_C1",
	"HidanKakuzu_Z2", "HidanKakuzu_C2",
	"HidanKakuzu_Z3", "HidanKakuzu_C3",
	"HidanKakuzu_Z4", "HidanKakuzu_C4",
	"HidanKakuzu_Z5",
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
		Id = "HidanKakuzu_Z" .. tostring(chamberNum),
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
		Id = "HidanKakuzu_C" .. tostring(index),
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

-- 4 claros amplios entre pinos y niebla + Cámara 5 circular (332 Ø) para Hidan y Kakuzu
HidanKakuzuLayout.Zones = {
	HidanKakuzu_Z1 = makeChamber(1, "Cámara 1 – Sendero del Bosque Sombrío", "Combat", 84, 0, 156, "HK1_ForestEntry", nil, 28, "Combat", true),
	HidanKakuzu_C1 = makeCorridor(1, "Pasaje – Umbral de Torii", 17, 156, 208),

	HidanKakuzu_Z2 = makeChamber(2, "Cámara 2 – Santuario de Jashin", "Combat", 88, 208, 368, "HK2_RitualClearing", 28, 28, "Combat"),
	HidanKakuzu_C2 = makeCorridor(2, "Pasaje – Raíces y Niebla", 17, 368, 420),

	HidanKakuzu_Z3 = makeChamber(3, "Cámara 3 – Ruinas del Claro", "Combat", 94, 420, 588, "HK3_StoneRuins", 28, 28, "Combat"),
	HidanKakuzu_C3 = makeCorridor(3, "Pasaje – Risco de los Inmortales", 17, 588, 640),

	HidanKakuzu_Z4 = makeChamber(4, "Cámara 4 – Umbral de la Lluvia", "Combat", 88, 640, 800, "HK4_ShrineGate", 28, 32, "BossHidanKakuzu"),
	HidanKakuzu_C4 = makeCorridor(4, "Avenida Maldita", 20, 800, 864),

	HidanKakuzu_Z5 = {
		Id = "HidanKakuzu_Z5",
		DisplayName = "Cámara 5 – Claro de Hidan y Kakuzu",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -HidanKakuzuLayout.BOSS_ARENA_RADIUS,
		MaxX = HidanKakuzuLayout.BOSS_ARENA_RADIUS,
		MinF = 864,
		MaxF = 864 + HidanKakuzuLayout.BOSS_ARENA_RADIUS * 2, -- 1196
		CenterX = 0,
		CenterF = 864 + HidanKakuzuLayout.BOSS_ARENA_RADIUS, -- 1030
		Radius = HidanKakuzuLayout.BOSS_ARENA_RADIUS,
		EntryWidth = 32,
		ExitWidth = nil,
		ChamberNumber = 5,
		VisualPreset = "HK5_HidanKakuzuBoss",
	},
} :: { [string]: ZoneDef }

HidanKakuzuLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 1038 }
HidanKakuzuLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 1166 }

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
	ForestMisty = {
		ClockTime = 17.6,
		Brightness = 1.65,
		Ambient = Color3.fromRGB(76, 92, 92),
		OutdoorAmbient = Color3.fromRGB(102, 120, 118),
		FogColor = Color3.fromRGB(74, 102, 108),
		AtmosphereDensity = 0.42,
		AtmosphereHaze = 2.4,
		CloudCover = 0.78,
	},
	ForestDeep = {
		ClockTime = 18.0,
		Brightness = 1.50,
		Ambient = Color3.fromRGB(68, 86, 90),
		OutdoorAmbient = Color3.fromRGB(92, 112, 116),
		FogColor = Color3.fromRGB(62, 92, 102),
		AtmosphereDensity = 0.46,
		AtmosphereHaze = 2.7,
		CloudCover = 0.84,
	},
	ForestBoss = {
		ClockTime = 17.8,
		Brightness = 1.58,
		Ambient = Color3.fromRGB(72, 90, 96),
		OutdoorAmbient = Color3.fromRGB(98, 118, 124),
		FogColor = Color3.fromRGB(68, 98, 108),
		AtmosphereDensity = 0.44,
		AtmosphereHaze = 2.5,
		CloudCover = 0.82,
	},
}

HidanKakuzuLayout.ZoneLightingProfiles = {
	HidanKakuzu_Z1 = LIGHTING_PRESETS.ForestMisty,
	HidanKakuzu_Z2 = LIGHTING_PRESETS.ForestDeep,
	HidanKakuzu_Z3 = LIGHTING_PRESETS.ForestMisty,
	HidanKakuzu_Z4 = LIGHTING_PRESETS.ForestDeep,
	HidanKakuzu_Z5 = LIGHTING_PRESETS.ForestBoss,
} :: { [string]: ZoneLightingProfile }

HidanKakuzuLayout.TerrainBounds = {
	MinX = -420,
	MaxX = 420,
	MinY = -28,
	MaxY = 120,
	MinF = -180,
	MaxF = 1400,
}

function HidanKakuzuLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function HidanKakuzuLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = HidanKakuzuLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return HidanKakuzuLayout
