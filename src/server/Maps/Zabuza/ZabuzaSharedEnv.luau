--!strict
-- Módulo compartido de entorno para las salas de Zabuza (paredes, salidas, faroles y Terrain/limpieza).
-- Permite que Sala 1 y las 9 salas restantes reutilicen exactamente las mismas reglas de diseño:
--   * Paredes altas al fondo y bajas del lado de la cámara (huecos limpios para puertas y foco).
--   * Salidas con pasillo corto opaco y niebla que tapa el vacío (por preset en CorridorStyles).
--   * Faroles con tope global de luces activas (maxLights <= 5 en sala + <= 3 en puertas = <= 8).
--   * Registro y limpieza automática de bloques de Terrain por cámara.

local NonLinearMapCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local ZabuzaLayout = require(script.Parent:WaitForChild("ZabuzaLayout"))
local ZabuzaProps = require(script.Parent:WaitForChild("ZabuzaProps"))

export type TerrainBox = {
	MinX: number,
	MaxX: number,
	MinY: number,
	MaxY: number,
	MinF: number,
	MaxF: number,
	RestoreWater: boolean?,
}

export type WallKind = "Warehouse" | "Cliff"

export type WallSegmentSpec = {
	X: number,
	F: number,
	YawDeg: number,
	Width: number,
	Height: number,
	Depth: number,
	Kind: WallKind,
	IsRuined: boolean?,
	LitWindows: number?,
	Seed: number?,
}

export type WallTheme = {
	WarehouseWall: Color3?,
	WarehouseTrim: Color3?,
	WarehouseRoof: Color3?,
	CliffRock: Color3?,
	CliffDark: Color3?,
	Moss: Color3?,
	MossLight: Color3?,
}

export type FocalGap = {
	Side: "Back" | "Left" | "Right" | "Entry",
	Min: number,
	Max: number,
}

export type PerimeterWallConfig = {
	Segments: { WallSegmentSpec }?,
	Theme: WallTheme?,
	OffsetFromDeck: number?,
	Depth: number?,
	BackHeight: number?,
	LeftHeight: number?,
	RightHeight: number?,
	EntryHeight: number?,
	DefaultKind: WallKind?,
	FocalGaps: { FocalGap }?,
}

export type CorridorStyle = {
	Enabled: boolean,
	WallColor: Color3?,
	FloorColor: Color3?,
	EndWallColor: Color3?,
	FogColor: Color3?,
}

export type LanternStyle = "Framed" | "StoneToro" | "Candle"

export type LanternSpec = {
	X: number,
	F: number,
	YawDeg: number?,
	WantLight: boolean?,
	Style: LanternStyle?,
	CoreColor: Color3?,
	LightColor: Color3?,
	Brightness: number?,
	Range: number?,
}

local ZabuzaSharedEnv = {}

