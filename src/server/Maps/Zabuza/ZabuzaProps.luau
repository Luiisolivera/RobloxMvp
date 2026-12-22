--!strict
-- Fábricas modulares de estructuras y props del Gran Puente de Zabuza (Tierra de las Olas),
-- inspiradas en las referencias ZABUZA1.jpg, ZABUSA2.jpg y ZABUSA3.jpg.
-- Reutiliza mallas 3D existentes de Hunyuan en ReplicatedStorage.Assets.NarutoPropMeshes
-- (especialmente 01_rift_portal_arch detrás de Zabuza) sin requerir nuevas generaciones.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ZabuzaLayout = require(script.Parent:WaitForChild("ZabuzaLayout"))
local Palette = ZabuzaLayout.Palette

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

export type SealGateOptions = {
	OpeningWidth: number?,
	WallLength: number?,
	Style: ZabuzaLayout.GateStyle?,
	Label: string?,
	SubLabel: string?,
	Locked: boolean?,
}

local ZabuzaProps = {}

-- Crea una parte anclada sin asignarle Parent todavía (el llamador la inserta al final)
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

-- Marca una pieza como puramente decorativa para ahorrar colisiones y consultas de raycast
local function markDecorative(part: BasePart, castShadow: boolean?)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	if castShadow ~= nil then
		part.CastShadow = castShadow
	end
end

