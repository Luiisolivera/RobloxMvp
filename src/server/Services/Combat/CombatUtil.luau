--!strict
-- Utilidades de combate en servidor: búsqueda de enemigos, distancias en el plano y simulación de proyectiles
-- (solo hitbox; el render del proyectil ocurre en el cliente vía VFXController).
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local AbilityMath = require(Shared:WaitForChild("AbilityMath"))

local CombatUtil = {}

export type ArenaBounds = {
	Shape: "Circle" | "Rect",
	Center: Vector3,
	Radius: number?,
	HalfSizeX: number?,
	HalfSizeZ: number?,
}

-- Callback registrado por GameServer para consumir una Vida Extra antes de que el Humanoid muera
local lethalReviveHandler: ((humanoid: Humanoid) -> boolean)? = nil

function CombatUtil.SetLethalReviveHandler(handler: ((humanoid: Humanoid) -> boolean)?)
	lethalReviveHandler = handler
end

-- La defensa se aplica antes del golpe, incluso si el daño bruto sería letal.
-- Usa Defense contra ataques "Physical" y SpecialDefense contra ataques "Special", más DefenseBonus aditivo.
-- Los ataques mágicos ("Special") se anulan por completo si el objetivo tiene MagicImmune (ej. Unión de Asta).
-- También evalúa invulnerabilidad temporal, esquiva por ítems, escudo de sala y Vidas Extra.
-- Devuelve true si el daño se aplicó (o fue absorbido/revivido) o false si fue anulado/esquivado.
function CombatUtil.ApplyEnemyDamage(humanoid: Humanoid, damage: number, damageType: Types.DamageType?): boolean
	if humanoid.Health <= 0 then
		return false
	end
	local char = humanoid.Parent
	local resolvedType: Types.DamageType = damageType or "Physical"

	if char and char:IsA("Model") then
		local invulnUntil = (char:GetAttribute("InvulnerableUntil") :: number?) or 0
		if invulnUntil > os.clock() then
			return false
		end
	end

	if resolvedType == "Special" and char and char:IsA("Model") and char:GetAttribute("MagicImmune") == true then
		local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
		local effectRemote = remotesFolder and remotesFolder:FindFirstChild("AbilityEffect")
		local root = char:FindFirstChild("HumanoidRootPart")
		if effectRemote and effectRemote:IsA("RemoteEvent") and root and root:IsA("BasePart") then
			effectRemote:FireAllClients("AntiMagicNegate", {
				Position = root.Position,
			})
		end
		return false
	end

	-- Esquiva pasiva del héroe (ej. Sustitución de NAR_FoxNinja) e ítems (ej. Pergamino de Sustitución)
	if char and char:IsA("Model") then
		local heroDodge = (char:GetAttribute("DodgeChance") :: number?) or 0
		local itemDodge = (char:GetAttribute("ItemDodgeChance") :: number?) or 0
		local totalDodge = math.min(0.50, math.max(0, heroDodge) + math.max(0, itemDodge))
		if totalDodge > 0 and math.random() < totalDodge then
			local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
			local effectRemote = remotesFolder and remotesFolder:FindFirstChild("AbilityEffect")
			local root = char:FindFirstChild("HumanoidRootPart")
			if effectRemote and effectRemote:IsA("RemoteEvent") and root and root:IsA("BasePart") then
				effectRemote:FireAllClients("Dodge", {
					Position = root.Position,
				})
			end
			return false
		end
	end

	local statAttr = if resolvedType == "Special" then "SpecialDefense" else "PhysicalDefense"
	local statDef = (humanoid:GetAttribute(statAttr) :: number?) or 0
	local bonus = (humanoid:GetAttribute("DefenseBonus") :: number?) or 0
	local finalDamage = AbilityMath.ComputeMitigatedDamage(damage, statDef, bonus)

	-- Absorción de escudo temporal de inicio de sala (ej. Talismán de Barrera Maldita)
	local shieldHp = (humanoid:GetAttribute("ShieldHP") :: number?) or 0
	if shieldHp > 0 then
		if shieldHp >= finalDamage then
			humanoid:SetAttribute("ShieldHP", math.max(0, shieldHp - finalDamage))
			return true
		else
			finalDamage -= shieldHp
			humanoid:SetAttribute("ShieldHP", 0)
		end
	end

	if finalDamage <= 0 then
		return true
	end

	-- Si el daño sería letal y el jugador posee Vidas Extra, activar resurrección sin disparar Died
	if finalDamage >= humanoid.Health then
		local extraLives = (humanoid:GetAttribute("ExtraLives") :: number?) or 0
		if extraLives > 0 and lethalReviveHandler and lethalReviveHandler(humanoid) then
			return true
		end
	end

	humanoid:TakeDamage(finalDamage)
	return true
