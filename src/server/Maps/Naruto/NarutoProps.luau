--!strict
-- Librería compacta y 100% nativa (micro-vóxel) para Konoha bajo Asedio / Cráter de Pain.
-- Sin mallas de Blender (NarutoLandmarks) ni Hunyuan (NarutoPropMeshes).

local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local NarutoLayout = require(script.Parent:WaitForChild("NarutoLayout"))
local Palette = NarutoLayout.Palette

export type PortalOptions = Core.PortalOptions
export type AbilityDoorOptions = Core.AbilityDoorOptions

local NarutoProps = {}

local DOOR_THEME: Core.DoorTheme = {
	PillarColor = Palette.ToriiRed,
	BossPillarColor = Palette.BlackSteel,
	PlinthColor = Palette.StoneDark,
	LeafColor = Palette.Wood,
	BossLeafColor = Palette.BlackSteel,
	BarColor = Palette.RinneganViolet,
	SignBgColor = Color3.fromRGB(32, 24, 24),
	BoardColor = Palette.WoodDark,
	SealSealed = Palette.SealSealed,
	SealOpen = Palette.SealOpen,
	EventGold = Palette.EventGold,
	BossAccent = Palette.PortalEmerald,
	BossBadgeText = "☠ JEFE · PAIN",
	BadgeTextColor = Color3.fromRGB(246, 224, 212),
	SubTextColor = Color3.fromRGB(252, 244, 236),
	DestTextColor = Color3.fromRGB(224, 208, 198),
	PillarMaterial = Enum.Material.Wood,
	PlinthMaterial = Enum.Material.Slate,
	LeafMaterial = Enum.Material.Wood,
}

function NarutoProps.KonohaFloorSlab(cf: CFrame, width: number, length: number, isCrater: boolean?): Model
	local slab = Core.MakePart(Vector3.new(width, 0.52, length), cf, {
		Name = "Slab", Material = if isCrater then Enum.Material.Slate else Enum.Material.Cobblestone,
		Color = if isCrater then Palette.ConcreteCrater else Palette.Dirt,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	})
	return Core.FinalizeModel("KonohaFloorSlab", { slab }, cf)
end

-- Acantilado escalonado rojizo de fondo (sin rostros detallados / sin Blender)
function NarutoProps.KonohaCliffBackdrop(cf: CFrame, width: number, height: number): Model
	local parts: { Instance } = {}
	for i = 1, 5 do
		local w = width * (1.0 - (i - 1) * 0.14)
		local h = height * (0.28 + (i % 2) * 0.06)
		local yOff = (i - 1) * (height * 0.16) + h * 0.5
		local xOff = ((i % 3) - 1) * (width * 0.06)
		local block = Core.MakePart(Vector3.new(w, h, 34 - i * 4), cf * CFrame.new(xOff, yOff, (i - 1) * 3.5), {
			Name = "CliffTier_" .. tostring(i), Material = Enum.Material.Sandstone,
			Color = if i % 2 == 0 then Palette.CliffRed else Palette.CliffDark,
		})
		Core.MarkDecorative(block, false)
		table.insert(parts, block)
	end
	local crown = Core.MakePart(Vector3.new(width * 0.62, 5.5, 22), cf * CFrame.new(0, height * 0.90, 14), {
		Name = "CliffGrassCrown", Material = Enum.Material.Grass, Color = Palette.GrassDark,
	})
	Core.MarkDecorative(crown, false)
	table.insert(parts, crown)
	return Core.FinalizeModel("KonohaCliffBackdrop", parts, cf)
end

function NarutoProps.KonohaMainGate(cf: CFrame, width: number, height: number): Model
	local parts: { Instance } = {}
	local half = width * 0.5
	for _, s in ipairs({ -1, 1 }) do
		table.insert(parts, Core.MakePart(Vector3.new(5.5, height, 6.2), cf * CFrame.new(s * half, height * 0.5, 0), {
			Name = "GatePier", Material = Enum.Material.Wood, Color = Palette.WoodDark,
		}))
		local band = Core.MakePart(Vector3.new(6.1, 2.2, 6.8), cf * CFrame.new(s * half, 1.1, 0), {
			Name = "PierBase", Material = Enum.Material.Slate, Color = Palette.StoneDark,
		})
		Core.MarkDecorative(band, false); table.insert(parts, band)
	end
	for _, spec in ipairs({
		{ "GateLintel", Vector3.new(width + 12, 3.2, 7.6), CFrame.new(0, height + 1.2, 0), Enum.Material.Wood, Palette.Wood },
		{ "GateGreenRoof", Vector3.new(width + 16, 2.2, 9.6), CFrame.new(0, height + 3.6, 0), Enum.Material.Slate, Palette.GreenTile },
		{ "GateRidge", Vector3.new(width + 13, 1.2, 2.2), CFrame.new(0, height + 5.1, 0), Enum.Material.Slate, Palette.GreenTileDark },
		{ "GateCrest", Vector3.new(6.2, 3.4, 0.8), CFrame.new(0, height + 1.0, 3.9), Enum.Material.Wood, Palette.HokageRed },
	}) do
		local p = Core.MakePart(spec[2], cf * spec[3], { Name = spec[1], Material = spec[4], Color = spec[5] })
		Core.MarkDecorative(p, false); table.insert(parts, p)
	end
	return Core.FinalizeModel("KonohaMainGate", parts, cf)
