--!strict
-- Fábricas modulares 100% nativas micro-voxel para el Bosque de Kimimaro (SIN modelos 3D Hunyuan).
-- Corrige cualquier z-fighting mediante tabla estricta de alturas Y (>= 0.14 studs de holgura):
--   Terrain = +0.00 | TrailEdgePatch top = +0.16 | TrailStrip top = +0.30 |
--   SteppingStones top = +0.46 | EventPadRing top = +0.46 | ThresholdGlow top = +0.52 |
--   EventPadAccent top = +0.62 | HazardOuter top = +0.56 | HazardFill top = +0.72.

local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local KimimaroLayout = require(script.Parent:WaitForChild("KimimaroLayout"))
local Palette = KimimaroLayout.Palette

export type PortalOptions = Core.PortalOptions
export type AbilityDoorOptions = Core.AbilityDoorOptions

local KimimaroProps = {}

local TREE_PALETTE: Core.ForestTreePalette = {
	Trunk = Palette.TrunkWood,
	TrunkDark = Palette.TrunkDark,
	CanopyDark = Palette.CanopyDark,
	CanopyMid = Palette.CanopyMid,
	CanopyLight = Palette.CanopyLight,
}

local PINE_PALETTE: Core.PineTreePalette = {
	Trunk = Palette.TrunkDark,
	NeedlesDark = Palette.PineDark,
	NeedlesMid = Palette.PineMid,
	NeedlesLight = Palette.PineLight,
}

local DOOR_THEME: Core.DoorTheme = {
	PillarColor = Palette.BoneMid,
	BossPillarColor = Palette.BoneJoint,
	PlinthColor = Palette.MossStoneDark,
	LeafColor = Palette.BoneMid,
	BossLeafColor = Palette.BoneJoint,
	BarColor = Palette.MossStoneDark,
	SignBgColor = Color3.fromRGB(20, 28, 20),
	BoardColor = Palette.WoodDark,
	SealSealed = Palette.SealSealed,
	SealOpen = Palette.SealOpen,
	EventGold = Palette.EventGold,
	BossAccent = Palette.PortalGold,
	BossBadgeText = "☠ MINIJEFE · KIMIMARO",
	BadgeTextColor = Color3.fromRGB(218, 236, 210),
	SubTextColor = Color3.fromRGB(238, 244, 236),
	DestTextColor = Color3.fromRGB(194, 214, 190),
	PillarMaterial = Enum.Material.SmoothPlastic,
	PlinthMaterial = Enum.Material.Rock,
	LeafMaterial = Enum.Material.SmoothPlastic,
}

-- Espina ósea curva segmentada sin caras coplanares (cada tramo se estrecha * 0.78 con junta más ancha)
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
	local segH = h / (segCount + 0.55)
	for i = 1, segCount do
		local w = bw * (0.78 ^ (i - 1))
		local seg = Core.MakePart(Vector3.new(w, segH, w * 0.92), curCf * CFrame.new(0, segH * 0.5, 0), {
			Name = "BoneSeg_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = if i % 2 == 0 then Palette.BoneMid else Palette.BoneIvory,
			CanCollide = (i == 1 and shadow),
			CanTouch = false,
			CanQuery = false,
			CastShadow = shadow,
		})
		table.insert(parts, seg)

		if i < segCount then
			local joint = Core.MakePart(Vector3.new(w + 0.36, 0.72, w * 0.92 + 0.36), curCf * CFrame.new(0, segH, 0), {
				Name = "BoneJoint_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = Palette.BoneJoint,
			})
			Core.MarkDecorative(joint, false)
			table.insert(parts, joint)
		end

		curCf = curCf * CFrame.new(0, segH + 0.22, 0) * CFrame.Angles(0, 0, math.rad(lean * 0.42))
	end

	local tipW = bw * (0.78 ^ segCount)
	local tip = Core.MakeWedge(Vector3.new(tipW, segH * 1.32, tipW), curCf * CFrame.new(0, segH * 0.55, 0), {
		Name = "BoneTip",
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.BoneIvory,
	})
	Core.MarkDecorative(tip, shadow)
	table.insert(parts, tip)

	return Core.FinalizeModel("BoneSpire", parts, cf)
end

