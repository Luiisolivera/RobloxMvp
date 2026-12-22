--!strict
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local config = require(ReplicatedStorage.Shared.Configs.KabutoConfig)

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
		local elapsed = workspace:GetServerTimeNow() - (model:GetAttribute("BiteTime") or -1)
		local bite = math.clamp(1 - math.abs(elapsed - config.StrikeTime) / 0.24, 0, 1)
		local goal = math.clamp(speed / 4, 0, 1) * (1 - bite)
		weight += (goal - weight) * (1 - math.exp(-14 * dt))
		phase = (phase + 30 * dt / #clip) % 1
		local frame = phase * #clip
		local index = math.floor(frame)
		for i, joint in joints do
			local a, b = clip[index + 1][i], clip[(index + 1) % #clip + 1][i]
			local pose = CFrame.identity:Lerp(a:Lerp(b, frame - index), weight)
			if joint.Name == "Waist" then
				pose *= CFrame.Angles(-0.22 * bite, 0.2 * bite, 0)
			elseif joint.Name == "RightShoulder" then
				pose *= CFrame.Angles(1.25 * bite, 0, 0.22 * bite)
			elseif joint.Name == "RightElbow" then
				pose *= CFrame.Angles(0.52 * bite, 0, 0)
			end
			joint.Transform = pose
		end
	end)
end

CollectionService:GetInstanceAddedSignal("KabutoR15"):Connect(animate)
for _, model in CollectionService:GetTagged("KabutoR15") do task.spawn(animate, model) end
