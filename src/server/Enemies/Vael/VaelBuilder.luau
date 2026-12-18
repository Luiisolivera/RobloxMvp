--!strict
-- Constructor procedural de Vael, el Soberano del Abismo.
-- Construye un rig R6 gigante (Model:ScaleTo(3)) usando exclusivamente Part y WedgePart:
--   - Cabeza con rostro visible, grietas, marcas verticales, ojos violeta brillante, cabello blanco largo y 2 cuernos negros curvados.
--   - Torso musculoso con marcas oscuras y núcleo gravitacional en el pecho.
--   - Brazos largos y musculosos con manos grandes de dedos largos (sin armas).
--   - Túnica negra desgarrada multicapa con interior violeta oscuro (sin símbolos ni emblemas).
--   - Dos enormes alas demoníacas negras desgarradas articuladas con Motor6D.
--   - Corona gravitacional flotante detrás de la cabeza con anillos secundarios para Fase 3.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VaelConfig = require(Shared:WaitForChild("Configs"):WaitForChild("VaelConfig"))

export type VaelRig = {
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
	SecondaryCrownMotor: Motor6D,
	LeftWingMotor: Motor6D,
	RightWingMotor: Motor6D,
	CorePart: BasePart,
	CoreHalo: BasePart,
	CoreLight: PointLight,
	EyeParts: { BasePart },
	SecondaryCrownParts: { BasePart },
	Phase3RingParts: { BasePart },
	BaseC0: { [Motor6D]: CFrame },
}

local VaelBuilder = {}

