--!strict
-- Kit del Shinobi del Zorro (NAR_FoxNinja):
--   Innata   — Vitalidad del Zorro: regeneración de vida que escala con cada nivel (aplicada en HeroRuntime).
--   Pasiva   — Sustitución: 5% / 10% / 12% / 16% de probabilidad de esquivar ataques con un tronco + humo.
--   Skill1   — Clones de Sombra: invoca 1/2/3/4 clones con 10% de tu Vida Máx y 20% de tu daño actual.
--   Skill2   — Rasengan: embiste hasta el primer enemigo y libera una onda de daño en área.
--   Ultimate — Modo Kurama: +35%/+55%/+80% de potencia en habilidades, clones y básicos + cadencia y velocidad.
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local RunService = game:GetService("RunService")

local CombatFolder = script.Parent.Parent
local KitTypes = require(CombatFolder:WaitForChild("KitTypes"))
local CombatUtil = require(CombatFolder:WaitForChild("CombatUtil"))
local StatusEffects = require(CombatFolder:WaitForChild("StatusEffects"))

local AUGMENT_MULTICLONE = "FoxNinja_MultiClone"
local AUGMENT_ODAMA = "FoxNinja_OdamaRasengan"
local AUGMENT_KURAMA_LINK = "FoxNinja_KuramaLink"

local activeClonesByPlayer: { [Player]: { Model } } = {}
local kuramaTokens: { [Player]: number } = {}

local function getAlliesFolder(): Folder
	local existing = workspace:FindFirstChild("ActiveAllies")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "ActiveAllies"
	folder.Parent = workspace
	return folder
end

local function createCloneHealthBar(head: BasePart)
	local gui = Instance.new("BillboardGui")
	gui.Name = "CloneHealthGui"
	gui.Size = UDim2.new(0, 96, 0, 26)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.AlwaysOnTop = true
	gui.Parent = head

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.55, 0)
	title.BackgroundTransparency = 1
	title.Text = "Clon de Sombra"
	title.TextColor3 = Color3.fromRGB(255, 195, 95)
	title.TextStrokeTransparency = 0.25
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.Parent = gui

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, 0, 0.34, 0)
	barBg.Position = UDim2.new(0, 0, 0.6, 0)
	barBg.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
	barBg.BorderSizePixel = 0
	barBg.Parent = gui

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 165, 45)
	fill.BorderSizePixel = 0
	fill.Parent = barBg

	return fill
end

local function buildCloneModel(sourceChar: Model, spawnPos: Vector3, maxHp: number, walkSpeed: number): (Model, BasePart, Humanoid)
	local prevArchivable = sourceChar.Archivable
	sourceChar.Archivable = true
	local ok, cloned = pcall(function()
		return sourceChar:Clone()
	end)
	sourceChar.Archivable = prevArchivable

	local model: Model
	local root: BasePart?
	local hum: Humanoid?

	if ok and cloned then
		model = cloned
		model.Name = "ShadowClone"
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BaseScript") or desc:IsA("ForceField") or desc:IsA("BillboardGui") or desc:IsA("Highlight") then
				desc:Destroy()
			elseif desc:IsA("BasePart") then
				desc.Anchored = false
				desc.CanCollide = false
			end
		end
		root = (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart) :: BasePart?
		hum = model:FindFirstChildOfClass("Humanoid")
	else
		model = Instance.new("Model")
		model.Name = "ShadowClone"
	end

	-- Respaldo si el avatar no pudo clonarse completo
	if not root or not hum then
		model:ClearAllChildren()
		local hrp = Instance.new("Part")
		hrp.Name = "HumanoidRootPart"
		hrp.Size = Vector3.new(2, 2, 1)
		hrp.Transparency = 1
		hrp.CanCollide = false
		hrp.Parent = model

		local body = Instance.new("Part")
		body.Name = "Torso"
		body.Size = Vector3.new(2, 2.4, 1.1)
		body.Color = Color3.fromRGB(245, 135, 35)
		body.Material = Enum.Material.SmoothPlastic
		body.CanCollide = false
		body.CFrame = hrp.CFrame
		body.Parent = model

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hrp
		weld.Part1 = body
		weld.Parent = body

		local newHum = Instance.new("Humanoid")
		newHum.HipHeight = 2
		newHum.Parent = model

		root = hrp
		hum = newHum
	end

	local finalRoot = root :: BasePart
	local finalHum = hum :: Humanoid
	finalHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	finalHum.MaxHealth = maxHp
	finalHum.Health = maxHp
	finalHum.WalkSpeed = walkSpeed

	-- Contorno sutil naranja de chakra para distinguir clones del jugador real
	local aura = Instance.new("Highlight")
	aura.FillColor = Color3.fromRGB(255, 155, 45)
	aura.FillTransparency = 0.78
	aura.OutlineColor = Color3.fromRGB(255, 200, 90)
	aura.OutlineTransparency = 0.25
	aura.Parent = model

	local headPart = model:FindFirstChild("Head")
	local barAnchor: BasePart = if headPart and headPart:IsA("BasePart") then headPart else finalRoot
	local fill = createCloneHealthBar(barAnchor)
	finalHum.HealthChanged:Connect(function(hp)
		fill.Size = UDim2.fromScale(math.clamp(hp / math.max(1, finalHum.MaxHealth), 0, 1), 1)
	end)

	model.PrimaryPart = finalRoot
	model:PivotTo(CFrame.new(spawnPos))
	model.Parent = getAlliesFolder()
	pcall(function()
		finalRoot:SetNetworkOwner(nil)
	end)

	return model, finalRoot, finalHum
