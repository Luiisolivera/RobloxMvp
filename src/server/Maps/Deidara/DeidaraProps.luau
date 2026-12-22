--!strict
-- Fábricas modulares del Cañón de Arcilla de Deidara, inspiradas en DEIDARA1–3.jpg.
-- Reutiliza mallas 3D existentes de ReplicatedStorage.Assets.NarutoPropMeshes con compensación
-- de escala MESH_VISUAL_FIX (y sin usar 03_next_round_portal_pedestal).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DeidaraLayout = require(script.Parent:WaitForChild("DeidaraLayout"))
local Palette = DeidaraLayout.Palette

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

export type SealGateOptions = {
	OpeningWidth: number?,
	WallLength: number?,
	Style: DeidaraLayout.GateStyle?,
	Label: string?,
	SubLabel: string?,
	Locked: boolean?,
}

local DeidaraProps = {}

local MESH_VISUAL_FIX: { [string]: { ScaleMult: number, SinkRatio: number } } = {
	["01_rift_portal_arch"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
	["12_ruined_stone_wall_straight"] = { ScaleMult = 3.2, SinkRatio = 0.35 },
	["19_stone_arch_broken"] = { ScaleMult = 3.6, SinkRatio = 0.37 },
	["20_broken_column"] = { ScaleMult = 3.4, SinkRatio = 0.36 },
	["25_stylized_rock"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["26_rock_slab_tilted"] = { ScaleMult = 3.0, SinkRatio = 0.35 },
	["27_rubble_pile"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["35_crater_impact_rock_base"] = { ScaleMult = 3.6, SinkRatio = 0.36 },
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

function DeidaraProps.PropMesh(
	templateName: string,
	targetCf: CFrame,
	targetHeight: number,
	targetMaxWidth: number?,
	collidable: boolean?
): Model?
	if not DeidaraLayout.USE_HUNYUAN_MESHES then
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

-- Suelo plano de arenisca ocre para cámaras rectangulares y pasillos
function DeidaraProps.CanyonFloor(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}
	local slab = makePart("Part", Vector3.new(width, 1.0, length), cf * CFrame.new(0, -0.1, 0), {
		Name = "CanyonFloorSlab",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandLight,
	})
	table.insert(parts, slab)

	local pathStrip = makePart("Part", Vector3.new(math.min(22, width * 0.34), 0.16, length - 6), cf * CFrame.new(0, 0.44, 0), {
		Name = "CanyonPathStrip",
		Material = Enum.Material.Sand,
		Color = Palette.SandMid,
	})
	markDecorative(pathStrip, false)
	table.insert(parts, pathStrip)

	return finalizeModel("CanyonFloor", parts, cf)
end

-- Cráter de explosión C1/C3 con centro chamuscado y borde irregular de arenisca (DEIDARA1 y DEIDARA2)
function DeidaraProps.ClayBlastCrater(cf: CFrame, radius: number?): Model
	local r = radius or 12
	local parts: { Instance } = {}

	local scorch = makePart("Part", Vector3.new(0.28, r * 1.45, r * 1.45), cf * CFrame.new(0, 0.16, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CraterScorchCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Rock,
		Color = Palette.CraterScorch,
	})
	markDecorative(scorch, false)
	table.insert(parts, scorch)

	local innerRing = makePart("Part", Vector3.new(0.38, r * 1.85, r * 1.85), cf * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CraterAshRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Sandstone,
		Color = Palette.CraterAsh,
	})
	markDecorative(innerRing, false)
	table.insert(parts, innerRing)

	local rimCount = 10
	for i = 1, rimCount do
		local ang = ((i - 1) / rimCount) * math.pi * 2
		local rx = math.sin(ang) * r * 0.96
		local rz = math.cos(ang) * r * 0.96
		local h = 1.2 + (i % 3) * 0.55
		local w = (2 * math.pi * r) / rimCount * 0.95
		local rim = makePart("WedgePart", Vector3.new(w, h, 2.8), cf * CFrame.new(rx, h * 0.45, rz) * CFrame.Angles(0, ang, 0), {
			Name = "CraterRim_" .. tostring(i),
			Material = Enum.Material.Sandstone,
			Color = if i % 2 == 0 then Palette.SandDark else Palette.MesaMid,
		})
		markDecorative(rim, true)
		table.insert(parts, rim)
	end

	return finalizeModel("ClayBlastCrater", parts, cf)
end

-- Montículo de arcilla pálida/polvo de explosión junto a los muros de la arena (DEIDARA2.jpg)
function DeidaraProps.ClayMound(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local main = makeEllipsoid(Vector3.new(15 * s, 7.2 * s, 12 * s), cf * CFrame.new(0, 1.8 * s, 0), {
		Name = "ClayMoundCore",
		Material = Enum.Material.Sand,
		Color = Palette.ClayMound,
	})
	markDecorative(main, true)
	table.insert(parts, main)

	local peak = makeEllipsoid(Vector3.new(8.5 * s, 5.2 * s, 7.5 * s), cf * CFrame.new(1.2 * s, 3.6 * s, -0.8 * s), {
		Name = "ClayMoundPeak",
		Material = Enum.Material.Sand,
		Color = Palette.ClayShade,
	})
	markDecorative(peak, false)
	table.insert(parts, peak)

	return finalizeModel("ClayMound", parts, cf)
end

-- Formación estratificada de risco o mesa rojiza de arenisca (DEIDARA1.jpg y DEIDARA2.jpg)
function DeidaraProps.MesaCliffCluster(cf: CFrame, height: number?, width: number?): Model
	local h = height or 34
	local w = width or 24
	local parts: { Instance } = {}

	local layers = {
		{ Y = 0.0, H = h * 0.42, W = w, D = w * 0.85, Col = Palette.MesaDark },
		{ Y = h * 0.36, H = h * 0.36, W = w * 0.84, D = w * 0.72, Col = Palette.MesaMid },
		{ Y = h * 0.68, H = h * 0.32, W = w * 0.66, D = w * 0.56, Col = Palette.MesaLight },
	}
	for i, l in ipairs(layers) do
		local blk = makePart("Part", Vector3.new(l.W, l.H, l.D), cf * CFrame.new((i - 2) * 1.4, l.Y + l.H * 0.5, 0) * CFrame.Angles(0, math.rad((i - 1) * 9), 0), {
			Name = "MesaLayer_" .. tostring(i),
			Material = Enum.Material.Sandstone,
			Color = l.Col,
		})
		if i > 1 then
			markDecorative(blk, true)
		end
		table.insert(parts, blk)
	end

	local buttress = makePart("WedgePart", Vector3.new(w * 0.42, h * 0.55, w * 0.45), cf * CFrame.new(w * 0.46, h * 0.27, w * 0.12) * CFrame.Angles(0, math.rad(90), 0), {
		Name = "MesaButtress",
		Material = Enum.Material.Sandstone,
		Color = Palette.MesaMid,
	})
	markDecorative(buttress, true)
	table.insert(parts, buttress)

	return finalizeModel("MesaCliffCluster", parts, cf)
end

-- Monolito de arenisca erosionada alrededor del borde de la arena (DEIDARA2.jpg)
function DeidaraProps.ClayMonolith(cf: CFrame, height: number?): Model
	local h = height or 24
	local parts: { Instance } = {}

	local base = makePart("Part", Vector3.new(9.5, 3.2, 8.5), cf * CFrame.new(0, 1.6, 0), {
		Name = "MonolithBase",
		Material = Enum.Material.Sandstone,
		Color = Palette.MesaDark,
	})
	table.insert(parts, base)

	local shaft = makePart("Part", Vector3.new(7.4, h, 6.2), cf * CFrame.new(0, h * 0.5 + 1.0, 0) * CFrame.Angles(math.rad(3), 0, math.rad(-2)), {
		Name = "MonolithShaft",
		Material = Enum.Material.Sandstone,
		Color = Palette.MesaMid,
	})
	table.insert(parts, shaft)

	local cap = makePart("WedgePart", Vector3.new(6.8, h * 0.26, 5.4), cf * CFrame.new(0, h + 1.6, 0) * CFrame.Angles(0, math.rad(180), 0), {
		Name = "MonolithCap",
		Material = Enum.Material.Sandstone,
		Color = Palette.MesaLight,
	})
	markDecorative(cap, true)
	table.insert(parts, cap)

	return finalizeModel("ClayMonolith", parts, cf)
end

-- Escultura icónica del dragón C2 de arcilla blanca posado sobre el acantilado (DEIDARA1.jpg)
function DeidaraProps.ClayDragonStatue(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	-- Pedestal de roca arenisca donde descansa el dragón
	local perch = makePart("Part", Vector3.new(28 * s, 8 * s, 32 * s), cf * CFrame.new(0, 4 * s, 0), {
		Name = "DragonPerchRock",
		Material = Enum.Material.Sandstone,
		Color = Palette.MesaMid,
	})
	table.insert(parts, perch)

	local bodyCf = cf * CFrame.new(0, 16 * s, 0)
	local torso = makeEllipsoid(Vector3.new(10 * s, 9.5 * s, 21 * s), bodyCf * CFrame.Angles(math.rad(-14), 0, 0), {
		Name = "ClayDragonTorso",
		Material = Enum.Material.Limestone,
		Color = Palette.ClayWhite,
	})
	markDecorative(torso, true)
	table.insert(parts, torso)

	-- Cuello estilizado origami en S y cabeza con cuernos mirando hacia +Z local
	local neckPts = {
		{ Pos = Vector3.new(0, 20.5, 8.5), Size = Vector3.new(5.6, 5.8, 7.6), Pitch = -38 },
		{ Pos = Vector3.new(0, 26.2, 11.4), Size = Vector3.new(4.8, 5.2, 7.2), Pitch = -48 },
		{ Pos = Vector3.new(0, 31.4, 13.8), Size = Vector3.new(4.3, 4.5, 6.2), Pitch = -18 },
	}
	for i, np in ipairs(neckPts) do
		local seg = makeEllipsoid(np.Size * s, cf * CFrame.new(np.Pos * s) * CFrame.Angles(math.rad(np.Pitch), 0, 0), {
			Name = "DragonNeck_" .. tostring(i),
			Material = Enum.Material.Limestone,
			Color = if i % 2 == 0 then Palette.ClayShade else Palette.ClayWhite,
		})
		markDecorative(seg, true)
		table.insert(parts, seg)
	end

	local headCf = cf * CFrame.new(0, 32.8 * s, 18.2 * s) * CFrame.Angles(math.rad(14), 0, 0)
	local skull = makeEllipsoid(Vector3.new(5.2 * s, 4.0 * s, 7.8 * s), headCf, {
		Name = "DragonSkull",
		Material = Enum.Material.Limestone,
		Color = Palette.ClayWhite,
	})
	markDecorative(skull, true)
	table.insert(parts, skull)

	local jaw = makePart("WedgePart", Vector3.new(3.4 * s, 1.8 * s, 5.6 * s), headCf * CFrame.new(0, -1.8 * s, 1.2 * s) * CFrame.Angles(math.rad(28), 0, 0), {
		Name = "DragonJaw",
		Material = Enum.Material.Limestone,
		Color = Palette.ClayShade,
	})
	markDecorative(jaw, false)
	table.insert(parts, jaw)

	for _, side in ipairs({ -1, 1 }) do
		local horn = makePart("WedgePart", Vector3.new(1.1 * s, 2.2 * s, 6.5 * s), headCf * CFrame.new(side * 1.9 * s, 2.4 * s, -2.5 * s) * CFrame.Angles(math.rad(-26), math.rad(side * -16), 0), {
			Name = "DragonHorn_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = Palette.ClayShade,
		})
		markDecorative(horn, false)
		table.insert(parts, horn)

		-- Alas angulares facetadas de arcilla C2 desplegadas
		local wingCf = cf * CFrame.new(side * 14.5 * s, 27.5 * s, 1.5 * s) * CFrame.Angles(math.rad(10), math.rad(side * -18), math.rad(side * 24))
		local wingMain = makePart("WedgePart", Vector3.new(1.2 * s, 14.5 * s, 24 * s), wingCf * CFrame.Angles(0, math.rad(90), 0), {
			Name = "DragonWingMain_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = Palette.ClayWhite,
		})
		markDecorative(wingMain, true)
		table.insert(parts, wingMain)

		local wingTip = makePart("WedgePart", Vector3.new(1.0 * s, 10 * s, 16 * s), wingCf * CFrame.new(side * 10 * s, 5.5 * s, -4.5 * s) * CFrame.Angles(0, math.rad(90 + side * -14), math.rad(side * 18)), {
			Name = "DragonWingTip_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = Palette.ClayShade,
		})
		markDecorative(wingTip, true)
		table.insert(parts, wingTip)

		-- Patas apoyadas en el risco
		for _, fz in ipairs({ 6.5, -5.8 }) do
			local leg = makePart("Part", Vector3.new(2.8 * s, 10.5 * s, 3.2 * s), cf * CFrame.new(side * 4.8 * s, 11.2 * s, fz * s) * CFrame.Angles(math.rad(fz > 0 and -12 or 14), 0, 0), {
				Name = "DragonLeg",
				Material = Enum.Material.Limestone,
				Color = Palette.ClayWhite,
			})
			markDecorative(leg, true)
			table.insert(parts, leg)
		end
	end

	-- Cola curva elevada con púa final
	local tailPts = {
		{ Pos = Vector3.new(0, 12.6, -11.5), Size = Vector3.new(5.2, 4.8, 9.5), Pitch = 14 },
		{ Pos = Vector3.new(-2.8, 12.2, -19.2), Size = Vector3.new(3.6, 3.6, 8.6), Pitch = -12 },
		{ Pos = Vector3.new(-6.4, 15.8, -24.5), Size = Vector3.new(2.2, 2.4, 7.6), Pitch = -42 },
	}
	for i, tp in ipairs(tailPts) do
		local tSeg = makeEllipsoid(tp.Size * s, cf * CFrame.new(tp.Pos * s) * CFrame.Angles(math.rad(tp.Pitch), math.rad(i * 12), 0), {
			Name = "DragonTail_" .. tostring(i),
			Material = Enum.Material.Limestone,
			Color = Palette.ClayShade,
		})
		markDecorative(tSeg, true)
		table.insert(parts, tSeg)
	end

	return finalizeModel("ClayDragonStatue", parts, cf)
end

-- Escultura del ave gigante de arcilla blanca con alas abiertas posada en el risco derecho (DEIDARA1.jpg)
function DeidaraProps.ClayBirdStatue(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local perch = makePart("Part", Vector3.new(22 * s, 10 * s, 22 * s), cf * CFrame.new(0, 5 * s, 0), {
		Name = "BirdPerchRock",
		Material = Enum.Material.Sandstone,
		Color = Palette.MesaMid,
	})
	table.insert(parts, perch)

	local body = makeEllipsoid(Vector3.new(8.5 * s, 9.2 * s, 14.5 * s), cf * CFrame.new(0, 16.5 * s, 0) * CFrame.Angles(math.rad(-26), 0, 0), {
		Name = "ClayBirdBody",
		Material = Enum.Material.Limestone,
		Color = Palette.ClayWhite,
	})
	markDecorative(body, true)
	table.insert(parts, body)

	local head = makeEllipsoid(Vector3.new(4.4 * s, 4.2 * s, 5.2 * s), cf * CFrame.new(0, 23.2 * s, 5.2 * s), {
		Name = "ClayBirdHead",
		Material = Enum.Material.Limestone,
		Color = Palette.ClayWhite,
	})
	markDecorative(head, true)
	table.insert(parts, head)

	local beak = makePart("WedgePart", Vector3.new(1.8 * s, 2.4 * s, 4.2 * s), cf * CFrame.new(0, 22.6 * s, 8.6 * s) * CFrame.Angles(math.rad(158), 0, 0), {
		Name = "ClayBirdBeak",
		Material = Enum.Material.Limestone,
		Color = Palette.ClayShade,
	})
	markDecorative(beak, false)
	table.insert(parts, beak)

	for _, side in ipairs({ -1, 1 }) do
		for fIdx = 1, 4 do
			local span = (6 + fIdx * 5.2) * s
			local feather = makeEllipsoid(Vector3.new(10.5 * s, 1.4 * s, (5.8 - fIdx * 0.45) * s), cf * CFrame.new(side * span, (20.2 + fIdx * 2.8) * s, (1.2 - fIdx * 0.8) * s) * CFrame.Angles(math.rad(14), math.rad(side * (-10 - fIdx * 4)), math.rad(side * (24 + fIdx * 5))), {
				Name = "BirdFeather_" .. tostring(fIdx) .. (if side == -1 then "L" else "R"),
				Material = Enum.Material.Limestone,
				Color = if fIdx % 2 == 0 then Palette.ClayShade else Palette.ClayWhite,
			})
			markDecorative(feather, true)
			table.insert(parts, feather)
		end
	end

	local tail = makePart("WedgePart", Vector3.new(10.5 * s, 1.4 * s, 11.5 * s), cf * CFrame.new(0, 12.2 * s, -9.2 * s) * CFrame.Angles(math.rad(-22), 0, 0), {
		Name = "ClayBirdTail",
		Material = Enum.Material.Limestone,
		Color = Palette.ClayShade,
	})
	markDecorative(tail, false)
	table.insert(parts, tail)

	return finalizeModel("ClayBirdStatue", parts, cf)
end

-- Arbusto seco del desierto / cañón
function DeidaraProps.ScrubBush(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	for i, off in ipairs({ Vector3.new(0, 1.1, 0), Vector3.new(-1.4, 0.8, 0.6), Vector3.new(1.5, 0.9, -0.5) }) do
		local b = makeEllipsoid(Vector3.new(3.2 * s, 2.2 * s, 2.8 * s), cf * CFrame.new(off * s), {
			Name = "Scrub_" .. tostring(i),
			Material = Enum.Material.Grass,
			Color = Palette.ScrubGrass,
		})
		markDecorative(b, false)
		table.insert(parts, b)
	end
	return finalizeModel("ScrubBush", parts, cf)
end

-- Polvo fino cálido suspendido en el cañón
function DeidaraProps.CanyonDustVolume(cf: CFrame, areaSize: Vector3, rate: number?): Model
	local holder = makePart("Part", areaSize, cf, {
		Name = "CanyonDustEmitter",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(holder, false)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Palette.ClayMound, Palette.SandLight)
	emitter.LightEmission = 0.08
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.35, 0.78),
		NumberSequenceKeypoint.new(0.75, 0.82),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 2.8) })
	emitter.Lifetime = NumberRange.new(4, 8)
	emitter.Rate = rate or 10
	emitter.Speed = NumberRange.new(1.0, 2.6)
	emitter.SpreadAngle = Vector2.new(90, 20)
	emitter.Parent = holder

	return finalizeModel("CanyonDustVolume", { holder }, cf)
end

-- Puerta corrediza de piedra arenisca con sello entre cámaras 1–4
function DeidaraProps.ChamberSealGate(cf: CFrame, opts: SealGateOptions?): Model
	local openingW = (opts and opts.OpeningWidth) or 28
	local wallLen = (opts and opts.WallLength) or 140
	local style: DeidaraLayout.GateStyle = (opts and opts.Style) or "Combat"
	local locked = if opts and opts.Locked ~= nil then opts.Locked else true
	local isBoss = (style == "BossDeidara")
	local accent = if locked then Palette.SealSealed else (if isBoss then Palette.PortalTeal else Palette.SealOpen)
	local labelText = (opts and opts.Label) or (if isBoss then "CRÁTER DE DEIDARA" else "SIGUIENTE SALA")
	local subLabelText = (opts and opts.SubLabel) or (if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza")

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 3.0
	local doorH = if isBoss then 26 else 20

	for _, sx in ipairs({ -pillarX, pillarX }) do
		table.insert(parts, makePart("Part", Vector3.new(6.4, 3.0, 6.4), cf * CFrame.new(sx, 1.5, 0), {
			Name = "GatePlinth",
			Material = Enum.Material.Sandstone,
			Color = Palette.MesaDark,
		}))
		table.insert(parts, makePart("Part", Vector3.new(4.8, doorH + 5, 4.8), cf * CFrame.new(sx, (doorH + 5) * 0.5, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Sandstone,
			Color = Palette.StoneWall,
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
		Material = Enum.Material.Sandstone,
		Color = Palette.MesaDark,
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
	titleLbl.TextColor3 = Color3.fromRGB(255, 246, 228)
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
	statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.PortalTeal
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
			Material = Enum.Material.Sandstone,
			Color = if isBoss then Palette.MesaDark else Palette.StoneDark,
			CanCollide = locked,
		})
		local bar = makePart("Part", Vector3.new(leafW - 1.2, 1.2, 2.4), if locked then closedCf else openCf, {
			Name = "LeafRuneBar",
			Material = Enum.Material.Neon,
			Color = Palette.ClayWhite,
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
		table.insert(parts, makePart("Part", Vector3.new(sideSpan, 5.4, 3.8), cf * CFrame.new(wx, 2.7, 0), {
			Name = if side == -1 then "GateWingLeft" else "GateWingRight",
			Material = Enum.Material.Sandstone,
			Color = Palette.StoneDark,
		}))
	end

	local model = finalizeModel("ExitSealGate", parts, cf)
	model:SetAttribute("Locked", locked)
	model:SetAttribute("GateStyle", style)
	return model
end

-- Portal 3D de Hunyuan (01_rift_portal_arch) adornado con alas de arcilla blanca DETRÁS de Deidara (DEIDARA3.jpg).
-- Se activa con un vórtice turquesa-violeta hacia el bosque de Hidan y Kakuzu.
function DeidaraProps.HidanKakuzuExitPortal(cf: CFrame, opts: PortalOptions?): Model
	local active = (opts ~= nil and opts.Active == true)
	local archH = (opts and opts.ArchHeight) or 38
	local targetLabel = (opts and opts.TargetLabel) or "BOSQUE DE JASHIN · HIDAN Y KAKUZU"
	local subLabel = (opts and opts.SubLabel) or (if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Deidara")

	local parts: { Instance } = {}

	-- Base escalonada limpia de arenisca (sin 03_next_round_portal_pedestal)
	table.insert(parts, makePart("Part", Vector3.new(44, 1.6, 17), cf * CFrame.new(0, 0.8, 0), {
		Name = "PortalStepBaseLower",
		Material = Enum.Material.Sandstone,
		Color = Palette.MesaDark,
	}))
	table.insert(parts, makePart("Part", Vector3.new(36, 1.4, 13), cf * CFrame.new(0, 2.1, 0), {
		Name = "PortalStepBaseUpper",
		Material = Enum.Material.Sandstone,
		Color = Palette.StoneWall,
	}))

	local archMesh = DeidaraProps.PropMesh("01_rift_portal_arch", cf * CFrame.new(0, 1.6, 0), archH, 44, false)
	if archMesh then
		archMesh.Name = "HunyuanPortalArch"
		table.insert(parts, archMesh)
	end

	-- Alas esculpidas de arcilla blanca flanqueando los pilares y el arco superior (DEIDARA3.jpg)
	local wingSpecs = {
		{ X = 17.5, Y = 14.5, Z = 1.2, W = 12.0, H = 3.2, Roll = 28 },
		{ X = 18.8, Y = 18.2, Z = 1.0, W = 14.5, H = 3.4, Roll = 38 },
		{ X = 16.5, Y = 31.0, Z = 1.4, W = 13.0, H = 3.2, Roll = 52 },
		{ X = 10.5, Y = 36.8, Z = 1.5, W = 10.0, H = 2.8, Roll = 64 },
	}
	for idx, ws in ipairs(wingSpecs) do
		for _, side in ipairs({ -1, 1 }) do
			local wing = makeEllipsoid(Vector3.new(ws.W, ws.H, 1.8), cf * CFrame.new(side * ws.X, ws.Y, ws.Z) * CFrame.Angles(0, math.rad(side * -12), math.rad(side * ws.Roll)), {
				Name = "PortalClayWing_" .. tostring(idx) .. (if side == -1 then "L" else "R"),
				Material = Enum.Material.Limestone,
				Color = if idx % 2 == 0 then Palette.ClayShade else Palette.ClayWhite,
			})
			markDecorative(wing, true)
			table.insert(parts, wing)
		end
	end

	local coreCenter = cf * CFrame.new(0, archH * 0.43 + 1.4, 0)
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
	coreLight.Color = Palette.PortalTeal
	coreLight.Brightness = if active then 5.0 else 0
	coreLight.Range = 54
	coreLight.Enabled = active
	coreLight.Parent = portalCore

	local vortexParticles = Instance.new("ParticleEmitter")
	vortexParticles.Name = "PortalVortexParticles"
	vortexParticles.Color = ColorSequence.new(Palette.PortalTeal, Palette.PortalViolet)
	vortexParticles.LightEmission = 0.85
	vortexParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.8),
		NumberSequenceKeypoint.new(0.5, 1.0),
		NumberSequenceKeypoint.new(1, 0),
	})
	vortexParticles.Lifetime = NumberRange.new(0.8, 1.6)
	vortexParticles.Rate = if active then 50 else 0
	vortexParticles.Speed = NumberRange.new(4, 10)
	vortexParticles.SpreadAngle = Vector2.new(180, 180)
	vortexParticles.Parent = portalCore

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HidanKakuzuPortalPrompt"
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
		Color = Palette.PortalViolet,
		Transparency = if active then 0.45 else 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, energyRing)

	table.insert(parts, makePart("Part", Vector3.new(22, 22, 6), coreCenter, {
		Name = "HidanKakuzuPortalTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = active,
		CastShadow = false,
	}))

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, archH + 10.5, 0), {
		Name = "PortalSignAnchor",
		Transparency = 1,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PortalSignGui"
	gui.Size = UDim2.new(0, 340, 0, 64)
	gui.MaxDistance = 200
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = if active then Palette.PortalTeal else Color3.fromRGB(224, 214, 198)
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
	statusLbl.TextColor3 = if active then Palette.PortalViolet else Color3.fromRGB(255, 146, 118)
	statusLbl.TextStrokeTransparency = 0.2
	statusLbl.Text = subLabel
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	local portalModel = finalizeModel("HidanKakuzuExitPortal", parts, cf)
	portalModel:SetAttribute("Active", active)
	portalModel:SetAttribute("TargetStage", "HidanKakuzu")
	portalModel:SetAttribute("PortalMeshName", "01_rift_portal_arch")
	return portalModel
end

return DeidaraProps
