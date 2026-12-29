--!strict
-- Módulo aparte de objetos interactivos de combate para las salas de Zabuza:
--   * Bell (Campana): onda sonora que aturde/ralentiza enemigos cercanos (cooldown 8 s).
--   * Net (Red): despliega red en el suelo que ralentiza enemigos (1 uso).
--   * OilBarrel (Barril de aceite): explosión de fuego tras 0.45 s que daña enemigos (1 uso).
--   * SupplyCrate (Caja de provisiones): cura +20 HP al jugador que la abre (1 uso).
--
-- Reglas estrictas:
--   * Solo aparecen en salas de categoría "Combat" (exactamente 2 distintos al azar).
--   * 0 objetos en salas de Evento y en la arena del Minijefe Zabuza.
--   * 0 PointLight persistentes y 0 ParticleEmitter continuos (solo :Emit en ráfaga).
--   * Validación autoritativa de efectos en servidor y limpieza garantizada al cambiar de sala.

local TweenService = game:GetService("TweenService")

local ZabuzaLayout = require(script.Parent:WaitForChild("ZabuzaLayout"))
local ZabuzaHazards = require(script.Parent:WaitForChild("ZabuzaHazards"))
local NonLinearMapCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))

export type ObjectKind = "Bell" | "Net" | "OilBarrel" | "SupplyCrate"

local ALL_OBJECT_KINDS: { ObjectKind } = { "Bell", "Net", "OilBarrel", "SupplyCrate" }

local ZabuzaObjects = {}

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
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = (castShadow == true)
end

local function finalizeModel(name: string, parts: { Instance }, pivotCf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	for _, item in ipairs(parts) do
		item.Parent = m
	end
	m.WorldPivot = pivotCf
	return m
end

local function emitBurst(parent: Instance, color: Color3, startSize: number, count: number, minSpeed: number, maxSpeed: number, life: number)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, startSize),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(life * 0.6, life)
	pe.Speed = NumberRange.new(minSpeed, maxSpeed)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = 0
	pe.Parent = parent
	pe:Emit(count)
end

local function applyTempSlowToHumanoid(hum: Humanoid, factor: number, duration: number)
	if hum.Health <= 0 then
		return
	end
	local origSpeed = hum:GetAttribute("ZabuzaObjBaseSpeed") :: number?
	if not origSpeed then
		origSpeed = hum.WalkSpeed
		hum:SetAttribute("ZabuzaObjBaseSpeed", origSpeed)
	end
	local token = ((hum:GetAttribute("ZabuzaObjSlowToken") :: number?) or 0) + 1
	hum:SetAttribute("ZabuzaObjSlowToken", token)
	hum.WalkSpeed = math.max(0, (origSpeed :: number) * factor)

	task.delay(duration, function()
		if hum.Parent and hum.Health > 0 and hum:GetAttribute("ZabuzaObjSlowToken") == token then
			local base = (hum:GetAttribute("ZabuzaObjBaseSpeed") :: number?) or 16
			hum.WalkSpeed = base
			hum:SetAttribute("ZabuzaObjBaseSpeed", nil)
		end
	end)
end

local function forEachEnemyInRadius(center: Vector3, radius: number, fn: (enemy: Model, hum: Humanoid, root: BasePart, delta: Vector3) -> ())
	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if not enemiesFolder then
		return
	end
	for _, enemy in ipairs(enemiesFolder:GetChildren()) do
		if enemy:IsA("Model") then
			local eHum = enemy:FindFirstChildOfClass("Humanoid")
			local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
			if eHum and eHum.Health > 0 and eRoot and eRoot:IsA("BasePart") then
				local delta = eRoot.Position - center
				local flat = Vector3.new(delta.X, 0, delta.Z).Magnitude
				if flat <= radius and math.abs(delta.Y) <= 14 then
					fn(enemy, eHum, eRoot, delta)
				end
			end
		end
	end
end

