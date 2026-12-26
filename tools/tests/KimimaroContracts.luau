--!strict
-- Se insertan los módulos reales en memoria. Reloj simulado con hilos,
-- tareas diferidas y Heartbeat de 130 ms para forzar saltos de proyectil.
local now = 100
local os = {clock = function() return now end}
local queue = {}
local function enqueue(dt, thread)
	table.insert(queue, {time = now + dt, thread = thread})
end
local task = {
	spawn = function(fn) enqueue(0, coroutine.create(fn)) end,
	delay = function(dt, fn) enqueue(dt, coroutine.create(fn)) end,
	wait = function(dt) coroutine.yield(dt + 0.003) end,
}
local function run()
	local count = 0
	while #queue > 0 do
		table.sort(queue, function(a, b) return a.time < b.time end)
		local item = table.remove(queue, 1)
		now = item.time
		local ok, dt = coroutine.resume(item.thread)
		assert(ok, tostring(dt))
		if coroutine.status(item.thread) ~= "dead" then enqueue(dt, item.thread) end
		count += 1
		assert(count < 5000, "Espera sin terminación")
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
function mt.__eq(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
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

local CFrame = {lookAlong = function(p, d) return {Position = p, LookVector = d.Unit} end}
local right = vec(1, 0, 0)
local players, calls = {}, {}
local services = {
	Players = {GetPlayers = function() return players end},
	RunService = {Heartbeat = {Wait = function() coroutine.yield(0.13) return 0.13 end}},
	ReplicatedStorage = {Shared = {Configs = {EnemyAttackVFXConfig = {Kimimaro = true}}}},
	Debris = {AddItem = function(_, obj, dt) task.delay(dt, function() obj:Destroy() end) end},
}
local game = {GetService = function(_, name) return services[name] end}
local default = {Shape = "Circle", Center = vec(0, 6, 0), Radius = 62}
local combat = {
	GetArenaBounds = function() return default end,
	IsInsideArena = function() return true end,
	ApplyEnemyDamage = function(hum, damage, kind)
		assert(kind == "Physical" and damage > 0)
		table.insert(hum.hits, now)
		return true
	end,
}
local script = {Parent = {Parent = {
	Config = {Game = {ArenaCenter = default.Center, ArenaRadius = default.Radius}},
	Parent = {Services = {Combat = {CombatUtil = combat}}},
}, WaitForChild = function(_, name)
	if name == "KimimaroVFX" then return {Play = function(...) table.insert(calls, {...}) end} end
	return {}
end}}
local function require(value) return value end
-- @module Arena
script.Parent.Parent.ArenaMath = Arena
services.ReplicatedStorage.Shared.ArenaMath = Arena
-- @module Config
services.ReplicatedStorage.Shared.Configs.KimimaroConfig = Config
-- @module Attack
-- @module Router

local function near(a, b, tolerance)
	assert(math.abs(a - b) < (tolerance or 1e-5), `{a} != {b}`)
end
local circle = {Shape = "Circle", Center = vec(0, 3, 0), Radius = 40, FloorY = 0}
local rect = {Shape = "Rect", Center = vec(0, 7, 0), HalfSizeX = 30, HalfSizeZ = 20, FloorY = 2}
local fixed = Attack.ResolveArenaBounds(rect)
assert(fixed ~= rect and fixed.FloorY == 2)
assert(Attack.ResolveArenaBounds(nil).FloorY == 0 and default.FloorY == nil)
assert(Attack.ResolveArenaBounds({Shape = "Circle", Center = vec(8, 10, 0), Radius = 15}).FloorY == 7)
local function path(origin, dir, bounds, length)
	local muzzle, distances = Attack.PlanTenFingerVolley(origin, dir, {0}, bounds)
	near((muzzle - origin).Magnitude + distances[1], length)
end
path(zero, right, circle, 40)
path(vec(10, 8, 0), vec(0, 0, -1), circle, math.sqrt(1500))
path(zero, vec(3, 0, 2), rect, math.sqrt(1300))
path(vec(29.8, 5, 0), right, rect, 0.2)
path(zero, right, default, Config.TenFingerRange + Config.TenFingerMuzzleOffset)
assert(not Attack.PlanTenFingerVolley(zero, Vector3.yAxis, {0}, circle))
assert(not Attack.PlanTenFingerVolley(vec(41, 0, 0), right, {0}, circle))
local fit, radius = Arena.FitZone(rect, vec(50, 100, -50), 11)
assert(fit == vec(19, 2, -9) and radius == 11)
local tiny, r = Arena.FitZone(circle, vec(60, 3, 60), 50)
assert(tiny == zero and r == 40)
near(Arena.FitZone(circle, vec(60, 3, 60), 11).Magnitude, 29)
print("OK límites inyectados, suelo, círculo, rectángulo, esquina, rango y vectores inválidos")

local function actor(position)
	local attrs, signals = {}, {}
	local hum = {Health = 100, MaxHealth = 100, hits = {}, Died = signal(), MoveTo = function() end}
	local root = {Position = position, CFrame = CFrame.lookAlong(position, right), AssemblyLinearVelocity = zero,
		IsA = function() return true end, IsDescendantOf = function() return true end}
	local model = {Parent = workspace, AncestryChanged = signal(), root = root, hum = hum}
	function model:GetAttribute(key) return attrs[key] end
	function model:SetAttribute(key, value)
		attrs[key] = value
		if signals[key] then signals[key].fire() end
	end
	function model:GetAttributeChangedSignal(key)
		if not signals[key] then signals[key] = signal() end
		return signals[key]
	end
	function model:IsDescendantOf() return self.Parent ~= nil end
	function model:FindFirstChild() return root end
	function model:FindFirstChildOfClass() return hum end
	root.Parent = model
	return model
end

local function setup(distance)
	table.clear(players)
	for i = 1, 4 do
		players[i] = {Character = actor(vec(distance, 5, (i - 2.5) * 0.12))}
	end
	return actor(vec(0, 5, 0))
end
local function checkHits(count)
	for _, player in players do
		local hits = player.Character.hum.hits
		assert(#hits == count, `Impactos esperados {count}, recibidos {#hits}`)
	end
end
local function cast(boss, execute, speed, bounds, cancel, event)
	local started = now
	task.spawn(function()
		local callback = function() if cancel then cancel() else error("Cancelación inesperada") end end
		if execute == Attack.ExecuteBrackenDance then
			execute(boss, boss.root, boss.hum, right, 24, started, speed, callback, event, bounds)
		else
			execute(boss, boss.root, boss.hum, right, 24, started, speed, callback, nil, bounds, event)
		end
	end)
	run()
end
for _, phase in {false, true} do
	local mult = if phase then Config.Phase2AttackSpeedMult else 1
	for _, spec in {
		{Attack.ExecuteWillowDance, Config.WillowDanceSpeed, {15, 28, 43, 56}},
		{Attack.ExecuteCamelliaDance, Config.CamelliaDanceSpeed, {48, 72}},
		{Attack.ExecuteBrackenDance, Config.BrackenDanceSpeed, {54}},
	} do
		local boss = setup(3)
		boss:SetAttribute("KimimaroPhase2", phase)
		if phase then boss.hum.Health = 50 end
		local start = now
		cast(boss, spec[1], spec[2] * mult, rect)
		for i, frame in spec[3] do
			near(players[1].Character.hum.hits[i] - start, frame / 30 / spec[2] / mult, 0.005)
		end
		checkHits(if spec[1] == Attack.ExecuteBrackenDance then 2 else #spec[3])
	end
	local boss = setup(5)
	boss:SetAttribute("KimimaroPhase2", phase)
	local start, locked = now, 0
	local speed = Config.TenFingerSpeed * mult
	cast(boss, Attack.ExecuteTenFingerBullets, speed, rect, nil, function(i, pose, distances, fire)
		locked += 1
		near(now - start, ({20, 40, 56})[i] / 30 / speed, 0.005)
		near(fire, ({32, 48, 68})[i] / 30 / speed)
		near((pose.Position + pose.LookVector * distances[3]).X, 30)
	end)
	assert(locked == 3)
	checkHits(3)
	for i, frame in {32, 48, 68} do
		near(players[1].Character.hum.hits[i] - start, frame / 30 / speed + 0.13, 0.005)
	end
end
print("OK cuatro jugadores, cuatro ataques, doble fase, reloj irregular y 1 impacto por ráfaga")

-- Cuatro zonas solapadas fuera del anillo, incluso si hay varias comprobaciones por oleada.
local boss = setup(24)
local zones = 0
cast(boss, Attack.ExecuteBrackenDance, 1.5, rect, nil, function(zone, radius, index, impact)
	zones += 1
	assert(index == zones and zone.Y == 2 and zone.X + radius <= 30)
	near(impact - now, 0.52)
end)
assert(zones == 12)
checkHits(2)
for _, p in players do near(p.Character.hum.hits[2] - p.Character.hum.hits[1], 0.62, 0.005) end

for _, execute in {Attack.ExecuteTenFingerBullets, Attack.ExecuteBrackenDance} do
	boss = setup(30.01)
	players[1].Character.root.Position = vec(30, 5, 0)
	cast(boss, execute, 1, rect)
	assert(#players[1].Character.hum.hits > 0)
	for i = 2, 4 do assert(#players[i].Character.hum.hits == 0) end
end
print("OK último tramo, exclusión exterior y doce zonas solapadas sin repetir daño")

-- Las entradas de prueba aisladas también deben respetar el contrato inyectado.
boss = setup(30.01)
players[1].Character.root.Position = vec(27, 5, 0)
local seen = {}
assert(Attack.ResolveBrackenWave(boss, boss.root, boss.hum, 24, now, 20, 40, seen, rect))
assert(not Attack.ResolveBrackenWave(boss, boss.root, boss.hum, 24, now, 20, 40, seen, rect))
Attack.FireTenFingerVolley(boss, boss.root, boss.hum, right, 24, now, {0, 0}, 1, 0, rect)
run()
assert(#players[1].Character.hum.hits == 2)
for i = 2, 4 do assert(#players[i].Character.hum.hits == 0) end

for _, reason in {"StunnedUntil", "DisplacedUntil", "Death", "Phase2", "Removed"} do
	for _, execute in {Attack.ExecuteTenFingerBullets, Attack.ExecuteBrackenDance} do
		for _, afterLaunch in {false, true} do
			boss = setup(24)
			local cancelled = 0
			task.delay(if afterLaunch then (if execute == Attack.ExecuteBrackenDance then 1.35 else 1.10) else 0.15, function()
				if reason == "Death" then boss.hum.Health = 0
				elseif reason == "Phase2" then boss.hum.Health = 50
				elseif reason == "Removed" then boss.Parent = nil
				else boss:SetAttribute(reason, now + 0.01) end
			end)
			cast(boss, execute, 1, rect, function() cancelled += 1 end)
			assert(cancelled == 1)
			checkHits(0)
		end
	end
end
-- F96 libera al jefe a los 2,13 s. La tercera zona aún pendiente no debe hacer daño.
boss = setup(24)
local cancelled = 0
task.delay(1.0, function()
	for _, p in players do p.Character.root.Position = vec(2, 5, 18) end
end)
task.delay(1.48, function()
	for _, p in players do p.Character.root.Position = vec(24, 5, 0) end
end)
task.delay(2.2, function() boss:SetAttribute("StunnedUntil", now + 1) end)
cast(boss, Attack.ExecuteBrackenDance, 1.5, rect, function() cancelled += 1 end)
assert(cancelled == 1)
checkHits(0)
print("OK interrupciones antes de lanzar, en vuelo, con zonas activas y después de F96")

boss = setup(3)
local function send(id, event, index, delay)
	Router.Play("Kimimaro", {Position = zero}, zero, false, false, event, boss, nil, {
		AttackId = id, StartTime = now, Speed = 1, Bounds = rect, Phase2 = false,
		Index = index, At = if delay then now + delay else nil,
	})
end
send(1, "BrackenDanceCancel")
send(1, "BrackenDance")
send(1, "BrackenTargetZone", 1, 0.52)
assert(#calls == 0)
send(2, "BrackenTargetZone", 1, 0.52)
send(2, "BrackenDance")
send(2, "BrackenTargetZone", 1, 0.52)
send(2, "BrackenTargetZone", 2, -1)
send(3, "TenFingerBullets")
send(3, "TenFingerLock", 1, 0.3)
send(3, "TenFingerLock", 1, 0.3)
send(2, "BrackenDanceCancel")
assert(#calls == 4 and calls[1][1].dead and calls[2][1].dead and not calls[3][1].dead)
assert(boss:GetAttribute("KimimaroCancelAt") == nil)
boss:SetAttribute("KimimaroCancelledId", 3)
assert(calls[3][1].dead and calls[4][1].dead and boss:GetAttribute("KimimaroCancelAt") == now)
send(4, "BrackenDance")
boss.hum.Died.fire()
assert(calls[5][1].dead)
Router.Play("Kimimaro", {Position = zero}, zero, false, false, "WillowDance", boss, nil,
	{AttackId = 5, StartTime = now - 3, Speed = 1, Bounds = rect, Phase2 = false})
assert(#calls == 5)
run()
print("OK cancelación replicada, paquetes duplicados, tardíos, perdidos y fuera de orden")