-- Registro por preset de salas que usan el pasillo corto opaco con niebla tras cada salida.
-- Se irá ampliando conforme se construyan las salas restantes.
ZabuzaSharedEnv.CorridorStyles = {
	Combat_MuelleBastion = {
		Enabled = true,
	},
	Combat_AndamiosAlameda = {
		Enabled = true,
		FloorColor = ZabuzaLayout.Palette.BambooPlankDark,
		WallColor = Color3.fromRGB(68, 80, 68),
		EndWallColor = Color3.fromRGB(30, 44, 42),
		FogColor = Color3.fromRGB(122, 158, 146),
	},
	Combat_PatioCarga = {
		Enabled = true,
		FloorColor = ZabuzaLayout.Palette.VillagePlankDark,
		WallColor = Color3.fromRGB(92, 76, 62),
		EndWallColor = Color3.fromRGB(48, 38, 32),
		FogColor = Color3.fromRGB(168, 146, 118),
	},
	Combat_RotondaPilares = {
		Enabled = true,
		FloorColor = ZabuzaLayout.Palette.DeadwoodRing,
		WallColor = Color3.fromRGB(58, 66, 78),
		EndWallColor = Color3.fromRGB(28, 38, 52),
		FogColor = Color3.fromRGB(118, 146, 178),
	},
	Combat_RuinaQuebrada = {
		Enabled = true,
		FloorColor = ZabuzaLayout.Palette.RuinSlabDark,
		WallColor = Color3.fromRGB(84, 88, 92),
		EndWallColor = Color3.fromRGB(44, 48, 54),
		FogColor = Color3.fromRGB(146, 152, 158),
	},
	Combat_EsclusaTorii = {
		Enabled = true,
		FloorColor = ZabuzaLayout.Palette.SluiceSlabDark,
		WallColor = Color3.fromRGB(62, 82, 92),
		EndWallColor = Color3.fromRGB(28, 46, 56),
		FogColor = Color3.fromRGB(118, 166, 180),
	},
	Event_SantuarioNiebla = {
		Enabled = true,
		FloorColor = ZabuzaLayout.Palette.ShrineStoneDark,
		WallColor = Color3.fromRGB(108, 100, 84),
		EndWallColor = Color3.fromRGB(58, 52, 42),
		FogColor = Color3.fromRGB(186, 174, 144),
	},
	Event_Mercader = {
		Enabled = true,
		FloorColor = ZabuzaLayout.Palette.MerchantWoodDark,
		WallColor = Color3.fromRGB(98, 68, 62),
		EndWallColor = Color3.fromRGB(52, 34, 32),
		FogColor = Color3.fromRGB(168, 128, 118),
	},
	Event_RefugioAliado = {
		Enabled = true,
		FloorColor = ZabuzaLayout.Palette.CabinWoodDeck,
		WallColor = Color3.fromRGB(92, 72, 58),
		EndWallColor = Color3.fromRGB(48, 36, 30),
		FogColor = Color3.fromRGB(164, 142, 120),
	},
	Event_AlmacenReliquias = {
		Enabled = true,
		FloorColor = ZabuzaLayout.Palette.VaultStoneDark,
		WallColor = Color3.fromRGB(70, 80, 92),
		EndWallColor = Color3.fromRGB(34, 42, 54),
		FogColor = Color3.fromRGB(134, 152, 170),
	},
} :: { [string]: CorridorStyle }

local activeChamberTerrainBoxes: { [Model]: { TerrainBox } } = setmetatable({}, { __mode = "k" }) :: any

local function fillTerrainBlock(
	origin: Vector3,
	xMin: number,
	xMax: number,
	yMin: number,
	yMax: number,
	fMin: number,
	fMax: number,
	mat: Enum.Material
)
	local cx = (xMin + xMax) * 0.5
	local cy = (yMin + yMax) * 0.5
	local cf = (fMin + fMax) * 0.5
	local size = Vector3.new(math.abs(xMax - xMin), math.abs(yMax - yMin), math.abs(fMax - fMin))
	workspace.Terrain:FillBlock(CFrame.new(ZabuzaLayout.ToWorld(origin, cx, cy, cf)), size, mat)
end

local function applyWallTheme(model: Model, theme: WallTheme?)
	if not theme then
		return
	end
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			if theme.WarehouseWall and desc.Name == "WarehouseTimberBody" then
				desc.Color = theme.WarehouseWall
			elseif theme.WarehouseTrim and (string.sub(desc.Name, 1, 14) == "WarehouseBeam_" or desc.Name == "WarehouseTieBeam" or desc.Name == "WarehouseEaveBeam" or desc.Name == "WarehouseDiagBrace" or desc.Name == "WarehouseHoistBeam" or desc.Name == "WarehouseWindowFrame") then
				desc.Color = theme.WarehouseTrim
			elseif theme.WarehouseRoof and (desc.Name == "WarehouseRoofFront" or desc.Name == "RuinedGableSlope" or desc.Name == "RuinedRoofStep") then
				desc.Color = theme.WarehouseRoof
			elseif theme.CliffRock and (desc.Name == "CliffMassMain" or desc.Name == "CliffCrownBevel" or desc.Name == "WarehouseLedge") then
				desc.Color = theme.CliffRock
			elseif theme.CliffDark and (desc.Name == "CliffBaseStrata" or desc.Name == "CliffShoulder" or desc.Name == "WarehouseStoneBase" or desc.Name == "WarehouseRoofBack") then
				desc.Color = theme.CliffDark
			elseif theme.Moss and (desc.Name == "CliffMossCrown" or desc.Name == "WarehouseRoofMoss" or desc.Name == "RuinedRoofMoss" or desc.Name == "WarehouseLedgeMoss") then
				desc.Color = theme.Moss
			elseif theme.MossLight and desc.Name == "CliffMossLedge" then
				desc.Color = theme.MossLight
			end
		end
	end