local function fadeAndDestroyModel(model: Model, duration: number)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			d.Enabled = false
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			TweenService:Create(d, TweenInfo.new(duration), { Transparency = 1 }):Play()
		end
	end
	task.delay(duration + 0.1, function()
		if model.Parent then
			model:Destroy()
		end
	end)
end

-- Coordenadas de bombas de ZabuzaHazards para no colocar objetos encima
local function getBombExclusionPoints(z: ZabuzaLayout.ZoneDef): { { X: number, F: number } }
	if z.Category ~= "Combat" then
		return {}
	end
	if z.Shape == "Circle" then
		return {
			{ X = -34, F = 48 }, { X = 34, F = 48 },
			{ X = -28, F = 86 }, { X = 28, F = 86 },
		}
	end
	local midF = z.CenterF
	local edgeX = math.max(16, (z.MaxX - z.MinX) * 0.5 - 12)
	return {
		{ X = -edgeX, F = midF - 18 },
		{ X = edgeX, F = midF - 12 },
		{ X = -edgeX + 4, F = midF + 20 },
		{ X = edgeX - 4, F = midF + 24 },
	}
end

--------------------------------------------------------------------
-- 1. CONSTRUCTORES DE LOS 4 OBJETOS DE COMBATE
--------------------------------------------------------------------

-- Campana de bronce oxidado en marco de madera oscura (onda aturdidora / ralentización)
local function buildBell(cf: CFrame, folder: Folder): Model
	local parts: { Instance } = {}

	local base = makePart(Vector3.new(5.6, 0.7, 3.0), cf * CFrame.new(0, 0.35, 0), {
		Name = "BellBase",
		Material = Enum.Material.Cobblestone,
		Color = ZabuzaLayout.Palette.SwampCliffDark,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, base)

	for _, sx in ipairs({ -2.1, 2.1 }) do
		local post = makePart(Vector3.new(0.8, 7.6, 0.8), cf * CFrame.new(sx, 4.1, 0), {
			Name = "BellPost",
			Material = Enum.Material.Wood,
			Color = ZabuzaLayout.Palette.SwampWoodDark,
		})
		markDecor(post, false)
		table.insert(parts, post)
	end
	local beam = makePart(Vector3.new(6.0, 0.9, 1.0), cf * CFrame.new(0, 8.0, 0), {
		Name = "BellBeam",
		Material = Enum.Material.Wood,
		Color = ZabuzaLayout.Palette.SwampWarehouseTrim,
	})
	local roofA = makePart(Vector3.new(6.6, 0.45, 2.2), cf * CFrame.new(0, 8.85, -0.75) * CFrame.Angles(math.rad(-22), 0, 0), {
		Name = "BellRoofBack",
		Material = Enum.Material.Slate,
		Color = ZabuzaLayout.Palette.SwampWarehouseRoof,
	})
	local roofB = makePart(Vector3.new(6.6, 0.45, 2.2), cf * CFrame.new(0, 8.85, 0.75) * CFrame.Angles(math.rad(22), 0, 0), {
		Name = "BellRoofFront",
		Material = Enum.Material.Slate,
		Color = ZabuzaLayout.Palette.SwampWarehouseRoof,
	})
	for _, p in ipairs({ beam, roofA, roofB }) do
		markDecor(p, false)
		table.insert(parts, p)
	end

	-- Campana colgante de bronce oxidado
	local bellPivot = cf * CFrame.new(0, 7.5, 0)
	local bellBody = makePart(Vector3.new(2.8, 2.6, 2.8), bellPivot * CFrame.new(0, -1.9, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BellBronzeBody",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(132, 114, 72),
	})
	local bellRim = makePart(Vector3.new(0.65, 3.3, 3.3), bellPivot * CFrame.new(0, -3.2, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "BellBronzeRim",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(108, 96, 62),
	})
	local cord = makePart(Vector3.new(0.22, 2.6, 0.22), bellPivot * CFrame.new(0, -4.6, 0), {
		Name = "BellCord",
		Material = Enum.Material.Fabric,
		Color = ZabuzaLayout.Palette.SwampRope,
	})
	for _, p in ipairs({ bellBody, bellRim, cord }) do
		markDecor(p, false)
	end
	local hangingBell = finalizeModel("HangingBell", { bellBody, bellRim, cord }, bellPivot)
	NonLinearMapCore.TagSway(hangingBell, "Z", 3.0, 1.2, cf.Position.X * 0.1, 0)
	table.insert(parts, hangingBell)

	local promptHost = makePart(Vector3.new(2.5, 3.5, 2.5), cf * CFrame.new(0, 2.4, 0), {
		Name = "PromptHost",
		Transparency = 1,
	})
	markDecor(promptHost, false)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BellPrompt"
	prompt.ActionText = "Tocar Campana"
	prompt.ObjectText = "Onda aturdidora"
	prompt.HoldDuration = 0.1
	prompt.MaxActivationDistance = 12
	prompt.Parent = promptHost
	table.insert(parts, promptHost)

	local model = finalizeModel("CombatObject_Bell", parts, cf)
	model:SetAttribute("ObjectKind", "Bell")

	local cooldownUntil = 0
	prompt.Triggered:Connect(function(_player: Player)
		local now = os.clock()
		if now < cooldownUntil or not model.Parent then
			return
		end
		cooldownUntil = now + 8
		prompt.Enabled = false

		-- Onda sonora visual expansiva
		local ring = makePart(Vector3.new(0.28, 3, 3), cf * CFrame.new(0, 0.35, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BellSoundWave",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(224, 212, 154),
			Transparency = 0.25,
		})
		markDecor(ring, false)
		ring.Parent = folder
		emitBurst(ring, Color3.fromRGB(238, 224, 168), 0.7, 16, 8, 22, 0.55)
		local tw = TweenService:Create(ring, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.18, 28, 28),
			Transparency = 1,
		})
		tw:Play()
		tw.Completed:Once(function()
			if ring.Parent then
				ring:Destroy()
			end
		end)

		-- Ralentiza/aturde brevemente a enemigos en radio 14
		forEachEnemyInRadius(cf.Position, 14, function(_e, hum)
			applyTempSlowToHumanoid(hum, 0.2, 2.0)
		end)

		task.delay(8, function()
			if prompt.Parent then
				prompt.Enabled = true
			end
		end)
	end)

	return model
