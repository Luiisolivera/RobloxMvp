--!strict
-- Props 100% nativos (micro-vóxel) para el Campo de Guerra / Cráter de Madara.
-- Corrige el enterramiento de ChakraFissure: MadaraCraterFloor top = +0.20, ChakraFissure top = +0.38 (>= 0.18 studs encima).
-- SuspendedMeteor usa AmbientFloat y NO desperdicia PointLight en el cielo.

local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local MadaraLayout = require(script.Parent:WaitForChild("MadaraLayout"))
local Palette = MadaraLayout.Palette

export type PortalOptions = Core.PortalOptions
export type AbilityDoorOptions = Core.AbilityDoorOptions

local MadaraProps = {}

local DOOR_THEME: Core.DoorTheme = {
	PillarColor = Palette.CraterRock,
	BossPillarColor = Palette.RockDark,
	PlinthColor = Palette.AshMid,
	LeafColor = Palette.ScorchedGround,
	BossLeafColor = Palette.RockDark,
	BarColor = Palette.MagmaCrimson,
	SignBgColor = Color3.fromRGB(36, 18, 18),
	BoardColor = Palette.RootDark,
	SealSealed = Palette.SealSealed,
	SealOpen = Palette.SealOpen,
	EventGold = Palette.EventGold,
	BossAccent = Palette.PortalGold,
	BossBadgeText = "☠ JEFE FINAL · MADARA",
	BadgeTextColor = Color3.fromRGB(255, 224, 198),
	SubTextColor = Color3.fromRGB(255, 240, 228),
	DestTextColor = Color3.fromRGB(232, 198, 180),
	PillarMaterial = Enum.Material.Basalt,
	PlinthMaterial = Enum.Material.Rock,
	LeafMaterial = Enum.Material.Slate,
}

-- Suelo calcinado (top = +0.20) para que las fisuras queden claramente encima (top = +0.38)
function MadaraProps.WarFloorSlab(cf: CFrame, width: number, length: number): Model
	local slab = Core.MakePart(Vector3.new(width, 0.40, length), cf, {
		Name = "WarFloorSlab", Material = Enum.Material.Slate, Color = Palette.ScorchedGround,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	})
	return Core.FinalizeModel("WarFloorSlab", { slab }, cf)
end

-- Fisura de chakra/magma elevada sobre el suelo (top = +0.38, >= 0.18 studs sobre el suelo +0.20)
function MadaraProps.ChakraFissure(cf: CFrame, length: number, width: number?, phase: number?): Model
	local w = width or 2.2
	local parts: { Instance } = {}
	local crust = Core.MakePart(Vector3.new(w + 1.4, 0.14, length + 1.2), cf * CFrame.new(0, 0.27, 0), {
		Name = "FissureCrust", Material = Enum.Material.Basalt, Color = Palette.RockDark,
	})
	local core = Core.MakePart(Vector3.new(w, 0.12, length), cf * CFrame.new(0, 0.34, 0), {
		Name = "FissureMagma", Material = Enum.Material.Neon, Color = Palette.MagmaCrimson, Transparency = 0.22,
	})
	Core.MarkDecorative(crust, false)
	Core.MarkDecorative(core, false)
	Core.TagPulse(core, 0.16, 0.50, 2.0, phase or 0)
	table.insert(parts, crust)
	table.insert(parts, core)
	return Core.FinalizeModel("ChakraFissure", parts, cf)
end

-- Meteoro suspendido en el cielo (AmbientFloat, SIN PointLight para ahorrar rendimiento)
function MadaraProps.SuspendedMeteor(cf: CFrame, size: number, phase: number): Model
	local parts: { Instance } = {}
	local rock = Core.MakePart(Vector3.new(size, size * 0.86, size * 0.92), cf * CFrame.Angles(math.rad(18), math.rad(34), math.rad(12)), {
		Name = "MeteorCore", Material = Enum.Material.Rock, Color = Palette.MeteorRock,
	})
	local vein = Core.MakePart(Vector3.new(size * 1.04, size * 0.18, size * 0.98), cf * CFrame.Angles(math.rad(18), math.rad(34), math.rad(12)), {
		Name = "MeteorGlowVein", Material = Enum.Material.Neon, Color = Palette.MagmaOrange, Transparency = 0.35,
	})
	Core.MarkDecorative(rock, false)
	Core.MarkDecorative(vein, false)
	Core.TagFloat(rock, 2.6, 0.48, 0.14, phase)
	Core.TagFloat(vein, 2.6, 0.48, 0.14, phase)
	table.insert(parts, rock)
	table.insert(parts, vein)
	return Core.FinalizeModel("SuspendedMeteor", parts, cf)
