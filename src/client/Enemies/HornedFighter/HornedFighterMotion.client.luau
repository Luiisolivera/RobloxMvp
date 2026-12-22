--!strict
local collection = game:GetService("CollectionService")
local storage = game:GetService("ReplicatedStorage")
local run = game:GetService("RunService")
local http = game:GetService("HttpService")
local source = storage:WaitForChild("GalleryModels"):WaitForChild("HornedFighter")

type Clip = {{CFrame}}
local clips: {[string]: Clip} = {}
local function load(name: string): Clip
	if clips[name] then return clips[name] end
	local rows = http:JSONDecode((source:WaitForChild(name) :: StringValue).Value)
	local clip: Clip = {}
	for i, row in ipairs(rows) do
		local frame: {CFrame} = {}
		for j, p in ipairs(row) do
			frame[j] = CFrame.new(p[1], p[2], p[3], p[4], p[5], p[6], p[7])
		end
		clip[i] = frame
	end
	clips[name] = clip
	return clip
end

local active: {[Instance]: boolean} = {}
local function animate(model: Instance)
	if active[model] then return end
	active[model] = true
	local root = model:WaitForChild("HumanoidRootPart", 8)
	if not root or not root:IsA("BasePart") then active[model] = nil return end
	local walk, sprint = load("Walk_Stalk"), load("Run_Predator")
	local slam, claw = load("GroundBreak"), load("ThornClaw")
	local joints: {[number]: Motor6D} = {}
	local function bind(child: Instance)
		if child:IsA("Motor6D") then
			local i = child:GetAttribute("PoseIndex")
			if typeof(i) == "number" then joints[i] = child end
		end
	end
	local added = model.DescendantAdded:Connect(bind)
	for _, child in model:GetDescendants() do bind(child) end
	local phase, weight = 0, 0
	local update: RBXScriptConnection
	update = run.PreSimulation:Connect(function(dt)
		if not root:IsDescendantOf(workspace) or not model:HasTag("HornedFighterR15") then
			added:Disconnect()
			update:Disconnect()
			active[model] = nil
			return
		end
		local mode = model:GetAttribute("GalleryMode")
		local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		if mode then speed = if mode == 3 then 12 elseif mode == 2 then 6 else 0 end
		local cycle = if speed > 10 then sprint else walk
		phase = (phase + dt * 30 / #cycle) % 1
		local frame = phase * #cycle
		local index = math.floor(frame)
		weight += (math.clamp(speed / 4, 0, 1) - weight) * (1 - math.exp(-14 * dt))
		local start = model:GetAttribute("HornedFighterCast")
		local cast = if typeof(start) == "number" then math.max(0, (os.clock() - start) * 30) else math.huge
		local attack = if model:GetAttribute("HornedFighterSlam") then slam else claw
		for i, joint in joints do
			if not joint.Parent then joints[i] = nil continue end
			local a, b = cycle[index + 1][i], cycle[(index + 1) % #cycle + 1][i]
			local pose = CFrame.identity:Lerp(a:Lerp(b, frame - index), weight)
			if cast < #attack then
				local k = math.floor(cast)
				local nextPose = if k + 2 <= #attack then attack[k + 2][i] else CFrame.identity
				local blend = math.clamp(math.min(cast, #attack - cast) / 4, 0, 1)
				pose = pose:Lerp(attack[k + 1][i]:Lerp(nextPose, cast - k), blend)
			end
			joint.Transform = pose
		end
	end)
end

collection:GetInstanceAddedSignal("HornedFighterR15"):Connect(animate)
for _, model in collection:GetTagged("HornedFighterR15") do task.spawn(animate, model) end
