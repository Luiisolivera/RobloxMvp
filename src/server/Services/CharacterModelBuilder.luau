--!strict
-- Constructor automático en servidor para los modelos 3D R15 Blocky de héroes (Gojo y Naruto).
-- Si en Studio no existe un modelo personalizado en ReplicatedStorage.Assets.Characters,
-- genera y cachea la plantilla R15 correspondiente para que sobreviva a rebuilds de build_rbxlx.py y Git.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry"))

local CharacterModelBuilder = {}

-- Crea una parte cosmética sin colisión ni peso físico para no afectar el combate
local function makeCosmeticPart(className: string, name: string, size: Vector3, color: Color3): BasePart
	local part: BasePart = if className == "WedgePart" then Instance.new("WedgePart") else Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("CosmeticOnly", true)
	return part
end

-- Posiciona y suelda una pieza cosmética respecto a su parte R15 padre
local function weldTo(detailsFolder: Folder, part: BasePart, target: BasePart, localCF: CFrame)
	part.CFrame = target.CFrame * localCF
	part.Parent = detailsFolder

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = target
	weld.Part1 = part
	weld.Parent = part
end

-- Coloca una cubierta cosmética delgada sobre una extremidad (p. ej. manos piel o sandalias negras)
local function addShell(detailsFolder: Folder, name: string, target: BasePart, sizeDelta: Vector3, color: Color3)
	local shell = makeCosmeticPart("Part", name, target.Size + sizeDelta, color)
	weldTo(detailsFolder, shell, target, CFrame.new())
end

-- Coloca una franja plana al ras frontal y trasero de una parte R15
local function addFrontBackStripe(
	detailsFolder: Folder,
	part: BasePart,
	name: string,
	yOffset: number,
	angleDeg: number,
	color: Color3
)
	local s = part.Size
	local front = makeCosmeticPart("Part", name .. "F", Vector3.new(s.X * 0.76, 0.045, 0.02), color)
	weldTo(detailsFolder, front, part, CFrame.new(0, yOffset, -(s.Z * 0.5 + 0.008)) * CFrame.Angles(0, 0, math.rad(angleDeg)))

	local back = makeCosmeticPart("Part", name .. "B", Vector3.new(s.X * 0.76, 0.045, 0.02), color)
	weldTo(detailsFolder, back, part, CFrame.new(0, yOffset, (s.Z * 0.5 + 0.008)) * CFrame.Angles(0, 0, math.rad(-angleDeg)))
end

-- Crea un mechón afilado de cabello en abanico alrededor de la coronilla
local function addSpike(
	detailsFolder: Folder,
	head: BasePart,
	name: string,
	basePos: Vector3,
	radialDir: Vector3,
	tiltOut: number,
	length: number,
	width: number,
	depth: number,
	color: Color3
)
	local spike = makeCosmeticPart("WedgePart", name, Vector3.new(width, length, depth), color)
	local upAxis = (Vector3.new(0, 1, 0) + radialDir * tiltOut).Unit
	local rightAxis = upAxis:Cross(-radialDir)
	if rightAxis.Magnitude < 0.001 then
		rightAxis = Vector3.new(1, 0, 0)
	else
		rightAxis = rightAxis.Unit
	end
	local backAxis = rightAxis:Cross(upAxis).Unit
	local centerPos = basePos + upAxis * (length * 0.40)
	local cf = CFrame.fromMatrix(centerPos, rightAxis, upAxis, backAxis)
	weldTo(detailsFolder, spike, head, cf)
end

-- Genera el rig R15 blocky base sin BodyColors y con todas las partes configuradas
local function createBaseRig(
	modelName: string,
	desc: HumanoidDescription,
	partColors: { [string]: Color3 },
	defaultColor: Color3
): (Model, Folder)
	local model = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	model.Name = modelName

	-- Eliminar BodyColors para controlar colores por extremidad y evitar tintados no deseados
	local bodyColors = model:FindFirstChildOfClass("BodyColors")
	if bodyColors then
		bodyColors:Destroy()
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	local rootPart = model:FindFirstChild("HumanoidRootPart")
	if rootPart and rootPart:IsA("BasePart") then
		model.PrimaryPart = rootPart
	end

	for _, inst in ipairs(model:GetChildren()) do
		if inst:IsA("BasePart") then
			inst.TopSurface = Enum.SurfaceType.Smooth
			inst.BottomSurface = Enum.SurfaceType.Smooth
			inst.Material = Enum.Material.SmoothPlastic
			inst.Anchored = false
			if inst.Name == "HumanoidRootPart" then
				inst.Transparency = 1
			else
				inst.Color = partColors[inst.Name] or defaultColor
			end
		end
	end

	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local oldFace = head:FindFirstChild("face")
		if oldFace and oldFace:IsA("Decal") then
			oldFace.Transparency = 1
		end
	end

	local detailsFolder = Instance.new("Folder")
	detailsFolder.Name = "CosmeticDetails"
	detailsFolder.Parent = model

	return model, detailsFolder
end