end

local function getBaySide(bay: ZabuzaLayout.DoorBayDef): string
	if bay.Side then
		return bay.Side
	end
	if math.abs(bay.YawDeg - 90) < 10 then
		return "Left"
	elseif math.abs(bay.YawDeg + 90) < 10 then
		return "Right"
	end
	return "Front"
end

-- Resta una lista de intervalos huecos [gMin, gMax] de un tramo [startPos, endPos]
local function subtractGaps(startPos: number, endPos: number, gaps: { { Min: number, Max: number } }): { { Min: number, Max: number } }
	local sorted = table.clone(gaps)
	table.sort(sorted, function(a, b)
		return a.Min < b.Min
	end)
	local result: { { Min: number, Max: number } } = {}
	local cursor = startPos
	for _, g in ipairs(sorted) do
		if g.Max <= cursor then
			continue
		end
		if g.Min > cursor then
			local segEnd = math.min(endPos, g.Min)
			if segEnd - cursor >= 6 then
				table.insert(result, { Min = cursor, Max = segEnd })
			end
		end
		cursor = math.max(cursor, g.Max)
		if cursor >= endPos then
			break
		end
	end
	if endPos - cursor >= 6 then
		table.insert(result, { Min = cursor, Max = endPos })
	end
	return result
end

--------------------------------------------------------------------
-- 1. PAREDES PERIMETRALES COMPARTIDAS
--------------------------------------------------------------------
function ZabuzaSharedEnv.BuildPerimeterWalls(
	orig: Vector3,
	z: ZabuzaLayout.ZoneDef,
	parent: Instance,
	config: PerimeterWallConfig
): Folder
	local deckY = ZabuzaLayout.DECK_Y
	local wallsFolder = Instance.new("Folder")
	wallsFolder.Name = "PerimeterWalls"
	wallsFolder.Parent = parent

	local function spawnSegment(spec: WallSegmentSpec)
		local cf = ZabuzaLayout.ToCFrame(orig, spec.X, deckY, spec.F, spec.YawDeg)
		local model = if spec.Kind == "Warehouse"
			then ZabuzaProps.SwampWarehouseWall(cf, spec.Width, spec.Height, spec.Depth, spec.IsRuined, spec.LitWindows)
			else ZabuzaProps.SwampMossyCliffBlock(cf, spec.Width, spec.Height, spec.Depth, spec.Seed or 1)
		applyWallTheme(model, config.Theme)
		model.Parent = wallsFolder
	end

	-- Modo explícito: respeta exactamente cada bloque definido (usado por Sala 1 y salas hero)
	if config.Segments and #config.Segments > 0 then
		for _, spec in ipairs(config.Segments) do
			spawnSegment(spec)
		end
		return wallsFolder
	end

	-- Modo automático para salas Rect/Circle futuras (respeta DoorBays y FocalGaps)
	local offset = config.OffsetFromDeck or 16
	local depth = config.Depth or 18
	local backH = config.BackHeight or 34
	local leftH = config.LeftHeight or 24
	local rightH = config.RightHeight or 11
	local entryH = config.EntryHeight or 9.5
	local kind: WallKind = config.DefaultKind or "Cliff"

	local backGaps: { { Min: number, Max: number } } = {}
	local leftGaps: { { Min: number, Max: number } } = {}
	local rightGaps: { { Min: number, Max: number } } = {}
	local entryGaps: { { Min: number, Max: number } } = {}

	for _, bay in ipairs(z.DoorBays) do
		local side = getBaySide(bay)
		local pad = bay.Width * 0.5 + 11
		if side == "Left" then
			table.insert(leftGaps, { Min = bay.F - pad, Max = bay.F + pad })
		elseif side == "Right" then
			table.insert(rightGaps, { Min = bay.F - pad, Max = bay.F + pad })
		else
			table.insert(backGaps, { Min = bay.X - pad, Max = bay.X + pad })
		end
	end

	if config.FocalGaps then
		for _, fg in ipairs(config.FocalGaps) do
			local target = if fg.Side == "Back" then backGaps
				elseif fg.Side == "Left" then leftGaps
				elseif fg.Side == "Right" then rightGaps
				else entryGaps
			table.insert(target, { Min = fg.Min, Max = fg.Max })
		end
	end

	local seedIdx = 1
	local backF = z.MaxF + offset + depth * 0.5
	local entryF = z.MinF - offset - depth * 0.5
	local leftX = z.MinX - offset - depth * 0.5
	local rightX = z.MaxX + offset + depth * 0.5

	for _, seg in ipairs(subtractGaps(z.MinX - offset, z.MaxX + offset, backGaps)) do
		seedIdx += 1
		spawnSegment({ X = (seg.Min + seg.Max) * 0.5, F = backF, YawDeg = 0, Width = seg.Max - seg.Min, Height = backH, Depth = depth, Kind = kind, Seed = seedIdx })
	end
	for _, seg in ipairs(subtractGaps(z.MinX - offset, z.MaxX + offset, entryGaps)) do
		seedIdx += 1
		spawnSegment({ X = (seg.Min + seg.Max) * 0.5, F = entryF, YawDeg = 180, Width = seg.Max - seg.Min, Height = entryH, Depth = depth, Kind = kind, IsRuined = true, Seed = seedIdx })
	end
	for _, seg in ipairs(subtractGaps(z.MinF - offset, z.MaxF + offset, leftGaps)) do
		seedIdx += 1
		local midF = (seg.Min + seg.Max) * 0.5
		local h = if midF > z.CenterF then math.min(backH, leftH + 8) else math.max(entryH + 2, leftH - 6)
		spawnSegment({ X = leftX, F = midF, YawDeg = 90, Width = seg.Max - seg.Min, Height = h, Depth = depth, Kind = kind, IsRuined = true, Seed = seedIdx })
	end
	for _, seg in ipairs(subtractGaps(z.MinF - offset, z.MaxF + offset, rightGaps)) do
		seedIdx += 1
		local midF = (seg.Min + seg.Max) * 0.5
		local h = if midF > z.CenterF then math.min(backH - 4, rightH + 14) else rightH
		spawnSegment({ X = rightX, F = midF, YawDeg = -90, Width = seg.Max - seg.Min, Height = h, Depth = depth, Kind = kind, IsRuined = true, Seed = seedIdx })
	end

	return wallsFolder
