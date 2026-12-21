--!strict
-- Controlador modular de efectos visuales (VFX) en cliente: despacha efectos de habilidades por personaje,
-- proyectiles de ataque básico, estelas de Dash (ej. Equipo de Maniobras 3D) y números flotantes de daño.
-- Propietario: Rol 4 (Especialista de UI, Cámara, VFX, Animaciones y Audio).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Skins = require(Shared:WaitForChild("Definitions"):WaitForChild("Skins"))

local VFXFolder = script.Parent:WaitForChild("VFX")
local HeroVFX = VFXFolder:WaitForChild("Heroes")
local EnemyVFX = VFXFolder:WaitForChild("Enemies")

local LimitlessVFX = require(HeroVFX:WaitForChild("JJK_Limitless"))
local FoxNinjaVFX = require(HeroVFX:WaitForChild("NAR_FoxNinja"))
local AntiMagicVFX = require(HeroVFX:WaitForChild("BC_AntiMagic"))
local MidRankDemonVFX = require(EnemyVFX:WaitForChild("MidRankDemonVFX"))
local VettoVFX = require(EnemyVFX:WaitForChild("VettoVFX"))

local VFXController = {}

local basicProjectiles: { [number]: BasePart } = {}

local function getVfxFolder(): Folder
	local existing = workspace:FindFirstChild("ClientVFX")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientVFX"
	folder.Parent = workspace
	return folder
end

-- Genera una estela rápida de viento/gas al ejecutar un Dash de movilidad
function VFXController.SpawnDashTrail(origin: Vector3, direction: Vector3, distance: number)
	local trail = Instance.new("Part")
	trail.Name = "DashGasTrailVFX"
	trail.Anchored = true
	trail.CanCollide = false
	trail.CastShadow = false
	trail.Material = Enum.Material.Neon
	trail.Color = Color3.fromRGB(215, 240, 255)
	trail.Transparency = 0.35
	trail.Size = Vector3.new(1.8, 1.2, distance)
	trail.CFrame = CFrame.lookAt(origin + direction * (distance * 0.5), origin + direction * distance)
	trail.Parent = getVfxFolder()

	local tween = TweenService:Create(
		trail,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1, Size = Vector3.new(0.4, 0.4, distance) }
	)
	tween:Play()
	tween.Completed:Connect(function()
		trail:Destroy()
	end)
end

-- Proyectil ligero para el ataque básico (click izquierdo)
function VFXController.SpawnBasicAttack(
	castId: number,
	origin: Vector3,
	direction: Vector3,
	speed: number,
	range: number,
	color: Color3
)
	local bolt = Instance.new("Part")
	bolt.Name = "BasicAttackBoltVFX"
	bolt.Anchored = true
	bolt.CanCollide = false
	bolt.CastShadow = false
	bolt.Material = Enum.Material.Neon
	bolt.Color = color
	bolt.Size = Vector3.new(1.1, 0.7, 2.8)
	bolt.CFrame = CFrame.lookAt(origin, origin + direction)
	bolt.Parent = getVfxFolder()
	basicProjectiles[castId] = bolt

	local duration = range / math.max(1, speed)
	local targetCF = CFrame.lookAt(origin + direction * range, origin + direction * (range + 4))
	local tween = TweenService:Create(
		bolt,
		TweenInfo.new(duration, Enum.EasingStyle.Linear),
		{ CFrame = targetCF, Transparency = 0.7 }
	)
	tween:Play()
	tween.Completed:Connect(function()
		if basicProjectiles[castId] == bolt then
			basicProjectiles[castId] = nil
		end
		if bolt.Parent then
			bolt:Destroy()
		end
	end)
end

function VFXController.SpawnBasicImpact(castId: number, position: Vector3)
	local existing = basicProjectiles[castId]
	local color = Color3.fromRGB(120, 200, 255)
	if existing then
		color = existing.Color
		basicProjectiles[castId] = nil
		if existing.Parent then
			existing:Destroy()
		end
	end

	local spark = Instance.new("Part")
	spark.Name = "BasicImpactVFX"
	spark.Shape = Enum.PartType.Ball
	spark.Anchored = true
	spark.CanCollide = false
	spark.CastShadow = false
	spark.Material = Enum.Material.Neon
	spark.Color = color
	spark.Size = Vector3.new(1.2, 1.2, 1.2)
	spark.Position = position
	spark.Parent = getVfxFolder()

	local pop = TweenService:Create(
		spark,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(3.4, 3.4, 3.4), Transparency = 1 }
	)
	pop:Play()
	pop.Completed:Connect(function()
		spark:Destroy()
	end)
