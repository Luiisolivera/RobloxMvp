--!strict
-- Servicio de Misiones Secundarias dentro de los pisos procedurales (ej. Caza de Élites,
-- Sello Dimensional o Contrarreloj) para otorgar Oro o Fragmentos adicionales al equipo.
-- Propietario sugerido: Rol 3 (Ingeniero de Mundos Procedurales, IA de Enemigos y Jefes).

local MissionService = {}

export type SideMissionType = "EliminateElites" | "SpeedClear" | "ProtectRiftSeal"

export type ActiveSideMission = {
	MissionType: SideMissionType,
	Title: string,
	Description: string,
	TargetProgress: number,
	CurrentProgress: number,
	Completed: boolean,
	Failed: boolean,
	RewardGold: number,
	RewardFragments: number,
}

-- Genera una misión secundaria opcional para rondas intermedias (que no sean de Jefe)
function MissionService.TryRollMissionForRound(roundNum: number, isBossRound: boolean): ActiveSideMission?
	if isBossRound or roundNum <= 1 then
		return nil
	end

	-- 50% de probabilidad de evento/misión secundaria en pisos normales
	if math.random() > 0.5 then
		return nil
	end

	local roll = math.random(1, 2)
	if roll == 1 then
		return {
			MissionType = "SpeedClear",
			Title = "Colapso Inminente",
			Description = "Limpia la sala en menos de 45 segundos para estabilizar la grieta.",
			TargetProgress = 45,
			CurrentProgress = 0,
			Completed = false,
			Failed = false,
			RewardGold = 45,
			RewardFragments = 10,
		}
	else
		return {
			MissionType = "EliminateElites",
			Title = "Anomalía de Élite",
			Description = "Derrota a los enemigos de élite que custodian este piso.",
			TargetProgress = 2,
			CurrentProgress = 0,
			Completed = false,
			Failed = false,
			RewardGold = 55,
			RewardFragments = 12,
		}
	end
end

return MissionService
