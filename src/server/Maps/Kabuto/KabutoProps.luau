--!strict
-- Props 100% nativos (micro-vóxel) para la Cueva Ryuchi (Kabuto).
-- Reemplaza SerpentStatue (250+ elipsoides) por RyuchiAqueductMonolith (~12 piezas + cascada Beam esmeralda).

local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local KabutoLayout = require(script.Parent:WaitForChild("KabutoLayout"))
local Palette = KabutoLayout.Palette

export type PortalOptions = Core.PortalOptions
export type AbilityDoorOptions = Core.AbilityDoorOptions

local KabutoProps = {}

local DOOR_THEME: Core.DoorTheme = {
	PillarColor = Palette.CavernLight,
	BossPillarColor = Palette.CavernDark,
	PlinthColor = Palette.CavernDark,
	LeafColor = Palette.JadeDeep,
	BossLeafColor = Palette.CavernDark,
	BarColor = Palette.JadeBright,
	SignBgColor = Color3.fromRGB(16, 28, 24),
	BoardColor = Palette.WoodDark,
	SealSealed = Palette.SealSealed,
	SealOpen = Palette.SealOpen,
	EventGold = Palette.EventGold,
	BossAccent = Palette.PortalViolet,
	BossBadgeText = "☠ JEFE · KABUTO",
	BadgeTextColor = Color3.fromRGB(214, 248, 232),
	SubTextColor = Color3.fromRGB(236, 252, 244),
	DestTextColor = Color3.fromRGB(186, 224, 208),
	PillarMaterial = Enum.Material.Slate,
	PlinthMaterial = Enum.Material.Basalt,
	LeafMaterial = Enum.Material.Basalt,
}

function KabutoProps.CavernFloorSlab(cf: CFrame, width: number, length: number): Model
	local slab = Core.MakePart(Vector3.new(width, 0.52, length), cf, {
		Name = "Slab", Material = Enum.Material.Slate, Color = Palette.SlateFloor,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	})
	return Core.FinalizeModel("CavernFloorSlab", { slab }, cf)
end

function KabutoProps.RyuchiAqueductMonolith(cf: CFrame, height: number, withWaterfall: boolean?): Model
	local parts: { Instance } = {}
	table.insert(parts, Core.MakePart(Vector3.new(12, 3.2, 8.5), cf * CFrame.new(0, 1.6, 0), {
		Name = "Plinth", Material = Enum.Material.Slate, Color = Palette.CavernDark,
	}))
	for _, s in ipairs({ -1, 1 }) do
		table.insert(parts, Core.MakePart(Vector3.new(3.2, height, 6.2), cf * CFrame.new(s * 3.8, height * 0.5 + 2.4, 0), {
			Name = "Pier", Material = Enum.Material.Basalt, Color = Palette.CavernMid,
		}))
		local trim = Core.MakePart(Vector3.new(0.8, height * 0.72, 6.5), cf * CFrame.new(s * 2.2, height * 0.52 + 2.0, 0), {
			Name = "JadeTrim", Material = Enum.Material.Neon, Color = Palette.JadeBright, Transparency = 0.35,
		})
		Core.MarkDecorative(trim, false)
		Core.TagPulse(trim, 0.25, 0.62, 1.9, s * 0.5)
		table.insert(parts, trim)
	end
	local lintel = Core.MakePart(Vector3.new(13.6, 2.8, 7.8), cf * CFrame.new(0, height + 2.8, 0), {
		Name = "Lintel", Material = Enum.Material.Slate, Color = Palette.CavernDark,
	})
	local crown = Core.MakePart(Vector3.new(9.2, 1.4, 5.2), cf * CFrame.new(0, height + 4.8, 0), {
		Name = "Crown", Material = Enum.Material.Slate, Color = Palette.CavernLight,
	})
	Core.MarkDecorative(lintel, false); Core.MarkDecorative(crown, false)
	table.insert(parts, lintel); table.insert(parts, crown)

	local model = Core.FinalizeModel("RyuchiAqueductMonolith", parts, cf)
	if withWaterfall then
		Core.CreateLightShaftBeam(model, (cf * CFrame.new(0, height + 1.4, 3.2)).Position, (cf * CFrame.new(0, 0.6, 3.2)).Position, 4.2, 5.4, Palette.JadeBright, 0.42, 0.75)
	end
	return model
end

