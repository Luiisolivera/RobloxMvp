--!strict
-- Fábricas modulares 100% nativas micro-voxel del Cañón de Arcilla (Deidara).
-- SIN modelos Hunyuan y SIN esculturas detalladas de dragón/ave (reemplazadas por OrigamiClayPylon).

local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local DeidaraLayout = require(script.Parent:WaitForChild("DeidaraLayout"))
local Palette = DeidaraLayout.Palette

export type PortalOptions = Core.PortalOptions
export type AbilityDoorOptions = Core.AbilityDoorOptions

local DeidaraProps = {}

local DOOR_THEME: Core.DoorTheme = {
	PillarColor = Palette.MesaMid,
	BossPillarColor = Palette.MesaDark,
	PlinthColor = Palette.StoneDark,
	LeafColor = Palette.ClayShade,
	BossLeafColor = Palette.MesaDark,
	BarColor = Palette.BlastOrange,
	SignBgColor = Color3.fromRGB(38, 26, 20),
	BoardColor = Palette.WoodDark,
	SealSealed = Palette.SealSealed,
	SealOpen = Palette.SealOpen,
	EventGold = Palette.EventGold,
	BossAccent = Palette.PortalTeal,
	BossBadgeText = "☠ MINIJEFE · DEIDARA",
	BadgeTextColor = Color3.fromRGB(246, 224, 198),
	SubTextColor = Color3.fromRGB(248, 240, 228),
	DestTextColor = Color3.fromRGB(224, 200, 174),
	PillarMaterial = Enum.Material.Sandstone,
	PlinthMaterial = Enum.Material.Sandstone,
	LeafMaterial = Enum.Material.Limestone,
}

-- Suelo de cañón (CanyonFloorSlab top = +0.26 | CanyonPathStrip top = +0.40)
function DeidaraProps.CanyonFloor(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}
	local slab = Core.MakePart(Vector3.new(width, 0.52, length), cf, {
		Name = "CanyonFloorSlab", Material = Enum.Material.Sandstone, Color = Palette.SandLight,
	})
	local path = Core.MakePart(Vector3.new(math.min(20, width * 0.34), 0.14, length - 6), cf * CFrame.new(0, 0.33, 0), {
		Name = "CanyonPathStrip", Material = Enum.Material.Sand, Color = Palette.SandMid,
	})
	Core.MarkDecorative(slab, false)
	Core.MarkDecorative(path, false)
	table.insert(parts, slab)
	table.insert(parts, path)
	return Core.FinalizeModel("CanyonFloor", parts, cf)
end

-- Cráter de explosión con holguras limpias (>= 0.14 studs entre anillos) y brasa viva (AmbientPulse)
function DeidaraProps.ClayBlastCrater(cf: CFrame, radius: number?): Model
	local r = radius or 12
	local parts: { Instance } = {}

	local ashRing = Core.MakePart(Vector3.new(0.24, r * 1.82, r * 1.82), cf * CFrame.new(0, 0.26, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CraterAshRing", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sandstone, Color = Palette.CraterAsh,
	})
	local scorch = Core.MakePart(Vector3.new(0.20, r * 1.32, r * 1.32), cf * CFrame.new(0, 0.44, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CraterScorchCore", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Rock, Color = Palette.CraterScorch,
	})
	local ember = Core.MakePart(Vector3.new(0.16, r * 0.48, r * 0.48), cf * CFrame.new(0, 0.62, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CraterEmber", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Palette.BlastOrange, Transparency = 0.45,
	})
	Core.MarkDecorative(ashRing, false)
	Core.MarkDecorative(scorch, false)
	Core.MarkDecorative(ember, false)
	Core.TagPulse(ember, 0.30, 0.72, 1.9, r * 0.3)
	table.insert(parts, ashRing)
	table.insert(parts, scorch)
	table.insert(parts, ember)

	for i = 1, 6 do
		local ang = ((i - 1) / 6) * math.pi * 2
		local h = 1.1 + (i % 2) * 0.5
		local rim = Core.MakeWedge(Vector3.new(3.8, h, 2.4), cf * CFrame.new(math.sin(ang) * r * 0.92, h * 0.45 + 0.2, math.cos(ang) * r * 0.92) * CFrame.Angles(0, ang, 0), {
			Name = "CraterRim_" .. tostring(i), Material = Enum.Material.Sandstone, Color = if i % 2 == 0 then Palette.SandDark else Palette.MesaMid,
		})
		Core.MarkDecorative(rim, false)
		table.insert(parts, rim)
	end
	return Core.FinalizeModel("ClayBlastCrater", parts, cf)