end

-- Trípode de madera con red de pesca pesada enrollada (ralentiza área al soltarse)
local function buildNet(cf: CFrame, folder: Folder): Model
	local parts: { Instance } = {}
	local netColor = Color3.fromRGB(92, 102, 78)

	for i = 1, 3 do
		local ang = math.rad((i - 1) * 120)
		local pole = makePart(Vector3.new(0.6, 6.2, 0.6), cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 2.7, 1.35) * CFrame.Angles(math.rad(-20), 0, 0), {
			Name = "NetTripodPole_" .. tostring(i),
			Material = Enum.Material.Wood,
			Color = ZabuzaLayout.Palette.SwampWoodOld,
		})
		markDecor(pole, false)
		table.insert(parts, pole)
	end
	local bundle = makePart(Vector3.new(3.2, 1.8, 3.0), cf * CFrame.new(0, 3.8, 0) * CFrame.Angles(math.rad(10), math.rad(18), 0), {
		Name = "SuspendedNetBundle",
		Material = Enum.Material.Fabric,
		Color = netColor,
	})
	markDecor(bundle, false)
	table.insert(parts, bundle)

	for _, fx in ipairs({ -1.1, 0.2, 1.2 }) do
		local buoy = makePart(Vector3.new(0.65, 0.45, 0.45), cf * CFrame.new(fx, 2.85, 0.8), {
			Name = "NetCorkBuoy",
			Material = Enum.Material.Wood,
			Color = ZabuzaLayout.Palette.SwampRope,
		})
		markDecor(buoy, false)
		table.insert(parts, buoy)
	end

	local promptHost = makePart(Vector3.new(2.5, 3.2, 2.5), cf * CFrame.new(0, 2.0, 0), {
		Name = "PromptHost",
		Transparency = 1,
	})
	markDecor(promptHost, false)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "NetPrompt"
	prompt.ActionText = "Soltar Red"
	prompt.ObjectText = "Trampa de red"
	prompt.HoldDuration = 0.1
	prompt.MaxActivationDistance = 12
	prompt.Parent = promptHost
	table.insert(parts, promptHost)

	local model = finalizeModel("CombatObject_Net", parts, cf)
	model:SetAttribute("ObjectKind", "Net")

	local used = false
	prompt.Triggered:Connect(function(_player: Player)
		if used or not model.Parent then
			return
		end
		used = true
		prompt.Enabled = false

		-- Red desplegada sobre el suelo (radio 11 -> diámetro 22)
		local netSpread = makePart(Vector3.new(0.14, 22, 22), cf * CFrame.new(0, 0.16, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "DeployedFishingNet",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Fabric,
			Color = netColor,
			Transparency = 0.35,
		})
		markDecor(netSpread, false)
		netSpread.Parent = folder
		emitBurst(netSpread, Color3.fromRGB(132, 138, 108), 0.65, 14, 4, 14, 0.5)

		forEachEnemyInRadius(cf.Position, 11, function(_e, hum)
			applyTempSlowToHumanoid(hum, 0.55, 3.5)
		end)

		task.delay(3.5, function()
			if netSpread.Parent then
				local tw = TweenService:Create(netSpread, TweenInfo.new(0.45), { Transparency = 1 })
				tw:Play()
				tw.Completed:Once(function()
					if netSpread.Parent then
						netSpread:Destroy()
					end
				end)
			end
		end)

		fadeAndDestroyModel(model, 0.5)
	end)

	return model