end

-- Luna de sangre con halo giratorio (AmbientSpin)
function MadaraProps.BloodMoonSphere(cf: CFrame, radius: number): Model
	local parts: { Instance } = {}
	local moon = Core.MakePart(Vector3.new(radius * 2, radius * 2, radius * 2), cf, {
		Name = "BloodMoonCore", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Palette.BloodMoon, Transparency = 0.08,
	})
	local halo = Core.MakePart(Vector3.new(0.8, radius * 2.75, radius * 2.75), cf * CFrame.Angles(0, math.rad(90), 0), {
		Name = "BloodMoonHalo", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Palette.BloodHalo, Transparency = 0.65,
	})
	Core.MarkDecorative(moon, false)
	Core.MarkDecorative(halo, false)
	Core.TagSpin(halo, "Z", 0.32, 0)
	table.insert(parts, moon)
	table.insert(parts, halo)
	return Core.FinalizeModel("BloodMoonSphere", parts, cf)
end

-- Espada clavada en tierra
function MadaraProps.PlantedBlade(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local blade = Core.MakePart(Vector3.new(0.8 * s, 9.2 * s, 0.32 * s), cf * CFrame.new(0, 4.2 * s, 0) * CFrame.Angles(math.rad(12), 0, math.rad(-8)), {
		Name = "Blade", Material = Enum.Material.Metal, Color = Palette.BladeSteel,
	})
	local guard = Core.MakePart(Vector3.new(2.8 * s, 0.55 * s, 0.7 * s), cf * CFrame.new(0.4 * s, 6.4 * s, 0.4 * s) * CFrame.Angles(math.rad(12), 0, math.rad(-8)), {
		Name = "Guard", Material = Enum.Material.Metal, Color = Palette.RockDark,
	})
	Core.MarkDecorative(blade, false)
	Core.MarkDecorative(guard, false)
	table.insert(parts, blade)
	table.insert(parts, guard)
	return Core.FinalizeModel("PlantedBlade", parts, cf)
end

function MadaraProps.WarBanner(cf: CFrame, height: number, phase: number?): Model
	return Core.BuildBannerPole(cf, height, Palette.RootDark, Palette.BannerRed, Palette.CraterRock, phase)
end

-- Raíces del Árbol Divino (Shinju)
function MadaraProps.GodTreeRoots(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	for i = 1, 3 do
		local ang = math.rad((i - 2) * 32)
		local seg = Core.MakePart(Vector3.new(3.6 * s, 14 * s, 3.6 * s), cf * CFrame.new(math.sin(ang) * 4.5 * s, 6.0 * s, (i - 2) * 2.2 * s) * CFrame.Angles(math.rad(14), ang, math.rad(-18 * (i - 2))), {
			Name = "GodRoot_" .. tostring(i), Material = Enum.Material.Wood, Color = if i % 2 == 0 then Palette.RootWood else Palette.RootDark,
		})
		Core.MarkDecorative(seg, i == 2)
		table.insert(parts, seg)
	end
	return Core.FinalizeModel("GodTreeRoots", parts, cf)
end

function MadaraProps.WarWallSegment(cf: CFrame, length: number): Model
	local w = Core.MakePart(Vector3.new(2.8, 6.2, length), cf * CFrame.new(0, 3.1, 0), {
		Name = "WarCraterWall", Material = Enum.Material.Basalt, Color = Palette.CraterRock,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	return Core.FinalizeModel("WarWallSegment", { w }, cf)
end

function MadaraProps.StoneLantern(cf: CFrame, allowLight: boolean?): Model
	return Core.BuildStoneLanternToro(cf, 0.95, Palette.CraterRock, Palette.RockDark, Palette.MagmaOrange, allowLight)
end

function MadaraProps.ConnectingWarPath(cf: CFrame, width: number, length: number, accentColor: Color3?): Model
	local parts: { Instance } = {}
	local deck = Core.MakePart(Vector3.new(width, 1.4, length), cf * CFrame.new(0, -0.52, -1.6 - length * 0.5), {
		Name = "WarPathDeck", Material = Enum.Material.Slate, Color = Palette.AshMid,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	})
	local line = Core.MakePart(Vector3.new(width * 0.24, 0.14, length * 0.86), cf * CFrame.new(0, 0.26, -1.6 - length * 0.5), {
		Name = "WarPathGlow", Material = Enum.Material.Neon, Color = accentColor or Palette.MagmaOrange, Transparency = 0.5,
	})
	Core.MarkDecorative(line, false)
	table.insert(parts, deck)
	table.insert(parts, line)
	return Core.FinalizeModel("ConnectingWarPath", parts, cf)
end

function MadaraProps.ClosedBayWall(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	table.insert(parts, MadaraProps.WarWallSegment(cf * CFrame.Angles(0, math.rad(90), 0), math.max(4, width - 0.8)))
	table.insert(parts, Core.MakePart(Vector3.new(width + 4, 24, 3.5), cf * CFrame.new(0, 12, 0), {
		Name = "ClosedBayBlocker", Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false,
	}))
	return Core.FinalizeModel("ClosedBayWall", parts, cf)
end

-- Adornos narrativos no-trampa para el Campo de Guerra / Cráter de Madara (0 PointLight extra)
function MadaraProps.ShinobiAllianceBannerCluster(cf: CFrame, phase: number?): Model
	local parts: { Instance } = {}
	table.insert(parts, Core.BuildBannerPole(cf * CFrame.new(-1.8, 0, 0), 15, Palette.RootDark, Palette.BannerRed, Palette.CraterRock, phase or 0))
	table.insert(parts, Core.BuildBannerPole(cf * CFrame.new(1.8, 0, 0.8), 13, Palette.RootDark, Palette.PortalGold, Palette.CraterRock, (phase or 0) + 1.1))
	table.insert(parts, MadaraProps.PlantedBlade(cf * CFrame.new(0, 0, -1.6), 0.9))
	return Core.FinalizeModel("ShinobiAllianceBannerCluster", parts, cf)
end

function MadaraProps.ShatteredRockSpire(cf: CFrame, height: number, width: number): Model
	local parts: { Instance } = {}
	local base = Core.MakePart(Vector3.new(width, height * 0.55, width * 0.85), cf * CFrame.new(0, height * 0.275, 0) * CFrame.Angles(math.rad(6), math.rad(14), math.rad(-5)), {
		Name = "SpireBase", Material = Enum.Material.Basalt, Color = Palette.RockDark,
	})
	local tip = Core.MakeWedge(Vector3.new(width * 0.72, height * 0.52, width * 0.65), cf * CFrame.new(0.4, height * 0.76, 0) * CFrame.Angles(math.rad(6), math.rad(14), math.rad(-5)), {
		Name = "SpireTip", Material = Enum.Material.Rock, Color = Palette.CraterRock,
	})
	Core.MarkDecorative(base, false); Core.MarkDecorative(tip, false)
	table.insert(parts, base); table.insert(parts, tip)
	return Core.FinalizeModel("ShatteredRockSpire", parts, cf)
end

function MadaraProps.GodTreeRootArch(cf: CFrame, span: number, height: number): Model
	local parts: { Instance } = {}
	for _, s in ipairs({ -1, 1 }) do
		local leg = Core.MakePart(Vector3.new(5.4, height, 5.4), cf * CFrame.new(s * span * 0.48, height * 0.46, 0) * CFrame.Angles(0, 0, math.rad(-s * 18)), {
			Name = "RootArchLeg", Material = Enum.Material.Wood, Color = Palette.RootWood,
		})
		Core.MarkDecorative(leg, false); table.insert(parts, leg)
	end
	local spanBar = Core.MakePart(Vector3.new(span * 0.82, 4.8, 5.2), cf * CFrame.new(0, height * 0.90, 0), {
		Name = "RootArchTop", Material = Enum.Material.Wood, Color = Palette.RootDark,
	})
	local sap = Core.MakePart(Vector3.new(span * 0.62, 0.9, 5.5), cf * CFrame.new(0, height * 0.90, 0), {
		Name = "RootChakraSap", Material = Enum.Material.Neon, Color = Palette.MagmaCrimson, Transparency = 0.34,
	})
	Core.MarkDecorative(spanBar, false); Core.MarkDecorative(sap, false)
	Core.TagPulse(sap, 0.22, 0.62, 1.8, 0.4)
	table.insert(parts, spanBar); table.insert(parts, sap)
	return Core.FinalizeModel("GodTreeRootArch", parts, cf)
end

function MadaraProps.BrokenWarBarricade(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	local count = math.max(3, math.floor(width / 3))
	for i = 1, count do
		local lx = -width * 0.45 + (i - 1) * (width * 0.9 / (count - 1))
		local stake = Core.MakePart(Vector3.new(0.85, 5.6 + (i % 2) * 1.2, 0.85), cf * CFrame.new(lx, 2.2, 0) * CFrame.Angles(math.rad(-26), 0, math.rad((i % 3 - 1) * 10)), {
			Name = "WarStake_" .. tostring(i), Material = Enum.Material.Wood, Color = Palette.RootDark,
		})
		Core.MarkDecorative(stake, false); table.insert(parts, stake)
	end
	return Core.FinalizeModel("BrokenWarBarricade", parts, cf)
end

function MadaraProps.TsukuyomiSkyBeam(parent: Instance, topPos: Vector3, bottomPos: Vector3, phase: number?)
	Core.CreateLightShaftBeam(parent, topPos, bottomPos, 18, 42, Palette.BloodHalo, 0.88, phase or 0)
end

function MadaraProps.AbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions): Model
	local mapped = table.clone(opts)
	if opts.Style == "BossMadara" then mapped.Style = "Boss" end
	return Core.BuildAbilityDoorGate(cf, mapped, DOOR_THEME)
end

function MadaraProps.EventPlaceholderPad(cf: CFrame, eventKind: MadaraLayout.EventKind, title: string, desc: string): Model
	return Core.BuildEventPlaceholderPad(cf, eventKind, title, desc, Palette.RockDark, Palette.EventGold, Color3.fromRGB(36, 20, 18))
end

-- Portal final con 12 fragmentos dorados flotantes y vórtice cielo-oro
function MadaraProps.FinalArcExitPortal(cf: CFrame, opts: PortalOptions?): Model
	return Core.BuildNativeRunicPortal(cf, opts, {
		Name = "FinalArcExitPortal",
		TargetStage = "Victory",
		PromptName = "FinalArcPortalPrompt",
		TriggerName = "FinalArcPortalTrigger",
		BaseLowerColor = Palette.RockDark,
		BaseUpperColor = Palette.CraterRock,
		ArchColor = Palette.AshMid,
		ArchDarkColor = Palette.RockDark,
		RuneColor = Palette.PortalGold,
		PortalActiveColor = Palette.PortalGold,
		PortalCoreLight = Palette.PortalSky,
		PortalSecondary = Palette.PortalSky,
		PortalDormant = Palette.PortalDormant,
		SealedLabel = "SELLADO — Derrota a Madara",
		ActiveLabel = "PORTAL FINAL ACTIVO — Victoria",
		StoneMaterial = Enum.Material.Basalt,
		DecorateFrame = function(parts: { Instance }, baseCf: CFrame, archH: number)
			for i = 1, 12 do
				local ang = math.rad(12 + (i - 1) * 14)
				local r = archH * 0.64
				local frag = Core.MakePart(Vector3.new(2.2, 3.8, 1.8), baseCf * CFrame.new(math.cos(ang) * r, archH * 0.48 + math.sin(ang) * r * 0.85, 0.4) * CFrame.Angles(0, 0, ang), {
					Name = "GoldArchFrag_" .. tostring(i), Material = Enum.Material.Neon, Color = Palette.PortalGold, Transparency = 0.25,
				})
				Core.MarkDecorative(frag, false)
				Core.TagFloat(frag, 0.9, 1.0, 0.30, i * 0.5)
				table.insert(parts, frag)
			end
		end,
	})
end

return MadaraProps
