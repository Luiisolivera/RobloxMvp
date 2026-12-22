--!strict
-- Fábricas modulares de la Dimensión Kamui (Obito), inspiradas en OBITO1–3.jpg.
-- Reutiliza mallas 3D existentes de ReplicatedStorage.Assets.NarutoPropMeshes con compensación
-- de escala MESH_VISUAL_FIX (y sin usar 03_next_round_portal_pedestal).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ObitoLayout = require(script.Parent:WaitForChild("ObitoLayout"))
local Palette = ObitoLayout.Palette

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

export type SealGateOptions = {
	OpeningWidth: number?,
	WallLength: number?,
	Style: ObitoLayout.GateStyle?,
	Label: string?,
	SubLabel: string?,
	Locked: boolean?,
}

local ObitoProps = {}

local MESH_VISUAL_FIX: { [string]: { ScaleMult: number, SinkRatio: number } } = {
	["01_rift_portal_arch"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
	["20_broken_column"] = { ScaleMult = 3.4, SinkRatio = 0.36 },
	["26_rock_slab_tilted"] = { ScaleMult = 3.0, SinkRatio = 0.35 },
	["27_rubble_pile"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["44_broken_runic_monolith"] = { ScaleMult = 3.8, SinkRatio = 0.37 },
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

function ObitoProps.PropMesh(
	templateName: string,
	targetCf: CFrame,
	targetHeight: number,
	targetMaxWidth: number?,
	collidable: boolean?
): Model?
	if not ObitoLayout.USE_HUNYUAN_MESHES then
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

-- Plataforma cúbica escalonada de piedra oscura con rejilla geométrica (OBITO1 y OBITO2)
function ObitoProps.KamuiPlatform(cf: CFrame, width: number, length: number, depth: number?): Model
	local d = depth or 18
	local parts: { Instance } = {}

	-- Bloque principal transitable (cara superior en y = 0 relativo a cf)
	table.insert(parts, makePart("Part", Vector3.new(width, d, length), cf * CFrame.new(0, -d * 0.5, 0), {
		Name = "KamuiDeckCore",
		Material = Enum.Material.Slate,
		Color = Palette.BlockTop,
	}))

	-- Borde perimetral más oscuro en cubos salientes (OBITO1.jpg)
	local rimThick = 6
	for _, side in ipairs({ -1, 1 }) do
		local xRim = makePart("Part", Vector3.new(rimThick, d + 6, length + 2), cf * CFrame.new(side * (width * 0.5 - rimThick * 0.35), -d * 0.5 - 3, 0), {
			Name = if side == -1 then "RimLeft" else "RimRight",
			Material = Enum.Material.Basalt,
			Color = Palette.BlockDark,
		})
		markDecorative(xRim, true)
		table.insert(parts, xRim)
	end

	-- Líneas sutiles de cuadrícula sobre la losa
	local step = 22
	local countZ = math.max(1, math.floor(length / step))
	for i = 0, countZ do
		local lz = -length * 0.5 + i * (length / countZ)
		local line = makePart("Part", Vector3.new(width - 4, 0.14, 0.55), cf * CFrame.new(0, 0.05, lz), {
			Name = "GridZ_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.BlockJoint,
		})
		markDecorative(line, false)
		table.insert(parts, line)
	end

	local countX = math.max(1, math.floor(width / step))
	for i = 0, countX do
		local lx = -width * 0.5 + i * (width / countX)
		local line = makePart("Part", Vector3.new(0.55, 0.14, length - 4), cf * CFrame.new(lx, 0.05, 0), {
			Name = "GridX_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.BlockJoint,
		})
		markDecorative(line, false)
		table.insert(parts, line)
	end

	return finalizeModel("KamuiPlatform", parts, cf)
end

-- Monolito / prisma vertical de basalto característico de Kamui (OBITO1 y OBITO2)
function ObitoProps.KamuiMonolith(cf: CFrame, width: number, height: number, addVioletRim: boolean?): Model
	local parts: { Instance } = {}
	local body = makePart("Part", Vector3.new(width, height, width), cf * CFrame.new(0, height * 0.5 - 24, 0), {
		Name = "MonolithBlock",
		Material = Enum.Material.Basalt,
		Color = Palette.BlockSide,
	})
	markDecorative(body, true)
	table.insert(parts, body)

	local cap = makePart("Part", Vector3.new(width * 0.92, 2.2, width * 0.92), cf * CFrame.new(0, height - 23.2, 0), {
		Name = "MonolithCap",
		Material = Enum.Material.Slate,
		Color = Palette.BlockTop,
	})
	markDecorative(cap, false)
	table.insert(parts, cap)

	if addVioletRim then
		local rim = makePart("Part", Vector3.new(width * 0.96, 0.65, width * 0.96), cf * CFrame.new(0, height - 24.4, 0), {
			Name = "VioletRimGlow",
			Material = Enum.Material.Neon,
			Color = Palette.RimViolet,
			Transparency = 0.45,
		})
		markDecorative(rim, false)
		table.insert(parts, rim)
	end

	return finalizeModel("KamuiMonolith", parts, cf)
end

-- Cubo flotante suspendido en el aire de la Dimensión Kamui (OBITO1 y OBITO2)
function ObitoProps.FloatingCube(cf: CFrame, size: number): Model
	local parts: { Instance } = {}
	local cube = makePart("Part", Vector3.new(size, size, size), cf * CFrame.Angles(math.rad(18), math.rad(34), math.rad(12)), {
		Name = "SuspendedCube",
		Material = Enum.Material.Basalt,
		Color = Palette.BlockSide,
	})
	markDecorative(cube, true)
	table.insert(parts, cube)
	return finalizeModel("FloatingCube", parts, cf)
end

-- Bruma dimensional púrpura-gris flotando bajo los bloques
function ObitoProps.KamuiVoidMist(cf: CFrame, areaSize: Vector3, rate: number?): Model
	local holder = makePart("Part", areaSize, cf, {
		Name = "KamuiMistEmitter",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(holder, false)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Palette.MistGrey, Palette.MistPurple)
	emitter.LightEmission = 0.25
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.28, 0.62),
		NumberSequenceKeypoint.new(0.75, 0.68),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 22) })
	emitter.Lifetime = NumberRange.new(5, 9)
	emitter.Rate = rate or 10
	emitter.Speed = NumberRange.new(1.5, 3.8)
	emitter.SpreadAngle = Vector2.new(90, 20)
	emitter.Parent = holder

	return finalizeModel("KamuiVoidMist", { holder }, cf)