end

-- Montículo escalonado de arcilla blanca micro-voxel
function DeidaraProps.ClayMound(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local base = Core.MakePart(Vector3.new(12 * s, 2.8 * s, 9.6 * s), cf * CFrame.new(0, 1.4 * s, 0), {
		Name = "ClayMoundBase", Material = Enum.Material.Sand, Color = Palette.ClayMound,
	})
	local top = Core.MakePart(Vector3.new(7.4 * s, 2.4 * s, 6.2 * s), cf * CFrame.new(0.8 * s, 3.8 * s, -0.4 * s) * CFrame.Angles(0, math.rad(16), 0), {
		Name = "ClayMoundPeak", Material = Enum.Material.Sand, Color = Palette.ClayShade,
	})
	Core.MarkDecorative(base, false)
	Core.MarkDecorative(top, false)
	table.insert(parts, base)
	table.insert(parts, top)
	return Core.FinalizeModel("ClayMound", parts, cf)
end

-- Risco rojizo escalonado micro-voxel
function DeidaraProps.MesaCliffCluster(cf: CFrame, height: number?, width: number?): Model
	local h = height or 32
	local w = width or 24
	local parts: { Instance } = {}
	local layers = {
		{ Y = 0.0, H = h * 0.42, W = w, D = w * 0.85, Col = Palette.MesaDark },
		{ Y = h * 0.40, H = h * 0.34, W = w * 0.82, D = w * 0.70, Col = Palette.MesaMid },
		{ Y = h * 0.72, H = h * 0.28, W = w * 0.62, D = w * 0.54, Col = Palette.MesaLight },
	}
	for i, l in ipairs(layers) do
		local blk = Core.MakePart(Vector3.new(l.W, l.H, l.D), cf * CFrame.new((i - 2) * 1.4, l.Y + l.H * 0.5, 0) * CFrame.Angles(0, math.rad((i - 1) * 9), 0), {
			Name = "MesaLayer_" .. tostring(i), Material = Enum.Material.Sandstone, Color = l.Col,
		})
		Core.MarkDecorative(blk, i == 1)
		table.insert(parts, blk)
	end
	return Core.FinalizeModel("MesaCliffCluster", parts, cf)
end

function DeidaraProps.ClayMonolith(cf: CFrame, height: number?): Model
	local h = height or 22
	local parts: { Instance } = {}
	local base = Core.MakePart(Vector3.new(8.8, 3.0, 7.8), cf * CFrame.new(0, 1.5, 0), {
		Name = "MonolithBase", Material = Enum.Material.Sandstone, Color = Palette.MesaDark,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local shaft = Core.MakePart(Vector3.new(6.8, h, 5.8), cf * CFrame.new(0, h * 0.5 + 1.0, 0) * CFrame.Angles(math.rad(3), 0, math.rad(-2)), {
		Name = "MonolithShaft", Material = Enum.Material.Sandstone, Color = Palette.MesaMid,
	})
	local cap = Core.MakeWedge(Vector3.new(6.2, h * 0.24, 5.0), cf * CFrame.new(0, h + 1.8, 0) * CFrame.Angles(0, math.rad(180), 0), {
		Name = "MonolithCap", Material = Enum.Material.Sandstone, Color = Palette.MesaLight,
	})
	Core.MarkDecorative(shaft, true)
	Core.MarkDecorative(cap, false)
	table.insert(parts, base)
	table.insert(parts, shaft)
	table.insert(parts, cap)
	return Core.FinalizeModel("ClayMonolith", parts, cf)
end

-- Tótem geométrico de arcilla blanca explosiva (reemplaza ClayDragonStatue y ClayBirdStatue)
function DeidaraProps.OrigamiClayPylon(cf: CFrame, scale: number?, phase: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local perch = Core.MakePart(Vector3.new(13 * s, 5.5 * s, 13 * s), cf * CFrame.new(0, 2.75 * s, 0), {
		Name = "PylonMesaBase", Material = Enum.Material.Sandstone, Color = Palette.MesaDark,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local core = Core.MakePart(Vector3.new(5.6 * s, 18 * s, 5.6 * s), cf * CFrame.new(0, 14.5 * s, 0) * CFrame.Angles(0, math.rad(45), 0), {
		Name = "OrigamiCore", Material = Enum.Material.Limestone, Color = Palette.ClayWhite,
	})
	local seam = Core.MakePart(Vector3.new(6.0 * s, 1.4 * s, 6.0 * s), cf * CFrame.new(0, 14.5 * s, 0) * CFrame.Angles(0, math.rad(45), 0), {
		Name = "OrigamiFuseSeam", Material = Enum.Material.Neon, Color = Palette.BlastOrange, Transparency = 0.25,
	})
	local topPrism = Core.MakePart(Vector3.new(4.4 * s, 4.4 * s, 4.4 * s), cf * CFrame.new(0, 27.5 * s, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), {
		Name = "FloatingClayPrism", Material = Enum.Material.Limestone, Color = Palette.ClayShade,
	})
	for _, p in ipairs({ core, seam, topPrism }) do
		Core.MarkDecorative(p, p == core)
		table.insert(parts, p)
	end
	Core.TagPulse(seam, 0.14, 0.62, 2.0, phase or 0)
	Core.TagFloat(topPrism, 1.8 * s, 1.0, 0.5, phase or 0)

	for _, side in ipairs({ -1, 1 }) do
		local fin = Core.MakeWedge(Vector3.new(1.4 * s, 10 * s, 6.8 * s), cf * CFrame.new(side * 6.2 * s, 17 * s, 0) * CFrame.Angles(0, math.rad(side * 90), math.rad(side * -18)), {
			Name = if side == -1 then "OrigamiFinL" else "OrigamiFinR", Material = Enum.Material.Limestone, Color = Palette.ClayWhite,
		})
		Core.MarkDecorative(fin, false)
		table.insert(parts, fin)
	end
	table.insert(parts, perch)
	return Core.FinalizeModel("OrigamiClayPylon", parts, cf)
end

function DeidaraProps.ScrubBush(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local bush = Core.MakePart(Vector3.new(4.4 * s, 2.0 * s, 4.2 * s), cf * CFrame.new(0, 1.0 * s, 0) * CFrame.Angles(0, math.rad(25), 0), {
		Name = "ScrubBush", Material = Enum.Material.Grass, Color = Palette.ScrubGrass,
	})
	Core.MarkDecorative(bush, false)
	Core.TagSway(bush, "Z", 3.5, 1.6, cf.Position.X * 0.1, -1.0 * s)
	return Core.FinalizeModel("ScrubBush", { bush }, cf)
end

function DeidaraProps.CanyonWallRailing(cf: CFrame, length: number): Model
	local parts: { Instance } = {}
	local wall = Core.MakePart(Vector3.new(2.8, 4.6, length), cf * CFrame.new(0, 2.3, 0), {
		Name = "CanyonLowWall", Material = Enum.Material.Sandstone, Color = Palette.StoneDark,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local cap = Core.MakePart(Vector3.new(3.4, 0.9, length), cf * CFrame.new(0, 5.05, 0), {
		Name = "CanyonWallCap", Material = Enum.Material.Sandstone, Color = Palette.StoneWall,
	})
	Core.MarkDecorative(cap, false)
	table.insert(parts, wall)
	table.insert(parts, cap)
	return Core.FinalizeModel("CanyonWallRailing", parts, cf)
end

function DeidaraProps.ConnectingCanyonPath(cf: CFrame, width: number, length: number, accentColor: Color3?): Model
	local parts: { Instance } = {}
	local startOffset = 1.6
	local centerCf = cf * CFrame.new(0, 0, -startOffset - length * 0.5)
	local deck = Core.MakePart(Vector3.new(width, 1.4, length), centerCf * CFrame.new(0, -0.52, 0), {
		Name = "CanyonPathDeck", Material = Enum.Material.Sandstone, Color = Palette.SandLight,
	})
	Core.MarkDecorative(deck, false)
	table.insert(parts, deck)
	for _, side in ipairs({ -1, 1 }) do
		table.insert(parts, DeidaraProps.CanyonWallRailing(cf * CFrame.new(side * (width * 0.5 - 1.2), 0, -startOffset - 1.8 - (length - 3.6) * 0.5), length - 3.6))
		local orb = Core.MakePart(Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(side * (width * 0.5 - 2.0), 6.2, -16), {
			Name = "PathGuideOrb", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = accentColor or Palette.SealOpen,
		})
		Core.MarkDecorative(orb, false)
		table.insert(parts, orb)
	end
	return Core.FinalizeModel("ConnectingCanyonPath", parts, cf)
end

function DeidaraProps.ClosedBayWall(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	table.insert(parts, DeidaraProps.CanyonWallRailing(cf * CFrame.Angles(0, math.rad(90), 0), math.max(4, width - 0.8)))
	table.insert(parts, Core.MakePart(Vector3.new(width + 4, 24, 3.5), cf * CFrame.new(0, 12, 0), {
		Name = "ClosedBayBlocker", Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false,
	}))
	return Core.FinalizeModel("ClosedBayWall", parts, cf)
end

-- Adornos narrativos no-trampa para el Cañón de Arcilla (0 PointLight extra)
function DeidaraProps.SculptorClayTable(cf: CFrame): Model
	local parts: { Instance } = {}
	local top = Core.MakePart(Vector3.new(9.2, 0.7, 4.8), cf * CFrame.new(0, 3.2, 0), {
		Name = "TableTop", Material = Enum.Material.Wood, Color = Palette.WoodMid,
	})
	Core.MarkDecorative(top, false); table.insert(parts, top)
	for _, sx in ipairs({ -1, 1 }) do
		local leg = Core.MakePart(Vector3.new(0.8, 3.0, 4.0), cf * CFrame.new(sx * 3.8, 1.5, 0), {
			Name = "TableLeg", Material = Enum.Material.Wood, Color = Palette.WoodDark,
		})
		Core.MarkDecorative(leg, false); table.insert(parts, leg)
	end
	local p1 = Core.MakePart(Vector3.new(1.8, 1.8, 1.8), cf * CFrame.new(-2.2, 4.5, 0.2) * CFrame.Angles(math.rad(45), math.rad(25), 0), {
		Name = "ClayStudyPrism", Material = Enum.Material.Limestone, Color = Palette.ClayWhite,
	})
	local p2 = Core.MakePart(Vector3.new(1.4, 2.2, 1.4), cf * CFrame.new(0.6, 4.6, -0.3) * CFrame.Angles(0, math.rad(18), 0), {
		Name = "ClayStudyBlock", Material = Enum.Material.Limestone, Color = Palette.ClayShade,
	})
	local pouch = Core.MakePart(Vector3.new(1.8, 1.4, 1.4), cf * CFrame.new(2.8, 4.2, 0.4), {
		Name = "ClaySupplyBag", Material = Enum.Material.Fabric, Color = Palette.ClayMound,
	})
	for _, p in ipairs({ p1, p2, pouch }) do Core.MarkDecorative(p, false); table.insert(parts, p) end
	return Core.FinalizeModel("SculptorClayTable", parts, cf)
end

function DeidaraProps.CanyonRockBridgeArch(cf: CFrame, span: number, height: number): Model
	local parts: { Instance } = {}
	for _, side in ipairs({ -1, 1 }) do
		local pier = Core.MakePart(Vector3.new(14, height, 12), cf * CFrame.new(side * span * 0.5, height * 0.5, 0), {
			Name = "ArchRockPier", Material = Enum.Material.Sandstone, Color = Palette.MesaDark,
		})
		Core.MarkDecorative(pier, false); table.insert(parts, pier)
	end
	local deck = Core.MakePart(Vector3.new(span + 18, 7.5, 11.2), cf * CFrame.new(0, height + 2.5, 0), {
		Name = "ArchRockSpan", Material = Enum.Material.Sandstone, Color = Palette.MesaMid,
	})
	local top = Core.MakePart(Vector3.new(span + 10, 3.2, 9.6), cf * CFrame.new(0, height + 7.2, 0), {
		Name = "ArchRockCrest", Material = Enum.Material.Sandstone, Color = Palette.MesaLight,
	})
	Core.MarkDecorative(deck, false); Core.MarkDecorative(top, false)
	table.insert(parts, deck); table.insert(parts, top)
	return Core.FinalizeModel("CanyonRockBridgeArch", parts, cf)
end

function DeidaraProps.ScorchedWarningPost(cf: CFrame, phase: number?): Model
	local parts: { Instance } = {}
	local post = Core.MakePart(Vector3.new(0.85, 8.8, 0.85), cf * CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, math.rad(-8)), {
		Name = "WarningPost", Material = Enum.Material.Wood, Color = Palette.WoodDark,
	})
	local bar = Core.MakePart(Vector3.new(4.2, 0.7, 0.5), cf * CFrame.new(1.1, 7.6, 0.2) * CFrame.Angles(0, 0, math.rad(12)), {
		Name = "WarningCrossbar", Material = Enum.Material.Wood, Color = Palette.WoodMid,
	})
	local flag = Core.MakePart(Vector3.new(0.22, 3.4, 1.5), cf * CFrame.new(2.5, 5.8, 0.2), {
		Name = "WarningRibbon", Material = Enum.Material.Fabric, Color = Palette.SealSealed,
	})
	Core.MarkDecorative(post, false); Core.MarkDecorative(bar, false); Core.MarkDecorative(flag, false)
	Core.TagSway(flag, "Z", 9.0, 2.3, phase or 0, 1.7)
	table.insert(parts, post); table.insert(parts, bar); table.insert(parts, flag)
	return Core.FinalizeModel("ScorchedWarningPost", parts, cf)
end

function DeidaraProps.DesertAgaveCluster(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	for i = 1, 6 do
		local ang = math.rad((i - 1) * 60)
		local blade = Core.MakePart(Vector3.new(0.95 * s, 0.35 * s, 4.0 * s), cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 1.4 * s, -1.5 * s) * CFrame.Angles(math.rad(-32), 0, 0), {
			Name = "AgaveBlade_" .. tostring(i), Material = Enum.Material.Grass, Color = Palette.ScrubGrass,
		})
		Core.MarkDecorative(blade, false); table.insert(parts, blade)
	end
	local model = Core.FinalizeModel("DesertAgaveCluster", parts, cf)
	Core.TagSway(model, "Z", 2.8, 1.4, cf.Position.X * 0.1, 0)
	return model
end

function DeidaraProps.SmolderingDebrisPile(cf: CFrame, phase: number?): Model
	local parts: { Instance } = {}
	for i, cfg in ipairs({ { 0, 0.9, 0, 3.6, 1.8, 3.2 }, { -1.8, 0.6, 1.1, 2.4, 1.2, 2.2 }, { 1.7, 0.7, -0.9, 2.6, 1.4, 2.0 } }) do
		local r = Core.MakePart(Vector3.new(cfg[4], cfg[5], cfg[6]), cf * CFrame.new(cfg[1], cfg[2], cfg[3]) * CFrame.Angles(0, math.rad(i * 34), 0), {
			Name = "ScorchedRock_" .. tostring(i), Material = Enum.Material.Rock, Color = Palette.CraterScorch,
		})
		Core.MarkDecorative(r, false); table.insert(parts, r)
	end
	local ember = Core.MakePart(Vector3.new(2.0, 0.22, 1.6), cf * CFrame.new(0, 0.42, 0), {
		Name = "SmolderingEmber", Material = Enum.Material.Neon, Color = Palette.BlastOrange, Transparency = 0.35,
	})
	Core.MarkDecorative(ember, false)
	Core.TagPulse(ember, 0.22, 0.68, 2.1, phase or 0)
	table.insert(parts, ember)
	return Core.FinalizeModel("SmolderingDebrisPile", parts, cf)
end

function DeidaraProps.AbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions): Model
	local mapped = table.clone(opts)
	if opts.Style == "BossDeidara" then mapped.Style = "Boss" end
	return Core.BuildAbilityDoorGate(cf, mapped, DOOR_THEME)
end

function DeidaraProps.EventPlaceholderPad(cf: CFrame, eventKind: DeidaraLayout.EventKind, title: string, desc: string): Model
	return Core.BuildEventPlaceholderPad(cf, eventKind, title, desc, Palette.StoneDark, Palette.EventGold, Color3.fromRGB(36, 26, 20))
end

-- Portal nativo con alas geométricas de arcilla blanca hacia Hidan y Kakuzu (DEIDARA3.jpg)
function DeidaraProps.HidanKakuzuExitPortal(cf: CFrame, opts: PortalOptions?): Model
	return Core.BuildNativeRunicPortal(cf, opts, {
		Name = "HidanKakuzuExitPortal",
		TargetStage = "HidanKakuzu",
		PromptName = "HidanKakuzuPortalPrompt",
		TriggerName = "HidanKakuzuPortalTrigger",
		BaseLowerColor = Palette.MesaDark,
		BaseUpperColor = Palette.StoneDark,
		ArchColor = Palette.StoneWall,
		ArchDarkColor = Palette.MesaMid,
		RuneColor = Palette.PortalTeal,
		PortalActiveColor = Palette.PortalTeal,
		PortalCoreLight = Palette.ClayWhite,
		PortalSecondary = Palette.PortalViolet,
		PortalDormant = Palette.PortalDormant,
		SealedLabel = "SELLADO — Derrota a Deidara",
		ActiveLabel = "PORTAL ACTIVO — Entra para avanzar",
		StoneMaterial = Enum.Material.Sandstone,
		DecorateFrame = function(parts: { Instance }, baseCf: CFrame, archH: number)
			for _, side in ipairs({ -1, 1 }) do
				for tier = 1, 3 do
					local w = 9.5 - tier * 1.6
					local wing = Core.MakeWedge(
						Vector3.new(1.5, 4.4, w),
						baseCf * CFrame.new(side * (archH * 0.44 + tier * 2.2), archH * 0.28 + tier * 5.2, 0.8)
							* CFrame.Angles(0, math.rad(side * 90), math.rad(side * (-18 - tier * 8))),
						{ Name = "ClayPortalWing_" .. tostring(tier), Material = Enum.Material.Limestone, Color = if tier % 2 == 0 then Palette.ClayShade else Palette.ClayWhite }
					)
					Core.MarkDecorative(wing, false)
					table.insert(parts, wing)
				end
			end
		end,
	})
end

return DeidaraProps
