--!strict
-- Fábricas modulares de la Cueva del Sabio Serpiente (Kabuto), inspiradas en KABUTO1–3.jpg.
-- Reutiliza mallas 3D existentes de ReplicatedStorage.Assets.NarutoPropMeshes con compensación
-- de escala MESH_VISUAL_FIX (y sin usar 03_next_round_portal_pedestal).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KabutoLayout = require(script.Parent:WaitForChild("KabutoLayout"))
local Palette = KabutoLayout.Palette

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

export type SealGateOptions = {
	OpeningWidth: number?,
	WallLength: number?,
	Style: KabutoLayout.GateStyle?,
	Label: string?,
	SubLabel: string?,
	Locked: boolean?,
}

local KabutoProps = {}

local MESH_VISUAL_FIX: { [string]: { ScaleMult: number, SinkRatio: number } } = {
	["01_rift_portal_arch"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
	["12_ruined_stone_wall_straight"] = { ScaleMult = 3.2, SinkRatio = 0.35 },
	["19_stone_arch_broken"] = { ScaleMult = 3.6, SinkRatio = 0.37 },
	["20_broken_column"] = { ScaleMult = 3.4, SinkRatio = 0.36 },
	["25_stylized_rock"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["27_rubble_pile"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["40_stone_shrine_statue"] = { ScaleMult = 4.2, SinkRatio = 0.38 },
	["43_stone_lantern_toro"] = { ScaleMult = 4.5, SinkRatio = 0.39 },
	["44_broken_runic_monolith"] = { ScaleMult = 3.8, SinkRatio = 0.37 },
	["47_stone_brazier"] = { ScaleMult = 3.6, SinkRatio = 0.36 },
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

function KabutoProps.PropMesh(
	templateName: string,
	targetCf: CFrame,
	targetHeight: number,
	targetMaxWidth: number?,
	collidable: boolean?
): Model?
	if not KabutoLayout.USE_HUNYUAN_MESHES then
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

-- Suelo de piedra tallada antigua con líneas circulares/cuadradas y runas (KABUTO1 y KABUTO2)
function KabutoProps.CavernStoneFloor(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}
	local slab = makePart("Part", Vector3.new(width, 0.5, length), cf * CFrame.new(0, -0.05, 0), {
		Name = "CavernFloorSlab",
		Material = Enum.Material.Cobblestone,
		Color = Palette.CaveStoneLight,
	})
	markDecorative(slab, false)
	table.insert(parts, slab)

	local runner = makePart("Part", Vector3.new(math.min(20, width * 0.34), 0.14, length - 4), cf * CFrame.new(0, 0.22, 0), {
		Name = "CenterCarvedStrip",
		Material = Enum.Material.Slate,
		Color = Palette.CaveStoneMid,
	})
	markDecorative(runner, false)
	table.insert(parts, runner)

	return finalizeModel("CavernStoneFloor", parts, cf)
end

-- Estanque subterráneo luminoso de chakra verde-turquesa flanqueando la arena (KABUTO1 y KABUTO2)
function KabutoProps.GlowingPool(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}

	local rim = makePart("Part", Vector3.new(width + 3, 1.4, length + 3), cf * CFrame.new(0, 0.45, 0), {
		Name = "PoolStoneRim",
		Material = Enum.Material.Cobblestone,
		Color = Palette.CaveStoneDark,
	})
	markDecorative(rim, true)
	table.insert(parts, rim)

	local water = makePart("Part", Vector3.new(width, 0.9, length), cf * CFrame.new(0, 0.55, 0), {
		Name = "PoolGlowWater",
		Material = Enum.Material.Neon,
		Color = Palette.PoolWater,
		Transparency = 0.28,
	})
	markDecorative(water, false)
	local light = Instance.new("PointLight")
	light.Color = Palette.PoolGlow
	light.Brightness = 1.6
	light.Range = math.max(24, math.max(width, length) * 0.9)
	light.Parent = water
	table.insert(parts, water)

	return finalizeModel("GlowingPool", parts, cf)
end

-- Estatua monumental anatómica de cobra enroscada tallada en piedra con capucha,
-- placas ventrales, crestas ciliares, colmillos curvos y cascada opcional (KABUTO1.jpg y KABUTO2.jpg).
function KabutoProps.SerpentStatue(cf: CFrame, scale: number?, withWaterfall: boolean?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local stoneMain = Palette.SerpentLight
	local stoneMid = Palette.SerpentMid
	local stoneDark = Palette.SerpentDark
	local bellyTone = Color3.fromRGB(184, 186, 160)
	local fangTone = Color3.fromRGB(228, 224, 202)
	local throatTone = Color3.fromRGB(28, 36, 34)
	local pupilTone = Color3.fromRGB(14, 22, 20)
	local mossTone = Palette.MossAccent

	local function makeEllipsoid(size: Vector3, cframe: CFrame, props: { [string]: any }?): BasePart
		local p = makePart("Part", size, cframe, props)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		return p
	end

	-- Pedestal escalonado de piedra tallada con moldura superior
	table.insert(parts, makePart("Part", Vector3.new(15.6 * s, 1.5 * s, 15.6 * s), cf * CFrame.new(0, 0.75 * s, 0), {
		Name = "SerpentPlinthLower",
		Material = Enum.Material.Cobblestone,
		Color = Palette.CaveStoneDark,
	}))
	table.insert(parts, makePart("Part", Vector3.new(12.8 * s, 1.4 * s, 12.8 * s), cf * CFrame.new(0, 2.2 * s, 0), {
		Name = "SerpentPlinthUpper",
		Material = Enum.Material.Cobblestone,
		Color = stoneDark,
	}))
	local plinthTrim = makePart("Part", Vector3.new(13.5 * s, 0.42 * s, 13.5 * s), cf * CFrame.new(0, 2.98 * s, 0), {
		Name = "SerpentPlinthTrim",
		Material = Enum.Material.Limestone,
		Color = stoneMid,
	})
	markDecorative(plinthTrim, true)
	table.insert(parts, plinthTrim)

	-- Puntos de control 3D desde la punta de la cola enroscada hasta la base del cráneo (mira a +Z local)
	local waypoints: { { Pos: Vector3, R: number } } = {
		{ Pos = Vector3.new(6.1, 10.4, -1.7), R = 0.24 },
		{ Pos = Vector3.new(6.6, 7.6, -1.1), R = 0.56 },
		{ Pos = Vector3.new(5.5, 4.9, -0.3), R = 0.96 },
		{ Pos = Vector3.new(3.9, 4.2, -3.6), R = 1.38 },
		{ Pos = Vector3.new(-0.8, 4.2, -4.8), R = 1.62 },
		{ Pos = Vector3.new(-4.8, 4.3, -2.5), R = 1.76 },
		{ Pos = Vector3.new(-4.9, 4.5, 2.2), R = 1.88 },
		{ Pos = Vector3.new(-0.4, 4.7, 4.9), R = 1.98 },
		{ Pos = Vector3.new(4.3, 5.2, 2.9), R = 2.02 },
		{ Pos = Vector3.new(4.2, 7.1, -1.4), R = 1.98 },
		{ Pos = Vector3.new(0.4, 7.6, -4.3), R = 1.96 },
		{ Pos = Vector3.new(-3.8, 8.2, -2.6), R = 1.94 },
		{ Pos = Vector3.new(-2.4, 11.2, -0.4), R = 1.92 },
		{ Pos = Vector3.new(0.0, 14.3, 1.4), R = 1.96 },
		{ Pos = Vector3.new(0.15, 17.8, -0.8), R = 2.04 },
		{ Pos = Vector3.new(0.0, 21.0, -2.1), R = 1.98 },
		{ Pos = Vector3.new(0.0, 23.7, -0.3), R = 1.76 },
		{ Pos = Vector3.new(0.0, 24.5, 2.0), R = 1.54 },
	}

	local function evalSpline(segIdx: number, t: number): (Vector3, number)
		local n = #waypoints
		local p0 = waypoints[math.max(1, segIdx - 1)]
		local p1 = waypoints[segIdx]
		local p2 = waypoints[math.min(n, segIdx + 1)]
		local p3 = waypoints[math.min(n, segIdx + 2)]
		local t2 = t * t
		local t3 = t2 * t
		local pos = 0.5 * (
			(2 * p1.Pos)
			+ (-p0.Pos + p2.Pos) * t
			+ (2 * p0.Pos - 5 * p1.Pos + 4 * p2.Pos - p3.Pos) * t2
			+ (-p0.Pos + 3 * p1.Pos - 3 * p2.Pos + p3.Pos) * t3
		)
		local rad = 0.5 * (
			(2 * p1.R)
			+ (-p0.R + p2.R) * t
			+ (2 * p0.R - 5 * p1.R + 4 * p2.R - p3.R) * t2
			+ (-p0.R + 3 * p1.R - 3 * p2.R + p3.R) * t3
		)
		return pos * s, math.max(0.18, rad) * s
	end

	local samples: { { Pos: Vector3, R: number } } = {}
	local subSteps = 3
	local firstPos, firstR = evalSpline(1, 0)
	table.insert(samples, { Pos = firstPos, R = firstR })
	for segIdx = 1, #waypoints - 1 do
		for k = 1, subSteps do
			local p, r = evalSpline(segIdx, k / subSteps)
			table.insert(samples, { Pos = p, R = r })
		end
	end

	local function makeOrthoFrame(worldPos: Vector3, tangent: Vector3, hintOut: Vector3): CFrame
		local yAxis = tangent.Unit
		local outRaw = hintOut - yAxis * hintOut:Dot(yAxis)
		local zAxis = if outRaw.Magnitude > 0.05 then outRaw.Unit else Vector3.new(0, 0, 1)
		local xAxis = yAxis:Cross(zAxis).Unit
		return CFrame.fromMatrix(worldPos, xAxis, yAxis, zAxis)
	end

	-- Punta afilada de la cola
	local tailDir = samples[1].Pos - samples[2].Pos
	if tailDir.Magnitude > 0.01 then
		local tailTip = makePart("WedgePart", Vector3.new(0.46 * s, 1.35 * s, 0.52 * s), cf * makeOrthoFrame(samples[1].Pos + tailDir.Unit * (0.45 * s), tailDir, Vector3.new(0, 0, 1)), {
			Name = "TailTip",
			Material = Enum.Material.Limestone,
			Color = stoneMid,
		})
		markDecorative(tailTip, true)
		table.insert(parts, tailTip)
	end

	-- Cuerpo continuo con juntas esféricas, segmentos cilíndricos, placas ventrales y escamas dorsales
	local totalSamples = #samples
	for i = 1, totalSamples do
		local cur = samples[i]
		local frac = (i - 1) / math.max(1, totalSamples - 1)
		local segColor = if i % 4 == 0 then stoneMid else stoneMain

		local joint = makePart("Part", Vector3.new(cur.R * 2, cur.R * 2, cur.R * 2), cf * CFrame.new(cur.Pos), {
			Name = "BodyJoint_" .. tostring(i),
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Limestone,
			Color = segColor,
			CanCollide = (frac > 0.14 and frac < 0.58),
		})
		if frac <= 0.14 or frac >= 0.58 then
			markDecorative(joint, true)
		end
		table.insert(parts, joint)

		if i < totalSamples then
			local nxt = samples[i + 1]
			local delta = nxt.Pos - cur.Pos
			local len = delta.Magnitude
			if len > 0.02 then
				local mid = (cur.Pos + nxt.Pos) * 0.5
				local avgR = (cur.R + nxt.R) * 0.5
				local segCf = cf * CFrame.lookAt(mid, nxt.Pos) * CFrame.Angles(0, math.rad(90), 0)
				local seg = makePart("Part", Vector3.new(len + avgR * 0.18, avgR * 2, avgR * 2), segCf, {
					Name = "BodySeg_" .. tostring(i),
					Shape = Enum.PartType.Cylinder,
					Material = Enum.Material.Limestone,
					Color = segColor,
				})
				markDecorative(seg, true)
				table.insert(parts, seg)

				-- Orientación de escamas y placas ventrales
				local hintFront = if frac >= 0.60
					then Vector3.new(0, 0, 1)
					else Vector3.new(cur.Pos.X, 0.2 * s, cur.Pos.Z)
				local bodyBasis = makeOrthoFrame(mid, delta, hintFront)

				-- Placas ventrales lisas y redondeadas en pecho/cuello sin escalones bruscos (KABUTO1.jpg y KABUTO2.jpg)
				if frac >= 0.54 and frac <= 0.96 then
					local plateW = avgR * (if frac > 0.70 and frac < 0.90 then 1.52 else 1.28)
					local plateH = len * 1.48
					local plate = makeEllipsoid(Vector3.new(plateW, plateH, avgR * 0.92), cf * bodyBasis * CFrame.new(0, 0, avgR * 0.58), {
						Name = "BellyPlate_" .. tostring(i),
						Material = Enum.Material.Limestone,
						Color = bellyTone,
					})
					markDecorative(plate, false)
					table.insert(parts, plate)

					if i % 2 == 0 then
						local groove = makeEllipsoid(Vector3.new(plateW * 0.86, 0.14 * s, avgR * 0.62), cf * bodyBasis * CFrame.new(0, -len * 0.48, avgR * 0.76), {
							Name = "BellyGroove_" .. tostring(i),
							Material = Enum.Material.Slate,
							Color = stoneDark,
						})
						markDecorative(groove, false)
						table.insert(parts, groove)
					end
				end

				-- Crestas dorsales suaves integradas en la curva de la columna (sin picos dentados)
				if frac >= 0.08 and frac <= 0.94 and i % 2 == 0 then
					local ridge = makeEllipsoid(Vector3.new(avgR * 0.72, len * 1.55, avgR * 0.68), cf * bodyBasis * CFrame.new(0, 0, -avgR * 0.74), {
						Name = "ScaleRidge_" .. tostring(i),
						Material = Enum.Material.Limestone,
						Color = stoneDark,
					})
					markDecorative(ridge, false)
					table.insert(parts, ridge)
				end

				-- Musgo orgánico redondeado y pegado al lomo de los anillos bajos (KABUTO2.jpg)
				if i == 20 or i == 25 or i == 31 then
					local moss = makeEllipsoid(Vector3.new(avgR * 1.15, 0.36 * s, avgR * 0.95), cf * CFrame.new(mid + Vector3.new(0, avgR * 0.86, 0)) * CFrame.Angles(0, math.rad(i * 19), 0), {
						Name = "CoilMoss_" .. tostring(i),
						Material = Enum.Material.Grass,
						Color = mossTone,
					})
					markDecorative(moss, false)
					table.insert(parts, moss)
				end
			end
		end
	end

	-- Capucha muscular orgánica de cobra (elipsoides reales superpuestos en escudo curvo hacia +Z)
	local hoodDefs = {
		{ Y = 17.2, Z = -0.35, W = 2.75, H = 2.65, Depth = 2.05 },
		{ Y = 18.6, Z = -1.05, W = 3.35, H = 2.95, Depth = 2.25 },
		{ Y = 20.1, Z = -1.65, W = 3.95, H = 3.20, Depth = 2.40 },
		{ Y = 21.6, Z = -1.75, W = 4.15, H = 3.25, Depth = 2.45 },
		{ Y = 23.0, Z = -1.20, W = 3.72, H = 2.95, Depth = 2.30 },
		{ Y = 24.1, Z = -0.20, W = 3.05, H = 2.50, Depth = 2.10 },
		{ Y = 24.8, Z = 0.85, W = 2.35, H = 2.05, Depth = 1.85 },
	}
	for idx, hd in ipairs(hoodDefs) do
		for _, side in ipairs({ -1, 1 }) do
			local ribCf = cf
				* CFrame.new(side * (hd.W * 0.56) * s, hd.Y * s, (hd.Z + 0.35) * s)
				* CFrame.Angles(math.rad(-14), math.rad(side * -24), math.rad(side * -10))
			local rib = makeEllipsoid(Vector3.new(hd.W * s, hd.H * s, hd.Depth * s), ribCf, {
				Name = "CobraHood_" .. tostring(idx) .. (if side == -1 then "L" else "R"),
				Material = Enum.Material.Limestone,
				Color = if idx % 2 == 0 then stoneMain else stoneMid,
			})
			markDecorative(rib, true)
			table.insert(parts, rib)

			local frontFold = makeEllipsoid(Vector3.new(hd.W * 0.84 * s, hd.H * 0.72 * s, 0.82 * s), ribCf * CFrame.new(side * -0.18 * s, 0, hd.Depth * 0.34 * s), {
				Name = "HoodPlate_" .. tostring(idx) .. (if side == -1 then "L" else "R"),
				Material = Enum.Material.Limestone,
				Color = bellyTone,
			})
			markDecorative(frontFold, false)
			table.insert(parts, frontFold)
		end
	end

	-- Cabeza esculpida orgánica de víbora/cobra inclinada 14° hacia abajo mirando hacia +Z local
	local headCf = cf * CFrame.new(0, 24.6 * s, 2.2 * s) * CFrame.Angles(math.rad(14), 0, 0)

	-- Cráneo principal redondeado y placa frontal lisa
	local cranium = makeEllipsoid(Vector3.new(5.5 * s, 3.05 * s, 5.1 * s), headCf * CFrame.new(0, 0.52 * s, 0.2 * s), {
		Name = "SerpentCranium",
		Material = Enum.Material.Limestone,
		Color = stoneMain,
	})
	markDecorative(cranium, true)
	table.insert(parts, cranium)

	local crownPlate = makeEllipsoid(Vector3.new(3.5 * s, 1.05 * s, 4.3 * s), headCf * CFrame.new(0, 1.48 * s, 0.65 * s) * CFrame.Angles(math.rad(11), 0, 0), {
		Name = "SerpentCrownPlate",
		Material = Enum.Material.Limestone,
		Color = bellyTone,
	})
	markDecorative(crownPlate, false)
	table.insert(parts, crownPlate)

	for _, side in ipairs({ -1, 1 }) do
		-- Músculos temporales anchos que forman el cráneo triangular característico de víbora
		local cheek = makeEllipsoid(Vector3.new(2.9 * s, 2.35 * s, 4.2 * s), headCf * CFrame.new(side * 1.98 * s, 0.16 * s, -0.45 * s) * CFrame.Angles(0, math.rad(side * 22), 0), {
			Name = "SerpentCheek_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = stoneMid,
		})
		markDecorative(cheek, true)
		table.insert(parts, cheek)

		-- Arcos ciliares afilados barridos hacia atrás pegados al cráneo (sin picos verticales)
		local brow = makeEllipsoid(Vector3.new(1.38 * s, 0.92 * s, 3.65 * s), headCf * CFrame.new(side * 1.72 * s, 1.38 * s, 0.72 * s) * CFrame.Angles(math.rad(-8), math.rad(side * -18), math.rad(side * -18)), {
			Name = "SerpentBrow_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = bellyTone,
		})
		markDecorative(brow, true)
		table.insert(parts, brow)

		local crestSweep = makePart("WedgePart", Vector3.new(0.85 * s, 0.72 * s, 2.55 * s), headCf * CFrame.new(side * 2.42 * s, 1.48 * s, -1.05 * s) * CFrame.Angles(math.rad(-14), math.rad(side * -30), math.rad(side * -16)), {
			Name = "SerpentCrestHorn_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = stoneMid,
		})
		markDecorative(crestSweep, false)
		table.insert(parts, crestSweep)

		-- Ojos almendrados esmeralda luminosos bajo la ceja + pupila vertical oscura
		local eyeCf = headCf * CFrame.new(side * 1.98 * s, 0.72 * s, 1.68 * s) * CFrame.Angles(0, math.rad(side * 34), math.rad(side * -14))
		local eye = makeEllipsoid(Vector3.new(0.52 * s, 0.68 * s, 1.42 * s), eyeCf, {
			Name = if side == -1 then "SerpentEyeL" else "SerpentEyeR",
			Material = Enum.Material.Neon,
			Color = Palette.SerpentEye,
		})
		markDecorative(eye, false)
		table.insert(parts, eye)

		local pupil = makeEllipsoid(Vector3.new(0.18 * s, 0.56 * s, 0.24 * s), eyeCf * CFrame.new(side * 0.22 * s, 0, 0.14 * s), {
			Name = if side == -1 then "SerpentPupilL" else "SerpentPupilR",
			Material = Enum.Material.SmoothPlastic,
			Color = pupilTone,
		})
		markDecorative(pupil, false)
		table.insert(parts, pupil)

		-- Músculo/ligamento redondeado de la articulación mandibular (sin bloque plano)
		local hinge = makeEllipsoid(Vector3.new(0.95 * s, 2.7 * s, 1.35 * s), headCf * CFrame.new(side * 1.85 * s, -0.78 * s, -0.15 * s) * CFrame.Angles(math.rad(-22), 0, math.rad(side * -10)), {
			Name = "JawLigament_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = stoneDark,
		})
		markDecorative(hinge, false)
		table.insert(parts, hinge)
	end

	-- Hocico cónico redondeado de víbora (elipsoides ahusados en vez de bloque rectangular)
	local snoutMid = makeEllipsoid(Vector3.new(4.1 * s, 1.98 * s, 3.8 * s), headCf * CFrame.new(0, 0.42 * s, 2.65 * s) * CFrame.Angles(math.rad(6), 0, 0), {
		Name = "SerpentSnout",
		Material = Enum.Material.Limestone,
		Color = stoneMain,
	})
	markDecorative(snoutMid, true)
	table.insert(parts, snoutMid)

	local snoutTip = makeEllipsoid(Vector3.new(2.95 * s, 1.52 * s, 2.85 * s), headCf * CFrame.new(0, 0.36 * s, 4.18 * s) * CFrame.Angles(math.rad(10), 0, 0), {
		Name = "SerpentSnoutTip",
		Material = Enum.Material.Limestone,
		Color = bellyTone,
	})
	markDecorative(snoutTip, true)
	table.insert(parts, snoutTip)

	for _, side in ipairs({ -1, 1 }) do
		-- Labios laterales esculpidos y fosas nasales sutiles oblicuas
		local lip = makeEllipsoid(Vector3.new(1.15 * s, 0.85 * s, 3.2 * s), headCf * CFrame.new(side * 1.38 * s, 0.08 * s, 2.95 * s) * CFrame.Angles(math.rad(4), math.rad(side * 20), 0), {
			Name = "UpperLip_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = stoneMid,
		})
		markDecorative(lip, false)
		table.insert(parts, lip)

		local nostril = makeEllipsoid(Vector3.new(0.22 * s, 0.16 * s, 0.42 * s), headCf * CFrame.new(side * 0.94 * s, 0.54 * s, 4.92 * s) * CFrame.Angles(math.rad(10), math.rad(side * 38), 0), {
			Name = "SerpentNostril_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Slate,
			Color = throatTone,
		})
		markDecorative(nostril, false)
		table.insert(parts, nostril)
	end

	-- Garganta oscura interior redondeada
	local throat = makeEllipsoid(Vector3.new(2.7 * s, 2.35 * s, 3.3 * s), headCf * CFrame.new(0, -1.05 * s, 1.1 * s) * CFrame.Angles(math.rad(20), 0, 0), {
		Name = "SerpentThroat",
		Material = Enum.Material.Slate,
		Color = throatTone,
	})
	markDecorative(throat, false)
	table.insert(parts, throat)

	-- Mandíbula inferior abierta a 36° con silueta ahusada y suave
	local jawCf = headCf * CFrame.new(0, -0.72 * s, 0.05 * s) * CFrame.Angles(math.rad(36), 0, 0)
	local lowerJaw = makeEllipsoid(Vector3.new(3.55 * s, 1.25 * s, 4.55 * s), jawCf * CFrame.new(0, -0.34 * s, 2.1 * s), {
		Name = "SerpentJaw",
		Material = Enum.Material.Limestone,
		Color = stoneMid,
	})
	markDecorative(lowerJaw, true)
	table.insert(parts, lowerJaw)

	local chinTip = makeEllipsoid(Vector3.new(2.25 * s, 0.95 * s, 2.35 * s), jawCf * CFrame.new(0, -0.28 * s, 3.85 * s), {
		Name = "SerpentChinTip",
		Material = Enum.Material.Limestone,
		Color = bellyTone,
	})
	markDecorative(chinTip, false)
	table.insert(parts, chinTip)

	-- Colmillos venenosos largos y curvos hacia atrás dentro del hocico
	for _, side in ipairs({ -1, 1 }) do
		local upperRoot = makeEllipsoid(Vector3.new(0.42 * s, 1.15 * s, 0.42 * s), headCf * CFrame.new(side * 1.05 * s, -0.45 * s, 3.82 * s) * CFrame.Angles(math.rad(-14), 0, math.rad(side * -4)), {
			Name = "UpperFangRoot_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = fangTone,
		})
		markDecorative(upperRoot, false)
		table.insert(parts, upperRoot)

		local upperTip = makePart("WedgePart", Vector3.new(0.28 * s, 1.48 * s, 0.34 * s), headCf * CFrame.new(side * 1.02 * s, -1.42 * s, 3.58 * s) * CFrame.Angles(math.rad(165), 0, math.rad(side * 4)), {
			Name = "UpperFangTip_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = fangTone,
		})
		markDecorative(upperTip, false)
		table.insert(parts, upperTip)

		local lowerFang = makePart("WedgePart", Vector3.new(0.24 * s, 0.95 * s, 0.28 * s), jawCf * CFrame.new(side * 0.85 * s, 0.42 * s, 3.55 * s) * CFrame.Angles(math.rad(-16), 0, 0), {
			Name = "LowerFang_" .. (if side == -1 then "L" else "R"),
			Material = Enum.Material.Limestone,
			Color = fangTone,
		})
		markDecorative(lowerFang, false)
		table.insert(parts, lowerFang)
	end

	-- Lengua bífida ondulada cuando la estatua no vierte cascada (KABUTO2.jpg)
	if not withWaterfall then
		local tBase = headCf * CFrame.new(0, -1.25 * s, 2.8 * s) * CFrame.Angles(math.rad(28), 0, 0)
		local tongueStem = makePart("Part", Vector3.new(0.26 * s, 0.14 * s, 2.9 * s), tBase * CFrame.new(0, 0, 1.45 * s), {
			Name = "ForkedTongueStem",
			Material = Enum.Material.Limestone,
			Color = stoneMid,
		})
		markDecorative(tongueStem, false)
		table.insert(parts, tongueStem)

		local tongueCurve = makePart("Part", Vector3.new(0.20 * s, 0.12 * s, 1.7 * s), tBase * CFrame.new(0, -0.45 * s, 3.35 * s) * CFrame.Angles(math.rad(26), 0, 0), {
			Name = "ForkedTongueCurve",
			Material = Enum.Material.Limestone,
			Color = stoneMid,
		})
		markDecorative(tongueCurve, false)
		table.insert(parts, tongueCurve)

		for _, side in ipairs({ -1, 1 }) do
			local fork = makePart("WedgePart", Vector3.new(0.14 * s, 0.12 * s, 1.15 * s), tBase * CFrame.new(side * 0.34 * s, -0.95 * s, 4.45 * s) * CFrame.Angles(math.rad(32), math.rad(side * 24), 0), {
				Name = "ForkedTongueTip_" .. (if side == -1 then "L" else "R"),
				Material = Enum.Material.Limestone,
				Color = bellyTone,
			})
			markDecorative(fork, false)
			table.insert(parts, fork)
		end
	end

	-- Pila circular de piedra tallada y cascada curva de chakra verde-turquesa (KABUTO1.jpg)
	if withWaterfall then
		local basinCenter = Vector3.new(0, 0, 10.2 * s)
		local basinTopY = 4.65 * s
		local basinR = 4.15 * s

		local basinFoot = makePart("Part", Vector3.new(2.8 * s, 5.2 * s, 5.2 * s), cf * CFrame.new(basinCenter + Vector3.new(0, 1.4 * s, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "SerpentBasinFoot",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Cobblestone,
			Color = stoneDark,
		})
		table.insert(parts, basinFoot)

		local basinFloor = makePart("Part", Vector3.new(1.5 * s, 8.8 * s, 8.8 * s), cf * CFrame.new(basinCenter + Vector3.new(0, 3.25 * s, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "SerpentBasinBase",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Cobblestone,
			Color = stoneDark,
		})
		table.insert(parts, basinFloor)

		-- Borde hueco segmentado de piedra en 12 bloques alrededor del agua
		local rimSegs = 12
		local rimThick = 1.05 * s
		local rimW = (2 * math.pi * basinR) / rimSegs + 0.35 * s
		for rIdx = 1, rimSegs do
			local ang = ((rIdx - 1) / rimSegs) * math.pi * 2
			local rx = math.sin(ang) * basinR
			local rz = math.cos(ang) * basinR
			local rimBlk = makePart("Part", Vector3.new(rimW, 1.45 * s, rimThick), cf * CFrame.new(basinCenter + Vector3.new(rx, 4.15 * s, rz)) * CFrame.Angles(0, ang, 0), {
				Name = "SerpentBasinRim_" .. tostring(rIdx),
				Material = Enum.Material.Limestone,
				Color = if rIdx % 2 == 0 then stoneMain else stoneMid,
			})
			markDecorative(rimBlk, true)
			table.insert(parts, rimBlk)
		end

		local basinWater = makePart("Part", Vector3.new(0.45 * s, (basinR * 1.86), (basinR * 1.86)), cf * CFrame.new(basinCenter + Vector3.new(0, basinTopY - 0.12 * s, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "SerpentBasinWater",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = Palette.PoolWater,
			Transparency = 0.24,
		})
		markDecorative(basinWater, false)
		table.insert(parts, basinWater)

		-- Cascada continua fluida con Beams curvos (sin costuras ni anillos entre segmentos)
		local mouthWorldLocal = headCf * CFrame.new(0, -1.05 * s, 1.95 * s)
		local pStart = cf:PointToObjectSpace(mouthWorldLocal.Position)
		local pEnd = basinCenter + Vector3.new(0, basinTopY - 0.1 * s, 0)

		local streamHost = makePart("Part", Vector3.new(0.4 * s, 0.4 * s, 0.4 * s), cf * CFrame.new(pStart), {
			Name = "ChakraWaterfallHost",
			Transparency = 1,
		})
		markDecorative(streamHost, false)

		local att0 = Instance.new("Attachment")
		att0.Name = "WaterfallMouthAtt"
		local x0 = Vector3.new(0, -0.18, 1).Unit
		local y0 = Vector3.new(1, 0, 0)
		att0.CFrame = CFrame.fromMatrix(Vector3.zero, x0, y0, x0:Cross(y0))
		att0.Parent = streamHost

		local att1 = Instance.new("Attachment")
		att1.Name = "WaterfallBasinAtt"
		local x1 = Vector3.new(0, -1, 0)
		local y1 = Vector3.new(1, 0, 0)
		att1.CFrame = CFrame.fromMatrix(streamHost.CFrame:PointToObjectSpace(cf:PointToWorldSpace(pEnd)), x1, y1, x1:Cross(y1))
		att1.Parent = streamHost

		local outerBeam = Instance.new("Beam")
		outerBeam.Name = "ChakraWaterfallOuter"
		outerBeam.Attachment0 = att0
		outerBeam.Attachment1 = att1
		outerBeam.FaceCamera = true
		outerBeam.Segments = 22
		outerBeam.CurveSize0 = 5.6 * s
		outerBeam.CurveSize1 = 7.4 * s
		outerBeam.Width0 = 1.35 * s
		outerBeam.Width1 = 2.65 * s
		outerBeam.Color = ColorSequence.new(Color3.fromRGB(168, 255, 232), Palette.PoolGlow)
		outerBeam.LightEmission = 0.72
		outerBeam.LightInfluence = 0.15
		outerBeam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.5, 0.34),
			NumberSequenceKeypoint.new(1, 0.42),
		})
		outerBeam.Parent = streamHost

		local innerBeam = Instance.new("Beam")
		innerBeam.Name = "ChakraWaterfallCore"
		innerBeam.Attachment0 = att0
		innerBeam.Attachment1 = att1
		innerBeam.FaceCamera = true
		innerBeam.Segments = 22
		innerBeam.CurveSize0 = 5.6 * s
		innerBeam.CurveSize1 = 7.4 * s
		innerBeam.Width0 = 0.68 * s
		innerBeam.Width1 = 1.32 * s
		innerBeam.Color = ColorSequence.new(Color3.fromRGB(224, 255, 248), Color3.fromRGB(162, 252, 228))
		innerBeam.LightEmission = 0.85
		innerBeam.LightInfluence = 0.05
		innerBeam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.8, 0.20),
			NumberSequenceKeypoint.new(1, 0.30),
		})
		innerBeam.Parent = streamHost
		table.insert(parts, streamHost)

		local splashAnchor = makePart("Part", Vector3.new(2.2 * s, 0.6 * s, 2.2 * s), cf * CFrame.new(pEnd + Vector3.new(0, 0.35 * s, 0)), {
			Name = "BasinSplashEmitter",
			Transparency = 1,
		})
		markDecorative(splashAnchor, false)

		local splash = Instance.new("ParticleEmitter")
		splash.Name = "ChakraSplash"
		splash.Color = ColorSequence.new(Color3.fromRGB(210, 255, 245), Palette.PoolGlow)
		splash.LightEmission = 0.65
		splash.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.65, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		splash.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.6 * s),
			NumberSequenceKeypoint.new(1, 2.3 * s),
		})
		splash.Lifetime = NumberRange.new(0.6, 1.3)
		splash.Rate = 24
		splash.Speed = NumberRange.new(2.4 * s, 5.2 * s)
		splash.SpreadAngle = Vector2.new(65, 65)
		splash.Acceleration = Vector3.new(0, -10 * s, 0)
		splash.Parent = splashAnchor

		-- Luz suave para no quemar el relieve de la piedra caliza verde
		local poolLight = Instance.new("PointLight")
		poolLight.Color = Palette.PoolGlow
		poolLight.Brightness = 1.15
		poolLight.Range = 20 * s
		poolLight.Parent = splashAnchor
		table.insert(parts, splashAnchor)
	end

	return finalizeModel("SerpentStatue", parts, cf)
