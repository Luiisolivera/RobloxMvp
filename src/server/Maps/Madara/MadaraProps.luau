--!strict
-- Fábricas modulares del Campo de Guerra / Cráter de Madara, inspiradas en MADARA1–3.jpg.
-- Reutiliza mallas 3D existentes de ReplicatedStorage.Assets.NarutoPropMeshes con compensación
-- de escala MESH_VISUAL_FIX (y sin usar 03_next_round_portal_pedestal).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MadaraLayout = require(script.Parent:WaitForChild("MadaraLayout"))
local Palette = MadaraLayout.Palette

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

export type SealGateOptions = {
	OpeningWidth: number?,
	WallLength: number?,
	Style: MadaraLayout.GateStyle?,
	Label: string?,
	SubLabel: string?,
	Locked: boolean?,
}

local MadaraProps = {}

local MESH_VISUAL_FIX: { [string]: { ScaleMult: number, SinkRatio: number } } = {
	["01_rift_portal_arch"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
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

function MadaraProps.PropMesh(
	templateName: string,
	targetCf: CFrame,
	targetHeight: number,
	targetMaxWidth: number?,
	collidable: boolean?
): Model?
	if not MadaraLayout.USE_HUNYUAN_MESHES then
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

-- Meteoro ardiente suspendido sobre el campo de batalla (Tengai Shinsei — MADARA1.jpg)
function MadaraProps.SuspendedMeteor(cf: CFrame, diameter: number?): Model
	local d = diameter or 46
	local parts: { Instance } = {}

	local core = makePart("Part", Vector3.new(d, d * 0.92, d * 0.96), cf * CFrame.Angles(math.rad(18), math.rad(28), math.rad(14)), {
		Name = "MeteorCore",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Basalt,
		Color = Palette.MeteorRock,
	})
	markDecorative(core, true)
	table.insert(parts, core)

	local magma = makePart("Part", Vector3.new(d * 0.94, d * 0.42, d * 1.02), cf * CFrame.Angles(math.rad(-22), math.rad(42), math.rad(30)), {
		Name = "MeteorMagmaBand",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Palette.MeteorMagma,
		Transparency = 0.18,
	})
	markDecorative(magma, false)
	local light = Instance.new("PointLight")
	light.Color = Palette.MeteorMagma
	light.Brightness = 3.2
	light.Range = d * 2.2
	light.Parent = magma

	local smoke = Instance.new("ParticleEmitter")
	smoke.Color = ColorSequence.new(Palette.MeteorMagma, Color3.fromRGB(48, 38, 36))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, d * 0.25), NumberSequenceKeypoint.new(1, d * 0.5) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(2, 4)
	smoke.Rate = 14
	smoke.Speed = NumberRange.new(4, 9)
	smoke.Parent = magma
	table.insert(parts, magma)

	return finalizeModel("SuspendedMeteor", parts, cf)
end

-- Espada o kunai clavado en la roca como vestigio de la Guerra Ninja (MADARA1.jpg)
function MadaraProps.PlantedBlade(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local blade = makePart("Part", Vector3.new(0.75 * s, 9.5 * s, 1.5 * s), cf * CFrame.new(0, 4.2 * s, 0) * CFrame.Angles(math.rad(14), 0, math.rad(-10)), {
		Name = "SwordBlade",
		Material = Enum.Material.Metal,
		Color = Palette.BladeSteel,
	})
	local guard = makePart("Part", Vector3.new(3.6 * s, 0.7 * s, 1.4 * s), cf * CFrame.new(-0.8 * s, 8.6 * s, 1.0 * s) * CFrame.Angles(math.rad(14), 0, math.rad(-10)), {
		Name = "SwordGuard",
		Material = Enum.Material.Metal,
		Color = Palette.BladeHilt,
	})
	local hilt = makePart("Part", Vector3.new(0.8 * s, 2.8 * s, 0.8 * s), cf * CFrame.new(-1.1 * s, 10.1 * s, 1.4 * s) * CFrame.Angles(math.rad(14), 0, math.rad(-10)), {
		Name = "SwordHilt",
		Material = Enum.Material.Wood,
		Color = Palette.RootWood,
	})
	markDecorative(blade, true)
	markDecorative(guard, false)
	markDecorative(hilt, false)
	table.insert(parts, blade)
	table.insert(parts, guard)
	table.insert(parts, hilt)

	return finalizeModel("PlantedBlade", parts, cf)
end

-- Laja gigante irregular inclinada alrededor del cráter (MADARA1 y MADARA2)
function MadaraProps.JaggedRockSlab(cf: CFrame, width: number, height: number, tiltDeg: number?): Model
	local tilt = tiltDeg or 28
	local parts: { Instance } = {}
	local slab = makePart("WedgePart", Vector3.new(width, height, width * 0.58), cf * CFrame.new(0, height * 0.36, 0) * CFrame.Angles(0, 0, math.rad(tilt)), {
		Name = "CraterRockSlab",
		Material = Enum.Material.Rock,
		Color = Palette.CliffRock,
	})
	markDecorative(slab, true)
	table.insert(parts, slab)
	return finalizeModel("JaggedRockSlab", parts, cf)
end

-- Raíces retorcidas gigantes del Árbol Divino asomando tras el cráter (MADARA2.jpg)
function MadaraProps.GodTreeRoots(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	for i = 1, 4 do
		local curCf = cf * CFrame.new((i - 2.5) * 14 * s, 0, 0) * CFrame.Angles(0, math.rad((i - 2.5) * 18), math.rad((i % 2 == 0 and 18 or -18)))
		for seg = 1, 4 do
			local len = 22 * s
			local thick = (8.5 - seg * 1.4) * s
			local limb = makePart("Part", Vector3.new(thick, len, thick), curCf * CFrame.new(0, len * 0.45, 0), {
				Name = "RootSeg_" .. tostring(i) .. "_" .. tostring(seg),
				Material = Enum.Material.Wood,
				Color = Palette.RootWood,
			})
			markDecorative(limb, true)
			table.insert(parts, limb)
			curCf = curCf * CFrame.new(0, len * 0.85, 0) * CFrame.Angles(math.rad(-14), 0, math.rad(seg * (i % 2 == 0 and -16 or 16)))
		end
	end
	return finalizeModel("GodTreeRoots", parts, cf)
end

-- Fisura brillante carmesí irradiando chakra en el suelo del cráter (MADARA2.jpg)
function MadaraProps.ChakraFissure(cf: CFrame, length: number): Model
	local parts: { Instance } = {}
	local glow = makePart("Part", Vector3.new(1.6, 0.25, length), cf * CFrame.new(0, 0.14, 0), {
		Name = "FissureGlow",
		Material = Enum.Material.Neon,
		Color = Palette.CraterFissure,
		Transparency = 0.22,
	})
	markDecorative(glow, false)
	table.insert(parts, glow)
	return finalizeModel("ChakraFissure", parts, cf)
end

-- Gran Luna Carmesí (Tsukuyomi Infinito) suspendida tras el cráter de Madara (MADARA2.jpg)
function MadaraProps.BloodMoonSphere(cf: CFrame, diameter: number?): Model
	local d = diameter or 150
	local moon = makePart("Part", Vector3.new(d, d, d), cf, {
		Name = "BloodMoonOrb",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Palette.BloodMoon,
		CastShadow = false,
	})
	markDecorative(moon, false)
	return finalizeModel("BloodMoonSphere", { moon }, cf)
end

-- Partículas de ceniza y brasas flotando en el campo de guerra
function MadaraProps.WarAshVolume(cf: CFrame, areaSize: Vector3, rate: number?): Model
	local holder = makePart("Part", areaSize, cf, {
		Name = "AshVolumeEmitter",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(holder, false)

	local embers = Instance.new("ParticleEmitter")
	embers.Color = ColorSequence.new(Palette.MeteorMagma, Palette.CraterFissure)
	embers.LightEmission = 0.8
	embers.Size = NumberSequence.new(0.45)
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.2),
		NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	embers.Lifetime = NumberRange.new(3, 6)
	embers.Rate = rate or 18
	embers.Speed = NumberRange.new(2.0, 5.5)
	embers.SpreadAngle = Vector2.new(90, 45)
	embers.Acceleration = Vector3.new(0.6, 0.8, 0)
	embers.Parent = holder

	return finalizeModel("WarAshVolume", { holder }, cf)
end

-- Puerta corrediza de roca y chakra carmesí entre las cámaras 1–4
function MadaraProps.ChamberSealGate(cf: CFrame, opts: SealGateOptions?): Model
	local openingW = (opts and opts.OpeningWidth) or 30
	local wallLen = (opts and opts.WallLength) or 148
	local style: MadaraLayout.GateStyle = (opts and opts.Style) or "Combat"
	local locked = if opts and opts.Locked ~= nil then opts.Locked else true
	local isBoss = (style == "BossMadara")
	local accent = if locked then Palette.SealSealed else (if isBoss then Palette.PortalGold else Palette.SealOpen)
	local labelText = (opts and opts.Label) or (if isBoss then "CRÁTER CARMESÍ · MADARA" else "SIGUIENTE FRENTE")
	local subLabelText = (opts and opts.SubLabel) or (if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza")

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 3.2
	local doorH = if isBoss then 26 else 20

	for _, sx in ipairs({ -pillarX, pillarX }) do
		table.insert(parts, makePart("Part", Vector3.new(6.8, 3.0, 6.8), cf * CFrame.new(sx, 1.5, 0), {
			Name = "GatePlinth",
			Material = Enum.Material.Rock,
			Color = Palette.CliffDark,
		}))
		table.insert(parts, makePart("Part", Vector3.new(5.0, doorH + 5.5, 5.0), cf * CFrame.new(sx, (doorH + 5.5) * 0.5, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Rock,
			Color = Palette.CliffRock,
		}))
		local lantern = makePart("Part", Vector3.new(2.2, 2.2, 2.2), cf * CFrame.new(sx, doorH + 6.8, 0), {
			Name = "SealLantern",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = accent,
		})
		markDecorative(lantern, false)
		local light = Instance.new("PointLight")
		light.Color = accent
		light.Brightness = 2.2
		light.Range = 26
		light.Parent = lantern
		table.insert(parts, lantern)
	end

	table.insert(parts, makePart("Part", Vector3.new(openingW + 17, 3.6, 5.8), cf * CFrame.new(0, doorH + 2.8, 0), {
		Name = "GateLintel",
		Material = Enum.Material.Rock,
		Color = Palette.CliffDark,
	}))

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, doorH + 6.6, 0), {
		Name = "GateCrestOrb",
		Transparency = 1,
		Color = accent,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "GateSignGui"
	gui.Size = UDim2.new(0, 300, 0, 58)
	gui.MaxDistance = 150
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = Palette.PortalWhite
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
	statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.PortalGold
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
			Material = Enum.Material.Rock,
			Color = if isBoss then Palette.MeteorRock else Palette.CliffDark,
			CanCollide = locked,
		})
		local bar = makePart("Part", Vector3.new(leafW - 1.2, 1.2, 2.4), if locked then closedCf else openCf, {
			Name = "LeafChakraBar",
			Material = Enum.Material.Neon,
			Color = Palette.CraterFissure,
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
			Material = Enum.Material.Rock,
			Color = Palette.CliffRock,
		}))
	end

	local model = finalizeModel("ExitSealGate", parts, cf)
	model:SetAttribute("Locked", locked)
	model:SetAttribute("GateStyle", style)
	return model
end

-- Portal 3D de Hunyuan (01_rift_portal_arch) con anillo rúnico fracturado dorado detrás de Madara (MADARA3.jpg).
function MadaraProps.FinalArcExitPortal(cf: CFrame, opts: PortalOptions?): Model
	local active = (opts ~= nil and opts.Active == true)
	local archH = (opts and opts.ArchHeight) or 44
	local targetLabel = (opts and opts.TargetLabel) or "ISLAS CELESTIALES · SIGUIENTE ARCO"
	local subLabel = (opts and opts.SubLabel) or (if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Madara")

	local parts: { Instance } = {}

	table.insert(parts, makePart("Part", Vector3.new(48, 1.8, 19), cf * CFrame.new(0, 0.9, 0), {
		Name = "PortalStepBaseLower",
		Material = Enum.Material.Rock,
		Color = Palette.CliffDark,
	}))
	table.insert(parts, makePart("Part", Vector3.new(38, 1.4, 14), cf * CFrame.new(0, 2.2, 0), {
		Name = "PortalStepBaseUpper",
		Material = Enum.Material.Rock,
		Color = Palette.GroundScorched,
	}))

	local archMesh = MadaraProps.PropMesh("01_rift_portal_arch", cf * CFrame.new(0, 1.6, 0), archH, 48, false)
	if archMesh then
		archMesh.Name = "HunyuanPortalArch"
		table.insert(parts, archMesh)
	end

	-- Anillo exterior rúnico fracturado con vetas doradas (MADARA3.jpg)
	local coreCenter = cf * CFrame.new(0, archH * 0.45 + 1.6, 0)
	for i = 1, 12 do
		local ang = ((i - 1) / 12) * math.pi * 2
		-- Pequeña abertura superior rota como en MADARA3.jpg
		if math.abs(math.deg(ang) - 90) > 16 then
			local rRing = 30
			local sx = math.cos(ang) * rRing
			local sy = math.sin(ang) * rRing
			local block = makePart("Part", Vector3.new(7.4, 4.6, 4.4), coreCenter * CFrame.new(sx, sy, 0) * CFrame.Angles(0, 0, ang), {
				Name = "BrokenRuneRing_" .. tostring(i),
				Material = Enum.Material.Rock,
				Color = Palette.CliffRock,
			})
			markDecorative(block, true)
			table.insert(parts, block)
		end
	end

	local portalCore = makePart("Part", Vector3.new(1.8, 25, 25), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if active then Palette.PortalSky else Palette.PortalDormant,
		Transparency = if active then 0.16 else 0.86,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "PortalLight"
	coreLight.Color = Palette.PortalGold
	coreLight.Brightness = if active then 5.6 else 0
	coreLight.Range = 64
	coreLight.Enabled = active
	coreLight.Parent = portalCore

	local vortexParticles = Instance.new("ParticleEmitter")
	vortexParticles.Name = "PortalVortexParticles"
	vortexParticles.Color = ColorSequence.new(Palette.PortalWhite, Palette.PortalGold)
	vortexParticles.LightEmission = 0.92
	vortexParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.0),
		NumberSequenceKeypoint.new(0.5, 1.1),
		NumberSequenceKeypoint.new(1, 0),
	})
	vortexParticles.Lifetime = NumberRange.new(0.8, 1.7)
	vortexParticles.Rate = if active then 56 else 0
	vortexParticles.Speed = NumberRange.new(4, 11)
	vortexParticles.SpreadAngle = Vector2.new(180, 180)
	vortexParticles.Parent = portalCore

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FinalArcPortalPrompt"
	prompt.ActionText = "Cruzar Portal Final"
	prompt.ObjectText = targetLabel
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 22
	prompt.Enabled = active
	prompt.Parent = portalCore
	table.insert(parts, portalCore)

	local energyRing = makePart("Part", Vector3.new(2.4, 28, 28), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalEnergyRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Palette.PortalGold,
		Transparency = if active then 0.42 else 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, energyRing)

	table.insert(parts, makePart("Part", Vector3.new(24, 24, 6), coreCenter, {
		Name = "FinalArcPortalTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = active,
		CastShadow = false,
	}))

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, archH + 16, 0), {
		Name = "PortalSignAnchor",
		Transparency = 1,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PortalSignGui"
	gui.Size = UDim2.new(0, 340, 0, 64)
	gui.MaxDistance = 260
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = if active then Palette.PortalWhite else Color3.fromRGB(224, 206, 198)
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
	statusLbl.TextColor3 = if active then Palette.PortalGold else Color3.fromRGB(255, 146, 118)
	statusLbl.TextStrokeTransparency = 0.2
	statusLbl.Text = subLabel
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	local portalModel = finalizeModel("FinalArcExitPortal", parts, cf)
	portalModel:SetAttribute("Active", active)
	portalModel:SetAttribute("TargetStage", "FloatingIslands")
	portalModel:SetAttribute("PortalMeshName", "01_rift_portal_arch")
	return portalModel
end

return MadaraProps