end

-- Barril de aceite con franja roja de peligro y charco aceitoso al pie (explosión en área)
local function buildOilBarrel(cf: CFrame, folder: Folder): Model
	local parts: { Instance } = {}

	local oilPool = makePart(Vector3.new(0.05, 5.2, 5.2), cf * CFrame.new(0.4, 0.06, 0.2) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "OilSpill",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Glass,
		Color = Color3.fromRGB(18, 18, 22),
		Reflectance = 0.75,
		Transparency = 0.2,
	})
	local body = makePart(Vector3.new(4.2, 2.8, 2.8), cf * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "OilBarrelBody",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(48, 46, 48),
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = true,
	})
	local stripe = makePart(Vector3.new(0.75, 2.94, 2.94), cf * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "OilDangerStripe",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic,
		Color = Color3.fromRGB(196, 54, 42),
	})
	markDecor(oilPool, false)
	markDecor(stripe, false)
	table.insert(parts, oilPool)
	table.insert(parts, body)
	table.insert(parts, stripe)

	for _, hy in ipairs({ 0.75, 3.45 }) do
		local hoop = makePart(Vector3.new(0.24, 2.98, 2.98), cf * CFrame.new(0, hy, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "OilBarrelHoop",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Metal,
			Color = ZabuzaLayout.Palette.DarkIron,
		})
		markDecor(hoop, false)
		table.insert(parts, hoop)
	end

	local promptHost = makePart(Vector3.new(2.5, 3.4, 2.5), cf * CFrame.new(0, 2.2, 0), {
		Name = "PromptHost",
		Transparency = 1,
	})
	markDecor(promptHost, false)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OilBarrelPrompt"
	prompt.ActionText = "Encender Barril"
	prompt.ObjectText = "Explosión de aceite"
	prompt.HoldDuration = 0.1
	prompt.MaxActivationDistance = 12
	prompt.Parent = promptHost
	table.insert(parts, promptHost)

	local model = finalizeModel("CombatObject_OilBarrel", parts, cf)
	model:SetAttribute("ObjectKind", "OilBarrel")

	local used = false
	prompt.Triggered:Connect(function(triggerPlayer: Player)
		if used or not model.Parent then
			return
		end
		used = true
		prompt.Enabled = false
		emitBurst(body, Color3.fromRGB(255, 186, 68), 0.45, 16, 4, 12, 0.45)

		task.delay(0.45, function()
			if not folder.Parent then
				return
			end
			local blastPos = cf.Position
			local fire = makePart(Vector3.new(4, 4, 4), CFrame.new(blastPos + Vector3.new(0, 2.2, 0)), {
				Name = "OilFireball",
				Shape = Enum.PartType.Ball,
				Material = Enum.Material.Neon,
				Color = Color3.fromRGB(255, 118, 38),
				Transparency = 0.18,
			})
			local wave = makePart(Vector3.new(0.28, 4, 4), CFrame.new(blastPos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
				Name = "OilShockRing",
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Neon,
				Color = Color3.fromRGB(255, 178, 72),
				Transparency = 0.28,
			})
			markDecor(fire, false)
			markDecor(wave, false)
			fire.Parent = folder
			wave.Parent = folder
			emitBurst(fire, Color3.fromRGB(255, 116, 32), 2.8, 24, 10, 28, 0.65)
			emitBurst(fire, Color3.fromRGB(48, 46, 52), 3.6, 18, 5, 16, 1.0)

			local t1 = TweenService:Create(fire, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(22, 22, 22),
				Transparency = 1,
			})
			local t2 = TweenService:Create(wave, TweenInfo.new(0.44, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.2, 24, 24),
				Transparency = 1,
			})
			t1:Play()
			t2:Play()
			t1.Completed:Once(function()
				if fire.Parent then
					fire:Destroy()
				end
			end)
			t2.Completed:Once(function()
				if wave.Parent then
					wave:Destroy()
				end
			end)

			forEachEnemyInRadius(blastPos, 12, function(_e, hum, root, delta)
				hum:TakeDamage(28)
				local flat = Vector3.new(delta.X, 0, delta.Z)
				local dir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
				pcall(function()
					root.AssemblyLinearVelocity = dir * 24 + Vector3.new(0, 10, 0)
				end)
			end)

			-- Daño leve al jugador si quedó pegado (minHp = 1 para evitar instakill)
			local char = triggerPlayer.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			local pHum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if root and pHum and pHum.Health > 0 then
				local flat = Vector3.new(root.Position.X - blastPos.X, 0, root.Position.Z - blastPos.Z).Magnitude
				if flat <= 9 then
					pHum.Health = math.max(1, pHum.Health - 6)
				end
			end

			if model.Parent then
				model:Destroy()
			end
		end)
	end)

	return model
