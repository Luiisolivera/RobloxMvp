--!strict
-- Animador procedural y espadón articulado (Motor6D) de Asta (BC_AntiMagic) en cliente:
--   * Construye el Espadón Matademonios con trails reales, filos de energía antimagia y luz (spr).
--   * Mantiene guardia de combate dinámica en reposo/carrera (postura CaC, Ráfagas y Unión).
--   * Tajo Antimagia (combo alternante de 2 cortes pesados) y Ráfagas a distancia.
--   * Skill 1 (Tornado de Antimagia): suelda la espada al centro y hace que SU ESPADA GIRE 360° velozmente.
--   * Skill 2 (Cuerno de Toro): Asta se inclina en embestida y CARGA CON SU ESPADA al frente a dos manos + remate.
--   * Ultimate (Unión): alza el espadón al cielo mientras despierta el filo carmesí.
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ThirdParty = ReplicatedStorage:WaitForChild("ThirdParty")
local spr = require(ThirdParty:WaitForChild("spr"))

local AntiMagicAnimator = {}

local BLACK_MATTE = Color3.fromRGB(16, 14, 22)
local BLADE_STEEL = Color3.fromRGB(36, 34, 46)
local BLADE_FULLER = Color3.fromRGB(12, 10, 16)
local GUARD_IRON = Color3.fromRGB(48, 46, 58)
local GRIP_WRAP = Color3.fromRGB(28, 22, 26)
local CRIMSON_NEON = Color3.fromRGB(220, 32, 52)
local UNION_CRIMSON = Color3.fromRGB(255, 62, 86)

-- Orientación base de la espada empuñada en RightHand (punta hacia -Z de la mano, filo vertical)
local HAND_REST_C0 = CFrame.new(0, -0.18, -0.10)
	* CFrame.Angles(math.rad(-90), 0, 0)
	* CFrame.Angles(0, math.rad(90), 0)

-- Pivote central en HumanoidRootPart para el giro orbital del Tornado de Antimagia
local TORNADO_ROOT_C0 = CFrame.new(0, 0.25, 0)

type JointMap = {
	Root: Motor6D?,
	Waist: Motor6D?,
	Neck: Motor6D?,
	RightShoulder: Motor6D?,
	RightElbow: Motor6D?,
	RightWrist: Motor6D?,
	LeftShoulder: Motor6D?,
	LeftElbow: Motor6D?,
	LeftWrist: Motor6D?,
	RightHip: Motor6D?,
	RightKnee: Motor6D?,
	RightAnkle: Motor6D?,
	LeftHip: Motor6D?,
	LeftKnee: Motor6D?,
	LeftAnkle: Motor6D?,
}

type SwordAssembly = {
	Model: Model,
	Grip: BasePart,
	Motor: Motor6D,
	AuraL: BasePart,
	AuraR: BasePart,
	Light: PointLight,
	OuterTrail: Trail,
	EdgeTrail: Trail,
	TornadoExt: BasePart,
	TornadoExtEdge: BasePart,
}

export type AstaRig = {
	Step: (self: AstaRig, dt: number) -> (),
	OnEffect: (self: AstaRig, kind: string, data: { [string]: any }) -> (),
	Destroy: (self: AstaRig) -> (),
}

local function makeSwordPart(
	className: string,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): BasePart
	local part: BasePart = if className == "WedgePart" then Instance.new("WedgePart") else Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Transparency = transparency or 0
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Anchored = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("CosmeticOnly", true)
	return part
end

local function weldSwordPart(model: Model, part: BasePart, grip: BasePart, localCF: CFrame)
	part.CFrame = grip.CFrame * localCF
	part.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = grip
	weld.Part1 = part
	weld.Parent = part
end

