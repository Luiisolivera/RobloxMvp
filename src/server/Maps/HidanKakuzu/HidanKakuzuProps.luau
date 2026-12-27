--!strict
-- Librería de props 100% nativos (micro-vóxel) para el Bosque del Ritual de Jashin (Hidan y Kakuzu).
-- Separaciones verticales >= 0.14 studs en JashinRitualCircle para eliminar por completo el z-fighting.

local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local HidanKakuzuLayout = require(script.Parent:WaitForChild("HidanKakuzuLayout"))
local Palette = HidanKakuzuLayout.Palette

export type PortalOptions = Core.PortalOptions
export type AbilityDoorOptions = Core.AbilityDoorOptions

local HidanKakuzuProps = {}

local PINE_PALETTE: Core.PineTreePalette = {
	Trunk = Palette.BarkDark,
	NeedlesDark = Palette.PineDark,
	NeedlesMid = Palette.PineMid,
	NeedlesLight = Palette.PineLight,
}

local DOOR_THEME: Core.DoorTheme = {
	PillarColor = Palette.ToriiRed,
	BossPillarColor = Palette.ToriiDark,
	PlinthColor = Palette.StoneDark,
	LeafColor = Palette.StoneDark,
	BossLeafColor = Palette.ThreadBlack,
	BarColor = Palette.RitualCrimson,
	SignBgColor = Color3.fromRGB(28, 22, 24),
	BoardColor = Palette.BarkDark,
	SealSealed = Palette.SealSealed,
	SealOpen = Palette.SealOpen,
	EventGold = Palette.EventGold,
	BossAccent = Palette.PortalRainBlue,
	BossBadgeText = "☠ JEFES · HIDAN Y KAKUZU",
	BadgeTextColor = Color3.fromRGB(242, 224, 218),
	SubTextColor = Color3.fromRGB(248, 240, 236),
	DestTextColor = Color3.fromRGB(218, 206, 202),
	PillarMaterial = Enum.Material.Wood,
	PlinthMaterial = Enum.Material.Slate,
	LeafMaterial = Enum.Material.Slate,
}

-- Suelo de bosque húmedo (top = +0.26)
function HidanKakuzuProps.ForestFloorSlab(cf: CFrame, width: number, length: number): Model
	local base = Core.MakePart(Vector3.new(width, 0.52, length), cf, {
		Name = "Slab", Material = Enum.Material.Ground, Color = Palette.DirtMain,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	})
	return Core.FinalizeModel("ForestFloorSlab", { base }, cf)
end

-- Círculo ritual de Jashin SIN z-fighting:
-- ForestFloorSlab top +0.26 | OuterRing top +0.42 | InnerRing top +0.56 | RitualTriangle top +0.70
function HidanKakuzuProps.JashinRitualCircle(cf: CFrame, radius: number): Model
	local parts: { Instance } = {}
	local segs = 20
	local outerThick = 1.6
	local innerR = radius * 0.78
	local triR = radius * 0.70

	local function addRing(r: number, topY: number, height: number, width: number, color: Color3, mat: Enum.Material, prefix: string)
		local segLen = (2 * math.pi * r) / segs + 0.45
		for i = 1, segs do
			local ang = ((i - 0.5) / segs) * math.pi * 2
			local lx = math.sin(ang) * r
			local lz = -math.cos(ang) * r
			local p = Core.MakePart(Vector3.new(segLen, height, width), cf * CFrame.new(lx, topY - height * 0.5, lz) * CFrame.Angles(0, -ang, 0), {
				Name = prefix .. "_" .. tostring(i), Material = mat, Color = color,
			})
			Core.MarkDecorative(p, false)
			table.insert(parts, p)
		end
	end

	addRing(radius, 0.42, 0.16, outerThick, Palette.RitualCrimson, Enum.Material.SmoothPlastic, "OuterRing")
	addRing(innerR, 0.56, 0.14, outerThick * 0.72, Palette.RitualDark, Enum.Material.SmoothPlastic, "InnerRing")

	local verts: { Vector3 } = {}
	for i = 0, 2 do
		local ang = math.rad(i * 120 - 90)
		table.insert(verts, Vector3.new(math.cos(ang) * triR, 0.63, math.sin(ang) * triR))
	end
	for i = 1, 3 do
		local a = verts[i]
		local b = verts[(i % 3) + 1]
		local mid = (a + b) * 0.5
		local dist = (b - a).Magnitude
		local bar = Core.MakePart(Vector3.new(dist, 0.14, 1.35), cf * CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0), {
			Name = "RitualTriangle_" .. tostring(i), Material = Enum.Material.Neon, Color = Palette.RitualCrimson, Transparency = 0.22,
		})
		Core.MarkDecorative(bar, false)
		if i == 1 then Core.TagPulse(bar, 0.18, 0.42, 2.0, 0) end
		table.insert(parts, bar)
	end

	for i, v in ipairs(verts) do
		local node = Core.MakePart(Vector3.new(0.16, 2.6, 2.6), cf * CFrame.new(v.X, 0.78, v.Z) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "TriangleNode_" .. tostring(i), Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Palette.RuneCoral, Transparency = 0.25,
		})
		Core.MarkDecorative(node, false)
		Core.TagPulse(node, 0.15, 0.48, 2.4, i * 0.8)
		table.insert(parts, node)
	end

	return Core.FinalizeModel("JashinRitualCircle", parts, cf)
