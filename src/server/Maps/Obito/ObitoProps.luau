--!strict
-- Props 100% nativos (micro-vóxel) para la Dimensión Kamui (Obito).
-- Fiel a las referencias del anime:
--   * Arena cuadrada/rectangular monumental de concreto frío azul-grisáceo desgastado con marcas sutiles.
--   * Mar escalonado y compacto de prismas rectangulares de concreto (caras superiores claras, lados oscuros)
--     sumergiéndose en un abismo negro absoluto.
--   * Cielo y horizonte completamente negros (caja de vacío interior), cero neón morado.
--   * Cadenas de hierro rotas, kunais clavados y fragmentos de concreto como adornos narrativos.

local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local ObitoLayout = require(script.Parent:WaitForChild("ObitoLayout"))
local Palette = ObitoLayout.Palette

export type PortalOptions = Core.PortalOptions
export type AbilityDoorOptions = Core.AbilityDoorOptions

local ObitoProps = {}

local DOOR_THEME: Core.DoorTheme = {
	PillarColor = Palette.PillarSideMid,
	BossPillarColor = Palette.PillarSideDark,
	PlinthColor = Palette.PillarShadow,
	LeafColor = Palette.PillarSideDark,
	BossLeafColor = Palette.AbyssBlack,
	BarColor = Palette.RimHighlight,
	SignBgColor = Color3.fromRGB(16, 20, 26),
	BoardColor = Palette.PillarSideDark,
	SealSealed = Palette.SealSealed,
	SealOpen = Palette.SealOpen,
	EventGold = Palette.EventGold,
	BossAccent = Palette.SharinganAccent,
	BossBadgeText = "☠ JEFE · OBITO",
	BadgeTextColor = Color3.fromRGB(224, 234, 244),
	SubTextColor = Color3.fromRGB(238, 244, 250),
	DestTextColor = Color3.fromRGB(178, 194, 210),
	PillarMaterial = Enum.Material.Concrete,
	PlinthMaterial = Enum.Material.Slate,
	LeafMaterial = Enum.Material.Concrete,
}

