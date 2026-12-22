--!strict
-- Fábricas modulares del Bosque de Jashin (Hidan y Kakuzu), inspiradas en HIDANYKAKUZU1–3.jpg.
-- Reutiliza mallas 3D existentes de ReplicatedStorage.Assets.NarutoPropMeshes con compensación
-- de escala MESH_VISUAL_FIX (y sin usar 03_next_round_portal_pedestal).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HidanKakuzuLayout = require(script.Parent:WaitForChild("HidanKakuzuLayout"))
local Palette = HidanKakuzuLayout.Palette

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

export type SealGateOptions = {
	OpeningWidth: number?,
	WallLength: number?,
	Style: HidanKakuzuLayout.GateStyle?,
	Label: string?,
	SubLabel: string?,
	Locked: boolean?,
}

local HidanKakuzuProps = {}

local MESH_VISUAL_FIX: { [string]: { ScaleMult: number, SinkRatio: number } } = {
	["01_rift_portal_arch"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
	["12_ruined_stone_wall_straight"] = { ScaleMult = 3.2, SinkRatio = 0.35 },
	["13_ruined_stone_wall_corner"] = { ScaleMult = 3.2, SinkRatio = 0.35 },
	["19_stone_arch_broken"] = { ScaleMult = 3.6, SinkRatio = 0.37 },
	["20_broken_column"] = { ScaleMult = 3.4, SinkRatio = 0.36 },
	["21_stylized_tree"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
	["24_fallen_log"] = { ScaleMult = 3.2, SinkRatio = 0.34 },
	["25_stylized_rock"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["27_rubble_pile"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["39_torii_gate"] = { ScaleMult = 4.6, SinkRatio = 0.40 },
	["43_stone_lantern_toro"] = { ScaleMult = 4.5, SinkRatio = 0.39 },
	["44_broken_runic_monolith"] = { ScaleMult = 3.8, SinkRatio = 0.37 },
	["52_mossy_rock"] = { ScaleMult = 2.8, SinkRatio = 0.34 },
}

local function makePart(className: "Part" | "WedgePart", size: Vector3, cframe: CFrame, props: { [string]: any }?): BasePart
	local part: BasePart = if className == "WedgePart" then Instance.new("WedgePart") else Instance.new("Part")
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	if part:IsA("Part") then
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
	if props then
		for key, value in pairs(props) do
			(part :: any)[key] = value
		end
	end
	return part
end

local function makeEllipsoid(size: Vector3, cframe: CFrame, props: { [string]: any }?): BasePart
	local p = makePart("Part", size, cframe, props)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function markDecorative(part: BasePart, castShadow: boolean?)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	if castShadow ~= nil then
		part.CastShadow = castShadow
	end
end

local function finalizeModel(name: string, parts: { Instance }, pivotCf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = name
	for _, item in ipairs(parts) do
		item.Parent = model
	end
	model.WorldPivot = pivotCf
	return model
end

function HidanKakuzuProps.PropMesh(
	templateName: string,
	targetCf: CFrame,
	targetHeight: number,
	targetMaxWidth: number?,
	collidable: boolean?
): Model?
	if not HidanKakuzuLayout.USE_HUNYUAN_MESHES then
		return nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local propFolder = if assets then assets:FindFirstChild("NarutoPropMeshes") else nil
	local template = if propFolder then propFolder:FindFirstChild(templateName) else nil
	if not template or not template:IsA("Model") then
		return nil
	end

	local fix = MESH_VISUAL_FIX[templateName]
	local visualMult = if fix then fix.ScaleMult else 1
	local sinkRatio = if fix then fix.SinkRatio else 0

	local clone = template:Clone()
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = (collidable == true)
			desc.CanTouch = false
			desc.CanQuery = false
		end
	end

	local _, bbSize = clone:GetBoundingBox()
	local scale = (targetHeight / math.max(1, bbSize.Y)) * visualMult
	if targetMaxWidth then
		local maxHoriz = math.max(bbSize.X, bbSize.Z)
		if (maxHoriz * scale) / visualMult > targetMaxWidth then
			scale = (targetMaxWidth / math.max(1, maxHoriz)) * visualMult
		end
	end
	clone:ScaleTo(scale)

	local newBbCf, newBbSize = clone:GetBoundingBox()
	clone.WorldPivot = CFrame.new(newBbCf.Position - Vector3.new(0, newBbSize.Y * (0.5 - sinkRatio), 0))
	clone:PivotTo(targetCf)
	return clone
end

-- Suelo de tierra compactada del claro rodeado de hierba oscura húmeda
function HidanKakuzuProps.ForestFloor(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}
	local slab = makePart("Part", Vector3.new(width, 1.0, length), cf * CFrame.new(0, -0.1, 0), {
		Name = "ForestFloorSlab",
		Material = Enum.Material.Ground,
		Color = Palette.DirtMain,
	})
	table.insert(parts, slab)

	local pathStrip = makePart("Part", Vector3.new(math.min(20, width * 0.30), 0.14, length - 4), cf * CFrame.new(0, 0.44, 0), {
		Name = "ForestTrailStrip",
		Material = Enum.Material.Ground,
		Color = Palette.DirtDark,
	})
	markDecorative(pathStrip, false)
	table.insert(parts, pathStrip)

	return finalizeModel("ForestFloor", parts, cf)
end

-- Símbolo ritual carmesí de Jashin (círculo exterior, triángulo equilátero inscrito y círculo interior)
-- dibujado a ras de suelo como en HIDANYKAKUZU1.jpg
function HidanKakuzuProps.JashinRitualCircle(cf: CFrame, radius: number?): Model
	local r = radius or 24
	local parts: { Instance } = {}
	local lineW = math.max(0.75, r * 0.045)
	local yOff = 0.56

	-- Anillo exterior segmentado
	local outerSegs = 28
	local outerLen = (2 * math.pi * r) / outerSegs + 0.18
	for i = 1, outerSegs do
		local ang = ((i - 0.5) / outerSegs) * math.pi * 2
		local px = math.sin(ang) * r
		local pz = math.cos(ang) * r
		local seg = makePart("Part", Vector3.new(outerLen, 0.12, lineW), cf * CFrame.new(px, yOff, pz) * CFrame.Angles(0, ang, 0), {
			Name = "OuterRing_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.RitualCrimson,
			Transparency = 0.14,
		})
		markDecorative(seg, false)
		table.insert(parts, seg)
	end

	-- Círculo interior inscrito (radio = r * 0.5)
	local innerR = r * 0.5
	local innerSegs = 20
	local innerLen = (2 * math.pi * innerR) / innerSegs + 0.15
	for i = 1, innerSegs do
		local ang = ((i - 0.5) / innerSegs) * math.pi * 2
		local px = math.sin(ang) * innerR
		local pz = math.cos(ang) * innerR
		local seg = makePart("Part", Vector3.new(innerLen, 0.12, lineW * 0.9), cf * CFrame.new(px, yOff + 0.01, pz) * CFrame.Angles(0, ang, 0), {
			Name = "InnerRing_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.RitualCrimson,
			Transparency = 0.12,
		})
		markDecorative(seg, false)
		table.insert(parts, seg)
	end

	-- Triángulo equilátero inscrito tocando el anillo exterior
	local sideLen = r * math.sqrt(3)
	for i = 1, 3 do
		local ang = math.rad((i - 1) * 120)
		local midR = r * 0.5
		local px = math.sin(ang) * midR
		local pz = math.cos(ang) * midR
		local bar = makePart("Part", Vector3.new(sideLen, 0.12, lineW), cf * CFrame.new(px, yOff + 0.02, pz) * CFrame.Angles(0, ang, 0), {
			Name = "RitualTriangleSide_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.RitualCrimson,
			Transparency = 0.10,
		})
		markDecorative(bar, false)
		table.insert(parts, bar)
	end

	return finalizeModel("JashinRitualCircle", parts, cf)
end

-- Pino alto sombrío de coníferas con ramas escalonadas radiales (HIDANYKAKUZU1–3.jpg)
function HidanKakuzuProps.PineTree(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local trunkH = 34 * s
	local trunk = makePart("Part", Vector3.new(trunkH, 3.4 * s, 3.4 * s), cf * CFrame.new(0, trunkH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PineTrunk",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.BarkDark,
	})
	table.insert(parts, trunk)

	local rootFlare = makeEllipsoid(Vector3.new(6.8 * s, 3.2 * s, 6.8 * s), cf * CFrame.new(0, 0.8 * s, 0), {
		Name = "PineRoots",
		Material = Enum.Material.Wood,
		Color = Palette.BarkDark,
	})
	markDecorative(rootFlare, true)
	table.insert(parts, rootFlare)

	-- 5 pisos de follaje cónico construido con ramas triangulares inclinadas
	local tiers = {
		{ Y = 18.0, R = 10.2, H = 5.4, Col = Palette.PineDark },
		{ Y = 23.0, R = 8.8, H = 5.2, Col = Palette.PineMid },
		{ Y = 27.6, R = 7.2, H = 4.8, Col = Palette.PineDark },
		{ Y = 31.8, R = 5.4, H = 4.4, Col = Palette.PineMid },
		{ Y = 35.8, R = 3.6, H = 4.6, Col = Palette.PineLight },
	}
	for tIdx, tier in ipairs(tiers) do
		local boughs = 6
		for b = 1, boughs do
			local ang = ((b - 1) / boughs) * math.pi * 2 + tIdx * 0.52
			local bLen = tier.R * s
			local bW = (tier.R * 0.85) * s
			local bCf = cf * CFrame.new(math.sin(ang) * bLen * 0.42, tier.Y * s, math.cos(ang) * bLen * 0.42) * CFrame.Angles(math.rad(-18), ang, 0)
			local bough = makePart("WedgePart", Vector3.new(bW, tier.H * 0.65 * s, bLen), bCf, {
				Name = "PineBough_" .. tostring(tIdx) .. "_" .. tostring(b),
				Material = Enum.Material.Grass,
				Color = tier.Col,
			})
			markDecorative(bough, true)
			table.insert(parts, bough)
		end
	end

	return finalizeModel("PineTree", parts, cf)
end

-- Cerca de estacas de madera unidas por cuerda tensa alrededor del claro ritual (HIDANYKAKUZU1.jpg)
function HidanKakuzuProps.RopeStakeFence(cf: CFrame, length: number, postCount: number?): Model
	local n = math.max(2, postCount or 5)
	local parts: { Instance } = {}
	local step = length / (n - 1)

	for i = 1, n do
		local x = -length * 0.5 + (i - 1) * step
		local post = makePart("Part", Vector3.new(1.1, 6.2, 1.1), cf * CFrame.new(x, 3.1, 0) * CFrame.Angles(0, 0, math.rad((i % 2 == 0 and 2 or -2))), {
			Name = "FenceStake_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = Palette.BarkDark,
		})
		table.insert(parts, post)

		if i < n then
			local nx = x + step
			local rope = makePart("Part", Vector3.new(step, 0.34, 0.34), cf * CFrame.new((x + nx) * 0.5, 4.4, 0), {
				Name = "FenceRope_" .. tostring(i),
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Fabric,
				Color = Palette.RopeTan,
			})
			markDecorative(rope, false)
			table.insert(parts, rope)
		end
	end

	return finalizeModel("RopeStakeFence", parts, cf)
end

-- Arco de runas talladas al borde del barranco de la arena final (HIDANYKAKUZU2.jpg)
function HidanKakuzuProps.RitualRuneArc(cf: CFrame, radius: number, count: number?): Model
	local n = count or 7
	local parts: { Instance } = {}
	for i = 1, n do
		local t = ((i - 1) / math.max(1, n - 1)) - 0.5
		local ang = t * math.rad(72)
		local rx = math.sin(ang) * radius
		local rz = math.cos(ang) * radius
		local slab = makePart("Part", Vector3.new(6.8, 0.36, 4.2), cf * CFrame.new(rx, 0.56, rz) * CFrame.Angles(0, ang, 0), {
			Name = "RuneSlab_" .. tostring(i),
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneMoss,
		})
		markDecorative(slab, false)
		table.insert(parts, slab)

		local sigil = makePart("Part", Vector3.new(1.8, 0.42, 1.8), cf * CFrame.new(rx, 0.58, rz) * CFrame.Angles(0, ang + math.rad(45), 0), {
			Name = "RuneSigil_" .. tostring(i),
			Material = Enum.Material.Neon,
			Color = Palette.RuneCoral,
			Transparency = 0.48,
		})
		markDecorative(sigil, false)
		table.insert(parts, sigil)
	end
	return finalizeModel("RitualRuneArc", parts, cf)
end

-- Bruma húmeda baja entre los pinos
function HidanKakuzuProps.ForestMistVolume(cf: CFrame, areaSize: Vector3, rate: number?): Model
	local holder = makePart("Part", areaSize, cf, {
		Name = "ForestMistEmitter",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(holder, false)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromRGB(162, 194, 202), Color3.fromRGB(118, 152, 158))
	emitter.LightEmission = 0.14
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.35, 0.72),
		NumberSequenceKeypoint.new(0.75, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 5.2) })
	emitter.Lifetime = NumberRange.new(5, 9)
	emitter.Rate = rate or 12
	emitter.Speed = NumberRange.new(0.6, 1.8)
	emitter.SpreadAngle = Vector2.new(90, 15)
	emitter.Parent = holder

	return finalizeModel("ForestMistVolume", { holder }, cf)
end

-- Puerta corrediza de madera y piedra musgosa con sello entre las cámaras 1–4
function HidanKakuzuProps.ChamberSealGate(cf: CFrame, opts: SealGateOptions?): Model
	local openingW = (opts and opts.OpeningWidth) or 28
	local wallLen = (opts and opts.WallLength) or 140
	local style: HidanKakuzuLayout.GateStyle = (opts and opts.Style) or "Combat"
	local locked = if opts and opts.Locked ~= nil then opts.Locked else true
	local isBoss = (style == "BossHidanKakuzu")
	local accent = if locked then Palette.SealSealed else (if isBoss then Palette.PortalRainBlue else Palette.SealOpen)
	local labelText = (opts and opts.Label) or (if isBoss then "CLARO DE HIDAN Y KAKUZU" else "SIGUIENTE CLARO")
	local subLabelText = (opts and opts.SubLabel) or (if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza")

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 3.0
	local doorH = if isBoss then 26 else 20

	for _, sx in ipairs({ -pillarX, pillarX }) do
		table.insert(parts, makePart("Part", Vector3.new(6.4, 3.0, 6.4), cf * CFrame.new(sx, 1.5, 0), {
			Name = "GatePlinth",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneDark,
		}))
		table.insert(parts, makePart("Part", Vector3.new(4.8, doorH + 5, 4.8), cf * CFrame.new(sx, (doorH + 5) * 0.5, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Cobblestone,
			Color = if isBoss then Palette.ToriiRed else Palette.StoneMoss,
		}))
		local lantern = makePart("Part", Vector3.new(2.2, 2.2, 2.2), cf * CFrame.new(sx, doorH + 6.4, 0), {
			Name = "SealLantern",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = accent,
		})
		markDecorative(lantern, false)
		local light = Instance.new("PointLight")
		light.Color = accent
		light.Brightness = 2.0
		light.Range = 24
		light.Parent = lantern
		table.insert(parts, lantern)
	end

	table.insert(parts, makePart("Part", Vector3.new(openingW + 18, 3.4, 5.6), cf * CFrame.new(0, doorH + 2.6, 0), {
		Name = "GateLintel",
		Material = Enum.Material.Cobblestone,
		Color = if isBoss then Palette.ToriiRed else Palette.StoneDark,
	}))

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, doorH + 6.4, 0), {
		Name = "GateCrestOrb",
		Transparency = 1,
		Color = accent,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "GateSignGui"
	gui.Size = UDim2.new(0, 310, 0, 56)
	gui.MaxDistance = 140
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = Color3.fromRGB(238, 244, 240)
	titleLbl.TextStrokeTransparency = 0.25
	titleLbl.Text = labelText
	titleLbl.Parent = gui

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "Status"
	statusLbl.Position = UDim2.fromScale(0, 0.56)
	statusLbl.Size = UDim2.new(1, 0, 0.44, 0)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamMedium
	statusLbl.TextScaled = true
	statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.PortalRainBlue
	statusLbl.TextStrokeTransparency = 0.25
	statusLbl.Text = subLabelText
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	local leafW = halfOpen - 0.1
	for _, side in ipairs({ -1, 1 }) do
		local closedCf = cf * CFrame.new(side * (leafW * 0.5), doorH * 0.5, 0)
		local openCf = cf * CFrame.new(side * (halfOpen + leafW * 0.55), doorH * 0.5, 0)
		local panel = makePart("Part", Vector3.new(leafW, doorH, 2.0), if locked then closedCf else openCf, {
			Name = "LeafPanel",
			Material = Enum.Material.Wood,
			Color = Palette.BarkDark,
			CanCollide = locked,
		})
		local bar = makePart("Part", Vector3.new(leafW - 1.2, 1.2, 2.4), if locked then closedCf else openCf, {
			Name = "LeafRuneBar",
			Material = Enum.Material.Neon,
			Color = Palette.RuneCoral,
			Transparency = 0.48,
		})
		markDecorative(bar, false)
		local leafModel = finalizeModel(if side == -1 then "LeftDoorLeaf" else "RightDoorLeaf", { panel, bar }, if locked then closedCf else openCf)
		leafModel:SetAttribute("ClosedCFrame", closedCf)
		leafModel:SetAttribute("OpenCFrame", openCf)
		table.insert(parts, leafModel)
	end

	table.insert(parts, makePart("Part", Vector3.new(openingW, doorH, 0.8), cf * CFrame.new(0, doorH * 0.5, 0), {
		Name = "SealBarrier",
		Material = Enum.Material.ForceField,
		Color = Palette.SealSealed,
		Transparency = if locked then 0.45 else 1,
		CanCollide = locked,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	}))

	local sideSpan = math.max(8, (wallLen - (openingW + 6)) * 0.5)
	for _, side in ipairs({ -1, 1 }) do
		local wx = side * (halfOpen + 5.6 + sideSpan * 0.5)
		table.insert(parts, makePart("Part", Vector3.new(sideSpan, 5.2, 3.6), cf * CFrame.new(wx, 2.6, 0), {
			Name = if side == -1 then "GateWingLeft" else "GateWingRight",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneDark,
		}))
	end

	local model = finalizeModel("ExitSealGate", parts, cf)
	model:SetAttribute("Locked", locked)
	model:SetAttribute("GateStyle", style)
	return model
end

-- Portal 3D de Hunyuan (01_rift_portal_arch) coronado con dintel Torii y runas carmesí DETRÁS de Hidan y Kakuzu (HIDANYKAKUZU3.jpg).
-- Se activa con un vórtice azul lluvioso hacia la Aldea de la Lluvia / Pain.
function HidanKakuzuProps.PainExitPortal(cf: CFrame, opts: PortalOptions?): Model
	local active = (opts ~= nil and opts.Active == true)
	local archH = (opts and opts.ArchHeight) or 38
	local targetLabel = (opts and opts.TargetLabel) or "ALDEA DE LA LLUVIA · PAIN"
	local subLabel = (opts and opts.SubLabel) or (if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Hidan y Kakuzu")

	local parts: { Instance } = {}

	-- Escalones limpios de piedra musgosa (sin 03_next_round_portal_pedestal)
	table.insert(parts, makePart("Part", Vector3.new(44, 1.6, 17), cf * CFrame.new(0, 0.8, 0), {
		Name = "PortalStepBaseLower",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneDark,
	}))
	table.insert(parts, makePart("Part", Vector3.new(36, 1.4, 13), cf * CFrame.new(0, 2.1, 0), {
		Name = "PortalStepBaseUpper",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneMoss,
	}))

	local archMesh = HidanKakuzuProps.PropMesh("01_rift_portal_arch", cf * CFrame.new(0, 1.6, 0), archH, 44, false)
	if archMesh then
		archMesh.Name = "HunyuanPortalArch"
		table.insert(parts, archMesh)
	end

	-- Corona de dintel Torii de piedra oscura sobre el arco (HIDANYKAKUZU3.jpg)
	for _, side in ipairs({ -1, 1 }) do
		local post = makePart("Part", Vector3.new(3.2, 16, 3.2), cf * CFrame.new(side * 16.5, archH - 2, -1.5), {
			Name = "PortalToriiPost_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneDark,
		})
		markDecorative(post, true)
		table.insert(parts, post)
	end
	local lowerBeam = makePart("Part", Vector3.new(42, 2.4, 3.6), cf * CFrame.new(0, archH + 1.2, -1.5), {
		Name = "PortalToriiNuki",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneMoss,
	})
	markDecorative(lowerBeam, true)
	table.insert(parts, lowerBeam)

	local upperBeam = makePart("Part", Vector3.new(52, 3.0, 4.4), cf * CFrame.new(0, archH + 6.4, -1.5), {
		Name = "PortalToriiKasagi",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneDark,
	})
	markDecorative(upperBeam, true)
	table.insert(parts, upperBeam)

	-- Anillo de 12 runas rituales coral alrededor del marco + bandas de tela sellada
	local coreCenter = cf * CFrame.new(0, archH * 0.43 + 1.4, 0)
	local ringR = 13.8
	for i = 1, 12 do
		local ang = ((i - 1) / 12) * math.pi * 2
		local rx = math.sin(ang) * ringR
		local ry = math.cos(ang) * ringR
		local rune = makePart("Part", Vector3.new(1.3, 1.3, 0.55), coreCenter * CFrame.new(rx, ry, 1.55) * CFrame.Angles(0, 0, -ang + math.rad(45)), {
			Name = "PortalRune_" .. tostring(i),
			Material = Enum.Material.Neon,
			Color = Palette.RuneCoral,
			Transparency = if active then 0.08 else 0.45,
		})
		markDecorative(rune, false)
		table.insert(parts, rune)
	end

	for _, bAng in ipairs({ -38, 0, 38 }) do
		local rad = math.rad(bAng)
		local band = makePart("Part", Vector3.new(2.2, 6.2, 3.8), coreCenter * CFrame.new(math.sin(rad) * 14.5, math.cos(rad) * 14.5, 0) * CFrame.Angles(0, 0, -rad), {
			Name = "PortalClothBand",
			Material = Enum.Material.Fabric,
			Color = Palette.ClothBand,
		})
		markDecorative(band, true)
		table.insert(parts, band)
	end

	local portalCore = makePart("Part", Vector3.new(1.6, 21.5, 21.5), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if active then Palette.PortalDeep else Palette.PortalDormant,
		Transparency = if active then 0.20 else 0.86,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "PortalLight"
	coreLight.Color = Palette.PortalRainBlue
	coreLight.Brightness = if active then 5.2 else 0
	coreLight.Range = 54
	coreLight.Enabled = active
	coreLight.Parent = portalCore

	local vortexParticles = Instance.new("ParticleEmitter")
	vortexParticles.Name = "PortalVortexParticles"
	vortexParticles.Color = ColorSequence.new(Palette.PortalMist, Palette.PortalRainBlue)
	vortexParticles.LightEmission = 0.88
	vortexParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.8),
		NumberSequenceKeypoint.new(0.5, 1.0),
		NumberSequenceKeypoint.new(1, 0),
	})
	vortexParticles.Lifetime = NumberRange.new(0.8, 1.6)
	vortexParticles.Rate = if active then 52 else 0
	vortexParticles.Speed = NumberRange.new(4, 10)
	vortexParticles.SpreadAngle = Vector2.new(180, 180)
	vortexParticles.Parent = portalCore

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PainPortalPrompt"
	prompt.ActionText = "Cruzar Portal"
	prompt.ObjectText = targetLabel
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 20
	prompt.Enabled = active
	prompt.Parent = portalCore
	table.insert(parts, portalCore)

	local energyRing = makePart("Part", Vector3.new(2.2, 24.4, 24.4), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalEnergyRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Palette.PortalRainBlue,
		Transparency = if active then 0.45 else 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, energyRing)

	table.insert(parts, makePart("Part", Vector3.new(22, 22, 6), coreCenter, {
		Name = "PainPortalTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = active,
		CastShadow = false,
	}))

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, archH + 14.5, 0), {
		Name = "PortalSignAnchor",
		Transparency = 1,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PortalSignGui"
	gui.Size = UDim2.new(0, 320, 0, 64)
	gui.MaxDistance = 200
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = if active then Palette.PortalMist else Color3.fromRGB(214, 222, 220)
	titleLbl.TextStrokeTransparency = 0.2
	titleLbl.Text = targetLabel
	titleLbl.Parent = gui

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "Status"
	statusLbl.Position = UDim2.fromScale(0, 0.56)
	statusLbl.Size = UDim2.new(1, 0, 0.44, 0)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamMedium
	statusLbl.TextScaled = true
	statusLbl.TextColor3 = if active then Palette.PortalRainBlue else Color3.fromRGB(255, 146, 118)
	statusLbl.TextStrokeTransparency = 0.2
	statusLbl.Text = subLabel
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	local portalModel = finalizeModel("PainExitPortal", parts, cf)
	portalModel:SetAttribute("Active", active)
	portalModel:SetAttribute("TargetStage", "Naruto")
	portalModel:SetAttribute("PortalMeshName", "01_rift_portal_arch")
	return portalModel
end

return HidanKakuzuProps
