--!strict
-- Fábricas modulares de estructuras y props temáticos de Naruto (Konoha e invasión de Pain).
-- Sigue las buenas prácticas de roblox-world-building: propiedades antes de Parent,
-- pivote en la base centrada y detalles decorativos sin colisión ni consultas innecesarias.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NarutoLayout = require(script.Parent:WaitForChild("NarutoLayout"))
local Palette = NarutoLayout.Palette

export type HouseOptions = {
	Width: number?,
	Depth: number?,
	Floors: number?,
	RoofColor: Color3?,
	WallColor: Color3?,
	WaterTank: boolean?,
	Damaged: boolean?,
}

local NarutoProps = {}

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

-- Configura una parte como puramente decorativa para ahorrar colisiones y raycasts
local function markDecorative(part: BasePart, castShadow: boolean?)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	if castShadow ~= nil then
		part.CastShadow = castShadow
	end
end

-- Finaliza un Model asignándole WorldPivot en la base (cf) sin parentearlo al DataModel
local function finalizeModel(name: string, parts: { Instance }, pivotCf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = name
	for _, item in ipairs(parts) do
		item.Parent = model
	end
	model.WorldPivot = pivotCf
	return model
end

-- Clona, escala y orienta una plantilla 3D desde ReplicatedStorage.Assets.NarutoLandmarks.
-- Cuando NarutoLayout.USE_BLENDER_LANDMARKS es false, se omiten las mallas de Blender.
local function cloneLandmarkMesh(
	templateName: string,
	targetCf: CFrame,
	targetHeight: number,
	targetMaxWidth: number?
): Model?
	if not NarutoLayout.USE_BLENDER_LANDMARKS then
		return nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local landmarks = if assets then assets:FindFirstChild("NarutoLandmarks") else nil
	local template = if landmarks then landmarks:FindFirstChild(templateName) else nil
	if not template or not template:IsA("Model") then
		return nil
	end

	local clone = template:Clone()
	local yawOffset = (clone:GetAttribute("YawOffsetDeg") :: number?) or 0
	local yawVal = clone:FindFirstChild("YawOffsetDeg")
	if yawOffset == 0 and yawVal and yawVal:IsA("NumberValue") then
		yawOffset = yawVal.Value
	end
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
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
	clone:PivotTo(targetCf * CFrame.Angles(0, math.rad(yawOffset), 0))
	return clone
end

-- Árbol frondoso estilo Konoha con copa asimétrica en 3 tonos y base ensanchada
function NarutoProps.Tree(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(NarutoLayout.SEED + 7)
	local parts: { Instance } = {}

	local trunkH = 10.5 * s
	local trunk = makePart("Part", Vector3.new(trunkH, 1.9 * s, 1.9 * s), cf * CFrame.new(0, trunkH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	table.insert(parts, trunk)

	local rootFlare = makePart("Part", Vector3.new(2.2 * s, 2.9 * s, 2.9 * s), cf * CFrame.new(0, 1.0 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "RootFlare",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	markDecorative(rootFlare, true)
	table.insert(parts, rootFlare)

	local canopyOffsets = {
		{ Pos = Vector3.new(-2.4 * s, 9.2 * s, 2.1 * s), Dia = 8.4 * s, Col = Palette.GrassDark },
		{ Pos = Vector3.new(2.6 * s, 9.5 * s, -1.7 * s), Dia = 8.6 * s, Col = Palette.GrassDark },
		{ Pos = Vector3.new(0.2 * s, 11.4 * s, 0.3 * s), Dia = 10.6 * s, Col = Palette.Grass },
		{ Pos = Vector3.new(-1.8 * s, 12.2 * s, -2.0 * s), Dia = 7.4 * s, Col = Palette.Grass },
		{ Pos = Vector3.new(1.5 * s, 13.4 * s, 1.6 * s), Dia = 7.0 * s, Col = Palette.GrassBright },
		{ Pos = Vector3.new(-0.3 * s, 14.5 * s, -0.2 * s), Dia = 6.2 * s, Col = Palette.GrassBright },
	}
	local jitter = r:NextNumber(-0.35, 0.35) * s
	for i, c in ipairs(canopyOffsets) do
		local leaf = makePart("Part", Vector3.new(c.Dia, c.Dia * 0.82, c.Dia), cf * CFrame.new(c.Pos + Vector3.new(jitter, 0, -jitter)), {
			Name = "Canopy_" .. tostring(i),
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Grass,
			Color = c.Col,
		})
		markDecorative(leaf, true)
		table.insert(parts, leaf)
	end

	return finalizeModel("Tree", parts, cf)
end

-- Arbusto bajo orgánico en 4 tonos para bordes sin tapar la vista isométrica
function NarutoProps.Bush(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(NarutoLayout.SEED + 19)
	local parts: { Instance } = {}
	local blobs = {
		{ Offset = Vector3.new(0, 1.45 * s, 0), Size = Vector3.new(4.3 * s, 2.9 * s, 4.1 * s), Col = Palette.Grass },
		{ Offset = Vector3.new(-1.7 * s, 1.05 * s, 0.9 * s), Size = Vector3.new(3.1 * s, 2.1 * s, 3.0 * s), Col = Palette.GrassDark },
		{ Offset = Vector3.new(1.6 * s, 1.15 * s, -0.7 * s), Size = Vector3.new(3.2 * s, 2.3 * s, 2.9 * s), Col = Palette.GrassBright },
		{ Offset = Vector3.new(0.4 * s, 0.95 * s, 1.5 * s), Size = Vector3.new(2.5 * s, 1.7 * s, 2.4 * s), Col = Palette.GrassOlive },
	}
	local yaw = r:NextNumber(0, 360)
	local rotCf = cf * CFrame.Angles(0, math.rad(yaw), 0)
	for i, b in ipairs(blobs) do
		local p = makePart("Part", b.Size, rotCf * CFrame.new(b.Offset), {
			Name = "BushBlob_" .. tostring(i),
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Grass,
			Color = b.Col,
		})
		markDecorative(p, false)
		table.insert(parts, p)
	end
	return finalizeModel("Bush", parts, cf)
end

-- Roca irregular
function NarutoProps.Rock(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(NarutoLayout.SEED)
	local parts: { Instance } = {}

	local count = r:NextInteger(2, 3)
	for i = 1, count do
		local ox = (i == 1) and 0 or r:NextNumber(-1.8, 1.8) * s
		local oz = (i == 1) and 0 or r:NextNumber(-1.8, 1.8) * s
		local w = r:NextNumber(2.8, 5.0) * s * (i == 1 and 1.2 or 0.75)
		local h = r:NextNumber(2.0, 3.8) * s * (i == 1 and 1.0 or 0.7)
		local d = r:NextNumber(2.6, 4.8) * s * (i == 1 and 1.1 or 0.75)
		local rot = CFrame.Angles(
			math.rad(r:NextNumber(-12, 12)),
			math.rad(r:NextNumber(0, 360)),
			math.rad(r:NextNumber(-12, 12))
		)
		local rock = makePart("Part", Vector3.new(w, h, d), cf * CFrame.new(ox, h * 0.35, oz) * rot, {
			Name = "RockPiece_" .. tostring(i),
			Material = Enum.Material.Rock,
			Color = (i % 2 == 0) and Palette.RockDark or Palette.Rock,
		})
		if i > 1 then
			markDecorative(rock, true)
		end
		table.insert(parts, rock)
	end
	return finalizeModel("Rock", parts, cf)
end

-- Losa de roca inclinada levantada por el impacto (Fondos 4 y 5)
function NarutoProps.RockSlab(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local mainSlab = makePart(
		"Part",
		Vector3.new(14 * s, 3.6 * s, 10 * s),
		cf * CFrame.new(0, 2.2 * s, 0) * CFrame.Angles(math.rad(16), 0, math.rad(-10)),
		{
			Name = "MainSlab",
			Material = Enum.Material.Rock,
			Color = Palette.Rock,
		}
	)
	table.insert(parts, mainSlab)

	local subSlab = makePart(
		"Part",
		Vector3.new(8 * s, 2.6 * s, 6.5 * s),
		cf * CFrame.new(4.5 * s, 1.2 * s, 3.5 * s) * CFrame.Angles(math.rad(-12), math.rad(25), math.rad(14)),
		{
			Name = "SubSlab",
			Material = Enum.Material.Rock,
			Color = Palette.RockDark,
		}
	)
	table.insert(parts, subSlab)

	local chipOffsets = {
		Vector3.new(-6 * s, 0.7 * s, 4 * s),
		Vector3.new(6.5 * s, 0.6 * s, -3.5 * s),
		Vector3.new(-2 * s, 0.5 * s, -5.5 * s),
	}
	for i, off in ipairs(chipOffsets) do
		local chip = makePart(
			"Part",
			Vector3.new(2.6 * s, 1.4 * s, 2.2 * s),
			cf * CFrame.new(off) * CFrame.Angles(0, math.rad(i * 40), math.rad(8)),
			{
				Name = "RockChip_" .. tostring(i),
				Material = Enum.Material.Rock,
				Color = Palette.RockDark,
			}
		)
		markDecorative(chip, false)
		table.insert(parts, chip)
	end

	return finalizeModel("RockSlab", parts, cf)
end

-- Montón de escombros de piedra y madera
function NarutoProps.RubblePile(cf: CFrame, scale: number?, rng: Random?): Model
	local s = scale or 1
	local r = rng or Random.new(NarutoLayout.SEED + 11)
	local parts: { Instance } = {}

	for i = 1, 6 do
		local ang = r:NextNumber(0, math.pi * 2)
		local dist = r:NextNumber(0, 3.2) * s
		local sz = Vector3.new(r:NextNumber(1.4, 3.0) * s, r:NextNumber(0.8, 1.8) * s, r:NextNumber(1.2, 2.6) * s)
		local p = makePart(
			"Part",
			sz,
			cf * CFrame.new(math.cos(ang) * dist, sz.Y * 0.4, math.sin(ang) * dist)
				* CFrame.Angles(math.rad(r:NextNumber(-18, 18)), math.rad(r:NextNumber(0, 360)), math.rad(r:NextNumber(-18, 18))),
			{
				Name = "Rubble_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = (i % 2 == 0) and Palette.LightStone or Palette.CobbleDark,
			}
		)
		markDecorative(p, false)
		table.insert(parts, p)
	end
	return finalizeModel("RubblePile", parts, cf)
end

-- Muro de piedra en ruinas en 3 tonos (opcionalmente en L para esquinas)
function NarutoProps.RuinedStoneWall(cf: CFrame, length: number, height: number, lShaped: boolean?): Model
	local parts: { Instance } = {}
	local segCount = math.max(3, math.floor(length / 4))
	local segW = length / segCount
	local stoneTones = { Palette.StoneBright, Palette.StoneMid, Palette.StoneShadow }

	-- Zócalo continuo inferior
	local plinth = makePart("Part", Vector3.new(length + 0.4, 0.9, 2.7), cf * CFrame.new(0, 0.45, 0), {
		Name = "WallPlinth",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneShadow,
	})
	table.insert(parts, plinth)

	for i = 1, segCount do
		local t = (i - 1) / math.max(1, segCount - 1)
		local hScale = 1 - 0.52 * t
		local h = math.max(1.8, height * hScale)
		local x = -length * 0.5 + segW * (i - 0.5)
		local col = stoneTones[((i - 1) % #stoneTones) + 1]
		local block = makePart("Part", Vector3.new(segW - 0.12, h, 2.2), cf * CFrame.new(x, h * 0.5, 0), {
			Name = "WallSeg_" .. tostring(i),
			Material = Enum.Material.Cobblestone,
			Color = col,
		})
		table.insert(parts, block)

		if i <= segCount - 1 and i % 2 == 1 then
			local cap = makePart("Part", Vector3.new(segW * 0.72, 0.55, 2.45), cf * CFrame.new(x, h + 0.25, 0), {
				Name = "WallCap_" .. tostring(i),
				Material = Enum.Material.Concrete,
				Color = Palette.StoneBright,
			})
			markDecorative(cap, false)
			table.insert(parts, cap)
		end
	end

	if lShaped then
		local sideLen = length * 0.65
		local sideSegs = math.max(2, math.floor(sideLen / 4))
		local sideW = sideLen / sideSegs
		for i = 1, sideSegs do
			local t = (i - 1) / math.max(1, sideSegs - 1)
			local h = math.max(1.8, height * (0.9 - 0.5 * t))
			local z = sideW * (i - 0.5)
			local col = stoneTones[(i % #stoneTones) + 1]
			local block = makePart("Part", Vector3.new(2.2, h, sideW - 0.12), cf * CFrame.new(-length * 0.5 + 1.1, h * 0.5, z), {
				Name = "WallTurn_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = col,
			})
			table.insert(parts, block)
		end
	end

	-- Bloques caídos y matas bajas decorativas en la base
	for i = 1, 4 do
		local bx = -length * 0.35 + i * (length * 0.18)
		local bz = (i % 2 == 0 and 2.3 or -2.1)
		local fallen = makePart(
			"Part",
			Vector3.new(2.1, 1.1, 1.7),
			cf * CFrame.new(bx, 0.55, bz) * CFrame.Angles(0, math.rad(i * 27), math.rad(10)),
			{
				Name = "FallenBlock_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = stoneTones[(i % 3) + 1],
			}
		)
		markDecorative(fallen, false)
		table.insert(parts, fallen)
	end

	local tuft = makePart("Part", Vector3.new(2.4, 1.1, 2.2), cf * CFrame.new(-length * 0.25, 0.45, 1.8), {
		Name = "WallGrassTuft",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Grass,
		Color = Palette.GrassOlive,
	})
	markDecorative(tuft, false)
	table.insert(parts, tuft)

	return finalizeModel("RuinedStoneWall", parts, cf)
end

-- Muro de ladrillo roto con remate dentado (Fondos 4 y 5)
-- Muro de ladrillo en ruinas con zócalo de piedra, dentado y escombros (Fondos 4 y 5)
function NarutoProps.BrickWallRuin(cf: CFrame): Model
	local parts: { Instance } = {}
	local heights = { 10, 12.5, 9.2, 6.8, 4.6, 8.2, 4.0 }
	local segW = 3.2
	local totalW = #heights * segW

	-- Zócalo corrido de piedra para anclar visualmente el muro roto al suelo
	local footing = makePart("Part", Vector3.new(totalW + 1.0, 1.4, 2.8), cf * CFrame.new(0, 0.7, 0), {
		Name = "BrickFooting",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneShadow,
	})
	table.insert(parts, footing)

	for i, h in ipairs(heights) do
		local x = -totalW * 0.5 + segW * (i - 0.5)
		local shade = (i % 2 == 0) and Palette.Brick or Palette.RustedMetal
		local seg = makePart("Part", Vector3.new(segW - 0.08, h, 2.0), cf * CFrame.new(x, h * 0.5, 0), {
			Name = "BrickSeg_" .. tostring(i),
			Material = Enum.Material.Brick,
			Color = shade,
		})
		table.insert(parts, seg)

		if i == 2 or i == 4 or i == 6 then
			local rebar = makePart(
				"Part",
				Vector3.new(0.22, 2.2, 0.22),
				cf * CFrame.new(x + 0.3, h + 0.9, 0.2) * CFrame.Angles(math.rad(14), 0, math.rad(-16)),
				{
					Name = "WallRebar_" .. tostring(i),
					Material = Enum.Material.Metal,
					Color = Palette.BlackSteel,
				}
			)
			markDecorative(rebar, false)
			table.insert(parts, rebar)
		end
	end

	for i = 1, 6 do
		local brickChunk = makePart(
			"Part",
			Vector3.new(2.2 + (i % 2) * 0.8, 1.0 + (i % 3) * 0.3, 1.7),
			cf * CFrame.new(-8 + i * 2.8, 0.55, (i % 2 == 0 and 2.3 or -2.2)) * CFrame.Angles(math.rad(i * 7), math.rad(i * 37), 0),
			{
				Name = "BrickDebris_" .. tostring(i),
				Material = (i % 3 == 0) and Enum.Material.Cobblestone or Enum.Material.Brick,
				Color = (i % 3 == 0) and Palette.StoneMid or Palette.Brick,
			}
		)
		markDecorative(brickChunk, false)
		table.insert(parts, brickChunk)
	end

	return finalizeModel("BrickWallRuin", parts, cf)
end

-- Torre de vigía de madera dañada con riostras cruzadas, escalera y escombros (Fondo 1)
function NarutoProps.Watchtower(cf: CFrame): Model
	local parts: { Instance } = {}
	local legOffsets = {
		{ X = -3.0, Z = -3.0, TiltX = -6, TiltZ = 6 },
		{ X = 3.0, Z = -3.0, TiltX = -6, TiltZ = -6 },
		{ X = -3.0, Z = 3.0, TiltX = 6, TiltZ = 6 },
		{ X = 3.0, Z = 3.0, TiltX = 6, TiltZ = -6 },
	}

	for i, leg in ipairs(legOffsets) do
		local post = makePart(
			"Part",
			Vector3.new(1.15, 16, 1.15),
			cf * CFrame.new(leg.X * 0.85, 8, leg.Z * 0.85) * CFrame.Angles(math.rad(leg.TiltX), 0, math.rad(leg.TiltZ)),
			{
				Name = "Leg_" .. tostring(i),
				Material = Enum.Material.Wood,
				Color = Palette.WoodDeep,
			}
		)
		table.insert(parts, post)
	end

	-- Riostras diagonales en X en los 4 costados (decorativas)
	for _, sideZ in ipairs({ -2.7, 2.7 }) do
		for _, dir in ipairs({ -1, 1 }) do
			local brace = makePart("Part", Vector3.new(7.4, 0.48, 0.48), cf * CFrame.new(0, 6.2, sideZ) * CFrame.Angles(0, 0, math.rad(dir * 38)), {
				Name = "BraceFB",
				Material = Enum.Material.Wood,
				Color = Palette.WoodDark,
			})
			markDecorative(brace, false)
			table.insert(parts, brace)
		end
	end
	for _, sideX in ipairs({ -2.7, 2.7 }) do
		for _, dir in ipairs({ -1, 1 }) do
			local brace = makePart("Part", Vector3.new(0.48, 0.48, 7.4), cf * CFrame.new(sideX, 6.2, 0) * CFrame.Angles(math.rad(dir * 38), 0, 0), {
				Name = "BraceLR",
				Material = Enum.Material.Wood,
				Color = Palette.WoodDark,
			})
			markDecorative(brace, false)
			table.insert(parts, brace)
		end
	end

	-- Escalera lateral decorativa hacia la plataforma
	for _, railX in ipairs({ -1.1, 1.1 }) do
		local ladderRail = makePart("Part", Vector3.new(0.35, 13.2, 0.35), cf * CFrame.new(railX, 6.2, 3.8) * CFrame.Angles(math.rad(14), 0, 0), {
			Name = "LadderRail",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDeep,
		})
		markDecorative(ladderRail, false)
		table.insert(parts, ladderRail)
	end
	for step = 1, 7 do
		local sy = 1.4 + (step - 1) * 1.65
		local sz = 5.0 - (step - 1) * 0.38
		local rung = makePart("Part", Vector3.new(2.2, 0.32, 0.32), cf * CFrame.new(0, sy, sz), {
			Name = "LadderRung_" .. tostring(step),
			Material = Enum.Material.WoodPlanks,
			Color = Palette.WoodLight,
		})
		markDecorative(rung, false)
		table.insert(parts, rung)
	end

	-- Vigas de soporte + Plataforma a Y=12
	for _, bz in ipairs({ -2.8, 2.8 }) do
		local beam = makePart("Part", Vector3.new(9.2, 0.8, 0.8), cf * CFrame.new(0, 11.3, bz), {
			Name = "DeckBeam",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDeep,
		})
		markDecorative(beam, true)
		table.insert(parts, beam)
	end
	local deck = makePart("Part", Vector3.new(8.8, 0.8, 8.8), cf * CFrame.new(0, 12, 0), {
		Name = "Deck",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.Wood,
	})
	table.insert(parts, deck)

	-- Barandas con esquineros oscuros
	local rails = {
		{ Pos = Vector3.new(0, 13.6, 4.0), Size = Vector3.new(8.6, 2.4, 0.6) },
		{ Pos = Vector3.new(0, 13.6, -4.0), Size = Vector3.new(8.6, 2.4, 0.6) },
		{ Pos = Vector3.new(-4.0, 13.6, 0), Size = Vector3.new(0.6, 2.4, 7.4) },
		{ Pos = Vector3.new(4.0, 13.6, 0), Size = Vector3.new(0.6, 2.4, 7.4) },
	}
	for i, r in ipairs(rails) do
		local rail = makePart("Part", r.Size, cf * CFrame.new(r.Pos), {
			Name = "Rail_" .. tostring(i),
			Material = Enum.Material.WoodPlanks,
			Color = Palette.Wood,
		})
		table.insert(parts, rail)
	end

	-- Postes de techo y techito inclinado con cumbrera
	for _, sx in ipairs({ -3.7, 3.7 }) do
		for _, sz in ipairs({ -3.7, 3.7 }) do
			local up = makePart("Part", Vector3.new(0.85, 5.6, 0.85), cf * CFrame.new(sx, 14.8, sz), {
				Name = "RoofPost",
				Material = Enum.Material.Wood,
				Color = Palette.WoodDeep,
			})
			markDecorative(up, true)
			table.insert(parts, up)
		end
	end

	local roofL = makePart(
		"Part",
		Vector3.new(5.6, 0.6, 10.0),
		cf * CFrame.new(-2.4, 18.4, 0) * CFrame.Angles(0, 0, math.rad(22)),
		{
			Name = "RoofLeft",
			Material = Enum.Material.WoodPlanks,
			Color = Palette.WoodDark,
		}
	)
	local roofR = makePart(
		"Part",
		Vector3.new(5.6, 0.6, 10.0),
		cf * CFrame.new(2.4, 18.4, 0) * CFrame.Angles(0, 0, math.rad(-22)),
		{
			Name = "RoofRight",
			Material = Enum.Material.WoodPlanks,
			Color = Palette.WoodDark,
		}
	)
	local ridge = makePart("Part", Vector3.new(1.1, 0.9, 10.4), cf * CFrame.new(0, 19.6, 0), {
		Name = "TowerRidge",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	markDecorative(roofL, true)
	markDecorative(roofR, true)
	markDecorative(ridge, false)
	table.insert(parts, roofL)
	table.insert(parts, roofR)
	table.insert(parts, ridge)

	-- Tablas rotas y pequeñas piedras decorativas en la base
	for i = 1, 5 do
		local plank = makePart(
			"Part",
			Vector3.new(4.4, 0.38, 0.78),
			cf * CFrame.new((i - 3) * 2.0, 0.25, (i % 2 == 0 and 4.4 or -4.2))
				* CFrame.Angles(math.rad(6), math.rad(i * 38), math.rad(4)),
			{
				Name = "BrokenPlank_" .. tostring(i),
				Material = Enum.Material.WoodPlanks,
				Color = (i % 2 == 0) and Palette.WoodLight or Palette.Wood,
			}
		)
		markDecorative(plank, false)
		table.insert(parts, plank)
	end
	for i = 1, 3 do
		local st = makePart("Part", Vector3.new(1.5, 0.9, 1.3), cf * CFrame.new((i - 2) * 3.4, 0.45, -3.8 + i * 1.4), {
			Name = "BaseStone_" .. tostring(i),
			Material = Enum.Material.Rock,
			Color = Palette.StoneShadow,
		})
		markDecorative(st, false)
		table.insert(parts, st)
	end

	return finalizeModel("Watchtower", parts, cf)
end

-- Tronco caído con anillo de corte y muñones de rama
function NarutoProps.Log(cf: CFrame, length: number?): Model
	local len = length or 14
	local parts: { Instance } = {}
	local body = makePart("Part", Vector3.new(len, 2.4, 2.4), cf * CFrame.new(0, 1.1, 0), {
		Name = "LogBody",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	table.insert(parts, body)

	for _, endX in ipairs({ -len * 0.5 - 0.04, len * 0.5 + 0.04 }) do
		local cutFace = makePart("Part", Vector3.new(0.12, 2.0, 2.0), cf * CFrame.new(endX, 1.1, 0), {
			Name = "CutWoodRing",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.WoodPlanks,
			Color = Palette.WoodLight,
		})
		markDecorative(cutFace, false)
		table.insert(parts, cutFace)
	end

	local branch = makePart(
		"Part",
		Vector3.new(4.6, 1.1, 1.1),
		cf * CFrame.new(len * 0.24, 1.8, 1.2) * CFrame.Angles(0, math.rad(-35), math.rad(18)),
		{
			Name = "LogBranch",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		}
	)
	local stub = makePart(
		"Part",
		Vector3.new(2.8, 0.85, 0.85),
		cf * CFrame.new(-len * 0.22, 1.7, -1.0) * CFrame.Angles(0, math.rad(42), math.rad(-22)),
		{
			Name = "LogStub",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		}
	)
	markDecorative(branch, false)
	markDecorative(stub, false)
	table.insert(parts, branch)
	table.insert(parts, stub)
	return finalizeModel("Log", parts, cf)
end

-- Árbol arrancado de raíz caído (Fondos 3 y 4)
-- Árbol grande arrancado de raíz con raíces retorcidas y copa estilizada (Fondos 3 y 4)
function NarutoProps.FallenUprootedTree(cf: CFrame): Model
	local parts: { Instance } = {}
	local trunk = makePart("Part", Vector3.new(18, 2.6, 2.6), cf * CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(4)), {
		Name = "FallenTrunk",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	table.insert(parts, trunk)

	-- Cepellón de tierra y 4 raíces salientes en tonos oscuros
	local roots = makePart("Part", Vector3.new(4.4, 4.2, 4.4), cf * CFrame.new(-9.2, 1.8, 0), {
		Name = "RootBall",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Ground,
		Color = Palette.DirtShadow,
	})
	markDecorative(roots, true)
	table.insert(parts, roots)

	for i = 1, 4 do
		local ang = (i - 1) * 1.1 - 1.6
		local rootFlare = makePart(
			"Part",
			Vector3.new(4.2, 1.0, 1.0),
			cf * CFrame.new(-9.8, 1.6 + math.sin(ang) * 1.2, math.cos(ang) * 1.8) * CFrame.Angles(ang * 0.4, ang * 0.5, math.rad(-22)),
			{
				Name = "GnarledRoot_" .. tostring(i),
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Wood,
				Color = (i % 2 == 0) and Palette.WoodDeep or Palette.WoodDark,
			}
		)
		markDecorative(rootFlare, false)
		table.insert(parts, rootFlare)
	end

	-- Ramas partidas antes de la copa
	for i, br in ipairs({ { X = 4.2, Y = 2.1, Z = 1.4, Yaw = 28 }, { X = 5.6, Y = 2.0, Z = -1.3, Yaw = -32 } }) do
		local branch = makePart(
			"Part",
			Vector3.new(4.5, 1.1, 1.1),
			cf * CFrame.new(br.X, br.Y, br.Z) * CFrame.Angles(0, math.rad(br.Yaw), math.rad(12)),
			{
				Name = "FallenBranch_" .. tostring(i),
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Wood,
				Color = Palette.Wood,
			}
		)
		markDecorative(branch, false)
		table.insert(parts, branch)
	end

	local canopySpecs = {
		{ Pos = Vector3.new(8.5, 2.7, 0), Size = Vector3.new(7.2, 5.4, 7.0), Color = Palette.Grass },
		{ Pos = Vector3.new(11.4, 2.3, 2.5), Size = Vector3.new(6.2, 4.8, 6.2), Color = Palette.GrassDark },
		{ Pos = Vector3.new(10.6, 2.2, -2.4), Size = Vector3.new(6.0, 4.6, 6.0), Color = Palette.GrassOlive },
		{ Pos = Vector3.new(13.2, 1.9, 0.2), Size = Vector3.new(5.2, 4.0, 5.4), Color = Palette.GrassBright },
	}
	for i, spec in ipairs(canopySpecs) do
		local foliage = makePart("Part", spec.Size, cf * CFrame.new(spec.Pos), {
			Name = "FallenCanopy_" .. tostring(i),
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Grass,
			Color = spec.Color,
		})
		markDecorative(foliage, false)
		table.insert(parts, foliage)
	end

	return finalizeModel("FallenUprootedTree", parts, cf)
end

-- Pila de maderos apilados (Fondo 2)
function NarutoProps.TimberPile(cf: CFrame): Model
	local parts: { Instance } = {}
	local rows = {
		{ Y = 0.9, Offsets = { -2.2, 0, 2.2 } },
		{ Y = 2.6, Offsets = { -1.1, 1.1 } },
		{ Y = 4.2, Offsets = { 0 } },
	}
	local idx = 0
	for _, row in ipairs(rows) do
		for _, oz in ipairs(row.Offsets) do
			idx += 1
			local beam = makePart("Part", Vector3.new(12, 1.7, 1.7), cf * CFrame.new(0, row.Y, oz), {
				Name = "Beam_" .. tostring(idx),
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Wood,
				Color = (idx % 2 == 0) and Palette.Wood or Palette.WoodDark,
			})
			table.insert(parts, beam)
		end
	end
	return finalizeModel("TimberPile", parts, cf)
end

-- Caja de madera
function NarutoProps.Crate(cf: CFrame, size: number?): Model
	local s = size or 2.6
	local parts: { Instance } = {}
	local box = makePart("Part", Vector3.new(s, s, s), cf * CFrame.new(0, s * 0.5, 0), {
		Name = "CrateBox",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.WoodLight,
	})
	table.insert(parts, box)
	return finalizeModel("Crate", parts, cf)
end

-- Carreta de madera con listones, cubos metálicos, cajas y barril (Fondos 1 y 2)
function NarutoProps.Cart(cf: CFrame): Model
	local parts: { Instance } = {}

	local bed = makePart("Part", Vector3.new(6.4, 0.9, 3.8), cf * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(-5)), {
		Name = "CartBed",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.Wood,
	})
	table.insert(parts, bed)

	-- Listones laterales de la carreta
	for _, sz in ipairs({ -1.75, 1.75 }) do
		local sideRail = makePart("Part", Vector3.new(6.2, 0.9, 0.3), cf * CFrame.new(0, 2.4, sz) * CFrame.Angles(0, 0, math.rad(-5)), {
			Name = "CartSideRail",
			Material = Enum.Material.WoodPlanks,
			Color = Palette.WoodDark,
		})
		markDecorative(sideRail, true)
		table.insert(parts, sideRail)
	end

	local axle = makePart("Part", Vector3.new(4.8, 0.45, 0.45), cf * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, math.rad(90), 0), {
		Name = "CartAxle",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		Color = Palette.BlackSteel,
	})
	markDecorative(axle, false)
	table.insert(parts, axle)

	for _, sz in ipairs({ -2.15, 2.15 }) do
		local wheel = makePart("Part", Vector3.new(0.55, 2.9, 2.9), cf * CFrame.new(0, 1.45, sz) * CFrame.Angles(0, math.rad(90), 0), {
			Name = "Wheel",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Wood,
			Color = Palette.WoodDeep,
		})
		local hub = makePart("Part", Vector3.new(0.75, 0.9, 0.9), cf * CFrame.new(0, 1.45, sz) * CFrame.Angles(0, math.rad(90), 0), {
			Name = "WheelHub",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Color = Palette.BlackSteel,
		})
		markDecorative(hub, false)
		table.insert(parts, wheel)
		table.insert(parts, hub)

		local handle = makePart("Part", Vector3.new(4.4, 0.35, 0.35), cf * CFrame.new(4.2, 1.0, sz * 0.6) * CFrame.Angles(0, 0, math.rad(-14)), {
			Name = "Handle",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		markDecorative(handle, false)
		table.insert(parts, handle)
	end

	-- 3 cajas cargadas con rotación variada
	local cargo = {
		{ Pos = Vector3.new(-1.1, 2.95, -0.45), Size = Vector3.new(2.0, 1.9, 2.0), Yaw = 10 },
		{ Pos = Vector3.new(1.25, 2.85, 0.5), Size = Vector3.new(1.75, 1.75, 1.75), Yaw = -18 },
		{ Pos = Vector3.new(-0.3, 4.5, 0.1), Size = Vector3.new(1.4, 1.3, 1.4), Yaw = 28 },
	}
	for i, c in ipairs(cargo) do
		local crate = makePart("Part", c.Size, cf * CFrame.new(c.Pos) * CFrame.Angles(0, math.rad(c.Yaw), 0), {
			Name = "Cargo_" .. tostring(i),
			Material = Enum.Material.WoodPlanks,
			Color = (i == 2) and Palette.Wood or Palette.WoodLight,
		})
		markDecorative(crate, true)
		table.insert(parts, crate)
	end

	-- Barril caído al costado
	local barrel = makePart("Part", Vector3.new(2.2, 1.65, 1.65), cf * CFrame.new(-3.2, 0.82, 2.6) * CFrame.Angles(0, math.rad(34), 0), {
		Name = "SideBarrel",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	markDecorative(barrel, false)
	table.insert(parts, barrel)

	return finalizeModel("Cart", parts, cf)
end

-- Casa tradicional de Konoha (frente mirando hacia +Z local)
-- Casa tradicional de Konoha con entramado de madera, pórtico, farol y variantes de daño
function NarutoProps.House(cf: CFrame, opts: HouseOptions?): Model
	local o: HouseOptions = opts or {}
	local w = o.Width or 22
	local d = o.Depth or 16
	local floors = o.Floors or 2
	local roofColor = o.RoofColor or Palette.RoofRed
	local baseWallColor = o.WallColor or Palette.StuccoLight
	local floorH = 10
	local parts: { Instance } = {}

	-- Zócalo escalonado de piedra
	local base = makePart("Part", Vector3.new(w + 1.0, 1.6, d + 1.0), cf * CFrame.new(0, 0.8, 0), {
		Name = "StoneFoundation",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneMid,
	})
	table.insert(parts, base)

	-- Vigas esquineras verticales de madera en las 4 esquinas
	local totalWallH = floors * floorH
	for _, sx in ipairs({ -w * 0.5, w * 0.5 }) do
		for _, sz in ipairs({ -d * 0.5, d * 0.5 }) do
			local post = makePart("Part", Vector3.new(0.85, totalWallH, 0.85), cf * CFrame.new(sx, 1.5 + totalWallH * 0.5, sz), {
				Name = "CornerTimber",
				Material = Enum.Material.Wood,
				Color = Palette.WoodDark,
			})
			markDecorative(post, false)
			table.insert(parts, post)
		end
	end

	for fl = 1, floors do
		local yBase = 1.5 + (fl - 1) * floorH
		local wallTone = if fl == 1 then (o.WallColor or Palette.StuccoShade) else baseWallColor
		local body = makePart("Part", Vector3.new(w, floorH, d), cf * CFrame.new(0, yBase + floorH * 0.5, 0), {
			Name = "FloorBody_" .. tostring(fl),
			Material = Enum.Material.SmoothPlastic,
			Color = wallTone,
		})
		table.insert(parts, body)

		-- Moldura horizontal de madera entre plantas
		local belt = makePart("Part", Vector3.new(w + 0.6, 0.65, d + 0.6), cf * CFrame.new(0, yBase + 0.35, 0), {
			Name = "FloorBelt_" .. tostring(fl),
			Material = Enum.Material.Wood,
			Color = Palette.WoodDeep,
		})
		markDecorative(belt, false)
		table.insert(parts, belt)

		-- Alero perimetral entre pisos y techo
		local eave = makePart("Part", Vector3.new(w + 3.2, 1.0, d + 3.2), cf * CFrame.new(0, yBase + floorH + 0.4, 0), {
			Name = "Eave_" .. tostring(fl),
			Material = Enum.Material.Slate,
			Color = roofColor,
		})
		markDecorative(eave, true)
		table.insert(parts, eave)

		-- Ventanas enmarcadas en madera y puerta con marquesina y farol cálido
		local winCount = math.max(2, math.floor(w / 7))
		for wi = 1, winCount do
			local wx = -w * 0.35 + (wi - 1) * (w * 0.7 / math.max(1, winCount - 1))
			if fl == 1 and wi == math.ceil(winCount * 0.5) then
				local doorFrame = makePart("Part", Vector3.new(4.3, 6.8, 0.45), cf * CFrame.new(wx, yBase + 3.4, d * 0.5 + 0.12), {
					Name = "FrontDoorFrame",
					Material = Enum.Material.Wood,
					Color = Palette.WoodDeep,
				})
				local door = makePart("Part", Vector3.new(3.5, 6.3, 0.5), cf * CFrame.new(wx, yBase + 3.2, d * 0.5 + 0.2), {
					Name = "FrontDoor",
					Material = Enum.Material.Wood,
					Color = Palette.WoodDark,
				})
				local awning = makePart("Part", Vector3.new(6.2, 0.55, 2.8), cf * CFrame.new(wx, yBase + 7.2, d * 0.5 + 1.3) * CFrame.Angles(math.rad(16), 0, 0), {
					Name = "PorchAwning",
					Material = Enum.Material.Wood,
					Color = Palette.WoodDark,
				})
				local porchLantern = makePart("Part", Vector3.new(0.85, 1.15, 0.85), cf * CFrame.new(wx + 2.4, yBase + 6.1, d * 0.5 + 1.5), {
					Name = "PorchLantern",
					Material = Enum.Material.Neon,
					Color = Palette.LanternGlow,
				})
				markDecorative(doorFrame, false)
				markDecorative(door, false)
				markDecorative(awning, false)
				markDecorative(porchLantern, false)
				table.insert(parts, doorFrame)
				table.insert(parts, door)
				table.insert(parts, awning)
				table.insert(parts, porchLantern)
			else
				local winFrame = makePart("Part", Vector3.new(3.3, 3.7, 0.35), cf * CFrame.new(wx, yBase + floorH * 0.55, d * 0.5 + 0.12), {
					Name = "WindowFrame_" .. tostring(fl) .. "_" .. tostring(wi),
					Material = Enum.Material.Wood,
					Color = Palette.WoodDeep,
				})
				local win = makePart("Part", Vector3.new(2.6, 3.0, 0.45), cf * CFrame.new(wx, yBase + floorH * 0.55, d * 0.5 + 0.18), {
					Name = "Window_" .. tostring(fl) .. "_" .. tostring(wi),
					Material = Enum.Material.Glass,
					Color = Palette.WindowGlass,
				})
				markDecorative(winFrame, false)
				markDecorative(win, false)
				table.insert(parts, winFrame)
				table.insert(parts, win)
			end
		end
	end

	-- Techo a dos aguas con remates de piedra en cumbrera y moldura inferior
	local topY = 1.5 + floors * floorH + 0.9
	local slopeHalf = (d + 3.6) * 0.52
	local eaveTrim = makePart("Part", Vector3.new(w + 2.6, 0.55, d + 2.6), cf * CFrame.new(0, topY - 0.1, 0), {
		Name = "UpperEaveTrim",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	local roofF = makePart(
		"Part",
		Vector3.new(w + 3.4, 1.0, slopeHalf),
		cf * CFrame.new(0, topY + 1.8, d * 0.25) * CFrame.Angles(math.rad(22), 0, 0),
		{
			Name = "RoofSlopeFront",
			Material = Enum.Material.Slate,
			Color = roofColor,
		}
	)
	local roofB = makePart(
		"Part",
		Vector3.new(w + 3.4, 1.0, slopeHalf),
		cf * CFrame.new(0, topY + 1.8, -d * 0.25) * CFrame.Angles(math.rad(-22), 0, 0),
		{
			Name = "RoofSlopeBack",
			Material = Enum.Material.Slate,
			Color = roofColor,
		}
	)
	local ridge = makePart("Part", Vector3.new(w + 3.6, 1.4, 1.6), cf * CFrame.new(0, topY + 3.7, 0), {
		Name = "RoofRidge",
		Material = Enum.Material.Slate,
		Color = roofColor,
	})
	markDecorative(eaveTrim, false)
	markDecorative(roofF, true)
	markDecorative(roofB, true)
	markDecorative(ridge, true)
	table.insert(parts, eaveTrim)
	table.insert(parts, roofF)
	table.insert(parts, roofB)
	table.insert(parts, ridge)

	for _, side in ipairs({ -1, 1 }) do
		local endCap = makePart("Part", Vector3.new(1.2, 2.0, 2.2), cf * CFrame.new(side * (w * 0.5 + 1.8), topY + 4.0, 0), {
			Name = "RidgeCap",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneMid,
		})
		markDecorative(endCap, false)
		table.insert(parts, endCap)
	end

	if o.WaterTank then
		local tank = makePart("Part", Vector3.new(4.2, 3.4, 3.4), cf * CFrame.new(w * 0.22, topY + 3.6, -d * 0.1) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "WaterTank",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Color = Palette.StoneMid,
		})
		local cradle = makePart("Part", Vector3.new(3.8, 1.3, 3.8), cf * CFrame.new(w * 0.22, topY + 1.3, -d * 0.1), {
			Name = "TankCradle",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		local band = makePart("Part", Vector3.new(0.45, 3.65, 3.65), cf * CFrame.new(w * 0.22, topY + 3.6, -d * 0.1) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "TankBand",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Color = Palette.BlackSteel,
		})
		markDecorative(tank, true)
		markDecorative(cradle, false)
		markDecorative(band, false)
		table.insert(parts, tank)
		table.insert(parts, cradle)
		table.insert(parts, band)
	end

	if o.Damaged then
		local scar = makePart(
			"Part",
			Vector3.new(6.2, 4.8, 1.3),
			cf * CFrame.new(-w * 0.22, topY - 1.4, d * 0.45) * CFrame.Angles(0, 0, math.rad(18)),
			{
				Name = "DamagePatch",
				Material = Enum.Material.Slate,
				Color = Palette.CrackDark,
			}
		)
		local brokenRafter = makePart(
			"Part",
			Vector3.new(5.0, 0.55, 0.55),
			cf * CFrame.new(-w * 0.22, topY + 0.6, d * 0.48) * CFrame.Angles(math.rad(28), math.rad(12), math.rad(-22)),
			{
				Name = "BrokenRafter",
				Material = Enum.Material.Wood,
				Color = Palette.WoodDeep,
			}
		)
		markDecorative(scar, false)
		markDecorative(brokenRafter, false)
		table.insert(parts, scar)
		table.insert(parts, brokenRafter)
	end

	return finalizeModel("KonohaHouse", parts, cf)
end

-- Casa simplificada para segunda fila de fondo (reduce número de instancias)
function NarutoProps.SimpleBackdropHouse(cf: CFrame, width: number, depth: number, height: number, roofColor: Color3): Model
	local parts: { Instance } = {}
	local body = makePart("Part", Vector3.new(width, height, depth), cf * CFrame.new(0, height * 0.5, 0), {
		Name = "BackdropBody",
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.HouseWall,
	})
	local roof = makePart("Part", Vector3.new(width + 2.5, 2.8, depth + 2.5), cf * CFrame.new(0, height + 1.2, 0), {
		Name = "BackdropRoof",
		Material = Enum.Material.Slate,
		Color = roofColor,
	})
	markDecorative(body, false)
	markDecorative(roof, false)
	table.insert(parts, body)
	table.insert(parts, roof)
	return finalizeModel("BackdropHouse", parts, cf)
end

-- Casa torre cilíndrica icónica de Konoha (Fondo 2 izquierda)
-- Casa torre cilíndrica icónica de Konoha con pilastras, balcón y tinaco (Fondo 2 izquierda)
function NarutoProps.RoundTowerHouse(cf: CFrame): Model
	local parts: { Instance } = {}

	local basePlinth = makePart("Part", Vector3.new(1.6, 19.6, 19.6), cf * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "StonePlinth",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneMid,
	})
	table.insert(parts, basePlinth)

	local baseDrum = makePart("Part", Vector3.new(12, 18, 18), cf * CFrame.new(0, 6.4, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "LowerDrum",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.StuccoShade,
	})
	table.insert(parts, baseDrum)

	-- Pilastras de madera y postes del balcón alrededor del tambor inferior
	for i = 1, 6 do
		local ang = (i - 1) * (math.pi * 2 / 6)
		local pilaster = makePart(
			"Part",
			Vector3.new(0.8, 11.4, 0.8),
			cf * CFrame.new(math.cos(ang) * 9.0, 6.4, math.sin(ang) * 9.0) * CFrame.Angles(0, -ang, 0),
			{
				Name = "TowerPilaster_" .. tostring(i),
				Material = Enum.Material.Wood,
				Color = Palette.WoodDark,
			}
		)
		local railPost = makePart(
			"Part",
			Vector3.new(0.45, 2.2, 0.45),
			cf * CFrame.new(math.cos(ang) * 10.6, 12.8, math.sin(ang) * 10.6),
			{
				Name = "BalconyPost_" .. tostring(i),
				Material = Enum.Material.Wood,
				Color = Palette.WoodDeep,
			}
		)
		markDecorative(pilaster, false)
		markDecorative(railPost, false)
		table.insert(parts, pilaster)
		table.insert(parts, railPost)
	end

	-- Ventanas empotradas mirando al centro (+X/+Z)
	for _, angDeg in ipairs({ -30, 15, 60 }) do
		local rad = math.rad(angDeg)
		local win = makePart(
			"Part",
			Vector3.new(2.2, 2.8, 0.6),
			cf * CFrame.new(math.cos(rad) * 9.1, 7.2, math.sin(rad) * 9.1) * CFrame.Angles(0, math.pi * 0.5 - rad, 0),
			{
				Name = "TowerWindow",
				Material = Enum.Material.Glass,
				Color = Palette.WindowGlass,
			}
		)
		markDecorative(win, false)
		table.insert(parts, win)
	end

	local balcony = makePart("Part", Vector3.new(1.2, 22, 22), cf * CFrame.new(0, 11.8, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BalconyRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.Wood,
	})
	local railTop = makePart("Part", Vector3.new(0.45, 21.8, 21.8), cf * CFrame.new(0, 13.7, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BalconyRailRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	markDecorative(balcony, true)
	markDecorative(railTop, false)
	table.insert(parts, balcony)
	table.insert(parts, railTop)

	local roofLower = makePart("Part", Vector3.new(2.0, 21, 21), cf * CFrame.new(0, 14.0, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "LowerOrangeRoof",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.RoofOrange,
	})
	markDecorative(roofLower, true)
	table.insert(parts, roofLower)

	local upperDrum = makePart("Part", Vector3.new(8, 13, 13), cf * CFrame.new(0, 17.8, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "UpperDrum",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.StuccoLight,
	})
	table.insert(parts, upperDrum)

	local roofTop = makePart("Part", Vector3.new(2.5, 16, 16), cf * CFrame.new(0, 22.3, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "TopOrangeRoof",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.RoofOrange,
	})
	local tank = makePart("Part", Vector3.new(3.4, 2.8, 2.8), cf * CFrame.new(-1.5, 25.0, -1.0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "TowerWaterTank",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		Color = Palette.StoneMid,
	})
	local ventPipe = makePart("Part", Vector3.new(1.8, 0.55, 0.55), cf * CFrame.new(2.4, 24.4, 1.5) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "TowerVentPipe",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.CorrodedMetal,
		Color = Palette.BlackSteel,
	})
	markDecorative(roofTop, true)
	markDecorative(tank, false)
	markDecorative(ventPipe, false)
	table.insert(parts, roofTop)
	table.insert(parts, tank)
	table.insert(parts, ventPipe)

	return finalizeModel("RoundTowerHouse", parts, cf)
end

-- Murallas laterales en 3 bandas de la Gran Puerta de Konoha
local function appendGateCompoundWalls(cf: CFrame, wallLength: number, parts: { Instance })
	local sideWallLen = math.max(20, (wallLength - 32) * 0.5)
	for _, side in ipairs({ -1, 1 }) do
		local centerX = side * (16 + sideWallLen * 0.5)
		local stoneBase = makePart("Part", Vector3.new(sideWallLen, 4.4, 4.6), cf * CFrame.new(centerX, 2.2, 0), {
			Name = "WallStoneBase",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneMid,
		})
		local woodBody = makePart("Part", Vector3.new(sideWallLen, 7.2, 3.6), cf * CFrame.new(centerX, 8.0, 0), {
			Name = "WallWoodBody",
			Material = Enum.Material.WoodPlanks,
			Color = Palette.Wood,
		})
		local stuccoBand = makePart("Part", Vector3.new(sideWallLen, 3.2, 3.4), cf * CFrame.new(centerX, 13.2, 0), {
			Name = "WallStuccoBand",
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.StuccoLight,
		})
		local greenCapF = makePart("Part", Vector3.new(sideWallLen + 1.2, 1.1, 3.4), cf * CFrame.new(centerX, 15.6, 1.35) * CFrame.Angles(math.rad(18), 0, 0), {
			Name = "WallGreenTileFront",
			Material = Enum.Material.Slate,
			Color = Palette.GreenTile,
		})
		local greenCapB = makePart("Part", Vector3.new(sideWallLen + 1.2, 1.1, 3.4), cf * CFrame.new(centerX, 15.6, -1.35) * CFrame.Angles(math.rad(-18), 0, 0), {
			Name = "WallGreenTileBack",
			Material = Enum.Material.Slate,
			Color = Palette.GreenTileDark,
		})
		markDecorative(greenCapF, true)
		markDecorative(greenCapB, true)
		table.insert(parts, stoneBase)
		table.insert(parts, woodBody)
		table.insert(parts, stuccoBand)
		table.insert(parts, greenCapF)
		table.insert(parts, greenCapB)

		local postCount = math.floor(sideWallLen / 12)
		for pi = 0, postCount do
			local px = side * (16 + pi * 12)
			if math.abs(px) <= wallLength * 0.5 then
				local post = makePart("Part", Vector3.new(1.3, 10.8, 4.1), cf * CFrame.new(px, 9.6, 0), {
					Name = "WallPost",
					Material = Enum.Material.Wood,
					Color = Palette.WoodDeep,
				})
				markDecorative(post, true)
				table.insert(parts, post)
			end
		end
	end
end

-- Gran Puerta de Konoha y muralla lateral en 3 bandas fiel a Fondo 1-Naruto
-- Usa plantilla 3D KonohaGateMesh si existe en Assets; si no, construye respaldo procedural
function NarutoProps.KonohaGate(cf: CFrame, wallLength: number): Model
	local parts: { Instance } = {}
	local gateMesh = cloneLandmarkMesh("KonohaGateMesh", cf, 46, 52)
	if gateMesh then
		table.insert(parts, gateMesh)

		-- Colisionadores invisibles exactos para pilares y hojas abiertas (dejan libre [-12, 12])
		for _, sx in ipairs({ -16.8, 16.8 }) do
			local pillarCol = makePart("Part", Vector3.new(5.5, 28, 6.2), cf * CFrame.new(sx, 14, 0), {
				Name = "GatePillarCollider",
				Transparency = 1,
				CastShadow = false,
			})
			table.insert(parts, pillarCol)

			local lantern = makePart("Part", Vector3.new(1.3, 1.5, 1.3), cf * CFrame.new(sx, 14.5, 6.2), {
				Name = "GateLantern",
				Material = Enum.Material.Neon,
				Color = Palette.LanternGlow,
			})
			markDecorative(lantern, false)

			local light = Instance.new("PointLight")
			light.Color = Palette.LanternGlow
			light.Brightness = 1.4
			light.Range = 18
			light.Shadows = false
			light.Parent = lantern

			local glow = Instance.new("ParticleEmitter")
			glow.Name = "LanternAura"
			glow.Texture = "rbxasset://textures/particles/explosion01_implosion_main.dds"
			glow.Color = ColorSequence.new(Color3.fromRGB(255, 224, 150), Color3.fromRGB(255, 168, 86))
			glow.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.4),
				NumberSequenceKeypoint.new(0.5, 2.2),
				NumberSequenceKeypoint.new(1, 0.8),
			})
			glow.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.92),
				NumberSequenceKeypoint.new(0.5, 0.72),
				NumberSequenceKeypoint.new(1, 1.0),
			})
			glow.Lifetime = NumberRange.new(1.4, 2.2)
			glow.Rate = 2.5
			glow.Speed = NumberRange.new(0.2, 0.5)
			glow.SpreadAngle = Vector2.new(180, 180)
			glow.LightEmission = 0.85
			glow.LockedToPart = true
			glow.Parent = lantern

			table.insert(parts, lantern)
		end

		local doorSpecs = {
			{ HingeX = -14.2, Yaw = 84, Dir = 1 },
			{ HingeX = 14.2, Yaw = -84, Dir = -1 },
		}
		for idx, ds in ipairs(doorSpecs) do
			local doorCenterCf = cf * CFrame.new(ds.HingeX, 11, -0.5) * CFrame.Angles(0, math.rad(ds.Yaw), 0) * CFrame.new(ds.Dir * 5.5, 0, 0)
			local leafCol = makePart("Part", Vector3.new(11, 22, 1.15), doorCenterCf, {
				Name = "GateDoor_" .. tostring(idx),
				Transparency = 1,
				CastShadow = false,
			})
			table.insert(parts, leafCol)
		end

		appendGateCompoundWalls(cf, wallLength, parts)
		return finalizeModel("KonohaGate", parts, cf)
	end

	-- Pilares principales en X = ±16 con zócalo escalonado de piedra y abrazaderas metálicas
	for _, sx in ipairs({ -16, 16 }) do
		local plinthLower = makePart("Part", Vector3.new(5.8, 2.6, 5.8), cf * CFrame.new(sx, 1.3, 0), {
			Name = "GateStonePlinthLower",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneShadow,
		})
		local plinthUpper = makePart("Part", Vector3.new(5.0, 2.2, 5.0), cf * CFrame.new(sx, 3.7, 0), {
			Name = "GateStonePlinthUpper",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneBright,
		})
		local pillar = makePart("Part", Vector3.new(4.1, 28, 4.1), cf * CFrame.new(sx, 14, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDeep,
		})
		table.insert(parts, plinthLower)
		table.insert(parts, plinthUpper)
		table.insert(parts, pillar)

		for _, bandY in ipairs({ 5.2, 14.5, 22.0 }) do
			local band = makePart("Part", Vector3.new(4.5, 0.7, 4.5), cf * CFrame.new(sx, bandY, 0), {
				Name = "PillarIronBand",
				Material = Enum.Material.Metal,
				Color = Palette.BlackSteel,
			})
			markDecorative(band, false)
			table.insert(parts, band)
		end

		-- Farol cálido colgando hacia el patio (+Z local)
		local bracket = makePart("Part", Vector3.new(0.45, 0.45, 2.0), cf * CFrame.new(sx, 16.5, 2.8), {
			Name = "GateLanternArm",
			Material = Enum.Material.Metal,
			Color = Palette.BlackSteel,
		})
		local lantern = makePart("Part", Vector3.new(1.5, 1.8, 1.5), cf * CFrame.new(sx, 15.2, 3.6), {
			Name = "GateLantern",
			Material = Enum.Material.Neon,
			Color = Palette.LanternGlow,
		})
		markDecorative(bracket, false)
		markDecorative(lantern, false)
		local light = Instance.new("PointLight")
		light.Color = Palette.LanternGlow
		light.Brightness = 1.4
		light.Range = 18
		light.Shadows = false
		light.Parent = lantern

		local glow = Instance.new("ParticleEmitter")
		glow.Name = "LanternAura"
		glow.Texture = "rbxasset://textures/particles/explosion01_implosion_main.dds"
		glow.Color = ColorSequence.new(Color3.fromRGB(255, 224, 150), Color3.fromRGB(255, 168, 86))
		glow.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.4),
			NumberSequenceKeypoint.new(0.5, 2.2),
			NumberSequenceKeypoint.new(1, 0.8),
		})
		glow.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.92),
			NumberSequenceKeypoint.new(0.5, 0.72),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		glow.Lifetime = NumberRange.new(1.4, 2.2)
		glow.Rate = 2.5
		glow.Speed = NumberRange.new(0.2, 0.5)
		glow.SpreadAngle = Vector2.new(180, 180)
		glow.LightEmission = 0.85
		glow.LockedToPart = true
		glow.Parent = lantern

		table.insert(parts, bracket)
		table.insert(parts, lantern)
	end

	-- Dintel doble con marco de placa central y canecillos bajo el alero
	local lowerBeam = makePart("Part", Vector3.new(39, 3.0, 4.8), cf * CFrame.new(0, 23.2, 0), {
		Name = "GateLowerBeam",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	local midHeader = makePart("Part", Vector3.new(34, 2.4, 3.8), cf * CFrame.new(0, 25.7, 0), {
		Name = "GateHeaderPanel",
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.StuccoLight,
	})
	local plaque = makePart("Part", Vector3.new(8.5, 2.2, 0.5), cf * CFrame.new(0, 24.4, 2.5), {
		Name = "GateEmblemPlaque",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	local upperBeam = makePart("Part", Vector3.new(43, 2.5, 5.4), cf * CFrame.new(0, 27.6, 0), {
		Name = "GateUpperBeam",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	markDecorative(midHeader, true)
	markDecorative(plaque, false)
	table.insert(parts, lowerBeam)
	table.insert(parts, midHeader)
	table.insert(parts, plaque)
	table.insert(parts, upperBeam)

	-- Canecillos (vigas bajo el alero)
	for rx = -18, 18, 6 do
		local rafter = makePart("Part", Vector3.new(0.75, 0.85, 8.2), cf * CFrame.new(rx, 28.5, 0), {
			Name = "GateRafter",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		markDecorative(rafter, false)
		table.insert(parts, rafter)
	end

	-- Techo tradicional verde en 2 niveles con cumbrera y remates curvos
	local roofLowF = makePart("Part", Vector3.new(49, 1.2, 9.6), cf * CFrame.new(0, 30.2, 3.8) * CFrame.Angles(math.rad(22), 0, 0), {
		Name = "GateRoofLowerFront",
		Material = Enum.Material.Slate,
		Color = Palette.GreenTile,
	})
	local roofLowB = makePart("Part", Vector3.new(49, 1.2, 9.6), cf * CFrame.new(0, 30.2, -3.8) * CFrame.Angles(math.rad(-22), 0, 0), {
		Name = "GateRoofLowerBack",
		Material = Enum.Material.Slate,
		Color = Palette.GreenTile,
	})
	local roofTopF = makePart("Part", Vector3.new(42, 1.1, 6.2), cf * CFrame.new(0, 33.4, 2.2) * CFrame.Angles(math.rad(24), 0, 0), {
		Name = "GateRoofUpperFront",
		Material = Enum.Material.Slate,
		Color = Palette.GreenTileDark,
	})
	local roofTopB = makePart("Part", Vector3.new(42, 1.1, 6.2), cf * CFrame.new(0, 33.4, -2.2) * CFrame.Angles(math.rad(-24), 0, 0), {
		Name = "GateRoofUpperBack",
		Material = Enum.Material.Slate,
		Color = Palette.GreenTileDark,
	})
	local roofRidge = makePart("Part", Vector3.new(44, 1.9, 2.1), cf * CFrame.new(0, 35.0, 0), {
		Name = "GateRoofRidge",
		Material = Enum.Material.Slate,
		Color = Palette.GreenTileDark,
	})
	markDecorative(roofLowF, true)
	markDecorative(roofLowB, true)
	markDecorative(roofTopF, true)
	markDecorative(roofTopB, true)
	markDecorative(roofRidge, true)
	table.insert(parts, roofLowF)
	table.insert(parts, roofLowB)
	table.insert(parts, roofTopF)
	table.insert(parts, roofTopB)
	table.insert(parts, roofRidge)

	-- Remates elevados en los extremos de la cumbrera y puntas del alero
	for _, side in ipairs({ -1, 1 }) do
		local finial = makePart("Part", Vector3.new(2.2, 2.8, 2.3), cf * CFrame.new(side * 22.5, 36.1, 0) * CFrame.Angles(0, 0, math.rad(-side * 12)), {
			Name = "RidgeFinial",
			Material = Enum.Material.Slate,
			Color = Palette.GreenTile,
		})
		local eaveTip = makePart("Part", Vector3.new(3.6, 1.2, 15.2), cf * CFrame.new(side * 25.4, 29.8, 0) * CFrame.Angles(0, 0, math.rad(side * 16)), {
			Name = "EaveTip",
			Material = Enum.Material.Slate,
			Color = Palette.GreenTileDark,
		})
		markDecorative(finial, false)
		markDecorative(eaveTip, false)
		table.insert(parts, finial)
		table.insert(parts, eaveTip)
	end

	-- Dos hojas de portón de 11x22x1.2 abiertas ~84° dejando libre [-12,12]
	local doorSpecs = {
		{ HingeX = -14.2, Yaw = 84, Dir = 1 },
		{ HingeX = 14.2, Yaw = -84, Dir = -1 },
	}
	for idx, ds in ipairs(doorSpecs) do
		local doorCenterCf = cf * CFrame.new(ds.HingeX, 11, -0.5) * CFrame.Angles(0, math.rad(ds.Yaw), 0) * CFrame.new(ds.Dir * 5.5, 0, 0)
		local leaf = makePart("Part", Vector3.new(11, 22, 1.15), doorCenterCf, {
			Name = "GateDoor_" .. tostring(idx),
			Material = Enum.Material.WoodPlanks,
			Color = Palette.Wood,
		})
		table.insert(parts, leaf)

		-- Travesaños horizontales y herrajes en cada hoja
		for _, barY in ipairs({ -7.5, 0, 7.5 }) do
			local bar = makePart("Part", Vector3.new(11.1, 1.1, 1.45), doorCenterCf * CFrame.new(0, barY, 0), {
				Name = "DoorBar",
				Material = Enum.Material.Wood,
				Color = Palette.WoodDeep,
			})
			markDecorative(bar, false)
			table.insert(parts, bar)
		end
	end

	-- Murallas laterales en 3 bandas compartidas con la puerta 3D
	appendGateCompoundWalls(cf, wallLength, parts)

	return finalizeModel("KonohaGate", parts, cf)
end

-- Torre del Hokage dañada con emblema 火 (Fondo 3 esquina izq-fondo)
-- Torre monumental del Hokage con emblema 火, zócalo de piedra, pórtico y brecha de batalla (Fondo 3)
function NarutoProps.HokageTower(cf: CFrame): Model
	local parts: { Instance } = {}
	local towerMesh = cloneLandmarkMesh("HokageTowerMesh", cf, 46, 58)
	if towerMesh then
		local col = makePart("Part", Vector3.new(36, 50, 50), cf * CFrame.new(0, 18, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "HokageTowerCollider",
			Shape = Enum.PartType.Cylinder,
			Transparency = 1,
			CastShadow = false,
		})
		table.insert(parts, towerMesh)
		table.insert(parts, col)
		return finalizeModel("HokageTower", parts, cf)
	end

	-- Zócalo escalonado de piedra
	local plinthBottom = makePart("Part", Vector3.new(2.4, 58, 58), cf * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "TowerPlinthBottom",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneShadow,
	})
	local plinthTop = makePart("Part", Vector3.new(1.8, 54.5, 54.5), cf * CFrame.new(0, 3.0, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "TowerPlinthTop",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneMid,
	})
	table.insert(parts, plinthBottom)
	table.insert(parts, plinthTop)

	local mainCylinder = makePart("Part", Vector3.new(24, 52, 52), cf * CFrame.new(0, 15, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "MainTowerDrum",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Concrete,
		Color = Palette.HokageRed,
	})
	table.insert(parts, mainCylinder)

	-- Nervaduras verticales y bahías de ventanas alrededor del cuerpo principal
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local rib = makePart(
			"Part",
			Vector3.new(1.4, 22, 1.6),
			cf * CFrame.new(math.cos(ang) * 26.2, 15.0, math.sin(ang) * 26.2) * CFrame.Angles(0, -ang, 0),
			{
				Name = "TowerRib_" .. tostring(i),
				Material = Enum.Material.Concrete,
				Color = Palette.RoofRed,
			}
		)
		local win = makePart(
			"Part",
			Vector3.new(0.8, 3.4, 4.2),
			cf * CFrame.new(math.cos(ang + 0.38) * 26.1, 17.0, math.sin(ang + 0.38) * 26.1) * CFrame.Angles(0, -(ang + 0.38), 0),
			{
				Name = "TowerWindow_" .. tostring(i),
				Material = Enum.Material.Glass,
				Color = Palette.WindowGlass,
			}
		)
		markDecorative(rib, false)
		markDecorative(win, false)
		table.insert(parts, rib)
		table.insert(parts, win)
	end

	local lowerRim = makePart("Part", Vector3.new(2.2, 56, 56), cf * CFrame.new(0, 11.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "LowerGoldRim",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.RoofOrange,
	})
	local eaveTrim = makePart("Part", Vector3.new(1.0, 56.8, 56.8), cf * CFrame.new(0, 23.0, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DarkEaveTrim",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	local upperRim = makePart("Part", Vector3.new(2.4, 54, 54), cf * CFrame.new(0, 24.4, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "UpperGoldRim",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.RoofOrange,
	})
	markDecorative(lowerRim, true)
	markDecorative(eaveTrim, false)
	markDecorative(upperRim, true)
	table.insert(parts, lowerRim)
	table.insert(parts, eaveTrim)
	table.insert(parts, upperRim)

	local topDrum = makePart("Part", Vector3.new(14, 36, 36), cf * CFrame.new(0, 31.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "TopDrum",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Concrete,
		Color = Palette.HokageRed,
	})
	table.insert(parts, topDrum)

	-- Collar superior y 10 aletas en la corona de la torre
	local crownCollar = makePart("Part", Vector3.new(2.0, 37.5, 37.5), cf * CFrame.new(0, 38.6, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CrownCollar",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Concrete,
		Color = Palette.StoneBright,
	})
	markDecorative(crownCollar, false)
	table.insert(parts, crownCollar)

	for i = 1, 10 do
		local ang = (i - 1) * (math.pi * 2 / 10)
		local spike = makePart(
			"Part",
			Vector3.new(2.2, 7.6, 2.2),
			cf * CFrame.new(math.cos(ang) * 16.5, 41.2, math.sin(ang) * 16.5),
			{
				Name = "CrownSpike_" .. tostring(i),
				Material = Enum.Material.Concrete,
				Color = Palette.StoneBright,
			}
		)
		markDecorative(spike, true)
		table.insert(parts, spike)
	end

	-- Aro rojo exterior y disco blanco con kanji 火 mirando al centro de la plaza
	local emblemRim = makePart(
		"Part",
		Vector3.new(1.0, 12.2, 12.2),
		cf * CFrame.new(17.5, 32.0, 4.0) * CFrame.Angles(0, math.rad(-18), 0),
		{
			Name = "FireEmblemRim",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.RoofRed,
		}
	)
	local emblemBase = makePart(
		"Part",
		Vector3.new(1.3, 10.2, 10.2),
		cf * CFrame.new(17.8, 32.0, 4.1) * CFrame.Angles(0, math.rad(-18), 0),
		{
			Name = "FireEmblem",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(245, 240, 230),
		}
	)
	markDecorative(emblemRim, false)
	markDecorative(emblemBase, false)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Right
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = emblemBase

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "火"
	lbl.TextColor3 = Color3.fromRGB(190, 40, 35)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Parent = gui
	table.insert(parts, emblemRim)
	table.insert(parts, emblemBase)

	-- Pórtico frontal a dos aguas con columnas y escalones de piedra
	local porch = makePart("Part", Vector3.new(11, 8.5, 11), cf * CFrame.new(24, 5.2, 6), {
		Name = "Porch",
		Material = Enum.Material.Concrete,
		Color = Palette.StuccoLight,
	})
	local porchRoof = makePart("Part", Vector3.new(13, 2.2, 13.5), cf * CFrame.new(24.5, 10.4, 6), {
		Name = "PorchRoof",
		Material = Enum.Material.Slate,
		Color = Palette.RoofOrange,
	})
	local porchStep = makePart("Part", Vector3.new(5, 1.4, 9), cf * CFrame.new(29.8, 0.7, 6), {
		Name = "PorchStep",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneMid,
	})
	table.insert(parts, porch)
	table.insert(parts, porchRoof)
	table.insert(parts, porchStep)

	for _, colZ in ipairs({ 1.5, 10.5 }) do
		local pCol = makePart("Part", Vector3.new(1.5, 8.5, 1.5), cf * CFrame.new(29.2, 5.2, colZ), {
			Name = "PorchColumn",
			Material = Enum.Material.Concrete,
			Color = Palette.HokageRed,
		})
		markDecorative(pCol, false)
		table.insert(parts, pCol)
	end

	-- Brecha dramática de impacto en el cuerpo de la torre y escombros en la base
	local breachHollow = makePart("Part", Vector3.new(2.8, 13.5, 6.2), cf * CFrame.new(25.0, 15.5, -6.5) * CFrame.Angles(math.rad(14), 0, 0), {
		Name = "TowerCrack",
		Material = Enum.Material.Rock,
		Color = Palette.CrackDark,
	})
	markDecorative(breachHollow, false)
	table.insert(parts, breachHollow)

	for i = 1, 3 do
		local chunk = makePart(
			"Part",
			Vector3.new(3.2, 2.0, 2.6),
			cf * CFrame.new(27.0 + i * 1.2, 1.0, -9.5 + i * 2.5) * CFrame.Angles(0, math.rad(i * 38), math.rad(10)),
			{
				Name = "TowerBreachDebris_" .. tostring(i),
				Material = Enum.Material.Concrete,
				Color = Palette.StoneShadow,
			}
		)
		markDecorative(chunk, false)
		table.insert(parts, chunk)
	end

	return finalizeModel("HokageTower", parts, cf)
end

-- Círculo empedrado concéntrico (Fondos 2 y 3)
-- Círculo empedrado concéntrico con juntas radiales de piedra Konoha (Fondos 2 y 3)
function NarutoProps.StonePlazaCircle(cf: CFrame, radius: number): Model
	local parts: { Instance } = {}

	local rings = {
		{ Radius = radius, Height = 0.28, Color = Palette.CobbleDark },
		{ Radius = radius * 0.92, Height = 0.34, Color = Palette.CobbleLight },
		{ Radius = radius * 0.62, Height = 0.40, Color = Palette.StoneMid },
		{ Radius = radius * 0.34, Height = 0.46, Color = Palette.StoneBright },
	}
	for i, ring in ipairs(rings) do
		local d = ring.Radius * 2
		local disc = makePart("Part", Vector3.new(ring.Height, d, d), cf * CFrame.new(0, ring.Height * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "PlazaRing_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Cobblestone,
			Color = ring.Color,
		})
		markDecorative(disc, false)
		table.insert(parts, disc)
	end

	-- Radios decorativos para lectura artesanal sin z-fighting (y=0.49 sobre y=0.46)
	for i = 1, 4 do
		local spoke = makePart(
			"Part",
			Vector3.new(radius * 1.88, 0.06, 0.42),
			cf * CFrame.new(0, 0.49, 0) * CFrame.Angles(0, math.rad((i - 1) * 45), 0),
			{
				Name = "PlazaSpoke_" .. tostring(i),
				Material = Enum.Material.Slate,
				Color = Palette.StoneJoint,
			}
		)
		markDecorative(spoke, false)
		table.insert(parts, spoke)
	end

	return finalizeModel("StonePlazaCircle", parts, cf)
end

-- Tanque metálico oxidado volcado con aros remachados y cuna reforzada (Fondos 2 y 3)
function NarutoProps.RustedTank(cf: CFrame): Model
	local parts: { Instance } = {}
	local cylinder = makePart("Part", Vector3.new(12, 6, 6), cf * CFrame.new(0, 3.0, 0) * CFrame.Angles(0, math.rad(15), math.rad(4)), {
		Name = "TankBody",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.CorrodedMetal,
		Color = Palette.RustedMetal,
	})
	table.insert(parts, cylinder)

	-- Aros de hierro, tapas y escotilla superior
	for _, bx in ipairs({ -3.6, 0, 3.6 }) do
		local band = makePart("Part", Vector3.new(0.45, 6.25, 6.25), cf * CFrame.Angles(0, math.rad(15), math.rad(4)) * CFrame.new(bx, 3.0, 0), {
			Name = "TankBand",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Color = Palette.BlackSteel,
		})
		markDecorative(band, false)
		table.insert(parts, band)
	end

	local hatch = makePart("Part", Vector3.new(0.55, 2.2, 2.2), cf * CFrame.new(-1.0, 6.1, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "TankHatch",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		Color = Palette.BlackSteel,
	})
	markDecorative(hatch, false)
	table.insert(parts, hatch)

	local frame1 = makePart("Part", Vector3.new(7.4, 1.0, 6.8), cf * CFrame.new(-3, 0.5, 0) * CFrame.Angles(0, math.rad(15), 0), {
		Name = "WoodCradle",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	local brace = makePart("Part", Vector3.new(6.8, 1.6, 0.7), cf * CFrame.new(-3.2, 1.4, 3.0) * CFrame.Angles(0, math.rad(15), math.rad(12)), {
		Name = "CradleBrace",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	local pipe = makePart("Part", Vector3.new(5.5, 1.2, 1.2), cf * CFrame.new(5.5, 2.5, 1.8) * CFrame.Angles(0, math.rad(-25), 0), {
		Name = "BrokenPipe",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.CorrodedMetal,
		Color = Palette.RustedMetal,
	})
	local pipeDebris = makePart("Part", Vector3.new(3.2, 1.0, 1.0), cf * CFrame.new(6.8, 0.5, -1.6) * CFrame.Angles(0, math.rad(38), 0), {
		Name = "BrokenPipeDebris",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.CorrodedMetal,
		Color = Palette.BlackSteel,
	})
	markDecorative(brace, false)
	markDecorative(pipe, false)
	markDecorative(pipeDebris, false)
	table.insert(parts, frame1)
	table.insert(parts, brace)
	table.insert(parts, pipe)
	table.insert(parts, pipeDebris)

	return finalizeModel("RustedTank", parts, cf)
end

-- Puesto de mercado de la aldea con cortinas noren y mercancía (Fondo 2)
function NarutoProps.MarketStall(cf: CFrame): Model
	local parts: { Instance } = {}
	local counter = makePart("Part", Vector3.new(9, 2.8, 3.6), cf * CFrame.new(0, 1.4, 0), {
		Name = "Counter",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.Wood,
	})
	local backShelf = makePart("Part", Vector3.new(8.6, 0.4, 1.2), cf * CFrame.new(0, 4.2, -1.2), {
		Name = "BackShelf",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	markDecorative(backShelf, false)
	table.insert(parts, counter)
	table.insert(parts, backShelf)

	for _, sx in ipairs({ -4.0, 4.0 }) do
		for _, sz in ipairs({ -1.5, 1.5 }) do
			local post = makePart("Part", Vector3.new(0.6, 7.0, 0.6), cf * CFrame.new(sx, 3.5, sz), {
				Name = "StallPost",
				Material = Enum.Material.Wood,
				Color = Palette.WoodDark,
			})
			markDecorative(post, true)
			table.insert(parts, post)
		end
	end

	-- Toldo rayado rojo y blanco
	for i = 1, 5 do
		local stripeX = -3.8 + (i - 1) * 1.9
		local stripe = makePart("Part", Vector3.new(1.85, 0.5, 5.2), cf * CFrame.new(stripeX, 7.2, 0.3) * CFrame.Angles(math.rad(14), 0, 0), {
			Name = "AwningStripe_" .. tostring(i),
			Material = Enum.Material.Fabric,
			Color = (i % 2 == 1) and Palette.RoofRed or Color3.fromRGB(240, 235, 225),
		})
		markDecorative(stripe, true)
		table.insert(parts, stripe)
	end

	-- 3 cortinas noren colgantes al frente + cajas sobre el mostrador
	for i = 1, 3 do
		local noren = makePart("Part", Vector3.new(2.2, 1.4, 0.2), cf * CFrame.new((i - 2) * 2.6, 5.9, 2.2), {
			Name = "NorenCurtain_" .. tostring(i),
			Material = Enum.Material.Fabric,
			Color = (i == 2) and Palette.StuccoLight or Palette.RoofRed,
		})
		markDecorative(noren, false)
		table.insert(parts, noren)
	end

	local goodsBox = makePart("Part", Vector3.new(1.4, 1.1, 1.2), cf * CFrame.new(-2.4, 3.35, 0.2) * CFrame.Angles(0, math.rad(12), 0), {
		Name = "CounterCrate",
		Material = Enum.Material.Wood,
		Color = Palette.WoodLight,
	})
	local goodsJar = makePart("Part", Vector3.new(1.3, 1.1, 1.1), cf * CFrame.new(2.5, 3.45, -0.1) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CounterJar",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.WoodPlanks,
		Color = Palette.WoodDeep,
	})
	markDecorative(goodsBox, false)
	markDecorative(goodsJar, false)
	table.insert(parts, goodsBox)
	table.insert(parts, goodsJar)

	return finalizeModel("MarketStall", parts, cf)
end

-- Fogata estilizada con brasa Neon, chispas y humo ParticleEmitter (Fondos 2 y 3)
function NarutoProps.Campfire(cf: CFrame): Model
	local parts: { Instance } = {}
	for i = 1, 6 do
		local ang = (i - 1) * (math.pi * 2 / 6)
		local stone = makePart("Part", Vector3.new(1.0, 0.7, 0.9), cf * CFrame.new(math.cos(ang) * 1.6, 0.35, math.sin(ang) * 1.6), {
			Name = "RingStone_" .. tostring(i),
			Material = Enum.Material.Rock,
			Color = Palette.RockDark,
		})
		markDecorative(stone, false)
		table.insert(parts, stone)
	end

	for i = 1, 3 do
		local log = makePart(
			"Part",
			Vector3.new(2.8, 0.6, 0.6),
			cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.rad(i * 60), math.rad(15)),
			{
				Name = "FireLog_" .. tostring(i),
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Wood,
				Color = Palette.WoodDark,
			}
		)
		markDecorative(log, false)
		table.insert(parts, log)
	end

	local core = makePart("Part", Vector3.new(1.3, 0.55, 1.3), cf * CFrame.new(0, 0.55, 0), {
		Name = "FlameCore",
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 130, 45),
	})
	markDecorative(core, false)

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "CampfireEmbers"
	embers.Texture = "rbxasset://textures/particles/fire_sparks_main.dds"
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 224, 120), Color3.fromRGB(255, 118, 42))
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.5, 0.75),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.3),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	embers.Lifetime = NumberRange.new(0.9, 1.7)
	embers.Rate = 6
	embers.Speed = NumberRange.new(2.4, 4.5)
	embers.SpreadAngle = Vector2.new(22, 22)
	embers.LightEmission = 0.9
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Parent = core

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "CampfireSmoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(215, 200, 185), Color3.fromRGB(165, 158, 152))
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.5, 2.0),
		NumberSequenceKeypoint.new(1, 3.2),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.3, 0.68),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	smoke.Lifetime = NumberRange.new(2.8, 4.2)
	smoke.Rate = 2.5
	smoke.Speed = NumberRange.new(1.5, 2.4)
	smoke.SpreadAngle = Vector2.new(14, 14)
	smoke.RotSpeed = NumberRange.new(-25, 25)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = core

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 155, 65)
	light.Brightness = 1.6
	light.Range = 16
	light.Shadows = false
	light.Parent = core
	table.insert(parts, core)

	return finalizeModel("Campfire", parts, cf)
end

-- Grietas radiales en el suelo (Fondos 2, 3 y 5)
function NarutoProps.GroundCracks(cf: CFrame, radius: number, rng: Random?): Model
	local r = rng or Random.new(NarutoLayout.SEED + 33)
	local parts: { Instance } = {}
	local rays = 6
	for i = 1, rays do
		local ang = (i - 1) * (math.pi * 2 / rays) + r:NextNumber(-0.2, 0.2)
		local len = radius * r:NextNumber(0.65, 1.0)
		local w = r:NextNumber(0.7, 1.5)
		local crack = makePart(
			"Part",
			Vector3.new(len, 0.24, w),
			cf * CFrame.Angles(0, ang, 0) * CFrame.new(len * 0.52, 0.14, 0),
			{
				Name = "CrackRay_" .. tostring(i),
				Material = Enum.Material.Slate,
				Color = Palette.CrackDark,
			}
		)
		markDecorative(crack, false)
		table.insert(parts, crack)
	end
	return finalizeModel("GroundCracks", parts, cf)
end

-- Huella gigante de garra en la plaza (Fondo 3)
function NarutoProps.PawPrint(cf: CFrame): Model
	local parts: { Instance } = {}
	local pad = makePart("Part", Vector3.new(0.24, 5.2, 4.4), cf * CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PawPad",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.CrackDark,
	})
	markDecorative(pad, false)
	table.insert(parts, pad)

	local toes = {
		Vector3.new(-2.4, 0.14, -3.0),
		Vector3.new(-0.8, 0.14, -3.8),
		Vector3.new(0.9, 0.14, -3.8),
		Vector3.new(2.4, 0.14, -2.9),
	}
	for i, off in ipairs(toes) do
		local toe = makePart("Part", Vector3.new(0.24, 1.9, 1.9), cf * CFrame.new(off) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "PawToe_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Slate,
			Color = Palette.CrackDark,
		})
		markDecorative(toe, false)
		table.insert(parts, toe)
	end

	return finalizeModel("PawPrint", parts, cf)
end

-- Techo rojo colapsado sobre vigas rotas (Fondos 3 y 4)
-- Secciones de techo, edificio y casa en ruinas con vigas y escombros (Fondos 2–5)
function NarutoProps.CollapsedRoof(cf: CFrame): Model
	local parts: { Instance } = {}
	local slab1 = makePart("Part", Vector3.new(15, 1.0, 10), cf * CFrame.new(0, 1.8, 0) * CFrame.Angles(math.rad(14), math.rad(8), math.rad(-10)), {
		Name = "CollapsedTileSlab",
		Material = Enum.Material.Slate,
		Color = Palette.RoofRed,
	})
	local ridgeBeam = makePart("Part", Vector3.new(15.6, 0.85, 0.9), cf * CFrame.new(0, 2.5, -0.5) * CFrame.Angles(math.rad(14), math.rad(8), math.rad(-10)), {
		Name = "CollapsedRidge",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	markDecorative(ridgeBeam, false)
	table.insert(parts, slab1)
	table.insert(parts, ridgeBeam)

	for i = 1, 4 do
		local beam = makePart("Part", Vector3.new(13.5, 0.8, 0.85), cf * CFrame.new((i - 2.5) * 1.4, 0.7, (i - 2.5) * 2.4) * CFrame.Angles(0, math.rad(14 * i), math.rad(5)), {
			Name = "RoofBeam_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = (i % 2 == 0) and Palette.WoodDark or Palette.Wood,
		})
		markDecorative(beam, false)
		table.insert(parts, beam)
	end

	return finalizeModel("CollapsedRoof", parts, cf)
end

function NarutoProps.CollapsedBuildingCorner(cf: CFrame): Model
	local parts: { Instance } = {}
	local block = makePart("Part", Vector3.new(14, 8, 12), cf * CFrame.new(2, 4, 0), {
		Name = "SurvivingCorner",
		Material = Enum.Material.Concrete,
		Color = Palette.StuccoShade,
	})
	local trim = makePart("Part", Vector3.new(14.4, 0.9, 12.4), cf * CFrame.new(2, 8.2, 0), {
		Name = "CornerRoofLedge",
		Material = Enum.Material.Concrete,
		Color = Palette.StoneMid,
	})
	local ramp = makePart("Part", Vector3.new(12, 2.4, 9), cf * CFrame.new(-4.5, 2.5, 0) * CFrame.Angles(0, 0, math.rad(28)), {
		Name = "CollapsedWallSlope",
		Material = Enum.Material.Brick,
		Color = Palette.Brick,
	})
	markDecorative(trim, false)
	table.insert(parts, block)
	table.insert(parts, trim)
	table.insert(parts, ramp)

	for i = 1, 3 do
		local stone = makePart("Part", Vector3.new(2.4, 1.3, 2.0), cf * CFrame.new(-7.5 + i * 1.6, 0.65, -3 + i * 2.8) * CFrame.Angles(0, math.rad(i * 25), 0), {
			Name = "CornerDebris_" .. tostring(i),
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneShadow,
		})
		markDecorative(stone, false)
		table.insert(parts, stone)
	end
	return finalizeModel("CollapsedBuildingCorner", parts, cf)
end

function NarutoProps.RuinedHouse(cf: CFrame): Model
	local parts: { Instance } = {}
	local base = makePart("Part", Vector3.new(15, 1.2, 12), cf * CFrame.new(0, 0.6, 0), {
		Name = "RuinedPlinth",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneMid,
	})
	local w1 = makePart("Part", Vector3.new(14, 7.5, 1.8), cf * CFrame.new(0, 4.2, -5.5), {
		Name = "BackRuinedWall",
		Material = Enum.Material.Concrete,
		Color = Palette.StuccoShade,
	})
	local w2 = makePart("Part", Vector3.new(1.8, 6.0, 11), cf * CFrame.new(-6.1, 3.5, 0), {
		Name = "LeftRuinedWall",
		Material = Enum.Material.Concrete,
		Color = Palette.StuccoLight,
	})
	local winFrame = makePart("Part", Vector3.new(2.6, 2.8, 2.0), cf * CFrame.new(1.2, 4.6, -5.5), {
		Name = "BrokenWindowFrame",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDeep,
	})
	local roofPiece = makePart("Part", Vector3.new(9, 0.9, 7), cf * CFrame.new(1.5, 1.9, 1.5) * CFrame.Angles(math.rad(-18), math.rad(14), math.rad(12)), {
		Name = "RuinedRoofPatch",
		Material = Enum.Material.Slate,
		Color = Palette.RoofRed,
	})
	markDecorative(winFrame, false)
	markDecorative(roofPiece, true)
	table.insert(parts, base)
	table.insert(parts, w1)
	table.insert(parts, w2)
	table.insert(parts, winFrame)
	table.insert(parts, roofPiece)

	for i = 1, 3 do
		local debris = makePart("Part", Vector3.new(2.2, 1.1, 1.8), cf * CFrame.new(-3 + i * 3.0, 0.55, 3.5 - i * 1.4) * CFrame.Angles(0, math.rad(i * 41), 0), {
			Name = "RuinedDebris_" .. tostring(i),
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneShadow,
		})
		markDecorative(debris, false)
		table.insert(parts, debris)
	end
	return finalizeModel("RuinedHouse", parts, cf)
end

-- Columna clásica partida (Fondo 3)
function NarutoProps.BrokenColumn(cf: CFrame): Model
	local parts: { Instance } = {}
	local stump = makePart("Part", Vector3.new(4.5, 2.4, 2.4), cf * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "ColumnStump",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Marble,
		Color = Palette.LightStone,
	})
	local fallen = makePart("Part", Vector3.new(5.5, 2.2, 2.2), cf * CFrame.new(3.8, 1.1, 1.4) * CFrame.Angles(0, math.rad(28), 0), {
		Name = "ColumnShaft",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Marble,
		Color = Palette.LightStone,
	})
	table.insert(parts, stump)
	table.insert(parts, fallen)
	return finalizeModel("BrokenColumn", parts, cf)
end

-- Arco de piedra al fondo de la Plaza del Hokage (Fondo 3 salida hacia puente)
-- Arco de piedra con zócalos escalonados, clave central y remates dañados (Fondo 3)
function NarutoProps.StoneArch(cf: CFrame, broken: boolean?): Model
	local parts: { Instance } = {}
	for _, sx in ipairs({ -5.5, 5.5 }) do
		local plinth = makePart("Part", Vector3.new(4.2, 2.0, 4.2), cf * CFrame.new(sx, 1.0, 0), {
			Name = "ArchPlinth",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneShadow,
		})
		local pillar = makePart("Part", Vector3.new(3.2, 11.5, 3.2), cf * CFrame.new(sx, 7.75, 0), {
			Name = "ArchPillar",
			Material = Enum.Material.Concrete,
			Color = Palette.StoneMid,
		})
		local capBand = makePart("Part", Vector3.new(3.7, 1.1, 3.7), cf * CFrame.new(sx, 12.6, 0), {
			Name = "ArchCapital",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneBright,
		})
		markDecorative(capBand, false)
		table.insert(parts, plinth)
		table.insert(parts, pillar)
		table.insert(parts, capBand)
	end

	local lintel = makePart("Part", Vector3.new(15.2, 2.6, 3.6), cf * CFrame.new(0, 14.3, 0), {
		Name = "ArchLintel",
		Material = Enum.Material.Concrete,
		Color = Palette.LintelStone,
	})
	local keystone = makePart("Part", Vector3.new(2.6, 3.2, 4.0), cf * CFrame.new(0, 14.6, 0), {
		Name = "ArchKeystone",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneBright,
	})
	markDecorative(keystone, false)
	table.insert(parts, lintel)
	table.insert(parts, keystone)

	if broken then
		local cap = makePart("Part", Vector3.new(7, 2.4, 3.4), cf * CFrame.new(-3.2, 16.5, 0) * CFrame.Angles(0, 0, math.rad(8)), {
			Name = "ArchBrokenCap",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneMid,
		})
		local fallen = makePart("Part", Vector3.new(2.8, 1.5, 2.4), cf * CFrame.new(8.2, 0.75, 1.6) * CFrame.Angles(0, math.rad(28), 0), {
			Name = "ArchFallenBlock",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneShadow,
		})
		markDecorative(cap, true)
		markDecorative(fallen, false)
		table.insert(parts, cap)
		table.insert(parts, fallen)
	end
	return finalizeModel("StoneArch", parts, cf)
end

-- Escalinata de piedra transitable hacia arriba en -Z local
function NarutoProps.StoneStairs(cf: CFrame, width: number, height: number, steps: number?): Model
	local count = math.max(3, steps or 8)
	local stepH = height / count
	local stepD = (height * 1.4) / count
	local parts: { Instance } = {}

	for i = 1, count do
		local h = stepH * i
		local z = (count * 0.5 - i + 0.5) * stepD
		local step = makePart("Part", Vector3.new(width, h, stepD + 0.2), cf * CFrame.new(0, h * 0.5, z), {
			Name = "Step_" .. tostring(i),
			Material = Enum.Material.Cobblestone,
			Color = Palette.LightStone,
		})
		table.insert(parts, step)
	end

	-- Pretiles laterales decorativos
	local totalDepth = count * stepD
	for _, sx in ipairs({ -width * 0.5 - 0.6, width * 0.5 + 0.6 }) do
		local curb = makePart("Part", Vector3.new(1.2, height * 0.55, totalDepth), cf * CFrame.new(sx, height * 0.28, 0), {
			Name = "StairCurb",
			Material = Enum.Material.Concrete,
			Color = Palette.CobbleDark,
		})
		table.insert(parts, curb)
	end

	return finalizeModel("StoneStairs", parts, cf)
end

-- Plataforma elevada de piedra con borde claro
function NarutoProps.RaisedPlatform(cf: CFrame, size: Vector3): Model
	local parts: { Instance } = {}
	local block = makePart("Part", size, cf * CFrame.new(0, size.Y * 0.5, 0), {
		Name = "PlatformBody",
		Material = Enum.Material.Concrete,
		Color = Palette.LightStone,
	})
	local topCap = makePart("Part", Vector3.new(size.X + 0.6, 0.6, size.Z + 0.6), cf * CFrame.new(0, size.Y - 0.25, 0), {
		Name = "PlatformCap",
		Material = Enum.Material.Cobblestone,
		Color = Palette.CobbleLight,
	})
	table.insert(parts, block)
	table.insert(parts, topCap)
	return finalizeModel("RaisedPlatform", parts, cf)
end

-- Esqueleto de edificio de hormigón destruido con varillas (Fondos 4 y 5)
-- Esqueleto de hormigón destruido con haces de varillas y escombros (Fondos 4 y 5)
function NarutoProps.ConcreteSkeleton(cf: CFrame): Model
	local parts: { Instance } = {}
	local cols = { -6, 0, 6 }
	local rows = { -5, 5 }
	for _, cx in ipairs(cols) do
		for _, cz in ipairs(rows) do
			local pillar = makePart("Part", Vector3.new(1.8, 14, 1.8), cf * CFrame.new(cx, 7, cz), {
				Name = "ConcretePillar",
				Material = Enum.Material.Concrete,
				Color = Palette.Concrete,
			})
			table.insert(parts, pillar)

			for rIdx = 1, 2 do
				local rebar = makePart(
					"Part",
					Vector3.new(0.22, 3.4, 0.22),
					cf * CFrame.new(cx + (rIdx - 1.5) * 0.65, 15.2, cz) * CFrame.Angles(math.rad(12 * rIdx), 0, math.rad(-14 + rIdx * 8)),
					{
						Name = "Rebar",
						Material = Enum.Material.Metal,
						Color = Palette.BlackSteel,
					}
				)
				markDecorative(rebar, false)
				table.insert(parts, rebar)
			end
		end
	end

	local slab1 = makePart("Part", Vector3.new(14.5, 1.1, 12.2), cf * CFrame.new(0, 7.2, 0), {
		Name = "MidFloorSlab",
		Material = Enum.Material.Concrete,
		Color = Palette.StoneMid,
	})
	local slab2 = makePart("Part", Vector3.new(10, 1.0, 9), cf * CFrame.new(-2, 13.6, 0) * CFrame.Angles(0, 0, math.rad(-6)), {
		Name = "TopBrokenSlab",
		Material = Enum.Material.Concrete,
		Color = Palette.Concrete,
	})
	table.insert(parts, slab1)
	table.insert(parts, slab2)

	for i = 1, 3 do
		local chunk = makePart("Part", Vector3.new(2.5, 1.2, 2.0), cf * CFrame.new(-4 + i * 3.2, 0.6, 6.8 - i * 1.4) * CFrame.Angles(0, math.rad(i * 35), 0), {
			Name = "ConcreteDebris_" .. tostring(i),
			Material = Enum.Material.Concrete,
			Color = Palette.StoneShadow,
		})
		markDecorative(chunk, false)
		table.insert(parts, chunk)
	end

	return finalizeModel("ConcreteSkeleton", parts, cf)
end

-- Varilla negra de acero de Pain clavada en el terreno (Fondos 4 y 5)
function NarutoProps.SteelRod(cf: CFrame, length: number?, tiltDeg: number?): Model
	local len = length or 24
	local tilt = tiltDeg or 18
	local parts: { Instance } = {}

	local rod = makePart(
		"Part",
		Vector3.new(len, 1.9, 1.9),
		cf * CFrame.Angles(0, 0, math.rad(90 + tilt)) * CFrame.new(len * 0.42, 0, 0),
		{
			Name = "PainSteelRod",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Color = Palette.BlackSteel,
		}
	)
	table.insert(parts, rod)
	return finalizeModel("SteelRod", parts, cf)
end

-- Racimo dramático de varillas negras gigantes emergiendo de rocas rotas (Fondo 5)
function NarutoProps.SteelRodCluster(cf: CFrame, count: number?, rng: Random?): Model
	local n = count or 6
	local r = rng or Random.new(NarutoLayout.SEED + 55)
	local parts: { Instance } = {}

	for i = 1, n do
		local len = r:NextNumber(24, 42)
		local dia = r:NextNumber(1.6, 2.5)
		local yaw = r:NextNumber(-45, 45)
		local tilt = r:NextNumber(14, 34)
		local rodCf = cf * CFrame.Angles(0, math.rad(yaw), math.rad(90 + tilt * (i % 2 == 0 and 1 or -0.6))) * CFrame.new(len * 0.45, 0, 0)
		local rod = makePart("Part", Vector3.new(len, dia, dia), rodCf, {
			Name = "ClusterRod_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Color = Palette.BlackSteel,
		})
		table.insert(parts, rod)
	end

	-- Anillo oscuro central y esquirlas de roca fracturada en múltiples tonos
	local baseCollar = makePart("Part", Vector3.new(0.8, 7.2, 7.2), cf * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "ImpactRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Rock,
		Color = Palette.CrackDark,
	})
	markDecorative(baseCollar, false)
	table.insert(parts, baseCollar)

	local shardColors = { Palette.RockDark, Palette.Rock, Palette.StoneShadow, Palette.DirtShadow }
	for i = 1, 6 do
		local ang = i * (math.pi * 2 / 6)
		local shard = makePart(
			"Part",
			Vector3.new(4.2 + (i % 2), 2.8, 3.6),
			cf * CFrame.new(math.cos(ang) * 3.8, 1.1, math.sin(ang) * 3.8) * CFrame.Angles(math.rad(16), ang, 0),
			{
				Name = "ImpactShard_" .. tostring(i),
				Material = Enum.Material.Rock,
				Color = shardColors[(i % #shardColors) + 1],
			}
		)
		markDecorative(shard, true)
		table.insert(parts, shard)
	end

	return finalizeModel("SteelRodCluster", parts, cf)
end

-- Tuberías metálicas rotas asomando de una zanja (Fondos 3 y 4)
function NarutoProps.BrokenPipes(cf: CFrame): Model
	local parts: { Instance } = {}
	for i = 1, 3 do
		local pipe = makePart("Part", Vector3.new(13, 2.8, 2.8), cf * CFrame.new(0, 1.4, (i - 2) * 3.2) * CFrame.Angles(0, math.rad(8 * (i - 2)), 0), {
			Name = "Pipe_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.CorrodedMetal,
			Color = Palette.RustedMetal,
		})
		table.insert(parts, pipe)
	end
	return finalizeModel("BrokenPipes", parts, cf)
end

-- Franja empedrada decorativa a ras de suelo (Fondos 4 y 5)
-- Franja empedrada con bordillos y losas escalonadas en 3 tonos (Fondos 3–5)
function NarutoProps.StonePavedStrip(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	for _, sz in ipairs({ -3.3, 3.3 }) do
		local curb = makePart("Part", Vector3.new(width + 0.6, 0.32, 0.7), cf * CFrame.new(0, 0.16, sz), {
			Name = "StripCurb",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StoneShadow,
		})
		markDecorative(curb, false)
		table.insert(parts, curb)
	end

	local count = math.max(5, math.floor(width / 4.2))
	local tileW = width / count
	local tones = { Palette.CobbleLight, Palette.CobbleDark, Palette.StoneMid }
	for i = 1, count do
		local x = -width * 0.5 + tileW * (i - 0.5)
		local tile = makePart("Part", Vector3.new(tileW - 0.35, 0.24, 5.4), cf * CFrame.new(x, 0.12, ((i % 2 == 0) and 0.15 or -0.15)), {
			Name = "Flagstone_" .. tostring(i),
			Material = Enum.Material.Cobblestone,
			Color = tones[(i % #tones) + 1],
		})
		markDecorative(tile, false)
		table.insert(parts, tile)
	end

	return finalizeModel("StonePavedStrip", parts, cf)
end

-- Farol tradicional de calle (Pasillos C1 y C2)
function NarutoProps.LampPost(cf: CFrame): Model
	local parts: { Instance } = {}
	local post = makePart("Part", Vector3.new(0.8, 10, 0.8), cf * CFrame.new(0, 5, 0), {
		Name = "Post",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	local lantern = makePart("Part", Vector3.new(1.8, 1.8, 1.8), cf * CFrame.new(0, 10.6, 0), {
		Name = "Lantern",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 220, 145),
	})
	markDecorative(lantern, false)

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 120)
	light.Brightness = 1.2
	light.Range = 18
	light.Shadows = false
	light.Parent = lantern

	table.insert(parts, post)
	table.insert(parts, lantern)
	return finalizeModel("LampPost", parts, cf)
end

-- Poste de servicios estilo Konoha (Pasillo C2)
function NarutoProps.UtilityPole(cf: CFrame): Model
	local parts: { Instance } = {}
	local pole = makePart("Part", Vector3.new(14, 1.1, 1.1), cf * CFrame.new(0, 7, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PoleShaft",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	local crossArm = makePart("Part", Vector3.new(4.5, 0.6, 0.6), cf * CFrame.new(0, 12.5, 0), {
		Name = "CrossArm",
		Material = Enum.Material.Wood,
		Color = Palette.Wood,
	})
	markDecorative(crossArm, true)
	table.insert(parts, pole)
	table.insert(parts, crossArm)
	return finalizeModel("UtilityPole", parts, cf)
end

-- Talud / muro orgánico de contención de terraza en 3 tonos de piedra con hueco opcional para escalinata
function NarutoProps.TerraceRetainingWall(cf: CFrame, length: number, height: number, gapCenterZ: number?, gapWidth: number?, rng: Random?): Model
	local r = rng or Random.new(NarutoLayout.SEED + 71)
	local parts: { Instance } = {}
	local segLen = 8
	local count = math.max(4, math.floor(length / segLen))
	local step = length / count
	local stoneTones = { Palette.StoneBright, Palette.StoneMid, Palette.StoneShadow }
	local halfGap = (gapWidth or 0) * 0.5

	for i = 1, count do
		local cz = -length * 0.5 + step * (i - 0.5)
		local inGap = gapCenterZ ~= nil and halfGap > 0 and math.abs(cz - gapCenterZ) < halfGap
		if not inGap then
			local col = stoneTones[((i - 1) % #stoneTones) + 1]
			local xJitter = r:NextNumber(-0.35, 0.35)
			local hJitter = r:NextNumber(-0.3, 0.45)
			local seg = makePart("Part", Vector3.new(3.4, height + hJitter, step + 0.15), cf * CFrame.new(xJitter, (height + hJitter) * 0.5, cz), {
				Name = "RetainSeg_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = col,
			})
			table.insert(parts, seg)

			-- Moldura superior suave cada 2 segmentos
			if i % 2 == 0 then
				local ledge = makePart("Part", Vector3.new(4.1, 0.8, step + 0.2), cf * CFrame.new(xJitter, height + hJitter - 0.2, cz), {
					Name = "RetainLedge_" .. tostring(i),
					Material = Enum.Material.Rock,
					Color = Palette.StoneBright,
				})
				markDecorative(ledge, false)
				table.insert(parts, ledge)
			end
		end
	end

	return finalizeModel("TerraceRetainingWall", parts, cf)
end

-- Barril de madera con aros metálicos
function NarutoProps.Barrel(cf: CFrame): Model
	local parts: { Instance } = {}
	local body = makePart("Part", Vector3.new(2.8, 2.0, 2.0), cf * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BarrelBody",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.Wood,
	})
	table.insert(parts, body)
	for _, hy in ipairs({ 0.65, 2.15 }) do
		local hoop = makePart("Part", Vector3.new(0.28, 2.12, 2.12), cf * CFrame.new(0, hy, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BarrelHoop",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Color = Palette.BlackSteel,
		})
		markDecorative(hoop, false)
		table.insert(parts, hoop)
	end
	return finalizeModel("Barrel", parts, cf)
end

-- Grupo compacto de cajas y tablones para densidad Meso
function NarutoProps.CrateCluster(cf: CFrame, rng: Random?): Model
	local r = rng or Random.new(NarutoLayout.SEED + 83)
	local parts: { Instance } = {}
	local specs = {
		{ Pos = Vector3.new(0, 1.25, 0), Size = 2.5, Yaw = 12, Col = Palette.WoodLight },
		{ Pos = Vector3.new(2.6, 1.05, 0.7), Size = 2.1, Yaw = -24, Col = Palette.Wood },
		{ Pos = Vector3.new(0.6, 3.3, 0.2), Size = 1.65, Yaw = 35, Col = Palette.WoodLight },
	}
	for i, sp in ipairs(specs) do
		local box = makePart("Part", Vector3.new(sp.Size, sp.Size, sp.Size), cf * CFrame.new(sp.Pos) * CFrame.Angles(0, math.rad(sp.Yaw + r:NextNumber(-8, 8)), 0), {
			Name = "ClusterCrate_" .. tostring(i),
			Material = Enum.Material.WoodPlanks,
			Color = sp.Col,
		})
		table.insert(parts, box)
	end
	local leanPlank = makePart("Part", Vector3.new(0.45, 3.8, 0.9), cf * CFrame.new(-1.8, 1.5, 0.8) * CFrame.Angles(0, math.rad(15), math.rad(28)), {
		Name = "LeaningPlank",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.WoodDark,
	})
	markDecorative(leanPlank, false)
	table.insert(parts, leanPlank)
	return finalizeModel("CrateCluster", parts, cf)
end

-- Losas planas empedradas y tierra pisada para guiar el sendero (sin colisión ni sombra)
function NarutoProps.PathStoneCluster(cf: CFrame, radius: number, count: number?, rng: Random?): Model
	local r = rng or Random.new(NarutoLayout.SEED + 91)
	local n = count or 6
	local parts: { Instance } = {}
	local stoneTones = { Palette.StoneBright, Palette.StoneMid, Palette.CobbleLight }

	for i = 1, n do
		local ang = r:NextNumber(0, math.pi * 2)
		local dist = r:NextNumber(0, radius)
		local sx = r:NextNumber(1.6, 3.1)
		local sz = r:NextNumber(1.4, 2.7)
		local stone = makePart(
			"Part",
			Vector3.new(sx, 0.22, sz),
			cf * CFrame.new(math.cos(ang) * dist, 0.11, math.sin(ang) * dist) * CFrame.Angles(0, math.rad(r:NextNumber(0, 360)), 0),
			{
				Name = "PathStone_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = stoneTones[((i - 1) % #stoneTones) + 1],
			}
		)
		markDecorative(stone, false)
		table.insert(parts, stone)
	end
	return finalizeModel("PathStoneCluster", parts, cf)
end

-- Silueta ligera de casas de Konoha para asomar detrás de la muralla (sin colisión)
function NarutoProps.DistantVillageCluster(cf: CFrame, rng: Random?): Model
	local r = rng or Random.new(NarutoLayout.SEED + 105)
	local parts: { Instance } = {}
	local roofColors = { Palette.RoofRed, Palette.RoofBlue, Palette.RoofOrange }
	local offsets = {
		{ X = -14, Z = 0, W = 18, D = 14, H = 15 },
		{ X = 8, Z = -6, W = 20, D = 14, H = 18 },
		{ X = 26, Z = 4, W = 16, D = 13, H = 13 },
	}
	for i, o in ipairs(offsets) do
		local rc = roofColors[((i - 1 + r:NextInteger(0, 2)) % #roofColors) + 1]
		local body = makePart("Part", Vector3.new(o.W, o.H, o.D), cf * CFrame.new(o.X, o.H * 0.5, o.Z), {
			Name = "VillageBody_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = (i % 2 == 0) and Palette.StuccoShade or Palette.StuccoLight,
		})
		local roof = makePart("Part", Vector3.new(o.W + 2.6, 2.4, o.D + 2.6), cf * CFrame.new(o.X, o.H + 1.1, o.Z), {
			Name = "VillageRoof_" .. tostring(i),
			Material = Enum.Material.Slate,
			Color = rc,
		})
		markDecorative(body, false)
		markDecorative(roof, false)
		table.insert(parts, body)
		table.insert(parts, roof)

		if i == 2 then
			local chimney = makePart("Part", Vector3.new(2.2, 5.5, 2.2), cf * CFrame.new(o.X + 4, o.H + 3.5, o.Z - 2), {
				Name = "VillageChimney",
				Material = Enum.Material.Brick,
				Color = Palette.Brick,
			})
			markDecorative(chimney, false)
			table.insert(parts, chimney)
		end
	end
	return finalizeModel("DistantVillageCluster", parts, cf)
end

-- Crea una columna de humo cálido y suave sobre chimeneas lejanas
function NarutoProps.SmokePlume(cf: CFrame, scale: number?): Model
	local sc = scale or 1.0
	local emitterPart = makePart("Part", Vector3.new(2.2 * sc, 0.6, 2.2 * sc), cf, {
		Name = "SmokeEmitter",
		Transparency = 1,
	})
	markDecorative(emitterPart, false)

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "ChimneySmoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(238, 224, 206), Color3.fromRGB(205, 196, 188))
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.8 * sc),
		NumberSequenceKeypoint.new(0.45, 4.2 * sc),
		NumberSequenceKeypoint.new(1, 6.8 * sc),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.92),
		NumberSequenceKeypoint.new(0.25, 0.62),
		NumberSequenceKeypoint.new(0.8, 0.82),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	smoke.Lifetime = NumberRange.new(5.0, 7.5)
	smoke.Rate = 2.8
	smoke.Speed = NumberRange.new(2.2 * sc, 3.4 * sc)
	smoke.SpreadAngle = Vector2.new(14, 14)
	smoke.RotSpeed = NumberRange.new(-18, 18)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.Drag = 0.5
	smoke.Acceleration = Vector3.new(1.2, 0.6, -0.8)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = emitterPart

	return finalizeModel("SmokePlume", { emitterPart }, cf)
end

-- Crea hojas flotantes y motas doradas de atardecer sobre un volumen de zona
function NarutoProps.DriftingLeaves(cf: CFrame, areaSize: Vector3?): Model
	local size = areaSize or Vector3.new(45, 8, 45)
	local emitterPart = makePart("Part", size, cf, {
		Name = "LeavesVolume",
		Transparency = 1,
	})
	markDecorative(emitterPart, false)

	local leaves = Instance.new("ParticleEmitter")
	leaves.Name = "KonohaLeaves"
	leaves.Texture = "rbxasset://textures/particles/SquareParticle.png"
	leaves.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(118, 152, 74)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(178, 154, 72)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 126, 68)),
	})
	leaves.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.5, 0.42),
		NumberSequenceKeypoint.new(1, 0.28),
	})
	leaves.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.15, 0.15),
		NumberSequenceKeypoint.new(0.85, 0.2),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	leaves.Lifetime = NumberRange.new(5.5, 8.5)
	leaves.Rate = 3.2
	leaves.Speed = NumberRange.new(1.2, 2.6)
	leaves.SpreadAngle = Vector2.new(35, 35)
	leaves.RotSpeed = NumberRange.new(-95, 95)
	leaves.Rotation = NumberRange.new(0, 360)
	leaves.Drag = 0.8
	leaves.Acceleration = Vector3.new(1.6, -1.3, -1.1)
	leaves.EmissionDirection = Enum.NormalId.Bottom
	leaves.Parent = emitterPart

	local motes = Instance.new("ParticleEmitter")
	motes.Name = "SunsetMotes"
	motes.Texture = "rbxasset://textures/particles/fire_sparks_main.dds"
	motes.Color = ColorSequence.new(Color3.fromRGB(255, 226, 154), Color3.fromRGB(255, 188, 102))
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(0.5, 0.30),
		NumberSequenceKeypoint.new(1, 0.12),
	})
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.3, 0.45),
		NumberSequenceKeypoint.new(0.8, 0.55),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	motes.Lifetime = NumberRange.new(4.0, 6.5)
	motes.Rate = 4.0
	motes.Speed = NumberRange.new(0.4, 1.1)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.LightEmission = 0.9
	motes.Drag = 1.2
	motes.Acceleration = Vector3.new(0.5, 0.35, -0.3)
	motes.Parent = emitterPart

	return finalizeModel("DriftingLeaves", { emitterPart }, cf)
end

-- Crea columnas de humo denso para incendios lejanos y bordes del cráter (Fondos 2–5)
function NarutoProps.BattleSmokePlume(cf: CFrame, scale: number?): Model
	local sc = scale or 1.0
	local emitterPart = makePart("Part", Vector3.new(3.2 * sc, 0.8, 3.2 * sc), cf, {
		Name = "BattleSmokeEmitter",
		Transparency = 1,
	})
	markDecorative(emitterPart, false)

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "BattlePlumeSmoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(165, 138, 118)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(132, 126, 122)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(192, 184, 174)),
	})
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.0 * sc),
		NumberSequenceKeypoint.new(0.45, 7.2 * sc),
		NumberSequenceKeypoint.new(1, 11.5 * sc),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.2, 0.56),
		NumberSequenceKeypoint.new(0.75, 0.78),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	smoke.Lifetime = NumberRange.new(6.0, 9.0)
	smoke.Rate = 3.2
	smoke.Speed = NumberRange.new(2.8 * sc, 4.4 * sc)
	smoke.SpreadAngle = Vector2.new(16, 16)
	smoke.RotSpeed = NumberRange.new(-16, 16)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.Drag = 0.4
	smoke.Acceleration = Vector3.new(1.5, 0.8, -1.0)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = emitterPart

	return finalizeModel("BattleSmokePlume", { emitterPart }, cf)
end

-- Crea volumen ambiental de polvo suspendido y ceniza/brasas para zonas Z3–Z5
function NarutoProps.DustAshVolume(cf: CFrame, areaSize: Vector3?, warmAsh: boolean?): Model
	local size = areaSize or Vector3.new(60, 10, 60)
	local emitterPart = makePart("Part", size, cf, {
		Name = "DustAshVolume",
		Transparency = 1,
	})
	markDecorative(emitterPart, false)

	local dust = Instance.new("ParticleEmitter")
	dust.Name = "SuspendedDust"
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(224, 198, 164), Color3.fromRGB(185, 168, 148))
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(0.5, 2.8),
		NumberSequenceKeypoint.new(1, 1.8),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.35, 0.85),
		NumberSequenceKeypoint.new(0.75, 0.9),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	dust.Lifetime = NumberRange.new(5.0, 8.0)
	dust.Rate = 2.0
	dust.Speed = NumberRange.new(0.4, 1.2)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.RotSpeed = NumberRange.new(-15, 15)
	dust.Rotation = NumberRange.new(0, 360)
	dust.Drag = 0.9
	dust.Acceleration = Vector3.new(0.8, 0.15, -0.4)
	dust.Parent = emitterPart

	if warmAsh == true then
		local embers = Instance.new("ParticleEmitter")
		embers.Name = "DriftingEmbers"
		embers.Texture = "rbxasset://textures/particles/fire_sparks_main.dds"
		embers.Color = ColorSequence.new(Color3.fromRGB(255, 196, 112), Color3.fromRGB(255, 118, 62))
		embers.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.5, 0.36),
			NumberSequenceKeypoint.new(1, 0.14),
		})
		embers.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.25, 0.35),
			NumberSequenceKeypoint.new(0.8, 0.5),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		embers.Lifetime = NumberRange.new(4.0, 6.5)
		embers.Rate = 3.0
		embers.Speed = NumberRange.new(0.6, 1.5)
		embers.SpreadAngle = Vector2.new(180, 180)
		embers.LightEmission = 0.85
		embers.Drag = 1.0
		embers.Acceleration = Vector3.new(0.9, 0.45, -0.6)
		embers.Parent = emitterPart
	end

	return finalizeModel("DustAshVolume", { emitterPart }, cf)
