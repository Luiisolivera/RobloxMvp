--!strict
-- Animador procedural de Yuno (BC_WindSpirit) en cliente:
--   * Pose flotante aérea suave (bob sinusoidal + inclinación de vuelo) cuando WindFlightActive == true.
--   * Planeo aerodinámico sobre Halcón Blanco (brazos extendidos como alas).
--   * Gesto ágil de corte horizontal para Saeta de Viento y Media luna Kamaitachi.
--   * Ascensión al activar Inmersión Espiritual (Bc_WindSpirit_AlternateForm).
--   * Tensado de gran arco espiritual a dos manos (SpiritStormArrow) antes de disparar la flecha final.
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio).

local WindSpiritAnimator = {}

type JointMap = {
	Root: Motor6D?,
	Waist: Motor6D?,
	Neck: Motor6D?,
	RightShoulder: Motor6D?,
	RightElbow: Motor6D?,
	LeftShoulder: Motor6D?,
	LeftElbow: Motor6D?,
	RightHip: Motor6D?,
	RightKnee: Motor6D?,
	LeftHip: Motor6D?,
	LeftKnee: Motor6D?,
}

export type YunoRig = {
	Step: (self: YunoRig, dt: number) -> (),
	OnEffect: (self: YunoRig, kind: string, data: { [string]: any }) -> (),
	Destroy: (self: YunoRig) -> (),
}

local function findJoints(character: Model): JointMap
	local function findMotor(partName: string, motorName: string): Motor6D?
		local part = character:FindFirstChild(partName)
		if part then
			local m = part:FindFirstChild(motorName)
			if m and m:IsA("Motor6D") then
				return m
			end
		end
		return nil
	end

	return {
		Root = findMotor("LowerTorso", "Root") or findMotor("HumanoidRootPart", "RootJoint"),
		Waist = findMotor("UpperTorso", "Waist"),
		Neck = findMotor("Head", "Neck"),
		RightShoulder = findMotor("RightUpperArm", "RightShoulder") or findMotor("Torso", "Right Shoulder"),
		RightElbow = findMotor("RightLowerArm", "RightElbow"),
		LeftShoulder = findMotor("LeftUpperArm", "LeftShoulder") or findMotor("Torso", "Left Shoulder"),
		LeftElbow = findMotor("LeftLowerArm", "LeftElbow"),
		RightHip = findMotor("RightUpperLeg", "RightHip") or findMotor("Torso", "Right Hip"),
		RightKnee = findMotor("RightLowerLeg", "RightKnee"),
		LeftHip = findMotor("LeftUpperLeg", "LeftHip") or findMotor("Torso", "Left Hip"),
		LeftKnee = findMotor("LeftLowerLeg", "LeftKnee"),
	}
end

local function blendJoint(motor: Motor6D?, goal: CFrame, weight: number)
	if not motor or not motor.Parent or weight <= 0.001 then
		return
	end
	motor.Transform = if weight >= 0.999 then goal else motor.Transform:Lerp(goal, weight)
end

local function blendJointAdditive(motor: Motor6D?, offset: CFrame, weight: number)
	if not motor or not motor.Parent or weight <= 0.001 then
		return
	end
	local target = motor.Transform * offset
	motor.Transform = if weight >= 0.999 then target else motor.Transform:Lerp(target, weight)
end

local function smoothEnvelope(elapsed: number, duration: number, fadeIn: number, fadeOut: number): number
	if elapsed < 0 or elapsed >= duration then
		return 0
	end
	local wIn = if fadeIn > 0 then math.clamp(elapsed / fadeIn, 0, 1) else 1
	local wOut = if fadeOut > 0 then math.clamp((duration - elapsed) / fadeOut, 0, 1) else 1
	return math.min(wIn, wOut)
end

