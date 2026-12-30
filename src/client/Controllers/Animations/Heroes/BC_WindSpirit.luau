--!strict
-- Animador R15 de Yuno (BC_WindSpirit) en cliente usando poses exportadas desde Blender 5.3.1.
-- Soporta simultáneamente ambos modelos:
--   * Forma base (BC_WindSpirit): posturas terrestres para Saeta, Kamaitachi, Halcón Blanco y aterrizaje.
--   * Forma alterna (Bc_WindSpirit_AlternateForm / Inmersión Espiritual): posturas aéreas con piernas
--     en flotación y ancho de hombros ajustado para lanzar todas las habilidades incluso volando.
-- Todos los clips son en el sitio (sin traslación horizontal); el servidor controla el desplazamiento.
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio).

local Poses = require(script.Parent:WaitForChild("WindSpiritPoses"))

local WindSpiritAnimator = {}

local BONE_NAMES: { string } = {
	"LowerTorso",
	"UpperTorso",
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}

local MOTOR_FALLBACKS: { [string]: { string } } = {
	LowerTorso = { "Root", "RootJoint" },
	UpperTorso = { "Waist" },
	Head = { "Neck" },
	LeftUpperArm = { "LeftShoulder", "Left Shoulder" },
	LeftLowerArm = { "LeftElbow" },
	LeftHand = { "LeftWrist" },
	RightUpperArm = { "RightShoulder", "Right Shoulder" },
	RightLowerArm = { "RightElbow" },
	RightHand = { "RightWrist" },
	LeftUpperLeg = { "LeftHip", "Left Hip" },
	LeftLowerLeg = { "LeftKnee" },
	LeftFoot = { "LeftAnkle" },
	RightUpperLeg = { "RightHip", "Right Hip" },
	RightLowerLeg = { "RightKnee" },
	RightFoot = { "RightAnkle" },
}

export type YunoRig = {
	Step: (self: YunoRig, dt: number) -> (),
	OnEffect: (self: YunoRig, kind: string, data: { [string]: any }) -> (),
	Destroy: (self: YunoRig) -> (),
}

type MotorMap = { [string]: Motor6D }

local function findMotors(character: Model): MotorMap
	local map: MotorMap = {}
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("Motor6D") and desc.Part1 and desc.Part1.Parent == character then
			local partName = desc.Part1.Name
			if table.find(BONE_NAMES, partName) then
				map[partName] = desc
			end
		end
	end
	-- Respaldo por nombre de Motor6D si algún accesorio reemplaza Part1
	for boneName, motorNames in pairs(MOTOR_FALLBACKS) do
		if not map[boneName] then
			local part = character:FindFirstChild(boneName)
			if part then
				for _, mName in ipairs(motorNames) do
					local m = part:FindFirstChild(mName)
					if m and m:IsA("Motor6D") then
						map[boneName] = m
						break
					end
				end
			end
		end
	end
	return map
end

local function isTPoseMotors(motors: MotorMap): boolean
	local elbow = motors.LeftLowerArm
	if elbow then
		local p = elbow.C0.Position
		return math.abs(p.X) > math.abs(p.Y)
	end
	return false
end

local function getShoulderSpan(motors: MotorMap): number
	local l = motors.LeftUpperArm
	local r = motors.RightUpperArm
	if l and r then
		return (l.C0.Position - r.C0.Position).Magnitude
	end
	return 2.0
end

local function smoothEnvelope(elapsed: number, duration: number, fadeIn: number, fadeOut: number): number
	if elapsed < 0 or elapsed >= duration then
		return 0
	end
	local wIn = if fadeIn > 0 then math.clamp(elapsed / fadeIn, 0, 1) else 1
	local wOut = if fadeOut > 0 then math.clamp((duration - elapsed) / fadeOut, 0, 1) else 1
	return math.min(wIn, wOut)
end

local function sampleFrame(clip: Poses.ClipDef, elapsed: number): (Poses.PoseFrame, Poses.PoseFrame, number)
	local frames = clip.Frames
	local n = #frames
	local safeDur = math.max(0.01, clip.Duration)
	local u: number
	if clip.Looped then
		u = (elapsed % safeDur) / safeDur
	else
		u = math.clamp(elapsed / safeDur, 0, 1)
	end
	local fFloat = u * (n - 1)
	local i0 = math.clamp(math.floor(fFloat) + 1, 1, n)
	local i1 = math.min(n, i0 + 1)
	return frames[i0], frames[i1], fFloat - math.floor(fFloat)
