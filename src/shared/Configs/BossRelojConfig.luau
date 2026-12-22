--!strict
local Config = {}

Config.Tag = "BossRelojDungeon"
Config.State = "RelojAttack"
Config.Height = 9
Config.Health = 2070
Config.PhaseHealth = 1035
Config.Walk = {
	speed = 8.2,
	phaseTwoSpeed = 9.7,
	engage = 16,
	stop = 12.5,
	maxApproach = 2.65,
	arenaMargin = 10,
	stride = 8.4,
	stance = .60,
}
Config.Moves = {
	Pulso = { duration = 3.4, cooldown = 8, hits = { 1.6 }, damage = { 18 }, radius = 17 },
	Segundero = { duration = 2.45, cooldown = 5, hits = { 1.25 }, damage = { 14 }, length = 76, width = 8 },
	Pendulo = { duration = 4.2, cooldown = 11, hits = { 1.4, 2.8 }, damage = { 12, 12 }, radius = 22, gap = 6 },
	Eco = { duration = 4.7, cooldown = 13, hits = { 2, 3.2 }, damage = { 13, 13 }, radius = 7, sample = 0.8 },
	Medianoche = { duration = 6.4, cooldown = 26, hits = { 2.2, 4 }, damage = { 20, 24 }, radius = 36, inner = 18 },
	Meteoros = {
		duration = 5.55,
		cooldown = 22,
		hits = { 2.25, 2.79, 3.33, 3.87 },
		damage = { 19, 19, 19, 19 },
		radius = 6.5,
		warning = 1.5,
		fall = .72,
		perWave = 3,
	},
	Transicion = { duration = 1.8, hits = {} },
}

function Config.Flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

function Config.Pack(v)
	return { v.X, v.Y, v.Z }
end

function Config.Unpack(v)
	return Vector3.new(v[1], v[2], v[3])
end

function Config.InArena(bounds, position)
	local delta = position - Config.Unpack(bounds.center)
	if bounds.halfX then
		return math.abs(delta.X) <= bounds.halfX and math.abs(delta.Z) <= bounds.halfZ
	end
	return Config.Flat(delta).Magnitude <= bounds.radius
end

-- El mismo predicado delimita el aviso y el golpe del servidor.
function Config.Contains(state, index, position)
	if not Config.InArena(state.arena, position) then return false end
	local move = Config.Moves[state.move]
	if state.move == "Meteoros" then
		for _, meteor in state.meteors[index] do
			local point = Config.Unpack(meteor.point)
			local offset = position - point
			if math.abs(offset.Y) < 10 and Config.Flat(offset).Magnitude <= move.radius then return true end
		end
		return false
	end
	local point = Config.Unpack(state.origin)
	if state.move == "Eco" then
		local sample = if index == 1 then state.b else state.a
		if not sample then return false end
		point = Config.Unpack(sample)
	end
	local offset = Config.Flat(position - point)
	if state.move == "Segundero" or state.move == "Pendulo" then
		local forward = Config.Unpack(state.forward)
		local lateral = offset:Dot(forward:Cross(Vector3.yAxis))
		if state.move == "Segundero" then
			local depth = offset:Dot(forward)
			return depth >= 0 and depth <= move.length and math.abs(lateral) <= move.width / 2
		end
		return offset.Magnitude <= move.radius and (if index == 1 then lateral <= -move.gap / 2 else lateral >= move.gap / 2)
	end
	local range = offset.Magnitude
	if state.move == "Medianoche" then
		return if index == 1 then range > move.inner and range <= move.radius else range <= move.inner
	end
	return range <= move.radius
end

return Config
