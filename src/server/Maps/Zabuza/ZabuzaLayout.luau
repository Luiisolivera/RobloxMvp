--!strict
-- Datos puros de diseño, plantillas de escenarios, coordenadas, paleta y perfiles de iluminación
-- para el escenario NO LINEAL de Zabuza (Gran Puente de la Tierra de las Olas),
-- basado en ZABUZA1.jpg, ZABUSA2.jpg y ZABUSA3.jpg.
--
-- Estructura no lineal estilo Hades:
--   * 7 antesalas (pasos 1..7) antes del minijefe Zabuza (cámara 8).
--   * En cada antesala (1..6) aparecen aleatoriamente 1, 2 o 3 puertas con carteles
--     que indican qué habilidad específica sube +1 nivel al cruzarla y el escenario destino.
--   * La antesala 7 siempre abre 1 puerta hacia el Altar de la Niebla (Zabuza, cámara 8).
--   * Hay 6 escenarios de combate distintos + 4 cámaras de evento VACÍAS (Mercader, Aliado,
--     Santuario, Almacén/Evento) + 1 arena final de minijefe Zabuza.
--   * Cada cámara se instancia dinámicamente sobre Origin al elegir su puerta.
--
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

export type ChamberCategory = "Combat" | "Event" | "Boss"
export type EventKind = "Merchant" | "HelperNPC" | "Shrine" | "CustomEvent"
export type ZoneShape = "Rect" | "Circle"
export type GateStyle = "Combat" | "Event" | "BossZabuza"

export type VisualPreset =
	"Combat_MuelleBastion"
	| "Combat_AndamiosAlameda"
	| "Combat_PatioCarga"
	| "Combat_RotondaPilares"
	| "Combat_RuinaQuebrada"
	| "Combat_EsclusaTorii"
	| "Event_Mercader"
	| "Event_RefugioAliado"
	| "Event_SantuarioNiebla"
	| "Event_AlmacenReliquias"
	| "Boss_ZabuzaAltar"

export type DoorBayDef = {
	Index: number, -- 1 = Izquierda (-X), 2 = Frente (+F), 3 = Derecha (+X)
	X: number,
	F: number,
	YawDeg: number,
	Width: number,
	Side: ("Left" | "Front" | "Right")?,
	ElevatedY: number?, -- Desplazamiento vertical opcional para puertas en escalón
}

export type DoorOffer = {
	DoorIndex: number, -- Índice de bahía física (1..3)
	Slot: Types.UpgradableSlot, -- Habilidad que sube +1 nivel al cruzar esta puerta
	Title: string, -- Ej: "Habilidad 2: Rasengan"
	SubTitle: string, -- Ej: "+1 Nivel al pasar esta puerta"
	TargetTemplateId: string, -- Plantilla destino aleatoria
	TargetCategory: ChamberCategory,
	TargetDisplayName: string,
	EventKind: EventKind?,
	AccentColor: Color3,
}

export type SpawnPointDef = {
	X: number,
	F: number,
}

export type ZoneDef = {
	Id: string,
	DisplayName: string,
	ShortName: string,
	Category: ChamberCategory,
	EventKind: EventKind?,
	Shape: ZoneShape,
	MinX: number,
	MaxX: number,
	MinF: number,
	MaxF: number,
	CenterX: number,
	CenterF: number,
	Radius: number?,
	EntryF: number,
	EntryWidth: number?,
	VisualPreset: VisualPreset,
	LightingPreset: string,
	DoorBays: { DoorBayDef },
	EnemySpawns: { SpawnPointDef },
	EventSpot: SpawnPointDef?,
	EventDescription: string?,
}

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

local ZabuzaLayout = {}

-- Origen desplazado lejos de DemoMap (0,0,0) y NarutoStage/Pain (2000,0,0)
ZabuzaLayout.DEFAULT_ORIGIN = Vector3.new(4000, 0, 0)

-- Nivel de la superficie del mar y de la cubierta transitable del puente
ZabuzaLayout.WATER_Y = -2
ZabuzaLayout.DECK_Y = 8
ZabuzaLayout.BOSS_DAIS_HEIGHT = 2.2

-- Semilla determinista para los props procedurales
ZabuzaLayout.SEED = 2031

-- Desactivado en Zabuza: usa arquitectura y props procedurales nativos sin mallas de Hunyuan
ZabuzaLayout.USE_HUNYUAN_MESHES = false