end

function NarutoProps.KonohaHouse(cf: CFrame, width: number, height: number, roofColor: Color3?): Model
	local parts: { Instance } = {}
	table.insert(parts, Core.MakePart(Vector3.new(width, height, 12), cf * CFrame.new(0, height * 0.5, 0), {
		Name = "HouseBody", Material = Enum.Material.Plaster, Color = Palette.HouseWall,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = true,
	}))
	local roof = Core.MakePart(Vector3.new(width + 2.4, 3.2, 14.2), cf * CFrame.new(0, height + 1.4, 0), {
		Name = "HouseRoof", Material = Enum.Material.Slate, Color = roofColor or Palette.RoofRed,
	})
	Core.MarkDecorative(roof, false); table.insert(parts, roof)
	local winCount = math.max(1, math.floor(width / 8))
	for i = 1, winCount do
		local lx = -width * 0.35 + (i - 1) * (if winCount > 1 then (width * 0.7 / (winCount - 1)) else 0)
		local win = Core.MakePart(Vector3.new(2.8, 3.2, 0.4), cf * CFrame.new(lx, height * 0.62, 6.1), {
			Name = "Win_" .. tostring(i), Material = Enum.Material.Glass, Color = Palette.WindowGlass,
		})
		Core.MarkDecorative(win, false); table.insert(parts, win)
	end
	return Core.FinalizeModel("KonohaHouse", parts, cf)
end

function NarutoProps.Watchtower(cf: CFrame, height: number): Model
	local parts: { Instance } = {}
	table.insert(parts, Core.MakePart(Vector3.new(7.2, height * 0.68, 7.2), cf * CFrame.new(0, height * 0.34, 0), {
		Name = "TowerShaft", Material = Enum.Material.Wood, Color = Palette.WoodDark,
	}))
	local deck = Core.MakePart(Vector3.new(10.8, 1.4, 10.8), cf * CFrame.new(0, height * 0.70, 0), {
		Name = "TowerDeck", Material = Enum.Material.Wood, Color = Palette.Wood,
	})
	local roof = Core.MakePart(Vector3.new(12.2, 2.2, 12.2), cf * CFrame.new(0, height + 0.6, 0), {
		Name = "TowerRoof", Material = Enum.Material.Slate, Color = Palette.GreenTile,
	})
	Core.MarkDecorative(deck, false); Core.MarkDecorative(roof, false)
	table.insert(parts, deck); table.insert(parts, roof)
	for _, s in ipairs({ -1, 1 }) do
		local post = Core.MakePart(Vector3.new(0.9, height * 0.32, 0.9), cf * CFrame.new(s * 4.4, height * 0.85, s * 4.4), {
			Name = "CornerPost", Material = Enum.Material.Wood, Color = Palette.WoodLight,
		})
		Core.MarkDecorative(post, false); table.insert(parts, post)
	end
	return Core.FinalizeModel("Watchtower", parts, cf)
end

function NarutoProps.StonePlazaCircle(cf: CFrame, radius: number): Model
	local outer = Core.MakePart(Vector3.new(0.16, radius * 2, radius * 2), cf * CFrame.new(0, 0.34, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PlazaOuter", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Cobblestone, Color = Palette.StoneLight,
	})
	local inner = Core.MakePart(Vector3.new(0.16, radius * 1.15, radius * 1.15), cf * CFrame.new(0, 0.50, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PlazaInner", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = Palette.HokageRed,
	})
	Core.MarkDecorative(outer, false); Core.MarkDecorative(inner, false)
	return Core.FinalizeModel("StonePlazaCircle", { outer, inner }, cf)
end