end

-- Radio extra de impacto para jefes (son más grandes)
CombatUtil.BOSS_HIT_BONUS = 2.5

-- Límites activos de la sala actual (se actualizan dinámicamente según el universo y la zona)
local activeBounds: ArenaBounds = {
	Shape = "Circle",
	Center = Config.Game.ArenaCenter,
	Radius = Config.Game.ArenaRadius,
}

function CombatUtil.SetArenaBounds(bounds: ArenaBounds)
	activeBounds = bounds
end

function CombatUtil.ResetArenaBounds()
	activeBounds = {
		Shape = "Circle",
		Center = Config.Game.ArenaCenter,
		Radius = Config.Game.ArenaRadius,
	}
end

function CombatUtil.GetArenaBounds(): ArenaBounds
	return activeBounds
end

function CombatUtil.IsInsideArena(pos: Vector3, extraMargin: number?): boolean
	local margin = extraMargin or 0
	local center = activeBounds.Center
	if activeBounds.Shape == "Rect" then
		local hx = (activeBounds.HalfSizeX or Config.Game.ArenaRadius) + margin
		local hz = (activeBounds.HalfSizeZ or Config.Game.ArenaRadius) + margin
		return math.abs(pos.X - center.X) <= hx and math.abs(pos.Z - center.Z) <= hz
	end
	local radius = (activeBounds.Radius or Config.Game.ArenaRadius) + margin
	return Vector3.new(pos.X - center.X, 0, pos.Z - center.Z).Magnitude <= radius
end

function CombatUtil.GetRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

function CombatUtil.IsAlive(model: Model): boolean
	if not model.Parent then
		return false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

function CombatUtil.IsBoss(model: Model): boolean
	return model:GetAttribute("IsBoss") == true
end

function CombatUtil.Flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function CombatUtil.FlatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Aplica velocidad en XZ y deja que la física resuelva suelo, gravedad y colisiones.
function CombatUtil.CreateHorizontalDrive(root: BasePart, name: string): LinearVelocity
	local attachment = root:FindFirstChild("CombatDriveAttachment")
	if not attachment or not attachment:IsA("Attachment") then
		local created = Instance.new("Attachment")
		created.Name = "CombatDriveAttachment"
		created.Parent = root
		attachment = created
	end
	local drive = Instance.new("LinearVelocity")
	drive.Name = name
	drive.Attachment0 = attachment :: Attachment
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	drive.PrimaryTangentAxis = Vector3.xAxis
	drive.SecondaryTangentAxis = Vector3.zAxis
	drive.MaxForce = root.AssemblyMass * 3500
	drive.Parent = root
	return drive
end

-- Limita un punto del cursor al alcance máximo desde el origen (en el plano horizontal)
function CombatUtil.ClampToRange(origin: Vector3, target: Vector3, range: number): Vector3
	local offset = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	if offset.Magnitude > range then
		offset = offset.Unit * range
	end
	return Vector3.new(origin.X + offset.X, origin.Y, origin.Z + offset.Z)
end

-- Mantiene una posición dentro de la zona de combate activa (circular o rectangular)
function CombatUtil.ClampToArena(pos: Vector3, margin: number): Vector3
	local center = activeBounds.Center
	if activeBounds.Shape == "Rect" then
		local hx = math.max(4, (activeBounds.HalfSizeX or Config.Game.ArenaRadius) - margin)
		local hz = math.max(4, (activeBounds.HalfSizeZ or Config.Game.ArenaRadius) - margin)
		return Vector3.new(
			math.clamp(pos.X, center.X - hx, center.X + hx),
			pos.Y,
			math.clamp(pos.Z, center.Z - hz, center.Z + hz)
		)
	end

	local offset = Vector3.new(pos.X - center.X, 0, pos.Z - center.Z)
	local maxRadius = math.max(4, (activeBounds.Radius or Config.Game.ArenaRadius) - margin)
	if offset.Magnitude > maxRadius then
		offset = offset.Unit * maxRadius
	end
	return Vector3.new(center.X + offset.X, pos.Y, center.Z + offset.Z)
