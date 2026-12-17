--!strict
-- Controlador modular de efectos visuales (VFX) en cliente para habilidades por universo,
-- estelas de Dash (ej. gas del Equipo de Maniobras 3D) e indicadores de telegrafía de jefes.
-- Propietario sugerido: Rol 4 (Especialista de UI, Cámara, VFX, Animaciones y Audio).

local TweenService = game:GetService("TweenService")

local VFXController = {}

-- Genera una estela rápida de viento/gas al ejecutar un Dash de movilidad
function VFXController.SpawnDashTrail(origin: Vector3, direction: Vector3, distance: number)
	local trail = Instance.new("Part")
	trail.Name = "DashGasTrailVFX"
	trail.Anchored = true
	trail.CanCollide = false
	trail.Material = Enum.Material.Neon
	trail.Color = Color3.fromRGB(215, 240, 255)
	trail.Transparency = 0.35
	trail.Size = Vector3.new(1.8, 1.2, distance)
	trail.CFrame = CFrame.lookAt(origin + direction * (distance * 0.5), origin + direction * distance)
	trail.Parent = workspace

	local tween = TweenService:Create(
		trail,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1, Size = Vector3.new(0.4, 0.4, distance) }
	)
	tween:Play()
	tween.Completed:Connect(function()
		trail:Destroy()
	end)
end

return VFXController