end

local Kit: KitTypes.CharacterKit = {}

--------------------------------------------------------------------
-- PASIVA: SUSTITUCIÓN (5% / 10% / 12% / 16% esquiva)
--------------------------------------------------------------------
Kit.PassiveTickInterval = 0.4

function Kit.PassiveTick(ctx: KitTypes.PassiveContext)
	local dodge = ctx.RankDef.DodgeChance or 0
	if ctx.Character:GetAttribute("DodgeChance") ~= dodge then
		ctx.Character:SetAttribute("DodgeChance", dodge)
	end
end

--------------------------------------------------------------------
-- SKILL1: CLONES DE SOMBRA (1/2/3/4 clones, 20% daño, 10% vida)
--------------------------------------------------------------------
function Kit.Skill1(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local count = (rd.CloneCount or 1) + (if ctx.HasAugment(AUGMENT_MULTICLONE) then 1 else 0)
	local duration = (rd.Duration or 8) + (if ctx.HasAugment(AUGMENT_MULTICLONE) then 3 else 0)
	local damageRatio = rd.CloneDamageRatio or 0.20
	local healthRatio = rd.CloneHealthRatio or 0.10

	-- Desvanecer clones anteriores del mismo jugador al re-invocar
	local existing = activeClonesByPlayer[ctx.Player]
	if existing then
		for _, oldClone in ipairs(existing) do
			if oldClone.Parent then
				local oldRoot = CombatUtil.GetRoot(oldClone)
				if oldRoot then
					ctx.FireEffect("ClonePoof", { Position = oldRoot.Position })
				end
				oldClone:Destroy()
			end
		end
	end

	local cloneList: { Model } = {}
	activeClonesByPlayer[ctx.Player] = cloneList

	local cloneMaxHp = math.max(10, math.floor(ctx.Humanoid.MaxHealth * healthRatio + 0.5))
	local cloneWalkSpeed = ctx.Humanoid.WalkSpeed + 3
	local baseAngle = math.atan2(ctx.AimDirection.Z, ctx.AimDirection.X)

	for i = 1, count do
		local spread = (i - (count + 1) * 0.5) * 0.65
		local angle = baseAngle + spread
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 5.5
		local spawnPos = CombatUtil.ClampToArena(ctx.Root.Position + offset, 4)

		local cloneModel, cloneRoot, cloneHum = buildCloneModel(ctx.Character, spawnPos, cloneMaxHp, cloneWalkSpeed)
		cloneModel:SetAttribute("OwnerUserId", ctx.Player.UserId)
		table.insert(cloneList, cloneModel)

		ctx.FireEffect("ClonePoof", { Position = spawnPos, Spawn = true })

		task.spawn(function()
			local expiresAt = os.clock() + duration
			local lastHit = 0
			local attackCooldown = 0.68
			local attackRange = 5.8

			while os.clock() < expiresAt and cloneModel.Parent and cloneHum.Health > 0 and ctx.IsActive() do
				local nearestEnemy: Model? = nil
				local nearestDist = math.huge
				for _, enemy in ipairs(ctx.GetEnemies()) do
					if CombatUtil.IsAlive(enemy) then
						local eRoot = CombatUtil.GetRoot(enemy)
						if eRoot then
							local d = CombatUtil.FlatDistance(cloneRoot.Position, eRoot.Position)
							if d < nearestDist then
								nearestDist = d
								nearestEnemy = enemy
							end
						end
					end
				end

				if nearestEnemy then
					local eRoot = CombatUtil.GetRoot(nearestEnemy)
					if eRoot then
						local hitReach = attackRange + (if CombatUtil.IsBoss(nearestEnemy) then CombatUtil.BOSS_HIT_BONUS else 0)
						if nearestDist > hitReach then
							cloneHum:MoveTo(eRoot.Position)
						else
							cloneHum:MoveTo(cloneRoot.Position)
							local now = os.clock()
							if now - lastHit >= attackCooldown then
								lastHit = now
								-- 20% exacto del ataque actual de Naruto (escala con Nivel, Ítems y Modo Kurama)
								local cloneDamage = math.max(1, math.floor(ctx.GetBasicAttackDamage() * damageRatio + 0.5))
								local dir = CombatUtil.Flat(eRoot.Position - cloneRoot.Position)
								if dir.Magnitude > 0.1 then
									cloneRoot.CFrame = CFrame.lookAt(cloneRoot.Position, cloneRoot.Position + dir.Unit)
								end
								ctx.DealDamage(nearestEnemy, cloneDamage)
							end
						end
					end
				end

				task.wait(0.18)
			end

			if cloneModel.Parent then
				ctx.FireEffect("ClonePoof", { Position = cloneRoot.Position })
				cloneModel:Destroy()
			end
		end)
	end
end

--------------------------------------------------------------------
-- SKILL2: RASENGAN (embestida + impacto al contacto + onda expansiva)
--------------------------------------------------------------------
-- Busca el primer contacto en todo el tramo recorrido, incluso entre fotogramas.
local function findRasenganContact(enemies: { Model }, from: Vector3, to: Vector3): Vector3?
	local segment = CombatUtil.Flat(to - from)
	local length = segment.Magnitude
	local direction = if length > 1e-4 then segment / length else Vector3.zero
	local firstDistance = math.huge
	local firstCenterDistance = math.huge
	local impactPosition: Vector3? = nil

	for _, enemy in ipairs(enemies) do
		local root = CombatUtil.GetRoot(enemy)
		if root and CombatUtil.IsAlive(enemy) then
			local offset = CombatUtil.Flat(root.Position - from)
			local radius = 3.2 + (if CombatUtil.IsBoss(enemy) then CombatUtil.BOSS_HIT_BONUS else 0)
			local centerDistance = offset.Magnitude
			local contactDistance: number? = nil
			if centerDistance <= radius then
				contactDistance = 0
			elseif length > 1e-4 then
				local projection = offset:Dot(direction)
				local perpendicularSquared = math.max(0, offset:Dot(offset) - projection * projection)
				if perpendicularSquared <= radius * radius then
					local entry = projection - math.sqrt(radius * radius - perpendicularSquared)
					if entry >= 0 and entry <= length then
						contactDistance = entry
					end
				end
			end

			if contactDistance ~= nil and (contactDistance < firstDistance
				or (contactDistance == firstDistance and centerDistance < firstCenterDistance)) then
				firstDistance = contactDistance
				firstCenterDistance = centerDistance
				impactPosition = root.Position
			end
		end
	end
	return impactPosition
end

function Kit.Skill2(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local range = rd.Range or 28
	local hasOdama = ctx.HasAugment(AUGMENT_ODAMA)
	local explosionRadius = (rd.Radius or 9.5) * (if hasOdama then 1.35 else 1.0)
	local damageMult = if hasOdama then 1.25 else 1.0
	local damage = ctx.ComputeDamage((rd.Damage or 55) * damageMult)
	local knockback = rd.KnockbackDistance or 10

	local dir = ctx.AimDirection
	local startPos = ctx.Root.Position
	local windup = 0.32
	local chargeDuration = 0.36

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		CasterUserId = ctx.Player.UserId,
		Origin = startPos,
		Direction = dir,
		StartedAt = workspace:GetServerTimeNow(),
		Windup = windup,
		Duration = chargeDuration,
		Odama = hasOdama,
	})

	local chargeDrive = CombatUtil.CreateHorizontalDrive(ctx.Root, "RasenganDrive")
	chargeDrive.PlaneVelocity = Vector2.zero
	task.wait(windup)
	if not ctx.IsActive() or not chargeDrive.Parent then
		chargeDrive:Destroy()
		ctx.FireEffect("Cancel", { AbilityId = ctx.AbilityId, CastId = ctx.CastId, CasterUserId = ctx.Player.UserId })
		return
	end
	startPos = ctx.Root.Position
	local targetEndPos = CombatUtil.ClampToArena(startPos + dir * range, 4)
	local chargeVelocity = (targetEndPos - startPos) / chargeDuration
	local elapsed = 0
	local previousPos = startPos
	local explodePos = findRasenganContact(ctx.GetEnemies(), startPos, startPos)
	if not explodePos then
		chargeDrive.PlaneVelocity = Vector2.new(chargeVelocity.X, chargeVelocity.Z)
	end

	while not explodePos and elapsed < chargeDuration and ctx.IsActive() do
		local dt = RunService.Heartbeat:Wait()
		elapsed += dt
		if not ctx.IsActive() then
			break
		end
		local currentPos = ctx.Root.Position
		explodePos = findRasenganContact(ctx.GetEnemies(), previousPos, currentPos)
		previousPos = currentPos
	end
	chargeDrive:Destroy()
	if ctx.Root.Parent and ctx.IsActive() then
		local velocity = ctx.Root.AssemblyLinearVelocity
		ctx.Root.AssemblyLinearVelocity = Vector3.new(0, velocity.Y, 0)
	end
	if not ctx.IsActive() or not explodePos then
		ctx.FireEffect("Cancel", { AbilityId = ctx.AbilityId, CastId = ctx.CastId, CasterUserId = ctx.Player.UserId })
		return
	end

	ctx.FireEffect("Impact", {
		CasterUserId = ctx.Player.UserId,
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		Position = explodePos,
		Radius = explosionRadius,
		Odama = hasOdama,
	})

	-- La onda aplica un solo golpe por enemigo y empuja desde su centro.
	local damaged: { [Model]: boolean } = {}
	for _, enemy in ipairs(CombatUtil.GetEnemiesInRadius(ctx.GetEnemies(), explodePos, explosionRadius)) do
		if not damaged[enemy] then
			damaged[enemy] = true
			if ctx.DealDamage(enemy, damage) then
				local root = CombatUtil.GetRoot(enemy)
				local pushOrigin = explodePos
				if root and CombatUtil.FlatDistance(root.Position, explodePos) < 0.1 then
					pushOrigin = explodePos - dir
				end
				StatusEffects.Knockback(enemy, pushOrigin, knockback, 0.26)
			end
		end
	end
