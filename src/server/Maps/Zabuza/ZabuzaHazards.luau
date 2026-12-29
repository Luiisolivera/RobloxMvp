--!strict
-- Peligros y trampas interactivas del Gran Puente (Zabuza) con visuales mejorados:
--   1. Tablones podridos con vigas, clavos, postes rotos y polvo de madera al ceder hacia el mar (sin z-fighting).
--   2. Kunais con papel bomba (爆 en ambas caras), anilla, empuñadura vendada, sello luminoso y doble anillo de aviso.
--   3. Cargas de grúa inestables: tarima de madera, bloques atados, gancho metálico, doble círculo telegrafiado y escombros.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ZabuzaLayout = require(script.Parent:WaitForChild("ZabuzaLayout"))
local ZabuzaProps = require(script.Parent:WaitForChild("ZabuzaProps"))

local Palette = ZabuzaLayout.Palette

local ZabuzaHazards = {}

-- Slots opcionales de audio posicional para trampas (déjalos vacíos hasta cargar SoundIds verificados).
ZabuzaHazards.Sounds = {
	WoodCreak = "",
	PaperBombFuse = "",
	PaperBombBlast = "",
	CraneImpact = "",
	WaterSplash = "",
}

export type WorldHoleDef = {
	X: number,
	F: number,
	W: number,
	L: number,
}

-- Coordenadas de huecos reales por plantilla (lejos de EntryF, DoorBays y centro principal).
local TEMPLATE_HOLES: { [string]: { WorldHoleDef } } = {
	Combat_MuelleBastion = {
		{ X = -24, F = 40, W = 12, L = 10 },
		{ X = 24, F = 72, W = 12, L = 10 },
	},
	Combat_AndamiosAlameda = {
		{ X = -14, F = 58, W = 11, L = 10 },
		{ X = 14, F = 96, W = 11, L = 10 },
	},
	Combat_PatioCarga = {
		{ X = -34, F = 42, W = 12, L = 10 },
		{ X = 34, F = 42, W = 12, L = 10 },
		{ X = 0, F = 84, W = 12, L = 10 },
	},
	Combat_RuinaQuebrada = {
		{ X = -22, F = 48, W = 12, L = 10 },
		{ X = 22, F = 74, W = 12, L = 10 },
		{ X = -16, F = 92, W = 12, L = 10 },
	},
	Combat_EsclusaTorii = {
		{ X = -18, F = 48, W = 11, L = 10 },
		{ X = 18, F = 88, W = 11, L = 10 },
	},
}

local CRANE_ENABLED_TEMPLATES: { [string]: boolean } = {
	Combat_MuelleBastion = true,
	Combat_AndamiosAlameda = true,
	Combat_PatioCarga = true,
	Combat_RuinaQuebrada = true,
	Boss_ZabuzaAltar = true,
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

local function markDecor(p: BasePart, castShadow: boolean?)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if castShadow ~= nil then
		p.CastShadow = castShadow
	end
end

local function playOptionalSound(soundKey: string, pos: Vector3, volume: number?)
	local id = (ZabuzaHazards.Sounds :: { [string]: string })[soundKey]
	if not id or id == "" then
		return
	end
	local tempHolder = makePart(Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), {
		Name = "ZabuzaSfxAnchor",
		Transparency = 1,
	})
	markDecor(tempHolder, false)
	tempHolder.Parent = workspace

	local sound = Instance.new("Sound")
	sound.Name = "ZabuzaSfx_" .. soundKey
	sound.SoundId = id
	sound.Volume = volume or 0.55
	sound.RollOffMaxDistance = 160
	sound.Parent = tempHolder
	sound:Play()

	task.delay(4.5, function()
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

local function spawnBurstParticles(parent: Instance, color: Color3, sizeStart: number, count: number, speedMin: number, speedMax: number, life: number)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeStart),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(life * 0.6, life)
	pe.Speed = NumberRange.new(speedMin, speedMax)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = 0
	pe.Parent = parent
	pe:Emit(count)
end

local function applyExplosionAoE(center: Vector3, radius: number, playerDmg: number, enemyDmg: number, knockSpeed: number)
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if root then
			local delta = root.Position - center
			local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			if flatDist <= radius and math.abs(delta.Y) <= 14 then
				damagePlayerSafe(p, playerDmg, 1)
				pushBody(root, delta, knockSpeed, 18)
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
					if flatDist <= radius and math.abs(delta.Y) <= 14 then
						eHum:TakeDamage(enemyDmg)
						pushBody(eRoot, delta, knockSpeed * 0.8, 12)
					end
				end
			end
		end
	end
end

function ZabuzaHazards.GetDeckHolesForTemplate(templateId: string): { WorldHoleDef }
	return TEMPLATE_HOLES[templateId] or {}
end

function ZabuzaHazards.GetLocalDeckHoles(z: ZabuzaLayout.ZoneDef): { ZabuzaProps.DeckHoleDef }
	local list = TEMPLATE_HOLES[z.Id]
	if not list or #list == 0 then
		return {}
	end
	local out: { ZabuzaProps.DeckHoleDef } = {}
	for _, h in ipairs(list) do
		table.insert(out, {
			X = h.X,
			Z = -(h.F - z.CenterF),
			W = h.W,
			L = h.L,
		})
	end
	return out