end

--------------------------------------------------------------------
-- 2. SALIDAS / PASILLOS CORTOS COMPARTIDOS
--------------------------------------------------------------------
function ZabuzaSharedEnv.BuildExitCorridor(
	cf: CFrame,
	width: number,
	dropToWater: number,
	offerAccentColor: Color3?,
	presetId: string
): Model
	local style = ZabuzaSharedEnv.CorridorStyles[presetId]
	local useCorridor = (style ~= nil and style.Enabled == true)
	local model = ZabuzaProps.ConnectingBridgeSpan(cf, width, 78, dropToWater, offerAccentColor, useCorridor)

	if useCorridor and style then
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") then
				if style.WallColor and desc.Name == "CorridorSideWall" then
					desc.Color = style.WallColor
				elseif style.FloorColor and desc.Name == "CorridorFloor" then
					desc.Color = style.FloorColor
				elseif style.EndWallColor and desc.Name == "CorridorEndWall" then
					desc.Color = style.EndWallColor
				elseif style.FogColor and string.sub(desc.Name, 1, 16) == "CorridorFogVeil_" then
					desc.Color = style.FogColor
				end
			end
		end
	end

	return model
end

--------------------------------------------------------------------
-- 3. FAROLES COMPARTIDOS CON TOPE GLOBAL DE LUCES
--------------------------------------------------------------------
function ZabuzaSharedEnv.PlaceRoomLanterns(
	orig: Vector3,
	deckY: number,
	parent: Instance,
	specs: { LanternSpec },
	maxLights: number?
): number
	local limit = if maxLights ~= nil then maxLights else 5
	local lightsUsed = 0

	for _, spec in ipairs(specs) do
		local grantLight = (spec.WantLight == true) and (lightsUsed < limit)
		if grantLight then
			lightsUsed += 1
		end
		local cf = ZabuzaLayout.ToCFrame(orig, spec.X, deckY, spec.F, spec.YawDeg or 0)
		local style: LanternStyle = spec.Style or "Framed"
		local lanternModel: Model
		if style == "StoneToro" then
			local glow = spec.CoreColor or Color3.fromRGB(255, 222, 148)
			lanternModel = NonLinearMapCore.BuildStoneLanternToro(
				cf,
				1.05,
				ZabuzaLayout.Palette.ShrineStoneLight,
				ZabuzaLayout.Palette.ShrineStoneDark,
				glow,
				grantLight
			)
		else
			lanternModel = ZabuzaProps.SwampFramedLantern(cf, grantLight)
			if spec.CoreColor then
				local core = lanternModel:FindFirstChild("LanternGlowCore", true)
				if core and core:IsA("BasePart") then
					core.Color = spec.CoreColor
				end
			end
		end

		if grantLight then
			local light = lanternModel:FindFirstChildWhichIsA("PointLight", true)
			if light then
				if spec.LightColor then
					light.Color = spec.LightColor
				end
				local maxB = if style == "StoneToro" then 0.85 else 0.95
				if spec.Brightness ~= nil then
					light.Brightness = math.min(maxB, spec.Brightness)
				else
					light.Brightness = math.min(maxB, light.Brightness)
				end
				if spec.Range ~= nil then
					light.Range = spec.Range
				end
			end
		end

		lanternModel:SetAttribute("LanternStyle", style)
		lanternModel.Parent = parent
	end

	return lightsUsed