end

-- Puerta corrediza dimensional de basalto entre plataformas
function ObitoProps.ChamberSealGate(cf: CFrame, opts: SealGateOptions?): Model
	local openingW = (opts and opts.OpeningWidth) or 28
	local wallLen = (opts and opts.WallLength) or 140
	local style: ObitoLayout.GateStyle = (opts and opts.Style) or "Combat"
	local locked = if opts and opts.Locked ~= nil then opts.Locked else true
	local isBoss = (style == "BossObito")
	local accent = if locked then Palette.SealSealed else (if isBoss then Palette.PortalCrimson else Palette.SealOpen)
	local labelText = (opts and opts.Label) or (if isBoss then "NÚCLEO DE KAMUI · OBITO" else "SIGUIENTE PLATAFORMA")
	local subLabelText = (opts and opts.SubLabel) or (if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza")

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 3.0
	local doorH = if isBoss then 26 else 20

	for _, sx in ipairs({ -pillarX, pillarX }) do
		table.insert(parts, makePart("Part", Vector3.new(6.4, 3.0, 6.4), cf * CFrame.new(sx, 1.5, 0), {
			Name = "GatePlinth",
			Material = Enum.Material.Basalt,
			Color = Palette.BlockDark,
		}))
		table.insert(parts, makePart("Part", Vector3.new(4.8, doorH + 5, 4.8), cf * CFrame.new(sx, (doorH + 5) * 0.5, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Basalt,
			Color = Palette.BlockSide,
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

	table.insert(parts, makePart("Part", Vector3.new(openingW + 16, 3.4, 5.6), cf * CFrame.new(0, doorH + 2.6, 0), {
		Name = "GateLintel",
		Material = Enum.Material.Basalt,
		Color = Palette.BlockDark,
	}))

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, doorH + 6.4, 0), {
		Name = "GateCrestOrb",
		Transparency = 1,
		Color = accent,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "GateSignGui"
	gui.Size = UDim2.new(0, 290, 0, 56)
	gui.MaxDistance = 140
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = Color3.fromRGB(238, 232, 255)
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
	statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.RimViolet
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
			Material = Enum.Material.Basalt,
			Color = if isBoss then Palette.BlockJoint else Palette.BlockDark,
			CanCollide = locked,
		})
		local bar = makePart("Part", Vector3.new(leafW - 1.2, 1.2, 2.4), if locked then closedCf else openCf, {
			Name = "LeafGlowBar",
			Material = Enum.Material.Neon,
			Color = Palette.RimViolet,
			Transparency = 0.45,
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
			Material = Enum.Material.Basalt,
			Color = Palette.BlockSide,
		}))
	end

	local model = finalizeModel("ExitSealGate", parts, cf)
	model:SetAttribute("Locked", locked)
	model:SetAttribute("GateStyle", style)
	return model
end

-- Portal 3D de Hunyuan (01_rift_portal_arch) rodeado de esquirlas rúnicas flotantes (OBITO3.jpg).
-- Se activa con vórtice carmesí-magenta hacia el campo de meteoros de Madara.
function ObitoProps.MadaraExitPortal(cf: CFrame, opts: PortalOptions?): Model
	local active = (opts ~= nil and opts.Active == true)
	local archH = (opts and opts.ArchHeight) or 38
	local targetLabel = (opts and opts.TargetLabel) or "CAMPO DE GUERRA · MADARA"
	local subLabel = (opts and opts.SubLabel) or (if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Obito")

	local parts: { Instance } = {}

	table.insert(parts, makePart("Part", Vector3.new(44, 1.8, 17), cf * CFrame.new(0, 0.9, 0), {
		Name = "PortalStepBaseLower",
		Material = Enum.Material.Basalt,
		Color = Palette.BlockDark,
	}))
	table.insert(parts, makePart("Part", Vector3.new(36, 1.4, 13), cf * CFrame.new(0, 2.2, 0), {
		Name = "PortalStepBaseUpper",
		Material = Enum.Material.Slate,
		Color = Palette.BlockTop,
	}))

	local archMesh = ObitoProps.PropMesh("01_rift_portal_arch", cf * CFrame.new(0, 1.6, 0), archH, 44, false)
	if archMesh then
		archMesh.Name = "HunyuanPortalArch"
		table.insert(parts, archMesh)
	end

	-- Anillo de esquirlas rúnicas flotantes alrededor del portal (OBITO3.jpg)
	local coreCenter = cf * CFrame.new(0, archH * 0.45 + 1.6, 0)
	local shardCount = 10
	for i = 1, shardCount do
		local ang = ((i - 1) / shardCount) * math.pi * 2
		local rShard = 26
		local sx = math.cos(ang) * rShard
		local sy = math.sin(ang) * rShard
		local shard = makePart("Part", Vector3.new(6.8, 4.2, 3.6), coreCenter * CFrame.new(sx, sy, 0) * CFrame.Angles(0, 0, ang + math.rad(16)), {
			Name = "FloatingRunicShard_" .. tostring(i),
			Material = Enum.Material.Basalt,
			Color = Palette.BlockSide,
		})
		markDecorative(shard, true)
		table.insert(parts, shard)
	end

	local portalCore = makePart("Part", Vector3.new(1.6, 21.5, 21.5), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if active then Palette.PortalCrimson else Palette.PortalDormant,
		Transparency = if active then 0.16 else 0.86,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "PortalLight"
	coreLight.Color = Palette.PortalCrimson
	coreLight.Brightness = if active then 5.2 else 0
	coreLight.Range = 58
	coreLight.Enabled = active
	coreLight.Parent = portalCore

	local vortexParticles = Instance.new("ParticleEmitter")
	vortexParticles.Name = "PortalVortexParticles"
	vortexParticles.Color = ColorSequence.new(Palette.PortalCoreHot, Palette.PortalMagenta)
	vortexParticles.LightEmission = 0.9
	vortexParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.8),
		NumberSequenceKeypoint.new(0.5, 1.1),
		NumberSequenceKeypoint.new(1, 0),
	})
	vortexParticles.Lifetime = NumberRange.new(0.8, 1.6)
	vortexParticles.Rate = if active then 52 else 0
	vortexParticles.Speed = NumberRange.new(4, 10)
	vortexParticles.SpreadAngle = Vector2.new(180, 180)
	vortexParticles.Parent = portalCore

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MadaraPortalPrompt"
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
		Color = Palette.PortalMagenta,
		Transparency = if active then 0.45 else 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, energyRing)

	table.insert(parts, makePart("Part", Vector3.new(22, 22, 6), coreCenter, {
		Name = "MadaraPortalTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = active,
		CastShadow = false,
	}))

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, archH + 13.5, 0), {
		Name = "PortalSignAnchor",
		Transparency = 1,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PortalSignGui"
	gui.Size = UDim2.new(0, 320, 0, 64)
	gui.MaxDistance = 220
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = if active then Palette.PortalCoreHot else Color3.fromRGB(210, 206, 224)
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
	statusLbl.TextColor3 = if active then Palette.PortalCrimson else Color3.fromRGB(255, 146, 118)
	statusLbl.TextStrokeTransparency = 0.2
	statusLbl.Text = subLabel
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	local portalModel = finalizeModel("MadaraExitPortal", parts, cf)
	portalModel:SetAttribute("Active", active)
	portalModel:SetAttribute("TargetStage", "Madara")
	portalModel:SetAttribute("PortalMeshName", "01_rift_portal_arch")
	return portalModel
end

return ObitoProps
