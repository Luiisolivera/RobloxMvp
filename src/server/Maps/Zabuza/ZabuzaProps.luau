--!strict
-- Fábricas modulares de estructuras, escenarios y puertas con carteles de habilidad
-- para el Gran Puente de Zabuza (Tierra de las Olas), inspiradas en ZABUZA1.jpg, ZABUSA2.jpg y ZABUSA3.jpg.
-- Reutiliza mallas 3D existentes de Hunyuan en ReplicatedStorage.Assets.NarutoPropMeshes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ZabuzaLayout = require(script.Parent:WaitForChild("ZabuzaLayout"))
local Palette = ZabuzaLayout.Palette

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

export type AbilityDoorOptions = {
	DoorIndex: number,
	OpeningWidth: number?,
	Style: ZabuzaLayout.GateStyle?,
	UpgradeSlot: string?,
	Title: string,
	SubTitle: string?,
	DestinationLabel: string?,
	AccentColor: Color3?,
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

-- Clona y escala una malla 3D existente de ReplicatedStorage.Assets.NarutoPropMeshes (Hunyuan)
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

-- Sección de cubierta de puente de piedra/concreto con losas, juntas y bordes
function ZabuzaProps.BridgeDeckSection(cf: CFrame, width: number, length: number, addInsetPattern: boolean?): Model
	local parts: { Instance } = {}
	local deckThick = 3.4

	local slab = makePart("Part", Vector3.new(width, deckThick, length), cf * CFrame.new(0, -deckThick * 0.5, 0), {
		Name = "DeckSlab",
		Material = Enum.Material.Concrete,
		Color = Palette.StoneDeck,
	})
	table.insert(parts, slab)

	-- Moldura inferior escalonada bajo la losa para dar silueta robusta
	local skirt = makePart("Part", Vector3.new(width - 2.6, 1.8, length - 1.2), cf * CFrame.new(0, -deckThick - 0.9, 0), {
		Name = "DeckSkirt",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillarDark,
	})
	markDecorative(skirt, false)
	table.insert(parts, skirt)

	-- Bordillos laterales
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
		local centerStripW = math.min(18, width * 0.4)
		local strip = makePart("Part", Vector3.new(centerStripW, 0.14, length - 2), cf * CFrame.new(0, 0.03, 0), {
			Name = "CenterStoneRunner",
			Material = Enum.Material.Slate,
			Color = Palette.StoneDeckWarm,
		})
		markDecorative(strip, false)
		table.insert(parts, strip)

		local stepZ = 18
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

-- Tablero rectangular partido en una grilla exacta alrededor de huecos reales (para trampas de tablones podridos)
export type DeckHoleDef = {
	X: number, -- Centro X local relativo al tablero
	Z: number, -- Centro Z local relativo al tablero (recuerda: Z = -(F - midF))
	W: number, -- Ancho X del hueco
	L: number, -- Largo Z del hueco
}

function ZabuzaProps.BridgeDeckWithHoles(
	cf: CFrame,
	width: number,
	length: number,
	holes: { DeckHoleDef },
	addInsetPattern: boolean?
): Model
	if #holes == 0 then
		return ZabuzaProps.BridgeDeckSection(cf, width, length, addInsetPattern)
	end

	local parts: { Instance } = {}
	local deckThick = 3.4
	local halfW = width * 0.5
	local halfL = length * 0.5

	local xs: { number } = { -halfW, halfW }
	local zs: { number } = { -halfL, halfL }
	for _, h in ipairs(holes) do
		local x0 = math.clamp(h.X - h.W * 0.5, -halfW + 2, halfW - 2)
		local x1 = math.clamp(h.X + h.W * 0.5, -halfW + 2, halfW - 2)
		local z0 = math.clamp(h.Z - h.L * 0.5, -halfL + 2, halfL - 2)
		local z1 = math.clamp(h.Z + h.L * 0.5, -halfL + 2, halfL - 2)
		table.insert(xs, x0)
		table.insert(xs, x1)
		table.insert(zs, z0)
		table.insert(zs, z1)
	end
	table.sort(xs)
	table.sort(zs)

	local function dedupe(arr: { number }): { number }
		local out: { number } = {}
		for _, v in ipairs(arr) do
			if #out == 0 or math.abs(v - out[#out]) > 0.05 then
				table.insert(out, v)
			end
		end
		return out
	end
	xs = dedupe(xs)
	zs = dedupe(zs)

	local function isInsideHole(cx: number, cz: number): boolean
		for _, h in ipairs(holes) do
			if math.abs(cx - h.X) < h.W * 0.5 - 0.01 and math.abs(cz - h.Z) < h.L * 0.5 - 0.01 then
				return true
			end
		end
		return false
	end

	for ix = 1, #xs - 1 do
		local x0, x1 = xs[ix], xs[ix + 1]
		local cx = (x0 + x1) * 0.5
		local cw = x1 - x0
		for iz = 1, #zs - 1 do
			local z0, z1 = zs[iz], zs[iz + 1]
			local cz = (z0 + z1) * 0.5
			local cl = z1 - z0
			if not isInsideHole(cx, cz) and cw > 0.05 and cl > 0.05 then
				local slab = makePart("Part", Vector3.new(cw, deckThick, cl), cf * CFrame.new(cx, -deckThick * 0.5, cz), {
					Name = "DeckSlabCell",
					Material = Enum.Material.Concrete,
					Color = Palette.StoneDeck,
				})
				table.insert(parts, slab)
			end
		end
	end

	-- Marcos oscuros alrededor de cada hueco con holgura real en X, Y y Z (cero caras coplanares / cero z-fighting)
	for i, h in ipairs(holes) do
		local frameH = deckThick + 0.45 -- top = +0.30, bottom = -3.55 (envuelve sin empatar caras con DeckSlabCell)
		local frameY = -deckThick * 0.5 + 0.075
		local frameThick = 1.2
		for _, side in ipairs({ -1, 1 }) do
			local edgeX = makePart("Part", Vector3.new(frameThick, frameH, h.L - 0.4), cf * CFrame.new(h.X + side * (h.W * 0.5 + 0.45), frameY, h.Z), {
				Name = "HoleFrameX_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = Palette.StonePillarDark,
			})
			markDecorative(edgeX, false)
			table.insert(parts, edgeX)

			local edgeZ = makePart("Part", Vector3.new(h.W + 2.3, frameH + 0.06, frameThick), cf * CFrame.new(h.X, frameY, h.Z + side * (h.L * 0.5 + 0.45)), {
				Name = "HoleFrameZ_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = Palette.StonePillarDark,
			})
			markDecorative(edgeZ, false)
			table.insert(parts, edgeZ)
		end
	end

	-- Bordillos laterales
	for _, side in ipairs({ -1, 1 }) do
		local curb = makePart("Part", Vector3.new(2.2, 0.55, length), cf * CFrame.new(side * (width * 0.5 - 1.1), 0.275, 0), {
			Name = if side == -1 then "CurbLeft" else "CurbRight",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneSlabDark,
		})
		markDecorative(curb, true)
		table.insert(parts, curb)
	end

	-- Juntas decorativas respetando los huecos
	if addInsetPattern then
		local stepZ = 18
		local count = math.max(1, math.floor(length / stepZ))
		for i = 0, count - 1 do
			local lz = -length * 0.5 + stepZ * (i + 0.5)
			local overlaps = false
			for _, h in ipairs(holes) do
				if math.abs(lz - h.Z) < h.L * 0.5 + 0.8 then
					overlaps = true
					break
				end
			end
			if not overlaps then
				local joint = makePart("Part", Vector3.new(width - 5, 0.12, 0.65), cf * CFrame.new(0, 0.05, lz), {
					Name = "SlabJoint_" .. tostring(i + 1),
					Material = Enum.Material.Slate,
					Color = Palette.StoneJoint,
				})
				markDecorative(joint, false)
				table.insert(parts, joint)
			end
		end
	end

	return finalizeModel("BridgeDeckSection", parts, cf)
end

-- Plataforma circular sobre el mar con base sumergida, anillos decorativos y balaustres
function ZabuzaProps.CircularBridgeDeck(
	cf: CFrame,
	radius: number,
	deckToWaterDrop: number,
	entryHalfWidth: number,
	skipDoorArcs: { { X: number, F: number, RadiusMargin: number } }?,
	addInnerRing: boolean?
): Model
	local parts: { Instance } = {}

	local disc = makePart("Part", Vector3.new(3.6, radius * 2.08, radius * 2.08), cf * CFrame.new(0, -1.8, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CircularDeckDisc",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Concrete,
		Color = Palette.StoneDeck,
	})
	table.insert(parts, disc)

	local skirt = makePart("Part", Vector3.new(2.2, radius * 1.98, radius * 1.98), cf * CFrame.new(0, -4.6, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CircularDeckSkirt",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillarDark,
	})
	markDecorative(skirt, false)
	table.insert(parts, skirt)

	local subPierH = deckToWaterDrop + 12
	local subPier = makePart("Part", Vector3.new(subPierH, radius * 1.62, radius * 1.62), cf * CFrame.new(0, -3.6 - subPierH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CircularSubPier",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Rock,
		Color = Palette.StoneWet,
	})
	markDecorative(subPier, false)
	table.insert(parts, subPier)

	if addInnerRing then
		local outerRing = makePart("Part", Vector3.new(0.16, radius * 1.44, radius * 1.44), cf * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "InnerRingOuter",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Slate,
			Color = Palette.StoneSlabDark,
		})
		local innerFill = makePart("Part", Vector3.new(0.18, radius * 1.28, radius * 1.28), cf * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "InnerRingFill",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Slate,
			Color = Palette.StoneDeckWarm,
		})
		markDecorative(outerRing, false)
		markDecorative(innerFill, false)
		table.insert(parts, outerRing)
		table.insert(parts, innerFill)
	end

	-- Barandillas perimetrales respetando el acceso de entrada y las bahías de salida
	local segs = 16
	local rimR = radius + 0.8
	local segLen = (2 * math.pi * rimR) / segs
	for i = 1, segs do
		local ang = ((i - 0.5) / segs) * math.pi * 2
		local lx = math.sin(ang) * rimR
		local lz = math.cos(ang) * rimR -- +Z local = sur (entrada)
		local lfFromCenter = -lz -- +F local = norte (salidas)

		local skip = (lz > 0 and math.abs(lx) < entryHalfWidth + 4)
		if not skip and skipDoorArcs then
			for _, arc in ipairs(skipDoorArcs) do
				local dx = lx - arc.X
				local df = lfFromCenter - arc.F
				if math.sqrt(dx * dx + df * df) < arc.RadiusMargin then
					skip = true
					break
				end
			end
		end

		if not skip then
			local rail = ZabuzaProps.StoneBalusterRailing(
				cf * CFrame.new(lx, 0, lz) * CFrame.Angles(0, ang + math.pi * 0.5, 0),
				segLen + 0.5,
				false
			)
			table.insert(parts, rail)
		end
	end

	return finalizeModel("CircularBridgeDeck", parts, cf)