-- Construye el Espadón Matademonios articulado con trails reales y filos energéticos
local function createDemonSlayerSword(character: Model, handPart: BasePart): SwordAssembly
	local swordModel = Instance.new("Model")
	swordModel.Name = "AntiMagicSword"

	local grip = makeSwordPart("Part", "Grip", Vector3.new(0.28, 1.45, 0.28), GRIP_WRAP, Enum.Material.Fabric, 0)
	grip.CFrame = handPart.CFrame * HAND_REST_C0
	grip.Parent = swordModel
	swordModel.PrimaryPart = grip

	-- Bandas del mango y pomo
	for i = -1, 1 do
		local wrap = makeSwordPart("Part", "GripBand" .. tostring(i + 2), Vector3.new(0.32, 0.14, 0.32), BLACK_MATTE, Enum.Material.SmoothPlastic, 0)
		weldSwordPart(swordModel, wrap, grip, CFrame.new(0, i * 0.34, 0))
	end

	local pommel = makeSwordPart("Part", "Pommel", Vector3.new(0.46, 0.32, 0.44), GUARD_IRON, Enum.Material.Metal, 0)
	weldSwordPart(swordModel, pommel, grip, CFrame.new(0, -0.86, 0))

	local pommelGem = makeSwordPart("Part", "PommelGem", Vector3.new(0.24, 0.16, 0.48), CRIMSON_NEON, Enum.Material.Neon, 0.15)
	weldSwordPart(swordModel, pommelGem, grip, CFrame.new(0, -0.88, 0))

	-- Guarda ancha negra/acero con núcleo carmesí
	local guard = makeSwordPart("Part", "Guard", Vector3.new(1.88, 0.34, 0.48), GUARD_IRON, Enum.Material.Metal, 0)
	weldSwordPart(swordModel, guard, grip, CFrame.new(0, 0.88, 0))

	local guardWingL = makeSwordPart("WedgePart", "GuardWingL", Vector3.new(0.44, 0.40, 0.36), BLACK_MATTE, Enum.Material.SmoothPlastic, 0)
	weldSwordPart(swordModel, guardWingL, grip, CFrame.new(-1.02, 0.94, 0) * CFrame.Angles(0, math.rad(90), 0))

	local guardWingR = makeSwordPart("WedgePart", "GuardWingR", Vector3.new(0.44, 0.40, 0.36), BLACK_MATTE, Enum.Material.SmoothPlastic, 0)
	weldSwordPart(swordModel, guardWingR, grip, CFrame.new(1.02, 0.94, 0) * CFrame.Angles(0, math.rad(-90), 0))

	local guardCore = makeSwordPart("Part", "GuardCore", Vector3.new(0.42, 0.24, 0.54), CRIMSON_NEON, Enum.Material.Neon, 0.12)
	weldSwordPart(swordModel, guardCore, grip, CFrame.new(0, 0.90, 0))

	-- Cuerpo principal del espadón ancho (eje +Y hacia la punta, X ancho del filo, Z caras planas)
	local bladeBody = makeSwordPart("Part", "BladeBody", Vector3.new(1.18, 4.60, 0.22), BLACK_MATTE, Enum.Material.SmoothPlastic, 0)
	weldSwordPart(swordModel, bladeBody, grip, CFrame.new(0, 3.35, 0))

	local fuller = makeSwordPart("Part", "BladeFuller", Vector3.new(0.28, 4.25, 0.26), BLADE_FULLER, Enum.Material.Metal, 0)
	weldSwordPart(swordModel, fuller, grip, CFrame.new(0, 3.35, 0))

	local edgeL = makeSwordPart("Part", "BladeEdgeL", Vector3.new(0.22, 4.58, 0.15), BLADE_STEEL, Enum.Material.Metal, 0)
	weldSwordPart(swordModel, edgeL, grip, CFrame.new(-0.62, 3.35, 0))

	local edgeR = makeSwordPart("Part", "BladeEdgeR", Vector3.new(0.22, 4.58, 0.15), BLADE_STEEL, Enum.Material.Metal, 0)
	weldSwordPart(swordModel, edgeR, grip, CFrame.new(0.62, 3.35, 0))

	-- Punta biselada simétrica (desde Y=5.65 hasta Y=7.55)
	local tipL = makeSwordPart("WedgePart", "BladeTipL", Vector3.new(0.20, 1.92, 0.72), BLADE_STEEL, Enum.Material.Metal, 0)
	weldSwordPart(swordModel, tipL, grip, CFrame.new(-0.36, 6.60, 0) * CFrame.Angles(0, math.rad(90), 0))

	local tipR = makeSwordPart("WedgePart", "BladeTipR", Vector3.new(0.20, 1.92, 0.72), BLADE_STEEL, Enum.Material.Metal, 0)
	weldSwordPart(swordModel, tipR, grip, CFrame.new(0.36, 6.60, 0) * CFrame.Angles(0, math.rad(-90), 0))

	local tipCore = makeSwordPart("WedgePart", "BladeTipCore", Vector3.new(0.24, 1.55, 0.42), BLACK_MATTE, Enum.Material.SmoothPlastic, 0)
	weldSwordPart(swordModel, tipCore, grip, CFrame.new(0, 6.40, 0) * CFrame.Angles(0, math.rad(90), 0))

	-- Filos energéticos de Antimagia animados por spr
	local auraL = makeSwordPart("Part", "BladeAuraL", Vector3.new(0.14, 4.65, 0.10), CRIMSON_NEON, Enum.Material.Neon, 0.86)
	weldSwordPart(swordModel, auraL, grip, CFrame.new(-0.75, 3.38, 0))

	local auraR = makeSwordPart("Part", "BladeAuraR", Vector3.new(0.14, 4.65, 0.10), CRIMSON_NEON, Enum.Material.Neon, 0.86)
	weldSwordPart(swordModel, auraR, grip, CFrame.new(0.75, 3.38, 0))

	-- Extensión translúcida de filo para acompañar el radio completo del Tornado de Antimagia
	local tornadoExt = makeSwordPart("Part", "TornadoBladeExt", Vector3.new(1.35, 3.2, 0.14), BLACK_MATTE, Enum.Material.SmoothPlastic, 1)
	weldSwordPart(swordModel, tornadoExt, grip, CFrame.new(0, 8.2, 0))

	local tornadoExtEdge = makeSwordPart("Part", "TornadoBladeExtEdge", Vector3.new(1.52, 3.2, 0.08), CRIMSON_NEON, Enum.Material.Neon, 1)
	weldSwordPart(swordModel, tornadoExtEdge, grip, CFrame.new(0, 8.2, 0))

	local swordLight = Instance.new("PointLight")
	swordLight.Name = "AntiMagicGlow"
	swordLight.Color = CRIMSON_NEON
	swordLight.Range = 9
	swordLight.Brightness = 0
	swordLight.Parent = bladeBody

	-- Attachments y Trails reales sobre la hoja para dibujar estelas limpias al tajar, girar o cargar
	local attBase = Instance.new("Attachment")
	attBase.Name = "TrailBase"
	attBase.Position = Vector3.new(0, 1.15, 0)
	attBase.Parent = grip

	local attMid = Instance.new("Attachment")
	attMid.Name = "TrailMid"
	attMid.Position = Vector3.new(0, 4.40, 0)
	attMid.Parent = grip

	local attTip = Instance.new("Attachment")
	attTip.Name = "TrailTip"
	attTip.Position = Vector3.new(0, 7.45, 0)
	attTip.Parent = grip

	local outerTrail = Instance.new("Trail")
	outerTrail.Name = "AntiMagicOuterTrail"
	outerTrail.Attachment0 = attBase
	outerTrail.Attachment1 = attTip
	outerTrail.Color = ColorSequence.new(BLACK_MATTE, CRIMSON_NEON)
	outerTrail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.65, 0.58),
		NumberSequenceKeypoint.new(1, 1),
	})
	outerTrail.WidthScale = NumberSequence.new(1, 0.15)
	outerTrail.Lifetime = 0.22
	outerTrail.MinLength = 0.08
	outerTrail.LightEmission = 0.2
	outerTrail.Enabled = false
	outerTrail.Parent = grip

	local edgeTrail = Instance.new("Trail")
	edgeTrail.Name = "AntiMagicEdgeTrail"
	edgeTrail.Attachment0 = attMid
	edgeTrail.Attachment1 = attTip
	edgeTrail.Color = ColorSequence.new(UNION_CRIMSON, CRIMSON_NEON)
	edgeTrail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.7, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	edgeTrail.WidthScale = NumberSequence.new(1, 0)
	edgeTrail.Lifetime = 0.18
	edgeTrail.MinLength = 0.05
	edgeTrail.LightEmission = 0.85
	edgeTrail.Enabled = false
	edgeTrail.Parent = grip

	local motor = Instance.new("Motor6D")
	motor.Name = "AntiMagicSwordMotor"
	motor.Part0 = handPart
	motor.Part1 = grip
	motor.C0 = HAND_REST_C0
	motor.C1 = CFrame.identity
	motor.Transform = CFrame.identity
	motor.Parent = handPart

	swordModel.Parent = character

	return {
		Model = swordModel,
		Grip = grip,
		Motor = motor,
		AuraL = auraL,
		AuraR = auraR,
		Light = swordLight,
		OuterTrail = outerTrail,
		EdgeTrail = edgeTrail,
		TornadoExt = tornadoExt,
		TornadoExtEdge = tornadoExtEdge,
	}
