--!strict
-- Fábricas modulares optimizadas de huesos, vegetación, arquitectura del bosque, puertas con carteles
-- y el portal 3D hacia Gaara para el escenario de Kimimaro (KIMIMARO1.jpg, KIMIMARO2.jpg y KIMIMARO3.jpg).
--
-- Reglas de optimización aplicadas (docs/OPTIMIZACION_MAPAS.md):
--   * Props decorativos con CastShadow = false, CanQuery = false y CanTouch = false.
--   * Cero caras coplanares (holguras >= 0.14 studs en senderos, almohadillas y umbrales).
--   * Consolidación de flores, hierba, enredaderas, costillas y fémures para bajo conteo de piezas.
--   * Presupuesto estricto de luces: máximo 1 PointLight por puerta y 0 en caminos conectores.
--   * Sin animales ni emisores ambientales continuos (polen/hojas/niebla eliminados).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KimimaroLayout = require(script.Parent:WaitForChild("KimimaroLayout"))
local Palette = KimimaroLayout.Palette

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

export type AbilityDoorOptions = {
	DoorIndex: number,
	OpeningWidth: number?,
	Style: KimimaroLayout.GateStyle?,
	UpgradeSlot: string?,
	Title: string,
	SubTitle: string?,
	DestinationLabel: string?,
	AccentColor: Color3?,
	Locked: boolean?,
}

local KimimaroProps = {}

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
	part.CastShadow = (castShadow == true)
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

