--!strict
-- Catálogo compartido de animaciones base reutilizables para Minibosses (Paso 1).
-- Separa explícitamente la locomoción, movilidad y estados comunes de los
-- ataques firma exclusivos (Paso 2), que se definen por personaje aparte.

export type MotionCategory = "Locomotion" | "Mobility" | "State"

export type MotionMarker = {
	Frame: number,
	Name: string,
}

export type BaseClipDef = {
	Category: MotionCategory,
	Priority: Enum.AnimationPriority,
	Looped: boolean,
	Frames: number,
	DurationSeconds: number,
	Markers: { MotionMarker },
	Description: string,
	FileName: string,
}

export type ArchetypeProfileDef = {
	Name: string,
	SpeedScale: number,
	LeanBias: number,
	CrouchBias: number,
	ArmSpread: number,
	Aggression: number,
}

export type CharacterBaseBinding = {
	ModelSource: string,
	Profile: string,
	RigBones: number,
	FxAnchors: { string },
	AnimationIds: { [string]: string },
	-- Reservado exclusivamente para el Paso 2 (ataques fieles al anime).
	SignatureAttacks: { [string]: string },
}

local FPS = 30

local BaseLibrary: { [string]: BaseClipDef } = {
	Idle_Combat = {
		Category = "Locomotion",
		Priority = Enum.AnimationPriority.Idle,
		Looped = true,
		Frames = 97,
		DurationSeconds = 3.2,
		Markers = {},
		Description = "Guardia bestial asimétrica con respiración marcada y acecho.",
		FileName = "Idle_Combat.fbx",
	},
	Walk_Stalk = {
		Category = "Locomotion",
		Priority = Enum.AnimationPriority.Movement,
		Looped = true,
		Frames = 41,
		DurationSeconds = 1.3333,
		Markers = {
			{ Frame = 1, Name = "StepL" },
			{ Frame = 21, Name = "StepR" },
		},
		Description = "Acecho pesado con contra-rotación de hombros y guardia activa.",
		FileName = "Walk_Stalk.fbx",
	},
	Run_Predator = {
		Category = "Locomotion",
		Priority = Enum.AnimationPriority.Movement,
		Looped = true,
		Frames = 25,
		DurationSeconds = 0.8,
		Markers = {
			{ Frame = 1, Name = "StepL" },
			{ Frame = 13, Name = "StepR" },
		},
		Description = "Carrera depredadora inclinada hacia delante con fase corta de vuelo.",
		FileName = "Run_Predator.fbx",
	},
	Strafe_Left = {
		Category = "Locomotion",
		Priority = Enum.AnimationPriority.Movement,
		Looped = true,
		Frames = 31,
		DurationSeconds = 1.0,
		Markers = {
			{ Frame = 1, Name = "StepL" },
			{ Frame = 16, Name = "StepR" },
		},
		Description = "Desplazamiento lateral izquierdo rodeando al jugador sin bajar la guardia.",
		FileName = "Strafe_Left.fbx",
	},
	Strafe_Right = {
		Category = "Locomotion",
		Priority = Enum.AnimationPriority.Movement,
		Looped = true,
		Frames = 31,
		DurationSeconds = 1.0,
		Markers = {
			{ Frame = 1, Name = "StepR" },
			{ Frame = 16, Name = "StepL" },
		},
		Description = "Desplazamiento lateral derecho simétrico manteniendo frente y guardia.",
		FileName = "Strafe_Right.fbx",
	},
	Dash_Burst = {
		Category = "Mobility",
		Priority = Enum.AnimationPriority.Action,
		Looped = false,
		Frames = 31,
		DurationSeconds = 1.0,
		Markers = {
			{ Frame = 3, Name = "Anticipate" },
			{ Frame = 7, Name = "Burst" },
			{ Frame = 19, Name = "Brake" },
		},
		Description = "Impulso explosivo frontal (no ataque) para cerrar distancia.",
		FileName = "Dash_Burst.fbx",
	},
	Backstep_Evade = {
		Category = "Mobility",
		Priority = Enum.AnimationPriority.Action,
		Looped = false,
		Frames = 27,
		DurationSeconds = 0.8667,
		Markers = {
			{ Frame = 5, Name = "Leap" },
			{ Frame = 17, Name = "Land" },
		},
		Description = "Salto táctico hacia atrás en guardia defensiva.",
		FileName = "Backstep_Evade.fbx",
	},
	Turn_Left = {
		Category = "Mobility",
		Priority = Enum.AnimationPriority.Movement,
		Looped = false,
		Frames = 19,
		DurationSeconds = 0.6,
		Markers = {
			{ Frame = 6, Name = "Pivot" },
			{ Frame = 13, Name = "Plant" },
		},
		Description = "Giro de combate 90 grados a la izquierda con cambio de peso.",
		FileName = "Turn_Left.fbx",
	},
	Turn_Right = {
		Category = "Mobility",
		Priority = Enum.AnimationPriority.Movement,
		Looped = false,
		Frames = 19,
		DurationSeconds = 0.6,
		Markers = {
			{ Frame = 6, Name = "Pivot" },
			{ Frame = 13, Name = "Plant" },
		},
		Description = "Giro de combate 90 grados a la derecha con cambio de peso.",
		FileName = "Turn_Right.fbx",
	},
	Hit_PoiseFlinch = {
		Category = "State",
		Priority = Enum.AnimationPriority.Action2,
		Looped = false,
		Frames = 23,
		DurationSeconds = 0.7333,
		Markers = {
			{ Frame = 4, Name = "Impact" },
			{ Frame = 14, Name = "Recover" },
		},
		Description = "Estremecimiento seco con aplomo/armadura sin perder la base.",
		FileName = "Hit_PoiseFlinch.fbx",
	},
	Stagger_Knee = {
		Category = "State",
		Priority = Enum.AnimationPriority.Action3,
		Looped = false,
		Frames = 69,
		DurationSeconds = 2.2667,
		Markers = {
			{ Frame = 16, Name = "KneeDrop" },
			{ Frame = 20, Name = "Vulnerable" },
			{ Frame = 50, Name = "RecoverStart" },
		},
		Description = "Caída sobre rodilla derecha en estado vulnerable con respiración pesada.",
		FileName = "Stagger_Knee.fbx",
	},
	Roar_Enrage = {
		Category = "State",
		Priority = Enum.AnimationPriority.Action3,
		Looped = false,
		Frames = 55,
		DurationSeconds = 1.8,
		Markers = {
			{ Frame = 8, Name = "Inhale" },
			{ Frame = 18, Name = "RoarPeak" },
			{ Frame = 42, Name = "Settle" },
		},
		Description = "Rugido de fase/aggro abriendo pecho y brazos (no ataque).",
		FileName = "Roar_Enrage.fbx",
	},
	Death_Collapse = {
		Category = "State",
		Priority = Enum.AnimationPriority.Action4,
		Looped = false,
		Frames = 73,
		DurationSeconds = 2.4,
		Markers = {
			{ Frame = 22, Name = "Kneel" },
			{ Frame = 46, Name = "GroundImpact" },
			{ Frame = 60, Name = "Rest" },
		},
		Description = "Derrota con peso: cae de rodillas y se desploma hacia delante.",
		FileName = "Death_Collapse.fbx",
	},
}

