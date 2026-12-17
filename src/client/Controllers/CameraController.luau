--!strict
-- Controlador modular de la cámara cenital isométrica 2.5D (referencia Hades / Soul Knight).
-- Propietario sugerido: Rol 4 (Especialista de UI, Cámara, VFX, Animaciones y Audio).

local CameraController = {}

CameraController.DefaultOffset = Vector3.new(42, 58, 42)
CameraController.DefaultFieldOfView = 32
CameraController.Smoothness = 10

local shakeIntensity = 0

-- Aplica una sacudida breve de cámara para impactos de habilidades definitivas o jefes
function CameraController.TriggerScreenShake(intensity: number, durationSeconds: number)
	shakeIntensity = math.max(shakeIntensity, intensity)
	task.delay(durationSeconds, function()
		shakeIntensity = 0
	end)
end

function CameraController.ComputeCameraCFrame(focusPosition: Vector3): CFrame
	local jitter = Vector3.zero
	if shakeIntensity > 0 then
		jitter = Vector3.new(
			(math.random() - 0.5) * 2 * shakeIntensity,
			(math.random() - 0.5) * 2 * shakeIntensity,
			(math.random() - 0.5) * 2 * shakeIntensity
		)
	end
	local finalFocus = focusPosition + jitter
	return CFrame.lookAt(finalFocus + CameraController.DefaultOffset, finalFocus)
end

return CameraController
