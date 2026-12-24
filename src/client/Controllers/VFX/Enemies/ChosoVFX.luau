--!strict
-- VFX base de Choso (evita infinite yield en EnemyAttackVFX hasta sincronizar la versión completa de Aguero).
local ChosoVFX = {}

function ChosoVFX.Play(
	_effect: any,
	_pose: CFrame,
	_target: Vector3,
	_landed: boolean,
	_preview: boolean,
	_fire: boolean,
	_caster: Model?
)
	-- Placeholder ligero sin errores mientras se integra el VFX definitivo de Sangre Perforante.
end

return ChosoVFX
