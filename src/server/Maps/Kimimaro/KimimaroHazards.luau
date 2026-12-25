--!strict
-- Trampas interactivas ligeras del Bosque de Kimimaro (sin efectos ambientales ni emisores continuos):
--   1. Parches de espinas óseas latentes (Sawarabi): se activan al pisarlos, telegrafían 0.65 s,
--      brotan púas de hueso con polvo puntual (Rate = 0) y se limpian sin dejar piezas colgadas.
--   2. Kunais con papel bomba (爆 en ambas caras): SIN luz ni chispas en reposo; se arman solo
--      cuando el jugador entra en rango y se destruyen por completo tras detonar.
--   3. Brotes de helecho óseo (Sawarabi no Mai): cadencia tranquila (5.5 s), 0 luces dinámicas,
--      Raycast filtrado a Structures para apoyarse sobre el montículo del jefe y separación mínima.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local KimimaroLayout = require(script.Parent:WaitForChild("KimimaroLayout"))
local Palette = KimimaroLayout.Palette

local KimimaroHazards = {}

-- Slots opcionales de audio posicional (vacíos hasta cargar SoundIds verificados).
KimimaroHazards.Sounds = {
	BoneCrack = "",
	BoneErupt = "",
	PaperBombFuse = "",
	PaperBombBlast = "",
}

export type PatchPos = {
	X: number,
	F: number,
}

-- Posiciones seguras de parches de espinas (lejos de EntryF, TrailStrip central y DoorBays)
local TEMPLATE_BONE_PATCHES: { [string]: { PatchPos } } = {
	Combat_ClaroFlores = {
		{ X = -26, F = 44 },
		{ X = 26, F = 72 },
	},
	Combat_AvenidaCostillas = {
		{ X = -20, F = 58 },
		{ X = 20, F = 96 },
	},
	Combat_SantuarioHuesos = {
		{ X = -34, F = 46 },
		{ X = 34, F = 46 },
		{ X = -24, F = 82 },
	},
	Combat_BarrancoQuebrado = {
		{ X = -24, F = 48 },
		{ X = 24, F = 74 },
	},
	Combat_ArboledaBambu = {
		{ X = -22, F = 50 },
		{ X = 22, F = 86 },
	},
}

local SAWARABI_ENABLED_TEMPLATES: { [string]: boolean } = {
	Combat_ClaroFlores = true,
	Combat_AvenidaCostillas = true,
	Combat_SantuarioHuesos = true,
	Combat_BarrancoQuebrado = true,
	Boss_KimimaroAltar = true,
}

local stageChamberTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function makePart(size: Vector3, cf: CFrame, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in pairs(props) do
			(p :: any)[k] = v
		end
	end
	return p
end

local function makeWedge(size: Vector3, cf: CFrame, props: { [string]: any }?): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	if props then
		for k, v in pairs(props) do
			(p :: any)[k] = v
		end
	end
	return p
end

local function markDecor(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

local function playOptionalSound(soundKey: string, pos: Vector3, volume: number?)
	local id = (KimimaroHazards.Sounds :: { [string]: string })[soundKey]
	if not id or id == "" then
		return
	end
	local tempHolder = makePart(Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), {
		Name = "KimimaroSfxAnchor",
		Transparency = 1,
	})
	markDecor(tempHolder)
	tempHolder.Parent = workspace

	local sound = Instance.new("Sound")
	sound.Name = "KimimaroSfx_" .. soundKey
	sound.SoundId = id
	sound.Volume = volume or 0.5
	sound.RollOffMaxDistance = 150
	sound.Parent = tempHolder
	sound:Play()

	task.delay(4.0, function()
		if tempHolder.Parent then
			tempHolder:Destroy()
		end
	end)
end

local function damagePlayerSafe(player: Player, amount: number, minHp: number?)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not hum or hum.Health <= 0 then
		return
	end
	if minHp then
		hum.Health = math.max(minHp, hum.Health - amount)
	else
		hum:TakeDamage(amount)
	end
end

local function pushBody(root: BasePart, dir: Vector3, speed: number, upLift: number)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	else
		flat = flat.Unit
	end
	pcall(function()
		root.AssemblyLinearVelocity = flat * speed + Vector3.new(0, upLift, 0)
	end)
end

local function emitBurst(parent: Instance, color: Color3, sizeStart: number, count: number, speedMin: number, speedMax: number, life: number)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeStart),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(life * 0.6, life)
	pe.Speed = NumberRange.new(speedMin, speedMax)
	pe.SpreadAngle = Vector2.new(120, 120)
	pe.Rate = 0
	pe.Parent = parent
	pe:Emit(count)