end

-- Hito macro de Monte Hokage desde plantilla 3D (devuelve nil en offline/sin plantilla)
function NarutoProps.HokageMountain(cf: CFrame): Model?
	local mtn = cloneLandmarkMesh("HokageMountainMesh", cf, 115, 290)
	if not mtn then
		return nil
	end
	return finalizeModel("HokageMountain", { mtn }, cf)
end

local MESH_VISUAL_FIX: { [string]: { ScaleMult: number, SinkRatio: number } } = {
	["01_rift_portal_arch"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
	["12_ruined_stone_wall_straight"] = { ScaleMult = 3.2, SinkRatio = 0.35 },
	["19_stone_arch_broken"] = { ScaleMult = 3.6, SinkRatio = 0.37 },
	["20_broken_column"] = { ScaleMult = 3.4, SinkRatio = 0.36 },
	["21_stylized_tree"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
	["25_stylized_rock"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["27_rubble_pile"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["35_crater_impact_rock_base"] = { ScaleMult = 3.6, SinkRatio = 0.36 },
	["39_torii_gate"] = { ScaleMult = 4.6, SinkRatio = 0.40 },
	["40_stone_shrine_statue"] = { ScaleMult = 4.2, SinkRatio = 0.38 },
	["41_boss_runic_pedestal"] = { ScaleMult = 3.6, SinkRatio = 0.36 },
	["43_stone_lantern_toro"] = { ScaleMult = 4.5, SinkRatio = 0.39 },
	["44_broken_runic_monolith"] = { ScaleMult = 3.8, SinkRatio = 0.37 },
	["47_stone_brazier"] = { ScaleMult = 3.6, SinkRatio = 0.36 },
	["52_mossy_rock"] = { ScaleMult = 2.8, SinkRatio = 0.34 },
}

-- Clona una plantilla 3D PBR desde ReplicatedStorage.Assets.NarutoPropMeshes con compensación MESH_VISUAL_FIX
function NarutoProps.PropMesh(
	templateName: string,
	targetCf: CFrame,
	targetHeight: number,
	targetMaxWidth: number?,
	collidable: boolean?
): Model?
	if not NarutoLayout.USE_BLENDER_LANDMARKS then
		return nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local propFolder = if assets then assets:FindFirstChild("NarutoPropMeshes") else nil
	local template = if propFolder then propFolder:FindFirstChild(templateName) else nil
	if not template or not template:IsA("Model") then
		return nil
	end

	local fix = MESH_VISUAL_FIX[templateName]
	local visualMult = if fix then fix.ScaleMult else 1
	local sinkRatio = if fix then fix.SinkRatio else 0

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
	local scale = (targetHeight / math.max(1, bbSize.Y)) * visualMult
	if targetMaxWidth then
		local maxHoriz = math.max(bbSize.X, bbSize.Z)
		if (maxHoriz * scale) / visualMult > targetMaxWidth then
			scale = (targetMaxWidth / math.max(1, maxHoriz)) * visualMult
		end
	end
	clone:ScaleTo(scale)

	local newBbCf, newBbSize = clone:GetBoundingBox()
	clone.WorldPivot = CFrame.new(newBbCf.Position - Vector3.new(0, newBbSize.Y * (0.5 - sinkRatio), 0))
	clone:PivotTo(targetCf)
	return clone
end

export type SealGateOptions = {
	OpeningWidth: number?,
	WallLength: number?,
	Style: NarutoLayout.GateStyle?,
	Label: string?,
	SubLabel: string?,
	Locked: boolean?,
	GateRole: ("Entry" | "Exit")?,
	UseMainKonohaGateMesh: boolean?,
}

-- Devuelve la paleta temática de puerta según el tipo de cámara destino estilo Naruto / Hades I
local function getGateTheme(style: NarutoLayout.GateStyle): {
	Pillar: Color3,
	Roof: Color3,
	RoofDark: Color3,
	Door: Color3,
	Accent: Color3,
	Trim: Color3,
	IsTorii: boolean,
	IsBoss: boolean,
	Title: string,
}
	if style == "BossPain" then
		return {
			Pillar = Palette.BlackSteel,
			Roof = Palette.AkatsukiCrimson,
			RoofDark = Palette.ToriiRedDark,
			Door = Color3.fromRGB(48, 36, 44),
			Accent = Palette.RinneganViolet,
			Trim = Palette.AkatsukiCrimson,
			IsTorii = true,
			IsBoss = true,
			Title = "CRÁTER DE PAIN",
		}
	elseif style == "CharonShop" then
		return {
			Pillar = Palette.ToriiRed,
			Roof = Palette.ToriiRedDark,
			RoofDark = Palette.BlackSteel,
			Door = Palette.WoodDeep,
			Accent = Palette.SealGold,
			Trim = Palette.SealGold,
			IsTorii = true,
			IsBoss = false,
			Title = "TIENDA DE CARONTE",
		}
	elseif style == "Sisyphus" then
		return {
			Pillar = Palette.WoodDeep,
			Roof = Palette.RoofOrange,
			RoofDark = Palette.WoodDark,
			Door = Palette.Wood,
			Accent = Color3.fromRGB(255, 178, 72),
			Trim = Palette.SealGold,
			IsTorii = false,
			IsBoss = false,
			Title = "CÁMARA DE SÍSIFO",
		}
	elseif style == "Fountain" then
		return {
			Pillar = Palette.ToriiRed,
			Roof = Palette.GreenTile,
			RoofDark = Palette.GreenTileDark,
			Door = Palette.WoodLight,
			Accent = Palette.FountainCyan,
			Trim = Palette.StoneBright,
			IsTorii = true,
			IsBoss = false,
			Title = "FUENTE DE CURACIÓN",
		}
	elseif style == "MiniBoss" then
		return {
			Pillar = Palette.BlackSteel,
			Roof = Palette.RoofRed,
			RoofDark = Palette.ToriiRedDark,
			Door = Color3.fromRGB(68, 42, 38),
			Accent = Palette.AkatsukiCrimson,
			Trim = Palette.SealGold,
			IsTorii = true,
			IsBoss = false,
			Title = "MINIJEFE",
		}
	end
	return {
		Pillar = Palette.WoodDeep,
		Roof = Palette.GreenTile,
		RoofDark = Palette.GreenTileDark,
		Door = Palette.Wood,
		Accent = Palette.SealOpen,
		Trim = Palette.StoneBright,
		IsTorii = false,
		IsBoss = false,
		Title = "COMBATE",
	}
end

-- Puerta ninja corrediza con sello Fuinjutsu que separa las cámaras y solo se abre al derrotar enemigos.
-- Mantiene atributos ClosedCFrame/OpenCFrame en ambas hojas para que NarutoStage pueda animarlas limpiamente.
function NarutoProps.ChamberSealGate(cf: CFrame, opts: SealGateOptions?): Model
	local openingW = (opts and opts.OpeningWidth) or 24
	local wallLen = (opts and opts.WallLength) or 96
	local style: NarutoLayout.GateStyle = (opts and opts.Style) or "Combat"
	local locked = if opts and opts.Locked ~= nil then opts.Locked else true
	local gateRole = (opts and opts.GateRole) or "Exit"
	local theme = getGateTheme(style)
	local labelText = (opts and opts.Label) or theme.Title
	local subLabelText = (opts and opts.SubLabel) or (if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza")

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 2.6
	local doorH = if theme.IsBoss then 24 else 20
	local headerY = doorH + 1.8

	-- Si se solicita la puerta principal 3D de Konoha (mapa de Acevedo), enmarca las hojas corredizas y el sello
	local mainGateMesh = if opts and opts.UseMainKonohaGateMesh then cloneLandmarkMesh("KonohaGateMesh", cf, 44, 52) else nil
	if mainGateMesh then
		table.insert(parts, mainGateMesh)
	end

	-- 1. Pilares laterales con zócalo de piedra, herrajes y faroles/braceros
	-- Si se usa el mesh 3D KonohaGateMesh, omitimos la estructura procedural interna para evitar doble puerta superpuesta.
	for _, sx in ipairs({ -pillarX, pillarX }) do
		if not mainGateMesh then
			local plinthLower = makePart("Part", Vector3.new(5.6, 2.2, 5.6), cf * CFrame.new(sx, 1.1, 0), {
				Name = "GatePlinthLower",
				Material = Enum.Material.Cobblestone,
				Color = if theme.IsBoss then Palette.BlackSteel else Palette.StoneShadow,
			})
			local plinthUpper = makePart("Part", Vector3.new(4.8, 1.6, 4.8), cf * CFrame.new(sx, 3.0, 0), {
				Name = "GatePlinthUpper",
				Material = Enum.Material.Cobblestone,
				Color = if theme.IsBoss then Color3.fromRGB(72, 66, 78) else Palette.StoneBright,
			})
			local pillar = makePart("Part", Vector3.new(3.8, doorH + 6, 3.8), cf * CFrame.new(sx, (doorH + 6) * 0.5, 0), {
				Name = "GatePillar",
				Material = if theme.IsTorii then Enum.Material.SmoothPlastic else Enum.Material.Wood,
				Color = theme.Pillar,
			})
			table.insert(parts, plinthLower)
			table.insert(parts, plinthUpper)
			table.insert(parts, pillar)

			for _, bandY in ipairs({ 5.0, doorH * 0.55, doorH - 1.5 }) do
				local band = makePart("Part", Vector3.new(4.25, 0.65, 4.25), cf * CFrame.new(sx, bandY, 0), {
					Name = "GateIronBand",
					Material = Enum.Material.Metal,
					Color = if theme.IsBoss then Palette.AkatsukiCrimson else Palette.BlackSteel,
				})
				markDecorative(band, false)
				table.insert(parts, band)
			end
		end

		-- Farol frontal (hacia +Z local = mirando hacia la cámara que acaba de jugarse)
		local lanternColor = if locked then Palette.SealSealed else theme.Accent
		local lanternX = if mainGateMesh then (if sx < 0 then -(halfOpen + 2.4) else (halfOpen + 2.4)) else sx
		local lanternY = if mainGateMesh then 14.5 else (doorH * 0.62)
		local lanternZ = if mainGateMesh then 4.6 else 3.4
		local arm = makePart("Part", Vector3.new(0.45, 0.45, 2.4), cf * CFrame.new(lanternX, lanternY, lanternZ - 0.8), {
			Name = "LanternArm",
			Material = Enum.Material.Metal,
			Color = Palette.BlackSteel,
		})
		local lantern = makePart("Part", Vector3.new(1.6, 2.1, 1.6), cf * CFrame.new(lanternX, lanternY - 1.3, lanternZ), {
			Name = "SealLantern",
			Material = Enum.Material.Neon,
			Color = lanternColor,
		})
		markDecorative(arm, false)
		markDecorative(lantern, false)
		local pLight = Instance.new("PointLight")
		pLight.Color = lanternColor
		pLight.Brightness = 1.6
		pLight.Range = 20
		pLight.Shadows = false
		pLight.Parent = lantern
		table.insert(parts, arm)
		table.insert(parts, lantern)
	end

	-- 2. Dintel doble estilo Torii / Konoha con placa central e insignia del universo
	local crest = makePart("Part", Vector3.new(3.2, 3.2, 0.8), cf * CFrame.new(0, if mainGateMesh then (headerY + 19) else (headerY + 4.2), 2.75), {
		Name = "GateCrestOrb",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if locked then Palette.SealSealed else theme.Accent,
		Transparency = if mainGateMesh then 1 else 0,
	})
	crest.CFrame = crest.CFrame * CFrame.Angles(0, math.rad(90), 0)
	markDecorative(crest, false)
	if not mainGateMesh then
		local lowerBeam = makePart("Part", Vector3.new(openingW + 12, 2.6, 4.6), cf * CFrame.new(0, headerY, 0), {
			Name = "GateLowerBeam",
			Material = if theme.IsTorii then Enum.Material.SmoothPlastic else Enum.Material.Wood,
			Color = theme.Pillar,
		})
		local headerPanel = makePart("Part", Vector3.new(openingW + 8, 2.2, 3.4), cf * CFrame.new(0, headerY + 2.2, 0), {
			Name = "GateHeaderPanel",
			Material = Enum.Material.SmoothPlastic,
			Color = if theme.IsBoss then Color3.fromRGB(36, 32, 42) else Palette.StuccoLight,
		})
		local upperBeam = makePart("Part", Vector3.new(openingW + 18, 2.4, 5.2), cf * CFrame.new(0, headerY + 4.0, 0), {
			Name = "GateUpperBeam",
			Material = if theme.IsTorii then Enum.Material.SmoothPlastic else Enum.Material.Wood,
			Color = theme.Roof,
		})
		local plaque = makePart("Part", Vector3.new(11.5, 2.8, 0.7), cf * CFrame.new(0, headerY + 1.4, 2.3), {
			Name = "GatePlaque",
			Material = Enum.Material.Wood,
			Color = if theme.IsBoss then Palette.BlackSteel else Palette.WoodDark,
		})
		markDecorative(headerPanel, true)
		markDecorative(plaque, false)
		table.insert(parts, lowerBeam)
		table.insert(parts, headerPanel)
		table.insert(parts, upperBeam)
		table.insert(parts, plaque)
	end
	table.insert(parts, crest)

	-- Tejadillo inclinado con puntas elevadas (estética japonesa de Konoha; se omite si ya está el mesh 3D)
	local roofW = openingW + 22
	if not mainGateMesh then
	local roofF = makePart("Part", Vector3.new(roofW, 1.1, 8.2), cf * CFrame.new(0, headerY + 6.2, 3.0) * CFrame.Angles(math.rad(20), 0, 0), {
		Name = "GateRoofFront",
		Material = Enum.Material.Slate,
		Color = theme.Roof,
	})
	local roofB = makePart("Part", Vector3.new(roofW, 1.1, 8.2), cf * CFrame.new(0, headerY + 6.2, -3.0) * CFrame.Angles(math.rad(-20), 0, 0), {
		Name = "GateRoofBack",
		Material = Enum.Material.Slate,
		Color = theme.RoofDark,
	})
	local ridge = makePart("Part", Vector3.new(roofW - 3, 1.7, 1.9), cf * CFrame.new(0, headerY + 7.7, 0), {
		Name = "GateRoofRidge",
		Material = Enum.Material.Slate,
		Color = theme.Trim,
	})
	markDecorative(roofF, true)
	markDecorative(roofB, true)
	markDecorative(ridge, true)
	table.insert(parts, roofF)
	table.insert(parts, roofB)
	table.insert(parts, ridge)

	for _, side in ipairs({ -1, 1 }) do
		local tip = makePart("Part", Vector3.new(3.4, 1.1, 12.6), cf * CFrame.new(side * (roofW * 0.5 + 1.2), headerY + 6.0, 0) * CFrame.Angles(0, 0, math.rad(side * 16)), {
			Name = "GateEaveTip",
			Material = Enum.Material.Slate,
			Color = theme.RoofDark,
		})
		markDecorative(tip, false)
		table.insert(parts, tip)
	end
	end

	-- Letrero legible para el jugador sobre el dintel
	if gateRole == "Exit" then
		local gui = Instance.new("BillboardGui")
		gui.Name = "GateSignGui"
		gui.Size = UDim2.fromOffset(220, 48)
		gui.StudsOffset = Vector3.new(0, 4.8, 0)
		gui.MaxDistance = 120
		gui.AlwaysOnTop = false
		gui.Parent = crest

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Name = "Title"
		titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Text = labelText
		titleLbl.TextColor3 = if theme.IsBoss then Color3.fromRGB(238, 196, 255) else Color3.fromRGB(255, 240, 200)
		titleLbl.TextStrokeTransparency = 0.25
		titleLbl.Font = Enum.Font.GothamBold
		titleLbl.TextScaled = true
		titleLbl.Parent = gui

		local statusLbl = Instance.new("TextLabel")
		statusLbl.Name = "Status"
		statusLbl.Position = UDim2.fromScale(0, 0.55)
		statusLbl.Size = UDim2.new(1, 0, 0.45, 0)
		statusLbl.BackgroundTransparency = 1
		statusLbl.Text = subLabelText
		statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 130, 96) else Color3.fromRGB(115, 250, 175)
		statusLbl.TextStrokeTransparency = 0.25
		statusLbl.Font = Enum.Font.GothamSemibold
		statusLbl.TextScaled = true
		statusLbl.Parent = gui
	end

	-- 3. Hojas corredizas dobles como sub-modelos anclados (madera reforzada / acero negro en Pain)
	local leafW = halfOpen - 0.15
	local leafSlideDist = leafW + 0.8
	for _, side in ipairs({ -1, 1 }) do
		local closedCf = cf * CFrame.new(side * (halfOpen * 0.5), doorH * 0.5, 0)
		local openCf = cf * CFrame.new(side * (halfOpen * 0.5 + leafSlideDist), doorH * 0.5, 0)
		local leafName = if side == -1 then "LeftDoorLeaf" else "RightDoorLeaf"
		local leafModel = Instance.new("Model")
		leafModel.Name = leafName

		local leaf = makePart("Part", Vector3.new(leafW, doorH, 1.5), if locked then closedCf else openCf, {
			Name = "LeafPanel",
			Material = if theme.IsBoss then Enum.Material.Metal else Enum.Material.WoodPlanks,
			Color = theme.Door,
			CanCollide = locked,
		})
		leaf.Parent = leafModel
		leafModel.PrimaryPart = leaf

		-- Detalle visual ninja (travesaños + tiras de sello de papel Ofuda)
		for _, barY in ipairs({ -doorH * 0.3, 0, doorH * 0.3 }) do
			local bar = makePart("Part", Vector3.new(leafW + 0.15, 0.9, 1.9), leaf.CFrame * CFrame.new(0, barY, 0), {
				Name = "LeafBar",
				Material = Enum.Material.Metal,
				Color = if theme.IsBoss then Palette.AkatsukiCrimson else Palette.BlackSteel,
			})
			markDecorative(bar, false)
			bar.Parent = leafModel
		end

		local ofuda = makePart("Part", Vector3.new(1.3, 4.8, 0.25), leaf.CFrame * CFrame.new(-side * (leafW * 0.28), 1.5, 0.95), {
			Name = "LeafOfuda",
			Material = Enum.Material.SmoothPlastic,
			Color = if theme.IsBoss then Palette.AkatsukiCrimson else Palette.SealPaper,
		})
		markDecorative(ofuda, false)
		ofuda.Parent = leafModel

		leafModel.WorldPivot = leaf.CFrame
		leafModel:SetAttribute("ClosedCFrame", closedCf)
		leafModel:SetAttribute("OpenCFrame", openCf)
		table.insert(parts, leafModel)
	end

	-- 4. Barrera de sello Fuinjutsu en el centro (visible solo cuando está SELLADA)
	local sealBarrier = makePart("Part", Vector3.new(openingW, doorH, 0.65), cf * CFrame.new(0, doorH * 0.5, 0.35), {
		Name = "SealBarrier",
		Material = Enum.Material.ForceField,
		Color = if theme.IsBoss then Palette.RinneganViolet else Palette.SealSealed,
		Transparency = if locked then 0.38 else 1,
		CanCollide = locked,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, sealBarrier)

	-- Anillo central de chakra / sello y varillas negras de Pain en el acceso a Cámara 14
	local sealRing = makePart("Part", Vector3.new(0.45, 7.2, 7.2), cf * CFrame.new(0, doorH * 0.52, 1.15) * CFrame.Angles(0, math.rad(90), 0), {
		Name = "SealRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if theme.IsBoss then Palette.RinneganViolet else Palette.SealGold,
		Transparency = if locked then 0.28 else 1,
	})
	markDecorative(sealRing, false)
	table.insert(parts, sealRing)

	if theme.IsBoss then
		for i, tilt in ipairs({ -28, 28, 0 }) do
			local rod = makePart(
				"Part",
				Vector3.new(0.55, openingW * 0.92, 0.55),
				cf * CFrame.new(0, doorH * (0.36 + (i - 1) * 0.14), 1.05) * CFrame.Angles(0, 0, math.rad(90 + tilt * 0.35)),
				{
					Name = "PainSealRod_" .. tostring(i),
					Material = Enum.Material.Metal,
					Color = Palette.BlackSteel,
					Transparency = if locked then 0 else 1,
				}
			)
			markDecorative(rod, false)
			table.insert(parts, rod)
		end
	end

	-- 5. Muralla lateral de cierre alineada a la puerta (baja en lado +X para vista isométrica limpia)
	local sideSpan = math.max(12, (wallLen - (openingW + 6)) * 0.5)
	for _, side in ipairs({ -1, 1 }) do
		local cx = side * (halfOpen + 4.4 + sideSpan * 0.5)
		local wallH = if side == 1 then 10.5 else 13.5
		local stoneBase = makePart("Part", Vector3.new(sideSpan, 3.8, 4.0), cf * CFrame.new(cx, 1.9, 0), {
			Name = "GateWingBase",
			Material = Enum.Material.Cobblestone,
			Color = if theme.IsBoss then Color3.fromRGB(72, 66, 78) else Palette.StoneMid,
		})
		local body = makePart("Part", Vector3.new(sideSpan, wallH - 3.8, 3.2), cf * CFrame.new(cx, 3.8 + (wallH - 3.8) * 0.5, 0), {
			Name = "GateWingBody",
			Material = if theme.IsBoss then Enum.Material.Concrete else Enum.Material.WoodPlanks,
			Color = if theme.IsBoss then Color3.fromRGB(58, 52, 60) else Palette.Wood,
		})
		local cap = makePart("Part", Vector3.new(sideSpan + 0.8, 1.1, 4.2), cf * CFrame.new(cx, wallH + 0.45, 0), {
			Name = "GateWingCap",
			Material = Enum.Material.Slate,
			Color = theme.RoofDark,
		})
		markDecorative(cap, true)
		table.insert(parts, stoneBase)
		table.insert(parts, body)
		table.insert(parts, cap)
	end

	local model = finalizeModel("ChamberSealGate", parts, cf)
	model:SetAttribute("GateRole", gateRole)
	model:SetAttribute("GateStyle", style)
	model:SetAttribute("Locked", locked)
	return model
end

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

-- Portal 3D de Hunyuan (01_rift_portal_arch) detrás de Boss Pain hacia la Cueva del Sabio (Kabuto).
-- Flanqueado por varillas receptoras oscuras de Pain y sin usar 03_next_round_portal_pedestal.
function NarutoProps.KabutoExitPortal(cf: CFrame, opts: PortalOptions?): Model
	local active = (opts ~= nil and opts.Active == true)
	local archH = (opts and opts.ArchHeight) or 38
	local targetLabel = (opts and opts.TargetLabel) or "CUEVA DEL SABIO · KABUTO"
	local subLabel = (opts and opts.SubLabel) or (if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Pain")

	local parts: { Instance } = {}

	-- Escalones limpios de piedra agrietada (sin 03_next_round_portal_pedestal)
	table.insert(parts, makePart("Part", Vector3.new(44, 1.6, 17), cf * CFrame.new(0, 0.8, 0), {
		Name = "PortalStepBaseLower",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StoneShadow,
	}))
	table.insert(parts, makePart("Part", Vector3.new(36, 1.4, 13), cf * CFrame.new(0, 2.1, 0), {
		Name = "PortalStepBaseUpper",
		Material = Enum.Material.Concrete,
		Color = Palette.StoneMid,
	}))

	local archMesh = NarutoProps.PropMesh("01_rift_portal_arch", cf * CFrame.new(0, 1.6, 0), archH, 44, false)
	if archMesh then
		archMesh.Name = "HunyuanPortalArch"
		table.insert(parts, archMesh)
	end

	-- Varillas negras receptoras de chakra de Pain flanqueando el portal
	for _, side in ipairs({ -1, 1 }) do
		for rIdx, spec in ipairs({ { X = 23, H = 26, Tilt = 14 }, { X = 28, H = 19, Tilt = 22 } }) do
			local rod = makePart("Part", Vector3.new(spec.H, 1.2, 1.2), cf * CFrame.new(side * spec.X, spec.H * 0.44, -2) * CFrame.Angles(0, 0, math.rad(90 + side * -spec.Tilt)), {
				Name = "PainPortalRod_" .. tostring(rIdx) .. (if side == -1 then "L" else "R"),
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Metal,
				Color = Palette.BlackSteel,
			})
			markDecorative(rod, true)
			table.insert(parts, rod)
		end
	end

	local coreCenter = cf * CFrame.new(0, archH * 0.43 + 1.4, 0)
	local portalCore = makePart("Part", Vector3.new(1.6, 21.5, 21.5), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if active then Palette.PortalDeep else Palette.PortalDormant,
		Transparency = if active then 0.18 else 0.86,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "PortalLight"
	coreLight.Color = Palette.PortalEmerald
	coreLight.Brightness = if active then 5.0 else 0
	coreLight.Range = 54
	coreLight.Enabled = active
	coreLight.Parent = portalCore

	local vortexParticles = Instance.new("ParticleEmitter")
	vortexParticles.Name = "PortalVortexParticles"
	vortexParticles.Color = ColorSequence.new(Palette.PortalEmerald, Palette.RinneganViolet)
	vortexParticles.LightEmission = 0.88
	vortexParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.8),
		NumberSequenceKeypoint.new(0.5, 1.0),
		NumberSequenceKeypoint.new(1, 0),
	})
	vortexParticles.Lifetime = NumberRange.new(0.8, 1.6)
	vortexParticles.Rate = if active then 50 else 0
	vortexParticles.Speed = NumberRange.new(4, 10)
	vortexParticles.SpreadAngle = Vector2.new(180, 180)
	vortexParticles.Parent = portalCore

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "KabutoPortalPrompt"
	prompt.ActionText = "Cruzar Portal"
	prompt.ObjectText = targetLabel
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 20
	prompt.Enabled = active
	prompt.Parent = portalCore
	table.insert(parts, portalCore)

	local energyRing = makePart("Part", Vector3.new(2.2, 24.4, 24.4), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalEnergyRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Palette.RinneganViolet,
		Transparency = if active then 0.45 else 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, energyRing)

	table.insert(parts, makePart("Part", Vector3.new(22, 22, 6), coreCenter, {
		Name = "KabutoPortalTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = active,
		CastShadow = false,
	}))

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, archH + 10.5, 0), {
		Name = "PortalSignAnchor",
		Transparency = 1,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PortalSignGui"
	gui.Size = UDim2.new(0, 320, 0, 64)
	gui.MaxDistance = 200
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = if active then Palette.PortalEmerald else Color3.fromRGB(220, 214, 224)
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
	statusLbl.TextColor3 = if active then Palette.RinneganViolet else Color3.fromRGB(255, 146, 118)
	statusLbl.TextStrokeTransparency = 0.2
	statusLbl.Text = subLabel
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	local portalModel = finalizeModel("KabutoExitPortal", parts, cf)
	portalModel:SetAttribute("Active", active)
	portalModel:SetAttribute("TargetStage", "Kabuto")
	portalModel:SetAttribute("PortalMeshName", "01_rift_portal_arch")
	return portalModel
end

return NarutoProps
