local Config = {}

Config.Tag = "BossRelojDungeon"
Config.State = "RelojAttack"
Config.Height = 9
Config.Health = 1800
Config.PhaseHealth = 900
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
	TajoVacio = {
		cooldown = 15, damage = 16, speed = 24, cross = 1.26, launch = 1.40, fade = .30,
		height = 1.35, thickness = .70, range = 54, innerRadius = 10.9, outerRadius = 14.5,
	},
	Meteoros = {
		duration = 5.55,
		cooldown = 22,
		hits = { 2.25, 2.79, 3.33, 3.87 },
		damage = { 19, 19, 19, 19 },
		radius = 6.5,
		warning = 1.5,
		fall = .72,
		portalLead = 1.05,
		portalHeight = 20,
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

function Config.VoidSweepCenter(cast, elapsed)
	local move = Config.Moves.TajoVacio
	local distance = math.clamp((elapsed - move.launch) * move.speed, 0, cast.sweep.range)
	return Config.Unpack(cast.origin) + Config.Unpack(cast.forward) * (cast.sweep.offset + distance)
end

function Config.VoidSweepDuration(cast)
	local move = Config.Moves.TajoVacio
	return move.launch + cast.sweep.range / move.speed
end

function Config.Contains(state, index, position)
	if not Config.InArena(state.arena, position) then return false end
	for _, meteor in state.meteors[index] do
		local offset = position - Config.Unpack(meteor.point)
		if math.abs(offset.Y) < 10 and Config.Flat(offset).Magnitude <= Config.Moves.Meteoros.radius then
			return true
		end
	end
	return false
end

return Config