end

-- Devuelve los enemigos vivos cuyo centro está dentro del radio (en el plano)
function CombatUtil.GetEnemiesInRadius(enemies: { Model }, center: Vector3, radius: number): { Model }
	local result: { Model } = {}
	for _, enemy in ipairs(enemies) do
		if CombatUtil.IsAlive(enemy) then
			local root = CombatUtil.GetRoot(enemy)
			if root then
				local r = radius + (if CombatUtil.IsBoss(enemy) then CombatUtil.BOSS_HIT_BONUS else 0)
				if CombatUtil.FlatDistance(root.Position, center) <= r then
					table.insert(result, enemy)
				end
			end
		end
	end
	return result
end

export type BrokenObstacleInfo = {
	Position: Vector3,
	Color: Color3,
}

-- Destruye obstáculos frágiles etiquetados o marcados con FragileObstacle / Breakable dentro del radio en XZ
function CombatUtil.BreakFragileObstacles(center: Vector3, radius: number): { BrokenObstacleInfo }
	local broken: { BrokenObstacleInfo } = {}
	local visited: { [Instance]: boolean } = {}

	local function tryBreak(inst: Instance)
		if visited[inst] or not inst.Parent or not inst:IsDescendantOf(workspace) then
			return
		end
		if inst:GetAttribute("FragileBroken") == true then
			return
		end
		visited[inst] = true

		local pos: Vector3
		local extent = 1.2
		local color = Color3.fromRGB(110, 240, 185)
		if inst:IsA("Model") then
			local bbCf, bbSize = inst:GetBoundingBox()
			pos = bbCf.Position
			extent = math.max(bbSize.X, bbSize.Z) * 0.5
			if inst.PrimaryPart then
				color = inst.PrimaryPart.Color
			end
		elseif inst:IsA("BasePart") then
			pos = inst.Position
			extent = math.max(inst.Size.X, inst.Size.Z) * 0.5
			color = inst.Color
		else
			return
		end

		if CombatUtil.FlatDistance(pos, center) <= radius + extent then
			inst:SetAttribute("FragileBroken", true)
			CollectionService:RemoveTag(inst, "FragileObstacle")
			table.insert(broken, { Position = pos, Color = color })
			inst:Destroy()
		end
	end

	for _, tagged in ipairs(CollectionService:GetTagged("FragileObstacle")) do
		tryBreak(tagged)
	end

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	local vfxFolder = workspace:FindFirstChild("ClientVFX")
	local exclude: { Instance } = {}
	if enemiesFolder then
		table.insert(exclude, enemiesFolder)
	end
	if vfxFolder then
		table.insert(exclude, vfxFolder)
	end
	overlapParams.FilterDescendantsInstances = exclude

	for _, part in ipairs(workspace:GetPartBoundsInRadius(center, radius + 4, overlapParams)) do
		if part:GetAttribute("FragileObstacle") == true or part:GetAttribute("Breakable") == true then
			tryBreak(part)
		else
			local ancestor = part:FindFirstAncestorOfClass("Model")
			if ancestor and (ancestor:GetAttribute("FragileObstacle") == true or ancestor:GetAttribute("Breakable") == true) then
				tryBreak(ancestor)
			end
		end
	end

	return broken
end

-- Simula un proyectil en línea recta por pasos. `onStep(pos)` devuelve true para detenerlo.
-- Devuelve la posición final donde se detuvo.
function CombatUtil.SimulateProjectile(
	origin: Vector3,
	direction: Vector3,
	speed: number,
	range: number,
	onStep: (pos: Vector3) -> boolean
): Vector3
	local traveled = 0
	local pos = origin
	while traveled < range do
		pos = origin + direction * traveled
		if onStep(pos) then
			return pos
		end
		local dt = RunService.Heartbeat:Wait()
		traveled += speed * dt
	end
	pos = origin + direction * range
	onStep(pos)
	return pos
end

return CombatUtil