-- Estructura de progresión: 7 antesalas + Cámara 8 (Minijefe Zabuza)
ZabuzaLayout.TOTAL_ANTECHAMBERS = 7
ZabuzaLayout.TOTAL_CHAMBERS = 8
ZabuzaLayout.BOSS_ROUND = 8
ZabuzaLayout.BOSS_TEMPLATE_ID = "Boss_ZabuzaAltar"
ZabuzaLayout.DEFAULT_START_TEMPLATE_ID = "Combat_MuelleBastion"

-- Paleta fría y brumosa inspirada en ZABUZA1–3.jpg (con acentos cálidos para refugios/mercader)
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
	MossStone = Color3.fromRGB(104, 126, 108),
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
	LanternWarm = Color3.fromRGB(255, 214, 138),
	CampfireGlow = Color3.fromRGB(255, 168, 76),
	BrazierCyan = Color3.fromRGB(112, 222, 240),
	EventGold = Color3.fromRGB(255, 206, 98),
	-- Colores distintivos para los carteles y sellos según la habilidad que mejora la puerta
	SlotPassive = Color3.fromRGB(76, 232, 184),
	SlotSkill1 = Color3.fromRGB(88, 200, 255),
	SlotSkill2 = Color3.fromRGB(255, 184, 69),
	SlotUltimate = Color3.fromRGB(210, 110, 255),
	-- Tokens pantanosos (niebla densa, agua oscura, madera vieja y piedra con musgo)
	SwampWater = Color3.fromRGB(26, 46, 44),
	SwampMud = Color3.fromRGB(64, 54, 42),
	SwampRock = Color3.fromRGB(78, 84, 76),
	SwampMoss = Color3.fromRGB(72, 102, 64),
	SwampMossLight = Color3.fromRGB(92, 120, 78),
	SwampDockDeck = Color3.fromRGB(158, 150, 134), -- Madera/muelle claro blanqueado para contrastar con tablones trampa oscuros
	SwampDockPlank = Color3.fromRGB(148, 138, 118),
	SwampWoodOld = Color3.fromRGB(96, 82, 64),
	SwampWoodDark = Color3.fromRGB(64, 54, 42),
	SwampStoneMossy = Color3.fromRGB(114, 120, 110),
	SwampDoorWarm = Color3.fromRGB(255, 192, 104),
	SwampBossBlue = Color3.fromRGB(82, 198, 255),
	-- 3 tonos grisáceos de tablones (WoodPlanks) más claros que los tablones trampa oscuros
	SwampPlankLight = Color3.fromRGB(170, 173, 168),
	SwampPlankMid = Color3.fromRGB(150, 154, 150),
	SwampPlankDark = Color3.fromRGB(132, 137, 134),
	-- Charcos, almacenes portuarios viejos, roca musgosa y sogas
	SwampPuddle = Color3.fromRGB(46, 64, 72),
	SwampWarehouseWall = Color3.fromRGB(84, 76, 68),
	SwampWarehouseTrim = Color3.fromRGB(58, 52, 46),
	SwampWarehouseRoof = Color3.fromRGB(64, 70, 74),
	SwampCliffRock = Color3.fromRGB(76, 84, 82),
	SwampCliffDark = Color3.fromRGB(56, 62, 62),
	SwampRope = Color3.fromRGB(146, 130, 96),
	-- Paleta de Cañaveral de Bambú (Sala 2): pasarelas verdosas claras y jade frío
	BambooPlankLight = Color3.fromRGB(154, 170, 152),
	BambooPlankMid = Color3.fromRGB(134, 154, 136),
	BambooPlankDark = Color3.fromRGB(116, 138, 122),
	BambooStalkLight = Color3.fromRGB(108, 148, 88),
	BambooStalkDark = Color3.fromRGB(72, 108, 64),
	BambooLeaf = Color3.fromRGB(88, 134, 76),
	BambooCliffRock = Color3.fromRGB(66, 84, 78),
	BambooCliffDark = Color3.fromRGB(48, 62, 58),
	-- Paleta de Aldea Inundada (Combat_PatioCarga): madera ocre húmeda y luz ámbar
	VillagePlankLight = Color3.fromRGB(168, 150, 126),
	VillagePlankMid = Color3.fromRGB(146, 128, 104),
	VillagePlankDark = Color3.fromRGB(122, 106, 86),
	VillageRoof = Color3.fromRGB(78, 64, 54),
	-- Paleta de Bosque de Árboles Muertos (Combat_RotondaPilares): pizarra azulada y esporas pálidas
	DeadwoodDeck = Color3.fromRGB(108, 120, 132),
	DeadwoodRing = Color3.fromRGB(80, 92, 104),
	DeadwoodBark = Color3.fromRGB(64, 62, 68),
	DeadwoodSpore = Color3.fromRGB(164, 214, 236),
	-- Paleta de Ruinas de Piedra (Combat_RuinaQuebrada): caliza gris y estandartes rasgados
	RuinSlabLight = Color3.fromRGB(164, 168, 168),
	RuinSlabMid = Color3.fromRGB(142, 146, 148),
	RuinSlabDark = Color3.fromRGB(118, 124, 128),
	RuinBanner = Color3.fromRGB(96, 108, 118),
	-- Paleta de Esclusa de la Cascada (Combat_EsclusaTorii): piedra húmeda cian y espuma
	SluiceSlabLight = Color3.fromRGB(132, 158, 166),
	SluiceSlabMid = Color3.fromRGB(108, 136, 146),
	SluiceSlabDark = Color3.fromRGB(86, 114, 124),
	WaterfallFoam = Color3.fromRGB(204, 240, 248),
	-- Paleta de Santuario de Velas (Event_SantuarioNiebla): piedra serena y luz dorada suave
	ShrineStoneLight = Color3.fromRGB(168, 162, 146),
	ShrineStoneMid = Color3.fromRGB(144, 138, 124),
	ShrineStoneDark = Color3.fromRGB(118, 114, 102),
	-- Paleta de Barca del Mercader (Event_Mercader): madera rojiza cálida
	MerchantWoodLight = Color3.fromRGB(158, 118, 96),
	MerchantWoodMid = Color3.fromRGB(134, 96, 78),
	MerchantWoodDark = Color3.fromRGB(108, 76, 60),
	-- Paleta de Cabaña de la Fogata (Event_RefugioAliado): cubierta acogedora
	CabinWoodDeck = Color3.fromRGB(138, 110, 82),
	-- Paleta de Almacén Hundido de Reliquias (Event_AlmacenReliquias): piedra fría y oro antiguo
	VaultStoneLight = Color3.fromRGB(134, 146, 156),
	VaultStoneMid = Color3.fromRGB(110, 122, 134),
	VaultStoneDark = Color3.fromRGB(86, 98, 110),
	RelicGold = Color3.fromRGB(246, 204, 98),
	-- Paleta de Altar de la Niebla (Boss_ZabuzaAltar): piedra mojada, hierro oscuro y luna
	BossWetStone = Color3.fromRGB(76, 88, 96),
	BossWetStoneDark = Color3.fromRGB(52, 62, 70),
	BossWetStoneInner = Color3.fromRGB(88, 100, 108),
	BossChainIron = Color3.fromRGB(42, 48, 54),
	BossMoonGlow = Color3.fromRGB(224, 238, 252),
	BossLanternDormant = Color3.fromRGB(48, 56, 66),
	BossLanternWarm = Color3.fromRGB(255, 204, 128),
	BossLanternBlue = Color3.fromRGB(82, 198, 255),
	BossLanternVictory = Color3.fromRGB(168, 238, 255),
}