-- Prisma rectangular de concreto Kamui: fuste oscuro que cae al abismo + tapa clara desgastada
function ObitoProps.KamuiPrismBlock(
	cf: CFrame,
	w: number,
	d: number,
	topOffsetY: number,
	abyssDepth: number,
	lightLevel: number
): Model
	local capH = 0.65
	local shaftH = math.max(8, abyssDepth + topOffsetY - capH)
	local shaftCenterY = topOffsetY - capH - shaftH * 0.5
	local sideCol = if lightLevel == 1
		then Palette.PillarSideMid
		elseif lightLevel == 2 then Palette.PillarSideDark
		else Palette.PillarShadow
	local topCol = if lightLevel == 1
		then Palette.ConcreteTopLight
		elseif lightLevel == 2 then Palette.ConcreteTopMid
		else Palette.ConcreteTopShade

	local parts: { Instance } = {}
	local shaft = Core.MakePart(Vector3.new(w, shaftH, d), cf * CFrame.new(0, shaftCenterY, 0), {
		Name = "PrismShaft", Material = Enum.Material.Concrete, Color = sideCol,
		CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local cap = Core.MakePart(Vector3.new(w + 0.08, capH, d + 0.08), cf * CFrame.new(0, topOffsetY - capH * 0.5, 0), {
		Name = "PrismCap", Material = Enum.Material.Concrete, Color = topCol,
		CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	table.insert(parts, shaft)
	table.insert(parts, cap)
	return Core.FinalizeModel("KamuiPrismBlock", parts, cf)
end

-- Arena monumental de concreto frío (top = 0.0) con fuste profundo hacia el abismo y marcas sutiles de desgaste
function ObitoProps.KamuiArenaDeck(cf: CFrame, width: number, length: number, seed: number?): Model
	local parts: { Instance } = {}
	local rng = Random.new(seed or 2111)
	local shaftDepth = 54
	local capH = 0.8

	local shaft = Core.MakePart(Vector3.new(width, shaftDepth, length), cf * CFrame.new(0, -capH - shaftDepth * 0.5, 0), {
		Name = "ArenaMonolithShaft", Material = Enum.Material.Concrete, Color = Palette.PillarSideDark,
		CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local topSlab = Core.MakePart(Vector3.new(width, capH, length), cf * CFrame.new(0, -capH * 0.5, 0), {
		Name = "ArenaTopConcrete", Material = Enum.Material.Concrete, Color = Palette.ConcreteTopLight,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	})
	table.insert(parts, shaft)
	table.insert(parts, topSlab)

	-- Bordes pálidos biselados en el perímetro de la plataforma (top = +0.14)
	local rimThick = 1.6
	for _, s in ipairs({ -1, 1 }) do
		local rimX = Core.MakePart(Vector3.new(rimThick, 0.14, length), cf * CFrame.new(s * (width * 0.5 - rimThick * 0.5), 0.07, 0), {
			Name = "ArenaRimX", Material = Enum.Material.Concrete, Color = Palette.RimHighlight,
		})
		local rimZ = Core.MakePart(Vector3.new(width - rimThick * 2, 0.14, rimThick), cf * CFrame.new(0, 0.07, s * (length * 0.5 - rimThick * 0.5)), {
			Name = "ArenaRimZ", Material = Enum.Material.Concrete, Color = Palette.RimHighlight,
		})
		Core.MarkDecorative(rimX, false)
		Core.MarkDecorative(rimZ, false)
		table.insert(parts, rimX)
		table.insert(parts, rimZ)
	end

	-- Marcas discretas de desgaste/grietas en concreto (top = +0.15, sin superposición)
	local patchCount = math.clamp(math.floor((width * length) / 1400), 6, 16)
	local used: { { number } } = {}
	for i = 1, patchCount do
		local pw = rng:NextNumber(5.5, 13.0)
		local pd = rng:NextNumber(5.5, 13.0)
		local px = rng:NextNumber(-width * 0.42, width * 0.42)
		local pz = rng:NextNumber(-length * 0.42, length * 0.42)
		local ok = true
		for _, u in ipairs(used) do
			if math.abs(px - u[1]) < (pw + u[3]) * 0.65 and math.abs(pz - u[2]) < (pd + u[4]) * 0.65 then
				ok = false
				break
			end
		end
		if ok then
			table.insert(used, { px, pz, pw, pd })
			local scuff = Core.MakePart(Vector3.new(pw, 0.15, pd), cf * CFrame.new(px, 0.075, pz), {
				Name = "ConcreteWear_" .. tostring(i),
				Material = Enum.Material.Concrete,
				Color = if i % 3 == 0 then Palette.ScuffMark else Palette.ConcreteTopShade,
				Transparency = rng:NextNumber(0.55, 0.78),
			})
			Core.MarkDecorative(scuff, false)
			table.insert(parts, scuff)
		end
	end

	return Core.FinalizeModel("KamuiArenaDeck", parts, cf)
end

-- Mar denso y escalonado de prismas de concreto rodeando los 4 lados de la cámara (fiel a la imagen 1)
function ObitoProps.KamuiPillarSea(
	orig: Vector3,
	z: ObitoLayout.ZoneDef,
	toCFrame: (Vector3, number, number, number, number?) -> CFrame,
	seed: number
): Folder
	local folder = Instance.new("Folder")
	folder.Name = "KamuiPillarSea"
	local rng = Random.new(seed)
	local g = ObitoLayout.DECK_Y
	local halfX = (z.MaxX - z.MinX) * 0.5
	local halfF = (z.MaxF - z.MinF) * 0.5
	local cX = z.CenterX
	local cF = z.CenterF
	local isBoss = z.Category == "Boss"

	-- Dos anillos compactos de prismas alrededor del perímetro sin invadir los accesos ni los caminos de puerta
	local cell = 24
	local ringsX = math.ceil((halfX + 108) / cell)
	local ringsF = math.ceil((halfF + 108) / cell)
	local floatTagged = 0
	local count = 0

	for gx = -ringsX, ringsX do
		for gf = -ringsF, ringsF do
			local lx = cX + gx * cell + rng:NextNumber(-2.5, 2.5)
			local lf = cF + gf * cell + rng:NextNumber(-2.5, 2.5)
			local dx = math.abs(lx - cX) - halfX
			local df = math.abs(lf - cF) - halfF
			local outsideDist = math.max(dx, df)

			if outsideDist >= 10 and outsideDist <= 104 and count < 72 then
				local clearBay = true
				for _, bay in ipairs(z.DoorBays) do
					local bdx = lx - bay.X
					local bdf = lf - bay.F
					if math.sqrt(bdx * bdx + bdf * bdf) < (bay.Width * 0.5 + 24) then
						clearBay = false
						break
					end
					-- Dejar pasillo despejado hacia afuera de la puerta
					local side = Core.GetBaySide(bay)
					if side == "Front" and math.abs(lx - bay.X) < bay.Width * 0.72 and lf > bay.F and lf < bay.F + 64 then
						clearBay = false
						break
					elseif side == "Left" and math.abs(lf - bay.F) < bay.Width * 0.72 and lx < bay.X and lx > bay.X - 64 then
						clearBay = false
						break
					elseif side == "Right" and math.abs(lf - bay.F) < bay.Width * 0.72 and lx > bay.X and lx < bay.X + 64 then
						clearBay = false
						break
					end
				end

				-- Mantener despejada la franja de entrada sur (MinF)
				if math.abs(lx) < 18 and lf < z.MinF and lf > z.MinF - 30 then
					clearBay = false
				end

				if clearBay then
					count += 1
					local w = rng:NextNumber(16, 23)
					local d = rng:NextNumber(16, 23)
					local nearFloor = outsideDist <= 34
					local topOff = if nearFloor
						then rng:NextNumber(-14, 14)
						elseif isBoss and lf > z.CenterF + halfF * 0.4 then rng:NextNumber(-8, 42)
						else rng:NextNumber(-18, 36)
					-- Mantener la línea visual cercana algo más baja para que la cámara isométrica lea la arena
					if lf < z.CenterF - halfF * 0.2 and outsideDist < 42 then
						topOff = rng:NextNumber(-16, 4)
					end
					local lightLvl = if topOff >= 6 then 1 elseif topOff >= -8 then 2 else 3
					local prism = ObitoProps.KamuiPrismBlock(toCFrame(orig, lx, g, lf, 0), w, d, topOff, 92, lightLvl)
					if floatTagged < 10 and outsideDist >= 46 and rng:NextNumber() < 0.28 then
						floatTagged += 1
						Core.TagFloat(prism, 1.1, 0.28, 0.0, rng:NextNumber(0, 6.28))
					end
					prism.Parent = folder
				end
			end
		end
	end

	return folder
end

-- Par icónico de monolitos escalonados detrás del borde trasero (referencia imagen 2)
function ObitoProps.KamuiSteppedOverlook(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local blocks = {
		{ X = -28, W = 28, D = 22, Top = 30, Light = 2 },
		{ X = 0, W = 22, D = 18, Top = 16, Light = 3 },
		{ X = 24, W = 26, D = 20, Top = 42, Light = 1 },
		{ X = 12, W = 24, D = 14, Top = 9, Light = 2 },
	}
	for i, b in ipairs(blocks) do
		local m = ObitoProps.KamuiPrismBlock(
			cf * CFrame.new(b.X * s, 0, ((i % 2) * 8 - 4) * s),
			b.W * s, b.D * s, b.Top * s, 72 * s, b.Light
		)
		table.insert(parts, m)
	end
	return Core.FinalizeModel("KamuiSteppedOverlook", parts, cf)
end

-- Adorno narrativo no-trampa: fragmentos de concreto, cadenas rotas de hierro (referencia a Obito) y kunai clavado
function ObitoProps.KamuiDebrisCluster(cf: CFrame, seed: number?): Model
	local rng = Random.new(seed or 11)
	local parts: { Instance } = {}

	-- Fragmentos de concreto gris frío
	for i = 1, 4 do
		local sz = rng:NextNumber(1.1, 2.8)
		local frag = Core.MakePart(
			Vector3.new(sz * 1.2, sz * 0.58, sz),
			cf * CFrame.new(rng:NextNumber(-4.2, 4.2), sz * 0.28, rng:NextNumber(-4.2, 4.2))
				* CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, math.pi), rng:NextNumber(-0.2, 0.2)),
			{ Name = "ConcreteChip_" .. tostring(i), Material = Enum.Material.Concrete, Color = if i % 2 == 0 then Palette.ConcreteTopShade else Palette.PillarSideMid }
		)
		Core.MarkDecorative(frag, false)
		table.insert(parts, frag)
	end

	-- Eslabones de cadena rota de Obito reposando en el suelo
	for i = 1, 4 do
		local link = Core.MakePart(
			Vector3.new(0.45, 0.28, 1.35),
			cf * CFrame.new(-1.8 + i * 0.92, 0.24, 1.4 + math.sin(i * 1.1) * 0.4) * CFrame.Angles(0, math.rad(i * 22 + 12), 0),
			{ Name = "ChainLink_" .. tostring(i), Material = Enum.Material.Metal, Color = Palette.ChainSteel }
		)
		Core.MarkDecorative(link, false)
		table.insert(parts, link)
	end

	-- Kunai desgastado clavado en ángulo
	local blade = Core.MakeWedge(
		Vector3.new(0.28, 1.6, 0.55),
		cf * CFrame.new(1.9, 0.72, -1.6) * CFrame.Angles(math.rad(18), math.rad(35), math.rad(-14)),
		{ Name = "EmbeddedKunaiBlade", Material = Enum.Material.Metal, Color = Palette.ChainSteel }
	)
	local handle = Core.MakePart(
		Vector3.new(0.22, 0.9, 0.22),
		cf * CFrame.new(2.12, 1.72, -1.35) * CFrame.Angles(math.rad(18), math.rad(35), math.rad(-14)),
		{ Name = "EmbeddedKunaiHandle", Material = Enum.Material.Fabric, Color = Palette.RimHighlight }
	)
	Core.MarkDecorative(blade, false)
	Core.MarkDecorative(handle, false)
	table.insert(parts, blade)
	table.insert(parts, handle)

	return Core.FinalizeModel("KamuiDebrisCluster", parts, cf)
end

-- Envoltura de vacío negro absoluto + mar lejano de prismas monumentales para garantizar cielo y abismo negros
function ObitoProps.KamuiVoidBackdrop(
	orig: Vector3,
	toCFrame: (Vector3, number, number, number, number?) -> CFrame
): Folder
	local folder = Instance.new("Folder")
	folder.Name = "KamuiBackdrop"
	local g = ObitoLayout.DECK_Y
	local black = Color3.fromRGB(2, 3, 5)
	local wallSpecs = {
		{ Pos = Vector3.new(0, g + 80, -470), Size = Vector3.new(1040, 440, 4) },
		{ Pos = Vector3.new(0, g + 80, 290), Size = Vector3.new(1040, 440, 4) },
		{ Pos = Vector3.new(-470, g + 80, -90), Size = Vector3.new(4, 440, 820) },
		{ Pos = Vector3.new(470, g + 80, -90), Size = Vector3.new(4, 440, 820) },
		{ Pos = Vector3.new(0, g + 280, -90), Size = Vector3.new(1040, 4, 820) },
		{ Pos = Vector3.new(0, g - 120, -90), Size = Vector3.new(1040, 4, 820) },
	}
	for i, sp in ipairs(wallSpecs) do
		local panel = Core.MakePart(sp.Size, CFrame.new(orig + sp.Pos), {
			Name = "VoidEnclosure_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = black,
			Reflectance = 0,
			CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false,
		})
		panel.Parent = folder
	end

	-- Siluetas lejanas de grandes bloques Kamui en el horizonte negro
	local distant = {
		{ -230, 56, 110, 42, 36 }, { 235, 62, 125, 44, 38 },
		{ -195, 74, 315, 52, 42 }, { 198, 68, 325, 50, 40 },
		{ -76, 58, 355, 58, 42 }, { 82, 78, 360, 54, 44 },
		{ -245, 44, -20, 46, 36 }, { 248, 48, -15, 44, 38 },
	}
	for _, d in ipairs(distant) do
		ObitoProps.KamuiPrismBlock(toCFrame(orig, d[1], g, d[3], 0), d[4], d[5], d[2], 128, 3).Parent = folder
	end
	return folder
end

-- Barandilla sobria de concreto frío en el borde de la plataforma (sin neón morado)
function ObitoProps.VoidRailing(cf: CFrame, length: number): Model
	local parts: { Instance } = {}
	local rail = Core.MakePart(Vector3.new(1.8, 2.2, length), cf * CFrame.new(0, 1.1, 0), {
		Name = "ConcreteEdgeBlock", Material = Enum.Material.Concrete, Color = Palette.PillarSideMid,
		CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
	})
	local cap = Core.MakePart(Vector3.new(2.1, 0.35, length), cf * CFrame.new(0, 2.38, 0), {
		Name = "ConcreteEdgeCap", Material = Enum.Material.Concrete, Color = Palette.RimHighlight,
	})
	Core.MarkDecorative(cap, false)
	table.insert(parts, rail)
	table.insert(parts, cap)
	return Core.FinalizeModel("VoidRailing", parts, cf)
end

-- Puente sobrio de concreto frío hacia las puertas de habilidad
function ObitoProps.KamuiBridgePath(cf: CFrame, width: number, length: number, accentColor: Color3?): Model
	local parts: { Instance } = {}
	local deck = Core.MakePart(Vector3.new(width, 2.4, length), cf * CFrame.new(0, -1.2, -1.6 - length * 0.5), {
		Name = "BridgeConcreteDeck", Material = Enum.Material.Concrete, Color = Palette.ConcreteTopMid,
		CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
	})
	local under = Core.MakePart(Vector3.new(width - 0.4, 24, length - 0.4), cf * CFrame.new(0, -14.4, -1.6 - length * 0.5), {
		Name = "BridgeMonolithUnder", Material = Enum.Material.Concrete, Color = Palette.PillarSideDark,
	})
	local guide = Core.MakePart(Vector3.new(width * 0.16, 0.14, length * 0.84), cf * CFrame.new(0, 0.08, -1.6 - length * 0.5), {
		Name = "BridgeGuide", Material = Enum.Material.Neon, Color = accentColor or Palette.RimHighlight, Transparency = 0.72,
	})
	Core.MarkDecorative(under, false)
	Core.MarkDecorative(guide, false)
	table.insert(parts, deck)
	table.insert(parts, under)
	table.insert(parts, guide)
	return Core.FinalizeModel("KamuiBridgePath", parts, cf)
end

-- Bahía cerrada mediante un prisma rectangular escalonado de concreto
function ObitoProps.ClosedBayWall(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	table.insert(parts, ObitoProps.KamuiPrismBlock(cf * CFrame.new(0, 0, -4.5), width + 4, 9, 10, 48, 2))
	table.insert(parts, Core.MakePart(Vector3.new(width + 4, 24, 3.5), cf * CFrame.new(0, 12, 0), {
		Name = "ClosedBayBlocker", Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false,
	}))
	return Core.FinalizeModel("ClosedBayWall", parts, cf)
end

function ObitoProps.AbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions): Model
	local mapped = table.clone(opts)
	if opts.Style == "BossObito" then mapped.Style = "Boss" end
	return Core.BuildAbilityDoorGate(cf, mapped, DOOR_THEME)
end

function ObitoProps.EventPlaceholderPad(cf: CFrame, eventKind: ObitoLayout.EventKind, title: string, desc: string): Model
	return Core.BuildEventPlaceholderPad(cf, eventKind, title, desc, Palette.PillarSideDark, Palette.EventGold, Color3.fromRGB(16, 20, 26))
end

-- Portal monolítico de concreto frío hacia la Guerra (Madara) con fragmentos de concreto flotantes
function ObitoProps.MadaraExitPortal(cf: CFrame, opts: PortalOptions?): Model
	return Core.BuildNativeRunicPortal(cf, opts, {
		Name = "MadaraExitPortal",
		TargetStage = "Madara",
		PromptName = "MadaraPortalPrompt",
		TriggerName = "MadaraPortalTrigger",
		BaseLowerColor = Palette.PillarSideDark,
		BaseUpperColor = Palette.PillarSideMid,
		ArchColor = Palette.ConcreteTopShade,
		ArchDarkColor = Palette.PillarSideDark,
		RuneColor = Palette.SharinganAccent,
		PortalActiveColor = Palette.PortalCrimson,
		PortalCoreLight = Color3.fromRGB(255, 214, 198),
		PortalSecondary = Palette.PortalDeep,
		PortalDormant = Palette.PortalDormant,
		SealedLabel = "SELLADO — Derrota a Obito",
		ActiveLabel = "PORTAL ACTIVO — Entra para avanzar",
		StoneMaterial = Enum.Material.Concrete,
		DecorateFrame = function(parts: { Instance }, baseCf: CFrame, archH: number)
			for i = 1, 10 do
				local ang = math.rad(18 + (i - 1) * 16)
				local r = archH * 0.62
				local shard = Core.MakePart(Vector3.new(2.2, 4.4, 2.2), baseCf * CFrame.new(math.cos(ang) * r, archH * 0.48 + math.sin(ang) * r * 0.85, 0.4) * CFrame.Angles(0, 0, ang), {
					Name = "KamuiConcreteShard_" .. tostring(i), Material = Enum.Material.Concrete, Color = Palette.ConcreteTopMid,
				})
				Core.MarkDecorative(shard, false)
				Core.TagFloat(shard, 0.9, 0.85, 0.25, i * 0.6)
				table.insert(parts, shard)
			end
		end,
	})
end

return ObitoProps