function NarutoProps.RuinedStoneWall(cf: CFrame, length: number, height: number): Model
	local body = Core.MakePart(Vector3.new(length, height, 3.0), cf * CFrame.new(0, height * 0.5, 0), {
		Name = "Wall", Material = Enum.Material.Concrete, Color = Palette.StoneMid,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = true,
	})
	local step = Core.MakePart(Vector3.new(length * 0.45, height * 0.55, 3.2), cf * CFrame.new(length * 0.25, height * 0.275, 0.2), {
		Name = "WallStep", Material = Enum.Material.Slate, Color = Palette.StoneDark,
	})
	Core.MarkDecorative(step, false)
	return Core.FinalizeModel("RuinedStoneWall", { body, step }, cf)
end

function NarutoProps.ConcreteSkeleton(cf: CFrame, width: number, height: number): Model
	local parts: { Instance } = {}
	for _, s in ipairs({ -1, 1 }) do
		table.insert(parts, Core.MakePart(Vector3.new(2.2, height, 2.2), cf * CFrame.new(s * width * 0.42, height * 0.5, 0), {
			Name = "Col", Material = Enum.Material.Concrete, Color = Palette.Concrete,
		}))
	end
	local beam = Core.MakePart(Vector3.new(width * 0.96, 1.8, 2.4), cf * CFrame.new(0, height * 0.85, 0), {
		Name = "Beam", Material = Enum.Material.Concrete, Color = Palette.ConcreteCrater,
	})
	Core.MarkDecorative(beam, false); table.insert(parts, beam)
	return Core.FinalizeModel("ConcreteSkeleton", parts, cf)
end

function NarutoProps.RustedTank(cf: CFrame): Model
	local drum = Core.MakePart(Vector3.new(10, 5.2, 5.2), cf * CFrame.new(0, 2.6, 0), {
		Name = "TankDrum", Shape = Enum.PartType.Cylinder, Material = Enum.Material.CorrodedMetal, Color = Palette.RustedMetal,
	})
	return Core.FinalizeModel("RustedTank", { drum }, cf)
end