end

-- Arco y pilastra de soporte que bajan desde la cubierta hasta sumergirse en el agua
function ZabuzaProps.BridgeArchPier(cf: CFrame, width: number, deckToWaterDrop: number): Model
	local parts: { Instance } = {}
	local totalH = deckToWaterDrop + 8
	local pierW = 10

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

	local span = math.max(12, width - pierW * 1.4)
	local beam = makePart("Part", Vector3.new(span, 4.2, 14), cf * CFrame.new(0, -5.2, 0), {
		Name = "ArchBeam",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillarDark,
	})
	markDecorative(beam, true)
	table.insert(parts, beam)

	for _, side in ipairs({ -1, 1 }) do
		local wedge = makePart(
			"WedgePart",
			Vector3.new(12, 8.5, 11),
			cf * CFrame.new(side * (span * 0.5 - 4.2), -9.6, 0) * CFrame.Angles(0, side == -1 and math.rad(-90) or math.rad(90), math.rad(180)),
			{
				Name = "ArchHaunch",
				Material = Enum.Material.Cobblestone,
				Color = Palette.StonePillarDark,
			}
		)
		markDecorative(wedge, false)
		table.insert(parts, wedge)
	end

	return finalizeModel("BridgeArchPier", parts, cf)
end

-- Barandilla de piedra optimizada con postes cuadrados y balaustres (modo simplified = parapeto limpio de bajo costo)
function ZabuzaProps.StoneBalusterRailing(cf: CFrame, length: number, damaged: boolean?, simplified: boolean?): Model
	local parts: { Instance } = {}

	local plinth = makePart("Part", Vector3.new(1.8, 1.0, length), cf * CFrame.new(0, 0.5, 0), {
		Name = "RailingPlinth",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneSlabDark,
	})
	markDecorative(plinth, false)
	plinth.CanCollide = true
	table.insert(parts, plinth)

	if simplified then
		local wall = makePart("Part", Vector3.new(1.3, 3.0, length), cf * CFrame.new(0, 2.5, 0), {
			Name = "ParapetWall",
			Material = Enum.Material.Concrete,
			Color = Palette.StonePillar,
		})
		markDecorative(wall, false)
		local coping = makePart("Part", Vector3.new(1.8, 0.55, length), cf * CFrame.new(0, 4.2, 0), {
			Name = "ParapetCoping",
			Material = Enum.Material.Concrete,
			Color = Palette.StoneSlabLight,
		})
		markDecorative(coping, false)
		table.insert(parts, wall)
		table.insert(parts, coping)
		for _, lz in ipairs({ -length * 0.48, length * 0.48 }) do
			local endPost = makePart("Part", Vector3.new(2.2, 4.6, 2.2), cf * CFrame.new(0, 2.3, lz), {
				Name = "RailingEndPost",
				Material = Enum.Material.Cobblestone,
				Color = Palette.StonePillar,
			})
			markDecorative(endPost, false)
			table.insert(parts, endPost)
		end
		return finalizeModel("StoneBalusterRailing", parts, cf)
	end

	local postSpacing = 18
	local postCount = math.max(2, math.floor(length / postSpacing) + 1)
	local actualSpacing = length / (postCount - 1)

	-- Pasamanos continuo cuando la barandilla no está rota (reduce ~8x draw calls)
	if not damaged then
		local fullRail = makePart("Part", Vector3.new(1.4, 0.7, length), cf * CFrame.new(0, 3.65, 0), {
			Name = "TopRailFull",
			Material = Enum.Material.Concrete,
			Color = Palette.StoneSlabLight,
		})
		markDecorative(fullRail, false)
		table.insert(parts, fullRail)
	end

	for i = 0, postCount - 1 do
		local lz = -length * 0.5 + i * actualSpacing
		local isBrokenMid = (damaged == true) and (i == math.floor(postCount * 0.5))
		local postH = if isBrokenMid then 2.6 else 4.4
		local post = makePart("Part", Vector3.new(2.2, postH, 2.2), cf * CFrame.new(0, postH * 0.5, lz), {
			Name = "RailingPost_" .. tostring(i + 1),
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillar,
		})
		markDecorative(post, false)
		post.CanCollide = true
		table.insert(parts, post)

		if not isBrokenMid then
			local cap = makePart("Part", Vector3.new(2.65, 0.55, 2.65), cf * CFrame.new(0, postH + 0.25, lz), {
				Name = "PostCap_" .. tostring(i + 1),
				Material = Enum.Material.Concrete,
				Color = Palette.StoneSlabLight,
			})
			markDecorative(cap, false)
			table.insert(parts, cap)
		end

		if i < postCount - 1 and not isBrokenMid then
			if damaged then
				local gapMid = lz + actualSpacing * 0.5
				local topRail = makePart("Part", Vector3.new(1.4, 0.7, actualSpacing - 1.6), cf * CFrame.new(0, 3.65, gapMid), {
					Name = "TopRail_" .. tostring(i + 1),
					Material = Enum.Material.Concrete,
					Color = Palette.StoneSlabLight,
				})
				markDecorative(topRail, false)
				table.insert(parts, topRail)
			end

			for b = 1, 2 do
				local bz = lz + (actualSpacing * b) / 3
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

	return finalizeModel("StoneBalusterRailing", parts, cf)