end

-- Pino nativo ligero (envuelve Core.BuildPineTree = 5 piezas)
function HidanKakuzuProps.PineTree(cf: CFrame, height: number?, seed: number?): Model
	local s = (height or 30) / 30
	return Core.BuildPineTree(cf, s, PINE_PALETTE, Random.new(seed or 1), false)
end

-- Portal Torii carmesí tradicional con shide (tiras blancas con vaivén)
function HidanKakuzuProps.RedToriiGate(cf: CFrame, width: number, height: number): Model
	local parts: { Instance } = {}
	local half = width * 0.5
	for _, s in ipairs({ -1, 1 }) do
		table.insert(parts, Core.MakePart(Vector3.new(3.0, 2.2, 3.0), cf * CFrame.new(s * half, 1.1, 0), {
			Name = "Base", Material = Enum.Material.Slate, Color = Palette.StoneDark,
		}))
		table.insert(parts, Core.MakePart(Vector3.new(2.0, height, 2.0), cf * CFrame.new(s * half, height * 0.5 + 1.0, 0), {
			Name = "Pillar", Material = Enum.Material.Wood, Color = Palette.ToriiRed,
		}))
	end
	local nuki = Core.MakePart(Vector3.new(width + 7.5, 1.5, 1.3), cf * CFrame.new(0, height * 0.78, 0), {
		Name = "NukiBeam", Material = Enum.Material.Wood, Color = Palette.ToriiRed,
	})
	local kasagi = Core.MakePart(Vector3.new(width + 11.0, 1.8, 2.6), cf * CFrame.new(0, height + 1.4, 0), {
		Name = "KasagiBeam", Material = Enum.Material.Wood, Color = Palette.ToriiDark,
	})
	local cap = Core.MakePart(Vector3.new(width + 12.2, 0.7, 3.0), cf * CFrame.new(0, height + 2.55, 0), {
		Name = "Cap", Material = Enum.Material.Slate, Color = Palette.ThreadBlack,
	})
	local rope = Core.MakePart(Vector3.new(width * 0.76, 0.65, 0.65), cf * CFrame.new(0, height * 0.78 - 1.25, 0.75), {
		Name = "Shimenawa", Material = Enum.Material.Fabric, Color = Palette.RopeTan,
	})
	for _, p in ipairs({ nuki, kasagi, cap, rope }) do
		Core.MarkDecorative(p, false)
		table.insert(parts, p)
	end
	for i = -1, 1 do
		local shide = Core.MakePart(Vector3.new(0.45, 2.2, 0.14), cf * CFrame.new(i * (width * 0.22), height * 0.78 - 2.6, 0.85), {
			Name = "Shide_" .. tostring(i + 2), Material = Enum.Material.Fabric, Color = Palette.ShideWhite,
		})
		Core.MarkDecorative(shide, false)
		Core.TagSway(shide, "Z", 6.0, 2.1, i * 0.9, 1.1)
		table.insert(parts, shide)
	end
	return Core.FinalizeModel("RedToriiGate", parts, cf)