end

-- Pilar de caverna envuelto en anillos/serpiente tallada (KABUTO3.jpg)
function KabutoProps.SerpentPillar(cf: CFrame, height: number?): Model
	local h = height or 38
	local parts: { Instance } = {}

	table.insert(parts, makePart("Part", Vector3.new(8.2, 3.2, 8.2), cf * CFrame.new(0, 1.6, 0), {
		Name = "PillarBase",
		Material = Enum.Material.Cobblestone,
		Color = Palette.CaveStoneDark,
	}))
	local shaft = makePart("Part", Vector3.new(h, 6.2, 6.2), cf * CFrame.new(0, h * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PillarShaft",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Limestone,
		Color = Palette.CaveStoneMid,
	})
	table.insert(parts, shaft)

	for i = 1, 5 do
		local ang = math.rad(i * 68)
		local coil = makePart("Part", Vector3.new(1.8, 7.6, 7.6), cf * CFrame.new(0, 5 + i * ((h - 10) / 5), 0) * CFrame.Angles(0.24, ang, math.rad(90)), {
			Name = "CarvedSerpentRing_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Limestone,
			Color = Palette.SerpentLight,
		})
		markDecorative(coil, true)
		table.insert(parts, coil)
	end

	local cap = makePart("Part", Vector3.new(8.8, 2.8, 8.8), cf * CFrame.new(0, h + 1.4, 0), {
		Name = "PillarCap",
		Material = Enum.Material.Cobblestone,
		Color = Palette.CaveStoneDark,
	})
	markDecorative(cap, true)
	table.insert(parts, cap)

	return finalizeModel("SerpentPillar", parts, cf)