end

local function applyClip(
	motors: MotorMap,
	clip: Poses.ClipDef?,
	elapsed: number,
	scaleY: number,
	weight: number
)
	if not clip or weight <= 0.001 then
		return
	end
	local f0, f1, alpha = sampleFrame(clip, elapsed)
	for _, boneName in ipairs(BONE_NAMES) do
		local motor = motors[boneName]
		if motor and motor.Parent then
			local c0 = f0[boneName]
			local c1 = f1[boneName]
			if c0 and c1 then
				local goal = c0:Lerp(c1, alpha)
				if boneName == "LowerTorso" and scaleY ~= 1 then
					local p = goal.Position
					goal = CFrame.new(0, p.Y * scaleY, 0) * goal.Rotation
				end
				motor.Transform = if weight >= 0.999 then goal else motor.Transform:Lerp(goal, weight)
			end
		end
	end
end

-- Mezcla entre flotación estática y vuelo inclinado hacia delante según la velocidad real
local function applyFlightBlend(
	motors: MotorMap,
	hoverClip: Poses.ClipDef?,
	flyClip: Poses.ClipDef?,
	elapsed: number,
	moveAlpha: number,
	scaleY: number,
	weight: number
)
	if not hoverClip or not flyClip or weight <= 0.001 then
		return
	end
	local h0, h1, ha = sampleFrame(hoverClip, elapsed)
	local fl0, fl1, fla = sampleFrame(flyClip, elapsed)
	for _, boneName in ipairs(BONE_NAMES) do
		local motor = motors[boneName]
		if motor and motor.Parent then
			local hc0, hc1 = h0[boneName], h1[boneName]
			local fc0, fc1 = fl0[boneName], fl1[boneName]
			if hc0 and hc1 and fc0 and fc1 then
				local hoverCF = hc0:Lerp(hc1, ha)
				local flyCF = fc0:Lerp(fc1, fla)
				local goal = hoverCF:Lerp(flyCF, moveAlpha)
				if boneName == "LowerTorso" and scaleY ~= 1 then
					local p = goal.Position
					goal = CFrame.new(0, p.Y * scaleY, 0) * goal.Rotation
				end
				motor.Transform = if weight >= 0.999 then goal else motor.Transform:Lerp(goal, weight)
			end
		end
	end
end

-- Relaja los brazos hacia abajo cuando un modelo MeshData en T-Pose camina o reposa en tierra
local function applyTPoseArmRelax(motors: MotorMap, moveAlpha: number, weight: number)
	if weight <= 0.001 then
		return
	end
	local swing = if moveAlpha > 0.08 then 0.25 else 0.72
	local lSh = motors.LeftUpperArm
	local rSh = motors.RightUpperArm
	local lEl = motors.LeftLowerArm
	local rEl = motors.RightLowerArm
	if lSh and lSh.Parent then
		lSh.Transform = lSh.Transform:Lerp(lSh.Transform * CFrame.Angles(0, 0, 1.28), weight * swing)
	end
	if rSh and rSh.Parent then
		rSh.Transform = rSh.Transform:Lerp(rSh.Transform * CFrame.Angles(0, 0, -1.28), weight * swing)
	end
	if lEl and lEl.Parent then
		lEl.Transform = lEl.Transform:Lerp(lEl.Transform * CFrame.Angles(0, -0.22, 0), weight * swing)
	end
	if rEl and rEl.Parent then
		rEl.Transform = rEl.Transform:Lerp(rEl.Transform * CFrame.Angles(0, 0.22, 0), weight * swing)
	end
end

