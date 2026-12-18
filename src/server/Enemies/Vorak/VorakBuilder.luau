--!strict
-- Constructor procedural de Vorak, el Soberano de Ceniza.
-- Genera un coloso rig R6 con Part, WedgePart y formas básicas (sin IDs externos),
-- corona flotante de brasas, vestimenta tradicional hakama desgarrada con marcas oscuras
-- y una campana gigante de hierro unida por cadena articulada mediante Motor6D.
-- Al finalizar el ensamblaje aplica Model:ScaleTo(3).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VorakConfig = require(Shared:WaitForChild("Configs"):WaitForChild("VorakConfig"))

export type VorakRig = {
	Model: Model,
	Humanoid: Humanoid,
	Animator: Animator,
	HumanoidRootPart: BasePart,
	Head: BasePart,
	Torso: BasePart,
	LeftArm: BasePart,
	RightArm: BasePart,
	LeftLeg: BasePart,
	RightLeg: BasePart,
	RootJoint: Motor6D,
	Neck: Motor6D,
	LeftShoulder: Motor6D,
	RightShoulder: Motor6D,
	LeftHip: Motor6D,
	RightHip: Motor6D,
	CrownMotor: Motor6D,
	ChainMotors: { Motor6D },
	BellMotor: Motor6D,
	BellBody: BasePart,
	CoreLight: PointLight,
	CrackParts: { BasePart },
	BaseC0: { [Motor6D]: CFrame },
}

local VorakBuilder = {}