-- Compensación de escala visual para los meshes PBR de NarutoPropMeshes.rbxmx calibrados en Studio
local MESH_VISUAL_FIX: { [string]: { ScaleMult: number, SinkRatio: number } } = {
	["01_rift_portal_arch"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
	["03_next_round_portal_pedestal"] = { ScaleMult = 6.5, SinkRatio = 0.42 },
	["21_stylized_tree"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
	["22_stylized_bush"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["23_fallen_uprooted_tree"] = { ScaleMult = 3.4, SinkRatio = 0.34 },
	["24_fallen_log"] = { ScaleMult = 3.2, SinkRatio = 0.34 },
	["25_stylized_rock"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["26_rock_slab_tilted"] = { ScaleMult = 3.0, SinkRatio = 0.35 },
	["40_stone_shrine_statue"] = { ScaleMult = 4.2, SinkRatio = 0.38 },
	["43_stone_lantern_toro"] = { ScaleMult = 4.5, SinkRatio = 0.39 },
	["50_tree_stump"] = { ScaleMult = 2.8, SinkRatio = 0.32 },
	["51_bamboo_cluster"] = { ScaleMult = 3.8, SinkRatio = 0.37 },
	["52_mossy_rock"] = { ScaleMult = 2.8, SinkRatio = 0.34 },
}

-- Clona y escala una malla 3D existente de ReplicatedStorage.Assets.NarutoPropMeshes (Hunyuan).
-- IMPORTANTE: estas mallas usan MESH_VISUAL_FIX (ScaleMult 2.8x–8.5x) porque su bounding box importado
-- es mucho mayor que la geometría visible; por ello sus MeshParts SIEMPRE van con CanCollide = false
-- para evitar hitboxes fantasma invisibles gigantes.
function KimimaroProps.PropMesh(
	templateName: string,
	targetCf: CFrame,
	targetHeight: number,
	targetMaxWidth: number?,
	_collidable: boolean?,
	castShadow: boolean?
): Model?
	if not KimimaroLayout.USE_HUNYUAN_MESHES then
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
	local allowShadow = (castShadow == true)
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.CastShadow = allowShadow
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

-- Espina ósea curva segmentada brotando del suelo musgoso (consolidada: 3 tramos + punta)
function KimimaroProps.BoneSpire(
	cf: CFrame,
	height: number?,
	leanDeg: number?,
	baseWidth: number?,
	castShadow: boolean?
): Model
	local h = height or 22
	local lean = leanDeg or 12
	local bw = baseWidth or 3.6
	local shadow = (castShadow == true)
	local parts: { Instance } = {}

	local segCount = 3
	local curCf = cf * CFrame.Angles(0, 0, math.rad(lean * 0.35))
	local segH = h / (segCount + 0.5)
	for i = 1, segCount do
		local t = (i - 1) / segCount
		local w = bw * (1 - t * 0.62)
		local seg = makePart("Part", Vector3.new(w, segH * 1.12, w * 0.90), curCf * CFrame.new(0, segH * 0.5, 0), {
			Name = "BoneSeg_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = if i % 2 == 0 then Palette.BoneMid else Palette.BoneIvory,
			CanCollide = (i == 1 and shadow),
			CanTouch = false,
			CanQuery = false,
			CastShadow = shadow,
		})
		table.insert(parts, seg)
		curCf = curCf * CFrame.new(0, segH * 0.94, 0) * CFrame.Angles(0, 0, math.rad(lean * 0.42))
	end

	local tip = makePart("WedgePart", Vector3.new(bw * 0.42, segH * 1.25, bw * 0.42), curCf * CFrame.new(0, segH * 0.42, 0), {
		Name = "BoneTip",
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.BoneIvory,
	})
	markDecorative(tip, shadow)
	table.insert(parts, tip)

	return finalizeModel("BoneSpire", parts, cf)
end

-- Grupo de espinas óseas asimétricas brotando entre rocas musgosas (KIMIMARO1.jpg)
function KimimaroProps.BoneCluster(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(KimimaroLayout.SEED + 11)
	local parts: { Instance } = {}

	local baseRock = KimimaroProps.PropMesh("52_mossy_rock", cf * CFrame.new(0, -0.4, 0), 4.2 * s, nil, false, false)
	if baseRock then
		table.insert(parts, baseRock)
	else
		local rock = makePart("Part", Vector3.new(8 * s, 3.4 * s, 7 * s), cf * CFrame.new(0, 1.3 * s, 0), {
			Name = "MossyBase",
			Material = Enum.Material.Rock,
			Color = Palette.MossStone,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
		})
		table.insert(parts, rock)
	end

	local spikes = {
		{ Pos = Vector3.new(0, 0, 0), H = 26 * s, Lean = 14, W = 4.0 * s, Yaw = 0, Shadow = true },
		{ Pos = Vector3.new(-3.2 * s, 0, 1.4 * s), H = 16 * s, Lean = -18, W = 2.8 * s, Yaw = 24, Shadow = false },
		{ Pos = Vector3.new(3.0 * s, 0, -1.2 * s), H = 19 * s, Lean = 22, W = 3.1 * s, Yaw = -18, Shadow = false },
	}
	for i, sp in ipairs(spikes) do
		local yaw = sp.Yaw + r:NextNumber(-10, 10)
		local spire = KimimaroProps.BoneSpire(
			cf * CFrame.new(sp.Pos) * CFrame.Angles(0, math.rad(yaw), 0),
			sp.H,
			sp.Lean,
			sp.W,
			sp.Shadow
		)
		spire.Name = "ClusterSpire_" .. tostring(i)
		table.insert(parts, spire)
	end

	return finalizeModel("BoneCluster", parts, cf)
end

-- Par de costillas óseas gigantes curvándose hacia el centro (KIMIMARO2.jpg — consolidado a 14 piezas)
function KimimaroProps.RibcageArchPair(cf: CFrame, halfSpan: number, height: number?): Model
	local h = height or 34
	local parts: { Instance } = {}

	for _, side in ipairs({ -1, 1 }) do
		local curCf = cf * CFrame.new(side * halfSpan, 0, 0) * CFrame.Angles(0, 0, side * math.rad(-6))
		local segs = 4
		local segLen = h / segs
		for i = 1, segs do
			local t = (i - 1) / (segs - 1)
			local thick = 4.5 - t * 1.4
			local seg = makePart("Part", Vector3.new(thick, segLen * 1.10, thick * 1.15), curCf * CFrame.new(0, segLen * 0.5, 0), {
				Name = "RibSeg_" .. tostring(side) .. "_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = if i % 2 == 0 then Palette.BoneMid else Palette.BoneIvory,
				CanCollide = (i == 1),
				CanTouch = false,
				CanQuery = false,
				CastShadow = (i <= 2),
			})
			table.insert(parts, seg)

			if i < segs then
				local joint = makePart("Part", Vector3.new(thick * 1.14, 0.85, thick * 1.26), curCf * CFrame.new(0, segLen, 0), {
					Name = "RibJoint",
					Material = Enum.Material.SmoothPlastic,
					Color = Palette.BoneJoint,
				})
				markDecorative(joint, false)
				table.insert(parts, joint)
			end

			curCf = curCf * CFrame.new(0, segLen, 0) * CFrame.Angles(0, 0, side * math.rad(16.5))
		end
	end

	return finalizeModel("RibcageArchPair", parts, cf)
end

-- Pilar monolítico esculpido en hueso (KIMIMARO2.jpg — silueta de reloj de arena consolidada a 14 piezas)
function KimimaroProps.GiantFemurPillar(cf: CFrame, height: number?, castShadow: boolean?): Model
	local h = height or 56
	local shadow = (castShadow == true)
	local parts: { Instance } = {}

	local function addCyl(name: string, segH: number, dia: number, localCf: CFrame, color: Color3, collidable: boolean?)
		local p = makePart(
			"Part",
			Vector3.new(segH, dia, dia),
			cf * localCf * CFrame.Angles(0, 0, math.rad(90)),
			{
				Name = name,
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Limestone,
				Color = color,
				CanCollide = (collidable == true),
				CanTouch = false,
				CanQuery = false,
				CastShadow = shadow,
			}
		)
		table.insert(parts, p)
	end

	-- Base enterrada y 2 contrafuertes laterales de apoyo
	addCyl("PillarFootWide", h * 0.11, 12.6, CFrame.new(0, h * 0.04, 0), Palette.BoneJoint, shadow)
	for _, side in ipairs({ -1, 1 }) do
		local buttress = makePart(
			"WedgePart",
			Vector3.new(3.2, h * 0.16, 4.8),
			cf * CFrame.new(side * 4.8, h * 0.08, 0) * CFrame.Angles(0, if side == -1 then math.rad(90) else math.rad(-90), 0),
			{
				Name = "BaseButtress",
				Material = Enum.Material.Limestone,
				Color = Palette.BoneMid,
			}
		)
		markDecorative(buttress, false)
		table.insert(parts, buttress)
	end

	-- Fuste cilíndrico entallado (4 secciones + 2 anillos articulares)
	local shaftSlices = {
		{ Y = 0.21, H = 0.22, D = 9.0, Col = Palette.BoneMid },
		{ Y = 0.41, H = 0.22, D = 7.0, Col = Palette.BoneIvory },
		{ Y = 0.62, H = 0.22, D = 7.6, Col = Palette.BoneIvory },
		{ Y = 0.80, H = 0.16, D = 10.4, Col = Palette.BoneMid },
	}
	for idx, s in ipairs(shaftSlices) do
		addCyl("ShaftSlice_" .. tostring(idx), h * s.H, s.D, CFrame.new(0, h * s.Y, 0), s.Col, idx == 1 and shadow)
	end
	for idx, ratio in ipairs({ 0.30, 0.72 }) do
		addCyl("JointRing_" .. tostring(idx), 1.5, 8.8, CFrame.new(0, h * ratio, 0), Palette.BoneJoint, false)
	end

	-- Corona superior ensanchada estilo epífisis tallada (separación limpia en X y Z, cero caras coplanares)
	local crownBase = h * 0.875
	for _, side in ipairs({ -1, 1 }) do
		local lobe = makePart(
			"Part",
			Vector3.new(6.2, h * 0.125, 8.2),
			cf * CFrame.new(side * 3.55, crownBase + h * 0.045, 0) * CFrame.Angles(0, 0, side * math.rad(-14)),
			{
				Name = if side == -1 then "CrownFlangeL" else "CrownFlangeR",
				Material = Enum.Material.Limestone,
				Color = Palette.BoneIvory,
			}
		)
		markDecorative(lobe, shadow)
		table.insert(parts, lobe)
	end
	local bridge = makePart(
		"Part",
		Vector3.new(3.2, h * 0.08, 6.8),
		cf * CFrame.new(0, crownBase + h * 0.02, 0),
		{
			Name = "CrownCenterGroove",
			Material = Enum.Material.Limestone,
			Color = Palette.BoneJoint,
		}
	)
	markDecorative(bridge, false)
	table.insert(parts, bridge)

	return finalizeModel("GiantFemurPillar", parts, cf)
end

-- Parche consolidado de flores silvestres (1 pieza por flor + centro selectivo = ~65% menos Parts que antes)
function KimimaroProps.FlowerPatch(cf: CFrame, radius: number?, count: number?, rng: Random?): Model
	local rad = radius or 6
	local cnt = math.min(count or 7, 8)
	local r = rng or Random.new(KimimaroLayout.SEED + 53)
	local parts: { Instance } = {}

	local petalPalette = {
		Palette.FlowerWhite,
		Palette.FlowerWhite,
		Palette.FlowerWhite,
		Palette.FlowerYellow,
		Palette.FlowerLavender,
	}

	-- Distancia mínima entre pétalos para que nunca se encimen con la misma altura Y
	local placed: { Vector2 } = {}
	for i = 1, cnt do
		local fx, fz = 0, 0
		local valid = false
		for _ = 1, 10 do
			local ang = r:NextNumber(0, math.pi * 2)
			local dist = r:NextNumber(0.5, rad)
			local cx = math.cos(ang) * dist
			local cz = math.sin(ang) * dist
			local tooClose = false
			for _, prev in ipairs(placed) do
				if (Vector2.new(cx, cz) - prev).Magnitude < 2.2 then
					tooClose = true
					break
				end
			end
			if not tooClose then
				fx, fz = cx, cz
				valid = true
				break
			end
		end
		if not valid then
			continue
		end
		table.insert(placed, Vector2.new(fx, fz))
		local sz = r:NextNumber(1.05, 1.65)
		local col = petalPalette[r:NextInteger(1, #petalPalette)]
		local petal = makePart(
			"Part",
			Vector3.new(sz, 0.28, sz),
			cf * CFrame.new(fx, 0.34, fz) * CFrame.Angles(0, math.rad(r:NextNumber(0, 360)), 0),
			{
				Name = "Flower_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = col,
			}
		)
		markDecorative(petal, false)
		table.insert(parts, petal)

		if i <= 3 then
			local center = makePart("Part", Vector3.new(sz * 0.44, 0.22, sz * 0.44), cf * CFrame.new(fx, 0.56, fz), {
				Name = "FlowerCenter_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = Palette.FlowerCenter,
			})
			markDecorative(center, false)
			table.insert(parts, center)
		end
	end

	return finalizeModel("FlowerPatch", parts, cf)
end

-- Mata de hierba alta estilizada (consolidada a 3 hojas gruesas legibles en vista isométrica)
function KimimaroProps.GrassTuft(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(KimimaroLayout.SEED + 71)
	local parts: { Instance } = {}
	local colors = { Palette.MeadowGreen, Palette.MeadowBright, Palette.CanopyMid }
	for i = 1, 3 do
		local yaw = (i / 3) * 360 + r:NextNumber(-24, 24)
		local tilt = r:NextNumber(16, 32)
		local h = r:NextNumber(1.8, 3.0) * s
		local w = r:NextNumber(0.68, 0.96) * s
		local blade = makePart(
			"WedgePart",
			Vector3.new(w, h, 0.34 * s),
			cf * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(0, h * 0.40, 0.42 * s) * CFrame.Angles(math.rad(tilt), 0, 0),
			{
				Name = "GrassBlade_" .. tostring(i),
				Material = Enum.Material.Grass,
				Color = colors[i],
			}
		)
		markDecorative(blade, false)
		table.insert(parts, blade)
	end
	return finalizeModel("GrassTuft", parts, cf)
end

-- Lajas / piedras planas pisadas sobre el sendero (holgura >= 0.20 studs sobre TrailStrip; evita EventSpot)
function KimimaroProps.SteppingStones(
	cf: CFrame,
	length: number,
	count: number?,
	rng: Random?,
	avoidLocalZ: number?,
	avoidRadius: number?
): Model
	local cnt = math.min(count or 6, 7)
	local r = rng or Random.new(KimimaroLayout.SEED + 89)
	local skipRad = avoidRadius or 10
	local parts: { Instance } = {}
	for i = 1, cnt do
		local lz = -length * 0.44 + ((i - 0.5) / cnt) * (length * 0.88) + r:NextNumber(-1.6, 1.6)
		if avoidLocalZ and math.abs(lz - avoidLocalZ) < skipRad then
			continue
		end
		local lx = r:NextNumber(-4.4, 4.4)
		local sx = r:NextNumber(2.8, 4.4)
		local sz = r:NextNumber(2.4, 3.6)
		local stone = makePart(
			"Part",
			Vector3.new(sx, 0.34, sz),
			cf * CFrame.new(lx, 0.39, lz) * CFrame.Angles(0, math.rad(r:NextNumber(0, 360)), 0),
			{
				Name = "StepStone_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = if i % 2 == 0 then Palette.MossStone else Color3.fromRGB(154, 152, 138),
			}
		)
		markDecorative(stone, false)
		table.insert(parts, stone)
	end
	return finalizeModel("SteppingStones", parts, cf)
end

-- Grupo pequeño de setas silvestres (consolidado a 2 hongos = 4 piezas sin sombra)
function KimimaroProps.MushroomCluster(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(KimimaroLayout.SEED + 97)
	local parts: { Instance } = {}
	local caps = { Color3.fromRGB(204, 84, 66), Color3.fromRGB(216, 154, 84) }
	for i = 1, 2 do
		local ox = r:NextNumber(-1.2, 1.2) * s
		local oz = r:NextNumber(-1.2, 1.2) * s
		local h = r:NextNumber(1.0, 1.8) * s
		local stem = makePart("Part", Vector3.new(0.46 * s, h, 0.46 * s), cf * CFrame.new(ox, h * 0.5, oz), {
			Name = "Stem_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(238, 228, 206),
		})
		local cap = makePart("Part", Vector3.new(1.55 * s, 0.72 * s, 1.55 * s), cf * CFrame.new(ox, h + 0.16 * s, oz), {
			Name = "Cap_" .. tostring(i),
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.SmoothPlastic,
			Color = caps[i],
		})
		markDecorative(stem, false)
		markDecorative(cap, false)
		table.insert(parts, stem)
		table.insert(parts, cap)
	end
	return finalizeModel("MushroomCluster", parts, cf)
end

-- Fragmentos de hueso caídos / astillas semienterradas (sin sombra, sin colisión)
function KimimaroProps.BrokenBoneShards(cf: CFrame, count: number?, rng: Random?): Model
	local cnt = math.min(count or 3, 4)
	local r = rng or Random.new(KimimaroLayout.SEED + 109)
	local parts: { Instance } = {}
	for i = 1, cnt do
		local ang = r:NextNumber(0, math.pi * 2)
		local dist = r:NextNumber(0.8, 4.8)
		local len = r:NextNumber(2.6, 5.2)
		local w = r:NextNumber(0.75, 1.25)
		local shard = makePart(
			"WedgePart",
			Vector3.new(w, len, w * 0.8),
			cf * CFrame.new(math.cos(ang) * dist, len * 0.30, math.sin(ang) * dist)
				* CFrame.Angles(math.rad(r:NextNumber(18, 46)), math.rad(r:NextNumber(0, 360)), math.rad(r:NextNumber(-18, 18))),
			{
				Name = "BoneShard_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = if i % 2 == 0 then Palette.BoneMid else Palette.BoneIvory,
			}
		)
		markDecorative(shard, false)
		table.insert(parts, shard)
	end
	return finalizeModel("BrokenBoneShards", parts, cf)
end

-- Enredaderas colgantes de musgo consolidadas (3-4 tiras anchas en lugar de 6+)
function KimimaroProps.HangingVines(cf: CFrame, width: number, dropHeight: number, rng: Random?): Model
	local r = rng or Random.new(KimimaroLayout.SEED + 127)
	local parts: { Instance } = {}
	local count = math.clamp(math.floor(width / 4.2), 2, 4)
	for i = 1, count do
		local lx = -width * 0.5 + (i - 0.5) * (width / count) + r:NextNumber(-0.4, 0.4)
		local vh = dropHeight * r:NextNumber(0.55, 0.96)
		local vine = makePart("Part", Vector3.new(1.15, vh, 0.45), cf * CFrame.new(lx, -vh * 0.5, 0), {
			Name = "Vine_" .. tostring(i),
			Material = Enum.Material.Grass,
			Color = if i % 2 == 0 then Palette.CanopyDark else Palette.MossAccent,
		})
		markDecorative(vine, false)
		table.insert(parts, vine)
	end
	return finalizeModel("HangingVines", parts, cf)
end

-- Grupo de rocas musgosas (calibrado con 52_mossy_rock, sin sombra)
function KimimaroProps.MossyBoulderCluster(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(KimimaroLayout.SEED + 139)
	local parts: { Instance } = {}
	local mainMesh = KimimaroProps.PropMesh("52_mossy_rock", cf, 4.4 * s, nil, false, false)
	if mainMesh then
		table.insert(parts, mainMesh)
	else
		local boulder = makePart("Part", Vector3.new(5.5 * s, 3.2 * s, 4.8 * s), cf * CFrame.new(0, 1.2 * s, 0), {
			Name = "BoulderMain",
			Material = Enum.Material.Rock,
			Color = Palette.MossStone,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
		})
		table.insert(parts, boulder)
	end
	local pebble = makePart(
		"Part",
		Vector3.new(r:NextNumber(1.8, 2.8) * s, r:NextNumber(1.1, 1.8) * s, r:NextNumber(1.6, 2.6) * s),
		cf * CFrame.new(r:NextNumber(-3.2, 3.2) * s, 0.65 * s, r:NextNumber(-2.8, 2.8) * s)
			* CFrame.Angles(0, math.rad(r:NextNumber(0, 360)), 0),
		{
			Name = "SidePebble",
			Material = Enum.Material.Rock,
			Color = Palette.MossStoneDark,
		}
	)
	markDecorative(pebble, false)
	table.insert(parts, pebble)
	return finalizeModel("MossyBoulderCluster", parts, cf)
end

-- Sendero de tierra orgánica sin caras coplanares ni parpadeo contra Terrain:
--   Terrain = +0.00 | TrailEdgePatch top = +0.18 | TrailStrip top = +0.36 | SteppingStones top = +0.56
function KimimaroProps.DirtTrailStrip(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}
	local strip = makePart("Part", Vector3.new(width, 0.60, length), cf * CFrame.new(0, 0.06, 0), {
		Name = "TrailStrip",
		Material = Enum.Material.Ground,
		Color = Palette.DirtPath,
	})
	markDecorative(strip, false)
	table.insert(parts, strip)

	local patchCount = math.clamp(math.floor(length / 32), 2, 4)
	local rng = Random.new(KimimaroLayout.SEED + math.floor(length))
	for i = 1, patchCount do
		local lz = -length * 0.40 + ((i - 0.5) / patchCount) * (length * 0.80)
		local side = if i % 2 == 0 then 1 else -1
		local ox = side * (width * 0.52 + rng:NextNumber(0.4, 1.8))
		local p = makePart(
			"Part",
			Vector3.new(rng:NextNumber(4.8, 7.6), 0.48, rng:NextNumber(10, 15)),
			cf * CFrame.new(ox, -0.06, lz) * CFrame.Angles(0, math.rad(rng:NextNumber(-14, 14)), 0),
			{
				Name = "TrailEdgePatch_" .. tostring(i),
				Material = Enum.Material.Ground,
				Color = Palette.DirtDark,
			}
		)
		markDecorative(p, false)
		table.insert(parts, p)
	end

	return finalizeModel("DirtTrailStrip", parts, cf)
end

-- Árbol estilizado del bosque (reutiliza 21_stylized_tree calibrado con respaldo procedural)
function KimimaroProps.ForestTree(cf: CFrame, scale: number?, rng: Random?, castShadow: boolean?): Model
	local s = scale or 1
	local shadow = (castShadow == true)
	local mesh = KimimaroProps.PropMesh("21_stylized_tree", cf, 26 * s, nil, false, shadow)
	if mesh then
		mesh.Name = "ForestTreeMesh"
		return mesh
	end

	local r = rng or Random.new(KimimaroLayout.SEED + 29)
	local parts: { Instance } = {}
	local trunkH = 14 * s
	local trunk = makePart(
		"Part",
		Vector3.new(trunkH, 2.8 * s, 2.8 * s),
		cf * CFrame.new(0, trunkH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		{
			Name = "Trunk",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Wood,
			Color = Palette.TrunkWood,
			CanCollide = shadow,
			CanTouch = false,
			CanQuery = false,
			CastShadow = shadow,
		}
	)
	table.insert(parts, trunk)

	local blobs = {
		{ Pos = Vector3.new(-3.0 * s, 14 * s, 1.8 * s), Dia = 12 * s, Col = Palette.CanopyDark },
		{ Pos = Vector3.new(3.2 * s, 14.5 * s, -1.9 * s), Dia = 11.5 * s, Col = Palette.CanopyDark },
		{ Pos = Vector3.new(0, 17.5 * s, 0), Dia = 14.8 * s, Col = Palette.CanopyMid },
		{ Pos = Vector3.new(r:NextNumber(-1.4, 1.4) * s, 20.8 * s, r:NextNumber(-1.4, 1.4) * s), Dia = 10.5 * s, Col = Palette.CanopyLight },
	}
	for i, b in ipairs(blobs) do
		local leaf = makePart("Part", Vector3.new(b.Dia, b.Dia * 0.78, b.Dia), cf * CFrame.new(b.Pos), {
			Name = "Canopy_" .. tostring(i),
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Grass,
			Color = b.Col,
		})
		markDecorative(leaf, shadow)
		table.insert(parts, leaf)
	end

	return finalizeModel("ForestTree", parts, cf)
end

-- Talud escalonado de tierra y pasto que bordea cada cámara dejando huecos limpios en las bahías de puerta (KIMIMARO1.jpg)
function KimimaroProps.CliffBermWall(cf: CFrame, length: number, height: number?, addVines: boolean?): Model
	local h = height or 9.5
	local parts: { Instance } = {}

	local cliff = makePart("Part", Vector3.new(10, h, length), cf * CFrame.new(0, h * 0.5 - 0.5, 0), {
		Name = "CliffEarthBody",
		Material = Enum.Material.Rock,
		Color = Palette.CliffEarth,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local topCap = makePart("Part", Vector3.new(11.6, 1.8, length + 0.6), cf * CFrame.new(0, h - 0.2, 0), {
		Name = "CliffGrassCap",
		Material = Enum.Material.Grass,
		Color = Palette.MeadowGreen,
	})
	markDecorative(topCap, false)
	table.insert(parts, cliff)
	table.insert(parts, topCap)

	if addVines and length >= 18 then
		local vine = KimimaroProps.HangingVines(
			cf * CFrame.new(5.4, h - 0.6, 0) * CFrame.Angles(0, math.rad(90), 0),
			math.min(18, length * 0.75),
			h * 0.72
		)
		table.insert(parts, vine)
	end

	return finalizeModel("CliffBermWall", parts, cf)
end

-- Valla perimetral consolidada de piedra musgosa y hueso (sin caras coplanares contra Terrain ni esquinas)
function KimimaroProps.BoneFenceRailing(cf: CFrame, length: number, damaged: boolean?, simplified: boolean?): Model
	local parts: { Instance } = {}

	local plinth = makePart("Part", Vector3.new(1.85, 1.40, length), cf * CFrame.new(0, 0.40, 0), {
		Name = "FencePlinth",
		Material = Enum.Material.Rock,
		Color = Palette.MossStoneDark,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	table.insert(parts, plinth)

	if simplified then
		local rail = makePart("Part", Vector3.new(1.15, 0.96, length), cf * CFrame.new(0, 2.82, 0), {
			Name = "FenceTopRail",
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.BoneMid,
		})
		markDecorative(rail, false)
		table.insert(parts, rail)
		for _, lz in ipairs({ -length * 0.46, length * 0.46 }) do
			local post = makePart("Part", Vector3.new(2.15, 4.1, 2.15), cf * CFrame.new(0, 2.05, lz), {
				Name = "FenceEndPost",
				Material = Enum.Material.SmoothPlastic,
				Color = Palette.BoneIvory,
			})
			markDecorative(post, false)
			table.insert(parts, post)
		end
		return finalizeModel("BoneFenceRailing", parts, cf)
	end

	local postSpacing = 20
	local postCount = math.max(2, math.floor(length / postSpacing) + 1)
	local actualSpacing = length / (postCount - 1)

	if not damaged then
		local fullRail = makePart("Part", Vector3.new(1.2, 0.85, length), cf * CFrame.new(0, 3.3, 0), {
			Name = "TopRailFull",
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.BoneIvory,
		})
		markDecorative(fullRail, false)
		table.insert(parts, fullRail)
	end

	for i = 0, postCount - 1 do
		local lz = -length * 0.5 + i * actualSpacing
		local broken = (damaged == true) and (i == math.floor(postCount * 0.5))
		local postH = if broken then 2.4 else 4.2
		local post = makePart("Part", Vector3.new(2.15, postH, 2.15), cf * CFrame.new(0, postH * 0.5, lz), {
			Name = "BonePost_" .. tostring(i + 1),
			Material = Enum.Material.SmoothPlastic,
			Color = if i % 2 == 0 then Palette.BoneIvory else Palette.BoneMid,
			CanCollide = true,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
		})
		table.insert(parts, post)

		if damaged and i < postCount - 1 and not broken then
			local segRail = makePart("Part", Vector3.new(1.2, 0.85, actualSpacing - 2.0), cf * CFrame.new(0, 3.3, lz + actualSpacing * 0.5), {
				Name = "TopRail_" .. tostring(i + 1),
				Material = Enum.Material.SmoothPlastic,
				Color = Palette.BoneMid,
			})
			markDecorative(segRail, false)
			table.insert(parts, segRail)
		end
	end

	return finalizeModel("BoneFenceRailing", parts, cf)
end

-- Terraza lateral elevada de musgo y madera para dar verticalidad a Combat_ArboledaBambu
function KimimaroProps.RaisedMossTerrace(cf: CFrame, length: number, side: number): Model
	local parts: { Instance } = {}
	local w = 10
	local elev = 5.4

	local body = makePart("Part", Vector3.new(w, elev, length), cf * CFrame.new(0, elev * 0.5, 0), {
		Name = "TerraceEarth",
		Material = Enum.Material.Rock,
		Color = Palette.CliffEarth,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local top = makePart("Part", Vector3.new(w + 1.0, 1.2, length + 0.8), cf * CFrame.new(0, elev + 0.4, 0), {
		Name = "TerraceGrass",
		Material = Enum.Material.Grass,
		Color = Palette.MeadowBright,
	})
	markDecorative(top, false)
	table.insert(parts, body)
	table.insert(parts, top)

	local rail = KimimaroProps.BoneFenceRailing(cf * CFrame.new(-side * (w * 0.42), elev + 1.0, 0), length - 4, false, true)
	table.insert(parts, rail)

	return finalizeModel("RaisedMossTerrace", parts, cf)
end

-- Pila de troncos cortados para campamentos y eventos
function KimimaroProps.TimberBundle(cf: CFrame): Model
	local parts: { Instance } = {}
	local positions = {
		Vector3.new(-1.05, 0.65, 0),
		Vector3.new(0, 0.65, 0),
		Vector3.new(1.05, 0.65, 0),
		Vector3.new(0, 1.65, 0),
	}
	for i, pos in ipairs(positions) do
		local log = makePart("Part", Vector3.new(9.2, 1.05, 1.05), cf * CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0), {
			Name = "Log_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Wood,
			Color = if i % 2 == 0 then Palette.TrunkWood else Palette.TrunkDark,
		})
		markDecorative(log, false)
		table.insert(parts, log)
	end
	return finalizeModel("TimberBundle", parts, cf)
end

-- Grupo nativo de cajas/suministros (sin depender de mallas no calibradas)
function KimimaroProps.SupplyCluster(cf: CFrame): Model
	local parts: { Instance } = {}
	local crate1 = makePart("Part", Vector3.new(3.8, 3.6, 3.8), cf * CFrame.new(-2.0, 1.8, 0) * CFrame.Angles(0, math.rad(14), 0), {
		Name = "Crate_1",
		Material = Enum.Material.Wood,
		Color = Palette.WoodMid,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local crate2 = makePart("Part", Vector3.new(3.2, 3.0, 3.2), cf * CFrame.new(1.8, 1.5, -1.0) * CFrame.Angles(0, math.rad(-16), 0), {
		Name = "Crate_2",
		Material = Enum.Material.Wood,
		Color = Palette.WoodLight,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local barrel = makePart("Part", Vector3.new(3.8, 2.5, 2.5), cf * CFrame.new(1.3, 1.9, 2.2) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "Barrel_1",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	table.insert(parts, crate1)
	table.insert(parts, crate2)
	table.insert(parts, barrel)
	return finalizeModel("SupplyCluster", parts, cf)
end

-- Poste farol rústico del bosque (allowLight controla presupuesto de PointLights)
function KimimaroProps.ForestLanternPost(cf: CFrame, glowColor: Color3?, allowLight: boolean?): Model
	local parts: { Instance } = {}
	local col = glowColor or Palette.LanternWarm

	local post = makePart("Part", Vector3.new(0.85, 9.6, 0.85), cf * CFrame.new(0, 4.8, 0), {
		Name = "LanternPost",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	local arm = makePart("Part", Vector3.new(0.65, 0.65, 2.8), cf * CFrame.new(0, 9.2, 1.0), {
		Name = "LanternArm",
		Material = Enum.Material.Wood,
		Color = Palette.WoodMid,
	})
	local lamp = makePart("Part", Vector3.new(1.4, 1.9, 1.4), cf * CFrame.new(0, 7.9, 2.0), {
		Name = "LanternGlow",
		Material = Enum.Material.Neon,
		Color = col,
		Transparency = 0.14,
	})
	markDecorative(post, false)
	markDecorative(arm, false)
	markDecorative(lamp, false)

	if allowLight then
		local light = Instance.new("PointLight")
		light.Color = col
		light.Brightness = 2.0
		light.Range = 24
		light.Parent = lamp
	end

	table.insert(parts, post)
	table.insert(parts, arm)
	table.insert(parts, lamp)
	return finalizeModel("ForestLanternPost", parts, cf)
end

-- Puesto de mercado estilizado nativo para Event_Mercader (centro 100% libre)
function KimimaroProps.MerchantStallCluster(cf: CFrame): Model
	local parts: { Instance } = {}

	local counter = makePart("Part", Vector3.new(13.5, 3.0, 4.6), cf * CFrame.new(0, 1.5, 0.8), {
		Name = "StallCounter",
		Material = Enum.Material.Wood,
		Color = Palette.WoodMid,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	table.insert(parts, counter)

	for _, sx in ipairs({ -6.2, 6.2 }) do
		for _, sz in ipairs({ -2.4, 2.6 }) do
			local post = makePart("Part", Vector3.new(0.85, 9.2, 0.85), cf * CFrame.new(sx, 4.6, sz), {
				Name = "StallPost",
				Material = Enum.Material.Wood,
				Color = Palette.WoodDark,
			})
			markDecorative(post, false)
			table.insert(parts, post)
		end
	end

	local roof = makePart("Part", Vector3.new(15.2, 1.1, 7.6), cf * CFrame.new(0, 9.5, 0.1) * CFrame.Angles(math.rad(10), 0, 0), {
		Name = "StallRoof",
		Material = Enum.Material.Wood,
		Color = Palette.CanopyDark,
	})
	markDecorative(roof, true)
	table.insert(parts, roof)

	table.insert(parts, KimimaroProps.ForestLanternPost(cf * CFrame.new(8.2, 0, 2.2) * CFrame.Angles(0, math.rad(-90), 0), Palette.LanternWarm, true))
	return finalizeModel("MerchantStallCluster", parts, cf)
end

-- Hoguera de refugio nativa para Event_RefugioAliado (1 PointLight cálido, CERO partículas continuas)
function KimimaroProps.CampfireCoveCluster(cf: CFrame): Model
	local parts: { Instance } = {}

	local ring = makePart("Part", Vector3.new(1.0, 5.2, 5.2), cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CampfireRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Rock,
		Color = Palette.MossStoneDark,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local flame = makePart("Part", Vector3.new(1.9, 2.3, 1.9), cf * CFrame.new(0, 1.75, 0), {
		Name = "CampfireFlame",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Palette.CampfireGlow,
		Transparency = 0.22,
	})
	markDecorative(flame, false)

	local light = Instance.new("PointLight")
	light.Color = Palette.CampfireGlow
	light.Brightness = 2.4
	light.Range = 28
	light.Parent = flame

	local bench = makePart("Part", Vector3.new(6.8, 0.75, 2.0), cf * CFrame.new(-5.8, 1.5, -1.8) * CFrame.Angles(0, math.rad(68), 0), {
		Name = "CampBench",
		Material = Enum.Material.Wood,
		Color = Palette.WoodMid,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	table.insert(parts, ring)
	table.insert(parts, flame)
	table.insert(parts, bench)
	return finalizeModel("CampfireCoveCluster", parts, cf)
end

-- Montículo elevado de tierra y musgo donde aparece Kimimaro (KIMIMARO2.jpg)
function KimimaroProps.MossyEarthMound(cf: CFrame, radius: number, height: number): Model
	local parts: { Instance } = {}
	local rng = Random.new(KimimaroLayout.SEED + 211)

	local base = makePart(
		"Part",
		Vector3.new(height * 0.65, radius * 2.2, radius * 2.2),
		cf * CFrame.new(0, height * 0.325, 0) * CFrame.Angles(0, 0, math.rad(90)),
		{
			Name = "MoundEarthBase",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Rock,
			Color = Palette.CliffEarth,
			CanCollide = true,
			CanTouch = false,
			CanQuery = true,
			CastShadow = true,
		}
	)
	local top = makePart(
		"Part",
		Vector3.new(height * 0.42, radius * 1.9, radius * 1.9),
		cf * CFrame.new(0, height * 0.79, 0) * CFrame.Angles(0, 0, math.rad(90)),
		{
			Name = "MoundGrassTop",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Grass,
			Color = Palette.MeadowBright,
			CanCollide = true,
			CanTouch = false,
			CanQuery = true,
			CastShadow = false,
		}
	)
	table.insert(parts, base)
	table.insert(parts, top)

	-- 4 cortinas de enredaderas colgando claramente por fuera del cilindro del montículo
	for i = 1, 4 do
		local ang = ((i - 0.5) / 4) * math.pi * 2
		local vx = math.sin(ang) * (radius * 1.04)
		local vz = -math.cos(ang) * (radius * 1.04)
		local vine = KimimaroProps.HangingVines(
			cf * CFrame.new(vx, height * 0.88, vz) * CFrame.Angles(0, -ang, 0),
			8.0,
			height * 0.72,
			rng
		)
		vine.Name = "MoundVine_" .. tostring(i)
		table.insert(parts, vine)
	end

	-- Flores discretas sobre el montículo (elevadas >= 0.14 sobre la superficie superior)
	table.insert(parts, KimimaroProps.FlowerPatch(cf * CFrame.new(-5.5, height + 0.02, 3.2), 4.2, 4, rng))
	table.insert(parts, KimimaroProps.GrassTuft(cf * CFrame.new(6.2, height + 0.04, -2.5), 1.0, rng))

	-- Espinas óseas en la corona trasera del montículo
	for i, angDeg in ipairs({ -48, -22, 22, 48 }) do
		local ang = math.rad(angDeg)
		local bx = math.sin(ang) * (radius * 0.88)
		local bz = -math.cos(ang) * (radius * 0.88)
		local spike = KimimaroProps.BoneSpire(
			cf * CFrame.new(bx, height * 0.5, bz) * CFrame.Angles(0, -ang, 0),
			10 + (i % 2) * 3.5,
			-16,
			2.1,
			false
		)
		spike.Name = "MoundBoneSpike_" .. tostring(i)
		table.insert(parts, spike)
	end

	return finalizeModel("MossyEarthMound", parts, cf)
end

-- Marcador limpio para las 4 cámaras de evento VACÍAS (holguras >= 0.14 studs, cero z-fighting)
function KimimaroProps.EventPlaceholderPad(cf: CFrame, eventKind: KimimaroLayout.EventKind, title: string, desc: string): Model
	local parts: { Instance } = {}

	local ringColor = if eventKind == "Merchant"
		then Palette.EventGold
		elseif eventKind == "HelperNPC" then Palette.CampfireGlow
		elseif eventKind == "Shrine" then Palette.SealOpen
		else Palette.BoneIvory

	-- Alturas separadas >= 0.16 studs sobre TrailStrip (+0.36): Ring top = +0.52, Accent top = +0.70
	local pad = makePart("Part", Vector3.new(0.40, 12.6, 12.6), cf * CFrame.new(0, 0.32, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "EventPadRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.MossStoneDark,
	})
	local padGlow = makePart("Part", Vector3.new(0.24, 10.6, 10.6), cf * CFrame.new(0, 0.58, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "EventPadAccent",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = ringColor,
		Transparency = 0.72,
	})
	markDecorative(pad, false)
	markDecorative(padGlow, false)
	table.insert(parts, pad)
	table.insert(parts, padGlow)

	local spawnMarker = makePart("Part", Vector3.new(3, 0.5, 3), cf * CFrame.new(0, 0.95, 0), {
		Name = "EventPlaceholderSpawn",
		Transparency = 1,
	})
	markDecorative(spawnMarker, false)
	spawnMarker:SetAttribute("EventKind", eventKind)
	spawnMarker:SetAttribute("EventLabel", title)
	table.insert(parts, spawnMarker)

	local gui = Instance.new("BillboardGui")
	gui.Name = "EventPlaceholderGui"
	gui.Size = UDim2.new(0, 260, 0, 56)
	gui.StudsOffset = Vector3.new(0, 6.5, 0)
	gui.MaxDistance = 110
	gui.AlwaysOnTop = false
	gui.Parent = spawnMarker

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(22, 30, 22)
	bg.BackgroundTransparency = 0.26
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = ringColor
	stroke.Thickness = 1.5
	stroke.Transparency = 0.35
	stroke.Parent = bg

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, -12, 0.52, 0)
	tLbl.Position = UDim2.fromOffset(6, 2)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.GothamBold
	tLbl.TextScaled = true
	tLbl.TextColor3 = ringColor
	tLbl.Text = title
	tLbl.Parent = bg

	local dLbl = Instance.new("TextLabel")
	dLbl.Size = UDim2.new(1, -12, 0.4, 0)
	dLbl.Position = UDim2.new(0, 6, 0.56, 0)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Enum.Font.Gotham
	dLbl.TextScaled = true
	dLbl.TextColor3 = Color3.fromRGB(232, 240, 228)
	dLbl.Text = desc
	dLbl.Parent = bg

	return finalizeModel("EventPlaceholderPad", parts, cf)
end

-- Sendero conector visible detrás de cada puerta activa (inicia fuera del umbral para cero z-fighting con TrailStrip)
function KimimaroProps.ConnectingForestPath(cf: CFrame, width: number, length: number, accentColor: Color3?): Model
	local parts: { Instance } = {}
	local startOffset = 1.6
	local centerCf = cf * CFrame.new(0, 0, -startOffset - length * 0.5)
	local accent = accentColor or Palette.SealOpen

	local pathDeck = makePart("Part", Vector3.new(width, 0.56, length), centerCf * CFrame.new(0, -0.04, 0), {
		Name = "PathGround",
		Material = Enum.Material.Ground,
		Color = Palette.DirtPath,
	})
	markDecorative(pathDeck, false)
	table.insert(parts, pathDeck)

	for _, side in ipairs({ -1, 1 }) do
		local rail = KimimaroProps.BoneFenceRailing(
			cf * CFrame.new(side * (width * 0.5 - 0.8), 0, -startOffset - 1.8 - (length - 3.6) * 0.5),
			length - 3.6,
			false,
			true
		)
		table.insert(parts, rail)

		local guideOrb = makePart("Part", Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(side * (width * 0.5 - 1.8), 5.2, -16), {
			Name = "PathGuideOrb",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = accent,
		})
		markDecorative(guideOrb, false)
		table.insert(parts, guideOrb)
	end

	return finalizeModel("ConnectingForestPath", parts, cf)
end

-- Cierre limpio para bahías de puerta NO usadas (encaja sin solapar las vallas laterales)
function KimimaroProps.ClosedBayWall(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	local fence = KimimaroProps.BoneFenceRailing(cf * CFrame.Angles(0, math.rad(90), 0), math.max(4, width - 0.8), false, true)
	table.insert(parts, fence)

	local berm = makePart("Part", Vector3.new(width + 3, 8.2, 6.5), cf * CFrame.new(0, 3.6, -5.2), {
		Name = "ClosedBayBerm",
		Material = Enum.Material.Rock,
		Color = Palette.CliffEarth,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local cap = makePart("Part", Vector3.new(width + 3.4, 1.5, 7.2), cf * CFrame.new(0, 8.0, -5.2), {
		Name = "ClosedBayGrassCap",
		Material = Enum.Material.Grass,
		Color = Palette.MeadowGreen,
	})
	markDecorative(cap, false)
	table.insert(parts, berm)
	table.insert(parts, cap)

	local blocker = makePart("Part", Vector3.new(width + 4, 24, 3.5), cf * CFrame.new(0, 12, 0), {
		Name = "ClosedBayBlocker",
		Transparency = 1,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, blocker)

	return finalizeModel("ClosedBayWall", parts, cf)
end

-- Puerta de bifurcación no lineal con CARTEL FÍSICO (SurfaceGui + BillboardGui)
-- Usa solo 1 PointLight centrado por puerta (máximo 3 luces aun con 3 puertas abiertas).
function KimimaroProps.AbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions): Model
	local openingW = opts.OpeningWidth or 18
	local style: KimimaroLayout.GateStyle = opts.Style or "Combat"
	local locked = if opts.Locked ~= nil then opts.Locked else true
	local isBoss = (style == "BossKimimaro")
	local isEvent = (style == "Event")
	local abilityColor = opts.AccentColor or (if isBoss then Palette.PortalGold elseif isEvent then Palette.EventGold else Palette.SealOpen)
	local visualAccent = if locked then Palette.SealSealed else abilityColor

	local badgeText = if isBoss
		then "☠ MINIJEFE · KIMIMARO"
		elseif isEvent then "✦ CÁMARA DE EVENTO · VACÍA"
		else "⚔ COMBATE"
	local subText = opts.SubTitle or "Al pasar esta puerta: +1 Nivel"
	local destText = opts.DestinationLabel or "Claro aleatorio"
	local statusText = if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Cruza esta puerta"

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 2.4
	local doorH = if isBoss then 22 else 17

	-- Pilares laterales de hueso y piedra musgosa (orbes Neon SIN luces duplicadas)
	for _, sx in ipairs({ -pillarX, pillarX }) do
		local plinth = makePart("Part", Vector3.new(5.4, 2.4, 5.4), cf * CFrame.new(sx, 1.2, 0), {
			Name = "GatePlinth",
			Material = Enum.Material.Rock,
			Color = Palette.MossStoneDark,
			CanCollide = true,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
		})
		local col = makePart("Part", Vector3.new(3.8, doorH + 4.4, 3.8), cf * CFrame.new(sx, (doorH + 4.4) * 0.5, 0), {
			Name = "GatePillar",
			Material = Enum.Material.SmoothPlastic,
			Color = if isBoss then Palette.BoneJoint else Palette.BoneMid,
			CanCollide = true,
			CanTouch = false,
			CanQuery = false,
			CastShadow = true,
		})
		local lantern = makePart("Part", Vector3.new(2.1, 2.1, 2.1), cf * CFrame.new(sx, doorH + 5.6, 0), {
			Name = "SealLantern",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = visualAccent,
		})
		markDecorative(lantern, false)

		table.insert(parts, plinth)
		table.insert(parts, col)
		table.insert(parts, lantern)
	end

	-- Dintel de piedra musgosa y 1 única luz dinámica centrada para esta puerta
	local lintel = makePart("Part", Vector3.new(openingW + 12, 3.0, 5.0), cf * CFrame.new(0, doorH + 2.2, 0), {
		Name = "GateLintel",
		Material = Enum.Material.Rock,
		Color = Palette.MossStoneDark,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local accentBand = makePart("Part", Vector3.new(openingW + 4, 0.72, 5.4), cf * CFrame.new(0, doorH + 0.80, 0), {
		Name = "AbilityColorBand",
		Material = Enum.Material.Neon,
		Color = abilityColor,
		Transparency = if locked then 0.35 else 0.05,
	})
	markDecorative(accentBand, false)
	local centerLight = Instance.new("PointLight")
	centerLight.Name = "GateCenterLight"
	centerLight.Color = visualAccent
	centerLight.Brightness = 2.0
	centerLight.Range = 24
	centerLight.Parent = accentBand
	table.insert(parts, lintel)
	table.insert(parts, accentBand)

	-- Tablón físico con SurfaceGui orientado hacia el jugador (+Z local = Enum.NormalId.Back)
	local board = makePart(
		"Part",
		Vector3.new(math.min(18, openingW + 2), 5.6, 0.75),
		cf * CFrame.new(0, doorH + 6.8, 1.9) * CFrame.Angles(math.rad(-14), 0, 0),
		{
			Name = "AbilitySignBoard",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		}
	)
	markDecorative(board, false)

	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Name = "DoorSurfaceSign"
	surfaceGui.Face = Enum.NormalId.Back
	surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surfaceGui.PixelsPerStud = 28
	surfaceGui.LightInfluence = 0.15
	surfaceGui.Parent = board

	local sBg = Instance.new("Frame")
	sBg.Size = UDim2.fromScale(1, 1)
	sBg.BackgroundColor3 = Color3.fromRGB(22, 30, 22)
	sBg.BackgroundTransparency = 0.08
	sBg.BorderSizePixel = 0
	sBg.Parent = surfaceGui

	local sStroke = Instance.new("UIStroke")
	sStroke.Color = abilityColor
	sStroke.Thickness = 4
	sStroke.Parent = sBg

	local sBadge = Instance.new("TextLabel")
	sBadge.Name = "Badge"
	sBadge.Size = UDim2.new(1, -14, 0.24, 0)
	sBadge.Position = UDim2.fromOffset(7, 4)
	sBadge.BackgroundTransparency = 1
	sBadge.Font = Enum.Font.GothamBold
	sBadge.TextScaled = true
	sBadge.TextColor3 = if isBoss then Palette.PortalGold elseif isEvent then Palette.EventGold else Color3.fromRGB(218, 236, 210)
	sBadge.Text = badgeText
	sBadge.Parent = sBg

	local sTitle = Instance.new("TextLabel")
	sTitle.Name = "Title"
	sTitle.Size = UDim2.new(1, -14, 0.36, 0)
	sTitle.Position = UDim2.new(0, 7, 0.26, 0)
	sTitle.BackgroundTransparency = 1
	sTitle.Font = Enum.Font.GothamBlack
	sTitle.TextScaled = true
	sTitle.TextColor3 = abilityColor
	sTitle.Text = opts.Title
	sTitle.Parent = sBg

	local sSub = Instance.new("TextLabel")
	sSub.Name = "SubTitle"
	sSub.Size = UDim2.new(1, -14, 0.24, 0)
	sSub.Position = UDim2.new(0, 7, 0.64, 0)
	sSub.BackgroundTransparency = 1
	sSub.Font = Enum.Font.GothamMedium
	sSub.TextScaled = true
	sSub.TextColor3 = Color3.fromRGB(238, 244, 236)
	sSub.Text = subText
	sSub.Parent = sBg
	table.insert(parts, board)

	-- BillboardGui legible desde la cámara isométrica 2.5D
	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, doorH + 12.6, 0), {
		Name = "GateCrestOrb",
		Transparency = 1,
		Color = visualAccent,
	})
	markDecorative(signAnchor, false)

	local gui = Instance.new("BillboardGui")
	gui.Name = "GateSignGui"
	gui.Size = UDim2.new(0, 290, 0, 96)
	gui.MaxDistance = 240
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local card = Instance.new("Frame")
	card.Name = "SignCard"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(20, 28, 20)
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Name = "BorderStroke"
	stroke.Color = abilityColor
	stroke.Thickness = 2
	stroke.Transparency = 0.1
	stroke.Parent = card

	local badgeLbl = Instance.new("TextLabel")
	badgeLbl.Name = "Badge"
	badgeLbl.Size = UDim2.new(1, -12, 0.2, 0)
	badgeLbl.Position = UDim2.fromOffset(6, 4)
	badgeLbl.BackgroundTransparency = 1
	badgeLbl.Font = Enum.Font.GothamBold
	badgeLbl.TextScaled = true
	badgeLbl.TextColor3 = if isBoss then Palette.PortalGold elseif isEvent then Palette.EventGold else Color3.fromRGB(208, 232, 200)
	badgeLbl.Text = badgeText
	badgeLbl.Parent = card

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, -12, 0.28, 0)
	titleLbl.Position = UDim2.new(0, 6, 0.22, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBlack
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = abilityColor
	titleLbl.TextStrokeTransparency = 0.35
	titleLbl.Text = "⬆ " .. opts.Title
	titleLbl.Parent = card

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "SubTitle"
	subLbl.Size = UDim2.new(1, -12, 0.18, 0)
	subLbl.Position = UDim2.new(0, 6, 0.5, 0)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamMedium
	subLbl.TextScaled = true
	subLbl.TextColor3 = Color3.fromRGB(234, 244, 232)
	subLbl.Text = subText
	subLbl.Parent = card

	local destLbl = Instance.new("TextLabel")
	destLbl.Name = "Destination"
	destLbl.Size = UDim2.new(1, -12, 0.14, 0)
	destLbl.Position = UDim2.new(0, 6, 0.67, 0)
	destLbl.BackgroundTransparency = 1
	destLbl.Font = Enum.Font.Gotham
	destLbl.TextScaled = true
	destLbl.TextColor3 = Color3.fromRGB(194, 214, 190)
	destLbl.Text = "→ " .. destText
	destLbl.Parent = card

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "Status"
	statusLbl.Size = UDim2.new(1, -12, 0.16, 0)
	statusLbl.Position = UDim2.new(0, 6, 0.82, 0)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamBold
	statusLbl.TextScaled = true
	statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else abilityColor
	statusLbl.Text = statusText
	statusLbl.Parent = card
	table.insert(parts, signAnchor)

	-- Hojas corredizas de hueso y barra musgosa (sin caras coplanares)
	local leafW = halfOpen - 0.1
	for _, side in ipairs({ -1, 1 }) do
		local closedCf = cf * CFrame.new(side * (leafW * 0.5), doorH * 0.5, 0)
		local openCf = cf * CFrame.new(side * (halfOpen + leafW * 0.55), doorH * 0.5, 0)
		local panel = makePart("Part", Vector3.new(leafW, doorH, 1.8), if locked then closedCf else openCf, {
			Name = "LeafPanel",
			Material = Enum.Material.SmoothPlastic,
			Color = if isBoss then Palette.BoneJoint else Palette.BoneMid,
			CanCollide = locked,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
		})
		local bar = makePart("Part", Vector3.new(leafW - 0.8, 1.15, 2.25), if locked then closedCf else openCf, {
			Name = "LeafMossBar",
			Material = Enum.Material.Rock,
			Color = Palette.MossStoneDark,
		})
		markDecorative(bar, false)
		local leafModel = finalizeModel(if side == -1 then "LeftDoorLeaf" else "RightDoorLeaf", { panel, bar }, if locked then closedCf else openCf)
		leafModel:SetAttribute("ClosedCFrame", closedCf)
		leafModel:SetAttribute("OpenCFrame", openCf)
		table.insert(parts, leafModel)
	end

	local barrier = makePart("Part", Vector3.new(openingW, doorH, 0.8), cf * CFrame.new(0, doorH * 0.5, 0), {
		Name = "SealBarrier",
		Material = Enum.Material.ForceField,
		Color = Palette.SealSealed,
		Transparency = if locked then 0.48 else 1,
		CanCollide = locked,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, barrier)

	-- ThresholdGlow top = +0.60 (+0.24 sobre TrailStrip +0.36 y +0.36 sobre PathGround +0.24)
	local thresholdGlow = makePart("Part", Vector3.new(openingW - 1, 0.26, 4.6), cf * CFrame.new(0, 0.47, 2.5), {
		Name = "ThresholdGlow",
		Material = Enum.Material.Neon,
		Color = abilityColor,
		Transparency = if locked then 1 else 0.55,
	})
	markDecorative(thresholdGlow, false)
	table.insert(parts, thresholdGlow)

	local trigger = makePart("Part", Vector3.new(openingW - 1.5, doorH * 0.8, 6.5), cf * CFrame.new(0, doorH * 0.4, 2.2), {
		Name = "GateExitTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = not locked,
		CastShadow = false,
	})
	trigger:SetAttribute("DoorIndex", opts.DoorIndex)
	trigger:SetAttribute("UpgradeSlot", opts.UpgradeSlot or "")

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DoorChoicePrompt"
	prompt.ActionText = "Cruzar puerta (+1 Nivel)"
	prompt.ObjectText = opts.Title .. " → " .. destText
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 16
	prompt.Enabled = not locked
	prompt.Parent = trigger
	table.insert(parts, trigger)

	local model = finalizeModel("BranchDoor_" .. tostring(opts.DoorIndex), parts, cf)
	model:SetAttribute("Locked", locked)
	model:SetAttribute("GateStyle", style)
	model:SetAttribute("DoorIndex", opts.DoorIndex)
	model:SetAttribute("UpgradeSlot", opts.UpgradeSlot or "")
	model:SetAttribute("AccentColor", abilityColor)
	return model
end

-- Portal 3D de Hunyuan (01_rift_portal_arch) envuelto en costillas óseas curvas DETRÁS de Kimimaro (KIMIMARO3.jpg)
function KimimaroProps.GaaraExitPortal(cf: CFrame, opts: PortalOptions?): Model
	local active = (opts ~= nil and opts.Active == true)
	local archH = (opts and opts.ArchHeight) or 32
	local targetLabel = (opts and opts.TargetLabel) or "ARENA DE GAARA"
	local subLabel = (opts and opts.SubLabel) or (if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Kimimaro")

	local parts: { Instance } = {}

	local baseLower = makePart("Part", Vector3.new(38, 1.4, 15), cf * CFrame.new(0, 0.7, 0), {
		Name = "PortalStepBaseLower",
		Material = Enum.Material.Rock,
		Color = Palette.MossStoneDark,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local baseUpper = makePart("Part", Vector3.new(32, 1.6, 11.5), cf * CFrame.new(0, 1.8, 0), {
		Name = "PortalStepBaseUpper",
		Material = Enum.Material.Cobblestone,
		Color = Palette.MossStone,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	table.insert(parts, baseLower)
	table.insert(parts, baseUpper)

	-- Arco principal 3D de Hunyuan calibrado (con respaldo procedural de piedra rúnica)
	local archMesh = KimimaroProps.PropMesh("01_rift_portal_arch", cf * CFrame.new(0, 1.2, 0), archH, 38, false, true)
	if archMesh then
		archMesh.Name = "HunyuanPortalArch"
		table.insert(parts, archMesh)
	else
		for _, side in ipairs({ -1, 1 }) do
			table.insert(parts, makePart("Part", Vector3.new(4.4, archH * 0.85, 4.4), cf * CFrame.new(side * 10.5, archH * 0.425, 0), {
				Name = "FallbackPortalPillar",
				Material = Enum.Material.Rock,
				Color = Palette.MossStoneDark,
				CanCollide = true,
				CanTouch = false,
				CanQuery = false,
			}))
		end
		table.insert(parts, makePart("Part", Vector3.new(30, 3.6, 5.2), cf * CFrame.new(0, archH * 0.85, 0), {
			Name = "FallbackPortalBeam",
			Material = Enum.Material.Cobblestone,
			Color = Palette.MossStone,
			CanCollide = false,
			CanTouch = false,
			CanQuery = false,
		}))
	end

	-- Costillas óseas gigantes abrazando el arco 3D (fiel a KIMIMARO3.jpg)
	local boneFrame = KimimaroProps.RibcageArchPair(cf * CFrame.new(0, 0, -0.8), 19.5, 42)
	boneFrame.Name = "PortalBoneFrame"
	table.insert(parts, boneFrame)

	local boneFrameOuter = KimimaroProps.RibcageArchPair(cf * CFrame.new(0, 0, 2.0) * CFrame.Angles(0, math.rad(10), 0), 22.8, 46)
	boneFrameOuter.Name = "PortalBoneFrameOuter"
	table.insert(parts, boneFrameOuter)

	for _, side in ipairs({ -1, 1 }) do
		local flankSpike = KimimaroProps.BoneSpire(cf * CFrame.new(side * 24, 0, -2.2), 18, side * -18, 3.0, false)
		flankSpike.Name = if side == -1 then "PortalFlankBoneL" else "PortalFlankBoneR"
		table.insert(parts, flankSpike)

		local boulder = KimimaroProps.PropMesh("52_mossy_rock", cf * CFrame.new(side * 20, 0, 1.5), 6.5, nil, false, false)
		if boulder then
			table.insert(parts, boulder)
		end
	end

	-- Núcleo de energía del portal (tormenta de arena dorada moderada únicamente al activarse)
	local coreCenter = cf * CFrame.new(0, archH * 0.43 + 1.0, 0)
	local portalCore = makePart("Part", Vector3.new(1.5, 18.5, 18.5), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if active then Palette.PortalGold else Palette.PortalDormant,
		Transparency = if active then 0.20 else 0.86,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "PortalLight"
	coreLight.Color = Palette.PortalGold
	coreLight.Brightness = if active then 3.6 else 0
	coreLight.Range = 42
	coreLight.Enabled = active
	coreLight.Parent = portalCore

	local vortexParticles = Instance.new("ParticleEmitter")
	vortexParticles.Name = "PortalVortexParticles"
	vortexParticles.Color = ColorSequence.new(Palette.PortalCoreLight, Palette.PortalAmber)
	vortexParticles.LightEmission = 0.75
	vortexParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(0.5, 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	vortexParticles.Lifetime = NumberRange.new(0.8, 1.4)
	vortexParticles.Rate = if active then 24 else 0
	vortexParticles.Speed = NumberRange.new(3, 8)
	vortexParticles.SpreadAngle = Vector2.new(180, 180)
	vortexParticles.Parent = portalCore

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GaaraPortalPrompt"
	prompt.ActionText = "Entrar al Portal"
	prompt.ObjectText = targetLabel
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 18
	prompt.Enabled = active
	prompt.Parent = portalCore
	table.insert(parts, portalCore)

	local energyRing = makePart("Part", Vector3.new(2.1, 20.8, 20.8), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalEnergyRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Palette.PortalCoreLight,
		Transparency = if active then 0.54 else 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, energyRing)

	local trigger = makePart("Part", Vector3.new(18, 18, 6), coreCenter, {
		Name = "GaaraPortalTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = active,
		CastShadow = false,
	})
	table.insert(parts, trigger)

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, archH + 14.5, 0), {
		Name = "PortalSignAnchor",
		Transparency = 1,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PortalSignGui"
	gui.Size = UDim2.new(0, 300, 0, 62)
	gui.MaxDistance = 160
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = if active then Palette.PortalCoreLight else Color3.fromRGB(204, 206, 198)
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

	local portalModel = finalizeModel("GaaraExitPortal", parts, cf)
	portalModel:SetAttribute("Active", active)
	portalModel:SetAttribute("TargetStage", "Gaara")
	portalModel:SetAttribute("PortalMeshName", "01_rift_portal_arch")
	return portalModel
end

return KimimaroProps