-- Construye el modelo 3D R15 Blocky de Gojo (JJK_Limitless)
local function buildGojoModel(): Model
	local SKIN_COLOR = Color3.fromRGB(234, 198, 158)
	local UNIFORM_COLOR = Color3.fromRGB(16, 13, 25)
	local UNIFORM_SHADOW = Color3.fromRGB(10, 8, 18)
	local PURPLE_HIGHLIGHT = Color3.fromRGB(122, 68, 188)
	local PURPLE_DEEP = Color3.fromRGB(76, 40, 128)
	local SHOE_COLOR = Color3.fromRGB(10, 10, 14)
	local SHOE_HIGHLIGHT = Color3.fromRGB(52, 52, 66)
	local BLINDFOLD_COLOR = Color3.fromRGB(18, 18, 22)
	local BLINDFOLD_FOLD = Color3.fromRGB(34, 34, 42)
	local HAIR_BASE_LAVENDER = Color3.fromRGB(196, 186, 228)
	local HAIR_MID_SILVER = Color3.fromRGB(232, 232, 246)
	local HAIR_TOP_WHITE = Color3.fromRGB(248, 248, 255)
	local FACE_LINE_COLOR = Color3.fromRGB(130, 86, 62)

	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = SKIN_COLOR
	desc.TorsoColor = UNIFORM_COLOR
	desc.LeftArmColor = UNIFORM_COLOR
	desc.RightArmColor = UNIFORM_COLOR
	desc.LeftLegColor = UNIFORM_COLOR
	desc.RightLegColor = UNIFORM_COLOR
	desc.HeightScale = 1.02

	local partColors: { [string]: Color3 } = {
		Head = SKIN_COLOR,
		LeftHand = SKIN_COLOR,
		RightHand = SKIN_COLOR,
		LeftFoot = SHOE_COLOR,
		RightFoot = SHOE_COLOR,
	}
	local model, detailsFolder = createBaseRig("JJK_Limitless", desc, partColors, UNIFORM_COLOR)
	detailsFolder.Name = "GojoDetails"

	-- Cubiertas piel sobre manos para evitar que el compositor R15 las pinte del color de la manga
	for _, handName in ipairs({ "LeftHand", "RightHand" }) do
		local hand = model:FindFirstChild(handName)
		if hand and hand:IsA("BasePart") then
			addShell(detailsFolder, handName .. "Skin", hand, Vector3.new(0.02, 0.02, 0.02), SKIN_COLOR)
		end
	end

	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local hs = head.Size

		-- Rostro sutil debajo de la venda
		local nose = makeCosmeticPart("Part", "AnimeNose", Vector3.new(0.05, 0.07, 0.04), Color3.fromRGB(205, 162, 122))
		weldTo(detailsFolder, nose, head, CFrame.new(0, -hs.Y * 0.14, -(hs.Z * 0.5 + 0.008)) * CFrame.Angles(math.rad(-15), 0, 0))

		local mouth = makeCosmeticPart("Part", "AnimeMouth", Vector3.new(0.16, 0.025, 0.025), FACE_LINE_COLOR)
		weldTo(detailsFolder, mouth, head, CFrame.new(0, -hs.Y * 0.28, -(hs.Z * 0.5 + 0.006)))

		-- Venda negra lisa con pliegues sutiles
		local bandHeight = hs.Y * 0.34
		local bandY = hs.Y * 0.12
		local bandMain = makeCosmeticPart("Part", "BlindfoldBand", Vector3.new(hs.X + 0.10, bandHeight, hs.Z + 0.10), BLINDFOLD_COLOR)
		weldTo(detailsFolder, bandMain, head, CFrame.new(0, bandY, 0))

		local bandFront = makeCosmeticPart("Part", "BlindfoldFront", Vector3.new(hs.X * 0.94, bandHeight * 0.88, 0.09), BLINDFOLD_COLOR)
		weldTo(detailsFolder, bandFront, head, CFrame.new(0, bandY, -(hs.Z * 0.5 + 0.035)))

		local foldL = makeCosmeticPart("Part", "BlindfoldFoldL", Vector3.new(hs.X * 0.36, 0.035, 0.03), BLINDFOLD_FOLD)
		weldTo(detailsFolder, foldL, head, CFrame.new(-hs.X * 0.22, bandY + 0.04, -(hs.Z * 0.5 + 0.075)) * CFrame.Angles(0, 0, math.rad(8)))

		local foldR = makeCosmeticPart("Part", "BlindfoldFoldR", Vector3.new(hs.X * 0.36, 0.035, 0.03), BLINDFOLD_FOLD)
		weldTo(detailsFolder, foldR, head, CFrame.new(hs.X * 0.22, bandY + 0.04, -(hs.Z * 0.5 + 0.075)) * CFrame.Angles(0, 0, math.rad(-8)))

		local foldMid = makeCosmeticPart("Part", "BlindfoldFoldMid", Vector3.new(hs.X * 0.44, 0.03, 0.03), BLINDFOLD_FOLD)
		weldTo(detailsFolder, foldMid, head, CFrame.new(0, bandY - 0.06, -(hs.Z * 0.5 + 0.075)))

		-- Cabello blanco-lavanda puntiagudo en 3 capas
		local topY = hs.Y * 0.40
		local hairCap = makeCosmeticPart("Part", "HairCap", Vector3.new(hs.X * 0.92, 0.26, hs.Z * 0.92), HAIR_BASE_LAVENDER)
		weldTo(detailsFolder, hairCap, head, CFrame.new(0, topY - 0.02, 0.02))

		local hairCrown = makeCosmeticPart("Part", "HairCrown", Vector3.new(hs.X * 0.72, 0.24, hs.Z * 0.72), HAIR_MID_SILVER)
		weldTo(detailsFolder, hairCrown, head, CFrame.new(0, topY + 0.14, 0.02))

		local rx = hs.X * 0.44
		local rz = hs.Z * 0.44
		for i = 1, 20 do
			local angle = (i / 20) * math.pi * 2
			local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local basePos = Vector3.new(radial.X * rx, topY - 0.08, radial.Z * rz)
			addSpike(detailsFolder, head, "HairBase" .. i, basePos, radial, 0.92, 0.56 + (i % 3) * 0.11, 0.16, 0.18, HAIR_BASE_LAVENDER)
		end
		for i = 1, 16 do
			local angle = ((i + 0.35) / 16) * math.pi * 2
			local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local basePos = Vector3.new(radial.X * rx * 0.64, topY + 0.05, radial.Z * rz * 0.64)
			addSpike(detailsFolder, head, "HairMid" .. i, basePos, radial, 0.46, 0.70 + (i % 2) * 0.14, 0.17, 0.17, HAIR_MID_SILVER)
		end
		for i = 1, 11 do
			local angle = ((i + 0.2) / 11) * math.pi * 2
			local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local basePos = Vector3.new(radial.X * rx * 0.30, topY + 0.16, radial.Z * rz * 0.30)
			addSpike(detailsFolder, head, "HairTop" .. i, basePos, radial, 0.22, 0.78 + (i % 3) * 0.10, 0.16, 0.16, HAIR_TOP_WHITE)
		end
		addSpike(detailsFolder, head, "HairCenterPeak", Vector3.new(0, topY + 0.22, 0), Vector3.new(0, 0, -1), 0.05, 0.84, 0.18, 0.18, HAIR_TOP_WHITE)

		local sideL = makeCosmeticPart("WedgePart", "SideBurnL", Vector3.new(0.10, 0.26, 0.14), HAIR_BASE_LAVENDER)
		weldTo(detailsFolder, sideL, head, CFrame.new(-(hs.X * 0.5 + 0.03), hs.Y * 0.26, -hs.Z * 0.16) * CFrame.Angles(math.rad(165), math.rad(90), 0))

		local sideR = makeCosmeticPart("WedgePart", "SideBurnR", Vector3.new(0.10, 0.26, 0.14), HAIR_BASE_LAVENDER)
		weldTo(detailsFolder, sideR, head, CFrame.new((hs.X * 0.5 + 0.03), hs.Y * 0.26, -hs.Z * 0.16) * CFrame.Angles(math.rad(165), math.rad(-90), 0))
	end

	local upperTorso = model:FindFirstChild("UpperTorso")
	if upperTorso and upperTorso:IsA("BasePart") then
		local ts = upperTorso.Size
		local collarHeight = 0.30
		local collarY = ts.Y * 0.5 + 0.08

		local collarBack = makeCosmeticPart("Part", "CollarBack", Vector3.new(ts.X * 0.72, collarHeight, 0.08), UNIFORM_COLOR)
		weldTo(detailsFolder, collarBack, upperTorso, CFrame.new(0, collarY, ts.Z * 0.42) * CFrame.Angles(math.rad(-14), 0, 0))

		local collarL = makeCosmeticPart("Part", "CollarLeft", Vector3.new(0.08, collarHeight, ts.Z * 0.86), UNIFORM_COLOR)
		weldTo(detailsFolder, collarL, upperTorso, CFrame.new(-ts.X * 0.36, collarY, 0.02) * CFrame.Angles(0, 0, math.rad(14)))

		local collarR = makeCosmeticPart("Part", "CollarRight", Vector3.new(0.08, collarHeight, ts.Z * 0.86), UNIFORM_COLOR)
		weldTo(detailsFolder, collarR, upperTorso, CFrame.new(ts.X * 0.36, collarY, 0.02) * CFrame.Angles(0, 0, math.rad(-14)))

		local collarFront = makeCosmeticPart("Part", "CollarFront", Vector3.new(ts.X * 0.66, collarHeight * 0.82, 0.08), UNIFORM_COLOR)
		weldTo(detailsFolder, collarFront, upperTorso, CFrame.new(0, collarY - 0.04, -ts.Z * 0.43) * CFrame.Angles(math.rad(16), 0, 0))

		local collarTrimFront = makeCosmeticPart("Part", "CollarTrimFront", Vector3.new(ts.X * 0.68, 0.045, 0.09), PURPLE_HIGHLIGHT)
		weldTo(detailsFolder, collarTrimFront, upperTorso, CFrame.new(0, collarY + collarHeight * 0.34, -ts.Z * 0.46) * CFrame.Angles(math.rad(16), 0, 0))

		local collarTrimBack = makeCosmeticPart("Part", "CollarTrimBack", Vector3.new(ts.X * 0.74, 0.045, 0.09), PURPLE_HIGHLIGHT)
		weldTo(detailsFolder, collarTrimBack, upperTorso, CFrame.new(0, collarY + collarHeight * 0.42, ts.Z * 0.46) * CFrame.Angles(math.rad(-14), 0, 0))

		local placket = makeCosmeticPart("Part", "JacketPlacket", Vector3.new(0.12, ts.Y * 0.96, 0.025), UNIFORM_SHADOW)
		weldTo(detailsFolder, placket, upperTorso, CFrame.new(0, 0, -(ts.Z * 0.5 + 0.01)))

		local chestCreaseL = makeCosmeticPart("Part", "ChestCreaseL", Vector3.new(ts.X * 0.40, 0.045, 0.02), PURPLE_HIGHLIGHT)
		weldTo(detailsFolder, chestCreaseL, upperTorso, CFrame.new(-ts.X * 0.22, ts.Y * 0.16, -(ts.Z * 0.5 + 0.012)) * CFrame.Angles(0, 0, math.rad(-16)))

		local chestCreaseR = makeCosmeticPart("Part", "ChestCreaseR", Vector3.new(ts.X * 0.40, 0.045, 0.02), PURPLE_HIGHLIGHT)
		weldTo(detailsFolder, chestCreaseR, upperTorso, CFrame.new(ts.X * 0.22, ts.Y * 0.12, -(ts.Z * 0.5 + 0.012)) * CFrame.Angles(0, 0, math.rad(16)))

		local chestCreaseMid = makeCosmeticPart("Part", "ChestCreaseMid", Vector3.new(ts.X * 0.34, 0.04, 0.02), PURPLE_DEEP)
		weldTo(detailsFolder, chestCreaseMid, upperTorso, CFrame.new(ts.X * 0.16, -ts.Y * 0.18, -(ts.Z * 0.5 + 0.012)) * CFrame.Angles(0, 0, math.rad(22)))

		local collarBtn = makeCosmeticPart("Part", "CollarButton", Vector3.new(0.08, 0.08, 0.03), PURPLE_HIGHLIGHT)
		weldTo(detailsFolder, collarBtn, upperTorso, CFrame.new(ts.X * 0.14, ts.Y * 0.38, -(ts.Z * 0.5 + 0.02)))
	end

	local lowerTorso = model:FindFirstChild("LowerTorso")
	if lowerTorso and lowerTorso:IsA("BasePart") then
		local lts = lowerTorso.Size
		local beltLine = makeCosmeticPart("Part", "WaistSeam", Vector3.new(lts.X + 0.02, 0.05, lts.Z + 0.02), UNIFORM_SHADOW)
		weldTo(detailsFolder, beltLine, lowerTorso, CFrame.new(0, lts.Y * 0.25, 0))
	end

	for _, armSide in ipairs({ { u = "LeftUpperArm", l = "LeftLowerArm", s = -1 }, { u = "RightUpperArm", l = "RightLowerArm", s = 1 } }) do
		local upper = model:FindFirstChild(armSide.u)
		local lower = model:FindFirstChild(armSide.l)
		if upper and upper:IsA("BasePart") then
			local us = upper.Size
			local shoulderGlow = makeCosmeticPart("Part", armSide.u .. "Glow", Vector3.new(us.X + 0.02, 0.10, us.Z + 0.02), PURPLE_HIGHLIGHT)
			weldTo(detailsFolder, shoulderGlow, upper, CFrame.new(0, us.Y * 0.43, 0))
			addFrontBackStripe(detailsFolder, upper, armSide.u .. "Crease", -us.Y * 0.08, 16 * armSide.s, PURPLE_DEEP)
		end
		if lower and lower:IsA("BasePart") then
			local ls = lower.Size
			addFrontBackStripe(detailsFolder, lower, armSide.l .. "Crease", ls.Y * 0.10, -16 * armSide.s, PURPLE_HIGHLIGHT)
			local cuff = makeCosmeticPart("Part", armSide.l .. "Cuff", Vector3.new(ls.X + 0.03, 0.08, ls.Z + 0.03), UNIFORM_SHADOW)
			weldTo(detailsFolder, cuff, lower, CFrame.new(0, -ls.Y * 0.43, 0))
		end
	end

	for _, legSide in ipairs({
		{ u = "LeftUpperLeg", l = "LeftLowerLeg", f = "LeftFoot", s = -1 },
		{ u = "RightUpperLeg", l = "RightLowerLeg", f = "RightFoot", s = 1 },
	}) do
		local upper = model:FindFirstChild(legSide.u)
		local lower = model:FindFirstChild(legSide.l)
		local foot = model:FindFirstChild(legSide.f)
		if upper and upper:IsA("BasePart") then
			addFrontBackStripe(detailsFolder, upper, legSide.u .. "Crease", 0, 18 * legSide.s, PURPLE_HIGHLIGHT)
		end
		if lower and lower:IsA("BasePart") then
			local ls = lower.Size
			addFrontBackStripe(detailsFolder, lower, legSide.l .. "Crease", ls.Y * 0.10, -16 * legSide.s, PURPLE_DEEP)
		end
		if foot and foot:IsA("BasePart") then
			local fs = foot.Size
			addShell(detailsFolder, legSide.f .. "Shoe", foot, Vector3.new(0.02, 0.02, 0.02), SHOE_COLOR)
			local shoeBand = makeCosmeticPart("Part", legSide.f .. "Detail", Vector3.new(fs.X * 0.68, 0.03, fs.Z * 0.50), SHOE_HIGHLIGHT)
			weldTo(detailsFolder, shoeBand, foot, CFrame.new(0, fs.Y * 0.45 + 0.01, -fs.Z * 0.10))
		end
	end

	return model