end

local function applyAoE(center: Vector3, radius: number, playerDmg: number, enemyDmg: number, knockSpeed: number)
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if root then
			local delta = root.Position - center
			local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			if flatDist <= radius and math.abs(delta.Y) <= 12 then
				damagePlayerSafe(p, playerDmg, 1)
				pushBody(root, delta, knockSpeed, 16)
			end
		end
	end

	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if enemiesFolder then
		for _, enemy in ipairs(enemiesFolder:GetChildren()) do
			if enemy:IsA("Model") then
				local eHum = enemy:FindFirstChildOfClass("Humanoid")
				local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
				if eHum and eHum.Health > 0 and eRoot and eRoot:IsA("BasePart") then
					local delta = eRoot.Position - center
					local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
					if flatDist <= radius and math.abs(delta.Y) <= 12 then
						eHum:TakeDamage(enemyDmg)
						pushBody(eRoot, delta, knockSpeed * 0.8, 12)
					end
				end
			end
		end
	end
end

local function fadeAndDestroy(inst: BasePart, duration: number)
	local tw = TweenService:Create(inst, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Once(function()
		if inst.Parent then
			inst:Destroy()
		end
	end)
end

local function buildBoneClusterModel(centerPos: Vector3, scale: number): Model
	local m = Instance.new("Model")
	m.Name = "EruptingBoneCluster"
	local cf = CFrame.new(centerPos)
	local specs = {
		{ Off = Vector3.new(0, 0, 0), W = 2.0 * scale, H = 9.0 * scale, Tilt = Vector3.new(6, 0, -4) },
		{ Off = Vector3.new(-2.0 * scale, 0, 1.0 * scale), W = 1.45 * scale, H = 6.2 * scale, Tilt = Vector3.new(-16, 20, 22) },
		{ Off = Vector3.new(2.0 * scale, 0, -0.9 * scale), W = 1.55 * scale, H = 6.8 * scale, Tilt = Vector3.new(14, -24, -20) },
	}
	for i, sp in ipairs(specs) do
		local spike = makeWedge(
			Vector3.new(sp.W, sp.H, sp.W),
			cf * CFrame.new(sp.Off + Vector3.new(0, sp.H * 0.5, 0))
				* CFrame.Angles(math.rad(sp.Tilt.X), math.rad(sp.Tilt.Y), math.rad(sp.Tilt.Z)),
			{
				Name = "BoneSpike_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = if i == 1 then Palette.BoneIvory else Palette.BoneMid,
			}
		)
		markDecor(spike)
		spike.Parent = m
	end
	m.WorldPivot = cf
	return m
end

function KimimaroHazards.StopChamber(stage: Model)
	stageChamberTokens[stage] = (stageChamberTokens[stage] or 0) + 1
end

function KimimaroHazards.StopAll(stage: Model)
	stageChamberTokens[stage] = (stageChamberTokens[stage] or 0) + 1
end

--------------------------------------------------------------------
-- 1. PARCHES DE ESPINAS ÓSEAS LATENTES (holgura >= 0.14 studs, sin z-fighting)
--------------------------------------------------------------------
type BonePatchState = {
	Pos: Vector3,
	Radius: number,
	BaseRing: Part,
	InnerPlate: Part,
	State: "Armed" | "Telegraph" | "Spent",
	EruptAt: number,
}

local function buildBonePatches(orig: Vector3, z: KimimaroLayout.ZoneDef, hazardsFolder: Folder): { BonePatchState }
	local groundY = KimimaroLayout.GROUND_Y
	local defs = TEMPLATE_BONE_PATCHES[z.Id]
	local list: { BonePatchState } = {}
	if not defs then
		return list
	end

	for i, pt in ipairs(defs) do
		local worldPos = KimimaroLayout.ToWorld(orig, pt.X, groundY, pt.F)
		local cf = CFrame.new(worldPos)

		-- BoneSnareRing top = +0.44 | BoneSnareCore top = +0.62 (separación 0.18 studs, cero z-fighting)
		local baseRing = makePart(Vector3.new(0.44, 10.6, 10.6), cf * CFrame.new(0, 0.22, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BoneSnareRing_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Rock,
			Color = Palette.MossStoneDark,
		})
		local innerPlate = makePart(Vector3.new(0.20, 8.2, 8.2), cf * CFrame.new(0, 0.52, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BoneSnareCore_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.BoneJoint,
		})
		markDecor(baseRing)
		markDecor(innerPlate)
		baseRing.Parent = hazardsFolder
		innerPlate.Parent = hazardsFolder

		table.insert(list, {
			Pos = worldPos,
			Radius = 5.4,
			BaseRing = baseRing,
			InnerPlate = innerPlate,
			State = "Armed",
			EruptAt = 0,
		})
	end

	return list
end

local function eruptBonePatch(patch: BonePatchState, hazardsFolder: Folder)
	patch.State = "Spent"
	playOptionalSound("BoneErupt", patch.Pos, 0.65)

	local startCf = CFrame.new(patch.Pos + Vector3.new(0, -6.5, 0))
	local upCf = CFrame.new(patch.Pos + Vector3.new(0, -0.2, 0))
	local cluster = buildBoneClusterModel(patch.Pos + Vector3.new(0, -6.5, 0), 1.0)
	cluster.Parent = hazardsFolder

	local dustHost = makePart(Vector3.new(1, 1, 1), CFrame.new(patch.Pos + Vector3.new(0, 0.6, 0)), {
		Name = "BoneDustHost",
		Transparency = 1,
	})
	markDecor(dustHost)
	dustHost.Parent = hazardsFolder
	emitBurst(dustHost, Palette.BoneMid, 1.4, 14, 6, 16, 0.65)
	task.delay(0.85, function()
		if dustHost.Parent then
			dustHost:Destroy()
		end
	end)

	local alpha = Instance.new("NumberValue")
	local conn = alpha:GetPropertyChangedSignal("Value"):Connect(function()
		if cluster.Parent then
			cluster:PivotTo(startCf:Lerp(upCf, alpha.Value))
		end
	end)
	local riseTw = TweenService:Create(alpha, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
	riseTw:Play()
	riseTw.Completed:Once(function()
		conn:Disconnect()
		alpha:Destroy()
		task.delay(0.55, function()
			if cluster.Parent then
				for _, desc in ipairs(cluster:GetDescendants()) do
					if desc:IsA("BasePart") then
						fadeAndDestroy(desc, 0.45)
					end
				end
				task.delay(0.5, function()
					if cluster.Parent then
						cluster:Destroy()
					end
				end)
			end
		end)
	end)

	applyAoE(patch.Pos, patch.Radius + 1.4, 12, 30, 26)

	patch.InnerPlate.Color = Palette.CliffShade
	patch.BaseRing.Transparency = 0.45
	patch.InnerPlate.Transparency = 0.50
end

--------------------------------------------------------------------
-- 2. KUNAIS CON PAPEL BOMBA (爆 — sin luz ni chispas en reposo)
--------------------------------------------------------------------
type PaperBombState = {
	Model: Model,
	Pos: Vector3,
	Tag: Part,
	OuterRing: Part,
	InnerFill: Part,
	Armed: boolean,
	ArmedAt: number,
	DetonateAt: number,
	Detonated: boolean,
}

local function attachSealGui(tag: Part, face: Enum.NormalId)
	local sGui = Instance.new("SurfaceGui")
	sGui.Face = face
	sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sGui.PixelsPerStud = 36
	sGui.LightInfluence = 0.25
	sGui.Parent = tag

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(246, 232, 196)
	bg.BorderSizePixel = 0
	bg.Parent = sGui

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(196, 36, 32)
	stroke.Thickness = 4
	stroke.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0.9, 0.85)
	lbl.Position = UDim2.fromScale(0.05, 0.08)
	lbl.BackgroundTransparency = 1
	lbl.TextScaled = true
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextColor3 = Color3.fromRGB(196, 28, 28)
	lbl.Text = "爆"
	lbl.Parent = bg
end

local function getPaperBombPositions(z: KimimaroLayout.ZoneDef): { { number } }
	if z.Category == "Event" then
		return {}
	end
	if z.Category == "Boss" then
		return { { -38, 56 }, { 38, 56 }, { -34, 100 }, { 34, 100 } }
	end
	if z.Shape == "Circle" then
		return { { -34, 48 }, { 34, 48 }, { -28, 86 }, { 28, 86 } }
	end
	local midF = z.CenterF
	local edgeX = math.max(16, (z.MaxX - z.MinX) * 0.5 - 12)
	return {
		{ -edgeX, midF - 14 },
		{ edgeX, midF - 8 },
		{ -edgeX + 4, midF + 22 },
		{ edgeX - 4, midF + 20 },
	}
end

local function buildPaperBombs(orig: Vector3, z: KimimaroLayout.ZoneDef, hazardsFolder: Folder): { PaperBombState }
	local groundY = KimimaroLayout.GROUND_Y
	local bombs: { PaperBombState } = {}

	for i, pt in ipairs(getPaperBombPositions(z)) do
		local bModel = Instance.new("Model")
		bModel.Name = "PaperBombKunai_" .. tostring(i)
		bModel.Parent = hazardsFolder

		local worldPos = KimimaroLayout.ToWorld(orig, pt[1], groundY, pt[2])
		local cf = CFrame.new(worldPos)
		local kunaiCf = cf * CFrame.new(0, 1.35, 0) * CFrame.Angles(math.rad(-20), math.rad(i * 42), math.rad(14))

		local blade = makePart(Vector3.new(0.54, 2.5, 0.18), kunaiCf * CFrame.new(0, -0.45, 0), {
			Name = "KunaiBlade",
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(54, 60, 68),
		})
		local grip = makePart(Vector3.new(0.28, 1.25, 0.28), kunaiCf * CFrame.new(0, 1.4, 0), {
			Name = "KunaiGrip",
			Material = Enum.Material.Fabric,
			Color = Color3.fromRGB(224, 222, 218),
		})
		local tag = makePart(Vector3.new(1.3, 2.35, 0.12), kunaiCf * CFrame.new(0.55, 1.0, 0.35) * CFrame.Angles(math.rad(12), math.rad(25), math.rad(-10)), {
			Name = "PaperSealTag",
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(246, 232, 196),
		})
		attachSealGui(tag, Enum.NormalId.Front)
		attachSealGui(tag, Enum.NormalId.Back)

		-- BlastOuterRing top = +0.72 | BlastInnerFill top = +0.90 (único plano Y, cero z-fighting con otras marcas)
		local outerRing = makePart(Vector3.new(0.16, 21, 21), cf * CFrame.new(0, 0.64, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BlastOuterRing",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(244, 72, 48),
			Transparency = 1,
		})
		local innerFill = makePart(Vector3.new(0.16, 2, 2), cf * CFrame.new(0, 0.82, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BlastInnerFill",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 134, 48),
			Transparency = 1,
		})

		for _, part in ipairs({ blade, grip, tag, outerRing, innerFill }) do
			markDecor(part)
			part.Parent = bModel
		end

		table.insert(bombs, {
			Model = bModel,
			Pos = worldPos,
			Tag = tag,
			OuterRing = outerRing,
			InnerFill = innerFill,
			Armed = false,
			ArmedAt = 0,
			DetonateAt = 0,
			Detonated = false,
		})
	end

	return bombs
end

local function detonatePaperBomb(bomb: PaperBombState, hazardsFolder: Folder)
	if bomb.Detonated then
		return
	end
	bomb.Detonated = true
	playOptionalSound("PaperBombBlast", bomb.Pos, 0.65)

	local fireball = makePart(Vector3.new(4, 4, 4), CFrame.new(bomb.Pos + Vector3.new(0, 2.0, 0)), {
		Name = "PaperBombFireball",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 128, 42),
		Transparency = 0.16,
	})
	local shockRing = makePart(Vector3.new(0.30, 4, 4), CFrame.new(bomb.Pos + Vector3.new(0, 0.96, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PaperBombShockRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 192, 92),
		Transparency = 0.28,
	})
	markDecor(fireball)
	markDecor(shockRing)
	fireball.Parent = hazardsFolder
	shockRing.Parent = hazardsFolder

	emitBurst(fireball, Color3.fromRGB(255, 132, 42), 2.4, 18, 12, 28, 0.55)
	emitBurst(fireball, Color3.fromRGB(64, 58, 56), 2.8, 12, 5, 16, 0.90)

	TweenService:Create(fireball, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(20, 20, 20),
		Transparency = 1,
	}):Play()
	TweenService:Create(shockRing, TweenInfo.new(0.44, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.24, 24, 24),
		Transparency = 1,
	}):Play()

	applyAoE(bomb.Pos, 10.5, 13, 32, 34)

	-- BombScorchMark top = +0.48 (separado de BlastOuterRing +0.72 y SawarabiWarnOuter +1.06)
	local scorch = makePart(Vector3.new(0.24, 9.5, 9.5), CFrame.new(bomb.Pos + Vector3.new(0, 0.36, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BombScorchMark",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Color3.fromRGB(38, 34, 32),
		Transparency = 0.28,
	})
	markDecor(scorch)
	scorch.Parent = hazardsFolder
	task.delay(3.5, function()
		if scorch.Parent then
			fadeAndDestroy(scorch, 0.8)
		end
	end)

	bomb.Model:Destroy()
	task.delay(1.05, function()
		if fireball.Parent then fireball:Destroy() end
		if shockRing.Parent then shockRing:Destroy() end
	end)
end

--------------------------------------------------------------------
-- 3. BROTES DE HELECHO ÓSEO (Sawarabi no Mai — cadencia calmada 5.5 s, 0 luces)
--------------------------------------------------------------------
local function triggerSawarabiBurst(
	stage: Model,
	token: number,
	orig: Vector3,
	z: KimimaroLayout.ZoneDef,
	hazardsFolder: Folder,
	avoidPositions: { Vector3 }
)
	if stageChamberTokens[stage] ~= token or not hazardsFolder.Parent then
		return
	end
	local groundY = KimimaroLayout.GROUND_Y
	local rx = if z.Shape == "Circle" and z.Radius then z.Radius * 0.48 else (z.MaxX - z.MinX) * 0.34
	local minF = z.EntryF + 24
	local maxF = if z.Shape == "Circle" and z.Radius then z.CenterF + z.Radius * 0.40 else z.MaxF - 24
	if maxF <= minF then
		return
	end

	local minSpacing = 24 -- mayor que el diámetro del aviso (17.5)
	local groundPos = KimimaroLayout.ToWorld(orig, 0, groundY, z.CenterF)
	for _ = 1, 14 do
		local dropX = (math.random() * 2 - 1) * rx
		local dropF = minF + math.random() * (maxF - minF)
		local candidate = KimimaroLayout.ToWorld(orig, dropX, groundY, dropF)
		local tooClose = false
		for _, other in ipairs(avoidPositions) do
			local dx = candidate.X - other.X
			local dz = candidate.Z - other.Z
			if math.sqrt(dx * dx + dz * dz) < minSpacing then
				tooClose = true
				break
			end
		end
		groundPos = candidate
		if not tooClose then
			break
		end
	end
	table.insert(avoidPositions, groundPos)

	-- Raycast filtrado a Structures para apoyar el aviso justo encima de elevaciones (ej. MossyEarthMound)
	local chamberInst = hazardsFolder.Parent
	local structs = if chamberInst then chamberInst:FindFirstChild("Structures") else nil
	if structs then
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { structs }
		local hit = workspace:Raycast(Vector3.new(groundPos.X, groundY + 24, groundPos.Z), Vector3.new(0, -30, 0), rp)
		if hit then
			groundPos = Vector3.new(groundPos.X, hit.Position.Y, groundPos.Z)
		end
	end

	-- SawarabiWarnOuter top = +1.06 | SawarabiWarnFill top = +1.24 (separación 0.18 studs)
	local outer = makePart(Vector3.new(0.16, 17.5, 17.5), CFrame.new(groundPos + Vector3.new(0, 0.98, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "SawarabiWarnOuter",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Palette.BoneIvory,
		Transparency = 0.56,
	})
	local fill = makePart(Vector3.new(0.16, 2.0, 2.0), CFrame.new(groundPos + Vector3.new(0, 1.16, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "SawarabiWarnFill",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(224, 96, 68),
		Transparency = 0.54,
	})
	markDecor(outer)
	markDecor(fill)
	outer.Parent = hazardsFolder
	fill.Parent = hazardsFolder

	TweenService:Create(fill, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.16, 17.2, 17.2),
		Transparency = 0.36,
	}):Play()
	playOptionalSound("BoneCrack", groundPos, 0.45)

	task.wait(1.1)
	if stageChamberTokens[stage] ~= token or not hazardsFolder.Parent then
		outer:Destroy()
		fill:Destroy()
		return
	end

	outer:Destroy()
	fill:Destroy()

	playOptionalSound("BoneErupt", groundPos, 0.65)
	local startCf = CFrame.new(groundPos + Vector3.new(0, -8.0, 0))
	local upCf = CFrame.new(groundPos + Vector3.new(0, -0.2, 0))
	local cluster = buildBoneClusterModel(groundPos + Vector3.new(0, -8.0, 0), 1.25)
	cluster.Parent = hazardsFolder

	local dustHost = makePart(Vector3.new(1, 1, 1), CFrame.new(groundPos + Vector3.new(0, 0.7, 0)), {
		Name = "SawarabiDustHost",
		Transparency = 1,
	})
	markDecor(dustHost)
	dustHost.Parent = hazardsFolder
	emitBurst(dustHost, Palette.BoneMid, 1.8, 14, 7, 18, 0.65)

	local alpha = Instance.new("NumberValue")
	local conn = alpha:GetPropertyChangedSignal("Value"):Connect(function()
		if cluster.Parent then
			cluster:PivotTo(startCf:Lerp(upCf, alpha.Value))
		end
	end)
	local riseTw = TweenService:Create(alpha, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
	riseTw:Play()
	riseTw.Completed:Wait()
	conn:Disconnect()
	alpha:Destroy()

	applyAoE(groundPos, 8.8, 12, 32, 28)

	task.delay(0.9, function()
		if dustHost.Parent then
			dustHost:Destroy()
		end
		if cluster.Parent then
			for _, desc in ipairs(cluster:GetDescendants()) do
				if desc:IsA("BasePart") then
					fadeAndDestroy(desc, 0.45)
				end
			end
			task.delay(0.5, function()
				if cluster.Parent then
					cluster:Destroy()
				end
			end)
		end
	end)
end

--------------------------------------------------------------------
-- 4. ORQUESTADOR POR CÁMARA (1 solo loop cancelable por token)
--------------------------------------------------------------------
function KimimaroHazards.StartForChamber(stage: Model, chamber: Model, z: KimimaroLayout.ZoneDef)
	local token = (stageChamberTokens[stage] or 0) + 1
	stageChamberTokens[stage] = token

	local existing = chamber:FindFirstChild("Hazards")
	if existing then
		existing:Destroy()
	end

	-- Las cámaras de evento son tranquilas y no generan trampas
	if z.Category == "Event" then
		return
	end

	local hazardsFolder = Instance.new("Folder")
	hazardsFolder.Name = "Hazards"
	hazardsFolder.Parent = chamber

	local orig = stage:GetPivot().Position
	local groundY = KimimaroLayout.GROUND_Y
	local lastSafeRim = KimimaroLayout.ToWorld(orig, 0, groundY + 3.2, z.EntryF)

	local patches = buildBonePatches(orig, z, hazardsFolder)
	local bombs = buildPaperBombs(orig, z, hazardsFolder)

	task.spawn(function()
		while stage.Parent and chamber.Parent and hazardsFolder.Parent and stageChamberTokens[stage] == token do
			local now = os.clock()

			for _, patch in ipairs(patches) do
				if patch.State == "Telegraph" then
					if now >= patch.EruptAt then
						eruptBonePatch(patch, hazardsFolder)
					else
						local pulse = math.sin(now * 36) > 0
						patch.InnerPlate.Color = if pulse then Color3.fromRGB(224, 96, 68) else Palette.BoneIvory
					end
				end
			end

			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if root then
					local pos = root.Position
					-- Recuperación segura si algún jugador cae bajo el suelo
					if pos.Y <= groundY - 12 and math.abs(pos.X - orig.X) < 260 then
						root.AssemblyLinearVelocity = Vector3.zero
						root.CFrame = CFrame.new(lastSafeRim)
					elseif pos.Y >= groundY - 1 and pos.Y <= groundY + 8 then
						for _, patch in ipairs(patches) do
							if patch.State == "Armed" then
								local dist = Vector3.new(pos.X - patch.Pos.X, 0, pos.Z - patch.Pos.Z).Magnitude
								if dist <= patch.Radius then
									patch.State = "Telegraph"
									patch.EruptAt = now + 0.65
									playOptionalSound("BoneCrack", patch.Pos, 0.5)
								end
							end
						end

						for _, bomb in ipairs(bombs) do
							if not bomb.Detonated and not bomb.Armed then
								local dist = Vector3.new(pos.X - bomb.Pos.X, 0, pos.Z - bomb.Pos.Z).Magnitude
								if dist <= 10.0 then
									bomb.Armed = true
									bomb.ArmedAt = now
									bomb.DetonateAt = now + 0.85
									bomb.OuterRing.Transparency = 0.44
									bomb.InnerFill.Transparency = 0.50
									playOptionalSound("PaperBombFuse", bomb.Pos, 0.5)
								end
							end
						end
					end
				end
			end

			-- Evita softlock si un enemigo cae fuera del mapa
			local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
			if enemiesFolder then
				for _, enemy in ipairs(enemiesFolder:GetChildren()) do
					if enemy:IsA("Model") then
						local eHum = enemy:FindFirstChildOfClass("Humanoid")
						local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
						if eHum and eHum.Health > 0 and eRoot and eRoot:IsA("BasePart") then
							if eRoot.Position.Y <= groundY - 12 and math.abs(eRoot.Position.X - orig.X) < 260 then
								eHum.Health = 0
							end
						end
					end
				end
			end

			for _, bomb in ipairs(bombs) do
				if bomb.Armed and not bomb.Detonated then
					if now >= bomb.DetonateAt then
						detonatePaperBomb(bomb, hazardsFolder)
					else
						local progress = math.clamp((now - bomb.ArmedAt) / math.max(0.05, bomb.DetonateAt - bomb.ArmedAt), 0, 1)
						local fillDia = 2 + progress * 18.8
						bomb.InnerFill.Size = Vector3.new(0.16, fillDia, fillDia)
						local pulse = math.sin(now * 36) > 0
						bomb.Tag.Color = if pulse then Color3.fromRGB(255, 68, 44) else Color3.fromRGB(255, 240, 198)
						bomb.OuterRing.Transparency = if pulse then 0.30 else 0.56
					end
				end
			end

			task.wait(0.08)
		end
	end)

	if SAWARABI_ENABLED_TEMPLATES[z.Id] then
		task.spawn(function()
			task.wait(6.5)
			local dropsPerCycle = if z.Category == "Boss" then 2 else 1
			while stage.Parent and chamber.Parent and hazardsFolder.Parent and stageChamberTokens[stage] == token do
				local usedPositions: { Vector3 } = {}
				for _ = 1, dropsPerCycle do
					task.spawn(triggerSawarabiBurst, stage, token, orig, z, hazardsFolder, usedPositions)
				end
				task.wait(5.5)
			end
		end)
	end
end

return KimimaroHazards
