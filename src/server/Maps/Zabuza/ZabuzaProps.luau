--!strict
-- Fábricas modulares de estructuras, escenarios y puertas con carteles de habilidad
-- para el Gran Puente de Zabuza (Tierra de las Olas), inspiradas en ZABUZA1.jpg, ZABUSA2.jpg y ZABUSA3.jpg.
-- Reutiliza mallas 3D existentes de Hunyuan en ReplicatedStorage.Assets.NarutoPropMeshes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ZabuzaLayout = require(script.Parent:WaitForChild("ZabuzaLayout"))
local NonLinearMapCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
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
	addInsetPattern: boolean?,
	swampTheme: boolean?,
	doorBays: { ZabuzaLayout.DoorBayDef }?,
	plankTonesOverride: { Color3 }?,
	slabMaterialOverride: Enum.Material?
): Model
	local isSwamp = (swampTheme == true)
	if #holes == 0 and not isSwamp then
		return ZabuzaProps.BridgeDeckSection(cf, width, length, addInsetPattern)
	end

	local deckMat: Enum.Material = slabMaterialOverride or Enum.Material.WoodPlanks
	local slabMat = if isSwamp then deckMat else Enum.Material.Concrete
	local plankTones = plankTonesOverride or { Palette.SwampPlankLight, Palette.SwampPlankMid, Palette.SwampPlankDark }
	local slabColor = if isSwamp then plankTones[2] else Palette.StoneDeck
	local frameColor = if isSwamp then Palette.SwampWarehouseTrim else Palette.StonePillarDark
	local curbColor = if isSwamp then Palette.SwampStoneMossy else Palette.StoneSlabDark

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
				if isSwamp then
					-- Subdividir cada celda en bandas de tablones (~11-14 studs) alternando 3 tonos grisáceos
					local strips = math.max(1, math.floor(cl / 12 + 0.5))
					local stripL = cl / strips
					for si = 1, strips do
						local sz = z0 + stripL * (si - 0.5)
						local toneIdx = ((ix * 3 + iz * 5 + si * 2) % 3) + 1
						local slab = makePart("Part", Vector3.new(cw, deckThick, stripL), cf * CFrame.new(cx, -deckThick * 0.5, sz), {
							Name = "DeckPlankBand",
							Material = deckMat,
							Color = plankTones[toneIdx],
						})
						table.insert(parts, slab)
					end
				else
					local slab = makePart("Part", Vector3.new(cw, deckThick, cl), cf * CFrame.new(cx, -deckThick * 0.5, cz), {
						Name = "DeckSlabCell",
						Material = slabMat,
						Color = slabColor,
					})
					table.insert(parts, slab)
				end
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
				Color = frameColor,
			})
			markDecorative(edgeX, false)
			table.insert(parts, edgeX)

			local edgeZ = makePart("Part", Vector3.new(h.W + 2.3, frameH + 0.06, frameThick), cf * CFrame.new(h.X, frameY, h.Z + side * (h.L * 0.5 + 0.45)), {
				Name = "HoleFrameZ_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = frameColor,
			})
			markDecorative(edgeZ, false)
			table.insert(parts, edgeZ)
		end
	end

	-- Bordillos laterales (en modo pantano se reemplazan por vigas oscuras + bordes irregulares de tablones + pilotes)
	if isSwamp then
		local midF = length * 0.5 - 1 -- ZabuzaLayout.DECK CenterF aproximado relativo a MinF=0
		local function isNearDoorLocal(lx: number, lz: number): boolean
			if doorBays then
				local lf = midF - lz
				for _, bay in ipairs(doorBays) do
					local dx = lx - bay.X
					local df = lf - bay.F
					if math.sqrt(dx * dx + df * df) < bay.Width * 0.5 + 4.5 then
						return true
					end
				end
				return false
			end
			-- Fallback para Combat_MuelleBastion si no se pasan doorBays
			local lf = midF - lz
			if math.abs(lx + 59) < 6 and lf > 46 and lf < 70 then return true end
			if math.abs(lx - 59) < 6 and lf > 44 and lf < 68 then return true end
			if math.abs(lz + halfL) < 6 and math.abs(lx) < 13 then return true end
			return false
		end

		local rng = Random.new(ZabuzaLayout.SEED + 77)
		-- Vigas maestras y pilotes bajo el borde para anclar el muelle en el agua oscura
		for _, side in ipairs({ -1, 1 }) do
			local rimBeam = makePart("Part", Vector3.new(2.0, 1.5, length + 0.8), cf * CFrame.new(side * (halfW + 0.5), -2.2, 0), {
				Name = if side == -1 then "SwampRimBeamLeft" else "SwampRimBeamRight",
				Material = Enum.Material.Wood,
				Color = Palette.SwampWarehouseTrim,
			})
			markDecorative(rimBeam, false)
			table.insert(parts, rimBeam)

			for zPos = -halfL + 10, halfL - 10, 22 do
				local pile = makePart("Part", Vector3.new(2.2, 13, 2.2), cf * CFrame.new(side * (halfW + 0.6), -9.0, zPos), {
					Name = "DockEdgePiling",
					Material = Enum.Material.Wood,
					Color = Palette.SwampWoodDark,
				})
				markDecorative(pile, false)
				table.insert(parts, pile)
			end

			-- Puntas de tablones sobresalientes irregulares (respetando bahías de puerta)
			for zPos = -halfL + 5, halfL - 5, 7.5 do
				local edgeX = side * halfW
				if not isNearDoorLocal(edgeX, zPos) and rng:NextNumber() < 0.78 then
					local outLen = rng:NextNumber(1.6, 4.4)
					local plankW = rng:NextNumber(3.4, 5.2)
					local tone = plankTones[rng:NextInteger(1, 3)]
					local tilt = math.rad(rng:NextNumber(-2.5, 2.5))
					local overhang = makePart("Part", Vector3.new(outLen, 0.42, plankW), cf * CFrame.new(edgeX + side * (outLen * 0.5 - 0.6), -0.32, zPos) * CFrame.Angles(0, 0, tilt), {
						Name = "IrregularDockPlank",
						Material = deckMat,
						Color = tone,
					})
					markDecorative(overhang, false)
					table.insert(parts, overhang)
				end
			end
		end

		-- Bordes irregulares en frente (-halfL) y entrada (+halfL)
		for _, fSide in ipairs({ -1, 1 }) do
			local edgeZ = fSide * halfL
			local fBeam = makePart("Part", Vector3.new(width + 0.8, 1.5, 2.0), cf * CFrame.new(0, -2.2, edgeZ + fSide * 0.5), {
				Name = if fSide == -1 then "SwampRimBeamFront" else "SwampRimBeamBack",
				Material = Enum.Material.Wood,
				Color = Palette.SwampWarehouseTrim,
			})
			markDecorative(fBeam, false)
			table.insert(parts, fBeam)

			for xPos = -halfW + 6, halfW - 6, 8.0 do
				if not isNearDoorLocal(xPos, edgeZ) and rng:NextNumber() < 0.76 then
					local outLen = rng:NextNumber(1.5, 4.2)
					local plankW = rng:NextNumber(3.6, 5.4)
					local tone = plankTones[rng:NextInteger(1, 3)]
					local tilt = math.rad(rng:NextNumber(-2.5, 2.5))
					local overhang = makePart("Part", Vector3.new(plankW, 0.42, outLen), cf * CFrame.new(xPos, -0.32, edgeZ + fSide * (outLen * 0.5 - 0.6)) * CFrame.Angles(tilt, 0, 0), {
						Name = "IrregularDockPlank",
						Material = deckMat,
						Color = tone,
					})
					markDecorative(overhang, false)
					table.insert(parts, overhang)
				end
			end
		end
	else
		for _, side in ipairs({ -1, 1 }) do
			local curb = makePart("Part", Vector3.new(2.2, 0.55, length), cf * CFrame.new(side * (width * 0.5 - 1.1), 0.275, 0), {
				Name = if side == -1 then "CurbLeft" else "CurbRight",
				Material = Enum.Material.Cobblestone,
				Color = curbColor,
			})
			markDecorative(curb, true)
			table.insert(parts, curb)
		end
	end

	-- Juntas decorativas respetando los huecos (omitidas en modo pantano: 3 tonos de WoodPlanks ya rompen monotonía)
	if addInsetPattern and not isSwamp then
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
				local joint = makePart("Part", Vector3.new(width - 5, 0.14, 0.65), cf * CFrame.new(0, 0.08, lz), {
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
export type CircularDeckTheme = {
	DeckMaterial: Enum.Material?,
	DeckColor: Color3?,
	OuterRingColor: Color3?,
	InnerRingColor: Color3?,
	UseWoodenRope: boolean?,
	SkipRailings: boolean?,
}

function ZabuzaProps.CircularBridgeDeck(
	cf: CFrame,
	radius: number,
	deckToWaterDrop: number,
	entryHalfWidth: number,
	skipDoorArcs: { { X: number, F: number, RadiusMargin: number } }?,
	addInnerRing: boolean?,
	theme: CircularDeckTheme?
): Model
	local parts: { Instance } = {}
	local deckMat: Enum.Material = (theme and theme.DeckMaterial) or Enum.Material.Concrete
	local deckCol: Color3 = (theme and theme.DeckColor) or Palette.StoneDeck
	local outerRingCol: Color3 = (theme and theme.OuterRingColor) or Palette.StoneSlabDark
	local innerRingCol: Color3 = (theme and theme.InnerRingColor) or Palette.StoneDeckWarm
	local useRope = (theme ~= nil and theme.UseWoodenRope == true)
	local skipRailings = (theme ~= nil and theme.SkipRailings == true)

	local disc = makePart("Part", Vector3.new(3.6, radius * 2.08, radius * 2.08), cf * CFrame.new(0, -1.8, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CircularDeckDisc",
		Shape = Enum.PartType.Cylinder,
		Material = deckMat,
		Color = deckCol,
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
			Color = outerRingCol,
		})
		local innerFill = makePart("Part", Vector3.new(0.18, radius * 1.28, radius * 1.28), cf * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "InnerRingFill",
			Shape = Enum.PartType.Cylinder,
			Material = if theme and theme.DeckMaterial then theme.DeckMaterial else Enum.Material.Slate,
			Color = innerRingCol,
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
			local railCf = cf * CFrame.new(lx, 0, lz) * CFrame.Angles(0, ang + math.pi * 0.5, 0)
			if skipRailings then
				local curb = makePart("Part", Vector3.new(2.2, 0.85, segLen + 0.6), railCf * CFrame.new(0, 0.425, 0), {
					Name = "BossRimCurb",
					Material = Enum.Material.Cobblestone,
					Color = outerRingCol,
				})
				markDecorative(curb, false)
				table.insert(parts, curb)
			else
				local rail = if useRope
					then ZabuzaProps.WoodenRopeRailing(railCf, segLen + 0.5, false)
					else ZabuzaProps.StoneBalusterRailing(railCf, segLen + 0.5, false)
				table.insert(parts, rail)
			end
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
function ZabuzaProps.BossDais(cf: CFrame, radius: number, height: number, wetTheme: boolean?): Model
	local parts: { Instance } = {}
	local outerH = height * 0.5
	local upperH = height * 0.5
	local lowerCol = if wetTheme then Palette.BossWetStoneDark else Palette.StonePillarDark
	local upperCol = if wetTheme then Palette.BossWetStone else Palette.StoneSlabLight
	local innerCol = if wetTheme then Palette.BossWetStoneInner else Palette.StoneJoint
	local upperMat = if wetTheme then Enum.Material.Slate else Enum.Material.Slate

	local lowerRing = makePart("Part", Vector3.new(outerH, radius * 2.2, radius * 2.2), cf * CFrame.new(0, outerH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DaisStepLower",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Cobblestone,
		Color = lowerCol,
	})
	local upperRing = makePart("Part", Vector3.new(upperH, radius * 1.9, radius * 1.9), cf * CFrame.new(0, outerH + upperH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DaisStepUpper",
		Shape = Enum.PartType.Cylinder,
		Material = upperMat,
		Color = upperCol,
	})
	local innerSeal = makePart("Part", Vector3.new(0.18, radius * 1.25, radius * 1.25), cf * CFrame.new(0, height + 0.04, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DaisInnerRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = innerCol,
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

-- Volumen ambiental de niebla gris-azulada (transparencia y escala opcionales)
function ZabuzaProps.MistVolume(
	cf: CFrame,
	areaSize: Vector3,
	rate: number?,
	minTransparency: number?,
	sizeScale: number?
): Model
	local holder = makePart("Part", areaSize, cf, {
		Name = "MistVolumeEmitter",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(holder, false)

	local minTrans = minTransparency or 0.72
	local sScale = sizeScale or 1

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "MistParticles"
	emitter.Color = ColorSequence.new(Palette.MistColor, Palette.MistDense)
	emitter.LightEmission = 0.06
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.28, minTrans),
		NumberSequenceKeypoint.new(0.75, math.min(0.98, minTrans + 0.04)),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 14 * sScale),
		NumberSequenceKeypoint.new(0.5, 24 * sScale),
		NumberSequenceKeypoint.new(1, 30 * sScale),
	})
	emitter.Lifetime = NumberRange.new(6, 10)
	emitter.Rate = rate or 7
	emitter.Speed = NumberRange.new(1.0, 2.6)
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

-- Bote de pantano roto/semihundido de madera vieja con musgo y bancadas partidas
function ZabuzaProps.BrokenSwampBoat(cf: CFrame, scale: number?, halfSunk: boolean?, collidable: boolean?): Model
	local s = scale or 1
	local isSunk = (halfSunk == true)
	local canCol = (not isSunk) and (collidable == true)
	local parts: { Instance } = {}

	local baseTilt = if isSunk then CFrame.Angles(math.rad(-14), 0, math.rad(16)) else CFrame.Angles(math.rad(3), 0, math.rad(-9))
	local boatCf = cf * CFrame.new(0, if isSunk then -0.5 * s else 0.35 * s, 0) * baseTilt

	-- Quilla y casco inferior escalonado (micro-voxel)
	local keel = makePart("Part", Vector3.new(5.6 * s, 0.9 * s, 14.5 * s), boatCf * CFrame.new(0, 0.45 * s, 0), {
		Name = "BoatKeel",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
		CanCollide = canCol,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, keel)

	-- Bordas laterales (izquierda entera con mellas, derecha fracturada para lectura de bote roto)
	local leftHull = makePart("Part", Vector3.new(0.85 * s, 2.3 * s, 13.8 * s), boatCf * CFrame.new(-2.85 * s, 1.55 * s, -0.2 * s) * CFrame.Angles(0, 0, math.rad(-10)), {
		Name = "BoatHullLeft",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodOld,
		CanCollide = canCol,
		CanQuery = false,
		CanTouch = false,
		CastShadow = not isSunk,
	})
	local rightHullBack = makePart("Part", Vector3.new(0.85 * s, 2.2 * s, 7.6 * s), boatCf * CFrame.new(2.85 * s, 1.5 * s, -3.1 * s) * CFrame.Angles(0, 0, math.rad(10)), {
		Name = "BoatHullRightBack",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodOld,
		CanCollide = canCol,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	local rightHullStub = makePart("Part", Vector3.new(0.85 * s, 1.3 * s, 3.4 * s), boatCf * CFrame.new(2.65 * s, 1.05 * s, 4.4 * s) * CFrame.Angles(math.rad(-8), math.rad(-6), math.rad(16)), {
		Name = "BoatHullRightBroken",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	markDecorative(rightHullStub, false)
	table.insert(parts, leftHull)
	table.insert(parts, rightHullBack)
	table.insert(parts, rightHullStub)

	-- Proa astillada y espejo de popa
	local bowL = makePart("WedgePart", Vector3.new(2.6 * s, 2.3 * s, 4.2 * s), boatCf * CFrame.new(-1.3 * s, 1.6 * s, 8.2 * s) * CFrame.Angles(0, math.rad(-18), 0), {
		Name = "BoatBowLeft",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodOld,
	})
	local stern = makePart("Part", Vector3.new(5.8 * s, 2.4 * s, 0.9 * s), boatCf * CFrame.new(0, 1.55 * s, -7.2 * s), {
		Name = "BoatStern",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	markDecorative(bowL, false)
	markDecorative(stern, false)
	table.insert(parts, bowL)
	table.insert(parts, stern)

	-- Bancadas interiores y costillas (una partida e inclinada)
	local benchA = makePart("Part", Vector3.new(5.2 * s, 0.42 * s, 1.45 * s), boatCf * CFrame.new(0, 1.75 * s, -3.4 * s), {
		Name = "BoatBenchBack",
		Material = Enum.Material.Wood,
		Color = Palette.SwampDockPlank,
	})
	local benchB = makePart("Part", Vector3.new(3.1 * s, 0.42 * s, 1.4 * s), boatCf * CFrame.new(-1.0 * s, 1.6 * s, 1.5 * s) * CFrame.Angles(math.rad(6), math.rad(12), math.rad(-14)), {
		Name = "BoatBenchBroken",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodOld,
	})
	local oar = makePart("Part", Vector3.new(0.32 * s, 0.32 * s, 10.5 * s), boatCf * CFrame.new(-0.9 * s, 2.0 * s, -0.4 * s) * CFrame.Angles(math.rad(8), math.rad(22), math.rad(5)), {
		Name = "BoatBrokenOar",
		Material = Enum.Material.Wood,
		Color = Palette.WoodLight,
	})
	local moss = makePart("Part", Vector3.new(2.2 * s, 0.32 * s, 4.4 * s), boatCf * CFrame.new(-2.4 * s, 2.72 * s, -1.6 * s), {
		Name = "BoatMossPatch",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	for _, p in ipairs({ benchA, benchB, oar, moss }) do
		markDecorative(p, false)
		table.insert(parts, p)
	end

	return finalizeModel("BrokenSwampBoat", parts, cf)
end

-- Grupo de 2–3 pilotes de madera vieja emergiendo del pantano con amarre de cuerda y musgo
function ZabuzaProps.SwampDockPilingCluster(cf: CFrame, count: number?, height: number?): Model
	local n = math.clamp(count or 3, 2, 3)
	local baseH = height or 14
	local parts: { Instance } = {}

	local offsets = {
		{ Pos = Vector3.new(-1.1, 0, -0.8), Scale = 1.0, Tilt = 3 },
		{ Pos = Vector3.new(1.2, 0, -0.5), Scale = 0.86, Tilt = -4 },
		{ Pos = Vector3.new(0.1, 0, 1.25), Scale = 0.72, Tilt = 5 },
	}
	for i = 1, n do
		local spec = offsets[i]
		local h = baseH * spec.Scale
		local pileCf = cf * CFrame.new(spec.Pos) * CFrame.Angles(math.rad(spec.Tilt), math.rad(i * 32), math.rad(-spec.Tilt))
		local post = makePart("Part", Vector3.new(1.75, h, 1.75), pileCf * CFrame.new(0, h * 0.5 - 3, 0), {
			Name = "SwampPiling_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = if i % 2 == 0 then Palette.SwampWoodDark else Palette.SwampWoodOld,
		})
		markDecorative(post, false)
		table.insert(parts, post)
	end

	local rope = makePart("Part", Vector3.new(4.0, 0.75, 3.8), cf * CFrame.new(0, baseH * 0.42, 0), {
		Name = "PilingRopeWrap",
		Material = Enum.Material.Fabric,
		Color = Palette.Rope,
	})
	local mossBase = makePart("Part", Vector3.new(4.2, 1.4, 4.0), cf * CFrame.new(0, -1.6, 0), {
		Name = "PilingMossBase",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	markDecorative(rope, false)
	markDecorative(mossBase, false)
	table.insert(parts, rope)
	table.insert(parts, mossBase)

	return finalizeModel("SwampDockPilingCluster", parts, cf)
end

-- Poste o tronco musgoso compacto para acompañar visualmente las posiciones fijas de papeles bomba
-- (se ubica en el lado exterior sin tocar ZabuzaHazards ni bloquear rutas de escape)
function ZabuzaProps.PaperBombAnchorPost(cf: CFrame, variant: "Post" | "Log"): Model
	local parts: { Instance } = {}

	if variant == "Log" then
		local log = makePart("Part", Vector3.new(2.2, 2.0, 7.6), cf * CFrame.new(0, 1.0, 0) * CFrame.Angles(0, math.rad(8), 0), {
			Name = "BombAnchorLog",
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodDark,
		})
		local moss = makePart("Part", Vector3.new(1.8, 0.34, 4.2), cf * CFrame.new(-0.1, 2.15, 0.4) * CFrame.Angles(0, math.rad(8), 0), {
			Name = "LogMossTop",
			Material = Enum.Material.Grass,
			Color = Palette.SwampMoss,
		})
		markDecorative(log, false)
		markDecorative(moss, false)
		table.insert(parts, log)
		table.insert(parts, moss)
	else
		local base = makePart("Part", Vector3.new(2.4, 1.0, 2.4), cf * CFrame.new(0, 0.5, 0), {
			Name = "BombPostStoneBase",
			Material = Enum.Material.Cobblestone,
			Color = Palette.SwampStoneMossy,
		})
		local post = makePart("Part", Vector3.new(1.45, 7.4, 1.45), cf * CFrame.new(0, 4.1, 0) * CFrame.Angles(math.rad(-4), 0, math.rad(3)), {
			Name = "BombAnchorPost",
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodOld,
		})
		local cap = makePart("Part", Vector3.new(1.85, 0.6, 1.85), cf * CFrame.new(0.2, 7.9, -0.2), {
			Name = "BombPostCap",
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodDark,
		})
		local moss = makePart("Part", Vector3.new(2.0, 0.42, 1.2), cf * CFrame.new(0, 1.18, 0.5), {
			Name = "PostMossAccent",
			Material = Enum.Material.Grass,
			Color = Palette.SwampMossLight,
		})
		for _, p in ipairs({ base, post, cap, moss }) do
			markDecorative(p, false)
			table.insert(parts, p)
		end
	end

	return finalizeModel("PaperBombAnchorPost_" .. variant, parts, cf)
end

-- Grupo de juncos/totoras de pantano con balanceo suave en cliente (MapAmbientController)
function ZabuzaProps.SwampReedCluster(cf: CFrame, stalkCount: number?): Model
	local count = math.clamp(stalkCount or 5, 3, 7)
	local parts: { Instance } = {}

	for i = 1, count do
		local ang = (i / count) * math.pi * 2
		local r = 0.6 + (i % 3) * 0.55
		local h = 5.2 + (i % 3) * 1.4
		local stalk = makePart("Part", Vector3.new(0.32, h, 0.32), cf * CFrame.new(math.cos(ang) * r, h * 0.5, math.sin(ang) * r) * CFrame.Angles(math.rad((i % 3 - 1) * 6), 0, math.rad(((i + 1) % 3 - 1) * 6)), {
			Name = "ReedStalk_" .. tostring(i),
			Material = Enum.Material.Grass,
			Color = if i % 2 == 0 then Palette.SwampMoss else Palette.SwampMossLight,
		})
		markDecorative(stalk, false)
		table.insert(parts, stalk)
		if i % 2 == 1 then
			local tip = makePart("Part", Vector3.new(0.55, 1.35, 0.55), cf * CFrame.new(math.cos(ang) * r, h + 0.4, math.sin(ang) * r), {
				Name = "ReedTip_" .. tostring(i),
				Material = Enum.Material.Fabric,
				Color = Palette.SwampWoodDark,
			})
			markDecorative(tip, false)
			table.insert(parts, tip)
		end
	end

	local model = finalizeModel("SwampReedCluster", parts, cf)
	NonLinearMapCore.TagSway(model, "Z", 4.5, 1.35, (cf.Position.X + cf.Position.Z) * 0.08, -2.5)
	return model
end

-- Parche orgánico escalonado de musgo para esquinas húmedas de piedra y madera (cero bloque plano)
function ZabuzaProps.SwampMossPatch(cf: CFrame, sizeX: number, sizeZ: number): Model
	local parts: { Instance } = {}
	local base = makePart("Part", Vector3.new(sizeX, 0.24, sizeZ), cf * CFrame.new(0, 0.18, 0), {
		Name = "MossPatchBase",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	local lobeA = makePart("Part", Vector3.new(sizeX * 0.62, 0.22, sizeZ * 0.7), cf * CFrame.new(sizeX * 0.28, 0.26, -sizeZ * 0.18) * CFrame.Angles(0, math.rad(16), 0), {
		Name = "MossPatchLobeA",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMossLight,
	})
	local lobeB = makePart("Part", Vector3.new(sizeX * 0.48, 0.20, sizeZ * 0.52), cf * CFrame.new(-sizeX * 0.26, 0.22, sizeZ * 0.24) * CFrame.Angles(0, math.rad(-22), 0), {
		Name = "MossPatchLobeB",
		Material = Enum.Material.LeafyGrass,
		Color = Palette.SwampMoss,
	})
	for _, p in ipairs({ base, lobeA, lobeB }) do
		markDecorative(p, false)
		table.insert(parts, p)
	end
	return finalizeModel("SwampMossPatch", parts, cf)
end

-- Charco oscuro, irregular y muy reflectante (4 lóbulos asimétricos, sin relieve que atore ni z-fighting)
function ZabuzaProps.SwampPuddle(cf: CFrame, sizeX: number, sizeZ: number, yawDeg: number?): Model
	local parts: { Instance } = {}
	local rotCf = cf * CFrame.Angles(0, math.rad(yawDeg or 0), 0)
	local darkWater = Color3.fromRGB(16, 26, 32)

	local rim = makePart("Part", Vector3.new(0.04, sizeZ * 1.16, sizeX * 1.16), rotCf * CFrame.new(0, 0.042, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PuddleWetRim",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.SwampWarehouseTrim,
		Transparency = 0.68,
	})
	local lobes = {
		{ X = 0, Z = 0, W = sizeX, L = sizeZ, Y = 0.055, Trans = 0.16 },
		{ X = sizeX * 0.28, Z = sizeZ * 0.22, W = sizeX * 0.68, L = sizeZ * 0.62, Y = 0.072, Trans = 0.18 },
		{ X = -sizeX * 0.30, Z = -sizeZ * 0.14, W = sizeX * 0.56, L = sizeZ * 0.48, Y = 0.088, Trans = 0.20 },
		{ X = sizeX * 0.06, Z = -sizeZ * 0.34, W = sizeX * 0.42, L = sizeZ * 0.50, Y = 0.102, Trans = 0.22 },
	}
	markDecorative(rim, false)
	table.insert(parts, rim)

	for i, lb in ipairs(lobes) do
		local pool = makePart("Part", Vector3.new(0.04, lb.L, lb.W), rotCf * CFrame.new(lb.X, lb.Y, lb.Z) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "PuddleWaterLobe_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Glass,
			Color = darkWater,
			Reflectance = 0.82,
			Transparency = lb.Trans,
		})
		markDecorative(pool, false)
		table.insert(parts, pool)
	end
	return finalizeModel("SwampPuddle", parts, cf)
end

-- Tablas delgadas astilladas/partidas sobre el piso (sin relieve que atore ni z-fighting)
function ZabuzaProps.SwampSplinteredPlanks(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local specs = {
		{ X = -1.2, Z = 0.3, W = 1.1, L = 5.4, Yaw = 12, Y = 0.06, Col = Palette.SwampWoodOld },
		{ X = 0.8, Z = -0.6, W = 0.95, L = 4.6, Yaw = -24, Y = 0.072, Col = Palette.SwampPlankDark },
		{ X = 2.0, Z = 0.8, W = 0.8, L = 3.8, Yaw = 38, Y = 0.084, Col = Palette.SwampWoodDark },
	}
	for i, sp in ipairs(specs) do
		local pCf = cf * CFrame.new(sp.X * s, sp.Y, sp.Z * s) * CFrame.Angles(0, math.rad(sp.Yaw), 0)
		local plank = makePart("Part", Vector3.new(sp.W * s, 0.07, sp.L * s), pCf, {
			Name = "SplinterPlank_" .. tostring(i),
			Material = Enum.Material.WoodPlanks,
			Color = sp.Col,
		})
		local tip = makePart("WedgePart", Vector3.new(sp.W * s * 0.85, 0.07, 1.4 * s), pCf * CFrame.new(0, 0, (sp.L * 0.5 + 0.65) * s), {
			Name = "SplinterTip_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = sp.Col,
		})
		markDecorative(plank, false)
		markDecorative(tip, false)
		table.insert(parts, plank)
		table.insert(parts, tip)
	end
	return finalizeModel("SwampSplinteredPlanks", parts, cf)
end

-- Mancha irregular ultra fina de humedad, alga o brea sobre los tablones del muelle
function ZabuzaProps.SwampDeckStain(cf: CFrame, sizeX: number, sizeZ: number, kind: "Damp" | "Algae" | "Tar"): Model
	local col = if kind == "Algae"
		then Color3.fromRGB(58, 76, 48)
		elseif kind == "Tar" then Color3.fromRGB(34, 32, 30)
		else Color3.fromRGB(56, 62, 66)
	local trans = if kind == "Tar" then 0.48 else 0.56
	local parts: { Instance } = {}

	local main = makePart("Part", Vector3.new(0.04, sizeZ, sizeX), cf * CFrame.new(0, 0.046, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DeckStainMain",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = col,
		Transparency = trans,
	})
	local lobe = makePart("Part", Vector3.new(0.04, sizeZ * 0.65, sizeX * 0.62), cf * CFrame.new(sizeX * 0.28, 0.058, -sizeZ * 0.16) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DeckStainLobe",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = col,
		Transparency = math.min(0.85, trans + 0.08),
	})
	markDecorative(main, false)
	markDecorative(lobe, false)
	table.insert(parts, main)
	table.insert(parts, lobe)
	return finalizeModel("SwampDeckStain_" .. kind, parts, cf)
end

-- Soga enrollada aplanada (altura <= 0.24 studs, sin relieve que atore) con cabo suelto
function ZabuzaProps.SwampRopeCoil(cf: CFrame, scale: number?, trailingLength: number?): Model
	local s = scale or 1
	local tailLen = trailingLength or (4.6 * s)
	local parts: { Instance } = {}

	local ringOuter = makePart("Part", Vector3.new(0.11, 3.4 * s, 3.4 * s), cf * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "RopeCoilOuter",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Fabric,
		Color = Palette.SwampRope,
	})
	local ringMid = makePart("Part", Vector3.new(0.11, 2.3 * s, 2.3 * s), cf * CFrame.new(0.08 * s, 0.145, -0.06 * s) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "RopeCoilMid",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Fabric,
		Color = Palette.Rope,
	})
	local ringTop = makePart("Part", Vector3.new(0.10, 1.3 * s, 1.3 * s), cf * CFrame.new(0, 0.20, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "RopeCoilTop",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Fabric,
		Color = Palette.SwampRope,
	})
	local tail = makePart("Part", Vector3.new(0.32 * s, 0.10, tailLen), cf * CFrame.new(1.35 * s, 0.075, tailLen * 0.42) * CFrame.Angles(0, math.rad(24), 0), {
		Name = "RopeTail",
		Material = Enum.Material.Fabric,
		Color = Palette.SwampRope,
	})
	for _, p in ipairs({ ringOuter, ringMid, ringTop, tail }) do
		markDecorative(p, false)
		table.insert(parts, p)
	end
	return finalizeModel("SwampRopeCoil", parts, cf)
end

-- Fachada de almacén portuario viejo (techos a dos aguas, vigas cruzadas, redes y ventanas encendidas opcionales)
function ZabuzaProps.SwampWarehouseWall(
	cf: CFrame,
	width: number,
	height: number,
	depth: number,
	isRuined: boolean?,
	litWindowCount: number?
): Model
	local parts: { Instance } = {}
	local subWaterDrop = 12 -- baja hasta WATER_Y - 2 desde deckY
	local isLowWall = (height <= 14)
	local baseH = if isLowWall then height * 0.52 else math.min(7.5, height * 0.24)
	local litRemaining = litWindowCount or 0

	-- Basamento de piedra húmeda sumergido hasta el agua oscura
	local stoneBase = makePart("Part", Vector3.new(width, subWaterDrop + baseH, depth), cf * CFrame.new(0, (baseH - subWaterDrop) * 0.5, 0), {
		Name = "WarehouseStoneBase",
		Material = Enum.Material.Cobblestone,
		Color = Palette.SwampCliffDark,
	})
	markDecorative(stoneBase, false)
	table.insert(parts, stoneBase)

	-- Cuerpo de madera envejecida del almacén
	local bodyH = math.max(3, height - baseH)
	local body = makePart("Part", Vector3.new(width - 0.8, bodyH, depth - 0.8), cf * CFrame.new(0, baseH + bodyH * 0.5, 0), {
		Name = "WarehouseTimberBody",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampWarehouseWall,
	})
	markDecorative(body, true)
	table.insert(parts, body)

	-- Cornisa divisoria entre piedra y madera + musgo en saliente
	local ledge = makePart("Part", Vector3.new(width + 1.0, 0.9, depth + 0.8), cf * CFrame.new(0, baseH, 0), {
		Name = "WarehouseLedge",
		Material = Enum.Material.Cobblestone,
		Color = Palette.SwampCliffRock,
	})
	markDecorative(ledge, false)
	table.insert(parts, ledge)

	local mossLedge = makePart("Part", Vector3.new(width * 0.55, 0.5, 1.4), cf * CFrame.new(-width * 0.12, baseH + 0.65, depth * 0.5 - 0.2), {
		Name = "WarehouseLedgeMoss",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	markDecorative(mossLedge, false)
	table.insert(parts, mossLedge)

	-- Vigas verticales, horizontales y riostras diagonales en fachada
	local postCount = math.max(2, math.floor(width / 16) + 1)
	for i = 0, postCount - 1 do
		local px = -width * 0.46 + (width * 0.92) * (i / (postCount - 1))
		local post = makePart("Part", Vector3.new(1.8, bodyH + 0.4, depth + 0.4), cf * CFrame.new(px, baseH + bodyH * 0.5, 0), {
			Name = "WarehouseBeam_" .. tostring(i + 1),
			Material = Enum.Material.Wood,
			Color = Palette.SwampWarehouseTrim,
		})
		markDecorative(post, false)
		table.insert(parts, post)
	end

	-- Viga horizontal de amarre y riostras en edificios altos
	if not isLowWall then
		local tieBeam = makePart("Part", Vector3.new(width + 0.6, 1.2, 1.2), cf * CFrame.new(0, height * 0.46, depth * 0.5 + 0.15), {
			Name = "WarehouseTieBeam",
			Material = Enum.Material.Wood,
			Color = Palette.SwampWarehouseTrim,
		})
		local eaveBeam = makePart("Part", Vector3.new(width + 1.2, 1.1, 1.3), cf * CFrame.new(0, height - 0.8, depth * 0.5 + 0.25), {
			Name = "WarehouseEaveBeam",
			Material = Enum.Material.Wood,
			Color = Palette.SwampWarehouseTrim,
		})
		-- Viga pescante de carga saliente del hastial
		local hoistBeam = makePart("Part", Vector3.new(1.1, 1.1, 7.5), cf * CFrame.new(width * 0.18, height - 2.2, depth * 0.5 + 3.2), {
			Name = "WarehouseHoistBeam",
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodDark,
		})
		markDecorative(tieBeam, false)
		markDecorative(eaveBeam, false)
		markDecorative(hoistBeam, false)
		table.insert(parts, tieBeam)
		table.insert(parts, eaveBeam)
		table.insert(parts, hoistBeam)

		for _, side in ipairs({ -1, 1 }) do
			local brace = makePart("Part", Vector3.new(0.9, 10.5, 0.9), cf * CFrame.new(side * width * 0.32, baseH + 5.8, depth * 0.5 + 0.2) * CFrame.Angles(0, 0, side * math.rad(34)), {
				Name = "WarehouseDiagBrace",
				Material = Enum.Material.Wood,
				Color = Palette.SwampWarehouseTrim,
			})
			markDecorative(brace, false)
			table.insert(parts, brace)
		end

		-- Redes de pesca oscuras colgando del alero/viga en la fachada
		local netColor = Color3.fromRGB(82, 90, 72)
		local netA = makePart("Part", Vector3.new(7.4, 8.2, 0.35), cf * CFrame.new(-width * 0.26, baseH + 6.2, depth * 0.5 + 0.72) * CFrame.Angles(0, 0, math.rad(4)), {
			Name = "WarehouseHangingNet_1",
			Material = Enum.Material.Fabric,
			Color = netColor,
		})
		markDecorative(netA, false)
		table.insert(parts, netA)
		if width >= 40 then
			local netB = makePart("Part", Vector3.new(6.2, 6.8, 0.35), cf * CFrame.new(width * 0.30, height * 0.56, depth * 0.5 + 0.72) * CFrame.Angles(0, 0, math.rad(-5)), {
				Name = "WarehouseHangingNet_2",
				Material = Enum.Material.Fabric,
				Color = netColor,
			})
			markDecorative(netB, false)
			table.insert(parts, netB)
		end

		-- Ventanas (las primeras litWindowCount brillan cálidas sin PointLight para mantener <= 8 luces)
		local winCount = math.max(1, math.floor(width / 20))
		for i = 1, winCount do
			local wx = -width * 0.5 + (width / (winCount + 1)) * i
			local isLit = litRemaining > 0
			if isLit then
				litRemaining -= 1
			end
			local winFrame = makePart("Part", Vector3.new(6.2, 5.2, 0.8), cf * CFrame.new(wx, height * 0.64, depth * 0.5 - 0.05), {
				Name = "WarehouseWindowFrame",
				Material = Enum.Material.Wood,
				Color = Palette.SwampWarehouseTrim,
			})
			local winGlass = makePart("Part", Vector3.new(4.8, 3.8, 0.45), cf * CFrame.new(wx, height * 0.64, depth * 0.5 + 0.35), {
				Name = if isLit then "WarehouseWindowLit" else "WarehouseWindowBoard",
				Material = if isLit then Enum.Material.Neon else Enum.Material.Slate,
				Color = if isLit then Color3.fromRGB(235, 158, 72) else Color3.fromRGB(34, 38, 42),
				Transparency = if isLit then 0.18 else 0,
			})
			markDecorative(winFrame, false)
			markDecorative(winGlass, false)
			table.insert(parts, winFrame)
			table.insert(parts, winGlass)

			if isLit then
				NonLinearMapCore.TagPulse(winGlass, 0.12, 0.28, 1.4, wx * 0.17)
				local mullionV = makePart("Part", Vector3.new(0.45, 3.9, 0.55), cf * CFrame.new(wx, height * 0.64, depth * 0.5 + 0.48), {
					Name = "WindowMullionV",
					Material = Enum.Material.Wood,
					Color = Palette.SwampWarehouseTrim,
				})
				local mullionH = makePart("Part", Vector3.new(4.9, 0.45, 0.55), cf * CFrame.new(wx, height * 0.64, depth * 0.5 + 0.48), {
					Name = "WindowMullionH",
					Material = Enum.Material.Wood,
					Color = Palette.SwampWarehouseTrim,
				})
				markDecorative(mullionV, false)
				markDecorative(mullionH, false)
				table.insert(parts, mullionV)
				table.insert(parts, mullionH)
			end
		end
	end

	-- Techo inclinado real a dos aguas (WedgePart) con cumbrera, cabios y musgo
	if isRuined and isLowWall then
		local capA = makePart("Part", Vector3.new(width * 0.62, 1.6, depth + 1.2), cf * CFrame.new(-width * 0.15, height + 0.8, 0), {
			Name = "RuinedRoofStep",
			Material = Enum.Material.Slate,
			Color = Palette.SwampWarehouseRoof,
		})
		local capMoss = makePart("Part", Vector3.new(width * 0.46, 0.6, depth * 0.68), cf * CFrame.new(-width * 0.12, height + 1.85, 0.5), {
			Name = "RuinedRoofMoss",
			Material = Enum.Material.Grass,
			Color = Palette.SwampMoss,
		})
		markDecorative(capA, false)
		markDecorative(capMoss, false)
		table.insert(parts, capA)
		table.insert(parts, capMoss)
	elseif isRuined then
		-- Techo parcial quebrado en almacén en ruinas (una vertiente entera + vigas expuestas)
		local roofH = 6.2
		local slopeD = depth * 0.58 + 1.4
		local slope = makePart("WedgePart", Vector3.new(width * 0.72, roofH, slopeD), cf * CFrame.new(-width * 0.14, height + roofH * 0.5, slopeD * 0.5) * CFrame.Angles(0, math.rad(180), 0), {
			Name = "RuinedGableSlope",
			Material = Enum.Material.Slate,
			Color = Palette.SwampWarehouseRoof,
		})
		local ridge = makePart("Part", Vector3.new(width * 0.74, 1.1, 1.3), cf * CFrame.new(-width * 0.14, height + roofH - 0.35, 0), {
			Name = "RuinedRidgeBeam",
			Material = Enum.Material.Wood,
			Color = Palette.SwampWarehouseTrim,
		})
		local capMoss = makePart("Part", Vector3.new(width * 0.42, 0.8, 5.2), cf * CFrame.new(-width * 0.2, height + roofH * 0.45, depth * 0.28), {
			Name = "RuinedRoofMoss",
			Material = Enum.Material.Grass,
			Color = Palette.SwampMoss,
		})
		markDecorative(slope, false)
		markDecorative(ridge, false)
		markDecorative(capMoss, false)
		table.insert(parts, slope)
		table.insert(parts, ridge)
		table.insert(parts, capMoss)
	else
		local roofH = 7.4
		local halfD = depth * 0.5 + 2.0
		local slopeFront = makePart("WedgePart", Vector3.new(width + 2.8, roofH, halfD), cf * CFrame.new(0, height + roofH * 0.5, halfD * 0.5) * CFrame.Angles(0, math.rad(180), 0), {
			Name = "WarehouseRoofFront",
			Material = Enum.Material.Slate,
			Color = Palette.SwampWarehouseRoof,
		})
		local slopeBack = makePart("WedgePart", Vector3.new(width + 2.8, roofH, halfD), cf * CFrame.new(0, height + roofH * 0.5, -halfD * 0.5), {
			Name = "WarehouseRoofBack",
			Material = Enum.Material.Slate,
			Color = Palette.SwampCliffDark,
		})
		local ridge = makePart("Part", Vector3.new(width + 3.4, 1.2, 1.6), cf * CFrame.new(0, height + roofH - 0.25, 0), {
			Name = "WarehouseRoofRidge",
			Material = Enum.Material.Wood,
			Color = Palette.SwampWarehouseTrim,
		})
		local roofMoss = makePart("Part", Vector3.new(width * 0.52, 0.75, 4.6), cf * CFrame.new(width * 0.14, height + roofH * 0.55, halfD * 0.44), {
			Name = "WarehouseRoofMoss",
			Material = Enum.Material.Grass,
			Color = Palette.SwampMoss,
		})
		markDecorative(slopeFront, false)
		markDecorative(slopeBack, false)
		markDecorative(ridge, false)
		markDecorative(roofMoss, false)
		table.insert(parts, slopeFront)
		table.insert(parts, slopeBack)
		table.insert(parts, ridge)
		table.insert(parts, roofMoss)
	end

	return finalizeModel("SwampWarehouseWall", parts, cf)
end

-- Bloque grande de roca estratificada con musgo (NO Terrain) que baja hasta el agua oscura
function ZabuzaProps.SwampMossyCliffBlock(
	cf: CFrame,
	width: number,
	height: number,
	depth: number,
	seed: number?
): Model
	local parts: { Instance } = {}
	local subWaterDrop = 12
	local s = seed or 1
	local rng = Random.new(ZabuzaLayout.SEED + s * 31)

	-- Masa principal de roca
	local totalH = subWaterDrop + height
	local main = makePart("Part", Vector3.new(width, totalH, depth), cf * CFrame.new(0, (height - subWaterDrop) * 0.5, 0), {
		Name = "CliffMassMain",
		Material = Enum.Material.Rock,
		Color = Palette.SwampCliffRock,
	})
	markDecorative(main, false)
	table.insert(parts, main)

	-- Estrato inferior más oscuro y saliente junto al agua
	local baseW = width * 1.06
	local baseD = depth * 1.08
	local baseH = subWaterDrop + math.min(height * 0.38, 8.5)
	local base = makePart("Part", Vector3.new(baseW, baseH, baseD), cf * CFrame.new(0, (baseH - subWaterDrop * 2) * 0.5, 0), {
		Name = "CliffBaseStrata",
		Material = Enum.Material.Rock,
		Color = Palette.SwampCliffDark,
	})
	markDecorative(base, false)
	table.insert(parts, base)

	-- Saliente secundaria escalonada + bisel en cuña para silueta rocosa natural
	local stepW = width * rng:NextNumber(0.42, 0.64)
	local stepH = height * rng:NextNumber(0.55, 0.82)
	local stepX = (if s % 2 == 0 then 1 else -1) * (width * 0.22)
	local ledge = makePart("Part", Vector3.new(stepW, stepH, depth * 0.92), cf * CFrame.new(stepX, stepH * 0.5, depth * 0.16), {
		Name = "CliffShoulder",
		Material = Enum.Material.Slate,
		Color = Palette.SwampCliffDark,
	})
	local wedge = makePart("WedgePart", Vector3.new(depth * 0.72, math.min(8, height * 0.36), width * 0.38), cf * CFrame.new(-stepX * 0.95, height * 0.86, 0) * CFrame.Angles(0, if s % 2 == 0 then math.rad(-90) else math.rad(90), 0), {
		Name = "CliffCrownBevel",
		Material = Enum.Material.Rock,
		Color = Palette.SwampCliffRock,
	})
	markDecorative(ledge, false)
	markDecorative(wedge, false)
	table.insert(parts, ledge)
	table.insert(parts, wedge)

	-- Capas gruesas de musgo sobre la corona y repisa
	local mossTop = makePart("Part", Vector3.new(width * 0.86, 1.35, depth * 0.86), cf * CFrame.new(0, height + 0.55, 0), {
		Name = "CliffMossCrown",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	local mossShoulder = makePart("Part", Vector3.new(stepW * 0.88, 1.0, depth * 0.72), cf * CFrame.new(stepX, stepH + 0.42, depth * 0.22), {
		Name = "CliffMossLedge",
		Material = Enum.Material.LeafyGrass,
		Color = Palette.SwampMossLight,
	})
	markDecorative(mossTop, false)
	markDecorative(mossShoulder, false)
	table.insert(parts, mossTop)
	table.insert(parts, mossShoulder)

	return finalizeModel("SwampMossyCliffBlock", parts, cf)
end

-- Puente conector / pasillo corto con niebla que tapa el vacío tras cada salida
function ZabuzaProps.ConnectingBridgeSpan(
	cf: CFrame,
	width: number,
	length: number,
	dropToWater: number,
	accentColor: Color3?,
	swampCorridor: boolean?
): Model
	local parts: { Instance } = {}

	if swampCorridor then
		-- Pasillo portuario corto (36 studs) con muros altos, vigas, velos de niebla y muro final opaco
		local corrLen = 36
		local corrH = 24
		local centerCf = cf * CFrame.new(0, 0, -corrLen * 0.5)

		local floor = makePart("Part", Vector3.new(width + 2, 2.4, corrLen + 2), centerCf * CFrame.new(0, -1.2, 0), {
			Name = "CorridorFloor",
			Material = Enum.Material.WoodPlanks,
			Color = Palette.SwampPlankDark,
		})
		table.insert(parts, floor)

		for _, side in ipairs({ -1, 1 }) do
			local wall = makePart("Part", Vector3.new(3.2, corrH + 6, corrLen + 2), centerCf * CFrame.new(side * (width * 0.5 + 1.4), corrH * 0.5 - 3, 0), {
				Name = "CorridorSideWall",
				Material = Enum.Material.WoodPlanks,
				Color = Palette.SwampWarehouseWall,
			})
			local base = makePart("Part", Vector3.new(3.8, 7, corrLen + 2), centerCf * CFrame.new(side * (width * 0.5 + 1.4), 1.5, 0), {
				Name = "CorridorStoneBase",
				Material = Enum.Material.Cobblestone,
				Color = Palette.SwampCliffDark,
			})
			markDecorative(wall, false)
			markDecorative(base, false)
			table.insert(parts, wall)
			table.insert(parts, base)
		end

		-- Vigas superiores parciales
		for _, bz in ipairs({ -10, -22 }) do
			local beam = makePart("Part", Vector3.new(width + 4, 1.8, 2.2), cf * CFrame.new(0, corrH - 2, bz), {
				Name = "CorridorTopBeam",
				Material = Enum.Material.Wood,
				Color = Palette.SwampWarehouseTrim,
			})
			markDecorative(beam, false)
			table.insert(parts, beam)
		end

		-- Muro de fondo opaco que bloquea por completo el vacío/cielo detrás de la salida
		local endWall = makePart("Part", Vector3.new(width + 10, corrH + 10, 3.0), cf * CFrame.new(0, corrH * 0.5 - 1, -corrLen + 1.0), {
			Name = "CorridorEndWall",
			Material = Enum.Material.Slate,
			Color = Color3.fromRGB(36, 44, 54),
		})
		markDecorative(endWall, false)
		table.insert(parts, endWall)

		-- Dos velos translúcidos de niebla gris-azulada dentro del pasillo
		for i, vz in ipairs({ -14, -26 }) do
			local veil = makePart("Part", Vector3.new(width + 1, corrH + 1, 0.4), cf * CFrame.new(0, corrH * 0.5 - 0.5, vz), {
				Name = "CorridorFogVeil_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = Color3.fromRGB(134, 152, 170),
				Transparency = if i == 1 then 0.68 else 0.48,
			})
			markDecorative(veil, false)
			table.insert(parts, veil)
		end

		-- 1 emisor suave de niebla en el fondo del pasillo
		local mist = ZabuzaProps.MistVolume(cf * CFrame.new(0, 4.5, -corrLen + 10), Vector3.new(width, 10, 14), 4, 0.82, 0.7)
		table.insert(parts, mist)
		return finalizeModel("ConnectingBridgeSpan", parts, cf)
	end

	local centerCf = cf * CFrame.new(0, 0, -length * 0.5)

	-- Tablero sólido optimizado del puente exterior (sin juntas micro extra)
	local deck = ZabuzaProps.BridgeDeckSection(centerCf, width, length, false)
	table.insert(parts, deck)

	-- Una sola pila de arco centrada hacia el mar
	local pier = ZabuzaProps.BridgeArchPier(cf * CFrame.new(0, 0, -length * 0.45), width, dropToWater)
	table.insert(parts, pier)

	-- Parapetos simplificados y 1 linterna guía Neon por lado (sin PointLight extra para respetar <= 10 luces)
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
			Color = Palette.SwampWoodDark,
		})
		markDecorative(post, false)
		local lamp = makePart("Part", Vector3.new(1.3, 1.3, 1.3), cf * CFrame.new(side * (width * 0.5 - 2.0), 6.6, -18), {
			Name = "BridgeGuideLamp",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = accentColor or Palette.SwampDoorWarm,
		})
		markDecorative(lamp, false)
		table.insert(parts, post)
		table.insert(parts, lamp)
	end

	-- Banco de niebla suave al fondo del puente para sugerir que continúa hacia la otra sala
	local mist = ZabuzaProps.MistVolume(cf * CFrame.new(0, 5.5, -length + 6), Vector3.new(width + 26, 13, 28), 6)
	table.insert(parts, mist)

	return finalizeModel("ConnectingBridgeSpan", parts, cf)
end

-- Baranda de madera vieja con postes irregulares y doble cuerda de cáñamo con caída natural
function ZabuzaProps.WoodenRopeRailing(cf: CFrame, length: number, damaged: boolean?): Model
	local parts: { Instance } = {}

	-- Zócalo/viga baja continua (colisiona para evitar caídas accidentales por el borde)
	local plinth = makePart("Part", Vector3.new(1.5, 0.9, length), cf * CFrame.new(0, 0.45, 0), {
		Name = "WoodRailingPlinth",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWarehouseTrim,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, plinth)

	local postSpacing = 12.5
	local postCount = math.max(2, math.floor(length / postSpacing) + 1)
	local actualSpacing = length / (postCount - 1)
	local midIdx = math.floor(postCount * 0.5)

	for i = 0, postCount - 1 do
		local lz = -length * 0.5 + i * actualSpacing
		local isBroken = (damaged == true) and (i == midIdx)
		local postH = if isBroken then 2.8 else (4.35 + ((i * 5) % 3) * 0.25)
		local tilt = math.rad(((i % 3) - 1) * 1.8)
		local post = makePart("Part", Vector3.new(1.25, postH, 1.25), cf * CFrame.new(0, postH * 0.5, lz) * CFrame.Angles(tilt, 0, -tilt * 0.5), {
			Name = "WoodRailingPost_" .. tostring(i + 1),
			Material = Enum.Material.Wood,
			Color = if i % 2 == 0 then Palette.SwampWoodDark else Palette.SwampWoodOld,
			CanCollide = true,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
		table.insert(parts, post)

		if not isBroken and i % 3 == 0 then
			local mossCap = makePart("Part", Vector3.new(1.1, 0.34, 1.1), cf * CFrame.new(0, postH + 0.14, lz), {
				Name = "PostMossCap",
				Material = Enum.Material.Grass,
				Color = Palette.SwampMoss,
			})
			markDecorative(mossCap, false)
			table.insert(parts, mossCap)
		end

		if i < postCount - 1 then
			local zNext = lz + actualSpacing
			if isBroken then
				-- Tramo dañado: una cuerda suelta caída desde el poste anterior
				local looseRope = makePart("Part", Vector3.new(0.28, 0.28, actualSpacing * 0.45), cf * CFrame.new(0.1, 2.2, lz + actualSpacing * 0.2) * CFrame.Angles(math.rad(28), 0, 0), {
					Name = "BrokenHangingRope",
					Material = Enum.Material.Fabric,
					Color = Palette.SwampRope,
				})
				markDecorative(looseRope, false)
				table.insert(parts, looseRope)
			else
				local zMid = (lz + zNext) * 0.5
				local halfSpan = (actualSpacing - 0.8) * 0.52
				for _, ropeH in ipairs({ 3.55, 2.15 }) do
					-- 2 segmentos levemente inclinados para simular la catenaria natural de la cuerda
					local segA = makePart("Part", Vector3.new(0.32, 0.32, halfSpan), cf * CFrame.new(0, ropeH - 0.18, zMid - halfSpan * 0.46) * CFrame.Angles(math.rad(-7), 0, 0), {
						Name = "RailingRopeA",
						Material = Enum.Material.Fabric,
						Color = if ropeH > 3 then Palette.SwampRope else Palette.Rope,
					})
					local segB = makePart("Part", Vector3.new(0.32, 0.32, halfSpan), cf * CFrame.new(0, ropeH - 0.18, zMid + halfSpan * 0.46) * CFrame.Angles(math.rad(7), 0, 0), {
						Name = "RailingRopeB",
						Material = Enum.Material.Fabric,
						Color = if ropeH > 3 then Palette.SwampRope else Palette.Rope,
					})
					markDecorative(segA, false)
					markDecorative(segB, false)
					table.insert(parts, segA)
					table.insert(parts, segB)
				end
			end
		end
	end

	return finalizeModel("WoodenRopeRailing", parts, cf)
end

-- Farol naranja de pantano con jaula/marco oscuro y techo a dos aguas (movimiento suave + pulso)
function ZabuzaProps.SwampFramedLantern(cf: CFrame, withLight: boolean?): Model
	local parts: { Instance } = {}
	local orangeColor = Color3.fromRGB(255, 148, 48)

	local base = makePart("Part", Vector3.new(2.0, 0.9, 2.0), cf * CFrame.new(0, 0.45, 0), {
		Name = "LanternBase",
		Material = Enum.Material.Cobblestone,
		Color = Palette.SwampCliffDark,
	})
	local post = makePart("Part", Vector3.new(0.9, 10.6, 0.9), cf * CFrame.new(0, 5.3, 0), {
		Name = "LanternPost",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	local brace = makePart("Part", Vector3.new(0.55, 2.4, 0.55), cf * CFrame.new(0, 9.0, 0.9) * CFrame.Angles(math.rad(42), 0, 0), {
		Name = "LanternBrace",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWarehouseTrim,
	})
	local arm = makePart("Part", Vector3.new(0.65, 0.65, 3.3), cf * CFrame.new(0, 10.2, 1.25), {
		Name = "LanternArm",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodOld,
	})
	markDecorative(base, false)
	markDecorative(post, true)
	markDecorative(brace, false)
	markDecorative(arm, false)
	table.insert(parts, base)
	table.insert(parts, post)
	table.insert(parts, brace)
	table.insert(parts, arm)

	-- Cabeza colgante del farol (marco + núcleo naranja + techo a dos aguas)
	local lampPivot = cf * CFrame.new(0, 9.85, 2.45)
	local lampParts: { Instance } = {}

	local cord = makePart("Part", Vector3.new(0.16, 0.95, 0.16), lampPivot * CFrame.new(0, -0.45, 0), {
		Name = "LanternCord",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	local roofL = makePart("WedgePart", Vector3.new(2.2, 0.85, 1.35), lampPivot * CFrame.new(0, -0.9, -0.66) * CFrame.Angles(0, math.rad(180), 0), {
		Name = "LanternRoofBack",
		Material = Enum.Material.Slate,
		Color = Palette.SwampWarehouseRoof,
	})
	local roofR = makePart("WedgePart", Vector3.new(2.2, 0.85, 1.35), lampPivot * CFrame.new(0, -0.9, 0.66), {
		Name = "LanternRoofFront",
		Material = Enum.Material.Slate,
		Color = Palette.SwampWarehouseRoof,
	})
	local core = makePart("Part", Vector3.new(1.25, 1.65, 1.25), lampPivot * CFrame.new(0, -2.05, 0), {
		Name = "LanternGlowCore",
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(245, 152, 68),
		Transparency = 0.18,
	})
	local bottomPlate = makePart("Part", Vector3.new(1.75, 0.28, 1.75), lampPivot * CFrame.new(0, -2.95, 0), {
		Name = "LanternFloor",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	for _, cx in ipairs({ -0.68, 0.68 }) do
		for _, cz in ipairs({ -0.68, 0.68 }) do
			local strut = makePart("Part", Vector3.new(0.18, 1.85, 0.18), lampPivot * CFrame.new(cx, -2.05, cz), {
				Name = "LanternCageBar",
				Material = Enum.Material.Metal,
				Color = Palette.DarkIron,
			})
			markDecorative(strut, false)
			table.insert(lampParts, strut)
		end
	end
	for _, lp in ipairs({ cord, roofL, roofR, core, bottomPlate }) do
		markDecorative(lp, false)
		table.insert(lampParts, lp)
	end

	NonLinearMapCore.TagPulse(core, 0.12, 0.30, 1.8, (cf.Position.X + cf.Position.Z) * 0.11)
	if withLight == true then
		local light = Instance.new("PointLight")
		light.Name = "SwampLanternLight"
		light.Color = Color3.fromRGB(255, 186, 122)
		light.Brightness = 0.85
		light.Range = 18
		light.Parent = core
	end

	local lampModel = finalizeModel("HangingLanternHead", lampParts, lampPivot)
	NonLinearMapCore.TagSway(lampModel, "Z", 3.5, 1.5, (cf.Position.X - cf.Position.Z) * 0.07, 0)
	table.insert(parts, lampModel)

	return finalizeModel("SwampFramedLantern", parts, cf)
end

-- Agrupación asimétrica de barriles, cajas y redes de pesca para esquinas del muelle
function ZabuzaProps.SwampCargoCluster(cf: CFrame, variant: number?): Model
	local v = variant or 1
	local parts: { Instance } = {}
	local netColor = Color3.fromRGB(92, 98, 78)

	local function addBarrel(offsetCf: CFrame, tipped: boolean?)
		local bCf = if tipped
			then offsetCf * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, math.rad(0))
			else offsetCf * CFrame.new(0, 1.8, 0) * CFrame.Angles(0, 0, math.rad(90))
		local body = makePart("Part", Vector3.new(3.6, 2.4, 2.4), bCf, {
			Name = "CargoBarrel",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Wood,
			Color = if tipped then Palette.SwampWoodDark else Palette.SwampWoodOld,
			CanCollide = not tipped,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
		table.insert(parts, body)
		for _, offX in ipairs({ -1.1, 1.1 }) do
			local hoop = makePart("Part", Vector3.new(0.24, 2.52, 2.52), bCf * CFrame.new(offX, 0, 0), {
				Name = "BarrelHoop",
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Metal,
				Color = Palette.DarkIron,
			})
			markDecorative(hoop, false)
			table.insert(parts, hoop)
		end
	end

	-- Cajas grandes base (solo ellas colisionan para cubrir esquinas limpiamente)
	local c1 = makePart("Part", Vector3.new(4.2, 3.6, 4.2), cf * CFrame.new(-1.8, 1.8, 0.2) * CFrame.Angles(0, math.rad(12 * v), 0), {
		Name = "ClusterCrateLarge",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampWoodOld,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = true,
	})
	local c2 = makePart("Part", Vector3.new(3.2, 2.8, 3.2), cf * CFrame.new(-1.4, 5.0, 0.0) * CFrame.Angles(0, math.rad(-18 + v * 9), 0), {
		Name = "ClusterCrateTop",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampWarehouseWall,
	})
	local c3 = makePart("Part", Vector3.new(3.6, 2.6, 2.9), cf * CFrame.new(2.2, 1.3, -1.8) * CFrame.Angles(0, math.rad(24), 0), {
		Name = "ClusterCrateSide",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampWoodDark,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	markDecorative(c2, false)
	table.insert(parts, c1)
	table.insert(parts, c2)
	table.insert(parts, c3)

	-- Barriles agrupados (uno volcado en el suelo)
	addBarrel(cf * CFrame.new(2.6, 0, 1.8), false)
	addBarrel(cf * CFrame.new(0.4, 0, 3.0) * CFrame.Angles(0, math.rad(35 * v), 0), true)
	if v % 2 == 1 then
		addBarrel(cf * CFrame.new(4.1, 0, 0.1), false)
	end

	-- Redes de pesca enrolladas / tendidas sobre cajas y suelo con flotadores
	local netRoll = makePart("Part", Vector3.new(4.6, 0.85, 3.8), cf * CFrame.new(-0.2, 0.45, -2.5) * CFrame.Angles(0, math.rad(16 * v), 0), {
		Name = "FishingNetPile",
		Material = Enum.Material.Fabric,
		Color = netColor,
	})
	local netDrape = makePart("Part", Vector3.new(3.0, 3.1, 0.45), cf * CFrame.new(-1.6, 2.1, 2.35) * CFrame.Angles(math.rad(-12), math.rad(12 * v), 0), {
		Name = "FishingNetDrape",
		Material = Enum.Material.Fabric,
		Color = netColor,
	})
	markDecorative(netRoll, false)
	markDecorative(netDrape, false)
	table.insert(parts, netRoll)
	table.insert(parts, netDrape)

	for _, fx in ipairs({ -1.2, 0.3, 1.6 }) do
		local floatBead = makePart("Part", Vector3.new(0.65, 0.45, 0.45), cf * CFrame.new(fx, 0.92, -2.1 + fx * 0.2), {
			Name = "NetFloat",
			Material = Enum.Material.Wood,
			Color = Palette.SwampRope,
		})
		markDecorative(floatBead, false)
		table.insert(parts, floatBead)
	end

	return finalizeModel("SwampCargoCluster", parts, cf)
end

-- Restos flotantes (tablones rotos y barril semisumergido) con AmbientFloat en cliente
function ZabuzaProps.SwampFloatingDebris(cf: CFrame, variant: number?): Model
	local v = variant or 1
	local parts: { Instance } = {}

	local plankA = makePart("Part", Vector3.new(1.8, 0.35, 7.6), cf * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, math.rad(22 * v), 0), {
		Name = "FloatingPlankA",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampPlankDark,
	})
	local plankB = makePart("Part", Vector3.new(1.3, 0.32, 5.2), cf * CFrame.new(1.8, 0.12, -1.2) * CFrame.Angles(0, math.rad(-35 * v), 0), {
		Name = "FloatingPlankB",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampWoodOld,
	})
	local barrel = makePart("Part", Vector3.new(2.8, 1.9, 1.9), cf * CFrame.new(-1.8, 0.1, 1.4) * CFrame.Angles(math.rad(6), math.rad(40 * v), 0), {
		Name = "FloatingBarrel",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	for _, p in ipairs({ plankA, plankB, barrel }) do
		markDecorative(p, false)
		table.insert(parts, p)
	end

	local model = finalizeModel("SwampFloatingDebris", parts, cf)
	NonLinearMapCore.TagFloat(model, 0.32, 1.05 + (v % 3) * 0.12, 0.06, v * 1.7)
	return model
end

-- Emisor ligero de luciérnagas doradas cálidas flotando en los bordes del muelle
function ZabuzaProps.SwampFireflyEmitter(cf: CFrame, areaSize: Vector3, rate: number?): Model
	local holder = makePart("Part", areaSize, cf, {
		Name = "FireflyVolume",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(holder, false)

	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SwampFireflies"
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 224, 108), Color3.fromRGB(255, 162, 48))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.28),
		NumberSequenceKeypoint.new(0.75, 0.18),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.1),
		NumberSequenceKeypoint.new(0.8, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(3.5, 6.0)
	pe.Speed = NumberRange.new(0.8, 2.0)
	pe.SpreadAngle = Vector2.new(180, 60)
	pe.Rate = rate or 5
	pe.Parent = holder

	return finalizeModel("SwampFireflyEmitter", { holder }, cf)
end

-- PUNTO FOCAL: Barco enorme encallado (~50 studs) rompiendo la pared del fondo, con velas rasgadas
function ZabuzaProps.StrandedWreckedShip(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	-- Casco inclinado embistiendo la pared del fondo hacia +Z local (mirando hacia el muelle)
	local shipCf = cf * CFrame.Angles(math.rad(8), 0, math.rad(14))

	-- Quilla masiva y casco principal escalonado
	local keel = makePart("Part", Vector3.new(15 * s, 4.5 * s, 46 * s), shipCf * CFrame.new(0, 2.0 * s, -2 * s), {
		Name = "ShipKeel",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	local deckMain = makePart("Part", Vector3.new(18 * s, 1.8 * s, 42 * s), shipCf * CFrame.new(0, 9.6 * s, -3 * s), {
		Name = "ShipDeck",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampPlankDark,
	})
	local hullPort = makePart("Part", Vector3.new(1.8 * s, 8.2 * s, 44 * s), shipCf * CFrame.new(-9.0 * s, 6.4 * s, -3 * s) * CFrame.Angles(0, 0, math.rad(-10)), {
		Name = "ShipHullPort",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampWarehouseWall,
	})
	local hullStbdRear = makePart("Part", Vector3.new(1.8 * s, 8.2 * s, 26 * s), shipCf * CFrame.new(9.0 * s, 6.4 * s, -12 * s) * CFrame.Angles(0, 0, math.rad(10)), {
		Name = "ShipHullStbdRear",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampWarehouseWall,
	})
	local hullStbdBreak = makePart("Part", Vector3.new(1.8 * s, 4.4 * s, 10 * s), shipCf * CFrame.new(8.2 * s, 4.4 * s, 10 * s) * CFrame.Angles(math.rad(-6), 0, math.rad(18)), {
		Name = "ShipHullStbdBroken",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	for _, p in ipairs({ keel, deckMain, hullPort, hullStbdRear, hullStbdBreak }) do
		markDecorative(p, p == hullPort or p == deckMain)
		table.insert(parts, p)
	end

	-- Proa puntiaguda rompiendo la pared + castillo de popa elevado
	local bowPort = makePart("WedgePart", Vector3.new(8.5 * s, 9.2 * s, 14 * s), shipCf * CFrame.new(-4.0 * s, 6.4 * s, 22 * s) * CFrame.Angles(0, math.rad(-14), 0), {
		Name = "ShipBowPort",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampWoodOld,
	})
	local bowStbd = makePart("WedgePart", Vector3.new(8.5 * s, 9.2 * s, 14 * s), shipCf * CFrame.new(4.0 * s, 6.4 * s, 22 * s) * CFrame.Angles(0, math.rad(14), 0), {
		Name = "ShipBowStbd",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampWoodDark,
	})
	local sternCastle = makePart("Part", Vector3.new(18.5 * s, 7.6 * s, 13 * s), shipCf * CFrame.new(0, 13.6 * s, -20 * s), {
		Name = "ShipSternCastle",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.SwampWarehouseTrim,
	})
	local sternRail = makePart("Part", Vector3.new(19.2 * s, 1.4 * s, 13.8 * s), shipCf * CFrame.new(0, 17.8 * s, -20 * s), {
		Name = "ShipSternRail",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	-- Bauprés largo proyectándose hacia el muelle
	local bowsprit = makePart("Part", Vector3.new(1.8 * s, 1.8 * s, 24 * s), shipCf * CFrame.new(0, 13.2 * s, 30 * s) * CFrame.Angles(math.rad(-20), 0, 0), {
		Name = "ShipBowsprit",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodOld,
	})
	-- Costillas expuestas en la brecha de estribor
	for i = 0, 3 do
		local rib = makePart("Part", Vector3.new(0.9 * s, 6.8 * s, 0.9 * s), shipCf * CFrame.new(8.2 * s, 7.4 * s, (1 + i * 3.8) * s) * CFrame.Angles(0, 0, math.rad(16)), {
			Name = "ShipExposedRib_" .. tostring(i + 1),
			Material = Enum.Material.Wood,
			Color = Palette.SwampWoodDark,
		})
		markDecorative(rib, false)
		table.insert(parts, rib)
	end
	-- Parches de musgo húmedo sobre cubierta y casco
	local hullMoss = makePart("Part", Vector3.new(2.2 * s, 1.8 * s, 16 * s), shipCf * CFrame.new(-9.5 * s, 9.6 * s, -8 * s), {
		Name = "ShipHullMoss",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	local deckMoss = makePart("Part", Vector3.new(8.5 * s, 0.6 * s, 12 * s), shipCf * CFrame.new(-2.8 * s, 10.7 * s, 2 * s), {
		Name = "ShipDeckMoss",
		Material = Enum.Material.LeafyGrass,
		Color = Palette.SwampMossLight,
	})
	for _, p in ipairs({ bowPort, bowStbd, sternCastle, sternRail, bowsprit, hullMoss, deckMoss }) do
		markDecorative(p, p == sternCastle or p == bowsprit)
		table.insert(parts, p)
	end

	-- 2 mástiles rotos con vergas cruzadas
	local mainMastCf = shipCf * CFrame.new(0, 10.5 * s, -2 * s) * CFrame.Angles(math.rad(-4), 0, math.rad(5))
	local mainMast = makePart("Part", Vector3.new(2.6 * s, 42 * s, 2.6 * s), mainMastCf * CFrame.new(0, 21 * s, 0), {
		Name = "ShipMainMast",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	local mainYard = makePart("Part", Vector3.new(28 * s, 1.6 * s, 1.6 * s), mainMastCf * CFrame.new(0, 29 * s, 1.8 * s) * CFrame.Angles(0, math.rad(14), math.rad(-9)), {
		Name = "ShipMainYard",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodOld,
	})
	local mainYardLow = makePart("Part", Vector3.new(24 * s, 1.4 * s, 1.4 * s), mainMastCf * CFrame.new(0, 16 * s, 1.6 * s) * CFrame.Angles(0, math.rad(8), math.rad(-6)), {
		Name = "ShipLowerYard",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodOld,
	})
	local foreMastCf = shipCf * CFrame.new(0, 10.5 * s, 13 * s) * CFrame.Angles(math.rad(12), 0, math.rad(-8))
	local foreMast = makePart("Part", Vector3.new(2.0 * s, 26 * s, 2.0 * s), foreMastCf * CFrame.new(0, 13 * s, 0), {
		Name = "ShipForeMastBroken",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodDark,
	})
	local foreYard = makePart("Part", Vector3.new(19 * s, 1.2 * s, 1.2 * s), foreMastCf * CFrame.new(0, 19 * s, 1.2 * s) * CFrame.Angles(0, math.rad(-10), math.rad(12)), {
		Name = "ShipForeYard",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodOld,
	})
	for _, p in ipairs({ mainMast, mainYard, mainYardLow, foreMast, foreYard }) do
		markDecorative(p, p == mainMast or p == mainYard)
		table.insert(parts, p)
	end

	-- Velas rasgadas ondeando con AmbientSway (tiras asimétricas)
	local sailLight = Color3.fromRGB(184, 182, 172)
	local sailDark = Color3.fromRGB(154, 158, 152)

	local function makeTornSailPanel(name: string, parentPivot: CFrame, w: number, h: number, col: Color3, phase: number)
		local pA = makePart("Part", Vector3.new(w, h * 0.72, 0.35 * s), parentPivot * CFrame.new(0, -h * 0.36, 0), {
			Name = name .. "_Main",
			Material = Enum.Material.Fabric,
			Color = col,
		})
		local pB = makePart("WedgePart", Vector3.new(0.35 * s, h * 0.52, w * 0.52), parentPivot * CFrame.new(-w * 0.22, -h * 0.88, 0) * CFrame.Angles(0, math.rad(90), math.rad(180)), {
			Name = name .. "_Tear",
			Material = Enum.Material.Fabric,
			Color = sailDark,
		})
		markDecorative(pA, false)
		markDecorative(pB, false)
		local sailModel = finalizeModel(name, { pA, pB }, parentPivot)
		NonLinearMapCore.TagSway(sailModel, "X", 7.5, 1.25, phase, 0)
		return sailModel
	end

	table.insert(parts, makeTornSailPanel("MainSailLeft", mainMastCf * CFrame.new(-6.8 * s, 28 * s, 2.2 * s) * CFrame.Angles(0, math.rad(14), math.rad(-9)), 11 * s, 11.5 * s, sailLight, 0.3))
	table.insert(parts, makeTornSailPanel("MainSailRight", mainMastCf * CFrame.new(7.4 * s, 26 * s, 2.2 * s) * CFrame.Angles(0, math.rad(14), math.rad(-9)), 8.2 * s, 9.0 * s, sailDark, 1.6))
	table.insert(parts, makeTornSailPanel("LowerSailTorn", mainMastCf * CFrame.new(-3.2 * s, 15.2 * s, 2.0 * s) * CFrame.Angles(0, math.rad(8), math.rad(-6)), 12 * s, 7.5 * s, sailLight, 2.4))
	table.insert(parts, makeTornSailPanel("ForeSailTorn", foreMastCf * CFrame.new(2.0 * s, 18.2 * s, 1.6 * s) * CFrame.Angles(0, math.rad(-10), math.rad(12)), 9.5 * s, 8.8 * s, sailDark, 0.9))

	-- Escombros de la brecha en la pared del fondo alrededor del casco
	for i, deb in ipairs({
		{ -11, 2, 16, 4.8, 3.6, 4.2, 14 },
		{ 11, 2, 14, 5.2, 4.0, 4.5, -22 },
		{ -14, 4, 8, 4.0, 5.5, 3.6, 30 },
		{ 13, 3, 18, 4.4, 3.2, 3.8, -12 },
		{ -5, 1, 26, 6.2, 2.2, 3.2, 18 },
	}) do
		local blk = makePart("Part", Vector3.new(deb[4] * s, deb[5] * s, deb[6] * s), cf * CFrame.new(deb[1] * s, deb[2] * s, deb[3] * s) * CFrame.Angles(math.rad(i * 7), math.rad(deb[7]), 0), {
			Name = "BreachRubble_" .. tostring(i),
			Material = Enum.Material.Cobblestone,
			Color = if i % 2 == 0 then Palette.SwampCliffRock else Palette.SwampCliffDark,
		})
		markDecorative(blk, false)
		table.insert(parts, blk)
	end

	return finalizeModel("StrandedWreckedShip", parts, cf)
end

-- PUNTO FOCAL SALA 2: Torre de andamios torcida de 3 niveles (~40 studs) con lonas rasgadas
function ZabuzaProps.CrookedScaffoldingTower(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local tiltCf = cf * CFrame.Angles(math.rad(-6), 0, math.rad(9))
	local w, d = 12 * s, 14 * s
	local totalH = 38 * s

	-- 4 pilotes largos sumergidos hasta el agua oscura
	for _, sx in ipairs({ -w * 0.5, w * 0.5 }) do
		for _, sz in ipairs({ -d * 0.5, d * 0.5 }) do
			local leg = makePart("Part", Vector3.new(1.3 * s, totalH + 10 * s, 1.3 * s), tiltCf * CFrame.new(sx, totalH * 0.5 - 5 * s, sz), {
				Name = "CrookedTowerLeg",
				Material = Enum.Material.Wood,
				Color = Palette.SwampWoodDark,
			})
			markDecorative(leg, false)
			table.insert(parts, leg)
		end
	end

	-- 3 plataformas desniveladas + riostras cruzadas + ataduras de cuerda
	for lvl = 1, 3 do
		local ly = (10 + (lvl - 1) * 11) * s
		local deckTilt = math.rad(if lvl == 2 then -3 else 2)
		local platform = makePart("Part", Vector3.new((w + 2.2 * s), 0.7 * s, (d + 2.2 * s)), tiltCf * CFrame.new(0, ly, 0) * CFrame.Angles(0, 0, deckTilt), {
			Name = "CrookedDeck_" .. tostring(lvl),
			Material = Enum.Material.WoodPlanks,
			Color = if lvl == 2 then Palette.BambooPlankDark else Palette.SwampWoodOld,
		})
		markDecorative(platform, lvl == 1)
		table.insert(parts, platform)

		for _, sx in ipairs({ -w * 0.5, w * 0.5 }) do
			local brace = makePart("Part", Vector3.new(0.75 * s, 0.75 * s, d * 1.18), tiltCf * CFrame.new(sx, ly - 5.2 * s, 0) * CFrame.Angles(math.rad(34 * (if lvl % 2 == 0 then -1 else 1)), 0, 0), {
				Name = "CrookedCrossBrace",
				Material = Enum.Material.Wood,
				Color = Palette.SwampWarehouseTrim,
			})
			markDecorative(brace, false)
			table.insert(parts, brace)
		end

		local lashing = makePart("Part", Vector3.new(w + 1.8 * s, 0.65 * s, 1.8 * s), tiltCf * CFrame.new(0, ly + 0.5 * s, d * 0.45), {
			Name = "RopeLashing",
			Material = Enum.Material.Fabric,
			Color = Palette.SwampRope,
		})
		markDecorative(lashing, false)
		table.insert(parts, lashing)
	end

	-- Viga pescante superior con polea + 2 lonas rasgadas verde-pardo ondeando
	local jib = makePart("Part", Vector3.new(1.2 * s, 1.2 * s, 18 * s), tiltCf * CFrame.new(0, totalH - 1 * s, 8 * s) * CFrame.Angles(math.rad(-14), 0, 0), {
		Name = "TowerHoistJib",
		Material = Enum.Material.Wood,
		Color = Palette.SwampWoodOld,
	})
	local pulley = makePart("Part", Vector3.new(1.8 * s, 2.2 * s, 1.8 * s), tiltCf * CFrame.new(0, totalH - 3.5 * s, 15.5 * s), {
		Name = "TowerPulley",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	markDecorative(jib, false)
	markDecorative(pulley, false)
	table.insert(parts, jib)
	table.insert(parts, pulley)

	local tarpColor = Color3.fromRGB(82, 102, 78)
	for i, tx in ipairs({ -w * 0.35, w * 0.38 }) do
		local tPivot = tiltCf * CFrame.new(tx, (26 - i * 4) * s, d * 0.52)
		local main = makePart("Part", Vector3.new(4.2 * s, 7.6 * s, 0.32 * s), tPivot * CFrame.new(0, -3.8 * s, 0), {
			Name = "TowerTarp_" .. tostring(i),
			Material = Enum.Material.Fabric,
			Color = tarpColor,
		})
		local tear = makePart("WedgePart", Vector3.new(0.32 * s, 3.2 * s, 2.6 * s), tPivot * CFrame.new(-0.6 * s, -8.8 * s, 0) * CFrame.Angles(0, math.rad(90), math.rad(180)), {
			Name = "TowerTarpTear_" .. tostring(i),
			Material = Enum.Material.Fabric,
			Color = Color3.fromRGB(68, 86, 66),
		})
		markDecorative(main, false)
		markDecorative(tear, false)
		local tarpModel = finalizeModel("TowerHangingTarp_" .. tostring(i), { main, tear }, tPivot)
		NonLinearMapCore.TagSway(tarpModel, "X", 6.5, 1.35, i * 1.4, 0)
		table.insert(parts, tarpModel)
	end

	return finalizeModel("CrookedScaffoldingTower", parts, cf)
end

-- Cañaveral estilizado de bambú segmentado con follaje ligero y balanceo suave
function ZabuzaProps.BambooGroveCluster(cf: CFrame, stalkCount: number?, heightScale: number?): Model
	local n = math.clamp(stalkCount or 6, 4, 8)
	local hs = heightScale or 1.2
	local parts: { Instance } = {}

	local baseRock = makePart("Part", Vector3.new(5.2, 2.2, 4.8), cf * CFrame.new(0, -0.4, 0), {
		Name = "BambooRootBase",
		Material = Enum.Material.Rock,
		Color = Palette.BambooCliffDark,
	})
	local mossCap = makePart("Part", Vector3.new(4.8, 0.65, 4.4), cf * CFrame.new(0, 0.85, 0), {
		Name = "BambooMossBase",
		Material = Enum.Material.Grass,
		Color = Palette.SwampMoss,
	})
	markDecorative(baseRock, false)
	markDecorative(mossCap, false)
	table.insert(parts, baseRock)
	table.insert(parts, mossCap)

	for i = 1, n do
		local ang = (i / n) * math.pi * 2 + (i % 2) * 0.35
		local rad = 1.1 + (i % 3) * 0.85
		local h = (18 + (i % 4) * 4.5) * hs
		local sx, sz = math.cos(ang) * rad, math.sin(ang) * rad
		local tiltX = math.rad(((i % 3) - 1) * 4)
		local tiltZ = math.rad((((i + 1) % 3) - 1) * 4)
		local stalkCf = cf * CFrame.new(sx, 0, sz) * CFrame.Angles(tiltX, 0, tiltZ)

		local stalk = makePart("Part", Vector3.new(0.75, h, 0.75), stalkCf * CFrame.new(0, h * 0.5, 0), {
			Name = "BambooStalk_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = if i % 2 == 0 then Palette.BambooStalkLight else Palette.BambooStalkDark,
		})
		markDecorative(stalk, false)
		table.insert(parts, stalk)

		-- Nudo de caña
		local nodeRing = makePart("Part", Vector3.new(0.95, 0.38, 0.95), stalkCf * CFrame.new(0, h * 0.52, 0), {
			Name = "BambooNode_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = Palette.BambooCliffDark,
		})
		markDecorative(nodeRing, false)
		table.insert(parts, nodeRing)

		if i % 2 == 1 then
			local canopy = makePart("Part", Vector3.new(5.4, 2.2, 4.6), stalkCf * CFrame.new(0.6, h - 1.2, -0.4) * CFrame.Angles(0, ang, 0), {
				Name = "BambooLeafCanopy_" .. tostring(i),
				Material = Enum.Material.Grass,
				Color = Palette.BambooLeaf,
			})
			markDecorative(canopy, false)
			table.insert(parts, canopy)
		end
	end

	local model = finalizeModel("BambooGroveCluster", parts, cf)
	NonLinearMapCore.TagSway(model, "Z", 2.2, 0.95, (cf.Position.X + cf.Position.Z) * 0.06, 0)
	return model
end

-- Emisor ligero de hojas de bambú cayendo en brisa fría diagonal
function ZabuzaProps.BambooLeafFallEmitter(cf: CFrame, areaSize: Vector3, rate: number?): Model
	local holder = makePart("Part", areaSize, cf, {
		Name = "BambooLeafFallVolume",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(holder, false)

	local pe = Instance.new("ParticleEmitter")
	pe.Name = "FallingBambooLeaves"
	pe.Color = ColorSequence.new(Color3.fromRGB(118, 168, 102), Color3.fromRGB(76, 118, 72))
	pe.LightEmission = 0.05
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(0.75, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.12),
		NumberSequenceKeypoint.new(0.85, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Acceleration = Vector3.new(2.2, -3.5, 1.0)
	pe.RotSpeed = NumberRange.new(-90, 90)
	pe.Rotation = NumberRange.new(0, 360)
	pe.Lifetime = NumberRange.new(4.5, 7.5)
	pe.Speed = NumberRange.new(0.8, 2.2)
	pe.SpreadAngle = Vector2.new(60, 20)
	pe.Rate = rate or 5
	pe.Parent = holder

	return finalizeModel("BambooLeafFallEmitter", { holder }, cf)
end

-- Cierre arquitectónico para una bahía de puerta NO usada (cuando solo salen 1 o 2 puertas)
function ZabuzaProps.ClosedBayWall(cf: CFrame, width: number, useWoodenRope: boolean?): Model
	local parts: { Instance } = {}
	local rail = if useWoodenRope
		then ZabuzaProps.WoodenRopeRailing(cf * CFrame.Angles(0, math.rad(90), 0), width + 2, false)
		else ZabuzaProps.StoneBalusterRailing(cf * CFrame.Angles(0, math.rad(90), 0), width + 2, false)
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
		elseif isEvent then "★ CÁMARA DE EVENTO"
		else "⚔ COMBATE"
	local subText = opts.SubTitle or "Al pasar esta puerta: +1 Nivel"
	local destText = opts.DestinationLabel or "Escenario aleatorio"
	local statusText = if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Cruza esta puerta"

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 2.4
	local doorH = if isBoss then 22 else 17

	-- Pilares laterales: piedra con musgo;
	-- puertas normales: bandera (izquierda) + farol con marco/techo (derecha) del color de cada recompensa;
	-- portal a Zabuza (isBeforeBoss): portal de piedra tallada con faroles azules en ambos pilares.
	local rewardColor = if isBoss then Palette.SwampBossBlue else abilityColor
	local lanternName = if isBoss then "BossPortalBlueLantern" else "DoorWarmLantern"

	for idx, sx in ipairs({ -pillarX, pillarX }) do
		local sideSign = if idx == 1 then -1 else 1
		local plinth = makePart("Part", Vector3.new(if isBoss then 6.2 else 5.2, if isBoss then 2.8 else 2.4, if isBoss then 6.2 else 5.2), cf * CFrame.new(sx, if isBoss then 1.4 else 1.2, 0), {
			Name = "GatePlinth",
			Material = Enum.Material.Cobblestone,
			Color = if isBoss then Palette.StoneWet else Palette.SwampStoneMossy,
		})
		local col = makePart("Part", Vector3.new(if isBoss then 4.6 else 3.8, doorH + 4.5, if isBoss then 4.6 else 3.8), cf * CFrame.new(sx, (doorH + 4.5) * 0.5, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Cobblestone,
			Color = if isBoss then Palette.SwampRock else Palette.SwampStoneMossy,
		})
		local cap = makePart("Part", Vector3.new(if isBoss then 5.8 else 4.8, 1.3, if isBoss then 5.8 else 4.8), cf * CFrame.new(sx, doorH + 4.8, 0), {
			Name = "GatePillarCap",
			Material = Enum.Material.Slate,
			Color = Palette.StoneWet,
		})
		local mossTrim = makePart("Part", Vector3.new(4.2, 0.45, 4.2), cf * CFrame.new(sx, if isBoss then 2.95 else 2.55, 0), {
			Name = "GatePillarMoss",
			Material = Enum.Material.Grass,
			Color = Palette.SwampMoss,
		})
		markDecorative(cap, false)
		markDecorative(mossTrim, false)
		table.insert(parts, plinth)
		table.insert(parts, col)
		table.insert(parts, cap)
		table.insert(parts, mossTrim)

		if idx == 1 and not isBoss then
			-- Bandera del color de la recompensa colgando del pilar izquierdo
			local bannerPivot = cf * CFrame.new(sx, doorH - 0.6, 2.35)
			local bar = makePart("Part", Vector3.new(3.6, 0.42, 0.42), bannerPivot, {
				Name = "BannerCrossbar",
				Material = Enum.Material.Wood,
				Color = Palette.SwampWoodDark,
			})
			local cloth = makePart("Part", Vector3.new(2.8, 6.2, 0.24), bannerPivot * CFrame.new(0, -3.25, 0), {
				Name = "BannerCloth",
				Material = Enum.Material.Fabric,
				Color = rewardColor,
			})
			local trimTop = makePart("Part", Vector3.new(3.0, 0.45, 0.30), bannerPivot * CFrame.new(0, -0.5, 0), {
				Name = "BannerTrim",
				Material = Enum.Material.Wood,
				Color = Palette.DarkIron,
			})
			local tipL = makePart("WedgePart", Vector3.new(0.24, 1.8, 1.4), bannerPivot * CFrame.new(-0.7, -7.2, 0) * CFrame.Angles(0, math.rad(90), math.rad(180)), {
				Name = "BannerTailLeft",
				Material = Enum.Material.Fabric,
				Color = rewardColor,
			})
			local tipR = makePart("WedgePart", Vector3.new(0.24, 1.8, 1.4), bannerPivot * CFrame.new(0.7, -7.2, 0) * CFrame.Angles(0, math.rad(-90), math.rad(180)), {
				Name = "BannerTailRight",
				Material = Enum.Material.Fabric,
				Color = rewardColor,
			})
			for _, bp in ipairs({ bar, cloth, trimTop, tipL, tipR }) do
				markDecorative(bp, false)
			end
			local bannerModel = finalizeModel("DoorRewardBanner", { bar, cloth, trimTop, tipL, tipR }, bannerPivot)
			NonLinearMapCore.TagSway(bannerModel, "X", 4.5, 1.4, sx * 0.15, 0)
			table.insert(parts, bannerModel)
		else
			-- Farol con marco metálico y techo a dos aguas del color de la recompensa (o azul en portal Boss)
			local lx = sx + sideSign * -2.0
			local lanternArm = makePart("Part", Vector3.new(2.2, 0.55, 0.65), cf * CFrame.new(sx + sideSign * -1.4, doorH - 1.5, 2.2), {
				Name = "GateLanternArm",
				Material = Enum.Material.Wood,
				Color = Palette.SwampWoodDark,
			})
			local lantern = makePart("Part", Vector3.new(1.35, 1.9, 1.35), cf * CFrame.new(lx, doorH - 3.05, 2.2), {
				Name = lanternName,
				Material = Enum.Material.Neon,
				Color = rewardColor,
				Transparency = 0.16,
			})
			NonLinearMapCore.TagPulse(lantern, 0.10, 0.28, 1.9, sx * 0.2)
			local roofA = makePart("WedgePart", Vector3.new(2.3, 0.85, 1.4), cf * CFrame.new(lx, doorH - 1.85, 1.52) * CFrame.Angles(0, math.rad(180), 0), {
				Name = "GateLanternRoofBack",
				Material = Enum.Material.Slate,
				Color = Palette.SwampWarehouseRoof,
			})
			local roofB = makePart("WedgePart", Vector3.new(2.3, 0.85, 1.4), cf * CFrame.new(lx, doorH - 1.85, 2.88), {
				Name = "GateLanternRoofFront",
				Material = Enum.Material.Slate,
				Color = Palette.SwampWarehouseRoof,
			})
			local lanternBase = makePart("Part", Vector3.new(1.85, 0.3, 1.85), cf * CFrame.new(lx, doorH - 4.05, 2.2), {
				Name = "GateLanternBase",
				Material = Enum.Material.Metal,
				Color = Palette.DarkIron,
			})
			for _, ox in ipairs({ -0.74, 0.74 }) do
				for _, oz in ipairs({ -0.74, 0.74 }) do
					local bar = makePart("Part", Vector3.new(0.18, 2.05, 0.18), cf * CFrame.new(lx + ox, doorH - 3.05, 2.2 + oz), {
						Name = "GateLanternFrame",
						Material = Enum.Material.Metal,
						Color = Palette.DarkIron,
					})
					markDecorative(bar, false)
					table.insert(parts, bar)
				end
			end
			for _, lp in ipairs({ lanternArm, lantern, roofA, roofB, lanternBase }) do
				markDecorative(lp, false)
				table.insert(parts, lp)
			end
		end

		if isBoss then
			-- Contrafuertes de piedra para lectura clara de portal monolítico
			local runeStrip = makePart("Part", Vector3.new(0.45, doorH - 3, 0.45), cf * CFrame.new(sx + sideSign * -2.4, doorH * 0.5, 2.2), {
				Name = "BossPortalRuneStrip",
				Material = Enum.Material.Neon,
				Color = Palette.SwampBossBlue,
				Transparency = 0.25,
			})
			markDecorative(runeStrip, false)
			table.insert(parts, runeStrip)
		end
	end

	-- Una sola luz dinámica centrada y suave bajo el dintel (sin teñir el piso)
	local doorLightHost = makePart("Part", Vector3.new(0.6, 0.6, 0.6), cf * CFrame.new(0, doorH - 1.2, 2.4), {
		Name = "GateCenterLightAnchor",
		Transparency = 1,
	})
	markDecorative(doorLightHost, false)
	local doorLight = Instance.new("PointLight")
	doorLight.Name = "GateLanternLight"
	doorLight.Color = if isBoss then Palette.SwampBossBlue else rewardColor:Lerp(Color3.fromRGB(255, 224, 184), 0.35)
	doorLight.Brightness = if isBoss then 1.35 else 0.95
	doorLight.Range = if isBoss then 22 else 18
	doorLight.Parent = doorLightHost
	table.insert(parts, doorLightHost)

	-- Dintel superior de piedra musgosa (sin barras de neón)
	local lintel = makePart("Part", Vector3.new(openingW + (if isBoss then 15 else 12), if isBoss then 4.2 else 3.0, if isBoss then 6.0 else 5.0), cf * CFrame.new(0, doorH + 2.2, 0), {
		Name = "GateLintel",
		Material = Enum.Material.Cobblestone,
		Color = if isBoss then Palette.SwampRock else Palette.SwampStoneMossy,
	})
	if isBoss then
		local keystone = makePart("Part", Vector3.new(5.8, 5.4, 6.4), cf * CFrame.new(0, doorH + 3.1, 0), {
			Name = "BossPortalKeystone",
			Material = Enum.Material.Slate,
			Color = Palette.StoneWet,
		})
		markDecorative(keystone, false)
		table.insert(parts, keystone)
	end
	table.insert(parts, lintel)

	-- UN SOLO CARTEL por puerta (BillboardGui compacto en studs justo sobre el dintel)
	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, doorH + 5.6, 0.8), {
		Name = "GateCrestOrb",
		Transparency = 1,
		Color = visualAccent,
	})
	markDecorative(signAnchor, false)

	local gui = Instance.new("BillboardGui")
	gui.Name = "GateSignGui"
	gui.Size = UDim2.fromScale(14.6, 5.2)
	gui.MaxDistance = 165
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
	badgeLbl.Size = UDim2.fromScale(0.92, 0.16)
	badgeLbl.Position = UDim2.fromScale(0.04, 0.04)
	badgeLbl.BackgroundTransparency = 1
	badgeLbl.Font = Enum.Font.GothamBold
	badgeLbl.TextScaled = true
	badgeLbl.TextColor3 = if isBoss then Palette.PortalCyan elseif isEvent then Palette.EventGold else Color3.fromRGB(190, 215, 232)
	badgeLbl.Text = badgeText
	badgeLbl.Parent = card

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.fromScale(0.92, 0.26)
	titleLbl.Position = UDim2.fromScale(0.04, 0.22)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBlack
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = abilityColor
	titleLbl.TextStrokeTransparency = 0.35
	titleLbl.Text = "⬆ " .. opts.Title
	titleLbl.Parent = card

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "SubTitle"
	subLbl.Size = UDim2.fromScale(0.92, 0.16)
	subLbl.Position = UDim2.fromScale(0.04, 0.50)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamMedium
	subLbl.TextScaled = true
	subLbl.TextColor3 = Color3.fromRGB(232, 242, 250)
	subLbl.Text = subText
	subLbl.Parent = card

	local destLbl = Instance.new("TextLabel")
	destLbl.Name = "Destination"
	destLbl.Size = UDim2.fromScale(0.92, 0.14)
	destLbl.Position = UDim2.fromScale(0.04, 0.67)
	destLbl.BackgroundTransparency = 1
	destLbl.Font = Enum.Font.Gotham
	destLbl.TextScaled = true
	destLbl.TextColor3 = Color3.fromRGB(185, 206, 222)
	destLbl.Text = "→ " .. destText
	destLbl.Parent = card

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "Status"
	statusLbl.Size = UDim2.fromScale(0.92, 0.14)
	statusLbl.Position = UDim2.fromScale(0.04, 0.82)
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
			Material = if isBoss then Enum.Material.Slate else Enum.Material.Wood,
			Color = if isBoss then Palette.DarkIron else Palette.SwampWoodDark,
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