end

function ZabuzaHazards.StopChamber(stage: Model)
	stageChamberTokens[stage] = (stageChamberTokens[stage] or 0) + 1
end

function ZabuzaHazards.StopAll(stage: Model)
	stageChamberTokens[stage] = (stageChamberTokens[stage] or 0) + 1
end

--------------------------------------------------------------------
-- 1. TRAMPA DE TABLONES PODRIDOS (detallada: vigas, clavos, postes y astillas)
--------------------------------------------------------------------
type PlankPiece = {
	Part: Part,
	OrigCf: CFrame,
	BaseColor: Color3,
}

type PlankTrapState = {
	Hole: WorldHoleDef,
	Planks: { PlankPiece },
	Beams: { PlankPiece },
	PathModifier: PathfindingModifier,
	DustEmitter: ParticleEmitter,
	SafePos: Vector3,
	State: "Intact" | "Shaking" | "Collapsed",
	StateEndsAt: number,
}

local function buildRottenPlankTraps(orig: Vector3, z: ZabuzaLayout.ZoneDef, hazardsFolder: Folder): { PlankTrapState }
	local deckY = ZabuzaLayout.DECK_Y
	local holes = ZabuzaHazards.GetDeckHolesForTemplate(z.Id)
	local traps: { PlankTrapState } = {}

	for idx, h in ipairs(holes) do
		local trapModel = Instance.new("Model")
		trapModel.Name = "RottenPlankTrap_" .. tostring(idx)
		trapModel.Parent = hazardsFolder

		-- Vigas maestras oscuras limpiamente DEBAJO de los tablones (sin contacto ni z-fighting)
		local beams: { PlankPiece } = {}
		for _, bx in ipairs({ -h.W * 0.32, h.W * 0.32 }) do
			local bColor = Color3.fromRGB(64, 46, 32)
			local bCf = ZabuzaLayout.ToCFrame(orig, h.X + bx, deckY - 0.94, h.F, 0)
			local beam = makePart(Vector3.new(0.9, 0.48, h.L - 0.8), bCf, {
				Name = "SupportJoist",
				Material = Enum.Material.Wood,
				Color = bColor,
			})
			markDecor(beam, false)
			beam.Parent = trapModel
			table.insert(beams, { Part = beam, OrigCf = bCf, BaseColor = bColor })
		end

		-- Tablones sólidos de madera con holgura real respecto a HoleFrameX/Z y sin clavos planos
		local planks: { PlankPiece } = {}
		local plankCount = 6
		local pLen = (h.L - 1.0) / plankCount
		for pIdx = 1, plankCount do
			local lz = -h.L * 0.5 + 0.5 + pLen * (pIdx - 0.5)
			local pColor = if pIdx == 3 or pIdx == 5
				then Color3.fromRGB(78, 54, 34)
				elseif pIdx % 2 == 0 then Color3.fromRGB(106, 76, 48)
				else Color3.fromRGB(92, 66, 42)
			local pCf = ZabuzaLayout.ToCFrame(orig, h.X, deckY - 0.37, h.F + lz, 0)
			local plank = makePart(Vector3.new(h.W - 1.1, 0.50, pLen - 0.38), pCf, {
				Name = "RottenPlank_" .. tostring(pIdx),
				Material = Enum.Material.Wood,
				Color = pColor,
				CanCollide = true,
			})
			plank.Parent = trapModel
			table.insert(planks, { Part = plank, OrigCf = pCf, BaseColor = pColor })
		end

		-- Volumen PathfindingModifier: solo activo cuando el hueco está ABIERTO (evita que los enemigos entren)
		local navZone = makePart(Vector3.new(h.W + 1.5, 6, h.L + 1.5), ZabuzaLayout.ToCFrame(orig, h.X, deckY + 2, h.F, 0), {
			Name = "HoleNavZone",
			Transparency = 1,
		})
		markDecor(navZone, false)
		navZone.Parent = trapModel
		local pathMod = Instance.new("PathfindingModifier")
		pathMod.Label = "CollapsedHole"
		pathMod.PassThrough = true
		pathMod.Parent = navZone
		navZone.CanQuery = false

		-- Emisor de polvo/astillas al crujir
		local dustHost = makePart(Vector3.new(h.W - 1, 0.2, h.L - 1), ZabuzaLayout.ToCFrame(orig, h.X, deckY - 0.2, h.F, 0), {
			Name = "TrapDustHost",
			Transparency = 1,
		})
		markDecor(dustHost, false)
		dustHost.Parent = trapModel
		local dust = Instance.new("ParticleEmitter")
		dust.Color = ColorSequence.new(Color3.fromRGB(132, 98, 66))
		dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
		dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		dust.Lifetime = NumberRange.new(0.45, 0.9)
		dust.Speed = NumberRange.new(3, 9)
		dust.SpreadAngle = Vector2.new(80, 80)
		dust.Rate = 0
		dust.Parent = dustHost

		local safePos = ZabuzaLayout.ToWorld(orig, h.X, deckY + 3.2, h.F - (h.L * 0.5 + 4.8))
		table.insert(traps, {
			Hole = h,
			Planks = planks,
			Beams = beams,
			PathModifier = pathMod,
			DustEmitter = dust,
			SafePos = safePos,
			State = "Intact",
			StateEndsAt = 0,
		})
	end

	return traps