local function weldTo(basePart: BasePart, decorPart: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = basePart
	weld.Part1 = decorPart
	weld.Parent = decorPart
end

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

local function createMotor(
	name: string,
	part0: BasePart,
	part1: BasePart,
	c0: CFrame,
	c1: CFrame,
	baseC0Map: { [Motor6D]: CFrame }
): Motor6D
	part1.CFrame = part0.CFrame * c0 * c1:Inverse()
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = c0
	motor.C1 = c1
	motor.Parent = part0
	baseC0Map[motor] = c0
	return motor
end

local function buildHeadDetails(
	head: BasePart,
	decorFolder: Folder,
	eyeParts: { BasePart }
)
	local pal = VaelConfig.Palette

	-- Ojos estrechos con iris violeta brillante y sombra oscura
	for _, side in ipairs({ -1, 1 }) do
		local eyeSocket = createDecorPart(
			if side == -1 then "LeftEyeSocket" else "RightEyeSocket",
			Vector3.new(0.28, 0.14, 0.08),
			pal.AbyssalBlack,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		eyeSocket.CFrame = head.CFrame * CFrame.new(side * 0.23, 0.10, -0.58) * CFrame.Angles(0, 0, side * -0.18)
		weldTo(head, eyeSocket)

		local eyeAccent = createDecorPart(
			if side == -1 then "LeftEyeAccent" else "RightEyeAccent",
			Vector3.new(0.24, 0.09, 0.09),
			pal.DarkEyeRed,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		eyeAccent.CFrame = head.CFrame * CFrame.new(side * 0.23, 0.10, -0.585) * CFrame.Angles(0, 0, side * -0.18)
		weldTo(head, eyeAccent)

		local iris = createDecorPart(
			if side == -1 then "LeftEyeIris" else "RightEyeIris",
			Vector3.new(0.11, 0.075, 0.10),
			pal.GravityGlow,
			Enum.Material.Neon,
			decorFolder
		)
		iris.CFrame = head.CFrame * CFrame.new(side * 0.22, 0.10, -0.59)
		weldTo(head, iris)
		table.insert(eyeParts, iris)

		-- Ceja fría y angulada
		local brow = createDecorPart(
			if side == -1 then "LeftBrow" else "RightBrow",
			Vector3.new(0.32, 0.07, 0.11),
			pal.PaleDemonSkin,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		brow.CFrame = head.CFrame * CFrame.new(side * 0.23, 0.20, -0.58) * CFrame.Angles(0, 0, side * -0.22)
		weldTo(head, brow)

		-- Marcas oscuras verticales alrededor de los ojos
		local verticalMark = createDecorPart(
			if side == -1 then "LeftEyeMark" else "RightEyeMark",
			Vector3.new(0.045, 0.42, 0.04),
			pal.AbyssalBlack,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		verticalMark.CFrame = head.CFrame * CFrame.new(side * 0.24, 0.02, -0.595) * CFrame.Angles(0, 0, side * 0.06)
		weldTo(head, verticalMark)

		-- Grietas sobrenaturales en frente y mejillas
		local cheekCrack = createDecorPart(
			if side == -1 then "LeftCheekCrack" else "RightCheekCrack",
			Vector3.new(0.03, 0.28, 0.03),
			pal.ViolaceousGray,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		cheekCrack.CFrame = head.CFrame * CFrame.new(side * 0.40, -0.14, -0.57) * CFrame.Angles(0, 0, side * -0.35)
		weldTo(head, cheekCrack)
	end

	-- Grieta vertical en la frente
	local foreheadCrack = createDecorPart(
		"ForeheadCrack",
		Vector3.new(0.035, 0.26, 0.03),
		pal.AbyssalBlack,
		Enum.Material.SmoothPlastic,
		decorFolder
	)
	foreheadCrack.CFrame = head.CFrame * CFrame.new(0.06, 0.36, -0.59) * CFrame.Angles(0, 0, 0.22)
	weldTo(head, foreheadCrack)

	-- Dos grandes cuernos negros curvados hacia arriba
	for _, side in ipairs({ -1, 1 }) do
		local hornSegments = {
			{ pos = Vector3.new(side * 0.42, 0.56, -0.05), size = Vector3.new(0.28, 0.50, 0.28), rot = Vector3.new(-0.15, 0, side * -0.58) },
			{ pos = Vector3.new(side * 0.70, 0.96, -0.02), size = Vector3.new(0.22, 0.52, 0.22), rot = Vector3.new(-0.12, 0, side * -0.22) },
			{ pos = Vector3.new(side * 0.78, 1.42, 0.05), size = Vector3.new(0.16, 0.50, 0.16), rot = Vector3.new(-0.08, 0, side * 0.18) },
			{ pos = Vector3.new(side * 0.66, 1.84, 0.12), size = Vector3.new(0.10, 0.44, 0.10), rot = Vector3.new(0.05, 0, side * 0.42) },
		}
		for idx, seg in ipairs(hornSegments) do
			local hornSeg = createDecorPart(
				string.format("Horn_%d_%d", side, idx),
				seg.size,
				pal.AbyssalBlack,
				Enum.Material.Metal,
				decorFolder
			)
			hornSeg.CFrame = head.CFrame * CFrame.new(seg.pos) * CFrame.Angles(seg.rot.X, seg.rot.Y, seg.rot.Z)
			weldTo(head, hornSeg)
		end
	end

	-- Cabello largo, blanco y desordenado (sin cubrir el rostro)
	local hairCrown = createDecorPart(
		"HairCrown",
		Vector3.new(1.30, 0.36, 1.28),
		pal.SpectralWhite,
		Enum.Material.SmoothPlastic,
		decorFolder
	)
	hairCrown.CFrame = head.CFrame * CFrame.new(0, 0.46, 0.06)
	weldTo(head, hairCrown)

	-- Mechones frontales laterales enmarcando el rostro
	for _, side in ipairs({ -1, 1 }) do
		local frontStrand = createDecorWedge(
			if side == -1 then "HairFrontL" else "HairFrontR",
			Vector3.new(0.22, 1.35, 0.32),
			pal.SpectralWhite,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		frontStrand.CFrame = head.CFrame * CFrame.new(side * 0.64, -0.10, -0.22) * CFrame.Angles(0.08, 0, side * -0.14)
		weldTo(head, frontStrand)

		local sideLock = createDecorWedge(
			if side == -1 then "HairSideL" else "HairSideR",
			Vector3.new(0.32, 2.35, 0.48),
			pal.SpectralWhite,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		sideLock.CFrame = head.CFrame * CFrame.new(side * 0.72, -0.82, 0.14) * CFrame.Angles(0.10, 0, side * -0.12)
		weldTo(head, sideLock)
	end

	-- Cascada trasera larga y desordenada
	for i = -3, 3 do
		local length = 3.2 - math.abs(i) * 0.25
		local backStrand = createDecorWedge(
			"HairBack_" .. tostring(i),
			Vector3.new(0.28, length, 0.38),
			pal.SpectralWhite,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		backStrand.CFrame = head.CFrame
			* CFrame.new(i * 0.21, -1.15 - math.abs(i) * 0.05, 0.56 + (i % 2) * 0.08)
			* CFrame.Angles(0.20, i * 0.05, i * -0.06)
		weldTo(head, backStrand)
	end
end

local function buildTorsoAndTunic(
	torso: BasePart,
	decorFolder: Folder
): (BasePart, BasePart, PointLight)
	local pal = VaelConfig.Palette

	-- Pecho descubierto musculoso y estilizado (hombros anchos, cintura estrecha)
	for _, side in ipairs({ -1, 1 }) do
		local pec = createDecorPart(
			if side == -1 then "LeftPec" else "RightPec",
			Vector3.new(1.18, 0.92, 0.42),
			pal.PaleDemonSkin,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		pec.CFrame = torso.CFrame * CFrame.new(side * 0.62, 0.62, -0.50) * CFrame.Angles(0.06, side * -0.10, 0)
		weldTo(torso, pec)

		local trap = createDecorWedge(
			if side == -1 then "LeftTrap" else "RightTrap",
			Vector3.new(0.62, 0.55, 0.95),
			pal.PaleDemonSkin,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		trap.CFrame = torso.CFrame * CFrame.new(side * 0.65, 1.25, 0) * CFrame.Angles(0, side * math.pi / 2, 0)
		weldTo(torso, trap)

		-- Marcas negras que recorren el torso desde el centro del pecho
		local chestMarkUpper = createDecorPart(
			if side == -1 then "ChestMarkUpperL" else "ChestMarkUpperR",
			Vector3.new(0.08, 0.95, 0.06),
			pal.AbyssalBlack,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		chestMarkUpper.CFrame = torso.CFrame * CFrame.new(side * 0.58, 0.72, -0.71) * CFrame.Angles(0, 0, side * -0.68)
		weldTo(torso, chestMarkUpper)

		local chestMarkLower = createDecorPart(
			if side == -1 then "ChestMarkLowerL" else "ChestMarkLowerR",
			Vector3.new(0.07, 0.85, 0.06),
			pal.AbyssalBlack,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		chestMarkLower.CFrame = torso.CFrame * CFrame.new(side * 0.44, -0.10, -0.64) * CFrame.Angles(0, 0, side * 0.36)
		weldTo(torso, chestMarkLower)
	end

	-- Núcleo circular oscuro en el centro del pecho
	local corePart = createDecorPart(
		"ChestGravityCore",
		Vector3.new(0.28, 0.76, 0.76),
		pal.AbyssalBlack,
		Enum.Material.SmoothPlastic,
		decorFolder,
		Enum.PartType.Cylinder
	)
	corePart.CFrame = torso.CFrame * CFrame.new(0, 0.42, -0.66) * CFrame.Angles(0, math.pi / 2, 0)
	weldTo(torso, corePart)

	local coreHalo = createDecorPart(
		"ChestCoreHalo",
		Vector3.new(0.16, 0.92, 0.92),
		pal.GravityGlow,
		Enum.Material.Neon,
		decorFolder,
		Enum.PartType.Cylinder
	)
	coreHalo.CFrame = torso.CFrame * CFrame.new(0, 0.42, -0.62) * CFrame.Angles(0, math.pi / 2, 0)
	weldTo(torso, coreHalo)

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "GravityCoreLight"
	coreLight.Color = pal.GravityGlow
	coreLight.Brightness = VaelConfig.Visuals.Core.IdleBrightness
	coreLight.Range = VaelConfig.Visuals.Core.IdleRange
	coreLight.Parent = coreHalo

	-- Faja / cintura de la túnica (transición torso -> túnica negra desgarrada)
	local waistWrap = createDecorPart(
		"TunicWaist",
		Vector3.new(2.25, 0.85, 1.38),
		pal.AbyssalBlack,
		Enum.Material.Fabric,
		decorFolder
	)
	waistWrap.CFrame = torso.CFrame * CFrame.new(0, -0.82, 0)
	weldTo(torso, waistWrap)

	-- Enorme túnica negra desgarrada multicapa con interior violeta oscuro (sin símbolos)
	local panelCount = 12
	for i = 1, panelCount do
		local angle = ((i - 1) / panelCount) * math.pi * 2
		local radius = 1.15
		local x = math.sin(angle) * radius
		local z = math.cos(angle) * radius * 0.78

		-- Capa exterior negra desgarrada
		local outerFlap = createDecorWedge(
			"TunicOuter_" .. tostring(i),
			Vector3.new(0.95, 3.15 + (i % 2) * 0.35, 0.24),
			pal.AbyssalBlack,
			Enum.Material.Fabric,
			decorFolder
		)
		outerFlap.CFrame = torso.CFrame
			* CFrame.new(x * 1.15, -2.15, z * 1.15)
			* CFrame.Angles(0, angle, 0)
			* CFrame.Angles(0.24, 0, 0)
		weldTo(torso, outerFlap)

		-- Interior violeta oscuro visible entre los desgarros
		local innerFlap = createDecorWedge(
			"TunicInner_" .. tostring(i),
			Vector3.new(0.75, 2.75, 0.16),
			pal.DarkViolet,
			Enum.Material.Fabric,
			decorFolder
		)
		innerFlap.CFrame = torso.CFrame
			* CFrame.new(x * 0.96, -2.02, z * 0.96)
			* CFrame.Angles(0, angle + 0.16, 0)
			* CFrame.Angles(0.18, 0, 0)
		weldTo(torso, innerFlap)
	end

	return corePart, coreHalo, coreLight
end

local function buildArmDetails(arm: BasePart, side: number, decorFolder: Folder)
	local pal = VaelConfig.Palette

	-- Hombro ancho musculoso
	local deltoid = createDecorPart(
		if side == -1 then "LeftDeltoid" else "RightDeltoid",
		Vector3.new(1.22, 1.05, 1.22),
		pal.PaleDemonSkin,
		Enum.Material.SmoothPlastic,
		decorFolder,
		Enum.PartType.Ball
	)
	deltoid.CFrame = arm.CFrame * CFrame.new(side * 0.08, 0.95, 0)
	weldTo(arm, deltoid)

	-- Antebrazo marcado
	local forearm = createDecorPart(
		if side == -1 then "LeftForearm" else "RightForearm",
		Vector3.new(1.04, 1.18, 1.04),
		pal.PaleDemonSkin,
		Enum.Material.SmoothPlastic,
		decorFolder
	)
	forearm.CFrame = arm.CFrame * CFrame.new(0, -0.58, 0)
	weldTo(arm, forearm)

	-- Marcas oscuras en hombro y antebrazo
	local shoulderMark = createDecorPart(
		if side == -1 then "LeftShoulderMark" else "RightShoulderMark",
		Vector3.new(1.12, 0.14, 1.12),
		pal.AbyssalBlack,
		Enum.Material.SmoothPlastic,
		decorFolder
	)
	shoulderMark.CFrame = arm.CFrame * CFrame.new(0, 0.55, 0)
	weldTo(arm, shoulderMark)

	local forearmMark = createDecorPart(
		if side == -1 then "LeftForearmMark" else "RightForearmMark",
		Vector3.new(1.08, 0.16, 1.08),
		pal.AbyssalBlack,
		Enum.Material.SmoothPlastic,
		decorFolder
	)
	forearmMark.CFrame = arm.CFrame * CFrame.new(0, -0.55, 0) * CFrame.Angles(0, 0, side * 0.18)
	weldTo(arm, forearmMark)

	-- Mano grande con dedos largos (sin armas)
	local palm = createDecorPart(
		if side == -1 then "LeftPalm" else "RightPalm",
		Vector3.new(0.86, 0.42, 0.86),
		pal.PaleDemonSkin,
		Enum.Material.SmoothPlastic,
		decorFolder
	)
	palm.CFrame = arm.CFrame * CFrame.new(0, -1.35, 0)
	weldTo(arm, palm)

	for f = -2, 2 do
		local finger = createDecorPart(
			string.format("Finger_%d_%d", side, f),
			Vector3.new(0.12, 0.58 - math.abs(f) * 0.05, 0.14),
			pal.PaleDemonSkin,
			Enum.Material.SmoothPlastic,
			decorFolder
		)
		finger.CFrame = arm.CFrame * CFrame.new(side * 0.16, -1.72, f * 0.17) * CFrame.Angles(0, 0, side * -0.18)
		weldTo(arm, finger)
	end
end

local function buildWing(
	torso: BasePart,
	side: number,
	model: Model,
	baseC0Map: { [Motor6D]: CFrame }
): Motor6D
	local pal = VaelConfig.Palette
	local root = createDecorPart(
		if side == -1 then "LeftWingRoot" else "RightWingRoot",
		Vector3.new(0.35, 0.35, 0.35),
		pal.AbyssalBlack,
		Enum.Material.SmoothPlastic,
		model
	)
	root.Transparency = 1

	local c0 = CFrame.new(side * 0.55, 0.72, 0.72) * CFrame.Angles(0.08, side * -0.32, side * 0.12)
	local motor = createMotor(
		if side == -1 then "LeftWingMotor" else "RightWingMotor",
		torso,
		root,
		c0,
		CFrame.new(),
		baseC0Map
	)

	-- Espina principal del ala demoníaca (no de ángel)
	local upperBone = createDecorPart(
		"WingUpperBone_" .. tostring(side),
		Vector3.new(2.2, 0.28, 0.26),
		pal.AbyssalBlack,
		Enum.Material.Metal,
		model
	)
	upperBone.CFrame = root.CFrame * CFrame.new(side * 1.15, 0.75, 0.25) * CFrame.Angles(0, side * -0.22, side * 0.58)
	weldTo(root, upperBone)

	local outerBone = createDecorPart(
		"WingOuterBone_" .. tostring(side),
		Vector3.new(2.6, 0.22, 0.22),
		pal.AbyssalBlack,
		Enum.Material.Metal,
		model
	)
	outerBone.CFrame = root.CFrame * CFrame.new(side * 2.75, 1.05, 0.58) * CFrame.Angles(0, side * -0.28, side * -0.26)
	weldTo(root, outerBone)

	-- Membrana negra desgarrada con zonas consumidas por energía gravitacional violeta
	local membraneSpecs = {
		{ pos = Vector3.new(side * 1.25, 0.10, 0.32), size = Vector3.new(0.14, 2.55, 1.45), rot = Vector3.new(0.1, side * 1.35, side * 0.15), glow = false },
		{ pos = Vector3.new(side * 2.35, 0.15, 0.55), size = Vector3.new(0.14, 2.85, 1.30), rot = Vector3.new(0.1, side * 1.32, side * -0.10), glow = false },
		{ pos = Vector3.new(side * 3.30, 0.05, 0.75), size = Vector3.new(0.12, 2.30, 1.05), rot = Vector3.new(0.1, side * 1.28, side * -0.25), glow = true },
	}
	for idx, spec in ipairs(membraneSpecs) do
		local blade = createDecorWedge(
			string.format("WingBlade_%d_%d", side, idx),
			spec.size,
			if spec.glow then pal.GravityViolet else pal.AbyssalBlack,
			if spec.glow then Enum.Material.Neon else Enum.Material.Fabric,
			model
		)
		blade.CFrame = root.CFrame * CFrame.new(spec.pos) * CFrame.Angles(spec.rot.X, spec.rot.Y, spec.rot.Z)
		weldTo(root, blade)
	end

	-- Púa superior del ala
	local apexSpike = createDecorWedge(
		"WingApexSpike_" .. tostring(side),
		Vector3.new(0.24, 1.15, 0.36),
		pal.AbyssalBlack,
		Enum.Material.Metal,
		model
	)
	apexSpike.CFrame = root.CFrame * CFrame.new(side * 2.05, 1.85, 0.44) * CFrame.Angles(0, 0, side * -0.35)
	weldTo(root, apexSpike)

	return motor
end

local function buildGravityCrown(
	head: BasePart,
	model: Model,
	baseC0Map: { [Motor6D]: CFrame },
	secondaryCrownParts: { BasePart }
): (Motor6D, Motor6D)
	local pal = VaelConfig.Palette

	local crownHub = createDecorPart(
		"GravityCrownHub",
		Vector3.new(0.25, 0.25, 0.25),
		pal.AbyssalBlack,
		Enum.Material.Metal,
		model
	)
	crownHub.Transparency = 1
	local crownMotor = createMotor(
		"CrownMotor",
		head,
		crownHub,
		CFrame.new(0, 0.55, 0.92),
		CFrame.new(),
		baseC0Map
	)

	-- Anillo metálico negro principal detrás de la cabeza
	local segmentCount = 16
	local mainRadius = 2.15
	for i = 1, segmentCount do
		local angle = ((i - 1) / segmentCount) * math.pi * 2
		local seg = createDecorPart(
			"CrownRingSeg_" .. tostring(i),
			Vector3.new(0.95, 0.14, 0.14),
			pal.AbyssalBlack,
			Enum.Material.Metal,
			model
		)
		seg.CFrame = crownHub.CFrame
			* CFrame.new(math.cos(angle) * mainRadius, math.sin(angle) * mainRadius, 0)
			* CFrame.Angles(0, 0, angle + math.pi / 2)
		weldTo(crownHub, seg)
	end

	-- Púas, fragmentos violetas y símbolos geométricos abstractos
	for i = 1, 8 do
		local angle = ((i - 1) / 8) * math.pi * 2
		local spike = createDecorWedge(
			"CrownSpike_" .. tostring(i),
			Vector3.new(0.16, 0.68, 0.20),
			pal.AbyssalBlack,
			Enum.Material.Metal,
			model
		)
		spike.CFrame = crownHub.CFrame
			* CFrame.new(math.cos(angle) * (mainRadius + 0.34), math.sin(angle) * (mainRadius + 0.34), 0)
			* CFrame.Angles(0, 0, angle - math.pi / 2)
		weldTo(crownHub, spike)

		local shard = createDecorPart(
			"CrownVioletShard_" .. tostring(i),
			Vector3.new(0.24, 0.24, 0.16),
			if i % 2 == 0 then pal.GravityGlow else pal.GravityViolet,
			Enum.Material.Neon,
			model
		)
		shard.CFrame = crownHub.CFrame
			* CFrame.new(math.cos(angle + 0.22) * (mainRadius - 0.30), math.sin(angle + 0.22) * (mainRadius - 0.30), -0.05)
			* CFrame.Angles(0, 0, angle + math.pi / 4)
		weldTo(crownHub, shard)
	end

	-- Anillo secundario + fragmentos orbitantes (se activan en Fase 3)
	local secondaryHub = createDecorPart(
		"SecondaryCrownHub",
		Vector3.new(0.20, 0.20, 0.20),
		pal.GravityViolet,
		Enum.Material.Neon,
		model
	)
	secondaryHub.Transparency = 1
	local secondaryMotor = createMotor(
		"SecondaryCrownMotor",
		head,
		secondaryHub,
		CFrame.new(0, 0.55, 1.08),
		CFrame.new(),
		baseC0Map
	)

	for i = 1, 10 do
		local angle = ((i - 1) / 10) * math.pi * 2
		local secRadius = 2.85
		local orb = createDecorPart(
			"SecondaryCrownOrb_" .. tostring(i),
			Vector3.new(0.26, 0.52, 0.16),
			if i % 2 == 0 then pal.GravityGlow else pal.AbyssalBlack,
			if i % 2 == 0 then Enum.Material.Neon else Enum.Material.Metal,
			model
		)
		orb.Transparency = 1 -- Visible en Fase 3
		orb.CFrame = secondaryHub.CFrame
			* CFrame.new(math.cos(angle) * secRadius, math.sin(angle) * secRadius, (i % 2 == 0) and 0.18 or -0.18)
			* CFrame.Angles(0.25, 0, angle)
		weldTo(secondaryHub, orb)
		table.insert(secondaryCrownParts, orb)
	end

	return crownMotor, secondaryMotor
end

function VaelBuilder.Build(spawnPosition: Vector3): VaelRig
	local pal = VaelConfig.Palette

	local model = Instance.new("Model")
	model.Name = "Vael"

	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "VaelDecor"
	decorFolder.Parent = model

	local baseC0Map: { [Motor6D]: CFrame } = {}
	local eyeParts: { BasePart } = {}
	local secondaryCrownParts: { BasePart } = {}
	local phase3RingParts: { BasePart } = {}

	local function makeLimb(name: string, size: Vector3, color: Color3, canCollide: boolean): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = canCollide
		p.CanTouch = false
		p.CanQuery = true
		p.Massless = false
		p.Parent = model
		return p
	end

	local hrp = makeLimb("HumanoidRootPart", Vector3.new(2, 2, 1), pal.AbyssalBlack, false)
	hrp.Transparency = 1
	hrp.CanQuery = false
	hrp.CFrame = CFrame.new(spawnPosition)

	-- Silueta R6 ancha en hombros y delgada hacia las piernas
	local torso = makeLimb("Torso", Vector3.new(2.2, 2.3, 1.1), pal.PaleDemonSkin, true)
	local head = makeLimb("Head", Vector3.new(1.22, 1.22, 1.16), pal.PaleDemonSkin, false)
	local leftArm = makeLimb("Left Arm", Vector3.new(0.95, 2.45, 0.95), pal.PaleDemonSkin, false)
	local rightArm = makeLimb("Right Arm", Vector3.new(0.95, 2.45, 0.95), pal.PaleDemonSkin, false)
	local leftLeg = makeLimb("Left Leg", Vector3.new(0.82, 2.15, 0.82), pal.AbyssalBlack, false)
	local rightLeg = makeLimb("Right Leg", Vector3.new(0.82, 2.15, 0.82), pal.AbyssalBlack, false)

	torso.CFrame = hrp.CFrame
	head.CFrame = torso.CFrame * CFrame.new(0, 1.75, 0)
	leftArm.CFrame = torso.CFrame * CFrame.new(-1.68, -0.10, 0)
	rightArm.CFrame = torso.CFrame * CFrame.new(1.68, -0.10, 0)
	leftLeg.CFrame = torso.CFrame * CFrame.new(-0.48, -2.22, 0)
	rightLeg.CFrame = torso.CFrame * CFrame.new(0.48, -2.22, 0)

	local rootJoint = createMotor("RootJoint", hrp, torso, CFrame.new(), CFrame.new(), baseC0Map)
	local neck = createMotor("Neck", torso, head, CFrame.new(0, 1.18, 0), CFrame.new(0, -0.58, 0), baseC0Map)
	local leftShoulder = createMotor("Left Shoulder", torso, leftArm, CFrame.new(-1.22, 0.72, 0), CFrame.new(0.48, 0.82, 0), baseC0Map)
	local rightShoulder = createMotor("Right Shoulder", torso, rightArm, CFrame.new(1.22, 0.72, 0), CFrame.new(-0.48, 0.82, 0), baseC0Map)
	local leftHip = createMotor("Left Hip", torso, leftLeg, CFrame.new(-0.48, -1.15, 0), CFrame.new(0, 1.07, 0), baseC0Map)
	local rightHip = createMotor("Right Hip", torso, rightLeg, CFrame.new(0.48, -1.15, 0), CFrame.new(0, 1.07, 0), baseC0Map)

	buildHeadDetails(head, decorFolder, eyeParts)
	local corePart, coreHalo, coreLight = buildTorsoAndTunic(torso, decorFolder)
	buildArmDetails(leftArm, -1, decorFolder)
	buildArmDetails(rightArm, 1, decorFolder)

	local leftWingMotor = buildWing(torso, -1, model, baseC0Map)
	local rightWingMotor = buildWing(torso, 1, model, baseC0Map)
	local crownMotor, secondaryCrownMotor = buildGravityCrown(head, model, baseC0Map, secondaryCrownParts)

	-- Anillos gravitacionales alrededor del boss (visibles en Fase 3)
	for idx = 1, 2 do
		local ring = createDecorPart(
			"Phase3GravityRing_" .. tostring(idx),
			Vector3.new(4.2 + idx * 0.8, 0.08, 4.2 + idx * 0.8),
			pal.GravityViolet,
			Enum.Material.Neon,
			decorFolder
		)
		ring.Transparency = 1
		ring.CFrame = torso.CFrame * CFrame.new(0, -1.2 + idx * 1.1, 0) * CFrame.Angles(0.15 * idx, 0, -0.1 * idx)
		weldTo(torso, ring)
		table.insert(phase3RingParts, ring)
	end

	-- Humanoid y estados desactivados por seguridad y rendimiento
	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayName = VaelConfig.BossName
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.MaxHealth = VaelConfig.MaxHealth
	humanoid.Health = VaelConfig.MaxHealth
	humanoid.WalkSpeed = VaelConfig.WalkSpeed
	humanoid.HipHeight = 0
	humanoid.JumpPower = 0
	humanoid.UseJumpPower = true
	humanoid.AutoRotate = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = humanoid

	model.PrimaryPart = hrp
	-- Escala exacta x3
	model:ScaleTo(VaelConfig.Scale)

	-- Recapturar C0 ya escalado x3 para que las poses procedurales no colapsen brazos/alas
	for motor in pairs(baseC0Map) do
		baseC0Map[motor] = motor.C0
	end

	-- Raycast al suelo real para apoyar los pies del coloso x3 sin hundirlo ni dejarlo flotando
	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Exclude
	groundParams.RespectCanCollide = true
	local filterList: { Instance } = { model }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(filterList, p.Character)
		end
	end
	for _, folderName in ipairs({ "ActiveEnemies", "ActiveAllies", "VaelClientEffects" }) do
		local f = workspace:FindFirstChild(folderName)
		if f then
			table.insert(filterList, f)
		end
	end
	groundParams.FilterDescendantsInstances = filterList

	local groundHit = workspace:Raycast(
		Vector3.new(spawnPosition.X, spawnPosition.Y + 14, spawnPosition.Z),
		Vector3.new(0, -45, 0),
		groundParams
	)
	local groundY = if groundHit then groundHit.Position.Y else spawnPosition.Y
	local groundOffset = 3.30 * VaelConfig.Scale
	model:PivotTo(CFrame.new(spawnPosition.X, groundY + groundOffset, spawnPosition.Z))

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
		SecondaryCrownMotor = secondaryCrownMotor,
		LeftWingMotor = leftWingMotor,
		RightWingMotor = rightWingMotor,
		CorePart = corePart,
		CoreHalo = coreHalo,
		CoreLight = coreLight,
		EyeParts = eyeParts,
		SecondaryCrownParts = secondaryCrownParts,
		Phase3RingParts = phase3RingParts,
		BaseC0 = baseC0Map,
	}
end

return VaelBuilder