end

-- Estalagmita / aguja de roca de cueva (KABUTO2.jpg)
function KabutoProps.StalagmiteCluster(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local spikes = {
		{ Pos = Vector3.new(0, 0, 0), H = 14, W = 4.0 },
		{ Pos = Vector3.new(-2.8, 0, 1.4), H = 9, W = 2.8 },
		{ Pos = Vector3.new(2.6, 0, -1.2), H = 11, W = 3.0 },
	}
	for i, sp in ipairs(spikes) do
		local rock = makePart("WedgePart", Vector3.new(sp.W * s, sp.H * s, sp.W * s), cf * CFrame.new(sp.Pos * s + Vector3.new(0, sp.H * s * 0.5, 0)) * CFrame.Angles(0, math.rad(i * 55), 0), {
			Name = "Stalagmite_" .. tostring(i),
			Material = Enum.Material.Rock,
			Color = if i == 1 then Palette.CaveStoneMid else Palette.CaveRock,
		})
		markDecorative(rock, true)
		table.insert(parts, rock)
	end
	return finalizeModel("StalagmiteCluster", parts, cf)
end

-- Veta/grieta luminosa turquesa en las paredes de la caverna (KABUTO1.jpg)
function KabutoProps.CaveRuneVein(cf: CFrame, height: number?): Model
	local h = height or 14
	local parts: { Instance } = {}
	local vein = makePart("Part", Vector3.new(1.2, h, 0.45), cf * CFrame.new(0, h * 0.5, 0) * CFrame.Angles(0, 0, math.rad(14)), {
		Name = "RuneGlowVein",
		Material = Enum.Material.Neon,
		Color = Palette.RuneCyan,
		Transparency = 0.25,
	})
	markDecorative(vein, false)
	local light = Instance.new("PointLight")
	light.Color = Palette.PoolGlow
	light.Brightness = 1.4
	light.Range = 22
	light.Parent = vein
	table.insert(parts, vein)
	return finalizeModel("CaveRuneVein", parts, cf)
end

-- Bruma húmeda de caverna flotando sobre los estanques
function KabutoProps.CavernMistVolume(cf: CFrame, areaSize: Vector3, rate: number?): Model
	local holder = makePart("Part", areaSize, cf, {
		Name = "CavernMistEmitter",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(holder, false)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Palette.PoolGlow, Color3.fromRGB(160, 212, 206))
	emitter.LightEmission = 0.35
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.68),
		NumberSequenceKeypoint.new(0.75, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 3.2) })
	emitter.Lifetime = NumberRange.new(4, 7)
	emitter.Rate = rate or 12
	emitter.Speed = NumberRange.new(0.8, 2.2)
	emitter.SpreadAngle = Vector2.new(90, 25)
	emitter.Parent = holder

	return finalizeModel("CavernMistVolume", { holder }, cf)
