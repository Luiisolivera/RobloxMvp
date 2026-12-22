--!strict
-- Datos puros de diseño, coordenadas, paleta y perfiles de iluminación para el escenario de Kimimaro
-- (Claro de Flores y Bosque de Huesos), basado en las referencias KIMIMARO1.jpg, KIMIMARO2.jpg y KIMIMARO3.jpg.
-- Estructura: 4 cámaras previas + Cámara 5 (Altar del Helecho — Kimimaro) con el portal 3D hacia Gaara detrás del jefe.
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

export type ZoneType = "Corridor" | "Combat" | "Boss"
export type GateStyle = "Combat" | "BossKimimaro"
export type VisualPreset = "K1_Meadow" | "K2_Fangs" | "K3_Sanctuary" | "K4_Ossuary" | "K5_KimimaroBoss"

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

local KimimaroLayout = {}

-- Origen desplazado lejos de DemoMap (0), Naruto/Pain (2000) y Zabuza (4000)
KimimaroLayout.DEFAULT_ORIGIN = Vector3.new(6000, 0, 0)

-- Superficie base del Terrain (FillBlock hasta Y=0 con voxel de 4 studs deja la cara superior en Y=2)
KimimaroLayout.GROUND_Y = 2
KimimaroLayout.BOSS_MOUND_HEIGHT = 4.2

-- Semilla determinista para todos los props procedurales
KimimaroLayout.SEED = 2039

-- Habilita el uso de las mallas 3D de Hunyuan ya existentes en ReplicatedStorage.Assets.NarutoPropMeshes
-- (incluyendo 01_rift_portal_arch detrás de Kimimaro, árboles, arbustos, troncos y rocas musgosas)
KimimaroLayout.USE_HUNYUAN_MESHES = true

-- Total de cámaras jugables: 4 cámaras antes de Kimimaro + 5.ª cámara para Kimimaro
KimimaroLayout.TOTAL_CHAMBERS = 5

-- Paleta luminosa de bosque y hueso marfil inspirada en KIMIMARO1–3.jpg
KimimaroLayout.Palette = {
	-- Pradera y tierra
	MeadowGreen = Color3.fromRGB(118, 166, 78),
	MeadowBright = Color3.fromRGB(142, 186, 92),
	MeadowDark = Color3.fromRGB(78, 118, 56),
	ForestFloor = Color3.fromRGB(64, 96, 52),
	DirtPath = Color3.fromRGB(178, 146, 102),
	DirtDark = Color3.fromRGB(140, 110, 74),
	CliffEarth = Color3.fromRGB(122, 98, 72),
	CliffShade = Color3.fromRGB(92, 74, 56),
	-- Árboles y vegetación
	TrunkWood = Color3.fromRGB(108, 82, 58),
	TrunkDark = Color3.fromRGB(78, 58, 42),
	CanopyDark = Color3.fromRGB(58, 104, 58),
	CanopyMid = Color3.fromRGB(84, 134, 68),
	CanopyLight = Color3.fromRGB(116, 162, 82),
	FlowerWhite = Color3.fromRGB(246, 246, 236),
	FlowerCenter = Color3.fromRGB(244, 214, 104),
	-- Huesos (protagonistas visuales de Kimimaro)
	BoneIvory = Color3.fromRGB(234, 226, 206),
	BoneMid = Color3.fromRGB(214, 202, 178),
	BoneJoint = Color3.fromRGB(168, 156, 134),
	BoneShade = Color3.fromRGB(186, 176, 154),
	-- Piedra musgosa / ruina
	MossStone = Color3.fromRGB(126, 128, 118),
	MossStoneDark = Color3.fromRGB(86, 90, 82),
	MossAccent = Color3.fromRGB(96, 138, 66),
	-- Sellos y portal hacia Gaara (vórtice de arena dorada de KIMIMARO3.jpg)
	SealSealed = Color3.fromRGB(224, 92, 68),
	SealOpen = Color3.fromRGB(106, 232, 146),
	PortalGold = Color3.fromRGB(255, 198, 84),
	PortalAmber = Color3.fromRGB(238, 152, 52),
	PortalCoreLight = Color3.fromRGB(255, 238, 178),
	PortalDormant = Color3.fromRGB(58, 56, 52),
}

-- Orden de las 5 cámaras jugables (indexado 1..5)
KimimaroLayout.ChamberOrder = {
	"Kimimaro_Z1",
	"Kimimaro_Z2",
	"Kimimaro_Z3",
	"Kimimaro_Z4",
	"Kimimaro_Z5",
}