end

--------------------------------------------------------------------
-- ULTIMATE: MODO KURAMA (+35%/+55%/+80% daño total, cadencia y velocidad)
--------------------------------------------------------------------
function Kit.Ultimate(ctx: KitTypes.CastContext)
	local rd = ctx.RankDef
	local hasLink = ctx.HasAugment(AUGMENT_KURAMA_LINK)
	local duration = (rd.Duration or 10) + (if hasLink then 4 else 0)
	local powerBoost = rd.PowerBoost or 0.35
	local atkSpeedBoost = rd.AttackSpeedBoost or 0.25
	local speedBonus = rd.WalkSpeedBonus or 4
	local hpRegenMult = if hasLink then 2.0 else 1.0

	ctx.ApplyPowerBuff(duration, powerBoost, atkSpeedBoost, hpRegenMult)
	ctx.Character:SetAttribute("ActiveBuffId", "KuramaMode")

	local myToken = (kuramaTokens[ctx.Player] or 0) + 1
	kuramaTokens[ctx.Player] = myToken

	local hum = ctx.Humanoid
	hum:SetAttribute("MoveBuff", speedBonus)

	ctx.FireEffect("Cast", {
		AbilityId = ctx.AbilityId,
		CastId = ctx.CastId,
		Position = ctx.Root.Position,
		Duration = duration,
		CasterUserId = ctx.Player.UserId,
	})

	task.delay(duration, function()
		if kuramaTokens[ctx.Player] ~= myToken then
			return
		end
		if hum.Parent then
			hum:SetAttribute("MoveBuff", nil)
		end
		if ctx.Character.Parent and ctx.Character:GetAttribute("ActiveBuffId") == "KuramaMode" then
			ctx.Character:SetAttribute("ActiveBuffId", nil)
		end
	end)
end

return Kit