end

-- Resuelve las articulaciones R15 principales (o equivalentes R6 si el avatar fuera R6)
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
		RightWrist = findMotor("RightHand", "RightWrist"),
		LeftShoulder = findMotor("LeftUpperArm", "LeftShoulder") or findMotor("Torso", "Left Shoulder"),
		LeftElbow = findMotor("LeftLowerArm", "LeftElbow"),
		LeftWrist = findMotor("LeftHand", "LeftWrist"),
		RightHip = findMotor("RightUpperLeg", "RightHip") or findMotor("Torso", "Right Hip"),
		RightKnee = findMotor("RightLowerLeg", "RightKnee"),
		RightAnkle = findMotor("RightFoot", "RightAnkle"),
		LeftHip = findMotor("LeftUpperLeg", "LeftHip") or findMotor("Torso", "Left Hip"),
		LeftKnee = findMotor("LeftLowerLeg", "LeftKnee"),
		LeftAnkle = findMotor("LeftFoot", "LeftAnkle"),
	}
end

local function blendJoint(motor: Motor6D?, goal: CFrame, weight: number)
	if not motor or not motor.Parent or weight <= 0.001 then
		return
	end
	if weight >= 0.999 then
		motor.Transform = goal
	else
		motor.Transform = motor.Transform:Lerp(goal, weight)
	end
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