end

-- Caja de provisiones reforzada con distintivo verde/dorado (cura +20 HP al jugador)
local function buildSupplyCrate(cf: CFrame, folder: Folder): Model
	local parts: { Instance } = {}

	local crate = makePart(Vector3.new(4.2, 3.0, 3.4), cf * CFrame.new(0, 1.5, 0), {
		Name = "SupplyCrateBody",
		Material = Enum.Material.WoodPlanks,
		Color = ZabuzaLayout.Palette.SwampWoodOld,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = true,
	})
	local lid = makePart(Vector3.new(4.4, 0.55, 3.6), cf * CFrame.new(0, 3.25, 0), {
		Name = "SupplyCrateLid",
		Material = Enum.Material.Wood,
		Color = ZabuzaLayout.Palette.SwampWoodDark,
	})
	local emblem = makePart(Vector3.new(1.2, 1.2, 0.2), cf * CFrame.new(0, 1.65, 1.75), {
		Name = "SupplyCrossBadge",
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(92, 224, 146),
		Transparency = 0.2,
	})
	local strap = makePart(Vector3.new(4.45, 0.35, 3.65), cf * CFrame.new(0, 1.6, 0), {
		Name = "SupplyMetalStrap",
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(168, 148, 86),
	})
	local canteen = makePart(Vector3.new(0.8, 1.1, 0.8), cf * CFrame.new(-1.0, 3.9, 0.2), {
		Name = "SupplyCanteen",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(118, 142, 114),
	})
	local smallRope = makeWedge(Vector3.new(1.2, 0.5, 1.4), cf * CFrame.new(1.1, 3.75, -0.2), {
		Name = "SupplyBundle",
		Material = Enum.Material.Fabric,
		Color = ZabuzaLayout.Palette.SwampRope,
	})
	for _, p in ipairs({ lid, emblem, strap, canteen, smallRope }) do
		markDecor(p, false)
		table.insert(parts, p)
	end
	table.insert(parts, crate)

	local promptHost = makePart(Vector3.new(2.5, 3.2, 2.5), cf * CFrame.new(0, 2.0, 0), {
		Name = "PromptHost",
		Transparency = 1,
	})
	markDecor(promptHost, false)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SupplyPrompt"
	prompt.ActionText = "Abrir Provisiones"
	prompt.ObjectText = "Cura +20 HP"
	prompt.HoldDuration = 0.1
	prompt.MaxActivationDistance = 12
	prompt.Parent = promptHost
	table.insert(parts, promptHost)

	local model = finalizeModel("CombatObject_SupplyCrate", parts, cf)
	model:SetAttribute("ObjectKind", "SupplyCrate")

	local used = false
	prompt.Triggered:Connect(function(player: Player)
		if used or not model.Parent then
			return
		end
		used = true
		prompt.Enabled = false

		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum and hum.Health > 0 then
			hum.Health = math.min(hum.MaxHealth, hum.Health + 20)
		end

		local burstAnchor = makePart(Vector3.new(0.5, 0.5, 0.5), cf * CFrame.new(0, 2.4, 0), {
			Name = "HealBurstAnchor",
			Transparency = 1,
		})
		markDecor(burstAnchor, false)
		burstAnchor.Parent = folder
		emitBurst(burstAnchor, Color3.fromRGB(98, 232, 152), 0.75, 14, 4, 12, 0.75)
		emitBurst(burstAnchor, Color3.fromRGB(255, 224, 128), 0.45, 8, 3, 9, 0.65)
		task.delay(1.0, function()
			if burstAnchor.Parent then
				burstAnchor:Destroy()
			end
		end)

		fadeAndDestroyModel(model, 0.45)
	end)

	return model