function WindSpiritAnimator.Mount(character: Model, _player: Player): YunoRig?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil
	end

	local rootPart = root :: BasePart
	local joints = findJoints(character)
	local destroyed = false

	local castStartedAt = -10
	local castDuration = 0.24
	local castSide = 1

	local kamaitachiStartedAt = -10
	local kamaitachiDuration = 0.34

	local hawkActive = false
	local hawkStartedAt = 0
	local hawkEndsAt = 0

	local diveCastStartedAt = -10
	local diveCastDuration = 0.44

	local arrowChargeStartedAt = -10
	local arrowChargeDuration = 0.28
	local arrowReleaseStartedAt = -10
	local arrowReleaseDuration = 0.24

	local flightBlend = 0

	local rig: YunoRig = {} :: any

	function rig:OnEffect(kind: string, data: { [string]: any })
		if destroyed then
			return
		end
		local now = os.clock()
		local abilityId = data.AbilityId

		if abilityId == "WindArrow" and kind == "Cast" then
			castSide = -castSide
			castStartedAt = now
			castDuration = 0.22
		elseif abilityId == "CrescentKamaitachi" and kind == "Cast" then
			kamaitachiStartedAt = now
			kamaitachiDuration = 0.34
		elseif abilityId == "WhiteHawk" then
			if kind == "Cast" then
				hawkActive = true
				hawkStartedAt = now
				hawkEndsAt = now + (tonumber(data.Duration) or 0.68)
			elseif kind == "Impact" then
				hawkActive = false
			end
		elseif abilityId == "SpiritDive" and kind == "Cast" then
			diveCastStartedAt = now
			diveCastDuration = 0.44
		elseif abilityId == "SpiritStormArrow" then
			if kind == "Charge" then
				arrowChargeStartedAt = now
				arrowChargeDuration = math.max(0.15, tonumber(data.Duration) or 0.28)
			elseif kind == "Cast" then
				arrowChargeStartedAt = -10
				arrowReleaseStartedAt = now
				arrowReleaseDuration = 0.24
			end
		end
	end

	function rig:Step(dt: number)
		if destroyed or not character.Parent or humanoid.Health <= 0 then
			return
		end

		local now = os.clock()
		if hawkActive and now >= hawkEndsAt then
			hawkActive = false
		end

		local vel = rootPart.AssemblyLinearVelocity
		local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local moveAlpha = math.clamp(flatSpeed / 22, 0, 1)
		local isFlying = character:GetAttribute("WindFlightActive") == true or character:GetAttribute("ActiveBuffId") == "SpiritDive"

		local targetFlight = if isFlying then 1 else 0
		flightBlend += (targetFlight - flightBlend) * math.clamp(dt * 8, 0, 1)

		-- 1) Pose base de levitación / vuelo durante Inmersión Espiritual
		if flightBlend > 0.01 then
			local bob = math.sin(now * 3.4) * 0.28
			local pitchForward = math.rad(-14 * moveAlpha - 4)
			blendJoint(joints.Root, CFrame.new(0, bob, 0) * CFrame.Angles(pitchForward, 0, 0), flightBlend * 0.85)
			blendJoint(joints.Waist, CFrame.Angles(math.rad(-6 * moveAlpha), 0, 0), flightBlend * 0.6)
			blendJoint(joints.Neck, CFrame.Angles(math.rad(12 * moveAlpha + 4), 0, 0), flightBlend * 0.6)

			blendJoint(joints.RightHip, CFrame.Angles(math.rad(-14 - 12 * moveAlpha), 0, math.rad(8)), flightBlend * 0.8)
			blendJoint(joints.RightKnee, CFrame.Angles(math.rad(-22), 0, 0), flightBlend * 0.8)
			blendJoint(joints.LeftHip, CFrame.Angles(math.rad(-24 - 10 * moveAlpha), 0, math.rad(-8)), flightBlend * 0.8)
			blendJoint(joints.LeftKnee, CFrame.Angles(math.rad(-32), 0, 0), flightBlend * 0.8)

			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(16 - 24 * moveAlpha), 0, math.rad(20)), flightBlend * 0.5)
			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(28 - 18 * moveAlpha), 0, math.rad(-22)), flightBlend * 0.5)
		end

		-- 2) PRIORIDAD: Tensado de arco y disparo de la Gran Flecha Espiritual
		local chargeElapsed = now - arrowChargeStartedAt
		if chargeElapsed >= 0 and chargeElapsed < arrowChargeDuration then
			local pull = math.clamp(chargeElapsed / arrowChargeDuration, 0, 1)
			local w = math.clamp(chargeElapsed / 0.06, 0, 1)
			blendJointAdditive(joints.Waist, CFrame.Angles(math.rad(4), math.rad(38 * pull), 0), w)
			blendJoint(joints.Neck, CFrame.Angles(0, math.rad(-32 * pull), 0), w)
			-- Brazo izquierdo extendido sosteniendo el arco al frente
			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(88), math.rad(18), math.rad(-10)), w)
			blendJoint(joints.LeftElbow, CFrame.Angles(math.rad(8), 0, 0), w)
			-- Brazo derecho tirando de la cuerda espiritual hacia atrás
			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(86), math.rad(-34 * pull), math.rad(28)), w)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(72 * pull + 18), 0, 0), w)
			return
		end

		local releaseElapsed = now - arrowReleaseStartedAt
		if releaseElapsed >= 0 and releaseElapsed < arrowReleaseDuration then
			local w = smoothEnvelope(releaseElapsed, arrowReleaseDuration, 0.02, 0.14)
			blendJointAdditive(joints.Waist, CFrame.Angles(math.rad(-8), math.rad(18), 0), w)
			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(90), math.rad(16), math.rad(-14)), w)
			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(82), math.rad(-68), math.rad(42)), w)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(12), 0, 0), w)
			return
		end

		-- 3) Planeo aerodinámico sobre el Halcón Blanco
		if hawkActive then
			local elapsed = now - hawkStartedAt
			local w = math.clamp(elapsed / 0.06, 0, 1)
			blendJoint(joints.Root, CFrame.new(0, 0.15, 0) * CFrame.Angles(math.rad(-22), 0, 0), w)
			blendJoint(joints.Neck, CFrame.Angles(math.rad(22), 0, 0), w)
			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(-22), math.rad(-12), math.rad(56)), w)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(18), 0, 0), w)
			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(-22), math.rad(12), math.rad(-56)), w)
			blendJoint(joints.LeftElbow, CFrame.Angles(math.rad(18), 0, 0), w)
			blendJoint(joints.RightHip, CFrame.Angles(math.rad(28), 0, math.rad(10)), w)
			blendJoint(joints.RightKnee, CFrame.Angles(math.rad(-52), 0, 0), w)
			blendJoint(joints.LeftHip, CFrame.Angles(math.rad(-12), 0, math.rad(-10)), w)
			blendJoint(joints.LeftKnee, CFrame.Angles(math.rad(-30), 0, 0), w)
			return
		end

		-- 4) Ascensión de Inmersión Espiritual
		local diveElapsed = now - diveCastStartedAt
		if diveElapsed >= 0 and diveElapsed < diveCastDuration then
			local w = smoothEnvelope(diveElapsed, diveCastDuration, 0.06, 0.16)
			local lift = math.clamp(diveElapsed / 0.22, 0, 1)
			blendJointAdditive(joints.Waist, CFrame.Angles(math.rad(14 * lift), 0, 0), w)
			blendJointAdditive(joints.Neck, CFrame.Angles(math.rad(18 * lift), 0, 0), w)
			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(122 * lift), 0, math.rad(36)), w)
			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(122 * lift), 0, math.rad(-36)), w)
			return
		end

		-- 5) Corte horizontal de Media luna Kamaitachi
		local kamElapsed = now - kamaitachiStartedAt
		if kamElapsed >= 0 and kamElapsed < kamaitachiDuration then
			local w = smoothEnvelope(kamElapsed, kamaitachiDuration, 0.04, 0.12)
			local p = math.clamp(kamElapsed / 0.18, 0, 1)
			local swing = -48 + 112 * (1 - (1 - p) ^ 3)
			blendJointAdditive(joints.Waist, CFrame.Angles(math.rad(-6), math.rad(swing * 0.35), 0), w)
			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(82), math.rad(swing), math.rad(24)), w)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(16), 0, 0), w)
			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(46), math.rad(12), math.rad(-18)), w * 0.7)
			return
		end

		-- 6) Disparo ágil de Saeta de Viento (básico)
		local castElapsed = now - castStartedAt
		if castElapsed >= 0 and castElapsed < castDuration then
			local w = smoothEnvelope(castElapsed, castDuration, 0.03, 0.10)
			if castSide > 0 then
				blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(84), math.rad(-10), math.rad(12)), w)
				blendJoint(joints.RightElbow, CFrame.Angles(math.rad(14), 0, 0), w)
			else
				blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(84), math.rad(10), math.rad(-12)), w)
				blendJoint(joints.LeftElbow, CFrame.Angles(math.rad(14), 0, 0), w)
			end
		end
	end

	function rig:Destroy()
		destroyed = true
	end

	return rig
end

return WindSpiritAnimator
