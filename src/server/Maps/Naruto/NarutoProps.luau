--!strict
-- Fábricas modulares de estructuras y props temáticos de Naruto (Konoha e invasión de Pain).
-- Sigue las buenas prácticas de roblox-world-building: propiedades antes de Parent,
-- pivote en la base centrada y detalles decorativos sin colisión ni consultas innecesarias.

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

-- Árbol frondoso estilo Konoha
function NarutoProps.Tree(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local trunkH = 10 * s
	local trunk = makePart("Part", Vector3.new(trunkH, 1.8 * s, 1.8 * s), cf * CFrame.new(0, trunkH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	table.insert(parts, trunk)

	local canopyOffsets = {
		{ Pos = Vector3.new(0, 11.5 * s, 0), Dia = 10.5 * s, Col = Palette.Grass },
		{ Pos = Vector3.new(-2.8 * s, 9.8 * s, 2.0 * s), Dia = 8.0 * s, Col = Palette.GrassDark },
		{ Pos = Vector3.new(2.8 * s, 10.0 * s, -1.8 * s), Dia = 8.2 * s, Col = Palette.GrassBright },
		{ Pos = Vector3.new(0.4 * s, 14.0 * s, 0.5 * s), Dia = 7.4 * s, Col = Palette.GrassBright },
	}
	for i, c in ipairs(canopyOffsets) do
		local leaf = makePart("Part", Vector3.new(c.Dia, c.Dia * 0.85, c.Dia), cf * CFrame.new(c.Pos), {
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

-- Arbusto bajo para bordes cercanos sin tapar la vista isométrica
function NarutoProps.Bush(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}
	local blobs = {
		{ Offset = Vector3.new(0, 1.5 * s, 0), Size = Vector3.new(4.2 * s, 3.0 * s, 4.0 * s), Col = Palette.Grass },
		{ Offset = Vector3.new(-1.6 * s, 1.1 * s, 0.8 * s), Size = Vector3.new(3.0 * s, 2.2 * s, 3.0 * s), Col = Palette.GrassDark },
		{ Offset = Vector3.new(1.5 * s, 1.2 * s, -0.6 * s), Size = Vector3.new(3.1 * s, 2.4 * s, 2.8 * s), Col = Palette.GrassBright },
	}
	for i, b in ipairs(blobs) do
		local p = makePart("Part", b.Size, cf * CFrame.new(b.Offset), {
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

-- Muro de piedra en ruinas (opcionalmente en L para esquinas)
function NarutoProps.RuinedStoneWall(cf: CFrame, length: number, height: number, lShaped: boolean?): Model
	local parts: { Instance } = {}
	local segCount = math.max(3, math.floor(length / 4))
	local segW = length / segCount

	for i = 1, segCount do
		local t = (i - 1) / math.max(1, segCount - 1)
		local hScale = 1 - 0.55 * t
		local h = math.max(2, height * hScale)
		local x = -length * 0.5 + segW * (i - 0.5)
		local block = makePart("Part", Vector3.new(segW - 0.15, h, 2.2), cf * CFrame.new(x, h * 0.5, 0), {
			Name = "WallSeg_" .. tostring(i),
			Material = Enum.Material.Cobblestone,
			Color = (i % 2 == 0) and Palette.LightStone or Palette.CobbleLight,
		})
		table.insert(parts, block)
	end

	if lShaped then
		local sideLen = length * 0.65
		local sideSegs = math.max(2, math.floor(sideLen / 4))
		local sideW = sideLen / sideSegs
		for i = 1, sideSegs do
			local t = (i - 1) / math.max(1, sideSegs - 1)
			local h = math.max(2, height * (0.9 - 0.5 * t))
			local z = sideW * (i - 0.5)
			local block = makePart("Part", Vector3.new(2.2, h, sideW - 0.15), cf * CFrame.new(-length * 0.5 + 1.1, h * 0.5, z), {
				Name = "WallTurn_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = Palette.LightStone,
			})
			table.insert(parts, block)
		end
	end

	-- Bloques caídos decorativos alrededor
	for i = 1, 4 do
		local fallen = makePart(
			"Part",
			Vector3.new(2.2, 1.3, 1.8),
			cf * CFrame.new(-length * 0.35 + i * (length * 0.2), 0.65, (i % 2 == 0 and 2.4 or -2.2))
				* CFrame.Angles(0, math.rad(i * 27), math.rad(10)),
			{
				Name = "FallenBlock_" .. tostring(i),
				Material = Enum.Material.Cobblestone,
				Color = Palette.CobbleDark,
			}
		)
		markDecorative(fallen, false)
		table.insert(parts, fallen)
	end

	return finalizeModel("RuinedStoneWall", parts, cf)
end

-- Muro de ladrillo roto con remate dentado (Fondos 4 y 5)
function NarutoProps.BrickWallRuin(cf: CFrame): Model
	local parts: { Instance } = {}
	local heights = { 10, 12, 9, 7, 5, 8, 4 }
	local segW = 3.2
	local totalW = #heights * segW

	for i, h in ipairs(heights) do
		local x = -totalW * 0.5 + segW * (i - 0.5)
		local seg = makePart("Part", Vector3.new(segW - 0.1, h, 2.0), cf * CFrame.new(x, h * 0.5, 0), {
			Name = "BrickSeg_" .. tostring(i),
			Material = Enum.Material.Brick,
			Color = Palette.Brick,
		})
		table.insert(parts, seg)
	end

	for i = 1, 4 do
		local brickChunk = makePart(
			"Part",
			Vector3.new(2.4, 1.2, 1.8),
			cf * CFrame.new(-6 + i * 3.5, 0.6, (i % 2 == 0 and 2.2 or -2.0)) * CFrame.Angles(0, math.rad(i * 33), 0),
			{
				Name = "BrickDebris_" .. tostring(i),
				Material = Enum.Material.Brick,
				Color = Palette.Brick,
			}
		)
		markDecorative(brickChunk, false)
		table.insert(parts, brickChunk)
	end

	return finalizeModel("BrickWallRuin", parts, cf)
end

-- Torre de vigía de madera dañada (Fondo 1)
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
			Vector3.new(1.1, 16, 1.1),
			cf * CFrame.new(leg.X * 0.85, 8, leg.Z * 0.85) * CFrame.Angles(math.rad(leg.TiltX), 0, math.rad(leg.TiltZ)),
			{
				Name = "Leg_" .. tostring(i),
				Material = Enum.Material.Wood,
				Color = Palette.WoodDark,
			}
		)
		table.insert(parts, post)
	end

	-- Plataforma a Y=12
	local deck = makePart("Part", Vector3.new(8.5, 0.8, 8.5), cf * CFrame.new(0, 12, 0), {
		Name = "Deck",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.Wood,
	})
	table.insert(parts, deck)

	-- Barandas
	local rails = {
		{ Pos = Vector3.new(0, 13.6, 3.9), Size = Vector3.new(8.5, 2.4, 0.6) },
		{ Pos = Vector3.new(0, 13.6, -3.9), Size = Vector3.new(8.5, 2.4, 0.6) },
		{ Pos = Vector3.new(-3.9, 13.6, 0), Size = Vector3.new(0.6, 2.4, 7.2) },
		{ Pos = Vector3.new(3.9, 13.6, 0), Size = Vector3.new(0.6, 2.4, 7.2) },
	}
	for i, r in ipairs(rails) do
		local rail = makePart("Part", r.Size, cf * CFrame.new(r.Pos), {
			Name = "Rail_" .. tostring(i),
			Material = Enum.Material.WoodPlanks,
			Color = Palette.Wood,
		})
		table.insert(parts, rail)
	end

	-- Postes de techo y techito inclinado
	for _, sx in ipairs({ -3.6, 3.6 }) do
		for _, sz in ipairs({ -3.6, 3.6 }) do
			local up = makePart("Part", Vector3.new(0.8, 5.5, 0.8), cf * CFrame.new(sx, 14.8, sz), {
				Name = "RoofPost",
				Material = Enum.Material.Wood,
				Color = Palette.WoodDark,
			})
			markDecorative(up, true)
			table.insert(parts, up)
		end
	end

	local roofL = makePart(
		"Part",
		Vector3.new(5.4, 0.6, 9.6),
		cf * CFrame.new(-2.3, 18.4, 0) * CFrame.Angles(0, 0, math.rad(22)),
		{
			Name = "RoofLeft",
			Material = Enum.Material.WoodPlanks,
			Color = Palette.WoodDark,
		}
	)
	local roofR = makePart(
		"Part",
		Vector3.new(5.4, 0.6, 9.6),
		cf * CFrame.new(2.3, 18.4, 0) * CFrame.Angles(0, 0, math.rad(-22)),
		{
			Name = "RoofRight",
			Material = Enum.Material.WoodPlanks,
			Color = Palette.WoodDark,
		}
	)
	markDecorative(roofL, true)
	markDecorative(roofR, true)
	table.insert(parts, roofL)
	table.insert(parts, roofR)

	-- Tablas rotas decorativas en la base
	for i = 1, 4 do
		local plank = makePart(
			"Part",
			Vector3.new(4.5, 0.4, 0.8),
			cf * CFrame.new((i - 2.5) * 2.2, 0.3, (i % 2 == 0 and 4.2 or -4.0))
				* CFrame.Angles(math.rad(6), math.rad(i * 38), math.rad(4)),
			{
				Name = "BrokenPlank_" .. tostring(i),
				Material = Enum.Material.WoodPlanks,
				Color = Palette.WoodLight,
			}
		)
		markDecorative(plank, false)
		table.insert(parts, plank)
	end

	return finalizeModel("Watchtower", parts, cf)
end

-- Tronco caído simple
function NarutoProps.Log(cf: CFrame, length: number?): Model
	local len = length or 14
	local parts: { Instance } = {}
	local body = makePart("Part", Vector3.new(len, 2.4, 2.4), cf * CFrame.new(0, 1.1, 0), {
		Name = "LogBody",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	table.insert(parts, body)

	local branch = makePart(
		"Part",
		Vector3.new(4.5, 1.1, 1.1),
		cf * CFrame.new(len * 0.25, 1.8, 1.2) * CFrame.Angles(0, math.rad(-35), math.rad(18)),
		{
			Name = "LogBranch",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		}
	)
	markDecorative(branch, false)
	table.insert(parts, branch)
	return finalizeModel("Log", parts, cf)
end

-- Árbol arrancado de raíz caído (Fondos 3 y 4)
function NarutoProps.FallenUprootedTree(cf: CFrame): Model
	local parts: { Instance } = {}
	local trunk = makePart("Part", Vector3.new(18, 2.6, 2.6), cf * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, math.rad(4)), {
		Name = "FallenTrunk",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	table.insert(parts, trunk)

	local roots = makePart("Part", Vector3.new(4.2, 4.2, 4.2), cf * CFrame.new(-9.2, 1.8, 0), {
		Name = "RootBall",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Ground,
		Color = Palette.DirtDark,
	})
	markDecorative(roots, true)
	table.insert(parts, roots)

	for i, off in ipairs({ Vector3.new(8.5, 2.6, 0), Vector3.new(11, 2.2, 2.4), Vector3.new(10.5, 2.1, -2.2) }) do
		local foliage = makePart("Part", Vector3.new(6.8, 5.2, 6.8), cf * CFrame.new(off), {
			Name = "FallenCanopy_" .. tostring(i),
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Grass,
			Color = (i == 2) and Palette.GrassDark or Palette.Grass,
		})
		markDecorative(foliage, true)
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

-- Carreta de madera con cajas (Fondos 1 y 2)
function NarutoProps.Cart(cf: CFrame): Model
	local parts: { Instance } = {}

	local bed = makePart("Part", Vector3.new(6.2, 1.0, 3.8), cf * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(-5)), {
		Name = "CartBed",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.Wood,
	})
	table.insert(parts, bed)

	for _, sz in ipairs({ -2.1, 2.1 }) do
		local wheel = makePart("Part", Vector3.new(0.5, 2.8, 2.8), cf * CFrame.new(0, 1.4, sz) * CFrame.Angles(0, math.rad(90), 0), {
			Name = "Wheel",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		table.insert(parts, wheel)

		local handle = makePart("Part", Vector3.new(4.2, 0.35, 0.35), cf * CFrame.new(4.2, 1.0, sz * 0.6) * CFrame.Angles(0, 0, math.rad(-14)), {
			Name = "Handle",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		markDecorative(handle, false)
		table.insert(parts, handle)
	end

	-- Cajas cargadas encima
	local cargo = {
		{ Pos = Vector3.new(-1.0, 3.0, -0.4), Size = Vector3.new(2.0, 2.0, 2.0) },
		{ Pos = Vector3.new(1.2, 2.9, 0.5), Size = Vector3.new(1.8, 1.8, 1.8) },
	}
	for i, c in ipairs(cargo) do
		local crate = makePart("Part", c.Size, cf * CFrame.new(c.Pos), {
			Name = "Cargo_" .. tostring(i),
			Material = Enum.Material.WoodPlanks,
			Color = Palette.WoodLight,
		})
		markDecorative(crate, true)
		table.insert(parts, crate)
	end

	return finalizeModel("Cart", parts, cf)
end

-- Casa tradicional de Konoha (frente mirando hacia +Z local)
function NarutoProps.House(cf: CFrame, opts: HouseOptions?): Model
	local o: HouseOptions = opts or {}
	local w = o.Width or 22
	local d = o.Depth or 16
	local floors = o.Floors or 2
	local roofColor = o.RoofColor or Palette.RoofRed
	local wallColor = o.WallColor or Palette.HouseWall
	local floorH = 10
	local parts: { Instance } = {}

	-- Zócalo de piedra
	local base = makePart("Part", Vector3.new(w + 0.8, 1.5, d + 0.8), cf * CFrame.new(0, 0.75, 0), {
		Name = "StoneFoundation",
		Material = Enum.Material.Cobblestone,
		Color = Palette.LightStone,
	})
	table.insert(parts, base)

	for fl = 1, floors do
		local yBase = 1.5 + (fl - 1) * floorH
		local body = makePart("Part", Vector3.new(w, floorH, d), cf * CFrame.new(0, yBase + floorH * 0.5, 0), {
			Name = "FloorBody_" .. tostring(fl),
			Material = Enum.Material.SmoothPlastic,
			Color = wallColor,
		})
		table.insert(parts, body)

		-- Alero perimetral entre pisos y techo
		local eave = makePart("Part", Vector3.new(w + 3.2, 1.0, d + 3.2), cf * CFrame.new(0, yBase + floorH + 0.4, 0), {
			Name = "Eave_" .. tostring(fl),
			Material = Enum.Material.Slate,
			Color = roofColor,
		})
		markDecorative(eave, true)
		table.insert(parts, eave)

		-- Ventanas en fachada frontal (+Z local)
		local winCount = math.max(2, math.floor(w / 7))
		for wi = 1, winCount do
			local wx = -w * 0.35 + (wi - 1) * (w * 0.7 / math.max(1, winCount - 1))
			if fl == 1 and wi == math.ceil(winCount * 0.5) then
				-- Puerta central en planta baja
				local door = makePart("Part", Vector3.new(3.6, 6.4, 0.4), cf * CFrame.new(wx, yBase + 3.2, d * 0.5 + 0.15), {
					Name = "FrontDoor",
					Material = Enum.Material.Wood,
					Color = Palette.WoodDark,
				})
				markDecorative(door, false)
				table.insert(parts, door)
			else
				local win = makePart("Part", Vector3.new(2.8, 3.2, 0.4), cf * CFrame.new(wx, yBase + floorH * 0.55, d * 0.5 + 0.15), {
					Name = "Window_" .. tostring(fl) .. "_" .. tostring(wi),
					Material = Enum.Material.Glass,
					Color = Palette.WindowGlass,
				})
				markDecorative(win, false)
				table.insert(parts, win)
			end
		end
	end

	-- Techo a dos aguas
	local topY = 1.5 + floors * floorH + 0.9
	local slopeHalf = (d + 3.6) * 0.52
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
	markDecorative(roofF, true)
	markDecorative(roofB, true)
	markDecorative(ridge, true)
	table.insert(parts, roofF)
	table.insert(parts, roofB)
	table.insert(parts, ridge)

	if o.WaterTank then
		local tank = makePart("Part", Vector3.new(4.2, 3.4, 3.4), cf * CFrame.new(w * 0.22, topY + 3.2, -d * 0.1) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "WaterTank",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Color = Palette.LightStone,
		})
		markDecorative(tank, true)
		table.insert(parts, tank)
	end

	if o.Damaged then
		local scar = makePart(
			"Part",
			Vector3.new(5.5, 4.5, 1.2),
			cf * CFrame.new(-w * 0.2, topY - 1.5, d * 0.45) * CFrame.Angles(0, 0, math.rad(18)),
			{
				Name = "DamagePatch",
				Material = Enum.Material.Slate,
				Color = Palette.CrackDark,
			}
		)
		markDecorative(scar, false)
		table.insert(parts, scar)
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
function NarutoProps.RoundTowerHouse(cf: CFrame): Model
	local parts: { Instance } = {}

	local baseDrum = makePart("Part", Vector3.new(12, 18, 18), cf * CFrame.new(0, 6, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "LowerDrum",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.HouseWall,
	})
	table.insert(parts, baseDrum)

	local balcony = makePart("Part", Vector3.new(1.2, 22, 22), cf * CFrame.new(0, 11.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BalconyRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = Palette.Wood,
	})
	markDecorative(balcony, true)
	table.insert(parts, balcony)

	local roofLower = makePart("Part", Vector3.new(2.0, 21, 21), cf * CFrame.new(0, 13.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "LowerOrangeRoof",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.RoofOrange,
	})
	markDecorative(roofLower, true)
	table.insert(parts, roofLower)

	local upperDrum = makePart("Part", Vector3.new(8, 13, 13), cf * CFrame.new(0, 17.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "UpperDrum",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.HouseWall,
	})
	table.insert(parts, upperDrum)

	local roofTop = makePart("Part", Vector3.new(2.5, 16, 16), cf * CFrame.new(0, 22.0, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "TopOrangeRoof",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Palette.RoofOrange,
	})
	markDecorative(roofTop, true)
	table.insert(parts, roofTop)

	return finalizeModel("RoundTowerHouse", parts, cf)
end

-- Gran Puerta de Konoha y muralla lateral (Fondo 1)
-- Hojas abiertas hacia dentro del pasillo (-Z local) dejando libre el ancho de 24 studs
function NarutoProps.KonohaGate(cf: CFrame, wallLength: number): Model
	local parts: { Instance } = {}

	-- Pilares principales centrados en X = ±16 (hueco interior = 28 studs, deja libre el pasillo de 24)
	for _, sx in ipairs({ -16, 16 }) do
		local stoneFoot = makePart("Part", Vector3.new(5.2, 4.5, 5.2), cf * CFrame.new(sx, 2.25, 0), {
			Name = "GateStoneBase",
			Material = Enum.Material.Cobblestone,
			Color = Palette.LightStone,
		})
		local pillar = makePart("Part", Vector3.new(4, 28, 4), cf * CFrame.new(sx, 14, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		table.insert(parts, stoneFoot)
		table.insert(parts, pillar)
	end

	-- Dinteles superiores
	local lowerBeam = makePart("Part", Vector3.new(38, 3.2, 4.6), cf * CFrame.new(0, 23.5, 0), {
		Name = "GateLowerBeam",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	local upperBeam = makePart("Part", Vector3.new(42, 2.6, 5.2), cf * CFrame.new(0, 27.2, 0), {
		Name = "GateUpperBeam",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	table.insert(parts, lowerBeam)
	table.insert(parts, upperBeam)

	-- Techo a dos niveles de teja verde
	local roofTier1F = makePart("Part", Vector3.new(46, 1.2, 8.5), cf * CFrame.new(0, 30.0, 3.4) * CFrame.Angles(math.rad(22), 0, 0), {
		Name = "GateRoofFront",
		Material = Enum.Material.Slate,
		Color = Palette.GreenTile,
	})
	local roofTier1B = makePart("Part", Vector3.new(46, 1.2, 8.5), cf * CFrame.new(0, 30.0, -3.4) * CFrame.Angles(math.rad(-22), 0, 0), {
		Name = "GateRoofBack",
		Material = Enum.Material.Slate,
		Color = Palette.GreenTile,
	})
	local roofRidge = makePart("Part", Vector3.new(47, 2.0, 2.2), cf * CFrame.new(0, 32.0, 0), {
		Name = "GateRoofRidge",
		Material = Enum.Material.Slate,
		Color = Palette.GreenTile,
	})
	markDecorative(roofTier1F, true)
	markDecorative(roofTier1B, true)
	markDecorative(roofRidge, true)
	table.insert(parts, roofTier1F)
	table.insert(parts, roofTier1B)
	table.insert(parts, roofRidge)

	-- Dos hojas de portón de 11x22x1.2 abiertas ~84° hacia el pasillo dejando libre [-12,12]
	local doorSpecs = {
		{ HingeX = -14.0, Yaw = 84, Dir = 1 },
		{ HingeX = 14.0, Yaw = -84, Dir = -1 },
	}
	for idx, ds in ipairs(doorSpecs) do
		local hingeCf = cf * CFrame.new(ds.HingeX, 11, -0.5) * CFrame.Angles(0, math.rad(ds.Yaw), 0) * CFrame.new(ds.Dir * 5.5, 0, 0)
		local leaf = makePart("Part", Vector3.new(11, 22, 1.2), hingeCf, {
			Name = "GateDoor_" .. tostring(idx),
			Material = Enum.Material.WoodPlanks,
			Color = Palette.Wood,
		})
		table.insert(parts, leaf)
	end

	-- Murallas laterales a ambos lados del portón
	local sideWallLen = math.max(20, (wallLength - 36) * 0.5)
	for _, side in ipairs({ -1, 1 }) do
		local centerX = side * (18 + sideWallLen * 0.5)
		local stoneBase = makePart("Part", Vector3.new(sideWallLen, 4, 4.4), cf * CFrame.new(centerX, 2, 0), {
			Name = "WallStoneBase",
			Material = Enum.Material.Cobblestone,
			Color = Palette.LightStone,
		})
		local woodBody = makePart("Part", Vector3.new(sideWallLen, 10, 3.4), cf * CFrame.new(centerX, 9, 0), {
			Name = "WallWoodBody",
			Material = Enum.Material.WoodPlanks,
			Color = Palette.Wood,
		})
		local greenCap = makePart("Part", Vector3.new(sideWallLen + 1, 2.2, 5.2), cf * CFrame.new(centerX, 15.1, 0), {
			Name = "WallGreenTileCap",
			Material = Enum.Material.Slate,
			Color = Palette.GreenTile,
		})
		table.insert(parts, stoneBase)
		table.insert(parts, woodBody)
		table.insert(parts, greenCap)

		-- Postes verticales cada 12 studs
		local postCount = math.floor(sideWallLen / 12)
		for pi = 0, postCount do
			local px = side * (17 + pi * 12)
			if math.abs(px) <= wallLength * 0.5 then
				local post = makePart("Part", Vector3.new(1.4, 11, 4.0), cf * CFrame.new(px, 9.2, 0), {
					Name = "WallPost",
					Material = Enum.Material.Wood,
					Color = Palette.WoodDark,
				})
				markDecorative(post, true)
				table.insert(parts, post)
			end
		end
	end

	return finalizeModel("KonohaGate", parts, cf)
end

-- Torre del Hokage dañada con emblema 火 (Fondo 3 esquina izq-fondo)
function NarutoProps.HokageTower(cf: CFrame): Model
	local parts: { Instance } = {}

	local mainCylinder = makePart("Part", Vector3.new(26, 52, 52), cf * CFrame.new(0, 13, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "MainTowerDrum",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Concrete,
		Color = Palette.HokageRed,
	})
	table.insert(parts, mainCylinder)

	local lowerRim = makePart("Part", Vector3.new(2.2, 56, 56), cf * CFrame.new(0, 10, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "LowerGoldRim",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.RoofOrange,
	})
	markDecorative(lowerRim, true)
	table.insert(parts, lowerRim)

	local upperRim = makePart("Part", Vector3.new(2.4, 54, 54), cf * CFrame.new(0, 22, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "UpperGoldRim",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic,
		Color = Palette.RoofOrange,
	})
	markDecorative(upperRim, true)
	table.insert(parts, upperRim)

	local topDrum = makePart("Part", Vector3.new(14, 36, 36), cf * CFrame.new(0, 30, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "TopDrum",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Concrete,
		Color = Palette.HokageRed,
	})
	table.insert(parts, topDrum)

	-- Púas decorativas en la corona superior
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local spike = makePart(
			"Part",
			Vector3.new(2.4, 7.0, 2.4),
			cf * CFrame.new(math.cos(ang) * 16.5, 39.5, math.sin(ang) * 16.5),
			{
				Name = "CrownSpike_" .. tostring(i),
				Material = Enum.Material.Concrete,
				Color = Palette.LightStone,
			}
		)
		markDecorative(spike, true)
		table.insert(parts, spike)
	end

	-- Disco blanco con kanji 火 mirando hacia el centro de la plaza (+X/+Z local)
	local emblemBase = makePart(
		"Part",
		Vector3.new(1.2, 10, 10),
		cf * CFrame.new(17.8, 30.5, 4) * CFrame.Angles(0, math.rad(-18), 0),
		{
			Name = "FireEmblem",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(245, 240, 230),
		}
	)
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
	table.insert(parts, emblemBase)

	-- Pórtico de entrada en la base
	local porch = makePart("Part", Vector3.new(10, 9, 10), cf * CFrame.new(24, 4.5, 6), {
		Name = "Porch",
		Material = Enum.Material.Concrete,
		Color = Palette.HouseWall,
	})
	table.insert(parts, porch)

	-- Grietas oscuras de daño en el cuerpo de la torre
	local crack = makePart("Part", Vector3.new(2.0, 12, 4.5), cf * CFrame.new(25.2, 15, -6) * CFrame.Angles(math.rad(15), 0, 0), {
		Name = "TowerCrack",
		Material = Enum.Material.Rock,
		Color = Palette.CrackDark,
	})
	markDecorative(crack, false)
	table.insert(parts, crack)

	return finalizeModel("HokageTower", parts, cf)
end

-- Círculo empedrado concéntrico (Fondos 2 y 3)
function NarutoProps.StonePlazaCircle(cf: CFrame, radius: number): Model
	local parts: { Instance } = {}

	local rings = {
		{ Radius = radius, Height = 0.30, Color = Palette.CobbleDark },
		{ Radius = radius * 0.92, Height = 0.36, Color = Palette.CobbleLight },
		{ Radius = radius * 0.58, Height = 0.42, Color = Palette.CobbleDark },
		{ Radius = radius * 0.34, Height = 0.48, Color = Palette.CobbleLight },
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

	return finalizeModel("StonePlazaCircle", parts, cf)
end

-- Tanque metálico oxidado volcado con armazón de madera (Fondos 2 y 3)
function NarutoProps.RustedTank(cf: CFrame): Model
	local parts: { Instance } = {}
	local cylinder = makePart("Part", Vector3.new(12, 6, 6), cf * CFrame.new(0, 3.0, 0) * CFrame.Angles(0, math.rad(15), math.rad(4)), {
		Name = "TankBody",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.CorrodedMetal,
		Color = Palette.RustedMetal,
	})
	table.insert(parts, cylinder)

	local frame1 = makePart("Part", Vector3.new(7, 1.0, 6.8), cf * CFrame.new(-3, 0.5, 0) * CFrame.Angles(0, math.rad(15), 0), {
		Name = "WoodCradle",
		Material = Enum.Material.Wood,
		Color = Palette.WoodDark,
	})
	local pipe = makePart("Part", Vector3.new(5.5, 1.2, 1.2), cf * CFrame.new(5.5, 2.5, 1.8) * CFrame.Angles(0, math.rad(-25), 0), {
		Name = "BrokenPipe",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.CorrodedMetal,
		Color = Palette.RustedMetal,
	})
	markDecorative(pipe, false)
	table.insert(parts, frame1)
	table.insert(parts, pipe)

	return finalizeModel("RustedTank", parts, cf)
end

-- Puesto de mercado de la aldea (Fondo 2)
function NarutoProps.MarketStall(cf: CFrame): Model
	local parts: { Instance } = {}
	local counter = makePart("Part", Vector3.new(9, 2.8, 3.6), cf * CFrame.new(0, 1.4, 0), {
		Name = "Counter",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.Wood,
	})
	table.insert(parts, counter)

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

	return finalizeModel("MarketStall", parts, cf)
end

-- Fogata decorativa con luz cálida (Fondos 2 y 3)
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

	local core = makePart("Part", Vector3.new(1, 0.5, 1), cf * CFrame.new(0, 0.6, 0), {
		Name = "FlameCore",
		Transparency = 1,
	})
	markDecorative(core, false)

	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 6
	fire.Parent = core

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 155, 65)
	light.Brightness = 1.6
	light.Range = 14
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
function NarutoProps.CollapsedRoof(cf: CFrame): Model
	local parts: { Instance } = {}
	local slab1 = makePart("Part", Vector3.new(15, 1.0, 10), cf * CFrame.new(0, 1.8, 0) * CFrame.Angles(math.rad(14), math.rad(8), math.rad(-10)), {
		Name = "CollapsedTileSlab",
		Material = Enum.Material.Slate,
		Color = Palette.RoofRed,
	})
	table.insert(parts, slab1)

	for i = 1, 3 do
		local beam = makePart("Part", Vector3.new(14, 0.9, 1.0), cf * CFrame.new((i - 2) * 1.5, 0.7, (i - 2) * 2.8) * CFrame.Angles(0, math.rad(16 * i), 0), {
			Name = "RoofBeam_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = Palette.WoodDark,
		})
		markDecorative(beam, false)
		table.insert(parts, beam)
	end

	return finalizeModel("CollapsedRoof", parts, cf)
end

-- Esquina de edificio colapsado con rampa de escombros (Fondo 2 derecha)
function NarutoProps.CollapsedBuildingCorner(cf: CFrame): Model
	local parts: { Instance } = {}
	local block = makePart("Part", Vector3.new(14, 8, 12), cf * CFrame.new(2, 4, 0), {
		Name = "SurvivingCorner",
		Material = Enum.Material.Concrete,
		Color = Palette.HouseWall,
	})
	local ramp = makePart("Part", Vector3.new(12, 2.4, 9), cf * CFrame.new(-4.5, 2.5, 0) * CFrame.Angles(0, 0, math.rad(28)), {
		Name = "CollapsedWallSlope",
		Material = Enum.Material.Brick,
		Color = Palette.Brick,
	})
	table.insert(parts, block)
	table.insert(parts, ramp)
	return finalizeModel("CollapsedBuildingCorner", parts, cf)
end

-- Casa en ruinas dentro del cráter (Fondo 5 izquierda)
function NarutoProps.RuinedHouse(cf: CFrame): Model
	local parts: { Instance } = {}
	local w1 = makePart("Part", Vector3.new(14, 7.5, 1.8), cf * CFrame.new(0, 3.75, -5.5), {
		Name = "BackRuinedWall",
		Material = Enum.Material.Concrete,
		Color = Palette.HouseWall,
	})
	local w2 = makePart("Part", Vector3.new(1.8, 6.0, 11), cf * CFrame.new(-6.1, 3.0, 0), {
		Name = "LeftRuinedWall",
		Material = Enum.Material.Concrete,
		Color = Palette.HouseWall,
	})
	local roofPiece = makePart("Part", Vector3.new(9, 0.9, 7), cf * CFrame.new(1.5, 1.8, 1.5) * CFrame.Angles(math.rad(-18), math.rad(14), math.rad(12)), {
		Name = "RuinedRoofPatch",
		Material = Enum.Material.Slate,
		Color = Palette.RoofRed,
	})
	markDecorative(roofPiece, true)
	table.insert(parts, w1)
	table.insert(parts, w2)
	table.insert(parts, roofPiece)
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
function NarutoProps.StoneArch(cf: CFrame, broken: boolean?): Model
	local parts: { Instance } = {}
	local pL = makePart("Part", Vector3.new(3.2, 13, 3.2), cf * CFrame.new(-5.5, 6.5, 0), {
		Name = "ArchPillarLeft",
		Material = Enum.Material.Concrete,
		Color = Palette.LintelStone,
	})
	local pR = makePart("Part", Vector3.new(3.2, 13, 3.2), cf * CFrame.new(5.5, 6.5, 0), {
		Name = "ArchPillarRight",
		Material = Enum.Material.Concrete,
		Color = Palette.LintelStone,
	})
	local lintel = makePart("Part", Vector3.new(15, 2.8, 3.6), cf * CFrame.new(0, 14.2, 0), {
		Name = "ArchLintel",
		Material = Enum.Material.Concrete,
		Color = Palette.LintelStone,
	})
	table.insert(parts, pL)
	table.insert(parts, pR)
	table.insert(parts, lintel)

	if broken then
		local cap = makePart("Part", Vector3.new(7, 2.6, 3.4), cf * CFrame.new(-3.2, 16.5, 0) * CFrame.Angles(0, 0, math.rad(8)), {
			Name = "ArchBrokenCap",
			Material = Enum.Material.Cobblestone,
			Color = Palette.LightStone,
		})
		markDecorative(cap, true)
		table.insert(parts, cap)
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

			local rebar = makePart("Part", Vector3.new(0.25, 3.2, 0.25), cf * CFrame.new(cx, 15.2, cz) * CFrame.Angles(math.rad(12), 0, math.rad(-8)), {
				Name = "Rebar",
				Material = Enum.Material.Metal,
				Color = Palette.BlackSteel,
			})
			markDecorative(rebar, false)
			table.insert(parts, rebar)
		end
	end

	local slab1 = makePart("Part", Vector3.new(14, 1.1, 12), cf * CFrame.new(0, 7.2, 0), {
		Name = "MidFloorSlab",
		Material = Enum.Material.Concrete,
		Color = Palette.Concrete,
	})
	local slab2 = makePart("Part", Vector3.new(10, 1.0, 9), cf * CFrame.new(-2, 13.6, 0) * CFrame.Angles(0, 0, math.rad(-6)), {
		Name = "TopBrokenSlab",
		Material = Enum.Material.Concrete,
		Color = Palette.Concrete,
	})
	table.insert(parts, slab1)
	table.insert(parts, slab2)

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

	-- Base de rocas fracturadas alrededor del racimo
	for i = 1, 4 do
		local ang = i * (math.pi * 0.5)
		local shard = makePart(
			"Part",
			Vector3.new(4.5, 2.6, 3.8),
			cf * CFrame.new(math.cos(ang) * 3.5, 1.0, math.sin(ang) * 3.5) * CFrame.Angles(math.rad(15), ang, 0),
			{
				Name = "ImpactShard_" .. tostring(i),
				Material = Enum.Material.Rock,
				Color = Palette.RockDark,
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
function NarutoProps.StonePavedStrip(cf: CFrame, width: number): Model
	local parts: { Instance } = {}
	local strip = makePart("Part", Vector3.new(width, 0.34, 6.5), cf * CFrame.new(0, 0.17, 0), {
		Name = "PavedStrip",
		Material = Enum.Material.Cobblestone,
		Color = Palette.CobbleLight,
	})
	markDecorative(strip, false)
	table.insert(parts, strip)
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

return NarutoProps
