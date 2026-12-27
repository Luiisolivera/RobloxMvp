--!strict
-- Fábricas modulares 100% nativas micro-voxel del Estadio Chunin de Gaara (SIN Hunyuan, SIN estatuas humanoides).
-- Tabla estricta Y sobre GROUND_Y (holgura >= 0.14 studs):
--   Terrain = +0.00 | SandstoneDeck top = +0.26 | FloorJoint top = +0.40 |
--   EventPadRing top = +0.46 | ThresholdGlow top = +0.52 | EventPadAccent top = +0.62.

local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local GaaraLayout = require(script.Parent:WaitForChild("GaaraLayout"))
local Palette = GaaraLayout.Palette

export type PortalOptions = Core.PortalOptions
export type AbilityDoorOptions = Core.AbilityDoorOptions

local GaaraProps = {}

local DOOR_THEME: Core.DoorTheme = {
	PillarColor = Palette.SandstoneMid,
	BossPillarColor = Palette.SandstoneDark,
	PlinthColor = Palette.SandstoneShade,
	LeafColor = Palette.SandstoneDark,
	BossLeafColor = Palette.BronzeDark,
	BarColor = Palette.BannerGold,
	SignBgColor = Color3.fromRGB(40, 28, 18),
	BoardColor = Palette.BronzeDark,
	SealSealed = Palette.SealSealed,
	SealOpen = Palette.SealOpen,
	EventGold = Palette.EventGold,
	BossAccent = Palette.PortalGold,
	BossBadgeText = "☠ JEFE · GAARA / SHUKAKU",
	BadgeTextColor = Color3.fromRGB(246, 224, 182),
	SubTextColor = Color3.fromRGB(248, 238, 218),
	DestTextColor = Color3.fromRGB(224, 198, 152),
	PillarMaterial = Enum.Material.Sandstone,
	PlinthMaterial = Enum.Material.Sandstone,
	LeafMaterial = Enum.Material.Sandstone,
}

-- Suelo de losas de arenisca con juntas elevadas (SandstoneDeck top = +0.26 | FloorJoint top = +0.40)
function GaaraProps.SandstoneFloorGrid(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}
	local base = Core.MakePart(Vector3.new(width, 0.52, length), cf * CFrame.new(0, 0.0, 0), {
		Name = "SandstoneDeck",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneLight,
	})
	Core.MarkDecorative(base, false)
	table.insert(parts, base)

	local step = 24
	local cols = math.max(1, math.floor(length / step))
	for i = 0, cols do
		local lz = -length * 0.5 + i * (length / cols)
		local joint = Core.MakePart(Vector3.new(width - 4, 0.14, 0.72), cf * CFrame.new(0, 0.33, lz), {
			Name = "FloorJointZ_" .. tostring(i),
			Material = Enum.Material.Slate,
			Color = Palette.TileJoint,
		})
		Core.MarkDecorative(joint, false)
		table.insert(parts, joint)
	end
	return Core.FinalizeModel("SandstoneFloorGrid", parts, cf)
end

-- Duna baja escalonada micro-voxel que invade los bordes
function GaaraProps.SandDrift(cf: CFrame, width: number, depth: number, height: number): Model
	local parts: { Instance } = {}
	local base = Core.MakePart(Vector3.new(width, height * 0.9, depth), cf * CFrame.new(0, height * 0.32, 0), {
		Name = "SandDriftBase",
		Material = Enum.Material.Sand,
		Color = Palette.SandGolden,
	})
	local crest = Core.MakeWedge(Vector3.new(width * 0.78, height * 0.85, depth * 0.62), cf * CFrame.new(width * 0.08, height * 0.95, -depth * 0.08), {
		Name = "SandDriftCrest",
		Material = Enum.Material.Sand,
		Color = Palette.SandWarm,
	})
	Core.MarkDecorative(base, false)
	Core.MarkDecorative(crest, false)
	table.insert(parts, base)
	table.insert(parts, crest)
	return Core.FinalizeModel("SandDrift", parts, cf)
