--!strict
-- Índice tipado de poses R15 para BC_WindSpirit (forma base y forma alterna Inmersión Espiritual).
-- Separado en dos módulos para mantenerse holgadamente bajo el límite de tamaño por ModuleScript de Roblox.

export type PoseFrame = { [string]: CFrame }

export type ClipDef = {
	Duration: number,
	Looped: boolean,
	Frames: { PoseFrame },
}

export type RigClipSet = { [string]: ClipDef }

local WindSpiritPoses: { Base: RigClipSet, Alt: RigClipSet } = {
	Base = require(script.Parent:WaitForChild("WindSpiritPosesBase")) :: RigClipSet,
	Alt = require(script.Parent:WaitForChild("WindSpiritPosesAlt")) :: RigClipSet,
}

return WindSpiritPoses