end

-- Valla de estacas con cuerda y talismanes de papel que se mecen
function HidanKakuzuProps.RopeStakeFence(cf: CFrame, length: number): Model
	local parts: { Instance } = {}
	local count = math.max(2, math.floor(length / 10) + 1)
	local step = length / (count - 1)
	for i = 0, count - 1 do
		local lx = -length * 0.5 + i * step
		table.insert(parts, Core.MakePart(Vector3.new(1.0, 5.4, 1.0), cf * CFrame.new(lx, 2.7, 0), {
			Name = "Stake_" .. tostring(i + 1), Material = Enum.Material.Wood, Color = Palette.BarkDark,
		}))
		if i < count - 1 then
			local rope = Core.MakePart(Vector3.new(step, 0.34, 0.34), cf * CFrame.new(lx + step * 0.5, 4.0, 0), {
				Name = "Rope_" .. tostring(i + 1), Material = Enum.Material.Fabric, Color = Palette.RopeTan,
			})
			Core.MarkDecorative(rope, false)
			table.insert(parts, rope)
			if i % 2 == 0 then
				local tal = Core.MakePart(Vector3.new(0.55, 1.6, 0.12), cf * CFrame.new(lx + step * 0.5, 3.1, 0.25), {
					Name = "Talisman_" .. tostring(i + 1), Material = Enum.Material.Fabric, Color = Palette.ShideWhite,
				})
				Core.MarkDecorative(tal, false)
				Core.TagSway(tal, "Z", 5.5, 2.4, i * 0.7, 0.8)
				table.insert(parts, tal)
			end
		end
	end
	return Core.FinalizeModel("RopeStakeFence", parts, cf)
end

function HidanKakuzuProps.MossyRuinWall(cf: CFrame, length: number, height: number): Model
	local parts: { Instance } = {}
	table.insert(parts, Core.MakePart(Vector3.new(length, height, 3.2), cf * CFrame.new(0, height * 0.5, 0), {
		Name = "WallBody", Material = Enum.Material.Slate, Color = Palette.StoneMoss,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = true,
	}))
	local trim = Core.MakePart(Vector3.new(length + 0.6, 1.2, 3.8), cf * CFrame.new(0, height + 0.5, 0), {
		Name = "WallCap", Material = Enum.Material.Cobblestone, Color = Palette.StoneDark,
	})
	local moss = Core.MakePart(Vector3.new(length * 0.62, 0.9, 3.95), cf * CFrame.new(-length * 0.12, height + 0.9, 0.1), {
		Name = "MossPatch", Material = Enum.Material.Grass, Color = Palette.MossAccent,
	})
	Core.MarkDecorative(trim, false); Core.MarkDecorative(moss, false)
	table.insert(parts, trim); table.insert(parts, moss)
	return Core.FinalizeModel("MossyRuinWall", parts, cf)
end

function HidanKakuzuProps.RitualRuneArc(cf: CFrame, radius: number): Model
	local parts: { Instance } = {}
	for i = 1, 4 do
		local ang = math.rad(-54 + (i - 1) * 36)
		local pcf = cf * CFrame.new(math.sin(ang) * radius, 0, -math.cos(ang) * radius) * CFrame.Angles(0, -ang, 0)
		table.insert(parts, Core.MakePart(Vector3.new(2.2, 9.5, 2.2), pcf * CFrame.new(0, 4.75, 0), {
			Name = "RuneObelisk_" .. tostring(i), Material = Enum.Material.Slate, Color = Palette.StoneDark,
		}))
		local rune = Core.MakePart(Vector3.new(0.45, 5.2, 2.38), pcf * CFrame.new(0, 5.0, 0), {
			Name = "RuneStrip_" .. tostring(i), Material = Enum.Material.Neon, Color = Palette.RuneCoral, Transparency = 0.2,
		})
		Core.MarkDecorative(rune, false)
		Core.TagPulse(rune, 0.14, 0.56, 2.1, i * 0.6)
		table.insert(parts, rune)
	end
	return Core.FinalizeModel("RitualRuneArc", parts, cf)
