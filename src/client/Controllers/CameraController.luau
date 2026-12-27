--!strict
-- Controlador modular de la cámara cenital isométrica 2.5D (referencia Hades / Soul Knight).
-- Adapta automáticamente el encuadre horizontal en celulares (pantallas estrechas/verticales y controles táctiles),
-- añade anticipación visual (look-ahead) hacia el cursor en PC o amenaza cercana en móvil y permite alternar niveles de visión.
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CameraShaker = require(ReplicatedStorage:WaitForChild("ThirdParty"):WaitForChild("CameraShaker"))

local CameraController = {}

-- Parámetros canónicos base definidos en GEMINI.md
CameraController.DefaultOffset = Vector3.new(42, 58, 42)
CameraController.DefaultFieldOfView = 32
CameraController.Smoothness = 10
CameraController.LookAheadSmoothness = 7.5

export type VisionPreset = {
	Id: string,
	Label: string,
	ZoomMultiplier: number,
}

CameraController.VisionPresets = {
	{ Id = "Standard", Label = "Visión: Estándar", ZoomMultiplier = 1.00 },
	{ Id = "Panoramic", Label = "Visión: Amplia", ZoomMultiplier = 1.18 },
	{ Id = "Tactical", Label = "Visión: Cercana", ZoomMultiplier = 0.88 },
} :: { VisionPreset }

local MIN_ZOOM = 0.84
local MAX_ZOOM = 1.32
local REFERENCE_ASPECT = 16 / 9
local MAX_SHAKE_DISTANCE = 45

local currentPresetIndex = 1
local customZoomMultiplier = 1.00
local attackZoom = 1

-- Encuadre temporal independiente de la preferencia de zoom del jugador.
function CameraController.SetAttackZoom(multiplier: number)
	attackZoom = math.clamp(multiplier, 0.95, 1.12)
end
local currentLookAhead = Vector3.zero
local lastFocusPosition: Vector3? = nil
local currentShakeOffset = CFrame.identity

local shaker = CameraShaker.new(Enum.RenderPriority.Camera.Value, function() end)

-- Actualiza la sacudida de RbxCameraShaker una vez por frame (atenúa al 50% en controles táctiles)
function CameraController.UpdateShake(dt: number, isTouchPreferred: boolean?): CFrame
	local rawOffset: CFrame = shaker:Update(dt)
	if isTouchPreferred == true then
		currentShakeOffset = CFrame.identity:Lerp(rawOffset, 0.5)
	else
		currentShakeOffset = rawOffset
	end
	return currentShakeOffset
end

-- Dispara una sacudida orgánica mediante RbxCameraShaker, con atenuación por distancia opcional
function CameraController.ShakeOnce(
	magnitude: number,
	roughness: number,
	fadeInSeconds: number?,
	fadeOutSeconds: number?,
	worldPosition: Vector3?
)
	local scaledMag = magnitude
	if worldPosition and lastFocusPosition then
		local dist = (worldPosition - lastFocusPosition).Magnitude
		if dist >= MAX_SHAKE_DISTANCE then
			return
		end
		scaledMag *= math.clamp(1 - dist / MAX_SHAKE_DISTANCE, 0, 1)
	end
	if scaledMag <= 0.01 then
		return
	end
	shaker:ShakeOnce(
		scaledMag,
		roughness,
		fadeInSeconds or 0.04,
		fadeOutSeconds or 0.25,
		Vector3.new(0.28, 0.28, 0.28),
		Vector3.new(0.32, 0.32, 0.2)
	)
end

-- Aplica una sacudida breve de cámara para impactos de habilidades definitivas o jefes (compatibilidad)
function CameraController.TriggerScreenShake(intensity: number, durationSeconds: number)
	CameraController.ShakeOnce(intensity * 1.6, 12, 0.03, math.max(0.12, durationSeconds))
end

