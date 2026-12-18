--!strict
-- Datos puros de diseño, coordenadas, paletas y definiciones de zonas del escenario base Naruto.
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

export type ZoneType = "Antesala" | "Corridor" | "Combat" | "Boss"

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
}

local NarutoLayout = {}

-- Origen por defecto desplazado lejos del Baseplate (0,0,0) y del DemoMap
NarutoLayout.DEFAULT_ORIGIN = Vector3.new(2000, 0, 0)

-- Altura real de la superficie del Terrain al rellenar bloques hasta Y=0 (grilla de 4 studs)
NarutoLayout.GROUND_Y = 2

-- Semilla determinista para todos los props procedurales
NarutoLayout.SEED = 2026

-- Paleta de colores inspirada en Konoha y la invasión de Pain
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
}

-- Orden secuencial de zonas y pasillos (Antesala -> 3 Arenas -> Jefe)
NarutoLayout.ZoneOrder = {
	"Naruto_Z1",
	"Naruto_C1",
	"Naruto_Z2",
	"Naruto_C2",
	"Naruto_Z3",
	"Naruto_C3",
	"Naruto_Z4",
	"Naruto_C4",
	"Naruto_Z5",
}

NarutoLayout.Zones = {
	Naruto_Z1 = {
		Id = "Naruto_Z1",
		DisplayName = "Antesala – Puerta de Konoha",
		ZoneType = "Antesala",
		Shape = "Rect",
		MinX = -65,
		MaxX = 65,
		MinF = 0,
		MaxF = 110,
		CenterX = 0,
		CenterF = 55,
		EntryWidth = nil,
		ExitWidth = 24,
	},
	Naruto_C1 = {
		Id = "Naruto_C1",
		DisplayName = "Pasillo – Calle de la Aldea",
		ZoneType = "Corridor",
		Shape = "Rect",
		MinX = -12,
		MaxX = 12,
		MinF = 110,
		MaxF = 170,
		CenterX = 0,
		CenterF = 140,
		EntryWidth = 24,
		ExitWidth = 24,
	},
	Naruto_Z2 = {
		Id = "Naruto_Z2",
		DisplayName = "Aldea Asediada",
		ZoneType = "Combat",
		Shape = "Rect",
		MinX = -75,
		MaxX = 75,
		MinF = 170,
		MaxF = 320,
		CenterX = 0,
		CenterF = 245,
		EntryWidth = 24,
		ExitWidth = 24,
	},
	Naruto_C2 = {
		Id = "Naruto_C2",
		DisplayName = "Pasillo – Avenida del Hokage",
		ZoneType = "Corridor",
		Shape = "Rect",
		MinX = -12,
		MaxX = 12,
		MinF = 320,
		MaxF = 380,
		CenterX = 0,
		CenterF = 350,
		EntryWidth = 24,
		ExitWidth = 24,
	},
	Naruto_Z3 = {
		Id = "Naruto_Z3",
		DisplayName = "Plaza del Hokage",
		ZoneType = "Combat",
		Shape = "Rect",
		MinX = -80,
		MaxX = 80,
		MinF = 380,
		MaxF = 540,
		CenterX = 0,
		CenterF = 460,
		EntryWidth = 24,
		ExitWidth = 26,
	},
	Naruto_C3 = {
		Id = "Naruto_C3",
		DisplayName = "Pasillo – Puente sobre la Grieta",
		ZoneType = "Corridor",
		Shape = "Rect",
		MinX = -13,
		MaxX = 13,
		MinF = 540,
		MaxF = 600,
		CenterX = 0,
		CenterF = 570,
		EntryWidth = 26,
		ExitWidth = 26,
	},
	Naruto_Z4 = {
		Id = "Naruto_Z4",
		DisplayName = "Campo Devastado",
		ZoneType = "Combat",
		Shape = "Rect",
		MinX = -80,
		MaxX = 80,
		MinF = 600,
		MaxF = 760,
		CenterX = 0,
		CenterF = 680,
		EntryWidth = 26,
		ExitWidth = 26,
	},
	Naruto_C4 = {
		Id = "Naruto_C4",
		DisplayName = "Pasillo – Borde del Cráter",
		ZoneType = "Corridor",
		Shape = "Rect",
		MinX = -13,
		MaxX = 13,
		MinF = 760,
		MaxF = 825,
		CenterX = 0,
		CenterF = 792.5,
		EntryWidth = 26,
		ExitWidth = 26,
	},
	Naruto_Z5 = {
		Id = "Naruto_Z5",
		DisplayName = "Cráter del Jefe",
		ZoneType = "Boss",
		Shape = "Circle",
		MinX = -95,
		MaxX = 95,
		MinF = 825,
		MaxF = 1015,
		CenterX = 0,
		CenterF = 920,
		Radius = 95,
		EntryWidth = 26,
		ExitWidth = nil,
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

-- Perfiles de iluminación por zona para la progresión visual de Konoha hasta la arena del jefe
NarutoLayout.ZoneLightingProfiles = {
	Naruto_Z1 = {
		ClockTime = 17.2,
		Brightness = 2.6,
		Ambient = Color3.fromRGB(118, 100, 82),
		OutdoorAmbient = Color3.fromRGB(158, 136, 108),
		FogColor = Color3.fromRGB(232, 194, 152),
		AtmosphereDensity = 0.28,
		CloudCover = 0.42,
	},
	Naruto_Z2 = {
		ClockTime = 16.4,
		Brightness = 2.7,
		Ambient = Color3.fromRGB(122, 108, 92),
		OutdoorAmbient = Color3.fromRGB(165, 145, 120),
		FogColor = Color3.fromRGB(235, 206, 170),
		AtmosphereDensity = 0.24,
		CloudCover = 0.36,
	},
	Naruto_Z3 = {
		ClockTime = 15.6,
		Brightness = 2.3,
		Ambient = Color3.fromRGB(88, 104, 86),
		OutdoorAmbient = Color3.fromRGB(124, 142, 114),
		FogColor = Color3.fromRGB(178, 196, 168),
		AtmosphereDensity = 0.32,
		CloudCover = 0.50,
	},
	Naruto_Z4 = {
		ClockTime = 17.6,
		Brightness = 2.4,
		Ambient = Color3.fromRGB(126, 94, 78),
		OutdoorAmbient = Color3.fromRGB(164, 120, 94),
		FogColor = Color3.fromRGB(228, 168, 126),
		AtmosphereDensity = 0.30,
		CloudCover = 0.44,
	},
	Naruto_Z5 = {
		ClockTime = 18.0,
		Brightness = 2.1,
		Ambient = Color3.fromRGB(96, 82, 92),
		OutdoorAmbient = Color3.fromRGB(132, 112, 124),
		FogColor = Color3.fromRGB(184, 152, 164),
		AtmosphereDensity = 0.36,
		CloudCover = 0.58,
	},
} :: { [string]: ZoneLightingProfile }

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
