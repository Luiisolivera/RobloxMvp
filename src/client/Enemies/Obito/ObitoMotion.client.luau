--!strict
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local config = require(ReplicatedStorage.Shared.Configs.ObitoConfig)

type Clip = {{CFrame}}
local clips: {[string]: Clip} = {}
local function loadClip(name: string): Clip
	if clips[name] then return clips[name] end
	local source = ReplicatedStorage:WaitForChild("GalleryModels"):WaitForChild(config.Model)
	local data = HttpService:JSONDecode((source:WaitForChild(name) :: StringValue).Value)
	local frames: Clip = {}
	for i, frame in ipairs(data) do
		local poses: {CFrame} = {}
		for index, p in ipairs(frame) do
			poses[index] = CFrame.new(p[1], p[2], p[3], p[4], p[5], p[6], p[7])
		end
		frames[i] = poses
	end
	clips[name] = frames
	return frames
end

local function animate(model: Instance)
	if not model:IsA("Model") then return end
	local root = model:WaitForChild("HumanoidRootPart", 8)
	if not root or not root:IsA("BasePart") then return end
	local walk, run = loadClip("Walk_Agile"), loadClip("Run_Ninja")
	local joints: {[number]: Motor6D} = {}
	local function bind(child: Instance)
		if child:IsA("Motor6D") then
			local index = child:GetAttribute("PoseIndex")
			if typeof(index) == "number" then joints[index] = child end
		end
	end
	for _, child in model:GetDescendants() do bind(child) end
	local added = model.DescendantAdded:Connect(bind)
	local phase, weight = 0, 0
	local update: RBXScriptConnection
	update = RunService.PreSimulation:Connect(function(dt)
		if not root:IsDescendantOf(workspace) then
			added:Disconnect()
			update:Disconnect()
			return
		end
		local velocity = root.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		local clip = if speed > 10 then run else walk
		local elapsed = os.clock() - (model:GetAttribute("CastTime") or -10)
		local fire = model:GetAttribute("CastFire") == true
		local charge = math.clamp(elapsed / 0.19, 0, 1)
		local release = math.clamp((config.StrikeTime + 0.32 - elapsed) / 0.32, 0, 1)
		local cast = math.sin(charge * math.pi / 2) * release * release
		local goal = math.clamp(speed / 4, 0, 1) * (1 - cast)
		weight += (goal - weight) * (1 - math.exp(-14 * dt))
		phase = (phase + 30 * dt / #clip) % 1
		local frame = phase * #clip
		local index = math.floor(frame)
		for i, joint in joints do
			if not joint.Parent then joints[i] = nil continue end
			local a, b = clip[index + 1][i], clip[(index + 1) % #clip + 1][i]
			local pose = CFrame.identity:Lerp(a:Lerp(b, frame - index), weight)
			-- Kamui extiende el brazo derecho. Katon reúne los dos antebrazos.
			local name = joint.Name
			if name == "Waist" then
				pose *= CFrame.Angles(-0.12 * cast, (if fire then 0 else 0.28) * cast, 0)
			elseif name == "Neck" then
				pose *= CFrame.Angles(0.06 * cast, (if fire then 0 else -0.28) * cast, 0)
			elseif name == "RightShoulder" or name == "LeftShoulder" then
				local sign = if name == "RightShoulder" then 1 else -1
				local lift = if fire then 1.22 elseif sign == 1 then 1.45 else -0.32
				local turn = if fire then 0.58 elseif sign == 1 then 0.18 else 0
				pose *= CFrame.Angles(0, turn * sign * cast, 0) * CFrame.Angles(lift * cast, 0, 0)
			elseif name == "RightElbow" or name == "LeftElbow" then
				pose *= CFrame.Angles((if fire then 1.14 else 0.24) * cast, 0, 0)
			end
			joint.Transform = pose
		end
	end)
end

CollectionService:GetInstanceAddedSignal("ObitoR15"):Connect(animate)
for _, model in CollectionService:GetTagged("ObitoR15") do task.spawn(animate, model) end