end

-- Puerta corrediza de piedra tallada con sello turquesa entre las cámaras 1–4
function KabutoProps.ChamberSealGate(cf: CFrame, opts: SealGateOptions?): Model
	local openingW = (opts and opts.OpeningWidth) or 28
	local wallLen = (opts and opts.WallLength) or 140
	local style: KabutoLayout.GateStyle = (opts and opts.Style) or "Combat"
	local locked = if opts and opts.Locked ~= nil then opts.Locked else true
	local isBoss = (style == "BossKabuto")
	local accent = if locked then Palette.SealSealed else (if isBoss then Palette.PortalViolet else Palette.SealOpen)
	local labelText = (opts and opts.Label) or (if isBoss then "CUEVA DEL SABIO · KABUTO" else "SIGUIENTE SALA")
	local subLabelText = (opts and opts.SubLabel) or (if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza")

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 3.0
	local doorH = if isBoss then 26 else 20

	for _, sx in ipairs({ -pillarX, pillarX }) do
		table.insert(parts, makePart("Part", Vector3.new(6.4, 3.0, 6.4), cf * CFrame.new(sx, 1.5, 0), {
			Name = "GatePlinth",
			Material = Enum.Material.Cobblestone,
			Color = Palette.CaveStoneDark,
		}))
		table.insert(parts, makePart("Part", Vector3.new(4.8, doorH + 5, 4.8), cf * CFrame.new(sx, (doorH + 5) * 0.5, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Limestone,
			Color = Palette.CaveStoneMid,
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
		Material = Enum.Material.Cobblestone,
		Color = Palette.CaveStoneDark,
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
	titleLbl.TextColor3 = Color3.fromRGB(224, 248, 240)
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
	statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.PoolGlow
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
			Material = Enum.Material.Cobblestone,
			Color = if isBoss then Palette.CaveRock else Palette.CaveStoneDark,
			CanCollide = locked,
		})
		local bar = makePart("Part", Vector3.new(leafW - 1.2, 1.2, 2.4), if locked then closedCf else openCf, {
			Name = "LeafRuneBar",
			Material = Enum.Material.Neon,
			Color = Palette.RuneCyan,
			Transparency = 0.55,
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
			Color = Palette.CaveStoneDark,
		}))
	end

	local model = finalizeModel("ExitSealGate", parts, cf)
	model:SetAttribute("Locked", locked)
	model:SetAttribute("GateStyle", style)
	return model
end

-- Portal 3D de Hunyuan (01_rift_portal_arch) flanqueado por pilares de serpientes DETRÁS de Kabuto (KABUTO3.jpg).
-- Se activa con un vórtice violeta oscuro hacia la Dimensión Kamui de Obito.
function KabutoProps.ObitoExitPortal(cf: CFrame, opts: PortalOptions?): Model
	local active = (opts ~= nil and opts.Active == true)
	local archH = (opts and opts.ArchHeight) or 38
	local targetLabel = (opts and opts.TargetLabel) or "DIMENSIÓN KAMUI · OBITO"
	local subLabel = (opts and opts.SubLabel) or (if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Kabuto")

	local parts: { Instance } = {}

	-- Escalones limpios de piedra tallada
	table.insert(parts, makePart("Part", Vector3.new(44, 1.6, 17), cf * CFrame.new(0, 0.8, 0), {
		Name = "PortalStepBaseLower",
		Material = Enum.Material.Cobblestone,
		Color = Palette.CaveStoneDark,
	}))
	table.insert(parts, makePart("Part", Vector3.new(36, 1.4, 13), cf * CFrame.new(0, 2.1, 0), {
		Name = "PortalStepBaseUpper",
		Material = Enum.Material.Limestone,
		Color = Palette.CaveStoneLight,
	}))

	local archMesh = KabutoProps.PropMesh("01_rift_portal_arch", cf * CFrame.new(0, 1.6, 0), archH, 44, false)
	if archMesh then
		archMesh.Name = "HunyuanPortalArch"
		table.insert(parts, archMesh)
	end

	-- Pilares con serpientes enroscadas flanqueando el portal (KABUTO3.jpg)
	for _, side in ipairs({ -1, 1 }) do
		local sp = KabutoProps.SerpentPillar(cf * CFrame.new(side * 27, 0, -1.5), archH + 4)
		sp.Name = if side == -1 then "PortalSerpentPillarL" else "PortalSerpentPillarR"
		table.insert(parts, sp)
	end

	local coreCenter = cf * CFrame.new(0, archH * 0.43 + 1.4, 0)
	local portalCore = makePart("Part", Vector3.new(1.6, 21.5, 21.5), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if active then Palette.PortalDeep else Palette.PortalDormant,
		Transparency = if active then 0.18 else 0.86,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "PortalLight"
	coreLight.Color = Palette.PortalViolet
	coreLight.Brightness = if active then 5.0 else 0
	coreLight.Range = 54
	coreLight.Enabled = active
	coreLight.Parent = portalCore

	local vortexParticles = Instance.new("ParticleEmitter")
	vortexParticles.Name = "PortalVortexParticles"
	vortexParticles.Color = ColorSequence.new(Palette.PortalGlow, Palette.PortalViolet)
	vortexParticles.LightEmission = 0.9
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
	prompt.Name = "ObitoPortalPrompt"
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
		Color = Palette.PortalGlow,
		Transparency = if active then 0.48 else 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, energyRing)

	table.insert(parts, makePart("Part", Vector3.new(22, 22, 6), coreCenter, {
		Name = "ObitoPortalTrigger",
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
	titleLbl.TextColor3 = if active then Palette.PortalGlow else Color3.fromRGB(198, 210, 206)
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

	local portalModel = finalizeModel("ObitoExitPortal", parts, cf)
	portalModel:SetAttribute("Active", active)
	portalModel:SetAttribute("TargetStage", "Obito")
	portalModel:SetAttribute("PortalMeshName", "01_rift_portal_arch")
	return portalModel
end

return KabutoProps