-- Metadatos legibles en español por slot de habilidad
ZabuzaLayout.SlotMeta = {
	Passive = {
		Label = "Pasiva",
		KeyHint = "F",
		Color = ZabuzaLayout.Palette.SlotPassive,
	},
	Skill1 = {
		Label = "Habilidad 1",
		KeyHint = "Q",
		Color = ZabuzaLayout.Palette.SlotSkill1,
	},
	Skill2 = {
		Label = "Habilidad 2",
		KeyHint = "E",
		Color = ZabuzaLayout.Palette.SlotSkill2,
	},
	Ultimate = {
		Label = "Definitiva",
		KeyHint = "R",
		Color = ZabuzaLayout.Palette.SlotUltimate,
	},
} :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

-- Nombres lógicos de los 8 pasos del recorrido (7 antesalas + Cámara 8 = Zabuza)
ZabuzaLayout.RoundZones = {
	"Zabuza_S1",
	"Zabuza_S2",
	"Zabuza_S3",
	"Zabuza_S4",
	"Zabuza_S5",
	"Zabuza_S6",
	"Zabuza_S7",
	"Zabuza_S8",
}

-- Pools de plantillas por categoría para selección aleatoria sin repeticiones inmediatas
ZabuzaLayout.CombatTemplateIds = {
	"Combat_MuelleBastion",
	"Combat_AndamiosAlameda",
	"Combat_PatioCarga",
	"Combat_RotondaPilares",
	"Combat_RuinaQuebrada",
	"Combat_EsclusaTorii",
}

