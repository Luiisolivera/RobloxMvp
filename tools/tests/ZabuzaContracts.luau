--!strict
-- El ejecutor inserta los módulos reales. Sustitutos locales de los servicios de Roblox.
local now = 100
local onStep = function() end
local timers = {}
local task = {
	wait = function()
		now += 0.073
		onStep()
	end,
	delay = function(dt, fn)
		local timer = {at = now + dt, fn = fn}
		table.insert(timers, timer)
		return timer
	end,
	cancel = function(timer) timer.cancelled = true end,
}
local function advance(dt)
	now += dt
	for _, timer in timers do
		if not timer.cancelled and timer.at <= now then
			timer.cancelled = true
			timer.fn()
		end
	end
end

local mt = {}
local function vec(x, y, z) return setmetatable({X = x, Y = y, Z = z}, mt) end
function mt.__add(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function mt.__sub(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function mt.__mul(a, b)
	if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end
	return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
function mt.__index(a, key)
	if key == "Magnitude" then return math.sqrt(a:Dot(a)) end
	if key == "Unit" then return a * (1 / a.Magnitude) end
	if key == "Dot" then return function(v, b) return v.X*b.X + v.Y*b.Y + v.Z*b.Z end end
	error(key)
end
local zero = vec(0, 0, 0)
local Vector3 = {new = vec, zero = zero, yAxis = vec(0, 1, 0)}
local workspace = {
	GetServerTimeNow = function() return now end,
	FindFirstChild = function() return nil end,
	CurrentCamera = {CFrame = {Position = zero}},
}
local function signal()
	local connections = {}
	local function connect(_, fn)
		local c = {kind = "RBXScriptConnection", fn = fn, Connected = true}
		function c:Disconnect() self.Connected = false end
		table.insert(connections, c)
		return c
	end
	return {Connect = connect, Once = connect, fire = function()
		for _, c in connections do if c.Connected then c.fn() end end
	end}
end
local function typeof(v) return if type(v) == "table" then v.kind or "table" else type(v) end
local Instance = {new = function(class)
	local obj = {kind = "Instance", Destroying = signal(), Ended = signal(), Stopped = signal()}
	function obj:Destroy()
		if self.dead then return end
		self.dead = true
		self.Parent = nil
		self.Destroying.fire()
	end
	function obj:Play() self.played = true end
	return obj
end}
local Enum = {RollOffMode = {InverseTapered = 1}}
local players, damage, calls = {}, {}, {}
local services = {
	Players = {GetPlayers = function() return players end},
	ReplicatedStorage = {Shared = {Configs = {ZabuzaConfig = "config", EnemyAttackVFXConfig = {Zabuza = true}}}},
	Debris = {AddItem = function(_, obj, dt) task.delay(dt, function() obj:Destroy() end) end},
}
local game = {GetService = function(_, name) return services[name] end}
local combat = {ApplyEnemyDamage = function(hum, amount)
	assert(not damage[hum], "Daño duplicado")
	damage[hum] = {amount = amount, time = now}
	return true
end}
local script = {Parent = {Parent = {
	Config = {Game = {ArenaCenter = vec(0, 6, 160), ArenaRadius = 62}},
	Parent = {Services = {Combat = {CombatUtil = combat}}},
}, WaitForChild = function(_, name)
	if name == "ZabuzaVFX" then return {Play = function(...) table.insert(calls, {...}) end} end
	return {}
end}}
local function require(value) return value end
-- @module Config
services.ReplicatedStorage.Shared.Configs.ZabuzaConfig = Config
-- @module Attack
-- @module Primitives
script.Parent.Parent.VFXPrimitives = Primitives
-- @module Router

local function near(a, b) assert(math.abs(a-b) < 1e-5, `{a} != {b}`) end
local circle = {Shape = "Circle", Center = vec(0, 3, 0), Radius = 100}
local rect = {Shape = "Rect", Center = vec(5, 12, -2), HalfSizeX = 25, HalfSizeZ = 15, FloorY = 8}
local right = vec(1, 0, 0)
combat.GetArenaBounds = function() return {Center = Config.ArenaBounds.Center, Shape = "Circle"} end
local demo = Attack.ResolveArenaBounds(nil)
assert(demo.FloorY == 0 and demo.Radius == 62)
combat.GetArenaBounds = function() return {Center = rect.Center, Shape = "Rect", HalfSizeX = 10, HalfSizeZ = 21} end
local zone = Attack.ResolveArenaBounds(nil)
assert(zone.FloorY == 9 and zone.HalfSizeX == 10 and zone.HalfSizeZ == 21)
local injected = Attack.ResolveArenaBounds(rect)
assert(injected ~= rect and injected.FloorY == 8)
local plan = Attack.PlanWaterDragon
local path = plan(zero, vec(4, 5, 0), circle)
near(path.EndPosition.X, 72)
near(path.Direction.Y, 0)
near(path.Speed, 68)
near(path.LaunchTime - path.StartTime, 0.9)
near(path.FloorY, 0)
near(plan(vec(95, 0, 0), right, circle).EndPosition.X, 100)
near(plan(vec(70, 0, 60), right, circle).EndPosition.X, 80)
near(plan(vec(30, 0, 0), right * -1, rect).EndPosition.X, -20)
near(plan(zero, vec(0, 0, -1), rect).EndPosition.Z, -17)
local corner = plan(rect.Center, vec(5, 0, 3), rect)
near(corner.EndPosition.X, 30)
near(corner.EndPosition.Z, 13)
near(corner.FloorY, 8)
assert(not plan(vec(101, 0, 0), right, circle))
assert(not plan(vec(100, 0, 0), right, circle))
assert(not plan(zero, Vector3.yAxis, rect))
assert(path.AttackId ~= corner.AttackId and Config.Phase2HealthThreshold == 0.5)
print("OK recorrido central, círculo, rectángulo, esquina, altura, origen y dirección inválidos")

local caster = {IsDescendantOf = function() return true end, GetAttribute = function(self, key) return self[key] end}
local root = {IsDescendantOf = caster.IsDescendantOf, Position = vec(5, 0, 1)}
local hum = {Health = 10}
local function target(position)
	local h = {Health = 100}
	local part = {Position = position, IsA = function() return true end}
	table.insert(players, {Character = {IsDescendantOf = caster.IsDescendantOf,
		FindFirstChild = function() return part end, FindFirstChildOfClass = function() return h end}})
	return h
end
local direct = target(vec(28, 0, 0))
local blast = target(vec(29, 0, 8))
local outside = target(vec(31, 0, 0))
local above = target(vec(20, 18, 0))
local function fire()
	local p = plan(zero, right, rect)
	local result = Attack.FireWaterDragon(caster, root, hum, p, rect, 26, now)
	if result then
		local arrival = p.LaunchTime + 30 / p.Speed
		assert(now >= arrival and now < arrival + 0.074)
	end
	return result
end
assert(fire())
assert(damage[direct].amount == 38 and damage[blast].amount == 23)
assert(damage[direct].time < damage[blast].time and not damage[outside] and not damage[above])
table.clear(damage)
for _, key in {"StunnedUntil", "DisplacedUntil"} do
	onStep = function() caster[key] = now + 1 end
	assert(not fire() and not next(damage))
	caster[key] = nil
end
for _, reason in {"death", "phase"} do
	local launch = now + 0.9
	onStep = function()
		if now > launch + 0.1 then
			if reason == "death" then hum.Health = 0 else caster.ZabuzaPhase2 = true end
		end
	end
	assert(not fire() and not next(damage))
	hum.Health = 10
	caster.ZabuzaPhase2 = nil
end
local launch = now + 0.9
onStep = function() if now > launch + 0.1 then caster.StunnedUntil = now + 1 end end
assert(fire() and damage[direct])
print("OK reloj irregular, cuatro objetivos, perforación y explosión sin duplicados, interrupciones")

local owner = Instance.new("Folder")
local scope = Primitives.CreateEffectScope(owner, {MaxSounds = 1, MaxParticles = 0})
local runs = 0
local connection = signal():Connect(function() end)
scope:Add(connection)
scope:Add(function() runs += 1 end)
scope:Delay(1, function() error("Temporizador sin cancelar") end)
local at = {Parent = owner}
assert(not Primitives.EmitBurst(scope, at, {Count = 10}))
assert(not Primitives.PlaySpatialSound(scope, at, ""))
local sound = Primitives.PlaySpatialSound(scope, at, "test")
assert(sound.played and not Primitives.PlaySpatialSound(scope, at, "other"))
local other = Primitives.CreateEffectScope()
assert(not Primitives.PlaySpatialSound(other, at, "test", {MaxConcurrent = 1}))
sound.Ended.fire()
assert(Primitives.PlaySpatialSound(other, at, "test", {MaxConcurrent = 1}))
other:Destroy()
owner:Destroy()
scope:Destroy()
scope:Add(function() runs += 1 end)
advance(2)
assert(not connection.Connected and runs == 2 and scope.Destroyed and sound.dead)
print("OK limpieza repetida, recursos tardíos, temporizadores y límites de audio y partículas")

local function send(p, variant)
	Router.Play("Zabuza", {Position = zero}, zero, variant == "WaterDragonImpact", false, variant, nil, p)
end
local a, b = plan(zero, right, rect), plan(zero, right, rect)
send(a, "WaterDragon")
send(a, "WaterDragon")
send(b, "WaterDragon")
assert(#calls == 2 and calls[1][8] == a and calls[2][8] == b)
send(a, "WaterDragonCancel")
send(a, "WaterDragon")
send(a, "WaterDragonImpact")
assert(#calls == 2 and calls[1][1].dead and not calls[2][1].dead)
send(b, "WaterDragonImpact")
send(b, "WaterDragonImpact")
assert(#calls == 3 and calls[2][1].dead and calls[3][3] == b.EndPosition)
local c = plan(zero, right, rect)
send(c, "WaterDragon")
advance(1.5)
send(c, "WaterDragon")
assert(#calls == 4 and calls[4][1].dead)
send(nil, "HeavySpinSlash")
assert(#calls == 5 and calls[5][6] == "HeavySpinSlash")
print("OK enrutamiento, paquetes duplicados, tardíos o perdidos, compatibilidad sin payload")