-- Finaliza un Model con WorldPivot en la base (cf) sin parentearlo al DataModel
local function finalizeModel(name: string, parts: { Instance }, pivotCf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = name
	for _, item in ipairs(parts) do
		item.Parent = model
	end
	model.WorldPivot = pivotCf
	return model
end

-- Clona y escala una malla 3D existente de ReplicatedStorage.Assets.NarutoPropMeshes (Hunyuan).
function ZabuzaProps.PropMesh(
	templateName: string,
	targetCf: CFrame,
	targetHeight: number,
	targetMaxWidth: number?,
	collidable: boolean?
): Model?
	if not ZabuzaLayout.USE_HUNYUAN_MESHES then
		return nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local propFolder = if assets then assets:FindFirstChild("NarutoPropMeshes") else nil
	local template = if propFolder then propFolder:FindFirstChild(templateName) else nil
	if not template or not template:IsA("Model") then
		return nil
	end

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
	local scale = targetHeight / math.max(1, bbSize.Y)
	if targetMaxWidth then
		local maxHoriz = math.max(bbSize.X, bbSize.Z)
		if maxHoriz * scale > targetMaxWidth then
			scale = targetMaxWidth / math.max(1, maxHoriz)
		end
	end
	clone:ScaleTo(scale)

	local newBbCf, newBbSize = clone:GetBoundingBox()
	clone.WorldPivot = CFrame.new(newBbCf.Position - Vector3.new(0, newBbSize.Y * 0.5, 0))
	clone:PivotTo(targetCf)
	return clone
end

-- Sección de cubierta de puente de piedra/concreto con losas, juntas y bordes (ZABUZA1 y ZABUSA2)
function ZabuzaProps.BridgeDeckSection(cf: CFrame, width: number, length: number, addInsetPattern: boolean?): Model
	local parts: { Instance } = {}
	local deckThick = 3.2

	-- Losa principal transitable (la cara superior queda en y = 0 relativo a cf)
	local slab = makePart("Part", Vector3.new(width, deckThick, length), cf * CFrame.new(0, -deckThick * 0.5, 0), {
		Name = "DeckSlab",
		Material = Enum.Material.Concrete,
		Color = Palette.StoneDeck,
	})
	table.insert(parts, slab)

	-- Bordillos laterales elevados ligeramente para marcar límites de la cubierta
	for _, side in ipairs({ -1, 1 }) do
		local curb = makePart("Part", Vector3.new(2.2, 0.55, length), cf * CFrame.new(side * (width * 0.5 - 1.1), 0.275, 0), {
			Name = if side == -1 then "CurbLeft" else "CurbRight",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneSlabDark,
		})
		markDecorative(curb, true)
		table.insert(parts, curb)
	end

	-- Patrón de losas y franja central sutil (estilo ZABUSA2.jpg)
	if addInsetPattern then
		local centerStripW = math.min(18, width * 0.42)
		local strip = makePart("Part", Vector3.new(centerStripW, 0.14, length - 2), cf * CFrame.new(0, 0.03, 0), {
			Name = "CenterStoneRunner",
			Material = Enum.Material.Slate,
			Color = Palette.StoneDeckWarm,
		})
		markDecorative(strip, false)
		table.insert(parts, strip)

		local stepZ = 16
		local count = math.max(1, math.floor(length / stepZ))
		for i = 0, count - 1 do
			local lz = -length * 0.5 + stepZ * (i + 0.5)
			local joint = makePart("Part", Vector3.new(width - 5, 0.12, 0.65), cf * CFrame.new(0, 0.05, lz), {
				Name = "SlabJoint_" .. tostring(i + 1),
				Material = Enum.Material.Slate,
				Color = Palette.StoneJoint,
			})
			markDecorative(joint, false)
			table.insert(parts, joint)
		end
	end

	return finalizeModel("BridgeDeckSection", parts, cf)
end

-- Arco y pilastra de soporte que bajan desde la cubierta hasta sumergirse en el agua (ZABUZA1.jpg)
function ZabuzaProps.BridgeArchPier(cf: CFrame, width: number, deckToWaterDrop: number): Model
	local parts: { Instance } = {}
	local totalH = deckToWaterDrop + 8 -- se hunde bajo el agua para evitar huecos visuales
	local pierW = 10

	-- Pilares gemelos a cada flanco
	for _, side in ipairs({ -1, 1 }) do
		local px = side * (width * 0.5 - pierW * 0.45)
		local upper = makePart("Part", Vector3.new(pierW, totalH * 0.62, 18), cf * CFrame.new(px, -3.2 - totalH * 0.31, 0), {
			Name = "PierUpper",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillar,
		})
		markDecorative(upper, true)
		table.insert(parts, upper)

		local base = makePart("Part", Vector3.new(pierW + 2.8, totalH * 0.46, 21), cf * CFrame.new(px, -deckToWaterDrop - 0.5, 0), {
			Name = "PierWetBase",
			Material = Enum.Material.Rock,
			Color = Palette.StoneWet,
		})
		markDecorative(base, false)
		table.insert(parts, base)
	end

	-- Dintel grueso inferior uniendo ambos pilares
	local span = math.max(12, width - pierW * 1.4)
	local beam = makePart("Part", Vector3.new(span, 4.2, 14), cf * CFrame.new(0, -5.2, 0), {
		Name = "ArchBeam",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillarDark,
	})
	markDecorative(beam, true)
	table.insert(parts, beam)

	-- Cuñas laterales simulando el arco abovedado
	for _, side in ipairs({ -1, 1 }) do
		local wedge = makePart("WedgePart", Vector3.new(12, 8.5, 11), cf * CFrame.new(side * (span * 0.5 - 4.2), -9.6, 0) * CFrame.Angles(0, side == -1 and math.rad(-90) or math.rad(90), math.rad(180)), {
			Name = "ArchHaunch",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillarDark,
		})
		markDecorative(wedge, false)
		table.insert(parts, wedge)
	end

	return finalizeModel("BridgeArchPier", parts, cf)
end

-- Barandilla de piedra con postes cuadrados y balaustres gruesos (ZABUZA1 y ZABUSA2)
function ZabuzaProps.StoneBalusterRailing(cf: CFrame, length: number, damaged: boolean?): Model
	local parts: { Instance } = {}
	local postSpacing = 12
	local postCount = math.max(2, math.floor(length / postSpacing) + 1)
	local actualSpacing = length / (postCount - 1)

	-- Zócalo bajo continuo
	local plinth = makePart("Part", Vector3.new(1.8, 1.0, length), cf * CFrame.new(0, 0.5, 0), {
		Name = "RailingPlinth",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneSlabDark,
	})
	table.insert(parts, plinth)

	for i = 0, postCount - 1 do
		local lz = -length * 0.5 + i * actualSpacing
		local postH = if damaged and i == math.floor(postCount * 0.5) then 2.8 else 4.4
		local post = makePart("Part", Vector3.new(2.2, postH, 2.2), cf * CFrame.new(0, postH * 0.5, lz), {
			Name = "RailingPost_" .. tostring(i + 1),
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillar,
		})
		table.insert(parts, post)

		if not damaged or i ~= math.floor(postCount * 0.5) then
			local cap = makePart("Part", Vector3.new(2.65, 0.55, 2.65), cf * CFrame.new(0, postH + 0.25, lz), {
				Name = "PostCap_" .. tostring(i + 1),
				Material = Enum.Material.Concrete,
				Color = Palette.StoneSlabLight,
			})
			markDecorative(cap, false)
			table.insert(parts, cap)
		end

		if i < postCount - 1 then
			local gapMid = lz + actualSpacing * 0.5
			local isBrokenGap = (damaged == true) and (i == math.floor(postCount * 0.5))
			if not isBrokenGap then
				local topRail = makePart("Part", Vector3.new(1.4, 0.7, actualSpacing - 1.6), cf * CFrame.new(0, 3.65, gapMid), {
					Name = "TopRail_" .. tostring(i + 1),
					Material = Enum.Material.Concrete,
					Color = Palette.StoneSlabLight,
				})
				markDecorative(topRail, true)
				table.insert(parts, topRail)

				local balCount = math.max(2, math.floor((actualSpacing - 2.6) / 2.8))
				for b = 1, balCount do
					local bz = lz + (actualSpacing * b) / (balCount + 1)
					local bal = makePart("Part", Vector3.new(0.85, 2.6, 0.85), cf * CFrame.new(0, 2.1, bz), {
						Name = "Baluster_" .. tostring(i + 1) .. "_" .. tostring(b),
						Material = Enum.Material.Cobblestone,
						Color = Palette.StoneDeck,
					})
					markDecorative(bal, false)
					table.insert(parts, bal)
				end
			end
		end
	end

	return finalizeModel("StoneBalusterRailing", parts, cf)
end

-- Torre de andamio de madera envejecida al borde del puente (ZABUZA1 y ZABUSA2)
function ZabuzaProps.ScaffoldingTower(cf: CFrame, height: number?, levels: number?): Model
	local parts: { Instance } = {}
	local h = height or 18
	local lvls = levels or 2
	local w = 10
	local d = 14

	-- 4 postes principales
	for _, sx in ipairs({ -w * 0.5, w * 0.5 }) do
		for _, sz in ipairs({ -d * 0.5, d * 0.5 }) do
			local leg = makePart("Part", Vector3.new(1.1, h, 1.1), cf * CFrame.new(sx, h * 0.5 - 2, sz), {
				Name = "ScaffoldLeg",
				Material = Enum.Material.Wood,
				Color = Palette.WoodDark,
			})
			markDecorative(leg, true)
			table.insert(parts, leg)
		end
	end

	-- Plataformas horizontales y travesaños
	for l = 1, lvls do
		local ly = (h - 3) * (l / lvls) - 1
		local deck = makePart("Part", Vector3.new(w + 1.4, 0.55, d + 1.4), cf * CFrame.new(0, ly, 0), {
			Name = "ScaffoldDeck_" .. tostring(l),
			Material = Enum.Material.WoodPlanks,
			Color = Palette.WoodLight,
		})
		markDecorative(deck, true)
		table.insert(parts, deck)

		for _, sx in ipairs({ -w * 0.5, w * 0.5 }) do
			local brace = makePart("Part", Vector3.new(0.65, 0.65, d * 1.18), cf * CFrame.new(sx, ly - 3.2, 0) * CFrame.Angles(math.rad(28), 0, 0), {
				Name = "CrossBrace",
				Material = Enum.Material.Wood,
				Color = Palette.WoodMid,
			})
			markDecorative(brace, false)
			table.insert(parts, brace)
		end
	end

	return finalizeModel("ScaffoldingTower", parts, cf)
end

-- Grúa rústica de madera de construcción con brazo inclinado y bloque de polea (ZABUZA1.jpg)
function ZabuzaProps.WoodenCrane(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local base = makePart("Part", Vector3.new(8 * s, 1.2 * s, 8 * s), cf * CFrame.new(0, 0.6 * s, 0), {
		Name = "CraneBase",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.WoodDark,
	})
	table.insert(parts, base)

	local mastH = 22 * s
	local mast = makePart("Part", Vector3.new(1.8 * s, mastH, 1.8 * s), cf * CFrame.new(0, mastH * 0.5, 0), {
		Name = "CraneMast",
		Material = Enum.Material.Wood,
		Color = Palette.WoodMid,
	})
	markDecorative(mast, true)
	table.insert(parts, mast)

	-- Tornapuntas gruesas en la base
	for _, ang in ipairs({ 0, 90, 180, 270 }) do
		local strut = makePart("Part", Vector3.new(0.95 * s, 9 * s, 0.95 * s), cf * CFrame.Angles(0, math.rad(ang), 0) * CFrame.new(0, 4.2 * s, 2.2 * s) * CFrame.Angles(math.rad(-28), 0, 0), {
			Name = "BaseStrut",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		markDecorative(strut, false)
		table.insert(parts, strut)
	end

	-- Brazo inclinado hacia adelante (+Z local)
	local jibLen = 19 * s
	local jib = makePart("Part", Vector3.new(1.4 * s, 1.4 * s, jibLen), cf * CFrame.new(0, mastH - 1.5 * s, jibLen * 0.36) * CFrame.Angles(math.rad(-22), 0, 0), {
		Name = "CraneJib",
		Material = Enum.Material.Wood,
		Color = Palette.WoodLight,
	})
	markDecorative(jib, true)
	table.insert(parts, jib)

	-- Contrapeso trasero de piedra
	local counter = makePart("Part", Vector3.new(3.2 * s, 2.6 * s, 2.8 * s), cf * CFrame.new(0, mastH - 3.6 * s, -4.6 * s), {
		Name = "CounterWeight",
		Material = Enum.Material.Rock,
		Color = Palette.StonePillarDark,
	})
	markDecorative(counter, false)
	table.insert(parts, counter)

	-- Bloque de polea grueso (evita cuerdas delgadas)
	local pulley = makePart("Part", Vector3.new(1.8 * s, 2.4 * s, 1.8 * s), cf * CFrame.new(0, mastH - 3.8 * s, jibLen * 0.72), {
		Name = "PulleyBlock",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	markDecorative(pulley, false)
	table.insert(parts, pulley)

	return finalizeModel("WoodenCrane", parts, cf)
end

-- Pórtico de pilares monumentales y vigas de madera flanqueando la avenida (ZABUSA2.jpg)
function ZabuzaProps.GantryArch(cf: CFrame, spanHalfWidth: number): Model
	local parts: { Instance } = {}
	local pillarH = 32

	for _, side in ipairs({ -1, 1 }) do
		local px = side * spanHalfWidth
		local plinth = makePart("Part", Vector3.new(6.8, 3.6, 6.8), cf * CFrame.new(px, 1.8, 0), {
			Name = "GantryPlinth",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillarDark,
		})
		local col = makePart("Part", Vector3.new(5.2, pillarH, 5.2), cf * CFrame.new(px, pillarH * 0.5, 0), {
			Name = "GantryPillar",
			Material = Enum.Material.Concrete,
			Color = Palette.StonePillar,
		})
		local cap = makePart("Part", Vector3.new(6.4, 2.0, 6.4), cf * CFrame.new(px, pillarH + 0.6, 0), {
			Name = "GantryCap",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneSlabLight,
		})
		table.insert(parts, plinth)
		table.insert(parts, col)
		table.insert(parts, cap)

		-- Soporte lateral de madera y viga diagonal
		local timberArm = makePart("Part", Vector3.new(9, 1.8, 2.4), cf * CFrame.new(px + side * 4.5, pillarH - 6, 0), {
			Name = "TimberArm",
			Material = Enum.Material.Wood,
			Color = Palette.WoodMid,
		})
		local diagBrace = makePart("Part", Vector3.new(1.5, 8.5, 1.5), cf * CFrame.new(px + side * 2.4, pillarH - 9.2, 0) * CFrame.Angles(0, 0, side * math.rad(-34)), {
			Name = "TimberBrace",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		markDecorative(timberArm, true)
		markDecorative(diagBrace, false)
		table.insert(parts, timberArm)
		table.insert(parts, diagBrace)
	end

	return finalizeModel("GantryArch", parts, cf)
end

-- Barrera improvisada de tablones de madera de obra (ZABUZA1.jpg)
function ZabuzaProps.TimberPlankBarrier(cf: CFrame, width: number?): Model
	local w = width or 10
	local parts: { Instance } = {}

	local plankCount = math.max(4, math.floor(w / 1.8))
	for i = 1, plankCount do
		local lx = -w * 0.5 + (i - 0.5) * (w / plankCount)
		local h = 4.6 + ((i * 7) % 3) * 1.15
		local plank = makePart("Part", Vector3.new(1.45, h, 0.55), cf * CFrame.new(lx, h * 0.5, 0) * CFrame.Angles(0, 0, math.rad(((i % 3) - 1) * 2.5)), {
			Name = "Plank_" .. tostring(i),
			Material = Enum.Material.WoodPlanks,
			Color = if i % 2 == 0 then Palette.WoodLight else Palette.WoodMid,
		})
		table.insert(parts, plank)
	end

	for _, hy in ipairs({ 1.4, 3.4 }) do
		local rail = makePart("Part", Vector3.new(w + 0.6, 0.65, 0.65), cf * CFrame.new(0, hy, 0.55), {
			Name = "CrossRail",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		markDecorative(rail, false)
		table.insert(parts, rail)
	end

	return finalizeModel("TimberPlankBarrier", parts, cf)
end

-- Pila de bloques de piedra tallada para construcción (ZABUZA1.jpg)
function ZabuzaProps.StackedStoneBlocks(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local offsets = {
		{ Pos = Vector3.new(-2.4, 1.0, -1.2), Size = Vector3.new(3.8, 2.0, 2.4), Yaw = 4 },
		{ Pos = Vector3.new(1.8, 1.0, -1.0), Size = Vector3.new(3.6, 2.0, 2.5), Yaw = -6 },
		{ Pos = Vector3.new(-0.8, 1.0, 1.8), Size = Vector3.new(4.0, 2.0, 2.4), Yaw = 9 },
		{ Pos = Vector3.new(-1.0, 2.95, -0.4), Size = Vector3.new(3.4, 1.9, 2.2), Yaw = -3 },
		{ Pos = Vector3.new(2.0, 2.95, 0.8), Size = Vector3.new(2.8, 1.9, 2.2), Yaw = 12 },
		{ Pos = Vector3.new(0.2, 4.75, 0.1), Size = Vector3.new(3.0, 1.7, 2.1), Yaw = 2 },
	}
	for i, b in ipairs(offsets) do
		local blk = makePart("Part", b.Size * s, cf * CFrame.new(b.Pos * s) * CFrame.Angles(0, math.rad(b.Yaw), 0), {
			Name = "StoneBlock_" .. tostring(i),
			Material = Enum.Material.Cobblestone,
			Color = if i % 2 == 0 then Palette.StoneDeck else Palette.StonePillar,
		})
		table.insert(parts, blk)
	end
	return finalizeModel("StackedStoneBlocks", parts, cf)
end

-- Grupo de cajas y barriles de suministros (reutiliza mallas Hunyuan si están cargadas)
function ZabuzaProps.SupplyCluster(cf: CFrame, includeBarrels: boolean?): Model
	local parts: { Instance } = {}
	local crate1 = ZabuzaProps.PropMesh("28_wooden_crate", cf * CFrame.new(-2.1, 0, 0) * CFrame.Angles(0, math.rad(14), 0), 4.0, nil, true)
	if crate1 then
		table.insert(parts, crate1)
	else
		table.insert(parts, makePart("Part", Vector3.new(4, 4, 4), cf * CFrame.new(-2.1, 2, 0), { Name = "Crate_1", Material = Enum.Material.WoodPlanks, Color = Palette.WoodMid }))
	end
	local crate2 = ZabuzaProps.PropMesh("28_wooden_crate", cf * CFrame.new(1.8, 0, -1.2) * CFrame.Angles(0, math.rad(-18), 0), 3.4, nil, true)
	if crate2 then
		table.insert(parts, crate2)
	else
		table.insert(parts, makePart("Part", Vector3.new(3.4, 3.4, 3.4), cf * CFrame.new(1.8, 1.7, -1.2), { Name = "Crate_2", Material = Enum.Material.WoodPlanks, Color = Palette.WoodLight }))
	end
	if includeBarrels then
		local barrel = ZabuzaProps.PropMesh("29_wooden_barrel", cf * CFrame.new(1.4, 0, 2.2), 4.2, nil, true)
		if barrel then
			table.insert(parts, barrel)
		else
			table.insert(parts, makePart("Part", Vector3.new(4.2, 2.8, 2.8), cf * CFrame.new(1.4, 2.1, 2.2) * CFrame.Angles(0, 0, math.rad(90)), { Name = "Barrel_1", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Wood, Color = Palette.WoodDark }))
		end
	end
	return finalizeModel("SupplyCluster", parts, cf)
end

-- Pila de maderos apilados (ZABUZA1.jpg)
function ZabuzaProps.TimberBundle(cf: CFrame): Model
	local parts: { Instance } = {}
	local logPositions = {
		Vector3.new(-1.1, 0.7, 0), Vector3.new(0, 0.7, 0), Vector3.new(1.1, 0.7, 0),
		Vector3.new(-0.55, 1.7, 0), Vector3.new(0.55, 1.7, 0),
	}
	for i, pos in ipairs(logPositions) do
		local timber = makePart("Part", Vector3.new(1.0, 1.0, 9.6), cf * CFrame.new(pos), {
			Name = "Timber_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = if i % 2 == 0 then Palette.WoodLight else Palette.WoodMid,
		})
		markDecorative(timber, true)
		table.insert(parts, timber)
	end
	return finalizeModel("TimberBundle", parts, cf)
end

-- Plataforma circular escalonada donde aparece Zabuza (ZABUSA2.jpg)
function ZabuzaProps.BossDais(cf: CFrame, radius: number, height: number): Model
	local parts: { Instance } = {}
	local outerH = height * 0.5
	local upperH = height * 0.5

	local lowerRing = makePart("Part", Vector3.new(outerH, radius * 2.2, radius * 2.2), cf * CFrame.new(0, outerH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DaisStepLower",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillarDark,
	})
	local upperRing = makePart("Part", Vector3.new(upperH, radius * 1.9, radius * 1.9), cf * CFrame.new(0, outerH + upperH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DaisStepUpper",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.StoneSlabLight,
	})
	local innerSeal = makePart("Part", Vector3.new(0.18, radius * 1.25, radius * 1.25), cf * CFrame.new(0, height + 0.04, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DaisInnerRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.StoneJoint,
	})
	markDecorative(innerSeal, false)
	table.insert(parts, lowerRing)
	table.insert(parts, upperRing)
	table.insert(parts, innerSeal)

	return finalizeModel("BossDais", parts, cf)
end

-- Pedestal / farol de piedra flanqueando el camino hacia el portal de salida (ZABUSA3.jpg)
function ZabuzaProps.PortalFlankBrazier(cf: CFrame): Model
	local parts: { Instance } = {}
	local mesh = ZabuzaProps.PropMesh("47_stone_brazier", cf, 7.6)
	if mesh then
		table.insert(parts, mesh)
	else
		local base = makePart("Part", Vector3.new(4.2, 1.4, 4.2), cf * CFrame.new(0, 0.7, 0), { Name = "BrazierBase", Material = Enum.Material.Cobblestone, Color = Palette.StonePillarDark })
		local shaft = makePart("Part", Vector3.new(2.8, 4.6, 2.8), cf * CFrame.new(0, 3.6, 0), { Name = "BrazierShaft", Material = Enum.Material.Cobblestone, Color = Palette.StonePillar })
		local bowl = makePart("Part", Vector3.new(4.0, 1.8, 4.0), cf * CFrame.new(0, 6.6, 0), { Name = "BrazierBowl", Material = Enum.Material.Slate, Color = Palette.StoneWet })
		table.insert(parts, base)
		table.insert(parts, shaft)
		table.insert(parts, bowl)
	end

	local ember = makePart("Part", Vector3.new(1.8, 0.8, 1.8), cf * CFrame.new(0, 7.6, 0), {
		Name = "BrazierGlow",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Palette.BrazierCyan,
		Transparency = 0.25,
	})
	markDecorative(ember, false)
	local light = Instance.new("PointLight")
	light.Color = Palette.BrazierCyan
	light.Brightness = 1.6
	light.Range = 22
	light.Parent = ember
	table.insert(parts, ember)

	return finalizeModel("PortalFlankBrazier", parts, cf)
end

-- Tramo de puente roto/inconcluso en el horizonte sobre el mar (ZABUZA1.jpg)
function ZabuzaProps.DistantBridgeSpan(cf: CFrame, length: number?): Model
	local len = length or 95
	local parts: { Instance } = {}

	local deck = makePart("Part", Vector3.new(22, 4, len), cf * CFrame.new(0, 0, 0), {
		Name = "DistantDeck",
		Material = Enum.Material.Concrete,
		Color = Palette.StonePillarDark,
	})
	markDecorative(deck, false)
	table.insert(parts, deck)

	for _, lz in ipairs({ -len * 0.34, 0, len * 0.34 }) do
		local pier = makePart("Part", Vector3.new(24, 24, 9), cf * CFrame.new(0, -14, lz), {
			Name = "DistantPier",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneWet,
		})
		markDecorative(pier, false)
		table.insert(parts, pier)
	end

	return finalizeModel("DistantBridgeSpan", parts, cf)
end

-- Volumen ambiental de niebla gris-azulada flotando sobre el agua y flancos del puente
function ZabuzaProps.MistVolume(cf: CFrame, areaSize: Vector3, rate: number?): Model
	local holder = makePart("Part", areaSize, cf, {
		Name = "MistVolumeEmitter",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(holder, false)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "MistParticles"
	emitter.Color = ColorSequence.new(Palette.MistColor, Palette.MistDense)
	emitter.LightEmission = 0.08
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.28, 0.72),
		NumberSequenceKeypoint.new(0.75, 0.76),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 14),
		NumberSequenceKeypoint.new(0.5, 24),
		NumberSequenceKeypoint.new(1, 30),
	})
	emitter.Lifetime = NumberRange.new(6, 10)
	emitter.Rate = rate or 7
	emitter.Speed = NumberRange.new(1.2, 3.2)
	emitter.SpreadAngle = Vector2.new(45, 18)
	emitter.RotSpeed = NumberRange.new(-6, 6)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Parent = holder

	return finalizeModel("MistVolume", { holder }, cf)
end

-- Puerta corrediza de piedra brumosa con sello entre las cámaras 1–4 y la entrada a Zabuza
function ZabuzaProps.ChamberSealGate(cf: CFrame, opts: SealGateOptions?): Model
	local openingW = (opts and opts.OpeningWidth) or 24
	local wallLen = (opts and opts.WallLength) or 96
	local style: ZabuzaLayout.GateStyle = (opts and opts.Style) or "Combat"
	local locked = if opts and opts.Locked ~= nil then opts.Locked else true
	local isBoss = (style == "BossZabuza")
	local accent = if locked then Palette.SealSealed else (if isBoss then Palette.PortalCyan else Palette.SealOpen)
	local labelText = (opts and opts.Label) or (if isBoss then "ALTAR DE LA NIEBLA · ZABUZA" else "SIGUIENTE TRAMO")
	local subLabelText = (opts and opts.SubLabel) or (if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza")

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 2.8
	local doorH = if isBoss then 24 else 19

	-- Pilares laterales de piedra gris
	for _, sx in ipairs({ -pillarX, pillarX }) do
		local plinth = makePart("Part", Vector3.new(5.8, 2.6, 5.8), cf * CFrame.new(sx, 1.3, 0), {
			Name = "GatePlinth",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillarDark,
		})
		local col = makePart("Part", Vector3.new(4.2, doorH + 5, 4.2), cf * CFrame.new(sx, (doorH + 5) * 0.5, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Concrete,
			Color = if isBoss then Palette.DarkIron else Palette.StonePillar,
		})
		local lantern = makePart("Part", Vector3.new(2.0, 2.0, 2.0), cf * CFrame.new(sx, doorH + 6.2, 0), {
			Name = "SealLantern",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = accent,
		})
		markDecorative(lantern, false)
		local light = Instance.new("PointLight")
		light.Color = accent
		light.Brightness = 2.0
		light.Range = 22
		light.Parent = lantern

		table.insert(parts, plinth)
		table.insert(parts, col)
		table.insert(parts, lantern)
	end

	-- Dintel superior de piedra y letrero legible
	local lintel = makePart("Part", Vector3.new(openingW + 14, 3.2, 5.4), cf * CFrame.new(0, doorH + 2.6, 0), {
		Name = "GateLintel",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillarDark,
	})
	table.insert(parts, lintel)

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, doorH + 5.8, 0), {
		Name = "GateCrestOrb",
		Transparency = 1,
		Color = accent,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "GateSignGui"
	gui.Size = UDim2.new(0, 260, 0, 56)
	gui.MaxDistance = 120
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = Color3.fromRGB(232, 246, 255)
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
	statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Color3.fromRGB(130, 245, 224)
	statusLbl.TextStrokeTransparency = 0.25
	statusLbl.Text = subLabelText
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	-- Hojas corredizas de madera reforzada/hierro con atributos ClosedCFrame / OpenCFrame
	local leafW = halfOpen - 0.1
	for _, side in ipairs({ -1, 1 }) do
		local closedCf = cf * CFrame.new(side * (leafW * 0.5), doorH * 0.5, 0)
		local openCf = cf * CFrame.new(side * (halfOpen + leafW * 0.55), doorH * 0.5, 0)

		local panel = makePart("Part", Vector3.new(leafW, doorH, 1.8), if locked then closedCf else openCf, {
			Name = "LeafPanel",
			Material = Enum.Material.WoodPlanks,
			Color = if isBoss then Palette.DarkIron else Palette.WoodDark,
			CanCollide = locked,
		})
		local trim = makePart("Part", Vector3.new(leafW - 0.8, 1.2, 2.2), (if locked then closedCf else openCf) * CFrame.new(0, 0, 0), {
			Name = "LeafIronStrap",
			Material = Enum.Material.Metal,
			Color = Palette.DarkIron,
		})
		markDecorative(trim, false)

		local leafModel = finalizeModel(if side == -1 then "LeftDoorLeaf" else "RightDoorLeaf", { panel, trim }, if locked then closedCf else openCf)
		leafModel:SetAttribute("ClosedCFrame", closedCf)
		leafModel:SetAttribute("OpenCFrame", openCf)
		table.insert(parts, leafModel)
	end

	-- Barrera visual de sello
	local barrier = makePart("Part", Vector3.new(openingW, doorH, 0.8), cf * CFrame.new(0, doorH * 0.5, 0), {
		Name = "SealBarrier",
		Material = Enum.Material.ForceField,
		Color = Palette.SealSealed,
		Transparency = if locked then 0.45 else 1,
		CanCollide = locked,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, barrier)

	-- Muretes bajos flanqueando el resto del ancho del puente
	local sideSpan = math.max(8, (wallLen - (openingW + 6)) * 0.5)
	for _, side in ipairs({ -1, 1 }) do
		local wx = side * (halfOpen + 5.2 + sideSpan * 0.5)
		local wing = makePart("Part", Vector3.new(sideSpan, 4.6, 3.0), cf * CFrame.new(wx, 2.3, 0), {
			Name = if side == -1 then "GateWingLeft" else "GateWingRight",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillar,
		})
		table.insert(parts, wing)
	end

	local model = finalizeModel("ExitSealGate", parts, cf)
	model:SetAttribute("Locked", locked)
	model:SetAttribute("GateStyle", style)
	return model
end

-- Portal 3D de Hunyuan (01_rift_portal_arch) situado DETRÁS de Zabuza (ZABUSA3.jpg).
-- Permanece sellado/apagado mientras Zabuza vive y se activa con energía turquesa-blanca al vencerlo.
function ZabuzaProps.KimimaroExitPortal(cf: CFrame, opts: PortalOptions?): Model
	local active = (opts ~= nil and opts.Active == true)
	local archH = (opts and opts.ArchHeight) or 30
	local targetLabel = (opts and opts.TargetLabel) or "BOSQUE DE KIMIMARO"
	local subLabel = (opts and opts.SubLabel) or (if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Zabuza")

	local parts: { Instance } = {}

	-- Pedestal escalonado (reutiliza 03_next_round_portal_pedestal de Hunyuan o fallback procedural)
	local pedestalMesh = ZabuzaProps.PropMesh("03_next_round_portal_pedestal", cf, 3.2, 34, true)
	if pedestalMesh then
		pedestalMesh.Name = "PortalPedestalMesh"
		table.insert(parts, pedestalMesh)
	else
		local baseStep = makePart("Part", Vector3.new(30, 2.0, 12), cf * CFrame.new(0, 1.0, 0), {
			Name = "PortalStepBase",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillarDark,
		})
		table.insert(parts, baseStep)
	end

	-- Arco 3D principal creado con Hunyuan: 01_rift_portal_arch (malla existente en NarutoPropMeshes)
	local archMesh = ZabuzaProps.PropMesh("01_rift_portal_arch", cf * CFrame.new(0, 1.4, 0), archH, 36, false)
	if archMesh then
		archMesh.Name = "HunyuanPortalArch"
		table.insert(parts, archMesh)
	else
		-- Respaldo procedural limpio estilo Torii de piedra (ZABUSA3.jpg) solo si no existe la malla en Studio
		for _, side in ipairs({ -1, 1 }) do
			local pillar = makePart("Part", Vector3.new(4.2, archH * 0.85, 4.2), cf * CFrame.new(side * 10.5, archH * 0.425, 0), {
				Name = "FallbackPortalPillar",
				Material = Enum.Material.Cobblestone,
				Color = Palette.StonePillarDark,
			})
			table.insert(parts, pillar)
		end
		local beam = makePart("Part", Vector3.new(30, 3.4, 5.2), cf * CFrame.new(0, archH * 0.82, 0), {
			Name = "FallbackPortalBeam",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillar,
		})
		local capBeam = makePart("Part", Vector3.new(36, 3.0, 5.8), cf * CFrame.new(0, archH * 0.94, 0), {
			Name = "FallbackPortalCap",
			Material = Enum.Material.Slate,
			Color = Palette.StoneWet,
		})
		table.insert(parts, beam)
		table.insert(parts, capBeam)
	end

	-- Núcleo de energía del portal (turquesa-blanco brillante al activarse)
	local coreCenter = cf * CFrame.new(0, archH * 0.43 + 1.2, 0)
	local portalCore = makePart("Part", Vector3.new(1.4, 17.5, 17.5), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if active then Palette.PortalCyan else Palette.PortalDormant,
		Transparency = if active then 0.22 else 0.86,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "PortalLight"
	coreLight.Color = Palette.PortalCyan
	coreLight.Brightness = if active then 4.5 else 0
	coreLight.Range = 46
	coreLight.Enabled = active
	coreLight.Parent = portalCore

	local vortexParticles = Instance.new("ParticleEmitter")
	vortexParticles.Name = "PortalVortexParticles"
	vortexParticles.Color = ColorSequence.new(Palette.PortalWhite, Palette.PortalTurquoise)
	vortexParticles.LightEmission = 0.85
	vortexParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(0.5, 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	vortexParticles.Lifetime = NumberRange.new(0.7, 1.4)
	vortexParticles.Rate = if active then 42 else 0
	vortexParticles.Speed = NumberRange.new(3, 8)
	vortexParticles.SpreadAngle = Vector2.new(180, 180)
	vortexParticles.Parent = portalCore

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "KimimaroPortalPrompt"
	prompt.ActionText = "Entrar al Portal"
	prompt.ObjectText = targetLabel
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 18
	prompt.Enabled = active
	prompt.Parent = portalCore
	table.insert(parts, portalCore)

	-- Anillo exterior luminoso en contraste turquesa-blanco (ZABUSA3.jpg)
	local innerRing = makePart("Part", Vector3.new(2.0, 19.6, 19.6), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalEnergyRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Palette.PortalWhite,
		Transparency = if active then 0.58 else 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, innerRing)

	-- Trigger invisible para cruzar caminando al portal una vez activo
	local trigger = makePart("Part", Vector3.new(18, 18, 6), coreCenter, {
		Name = "KimimaroPortalTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = active,
		CastShadow = false,
	})
	table.insert(parts, trigger)

	-- Letrero superior claro para el jugador
	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, archH + 5.2, 0), {
		Name = "PortalSignAnchor",
		Transparency = 1,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PortalSignGui"
	gui.Size = UDim2.new(0, 300, 0, 62)
	gui.MaxDistance = 160
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = if active then Palette.PortalWhite else Color3.fromRGB(185, 200, 210)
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
	statusLbl.TextColor3 = if active then Palette.PortalCyan else Color3.fromRGB(255, 146, 118)
	statusLbl.TextStrokeTransparency = 0.2
	statusLbl.Text = subLabel
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	local portalModel = finalizeModel("KimimaroExitPortal", parts, cf)
	portalModel:SetAttribute("Active", active)
	portalModel:SetAttribute("TargetStage", "Kimimaro")
	portalModel:SetAttribute("PortalMeshName", "01_rift_portal_arch")
	return portalModel
end

return ZabuzaProps