ZabuzaLayout.EventTemplateIds = {
	"Event_Mercader",
	"Event_RefugioAliado",
	"Event_SantuarioNiebla",
	"Event_AlmacenReliquias",
}

ZabuzaLayout.AllTemplateIds = {
	"Combat_MuelleBastion",
	"Combat_AndamiosAlameda",
	"Combat_PatioCarga",
	"Combat_RotondaPilares",
	"Combat_RuinaQuebrada",
	"Combat_EsclusaTorii",
	"Event_Mercader",
	"Event_RefugioAliado",
	"Event_SantuarioNiebla",
	"Event_AlmacenReliquias",
	"Boss_ZabuzaAltar",
}

-- Genera 8 puntos de spawn de enemigos en elipse segura dentro del perímetro
local function rectEnemySpawns(halfX: number, minF: number, maxF: number, insetX: number, insetF: number, count: number): { SpawnPointDef }
	local list: { SpawnPointDef } = {}
	local rx = math.max(10, halfX - insetX)
	local midF = (minF + maxF) * 0.5
	local rf = math.max(12, (maxF - minF) * 0.5 - insetF)
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + 0.35
		table.insert(list, {
			X = math.cos(ang) * rx,
			F = midF + math.sin(ang) * rf,
		})
	end
	return list
end

local function circleEnemySpawns(centerF: number, radius: number, inset: number, count: number): { SpawnPointDef }
	local list: { SpawnPointDef } = {}
	local r = math.max(12, radius - inset)
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + 0.4
		table.insert(list, {
			X = math.cos(ang) * r,
			F = centerF + math.sin(ang) * r,
		})
	end
	return list
end

-- Helper para colocar las 3 bahías repartidas entre Izquierda (-X), Frente (+F) y Derecha (+X)
local function threeSideDoorBays(
	halfW: number,
	frontF: number,
	leftF: number,
	rightF: number,
	doorW: number,
	frontElevY: number?
): { DoorBayDef }
	return {
		{ Index = 1, X = -halfW, F = leftF, YawDeg = 90, Width = doorW, Side = "Left" },
		{ Index = 2, X = 0, F = frontF, YawDeg = 0, Width = doorW, Side = "Front", ElevatedY = frontElevY },
		{ Index = 3, X = halfW, F = rightF, YawDeg = -90, Width = doorW, Side = "Right" },
	}
end