-- suelda una pieza decorativa a su pieza base del rig
local function weldTo(basePart: BasePart, decorPart: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = basePart
	weld.Part1 = decorPart
	weld.Parent = decorPart
end

-- Crea un Part decorativo cumpliendo estrictamente: CanCollide/CanTouch/CanQuery = false, Massless = true
local function createDecorPart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	if shape then
		part.Shape = shape
	end
	part.Size = size
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = true
	part.Parent = parent
	return part
end

-- Crea un WedgePart decorativo sin colisiones ni masa
local function createDecorWedge(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = name
	wedge.Size = size
	wedge.Color = color
	wedge.Material = material
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Anchored = false
	wedge.CanCollide = false
	wedge.CanTouch = false
	wedge.CanQuery = false
	wedge.Massless = true
	wedge.CastShadow = true
	wedge.Parent = parent
	return wedge
end

-- Crea una pieza estructural del rig R6
local function createLimb(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.CanCollide = false
	part.Parent = parent
	return part
end

-- Crea un Motor6D posicionando inicialmente Part1 acorde a C0 y C1
local function createMotor6D(
	name: string,
	part0: BasePart,
	part1: BasePart,
	c0: CFrame,
	c1: CFrame,
	parent: Instance
): Motor6D
	part1.CFrame = part0.CFrame * c0 * c1:Inverse()
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = c0
	motor.C1 = c1
	motor.Parent = parent
	return motor
end

-- Coloca y suelda un Part decorativo con un offset relativo a basePart
local function attachBox(
	basePart: BasePart,
	parent: Instance,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local part = createDecorPart(name, size, color, material, parent, shape)
	part.CFrame = basePart.CFrame * offset
	weldTo(basePart, part)
	return part
end

-- Coloca y suelda un WedgePart decorativo con un offset relativo a basePart
local function attachWedge(
	basePart: BasePart,
	parent: Instance,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): WedgePart
	local wedge = createDecorWedge(name, size, color, material, parent)
	wedge.CFrame = basePart.CFrame * offset
	weldTo(basePart, wedge)
	return wedge
end

-- Construye el modelo completo de Vorak y aplica Model:ScaleTo(Scale)
function VorakBuilder.Build(spawnPosition: Vector3?): VorakRig
	local palette = VorakConfig.Appearance.Palette
	local crownCfg = VorakConfig.Appearance.Crown
	local weaponCfg = VorakConfig.Appearance.Weapon
	local scale = VorakConfig.Appearance.Scale

	local model = Instance.new("Model")
	model.Name = VorakConfig.Identity.Name

	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "Decor"
	decorFolder.Parent = model

	local crackParts: { BasePart } = {}
	local function registerCrack(part: BasePart)
		part.Name = "VorakCrack"
		part.Transparency = VorakConfig.Phases.Phase1CrackTransparency
		part.CastShadow = false
		table.insert(crackParts, part)
	end

	--------------------------------------------------------------------
	-- 1. RIG BASE R6 (COLOSO ANCHO DE HOMBROS Y PESADO)
	--------------------------------------------------------------------
	local originCF = CFrame.new(0, 12, 0)

	local hrp = createLimb("HumanoidRootPart", Vector3.new(2.0, 2.0, 1.0), palette.AshSkin, model)
	hrp.Transparency = 1
	hrp.CanCollide = false
	hrp.CFrame = originCF
	model.PrimaryPart = hrp

	local torso = createLimb("Torso", Vector3.new(2.35, 2.1, 1.15), palette.AshSkin, model)
	torso.CanCollide = true

	local head = createLimb("Head", Vector3.new(1.26, 1.26, 1.26), palette.AshSkin, model)
	head.CanCollide = true

	local leftArm = createLimb("Left Arm", Vector3.new(1.12, 2.05, 1.12), palette.AshSkin, model)
	local rightArm = createLimb("Right Arm", Vector3.new(1.12, 2.05, 1.12), palette.AshSkin, model)
	local leftLeg = createLimb("Left Leg", Vector3.new(1.06, 2.0, 1.06), palette.Charcoal, model)
	local rightLeg = createLimb("Right Leg", Vector3.new(1.06, 2.0, 1.06), palette.Charcoal, model)

	local rootJoint = createMotor6D("RootJoint", hrp, torso, CFrame.new(0, 0, 0), CFrame.new(0, 0, 0), hrp)
	local neck = createMotor6D("Neck", torso, head, CFrame.new(0, 1.05, 0), CFrame.new(0, -0.63, 0), torso)
	local leftShoulder = createMotor6D(
		"Left Shoulder",
		torso,
		leftArm,
		CFrame.new(-1.74, 0.52, 0),
		CFrame.new(0, 0.52, 0),
		torso
	)
	local rightShoulder = createMotor6D(
		"Right Shoulder",
		torso,
		rightArm,
		CFrame.new(1.74, 0.52, 0),
		CFrame.new(0, 0.52, 0),
		torso
	)
	local leftHip = createMotor6D("Left Hip", torso, leftLeg, CFrame.new(-0.58, -1.05, 0), CFrame.new(0, 1.0, 0), torso)
	local rightHip = createMotor6D("Right Hip", torso, rightLeg, CFrame.new(0.58, -1.05, 0), CFrame.new(0, 1.0, 0), torso)

	-- Attachment en la base de los pies para el aura de humo carmesí/negro y ceniza en el cliente
	local auraAttachment = Instance.new("Attachment")
	auraAttachment.Name = "AuraAttachment"
	auraAttachment.Position = Vector3.new(0, -2.95, 0)
	auraAttachment.Parent = hrp

	--------------------------------------------------------------------
	-- 2. CABEZA: ROSTRO MALDITO ESTILO SUKUNA Y CABELLO EN PUNTAS
	--------------------------------------------------------------------
	-- Ojos principales carmesí brillante y cejas fruncidas
	for _, side in ipairs({ -1, 1 }) do
		-- Esclerótica oscura / contorno del ojo
		attachBox(
			head,
			decorFolder,
			"EyeFrame",
			Vector3.new(0.32, 0.13, 0.06),
			CFrame.new(side * 0.27, 0.08, -0.62) * CFrame.Angles(0, 0, math.rad(-side * 8)),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
		-- Pupila Neon incandescente
		local mainEye = attachBox(
			head,
			decorFolder,
			"EyeGlow",
			Vector3.new(0.20, 0.08, 0.07),
			CFrame.new(side * 0.26, 0.08, -0.625) * CFrame.Angles(0, 0, math.rad(-side * 8)),
			palette.EmberNeon,
			Enum.Material.Neon
		)
		mainEye.CastShadow = false

		-- Segundo par de ojos malditos inferiores (rasgo Sukuna)
		attachBox(
			head,
			decorFolder,
			"SubEyeMark",
			Vector3.new(0.24, 0.06, 0.05),
			CFrame.new(side * 0.30, -0.07, -0.62) * CFrame.Angles(0, 0, math.rad(side * 12)),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
		local subEye = attachBox(
			head,
			decorFolder,
			"SubEyeNeon",
			Vector3.new(0.13, 0.035, 0.06),
			CFrame.new(side * 0.30, -0.07, -0.624) * CFrame.Angles(0, 0, math.rad(side * 12)),
			palette.EmberNeon,
			Enum.Material.Neon
		)
		registerCrack(subEye)

		-- Ceja oscura inclinada
		attachBox(
			head,
			decorFolder,
			"Brow",
			Vector3.new(0.36, 0.07, 0.07),
			CFrame.new(side * 0.25, 0.19, -0.625) * CFrame.Angles(0, 0, math.rad(side * 14)),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)

		-- Doble marca maldita en las mejillas/mandíbula
		attachBox(
			head,
			decorFolder,
			"CheekTattooUpper",
			Vector3.new(0.24, 0.055, 0.06),
			CFrame.new(side * 0.44, -0.19, -0.60) * CFrame.Angles(0, math.rad(-side * 18), math.rad(side * 18)),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
		attachBox(
			head,
			decorFolder,
			"CheekTattooLower",
			Vector3.new(0.22, 0.05, 0.06),
			CFrame.new(side * 0.44, -0.30, -0.60) * CFrame.Angles(0, math.rad(-side * 18), math.rad(side * 14)),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
	end

	-- Tatuaje central de la frente (rombo/tridente oscuro + fisura Neon oculta)
	attachBox(
		head,
		decorFolder,
		"ForeheadMarkCenter",
		Vector3.new(0.12, 0.24, 0.06),
		CFrame.new(0, 0.34, -0.62) * CFrame.Angles(0, 0, math.rad(45)),
		palette.Charcoal,
		Enum.Material.SmoothPlastic
	)
	for _, side in ipairs({ -1, 1 }) do
		attachBox(
			head,
			decorFolder,
			"ForeheadWing",
			Vector3.new(0.22, 0.055, 0.06),
			CFrame.new(side * 0.18, 0.35, -0.62) * CFrame.Angles(0, 0, math.rad(-side * 28)),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
	end
	-- Marca en el puente de la nariz y boca seria
	attachBox(
		head,
		decorFolder,
		"NoseMark",
		Vector3.new(0.09, 0.13, 0.06),
		CFrame.new(0, -0.04, -0.625),
		palette.Charcoal,
		Enum.Material.SmoothPlastic
	)
	attachBox(
		head,
		decorFolder,
		"MouthLine",
		Vector3.new(0.28, 0.045, 0.06),
		CFrame.new(0, -0.28, -0.622),
		palette.Charcoal,
		Enum.Material.SmoothPlastic
	)

	-- Base craneal del cabello rosado ceniza y corona de mechones puntiagudos (WedgePart)
	attachBox(
		head,
		decorFolder,
		"HairCapTop",
		Vector3.new(1.34, 0.36, 1.34),
		CFrame.new(0, 0.56, 0.04),
		palette.CursedHair,
		Enum.Material.SmoothPlastic
	)
	attachBox(
		head,
		decorFolder,
		"HairCapBack",
		Vector3.new(1.32, 0.96, 0.34),
		CFrame.new(0, 0.14, 0.56),
		palette.CursedHair,
		Enum.Material.SmoothPlastic
	)
	-- Puntas de cabello erizadas hacia arriba, costados y nuca
	local hairSpikeCount = 12
	for i = 1, hairSpikeCount do
		local angle = ((i - 1) / hairSpikeCount) * math.pi * 2
		-- Dejar despejada la frente frontal central, peinando las puntas frontales hacia arriba/atrás
		local isFront = math.cos(angle) < -0.45
		local radius = if isFront then 0.48 else 0.58
		local yPos = if isFront then 0.84 else 0.72
		local tiltOut = if isFront then math.rad(22) else math.rad(42)
		local spikePos = Vector3.new(math.sin(angle) * radius, yPos, math.cos(angle) * radius)
		local spikeCF = CFrame.new(spikePos)
			* CFrame.Angles(0, math.atan2(math.sin(angle), math.cos(angle)), 0)
			* CFrame.Angles(tiltOut, 0, 0)

		attachWedge(
			head,
			decorFolder,
			"HairSpike_" .. i,
			Vector3.new(0.36, 0.62, 0.32),
			spikeCF,
			palette.CursedHair,
			Enum.Material.SmoothPlastic
		)
	end
	-- Mechones centrales superiores adicionales para volumen anime
	for i = -1, 1 do
		attachWedge(
			head,
			decorFolder,
			"HairCrest_" .. (i + 2),
			Vector3.new(0.34, 0.68, 0.36),
			CFrame.new(i * 0.28, 0.92, 0.05) * CFrame.Angles(math.rad(-25), math.rad(i * 18), math.rad(-i * 16)),
			palette.CursedHair,
			Enum.Material.SmoothPlastic
		)
	end

	--------------------------------------------------------------------
	-- 3. TORSO Y BRAZOS: RELIEVE MUSCULAR, MARCAS SUKUNA Y GRIETAS NEON
	--------------------------------------------------------------------
	-- Placas pectorales esculpidas
	for _, side in ipairs({ -1, 1 }) do
		attachBox(
			torso,
			decorFolder,
			"Pectoral_" .. side,
			Vector3.new(0.98, 0.72, 0.16),
			CFrame.new(side * 0.54, 0.48, -0.55),
			palette.AshSkin,
			Enum.Material.SmoothPlastic
		)
		-- Líneas oscuras de clavícula y costillas (frontal y espalda)
		attachBox(
			torso,
			decorFolder,
			"CollarTattoo",
			Vector3.new(0.88, 0.11, 1.22),
			CFrame.new(side * 0.62, 0.88, 0) * CFrame.Angles(0, 0, math.rad(-side * 12)),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
		attachBox(
			torso,
			decorFolder,
			"RibTattooUpper",
			Vector3.new(0.46, 0.10, 1.21),
			CFrame.new(side * 0.86, 0.06, 0) * CFrame.Angles(0, 0, math.rad(side * 16)),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
		attachBox(
			torso,
			decorFolder,
			"RibTattooLower",
			Vector3.new(0.44, 0.10, 1.21),
			CFrame.new(side * 0.82, -0.24, 0) * CFrame.Angles(0, 0, math.rad(side * 12)),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
		-- Líneas verticales oscuras que recorren pecho y espalda
		attachBox(
			torso,
			decorFolder,
			"TorsoStripe",
			Vector3.new(0.11, 1.55, 1.20),
			CFrame.new(side * 0.78, 0.15, 0),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
	end

	-- Grieta vertical incandescente en el centro del pecho (brilla al máximo en Fase 3)
	local chestCrack = attachBox(
		torso,
		decorFolder,
		"VorakCrack",
		Vector3.new(0.10, 1.15, 0.08),
		CFrame.new(0, 0.30, -0.60),
		palette.EmberNeon,
		Enum.Material.Neon
	)
	registerCrack(chestCrack)

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "CoreEmberLight"
	coreLight.Color = palette.EmberNeon
	coreLight.Brightness = VorakConfig.Phases.Phase1LightBrightness
	coreLight.Range = 26
	coreLight.Parent = torso

	-- Tatuajes de anillos en ambos brazos + brazaletes/eslabones de hierro en muñecas
	local arms = {
		{ limb = leftArm, side = -1 },
		{ limb = rightArm, side = 1 },
	}
	for _, armInfo in ipairs(arms) do
		local arm = armInfo.limb
		local s = armInfo.side
		-- Anillos oscuros de hombro y bíceps (referencia Sukuna)
		attachBox(
			arm,
			decorFolder,
			"ShoulderRingOuter",
			Vector3.new(1.18, 0.13, 1.18),
			CFrame.new(0, 0.56, 0),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
		attachBox(
			arm,
			decorFolder,
			"ShoulderDot",
			Vector3.new(0.08, 0.28, 0.28),
			CFrame.new(s * 0.56, 0.76, 0),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
		attachBox(
			arm,
			decorFolder,
			"BicepBand1",
			Vector3.new(1.18, 0.13, 1.18),
			CFrame.new(0, 0.18, 0),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
		attachBox(
			arm,
			decorFolder,
			"BicepBand2",
			Vector3.new(1.18, 0.12, 1.18),
			CFrame.new(0, -0.06, 0),
			palette.Charcoal,
			Enum.Material.SmoothPlastic
		)
		-- Brazal pesado de hierro oscuro en el antebrazo con vena Neon
		attachBox(
			arm,
			decorFolder,
			"IronBracer",
			Vector3.new(1.22, 0.48, 1.22),
			CFrame.new(0, -0.62, 0),
			palette.DarkIron,
			Enum.Material.Metal
		)
		local armCrack = attachBox(
			arm,
			decorFolder,
			"VorakCrack",
			Vector3.new(1.24, 0.07, 1.24),
			CFrame.new(0, -0.62, 0),
			palette.EmberNeon,
			Enum.Material.Neon
		)
		registerCrack(armCrack)
	end

	--------------------------------------------------------------------
	-- 4. VESTIMENTA HAKAMA DESGARRADA Y FAJA OBI CARMESÍ
	--------------------------------------------------------------------
	-- Faja Obi carmesí alrededor de la cintura
	attachBox(
		torso,
		decorFolder,
		"CrimsonObiBelt",
		Vector3.new(2.52, 0.46, 1.34),
		CFrame.new(0, -0.82, 0),
		palette.Crimson,
		Enum.Material.Fabric
	)
	-- Nudo frontal del Obi y dos cintas largas colgantes
	attachBox(
		torso,
		decorFolder,
		"ObiKnot",
		Vector3.new(0.62, 0.42, 0.34),
		CFrame.new(0, -0.84, -0.72),
		palette.Crimson,
		Enum.Material.Fabric
	)
	for _, side in ipairs({ -1, 1 }) do
		attachBox(
			torso,
			decorFolder,
			"ObiRibbon",
			Vector3.new(0.36, 1.45, 0.12),
			CFrame.new(side * 0.28, -1.62, -0.78) * CFrame.Angles(math.rad(-8), 0, math.rad(-side * 12)),
			palette.Crimson,
			Enum.Material.Fabric
		)
		attachWedge(
			torso,
			decorFolder,
			"ObiRibbonTip",
			Vector3.new(0.36, 0.42, 0.12),
			CFrame.new(side * 0.43, -2.46, -0.86) * CFrame.Angles(math.rad(172), 0, math.rad(-side * 12)),
			palette.Charcoal,
			Enum.Material.Fabric
		)
	end

	-- Faldón Hakama acampanado soldado a cada pierna para acompañar la animación al caminar
	local legConfigs = {
		{ leg = leftLeg, side = -1 },
		{ leg = rightLeg, side = 1 },
	}
	for _, legInfo in ipairs(legConfigs) do
		local leg = legInfo.leg
		local s = legInfo.side

		-- Cuerpo principal plisado del hakama por pierna
		attachBox(
			leg,
			decorFolder,
			"HakamaCore",
			Vector3.new(1.36, 1.88, 1.44),
			CFrame.new(s * 0.08, 0.02, 0),
			palette.HakamaCloth,
			Enum.Material.Fabric
		)
		-- Cuña lateral acampanada (silueta trapezoidal ancha como en la referencia)
		attachWedge(
			leg,
			decorFolder,
			"HakamaSideFlare",
			Vector3.new(1.36, 1.92, 0.72),
			CFrame.new(s * 0.96, 0.0, 0) * CFrame.Angles(0, math.rad(-s * 90), 0),
			palette.HakamaCloth,
			Enum.Material.Fabric
		)
		-- Pliegue sombreado ceniza clara frontal y trasero
		attachWedge(
			leg,
			decorFolder,
			"HakamaFrontPleat",
			Vector3.new(1.12, 1.86, 0.45),
			CFrame.new(s * 0.08, -0.02, -0.84) * CFrame.Angles(0, math.rad(180), 0),
			palette.LightAsh,
			Enum.Material.Fabric
		)
		attachWedge(
			leg,
			decorFolder,
			"HakamaBackPleat",
			Vector3.new(1.12, 1.86, 0.45),
			CFrame.new(s * 0.08, -0.02, 0.84),
			palette.LightAsh,
			Enum.Material.Fabric
		)
		-- Forro interior carmesí desgarrado asomando a los lados
		attachWedge(
			leg,
			decorFolder,
			"CrimsonTatterSide",
			Vector3.new(0.85, 1.25, 0.34),
			CFrame.new(s * 1.16, 0.15, -0.15) * CFrame.Angles(0, math.rad(-s * 90), math.rad(s * 8)),
			palette.Crimson,
			Enum.Material.Fabric
		)
		-- Puntas quemadas color carbón en el borde inferior del hakama
		for t = -1, 1 do
			attachWedge(
				leg,
				decorFolder,
				"CharredHem_" .. (t + 2),
				Vector3.new(0.42, 0.48, 0.28),
				CFrame.new(s * 0.22 + t * 0.38, -0.78, -0.92) * CFrame.Angles(0, math.rad(180), 0),
				palette.Charcoal,
				Enum.Material.Slate
			)
			attachWedge(
				leg,
				decorFolder,
				"CharredHemBack_" .. (t + 2),
				Vector3.new(0.42, 0.48, 0.28),
				CFrame.new(s * 0.22 + t * 0.38, -0.78, 0.92),
				palette.Charcoal,
				Enum.Material.Slate
			)
		end
	end

	--------------------------------------------------------------------
	-- 5. CORONA FLOTANTE DE BRASAS (GIRO Y OSCILACIÓN EN EL CLIENTE)
	--------------------------------------------------------------------
	local crownPivot = createDecorPart(
		"CrownPivot",
		Vector3.new(0.2, 0.2, 0.2),
		palette.Charcoal,
		Enum.Material.SmoothPlastic,
		model
	)
	crownPivot.Transparency = 1

	local crownMotor = createMotor6D(
		"CrownMotor",
		head,
		crownPivot,
		CFrame.new(0, crownCfg.HeightAboveHead, 0),
		CFrame.new(0, 0, 0),
		head
	)

	-- Anillo segmentado de carbón volcánico con venas Neon
	local ringSegments = 12
	local ringRadius = crownCfg.RingRadius
	local chordLength = 2 * ringRadius * math.sin(math.pi / ringSegments) + 0.14

	for i = 1, ringSegments do
		local theta = ((i - 1) / ringSegments) * math.pi * 2
		local segPos = Vector3.new(math.cos(theta) * ringRadius, 0, math.sin(theta) * ringRadius)
		local segCF = CFrame.lookAt(segPos, Vector3.zero)

		attachBox(
			crownPivot,
			decorFolder,
			"CrownRingCharcoal_" .. i,
			Vector3.new(chordLength, 0.22, 0.24),
			segCF,
			palette.Charcoal,
			Enum.Material.Slate
		)
		local ringVein = attachBox(
			crownPivot,
			decorFolder,
			"VorakCrack",
			Vector3.new(chordLength * 0.82, 0.08, 0.27),
			segCF,
			palette.EmberNeon,
			Enum.Material.Neon
		)
		registerCrack(ringVein)
	end

	-- 8 a 12 fragmentos puntiagudos Neon tipo rombo/llama sobre el anillo
	local shardCount = math.clamp(crownCfg.ShardCount, 8, 12)
	for i = 1, shardCount do
		local theta = ((i - 1) / shardCount) * math.pi * 2
		local isTall = (i % 2 == 1)
		local shardH = if isTall then 0.44 else 0.30
		local shardW = if isTall then 0.24 else 0.18
		local radialPos = Vector3.new(math.cos(theta) * ringRadius, 0.26 + shardH * 0.35, math.sin(theta) * ringRadius)
		local lookCenter = CFrame.lookAt(radialPos, Vector3.new(0, radialPos.Y, 0))

		-- Punta superior del rombo Neon
		local topShard = attachWedge(
			crownPivot,
			decorFolder,
			"CrownShardTop_" .. i,
			Vector3.new(0.14, shardH, shardW),
			lookCenter * CFrame.new(0, shardH * 0.5, 0),
			palette.EmberNeon,
			Enum.Material.Neon
		)
		topShard.CastShadow = false

		-- Punta inferior invertida del rombo Neon
		local bottomShard = attachWedge(
			crownPivot,
			decorFolder,
			"CrownShardBottom_" .. i,
			Vector3.new(0.14, shardH * 0.55, shardW),
			lookCenter * CFrame.new(0, -shardH * 0.275, 0) * CFrame.Angles(0, 0, math.rad(180)),
			palette.EmberNeon,
			Enum.Material.Neon
		)
		bottomShard.CastShadow = false
	end

	--------------------------------------------------------------------
	-- 6. ARMA: CADENA DE ESLABONES GRUESOS (MOTOR6D) Y CAMPANA GIGANTE
	--------------------------------------------------------------------
	-- Argolla de hierro en la mano derecha como anclaje del primer Motor6D de la cadena
	local handGrip = attachBox(
		rightArm,
		decorFolder,
		"ChainHandShackle",
		Vector3.new(1.26, 0.24, 1.26),
		CFrame.new(0, -0.92, 0),
		palette.DarkIron,
		Enum.Material.Metal
	)

	local chainMotors: { Motor6D } = {}
	local prevChainAnchor: BasePart = handGrip
	local segLen = weaponCfg.SegmentLength

	for i = 1, weaponCfg.ChainSegments do
		local segCarrier = createDecorPart(
			"ChainSeg_" .. i,
			Vector3.new(0.24, segLen, 0.24),
			palette.DarkIron,
			Enum.Material.Metal,
			model
		)
		segCarrier.Transparency = 1

		local c0 = if i == 1
			then CFrame.new(0.25, -0.10, -0.10) * CFrame.Angles(math.rad(-14), 0, math.rad(22))
			else CFrame.new(0, -segLen * 0.5, 0) * CFrame.Angles(math.rad(4), 0, math.rad(5))
		local c1 = CFrame.new(0, segLen * 0.5, 0)

		local chainMotor = createMotor6D("ChainMotor_" .. i, prevChainAnchor, segCarrier, c0, c1, prevChainAnchor)
		table.insert(chainMotors, chainMotor)

		-- Construcción visual de un eslabón grueso cerrado (4 barras formando óvalo rectangular, rotado 90° en pares)
		local linkRot = if i % 2 == 0 then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
		for _, side in ipairs({ -1, 1 }) do
			attachBox(
				segCarrier,
				decorFolder,
				"ChainLinkSide",
				Vector3.new(0.14, segLen * 0.92, 0.14),
				linkRot * CFrame.new(side * 0.17, 0, 0),
				palette.DarkIron,
				Enum.Material.Metal
			)
			attachBox(
				segCarrier,
				decorFolder,
				"ChainLinkCap",
				Vector3.new(0.46, 0.15, 0.15),
				linkRot * CFrame.new(0, side * (segLen * 0.40), 0),
				palette.DarkIron,
				Enum.Material.Metal
			)
		end

		prevChainAnchor = segCarrier
	end

	-- Raíz articulada de la Campana Gigante de Hierro (casi del tamaño del torso)
	local bellH = weaponCfg.BellHeight
	local upperR = weaponCfg.BellUpperRadius
	local lowerR = weaponCfg.BellLowerRadius

	local bellBody = createDecorPart(
		"BellBody",
		Vector3.new(bellH * 0.68, upperR * 1.65, upperR * 1.65),
		palette.DarkIron,
		Enum.Material.Metal,
		model,
		Enum.PartType.Cylinder
	)

	local bellMotor = createMotor6D(
		"BellMotor",
		prevChainAnchor,
		bellBody,
		CFrame.new(0, -segLen * 0.5, 0),
		CFrame.new(0, bellH * 0.48, 0) * CFrame.Angles(0, 0, math.rad(90)),
		prevChainAnchor
	)

	-- El cilindro base tiene su eje X apuntando hacia arriba por el C1 rotado 90° en Z;
	-- creamos un pivote vertical alineado (Y hacia arriba) para ensamblar la campana cómodamente.
	local bellFrame = createDecorPart(
		"BellFrame",
		Vector3.new(0.2, 0.2, 0.2),
		palette.DarkIron,
		Enum.Material.Metal,
		decorFolder
	)
	bellFrame.Transparency = 1
	bellFrame.CFrame = bellBody.CFrame * CFrame.Angles(0, 0, math.rad(-90))
	weldTo(bellBody, bellFrame)

	-- Asa / argolla superior pesada de la campana
	for _, side in ipairs({ -1, 1 }) do
		attachBox(
			bellFrame,
			decorFolder,
			"BellShacklePillar",
			Vector3.new(0.22, 0.52, 0.22),
			CFrame.new(side * 0.32, bellH * 0.46, 0),
			palette.DarkIron,
			Enum.Material.Metal
		)
	end
	attachBox(
		bellFrame,
		decorFolder,
		"BellShackleTop",
		Vector3.new(0.86, 0.22, 0.24),
		CFrame.new(0, bellH * 0.68, 0),
		palette.DarkIron,
		Enum.Material.Metal
	)

	-- Cúpula superior redondeada de la campana
	attachBox(
		bellFrame,
		decorFolder,
		"BellDome",
		Vector3.new(upperR * 1.62, upperR * 0.95, upperR * 1.62),
		CFrame.new(0, bellH * 0.24, 0),
		palette.DarkIron,
		Enum.Material.Metal,
		Enum.PartType.Ball
	)

	-- Falda acampanada mediante 12 cuñas radiales de hierro oscuro + grabados carmesí
	local bellFacets = 12
	local skirtW = 2 * lowerR * math.sin(math.pi / bellFacets) + 0.16
	for i = 1, bellFacets do
		local theta = ((i - 1) / bellFacets) * math.pi * 2
		local midRadius = (upperR * 0.72 + lowerR * 0.88) * 0.5
		local pos = Vector3.new(math.cos(theta) * midRadius, -bellH * 0.14, math.sin(theta) * midRadius)
		local lookOut = CFrame.lookAt(pos, pos + Vector3.new(math.cos(theta), 0, math.sin(theta)))

		attachWedge(
			bellFrame,
			decorFolder,
			"BellSkirt_" .. i,
			Vector3.new(skirtW, bellH * 0.72, lowerR - upperR * 0.55),
			lookOut * CFrame.Angles(0, math.rad(180), 0),
			palette.DarkIron,
			Enum.Material.Metal
		)

		-- Grabados rúnicos carmesí alrededor de la campana (fiel a la cenefa ornamentada de la referencia)
		attachBox(
			bellFrame,
			decorFolder,
			"BellCrimsonEngraving_" .. i,
			Vector3.new(skirtW * 0.78, 0.24, 0.10),
			lookOut * CFrame.new(0, -0.10, 0.20) * CFrame.Angles(math.rad(-22), 0, 0),
			palette.Crimson,
			Enum.Material.Metal
		)
		if i % 2 == 0 then
			local runeEmber = attachBox(
				bellFrame,
				decorFolder,
				"VorakCrack",
				Vector3.new(0.12, 0.20, 0.11),
				lookOut * CFrame.new(0, -0.10, 0.21) * CFrame.Angles(math.rad(-22), 0, math.rad(45)),
				palette.EmberNeon,
				Enum.Material.Neon
			)
			registerCrack(runeEmber)
		end
	end

	-- Labio/borde inferior ancho de la campana + cavidad oscura + badajo incandescente
	attachBox(
		bellFrame,
		decorFolder,
		"BellLowerRim",
		Vector3.new(0.26, lowerR * 1.98, lowerR * 1.98),
		CFrame.new(0, -bellH * 0.48, 0) * CFrame.Angles(0, 0, math.rad(90)),
		palette.DarkIron,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	attachBox(
		bellFrame,
		decorFolder,
		"BellCrimsonRimBand",
		Vector3.new(0.12, lowerR * 2.02, lowerR * 2.02),
		CFrame.new(0, -bellH * 0.41, 0) * CFrame.Angles(0, 0, math.rad(90)),
		palette.Crimson,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	attachBox(
		bellFrame,
		decorFolder,
		"BellHollowInterior",
		Vector3.new(0.14, lowerR * 1.72, lowerR * 1.72),
		CFrame.new(0, -bellH * 0.50, 0) * CFrame.Angles(0, 0, math.rad(90)),
		palette.Charcoal,
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	local clapper = attachBox(
		bellFrame,
		decorFolder,
		"BellClapper",
		Vector3.new(0.46, 0.46, 0.46),
		CFrame.new(0, -bellH * 0.55, 0),
		palette.EmberNeon,
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	registerCrack(clapper)

	--------------------------------------------------------------------
	-- 7. HUMANOID + ANIMATOR Y ESCALADO COLOSO 3X (Model:ScaleTo(3))
	--------------------------------------------------------------------
	local humanoid = Instance.new("Humanoid")
	humanoid.Name = "Humanoid"
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.MaxHealth = VorakConfig.Stats.MaxHealth
	humanoid.Health = VorakConfig.Stats.MaxHealth
	humanoid.WalkSpeed = VorakConfig.Stats.WalkSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = humanoid

	-- Escalar todo el coloso R6 x3 tal como exige la especificación
	model:ScaleTo(scale)

	-- Posicionar de modo que las plantas de los pies escalados (3 * 3.05 = 9.15 studs bajo HRP) apoyen exactamente en el suelo
	if spawnPosition then
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		rayParams.FilterDescendantsInstances = { model }
		rayParams.RespectCanCollide = true

		local floorHit = workspace:Raycast(spawnPosition + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), rayParams)
		local floorY = if floorHit then floorHit.Position.Y else spawnPosition.Y
		local footOffset = 3.08 * scale
		model:PivotTo(CFrame.new(Vector3.new(spawnPosition.X, floorY + footOffset, spawnPosition.Z)))
	end

	-- Capturar los C0 base YA ESCALADOS para que las animaciones procedurales por Motor6D conserven las proporciones 3x
	local baseC0: { [Motor6D]: CFrame } = {
		[rootJoint] = rootJoint.C0,
		[neck] = neck.C0,
		[leftShoulder] = leftShoulder.C0,
		[rightShoulder] = rightShoulder.C0,
		[leftHip] = leftHip.C0,
		[rightHip] = rightHip.C0,
		[crownMotor] = crownMotor.C0,
		[bellMotor] = bellMotor.C0,
	}
	for _, cm in ipairs(chainMotors) do
		baseC0[cm] = cm.C0
	end

	model:SetAttribute("IsVorakBoss", true)
	model:SetAttribute("VorakPhase", 1)
	model:SetAttribute("VorakState", "Idle")

	return {
		Model = model,
		Humanoid = humanoid,
		Animator = animator,
		HumanoidRootPart = hrp,
		Head = head,
		Torso = torso,
		LeftArm = leftArm,
		RightArm = rightArm,
		LeftLeg = leftLeg,
		RightLeg = rightLeg,
		RootJoint = rootJoint,
		Neck = neck,
		LeftShoulder = leftShoulder,
		RightShoulder = rightShoulder,
		LeftHip = leftHip,
		RightHip = rightHip,
		CrownMotor = crownMotor,
		ChainMotors = chainMotors,
		BellMotor = bellMotor,
		BellBody = bellBody,
		CoreLight = coreLight,
		CrackParts = crackParts,
		BaseC0 = baseC0,
	}
end

return VorakBuilder