end

function HidanKakuzuProps.StoneLantern(cf: CFrame, allowLight: boolean?): Model
	return Core.BuildStoneLanternToro(cf, 0.95, Palette.StoneMoss, Palette.StoneDark, Palette.RuneCoral, allowLight)
end

function HidanKakuzuProps.EventPlaceholderPad(cf: CFrame, eventKind: HidanKakuzuLayout.EventKind, title: string, desc: string): Model
	return Core.BuildEventPlaceholderPad(cf, eventKind, title, desc, Palette.StoneDark, Palette.EventGold, Color3.fromRGB(28, 22, 24))
end

function HidanKakuzuProps.ClosedBayWall(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	table.insert(parts, Core.MakePart(Vector3.new(width + 2, 10, 3.0), cf * CFrame.new(0, 5.0, 0), {
		Name = "RuinBarrier", Material = Enum.Material.Slate, Color = Palette.StoneDark,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	}))
	table.insert(parts, Core.BuildPineTree(cf * CFrame.new(0, 0, -4.5), 0.85, PINE_PALETTE, Random.new(3), false))
	return Core.FinalizeModel("ClosedBayWall", parts, cf)
end

function HidanKakuzuProps.ConnectingForestPath(cf: CFrame, width: number, length: number, accentColor: Color3?): Model
	local parts: { Instance } = {}
	table.insert(parts, Core.MakePart(Vector3.new(width, 1.4, length), cf * CFrame.new(0, -0.48, -1.6 - length * 0.5), {
		Name = "PathSlab", Material = Enum.Material.Ground, Color = Palette.DirtDark,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	}))
	local glow = Core.MakePart(Vector3.new(width * 0.24, 0.14, length * 0.85), cf * CFrame.new(0, 0.34, -1.6 - length * 0.5), {
		Name = "PathCenter", Material = Enum.Material.Neon, Color = accentColor or Palette.RuneCoral, Transparency = 0.55,
	})
	Core.MarkDecorative(glow, false)
	table.insert(parts, glow)
	return Core.FinalizeModel("ConnectingForestPath", parts, cf)
end

-- Adornos narrativos no-trampa para enriquecer el Bosque del Ritual de Jashin (0 PointLight extra)
function HidanKakuzuProps.JashinOfferingShrine(cf: CFrame): Model
	local parts: { Instance } = {}
	local base = Core.MakePart(Vector3.new(7.2, 2.2, 4.8), cf * CFrame.new(0, 1.1, 0), {
		Name = "ShrineBase", Material = Enum.Material.Slate, Color = Palette.StoneDark,
	})
	local altar = Core.MakePart(Vector3.new(5.6, 2.8, 3.6), cf * CFrame.new(0, 3.6, 0), {
		Name = "ShrineAltar", Material = Enum.Material.Slate, Color = Palette.StoneMoss,
	})
	local emblem = Core.MakePart(Vector3.new(2.6, 2.4, 0.35), cf * CFrame.new(0, 4.0, 1.92), {
		Name = "JashinTablet", Material = Enum.Material.Neon, Color = Palette.RitualCrimson, Transparency = 0.25,
	})
	local bowl = Core.MakePart(Vector3.new(1.4, 0.7, 1.4), cf * CFrame.new(0, 5.35, 0.4), {
		Name = "IncenseBowl", Material = Enum.Material.Metal, Color = Palette.ThreadBlack,
	})
	for _, p in ipairs({ base, altar, emblem, bowl }) do Core.MarkDecorative(p, false); table.insert(parts, p) end
	Core.TagPulse(emblem, 0.16, 0.56, 1.9, 0.3)
	local model = Core.FinalizeModel("JashinOfferingShrine", parts, cf)
	Core.CreateLightShaftBeam(model, (cf * CFrame.new(0, 5.7, 0.4)).Position, (cf * CFrame.new(0.4, 14.5, 0.6)).Position, 0.9, 2.4, Palette.MistColor, 0.76, 0.5)
	return model
end

function HidanKakuzuProps.BountyBoardPost(cf: CFrame): Model
	local parts: { Instance } = {}
	for _, sx in ipairs({ -1, 1 }) do
		local post = Core.MakePart(Vector3.new(0.75, 8.6, 0.75), cf * CFrame.new(sx * 3.6, 4.3, 0), {
			Name = "BoardPost", Material = Enum.Material.Wood, Color = Palette.BarkDark,
		})
		Core.MarkDecorative(post, false); table.insert(parts, post)
	end
	local board = Core.MakePart(Vector3.new(7.4, 4.8, 0.55), cf * CFrame.new(0, 5.4, 0), {
		Name = "BoardPanel", Material = Enum.Material.Wood, Color = Palette.WoodMid,
	})
	local roof = Core.MakePart(Vector3.new(9.2, 0.85, 2.6), cf * CFrame.new(0, 8.2, 0), {
		Name = "BoardRoof", Material = Enum.Material.Slate, Color = Palette.ThreadBlack,
	})
	Core.MarkDecorative(board, false); Core.MarkDecorative(roof, false)
	table.insert(parts, board); table.insert(parts, roof)
	for i = -1, 1 do
		local paper = Core.MakePart(Vector3.new(1.5, 2.2, 0.12), cf * CFrame.new(i * 2.1, 5.4, 0.38), {
			Name = "BountyPaper_" .. tostring(i + 2), Material = Enum.Material.Fabric, Color = Palette.ShideWhite,
		})
		Core.MarkDecorative(paper, false)
		Core.TagSway(paper, "X", 4.5, 2.1, i * 0.7, 1.1)
		table.insert(parts, paper)
	end
	return Core.FinalizeModel("BountyBoardPost", parts, cf)
end

function HidanKakuzuProps.CursedHangingLanternArch(cf: CFrame, span: number, height: number): Model
	local parts: { Instance } = {}
	for _, s in ipairs({ -1, 1 }) do
		local post = Core.MakePart(Vector3.new(1.4, height, 1.4), cf * CFrame.new(s * span * 0.5, height * 0.5, 0), {
			Name = "ArchPost", Material = Enum.Material.Wood, Color = Palette.BarkDark,
		})
		Core.MarkDecorative(post, false); table.insert(parts, post)
	end
	local beam = Core.MakePart(Vector3.new(span + 3.6, 1.2, 1.6), cf * CFrame.new(0, height + 0.4, 0), {
		Name = "ArchBeam", Material = Enum.Material.Wood, Color = Palette.ToriiDark,
	})
	local rope = Core.MakePart(Vector3.new(span * 0.85, 0.45, 0.45), cf * CFrame.new(0, height - 0.9, 0.7), {
		Name = "ArchRope", Material = Enum.Material.Fabric, Color = Palette.RopeTan,
	})
	Core.MarkDecorative(beam, false); Core.MarkDecorative(rope, false)
	table.insert(parts, beam); table.insert(parts, rope)
	for i = -1, 1 do
		local tal = Core.MakePart(Vector3.new(0.48, 2.2, 0.14), cf * CFrame.new(i * span * 0.25, height - 2.2, 0.8), {
			Name = "HangingShide_" .. tostring(i + 2), Material = Enum.Material.Fabric, Color = Palette.ShideWhite,
		})
		Core.MarkDecorative(tal, false)
		Core.TagSway(tal, "Z", 7.2, 2.2, i * 0.9, 1.1)
		table.insert(parts, tal)
	end
	return Core.FinalizeModel("CursedHangingLanternArch", parts, cf)
end

function HidanKakuzuProps.MossyFallenPillar(cf: CFrame, length: number): Model
	local parts: { Instance } = {}
	local col = Core.MakePart(Vector3.new(length, 3.2, 3.2), cf * CFrame.new(0, 1.5, 0), {
		Name = "FallenCol", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = Palette.StoneMoss,
	})
	local moss = Core.MakePart(Vector3.new(length * 0.6, 0.65, 2.6), cf * CFrame.new(-length * 0.1, 3.0, 0), {
		Name = "FallenMoss", Material = Enum.Material.Grass, Color = Palette.MossAccent,
	})
	Core.MarkDecorative(col, false); Core.MarkDecorative(moss, false)
	table.insert(parts, col); table.insert(parts, moss)
	return Core.FinalizeModel("MossyFallenPillar", parts, cf)
end

function HidanKakuzuProps.ForestFernPatch(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	for i = 1, 4 do
		local ang = math.rad((i - 1) * 90 + 20)
		local frond = Core.MakePart(Vector3.new(1.1 * s, 0.2 * s, 3.8 * s), cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0.9 * s, -1.7 * s) * CFrame.Angles(math.rad(-22), 0, 0), {
			Name = "DarkFern_" .. tostring(i), Material = Enum.Material.Grass, Color = Palette.PineLight,
		})
		Core.MarkDecorative(frond, false); table.insert(parts, frond)
	end
	local model = Core.FinalizeModel("ForestFernPatch", parts, cf)
	Core.TagSway(model, "Z", 3.5, 1.4, cf.Position.X * 0.08, 0)
	return model
end

function HidanKakuzuProps.AbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions): Model
	local mapped = table.clone(opts)
	if opts.Style == "BossHidanKakuzu" then mapped.Style = "Boss" end
	return Core.BuildAbilityDoorGate(cf, mapped, DOOR_THEME)
