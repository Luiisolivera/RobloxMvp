--!strict
-- Controlador desacoplado de entradas de jugador (MVP: PC Teclado + Mouse; preparado para Móvil y Consola en fases futuras).
-- Mapea Skill1, Skill2, Ultimate y Acción de Ítem Activo / Dash (ej. Equipo de Maniobras 3D).
-- Propietario sugerido: Rol 2 (Combate/Inputs) en coordinación con Rol 4 (Botones táctiles futuros).

local InputController = {}

export type CombatAction = "PrimarySkill" | "SecondarySkill" | "UltimateSkill" | "ItemDash"

-- Mapa estándar de teclas en PC para el MVP
InputController.PCKeybinds = {
	Skill1 = Enum.KeyCode.Q,
	Skill2 = Enum.KeyCode.E,
	Ultimate = Enum.KeyCode.R,
	ItemDash = Enum.KeyCode.LeftShift,
}

-- Convierte un InputObject de PC en una acción lógica independiente del dispositivo
function InputController.ResolvePCAction(input: InputObject): CombatAction?
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == InputController.PCKeybinds.Skill1 then
		return "PrimarySkill"
	elseif input.KeyCode == InputController.PCKeybinds.Skill2 then
		return "SecondarySkill"
	elseif input.KeyCode == InputController.PCKeybinds.Ultimate then
		return "UltimateSkill"
	elseif input.KeyCode == InputController.PCKeybinds.ItemDash then
		return "ItemDash"
	end
	return nil
end

return InputController
