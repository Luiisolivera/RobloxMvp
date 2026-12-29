--!strict
-- Props modulares de bioma para las 8 salas restantes de Zabuza (4 combate + 4 evento).
-- Respeta estrictamente el estilo micro-voxel, presupuesto de luces (<= 8),
-- presupuesto de emisores continuos (Rate <= 5) y cero colisiones/sombras en piezas decorativas.

local NonLinearMapCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local ZabuzaLayout = require(script.Parent:WaitForChild("ZabuzaLayout"))
local Palette = ZabuzaLayout.Palette

local ZabuzaBiomeProps = {}

local function makePart(size: Vector3, cf: CFrame, props: { [string]: any }?): Part
	return NonLinearMapCore.MakePart(size, cf, props)
end

local function makeWedge(size: Vector3, cf: CFrame, props: { [string]: any }?): WedgePart
	return NonLinearMapCore.MakeWedge(size, cf, props)
end

local function markDeco(part: BasePart, castShadow: boolean?)
	NonLinearMapCore.MarkDecorative(part, castShadow)
end

local function finalize(name: string, parts: { Instance }, pivotCf: CFrame): Model
	return NonLinearMapCore.FinalizeModel(name, parts, pivotCf)
end

--------------------------------------------------------------------
-- 1. ALDEA INUNDADA (Combat_PatioCarga)
--------------------------------------------------------------------
function ZabuzaBiomeProps.StiltVillageHouse(cf: CFrame, scale: number?, litWindow: boolean?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	-- 4 pilotes sumergidos hasta el agua oscura
	for _, sx in ipairs({ -5.5, 5.5 }) do
		for _, sz in ipairs({ -4.5, 4.5 }) do
			local stilt = makePart(Vector3.new(1.3 * s, 15 * s, 1.3 * s), cf * CFrame.new(sx * s, -4.5 * s, sz * s), {
				Name = "HouseStilt",
				Material = Enum.Material.Wood,
				Color = Palette.VillagePlankDark,
			})
			markDeco(stilt, false)
			table.insert(parts, stilt)
		end
	end

	-- Porche y cuerpo de madera sobre pilotes
	local porch = makePart(Vector3.new(14.5 * s, 1.1 * s, 13.0 * s), cf * CFrame.new(0, 3.0 * s, 0.8 * s), {
		Name = "HousePorch",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.VillagePlankMid,
	})
	local body = makePart(Vector3.new(12.2 * s, 9.6 * s, 9.8 * s), cf * CFrame.new(0, 8.2 * s, -0.4 * s), {
		Name = "HouseBody",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.VillagePlankLight,
	})
	markDeco(porch, false)
	markDeco(body, true)
	table.insert(parts, porch)
	table.insert(parts, body)

	-- Vigas esquineras + techo inclinado a dos aguas con musgo
	for _, sx in ipairs({ -5.9, 5.9 }) do
		local post = makePart(Vector3.new(1.1 * s, 10.0 * s, 1.1 * s), cf * CFrame.new(sx * s, 8.2 * s, 4.4 * s), {
			Name = "HouseCornerPost",
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodDark,
		})
		markDeco(post, false)
		table.insert(parts, post)
	end

	local roofH = 5.4 * s
	local slopeF = makeWedge(Vector3.new(16.0 * s, roofH, 7.6 * s), cf * CFrame.new(0, 13.0 * s + roofH * 0.5, 3.4 * s) * CFrame.Angles(0, math.rad(180), 0), {
		Name = "HouseRoofFront",
		Material = Enum.Material.Slate,
		Color = Palette.VillageRoof,
	})
	local slopeB = makeWedge(Vector3.new(16.0 * s, roofH, 7.6 * s), cf * CFrame.new(0, 13.0 * s + roofH * 0.5, -4.2 * s), {
		Name = "HouseRoofBack",
		Material = Enum.Material.Slate,
		Color = Palette.SwampWoodDark,
	})
	local ridge = makePart(Vector3.new(16.6 * s, 0.9 * s, 1.1 * s), cf * CFrame.new(0, 13.0 * s + roofH - 0.2, -0.4 * s), {
		Name = "HouseRoofRidge",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	local moss = makePart(Vector3.new(7.4 * s, 0.55 * s, 3.6 * s), cf * CFrame.new(-2.2 * s, 13.0 * s + roofH * 0.56, 3.2 * s), {
		Name = "HouseRoofMoss",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	for _, p in ipairs({ slopeF, slopeB, ridge, moss }) do
		markDeco(p, false)
		table.insert(parts, p)
	end

	-- Puerta corrediza + ventana cálida opcional (sin PointLight)
	local door = makePart(Vector3.new(3.4 * s, 6.2 * s, 0.45 * s), cf * CFrame.new(-2.2 * s, 6.6 * s, 4.65 * s), {
		Name = "HouseDoor",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	markDeco(door, false)
	table.insert(parts, door)

	local win = makePart(Vector3.new(3.0 * s, 2.8 * s, 0.4 * s), cf * CFrame.new(2.8 * s, 8.6 * s, 4.65 * s), {
		Name = if litWindow then "HouseWindowLit" else "HouseWindowDark",
		Material = if litWindow then Enum.Material.Neon else Enum.Material.Slate,
		Color = if litWindow then Color3.fromRGB(242, 168, 76) else Color3.fromRGB(36, 34, 32),
		Transparency = if litWindow then 0.16 else 0,
	})
	markDeco(win, false)
	table.insert(parts, win)
	if litWindow then
		NonLinearMapCore.TagPulse(win, 0.10, 0.28, 1.35, cf.Position.X * 0.11)
	end

	return finalize("StiltVillageHouse", parts, cf)
end

-- PUNTO FOCAL ALDEA INUNDADA: Campanario inclinado (~40 studs) con campana oscilando
function ZabuzaBiomeProps.TiltedBellTower(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local tiltCf = cf * CFrame.Angles(math.rad(-4), 0, math.rad(8))

	local plinth = makePart(Vector3.new(15 * s, 4.5 * s, 15 * s), cf * CFrame.new(0, 1.5 * s, 0), {
		Name = "BellTowerPlinth",
		Material = Enum.Material.Cobblestone,
		Color = Palette.SwampStoneMossy,
	})
	markDeco(plinth, true)
	table.insert(parts, plinth)

	-- 4 pilares de madera altos
	for _, sx in ipairs({ -4.8, 4.8 }) do
		for _, sz in ipairs({ -4.8, 4.8 }) do
			local leg = makePart(Vector3.new(1.5 * s, 30 * s, 1.5 * s), tiltCf * CFrame.new(sx * s, 17 * s, sz * s), {
				Name = "BellTowerLeg",
				Material = Enum.Material.Wood,
				Color = Palette.VillagePlankDark,
			})
			markDeco(leg, true)
			table.insert(parts, leg)
		end
	end

	-- 2 plataformas intermedias y vigas cruzadas
	for i, ly in ipairs({ 14, 24 }) do
		local deck = makePart(Vector3.new(12.2 * s, 0.9 * s, 12.2 * s), tiltCf * CFrame.new(0, ly * s, 0), {
			Name = "BellTowerDeck_" .. tostring(i),
			Material = Enum.Material.WoodPlanks,
			Color = Palette.VillagePlankMid,
		})
		markDeco(deck, false)
		table.insert(parts, deck)
	end

	for _, side in ipairs({ -1, 1 }) do
		local brace = makePart(Vector3.new(0.8 * s, 14 * s, 0.8 * s), tiltCf * CFrame.new(side * 4.8 * s, 9 * s, 0) * CFrame.Angles(math.rad(28), 0, 0), {
			Name = "BellTowerBrace",
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodDark,
		})
		markDeco(brace, false)
		table.insert(parts, brace)
	end

	-- Techo escalonado de madera y teja en punta
	local roofLow = makePart(Vector3.new(16.2 * s, 2.2 * s, 16.2 * s), tiltCf * CFrame.new(0, 32.5 * s, 0), {
		Name = "BellRoofLow",
		Material = Enum.Material.Slate,
		Color = Palette.VillageRoof,
	})
	local roofMid = makePart(Vector3.new(11.4 * s, 2.4 * s, 11.4 * s), tiltCf * CFrame.new(0, 34.8 * s, 0), {
		Name = "BellRoofMid",
		Material = Enum.Material.Slate,
		Color = Palette.VillageRoof,
	})
	local roofTop = makePart(Vector3.new(6.2 * s, 3.0 * s, 6.2 * s), tiltCf * CFrame.new(0, 37.5 * s, 0), {
		Name = "BellRoofTop",
		Material = Enum.Material.Slate,
		Color = Palette.SwampWoodDark,
	})
	local spire = makePart(Vector3.new(0.9 * s, 4.8 * s, 0.9 * s), tiltCf * CFrame.new(0, 40.8 * s, 0), {
		Name = "BellSpire",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	for _, p in ipairs({ roofLow, roofMid, roofTop, spire }) do
		markDeco(p, false)
		table.insert(parts, p)
	end

	-- Campana pesada de bronce oscuro oscilando con AmbientSway
	local bellPivot = tiltCf * CFrame.new(0, 30.8 * s, 0)
	local hanger = makePart(Vector3.new(0.7 * s, 2.2 * s, 0.7 * s), bellPivot * CFrame.new(0, -1.1 * s, 0), {
		Name = "BellHanger",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	local bellBody = makePart(Vector3.new(4.4 * s, 4.6 * s, 4.6 * s), bellPivot * CFrame.new(0, -4.0 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BellBody",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(116, 102, 72),
	})
	local bellRim = makePart(Vector3.new(1.0 * s, 5.6 * s, 5.6 * s), bellPivot * CFrame.new(0, -6.0 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BellRim",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(92, 82, 58),
	})
	for _, p in ipairs({ hanger, bellBody, bellRim }) do
		markDeco(p, false)
	end
	local bellModel = finalize("SwayingTowerBell", { hanger, bellBody, bellRim }, bellPivot)
	NonLinearMapCore.TagSway(bellModel, "Z", 6.5, 1.05, 0.4, 0)
	table.insert(parts, bellModel)

	return finalize("TiltedBellTower", parts, cf)
end

-- Ropa tendida entre dos postes con telas ondeando (AmbientSway)
function ZabuzaBiomeProps.HangingClothesline(cf: CFrame, length: number?): Model
	local len = length or 20
	local parts: { Instance } = {}
	local half = len * 0.5
	local ropeY = 12.5

	for _, sx in ipairs({ -half, half }) do
		local post = makePart(Vector3.new(0.85, ropeY + 1.5, 0.85), cf * CFrame.new(sx, (ropeY + 1.5) * 0.5, 0), {
			Name = "ClotheslinePost",
			Material = Enum.Material.Wood,
			Color = Palette.VillagePlankDark,
		})
		markDeco(post, false)
		table.insert(parts, post)
	end

	local rope = makePart(Vector3.new(len, 0.22, 0.22), cf * CFrame.new(0, ropeY, 0), {
		Name = "ClotheslineRope",
		Material = Enum.Material.Fabric,
		Color = Palette.SwampRope,
	})
	markDeco(rope, false)
	table.insert(parts, rope)

	local clothColors = {
		Color3.fromRGB(196, 184, 162),
		Color3.fromRGB(128, 146, 152),
		Color3.fromRGB(168, 118, 92),
		Color3.fromRGB(142, 134, 118),
	}
	local count = math.max(3, math.floor(len / 5))
	for i = 1, count do
		local cx = -half + 2.6 + ((len - 5.2) * (i - 1) / math.max(1, count - 1))
		local ch = 3.2 + (i % 2) * 1.1
		local cw = 2.6 + (i % 3) * 0.45
		local pivot = cf * CFrame.new(cx, ropeY - 0.1, 0)
		local cloth = makePart(Vector3.new(cw, ch, 0.2), pivot * CFrame.new(0, -ch * 0.5, 0), {
			Name = "LaundryCloth_" .. tostring(i),
			Material = Enum.Material.Fabric,
			Color = clothColors[((i - 1) % #clothColors) + 1],
		})
		markDeco(cloth, false)
		local cm = finalize("SwayingLaundry_" .. tostring(i), { cloth }, pivot)
		NonLinearMapCore.TagSway(cm, "X", 9.0, 1.7 + (i % 3) * 0.25, i * 0.85, 0)
		table.insert(parts, cm)
	end

	return finalize("HangingClothesline", parts, cf)
end

--------------------------------------------------------------------
-- 2. BOSQUE DE ÁRBOLES MUERTOS (Combat_RotondaPilares)
--------------------------------------------------------------------
-- PUNTO FOCAL BOSQUE MUERTO: Árbol gigante muerto (~48 studs) con ramas nudosas y raíces enormes
function ZabuzaBiomeProps.GiantDeadSwampTree(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local trunkLow = makePart(Vector3.new(10.5 * s, 20 * s, 10.5 * s), cf * CFrame.new(0, 9.5 * s, 0), {
		Name = "GiantTrunkLower",
		Material = Enum.Material.Wood,
		Color = Palette.DeadwoodBark,
	})
	local trunkMid = makePart(Vector3.new(7.4 * s, 18 * s, 7.4 * s), cf * CFrame.new(0.8 * s, 25 * s, -0.6 * s) * CFrame.Angles(math.rad(-4), math.rad(14), math.rad(5)), {
		Name = "GiantTrunkMid",
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(76, 78, 86),
	})
	local trunkTop = makePart(Vector3.new(4.2 * s, 14 * s, 4.2 * s), cf * CFrame.new(1.8 * s, 39 * s, -1.2 * s) * CFrame.Angles(math.rad(-9), 0, math.rad(10)), {
		Name = "GiantTrunkTop",
		Material = Enum.Material.Wood,
		Color = Palette.DeadwoodBark,
	})
	markDeco(trunkLow, true)
	markDeco(trunkMid, true)
	markDeco(trunkTop, false)
	table.insert(parts, trunkLow)
	table.insert(parts, trunkMid)
	table.insert(parts, trunkTop)

	-- Raíces masivas saliendo hacia el agua oscura
	for i = 0, 4 do
		local ang = math.rad(i * 72 + 12)
		local root = makePart(Vector3.new(3.2 * s, 4.2 * s, 18 * s), cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 2.2 * s, 9.5 * s) * CFrame.Angles(math.rad(28), 0, 0), {
			Name = "GiantRoot_" .. tostring(i + 1),
			Material = Enum.Material.Wood,
			Color = Palette.DeadwoodBark,
		})
		markDeco(root, false)
		table.insert(parts, root)
	end

	-- Ramas retorcidas y horquillas secundarias hacia fuera (silueta orgánica contra la niebla azulada)
	for i, br in ipairs({
		{ -10.5, 29, 3.5, 22, 2.5, 48, 16 },
		{ 11.5, 33, -2.5, 24, 2.3, -52, -14 },
		{ -8.5, 39, -4.5, 19, 1.8, 58, -22 },
		{ 9.5, 42, 3.0, 17, 1.6, -46, 20 },
		{ 1.5, 46, -1.0, 14, 1.4, 42, 28 },
	}) do
		local b = makePart(Vector3.new(br[5] * s, br[4] * s, br[5] * s), cf * CFrame.new(br[1] * s, br[2] * s, br[3] * s) * CFrame.Angles(math.rad(br[7]), 0, math.rad(br[6])), {
			Name = "DeadBranch_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = Color3.fromRGB(72, 76, 84),
		})
		markDeco(b, false)
		table.insert(parts, b)
	end
	for i, tw in ipairs({
		{ -18.5, 37, 5.5, 11, 1.0, 62, 24 },
		{ 19.5, 41, -4.0, 10, 0.95, -60, -18 },
		{ -14.5, 46, -6.5, 9, 0.85, 44, -30 },
	}) do
		local twig = makePart(Vector3.new(tw[5] * s, tw[4] * s, tw[5] * s), cf * CFrame.new(tw[1] * s, tw[2] * s, tw[3] * s) * CFrame.Angles(math.rad(tw[7]), 0, math.rad(tw[6])), {
			Name = "DeadBranchFork_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = Color3.fromRGB(84, 88, 98),
		})
		markDeco(twig, false)
		table.insert(parts, twig)
	end

	-- Hongos/esporas bioluminiscentes sutiles en la corteza (sin PointLight)
	for i, sp in ipairs({
		{ -4.8, 11, 2.6, 2.2 },
		{ 4.6, 16, 2.2, 1.8 },
		{ -2.6, 24, 3.4, 1.6 },
	}) do
		local fungus = makePart(Vector3.new(sp[4] * s, 0.55 * s, sp[4] * s), cf * CFrame.new(sp[1] * s, sp[2] * s, sp[3] * s), {
			Name = "GlowShelfFungus_" .. tostring(i),
			Material = Enum.Material.Neon,
			Color = Palette.DeadwoodSpore,
			Transparency = 0.25,
		})
		markDeco(fungus, false)
		NonLinearMapCore.TagPulse(fungus, 0.18, 0.45, 1.2, i * 1.4)
		table.insert(parts, fungus)
	end

	return finalize("GiantDeadSwampTree", parts, cf)
end

-- Árbol muerto secundario de borde
function ZabuzaBiomeProps.DeadTreeSilhouette(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local trunk = makePart(Vector3.new(3.2 * s, 22 * s, 3.2 * s), cf * CFrame.new(0, 10 * s, 0) * CFrame.Angles(0, 0, math.rad(5)), {
		Name = "DeadTrunk",
		Material = Enum.Material.Wood,
		Color = Palette.DeadwoodBark,
	})
	markDeco(trunk, false)
	table.insert(parts, trunk)

	for i, b in ipairs({
		{ -3.2, 15, 0.6, 10, 1.4, -36 },
		{ 3.0, 18, -0.5, 9, 1.2, 34 },
		{ -1.8, 22, 0.4, 7.5, 0.9, -24 },
	}) do
		local branch = makePart(Vector3.new(b[5] * s, b[4] * s, b[5] * s), cf * CFrame.new(b[1] * s, b[2] * s, b[3] * s) * CFrame.Angles(0, 0, math.rad(b[6])), {
			Name = "DeadTwig_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = Color3.fromRGB(78, 84, 92),
		})
		markDeco(branch, false)
		table.insert(parts, branch)
	end

	return finalize("DeadTreeSilhouette", parts, cf)
end

-- Arco de raíces gigantes en los bordes (sin bloquear centro)
function ZabuzaBiomeProps.GiantRootArch(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local legL = makePart(Vector3.new(2.8 * s, 11 * s, 2.8 * s), cf * CFrame.new(-4.8 * s, 4.5 * s, 0) * CFrame.Angles(0, 0, math.rad(-24)), {
		Name = "RootArchLeft",
		Material = Enum.Material.Wood,
		Color = Palette.DeadwoodBark,
	})
	local legR = makePart(Vector3.new(2.8 * s, 10 * s, 2.8 * s), cf * CFrame.new(4.8 * s, 4.0 * s, 0) * CFrame.Angles(0, 0, math.rad(28)), {
		Name = "RootArchRight",
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(74, 76, 84),
	})
	local bridge = makePart(Vector3.new(10.5 * s, 2.4 * s, 2.6 * s), cf * CFrame.new(0, 8.6 * s, 0) * CFrame.Angles(0, 0, math.rad(6)), {
		Name = "RootArchSpan",
		Material = Enum.Material.Wood,
		Color = Palette.DeadwoodBark,
	})
	local moss = makePart(Vector3.new(7.4 * s, 0.7 * s, 2.2 * s), cf * CFrame.new(0, 10.0 * s, 0), {
		Name = "RootArchMoss",
		Material = Enum.Material.Grass,
		Color = Color3.fromRGB(64, 92, 86),
	})
	for _, p in ipairs({ legL, legR, bridge, moss }) do
		markDeco(p, false)
		table.insert(parts, p)
	end
	return finalize("GiantRootArch", parts, cf)
end

-- Emisor suave de esporas azuladas flotando (Rate <= 5)
function ZabuzaBiomeProps.SporeDriftEmitter(cf: CFrame, areaSize: Vector3, rate: number?): Model
	return NonLinearMapCore.CreateAmbientEmitter(
		cf,
		areaSize,
		Color3.fromRGB(164, 224, 250),
		Color3.fromRGB(98, 162, 208),
		math.clamp(rate or 4, 1, 5),
		0.38,
		0.4,
		1.4,
		4.0,
		7.0,
		0.88
	)
end

--------------------------------------------------------------------
-- 3. RUINAS DE PIEDRA (Combat_RuinaQuebrada)
--------------------------------------------------------------------
-- PUNTO FOCAL RUINAS: Estatua guardiana gigante partida (~34 studs)
function ZabuzaBiomeProps.SplitGuardianStatue(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local pedestal = makePart(Vector3.new(18 * s, 5.0 * s, 14 * s), cf * CFrame.new(0, 2.2 * s, 0), {
		Name = "StatuePedestal",
		Material = Enum.Material.Cobblestone,
		Color = Palette.RuinSlabDark,
	})
	local lowerBody = makePart(Vector3.new(11 * s, 12 * s, 8.5 * s), cf * CFrame.new(-1.2 * s, 10.5 * s, 0), {
		Name = "StatueLowerBody",
		Material = Enum.Material.Rock,
		Color = Palette.RuinSlabMid,
	})
	local shoulderLeft = makePart(Vector3.new(5.5 * s, 8.5 * s, 6.8 * s), cf * CFrame.new(-4.8 * s, 19.5 * s, 0.2 * s) * CFrame.Angles(0, 0, math.rad(-8)), {
		Name = "StatueStandingHalf",
		Material = Enum.Material.Rock,
		Color = Palette.RuinSlabLight,
	})
	-- Mitad superior caída y partida sobre el pedestal
	local fallenTorso = makePart(Vector3.new(7.5 * s, 7.2 * s, 6.4 * s), cf * CFrame.new(7.2 * s, 5.8 * s, 3.2 * s) * CFrame.Angles(math.rad(18), math.rad(28), math.rad(-54)), {
		Name = "StatueFallenTorso",
		Material = Enum.Material.Rock,
		Color = Palette.RuinSlabMid,
	})
	local fallenHead = makePart(Vector3.new(4.8 * s, 5.4 * s, 4.8 * s), cf * CFrame.new(11.5 * s, 2.8 * s, 5.6 * s) * CFrame.Angles(math.rad(24), math.rad(-35), math.rad(68)), {
		Name = "StatueFallenHead",
		Material = Enum.Material.Slate,
		Color = Palette.RuinSlabLight,
	})
	-- Mitad del rostro que sigue erguida + espada monolítica clavada
	local blade = makePart(Vector3.new(1.8 * s, 24 * s, 0.8 * s), cf * CFrame.new(-9.6 * s, 13 * s, 2.2 * s) * CFrame.Angles(0, math.rad(12), math.rad(12)), {
		Name = "StatueStoneBlade",
		Material = Enum.Material.Slate,
		Color = Color3.fromRGB(92, 98, 106),
	})
	local mossA = makePart(Vector3.new(6.8 * s, 0.8 * s, 5.2 * s), cf * CFrame.new(-4.8 * s, 24.0 * s, 0.2 * s), {
		Name = "StatueMossTop",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	local mossB = makePart(Vector3.new(8.2 * s, 0.65 * s, 6.0 * s), cf * CFrame.new(4.2 * s, 5.0 * s, 2.0 * s), {
		Name = "StatueMossPedestal",
		Material = Enum.Material.LeafyGrass,
		Color = Palette.SwampMossLight,
	})
	for _, p in ipairs({ pedestal, lowerBody, shoulderLeft, fallenTorso, fallenHead, blade, mossA, mossB }) do
		markDeco(p, p == pedestal or p == lowerBody or p == shoulderLeft)
		table.insert(parts, p)
	end

	return finalize("SplitGuardianStatue", parts, cf)
end

-- Puente de piedra colapsado cayendo hacia el agua desde los bordes
function ZabuzaBiomeProps.CollapsedStoneBridge(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}
	local segA = makePart(Vector3.new(width, 2.8, length * 0.48), cf * CFrame.new(0, -1.6, length * 0.22) * CFrame.Angles(math.rad(-8), 0, 0), {
		Name = "CollapsedSpanA",
		Material = Enum.Material.Cobblestone,
		Color = Palette.RuinSlabMid,
	})
	local segB = makePart(Vector3.new(width * 0.88, 2.4, length * 0.44), cf * CFrame.new(1.2, -5.8, -length * 0.22) * CFrame.Angles(math.rad(-26), math.rad(6), math.rad(5)), {
		Name = "CollapsedSpanB",
		Material = Enum.Material.Cobblestone,
		Color = Palette.RuinSlabDark,
	})
	local rubble = makePart(Vector3.new(width * 0.65, 2.2, 4.2), cf * CFrame.new(-1.8, -8.8, -length * 0.42) * CFrame.Angles(math.rad(14), math.rad(-18), 0), {
		Name = "CollapsedRubble",
		Material = Enum.Material.Rock,
		Color = Palette.RuinSlabDark,
	})
	for _, p in ipairs({ segA, segB, rubble }) do
		markDeco(p, false)
		table.insert(parts, p)
	end
	return finalize("CollapsedStoneBridge", parts, cf)
end

-- Estandarte gris rasgado ondeando en el viento
function ZabuzaBiomeProps.TatteredRuinBanner(cf: CFrame, height: number?): Model
	local h = height or 18
	local parts: { Instance } = {}
	local pole = makePart(Vector3.new(0.85, h, 0.85), cf * CFrame.new(0, h * 0.5, 0), {
		Name = "RuinBannerPole",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	local arm = makePart(Vector3.new(4.8, 0.55, 0.55), cf * CFrame.new(2.2, h - 1.2, 0), {
		Name = "RuinBannerArm",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	markDeco(pole, false)
	markDeco(arm, false)
	table.insert(parts, pole)
	table.insert(parts, arm)

	local pivot = cf * CFrame.new(2.3, h - 1.5, 0)
	local cloth = makePart(Vector3.new(3.6, 8.6, 0.25), pivot * CFrame.new(0, -4.3, 0), {
		Name = "RuinBannerCloth",
		Material = Enum.Material.Fabric,
		Color = Palette.RuinBanner,
	})
	local tear = makeWedge(Vector3.new(0.25, 3.8, 2.2), pivot * CFrame.new(-0.7, -10.5, 0) * CFrame.Angles(0, math.rad(90), math.rad(180)), {
		Name = "RuinBannerTear",
		Material = Enum.Material.Fabric,
		Color = Color3.fromRGB(72, 82, 92),
	})
	markDeco(cloth, false)
	markDeco(tear, false)
	local flagModel = finalize("SwayingRuinFlag", { cloth, tear }, pivot)
	NonLinearMapCore.TagSway(flagModel, "X", 8.0, 1.65, (cf.Position.X + cf.Position.Z) * 0.08, 0)
	table.insert(parts, flagModel)

	return finalize("TatteredRuinBanner", parts, cf)
end

--------------------------------------------------------------------
-- 4. ESCLUSA DE LA CASCADA (Combat_EsclusaTorii)
--------------------------------------------------------------------
-- PUNTO FOCAL ESCLUSA: Represa de piedra con cascada de Beams + espuma + 1 emisor suave
function ZabuzaBiomeProps.SluiceDamWaterfall(cf: CFrame, width: number, height: number): Model
	local parts: { Instance } = {}

	local damWall = makePart(Vector3.new(width, height + 10, 12), cf * CFrame.new(0, (height - 10) * 0.5, 0), {
		Name = "SluiceDamWall",
		Material = Enum.Material.Cobblestone,
		Color = Palette.SluiceSlabDark,
	})
	markDeco(damWall, false)
	table.insert(parts, damWall)

	-- Contrafuertes de piedra flanqueando el vertedero
	for _, side in ipairs({ -1, 1 }) do
		local buttress = makePart(Vector3.new(6.8, height + 14, 15), cf * CFrame.new(side * (width * 0.36), (height - 8) * 0.5, 2.0), {
			Name = "SluiceButtress",
			Material = Enum.Material.Rock,
			Color = Palette.SluiceSlabMid,
		})
		local moss = makePart(Vector3.new(6.4, 1.2, 14), cf * CFrame.new(side * (width * 0.36), height + 3.2, 2.0), {
			Name = "SluiceButtressMoss",
			Material = Enum.Material.Grass,
			Color = Palette.SwampMoss,
		})
		markDeco(buttress, false)
		markDeco(moss, false)
		table.insert(parts, buttress)
		table.insert(parts, moss)
	end

	-- Cortina translúcida de agua + 3 Beams brillantes verticales (cero coste alto de partículas)
	local fallW = width * 0.56
	local sheet = makePart(Vector3.new(fallW, height + 6, 1.6), cf * CFrame.new(0, (height - 6) * 0.5, 6.4), {
		Name = "WaterfallSheet",
		Material = Enum.Material.Glass,
		Color = Color3.fromRGB(116, 206, 224),
		Transparency = 0.38,
	})
	markDeco(sheet, false)
	table.insert(parts, sheet)

	-- Labio oscuro en la coronación + 3 franjas verticales de espuma pulsante (0 luces / 0 emisores extra)
	local crestLip = makePart(Vector3.new(fallW + 4, 2.2, 4.2), cf * CFrame.new(0, height + 1.2, 5.4), {
		Name = "WaterfallCrestLip",
		Material = Enum.Material.Cobblestone,
		Color = Palette.SluiceSlabDark,
	})
	markDeco(crestLip, false)
	table.insert(parts, crestLip)

	for i, fx in ipairs({ -fallW * 0.28, 0.2, fallW * 0.29 }) do
		local streakW = if i == 2 then 2.8 else 1.8
		local streak = makePart(Vector3.new(streakW, height + 5, 0.45), cf * CFrame.new(fx, (height - 5) * 0.5, 7.35), {
			Name = "WaterfallFoamStreak_" .. tostring(i),
			Material = Enum.Material.Neon,
			Color = Palette.WaterfallFoam,
			Transparency = 0.42,
		})
		markDeco(streak, false)
		NonLinearMapCore.TagPulse(streak, 0.30, 0.58, 2.6 + i * 0.4, i * 1.1)
		table.insert(parts, streak)
	end

	local model = finalize("SluiceDamWaterfall", parts, cf)
	for _, ox in ipairs({ -fallW * 0.32, 0, fallW * 0.32 }) do
		local topPos = (cf * CFrame.new(ox, height + 2, 7.6)).Position
		local botPos = (cf * CFrame.new(ox, -10, 8.2)).Position
		NonLinearMapCore.CreateLightShaftBeam(model, topPos, botPos, 4.6, 6.2, Palette.WaterfallFoam, 0.44, ox * 0.2)
	end

	-- Espuma en la base de la caída
	local foam = makePart(Vector3.new(fallW + 8, 1.6, 7.5), cf * CFrame.new(0, -8.5, 9.2), {
		Name = "WaterfallFoamPool",
		Material = Enum.Material.Neon,
		Color = Palette.WaterfallFoam,
		Transparency = 0.55,
	})
	markDeco(foam, false)
	NonLinearMapCore.TagPulse(foam, 0.42, 0.68, 2.2, 0.5)
	foam.Parent = model

	-- 1 único emisor ligero de rocío en la base (Rate = 5)
	local spray = NonLinearMapCore.CreateAmbientEmitter(
		cf * CFrame.new(0, -3.5, 10.0),
		Vector3.new(fallW, 8, 8),
		Palette.WaterfallFoam,
		Color3.fromRGB(142, 214, 228),
		5,
		1.4,
		1.5,
		3.6,
		2.0,
		3.8,
		0.25
	)
	spray.Name = "WaterfallSprayEmitter"
	spray.Parent = model

	return model
end

-- Rueda de madera giratoria (AmbientSpin en cliente)
function ZabuzaBiomeProps.SpinningWaterwheel(cf: CFrame, radius: number?): Model
	local r = radius or 10
	local wheelParts: { Instance } = {}

	local hub = makePart(Vector3.new(3.6, 2.6, 2.6), cf * CFrame.Angles(0, 0, math.rad(0)), {
		Name = "WheelHub",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	markDeco(hub, false)
	table.insert(wheelParts, hub)

	for i = 0, 7 do
		local ang = (i / 8) * math.pi * 2
		local spoke = makePart(Vector3.new(1.1, r * 2.0, 1.1), cf * CFrame.Angles(ang, 0, 0), {
			Name = "WheelSpoke_" .. tostring(i + 1),
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodOld,
		})
		local paddle = makePart(Vector3.new(3.2, 0.7, 2.2), cf * CFrame.Angles(ang, 0, 0) * CFrame.new(0, r, 0), {
			Name = "WheelPaddle_" .. tostring(i + 1),
			Material = Enum.Material.WoodPlanks,
			Color = Palette.VillagePlankDark,
		})
		markDeco(spoke, false)
		markDeco(paddle, false)
		table.insert(wheelParts, spoke)
		table.insert(wheelParts, paddle)
	end

	local spinningWheel = finalize("WaterwheelRotor", wheelParts, cf)
	NonLinearMapCore.TagSpin(spinningWheel, "X", 0.55, 0)

	local support = makePart(Vector3.new(2.2, r * 1.4, 2.4), cf * CFrame.new(-2.8, -r * 0.55, 0), {
		Name = "WheelSupportPost",
		Material = Enum.Material.Cobblestone,
		Color = Palette.SluiceSlabDark,
	})
	markDeco(support, false)

	return finalize("SpinningWaterwheel", { spinningWheel, support }, cf)
end

--------------------------------------------------------------------
-- 5. SANTUARIO DE VELAS (Event_SantuarioNiebla)
--------------------------------------------------------------------
function ZabuzaBiomeProps.CandleCluster(cf: CFrame, count: number?): Model
	local n = math.clamp(count or 5, 3, 7)
	local parts: { Instance } = {}

	local base = makePart(Vector3.new(0.24, 3.2, 3.2), cf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CandleStoneTray",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.ShrineStoneDark,
	})
	markDeco(base, false)
	table.insert(parts, base)

	for i = 1, n do
		local ang = (i / n) * math.pi * 2
		local rad = if i == 1 then 0 else 0.95
		local h = 0.8 + (i % 3) * 0.45
		local cx, cz = math.cos(ang) * rad, math.sin(ang) * rad
		local wax = makePart(Vector3.new(h, 0.36, 0.36), cf * CFrame.new(cx, 0.24 + h * 0.5, cz) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "CandleWax_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(238, 224, 188),
		})
		local flame = makePart(Vector3.new(0.24, 0.42, 0.24), cf * CFrame.new(cx, 0.24 + h + 0.22, cz), {
			Name = "CandleFlame_" .. tostring(i),
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 206, 108),
			Transparency = 0.1,
		})
		markDeco(wax, false)
		markDeco(flame, false)
		NonLinearMapCore.TagPulse(flame, 0.05, 0.28, 3.2, i * 0.9)
		table.insert(parts, wax)
		table.insert(parts, flame)
	end

	return finalize("CandleCluster", parts, cf)
end

-- Arco sagrado con campanillas colgando (AmbientSway)
function ZabuzaBiomeProps.ShrineWindChimeArch(cf: CFrame, width: number?): Model
	local w = width or 24
	local h = 19
	local parts: { Instance } = {}

	for _, side in ipairs({ -1, 1 }) do
		local col = makePart(Vector3.new(2.6, h, 2.6), cf * CFrame.new(side * (w * 0.46), h * 0.5, 0), {
			Name = "ShrineArchPillar",
			Material = Enum.Material.Cobblestone,
			Color = Palette.ShrineStoneMid,
		})
		markDeco(col, true)
		table.insert(parts, col)
	end

	local beam = makePart(Vector3.new(w + 6, 2.2, 3.2), cf * CFrame.new(0, h + 0.6, 0), {
		Name = "ShrineArchBeam",
		Material = Enum.Material.Cobblestone,
		Color = Palette.ShrineStoneDark,
	})
	local cap = makePart(Vector3.new(w + 9, 1.4, 4.0), cf * CFrame.new(0, h + 2.2, 0), {
		Name = "ShrineArchCap",
		Material = Enum.Material.Slate,
		Color = Palette.ShrineStoneLight,
	})
	markDeco(beam, false)
	markDeco(cap, false)
	table.insert(parts, beam)
	table.insert(parts, cap)

	-- 4 campanillas colgando del travesaño
	for i, ox in ipairs({ -w * 0.28, -w * 0.1, w * 0.1, w * 0.28 }) do
		local pivot = cf * CFrame.new(ox, h - 0.5, 0)
		local cord = makePart(Vector3.new(0.18, 2.2, 0.18), pivot * CFrame.new(0, -1.1, 0), {
			Name = "ChimeCord_" .. tostring(i),
			Material = Enum.Material.Fabric,
			Color = Palette.SwampRope,
		})
		local bell = makePart(Vector3.new(1.1, 1.4, 1.1), pivot * CFrame.new(0, -2.6, 0), {
			Name = "ChimeBell_" .. tostring(i),
			Material = Enum.Material.Metal,
			Color = Palette.RelicGold,
		})
		local tag = makePart(Vector3.new(0.75, 2.1, 0.16), pivot * CFrame.new(0, -4.4, 0), {
			Name = "ChimePaper_" .. tostring(i),
			Material = Enum.Material.Fabric,
			Color = Color3.fromRGB(238, 224, 184),
		})
		for _, p in ipairs({ cord, bell, tag }) do
			markDeco(p, false)
		end
		local chimeModel = finalize("WindChime_" .. tostring(i), { cord, bell, tag }, pivot)
		NonLinearMapCore.TagSway(chimeModel, "Z", 7.5, 1.9 + i * 0.2, i * 1.1, 0)
		table.insert(parts, chimeModel)
	end

	return finalize("ShrineWindChimeArch", parts, cf)
end

--------------------------------------------------------------------
-- 6. BARCA DEL MERCADER (Event_Mercader)
--------------------------------------------------------------------
-- PUNTO FOCAL MERCADER: Barca-tienda con toldo rojizo y mercancía colgando
function ZabuzaBiomeProps.MerchantShopBoat(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local hull = makePart(Vector3.new(13 * s, 4.2 * s, 26 * s), cf * CFrame.new(0, 1.8 * s, 0), {
		Name = "MerchantHull",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.MerchantWoodDark,
	})
	local bow = makeWedge(Vector3.new(12.2 * s, 4.6 * s, 7.5 * s), cf * CFrame.new(0, 2.2 * s, 16.5 * s), {
		Name = "MerchantBow",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.MerchantWoodMid,
	})
	local deck = makePart(Vector3.new(12.0 * s, 0.9 * s, 24 * s), cf * CFrame.new(0, 4.1 * s, 0), {
		Name = "MerchantDeck",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.MerchantWoodLight,
	})
	markDeco(hull, true)
	markDeco(bow, false)
	markDeco(deck, false)
	table.insert(parts, hull)
	table.insert(parts, bow)
	table.insert(parts, deck)

	-- 4 postes + toldo rayado rojizo
	for _, sx in ipairs({ -5.2, 5.2 }) do
		for _, sz in ipairs({ -8.0, 8.0 }) do
			local post = makePart(Vector3.new(0.85 * s, 9.2 * s, 0.85 * s), cf * CFrame.new(sx * s, 8.8 * s, sz * s), {
				Name = "AwningPost",
				Material = Enum.Material.Wood,
				Color = Palette.SwampWoodDark,
			})
			markDeco(post, false)
			table.insert(parts, post)
		end
	end

	for i = 0, 4 do
		local sz = -8.0 + i * 4.0
		local stripe = makePart(Vector3.new(13.8 * s, 0.55 * s, 4.0 * s), cf * CFrame.new(0, 13.6 * s, sz * s) * CFrame.Angles(0, 0, math.rad(8)), {
			Name = "AwningStripe_" .. tostring(i + 1),
			Material = Enum.Material.Fabric,
			Color = if i % 2 == 0 then Color3.fromRGB(168, 62, 54) else Color3.fromRGB(224, 198, 162),
		})
		markDeco(stripe, false)
		table.insert(parts, stripe)
	end

	-- Cajas, vasijas y mercancía sobre la cubierta
	for i, crate in ipairs({
		{ -2.8, 5.6, -3.5, 2.8, 2.4, 2.8 },
		{ 2.6, 5.8, -1.8, 3.0, 2.8, 2.4 },
		{ 0, 5.4, 5.2, 4.2, 2.0, 2.4 },
	}) do
		local c = makePart(Vector3.new(crate[4] * s, crate[5] * s, crate[6] * s), cf * CFrame.new(crate[1] * s, crate[2] * s, crate[3] * s), {
			Name = "MerchantGoods_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = if i % 2 == 0 then Palette.MerchantWoodLight else Palette.SwampRope,
		})
		markDeco(c, false)
		table.insert(parts, c)
	end

	-- Faroles/amuletos de mercancía colgando del borde del toldo (AmbientSway, sin PointLight)
	for i, gz in ipairs({ -5.5, 0, 5.5 }) do
		local pivot = cf * CFrame.new(6.4 * s, 12.6 * s, gz * s)
		local stringPart = makePart(Vector3.new(0.18, 1.8 * s, 0.18), pivot * CFrame.new(0, -0.9 * s, 0), {
			Name = "GoodsRope_" .. tostring(i),
			Material = Enum.Material.Fabric,
			Color = Palette.SwampRope,
		})
		local charm = makePart(Vector3.new(1.2 * s, 1.6 * s, 1.2 * s), pivot * CFrame.new(0, -2.5 * s, 0), {
			Name = "HangingMerchantLantern_" .. tostring(i),
			Material = Enum.Material.Neon,
			Color = if i == 2 then Color3.fromRGB(255, 198, 118) else Color3.fromRGB(238, 114, 86),
			Transparency = 0.18,
		})
		markDeco(stringPart, false)
		markDeco(charm, false)
		local hm = finalize("HangingGoods_" .. tostring(i), { stringPart, charm }, pivot)
		NonLinearMapCore.TagSway(hm, "X", 6.5, 1.55, i * 1.1, 0)
		table.insert(parts, hm)
	end

	local boatModel = finalize("MerchantShopBoat", parts, cf)
	NonLinearMapCore.TagFloat(boatModel, 0.24, 0.9, 0.0, 0.5)
	return boatModel
end

--------------------------------------------------------------------
-- 7. CABAÑA DE LA FOGATA (Event_RefugioAliado)
--------------------------------------------------------------------
-- PUNTO FOCAL CABAÑA: Cabaña acogedora de madera al borde del claro circular
function ZabuzaBiomeProps.SwampRefugeCabin(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local base = makePart(Vector3.new(18 * s, 2.2 * s, 13 * s), cf * CFrame.new(0, 1.1 * s, 0), {
		Name = "CabinBase",
		Material = Enum.Material.Cobblestone,
		Color = Palette.SwampStoneMossy,
	})
	local walls = makePart(Vector3.new(16 * s, 10.2 * s, 11 * s), cf * CFrame.new(0, 7.2 * s, -0.4 * s), {
		Name = "CabinWalls",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.CabinWoodDeck,
	})
	local roofF = makeWedge(Vector3.new(20 * s, 6.2 * s, 8.2 * s), cf * CFrame.new(0, 15.2 * s, 3.6 * s) * CFrame.Angles(0, math.rad(180), 0), {
		Name = "CabinRoofFront",
		Material = Enum.Material.Slate,
		Color = Palette.VillageRoof,
	})
	local roofB = makeWedge(Vector3.new(20 * s, 6.2 * s, 8.2 * s), cf * CFrame.new(0, 15.2 * s, -4.6 * s), {
		Name = "CabinRoofBack",
		Material = Enum.Material.Slate,
		Color = Palette.SwampWoodDark,
	})
	local cabinRidge = makePart(Vector3.new(20.6 * s, 0.9 * s, 1.1 * s), cf * CFrame.new(0, 18.1 * s, -0.5 * s), {
		Name = "CabinRoofRidge",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	markDeco(cabinRidge, false)
	table.insert(parts, cabinRidge)
	local win = makePart(Vector3.new(3.8 * s, 3.2 * s, 0.45 * s), cf * CFrame.new(4.2 * s, 8.0 * s, 5.15 * s), {
		Name = "CabinLitWindow",
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 192, 102),
		Transparency = 0.14,
	})
	local door = makePart(Vector3.new(3.6 * s, 6.6 * s, 0.5 * s), cf * CFrame.new(-3.2 * s, 5.5 * s, 5.15 * s), {
		Name = "CabinDoor",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	local chimney = makePart(Vector3.new(2.8 * s, 8.5 * s, 2.8 * s), cf * CFrame.new(-5.8 * s, 16.5 * s, -2.5 * s), {
		Name = "CabinChimney",
		Material = Enum.Material.Cobblestone,
		Color = Palette.SwampStoneMossy,
	})
	for _, p in ipairs({ base, walls, roofF, roofB, win, door, chimney }) do
		markDeco(p, p == walls or p == base)
		table.insert(parts, p)
	end
	NonLinearMapCore.TagPulse(win, 0.10, 0.24, 1.4, 0.6)

	return finalize("SwampRefugeCabin", parts, cf)
end

-- Fogata con olla de hierro humeante (1 único emisor de vapor Rate=5 y 1 PointLight suave opcional <= 0.95)
function ZabuzaBiomeProps.CampfireCauldronRig(cf: CFrame, withLight: boolean?): Model
	local parts: { Instance } = {}

	-- Piedras en círculo
	for i = 0, 7 do
		local ang = (i / 8) * math.pi * 2
		local stone = makePart(Vector3.new(1.2, 0.85, 1.1), cf * CFrame.new(math.cos(ang) * 2.4, 0.4, math.sin(ang) * 2.4) * CFrame.Angles(0, ang, 0), {
			Name = "FireRingStone_" .. tostring(i + 1),
			Material = Enum.Material.Rock,
			Color = Palette.SwampStoneMossy,
		})
		markDeco(stone, false)
		table.insert(parts, stone)
	end

	-- Leños + brasas + llama
	for i = 0, 2 do
		local log = makePart(Vector3.new(4.2, 0.6, 0.6), cf * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, math.rad(i * 60), 0), {
			Name = "FireLog_" .. tostring(i + 1),
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodDark,
		})
		markDeco(log, false)
		table.insert(parts, log)
	end

	local flame = makePart(Vector3.new(1.8, 2.2, 1.8), cf * CFrame.new(0, 1.4, 0), {
		Name = "CampfireCoreFlame",
		Material = Enum.Material.Neon,
		Color = Palette.CampfireGlow,
		Transparency = 0.14,
	})
	markDeco(flame, false)
	NonLinearMapCore.TagPulse(flame, 0.08, 0.34, 4.0, 0.2)
	if withLight then
		local light = Instance.new("PointLight")
		light.Name = "CampfireWarmLight"
		light.Color = Color3.fromRGB(255, 194, 118)
		light.Brightness = 0.95
		light.Range = 22
		light.Parent = flame
	end
	table.insert(parts, flame)

	-- Trípode y olla de hierro colgante
	for i = 0, 2 do
		local ang = math.rad(i * 120 + 20)
		local leg = makePart(Vector3.new(0.45, 7.6, 0.45), cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 3.2, 1.9) * CFrame.Angles(math.rad(-22), 0, 0), {
			Name = "CauldronTripodLeg_" .. tostring(i + 1),
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodOld,
		})
		markDeco(leg, false)
		table.insert(parts, leg)
	end

	local pot = makePart(Vector3.new(2.2, 2.8, 2.8), cf * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "SteamingCauldronPot",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	markDeco(pot, false)
	table.insert(parts, pot)

	local steam = NonLinearMapCore.CreateAmbientEmitter(
		cf * CFrame.new(0, 5.2, 0),
		Vector3.new(2.2, 1.0, 2.2),
		Color3.fromRGB(232, 224, 212),
		Color3.fromRGB(178, 174, 168),
		5,
		1.1,
		1.2,
		2.4,
		2.2,
		3.8,
		0.1
	)
	steam.Name = "CauldronSteamEmitter"
	table.insert(parts, steam)

	return finalize("CampfireCauldronRig", parts, cf)
end

-- Manta enrollada junto a la fogata (sin colisión para no trabar)
function ZabuzaBiomeProps.CampBlanketRoll(cf: CFrame): Model
	local mat = makePart(Vector3.new(4.2, 0.25, 2.6), cf * CFrame.new(0, 0.14, 0), {
		Name = "BlanketMat",
		Material = Enum.Material.Fabric,
		Color = Color3.fromRGB(152, 82, 68),
	})
	local roll = makePart(Vector3.new(4.2, 0.9, 0.9), cf * CFrame.new(0, 0.45, -1.2) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BlanketRoll",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Fabric,
		Color = Color3.fromRGB(196, 172, 134),
	})
	markDeco(mat, false)
	markDeco(roll, false)
	return finalize("CampBlanketRoll", { mat, roll }, cf)
end

--------------------------------------------------------------------
-- 8. ALMACÉN HUNDIDO DE RELIQUIAS (Event_AlmacenReliquias)
--------------------------------------------------------------------
function ZabuzaBiomeProps.SunkenVaultStructure(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local base = makePart(Vector3.new(26 * s, 14 * s, 16 * s), cf * CFrame.new(0, 2.0 * s, 0) * CFrame.Angles(math.rad(-4), 0, math.rad(6)), {
		Name = "VaultSunkenBase",
		Material = Enum.Material.Cobblestone,
		Color = Palette.VaultStoneDark,
	})
	local archL = makePart(Vector3.new(5.5 * s, 18 * s, 6.2 * s), cf * CFrame.new(-9.0 * s, 11 * s, 4.5 * s) * CFrame.Angles(0, 0, math.rad(4)), {
		Name = "VaultPillarLeft",
		Material = Enum.Material.Cobblestone,
		Color = Palette.VaultStoneMid,
	})
	local archR = makePart(Vector3.new(5.5 * s, 18 * s, 6.2 * s), cf * CFrame.new(9.0 * s, 11 * s, 4.5 * s) * CFrame.Angles(0, 0, math.rad(4)), {
		Name = "VaultPillarRight",
		Material = Enum.Material.Cobblestone,
		Color = Palette.VaultStoneMid,
	})
	local lintel = makePart(Vector3.new(26 * s, 4.6 * s, 7.2 * s), cf * CFrame.new(0, 20.5 * s, 4.5 * s) * CFrame.Angles(0, 0, math.rad(5)), {
		Name = "VaultLintel",
		Material = Enum.Material.Slate,
		Color = Palette.VaultStoneLight,
	})
	local moss = makePart(Vector3.new(18 * s, 1.0 * s, 6.2 * s), cf * CFrame.new(-2 * s, 23.0 * s, 4.5 * s) * CFrame.Angles(0, 0, math.rad(5)), {
		Name = "VaultMoss",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	for _, p in ipairs({ base, archL, archR, lintel, moss }) do
		markDeco(p, p == base or p == lintel)
		table.insert(parts, p)
	end
	return finalize("SunkenVaultStructure", parts, cf)
end

-- Grupo de cofres antiguos en los bordes
function ZabuzaBiomeProps.RelicChestCluster(cf: CFrame, variant: number?): Model
	local v = variant or 1
	local parts: { Instance } = {}

	for i = 1, 2 do
		local cCf = cf * CFrame.new((i - 1.5) * 4.6, 0, if i == 2 then -1.2 else 0) * CFrame.Angles(0, math.rad((if i == 1 then 12 else -18) + v * 7), 0)
		local body = makePart(Vector3.new(3.6, 2.2, 2.4), cCf * CFrame.new(0, 1.1, 0), {
			Name = "RelicChestBody_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodDark,
		})
		local lid = makePart(Vector3.new(3.8, 0.85, 2.6), cCf * CFrame.new(0, 2.55, 0), {
			Name = "RelicChestLid_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodOld,
		})
		local band = makePart(Vector3.new(0.45, 2.8, 2.7), cCf * CFrame.new(0, 1.55, 0), {
			Name = "RelicChestGoldBand_" .. tostring(i),
			Material = Enum.Material.Metal,
			Color = Palette.RelicGold,
		})
		for _, p in ipairs({ body, lid, band }) do
			markDeco(p, false)
			table.insert(parts, p)
		end
	end
	return finalize("RelicChestCluster", parts, cf)
end

-- PUNTO FOCAL ALMACÉN: Reliquia dorada flotando y girando al fondo (AmbientFloat + AmbientSpin)
function ZabuzaBiomeProps.FloatingVaultRelic(cf: CFrame): Model
	local pedestal = makePart(Vector3.new(7.4, 3.2, 7.4), cf * CFrame.new(0, 1.6, 0), {
		Name = "RelicPedestalBase",
		Material = Enum.Material.Cobblestone,
		Color = Palette.VaultStoneDark,
	})
	local topStep = makePart(Vector3.new(5.2, 1.2, 5.2), cf * CFrame.new(0, 3.8, 0), {
		Name = "RelicPedestalTop",
		Material = Enum.Material.Slate,
		Color = Palette.VaultStoneLight,
	})
	markDeco(pedestal, false)
	markDeco(topStep, false)

	local coreCf = cf * CFrame.new(0, 10.5, 0)
	local core = makePart(Vector3.new(2.8, 2.8, 2.8), coreCf * CFrame.Angles(math.rad(45), math.rad(45), 0), {
		Name = "RelicCrystalCore",
		Material = Enum.Material.Neon,
		Color = Palette.RelicGold,
		Transparency = 0.08,
	})
	local ringA = makePart(Vector3.new(5.6, 0.36, 5.6), coreCf * CFrame.Angles(math.rad(25), 0, math.rad(35)), {
		Name = "RelicOuterRing",
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(224, 186, 86),
	})
	markDeco(core, false)
	markDeco(ringA, false)

	local floatModel = finalize("FloatingRelicCore", { core, ringA }, coreCf)
	NonLinearMapCore.TagFloat(floatModel, 0.9, 1.2, 0.55, 0)

	return finalize("FloatingVaultRelic", { pedestal, topStep, floatModel }, cf)
end

--------------------------------------------------------------------
-- 9. ALTAR DE LA NIEBLA — MINIJEFE ZABUZA (Boss_ZabuzaAltar)
--------------------------------------------------------------------
-- Pilar de piedra mojada roto en el borde del altar circular
function ZabuzaBiomeProps.BossBrokenPillar(cf: CFrame, height: number?, scale: number?): Model
	local s = scale or 1
	local h = height or 22
	local parts: { Instance } = {}

	local plinth = makePart(Vector3.new(7.4 * s, 2.8 * s, 7.4 * s), cf * CFrame.new(0, 1.4 * s, 0), {
		Name = "BossPillarPlinth",
		Material = Enum.Material.Cobblestone,
		Color = Palette.BossWetStoneDark,
	})
	local baseCol = makePart(Vector3.new(5.2 * s, h * 0.56, 5.2 * s), cf * CFrame.new(0, 2.8 * s + h * 0.28, 0), {
		Name = "BossPillarBase",
		Material = Enum.Material.Cobblestone,
		Color = Palette.BossWetStone,
	})
	local topCol = makePart(Vector3.new(4.6 * s, h * 0.36, 4.6 * s), cf * CFrame.new(0.15 * s, 2.8 * s + h * 0.72, -0.1 * s) * CFrame.Angles(0, math.rad(14), math.rad(3)), {
		Name = "BossPillarUpper",
		Material = Enum.Material.Rock,
		Color = Palette.BossWetStoneInner,
	})
	local breakWedge = makeWedge(Vector3.new(4.6 * s, 3.8 * s, 4.4 * s), cf * CFrame.new(0.15 * s, 2.8 * s + h * 0.90 + 1.6 * s, -0.1 * s) * CFrame.Angles(0, math.rad(45), 0), {
		Name = "BossPillarBreakTop",
		Material = Enum.Material.Rock,
		Color = Palette.BossWetStoneDark,
	})
	local moss = makePart(Vector3.new(5.8 * s, 0.7 * s, 4.2 * s), cf * CFrame.new(0, 3.0 * s, 0.8 * s), {
		Name = "BossPillarMoss",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	local chunkA = makePart(Vector3.new(3.2 * s, 2.0 * s, 2.8 * s), cf * CFrame.new(-3.8 * s, 0.9 * s, 2.6 * s) * CFrame.Angles(math.rad(12), math.rad(35), math.rad(-14)), {
		Name = "BossPillarChunkA",
		Material = Enum.Material.Cobblestone,
		Color = Palette.BossWetStone,
	})
	local chunkB = makePart(Vector3.new(2.2 * s, 1.5 * s, 2.2 * s), cf * CFrame.new(3.6 * s, 0.7 * s, -2.0 * s) * CFrame.Angles(math.rad(-8), math.rad(-22), math.rad(18)), {
		Name = "BossPillarChunkB",
		Material = Enum.Material.Rock,
		Color = Palette.BossWetStoneDark,
	})
	for _, p in ipairs({ plinth, baseCol, topCol, breakWedge, moss, chunkA, chunkB }) do
		markDeco(p, p == baseCol or p == plinth)
		table.insert(parts, p)
	end
	return finalize("BossBrokenPillar", parts, cf)
end

-- Cadena catenaria enorme de hierro oscuro entre dos puntos (eslabones alternados a 90°)
function ZabuzaBiomeProps.BossGiantChain(startPos: Vector3, endPos: Vector3, sag: number?, linkScale: number?): Model
	local s = linkScale or 1
	local drop = sag or 6.5
	local dist = (endPos - startPos).Magnitude
	local linkLen = 3.2 * s
	local count = math.max(5, math.floor(dist / (linkLen * 0.78)))
	local parts: { Instance } = {}

	local function catPos(t: number): Vector3
		local base = startPos:Lerp(endPos, t)
		local parabola = 4 * t * (1 - t)
		return base - Vector3.new(0, drop * parabola, 0)
	end

	for i = 0, count - 1 do
		local t0 = i / count
		local t1 = (i + 1) / count
		local p0 = catPos(t0)
		local p1 = catPos(t1)
		local mid = (p0 + p1) * 0.5
		local roll = if i % 2 == 0 then 0 else math.rad(90)
		local linkCf = CFrame.lookAt(mid, p1) * CFrame.Angles(0, 0, roll)

		local link = makePart(Vector3.new(1.35 * s, 0.58 * s, linkLen), linkCf, {
			Name = "ChainLink_" .. tostring(i + 1),
			Material = Enum.Material.Metal,
			Color = Palette.BossChainIron,
		})
		markDeco(link, false)
		table.insert(parts, link)
	end

	return finalize("BossGiantChain", parts, CFrame.new((startPos + endPos) * 0.5))
end

-- Farol ceremonial del altar (inicia apagado; ZabuzaStage lo enciende uno por uno y lo cambia a azul en Fase 2)
function ZabuzaBiomeProps.BossAltarLantern(cf: CFrame, index: number): Model
	local parts: { Instance } = {}

	local base = makePart(Vector3.new(3.8, 1.4, 3.8), cf * CFrame.new(0, 0.7, 0), {
		Name = "LanternStoneBase",
		Material = Enum.Material.Cobblestone,
		Color = Palette.BossWetStoneDark,
	})
	local shaft = makePart(Vector3.new(1.8, 6.2, 1.8), cf * CFrame.new(0, 4.5, 0), {
		Name = "LanternStoneShaft",
		Material = Enum.Material.Cobblestone,
		Color = Palette.BossWetStone,
	})
	local tray = makePart(Vector3.new(3.2, 0.7, 3.2), cf * CFrame.new(0, 7.95, 0), {
		Name = "LanternTray",
		Material = Enum.Material.Slate,
		Color = Palette.BossWetStoneDark,
	})
	local core = makePart(Vector3.new(1.9, 2.3, 1.9), cf * CFrame.new(0, 9.45, 0), {
		Name = "LanternCore",
		Material = Enum.Material.Neon,
		Color = Palette.BossLanternDormant,
		Transparency = 0.72,
	})
	local light = Instance.new("PointLight")
	light.Name = "BossLanternLight"
	light.Color = Palette.BossLanternWarm
	light.Brightness = 0
	light.Range = 28
	light.Enabled = false
	light.Parent = core

	-- Jaula metálica de 4 barras + techo de piedra húmeda
	for _, ox in ipairs({ -1.08, 1.08 }) do
		for _, oz in ipairs({ -1.08, 1.08 }) do
			local bar = makePart(Vector3.new(0.26, 2.6, 0.26), cf * CFrame.new(ox, 9.45, oz), {
				Name = "LanternCageBar",
				Material = Enum.Material.Metal,
				Color = Palette.BossChainIron,
			})
			markDeco(bar, false)
			table.insert(parts, bar)
		end
	end

	local roof = makePart(Vector3.new(4.4, 1.0, 4.4), cf * CFrame.new(0, 11.15, 0), {
		Name = "LanternRoof",
		Material = Enum.Material.Cobblestone,
		Color = Palette.BossWetStoneDark,
	})
	local finial = makePart(Vector3.new(1.5, 1.1, 1.5), cf * CFrame.new(0, 12.2, 0), {
		Name = "LanternFinial",
		Material = Enum.Material.Slate,
		Color = Palette.BossWetStone,
	})

	for _, p in ipairs({ base, shaft, tray, core, roof, finial }) do
		markDeco(p, false)
		table.insert(parts, p)
	end

	local m = finalize("BossAltarLantern_" .. tostring(index), parts, cf)
	m:SetAttribute("LanternOrder", index)
	return m
end

-- PUNTO FOCAL: Gran Torii de piedra partido detrás del portal de salida (~56 ancho × ~46 alto)
function ZabuzaBiomeProps.BossSplitTorii(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	-- Pilar izquierdo entero y monumental sumergido hasta el agua
	local leftCol = makePart(Vector3.new(6.2 * s, 56 * s, 6.2 * s), cf * CFrame.new(-21 * s, 16 * s, 0), {
		Name = "ToriiPillarLeft",
		Material = Enum.Material.Cobblestone,
		Color = Palette.BossWetStone,
	})
	local leftPlinth = makePart(Vector3.new(9.2 * s, 14 * s, 9.2 * s), cf * CFrame.new(-21 * s, -5 * s, 0), {
		Name = "ToriiPlinthLeft",
		Material = Enum.Material.Rock,
		Color = Palette.BossWetStoneDark,
	})
	-- Pilar derecho partido más bajo
	local rightCol = makePart(Vector3.new(6.2 * s, 44 * s, 6.2 * s), cf * CFrame.new(21 * s, 10 * s, 0) * CFrame.Angles(0, 0, math.rad(-3)), {
		Name = "ToriiPillarRightBroken",
		Material = Enum.Material.Cobblestone,
		Color = Palette.BossWetStone,
	})
	local rightBreak = makeWedge(Vector3.new(6.2 * s, 5.2 * s, 6.0 * s), cf * CFrame.new(21 * s, 34.4 * s, 0) * CFrame.Angles(0, math.rad(-90), 0), {
		Name = "ToriiRightBreakTop",
		Material = Enum.Material.Rock,
		Color = Palette.BossWetStoneDark,
	})
	local rightPlinth = makePart(Vector3.new(9.2 * s, 14 * s, 9.2 * s), cf * CFrame.new(21 * s, -5 * s, 0), {
		Name = "ToriiPlinthRight",
		Material = Enum.Material.Rock,
		Color = Palette.BossWetStoneDark,
	})

	-- Dintel inferior (nuki) partido en dos mitades
	local nukiLeft = makePart(Vector3.new(24 * s, 3.8 * s, 4.4 * s), cf * CFrame.new(-14 * s, 33.5 * s, 0) * CFrame.Angles(0, 0, math.rad(-2)), {
		Name = "ToriiNukiLeft",
		Material = Enum.Material.Slate,
		Color = Palette.BossWetStoneDark,
	})
	local nukiRightFallen = makePart(Vector3.new(20 * s, 3.6 * s, 4.2 * s), cf * CFrame.new(20 * s, 21.5 * s, 1.4 * s) * CFrame.Angles(0, math.rad(8), math.rad(-42)), {
		Name = "ToriiNukiRightFallen",
		Material = Enum.Material.Slate,
		Color = Palette.BossWetStoneDark,
	})

	-- Dintel superior (kasagi) partido dejando ver la luna llena entre la brecha
	local kasagiLeft = makePart(Vector3.new(34 * s, 5.2 * s, 8.2 * s), cf * CFrame.new(-18 * s, 43.5 * s, 0) * CFrame.Angles(0, 0, math.rad(6)), {
		Name = "ToriiKasagiLeft",
		Material = Enum.Material.Cobblestone,
		Color = Palette.BossWetStoneDark,
	})
	local kasagiLeftCap = makePart(Vector3.new(38 * s, 2.2 * s, 9.4 * s), cf * CFrame.new(-19 * s, 46.8 * s, 0) * CFrame.Angles(0, 0, math.rad(8)), {
		Name = "ToriiKasagiLeftCap",
		Material = Enum.Material.Slate,
		Color = Palette.BossWetStoneInner,
	})
	local kasagiRight = makePart(Vector3.new(26 * s, 4.8 * s, 7.6 * s), cf * CFrame.new(17 * s, 32.5 * s, -0.8 * s) * CFrame.Angles(math.rad(6), math.rad(-10), math.rad(-28)), {
		Name = "ToriiKasagiRightBroken",
		Material = Enum.Material.Cobblestone,
		Color = Palette.BossWetStoneDark,
	})
	-- Escombro caído al agua desde la fractura
	local fallenTip = makePart(Vector3.new(14 * s, 4.6 * s, 7.2 * s), cf * CFrame.new(12 * s, -6.5 * s, 2.8 * s) * CFrame.Angles(math.rad(14), math.rad(22), math.rad(18)), {
		Name = "ToriiFallenSlab",
		Material = Enum.Material.Rock,
		Color = Palette.BossWetStoneDark,
	})

	-- Musgo húmedo en la base y corona del lado izquierdo
	local mossLeft = makePart(Vector3.new(14 * s, 1.1 * s, 6.2 * s), cf * CFrame.new(-24 * s, 47.2 * s, 0) * CFrame.Angles(0, 0, math.rad(8)), {
		Name = "ToriiMossCap",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	local mossBase = makePart(Vector3.new(8.5 * s, 1.2 * s, 8.2 * s), cf * CFrame.new(-21 * s, 2.2 * s, 0), {
		Name = "ToriiMossBase",
		Material = Enum.Material.LeafyGrass,
		Color = Palette.SwampMossLight,
	})

	for _, p in ipairs({
		leftCol, leftPlinth, rightCol, rightBreak, rightPlinth,
		nukiLeft, nukiRightFallen, kasagiLeft, kasagiLeftCap, kasagiRight,
		fallenTip, mossLeft, mossBase,
	}) do
		markDeco(p, p == leftCol or p == rightCol or p == kasagiLeft)
		table.insert(parts, p)
	end

	-- Cadena monumental amarrada en la base del pilar izquierdo hacia el agua oscura
	local chain = ZabuzaBiomeProps.BossGiantChain(
		(cf * CFrame.new(-21 * s, 12 * s, 2.2 * s)).Position,
		(cf * CFrame.new(-42 * s, -9 * s, 12 * s)).Position,
		5.5 * s,
		1.05 * s
	)
	chain.Name = "ToriiAnchorChain"
	table.insert(parts, chain)

	return finalize("BossSplitTorii", parts, cf)
end

-- Luna llena pálida y halo detrás del torii partido + reflejo sutil en el agua oscura
function ZabuzaBiomeProps.BossMoonBackdrop(cf: CFrame, radius: number?): Model
	local r = radius or 26
	local parts: { Instance } = {}

	local disc = makePart(Vector3.new(r * 2, r * 2, r * 2), cf, {
		Name = "FullMoonDisc",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Palette.BossMoonGlow,
		Transparency = 0.04,
	})
	local halo = makePart(Vector3.new(r * 3.1, r * 3.1, r * 3.1), cf * CFrame.new(0, 0, -2), {
		Name = "FullMoonHalo",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(162, 198, 232),
		Transparency = 0.84,
	})
	markDeco(disc, false)
	markDeco(halo, false)
	table.insert(parts, disc)
	table.insert(parts, halo)

	-- 3 franjas planas translúcidas de reflejo lunar sobre el agua oscura (Y = WATER_Y + 0.08)
	local waterRefY = ZabuzaLayout.WATER_Y + 0.08
	local moonPos = cf.Position
	for i, spec in ipairs({
		{ Z = 26, W = r * 1.4, L = 12, T = 0.72 },
		{ Z = 44, W = r * 1.05, L = 10, T = 0.78 },
		{ Z = 60, W = r * 0.72, L = 8, T = 0.84 },
	}) do
		local strip = makePart(Vector3.new(spec.W, 0.08, spec.L), CFrame.new(moonPos.X, waterRefY, moonPos.Z + spec.Z), {
			Name = "MoonWaterReflection_" .. tostring(i),
			Material = Enum.Material.Neon,
			Color = Palette.BossMoonGlow,
			Transparency = spec.T,
		})
		markDeco(strip, false)
		NonLinearMapCore.TagPulse(strip, math.max(0.55, spec.T - 0.06), math.min(0.95, spec.T + 0.06), 1.25, i * 0.9)
		table.insert(parts, strip)
	end

	return finalize("BossMoonBackdrop", parts, cf)
end

-- Volumen de lluvia atmosférica para Fase 2 (inicia apagado; muy translúcido para nunca tapar ataques ni grúa)
function ZabuzaBiomeProps.BossRainVolume(cf: CFrame, areaSize: Vector3): Model
	local holder = makePart(areaSize, cf, {
		Name = "BossRainHost",
		Transparency = 1,
	})
	markDeco(holder, false)

	local pe = Instance.new("ParticleEmitter")
	pe.Name = "BossRainEmitter"
	pe.Enabled = false
	pe.Rate = 52
	pe.Color = ColorSequence.new(Color3.fromRGB(186, 218, 242))
	pe.Size = NumberSequence.new(0.12)
	pe.Squash = NumberSequence.new(3.0)
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.82),
		NumberSequenceKeypoint.new(0.5, 0.72),
		NumberSequenceKeypoint.new(1, 0.90),
	})
	pe.Speed = NumberRange.new(12, 18)
	pe.Acceleration = Vector3.new(4, -75, -6)
	pe.Lifetime = NumberRange.new(0.65, 0.85)
	pe.SpreadAngle = Vector2.new(8, 8)
	pe.ZOffset = -2
	pe.LightEmission = 0.05
	pe.Orientation = Enum.ParticleOrientation.VelocityParallel
	pe.Parent = holder

	return finalize("BossRainVolume", { holder }, cf)
end

return ZabuzaBiomeProps