function KabutoProps.GlowingPool(cf: CFrame, radius: number, allowLight: boolean?): Model
	local rim = Core.MakePart(Vector3.new(0.16, radius * 2.2, radius * 2.2), cf * CFrame.new(0, 0.34, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PoolRim", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = Palette.CavernDark,
	})
	local water = Core.MakePart(Vector3.new(0.16, radius * 1.85, radius * 1.85), cf * CFrame.new(0, 0.50, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PoolWater", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Color3.fromRGB(39, 132, 119), Transparency = 0.42,
	})
	Core.MarkDecorative(rim, false); Core.MarkDecorative(water, false)
	Core.TagPulse(water, 0.44, 0.64, 1.6, 0.3)
	if allowLight then
		local pl = Instance.new("PointLight")
		pl.Color = Palette.JadeBright; pl.Brightness = 1.6; pl.Range = 28; pl.Shadows = false; pl.Parent = water
	end
	return Core.FinalizeModel("GlowingPool", { rim, water }, cf)
end

function KabutoProps.JadeCrystalCluster(cf: CFrame, scale: number?, phase: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	for i, cfg in ipairs({ { 0, 0, 0, 9.5 }, { -1.9, 1.1, 14, 6.2 }, { 2.0, -1.0, -16, 7.0 } }) do
		local cr = Core.MakePart(Vector3.new(1.8 * s, cfg[4] * s, 1.8 * s), cf * CFrame.new(cfg[1] * s, cfg[4] * 0.44 * s, cfg[2] * s) * CFrame.Angles(math.rad(cfg[3]), math.rad(i * 22), math.rad(cfg[3] * 0.5)), {
			Name = "Crystal_" .. tostring(i), Material = Enum.Material.Neon, Color = Palette.JadeMid, Transparency = 0.22,
		})
		Core.MarkDecorative(cr, false)
		if i == 1 then Core.TagPulse(cr, 0.14, 0.46, 2.0, phase or 0) end
		table.insert(parts, cr)
	end
	return Core.FinalizeModel("JadeCrystalCluster", parts, cf)
end

function KabutoProps.CavernHangingVines(cf: CFrame, length: number, phase: number): Model
	local parts: { Instance } = {}
	for i = -1, 1 do
		local vLen = length * (if i == 0 then 1.0 else 0.72)
		local vine = Core.MakePart(Vector3.new(0.45, vLen, 0.45), cf * CFrame.new(i * 2.2, -vLen * 0.5, 0), {
			Name = "Vine_" .. tostring(i + 2), Material = Enum.Material.Grass, Color = Palette.VineGreen,
		})
		Core.MarkDecorative(vine, false)
		Core.TagSway(vine, "Z", 5.2, 1.5, phase + i * 0.7, vLen * 0.5)
		table.insert(parts, vine)
	end
	return Core.FinalizeModel("CavernHangingVines", parts, cf)
end

function KabutoProps.CavernWallSegment(cf: CFrame, length: number, height: number): Model
	local w = Core.MakePart(Vector3.new(length, height, 3.6), cf * CFrame.new(0, height * 0.5, 0), {
		Name = "CavernWall", Material = Enum.Material.Basalt, Color = Palette.CavernDark,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local moss = Core.MakePart(Vector3.new(length * 0.5, 1.2, 3.9), cf * CFrame.new(0, height * 0.85, 0), {
		Name = "MossCap", Material = Enum.Material.Grass, Color = Palette.MossDark,
	})
	Core.MarkDecorative(moss, false)
	return Core.FinalizeModel("CavernWallSegment", { w, moss }, cf)
end

function KabutoProps.StoneLantern(cf: CFrame, allowLight: boolean?): Model
	return Core.BuildStoneLanternToro(cf, 0.95, Palette.CavernLight, Palette.CavernDark, Palette.JadeBright, allowLight)
end

function KabutoProps.EventPlaceholderPad(cf: CFrame, eventKind: KabutoLayout.EventKind, title: string, desc: string): Model
	return Core.BuildEventPlaceholderPad(cf, eventKind, title, desc, Palette.CavernDark, Palette.EventGold, Color3.fromRGB(16, 28, 24))
end

function KabutoProps.ClosedBayWall(cf: CFrame, width: number): Model
	local w = Core.MakePart(Vector3.new(width + 2, 10, 3.4), cf * CFrame.new(0, 5.0, 0), {
		Name = "CavernBarrier", Material = Enum.Material.Basalt, Color = Palette.CavernDark,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	return Core.FinalizeModel("ClosedBayWall", { w }, cf)
end

function KabutoProps.ConnectingCavernPath(cf: CFrame, width: number, length: number, accentColor: Color3?): Model
	local parts: { Instance } = {}
	table.insert(parts, Core.MakePart(Vector3.new(width, 1.4, length), cf * CFrame.new(0, -0.48, -1.6 - length * 0.5), {
		Name = "PathSlab", Material = Enum.Material.Slate, Color = Palette.CavernMid,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	}))
	local glow = Core.MakePart(Vector3.new(width * 0.24, 0.14, length * 0.85), cf * CFrame.new(0, 0.34, -1.6 - length * 0.5), {
		Name = "PathCenter", Material = Enum.Material.Neon, Color = accentColor or Palette.JadeBright, Transparency = 0.55,
	})
	Core.MarkDecorative(glow, false); table.insert(parts, glow)
	return Core.FinalizeModel("ConnectingCavernPath", parts, cf)
end

-- Adornos narrativos no-trampa para elevar aún más la Cueva Ryuchi (0 PointLight extra)
function KabutoProps.CavernStalactiteArch(cf: CFrame, span: number, height: number): Model
	local parts: { Instance } = {}
	for _, s in ipairs({ -1, 1 }) do
		local rib = Core.MakePart(Vector3.new(6.8, height, 6.2), cf * CFrame.new(s * span * 0.5, height * 0.5, 0) * CFrame.Angles(0, 0, math.rad(-s * 10)), {
			Name = "ArchBasaltRib", Material = Enum.Material.Basalt, Color = Palette.CavernDark,
		})
		Core.MarkDecorative(rib, false); table.insert(parts, rib)
	end
	local top = Core.MakePart(Vector3.new(span + 10, 6.2, 6.8), cf * CFrame.new(0, height + 1.5, 0), {
		Name = "ArchBasaltSpan", Material = Enum.Material.Basalt, Color = Palette.CavernMid,
	})
	Core.MarkDecorative(top, false); table.insert(parts, top)
	for i = -2, 2 do
		local sLen = 4.5 + (math.abs(i) % 2) * 3.0
		local stal = Core.MakeWedge(Vector3.new(2.2, sLen, 2.2), cf * CFrame.new(i * (span * 0.16), height - 1.5 - sLen * 0.5, 0) * CFrame.Angles(math.rad(180), math.rad(i * 22), 0), {
			Name = "Stalactite_" .. tostring(i + 3), Material = Enum.Material.Basalt, Color = Palette.CavernLight,
		})
		Core.MarkDecorative(stal, false); table.insert(parts, stal)
	end
	return Core.FinalizeModel("CavernStalactiteArch", parts, cf)
end

function KabutoProps.GlowingMushroomPatch(cf: CFrame, scale: number?, phase: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	for i, cfg in ipairs({
		{ 0, 0, 1.8, 2.2, Palette.JadeBright },
		{ -1.8, 1.0, 1.2, 1.5, Palette.SonicCyan },
		{ 1.7, -0.8, 1.4, 1.7, Palette.JadeMid },
	}) do
		local stem = Core.MakePart(Vector3.new(0.45 * s, cfg[3] * s, 0.45 * s), cf * CFrame.new(cfg[1] * s, cfg[3] * 0.5 * s, cfg[2] * s), {
			Name = "MushStem_" .. tostring(i), Material = Enum.Material.SmoothPlastic, Color = Palette.CavernLight,
		})
		local cap = Core.MakePart(Vector3.new(0.55 * s, cfg[4] * s, cfg[4] * s), cf * CFrame.new(cfg[1] * s, cfg[3] * s, cfg[2] * s) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "MushCap_" .. tostring(i), Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = cfg[5], Transparency = 0.24,
		})
		Core.MarkDecorative(stem, false); Core.MarkDecorative(cap, false)
		Core.TagPulse(cap, 0.14, 0.52, 1.9, (phase or 0) + i * 0.7)
		table.insert(parts, stem); table.insert(parts, cap)
	end
	return Core.FinalizeModel("GlowingMushroomPatch", parts, cf)
end

function KabutoProps.RyuchiStoneBridge(cf: CFrame, length: number, width: number): Model
	local parts: { Instance } = {}
	local deck = Core.MakePart(Vector3.new(width, 0.36, length), cf * CFrame.new(0, 0.44, 0), {
		Name = "StoneBridgeDeck", Material = Enum.Material.Slate, Color = Palette.CavernLight,
	})
	Core.MarkDecorative(deck, false); table.insert(parts, deck)
	for _, s in ipairs({ -1, 1 }) do
		local curb = Core.MakePart(Vector3.new(0.85, 1.2, length), cf * CFrame.new(s * (width * 0.5 - 0.42), 0.92, 0), {
			Name = "BridgeCurb", Material = Enum.Material.Slate, Color = Palette.CavernDark,
		})
		local inlay = Core.MakePart(Vector3.new(0.28, 0.16, length * 0.85), cf * CFrame.new(s * (width * 0.5 - 0.42), 1.60, 0), {
			Name = "BridgeJadeInlay", Material = Enum.Material.Neon, Color = Palette.JadeBright, Transparency = 0.35,
		})
		Core.MarkDecorative(curb, false); Core.MarkDecorative(inlay, false)
		table.insert(parts, curb); table.insert(parts, inlay)
	end
	return Core.FinalizeModel("RyuchiStoneBridge", parts, cf)
end

function KabutoProps.SageScrollPedestal(cf: CFrame): Model
	local parts: { Instance } = {}
	local plinth = Core.MakePart(Vector3.new(4.8, 1.2, 4.8), cf * CFrame.new(0, 0.6, 0), {
		Name = "PedestalBase", Material = Enum.Material.Slate, Color = Palette.CavernDark,
	})
	local shaft = Core.MakePart(Vector3.new(2.8, 3.6, 2.8), cf * CFrame.new(0, 3.0, 0), {
		Name = "PedestalShaft", Material = Enum.Material.Slate, Color = Palette.CavernMid,
	})
	local scroll = Core.MakePart(Vector3.new(3.6, 0.35, 2.0), cf * CFrame.new(0, 5.05, 0) * CFrame.Angles(math.rad(-14), 0, 0), {
		Name = "SageScroll", Material = Enum.Material.Fabric, Color = Color3.fromRGB(236, 224, 194),
	})
	local seal = Core.MakePart(Vector3.new(0.9, 0.4, 0.9), cf * CFrame.new(0, 5.14, 0) * CFrame.Angles(math.rad(-14), 0, 0), {
		Name = "ScrollJadeSeal", Material = Enum.Material.Neon, Color = Palette.JadeBright, Transparency = 0.25,
	})
	for _, p in ipairs({ plinth, shaft, scroll, seal }) do Core.MarkDecorative(p, false); table.insert(parts, p) end
	Core.TagPulse(seal, 0.14, 0.56, 2.0, 0.3)
	return Core.FinalizeModel("SageScrollPedestal", parts, cf)
end

function KabutoProps.JadeSteppingStones(cf: CFrame, count: number): Model
	local parts: { Instance } = {}
	for i = 1, count do
		local st = Core.MakePart(Vector3.new(0.18, 3.4, 3.4), cf * CFrame.new((i % 2 == 0 and 1 or -1) * 0.6, 0.35, -(i - 1) * 5.2) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "JadeStep_" .. tostring(i), Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = Palette.CavernLight,
		})
		Core.MarkDecorative(st, false); table.insert(parts, st)
	end
	return Core.FinalizeModel("JadeSteppingStones", parts, cf)
end

function KabutoProps.AbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions): Model
	local mapped = table.clone(opts)
	if opts.Style == "BossKabuto" then mapped.Style = "Boss" end
	return Core.BuildAbilityDoorGate(cf, mapped, DOOR_THEME)
end

function KabutoProps.ObitoExitPortal(cf: CFrame, opts: PortalOptions?): Model
	return Core.BuildNativeRunicPortal(cf, opts, {
		Name = "ObitoExitPortal",
		TargetStage = "Obito",
		PromptName = "ObitoPortalPrompt",
		TriggerName = "ObitoPortalTrigger",
		BaseLowerColor = Palette.CavernDark,
		BaseUpperColor = Palette.CavernMid,
		ArchColor = Palette.CavernMid,
		ArchDarkColor = Palette.CavernDark,
		RuneColor = Palette.PortalViolet,
		PortalActiveColor = Palette.PortalViolet,
		PortalCoreLight = Color3.fromRGB(232, 206, 255),
		PortalSecondary = Palette.PortalDeep,
		PortalDormant = Palette.PortalDormant,
		SealedLabel = "SELLADO — Derrota a Kabuto",
		ActiveLabel = "PORTAL ACTIVO — Entra para avanzar",
		StoneMaterial = Enum.Material.Basalt,
	})
end

return KabutoProps
