--!strict
-- Controlador de locomoción R15 en cliente para Uraume.
-- Reproduce los ciclos Walk_Female y Run_Female empaquetados desde Blender.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local source = ReplicatedStorage:WaitForChild("GalleryModels"):WaitForChild("Uraume")

type Clip = {{CFrame}}
local clips: {[string]: Clip} = {}

local function loadClip(name: string): Clip
	if clips[name] then return clips[name] end
	local rows = HttpService:JSONDecode((source:WaitForChild(name) :: StringValue).Value)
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
	if not root or not root:IsA("BasePart") then
		active[model] = nil
		return
	end
	local walk = loadClip("Walk_Female")
	local run = loadClip("Run_Female")
	local joints: {[number]: Motor6D} = {}

	local function bind(child: Instance)
		if child:IsA("Motor6D") then
			local index = child:GetAttribute("PoseIndex")
			if typeof(index) == "number" then
				joints[index] = child
			end
		end
	end

	local added = model.DescendantAdded:Connect(bind)
	for _, child in model:GetDescendants() do bind(child) end

	local phase, weight = 0, 0
	local update: RBXScriptConnection
	update = RunService.PreSimulation:Connect(function(dt)
		if not root:IsDescendantOf(workspace) or not model:HasTag("UraumeR15") then
			added:Disconnect()
			update:Disconnect()
			active[model] = nil
			return
		end
		local mode = model:GetAttribute("GalleryMode")
		local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		if mode then
			speed = if mode == 3 then 12 elseif mode == 2 then 6 else 0
		end
		local cycle = if speed > 10 then run else walk
		phase = (phase + dt * 30 / #cycle) % 1
		local frame = phase * #cycle
		local index = math.floor(frame)
		weight += (math.clamp(speed / 4, 0, 1) - weight) * (1 - math.exp(-14 * dt))
		for i, joint in joints do
			if not joint.Parent then
				joints[i] = nil
				continue
			end
			local a, b = cycle[index + 1][i], cycle[(index + 1) % #cycle + 1][i]
			joint.Transform = CFrame.identity:Lerp(a:Lerp(b, frame - index), weight)
		end
	end)
end

CollectionService:GetInstanceAddedSignal("UraumeR15"):Connect(animate)
for _, model in CollectionService:GetTagged("UraumeR15") do
	task.spawn(animate, model)
end