-- Orden secuencial completo de cámaras y senderos del bosque
KimimaroLayout.ZoneOrder = {
	"Kimimaro_Z1", "Kimimaro_C1",
	"Kimimaro_Z2", "Kimimaro_C2",
	"Kimimaro_Z3", "Kimimaro_C3",
	"Kimimaro_Z4", "Kimimaro_C4",
	"Kimimaro_Z5",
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
		Id = "Kimimaro_Z" .. tostring(chamberNum),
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
		Id = "Kimimaro_C" .. tostring(index),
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

-- 4 cámaras previas en el bosque florido con huesos + Cámara 5 (Kimimaro + Portal 3D a Gaara detrás)
KimimaroLayout.Zones = {
	-- Cámara 1: Claro soleado de flores y colmillos de hueso (fiel a KIMIMARO1.jpg)
	Kimimaro_Z1 = makeChamber(1, "Cámara 1 – Claro de las Flores", "Combat", 58, 0, 112, "K1_Meadow", nil, 24, "Combat", true),
	Kimimaro_C1 = makeCorridor(1, "Sendero – Entre Raíces", 13, 112, 156),

	-- Cámara 2: Pradera más amplia con racimos de espinas óseas y troncos caídos
	Kimimaro_Z2 = makeChamber(2, "Cámara 2 – Pradera de los Colmillos", "Combat", 60, 156, 272, "K2_Fangs", 24, 24, "Combat"),
	Kimimaro_C2 = makeCorridor(2, "Sendero – Paso del Bambú", 13, 272, 316),

	-- Cámara 3: Claro con santuario musgoso y fémures gigantes visibles sobre la copa de los árboles
	Kimimaro_Z3 = makeChamber(3, "Cámara 3 – Santuario de Huesos", "Combat", 62, 316, 434, "K3_Sanctuary", 24, 24, "Combat"),
	Kimimaro_C3 = makeCorridor(3, "Sendero – Umbral de la Danza", 13, 434, 478),

	-- Cámara 4: Antesala del osario con costillas curvas flanqueando la vista
	Kimimaro_Z4 = makeChamber(4, "Cámara 4 – Antesala del Osario", "Combat", 56, 478, 592, "K4_Ossuary", 24, 26, "BossKimimaro"),
	-- Pasillo 4: Avenida de costillas óseas curvas fiel a KIMIMARO2.jpg hacia el montículo musgoso
	Kimimaro_C4 = makeCorridor(4, "Avenida de las Costillas", 15, 592, 650),

	-- Cámara 5: Altar circular de Kimimaro con montículo musgoso y portal 3D envuelto en huesos hacia Gaara
	Kimimaro_Z5 = {
		Id = "Kimimaro_Z5",
		DisplayName = "Cámara 5 – Altar del Helecho (Kimimaro)",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -76,
		MaxX = 76,
		MinF = 650,
		MaxF = 802,
		CenterX = 0,
		CenterF = 726,
		Radius = 76,
		EntryWidth = 26,
		ExitWidth = nil, -- La salida es el portal 3D detrás de Kimimaro que se activa al vencerlo
		ChamberNumber = 5,
		VisualPreset = "K5_KimimaroBoss",
	},
} :: { [string]: ZoneDef }

-- Posición del montículo musgoso de Kimimaro y del portal 3D detrás de él (hacia la Arena de Gaara)
KimimaroLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 726 }
KimimaroLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 778 } -- 52 studs detrás de Kimimaro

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

-- Luz natural luminosa de mediodía/tarde con cielo azul limpio (KIMIMARO1–3.jpg)
local LIGHTING_PRESETS: { [string]: ZoneLightingProfile } = {
	SunlitMeadow = {
		ClockTime = 11.4,
		Brightness = 2.6,
		Ambient = Color3.fromRGB(118, 134, 108),
		OutdoorAmbient = Color3.fromRGB(154, 174, 144),
		FogColor = Color3.fromRGB(200, 224, 240),
		AtmosphereDensity = 0.24,
		AtmosphereHaze = 1.2,
		CloudCover = 0.34,
	},
	ForestClearing = {
		ClockTime = 12.6,
		Brightness = 2.5,
		Ambient = Color3.fromRGB(108, 128, 102),
		OutdoorAmbient = Color3.fromRGB(144, 168, 138),
		FogColor = Color3.fromRGB(190, 218, 232),
		AtmosphereDensity = 0.27,
		AtmosphereHaze = 1.4,
		CloudCover = 0.38,
	},
	BoneCanopy = {
		ClockTime = 13.8,
		Brightness = 2.45,
		Ambient = Color3.fromRGB(112, 126, 106),
		OutdoorAmbient = Color3.fromRGB(148, 164, 138),
		FogColor = Color3.fromRGB(196, 216, 222),
		AtmosphereDensity = 0.30,
		AtmosphereHaze = 1.6,
		CloudCover = 0.42,
	},
}

KimimaroLayout.ZoneLightingProfiles = {
	Kimimaro_Z1 = LIGHTING_PRESETS.SunlitMeadow,
	Kimimaro_Z2 = LIGHTING_PRESETS.SunlitMeadow,
	Kimimaro_Z3 = LIGHTING_PRESETS.ForestClearing,
	Kimimaro_Z4 = LIGHTING_PRESETS.BoneCanopy,
	Kimimaro_Z5 = LIGHTING_PRESETS.BoneCanopy,
} :: { [string]: ZoneLightingProfile }

-- Límites del Terrain del bosque para limpieza segura por bloques
KimimaroLayout.TerrainBounds = {
	MinX = -300,
	MaxX = 300,
	MinY = -28,
	MaxY = 80,
	MinF = -180,
	MaxF = 980,
}

-- Convierte coordenadas locales (x derecha, y arriba, f avance) a posición mundial
function KimimaroLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

-- Convierte coordenadas locales + rotación yaw en grados a CFrame mundial
function KimimaroLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = KimimaroLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return KimimaroLayout