function NarutoProps.SteelRodCluster(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	for i, cfg in ipairs({ { 0, 0, 0, 10 }, { -1.8, 1.4, 12, 7.5 }, { 1.8, -1.2, -14, 8.2 } }) do
		table.insert(parts, Core.MakePart(Vector3.new(0.95 * s, cfg[4] * s, 0.95 * s), cf * CFrame.new(cfg[1] * s, cfg[4] * 0.45 * s, cfg[2] * s) * CFrame.Angles(math.rad(cfg[3]), 0, math.rad(cfg[3] * 0.5)), {
			Name = "Rod_" .. tostring(i), Material = Enum.Material.Metal, Color = Palette.BlackSteel,
		}))
	end
	local core = Core.MakePart(Vector3.new(1.4 * s, 2.8 * s, 1.4 * s), cf * CFrame.new(0, 5.2 * s, 0), {
		Name = "RinneganCore", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Palette.RinneganViolet, Transparency = 0.25,
	})
	Core.MarkDecorative(core, false)
	Core.TagPulse(core, 0.16, 0.58, 2.4, 0.4)
	table.insert(parts, core)
	return Core.FinalizeModel("SteelRodCluster", parts, cf)
end

function NarutoProps.FloatingCraterDebris(cf: CFrame, size: number, phase: number): Model
	local rock = Core.MakePart(Vector3.new(size, size * 0.72, size * 0.85), cf * CFrame.Angles(math.rad(14), math.rad(28), math.rad(8)), {
		Name = "Debris", Material = Enum.Material.Slate, Color = Palette.ConcreteCrater,
	})
	Core.MarkDecorative(rock, false)
	Core.TagFloat(rock, 1.8, 0.9, 0.22, phase)
	return Core.FinalizeModel("FloatingCraterDebris", { rock }, cf)
end

function NarutoProps.KonohaBanner(cf: CFrame, height: number, phase: number?): Model
	return Core.BuildBannerPole(cf, height, Palette.WoodDark, Palette.HokageRed, Palette.StoneDark, phase)
end

function NarutoProps.StoneLantern(cf: CFrame, allowLight: boolean?): Model
	return Core.BuildStoneLanternToro(cf, 0.95, Palette.StoneMid, Palette.StoneDark, Palette.LanternGlow, allowLight)
end

function NarutoProps.EventPlaceholderPad(cf: CFrame, eventKind: NarutoLayout.EventKind, title: string, desc: string): Model
	return Core.BuildEventPlaceholderPad(cf, eventKind, title, desc, Palette.StoneDark, Palette.EventGold, Color3.fromRGB(32, 24, 24))
end

function NarutoProps.ClosedBayWall(cf: CFrame, width: number): Model
	local w = Core.MakePart(Vector3.new(width + 2, 10, 3.2), cf * CFrame.new(0, 5.0, 0), {
		Name = "KonohaBarrier", Material = Enum.Material.Concrete, Color = Palette.StoneDark,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	return Core.FinalizeModel("ClosedBayWall", { w }, cf)
end

function NarutoProps.ConnectingStreetPath(cf: CFrame, width: number, length: number, accentColor: Color3?): Model
	local parts: { Instance } = {}
	table.insert(parts, Core.MakePart(Vector3.new(width, 1.4, length), cf * CFrame.new(0, -0.48, -1.6 - length * 0.5), {
		Name = "PathSlab", Material = Enum.Material.Cobblestone, Color = Palette.DirtDark,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	}))
	local glow = Core.MakePart(Vector3.new(width * 0.24, 0.14, length * 0.85), cf * CFrame.new(0, 0.34, -1.6 - length * 0.5), {
		Name = "PathCenter", Material = Enum.Material.Neon, Color = accentColor or Palette.SealOpen, Transparency = 0.55,
	})
	Core.MarkDecorative(glow, false); table.insert(parts, glow)
	return Core.FinalizeModel("ConnectingStreetPath", parts, cf)
end

-- Adornos narrativos no-trampa para Konoha Asediada y el Cráter de Pain (0 PointLight extra)
function NarutoProps.KonohaShopStall(cf: CFrame): Model
	local parts: { Instance } = {}
	local counter = Core.MakePart(Vector3.new(10.4, 3.2, 4.4), cf * CFrame.new(0, 1.6, 0), {
		Name = "StallCounter", Material = Enum.Material.Wood, Color = Palette.Wood,
	})
	local roof = Core.MakePart(Vector3.new(12.2, 1.6, 6.2), cf * CFrame.new(0, 8.2, 0), {
		Name = "StallRoof", Material = Enum.Material.Slate, Color = Palette.GreenTile,
	})
	Core.MarkDecorative(counter, false); Core.MarkDecorative(roof, false)
	table.insert(parts, counter); table.insert(parts, roof)
	for _, s in ipairs({ -1, 1 }) do
		local post = Core.MakePart(Vector3.new(0.8, 7.8, 0.8), cf * CFrame.new(s * 5.0, 3.9, 1.8), {
			Name = "StallPost", Material = Enum.Material.Wood, Color = Palette.WoodDark,
		})
		Core.MarkDecorative(post, false); table.insert(parts, post)
	end
	for i = -1, 1 do
		local curtain = Core.MakePart(Vector3.new(2.8, 2.2, 0.16), cf * CFrame.new(i * 3.1, 6.4, 2.4), {
			Name = "NorenCurtain_" .. tostring(i + 2), Material = Enum.Material.Fabric,
			Color = if i == 0 then Palette.HouseWall else Palette.HokageRed,
		})
		Core.MarkDecorative(curtain, false)
		Core.TagSway(curtain, "X", 6.5, 1.9, i * 0.6, 1.1)
		table.insert(parts, curtain)
	end
	return Core.FinalizeModel("KonohaShopStall", parts, cf)
end

function NarutoProps.BrokenUtilityPole(cf: CFrame): Model
	local parts: { Instance } = {}
	local pole = Core.MakePart(Vector3.new(1.0, 22, 1.0), cf * CFrame.new(0, 10.6, 0) * CFrame.Angles(math.rad(10), 0, math.rad(-14)), {
		Name = "UtilityPole", Material = Enum.Material.Wood, Color = Palette.WoodDark,
	})
	local arm = Core.MakePart(Vector3.new(8.2, 0.7, 0.7), cf * CFrame.new(2.0, 18.8, 1.4) * CFrame.Angles(math.rad(10), 0, math.rad(-14)), {
		Name = "UtilityCrossbar", Material = Enum.Material.Metal, Color = Palette.BlackSteel,
	})
	Core.MarkDecorative(pole, false); Core.MarkDecorative(arm, false)
	table.insert(parts, pole); table.insert(parts, arm)
	return Core.FinalizeModel("BrokenUtilityPole", parts, cf)
end

function NarutoProps.KonohaMemorialStone(cf: CFrame): Model
	local parts: { Instance } = {}
	local step = Core.MakePart(Vector3.new(8.2, 1.4, 5.2), cf * CFrame.new(0, 0.7, 0), {
		Name = "MemorialStep", Material = Enum.Material.Slate, Color = Palette.StoneDark,
	})
	local stone = Core.MakePart(Vector3.new(5.4, 8.6, 2.2), cf * CFrame.new(0, 5.5, 0), {
		Name = "MemorialSlab", Material = Enum.Material.Cobblestone, Color = Palette.StoneLight,
	})
	local emblem = Core.MakePart(Vector3.new(2.4, 2.4, 0.3), cf * CFrame.new(0, 7.2, 1.2), {
		Name = "MemorialCrest", Material = Enum.Material.Wood, Color = Palette.HokageRed,
	})
	for _, p in ipairs({ step, stone, emblem }) do Core.MarkDecorative(p, false); table.insert(parts, p) end
	table.insert(parts, Core.BuildBannerPole(cf * CFrame.new(5.2, 0, 0), 12, Palette.WoodDark, Palette.GreenTile, Palette.StoneDark, 0.5))
	return Core.FinalizeModel("KonohaMemorialStone", parts, cf)
end

function NarutoProps.ShatteredRoofTilePile(cf: CFrame): Model
	local parts: { Instance } = {}
	for i, cfg in ipairs({
		{ 0, 0.6, 0, 4.4, 1.2, 3.6, Palette.GreenTile },
		{ -2.2, 0.45, 1.2, 3.2, 0.9, 2.8, Palette.RoofRed },
		{ 2.0, 0.5, -1.0, 3.0, 1.0, 2.6, Palette.Concrete },
	}) do
		local p = Core.MakePart(Vector3.new(cfg[4], cfg[5], cfg[6]), cf * CFrame.new(cfg[1], cfg[2], cfg[3]) * CFrame.Angles(math.rad(i * 6), math.rad(i * 38), 0), {
			Name = "TileRubble_" .. tostring(i), Material = Enum.Material.Slate, Color = cfg[7],
		})
		Core.MarkDecorative(p, false); table.insert(parts, p)
	end
	return Core.FinalizeModel("ShatteredRoofTilePile", parts, cf)
end

function NarutoProps.RinneganSkyHalo(cf: CFrame, radius: number): Model
	local parts: { Instance } = {}
	for i = 1, 3 do
		local r = radius * (0.45 + i * 0.25)
		local ring = Core.MakePart(Vector3.new(0.6, r * 2, r * 2), cf * CFrame.new(0, i * 0.88, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "RinneganRing_" .. tostring(i), Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon,
			Color = Palette.RinneganViolet, Transparency = 0.89 + i * 0.025,
		})
		Core.MarkDecorative(ring, false)
		Core.TagSpin(ring, "Y", if i % 2 == 0 then 0.16 else -0.14, i * 0.9)
		table.insert(parts, ring)
	end
	return Core.FinalizeModel("RinneganSkyHalo", parts, cf)
end

function NarutoProps.AbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions): Model
	local mapped = table.clone(opts)
	if opts.Style == "BossPain" then mapped.Style = "Boss" end
	return Core.BuildAbilityDoorGate(cf, mapped, DOOR_THEME)
end

function NarutoProps.KabutoExitPortal(cf: CFrame, opts: PortalOptions?): Model
	return Core.BuildNativeRunicPortal(cf, opts, {
		Name = "KabutoExitPortal",
		TargetStage = "Kabuto",
		PromptName = "KabutoPortalPrompt",
		TriggerName = "KabutoPortalTrigger",
		BaseLowerColor = Palette.StoneDark,
		BaseUpperColor = Palette.Concrete,
		ArchColor = Palette.StoneMid,
		ArchDarkColor = Palette.StoneDark,
		RuneColor = Palette.RinneganViolet,
		PortalActiveColor = Palette.PortalEmerald,
		PortalCoreLight = Color3.fromRGB(220, 255, 246),
		PortalSecondary = Palette.PortalDeep,
		PortalDormant = Palette.PortalDormant,
		SealedLabel = "SELLADO — Derrota a Pain",
		ActiveLabel = "PORTAL ACTIVO — Entra para avanzar",
		StoneMaterial = Enum.Material.Slate,
		DecorateFrame = function(parts: { Instance }, baseCf: CFrame, archH: number)
			for _, s in ipairs({ -1, 1 }) do
				local rod = Core.MakePart(Vector3.new(1.8, archH * 0.85, 1.8), baseCf * CFrame.new(s * (archH * 0.56), archH * 0.44, 0) * CFrame.Angles(0, 0, math.rad(-s * 14)), {
					Name = "RinneganFrameRod", Material = Enum.Material.Metal, Color = Palette.BlackSteel,
				})
				Core.MarkDecorative(rod, false); table.insert(parts, rod)
			end
		end,
	})
end

return NarutoProps
