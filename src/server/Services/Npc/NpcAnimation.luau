--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MovementConfig"))

local R15_CLIPS = {
	Idle = 507766388,
	Walk = 507777826,
	Run = 507767714,
	Jump = 507765000,
	Fall = 507767968,
	Attack = 522635514,
	Thrust = 522638767,
}
local R6_CLIPS = {
	Idle = 180435571,
	Walk = 180426354,
	Jump = 125750702,
	Fall = 180436148,
	Attack = 129967390,
	Thrust = 129967478,
}

local NpcAnimation = {}

function NpcAnimation.Start(humanoid: Humanoid, strideScale: number)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local isR6 = humanoid.RigType == Enum.HumanoidRigType.R6
	local tracks: { [string]: AnimationTrack } = {}
	for name, id in pairs(if isR6 then R6_CLIPS else R15_CLIPS) do
		local clip = Instance.new("Animation")
		clip.AnimationId = "rbxassetid://" .. tostring(id)
		local track = animator:LoadAnimation(clip)
		clip:Destroy()
		track.Priority = if name == "Attack" or name == "Thrust" then Enum.AnimationPriority.Action
			elseif name == "Idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
		track.Looped = name ~= "Jump" and name ~= "Attack" and name ~= "Thrust"
		tracks[name] = track
	end
	local current: AnimationTrack? = nil
	local action: AnimationTrack? = nil
	local currentRate = 1
	local manualPose = false
	local connections: { RBXScriptConnection } = {}
	local function play(name: string, rate: number)
		local track = tracks[name]
		if current == track then
			if math.abs(currentRate - rate) >= 0.05 then
				track:AdjustSpeed(rate)
				currentRate = rate
			end
			return
		end
		if current then
			current:Stop(Config.AnimationFade)
		end
		current = track
		currentRate = rate
		track:Play(Config.AnimationFade, 1, rate)
	end

	local function locomotion(speed: number)
		if manualPose then
			return
		end
		local state = humanoid:GetState()
		if state == Enum.HumanoidStateType.Jumping then
			play("Jump", 1)
		elseif state == Enum.HumanoidStateType.Freefall then
			play("Fall", 1)
		elseif speed < 0.45 then
			play("Idle", 1)
		else
			local running = not isR6 and speed > Config.NpcWalkSpeed + 1
			local strideSpeed = if isR6 then 14.5 elseif running then 16 else 10
			play(if running then "Run" else "Walk", math.clamp(speed / (strideSpeed * strideScale), 0.15, 2.3))
		end
	end
	table.insert(connections, humanoid.Running:Connect(locomotion))
	table.insert(connections, humanoid.StateChanged:Connect(function(_, state)
		if state == Enum.HumanoidStateType.Dead then
			return
		end
		local root = humanoid.RootPart
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		locomotion(Vector2.new(velocity.X, velocity.Z).Magnitude)
	end))
	locomotion(0)

	return {
		SetManualPose = function(enabled: boolean)
			if enabled == manualPose then
				return
			end
			manualPose = enabled
			if enabled then
				if current then
					current:Stop(Config.AnimationFade)
					current = nil
				end
			else
				locomotion(0)
			end
		end,
		Attack = function(thrust: boolean)
			local track = tracks[if thrust then "Thrust" else "Attack"]
			if action and action ~= track then
				action:Stop(Config.AnimationFade)
			end
			action = track
			track:Play(Config.AnimationFade)
		end,
		Destroy = function()
			for _, connection in ipairs(connections) do
				connection:Disconnect()
			end
			for _, track in pairs(tracks) do
				track:Stop(Config.AnimationFade)
				track:Destroy()
			end
		end,
	}
end

return NpcAnimation