end

-- Pilar monumental segmentado de arenisca
function GaaraProps.TallArenaPillar(cf: CFrame, height: number?, broken: boolean?): Model
	local h = height or 34
	local parts: { Instance } = {}
	local actualH = if broken then h * 0.58 else h

	local base = Core.MakePart(Vector3.new(8.6, 3.0, 8.6), cf * CFrame.new(0, 1.5, 0), {
		Name = "PillarBase", Material = Enum.Material.Sandstone, Color = Palette.SandstoneDark,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	table.insert(parts, base)

	local segCount = if broken then 2 else 4
	local segH = (actualH - 3.0) / segCount
	for i = 1, segCount do
		local w = 6.2 - (i - 1) * 0.25
		local seg = Core.MakePart(Vector3.new(w, segH - 0.16, w), cf * CFrame.new(0, 3.0 + (i - 0.5) * segH, 0), {
			Name = "PillarSeg_" .. tostring(i),
			Material = Enum.Material.Sandstone,
			Color = if i % 2 == 0 then Palette.SandstoneLight else Palette.SandstoneMid,
		})
		Core.MarkDecorative(seg, i == 1)
		table.insert(parts, seg)

		local band = Core.MakePart(Vector3.new(w + 0.65, 0.52, w + 0.65), cf * CFrame.new(0, 3.0 + i * segH, 0), {
			Name = "PillarBand_" .. tostring(i),
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneShade,
		})
		Core.MarkDecorative(band, false)
		table.insert(parts, band)
	end

	if broken then
		local topBreak = Core.MakeWedge(Vector3.new(5.2, 3.8, 5.2), cf * CFrame.new(0, actualH + 1.8, 0) * CFrame.Angles(0, math.rad(35), 0), {
			Name = "BrokenTop", Material = Enum.Material.Sandstone, Color = Palette.SandstoneLight,
		})
		Core.MarkDecorative(topBreak, false)
		table.insert(parts, topBreak)
	else
		local cap = Core.MakePart(Vector3.new(8.2, 2.4, 8.2), cf * CFrame.new(0, actualH + 1.2, 0), {
			Name = "PillarCapital", Material = Enum.Material.Sandstone, Color = Palette.SandstoneDark,
		})
		Core.MarkDecorative(cap, true)
		table.insert(parts, cap)
	end
	return Core.FinalizeModel("TallArenaPillar", parts, cf)
end

-- Gradas escalonadas consolidadas del Estadio Chunin (bajo conteo de piezas)
function GaaraProps.ColiseumBleacherSegment(cf: CFrame, width: number, addArches: boolean?): Model
	local parts: { Instance } = {}
	local innerWall = Core.MakePart(Vector3.new(width, 8.2, 4.2), cf * CFrame.new(0, 4.1, 0), {
		Name = "ArenaInnerWall", Material = Enum.Material.Sandstone, Color = Palette.SandstoneMid,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local coping = Core.MakePart(Vector3.new(width + 0.4, 1.2, 5.0), cf * CFrame.new(0, 8.8, 0), {
		Name = "InnerWallCoping", Material = Enum.Material.Sandstone, Color = Palette.SandstoneLight,
	})
	Core.MarkDecorative(coping, false)
	table.insert(parts, innerWall)
	table.insert(parts, coping)

	for tier = 1, 3 do
		local th = 4.6
		local step = Core.MakePart(Vector3.new(width + 1.6, th, 7.6), cf * CFrame.new(0, 8.8 + (tier - 0.5) * th, 4.6 + (tier - 1) * 6.4), {
			Name = "BleacherTier_" .. tostring(tier),
			Material = Enum.Material.Sandstone,
			Color = if tier % 2 == 0 then Palette.SandstoneLight else Palette.SandstoneMid,
		})
		Core.MarkDecorative(step, false)
		table.insert(parts, step)
	end

	if addArches then
		local archZ = 21.8
		for i = 0, 2 do
			local lx = -width * 0.34 + i * (width * 0.34)
			local col = Core.MakePart(Vector3.new(4.2, 13, 4.4), cf * CFrame.new(lx, 29.0, archZ), {
				Name = "ArcadePillar_" .. tostring(i + 1), Material = Enum.Material.Sandstone, Color = Palette.SandstoneLight,
			})
			Core.MarkDecorative(col, false)
			table.insert(parts, col)
		end
		local lintel = Core.MakePart(Vector3.new(width + 1.2, 3.6, 5.0), cf * CFrame.new(0, 37.2, archZ), {
			Name = "ArcadeTopBeam", Material = Enum.Material.Sandstone, Color = Palette.SandstoneDark,
		})
		Core.MarkDecorative(lintel, false)
		table.insert(parts, lintel)
	end
	return Core.FinalizeModel("ColiseumBleacherSegment", parts, cf)
end

-- Obelisco monumental de Sunagakure (reemplaza la estatua humanoide GuardianStatue)
function GaaraProps.SunagakureObelisk(cf: CFrame, scale: number?, phase: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local base = Core.MakePart(Vector3.new(13 * s, 4.5 * s, 13 * s), cf * CFrame.new(0, 2.25 * s, 0), {
		Name = "ObeliskBase", Material = Enum.Material.Sandstone, Color = Palette.SandstoneDark,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local shaft = Core.MakePart(Vector3.new(7.4 * s, 30 * s, 7.4 * s), cf * CFrame.new(0, 19.5 * s, 0), {
		Name = "ObeliskShaft", Material = Enum.Material.Sandstone, Color = Palette.SandstoneMid,
	})
	local band = Core.MakePart(Vector3.new(8.6 * s, 2.0 * s, 8.6 * s), cf * CFrame.new(0, 25 * s, 0), {
		Name = "ObeliskGourdBand", Material = Enum.Material.Sandstone, Color = Palette.SandstoneShade,
	})
	local rune = Core.MakePart(Vector3.new(1.8 * s, 14 * s, 7.8 * s), cf * CFrame.new(0, 16 * s, 0), {
		Name = "ObeliskSunRune", Material = Enum.Material.Neon, Color = Palette.PortalGold, Transparency = 0.30,
	})
	local crown = Core.MakeWedge(Vector3.new(6.8 * s, 8.5 * s, 6.8 * s), cf * CFrame.new(0, 38.75 * s, 0), {
		Name = "ObeliskCrown", Material = Enum.Material.Sandstone, Color = Palette.SandstoneLight,
	})
	for _, p in ipairs({ shaft, band, rune, crown }) do
		Core.MarkDecorative(p, p == shaft)
		table.insert(parts, p)
	end
	Core.TagPulse(rune, 0.16, 0.56, 1.4, phase or 0)
	table.insert(parts, base)
	table.insert(parts, Core.BuildBannerPole(cf * CFrame.new(5.6 * s, 4 * s, 0), 18 * s, Palette.BronzeDark, Palette.BannerCrimson, Palette.BannerGold, phase or 0))
	return Core.FinalizeModel("SunagakureObelisk", parts, cf)
end

-- Ola colosal escalonada de arena dorada tras el estadio (1 emisor ligero Rate = 5)
function GaaraProps.GiantSandWave(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local curCf = cf * CFrame.Angles(math.rad(-14), 0, 0)
	for i = 1, 6 do
		local t = (i - 1) / 5
		local segW = (108 - t * 36) * s
		local segH = (20 - t * 3) * s
		local segD = (22 - t * 6) * s
		local seg = Core.MakePart(Vector3.new(segW, segH, segD), curCf * CFrame.new(0, segH * 0.45, 0), {
			Name = "WaveSeg_" .. tostring(i),
			Material = Enum.Material.Sand,
			Color = if i >= 5 then Palette.SandWaveCrest elseif i % 2 == 0 then Palette.SandGolden else Palette.SandWarm,
		})
		Core.MarkDecorative(seg, false)
		table.insert(parts, seg)
		curCf = curCf * CFrame.new(0, segH * 0.72, 0) * CFrame.Angles(math.rad(-20), 0, math.rad(2.0))
	end
	table.insert(parts, Core.CreateAmbientEmitter(curCf * CFrame.new(0, 4 * s, -4 * s), Vector3.new(56 * s, 8 * s, 12 * s), Palette.SandWaveCrest, Palette.SandGolden, 5, 6.0 * s, 2.0, 4.5, 2.5, 4.5, 0.15))
	return Core.FinalizeModel("GiantSandWave", parts, cf)
end

function GaaraProps.BossSandDais(cf: CFrame, radius: number, height: number): Model
	local parts: { Instance } = {}
	local lower = Core.MakePart(Vector3.new(height * 0.55, radius * 2.12, radius * 2.12), cf * CFrame.new(0, height * 0.275, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DaisLower", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sandstone, Color = Palette.SandstoneDark,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = true,
	})
	local upper = Core.MakePart(Vector3.new(height * 0.45, radius * 1.88, radius * 1.88), cf * CFrame.new(0, height * 0.775, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DaisUpper", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sand, Color = Palette.SandGolden,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	})
	table.insert(parts, lower)
	table.insert(parts, upper)
	for i = 1, 3 do
		table.insert(parts, Core.MakePart(Vector3.new(18, 0.86, 2.6), cf * CFrame.new(0, 0.43 + (i - 1) * 0.84, radius * 1.04 - (i - 1) * 2.3), {
			Name = "DaisStair_" .. tostring(i), Material = Enum.Material.Sandstone, Color = Palette.SandstoneLight,
			CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
		}))
	end
	return Core.FinalizeModel("BossSandDais", parts, cf)
end

function GaaraProps.SandBrazier(cf: CFrame, allowLight: boolean?): Model
	return Core.BuildStoneLanternToro(cf, 0.96, Palette.SandstoneMid, Palette.SandstoneShade, Palette.BrazierFlame, allowLight)
end

-- Pilas de sacos/escombros nativos (reemplaza 27_rubble_pile, 36_sandbag_barricade, 48_ceramic_jar)
function GaaraProps.SandbagBarricade(cf: CFrame, width: number?): Model
	local w = width or 10
	local parts: { Instance } = {}
	for row = 0, 1 do
		local bagCount = math.max(2, 4 - row)
		for i = 1, bagCount do
			local lx = -w * 0.4 + (i - 1) * (w * 0.8 / math.max(1, bagCount - 1))
			local bag = Core.MakePart(Vector3.new(3.0, 1.35, 1.9), cf * CFrame.new(lx, 0.68 + row * 1.25, 0) * CFrame.Angles(0, math.rad((i % 2 == 0 and 6 or -6)), 0), {
				Name = "Sandbag_" .. tostring(row) .. "_" .. tostring(i),
				Material = Enum.Material.Fabric,
				Color = Palette.SandWarm,
			})
			Core.MarkDecorative(bag, false)
			table.insert(parts, bag)
		end
	end
	return Core.FinalizeModel("SandbagBarricade", parts, cf)
end

function GaaraProps.BrokenStoneArch(cf: CFrame, span: number?): Model
	local sp = span or 16
	local parts: { Instance } = {}
	for _, side in ipairs({ -1, 1 }) do
		local h = if side == -1 then 16 else 11
		local col = Core.MakePart(Vector3.new(3.8, h, 3.8), cf * CFrame.new(side * sp * 0.5, h * 0.5, 0), {
			Name = "ArchCol_" .. tostring(side), Material = Enum.Material.Sandstone, Color = Palette.SandstoneMid,
		})
		Core.MarkDecorative(col, false)
		table.insert(parts, col)
	end
	local lintel = Core.MakePart(Vector3.new(sp * 0.65, 2.8, 4.2), cf * CFrame.new(-sp * 0.22, 16.4, 0) * CFrame.Angles(0, 0, math.rad(-8)), {
		Name = "ArchBrokenBeam", Material = Enum.Material.Sandstone, Color = Palette.SandstoneDark,
	})
	Core.MarkDecorative(lintel, false)
	table.insert(parts, lintel)
	return Core.FinalizeModel("BrokenStoneArch", parts, cf)
end

function GaaraProps.DesertWallRailing(cf: CFrame, length: number): Model
	local parts: { Instance } = {}
	local wall = Core.MakePart(Vector3.new(2.6, 4.8, length), cf * CFrame.new(0, 2.4, 0), {
		Name = "DesertLowWall", Material = Enum.Material.Sandstone, Color = Palette.SandstoneMid,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local coping = Core.MakePart(Vector3.new(3.2, 0.9, length), cf * CFrame.new(0, 5.2, 0), {
		Name = "DesertWallCoping", Material = Enum.Material.Sandstone, Color = Palette.SandstoneLight,
	})
	Core.MarkDecorative(coping, false)
	table.insert(parts, wall)
	table.insert(parts, coping)
	return Core.FinalizeModel("DesertWallRailing", parts, cf)
end

function GaaraProps.ConnectingSandPath(cf: CFrame, width: number, length: number, accentColor: Color3?): Model
	local parts: { Instance } = {}
	local startOffset = 1.6
	local centerCf = cf * CFrame.new(0, 0, -startOffset - length * 0.5)
	local deck = Core.MakePart(Vector3.new(width, 1.4, length), centerCf * CFrame.new(0, -0.52, 0), {
		Name = "SandPathDeck", Material = Enum.Material.Sandstone, Color = Palette.SandstoneLight,
	})
	Core.MarkDecorative(deck, false)
	table.insert(parts, deck)
	for _, side in ipairs({ -1, 1 }) do
		table.insert(parts, GaaraProps.DesertWallRailing(cf * CFrame.new(side * (width * 0.5 - 1.2), 0, -startOffset - 1.8 - (length - 3.6) * 0.5), length - 3.6))
		local orb = Core.MakePart(Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(side * (width * 0.5 - 2.0), 6.2, -16), {
			Name = "PathGuideOrb", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = accentColor or Palette.SealOpen,
		})
		Core.MarkDecorative(orb, false)
		table.insert(parts, orb)
	end
	return Core.FinalizeModel("ConnectingSandPath", parts, cf)
end

function GaaraProps.ClosedBayWall(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	table.insert(parts, GaaraProps.DesertWallRailing(cf * CFrame.Angles(0, math.rad(90), 0), math.max(4, width - 0.8)))
	table.insert(parts, Core.MakePart(Vector3.new(width + 4, 24, 3.5), cf * CFrame.new(0, 12, 0), {
		Name = "ClosedBayBlocker", Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false,
	}))
	return Core.FinalizeModel("ClosedBayWall", parts, cf)
end

-- Adornos narrativos no-trampa para enriquecer el Estadio Chunin y Sunagakure (0 PointLight extra)
function GaaraProps.DesertSandstoneArchway(cf: CFrame, span: number, height: number): Model
	local parts: { Instance } = {}
	for _, side in ipairs({ -1, 1 }) do
		local pier = Core.MakePart(Vector3.new(5.4, height, 6.2), cf * CFrame.new(side * span * 0.5, height * 0.5, 0), {
			Name = "ArchPier", Material = Enum.Material.Sandstone, Color = Palette.SandstoneMid,
		})
		local base = Core.MakePart(Vector3.new(6.8, 2.4, 7.6), cf * CFrame.new(side * span * 0.5, 1.2, 0), {
			Name = "ArchBase", Material = Enum.Material.Sandstone, Color = Palette.SandstoneDark,
		})
		Core.MarkDecorative(pier, false); Core.MarkDecorative(base, false)
		table.insert(parts, pier); table.insert(parts, base)
		table.insert(parts, Core.BuildBannerPole(cf * CFrame.new(side * (span * 0.5 + 3.4), 0, 1.4), height * 0.65, Palette.BronzeDark, Palette.BannerCrimson, Palette.BannerGold, side))
	end
	local lintel = Core.MakePart(Vector3.new(span + 10.5, 3.6, 7.4), cf * CFrame.new(0, height + 1.4, 0), {
		Name = "ArchLintel", Material = Enum.Material.Sandstone, Color = Palette.SandstoneLight,
	})
	local crown = Core.MakePart(Vector3.new(span + 6.5, 1.8, 5.6), cf * CFrame.new(0, height + 3.9, 0), {
		Name = "ArchCrown", Material = Enum.Material.Sandstone, Color = Palette.SandstoneDark,
	})
	Core.MarkDecorative(lintel, false); Core.MarkDecorative(crown, false)
	table.insert(parts, lintel); table.insert(parts, crown)
	return Core.FinalizeModel("DesertSandstoneArchway", parts, cf)
end

function GaaraProps.SunaClayUrnCluster(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local specs = {
		{ Pos = Vector3.new(0, 1.5, 0), H = 3.0, D = 2.2, Col = Palette.SandstoneDark },
		{ Pos = Vector3.new(2.0, 1.1, 0.9), H = 2.2, D = 1.7, Col = Palette.BannerCrimson },
		{ Pos = Vector3.new(-1.8, 1.2, 0.6), H = 2.4, D = 1.8, Col = Palette.SandstoneMid },
	}
	for i, sp in ipairs(specs) do
		local body = Core.MakePart(Vector3.new(sp.H * s, sp.D * s, sp.D * s), cf * CFrame.new(sp.Pos * s) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "ClayUrn_" .. tostring(i), Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sandstone, Color = sp.Col,
		})
		local lip = Core.MakePart(Vector3.new(0.4 * s, sp.D * 0.72 * s, sp.D * 0.72 * s), cf * CFrame.new((sp.Pos + Vector3.new(0, sp.H * 0.55, 0)) * s) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "UrnLip_" .. tostring(i), Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sandstone, Color = Palette.SandstoneLight,
		})
		Core.MarkDecorative(body, false); Core.MarkDecorative(lip, false)
		table.insert(parts, body); table.insert(parts, lip)
	end
	return Core.FinalizeModel("SunaClayUrnCluster", parts, cf)
end

function GaaraProps.DesertCanopyAwning(cf: CFrame, width: number, depth: number): Model
	local parts: { Instance } = {}
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local post = Core.MakePart(Vector3.new(0.8, 9.2, 0.8), cf * CFrame.new(sx * width * 0.45, 4.6, sz * depth * 0.45), {
				Name = "AwningPost", Material = Enum.Material.Wood, Color = Palette.WoodDark,
			})
			Core.MarkDecorative(post, false); table.insert(parts, post)
		end
	end
	local roof = Core.MakePart(Vector3.new(width + 1.2, 0.5, depth + 1.2), cf * CFrame.new(0, 9.3, 0) * CFrame.Angles(math.rad(6), 0, 0), {
		Name = "AwningCloth", Material = Enum.Material.Fabric, Color = Palette.BannerCrimson,
	})
	local trim = Core.MakePart(Vector3.new(width + 1.2, 1.3, 0.25), cf * CFrame.new(0, 8.6, depth * 0.52), {
		Name = "AwningTrim", Material = Enum.Material.Fabric, Color = Palette.BannerGold,
	})
	Core.MarkDecorative(roof, false); Core.MarkDecorative(trim, false)
	Core.TagSway(trim, "X", 6.5, 1.8, 0.4, 0.65)
	table.insert(parts, roof); table.insert(parts, trim)
	return Core.FinalizeModel("DesertCanopyAwning", parts, cf)
end

function GaaraProps.SunaWindPole(cf: CFrame, height: number, phase: number?): Model
	local parts: { Instance } = {}
	local pole = Core.MakePart(Vector3.new(0.7, height, 0.7), cf * CFrame.new(0, height * 0.5, 0), {
		Name = "WindPole", Material = Enum.Material.Metal, Color = Palette.BronzeDark,
	})
	Core.MarkDecorative(pole, false); table.insert(parts, pole)
	for i = 1, 2 do
		local strip = Core.MakePart(Vector3.new(0.35, 4.2, 1.6), cf * CFrame.new(0.5, height - 1.2 - (i - 1) * 2.2, 0.8), {
			Name = "WindStreamer_" .. tostring(i), Material = Enum.Material.Fabric,
			Color = if i == 1 then Palette.BannerGold else Palette.BannerCrimson,
		})
		Core.MarkDecorative(strip, false)
		Core.TagSway(strip, "Z", 9.0, 2.4, (phase or 0) + i * 0.9, 2.1)
		table.insert(parts, strip)
	end
	return Core.FinalizeModel("SunaWindPole", parts, cf)
end

function GaaraProps.WindblownSandRibbon(parent: Instance, startPos: Vector3, endPos: Vector3, phase: number?)
	Core.CreateLightShaftBeam(parent, startPos, endPos, 3.2, 5.4, Palette.SandWaveCrest, 0.80, phase or 0)
end

function GaaraProps.AbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions): Model
	local mapped = table.clone(opts)
	if opts.Style == "BossGaara" then
		mapped.Style = "Boss"
	end
	return Core.BuildAbilityDoorGate(cf, mapped, DOOR_THEME)
end

function GaaraProps.EventPlaceholderPad(cf: CFrame, eventKind: GaaraLayout.EventKind, title: string, desc: string): Model
	return Core.BuildEventPlaceholderPad(cf, eventKind, title, desc, Palette.SandstoneShade, Palette.EventGold, Color3.fromRGB(38, 28, 18))
end

-- Portal nativo de arenisca del coliseo hacia Deidara (100% sin Hunyuan, fiel a GAARA3.jpg)
function GaaraProps.DeidaraExitPortal(cf: CFrame, opts: PortalOptions?): Model
	return Core.BuildNativeRunicPortal(cf, opts, {
		Name = "NextArcExitPortal",
		TargetStage = "Deidara",
		PromptName = "NextArcPortalPrompt",
		TriggerName = "NextArcPortalTrigger",
		BaseLowerColor = Palette.SandstoneShade,
		BaseUpperColor = Palette.SandstoneDark,
		ArchColor = Palette.SandstoneLight,
		ArchDarkColor = Palette.SandstoneDark,
		RuneColor = Palette.PortalGold,
		PortalActiveColor = Palette.PortalAmber,
		PortalCoreLight = Palette.PortalWhiteGold,
		PortalSecondary = Palette.PortalIndigo,
		PortalDormant = Palette.PortalDormant,
		SealedLabel = "SELLADO — Derrota a Gaara y Shukaku",
		ActiveLabel = "PORTAL ACTIVO — Entra para avanzar",
		StoneMaterial = Enum.Material.Sandstone,
		DecorateFrame = function(parts: { Instance }, baseCf: CFrame, archH: number)
			for _, side in ipairs({ -1, 1 }) do
				local col = Core.MakePart(Vector3.new(6.4, archH * 0.88, 7.6), baseCf * CFrame.new(side * (archH * 0.48), archH * 0.44, 0), {
					Name = "PortalColiseumPillar", Material = Enum.Material.Sandstone, Color = Palette.SandstoneMid,
				})
				Core.MarkDecorative(col, true)
				table.insert(parts, col)
			end
			local lintel = Core.MakePart(Vector3.new(archH * 1.18, 4.6, 8.8), baseCf * CFrame.new(0, archH * 0.90, 0), {
				Name = "PortalColiseumCornice", Material = Enum.Material.Sandstone, Color = Palette.SandstoneDark,
			})
			Core.MarkDecorative(lintel, true)
			table.insert(parts, lintel)
		end,
	})
end

return GaaraProps
