--!strict
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("BossRelojConfig"))
local clientRoot = script.Parent.Parent.Parent
local controllers = clientRoot:WaitForChild("Controllers")
local VFX = require(controllers:WaitForChild("VFX"):WaitForChild("Enemies"):WaitForChild("BossRelojVFX"))
local Gait = require(script.Parent:WaitForChild("BossRelojGait"))
local identity = CFrame.identity

local function readClip(clip)
	local keys = clip:GetKeyframes()
	table.sort(keys, function(a, b) return a.Time < b.Time end)
	local frames = {}
	for _, key in keys do
		local poses = {}
		for _, pose in key:GetDescendants() do
			if pose:IsA("Pose") then poses[pose.Name] = pose.CFrame end
		end
		table.insert(frames, { time = key.Time, poses = poses })
	end
	return frames
end

local function sample(frames, t)
	local lo, hi = 1, #frames - 1
	while lo < hi do
		local mid = math.ceil((lo + hi) / 2)
		if frames[mid].time <= t then lo = mid else hi = mid - 1 end
	end
	local a, b = frames[lo], frames[lo + 1]
	return a.poses, b.poses, math.clamp((t - a.time) / (b.time - a.time), 0, 1)
end

local reposoAsset = ReplicatedStorage:WaitForChild("ReposoBossReloj", 10)
local ataquesAsset = ReplicatedStorage:WaitForChild("AtaquesBossReloj", 10)
if not reposoAsset or not reposoAsset:IsA("KeyframeSequence") or not ataquesAsset then
	warn("[BossRelojMotion] Faltan assets ReposoBossReloj o AtaquesBossReloj en ReplicatedStorage; animador desactivado.")
	return
end

local idle = readClip(reposoAsset)
if #idle < 2 then
	warn("[BossRelojMotion] ReposoBossReloj no tiene suficientes keyframes.")
	return
end
local duration = math.max(0.01, idle[#idle].time)
local clips = {}
for _, clip in ataquesAsset:GetChildren() do
	if clip:IsA("KeyframeSequence") then clips[clip.Name] = readClip(clip) end
end

local gears = { RuedaMayorL = -1, RuedaMayorR = 1, RuedaBajaL = 2, RuedaBajaR = -2, SateliteL = 1, SateliteR = -1 }
local rigs = {}
local function untrack(model)
	local rig = rigs[model]
	if not rig then return end
	for _, connection in rig.connections do connection:Disconnect() end
	VFX.Clear(rig.visual)
	Gait.destroy(rig.gait)
	rigs[model] = nil
end

local function track(model)
	if rigs[model] then return end
	local now = workspace:GetServerTimeNow()
	local rig = { joints = {}, angle = (now - (model:GetAttribute("IdleStart") or now)) * math.tau / duration,
		speed = 1, yaw = 0, gait = Gait.new(), visual = {}, connections = {} }
	local function register(obj)
		if obj:IsA("Motor6D") and obj.Part1 then rig.joints[obj.Part1.Name] = obj end
	end
	local function readState()
		local encoded = model:GetAttribute(Config.State)
		rig.cast = if encoded then HttpService:JSONDecode(encoded) else nil
		if not rig.cast then VFX.Clear(rig.visual) end
	end
	rigs[model] = rig
	table.insert(rig.connections, model.DescendantAdded:Connect(register))
	table.insert(rig.connections, model:GetAttributeChangedSignal(Config.State):Connect(readState))
	table.insert(rig.connections, model.Destroying:Connect(function() untrack(model) end))
	for _, obj in model:GetDescendants() do register(obj) end
	readState()
end

CollectionService:GetInstanceAddedSignal(Config.Tag):Connect(track)
CollectionService:GetInstanceRemovedSignal(Config.Tag):Connect(untrack)
for _, model in CollectionService:GetTagged(Config.Tag) do track(model) end

RunService.PreSimulation:Connect(function(dt)
	local now = workspace:GetServerTimeNow()
	for model, rig in rigs do
		local root = model.PrimaryPart
		if not root then continue end
		local walking = model:GetAttribute("RelojWalking") == true
		local gait = rig.gait
		Gait.update(gait, root.CFrame, walking, dt)
		if walking then rig.face = nil end
		local phase = model:GetAttribute("RelojPhase")
		local idleA, idleB, idleAlpha = sample(idle, (now - (model:GetAttribute("IdleStart") or now)) % duration)
		local actionA, actionB, alpha = {}, {}, 0
		local cast = rig.cast
		local speed = if phase == 2 then -1.35 else 1
		if cast and clips[cast.move] then
			local t = now - cast.start
			actionA, actionB, alpha = sample(clips[cast.move], t)
			rig.face = Config.Unpack(cast.forward)
			if cast.move == "Eco" then speed = -1.8 * (if phase == 2 then -1 else 1) end
			if cast.move == "Pulso" and t > 1.3 and t < 1.6 then speed = 0 end
			if cast.move == "Medianoche" and t > 3.67 and t < 4 then speed = 0 end
			if cast.move == "Transicion" and t > .58 and t < .86 then speed = 0 end
		end
		local aim = if rig.face then gait.frame:VectorToObjectSpace(rig.face) else -Vector3.zAxis
		local goal = math.atan2(-aim.X, -aim.Z)
		local errorAngle = (goal - rig.yaw + math.pi) % math.tau - math.pi
		rig.yaw += errorAngle * (1 - math.exp(-12 * dt))
		rig.speed += (speed - rig.speed) * (1 - math.exp(-17 * dt))
		rig.angle = (rig.angle + rig.speed * dt * math.tau / duration) % math.tau
		local torso = rig.joints.Torso
		local torsoPose
		if torso then
			local correction = root.CFrame:ToObjectSpace(gait.frame)
			local face = CFrame.Angles(0, rig.yaw, 0)
			local action = (actionA.Torso or identity):Lerp(actionB.Torso or identity, alpha)
			torsoPose = torso.C0:Inverse() * correction * torso.C0 * face * action * gait.poses.Torso
			Gait.feet(gait, rig.joints, torsoPose, correction * face)
		end
		for name, joint in rig.joints do
			if not joint.Parent then continue end
			if gears[name] then
				joint.Transform = CFrame.Angles(0, 0, rig.angle * gears[name])
			elseif name == "Torso" and torsoPose then
				joint.Transform = torsoPose
			else
				local pose = (idleA[name] or identity):Lerp(idleB[name] or identity, idleAlpha)
				local offset = (actionA[name] or identity):Lerp(actionB[name] or identity, alpha)
				local walk = gait.poses[name]
				if walk and (name == "LegL" or name == "LegR" or name == "FootL" or name == "FootR") then
					joint.Transform = (pose * offset):Lerp(walk, math.min(1, gait.weight * 2))
				else
					joint.Transform = pose * offset * (walk or identity)
				end
			end
		end
	end
end)

RunService.Heartbeat:Connect(function()
	local now = workspace:GetServerTimeNow()
	local inDungeon = Players.LocalPlayer:GetAttribute("InDungeon") == true
	for model, rig in rigs do
		if inDungeon and rig.cast then
			VFX.Update(rig.visual, model, rig.cast, now)
		else
			VFX.Clear(rig.visual)
		end
	end
end)