function WindSpiritAnimator.Mount(character: Model, _player: Player): YunoRig?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil
	end

	local rootPart = root :: BasePart
	local motors = findMotors(character)
	local tPoseRig = isTPoseMotors(motors)
	local wideShoulders = getShoulderSpan(motors) > 2.4
	local destroyed = false

	-- Estado de acciones con seguimiento de CastId para ignorar cancelaciones/impactos obsoletos
	local arrowSideRight = true
	local arrowStartedAt = -10
	local arrowDuration = 0.22

	local kamStartedAt = -10
	local kamDuration = 0.34

	local hawkActive = false
	local hawkCastId: number? = nil
	local hawkStartedAt = 0
	local hawkDuration = 0.68
	local hawkRecoverStartedAt = -10
	local hawkRecoverDuration = 0.22
	local hawkRecoverAirborne = false

	local diveCastId: number? = nil
	local diveTransformStartedAt = -10
	local diveTransformDuration = 0.44

	local stormCastId: number? = nil
	local stormChargeStartedAt = -10
	local stormChargeDuration = 0.28
	local stormReleaseStartedAt = -10
	local stormReleaseDuration = 0.24

	local flightBlend = 0
	local rig: YunoRig = {} :: any

	function rig:OnEffect(kind: string, data: { [string]: any })
		if destroyed then
			return
		end
		local now = os.clock()
		local abilityId = data.AbilityId
		local castId = if typeof(data.CastId) == "number" then data.CastId else nil

		if abilityId == "WindArrow" and kind == "Cast" then
			arrowSideRight = not arrowSideRight
			arrowStartedAt = now
			arrowDuration = 0.22
		elseif abilityId == "CrescentKamaitachi" and kind == "Cast" then
			kamStartedAt = now
			kamDuration = 0.34
		elseif abilityId == "WhiteHawk" then
			if kind == "Cast" then
				hawkActive = true
				hawkCastId = castId
				hawkStartedAt = now
				hawkDuration = math.max(0.2, tonumber(data.Duration) or 0.68)
				hawkRecoverStartedAt = -10
			elseif kind == "Impact" and (castId == nil or hawkCastId == nil or castId == hawkCastId) then
				if hawkActive then
					hawkActive = false
					hawkRecoverStartedAt = now
					hawkRecoverAirborne = (character:GetAttribute("ActiveBuffId") == "SpiritDive")
						or (data.SpiritDive == true)
					hawkRecoverDuration = if hawkRecoverAirborne then 0.20 else 0.22
				end
			end
		elseif abilityId == "SpiritDive" then
			if kind == "Cast" then
				diveCastId = castId
				diveTransformStartedAt = now
				diveTransformDuration = 0.44
			elseif kind == "End" and (castId == nil or diveCastId == nil or castId == diveCastId) then
				diveCastId = nil
				stormChargeStartedAt = -10
			end
		elseif abilityId == "SpiritStormArrow" then
			if kind == "Charge" then
				stormCastId = castId
				stormChargeStartedAt = now
				stormChargeDuration = math.max(0.12, tonumber(data.Duration) or 0.28)
			elseif kind == "Cast" and (castId == nil or stormCastId == nil or castId == stormCastId) then
				stormChargeStartedAt = -10
				stormReleaseStartedAt = now
				stormReleaseDuration = 0.24
			end
		end
	end

	function rig:Step(dt: number)
		if destroyed or not character.Parent or humanoid.Health <= 0 then
			return
		end

		local now = os.clock()
		local isDive = (character:GetAttribute("ActiveBuffId") == "SpiritDive")
			or (character:GetAttribute("WindSpiritDiveModel") == "Bc_WindSpirit_AlternateForm")
		local isFlying = isDive or (character:GetAttribute("WindFlightActive") == true)
		local poseSet: Poses.RigClipSet = if isDive or wideShoulders then Poses.Alt else Poses.Base
		local scaleY = character:GetScale()

		-- Expiración de seguridad del Halcón Blanco si no llegó el evento Impact
		if hawkActive and (now - hawkStartedAt) >= hawkDuration then
			hawkActive = false
			hawkRecoverStartedAt = now
			hawkRecoverAirborne = isDive
			hawkRecoverDuration = if isDive then 0.20 else 0.22
		end

		local vel = rootPart.AssemblyLinearVelocity
		local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local moveAlpha = math.clamp(flatSpeed / 22, 0, 1)

		local targetFlight = if isFlying then 1 else 0
		flightBlend += (targetFlight - flightBlend) * math.clamp(dt * 9, 0, 1)

		-- Base continua: flotación / vuelo durante Inmersión Espiritual (o relajación de brazos en tierra)
		local baseUsedFlight = false
		if flightBlend > 0.01 then
			baseUsedFlight = true
			applyFlightBlend(
				motors,
				poseSet.SpiritDive_HoverLoop,
				poseSet.SpiritDive_FlyForward,
				now,
				moveAlpha,
				scaleY,
				flightBlend
			)
		end

		-- 1) PRIORIDAD MÁXIMA: Remate del arco espiritual (tensado 0.28 s -> disparo y recuperación 0.24 s)
		local chargeElapsed = now - stormChargeStartedAt
		if chargeElapsed >= 0 and chargeElapsed < stormChargeDuration then
			local w = math.clamp(chargeElapsed / 0.05, 0, 1)
			applyClip(motors, poseSet.SpiritStormArrow_Charge, chargeElapsed * (0.28 / stormChargeDuration), scaleY, w)
			return
		end

		local releaseElapsed = now - stormReleaseStartedAt
		if releaseElapsed >= 0 and releaseElapsed < stormReleaseDuration then
			local w = smoothEnvelope(releaseElapsed, stormReleaseDuration, 0.02, 0.12)
			applyClip(motors, poseSet.SpiritStormArrow_Release, releaseElapsed, scaleY, w)
			return
		end

		-- 2) Halcón Blanco (0.68 s en el sitio) y amortiguación / recuperación aérea
		if hawkActive then
			local elapsed = now - hawkStartedAt
			local w = math.clamp(elapsed / 0.05, 0, 1)
			applyClip(motors, poseSet.WhiteHawk_Glide, elapsed * (0.68 / hawkDuration), scaleY, w)
			return
		end

		local recoverElapsed = now - hawkRecoverStartedAt
		if recoverElapsed >= 0 and recoverElapsed < hawkRecoverDuration then
			local w = smoothEnvelope(recoverElapsed, hawkRecoverDuration, 0.03, 0.10)
			local recClip = if hawkRecoverAirborne then poseSet.WhiteHawk_AirRecover else poseSet.WhiteHawk_Land
			applyClip(motors, recClip, recoverElapsed, scaleY, w)
			return
		end

		-- 3) Transformación de Inmersión Espiritual (0.44 s)
		local transformElapsed = now - diveTransformStartedAt
		if transformElapsed >= 0 and transformElapsed < diveTransformDuration then
			local w = smoothEnvelope(transformElapsed, diveTransformDuration, 0.05, 0.14)
			applyClip(motors, poseSet.SpiritDive_Transform, transformElapsed, scaleY, w)
			return
		end

		-- 4) Media luna Kamaitachi (0.34 s) — funciona tanto en tierra (Base) como volando (Alt)
		local kamElapsed = now - kamStartedAt
		if kamElapsed >= 0 and kamElapsed < kamDuration then
			local w = smoothEnvelope(kamElapsed, kamDuration, 0.03, 0.11)
			applyClip(motors, poseSet.CrescentKamaitachi, kamElapsed, scaleY, w)
			return
		end

		-- 5) Saeta de Viento (0.22 s, alterna derecha e izquierda) — funciona tanto en tierra como en forma alterna
		local arrowElapsed = now - arrowStartedAt
		if arrowElapsed >= 0 and arrowElapsed < arrowDuration then
			local w = smoothEnvelope(arrowElapsed, arrowDuration, 0.025, 0.09)
			local arrowClip = if arrowSideRight then poseSet.WindArrow_Right else poseSet.WindArrow_Left
			applyClip(motors, arrowClip, arrowElapsed, scaleY, w)
			return
		end

		-- Sin habilidad ni vuelo activo: bajar brazos en reposo/caminata si el modelo viene en T-Pose
		if tPoseRig and not baseUsedFlight then
			applyTPoseArmRelax(motors, moveAlpha, 1 - flightBlend)
		end
	end

	function rig:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		for _, motor in pairs(motors) do
			if motor.Parent then
				motor.Transform = CFrame.identity
			end
		end
	end

	return rig
end

return WindSpiritAnimator