-- Catálogo de 11 escenarios distintos (6 Combate + 4 Evento vacío + 1 Arena de Minijefe Zabuza)
ZabuzaLayout.Templates = {
	--------------------------------------------------------------------
	-- ESCENARIOS DE COMBATE (6 tamaños, siluetas y estructuras distintas)
	--------------------------------------------------------------------

	-- 1. Muelle abandonado con botes rotos (118 x 104)
	Combat_MuelleBastion = {
		Id = "Combat_MuelleBastion",
		DisplayName = "Muelle Abandonado",
		ShortName = "Muelle",
		Category = "Combat",
		Shape = "Rect",
		MinX = -59,
		MaxX = 59,
		MinF = 0,
		MaxF = 104,
		CenterX = 0,
		CenterF = 52,
		EntryF = 16,
		EntryWidth = 22,
		VisualPreset = "Combat_MuelleBastion",
		LightingPreset = "BridgeOvercast",
		DoorBays = threeSideDoorBays(59, 104, 58, 56, 19),
		EnemySpawns = rectEnemySpawns(59, 0, 104, 16, 20, 8),
	},

	-- 2. Cañaveral de bambú con pasarelas verdosas y torre de andamios torcida (82 x 140)
	Combat_AndamiosAlameda = {
		Id = "Combat_AndamiosAlameda",
		DisplayName = "Cañaveral de Bambú",
		ShortName = "Cañaveral",
		Category = "Combat",
		Shape = "Rect",
		MinX = -41,
		MaxX = 41,
		MinF = 0,
		MaxF = 140,
		CenterX = 0,
		CenterF = 70,
		EntryF = 16,
		EntryWidth = 20,
		VisualPreset = "Combat_AndamiosAlameda",
		LightingPreset = "BridgeMistRising",
		DoorBays = threeSideDoorBays(41, 140, 92, 48, 16, 0.8),
		EnemySpawns = {
			{ X = -20, F = 46 }, { X = 20, F = 48 },
			{ X = -22, F = 72 }, { X = 22, F = 74 },
			{ X = -18, F = 100 }, { X = 18, F = 102 },
			{ X = 0, F = 60 }, { X = 0, F = 112 },
		},
	},

	-- 3. Aldea de pescadores inundada sobre pilotes y campanario inclinado (142 x 116)
	Combat_PatioCarga = {
		Id = "Combat_PatioCarga",
		DisplayName = "Aldea Inundada",
		ShortName = "Aldea",
		Category = "Combat",
		Shape = "Rect",
		MinX = -71,
		MaxX = 71,
		MinF = 0,
		MaxF = 116,
		CenterX = 0,
		CenterF = 58,
		EntryF = 16,
		EntryWidth = 24,
		VisualPreset = "Combat_PatioCarga",
		LightingPreset = "CargoBright",
		DoorBays = threeSideDoorBays(71, 116, 58, 74, 20),
		EnemySpawns = rectEnemySpawns(71, 0, 116, 18, 22, 10),
	},

	-- 4. Bosque de árboles muertos con raíces enormes y esporas azuladas (Radio 64)
	Combat_RotondaPilares = {
		Id = "Combat_RotondaPilares",
		DisplayName = "Bosque de Árboles Muertos",
		ShortName = "Árboles Muertos",
		Category = "Combat",
		Shape = "Circle",
		MinX = -64,
		MaxX = 64,
		MinF = 0,
		MaxF = 128,
		CenterX = 0,
		CenterF = 64,
		Radius = 64,
		EntryF = 16,
		EntryWidth = 22,
		VisualPreset = "Combat_RotondaPilares",
		LightingPreset = "RotondaSilver",
		DoorBays = {
			{ Index = 1, X = -63, F = 64, YawDeg = 90, Width = 18, Side = "Left" },
			{ Index = 2, X = 0, F = 127, YawDeg = 0, Width = 18, Side = "Front" },
			{ Index = 3, X = 63, F = 64, YawDeg = -90, Width = 18, Side = "Right" },
		},
		EnemySpawns = circleEnemySpawns(64, 64, 20, 8),
	},

	-- 5. Ruinas de piedra con losas rotas, puentes caídos y estatua partida (108 x 120)
	Combat_RuinaQuebrada = {
		Id = "Combat_RuinaQuebrada",
		DisplayName = "Ruinas de Piedra",
		ShortName = "Ruinas",
		Category = "Combat",
		Shape = "Rect",
		MinX = -54,
		MaxX = 54,
		MinF = 0,
		MaxF = 120,
		CenterX = 0,
		CenterF = 60,
		EntryF = 16,
		EntryWidth = 22,
		VisualPreset = "Combat_RuinaQuebrada",
		LightingPreset = "BridgeDenseFog",
		DoorBays = threeSideDoorBays(54, 120, 76, 40, 18),
		EnemySpawns = {
			{ X = -32, F = 42 }, { X = 28, F = 44 },
			{ X = -36, F = 68 }, { X = 34, F = 70 },
			{ X = -20, F = 94 }, { X = 20, F = 92 },
			{ X = 0, F = 58 }, { X = 0, F = 82 },
		},
	},

	-- 6. Esclusa vieja con represa de piedra, cascada y rueda giratoria (102 x 132)
	Combat_EsclusaTorii = {
		Id = "Combat_EsclusaTorii",
		DisplayName = "Esclusa de la Cascada",
		ShortName = "Esclusa",
		Category = "Combat",
		Shape = "Rect",
		MinX = -51,
		MaxX = 51,
		MinF = 0,
		MaxF = 132,
		CenterX = 0,
		CenterF = 66,
		EntryF = 16,
		EntryWidth = 22,
		VisualPreset = "Combat_EsclusaTorii",
		LightingPreset = "ToriiMystic",
		DoorBays = threeSideDoorBays(51, 132, 66, 66, 18),
		EnemySpawns = rectEnemySpawns(51, 0, 132, 15, 22, 8),
	},

	--------------------------------------------------------------------
	-- CÁMARAS DE EVENTO VACÍAS (listas para Mercader, Aliado, etc.)
	--------------------------------------------------------------------

	-- 7. Barca-tienda del Mercader con toldo y mercancía colgando (78 x 74)
	Event_Mercader = {
		Id = "Event_Mercader",
		DisplayName = "Barca del Mercader",
		ShortName = "Mercader",
		Category = "Event",
		EventKind = "Merchant",
		EventDescription = "Cámara tranquila reservada para el futuro Mercader.",
		Shape = "Rect",
		MinX = -39,
		MaxX = 39,
		MinF = 0,
		MaxF = 74,
		CenterX = 0,
		CenterF = 37,
		EntryF = 14,
		EntryWidth = 20,
		VisualPreset = "Event_Mercader",
		LightingPreset = "MerchantWarm",
		DoorBays = threeSideDoorBays(39, 74, 54, 37, 16),
		EnemySpawns = {},
		EventSpot = { X = 0, F = 40 },
	},

	-- 8. Cabaña circular con fogata, mantas y olla humeante (Radio 42)
	Event_RefugioAliado = {
		Id = "Event_RefugioAliado",
		DisplayName = "Cabaña de la Fogata",
		ShortName = "Cabaña",
		Category = "Event",
		EventKind = "HelperNPC",
		EventDescription = "Cámara tranquila reservada para un personaje que ayude.",
		Shape = "Circle",
		MinX = -42,
		MaxX = 42,
		MinF = 0,
		MaxF = 84,
		CenterX = 0,
		CenterF = 42,
		Radius = 42,
		EntryF = 13,
		EntryWidth = 18,
		VisualPreset = "Event_RefugioAliado",
		LightingPreset = "CampfireCozy",
		DoorBays = {
			{ Index = 1, X = -41, F = 42, YawDeg = 90, Width = 15, Side = "Left" },
			{ Index = 2, X = 0, F = 83, YawDeg = 0, Width = 15, Side = "Front" },
			{ Index = 3, X = 41, F = 42, YawDeg = -90, Width = 15, Side = "Right" },
		},
		EnemySpawns = {},
		EventSpot = { X = 0, F = 44 },
	},

	-- 9. Santuario con velas, faroles de piedra y campanillas (70 x 86)
	Event_SantuarioNiebla = {
		Id = "Event_SantuarioNiebla",
		DisplayName = "Santuario de Velas",
		ShortName = "Santuario",
		Category = "Event",
		EventKind = "Shrine",
		EventDescription = "Cámara tranquila reservada para un santuario o bendición.",
		Shape = "Rect",
		MinX = -35,
		MaxX = 35,
		MinF = 0,
		MaxF = 86,
		CenterX = 0,
		CenterF = 43,
		EntryF = 14,
		EntryWidth = 18,
		VisualPreset = "Event_SantuarioNiebla",
		LightingPreset = "ShrineSerene",
		DoorBays = threeSideDoorBays(35, 86, 43, 43, 15),
		EnemySpawns = {},
		EventSpot = { X = 0, F = 46 },
	},

	-- 10. Almacén medio hundido con cofres y reliquia flotante (92 x 76)
	Event_AlmacenReliquias = {
		Id = "Event_AlmacenReliquias",
		DisplayName = "Almacén Hundido de Reliquias",
		ShortName = "Reliquias",
		Category = "Event",
		EventKind = "CustomEvent",
		EventDescription = "Cámara tranquila reservada para eventos especiales o reliquias.",
		Shape = "Rect",
		MinX = -46,
		MaxX = 46,
		MinF = 0,
		MaxF = 76,
		CenterX = 0,
		CenterF = 38,
		EntryF = 14,
		EntryWidth = 20,
		VisualPreset = "Event_AlmacenReliquias",
		LightingPreset = "DepotCool",
		DoorBays = threeSideDoorBays(46, 76, 38, 38, 16),
		EnemySpawns = {},
		EventSpot = { X = 0, F = 40 },
	},

	--------------------------------------------------------------------
	-- CÁMARA 8: ARENA DEL MINIJEFE ZABUZA (con portal 3D detrás del jefe)
	--------------------------------------------------------------------
	Boss_ZabuzaAltar = {
		Id = "Boss_ZabuzaAltar",
		DisplayName = "Altar de la Niebla (Minijefe Zabuza)",
		ShortName = "Altar Zabuza",
		Category = "Boss",
		Shape = "Circle",
		MinX = -78,
		MaxX = 78,
		MinF = 0,
		MaxF = 156,
		CenterX = 0,
		CenterF = 78,
		Radius = 78,
		EntryF = 18,
		EntryWidth = 26,
		VisualPreset = "Boss_ZabuzaAltar",
		LightingPreset = "ZabuzaBossMist",
		DoorBays = {}, -- La salida es el portal 3D de Hunyuan detrás de Zabuza
		EnemySpawns = circleEnemySpawns(78, 78, 22, 4),
	},
} :: { [string]: ZoneDef }