end

--------------------------------------------------------------------
-- 2. KUNAIS CON PAPEL BOMBA (爆 en ambas caras, hoja afilada, anilla y doble anillo)
--------------------------------------------------------------------
type PaperBombState = {
	Model: Model,
	Pos: Vector3,
	Tag: Part,
	TagLight: PointLight,
	OuterRing: Part,
	InnerFill: Part,
	RingGui: SurfaceGui,
	RingStroke: UIStroke,
	Sparks: ParticleEmitter,
	Armed: boolean,
	ArmedAt: number,
	DetonateAt: number,
	Detonated: boolean,
}

local function attachSealGui(tag: Part, face: Enum.NormalId)
	local sGui = Instance.new("SurfaceGui")
	sGui.Face = face
	sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sGui.PixelsPerStud = 44
	sGui.LightInfluence = 0.2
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

local function getPaperBombPositions(z: ZabuzaLayout.ZoneDef): { { number } }
	if z.Category == "Event" then
		return {}
	end
	if z.Category == "Boss" then
		return { { -38, 56 }, { 38, 56 }, { -32, 102 }, { 32, 102 } }
	end
	if z.Shape == "Circle" then
		return { { -34, 48 }, { 34, 48 }, { -28, 86 }, { 28, 86 } }
	end
	local midF = z.CenterF
	local edgeX = math.max(16, (z.MaxX - z.MinX) * 0.5 - 12)
	return {
		{ -edgeX, midF - 18 },
		{ edgeX, midF - 12 },
		{ -edgeX + 4, midF + 20 },
		{ edgeX - 4, midF + 24 },
	}
end