end

function HidanKakuzuProps.PainExitPortal(cf: CFrame, opts: PortalOptions?): Model
	return Core.BuildNativeRunicPortal(cf, opts, {
		Name = "PainExitPortal",
		TargetStage = "Pain",
		PromptName = "PainPortalPrompt",
		TriggerName = "PainPortalTrigger",
		BaseLowerColor = Palette.StoneDark,
		BaseUpperColor = Palette.StoneMoss,
		ArchColor = Palette.StoneMoss,
		ArchDarkColor = Palette.StoneDark,
		RuneColor = Palette.PortalRainBlue,
		PortalActiveColor = Palette.PortalRainBlue,
		PortalCoreLight = Palette.PortalMist,
		PortalSecondary = Palette.PortalDeep,
		PortalDormant = Palette.PortalDormant,
		SealedLabel = "SELLADO — Derrota a Hidan y Kakuzu",
		ActiveLabel = "PORTAL ACTIVO — Entra para avanzar",
		StoneMaterial = Enum.Material.Slate,
		DecorateFrame = function(parts: { Instance }, baseCf: CFrame, archH: number)
			local lintel = Core.MakePart(Vector3.new(archH * 1.15, 2.2, 4.2), baseCf * CFrame.new(0, archH + 2.8, 0), {
				Name = "ToriiCursedLintel", Material = Enum.Material.Wood, Color = Palette.ToriiRed,
			})
			local cap = Core.MakePart(Vector3.new(archH * 1.24, 0.9, 4.8), baseCf * CFrame.new(0, archH + 4.3, 0), {
				Name = "ToriiCursedCap", Material = Enum.Material.Slate, Color = Palette.ThreadBlack,
			})
			Core.MarkDecorative(lintel, false); Core.MarkDecorative(cap, false)
			table.insert(parts, lintel); table.insert(parts, cap)
			for _, s in ipairs({ -1, 1 }) do
				local shide = Core.MakePart(Vector3.new(0.7, 3.6, 0.16), baseCf * CFrame.new(s * (archH * 0.36), archH - 0.6, 2.1), {
					Name = "PortalShide", Material = Enum.Material.Fabric, Color = Palette.ShideWhite,
				})
				Core.MarkDecorative(shide, false)
				Core.TagSway(shide, "Z", 6.5, 2.0, s * 0.8, 1.8)
				table.insert(parts, shide)
			end
		end,
	})
end

return HidanKakuzuProps
