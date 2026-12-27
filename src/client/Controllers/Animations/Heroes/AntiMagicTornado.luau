--!strict
-- Espiral nocturna. Las dos apariencias comparten los pivotes del rig R15.
local Tornado = {}
type Motors = { [string]: Motor6D }
local V = Vector3.new
local R = CFrame.Angles

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Orienta cada segmento desde su eje de reposo sin imponer una longitud de avatar.
local function aim(rest: Vector3, goal: Vector3): CFrame
	local axis = rest:Cross(goal)
	if axis.Magnitude < 1e-6 then
		return if rest:Dot(goal) < 0 then R(math.pi, 0, 0) else CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, rest:Dot(goal)))
end

local function arm(m: Motors, side: string, sign: number, grip: CFrame, hold: number, scale: number, weight: number)
	local shoulder, elbow, wrist = m[side.."Shoulder"], m[side.."Elbow"], m[side.."Wrist"]
	if not shoulder or not elbow or not wrist then return end
	local upper = shoulder.C1:Inverse() * elbow.C0
	local lower = elbow.C1:Inverse() * wrist.C0
	local a, b = upper.Position.Magnitude, lower.Position.Magnitude
	if math.min(a, b) < 0.001 then return end

	-- Mano derecha junto a la guarda. La izquierda se cierra sobre el pomo.
	local palm = grip.Position + grip.UpVector * (sign * 0.27)
	local origin = shoulder.C0.Position
	local target = (origin + V(sign * 0.17, -1.02, -0.39) * scale):Lerp(palm, hold)
	local reach = target - origin
	if reach.Magnitude < 0.001 then return end
	local dir = reach.Unit
	local handLength = 0.22 * scale
	local length = math.clamp(reach.Magnitude - handLength, math.abs(a-b)+0.001, a+b-0.001)
	-- Permite adelantar la clavícula al juntar los puños sobre la empuñadura.
	local base = target - dir * (length + handLength)
	local pole = V(sign, -0.8, 0.45)
	local bend = pole - dir * pole:Dot(dir)
	if bend.Magnitude < 0.001 then bend = dir:Cross(Vector3.yAxis) end
	local along = (a*a - b*b + length*length) / (2*length)
	local elbowPos = base + dir * along + bend.Unit * math.sqrt(math.max(0, a*a - along*along))
	local wristPos = base + dir * length
	local up = CFrame.new(base) * aim(upper.Position, elbowPos-base)
	local low = CFrame.new(elbowPos) * aim(lower.Position, wristPos-elbowPos)
	local endPose = CFrame.new(wristPos) * aim(-Vector3.yAxis, dir)
	shoulder.Transform = CFrame.identity:Lerp(shoulder.C0:ToObjectSpace(up), weight)
	elbow.Transform = CFrame.identity:Lerp((up * upper):ToObjectSpace(low), weight)
	wrist.Transform = CFrame.identity:Lerp((low * lower):ToObjectSpace(endPose), weight)
	if sign > 0 and m.Sword then
		local joint = endPose * wrist.C1:Inverse() * m.Sword.C0
		m.Sword.Transform = CFrame.identity:Lerp(joint:ToObjectSpace(grip), weight)
	end
end

-- Giro continuo horizontal estilo Blade Fury (rampa rápida y giro sostenido al moverse)
function Tornado.Apply(m: Motors, elapsed: number, weight: number)
	local angle = 2 * math.pi * 3.8 * elapsed
	local function pose(name: string, cf: CFrame)
		local motor = m[name]
		if motor then motor.Transform = CFrame.identity:Lerp(cf, weight) end
	end
	pose("Root", CFrame.new(0, -0.08, 0) * R(0, angle, 0))
	pose("Waist", R(-0.14, -0.52, 0.06 * math.cos(angle)))
	pose("Neck", R(0.08, 0.28, 0))
	if not m.RightShoulder or not m.LeftShoulder then return end
	local right, left = m.RightShoulder.C0.Position, m.LeftShoulder.C0.Position
	local center = (right + left) * 0.5
	local scale = (right - left).Magnitude / 2.8
	local tilt = 0.04
	local yaw = 1.18
	local direction = V(math.cos(yaw) * math.cos(tilt), math.sin(tilt), -math.sin(yaw) * math.cos(tilt))
	local across = V(-math.cos(yaw) * math.sin(tilt), math.cos(tilt), math.sin(yaw) * math.sin(tilt))
	local offset = V(0.09, -0.18, -1.16)
	local grip = CFrame.fromMatrix(center + offset * scale, across, direction)
	for sign = -1, 1, 2 do
		local side = if sign == 1 then "Right" else "Left"
		local knee = 0.36
		pose(side .. "Hip", R(knee * 0.5, -sign * 0.12, sign * 0.16))
		pose(side .. "Knee", R(-knee, 0, 0))
		pose(side .. "Ankle", R(knee * 0.5, 0, -sign * 0.16))
		arm(m, side, sign, grip, 1, scale, weight)
	end
end

return Tornado