local function buildPaperBombs(orig: Vector3, z: ZabuzaLayout.ZoneDef, hazardsFolder: Folder): { PaperBombState }
	local deckY = ZabuzaLayout.DECK_Y
	local bombs: { PaperBombState } = {}

	for i, pt in ipairs(getPaperBombPositions(z)) do
		local bModel = Instance.new("Model")
		bModel.Name = "PaperBombKunai_" .. tostring(i)
		bModel.Parent = hazardsFolder

		local worldPos = ZabuzaLayout.ToWorld(orig, pt[1], deckY, pt[2])
		local cf = CFrame.new(worldPos)
		local kunaiCf = cf * CFrame.new(0, 1.35, 0) * CFrame.Angles(math.rad(-20), math.rad(i * 38), math.rad(16))

		-- Pequeña estaca / impacto de piedra en el punto clavado
		local craterBase = makePart(Vector3.new(0.18, 2.8, 2.8), cf * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "KunaiImpactMark",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Slate,
			Color = Color3.fromRGB(48, 48, 54),
		})
		markDecor(craterBase, false)
		craterBase.Parent = bModel

		-- Hoja metálica de kunai con doble filo claro
		local blade = makePart(Vector3.new(0.58, 2.4, 0.18), kunaiCf * CFrame.new(0, -0.45, 0), {
			Name = "KunaiBlade",
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(54, 60, 68),
		})
		local edgeLeft = makeWedge(Vector3.new(0.18, 0.9, 0.3), kunaiCf * CFrame.new(-0.15, -1.85, 0) * CFrame.Angles(0, math.rad(90), math.rad(180)), {
			Name = "KunaiTipLeft",
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(142, 152, 166),
		})
		local edgeRight = makeWedge(Vector3.new(0.18, 0.9, 0.3), kunaiCf * CFrame.new(0.15, -1.85, 0) * CFrame.Angles(0, math.rad(-90), math.rad(180)), {
			Name = "KunaiTipRight",
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(142, 152, 166),
		})
		local collar = makePart(Vector3.new(0.46, 0.24, 0.34), kunaiCf * CFrame.new(0, 0.78, 0), {
			Name = "KunaiCollar",
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(78, 82, 92),
		})
		local grip = makePart(Vector3.new(0.28, 1.3, 0.28), kunaiCf * CFrame.new(0, 1.48, 0), {
			Name = "KunaiGrip",
			Material = Enum.Material.Fabric,
			Color = Color3.fromRGB(224, 222, 218),
		})
		local ringPommel = makePart(Vector3.new(0.16, 0.76, 0.76), kunaiCf * CFrame.new(0, 2.38, 0) * CFrame.Angles(0, math.rad(90), 0), {
			Name = "KunaiPommelRing",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(68, 74, 84),
		})

		-- Papel bomba doble cara (爆) con brillo rojo suave
		local tag = makePart(Vector3.new(1.3, 2.35, 0.12), kunaiCf * CFrame.new(0.55, 1.05, 0.35) * CFrame.Angles(math.rad(12), math.rad(25), math.rad(-10)), {
			Name = "PaperSealTag",
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.fromRGB(246, 232, 196),
		})
		attachSealGui(tag, Enum.NormalId.Front)
		attachSealGui(tag, Enum.NormalId.Back)

		local tagLight = Instance.new("PointLight")
		tagLight.Color = Color3.fromRGB(255, 76, 52)
		tagLight.Brightness = 0.8
		tagLight.Range = 10
		tagLight.Enabled = false -- En reposo apagada para respetar <= 8 luces activas; se enciende al armarse
		tagLight.Parent = tag

		local sparks = Instance.new("ParticleEmitter")
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 196, 68), Color3.fromRGB(255, 62, 36))
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 0) })
		sparks.Lifetime = NumberRange.new(0.25, 0.5)
		sparks.Speed = NumberRange.new(3, 8)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Rate = 0
		sparks.Parent = tag

		-- Anillo exterior fijo + aro fino en reposo (SurfaceGui) que se intensifica al activarse
		local outerRing = makePart(Vector3.new(0.14, 23, 23), cf * CFrame.new(0, 0.10, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BlastOuterRing",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 72, 48),
			Transparency = 1,
		})
		local innerFill = makePart(Vector3.new(0.16, 2, 2), cf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BlastInnerFill",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 134, 48),
			Transparency = 1,
		})

		local ringOutlineHost = makePart(Vector3.new(23, 0.08, 23), cf * CFrame.new(0, 0.14, 0), {
			Name = "BlastRingOutline",
			Transparency = 1,
		})
		markDecor(ringOutlineHost, false)
		ringOutlineHost.Parent = bModel

		local ringGui = Instance.new("SurfaceGui")
		ringGui.Name = "BlastRingGui"
		ringGui.Face = Enum.NormalId.Top
		ringGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		ringGui.CanvasSize = Vector2.new(460, 460)
		ringGui.LightInfluence = 0
		ringGui.Brightness = 1.5
		ringGui.Parent = ringOutlineHost

		local ringFrame = Instance.new("Frame")
		ringFrame.Size = UDim2.new(1, -24, 1, -24)
		ringFrame.Position = UDim2.fromOffset(12, 12)
		ringFrame.BackgroundTransparency = 1
		ringFrame.Parent = ringGui

		local ringCorner = Instance.new("UICorner")
		ringCorner.CornerRadius = UDim.new(1, 0)
		ringCorner.Parent = ringFrame

		local ringStroke = Instance.new("UIStroke")
		ringStroke.Thickness = 4
		ringStroke.Color = Color3.fromRGB(224, 78, 54)
		ringStroke.Transparency = 0.35
		ringStroke.Parent = ringFrame

		for _, part in ipairs({ blade, edgeLeft, edgeRight, collar, grip, ringPommel, tag, outerRing, innerFill }) do
			markDecor(part, part == blade or part == tag)
			part.Parent = bModel
		end

		table.insert(bombs, {
			Model = bModel,
			Pos = worldPos,
			Tag = tag,
			TagLight = tagLight,
			OuterRing = outerRing,
			InnerFill = innerFill,
			RingGui = ringGui,
			RingStroke = ringStroke,
			Sparks = sparks,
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
	playOptionalSound("PaperBombBlast", bomb.Pos, 0.7)

	-- Núcleo blanco caliente + bola de fuego naranja + anillo expansivo de onda
	local core = makePart(Vector3.new(2.5, 2.5, 2.5), CFrame.new(bomb.Pos + Vector3.new(0, 2.2, 0)), {
		Name = "PaperBombCore",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 246, 206),
		Transparency = 0.04,
	})
	local fireball = makePart(Vector3.new(4, 4, 4), CFrame.new(bomb.Pos + Vector3.new(0, 2.2, 0)), {
		Name = "PaperBombFireball",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 118, 38),
		Transparency = 0.14,
	})
	local shockRing = makePart(Vector3.new(0.45, 4, 4), CFrame.new(bomb.Pos + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "PaperBombShockRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 186, 86),
		Transparency = 0.25,
	})
	for _, p in ipairs({ core, fireball, shockRing }) do
		markDecor(p, false)
		p.Parent = hazardsFolder
	end

	local bLight = Instance.new("PointLight")
	bLight.Color = Color3.fromRGB(255, 152, 54)
	bLight.Brightness = 6
	bLight.Range = 36
	bLight.Parent = fireball

	spawnBurstParticles(fireball, Color3.fromRGB(255, 128, 38), 3.0, 34, 14, 38, 0.65)
	spawnBurstParticles(fireball, Color3.fromRGB(52, 50, 56), 4.2, 24, 6, 20, 1.25)

	TweenService:Create(core, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(13, 13, 13),
		Transparency = 1,
	}):Play()
	TweenService:Create(fireball, TweenInfo.new(0.46, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(23, 23, 23),
		Transparency = 1,
	}):Play()
	TweenService:Create(shockRing, TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.25, 28, 28),
		Transparency = 1,
	}):Play()

	applyExplosionAoE(bomb.Pos, 11.5, 14, 34, 38)

	-- Marca de cráter quemado con brasas enfriándose
	local scorch = makePart(Vector3.new(0.14, 10.5, 10.5), CFrame.new(bomb.Pos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BombScorchMark",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = Color3.fromRGB(26, 24, 26),
		Transparency = 0.22,
	})
	local embers = makePart(Vector3.new(0.16, 4.8, 4.8), CFrame.new(bomb.Pos + Vector3.new(0, 0.10, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BombEmberCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 108, 38),
		Transparency = 0.45,
	})
	markDecor(scorch, false)
	markDecor(embers, false)
	scorch.Parent = hazardsFolder
	embers.Parent = hazardsFolder
	local emberTween = TweenService:Create(embers, TweenInfo.new(4.5), { Transparency = 1 })
	emberTween:Play()
	emberTween.Completed:Once(function()
		if embers.Parent then
			embers:Destroy()
		end
	end)

	bomb.Model:Destroy()
	task.delay(1.35, function()
		if core.Parent then core:Destroy() end
		if fireball.Parent then fireball:Destroy() end
		if shockRing.Parent then shockRing:Destroy() end
	end)