end

-- Torre de andamio de madera envejecida al borde del puente
function ZabuzaProps.ScaffoldingTower(cf: CFrame, height: number?, levels: number?): Model
	local parts: { Instance } = {}
	local h = height or 18
	local lvls = levels or 2
	local w = 10
	local d = 14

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

-- Grúa rústica de madera de construcción con brazo inclinado y polea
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

	for _, ang in ipairs({ 0, 90, 180, 270 }) do
		local strut = makePart("Part", Vector3.new(0.95 * s, 9 * s, 0.95 * s), cf * CFrame.Angles(0, math.rad(ang), 0) * CFrame.new(0, 4.2 * s, 2.2 * s) * CFrame.Angles(math.rad(-28), 0, 0), {
			Name = "BaseStrut",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		markDecorative(strut, false)
		table.insert(parts, strut)
	end

	local jibLen = 19 * s
	local jib = makePart("Part", Vector3.new(1.4 * s, 1.4 * s, jibLen), cf * CFrame.new(0, mastH - 1.5 * s, jibLen * 0.36) * CFrame.Angles(math.rad(-22), 0, 0), {
		Name = "CraneJib",
		Material = Enum.Material.Wood,
		Color = Palette.WoodLight,
	})
	markDecorative(jib, true)
	table.insert(parts, jib)

	local counter = makePart("Part", Vector3.new(3.2 * s, 2.6 * s, 2.8 * s), cf * CFrame.new(0, mastH - 3.6 * s, -4.6 * s), {
		Name = "CounterWeight",
		Material = Enum.Material.Rock,
		Color = Palette.StonePillarDark,
	})
	markDecorative(counter, false)
	table.insert(parts, counter)

	local pulley = makePart("Part", Vector3.new(1.8 * s, 2.4 * s, 1.8 * s), cf * CFrame.new(0, mastH - 3.8 * s, jibLen * 0.72), {
		Name = "PulleyBlock",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	markDecorative(pulley, false)
	table.insert(parts, pulley)

	return finalizeModel("WoodenCrane", parts, cf)
end

-- Pórtico de pilares monumentales y vigas de madera flanqueando una avenida (ZABUSA2.jpg)
function ZabuzaProps.GantryArch(cf: CFrame, spanHalfWidth: number, pillarHeight: number?): Model
	local parts: { Instance } = {}
	local pillarH = pillarHeight or 32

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

-- Galería elevada lateral para dar verticalidad a Combat_EsclusaTorii
function ZabuzaProps.RaisedSideGallery(cf: CFrame, length: number, side: number): Model
	local parts: { Instance } = {}
	local w = 10
	local elev = 6.2

	local deck = makePart("Part", Vector3.new(w, 1.4, length), cf * CFrame.new(0, elev, 0), {
		Name = "GalleryDeck",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillar,
	})
	markDecorative(deck, true)
	table.insert(parts, deck)

	local trim = makePart("Part", Vector3.new(w + 0.8, 0.8, length + 0.8), cf * CFrame.new(0, elev - 0.8, 0), {
		Name = "GalleryCornice",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	markDecorative(trim, false)
	table.insert(parts, trim)

	-- Soportes cada 22 studs
	local postCount = math.max(2, math.floor(length / 22) + 1)
	for i = 0, postCount - 1 do
		local lz = -length * 0.5 + 4 + (length - 8) * (i / (postCount - 1))
		local col = makePart("Part", Vector3.new(2.2, elev, 2.2), cf * CFrame.new(-side * (w * 0.35), elev * 0.5, lz), {
			Name = "GallerySupport_" .. tostring(i + 1),
			Material = Enum.Material.Concrete,
			Color = Palette.StonePillarDark,
		})
		markDecorative(col, true)
		table.insert(parts, col)
	end

	-- Barandilla interior de la galería elevada
	local rail = ZabuzaProps.StoneBalusterRailing(cf * CFrame.new(-side * (w * 0.42), elev + 0.7, 0), length - 4, false)
	table.insert(parts, rail)

	return finalizeModel("RaisedSideGallery", parts, cf)
end

-- Arco Torii de piedra (Hunyuan 39_torii_gate o respaldo esculpido fiel a ZABUSA3.jpg)
function ZabuzaProps.StoneToriiArch(cf: CFrame, targetHeight: number?): Model
	local h = targetHeight or 28
	local parts: { Instance } = {}

	local mesh = ZabuzaProps.PropMesh("39_torii_gate", cf, h, h * 1.45, false)
	if mesh then
		mesh.Name = "ToriiGateMesh"
		table.insert(parts, mesh)
		return finalizeModel("StoneToriiArch", parts, cf)
	end

	-- Respaldo procedural de piedra tallada
	for _, side in ipairs({ -1, 1 }) do
		local plinth = makePart("Part", Vector3.new(5.2, 3.0, 5.2), cf * CFrame.new(side * 12, 1.5, 0), {
			Name = "ToriiPlinth",
			Material = Enum.Material.Rock,
			Color = Palette.StoneWet,
		})
		local col = makePart("Part", Vector3.new(3.6, h * 0.85, 3.6), cf * CFrame.new(side * 12, h * 0.425, 0), {
			Name = "ToriiPillar",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillarDark,
		})
		table.insert(parts, plinth)
		table.insert(parts, col)
	end
	local lowerBeam = makePart("Part", Vector3.new(32, 2.4, 3.2), cf * CFrame.new(0, h * 0.74, 0), {
		Name = "ToriiNuki",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillar,
	})
	local topBeam = makePart("Part", Vector3.new(38, 3.0, 5.2), cf * CFrame.new(0, h * 0.9, 0), {
		Name = "ToriiKasagi",
		Material = Enum.Material.Slate,
		Color = Palette.StoneWet,
	})
	table.insert(parts, lowerBeam)
	table.insert(parts, topBeam)
	return finalizeModel("StoneToriiArch", parts, cf)
end

-- Espolón de puente colapsado sobresaliendo hacia la niebla (Combat_RuinaQuebrada)
function ZabuzaProps.BrokenBridgeSpur(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}

	local slab = makePart("Part", Vector3.new(width, 3.0, length), cf * CFrame.new(0, -1.5, 0), {
		Name = "BrokenSpurDeck",
		Material = Enum.Material.Concrete,
		Color = Palette.StonePillar,
	})
	markDecorative(slab, true)
	table.insert(parts, slab)

	local tip = makePart("WedgePart", Vector3.new(width - 2, 2.8, 10), cf * CFrame.new(0, -2.4, length * 0.5 + 3.5) * CFrame.Angles(math.rad(14), 0, math.rad(180)), {
		Name = "BrokenSpurTip",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillarDark,
	})
	markDecorative(tip, false)
	table.insert(parts, tip)

	local stubPier = makePart("Part", Vector3.new(width * 0.55, 18, 6), cf * CFrame.new(0, -10.5, -length * 0.25), {
		Name = "BrokenSpurPier",
		Material = Enum.Material.Rock,
		Color = Palette.StoneWet,
	})
	markDecorative(stubPier, false)
	table.insert(parts, stubPier)

	return finalizeModel("BrokenBridgeSpur", parts, cf)
end

-- Columna monumental desgastada (entera o fracturada) para Combat_RotondaPilares
function ZabuzaProps.TallColonnadePillar(cf: CFrame, height: number, broken: boolean?): Model
	local parts: { Instance } = {}
	local h = if broken then height * 0.58 else height

	local plinth = makePart("Part", Vector3.new(7.4, 3.2, 7.4), cf * CFrame.new(0, 1.6, 0), {
		Name = "ColPlinth",
		Material = Enum.Material.Rock,
		Color = Palette.StoneWet,
	})
	local shaft = makePart("Part", Vector3.new(5.0, h, 5.0), cf * CFrame.new(0, 3.2 + h * 0.5, 0), {
		Name = "ColShaft",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillar,
	})
	local band = makePart("Part", Vector3.new(5.6, 1.0, 5.6), cf * CFrame.new(0, 3.2 + h * 0.35, 0), {
		Name = "ColIronBand",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	markDecorative(band, false)
	table.insert(parts, plinth)
	table.insert(parts, shaft)
	table.insert(parts, band)

	if not broken then
		local cap = makePart("Part", Vector3.new(7.0, 2.2, 7.0), cf * CFrame.new(0, 3.2 + h + 1.1, 0), {
			Name = "ColCap",
			Material = Enum.Material.Concrete,
			Color = Palette.StoneSlabLight,
		})
		table.insert(parts, cap)
	else
		local shard = makePart("WedgePart", Vector3.new(4.8, 3.4, 3.6), cf * CFrame.new(0, 3.2 + h + 1.4, -0.4) * CFrame.Angles(0, math.rad(25), 0), {
			Name = "ColBrokenTop",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneSlabDark,
		})
		markDecorative(shard, true)
		table.insert(parts, shard)
	end

	return finalizeModel("TallColonnadePillar", parts, cf)
end

-- Barrera improvisada de tablones de madera de obra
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

-- Pila de bloques de piedra tallada para construcción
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

-- Grupo de cajas y barriles de suministros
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

-- Pila de maderos apilados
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

-- Poste de farol (cálido ámbar para eventos de Mercader/Refugio o cian brumoso para combate)
function ZabuzaProps.HarborLanternPost(cf: CFrame, warm: boolean?): Model
	local parts: { Instance } = {}
	local isWarm = (warm == true)
	local glowColor = if isWarm then Palette.LanternWarm else Palette.BrazierCyan

	local post = makePart("Part", Vector3.new(0.9, 10.5, 0.9), cf * CFrame.new(0, 5.25, 0), {
		Name = "LanternPost",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	local arm = makePart("Part", Vector3.new(0.7, 0.7, 3.2), cf * CFrame.new(0, 10.1, 1.1), {
		Name = "LanternArm",
		Material = Enum.Material.Wood,
		Color = Palette.WoodMid,
	})
	local lamp = makePart("Part", Vector3.new(1.6, 2.2, 1.6), cf * CFrame.new(0, 8.6, 2.2), {
		Name = "LanternGlow",
		Material = Enum.Material.Neon,
		Color = glowColor,
		Transparency = 0.15,
	})
	markDecorative(post, true)
	markDecorative(arm, false)
	markDecorative(lamp, false)

	local light = Instance.new("PointLight")
	light.Color = glowColor
	light.Brightness = if isWarm then 2.4 else 1.5
	light.Range = 26
	light.Parent = lamp

	table.insert(parts, post)
	table.insert(parts, arm)
	table.insert(parts, lamp)
	return finalizeModel("HarborLanternPost", parts, cf)
end

-- Pedestal / farol de piedra flanqueando el camino hacia el portal o puertas
function ZabuzaProps.PortalFlankBrazier(cf: CFrame, glowColorOverride: Color3?): Model
	local parts: { Instance } = {}
	local glowCol = glowColorOverride or Palette.BrazierCyan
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
		Color = glowCol,
		Transparency = 0.22,
	})
	markDecorative(ember, false)
	local light = Instance.new("PointLight")
	light.Color = glowCol
	light.Brightness = 1.6
	light.Range = 22
	light.Parent = ember
	table.insert(parts, ember)

	return finalizeModel("PortalFlankBrazier", parts, cf)
end

-- Puesto de mercado acogedor al borde (deja el centro completamente vacío para el Mercader)
function ZabuzaProps.MerchantStallCluster(cf: CFrame): Model
	local parts: { Instance } = {}
	local stallBase = ZabuzaProps.PropMesh("04_shop_stall_base", cf, 11.5, 18, true)
	if stallBase then
		table.insert(parts, stallBase)
	else
		local frame = ZabuzaProps.PropMesh("31_market_stall_frame", cf, 11.5, 18, true)
		if frame then
			table.insert(parts, frame)
		else
			table.insert(parts, makePart("Part", Vector3.new(14, 1.2, 6), cf * CFrame.new(0, 0.6, 0), { Name = "StallBase", Material = Enum.Material.WoodPlanks, Color = Palette.WoodMid }))
			table.insert(parts, makePart("Part", Vector3.new(15, 0.8, 7), cf * CFrame.new(0, 9.8, 0), { Name = "StallRoof", Material = Enum.Material.Wood, Color = Palette.WoodDark }))
		end
	end

	local lantern = ZabuzaProps.HarborLanternPost(cf * CFrame.new(8.5, 0, 2) * CFrame.Angles(0, math.rad(-90), 0), true)
	table.insert(parts, lantern)
	local bench = ZabuzaProps.PropMesh("46_village_wooden_bench", cf * CFrame.new(-8.5, 0, 3.5) * CFrame.Angles(0, math.rad(15), 0), 3.4, nil, true)
	if bench then
		table.insert(parts, bench)
	end
	return finalizeModel("MerchantStallCluster", parts, cf)
end

-- Rincón de hoguera para el refugio vacío del personaje de ayuda
function ZabuzaProps.CampfireCoveCluster(cf: CFrame): Model
	local parts: { Instance } = {}
	local campfire = ZabuzaProps.PropMesh("33_campfire_base", cf, 2.2, 6.5, true)
	if campfire then
		table.insert(parts, campfire)
	else
		table.insert(parts, makePart("Part", Vector3.new(1.0, 5.2, 5.2), cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), { Name = "CampfireRing", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Rock, Color = Palette.StonePillarDark }))
	end

	local flame = makePart("Part", Vector3.new(1.8, 2.2, 1.8), cf * CFrame.new(0, 1.8, 0), {
		Name = "CampfireFlame",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Palette.CampfireGlow,
		Transparency = 0.25,
	})
	markDecorative(flame, false)
	local light = Instance.new("PointLight")
	light.Color = Palette.CampfireGlow
	light.Brightness = 2.8
	light.Range = 34
	light.Parent = flame

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "CampfireEmbers"
	embers.Color = ColorSequence.new(Palette.LanternWarm, Palette.CampfireGlow)
	embers.LightEmission = 0.9
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
	embers.Lifetime = NumberRange.new(1.0, 2.0)
	embers.Rate = 10
	embers.Speed = NumberRange.new(2, 4.5)
	embers.SpreadAngle = Vector2.new(25, 25)
	embers.Parent = flame
	table.insert(parts, flame)

	local bench = ZabuzaProps.PropMesh("46_village_wooden_bench", cf * CFrame.new(-6.2, 0, -2.5) * CFrame.Angles(0, math.rad(68), 0), 3.4, nil, true)
	if bench then
		table.insert(parts, bench)
	end
	return finalizeModel("CampfireCoveCluster", parts, cf)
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

-- Tramo de puente roto/inconcluso en el horizonte sobre el mar (ZABUZA1.jpg)
function ZabuzaProps.DistantBridgeSpan(cf: CFrame, length: number?): Model
	local len = length or 110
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

-- Marcador discreto y elegante para las cámaras de evento VACÍAS (Mercader, Aliado, Santuario, Bodega).
-- Deja el área central libre y sin obstáculos, con un marcador invisible "EventPlaceholderSpawn".
function ZabuzaProps.EventPlaceholderPad(cf: CFrame, eventKind: ZabuzaLayout.EventKind, title: string, desc: string): Model
	local parts: { Instance } = {}

	local ringColor = if eventKind == "Merchant"
		then Palette.EventGold
		elseif eventKind == "HelperNPC" then Palette.CampfireGlow
		elseif eventKind == "Shrine" then Palette.BrazierCyan
		else Palette.StoneSlabLight

	-- Anillo en el suelo sin colisión que señala el punto reservado para colocar el futuro NPC/evento
	local pad = makePart("Part", Vector3.new(0.18, 12.5, 12.5), cf * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "EventPadRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.StonePillarDark,
	})
	local padGlow = makePart("Part", Vector3.new(0.2, 10.6, 10.6), cf * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "EventPadAccent",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = ringColor,
		Transparency = 0.72,
	})
	markDecorative(pad, false)
	markDecorative(padGlow, false)
	table.insert(parts, pad)
	table.insert(parts, padGlow)

	-- Ancla invisible lista para que el equipo spawnee aquí al Mercader / Aliado / etc.
	local spawnMarker = makePart("Part", Vector3.new(3, 0.5, 3), cf * CFrame.new(0, 0.25, 0), {
		Name = "EventPlaceholderSpawn",
		Transparency = 1,
	})
	markDecorative(spawnMarker, false)
	spawnMarker:SetAttribute("EventKind", eventKind)
	spawnMarker:SetAttribute("EventLabel", title)
	table.insert(parts, spawnMarker)

	-- Cartel sutil flotante indicando el propósito reservado de la cámara vacía
	local gui = Instance.new("BillboardGui")
	gui.Name = "EventPlaceholderGui"
	gui.Size = UDim2.new(0, 260, 0, 56)
	gui.StudsOffset = Vector3.new(0, 6.5, 0)
	gui.MaxDistance = 110
	gui.AlwaysOnTop = false
	gui.Parent = spawnMarker

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 22, 30)
	bg.BackgroundTransparency = 0.28
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = ringColor
	stroke.Thickness = 1.5
	stroke.Transparency = 0.35
	stroke.Parent = bg

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, -12, 0.52, 0)
	tLbl.Position = UDim2.fromOffset(6, 2)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.GothamBold
	tLbl.TextScaled = true
	tLbl.TextColor3 = ringColor
	tLbl.Text = title
	tLbl.Parent = bg

	local dLbl = Instance.new("TextLabel")
	dLbl.Size = UDim2.new(1, -12, 0.4, 0)
	dLbl.Position = UDim2.new(0, 6, 0.56, 0)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Enum.Font.Gotham
	dLbl.TextScaled = true
	dLbl.TextColor3 = Color3.fromRGB(220, 232, 240)
	dLbl.Text = desc
	dLbl.Parent = bg

	return finalizeModel("EventPlaceholderPad", parts, cf)
end

-- Puente conector visible detrás de cada puerta activa: nace a ras del marco (z=0)
-- y se proyecta hacia afuera (-Z local) sobre el mar hacia la siguiente sala.
function ZabuzaProps.ConnectingBridgeSpan(
	cf: CFrame,
	width: number,
	length: number,
	dropToWater: number,
	accentColor: Color3?
): Model
	local parts: { Instance } = {}
	local centerCf = cf * CFrame.new(0, 0, -length * 0.5)

	-- Tablero sólido optimizado del puente exterior (sin juntas micro extra)
	local deck = ZabuzaProps.BridgeDeckSection(centerCf, width, length, false)
	table.insert(parts, deck)

	-- Una sola pila de arco centrada hacia el mar
	local pier = ZabuzaProps.BridgeArchPier(cf * CFrame.new(0, 0, -length * 0.45), width, dropToWater)
	table.insert(parts, pier)

	-- Parapetos simplificados y 1 linterna guía por lado (reduce ~80% las piezas y luces dinámicas)
	for _, side in ipairs({ -1, 1 }) do
		local rail = ZabuzaProps.StoneBalusterRailing(
			centerCf * CFrame.new(side * (width * 0.5 - 0.8), 0, 0),
			length - 2,
			false,
			true
		)
		table.insert(parts, rail)

		local post = makePart("Part", Vector3.new(1.1, 6.2, 1.1), cf * CFrame.new(side * (width * 0.5 - 2.0), 3.1, -18), {
			Name = "BridgeGuidePost",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		markDecorative(post, false)
		local lamp = makePart("Part", Vector3.new(1.3, 1.3, 1.3), cf * CFrame.new(side * (width * 0.5 - 2.0), 6.6, -18), {
			Name = "BridgeGuideLamp",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = accentColor or Palette.LanternWarm,
		})
		markDecorative(lamp, false)
		local light = Instance.new("PointLight")
		light.Color = accentColor or Palette.LanternWarm
		light.Brightness = 1.6
		light.Range = 22
		light.Parent = lamp
		table.insert(parts, post)
		table.insert(parts, lamp)
	end

	-- Banco de niebla suave al fondo del puente para sugerir que continúa hacia la otra sala
	local mist = ZabuzaProps.MistVolume(cf * CFrame.new(0, 5.5, -length + 6), Vector3.new(width + 26, 13, 28), 7)
	table.insert(parts, mist)

	return finalizeModel("ConnectingBridgeSpan", parts, cf)
end

-- Cierre arquitectónico para una bahía de puerta NO usada (cuando solo salen 1 o 2 puertas)
function ZabuzaProps.ClosedBayWall(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	local rail = ZabuzaProps.StoneBalusterRailing(cf * CFrame.Angles(0, math.rad(90), 0), width + 2, false)
	table.insert(parts, rail)

	local barrier = ZabuzaProps.TimberPlankBarrier(cf * CFrame.new(0, 0, 1.2), math.max(8, width - 2))
	table.insert(parts, barrier)

	local blocker = makePart("Part", Vector3.new(width + 4, 24, 3.5), cf * CFrame.new(0, 12, 0), {
		Name = "ClosedBayBlocker",
		Transparency = 1,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, blocker)

	return finalizeModel("ClosedBayWall", parts, cf)
end

-- Puerta de bifurcación no lineal con CARTEL FÍSICO (SurfaceGui + BillboardGui)
-- que indica claramente qué habilidad sube +1 nivel al cruzarla y el escenario destino.
function ZabuzaProps.AbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions): Model
	local openingW = opts.OpeningWidth or 18
	local style: ZabuzaLayout.GateStyle = opts.Style or "Combat"
	local locked = if opts.Locked ~= nil then opts.Locked else true
	local isBoss = (style == "BossZabuza")
	local isEvent = (style == "Event")
	local abilityColor = opts.AccentColor or (if isBoss then Palette.PortalCyan elseif isEvent then Palette.EventGold else Palette.SealOpen)
	local visualAccent = if locked then Palette.SealSealed else abilityColor

	local badgeText = if isBoss
		then "☠ MINIJEFE · ZABUZA"
		elseif isEvent then "✦ CÁMARA DE EVENTO · VACÍA"
		else "⚔ COMBATE"
	local subText = opts.SubTitle or "Al pasar esta puerta: +1 Nivel"
	local destText = opts.DestinationLabel or "Escenario aleatorio"
	local statusText = if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Cruza esta puerta"

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 2.4
	local doorH = if isBoss then 22 else 17

	-- Pilares laterales escalonados
	for _, sx in ipairs({ -pillarX, pillarX }) do
		local plinth = makePart("Part", Vector3.new(5.2, 2.4, 5.2), cf * CFrame.new(sx, 1.2, 0), {
			Name = "GatePlinth",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillarDark,
		})
		local col = makePart("Part", Vector3.new(3.8, doorH + 4.5, 3.8), cf * CFrame.new(sx, (doorH + 4.5) * 0.5, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Concrete,
			Color = if isBoss then Palette.DarkIron else Palette.StonePillar,
		})
		local cap = makePart("Part", Vector3.new(4.8, 1.2, 4.8), cf * CFrame.new(sx, doorH + 4.8, 0), {
			Name = "GatePillarCap",
			Material = Enum.Material.Slate,
			Color = Palette.StoneWet,
		})
		local lantern = makePart("Part", Vector3.new(2.2, 2.2, 2.2), cf * CFrame.new(sx, doorH + 6.4, 0), {
			Name = "SealLantern",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = visualAccent,
		})
		markDecorative(cap, false)
		markDecorative(lantern, false)
		local light = Instance.new("PointLight")
		light.Color = visualAccent
		light.Brightness = 2.2
		light.Range = 24
		light.Parent = lantern

		table.insert(parts, plinth)
		table.insert(parts, col)
		table.insert(parts, cap)
		table.insert(parts, lantern)
	end

	-- Dintel superior de piedra y franja luminosa del color de la habilidad
	local lintel = makePart("Part", Vector3.new(openingW + 12, 3.0, 5.0), cf * CFrame.new(0, doorH + 2.2, 0), {
		Name = "GateLintel",
		Material = Enum.Material.Cobblestone,
		Color = if isBoss then Palette.DarkIron else Palette.StonePillarDark,
	})
	local accentBand = makePart("Part", Vector3.new(openingW + 4, 0.7, 5.3), cf * CFrame.new(0, doorH + 0.85, 0), {
		Name = "AbilityColorBand",
		Material = Enum.Material.Neon,
		Color = abilityColor,
		Transparency = if locked then 0.35 else 0.05,
	})
	markDecorative(accentBand, false)
	table.insert(parts, lintel)
	table.insert(parts, accentBand)

	-- Tablón físico de madera con SurfaceGui mirando hacia el jugador (+Z local = Enum.NormalId.Back)
	local board = makePart("Part", Vector3.new(math.min(18, openingW + 2), 5.6, 0.7), cf * CFrame.new(0, doorH + 6.8, 1.8) * CFrame.Angles(math.rad(-14), 0, 0), {
		Name = "AbilitySignBoard",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.WoodDark,
	})
	markDecorative(board, true)

	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Name = "DoorSurfaceSign"
	surfaceGui.Face = Enum.NormalId.Back
	surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surfaceGui.PixelsPerStud = 28
	surfaceGui.LightInfluence = 0.15
	surfaceGui.Parent = board

	local sBg = Instance.new("Frame")
	sBg.Size = UDim2.fromScale(1, 1)
	sBg.BackgroundColor3 = Color3.fromRGB(20, 26, 36)
	sBg.BackgroundTransparency = 0.08
	sBg.BorderSizePixel = 0
	sBg.Parent = surfaceGui

	local sStroke = Instance.new("UIStroke")
	sStroke.Color = abilityColor
	sStroke.Thickness = 4
	sStroke.Parent = sBg

	local sBadge = Instance.new("TextLabel")
	sBadge.Name = "Badge"
	sBadge.Size = UDim2.new(1, -14, 0.24, 0)
	sBadge.Position = UDim2.fromOffset(7, 4)
	sBadge.BackgroundTransparency = 1
	sBadge.Font = Enum.Font.GothamBold
	sBadge.TextScaled = true
	sBadge.TextColor3 = if isBoss then Palette.PortalCyan elseif isEvent then Palette.EventGold else Color3.fromRGB(205, 224, 240)
	sBadge.Text = badgeText
	sBadge.Parent = sBg

	local sTitle = Instance.new("TextLabel")
	sTitle.Name = "Title"
	sTitle.Size = UDim2.new(1, -14, 0.36, 0)
	sTitle.Position = UDim2.new(0, 7, 0.26, 0)
	sTitle.BackgroundTransparency = 1
	sTitle.Font = Enum.Font.GothamBlack
	sTitle.TextScaled = true
	sTitle.TextColor3 = abilityColor
	sTitle.Text = opts.Title
	sTitle.Parent = sBg

	local sSub = Instance.new("TextLabel")
	sSub.Name = "SubTitle"
	sSub.Size = UDim2.new(1, -14, 0.24, 0)
	sSub.Position = UDim2.new(0, 7, 0.64, 0)
	sSub.BackgroundTransparency = 1
	sSub.Font = Enum.Font.GothamMedium
	sSub.TextScaled = true
	sSub.TextColor3 = Color3.fromRGB(238, 244, 250)
	sSub.Text = subText
	sSub.Parent = sBg
	table.insert(parts, board)

	-- BillboardGui legible desde la cámara isométrica 2.5D
	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, doorH + 12.6, 0), {
		Name = "GateCrestOrb",
		Transparency = 1,
		Color = visualAccent,
	})
	markDecorative(signAnchor, false)

	local gui = Instance.new("BillboardGui")
	gui.Name = "GateSignGui"
	gui.Size = UDim2.new(0, 290, 0, 96)
	gui.MaxDistance = 240
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local card = Instance.new("Frame")
	card.Name = "SignCard"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(16, 22, 32)
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Name = "BorderStroke"
	stroke.Color = abilityColor
	stroke.Thickness = 2
	stroke.Transparency = 0.1
	stroke.Parent = card

	local badgeLbl = Instance.new("TextLabel")
	badgeLbl.Name = "Badge"
	badgeLbl.Size = UDim2.new(1, -12, 0.2, 0)
	badgeLbl.Position = UDim2.fromOffset(6, 4)
	badgeLbl.BackgroundTransparency = 1
	badgeLbl.Font = Enum.Font.GothamBold
	badgeLbl.TextScaled = true
	badgeLbl.TextColor3 = if isBoss then Palette.PortalCyan elseif isEvent then Palette.EventGold else Color3.fromRGB(190, 215, 232)
	badgeLbl.Text = badgeText
	badgeLbl.Parent = card

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, -12, 0.28, 0)
	titleLbl.Position = UDim2.new(0, 6, 0.22, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBlack
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = abilityColor
	titleLbl.TextStrokeTransparency = 0.35
	titleLbl.Text = "⬆ " .. opts.Title
	titleLbl.Parent = card

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "SubTitle"
	subLbl.Size = UDim2.new(1, -12, 0.18, 0)
	subLbl.Position = UDim2.new(0, 6, 0.5, 0)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamMedium
	subLbl.TextScaled = true
	subLbl.TextColor3 = Color3.fromRGB(232, 242, 250)
	subLbl.Text = subText
	subLbl.Parent = card

	local destLbl = Instance.new("TextLabel")
	destLbl.Name = "Destination"
	destLbl.Size = UDim2.new(1, -12, 0.14, 0)
	destLbl.Position = UDim2.new(0, 6, 0.67, 0)
	destLbl.BackgroundTransparency = 1
	destLbl.Font = Enum.Font.Gotham
	destLbl.TextScaled = true
	destLbl.TextColor3 = Color3.fromRGB(185, 206, 222)
	destLbl.Text = "→ " .. destText
	destLbl.Parent = card

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "Status"
	statusLbl.Size = UDim2.new(1, -12, 0.16, 0)
	statusLbl.Position = UDim2.new(0, 6, 0.82, 0)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamBold
	statusLbl.TextScaled = true
	statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else abilityColor
	statusLbl.Text = statusText
	statusLbl.Parent = card
	table.insert(parts, signAnchor)

	-- Hojas corredizas de madera reforzada/hierro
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
		local trim = makePart("Part", Vector3.new(leafW - 0.8, 1.2, 2.2), if locked then closedCf else openCf, {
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

	-- Barrera visual de sello (cambia del rojo sellado al resplandor de la habilidad al abrirse)
	local barrier = makePart("Part", Vector3.new(openingW, doorH, 0.8), cf * CFrame.new(0, doorH * 0.5, 0), {
		Name = "SealBarrier",
		Material = Enum.Material.ForceField,
		Color = Palette.SealSealed,
		Transparency = if locked then 0.48 else 1,
		CanCollide = locked,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, barrier)

	-- Resplandor de umbral en el suelo (solo visible cuando está abierta para invitar a cruzar)
	local thresholdGlow = makePart("Part", Vector3.new(openingW - 1, 0.25, 5.5), cf * CFrame.new(0, 0.12, 2.2), {
		Name = "ThresholdGlow",
		Material = Enum.Material.Neon,
		Color = abilityColor,
		Transparency = if locked then 1 else 0.55,
	})
	markDecorative(thresholdGlow, false)
	table.insert(parts, thresholdGlow)

	-- Trigger táctil / caminando dentro del marco (más Prompt para elegir con E)
	local trigger = makePart("Part", Vector3.new(openingW - 1.5, doorH * 0.8, 6.5), cf * CFrame.new(0, doorH * 0.4, 2.2), {
		Name = "GateExitTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = not locked,
		CastShadow = false,
	})
	trigger:SetAttribute("DoorIndex", opts.DoorIndex)
	trigger:SetAttribute("UpgradeSlot", opts.UpgradeSlot or "")

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DoorChoicePrompt"
	prompt.ActionText = "Cruzar puerta (+1 Nivel)"
	prompt.ObjectText = opts.Title .. " → " .. destText
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 16
	prompt.Enabled = not locked
	prompt.Parent = trigger
	table.insert(parts, trigger)

	local model = finalizeModel("BranchDoor_" .. tostring(opts.DoorIndex), parts, cf)
	model:SetAttribute("Locked", locked)
	model:SetAttribute("GateStyle", style)
	model:SetAttribute("DoorIndex", opts.DoorIndex)
	model:SetAttribute("UpgradeSlot", opts.UpgradeSlot or "")
	model:SetAttribute("AccentColor", abilityColor)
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

	local archMesh = ZabuzaProps.PropMesh("01_rift_portal_arch", cf * CFrame.new(0, 1.4, 0), archH, 36, false)
	if archMesh then
		archMesh.Name = "HunyuanPortalArch"
		table.insert(parts, archMesh)
	else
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

	local trigger = makePart("Part", Vector3.new(18, 18, 6), coreCenter, {
		Name = "KimimaroPortalTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = active,
		CastShadow = false,
	})
	table.insert(parts, trigger)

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
