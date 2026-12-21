--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Walk = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("BossRelojConfig")).Walk
local spr = require(ReplicatedStorage:WaitForChild("ThirdParty"):WaitForChild("spr"))

local Gait = {}
local rad = math.rad
local vertical = Vector3.yAxis
local identity = CFrame.identity

function Gait.new()
	return { blend = Instance.new("NumberValue"), distance = 0, poses = {}, speed = 0, weight = 0 }
end

function Gait.destroy(state)
	spr.stop(state.blend)
	state.blend:Destroy()
end

function Gait.update(state, root, walking, dt)
	local previous = state.frame
	if not previous or (root.Position - previous.Position).Magnitude > 8 then previous = root end
	local frame = previous:Lerp(root, 1 - math.exp(-17 * dt))
	local delta = frame.Position - previous.Position
	local distance = Vector3.new(delta.X, 0, delta.Z).Magnitude
	state.frame = frame
	state.distance = (state.distance + distance) % Walk.stride
	local estimatedSpeed = math.min(12, distance / math.max(dt, .001))
	state.speed += (estimatedSpeed - state.speed) * (1 - math.exp(-10 * dt))
	local target = if walking then math.round(math.clamp(state.speed / 6, 0, 1) * 12) / 12 else 0
	if state.target ~= target then
		state.target = target
		spr.target(state.blend, 1, 3.5, { Value = target })
	end
	state.weight = math.clamp(state.blend.Value, 0, 1)
	local phase = state.distance / Walk.stride
	local swing = math.sin(phase * math.tau)
	local delayed = math.sin((phase - .1) * math.tau)
	local weight = state.weight
	local w = state.poses
	local turn = math.atan2(previous.LookVector:Cross(frame.LookVector).Y, previous.LookVector:Dot(frame.LookVector))
	state.bank = (state.bank or 0) + (math.clamp(turn / math.max(dt, .001), -2, 2) - (state.bank or 0))
		* (1 - math.exp(-7 * dt))
	local bob = .22 * (1 - math.cos(phase * math.tau * 2)) - .055
	w.Torso = CFrame.new(swing * .19 * weight, bob * weight, 0)
		* CFrame.Angles(rad(-3.7 * weight), rad(swing * 3.7 * weight), rad((2.1 * swing + state.bank) * weight))
	w.Head = CFrame.Angles(rad(2 * weight), rad(-swing * 2.7 * weight), rad(-1.7 * swing * weight))
	w.Cintura = CFrame.new(0, weight * .07, 0) * CFrame.Angles(rad(1.7 * weight), rad(-swing * 4.6 * weight), 0)
	w.UpperArmL = CFrame.Angles(rad((swing * 13 + 5) * weight), 0, rad(4 * weight))
	w.ForearmL = CFrame.Angles(rad((6 + 3 * delayed) * weight), 0, 0)
	w.UpperArmR = CFrame.Angles(rad((10 - swing * 6) * weight), 0, rad(-5 * weight))
	w.ForearmR = CFrame.Angles(rad((9 - delayed * 3) * weight), 0, 0)
	w.FistR = CFrame.Angles(rad((-14 + swing * 4) * weight), 0, rad(2 * weight))
	w.HairBack = CFrame.Angles(rad((-3 + delayed * 3) * weight), rad(delayed * 2.4 * weight), 0)
	w.HairLateralL = CFrame.Angles(rad((-2 + delayed * 2.8) * weight), 0, rad(delayed * 1.8 * weight))
	w.HairLateralR = CFrame.Angles(rad((-2 - delayed * 2.8) * weight), 0, rad(delayed * 1.8 * weight))
	w.WingRootL = CFrame.Angles(rad((3 + delayed * 2.1) * weight), rad(-4.9 * weight), rad(delayed * 3.3 * weight))
	w.WingRootR = CFrame.Angles(rad((3 - delayed * 2.1) * weight), rad(4.9 * weight), rad(delayed * 3.3 * weight))
	w.Halo = CFrame.Angles(rad(1.9 * weight), 0, rad(-1.1 * delayed * weight))
end

local function rotationTo(a, b)
	a, b = a.Unit, b.Unit
	local axis = a:Cross(b)
	local dot = math.clamp(a:Dot(b), -1, 1)
	if axis.Magnitude < .0001 then
		return if dot < 0 then CFrame.Angles(math.pi, 0, 0) else identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, dot))
end

local function stride(phase)
	local span = Walk.stride * Walk.stance
	if phase < Walk.stance then
		local toe = math.clamp((phase / Walk.stance - .77) / .23, 0, 1)
		local heel = math.max(0, 1 - phase / .10)
		return span / 2 - Walk.stride * phase, .095 * math.max(heel, toe), rad(5 * heel - 5 * toe)
	end
	local t = (phase - Walk.stance) / (1 - Walk.stance)
	local smooth = t * t * (3 - 2 * t)
	-- Las tangentes de ambos extremos continúan la velocidad de la fase de apoyo.
	local forward = span * (smooth - .5) - Walk.stride * (1 - Walk.stance) * (t - 3 * t * t + 2 * t ^ 3)
	local lift = math.sin(math.pi * t)
	return forward, .095 + 1.12 * lift ^ 2, rad(5 * (2 * t - 1) - 13 * math.sin(math.tau * t))
end

function Gait.feet(state, joints, torsoPose, visualPlacement)
	local w = state.poses
	w.LegL, w.LegR, w.FootL, w.FootR = nil, nil, nil, nil
	local torso = joints.Torso
	if state.weight < .015 or not torso then return end
	local bindTorso = torso.C0 * torso.C1:Inverse()
	local posedTorso = torso.C0 * torsoPose * torso.C1:Inverse()
	for i, side in { "L", "R" } do
		local leg, foot = joints["Leg" .. side], joints["Foot" .. side]
		if not leg or not foot then continue end
		local phase = (state.distance / Walk.stride + (i - 1) * .5) % 1
		local advance, lift, toePitch = stride(phase)
		local link = leg.C1:Inverse() * foot.C0
		local bindAnkle = bindTorso * leg.C0 * link
		local offset = (vertical * lift - Vector3.zAxis * advance) * state.weight
		local wanted = visualPlacement * (bindAnkle + offset) * CFrame.Angles(toePitch * state.weight, 0, 0)
		local hip = posedTorso * leg.C0
		local localAnkle = hip:PointToObjectSpace(wanted.Position)
		local rotation = rotationTo(link.Position, localAnkle)
		-- El modelo carece de rodillas. El pequeño ajuste de cadera conserva el
		-- apoyo de la suela durante la transferencia de peso bajo el manto.
		local pose = CFrame.new(localAnkle - rotation:VectorToWorldSpace(link.Position)) * rotation
		w["Leg" .. side] = pose
		w["Foot" .. side] = (hip * pose * link):ToObjectSpace(wanted)
	end
end

return Gait