-- Grupo de espinas óseas asimétricas sobre roca musgosa nativa
function KimimaroProps.BoneCluster(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(KimimaroLayout.SEED + 11)
	local parts: { Instance } = {}

	table.insert(parts, Core.BuildMossyBoulder(cf * CFrame.new(0, -0.2, 0), 1.05 * s, Palette.MossStone, Palette.MossStoneDark, Palette.MossAccent, r))

	local spikes = {
		{ Pos = Vector3.new(0, 0, 0), H = 25 * s, Lean = 14, W = 3.8 * s, Yaw = 0, Shadow = true },
		{ Pos = Vector3.new(-3.2 * s, 0, 1.4 * s), H = 16 * s, Lean = -18, W = 2.7 * s, Yaw = 24, Shadow = false },
		{ Pos = Vector3.new(3.0 * s, 0, -1.2 * s), H = 19 * s, Lean = 22, W = 3.0 * s, Yaw = -18, Shadow = false },
	}
	for i, sp in ipairs(spikes) do
		local spire = KimimaroProps.BoneSpire(
			cf * CFrame.new(sp.Pos) * CFrame.Angles(0, math.rad(sp.Yaw + r:NextNumber(-10, 10)), 0),
			sp.H,
			sp.Lean,
			sp.W,
			sp.Shadow
		)
		spire.Name = "ClusterSpire_" .. tostring(i)
		table.insert(parts, spire)
	end

	return Core.FinalizeModel("BoneCluster", parts, cf)
end

-- Par de costillas óseas gigantes curvándose (estrechamiento estricto + juntas sobresalientes = cero z-fighting)
function KimimaroProps.RibcageArchPair(cf: CFrame, halfSpan: number, height: number?): Model
	local h = height or 34
	local parts: { Instance } = {}

	for _, side in ipairs({ -1, 1 }) do
		local curCf = cf * CFrame.new(side * halfSpan, 0, 0) * CFrame.Angles(0, 0, side * math.rad(-6))
		local segs = 4
		local segLen = h / segs
		for i = 1, segs do
			local thick = 4.6 * (0.82 ^ (i - 1))
			local seg = Core.MakePart(Vector3.new(thick, segLen, thick * 1.12), curCf * CFrame.new(0, segLen * 0.5, 0), {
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
				local joint = Core.MakePart(Vector3.new(thick + 0.52, 0.88, thick * 1.12 + 0.58), curCf * CFrame.new(0, segLen, 0), {
					Name = "RibJoint",
					Material = Enum.Material.SmoothPlastic,
					Color = Palette.BoneJoint,
				})
				Core.MarkDecorative(joint, false)
				table.insert(parts, joint)
			end
			curCf = curCf * CFrame.new(0, segLen + 0.24, 0) * CFrame.Angles(0, 0, side * math.rad(16.5))
		end
	end

	return Core.FinalizeModel("RibcageArchPair", parts, cf)
end

-- Pilar monolítico de fémur gigante (holgura limpia entre fuste y lóbulos de corona)
function KimimaroProps.GiantFemurPillar(cf: CFrame, height: number?, castShadow: boolean?): Model
	local h = height or 56
	local shadow = (castShadow == true)
	local parts: { Instance } = {}

	local function addCyl(name: string, segH: number, dia: number, yCenter: number, color: Color3, collidable: boolean?)
		local p = Core.MakePart(
			Vector3.new(segH, dia, dia),
			cf * CFrame.new(0, yCenter, 0) * CFrame.Angles(0, 0, math.rad(90)),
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

	addCyl("PillarFootWide", h * 0.11, 12.6, h * 0.045, Palette.BoneJoint, shadow)
	for _, side in ipairs({ -1, 1 }) do
		local buttress = Core.MakeWedge(
			Vector3.new(3.2, h * 0.16, 4.8),
			cf * CFrame.new(side * 4.8, h * 0.08, 0) * CFrame.Angles(0, if side == -1 then math.rad(90) else math.rad(-90), 0),
			{
				Name = "BaseButtress",
				Material = Enum.Material.Limestone,
				Color = Palette.BoneMid,
			}
		)
		Core.MarkDecorative(buttress, false)
		table.insert(parts, buttress)
	end

	addCyl("ShaftLower", h * 0.22, 9.0, h * 0.21, Palette.BoneMid, shadow)
	addCyl("JointRing_1", 1.5, 9.6, h * 0.32, Palette.BoneJoint, false)
	addCyl("ShaftMid", h * 0.26, 7.0, h * 0.46, Palette.BoneIvory, false)
	addCyl("ShaftUpper", h * 0.22, 8.2, h * 0.70, Palette.BoneMid, false)
	addCyl("JointRing_2", 1.5, 9.8, h * 0.81, Palette.BoneJoint, false)

	local crownBase = h * 0.87
	for _, side in ipairs({ -1, 1 }) do
		local lobe = Core.MakePart(
			Vector3.new(5.8, h * 0.13, 8.0),
			cf * CFrame.new(side * 3.8, crownBase + h * 0.055, 0) * CFrame.Angles(0, 0, side * math.rad(-14)),
			{
				Name = if side == -1 then "CrownFlangeL" else "CrownFlangeR",
				Material = Enum.Material.Limestone,
				Color = Palette.BoneIvory,
			}
		)
		Core.MarkDecorative(lobe, shadow)
		table.insert(parts, lobe)
	end
	local bridge = Core.MakePart(Vector3.new(3.0, h * 0.085, 6.2), cf * CFrame.new(0, crownBase + h * 0.025, 0), {
		Name = "CrownCenterGroove",
		Material = Enum.Material.Limestone,
		Color = Palette.BoneJoint,
	})
	Core.MarkDecorative(bridge, false)
	table.insert(parts, bridge)

	return Core.FinalizeModel("GiantFemurPillar", parts, cf)
end

-- Parche consolidado de flores silvestres (siempre fuera del sendero central)
function KimimaroProps.FlowerPatch(cf: CFrame, radius: number?, count: number?, rng: Random?): Model
	local rad = radius or 6
	local cnt = math.min(count or 7, 7)
	local r = rng or Random.new(KimimaroLayout.SEED + 53)
	local parts: { Instance } = {}

	local petalPalette = {
		Palette.FlowerWhite, Palette.FlowerWhite, Palette.FlowerWhite,
		Palette.FlowerYellow, Palette.FlowerLavender,
	}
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
		local sz = r:NextNumber(1.1, 1.65)
		local col = petalPalette[r:NextInteger(1, #petalPalette)]
		local petal = Core.MakePart(
			Vector3.new(sz, 0.24, sz),
			cf * CFrame.new(fx, 0.26, fz) * CFrame.Angles(0, math.rad(r:NextNumber(0, 360)), 0),
			{
				Name = "Flower_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = col,
			}
		)
		Core.MarkDecorative(petal, false)
		table.insert(parts, petal)

		if i <= 3 then
			local center = Core.MakePart(Vector3.new(sz * 0.42, 0.20, sz * 0.42), cf * CFrame.new(fx, 0.48, fz), {
				Name = "FlowerCenter_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = Palette.FlowerCenter,
			})
			Core.MarkDecorative(center, false)
			table.insert(parts, center)
		end
	end

	return Core.FinalizeModel("FlowerPatch", parts, cf)
end

-- Mata de hierba alta con balanceo sutil en cliente (AmbientSway)
function KimimaroProps.GrassTuft(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(KimimaroLayout.SEED + 71)
	local parts: { Instance } = {}
	local colors = { Palette.MeadowGreen, Palette.MeadowBright, Palette.CanopyMid }
	for i = 1, 3 do
		local yaw = (i / 3) * 360 + r:NextNumber(-24, 24)
		local tilt = r:NextNumber(16, 30)
		local h = r:NextNumber(1.9, 3.0) * s
		local w = r:NextNumber(0.68, 0.96) * s
		local blade = Core.MakeWedge(
			Vector3.new(w, h, 0.34 * s),
			cf * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(0, h * 0.42, 0.42 * s) * CFrame.Angles(math.rad(tilt), 0, 0),
			{
				Name = "GrassBlade_" .. tostring(i),
				Material = Enum.Material.Grass,
				Color = colors[i],
			}
		)
		Core.MarkDecorative(blade, false)
		table.insert(parts, blade)
	end
	local model = Core.FinalizeModel("GrassTuft", parts, cf)
	Core.TagSway(model, "Z", 4.5, 1.8, r:NextNumber(0, 6.28), 0)
	return model
end

-- Sendero de tierra (TrailEdgePatch top = +0.16 | TrailStrip top = +0.30)
function KimimaroProps.DirtTrailStrip(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}
	local strip = Core.MakePart(Vector3.new(width, 0.56, length), cf * CFrame.new(0, 0.02, 0), {
		Name = "TrailStrip",
		Material = Enum.Material.Ground,
		Color = Palette.DirtPath,
	})
	Core.MarkDecorative(strip, false)
	table.insert(parts, strip)

	local patchCount = math.clamp(math.floor(length / 32), 2, 4)
	local rng = Random.new(KimimaroLayout.SEED + math.floor(length))
	for i = 1, patchCount do
		local lz = -length * 0.40 + ((i - 0.5) / patchCount) * (length * 0.80)
		local side = if i % 2 == 0 then 1 else -1
		local ox = side * (width * 0.52 + rng:NextNumber(0.6, 2.0))
		local p = Core.MakePart(
			Vector3.new(rng:NextNumber(4.6, 7.2), 0.44, rng:NextNumber(10, 15)),
			cf * CFrame.new(ox, -0.06, lz) * CFrame.Angles(0, math.rad(rng:NextNumber(-14, 14)), 0),
			{
				Name = "TrailEdgePatch_" .. tostring(i),
				Material = Enum.Material.Ground,
				Color = Palette.DirtDark,
			}
		)
		Core.MarkDecorative(p, false)
		table.insert(parts, p)
	end

	return Core.FinalizeModel("DirtTrailStrip", parts, cf)
end

-- Lajas planas pisadas sobre el sendero (top = +0.46, holgura 0.16 studs sobre TrailStrip +0.30)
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
		local lx = r:NextNumber(-4.2, 4.2)
		local sx = r:NextNumber(2.8, 4.4)
		local sz = r:NextNumber(2.4, 3.6)
		local stone = Core.MakePart(
			Vector3.new(sx, 0.28, sz),
			cf * CFrame.new(lx, 0.32, lz) * CFrame.Angles(0, math.rad(r:NextNumber(0, 360)), 0),
			{
				Name = "StepStone_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = if i % 2 == 0 then Palette.MossStone else Color3.fromRGB(154, 152, 138),
			}
		)
		Core.MarkDecorative(stone, false)
		table.insert(parts, stone)
	end
	return Core.FinalizeModel("SteppingStones", parts, cf)
end

function KimimaroProps.MushroomCluster(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(KimimaroLayout.SEED + 97)
	local parts: { Instance } = {}
	local caps = { Color3.fromRGB(204, 84, 66), Color3.fromRGB(216, 154, 84) }
	for i = 1, 2 do
		local ox = r:NextNumber(-1.2, 1.2) * s
		local oz = r:NextNumber(-1.2, 1.2) * s
		local h = r:NextNumber(1.0, 1.8) * s
		local stem = Core.MakePart(Vector3.new(0.46 * s, h, 0.46 * s), cf * CFrame.new(ox, h * 0.5, oz), {
			Name = "Stem_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(238, 228, 206),
		})
		local cap = Core.MakePart(Vector3.new(1.55 * s, 0.72 * s, 1.55 * s), cf * CFrame.new(ox, h + 0.16 * s, oz), {
			Name = "Cap_" .. tostring(i),
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.SmoothPlastic,
			Color = caps[i],
		})
		Core.MarkDecorative(stem, false)
		Core.MarkDecorative(cap, false)
		table.insert(parts, stem)
		table.insert(parts, cap)
	end
	return Core.FinalizeModel("MushroomCluster", parts, cf)
end

function KimimaroProps.BrokenBoneShards(cf: CFrame, count: number?, rng: Random?): Model
	local cnt = math.min(count or 3, 4)
	local r = rng or Random.new(KimimaroLayout.SEED + 109)
	local parts: { Instance } = {}
	for i = 1, cnt do
		local ang = r:NextNumber(0, math.pi * 2)
		local dist = r:NextNumber(0.8, 4.8)
		local len = r:NextNumber(2.6, 5.2)
		local w = r:NextNumber(0.75, 1.25)
		local shard = Core.MakeWedge(
			Vector3.new(w, len, w * 0.8),
			cf * CFrame.new(math.cos(ang) * dist, len * 0.30, math.sin(ang) * dist)
				* CFrame.Angles(math.rad(r:NextNumber(18, 46)), math.rad(r:NextNumber(0, 360)), math.rad(r:NextNumber(-18, 18))),
			{
				Name = "BoneShard_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = if i % 2 == 0 then Palette.BoneMid else Palette.BoneIvory,
			}
		)
		Core.MarkDecorative(shard, false)
		table.insert(parts, shard)
	end
	return Core.FinalizeModel("BrokenBoneShards", parts, cf)
end

-- Enredaderas colgantes animadas suavemente por el viento (AmbientSway desde anclaje superior)
function KimimaroProps.HangingVines(cf: CFrame, width: number, dropHeight: number, rng: Random?): Model
	local r = rng or Random.new(KimimaroLayout.SEED + 127)
	local parts: { Instance } = {}
	local count = math.clamp(math.floor(width / 4.2), 2, 4)
	for i = 1, count do
		local lx = -width * 0.5 + (i - 0.5) * (width / count) + r:NextNumber(-0.35, 0.35)
		local vh = dropHeight * r:NextNumber(0.55, 0.94)
		local vine = Core.MakePart(Vector3.new(1.1, vh, 0.42), cf * CFrame.new(lx, -vh * 0.5, 0), {
			Name = "Vine_" .. tostring(i),
			Material = Enum.Material.Grass,
			Color = if i % 2 == 0 then Palette.CanopyDark else Palette.MossAccent,
		})
		Core.MarkDecorative(vine, false)
		Core.TagSway(vine, "X", 5.5, 1.4, r:NextNumber(0, 6.28), vh * 0.5)
		table.insert(parts, vine)
	end
	return Core.FinalizeModel("HangingVines", parts, cf)
end

function KimimaroProps.MossyBoulderCluster(cf: CFrame, scale: number?, rng: Random?): Model
	return Core.BuildMossyBoulder(cf, scale, Palette.MossStone, Palette.MossStoneDark, Palette.MossAccent, rng)
end

-- Tronco caído musgoso nativo (reemplaza 24_fallen_log y 23_fallen_uprooted_tree)
function KimimaroProps.FallenMossLog(cf: CFrame, length: number?, rng: Random?): Model
	local len = length or 13
	local r = rng or Random.new(KimimaroLayout.SEED + 151)
	local parts: { Instance } = {}
	local log = Core.MakePart(Vector3.new(len, 2.8, 2.8), cf * CFrame.new(0, 1.15, 0) * CFrame.Angles(0, 0, math.rad(2)), {
		Name = "FallenLogBody",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.TrunkWood,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local moss = Core.MakePart(Vector3.new(len * 0.62, 0.65, 2.2), cf * CFrame.new(-0.8, 2.55, 0), {
		Name = "LogMossStrip",
		Material = Enum.Material.Grass,
		Color = Palette.MossAccent,
	})
	local branch = Core.MakePart(Vector3.new(0.85, 3.6, 0.85), cf * CFrame.new(len * 0.25, 2.3, 0.8) * CFrame.Angles(math.rad(34), math.rad(20), math.rad(-25)), {
		Name = "LogBranch",
		Material = Enum.Material.Wood,
		Color = Palette.TrunkDark,
	})
	Core.MarkDecorative(moss, false)
	Core.MarkDecorative(branch, false)
	table.insert(parts, log)
	table.insert(parts, moss)
	table.insert(parts, branch)
	table.insert(parts, KimimaroProps.MushroomCluster(cf * CFrame.new(len * 0.14, 0, 1.9), 0.9, r))
	return Core.FinalizeModel("FallenMossLog", parts, cf)
end

-- Tocón de árbol nativo (reemplaza 50_tree_stump)
function KimimaroProps.TreeStump(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local base = Core.MakePart(Vector3.new(2.8 * s, 4.4 * s, 4.4 * s), cf * CFrame.new(0, 1.4 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "StumpBody",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.TrunkDark,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local ring = Core.MakePart(Vector3.new(0.28, 3.6 * s, 3.6 * s), cf * CFrame.new(0, 2.86 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "StumpRings",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodLight,
	})
	Core.MarkDecorative(ring, false)
	table.insert(parts, base)
	table.insert(parts, ring)
	return Core.FinalizeModel("TreeStump", parts, cf)
end

-- Laja rocosa inclinada nativa (reemplaza 26_rock_slab_tilted y 25_stylized_rock)
function KimimaroProps.TiltedRockSlab(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local slab = Core.MakePart(Vector3.new(8.2 * s, 2.6 * s, 5.4 * s), cf * CFrame.new(0, 1.4 * s, 0) * CFrame.Angles(math.rad(-14), 0, math.rad(16)), {
		Name = "SlabRock",
		Material = Enum.Material.Rock,
		Color = Palette.MossStone,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local cap = Core.MakePart(Vector3.new(6.8 * s, 0.55 * s, 4.4 * s), cf * CFrame.new(-0.3 * s, 2.7 * s, -0.2 * s) * CFrame.Angles(math.rad(-14), 0, math.rad(16)), {
		Name = "SlabMoss",
		Material = Enum.Material.Grass,
		Color = Palette.MossAccent,
	})
	Core.MarkDecorative(cap, false)
	table.insert(parts, slab)
	table.insert(parts, cap)
	return Core.FinalizeModel("TiltedRockSlab", parts, cf)
end

-- Estela / santuario musgoso nativo con cuerda y papeles shide animados (reemplaza 40_stone_shrine_statue)
function KimimaroProps.MossyShrineStele(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local base = Core.MakePart(Vector3.new(6.6 * s, 2.0 * s, 4.8 * s), cf * CFrame.new(0, 1.0 * s, 0), {
		Name = "ShrineBase",
		Material = Enum.Material.Rock,
		Color = Palette.MossStoneDark,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local stele = Core.MakePart(Vector3.new(4.2 * s, 7.2 * s, 2.6 * s), cf * CFrame.new(0, 5.6 * s, 0), {
		Name = "ShrineStele",
		Material = Enum.Material.Cobblestone,
		Color = Palette.MossStone,
	})
	local roof = Core.MakePart(Vector3.new(7.4 * s, 1.4 * s, 5.2 * s), cf * CFrame.new(0, 9.8 * s, 0), {
		Name = "ShrineRoof",
		Material = Enum.Material.Rock,
		Color = Palette.MossStoneDark,
	})
	local rune = Core.MakePart(Vector3.new(1.1 * s, 2.8 * s, 2.85 * s), cf * CFrame.new(0, 5.6 * s, 0), {
		Name = "ShrineRune",
		Material = Enum.Material.Neon,
		Color = Palette.SealOpen,
		Transparency = 0.35,
	})
	Core.MarkDecorative(stele, false)
	Core.MarkDecorative(roof, false)
	Core.MarkDecorative(rune, false)
	Core.TagPulse(rune, 0.20, 0.62, 1.4, 0.4)
	table.insert(parts, base)
	table.insert(parts, stele)
	table.insert(parts, roof)
	table.insert(parts, rune)

	for _, sx in ipairs({ -1.6 * s, 1.6 * s }) do
		local shide = Core.MakePart(Vector3.new(0.45 * s, 1.8 * s, 0.14 * s), cf * CFrame.new(sx, 8.2 * s, 1.9 * s), {
			Name = "ShidePaper",
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.FlowerWhite,
		})
		Core.MarkDecorative(shide, false)
		Core.TagSway(shide, "X", 9, 2.1, sx, 0.9 * s)
		table.insert(parts, shide)
	end
	return Core.FinalizeModel("MossyShrineStele", parts, cf)
end

function KimimaroProps.BambooCluster(cf: CFrame, height: number?, rng: Random?): Model
	return Core.BuildBambooCluster(cf, height or 16, Palette.BambooGreen, Palette.BambooNode, rng)
end

function KimimaroProps.StoneLanternToro(cf: CFrame, allowLight: boolean?): Model
	return Core.BuildStoneLanternToro(cf, 0.92, Palette.MossStone, Palette.MossStoneDark, Palette.LanternWarm, allowLight)
end

function KimimaroProps.ForestTree(cf: CFrame, scale: number?, rng: Random?, castShadow: boolean?): Model
	return Core.BuildForestTree(cf, scale, TREE_PALETTE, rng, castShadow)
end

function KimimaroProps.PineTree(cf: CFrame, scale: number?, rng: Random?, castShadow: boolean?): Model
	return Core.BuildPineTree(cf, scale, PINE_PALETTE, rng, castShadow)
end

function KimimaroProps.CliffBermWall(cf: CFrame, length: number, height: number?, addVines: boolean?): Model
	local h = height or 9.5
	local parts: { Instance } = {}

	local cliff = Core.MakePart(Vector3.new(10, h, length), cf * CFrame.new(0, h * 0.5 - 0.5, 0), {
		Name = "CliffEarthBody",
		Material = Enum.Material.Rock,
		Color = Palette.CliffEarth,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local topCap = Core.MakePart(Vector3.new(11.6, 1.8, length + 0.6), cf * CFrame.new(0, h - 0.2, 0), {
		Name = "CliffGrassCap",
		Material = Enum.Material.Grass,
		Color = Palette.MeadowGreen,
	})
	Core.MarkDecorative(topCap, false)
	table.insert(parts, cliff)
	table.insert(parts, topCap)

	if addVines and length >= 18 then
		table.insert(parts, KimimaroProps.HangingVines(
			cf * CFrame.new(5.45, h - 0.6, 0) * CFrame.Angles(0, math.rad(90), 0),
			math.min(18, length * 0.72),
			h * 0.68
		))
	end
	return Core.FinalizeModel("CliffBermWall", parts, cf)
end

function KimimaroProps.BoneFenceRailing(cf: CFrame, length: number, damaged: boolean?, simplified: boolean?): Model
	local parts: { Instance } = {}
	local plinth = Core.MakePart(Vector3.new(1.85, 1.40, length), cf * CFrame.new(0, 0.40, 0), {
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
		local rail = Core.MakePart(Vector3.new(1.15, 0.96, length), cf * CFrame.new(0, 2.82, 0), {
			Name = "FenceTopRail",
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.BoneMid,
		})
		Core.MarkDecorative(rail, false)
		table.insert(parts, rail)
		for _, lz in ipairs({ -length * 0.46, length * 0.46 }) do
			local post = Core.MakePart(Vector3.new(2.15, 4.1, 2.15), cf * CFrame.new(0, 2.05, lz), {
				Name = "FenceEndPost",
				Material = Enum.Material.SmoothPlastic,
				Color = Palette.BoneIvory,
			})
			Core.MarkDecorative(post, false)
			table.insert(parts, post)
		end
		return Core.FinalizeModel("BoneFenceRailing", parts, cf)
	end

	local postSpacing = 20
	local postCount = math.max(2, math.floor(length / postSpacing) + 1)
	local actualSpacing = length / (postCount - 1)
	if not damaged then
		local fullRail = Core.MakePart(Vector3.new(1.2, 0.85, length), cf * CFrame.new(0, 3.3, 0), {
			Name = "TopRailFull",
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.BoneIvory,
		})
		Core.MarkDecorative(fullRail, false)
		table.insert(parts, fullRail)
	end
	for i = 0, postCount - 1 do
		local lz = -length * 0.5 + i * actualSpacing
		local broken = (damaged == true) and (i == math.floor(postCount * 0.5))
		local postH = if broken then 2.4 else 4.2
		local post = Core.MakePart(Vector3.new(2.15, postH, 2.15), cf * CFrame.new(0, postH * 0.5, lz), {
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
			local segRail = Core.MakePart(Vector3.new(1.2, 0.85, actualSpacing - 2.2), cf * CFrame.new(0, 3.3, lz + actualSpacing * 0.5), {
				Name = "TopRail_" .. tostring(i + 1),
				Material = Enum.Material.SmoothPlastic,
				Color = Palette.BoneMid,
			})
			Core.MarkDecorative(segRail, false)
			table.insert(parts, segRail)
		end
	end
	return Core.FinalizeModel("BoneFenceRailing", parts, cf)
end

function KimimaroProps.RaisedMossTerrace(cf: CFrame, length: number, side: number): Model
	local parts: { Instance } = {}
	local w = 10
	local elev = 5.4
	local body = Core.MakePart(Vector3.new(w, elev, length), cf * CFrame.new(0, elev * 0.5, 0), {
		Name = "TerraceEarth",
		Material = Enum.Material.Rock,
		Color = Palette.CliffEarth,
	})
	local top = Core.MakePart(Vector3.new(w + 1.0, 1.2, length + 0.8), cf * CFrame.new(0, elev + 0.4, 0), {
		Name = "TerraceGrass",
		Material = Enum.Material.Grass,
		Color = Palette.MeadowBright,
	})
	Core.MarkDecorative(body, false)
	Core.MarkDecorative(top, false)
	table.insert(parts, body)
	table.insert(parts, top)
	table.insert(parts, KimimaroProps.BoneFenceRailing(cf * CFrame.new(-side * (w * 0.42), elev + 1.0, 0), length - 4, false, true))
	return Core.FinalizeModel("RaisedMossTerrace", parts, cf)
end

function KimimaroProps.TimberBundle(cf: CFrame): Model
	return Core.BuildTimberBundle(cf, Palette.TrunkWood, Palette.TrunkDark)
end

function KimimaroProps.SupplyCluster(cf: CFrame): Model
	return Core.BuildSupplyCluster(cf, Palette.WoodMid, Palette.WoodLight, Palette.WoodDark)
end

function KimimaroProps.ForestLanternPost(cf: CFrame, glowColor: Color3?, allowLight: boolean?): Model
	local parts: { Instance } = {}
	local col = glowColor or Palette.LanternWarm
	local post = Core.MakePart(Vector3.new(0.85, 9.6, 0.85), cf * CFrame.new(0, 4.8, 0), {
		Name = "LanternPost", Material = Enum.Material.Wood, Color = Palette.WoodDark,
	})
	local arm = Core.MakePart(Vector3.new(0.65, 0.65, 2.8), cf * CFrame.new(0, 9.2, 1.0), {
		Name = "LanternArm", Material = Enum.Material.Wood, Color = Palette.WoodMid,
	})
	local lamp = Core.MakePart(Vector3.new(1.4, 1.9, 1.4), cf * CFrame.new(0, 7.9, 2.0), {
		Name = "LanternGlow", Material = Enum.Material.Neon, Color = col, Transparency = 0.14,
	})
	Core.MarkDecorative(post, false)
	Core.MarkDecorative(arm, false)
	Core.MarkDecorative(lamp, false)
	Core.TagPulse(lamp, 0.10, 0.30, 1.9, 0)
	if allowLight then
		local light = Instance.new("PointLight")
		light.Color = col
		light.Brightness = 1.9
		light.Range = 22
		light.Parent = lamp
	end
	table.insert(parts, post)
	table.insert(parts, arm)
	table.insert(parts, lamp)
	return Core.FinalizeModel("ForestLanternPost", parts, cf)
end

function KimimaroProps.MerchantStallCluster(cf: CFrame): Model
	local parts: { Instance } = {}
	local counter = Core.MakePart(Vector3.new(13.5, 3.0, 4.6), cf * CFrame.new(0, 1.5, 0.8), {
		Name = "StallCounter", Material = Enum.Material.Wood, Color = Palette.WoodMid,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	table.insert(parts, counter)
	for _, sx in ipairs({ -6.2, 6.2 }) do
		for _, sz in ipairs({ -2.4, 2.6 }) do
			local post = Core.MakePart(Vector3.new(0.85, 9.2, 0.85), cf * CFrame.new(sx, 4.6, sz), {
				Name = "StallPost", Material = Enum.Material.Wood, Color = Palette.WoodDark,
			})
			Core.MarkDecorative(post, false)
			table.insert(parts, post)
		end
	end
	local roof = Core.MakePart(Vector3.new(15.2, 1.1, 7.6), cf * CFrame.new(0, 9.5, 0.1) * CFrame.Angles(math.rad(10), 0, 0), {
		Name = "StallRoof", Material = Enum.Material.Wood, Color = Palette.CanopyDark,
	})
	Core.MarkDecorative(roof, true)
	table.insert(parts, roof)
	table.insert(parts, KimimaroProps.ForestLanternPost(cf * CFrame.new(8.2, 0, 2.2) * CFrame.Angles(0, math.rad(-90), 0), Palette.LanternWarm, true))
	return Core.FinalizeModel("MerchantStallCluster", parts, cf)
end

function KimimaroProps.CampfireCoveCluster(cf: CFrame): Model
	local parts: { Instance } = {}
	local ring = Core.MakePart(Vector3.new(1.0, 5.2, 5.2), cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CampfireRing", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Rock, Color = Palette.MossStoneDark,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local flame = Core.MakePart(Vector3.new(1.9, 2.3, 1.9), cf * CFrame.new(0, 1.75, 0), {
		Name = "CampfireFlame", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Palette.CampfireGlow, Transparency = 0.20,
	})
	Core.MarkDecorative(flame, false)
	Core.TagPulse(flame, 0.10, 0.36, 4.2, 0)
	local light = Instance.new("PointLight")
	light.Color = Palette.CampfireGlow
	light.Brightness = 2.2
	light.Range = 26
	light.Parent = flame
	local bench = Core.MakePart(Vector3.new(6.8, 0.75, 2.0), cf * CFrame.new(-5.8, 1.5, -1.8) * CFrame.Angles(0, math.rad(68), 0), {
		Name = "CampBench", Material = Enum.Material.Wood, Color = Palette.WoodMid,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	table.insert(parts, ring)
	table.insert(parts, flame)
	table.insert(parts, bench)
	return Core.FinalizeModel("CampfireCoveCluster", parts, cf)
end

function KimimaroProps.MossyEarthMound(cf: CFrame, radius: number, height: number): Model
	local parts: { Instance } = {}
	local rng = Random.new(KimimaroLayout.SEED + 211)

	local base = Core.MakePart(
		Vector3.new(height * 0.65, radius * 2.2, radius * 2.2),
		cf * CFrame.new(0, height * 0.325, 0) * CFrame.Angles(0, 0, math.rad(90)),
		{
			Name = "MoundEarthBase", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Rock, Color = Palette.CliffEarth,
			CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = true,
		}
	)
	local top = Core.MakePart(
		Vector3.new(height * 0.42, radius * 1.9, radius * 1.9),
		cf * CFrame.new(0, height * 0.79, 0) * CFrame.Angles(0, 0, math.rad(90)),
		{
			Name = "MoundGrassTop", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Grass, Color = Palette.MeadowBright,
			CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
		}
	)
	table.insert(parts, base)
	table.insert(parts, top)

	for i = 1, 4 do
		local ang = ((i - 0.5) / 4) * math.pi * 2
		local vx = math.sin(ang) * (radius * 1.04)
		local vz = -math.cos(ang) * (radius * 1.04)
		local vine = KimimaroProps.HangingVines(cf * CFrame.new(vx, height * 0.88, vz) * CFrame.Angles(0, -ang, 0), 8.0, height * 0.72, rng)
		vine.Name = "MoundVine_" .. tostring(i)
		table.insert(parts, vine)
	end

	table.insert(parts, KimimaroProps.FlowerPatch(cf * CFrame.new(-5.5, height + 0.04, 3.2), 4.0, 4, rng))
	table.insert(parts, KimimaroProps.GrassTuft(cf * CFrame.new(6.2, height + 0.04, -2.5), 1.0, rng))

	for i, angDeg in ipairs({ -48, -22, 22, 48 }) do
		local ang = math.rad(angDeg)
		local bx = math.sin(ang) * (radius * 0.88)
		local bz = -math.cos(ang) * (radius * 0.88)
		local spike = KimimaroProps.BoneSpire(cf * CFrame.new(bx, height * 0.5, bz) * CFrame.Angles(0, -ang, 0), 10 + (i % 2) * 3.5, -16, 2.1, false)
		spike.Name = "MoundBoneSpike_" .. tostring(i)
		table.insert(parts, spike)
	end
	return Core.FinalizeModel("MossyEarthMound", parts, cf)
end

function KimimaroProps.EventPlaceholderPad(cf: CFrame, eventKind: KimimaroLayout.EventKind, title: string, desc: string): Model
	local ringColor = if eventKind == "Merchant"
		then Palette.EventGold
		elseif eventKind == "HelperNPC" then Palette.CampfireGlow
		elseif eventKind == "Shrine" then Palette.SealOpen
		else Palette.BoneIvory
	return Core.BuildEventPlaceholderPad(cf, eventKind, title, desc, Palette.MossStoneDark, ringColor, Color3.fromRGB(22, 30, 22))
end

-- Sendero conector con faldón hundido (sin hueco flotante aunque la puerta tenga ElevatedY)
function KimimaroProps.ConnectingForestPath(cf: CFrame, width: number, length: number, accentColor: Color3?): Model
	local parts: { Instance } = {}
	local startOffset = 1.6
	local centerCf = cf * CFrame.new(0, 0, -startOffset - length * 0.5)
	local accent = accentColor or Palette.SealOpen

	local pathDeck = Core.MakePart(Vector3.new(width, 1.8, length), centerCf * CFrame.new(0, -0.68, 0), {
		Name = "PathGround",
		Material = Enum.Material.Ground,
		Color = Palette.DirtPath,
	})
	Core.MarkDecorative(pathDeck, false)
	table.insert(parts, pathDeck)

	for _, side in ipairs({ -1, 1 }) do
		table.insert(parts, KimimaroProps.BoneFenceRailing(
			cf * CFrame.new(side * (width * 0.5 - 0.8), 0, -startOffset - 1.8 - (length - 3.6) * 0.5),
			length - 3.6,
			false,
			true
		))
		local guideOrb = Core.MakePart(Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(side * (width * 0.5 - 1.8), 5.2, -16), {
			Name = "PathGuideOrb",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = accent,
		})
		Core.MarkDecorative(guideOrb, false)
		table.insert(parts, guideOrb)
	end
	return Core.FinalizeModel("ConnectingForestPath", parts, cf)
end

-- Cierre limpio para bahías no usadas (berma encogida -0.35 studs para cero z-fighting con CliffBermWall)
function KimimaroProps.ClosedBayWall(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	table.insert(parts, KimimaroProps.BoneFenceRailing(cf * CFrame.Angles(0, math.rad(90), 0), math.max(4, width - 0.9), false, true))

	local berm = Core.MakePart(Vector3.new(width + 2.2, 8.0, 5.8), cf * CFrame.new(0, 3.5, -5.6), {
		Name = "ClosedBayBerm",
		Material = Enum.Material.Rock,
		Color = Palette.CliffEarth,
	})
	local cap = Core.MakePart(Vector3.new(width + 2.6, 1.4, 6.4), cf * CFrame.new(0, 7.9, -5.6), {
		Name = "ClosedBayGrassCap",
		Material = Enum.Material.Grass,
		Color = Palette.MeadowGreen,
	})
	Core.MarkDecorative(berm, false)
	Core.MarkDecorative(cap, false)
	table.insert(parts, berm)
	table.insert(parts, cap)

	table.insert(parts, Core.MakePart(Vector3.new(width + 4, 24, 3.5), cf * CFrame.new(0, 12, 0), {
		Name = "ClosedBayBlocker", Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false,
	}))
	return Core.FinalizeModel("ClosedBayWall", parts, cf)
end

-- Adornos narrativos no-trampa para dar más vida y lectura al Bosque de Helechos (0 PointLight extra)
function KimimaroProps.FernFrondCluster(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(41)
	local parts: { Instance } = {}
	for i = 1, 5 do
		local ang = math.rad((i - 1) * 72 + r:NextNumber(-10, 10))
		local frond = Core.MakePart(Vector3.new(1.3 * s, 0.22 * s, 4.4 * s), cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 1.05 * s, -2.0 * s) * CFrame.Angles(math.rad(-26), 0, 0), {
			Name = "FernFrond_" .. tostring(i), Material = Enum.Material.Grass,
			Color = if i % 2 == 0 then Palette.MeadowBright else Palette.MeadowGreen,
		})
		Core.MarkDecorative(frond, false)
		table.insert(parts, frond)
	end
	local model = Core.FinalizeModel("FernFrondCluster", parts, cf)
	Core.TagSway(model, "Z", 3.8, 1.5, r:NextNumber(0, 6.28), 0)
	return model
end

function KimimaroProps.AncientStoneToriiSmall(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	for _, side in ipairs({ -1, 1 }) do
		local col = Core.MakePart(Vector3.new(1.6 * s, 11.2 * s, 1.6 * s), cf * CFrame.new(side * 5.2 * s, 5.6 * s, 0), {
			Name = "MiniToriiPost", Material = Enum.Material.Rock, Color = Palette.MossStone,
		})
		local base = Core.MakePart(Vector3.new(2.4 * s, 1.4 * s, 2.4 * s), cf * CFrame.new(side * 5.2 * s, 0.7 * s, 0), {
			Name = "MiniToriiBase", Material = Enum.Material.Rock, Color = Palette.MossStoneDark,
		})
		Core.MarkDecorative(col, false)
		Core.MarkDecorative(base, false)
		table.insert(parts, col); table.insert(parts, base)
	end
	local nuki = Core.MakePart(Vector3.new(14.0 * s, 1.1 * s, 1.2 * s), cf * CFrame.new(0, 8.8 * s, 0), {
		Name = "MiniToriiNuki", Material = Enum.Material.Rock, Color = Palette.MossStone,
	})
	local kasagi = Core.MakePart(Vector3.new(16.2 * s, 1.4 * s, 2.2 * s), cf * CFrame.new(0, 11.6 * s, 0), {
		Name = "MiniToriiKasagi", Material = Enum.Material.Rock, Color = Palette.MossStoneDark,
	})
	local moss = Core.MakePart(Vector3.new(10.0 * s, 0.65 * s, 2.4 * s), cf * CFrame.new(-1.2 * s, 12.4 * s, 0), {
		Name = "MiniToriiMoss", Material = Enum.Material.Grass, Color = Palette.MossAccent,
	})
	local offering = Core.MakePart(Vector3.new(2.8 * s, 0.9 * s, 2.2 * s), cf * CFrame.new(0, 0.45 * s, 2.4 * s), {
		Name = "OfferingStone", Material = Enum.Material.Rock, Color = Palette.MossStoneDark,
	})
	for _, p in ipairs({ nuki, kasagi, moss, offering }) do
		Core.MarkDecorative(p, false); table.insert(parts, p)
	end
	for i = -1, 1 do
		local shide = Core.MakePart(Vector3.new(0.45 * s, 1.8 * s, 0.14 * s), cf * CFrame.new(i * 2.4 * s, 7.6 * s, 0.7 * s), {
			Name = "MiniShide_" .. tostring(i + 2), Material = Enum.Material.Fabric, Color = Palette.FlowerWhite,
		})
		Core.MarkDecorative(shide, false)
		Core.TagSway(shide, "Z", 7.0, 2.0, i * 0.8, 0.9 * s)
		table.insert(parts, shide)
	end
	return Core.FinalizeModel("AncientStoneToriiSmall", parts, cf)
end

function KimimaroProps.ShinobiSignpost(cf: CFrame): Model
	local parts: { Instance } = {}
	local post = Core.MakePart(Vector3.new(0.75, 7.2, 0.75), cf * CFrame.new(0, 3.6, 0), {
		Name = "SignPost", Material = Enum.Material.Wood, Color = Palette.WoodDark,
	})
	local armA = Core.MakePart(Vector3.new(4.2, 1.1, 0.35), cf * CFrame.new(1.8, 5.8, 0.25) * CFrame.Angles(0, math.rad(8), math.rad(3)), {
		Name = "SignBoardA", Material = Enum.Material.Wood, Color = Palette.WoodLight,
	})
	local armB = Core.MakePart(Vector3.new(3.6, 1.0, 0.35), cf * CFrame.new(-1.6, 4.4, -0.25) * CFrame.Angles(0, math.rad(-14), math.rad(-2)), {
		Name = "SignBoardB", Material = Enum.Material.Wood, Color = Palette.WoodMid,
	})
	for _, p in ipairs({ post, armA, armB }) do
		Core.MarkDecorative(p, false); table.insert(parts, p)
	end
	return Core.FinalizeModel("ShinobiSignpost", parts, cf)
end

function KimimaroProps.FireflyCluster(cf: CFrame, count: number?, seed: number?): Model
	local n = math.clamp(count or 4, 2, 5)
	local r = Random.new(seed or 77)
	local parts: { Instance } = {}
	for i = 1, n do
		local speck = Core.MakePart(Vector3.new(0.42, 0.42, 0.42), cf * CFrame.new(r:NextNumber(-5, 5), r:NextNumber(2.2, 6.2), r:NextNumber(-5, 5)), {
			Name = "Firefly_" .. tostring(i), Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Palette.FlowerYellow, Transparency = 0.18,
		})
		Core.MarkDecorative(speck, false)
		Core.TagFloat(speck, r:NextNumber(0.8, 1.6), r:NextNumber(0.7, 1.25), 0.1, r:NextNumber(0, 6.28))
		Core.TagPulse(speck, 0.10, 0.65, r:NextNumber(1.6, 2.8), r:NextNumber(0, 6.28))
		table.insert(parts, speck)
	end
	return Core.FinalizeModel("FireflyCluster", parts, cf)
end

function KimimaroProps.MossyArchBridgeTrim(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	local slab = Core.MakePart(Vector3.new(width, 0.45, 7.4), cf * CFrame.new(0, 0.22, 0), {
		Name = "ArchTrimBase", Material = Enum.Material.Rock, Color = Palette.MossStone,
	})
	Core.MarkDecorative(slab, false); table.insert(parts, slab)
	for _, side in ipairs({ -1, 1 }) do
		local rail = Core.MakePart(Vector3.new(1.0, 1.6, 7.2), cf * CFrame.new(side * (width * 0.5 - 0.5), 1.05, 0), {
			Name = "ArchTrimRail", Material = Enum.Material.Wood, Color = Palette.WoodMid,
		})
		Core.MarkDecorative(rail, false); table.insert(parts, rail)
	end
	return Core.FinalizeModel("MossyArchBridgeTrim", parts, cf)
end

function KimimaroProps.AbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions): Model
	local mappedOpts = table.clone(opts)
	if opts.Style == "BossKimimaro" then
		mappedOpts.Style = "Boss"
	end
	return Core.BuildAbilityDoorGate(cf, mappedOpts, DOOR_THEME)
end

-- Portal nativo rúnico envuelto en costillas óseas entrecruzadas (100% sin Hunyuan, fiel a KIMIMARO3.jpg)
function KimimaroProps.GaaraExitPortal(cf: CFrame, opts: PortalOptions?): Model
	return Core.BuildNativeRunicPortal(cf, opts, {
		Name = "GaaraExitPortal",
		TargetStage = "Gaara",
		PromptName = "GaaraPortalPrompt",
		TriggerName = "GaaraPortalTrigger",
		BaseLowerColor = Palette.MossStoneDark,
		BaseUpperColor = Palette.MossStone,
		ArchColor = Palette.MossStone,
		ArchDarkColor = Palette.MossStoneDark,
		RuneColor = Palette.PortalGold,
		PortalActiveColor = Palette.PortalGold,
		PortalCoreLight = Palette.PortalCoreLight,
		PortalSecondary = Palette.PortalAmber,
		PortalDormant = Palette.PortalDormant,
		SealedLabel = "SELLADO — Derrota a Kimimaro",
		ActiveLabel = "PORTAL ACTIVO — Entra para avanzar",
		StoneMaterial = Enum.Material.Rock,
		DecorateFrame = function(parts: { Instance }, baseCf: CFrame, _h: number)
			local boneFrame = KimimaroProps.RibcageArchPair(baseCf * CFrame.new(0, 0, -1.0), 19.2, 41)
			boneFrame.Name = "PortalBoneFrame"
			table.insert(parts, boneFrame)

			local boneFrameOuter = KimimaroProps.RibcageArchPair(baseCf * CFrame.new(0, 0, 2.2) * CFrame.Angles(0, math.rad(8), 0), 22.8, 45)
			boneFrameOuter.Name = "PortalBoneFrameOuter"
			table.insert(parts, boneFrameOuter)

			for _, side in ipairs({ -1, 1 }) do
				local flankSpike = KimimaroProps.BoneSpire(baseCf * CFrame.new(side * 24.5, 0, -2.0), 18, side * -18, 3.0, false)
				flankSpike.Name = if side == -1 then "PortalFlankBoneL" else "PortalFlankBoneR"
				table.insert(parts, flankSpike)
				table.insert(parts, KimimaroProps.MossyBoulderCluster(baseCf * CFrame.new(side * 20, 0, 1.5), 1.1))
			end
		end,
	})
end

return KimimaroProps