end

--------------------------------------------------------------------
-- 2. SELECCIÓN SEGURA Y SPAWN DE 2 OBJETOS POR SALA DE COMBATE
--------------------------------------------------------------------
local function isSafeObjectSpot(
	lx: number,
	lf: number,
	z: ZabuzaLayout.ZoneDef,
	holes: { ZabuzaHazards.WorldHoleDef },
	bombs: { { X: number, F: number } },
	chosen: { { X: number, F: number } }
): boolean
	-- Dentro del perímetro interior con margen
	if z.Shape == "Circle" and z.Radius then
		local distC = math.sqrt((lx - z.CenterX) ^ 2 + (lf - z.CenterF) ^ 2)
		if distC > z.Radius - 12 then
			return false
		end
	else
		if lx < z.MinX + 12 or lx > z.MaxX - 12 or lf < z.MinF + 12 or lf > z.MaxF - 12 then
			return false
		end
	end

	-- Lejos de la entrada
	if math.sqrt(lx ^ 2 + (lf - z.EntryF) ^ 2) < 20 then
		return false
	end

	-- Centro despejado para combate
	if math.sqrt((lx - z.CenterX) ^ 2 + (lf - z.CenterF) ^ 2) < 18 then
		return false
	end

	-- Lejos de bahías de puertas
	for _, bay in ipairs(z.DoorBays) do
		local distBay = math.sqrt((lx - bay.X) ^ 2 + (lf - bay.F) ^ 2)
		if distBay < bay.Width * 0.5 + 10 then
			return false
		end
	end

	-- Lejos de huecos de tablones podridos
	for _, h in ipairs(holes) do
		if math.sqrt((lx - h.X) ^ 2 + (lf - h.F) ^ 2) < 12 + math.max(h.W, h.L) * 0.5 then
			return false
		end
	end

	-- Lejos de papeles bomba
	for _, b in ipairs(bombs) do
		if math.sqrt((lx - b.X) ^ 2 + (lf - b.F) ^ 2) < 11 then
			return false
		end
	end

	-- Separación entre objetos
	for _, other in ipairs(chosen) do
		if math.sqrt((lx - other.X) ^ 2 + (lf - other.F) ^ 2) < 24 then
			return false
		end
	end

	return true