function AntiMagicAnimator.Mount(character: Model, _player: Player): AstaRig?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local rightHand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not humanoid or not root or not root:IsA("BasePart") or not rightHand or not rightHand:IsA("BasePart") then
		return nil
	end

	local handPart = rightHand :: BasePart
	local rootPart = root :: BasePart
	local sword = createDemonSlayerSword(character, handPart)
	local joints = findJoints(character)

	-- Estado dinámico de combate y habilidades
	local slashSide = 1
	local slashStartedAt = -10
	local slashDuration = 0.36
	local burstStartedAt = -10
	local burstDuration = 0.22
	local swapStartedAt = -10
	local swapDuration = 0.30
	local unionCastStartedAt = -10
	local unionCastDuration = 0.46

	local tornadoActive = false
	local tornadoEndsAt = 0
	local tornadoStartedAt = 0
	local tornadoRadius = 11.0
	local tornadoAngle = 0

	local bullChargeActive = false
	local bullChargeEndsAt = 0
	local bullChargeStartedAt = 0
	local bullFinishStartedAt = -10
	local bullFinishDuration = 0.28

	local lastAuraKey = ""
	local lastTrailsEnabled = false
	local lastTornadoVis = false
	local swordInRootMode = false
	local destroyed = false

	-- Espada en la espalda (AstaDetails.BackDemonSlayerSword): visible en reposo y oculta al desenvainar
	local astaDetails = character:FindFirstChild("AstaDetails")
	local backSwordFolder: Instance? = if astaDetails then astaDetails:FindFirstChild("BackDemonSlayerSword") else nil
	local swordBaseTransparencies: { [BasePart]: number } = {}
	for _, desc in ipairs(sword.Model:GetDescendants()) do
		if
			desc:IsA("BasePart")
			and desc ~= sword.AuraL
			and desc ~= sword.AuraR
			and desc ~= sword.TornadoExt
			and desc ~= sword.TornadoExtEdge
		then
			swordBaseTransparencies[desc] = desc.Transparency
		end
	end

	local drawnUntil = -10
	local isSwordDrawn: boolean? = nil

	local function refreshSwordEnergy(modeKey: string, isUnion: boolean, isRanged: boolean, isBursting: boolean)
		if lastAuraKey == modeKey then
			return
		end
		lastAuraKey = modeKey

		local color = if isUnion then UNION_CRIMSON else CRIMSON_NEON
		local auraTrans = if isBursting then 0.08 elseif isUnion then 0.20 elseif isRanged then 0.38 else 0.88
		local lightBrightness = if isBursting then 2.6 elseif isUnion then 2.0 elseif isRanged then 1.1 else 0.15

		sword.AuraL.Color = color
		sword.AuraR.Color = color
		sword.Light.Color = color
		sword.TornadoExtEdge.Color = color

		spr.target(sword.AuraL, 0.72, 18, { Transparency = auraTrans })
		spr.target(sword.AuraR, 0.72, 18, { Transparency = auraTrans })
		spr.target(sword.Light, 0.75, 16, { Brightness = lightBrightness })
	end

	local function setTrails(enabled: boolean)
		if lastTrailsEnabled == enabled then
			return
		end
		lastTrailsEnabled = enabled
		sword.OuterTrail.Enabled = enabled
		sword.EdgeTrail.Enabled = enabled
	end

	local function setTornadoVisuals(active: boolean, liveRadius: number)
		if active ~= lastTornadoVis then
			lastTornadoVis = active
			if active then
				spr.target(sword.TornadoExt, 0.85, 22, { Transparency = 0.28 })
				spr.target(sword.TornadoExtEdge, 0.85, 22, { Transparency = 0.16 })
			else
				spr.target(sword.TornadoExt, 0.9, 24, { Transparency = 1 })
				spr.target(sword.TornadoExtEdge, 0.9, 24, { Transparency = 1 })
			end
		end
		if active then
			local extLen = math.max(1.5, liveRadius - 7.6)
			sword.TornadoExt.Size = Vector3.new(1.35, extLen, 0.14)
			sword.TornadoExtEdge.Size = Vector3.new(1.52, extLen, 0.08)
		end
	end

	local function attachSwordToHand()
		if not swordInRootMode then
			return
		end
		swordInRootMode = false
		sword.Motor.Part0 = handPart
		sword.Motor.C0 = HAND_REST_C0
		sword.Motor.C1 = CFrame.identity
	end

	local function attachSwordToRoot()
		if swordInRootMode then
			return
		end
		swordInRootMode = true
		sword.Motor.Part0 = rootPart
		sword.Motor.C0 = TORNADO_ROOT_C0
		sword.Motor.C1 = CFrame.identity
	end

	-- Alterna visibilidad entre la espada de la espalda y la espada articulada en mano/órbita
	local function getBackSwordFolder(): Instance?
		if backSwordFolder and backSwordFolder.Parent then
			return backSwordFolder
		end
		local details = character:FindFirstChild("AstaDetails")
		local found = if details then details:FindFirstChild("BackDemonSlayerSword") else nil
		if found then
			backSwordFolder = found
		end
		return found
	end

	local function setBackSwordVisible(visible: boolean)
		local folder = getBackSwordFolder()
		if not folder then
			return
		end
		for _, desc in ipairs(folder:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Transparency = if visible then 0 else 1
				desc.CastShadow = visible
			end
		end
	end

	local function setSwordDrawn(drawn: boolean)
		if isSwordDrawn == drawn then
			return
		end
		isSwordDrawn = drawn

		setBackSwordVisible(not drawn)

		if drawn then
			for part, baseTrans in pairs(swordBaseTransparencies) do
				part.Transparency = baseTrans
				part.CastShadow = true
			end
		else
			setTrails(false)
			lastTornadoVis = false
			lastAuraKey = ""
			spr.stop(sword.AuraL)
			spr.stop(sword.AuraR)
			spr.stop(sword.Light)
			spr.stop(sword.TornadoExt)
			spr.stop(sword.TornadoExtEdge)
			sword.AuraL.Transparency = 1
			sword.AuraR.Transparency = 1
			sword.TornadoExt.Transparency = 1
			sword.TornadoExtEdge.Transparency = 1
			sword.Light.Brightness = 0
			for part, _ in pairs(swordBaseTransparencies) do
				part.Transparency = 1
				part.CastShadow = false
			end
		end
	end

	if backSwordFolder then
		setSwordDrawn(false)
	end

	local rig: AstaRig = {} :: any

	function rig:OnEffect(kind: string, data: { [string]: any })
		if destroyed then
			return
		end
		local now = os.clock()
		local abilityId = data.AbilityId

		if abilityId == "AntiMagicSlash" and kind == "Cast" then
			slashSide = -slashSide
			slashStartedAt = now
			slashDuration = 0.36
			drawnUntil = math.max(drawnUntil, now + 1.4)
		elseif abilityId == "AntiMagicBurst" and kind == "Cast" then
			local idx = data.BurstIndex
			if idx == nil or idx == 1 then
				burstStartedAt = now
				drawnUntil = math.max(drawnUntil, now + 1.4)
			end
		elseif abilityId == "WeaponSwap" and kind == "Cast" then
			swapStartedAt = now
			drawnUntil = math.max(drawnUntil, now + 1.4)
		elseif abilityId == "AntiMagicTornado" and kind == "Cast" then
			tornadoActive = true
			tornadoStartedAt = now
			tornadoEndsAt = now + (tonumber(data.Duration) or 2.5)
			tornadoRadius = tonumber(data.Radius) or 11.0
			drawnUntil = math.max(drawnUntil, tornadoEndsAt + 1.2)
		elseif abilityId == "BullThrust" then
			if kind == "Cast" then
				bullChargeActive = true
				bullChargeStartedAt = now
				bullChargeEndsAt = now + (tonumber(data.Duration) or 0.38)
				drawnUntil = math.max(drawnUntil, bullChargeEndsAt + 1.2)
			elseif kind == "Impact" then
				bullChargeActive = false
				bullFinishStartedAt = now
				drawnUntil = math.max(drawnUntil, now + 1.2)
			end
		elseif abilityId == "DevilUnion" and kind == "Cast" then
			unionCastStartedAt = now
			drawnUntil = math.max(drawnUntil, now + 1.4)
		end
	end

	function rig:Step(dt: number)
		if destroyed or not character.Parent or humanoid.Health <= 0 then
			return
		end

		-- Refrescar referencia a la mano por si otro script reconstruyera extremidades
		if not handPart.Parent then
			local foundHand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
			if foundHand and foundHand:IsA("BasePart") then
				handPart = foundHand :: BasePart
				if not swordInRootMode then
					sword.Motor.Part0 = handPart
				end
			else
				return
			end
		end

		local now = os.clock()
		local isUnion = character:GetAttribute("ActiveBuffId") == "DevilUnion"
		local isRanged = character:GetAttribute("WeaponStance") == "Ranged"

		-- Expiración automática de estados con duración
		if tornadoActive and now >= tornadoEndsAt then
			tornadoActive = false
		end
		if bullChargeActive and now >= bullChargeEndsAt then
			bullChargeActive = false
			bullFinishStartedAt = now
		end

		local hasBackSword = getBackSwordFolder() ~= nil
		local shouldBeDrawn = (not hasBackSword)
			or bullChargeActive
			or (now - bullFinishStartedAt >= 0 and now - bullFinishStartedAt < bullFinishDuration)
			or tornadoActive
			or (now - unionCastStartedAt >= 0 and now - unionCastStartedAt < unionCastDuration)
			or (now - swapStartedAt >= 0 and now - swapStartedAt < swapDuration)
			or (now - slashStartedAt >= 0 and now - slashStartedAt < slashDuration)
			or (now - burstStartedAt >= 0 and now - burstStartedAt < burstDuration)
			or isUnion
			or (now < drawnUntil)

		setSwordDrawn(shouldBeDrawn)

		-- Velocidad horizontal para animar guardia de carrera vs reposo
		local vel = rootPart.AssemblyLinearVelocity
		local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local moveAlpha = math.clamp(flatSpeed / 18, 0, 1)
		local breathe = math.sin(now * (if isUnion then 4.4 else 2.8))

		-- 1) PRIORIDAD MÁXIMA: Skill 2 (Cuerno de Toro) — Carga con espada al frente a dos manos
		if bullChargeActive then
			attachSwordToHand()
			setTrails(true)
			setTornadoVisuals(false, tornadoRadius)
			refreshSwordEnergy(
				"BullCharge_" .. tostring(isUnion),
				isUnion,
				isRanged,
				true
			)

			local elapsed = now - bullChargeStartedAt
			local chargeFade = math.clamp(elapsed / 0.06, 0, 1)

			-- Inclinación fiera hacia adelante (centro de gravedad bajo, cabeza al frente)
			blendJoint(joints.Root, CFrame.new(0, -0.45, 0) * CFrame.Angles(math.rad(-26), 0, 0), chargeFade)
			blendJoint(joints.Waist, CFrame.Angles(math.rad(-10), math.rad(-12), 0), chargeFade)
			blendJoint(joints.Neck, CFrame.Angles(math.rad(28), math.rad(10), 0), chargeFade)

			-- Ambas manos empujan el espadón al frente como lanza/ariete
			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(88), math.rad(-8), math.rad(-18)), chargeFade)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(22), 0, 0), chargeFade)
			blendJoint(joints.RightWrist, CFrame.Angles(math.rad(-14), 0, 0), chargeFade)

			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(82), math.rad(16), math.rad(26)), chargeFade)
			blendJoint(joints.LeftElbow, CFrame.Angles(math.rad(46), 0, 0), chargeFade)
			blendJoint(joints.LeftWrist, CFrame.Angles(math.rad(-10), 0, 0), chargeFade)

			-- Zancada explosiva de embestida
			blendJoint(joints.RightHip, CFrame.Angles(math.rad(36), 0, math.rad(6)), chargeFade)
			blendJoint(joints.RightKnee, CFrame.Angles(math.rad(-48), 0, 0), chargeFade)
			blendJoint(joints.LeftHip, CFrame.Angles(math.rad(-38), 0, math.rad(-6)), chargeFade)
			blendJoint(joints.LeftKnee, CFrame.Angles(math.rad(-16), 0, 0), chargeFade)

			-- Inclina el ancho del filo para máxima lectura en cámara isométrica 2.5D
			sword.Motor.Transform = CFrame.Angles(math.rad(-8), math.rad(58), math.rad(-10))
			return
		end

		-- Remate de impacto al finalizar la carga de Cuerno de Toro
		local bullFinishElapsed = now - bullFinishStartedAt
		if bullFinishElapsed >= 0 and bullFinishElapsed < bullFinishDuration then
			attachSwordToHand()
			setTrails(bullFinishElapsed < 0.18)
			setTornadoVisuals(false, tornadoRadius)
			refreshSwordEnergy("BullFinish_" .. tostring(isUnion), isUnion, isRanged, true)

			local t = bullFinishElapsed / bullFinishDuration
			local swing = math.sin(math.clamp(t * 1.15, 0, 1) * math.pi * 0.5)
			local weight = smoothEnvelope(bullFinishElapsed, bullFinishDuration, 0.03, 0.12)

			blendJointAdditive(joints.Waist, CFrame.Angles(math.rad(10 * swing), math.rad(34 * swing), 0), weight)
			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(96 - 35 * swing), math.rad(25 * swing), math.rad(38 * swing)), weight)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(16), 0, 0), weight)
			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(40), math.rad(-15), math.rad(-20)), weight)
			blendJoint(joints.LeftElbow, CFrame.Angles(math.rad(30), 0, 0), weight)

			sword.Motor.Transform = CFrame.Angles(math.rad(-12), math.rad(72), math.rad(-18 * swing))
			return
		end

		-- 2) PRIORIDAD 2: Skill 1 (Tornado de Antimagia) — Animación AstaTornadoSpin_R15 con espada en mano
		if tornadoActive then
			attachSwordToHand()
			setTrails(true)

			local liveRadius = tornadoRadius * (if isUnion then 1.2 else 1.0)
			setTornadoVisuals(true, liveRadius)
			refreshSwordEnergy("Tornado_" .. tostring(isUnion), isUnion, isRanged, true)

			local elapsed = now - tornadoStartedAt
			local remaining = tornadoEndsAt - now
			local spinDuration = 0.4
			local spinDirection = -1
			local spinSpeed = (math.tau / spinDuration) * (if isUnion then 1.18 else 1.0)
			tornadoAngle = (tornadoAngle + dt * spinSpeed) % math.tau

			local yRot = tornadoAngle * spinDirection
			local channelWeight = math.min(math.clamp(elapsed / 0.06, 0, 1), math.clamp(remaining / 0.10, 0, 1))

			-- Poses exactas de AstaTornadoSpin_R15 aplicadas sobre PreSimulation
			blendJoint(joints.Root, CFrame.new(0, -0.35, 0) * CFrame.Angles(math.rad(-8), yRot, 0), channelWeight)
			blendJoint(joints.Waist, CFrame.Angles(math.rad(-14), math.rad(-15), 0), channelWeight)
			blendJoint(joints.Neck, CFrame.Angles(math.rad(18), math.rad(10), 0), channelWeight)

			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(15), math.rad(10), math.rad(82)), channelWeight)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(15), 0, 0), channelWeight)
			blendJoint(joints.RightWrist, CFrame.Angles(math.rad(-10), 0, math.rad(-10)), channelWeight)

			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(35), math.rad(25), math.rad(-45)), channelWeight)
			blendJoint(joints.LeftElbow, CFrame.Angles(math.rad(55), 0, 0), channelWeight)
			blendJoint(joints.LeftWrist, CFrame.identity, channelWeight)

			blendJoint(joints.RightHip, CFrame.Angles(math.rad(28), 0, math.rad(18)), channelWeight)
			blendJoint(joints.RightKnee, CFrame.Angles(math.rad(-42), 0, 0), channelWeight)
			blendJoint(joints.RightAnkle, CFrame.Angles(math.rad(14), 0, math.rad(-12)), channelWeight)

			blendJoint(joints.LeftHip, CFrame.Angles(math.rad(28), 0, math.rad(-18)), channelWeight)
			blendJoint(joints.LeftKnee, CFrame.Angles(math.rad(-42), 0, 0), channelWeight)
			blendJoint(joints.LeftAnkle, CFrame.Angles(math.rad(14), 0, math.rad(12)), channelWeight)

			-- Extiende la espada hacia afuera a lo largo del brazo derecho durante el giro
			sword.Motor.Transform = CFrame.Angles(0, math.rad(-10), math.rad(-88))
			return
		end

		-- Fuera de tornado: espada vuelve a la mano derecha
		attachSwordToHand()
		setTornadoVisuals(false, tornadoRadius)

		-- 3) Activación de Ultimate (Unión)
		local unionElapsed = now - unionCastStartedAt
		if unionElapsed >= 0 and unionElapsed < unionCastDuration then
			setTrails(true)
			refreshSwordEnergy("UnionCast", true, isRanged, true)

			local weight = smoothEnvelope(unionElapsed, unionCastDuration, 0.06, 0.14)
			local lift = math.clamp(unionElapsed / 0.22, 0, 1)
			blendJointAdditive(joints.Waist, CFrame.Angles(math.rad(12 * lift), 0, 0), weight)
			blendJointAdditive(joints.Neck, CFrame.Angles(math.rad(14 * lift), 0, 0), weight)
			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(145 * lift), math.rad(-10), math.rad(22)), weight)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(15), 0, 0), weight)
			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(45 * lift), 0, math.rad(-32)), weight)
			blendJoint(joints.LeftElbow, CFrame.Angles(math.rad(38), 0, 0), weight)
			sword.Motor.Transform = CFrame.Angles(0, math.rad(20), math.rad(-12))
			return
		end

		-- 4) Cambio de Arma (F): floritura 360° de la espada en mano
		local swapElapsed = now - swapStartedAt
		if swapElapsed >= 0 and swapElapsed < swapDuration then
			setTrails(true)
			refreshSwordEnergy("Swap_" .. tostring(isUnion) .. "_" .. tostring(isRanged), isUnion, isRanged, true)

			local t = swapElapsed / swapDuration
			local weight = smoothEnvelope(swapElapsed, swapDuration, 0.04, 0.08)
			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(72), 0, math.rad(18)), weight)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(42), 0, 0), weight)
			sword.Motor.Transform = CFrame.Angles(math.tau * t, math.rad(35), 0)
			return
		end

		-- 5) Ataque Básico Cuerpo a Cuerpo (Tajo Antimagia): combo alternante de 2 cortes amplios
		local slashElapsed = now - slashStartedAt
		if slashElapsed >= 0 and slashElapsed < slashDuration then
			setTrails(slashElapsed >= 0.04 and slashElapsed <= 0.25)
			refreshSwordEnergy("Slash_" .. tostring(isUnion), isUnion, isRanged, true)

			local windupEnd = 0.06
			local swingEnd = 0.20
			local weight = smoothEnvelope(slashElapsed, slashDuration, 0.03, 0.13)

			local sweepProgress: number
			if slashElapsed < windupEnd then
				sweepProgress = -(slashElapsed / windupEnd) * 0.25
			elseif slashElapsed < swingEnd then
				local p = (slashElapsed - windupEnd) / (swingEnd - windupEnd)
				sweepProgress = -0.25 + 1.25 * (1 - (1 - p) ^ 3)
			else
				sweepProgress = 1.0
			end

			-- Alterna tajo derecha->izquierda (slashSide = -1) y revés izquierda->derecha (slashSide = 1)
			local startYaw = -58 * slashSide
			local endYaw = 68 * slashSide
			local torsoYaw = math.rad(startYaw * 0.35 + (endYaw - startYaw) * 0.35 * sweepProgress)
			local armPitch = math.rad(78 - 18 * math.abs(sweepProgress))
			local armYaw = math.rad(startYaw + (endYaw - startYaw) * sweepProgress)
			local armRoll = math.rad(26 * slashSide)

			blendJointAdditive(joints.Waist, CFrame.Angles(math.rad(-8), torsoYaw, 0), weight)
			blendJoint(joints.RightShoulder, CFrame.Angles(armPitch, armYaw, armRoll), weight)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(22), 0, 0), weight)
			blendJoint(joints.RightWrist, CFrame.Angles(math.rad(-18), 0, 0), weight)
			blendJoint(joints.LeftShoulder, CFrame.Angles(math.rad(34), math.rad(-12 * slashSide), math.rad(-22)), weight * 0.7)
			blendJoint(joints.LeftElbow, CFrame.Angles(math.rad(42), 0, 0), weight * 0.7)

			sword.Motor.Transform = CFrame.Angles(math.rad(-14), math.rad(74 * slashSide), math.rad(-16 * sweepProgress))
			return
		end

		-- 6) Ataque Básico a Distancia (Ráfagas de Antimagia): latigazo diagonal veloz
		local burstElapsed = now - burstStartedAt
		if burstElapsed >= 0 and burstElapsed < burstDuration then
			setTrails(burstElapsed < 0.14)
			refreshSwordEnergy("Burst_" .. tostring(isUnion), isUnion, isRanged, true)

			local t = burstElapsed / burstDuration
			local snap = 1 - (1 - math.clamp(t * 1.4, 0, 1)) ^ 2
			local weight = smoothEnvelope(burstElapsed, burstDuration, 0.03, 0.08)

			blendJointAdditive(joints.Waist, CFrame.Angles(math.rad(-5), math.rad(16 * snap), 0), weight)
			blendJoint(joints.RightShoulder, CFrame.Angles(math.rad(92 - 34 * snap), math.rad(14 * snap), math.rad(20)), weight)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(24), 0, 0), weight)

			sword.Motor.Transform = CFrame.Angles(math.rad(-16 * snap), math.rad(45), math.rad(-12))
			return
		end

		-- 7) Guardia base (Idle / Walk / Run): si la espada está guardada en la espalda, conserva la marcha natural
		setTrails(false)
		if not shouldBeDrawn then
			return
		end
		refreshSwordEnergy("Idle_" .. tostring(isUnion) .. "_" .. tostring(isRanged), isUnion, isRanged, false)

		if isRanged then
			-- Guardia elevada frontal para disparar ráfagas
			local shoulderCF = CFrame.Angles(
				math.rad(44 - moveAlpha * 10 + breathe * 2),
				math.rad(-10),
				math.rad(18)
			)
			blendJoint(joints.RightShoulder, shoulderCF, 0.92)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(46 + breathe * 2), 0, 0), 0.92)
			blendJoint(joints.RightWrist, CFrame.Angles(math.rad(-8), 0, 0), 0.92)
			sword.Motor.Transform = CFrame.Angles(math.rad(-10), math.rad(24), math.rad(-8))
		else
			-- Guardia pesada cuerpo a cuerpo: espada inclinada atrás/lateral al correr y firme en reposo
			local shoulderCF = CFrame.Angles(
				math.rad(18 - moveAlpha * 28 + breathe * 2.5),
				math.rad(-12 - moveAlpha * 10),
				math.rad(24 + moveAlpha * 8)
			)
			blendJoint(joints.RightShoulder, shoulderCF, 0.90)
			blendJoint(joints.RightElbow, CFrame.Angles(math.rad(34 - moveAlpha * 10), 0, 0), 0.90)
			blendJoint(joints.RightWrist, CFrame.Angles(math.rad(-12), 0, 0), 0.90)
			sword.Motor.Transform = CFrame.Angles(math.rad(-16 - moveAlpha * 12), math.rad(18), math.rad(-14))
		end
	end

	function rig:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		setBackSwordVisible(true)
		spr.stop(sword.AuraL)
		spr.stop(sword.AuraR)
		spr.stop(sword.Light)
		spr.stop(sword.TornadoExt)
		spr.stop(sword.TornadoExtEdge)
		if sword.Motor.Parent then
			sword.Motor:Destroy()
		end
		if sword.Model.Parent then
			sword.Model:Destroy()
		end
	end

	return rig
end

return AntiMagicAnimator