end

--------------------------------------------------------------------
-- 3. CARGAS DE GRÚA INESTABLES (tarima, bloques, cinchas, gancho y doble círculo)
--------------------------------------------------------------------
local function buildCraneCargoBundle(centerPos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "FallingCraneCargo"
	local cf = CFrame.new(centerPos)

	-- Tarima base de madera
	local pallet = makePart(Vector3.new(8.2, 0.9, 8.2), cf * CFrame.new(0, -2.9, 0), {
		Name = "CargoPallet",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.WoodMid,
	})
	-- Bloque principal de piedra de obra
	local stoneA = makePart(Vector3.new(7.2, 4.4, 7.2), cf * CFrame.new(0, -0.25, 0), {
		Name = "CargoStoneMain",
		Material = Enum.Material.Cobblestone,
		Color = Palette.StonePillar,
	})
	-- Bloque secundario encima
	local stoneB = makePart(Vector3.new(5.4, 1.9, 5.4), cf * CFrame.new(0.2, 2.75, -0.1) * CFrame.Angles(0, math.rad(8), 0), {
		Name = "CargoStoneTop",
		Material = Enum.Material.Concrete,
		Color = Palette.StoneSlabDark,
	})
	-- Cinchas metálicas cruzadas sujetando la carga
	local strapA = makePart(Vector3.new(7.5, 5.2, 0.55), cf * CFrame.new(0, -0.15, 1.8), {
		Name = "CargoStrapA",
		Material = Enum.Material.Metal,
		Color = Palette.RustedIron,
	})
	local strapB = makePart(Vector3.new(7.5, 5.2, 0.55), cf * CFrame.new(0, -0.15, -1.8), {
		Name = "CargoStrapB",
		Material = Enum.Material.Metal,
		Color = Palette.RustedIron,
	})
	-- Grillete/gancho superior
	local hook = makePart(Vector3.new(1.1, 2.2, 1.1), cf * CFrame.new(0, 4.4, 0), {
		Name = "CargoHook",
		Material = Enum.Material.Metal,
		Color = Palette.DarkIron,
	})
	for _, p in ipairs({ pallet, stoneA, stoneB, strapA, strapB, hook }) do
		markDecor(p, p == stoneA or p == pallet)
		p.Parent = m
	end
	m.PrimaryPart = stoneA
	return m
end

local function triggerCraneDrop(
	stage: Model,
	token: number,
	orig: Vector3,
	z: ZabuzaLayout.ZoneDef,
	hazardsFolder: Folder,
	avoidPositions: { Vector3 }?
)
	if stageChamberTokens[stage] ~= token or not hazardsFolder.Parent then
		return
	end
	local deckY = ZabuzaLayout.DECK_Y
	local rx = if z.Shape == "Circle" and z.Radius then z.Radius * 0.48 else (z.MaxX - z.MinX) * 0.34
	local minF = z.EntryF + 18
	local maxF = if z.Shape == "Circle" and z.Radius then z.CenterF + z.Radius * 0.42 else z.MaxF - 22
	if maxF <= minF then
		return
	end

	local minSpacing = 26 -- mayor que el diámetro del aviso (19.5) para que nunca se encimen ni caigan muy cerca
	local groundPos = ZabuzaLayout.ToWorld(orig, 0, deckY, z.CenterF)
	for _ = 1, 14 do
		local dropX: number
		local dropF: number
		-- Distribución aleatoria concentrada en el centro del puente (promedio de 2 muestras uniformes)
		if math.random() < 0.72 then
			local biasX = (math.random() + math.random()) - 1 -- [-1, 1] concentrado en 0
			local biasF = (math.random() + math.random()) - 1 -- [-1, 1] concentrado en 0
			dropX = biasX * (rx * 0.65)
			local spanF = (maxF - minF) * 0.35
			dropF = math.clamp(z.CenterF + biasF * spanF, minF, maxF)
		else
			dropX = (math.random() * 2 - 1) * rx
			dropF = minF + math.random() * (maxF - minF)
		end
		local candidate = ZabuzaLayout.ToWorld(orig, dropX, deckY, dropF)
		local tooClose = false
		if avoidPositions then
			for _, other in ipairs(avoidPositions) do
				local dx = candidate.X - other.X
				local dz = candidate.Z - other.Z
				if math.sqrt(dx * dx + dz * dz) < minSpacing then
					tooClose = true
					break
				end
			end
		end
		groundPos = candidate
		if not tooClose then
			break
		end
	end
	if avoidPositions then
		table.insert(avoidPositions, groundPos)
	end

	-- Detectar la superficie real debajo (ej. plataforma circular elevada BossDais en la sala del jefe)
	local chamberInst = hazardsFolder.Parent
	local structs = if chamberInst then chamberInst:FindFirstChild("Structures") else nil
	if structs then
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { structs }
		local hit = workspace:Raycast(Vector3.new(groundPos.X, deckY + 24, groundPos.Z), Vector3.new(0, -32, 0), rp)
		if hit then
			groundPos = Vector3.new(groundPos.X, hit.Position.Y, groundPos.Z)
		end
	end

	-- Doble círculo de aviso: borde exterior fijo + relleno interior creciente
	local outer = makePart(Vector3.new(0.18, 19.5, 19.5), CFrame.new(groundPos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CraneWarningOuter",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(238, 68, 48),
		Transparency = 0.56,
	})
	local fill = makePart(Vector3.new(0.20, 2.0, 2.0), CFrame.new(groundPos + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CraneWarningFill",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 152, 46),
		Transparency = 0.48,
	})
	markDecor(outer, false)
	markDecor(fill, false)
	outer.Parent = hazardsFolder
	fill.Parent = hazardsFolder

	local bundle = buildCraneCargoBundle(groundPos + Vector3.new(0, 44, 0))
	bundle.Parent = hazardsFolder
	local rope = makePart(Vector3.new(0.28, 24, 0.28), CFrame.new(groundPos + Vector3.new(0, 60, 0)), {
		Name = "CargoRope",
		Material = Enum.Material.WoodPlanks,
		Color = Palette.WoodDark,
	})
	markDecor(rope, false)
	rope.Parent = hazardsFolder

	TweenService:Create(fill, TweenInfo.new(1.0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.20, 19.2, 19.2),
		Color = Color3.fromRGB(238, 56, 46),
		Transparency = 0.34,
	}):Play()
	playOptionalSound("WoodCreak", groundPos + Vector3.new(0, 28, 0), 0.5)

	local tEnd = os.clock() + 1.0
	while os.clock() < tEnd do
		if stageChamberTokens[stage] ~= token or not hazardsFolder.Parent then
			outer:Destroy()
			fill:Destroy()
			bundle:Destroy()
			rope:Destroy()
			return
		end
		local jx = math.sin(os.clock() * 48) * 0.65
		local jz = math.cos(os.clock() * 42) * 0.65
		bundle:PivotTo(CFrame.new(groundPos + Vector3.new(jx, 44, jz)))
		task.wait(0.05)
	end

	rope:Destroy()
	local alpha = Instance.new("NumberValue")
	local startPos = groundPos + Vector3.new(0, 44, 0)
	local endPos = groundPos + Vector3.new(0, 3.3, 0)
	local conn = alpha:GetPropertyChangedSignal("Value"):Connect(function()
		if bundle.Parent then
			local v = alpha.Value
			bundle:PivotTo(CFrame.new(startPos:Lerp(endPos, v)) * CFrame.Angles(math.rad(10 * v), math.rad(22 * v), 0))
		end
	end)
	local fallTween = TweenService:Create(alpha, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 1 })
	fallTween:Play()
	fallTween.Completed:Wait()
	conn:Disconnect()
	alpha:Destroy()

	if stageChamberTokens[stage] ~= token or not hazardsFolder.Parent then
		outer:Destroy()
		fill:Destroy()
		bundle:Destroy()
		return
	end

	playOptionalSound("CraneImpact", groundPos, 0.75)
	local impactRing = makePart(Vector3.new(0.32, 6, 6), CFrame.new(groundPos + Vector3.new(0, 0.28, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "CraneImpactRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(238, 224, 198),
		Transparency = 0.28,
	})
	markDecor(impactRing, false)
	impactRing.Parent = hazardsFolder
	spawnBurstParticles(impactRing, Color3.fromRGB(196, 196, 202), 3.6, 28, 12, 30, 0.95)
	TweenService:Create(impactRing, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, 26, 26),
		Transparency = 1,
	}):Play()

	-- Fragmentos de roca dispersándose tras el golpe
	for i = 1, 5 do
		local ang = (i / 5) * math.pi * 2 + math.random() * 0.4
		local chunk = makePart(Vector3.new(1.5, 1.1, 1.4), CFrame.new(groundPos + Vector3.new(math.cos(ang) * 2, 0.8, math.sin(ang) * 2)), {
			Name = "ImpactDebris",
			Material = Enum.Material.Cobblestone,
			Color = Palette.StonePillarDark,
		})
		markDecor(chunk, false)
		chunk.Parent = hazardsFolder
		TweenService:Create(chunk, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(groundPos + Vector3.new(math.cos(ang) * 11, 0.5, math.sin(ang) * 11)) * CFrame.Angles(ang, ang * 2, 0),
			Transparency = 1,
		}):Play()
		task.delay(0.65, function()
			if chunk.Parent then chunk:Destroy() end
		end)
	end

	applyExplosionAoE(groundPos, 9.8, 14, 36, 30)
	outer:Destroy()
	fill:Destroy()

	task.delay(1.8, function()
		if bundle.Parent then
			for _, desc in ipairs(bundle:GetDescendants()) do
				if desc:IsA("BasePart") then
					TweenService:Create(desc, TweenInfo.new(0.55), { Transparency = 1 }):Play()
				end
			end
			task.delay(0.6, function()
				if bundle.Parent then bundle:Destroy() end
			end)
		end
		if impactRing.Parent then impactRing:Destroy() end
	end)