-- Alterna entre los modos predefinidos de visión (Estándar -> Amplia -> Cercana) y devuelve la etiqueta en español
function CameraController.CycleVisionPreset(): string
	currentPresetIndex = (currentPresetIndex % #CameraController.VisionPresets) + 1
	local preset = CameraController.VisionPresets[currentPresetIndex]
	customZoomMultiplier = preset.ZoomMultiplier
	return preset.Label
end

-- Ajusta el zoom de forma continua (por ejemplo con rueda del ratón en PC) dentro de límites seguros 2.5D
function CameraController.AdjustZoom(stepDelta: number): string
	customZoomMultiplier = math.clamp(customZoomMultiplier + stepDelta, MIN_ZOOM, MAX_ZOOM)
	return CameraController.GetVisionLabel()
end

function CameraController.GetVisionLabel(): string
	for _, preset in ipairs(CameraController.VisionPresets) do
		if math.abs(customZoomMultiplier - preset.ZoomMultiplier) < 0.025 then
			return preset.Label
		end
	end
	return string.format("Visión: %d%%", math.floor(customZoomMultiplier * 100 + 0.5))
end

-- Compensa relaciones de aspecto estrechas o verticales en celulares para no recortar enemigos laterales
function CameraController.ComputeAspectMultiplier(viewportSize: Vector2, isTouchPreferred: boolean): number
	local safeY = math.max(1, viewportSize.Y)
	local aspect = viewportSize.X / safeY

	local aspectComp = 1.0
	if aspect < REFERENCE_ASPECT then
		-- En móvil vertical o pantallas 4:3 / 16:10 aleja suavemente manteniendo el ángulo isométrico exacto
		aspectComp = math.clamp(math.sqrt(REFERENCE_ASPECT / math.max(0.52, aspect)), 1.0, 1.44)
	end

	-- En pantallas táctiles damos un pequeño margen extra para que los botones laterales no tapen la arena
	local touchMargin = if isTouchPreferred then 1.07 else 1.0
	return aspectComp * touchMargin
end

-- Calcula un desplazamiento suave de anticipación (look-ahead) estilo Hades para ampliar visión útil
function CameraController.UpdateLookAhead(
	dt: number,
	originPos: Vector3,
	targetWorldPoint: Vector3?,
	isTouchPreferred: boolean
): Vector3
	local desired = Vector3.zero
	if targetWorldPoint then
		local flat = Vector3.new(targetWorldPoint.X - originPos.X, 0, targetWorldPoint.Z - originPos.Z)
		local dist = flat.Magnitude
		if dist > 1.5 then
			local maxLead = if isTouchPreferred then 3.6 else 5.6
			local leadFactor = if isTouchPreferred then 0.12 else 0.16
			local leadMag = math.min(maxLead, dist * leadFactor)
			desired = flat.Unit * leadMag
		end
	end

	local alpha = math.clamp(dt * CameraController.LookAheadSmoothness, 0, 1)
	currentLookAhead = currentLookAhead:Lerp(desired, alpha)
	return currentLookAhead
end

-- Devuelve los vectores unitarios horizontales (Derecha y Adelante en pantalla) para alinear el Minimapa 1:1
function CameraController.GetHorizontalBasis(): (Vector3, Vector3)
	local offset = CameraController.DefaultOffset
	local forwardFlat = Vector3.new(-offset.X, 0, -offset.Z)
	local forwardUnit = if forwardFlat.Magnitude > 0.001 then forwardFlat.Unit else Vector3.new(0, 0, -1)
	local rightFlat = forwardUnit:Cross(Vector3.yAxis)
	local rightUnit = if rightFlat.Magnitude > 0.001 then rightFlat.Unit else Vector3.new(1, 0, 0)
	return rightUnit, forwardUnit
end

function CameraController.ComputeCameraCFrame(
	focusPosition: Vector3,
	viewportSize: Vector2?,
	isTouchPreferred: boolean?
): CFrame
	lastFocusPosition = focusPosition

	local vp = viewportSize or Vector2.new(1920, 1080)
	local touch = isTouchPreferred == true
	local effectiveZoom = customZoomMultiplier * attackZoom * CameraController.ComputeAspectMultiplier(vp, touch)

	local finalFocus = focusPosition + currentLookAhead
	local scaledOffset = CameraController.DefaultOffset * effectiveZoom
	return CFrame.lookAt(finalFocus + scaledOffset, finalFocus) * currentShakeOffset
end

return CameraController