end

function ZabuzaObjects.SpawnForChamber(
	stage: Model,
	chamber: Model,
	z: ZabuzaLayout.ZoneDef,
	rng: Random?
): { ObjectKind }
	local existing = chamber:FindFirstChild("CombatObjects")
	if existing then
		existing:Destroy()
	end

	-- Cero objetos en salas de Evento y en la arena del Minijefe Zabuza
	if z.Category ~= "Combat" then
		chamber:SetAttribute("SpawnedObjects", "")
		return {}
	end

	local r = rng or Random.new()
	local pool = table.clone(ALL_OBJECT_KINDS)
	for i = #pool, 2, -1 do
		local j = r:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local selectedKinds: { ObjectKind } = { pool[1], pool[2] }

	local holes = ZabuzaHazards.GetDeckHolesForTemplate(z.Id)
	local bombs = getBombExclusionPoints(z)
	local orig = stage:GetPivot().Position
	local deckY = ZabuzaLayout.DECK_Y

	local folder = Instance.new("Folder")
	folder.Name = "CombatObjects"
	folder.Parent = chamber

	local chosen: { { X: number, F: number } } = {}
	local spawned: { ObjectKind } = {}

	-- Candidatos preferidos distribuidos en los bordes seguros para garantizar 2 puntos rápidos
	local fallbackSpots = {
		{ X = -34, F = 24 }, { X = 34, F = 24 },
		{ X = -32, F = 86 }, { X = 32, F = 86 },
		{ X = -38, F = 62 }, { X = 38, F = 62 },
	}

	for _, kind in ipairs(selectedKinds) do
		local picked: { X: number, F: number }? = nil
		for _ = 1, 45 do
			local lx: number
			local lf: number
			if z.Shape == "Circle" and z.Radius then
				local ang = r:NextNumber(0, math.pi * 2)
				local rad = r:NextNumber(22, math.max(24, z.Radius - 14))
				lx = z.CenterX + math.cos(ang) * rad
				lf = z.CenterF + math.sin(ang) * rad
			else
				lx = r:NextNumber(z.MinX + 14, z.MaxX - 14)
				lf = r:NextNumber(z.MinF + 14, z.MaxF - 14)
			end
			if isSafeObjectSpot(lx, lf, z, holes, bombs, chosen) then
				picked = { X = lx, F = lf }
				break
			end
		end

		if not picked then
			for _, fb in ipairs(fallbackSpots) do
				if isSafeObjectSpot(fb.X, fb.F, z, holes, bombs, chosen) then
					picked = { X = fb.X, F = fb.F }
					break
				end
			end
		end

		if picked then
			table.insert(chosen, picked)
			table.insert(spawned, kind)
			local cf = ZabuzaLayout.ToCFrame(orig, picked.X, deckY, picked.F, r:NextNumber(0, 360))
			local objModel: Model = if kind == "Bell"
				then buildBell(cf, folder)
				elseif kind == "Net" then buildNet(cf, folder)
				elseif kind == "OilBarrel" then buildOilBarrel(cf, folder)
				else buildSupplyCrate(cf, folder)
			objModel.Parent = folder
		end
	end

	chamber:SetAttribute("SpawnedObjects", table.concat(spawned, ","))
	return spawned
end

return ZabuzaObjects