end

--------------------------------------------------------------------
-- 4. ORQUESTADOR POR CÁMARA (tablones podridos, kunais bomba y cargas de grúa)
--------------------------------------------------------------------
function ZabuzaHazards.StartForChamber(stage: Model, chamber: Model, z: ZabuzaLayout.ZoneDef)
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
	local waterY = ZabuzaLayout.WATER_Y
	local deckY = ZabuzaLayout.DECK_Y

	local traps = buildRottenPlankTraps(orig, z, hazardsFolder)
	local bombs = buildPaperBombs(orig, z, hazardsFolder)

	local lastSafeRim = ZabuzaLayout.ToWorld(orig, 0, deckY + 3.2, z.EntryF)
	local rescueCooldown: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

	task.spawn(function()
		while stage.Parent and chamber.Parent and hazardsFolder.Parent and stageChamberTokens[stage] == token do
			local now = os.clock()

			-- Tablones podridos: temblor con aviso -> colapso permanente (no reaparecen)
			for _, trap in ipairs(traps) do
				if trap.State == "Shaking" then
					if now >= trap.StateEndsAt then
						trap.State = "Collapsed"
						trap.PathModifier.PassThrough = false
						trap.DustEmitter:Emit(18)
						for _, piece in ipairs(trap.Planks) do
							piece.Part.CanCollide = false
							local t = TweenService:Create(piece.Part, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
								CFrame = piece.Part.CFrame * CFrame.new(0, -14, 0) * CFrame.Angles(math.rad(38), 0, math.rad(14)),
								Transparency = 1,
							})
							t:Play()
							t.Completed:Once(function()
								if piece.Part.Parent then
									piece.Part:Destroy()
								end
							end)
						end
						for _, beam in ipairs(trap.Beams) do
							local tb = TweenService:Create(beam.Part, TweenInfo.new(0.5), { Transparency = 1 })
							tb:Play()
							tb.Completed:Once(function()
								if beam.Part.Parent then
									beam.Part:Destroy()
								end
							end)
						end
					else
						local jitter = math.sin(now * 58) * 0.14
						for _, piece in ipairs(trap.Planks) do
							piece.Part.CFrame = piece.OrigCf * CFrame.new(jitter, -0.04, 0)
						end
					end
				end
			end

			-- Jugadores sobre tablones, cerca de kunais bomba o caídos al mar
			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if root then
					local pos = root.Position
					if pos.Y <= waterY + 3.5 and (now - (rescueCooldown[p] or 0) > 1.5) then
						if math.abs(pos.X - orig.X) < 260 then
							rescueCooldown[p] = now
							playOptionalSound("WaterSplash", pos, 0.65)
							local splash = makePart(Vector3.new(1, 1, 1), CFrame.new(pos.X, waterY + 0.5, pos.Z), { Name = "SeaSplash", Transparency = 1 })
							markDecor(splash, false)
							splash.Parent = hazardsFolder
							spawnBurstParticles(splash, Color3.fromRGB(224, 244, 255), 3.0, 26, 8, 24, 0.75)
							task.delay(0.9, function()
								if splash.Parent then splash:Destroy() end
							end)

							damagePlayerSafe(p, 10, 1)
							local respawnPos = lastSafeRim
							for _, tr in ipairs(traps) do
								local dx = pos.X - (orig.X + tr.Hole.X)
								local df = -(pos.Z - orig.Z) - tr.Hole.F
								if math.sqrt(dx * dx + df * df) < 18 then
									respawnPos = tr.SafePos
									break
								end
							end
							root.AssemblyLinearVelocity = Vector3.zero
							root.CFrame = CFrame.new(respawnPos)
						end
					elseif pos.Y >= deckY - 1 then
						for _, trap in ipairs(traps) do
							if trap.State == "Intact" then
								local rx = math.abs(pos.X - (orig.X + trap.Hole.X))
								local rf = math.abs(-(pos.Z - orig.Z) - trap.Hole.F)
								if rx <= trap.Hole.W * 0.5 and rf <= trap.Hole.L * 0.5 and pos.Y <= deckY + 6 then
									trap.State = "Shaking"
									trap.StateEndsAt = now + 0.65
									trap.DustEmitter:Emit(10)
									playOptionalSound("WoodCreak", pos, 0.55)
									for _, piece in ipairs(trap.Planks) do
										if piece.Part.Name ~= "NailHead" then
											piece.Part.Color = Color3.fromRGB(156, 76, 48)
										end
									end
								end
							end
						end

						for _, bomb in ipairs(bombs) do
							if not bomb.Detonated and not bomb.Armed then
								local dist = Vector3.new(pos.X - bomb.Pos.X, 0, pos.Z - bomb.Pos.Z).Magnitude
								if dist <= 10.5 and math.abs(pos.Y - deckY) <= 8 then
									bomb.Armed = true
									bomb.ArmedAt = now
									bomb.DetonateAt = now + 0.85
									bomb.Sparks.Rate = 28
									bomb.TagLight.Enabled = true
									bomb.OuterRing.Transparency = 0.68
									bomb.InnerFill.Transparency = 0.45
									bomb.RingStroke.Thickness = 11
									bomb.RingStroke.Transparency = 0
									bomb.RingStroke.Color = Color3.fromRGB(255, 76, 44)
									bomb.RingGui.Brightness = 3.2
									playOptionalSound("PaperBombFuse", bomb.Pos, 0.55)
								end
							end
						end
					end
				end
			end

			-- Enemigos:
			--   * Si el hueco está CAÍDO (Collapsed): lo detectan y se desvían para rodearlo.
			--   * Si el hueco está INTACTO (tablones aún puestos): pueden ser engañados, pisarlo y activarlo.
			--   * Si caen al mar: NO reaparecen; mueren con splash de agua para que la baja cuente.
			local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
			if enemiesFolder then
				for _, enemy in ipairs(enemiesFolder:GetChildren()) do
					if enemy:IsA("Model") then
						local eHum = enemy:FindFirstChildOfClass("Humanoid")
						local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
						if eHum and eHum.Health > 0 and eRoot and eRoot:IsA("BasePart") then
							local ePos = eRoot.Position
							if ePos.Y <= waterY + 3.5 and math.abs(ePos.X - orig.X) < 260 then
								playOptionalSound("WaterSplash", ePos, 0.6)
								local splash = makePart(Vector3.new(1, 1, 1), CFrame.new(ePos.X, waterY + 0.5, ePos.Z), { Name = "EnemySeaSplash", Transparency = 1 })
								markDecor(splash, false)
								splash.Parent = hazardsFolder
								spawnBurstParticles(splash, Color3.fromRGB(224, 244, 255), 3.2, 26, 8, 22, 0.8)
								task.delay(0.9, function()
									if splash.Parent then splash:Destroy() end
								end)
								eHum.Health = 0
							elseif ePos.Y >= deckY - 1 then
								for _, trap in ipairs(traps) do
									local hx = orig.X + trap.Hole.X
									local hz = orig.Z - trap.Hole.F
									local dx = ePos.X - hx
									local dz = ePos.Z - hz
									local halfW = trap.Hole.W * 0.5
									local halfL = trap.Hole.L * 0.5

									if trap.State == "Collapsed" then
										-- Hueco abierto: evitar caminar sobre él y rodearlo por un costado
										if math.abs(dx) < halfW + 4.8 and math.abs(dz) < halfL + 4.8 then
											local pushX = if math.abs(dx) >= math.abs(dz) then (if dx >= 0 then 1 else -1) else 0
											local pushZ = if pushX == 0 then (if dz >= 0 then 1 else -1) else 0
											local detour = Vector3.new(ePos.X + pushX * 9, ePos.Y, ePos.Z + pushZ * 9)
											eHum:MoveTo(detour)
											eRoot.AssemblyLinearVelocity = Vector3.new(pushX * 14, eRoot.AssemblyLinearVelocity.Y, pushZ * 14)
										end
									end
								end
							end
						end
					end
				end
			end

			-- Parpadeo, relleno creciente y detonación de kunais armados
			for _, bomb in ipairs(bombs) do
				if bomb.Armed and not bomb.Detonated then
					if now >= bomb.DetonateAt then
						detonatePaperBomb(bomb, hazardsFolder)
					else
						local progress = math.clamp((now - bomb.ArmedAt) / math.max(0.05, bomb.DetonateAt - bomb.ArmedAt), 0, 1)
						local fillDia = 2 + progress * 21
						bomb.InnerFill.Size = Vector3.new(0.16, fillDia, fillDia)
						local pulse = math.sin(now * 38) > 0
						bomb.Tag.Color = if pulse then Color3.fromRGB(255, 68, 44) else Color3.fromRGB(255, 240, 198)
						bomb.TagLight.Brightness = if pulse then 4.2 else 1.4
						bomb.OuterRing.Transparency = if pulse then 0.54 else 0.74
						bomb.RingStroke.Color = if pulse then Color3.fromRGB(255, 72, 42) else Color3.fromRGB(255, 200, 96)
					end
				end
			end

			task.wait(0.08)
		end
	end)

	if CRANE_ENABLED_TEMPLATES[z.Id] then
		task.spawn(function()
			task.wait(6.5)
			local dropsPerCycle = if z.Category == "Boss" then 2 else 1
			while stage.Parent and chamber.Parent and hazardsFolder.Parent and stageChamberTokens[stage] == token do
				local usedPositions: { Vector3 } = {}
				for _ = 1, dropsPerCycle do
					task.spawn(triggerCraneDrop, stage, token, orig, z, hazardsFolder, usedPositions)
				end
				task.wait(3)
			end
		end)
	end
end

return ZabuzaHazards
