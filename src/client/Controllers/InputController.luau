--!strict
-- Controlador desacoplado de entradas de jugador (MVP: PC Teclado + Mouse; preparado para Móvil y Consola post-MVP).
-- Resuelve tanto lanzamientos (Click / Q / E / R / LeftShift) como subidas de rango estilo Dota (Ctrl + Q/E/R/F)
-- y calcula el punto de apuntado sobre el plano horizontal del jugador.
-- Propietario: Rol 2 (Combate/Inputs) en coordinación con Rol 4 (UI/Botones táctiles futuros).

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local InputController = {}

export type CastAction = Types.CastSlot | "ItemDash"

export type ResolvedInput =
	{ Kind: "Cast", Slot: CastAction }
	| { Kind: "RankUp", Slot: Types.UpgradableSlot }

-- Mapa estándar de teclas en PC
InputController.PCKeybinds = {
	Skill1 = Enum.KeyCode.Q,
	Skill2 = Enum.KeyCode.E,
	Ultimate = Enum.KeyCode.R,
	PassiveRankUp = Enum.KeyCode.F,
	ItemDash = Enum.KeyCode.LeftShift,
}

function InputController.IsRankUpModifierDown(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
		or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
end

-- Convierte un InputObject de PC en una intención lógica independiente del dispositivo
function InputController.ResolvePCInput(input: InputObject): ResolvedInput?
	if InputController.IsRankUpModifierDown() then
		if input.KeyCode == InputController.PCKeybinds.Skill1 then
			return { Kind = "RankUp", Slot = "Skill1" }
		elseif input.KeyCode == InputController.PCKeybinds.Skill2 then
			return { Kind = "RankUp", Slot = "Skill2" }
		elseif input.KeyCode == InputController.PCKeybinds.Ultimate then
			return { Kind = "RankUp", Slot = "Ultimate" }
		elseif input.KeyCode == InputController.PCKeybinds.PassiveRankUp then
			return { Kind = "RankUp", Slot = "Passive" }
		end
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		return { Kind = "Cast", Slot = "BasicAttack" }
	elseif input.KeyCode == InputController.PCKeybinds.Skill1 then
		return { Kind = "Cast", Slot = "Skill1" }
	elseif input.KeyCode == InputController.PCKeybinds.Skill2 then
		return { Kind = "Cast", Slot = "Skill2" }
	elseif input.KeyCode == InputController.PCKeybinds.Ultimate then
		return { Kind = "Cast", Slot = "Ultimate" }
	elseif input.KeyCode == InputController.PCKeybinds.PassiveRankUp then
		return { Kind = "Cast", Slot = "Passive" }
	elseif input.KeyCode == InputController.PCKeybinds.ItemDash then
		return { Kind = "Cast", Slot = "ItemDash" }
	end

	return nil
end

-- Proyecta el cursor sobre el plano horizontal a la altura `planeY` (por defecto la del HumanoidRootPart)
function InputController.GetGroundAimPoint(root: BasePart, planeY: number?): Vector3
	local cam = workspace.CurrentCamera
	local targetY = planeY or root.Position.Y
	if cam then
		local mousePos = UserInputService:GetMouseLocation()
		local unitRay = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
		if math.abs(unitRay.Direction.Y) > 0.001 then
			local t = (targetY - unitRay.Origin.Y) / unitRay.Direction.Y
			if t > 0 and t < 600 then
				return unitRay.Origin + unitRay.Direction * t
			end
		end
	end
	return root.Position + root.CFrame.LookVector * 20
end

return InputController