end

--------------------------------------------------------------------
-- 4. REGISTRO Y LIMPIEZA SEGURA DE TERRAIN POR SALA
--------------------------------------------------------------------
function ZabuzaSharedEnv.TrackTerrainBox(stage: Model, box: TerrainBox)
	local list = activeChamberTerrainBoxes[stage]
	if not list then
		list = {}
		activeChamberTerrainBoxes[stage] = list
	end
	table.insert(list, box)
end

function ZabuzaSharedEnv.ClearChamberTerrain(stage: Model, orig: Vector3)
	local boxes = activeChamberTerrainBoxes[stage]
	if not boxes or #boxes == 0 then
		activeChamberTerrainBoxes[stage] = nil
		return
	end
	local waterY = ZabuzaLayout.WATER_Y
	local margin = 6 -- margen extra para voxelización de 4 studs
	for _, box in ipairs(boxes) do
		local x0 = box.MinX - margin
		local x1 = box.MaxX + margin
		local f0 = box.MinF - margin
		local f1 = box.MaxF + margin
		local topY = math.max(waterY + 4, box.MaxY + margin)
		if box.RestoreWater == false then
			local botY = math.min(waterY - 12, box.MinY - 4)
			-- Respeta límites exactos (múltiplos de 4 studs) para no comer el agua base del muelle
			fillTerrainBlock(orig, box.MinX, box.MaxX, botY, topY, box.MinF, box.MaxF, Enum.Material.Air)
		else
			fillTerrainBlock(orig, x0, x1, waterY, topY, f0, f1, Enum.Material.Air)
			fillTerrainBlock(orig, x0, x1, waterY - 12, waterY, f0, f1, Enum.Material.Water)
		end
	end
	activeChamberTerrainBoxes[stage] = nil
end

function ZabuzaSharedEnv.FillChamberWater(
	stage: Model,
	orig: Vector3,
	x0: number,
	x1: number,
	f0: number,
	f1: number,
	depth: number?,
	clearToAirOnExit: boolean?
)
	local waterY = ZabuzaLayout.WATER_Y
	local d = depth or 12
	fillTerrainBlock(orig, x0, x1, waterY - d, waterY, f0, f1, Enum.Material.Water)
	ZabuzaSharedEnv.TrackTerrainBox(stage, {
		MinX = x0,
		MaxX = x1,
		MinY = waterY - d,
		MaxY = waterY,
		MinF = f0,
		MaxF = f1,
		RestoreWater = not (clearToAirOnExit == true),
	})
end

return ZabuzaSharedEnv