end

-- Número flotante de daño sobre el enemigo golpeado
function VFXController.SpawnDamageNumber(worldPos: Vector3, amount: number)
	local anchor = Instance.new("Part")
	anchor.Name = "DamageNumberAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = worldPos + Vector3.new(math.random(-15, 15) / 10, 0, math.random(-15, 15) / 10)
	anchor.Parent = getVfxFolder()

	local gui = Instance.new("BillboardGui")
	gui.Size = if amount >= 120 then UDim2.new(0, 120, 0, 44) else UDim2.new(0, 90, 0, 34)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "-" .. tostring(amount)
	lbl.TextColor3 = if amount >= 120
		then Color3.fromRGB(225, 125, 255)
		else Color3.fromRGB(255, 235, 95)
	lbl.TextStrokeTransparency = 0.15
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Parent = gui

	local rise = TweenService:Create(
		anchor,
		TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = anchor.Position + Vector3.new(0, 3.5, 0) }
	)
	local fade = TweenService:Create(
		lbl,
		TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	rise:Play()
	fade:Play()
	rise.Completed:Connect(function()
		anchor:Destroy()
	end)
end

-- Resuelve el override visual de la skin equipada para el slot lanzado
local function resolveAbilityVisual(data: { [string]: any }, fallbackSlot: string): Types.AbilityVisualOverride?
	local skinId = data.SkinId
	if typeof(skinId) ~= "string" or skinId == "" then
		return nil
	end
	local skinDef = Skins.GetById(skinId)
	if not skinDef or not skinDef.AbilityVisuals then
		return nil
	end
	local slotKey = if typeof(data.Slot) == "string" and data.Slot ~= "" then data.Slot else fallbackSlot
	return skinDef.AbilityVisuals[slotKey]
end

-- Enrutador de eventos del Remote AbilityEffect (solo efectos visuales; cooldowns/rechazos los maneja UI)
function VFXController.HandleEffect(kind: string, data: { [string]: any })
	if kind == "DemonArrow" then
		MidRankDemonVFX.SpawnArrow(data)
		return
	elseif kind == "DemonArrowStop" then
		MidRankDemonVFX.StopArrow(data.ProjectileId)
		return
	elseif kind == "DemonAim" then
		MidRankDemonVFX.SpawnAim(data)
		return
	elseif kind == "DemonImpact" or kind == "DemonMeleeImpact" then
		MidRankDemonVFX.SpawnImpact(data)
		return
	elseif kind == "DemonTelegraph" then
		MidRankDemonVFX.SpawnTelegraph(data)
		return
	elseif kind == "DemonDeath" then
		MidRankDemonVFX.SpawnDeath(data)
		return
	end
	if kind == "Hit" then
		VFXController.SpawnDamageNumber(data.Position, data.Damage)
		return
	elseif kind == "Dash" then
		VFXController.SpawnDashTrail(data.Origin, data.Direction, data.Distance or 22)
		return
	elseif kind == "Dodge" then
		FoxNinjaVFX.SpawnSubstitutionDodge(data.Position)
		return
	elseif kind == "ClonePoof" then
		FoxNinjaVFX.SpawnSmokePuff(data.Position, data.Spawn == true)
		return
	elseif kind == "Stun" then
		AntiMagicVFX.SpawnStunEffect(data.Enemy, data.Position, data.Duration or 1.4)
		return
	elseif kind == "AntiMagicNegate" then
		AntiMagicVFX.SpawnAntiMagicNegate(data.Position)
		return
	elseif kind == "VettoBeastMagic"
		or kind == "VettoBeastMagicStart"
		or kind == "VettoBeastMagicGolpe"
		or kind == "VettoAttackCancel"
		or kind == "VettoEnrage"
		or kind == "VettoCurseGrip"
		or kind == "VettoMythicalBeast"
		or kind == "VettoGalleryVFX" then
		VettoVFX.PlayEffect(kind, data)
		return
	end

	local abilityId = data.AbilityId
	if data.Kind == "BasicAttack" and kind == "Cast" then
		local visual = resolveAbilityVisual(data, "BasicAttack")
		local boltColor = if visual and visual.PrimaryColor
			then visual.PrimaryColor
			else (data.Color or Color3.fromRGB(120, 200, 255))
		VFXController.SpawnBasicAttack(
			data.CastId or 0,
			data.Origin,
			data.Direction,
			data.Speed,
			data.Range,
			boltColor
		)
	elseif kind == "Impact" and basicProjectiles[data.CastId or -1] then
		VFXController.SpawnBasicImpact(data.CastId, data.Position)
	elseif abilityId == "LapseBlue" and kind == "Cast" then
		local visual = resolveAbilityVisual(data, "Skill1")
		LimitlessVFX.SpawnBlue(
			data.Position,
			data.Radius,
			data.Duration,
			if visual then visual.PrimaryColor else nil
		)
	elseif abilityId == "ReversalRed" then
		if kind == "Cast" then
			LimitlessVFX.SpawnRedProjectile(data.CastId or 0, data.Origin, data.Direction, data.Speed, data.Range)
		elseif kind == "Impact" then
			LimitlessVFX.SpawnRedImpact(data.CastId or 0, data.Position, data.Radius, data.Converged == true)
		end
	elseif abilityId == "HollowPurple" then
		if kind == "Charge" then
			LimitlessVFX.SpawnPurpleCharge(data.Position, data.Direction, data.Duration)
		elseif kind == "Cast" then
			LimitlessVFX.SpawnPurpleCast(data.Origin, data.Direction, data.Speed, data.Range, data.Radius)
		end
	elseif abilityId == "Rasengan" then
		if kind == "Cast" then
			FoxNinjaVFX.SpawnRasenganCharge(
				data.CasterUserId or 0,
				data.Origin,
				data.Direction,
				data.Duration or 0.36,
				data.Odama == true
			)
		elseif kind == "Impact" then
			FoxNinjaVFX.SpawnRasenganImpact(data.Position, data.Radius or 9.5, data.Odama == true)
		end
	elseif abilityId == "KuramaMode" and kind == "Cast" then
		FoxNinjaVFX.SpawnKuramaActivation(data.Position)
	elseif abilityId == "AntiMagicSlash" and kind == "Cast" then
		AntiMagicVFX.SpawnMeleeSlash(data.Origin, data.Direction, data.Range or 11, data.Union == true)
	elseif abilityId == "AntiMagicBurst" then
		if kind == "Cast" then
			AntiMagicVFX.SpawnRangedBurstBolt(
				data.CastId or 0,
				data.Origin,
				data.Direction,
				data.Speed or 135,
				data.Range or 42,
				data.Union == true
			)
		elseif kind == "Impact" then
			AntiMagicVFX.SpawnRangedImpact(data.CastId or 0, data.Position)
		end
	elseif abilityId == "WeaponSwap" and kind == "Cast" then
		AntiMagicVFX.SpawnWeaponSwap(data.Position, tostring(data.Stance or "Melee"))
	elseif abilityId == "AntiMagicTornado" and kind == "Cast" then
		AntiMagicVFX.SpawnTornado(
			data.CasterUserId or 0,
			data.Radius or 11,
			data.Duration or 2.5,
			data.Union == true
		)
	elseif abilityId == "BullThrust" then
		if kind == "Cast" then
			AntiMagicVFX.SpawnBullCharge(
				data.CasterUserId or 0,
				data.Origin,
				data.Direction,
				data.Duration or 0.38,
				data.Union == true
			)
		elseif kind == "Impact" then
			AntiMagicVFX.SpawnBullImpact(data.Position, data.Radius or 7.5, data.Union == true)
		end
	elseif abilityId == "DevilUnion" and kind == "Cast" then
		AntiMagicVFX.SpawnUnionActivation(data.Position)
	end
end

return VFXController