end

-- Construye el modelo 3D R15 Blocky de Naruto (NAR_FoxNinja)
local function buildNarutoModel(): Model
	local SKIN_COLOR = Color3.fromRGB(240, 206, 174)
	local ORANGE_MAIN = Color3.fromRGB(242, 128, 36)
	local ORANGE_SHADOW = Color3.fromRGB(172, 70, 22)
	local JACKET_DARK = Color3.fromRGB(20, 24, 34)
	local JACKET_DEEP = Color3.fromRGB(12, 14, 22)
	local ZIPPER_SILVER = Color3.fromRGB(190, 198, 210)
	local SANDAL_BLACK = Color3.fromRGB(16, 16, 20)
	local BANDAGE_WHITE = Color3.fromRGB(235, 240, 248)
	local BANDAGE_LINE = Color3.fromRGB(155, 162, 176)
	local HEADBAND_CLOTH = Color3.fromRGB(18, 20, 26)
	local HEADBAND_PLATE = Color3.fromRGB(68, 74, 86)
	local HEADBAND_SYMBOL = Color3.fromRGB(22, 24, 30)
	local HAIR_GOLD_BRIGHT = Color3.fromRGB(252, 224, 62)
	local HAIR_GOLD_MID = Color3.fromRGB(238, 194, 42)
	local HAIR_GOLD_TIP = Color3.fromRGB(255, 238, 108)
	local EYE_WHITE = Color3.fromRGB(248, 250, 255)
	local EYE_BLUE = Color3.fromRGB(58, 148, 232)
	local EYE_DARK = Color3.fromRGB(18, 22, 30)
	local WHISKER_COLOR = Color3.fromRGB(142, 96, 72)

	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = SKIN_COLOR
	desc.TorsoColor = ORANGE_MAIN
	desc.LeftArmColor = JACKET_DARK
	desc.RightArmColor = JACKET_DARK
	desc.LeftLegColor = ORANGE_MAIN
	desc.RightLegColor = ORANGE_MAIN

	local partColors: { [string]: Color3 } = {
		Head = SKIN_COLOR,
		LeftHand = SKIN_COLOR,
		RightHand = SKIN_COLOR,
		LeftUpperArm = JACKET_DARK,
		LeftLowerArm = JACKET_DARK,
		RightUpperArm = JACKET_DARK,
		RightLowerArm = JACKET_DARK,
		LeftFoot = SANDAL_BLACK,
		RightFoot = SANDAL_BLACK,
	}
	local model, detailsFolder = createBaseRig("NAR_FoxNinja", desc, partColors, ORANGE_MAIN)
	detailsFolder.Name = "NarutoDetails"

	for _, handName in ipairs({ "LeftHand", "RightHand" }) do
		local hand = model:FindFirstChild(handName)
		if hand and hand:IsA("BasePart") then
			addShell(detailsFolder, handName .. "Skin", hand, Vector3.new(0.02, 0.02, 0.02), SKIN_COLOR)
		end
	end

	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local hs = head.Size
		local fZ = -(hs.Z * 0.5)

		-- Rostro anime con ojos azules, cejas decididas y 3 bigotes por mejilla
		for _, eyeSide in ipairs({ { sign = -1, tag = "L" }, { sign = 1, tag = "R" } }) do
			local eyeX = eyeSide.sign * hs.X * 0.19
			local eyeY = -hs.Y * 0.02

			local sclera = makeCosmeticPart("Part", "EyeSclera" .. eyeSide.tag, Vector3.new(0.18, 0.10, 0.02), EYE_WHITE)
			weldTo(detailsFolder, sclera, head, CFrame.new(eyeX, eyeY, fZ - 0.004))

			local iris = makeCosmeticPart("Part", "EyeIris" .. eyeSide.tag, Vector3.new(0.10, 0.095, 0.02), EYE_BLUE)
			weldTo(detailsFolder, iris, head, CFrame.new(eyeX, eyeY, fZ - 0.009))

			local pupil = makeCosmeticPart("Part", "EyePupil" .. eyeSide.tag, Vector3.new(0.048, 0.052, 0.02), EYE_DARK)
			weldTo(detailsFolder, pupil, head, CFrame.new(eyeX, eyeY, fZ - 0.013))

			local glint = makeCosmeticPart("Part", "EyeGlint" .. eyeSide.tag, Vector3.new(0.024, 0.024, 0.02), EYE_WHITE)
			weldTo(detailsFolder, glint, head, CFrame.new(eyeX - 0.025, eyeY + 0.022, fZ - 0.016))

			local brow = makeCosmeticPart("Part", "Eyebrow" .. eyeSide.tag, Vector3.new(0.20, 0.032, 0.025), Color3.fromRGB(48, 38, 28))
			weldTo(detailsFolder, brow, head, CFrame.new(eyeX, eyeY + 0.088, fZ - 0.01) * CFrame.Angles(0, 0, math.rad(12 * eyeSide.sign)))
		end

		local nose = makeCosmeticPart("Part", "AnimeNose", Vector3.new(0.045, 0.06, 0.035), Color3.fromRGB(205, 162, 126))
		weldTo(detailsFolder, nose, head, CFrame.new(0, -hs.Y * 0.14, fZ - 0.01) * CFrame.Angles(math.rad(-15), 0, 0))

		local mouth = makeCosmeticPart("Part", "AnimeMouth", Vector3.new(0.15, 0.024, 0.02), WHISKER_COLOR)
		weldTo(detailsFolder, mouth, head, CFrame.new(0, -hs.Y * 0.28, fZ - 0.006))

		for sideSign = -1, 1, 2 do
			local sideTag = if sideSign < 0 then "L" else "R"
			for w = 1, 3 do
				local wy = -hs.Y * (0.12 + (w - 1) * 0.065)
				local wx = sideSign * hs.X * 0.34
				local rotDeg = (w - 2) * -6 * sideSign
				local whisker = makeCosmeticPart("Part", "Whisker" .. sideTag .. w, Vector3.new(0.16, 0.02, 0.02), WHISKER_COLOR)
				weldTo(detailsFolder, whisker, head, CFrame.new(wx, wy, fZ - 0.006) * CFrame.Angles(0, 0, math.rad(rotDeg)))
			end
		end

		-- Banda ninja de Konoha con placa metálica, remaches y cintas traseras
		local bandY = hs.Y * 0.22
		local bandH = hs.Y * 0.25
		local wrap = makeCosmeticPart("Part", "HeadbandWrap", Vector3.new(hs.X + 0.08, bandH, hs.Z + 0.08), HEADBAND_CLOTH)
		weldTo(detailsFolder, wrap, head, CFrame.new(0, bandY, 0))

		local plate = makeCosmeticPart("Part", "HeadbandPlate", Vector3.new(hs.X * 0.66, bandH * 0.86, 0.06), HEADBAND_PLATE)
		weldTo(detailsFolder, plate, head, CFrame.new(0, bandY, fZ - 0.04))

		for sideSign = -1, 1, 2 do
			local rivet = makeCosmeticPart("Part", "PlateRivet" .. (if sideSign < 0 then "L" else "R"), Vector3.new(0.035, 0.035, 0.02), ZIPPER_SILVER)
			weldTo(detailsFolder, rivet, head, CFrame.new(sideSign * hs.X * 0.27, bandY, fZ - 0.068))
		end

		local emblemRing = makeCosmeticPart("Part", "KonohaEmblem", Vector3.new(0.13, 0.11, 0.02), HEADBAND_SYMBOL)
		weldTo(detailsFolder, emblemRing, head, CFrame.new(0, bandY, fZ - 0.066))

		local emblemCenter = makeCosmeticPart("Part", "KonohaEmblemInner", Vector3.new(0.06, 0.05, 0.02), HEADBAND_PLATE)
		weldTo(detailsFolder, emblemCenter, head, CFrame.new(0, bandY, fZ - 0.070))

		local knot = makeCosmeticPart("Part", "HeadbandKnot", Vector3.new(0.16, 0.14, 0.10), HEADBAND_CLOTH)
		weldTo(detailsFolder, knot, head, CFrame.new(0, bandY - 0.02, hs.Z * 0.5 + 0.05))

		local tieL = makeCosmeticPart("Part", "HeadbandTieL", Vector3.new(0.08, 0.42, 0.04), HEADBAND_CLOTH)
		weldTo(detailsFolder, tieL, head, CFrame.new(-0.08, bandY - 0.22, hs.Z * 0.5 + 0.08) * CFrame.Angles(math.rad(16), 0, math.rad(-16)))

		local tieR = makeCosmeticPart("Part", "HeadbandTieR", Vector3.new(0.08, 0.46, 0.04), HEADBAND_CLOTH)
		weldTo(detailsFolder, tieR, head, CFrame.new(0.08, bandY - 0.24, hs.Z * 0.5 + 0.08) * CFrame.Angles(math.rad(20), 0, math.rad(18)))

		-- Cabello rubio puntiagudo + mechones en las sienes
		local topY = hs.Y * 0.40
		local hairCap = makeCosmeticPart("Part", "HairCap", Vector3.new(hs.X * 0.94, 0.22, hs.Z * 0.94), HAIR_GOLD_MID)
		weldTo(detailsFolder, hairCap, head, CFrame.new(0, topY - 0.02, 0.02))

		local rx = hs.X * 0.44
		local rz = hs.Z * 0.44
		for i = 1, 18 do
			local angle = (i / 18) * math.pi * 2
			local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local basePos = Vector3.new(radial.X * rx, topY - 0.05, radial.Z * rz)
			addSpike(detailsFolder, head, "HairBase" .. i, basePos, radial, 1.05, 0.48 + (i % 3) * 0.10, 0.16, 0.18, HAIR_GOLD_MID)
		end
		for i = 1, 14 do
			local angle = ((i + 0.35) / 14) * math.pi * 2
			local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local basePos = Vector3.new(radial.X * rx * 0.62, topY + 0.04, radial.Z * rz * 0.62)
			addSpike(detailsFolder, head, "HairMid" .. i, basePos, radial, 0.52, 0.56 + (i % 2) * 0.12, 0.17, 0.17, HAIR_GOLD_BRIGHT)
		end
		for i = 1, 9 do
			local angle = ((i + 0.2) / 9) * math.pi * 2
			local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local basePos = Vector3.new(radial.X * rx * 0.30, topY + 0.14, radial.Z * rz * 0.30)
			addSpike(detailsFolder, head, "HairTop" .. i, basePos, radial, 0.24, 0.62 + (i % 3) * 0.10, 0.16, 0.16, HAIR_GOLD_TIP)
		end

		for sideSign = -1, 1, 2 do
			local sideTag = if sideSign < 0 then "L" else "R"
			local t1 = makeCosmeticPart("WedgePart", "TempleTuftUpper" .. sideTag, Vector3.new(0.11, 0.32, 0.15), HAIR_GOLD_BRIGHT)
			weldTo(detailsFolder, t1, head, CFrame.new(sideSign * (hs.X * 0.5 + 0.06), hs.Y * 0.10, -hs.Z * 0.14) * CFrame.Angles(math.rad(140), math.rad(-90 * sideSign), 0))

			local t2 = makeCosmeticPart("WedgePart", "TempleTuftLower" .. sideTag, Vector3.new(0.10, 0.28, 0.14), HAIR_GOLD_MID)
			weldTo(detailsFolder, t2, head, CFrame.new(sideSign * (hs.X * 0.5 + 0.05), -hs.Y * 0.04, -hs.Z * 0.10) * CFrame.Angles(math.rad(155), math.rad(-90 * sideSign), 0))

			local t3 = makeCosmeticPart("WedgePart", "TempleTuftTop" .. sideTag, Vector3.new(0.10, 0.26, 0.14), HAIR_GOLD_BRIGHT)
			weldTo(detailsFolder, t3, head, CFrame.new(sideSign * (hs.X * 0.5 + 0.05), hs.Y * 0.24, -hs.Z * 0.22) * CFrame.Angles(math.rad(125), math.rad(-90 * sideSign), 0))
		end
	end

	-- Chaqueta Shippuden naranja y negra con cremallera plateada
	local upperTorso = model:FindFirstChild("UpperTorso")
	if upperTorso and upperTorso:IsA("BasePart") then
		local ts = upperTorso.Size
		local yokeH = ts.Y * 0.35
		local yoke = makeCosmeticPart("Part", "JacketYoke", Vector3.new(ts.X + 0.03, yokeH, ts.Z + 0.03), JACKET_DARK)
		weldTo(detailsFolder, yoke, upperTorso, CFrame.new(0, ts.Y * 0.5 - yokeH * 0.5 + 0.01, 0))

		local collarH = 0.24
		local collarY = ts.Y * 0.5 + 0.06
		local collarBack = makeCosmeticPart("Part", "CollarBack", Vector3.new(ts.X * 0.70, collarH, 0.08), JACKET_DARK)
		weldTo(detailsFolder, collarBack, upperTorso, CFrame.new(0, collarY, ts.Z * 0.40) * CFrame.Angles(math.rad(-12), 0, 0))

		local collarL = makeCosmeticPart("Part", "CollarLeft", Vector3.new(0.08, collarH, ts.Z * 0.82), JACKET_DARK)
		weldTo(detailsFolder, collarL, upperTorso, CFrame.new(-ts.X * 0.34, collarY, 0.02) * CFrame.Angles(0, 0, math.rad(12)))

		local collarR = makeCosmeticPart("Part", "CollarRight", Vector3.new(0.08, collarH, ts.Z * 0.82), JACKET_DARK)
		weldTo(detailsFolder, collarR, upperTorso, CFrame.new(ts.X * 0.34, collarY, 0.02) * CFrame.Angles(0, 0, math.rad(-12)))

		local collarFront = makeCosmeticPart("Part", "CollarFront", Vector3.new(ts.X * 0.62, collarH * 0.80, 0.07), JACKET_DARK)
		weldTo(detailsFolder, collarFront, upperTorso, CFrame.new(0, collarY - 0.03, -ts.Z * 0.41) * CFrame.Angles(math.rad(14), 0, 0))

		local zipBand = makeCosmeticPart("Part", "ZipperBand", Vector3.new(0.16, ts.Y * 0.98, 0.025), JACKET_DEEP)
		weldTo(detailsFolder, zipBand, upperTorso, CFrame.new(0, 0, -(ts.Z * 0.5 + 0.012)))

		local zipLine = makeCosmeticPart("Part", "ZipperMetal", Vector3.new(0.03, ts.Y * 0.98, 0.028), ZIPPER_SILVER)
		weldTo(detailsFolder, zipLine, upperTorso, CFrame.new(0, 0, -(ts.Z * 0.5 + 0.015)))

		local creaseL = makeCosmeticPart("Part", "TorsoCreaseL", Vector3.new(ts.X * 0.34, 0.045, 0.02), ORANGE_SHADOW)
		weldTo(detailsFolder, creaseL, upperTorso, CFrame.new(-ts.X * 0.24, -ts.Y * 0.04, -(ts.Z * 0.5 + 0.01)) * CFrame.Angles(0, 0, math.rad(-18)))

		local creaseR = makeCosmeticPart("Part", "TorsoCreaseR", Vector3.new(ts.X * 0.34, 0.045, 0.02), ORANGE_SHADOW)
		weldTo(detailsFolder, creaseR, upperTorso, CFrame.new(ts.X * 0.24, -ts.Y * 0.14, -(ts.Z * 0.5 + 0.01)) * CFrame.Angles(0, 0, math.rad(16)))
	end

	local lowerTorso = model:FindFirstChild("LowerTorso")
	if lowerTorso and lowerTorso:IsA("BasePart") then
		local lts = lowerTorso.Size
		local hem = makeCosmeticPart("Part", "JacketHem", Vector3.new(lts.X + 0.03, lts.Y * 0.44, lts.Z + 0.03), JACKET_DARK)
		weldTo(detailsFolder, hem, lowerTorso, CFrame.new(0, lts.Y * 0.18, 0))

		local zipLow = makeCosmeticPart("Part", "ZipperBandLow", Vector3.new(0.16, lts.Y * 0.65, 0.025), JACKET_DEEP)
		weldTo(detailsFolder, zipLow, lowerTorso, CFrame.new(0, lts.Y * 0.16, -(lts.Z * 0.5 + 0.012)))

		local zipLineLow = makeCosmeticPart("Part", "ZipperMetalLow", Vector3.new(0.03, lts.Y * 0.65, 0.028), ZIPPER_SILVER)
		weldTo(detailsFolder, zipLineLow, lowerTorso, CFrame.new(0, lts.Y * 0.16, -(lts.Z * 0.5 + 0.015)))
	end

	for _, armSide in ipairs({ { u = "LeftUpperArm", l = "LeftLowerArm", s = -1 }, { u = "RightUpperArm", l = "RightLowerArm", s = 1 } }) do
		local upper = model:FindFirstChild(armSide.u)
		local lower = model:FindFirstChild(armSide.l)
		if upper and upper:IsA("BasePart") then
			addFrontBackStripe(detailsFolder, upper, armSide.u .. "Fold", -upper.Size.Y * 0.10, 14 * armSide.s, JACKET_DEEP)
		end
		if lower and lower:IsA("BasePart") then
			local ls = lower.Size
			local cuffTrim = makeCosmeticPart("Part", armSide.l .. "Trim", Vector3.new(ls.X + 0.025, 0.06, ls.Z + 0.025), ORANGE_MAIN)
			weldTo(detailsFolder, cuffTrim, lower, CFrame.new(0, -ls.Y * 0.36, 0))
			local cuff = makeCosmeticPart("Part", armSide.l .. "Cuff", Vector3.new(ls.X + 0.03, 0.09, ls.Z + 0.03), JACKET_DEEP)
			weldTo(detailsFolder, cuff, lower, CFrame.new(0, -ls.Y * 0.44, 0))
		end
	end

	-- Vendaje blanco y funda porta-kunai en el muslo derecho
	local rightUpperLeg = model:FindFirstChild("RightUpperLeg")
	if rightUpperLeg and rightUpperLeg:IsA("BasePart") then
		local rls = rightUpperLeg.Size
		local wrap = makeCosmeticPart("Part", "ThighBandage", Vector3.new(rls.X + 0.035, rls.Y * 0.52, rls.Z + 0.035), BANDAGE_WHITE)
		weldTo(detailsFolder, wrap, rightUpperLeg, CFrame.new(0, 0, 0))

		local wrapLine1 = makeCosmeticPart("Part", "ThighBandageLine1", Vector3.new(rls.X + 0.04, 0.03, rls.Z + 0.04), BANDAGE_LINE)
		weldTo(detailsFolder, wrapLine1, rightUpperLeg, CFrame.new(0, rls.Y * 0.12, 0))

		local wrapLine2 = makeCosmeticPart("Part", "ThighBandageLine2", Vector3.new(rls.X + 0.04, 0.03, rls.Z + 0.04), BANDAGE_LINE)
		weldTo(detailsFolder, wrapLine2, rightUpperLeg, CFrame.new(0, -rls.Y * 0.12, 0))

		local pouch = makeCosmeticPart("Part", "KunaiPouch", Vector3.new(0.14, rls.Y * 0.42, rls.Z * 0.56), JACKET_DEEP)
		weldTo(detailsFolder, pouch, rightUpperLeg, CFrame.new(rls.X * 0.5 + 0.06, 0, 0))
	end

	local leftUpperLeg = model:FindFirstChild("LeftUpperLeg")
	if leftUpperLeg and leftUpperLeg:IsA("BasePart") then
		addFrontBackStripe(detailsFolder, leftUpperLeg, "LeftUpperLegCrease", 0, -16, ORANGE_SHADOW)
	end

	for _, legSide in ipairs({ { l = "LeftLowerLeg", f = "LeftFoot", s = -1 }, { l = "RightLowerLeg", f = "RightFoot", s = 1 } }) do
		local lower = model:FindFirstChild(legSide.l)
		local foot = model:FindFirstChild(legSide.f)
		if lower and lower:IsA("BasePart") then
			local ls = lower.Size
			addFrontBackStripe(detailsFolder, lower, legSide.l .. "Crease", ls.Y * 0.12, 14 * legSide.s, ORANGE_SHADOW)
			local ankleTrim = makeCosmeticPart("Part", legSide.l .. "Ankle", Vector3.new(ls.X + 0.025, 0.07, ls.Z + 0.025), BANDAGE_WHITE)
			weldTo(detailsFolder, ankleTrim, lower, CFrame.new(0, -ls.Y * 0.45, 0))
		end
		if foot and foot:IsA("BasePart") then
			local fs = foot.Size
			addShell(detailsFolder, legSide.f .. "Sandal", foot, Vector3.new(0.02, 0.02, 0.02), SANDAL_BLACK)
			local toes = makeCosmeticPart("Part", legSide.f .. "Toes", Vector3.new(fs.X * 0.72, fs.Y * 0.42, 0.08), SKIN_COLOR)
			weldTo(detailsFolder, toes, foot, CFrame.new(0, -fs.Y * 0.16, -(fs.Z * 0.5 + 0.02)))
		end
	end

	return model
end

local BUILDERS: { [string]: () -> Model } = {
	JJK_Limitless = buildGojoModel,
	NAR_FoxNinja = buildNarutoModel,
}

-- Devuelve la plantilla 3D de ReplicatedStorage.Assets.Characters o la genera y cachea si falta
function CharacterModelBuilder.EnsureCharacterTemplate(templateName: string): Model?
	local existing = AssetRegistry.GetCharacterTemplate(templateName)
	if existing then
		return existing
	end

	local builder = BUILDERS[templateName]
	if not builder then
		return nil
	end

	local ok, result = pcall(builder)
	if not ok or typeof(result) ~= "Instance" or not result:IsA("Model") then
		warn("[CharacterModelBuilder] Error al construir modelo '" .. templateName .. "': " .. tostring(result))
		return nil
	end

	local assetsRoot = AssetRegistry.EnsureAssetFolders()
	local charsFolder = assetsRoot:FindFirstChild(AssetRegistry.Folders.Characters)
	if charsFolder then
		result.Parent = charsFolder
	end

	return result
end

return CharacterModelBuilder