-- Compatibilidad para consultas heredadas
ZabuzaLayout.Zones = ZabuzaLayout.Templates

-- Posiciones locales del altar de Zabuza y del portal 3D detrás de él
ZabuzaLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 78 }
ZabuzaLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 132 } -- 54 studs detrás del altar central

-- Perfiles de iluminación diferenciados por escenario
ZabuzaLayout.LightingPresets = {
	BridgeOvercast = {
		ClockTime = 17.6,
		Brightness = 1.65,
		Ambient = Color3.fromRGB(78, 88, 102),
		OutdoorAmbient = Color3.fromRGB(116, 122, 134),
		FogColor = Color3.fromRGB(134, 152, 170),
		AtmosphereDensity = 0.30, -- Referencia; el servidor no aplica Atmosphere.Density (solo cliente)
		AtmosphereHaze = 2.1,
		CloudCover = 0.78,
	},
	BridgeMistRising = {
		ClockTime = 17.2,
		Brightness = 1.62,
		Ambient = Color3.fromRGB(68, 92, 86),
		OutdoorAmbient = Color3.fromRGB(102, 132, 120),
		FogColor = Color3.fromRGB(122, 158, 146),
		AtmosphereDensity = 0.29, -- Referencia; el servidor no aplica Atmosphere.Density (solo cliente)
		AtmosphereHaze = 2.05,
		CloudCover = 0.76,
	},
	CargoBright = {
		ClockTime = 16.9,
		Brightness = 1.72,
		Ambient = Color3.fromRGB(108, 92, 72),
		OutdoorAmbient = Color3.fromRGB(148, 126, 98),
		FogColor = Color3.fromRGB(168, 146, 118),
		AtmosphereDensity = 0.30, -- Referencia; solo cliente
		AtmosphereHaze = 1.95,
		CloudCover = 0.72,
	},
	RotondaSilver = {
		ClockTime = 18.0,
		Brightness = 1.52,
		Ambient = Color3.fromRGB(68, 86, 112),
		OutdoorAmbient = Color3.fromRGB(98, 124, 154),
		FogColor = Color3.fromRGB(118, 146, 178),
		AtmosphereDensity = 0.30, -- Referencia; solo cliente
		AtmosphereHaze = 2.15,
		CloudCover = 0.80,
	},
	BridgeDenseFog = {
		ClockTime = 16.3,
		Brightness = 1.66,
		Ambient = Color3.fromRGB(88, 94, 100),
		OutdoorAmbient = Color3.fromRGB(122, 128, 134),
		FogColor = Color3.fromRGB(146, 152, 158),
		AtmosphereDensity = 0.30, -- Referencia; solo cliente
		AtmosphereHaze = 2.2,
		CloudCover = 0.82,
	},
	ToriiMystic = {
		ClockTime = 17.0,
		Brightness = 1.68,
		Ambient = Color3.fromRGB(66, 102, 114),
		OutdoorAmbient = Color3.fromRGB(98, 142, 156),
		FogColor = Color3.fromRGB(118, 166, 180),
		AtmosphereDensity = 0.30, -- Referencia; solo cliente
		AtmosphereHaze = 2.0,
		CloudCover = 0.74,
	},
	MerchantWarm = {
		ClockTime = 17.7,
		Brightness = 1.68,
		Ambient = Color3.fromRGB(112, 78, 72),
		OutdoorAmbient = Color3.fromRGB(146, 106, 96),
		FogColor = Color3.fromRGB(168, 128, 118),
		AtmosphereDensity = 0.30, -- Referencia; solo cliente
		AtmosphereHaze = 1.85,
		CloudCover = 0.68,
	},
	CampfireCozy = {
		ClockTime = 17.9,
		Brightness = 1.56,
		Ambient = Color3.fromRGB(118, 94, 72),
		OutdoorAmbient = Color3.fromRGB(148, 122, 96),
		FogColor = Color3.fromRGB(164, 142, 120),
		AtmosphereDensity = 0.30, -- Referencia; solo cliente
		AtmosphereHaze = 1.9,
		CloudCover = 0.70,
	},
	ShrineSerene = {
		ClockTime = 16.2,
		Brightness = 1.82,
		Ambient = Color3.fromRGB(124, 112, 86),
		OutdoorAmbient = Color3.fromRGB(162, 148, 116),
		FogColor = Color3.fromRGB(186, 174, 144),
		AtmosphereDensity = 0.30, -- Referencia; solo cliente
		AtmosphereHaze = 1.75,
		CloudCover = 0.58,
	},
	DepotCool = {
		ClockTime = 16.6,
		Brightness = 1.62,
		Ambient = Color3.fromRGB(78, 92, 108),
		OutdoorAmbient = Color3.fromRGB(112, 128, 146),
		FogColor = Color3.fromRGB(134, 152, 170),
		AtmosphereDensity = 0.30, -- Referencia; solo cliente
		AtmosphereHaze = 2.0,
		CloudCover = 0.76,
	},
	ZabuzaBossMist = {
		ClockTime = 19.4,
		Brightness = 1.50,
		Ambient = Color3.fromRGB(78, 96, 118),
		OutdoorAmbient = Color3.fromRGB(108, 128, 152),
		FogColor = Color3.fromRGB(118, 146, 174),
		AtmosphereDensity = 0.54, -- Referencia; solo cliente
		AtmosphereHaze = 2.6,
		CloudCover = 0.72,
	},
} :: { [string]: ZoneLightingProfile }