-- Perfiles paramétricos para reutilizar el mismo lenguaje base con otros minibosses.
local Profiles: { [string]: ArchetypeProfileDef } = {
	BeastBrawler = {
		Name = "beast_brawler",
		SpeedScale = 1.0,
		LeanBias = 2.0,
		CrouchBias = 3.0,
		ArmSpread = 2.0,
		Aggression = 1.15,
	},
	HeavyJuggernaut = {
		Name = "heavy_juggernaut",
		SpeedScale = 0.82,
		LeanBias = 1.0,
		CrouchBias = 2.0,
		ArmSpread = 5.0,
		Aggression = 0.9,
	},
	AgileStalker = {
		Name = "agile_stalker",
		SpeedScale = 1.18,
		LeanBias = 4.0,
		CrouchBias = 6.0,
		ArmSpread = -3.0,
		Aggression = 1.25,
	},
}

-- Vinculación por personaje. Los AnimationIds se rellenan tras subir los FBX en Roblox Studio.
local Characters: { [string]: CharacterBaseBinding } = {
	Vetto = {
		ModelSource = "art/Personajes/Vetto/MovimientosBase/Vetto_MovimientosBase.fbx",
		Profile = "BeastBrawler",
		RigBones = 22,
		FxAnchors = { "FX_Fist.L", "FX_Fist.R", "FX_Foot.L", "FX_Foot.R", "FX_Torso" },
		AnimationIds = {
			Idle_Combat = "rbxassetid://113852841647324",
			Walk_Stalk = "rbxassetid://101362544661961",
			Run_Predator = "rbxassetid://115820891753182",
			Strafe_Left = "rbxassetid://123862705760308",
			Strafe_Right = "rbxassetid://129371203371136",
			Dash_Burst = "rbxassetid://84052430136288",
			Backstep_Evade = "rbxassetid://116589826232041",
			Turn_Left = "rbxassetid://116600646420359",
			Turn_Right = "rbxassetid://134330371767047",
			Hit_PoiseFlinch = "rbxassetid://126352422684050",
			Stagger_Knee = "rbxassetid://73299826610824",
			Roar_Enrage = "rbxassetid://86676913925937",
			Death_Collapse = "rbxassetid://92563850103427",
		},
		-- Vacío a propósito: los ataques fieles al anime se diseñan y animan en el Paso 2.
		SignatureAttacks = {},
	},
}

local MinibossBaseMotionConfig = {
	Fps = FPS,
	BaseLibrary = BaseLibrary,
	Profiles = Profiles,
	Characters = Characters,
}

return MinibossBaseMotionConfig
