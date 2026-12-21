--!strict
-- Local pose playback for the managed Vetto rig. Bone.Transform is client-only.
local RunService = game:GetService("RunService")
local Collection = game:GetService("Workspace")
local clips = require(script.Parent:WaitForChild("VettoMotionLibrary"))
local Motion = {}
type Frame = { t: number, p: { [string]: CFrame } }
type Actor = { bones: { [string]: Bone }, pose: { [string]: CFrame }, loco: string, phase: number }
local actors: { [Model]: Actor } = {}
local identity = CFrame.identity
local durations: { [string]: number } = {}
for name, frames in pairs(clips) do
	durations[name] = frames[#frames].t
end

local function register(model: Model): Actor?
	local bones: { [string]: Bone } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("Bone") then bones[item.Name] = item end
	end
	if not next(bones) then return nil end
	local actor: Actor = { bones = bones, pose = {}, loco = "Idle_Combat", phase = 0 }
	actors[model] = actor
	return actor
end

function Motion.Start()
	local scanElapsed = 1
	RunService.PreSimulation:Connect(function(dt)
		-- Discover streamed rigs, including those spawned after the client joins.
		scanElapsed += dt
		if scanElapsed >= 1 then
			scanElapsed = 0
			for _, model in Collection:GetDescendants() do
				if model:IsA("Model") and model:GetAttribute("VettoCombatManaged") == true and not actors[model] then
					register(model)
				end
			end
		end
		for model, actor in pairs(actors) do
			if not model:IsDescendantOf(Collection) then
				actors[model] = nil
				continue
			end
			local root = model.PrimaryPart
			if not root then continue end
			local velocity = root.AssemblyLinearVelocity
			local flat = Vector3.new(velocity.X, 0, velocity.Z)
			local speed = flat.Magnitude
			local action = model:GetAttribute("VettoMotion") :: string?
			local started = model:GetAttribute("VettoMotionStart") :: number?
			local name = if speed < 1 then "Idle_Combat" elseif speed > 14 then "Run_Predator" else "Walk_Stalk"
			local localVelocity = root.CFrame:VectorToObjectSpace(flat)
			if speed >= 1 and math.abs(localVelocity.X) > math.abs(localVelocity.Z) * 1.3 then
				name = if localVelocity.X > 0 then "Strafe_Right" else "Strafe_Left"
			end
			local time: number
			if action and started and clips[action] then
				name = action
				time = math.max(0, workspace:GetServerTimeNow() - started)
			else
				if actor.loco ~= name then actor.phase = 0 end
				actor.loco = name
				actor.phase += dt * (if name == "Idle_Combat" then 1 else math.clamp(speed / (if name == "Run_Predator" then 17 else 10), 0.55, 1.8))
				time = actor.phase
			end
			local frames: { Frame } = clips[name]
			local duration = durations[name]
			if duration <= 0 then continue end
			if not action or name == actor.loco then time %= duration else time = math.min(time, duration) end
			local lo, hi = 1, #frames
			while hi - lo > 1 do
				local mid = math.floor((lo + hi) / 2)
				if frames[mid].t <= time then lo = mid else hi = mid end
			end
			local a, b = frames[lo], frames[hi]
			local alpha = math.clamp((time - a.t) / math.max(0.0001, b.t - a.t), 0, 1)
			local blend = 1 - math.exp(-18 * dt)
			for boneName, bone in pairs(actor.bones) do
				local target = (a.p[boneName] or identity):Lerp(b.p[boneName] or identity, alpha)
				local pose = (actor.pose[boneName] or identity):Lerp(target, blend)
				actor.pose[boneName] = pose
				bone.Transform = pose
			end
		end
	end)
end
return Motion