-- Límites del Terrain (mar continuo y costa lejana) alrededor de Origin
ZabuzaLayout.TerrainBounds = {
	MinX = -460,
	MaxX = 460,
	MinY = -36,
	MaxY = 110,
	MinF = -240,
	MaxF = 440,
}

-- Elige aleatoriamente qué lados/bahías (1=Izquierda, 2=Frente, 3=Derecha) se activan para 1, 2 o 3 puertas
function ZabuzaLayout.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	local pool = { 1, 2, 3 }
	for i = #pool, 2, -1 do
		local j = if rng then rng:NextInteger(1, i) else math.random(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local count = math.clamp(doorCount, 1, 3)
	local picked: { number } = {}
	for i = 1, count do
		table.insert(picked, pool[i])
	end
	table.sort(picked)
	return picked
end

-- Decide aleatoriamente cuántas puertas aparecen en la antesala actual (1, 2 o 3).
-- En la antesala 7 (última antes de Zabuza) siempre aparece 1 puerta hacia el minijefe.
function ZabuzaLayout.RollDoorCount(stepNumber: number, rng: Random?): number
	if stepNumber >= ZabuzaLayout.TOTAL_ANTECHAMBERS then
		return 1
	end
	if rng then
		return rng:NextInteger(1, 3)
	end
	return math.random(1, 3)
end

-- Selecciona una plantilla aleatoria de una categoría evitando repetir las recién visitadas
function ZabuzaLayout.PickTemplateId(category: ChamberCategory, visited: { [string]: boolean }?, rng: Random?): string
	if category == "Boss" then
		return ZabuzaLayout.BOSS_TEMPLATE_ID
	end
	local pool = if category == "Event" then ZabuzaLayout.EventTemplateIds else ZabuzaLayout.CombatTemplateIds
	local fresh: { string } = {}
	if visited then
		for _, id in ipairs(pool) do
			if not visited[id] then
				table.insert(fresh, id)
			end
		end
	end
	local candidates = if #fresh > 0 then fresh else pool
	local idx = if rng then rng:NextInteger(1, #candidates) else math.random(1, #candidates)
	return candidates[idx]
end

-- Elige la primera cámara al iniciar el recorrido de Zabuza
function ZabuzaLayout.PickInitialTemplateId(rng: Random?): string
	return ZabuzaLayout.PickTemplateId("Combat", nil, rng)
end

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
