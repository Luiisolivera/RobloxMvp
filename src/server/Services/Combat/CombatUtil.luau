--!strict
-- Utilidades de combate en servidor: búsqueda de enemigos, distancias en el plano y simulación de proyectiles
-- (solo hitbox; el render del proyectil ocurre en el cliente vía VFXController).
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local CombatUtil = {}

export type ArenaBounds = {
	Shape: "Circle" | "Rect",
	Center: Vector3,
	Radius: number?,
	HalfSizeX: number?,
	HalfSizeZ: number?,
}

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
	drive.Attachment0 = attachment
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
