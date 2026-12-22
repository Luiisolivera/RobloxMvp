local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Configs.BossRelojConfig)
local move = Config.Moves.Meteoros

-- Planifica todo el ataque al comenzar. Los avisos conservan sus puntos
-- aunque los jugadores cambien de posición en medio de la lluvia.
return function(boss, arena, origin, targets)
	local random = Random.new()
	local center = Config.Unpack(arena.center)
	local cast = RaycastParams.new()
	cast.FilterType = Enum.RaycastFilterType.Exclude
	cast.RespectCanCollide = true
	local excluded = { boss }
	for _, target in targets do table.insert(excluded, target.root.Parent) end
	cast.FilterDescendantsInstances = excluded
	local inset = move.radius + .8
	local baseAngle = random:NextNumber(0, math.tau)
	local zones = {}

	local function inside(position, margin)
		if arena.halfX then
			return math.abs(position.X - center.X) <= arena.halfX - margin
				and math.abs(position.Z - center.Z) <= arena.halfZ - margin
		end
		return Config.Flat(position - center).Magnitude <= arena.radius - margin
	end

	local function legal(position, wave)
		if not inside(position, inset) then return end
		for _, entry in wave do
			if Config.Flat(position - Config.Unpack(entry.point)).Magnitude < move.radius * 2 + 1 then return end
		end
		local down = workspace:Raycast(Vector3.new(position.X, origin.Y + 4, position.Z), Vector3.yAxis * -8, cast)
		if down and down.Normal.Y >= .75 and math.abs(down.Position.Y - origin.Y) <= 1.35 then return down.Position end
	end

	for waveIndex = 1, #move.hits do
		local wave = {}
		local target = targets[(waveIndex - 1) % math.max(1, #targets) + 1]
		for index = 1, move.perWave do
			for attempt = 1, 24 do
				local angle = random:NextNumber(0, math.tau)
				local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local candidate
				if index == 1 and target and attempt <= 10 then
					candidate = target.root.Position + direction * random:NextNumber(1.5, 10)
				elseif arena.halfX then
					candidate = center + Vector3.new(
						random:NextNumber(-math.max(0, arena.halfX - inset), math.max(0, arena.halfX - inset)), 0,
						random:NextNumber(-math.max(0, arena.halfZ - inset), math.max(0, arena.halfZ - inset)))
				else
					-- Los otros meteoros recorren sectores distintos para repartirlos por la arena.
					local sector = baseAngle + ((waveIndex - 1) * 2 + index - 2) * math.tau / (#move.hits * 2)
					local angleOffset = random:NextNumber(-.37, .37)
					local radial = if attempt <= 12 then Vector3.new(math.cos(sector + angleOffset), 0, math.sin(sector + angleOffset)) else direction
					candidate = center + radial * math.sqrt(random:NextNumber(.08, 1)) * math.max(0, arena.radius - inset)
				end
				local point = legal(candidate, wave)
				if point then
					local drift = direction * random:NextNumber(3, 6)
					if not inside(point + drift, 4.4) then
						local inward = Config.Flat(center - point)
						drift = if inward.Magnitude > 0 then inward.Unit * math.min(drift.Magnitude, inward.Magnitude)
							else Vector3.zero
						if not inside(point + drift, 4.4) then drift = Vector3.zero end
					end
					local height = move.portalHeight
					for _, offset in { Vector3.zero, drift * .5, drift } do
						local ceiling = workspace:Raycast(point + offset + Vector3.yAxis * .5,
							Vector3.yAxis * (move.portalHeight + 3.5), cast)
						if ceiling then height = math.min(height, ceiling.Position.Y - point.Y - 3) end
					end
					if height >= 9 then
						table.insert(wave, { point = Config.Pack(point), drift = Config.Pack(drift), height = height })
						break
					end
				end
			end
		end
		zones[waveIndex] = wave
	end
	return zones
end
