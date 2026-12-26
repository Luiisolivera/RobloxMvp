--!strict
-- Geometría en el plano XZ compartida por las hitboxes y sus avisos.
local ArenaMath = {}

export type Bounds = {
	Shape: "Circle" | "Rect",
	Center: Vector3,
	FloorY: number?,
	Radius: number?,
	HalfSizeX: number?,
	HalfSizeZ: number?,
}

function ArenaMath.Inside(bounds: Bounds, point: Vector3): boolean
	local d = point - bounds.Center
	if bounds.Shape == "Rect" then
		return math.abs(d.X) <= (bounds.HalfSizeX or 0) and math.abs(d.Z) <= (bounds.HalfSizeZ or 0)
	end
	local radius = bounds.Radius or 0
	return bounds.Shape == "Circle" and radius > 0 and d.X * d.X + d.Z * d.Z <= radius * radius
end

local function axisExit(offset: number, direction: number, half: number): number
	if direction == 0 then return math.huge end
	return (math.sign(direction) * half - offset) / direction
end

-- Dirección horizontal unitaria. El punto final pertenece al tramo de impacto.
function ArenaMath.Distance(bounds: Bounds, origin: Vector3, dir: Vector3, limit: number): number
	if not ArenaMath.Inside(bounds, origin) then return 0 end
	local d = origin - bounds.Center
	if bounds.Shape == "Rect" then
		return math.min(limit, axisExit(d.X, dir.X, bounds.HalfSizeX or 0),
			axisExit(d.Z, dir.Z, bounds.HalfSizeZ or 0))
	end
	local projection = d:Dot(dir)
	local remaining = (bounds.Radius or 0) ^ 2 - d.X ^ 2 - d.Z ^ 2
	return math.min(limit, math.sqrt(math.max(0, projection ^ 2 + remaining)) - projection)
end

-- Conservar el disco entero dentro de la sala, incluso en esquinas o salas pequeñas.
function ArenaMath.FitZone(bounds: Bounds, point: Vector3, radius: number): (Vector3, number)
	local center = bounds.Center
	local d = point - center
	local x, z = d.X, d.Z
	if bounds.Shape == "Rect" then
		local hx, hz = bounds.HalfSizeX or 0, bounds.HalfSizeZ or 0
		radius = math.min(radius, hx, hz)
		x = math.clamp(x, radius - hx, hx - radius)
		z = math.clamp(z, radius - hz, hz - radius)
	else
		local limit = bounds.Radius or 0
		radius = math.min(radius, limit)
		local length = math.sqrt(x * x + z * z)
		if length > limit - radius then
			local scale = (limit - radius) / length
			x, z = x * scale, z * scale
		end
	end
	return Vector3.new(center.X + x, bounds.FloorY or center.Y, center.Z + z), radius
end

return ArenaMath
