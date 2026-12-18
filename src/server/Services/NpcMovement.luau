--!strict
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MovementConfig"))

local NpcMovement = {}

function NpcMovement.CreateFacing(root: BasePart): AlignOrientation
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local orientation = Instance.new("AlignOrientation")
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.Attachment0 = attachment
	orientation.Responsiveness = Config.TurnResponsiveness
	orientation.MaxAngularVelocity = 8
	orientation.MaxTorque = math.max(60000, root.AssemblyMass * 10000)
	orientation.Enabled = false
	orientation.Parent = root
	return orientation
end

function NpcMovement.Face(orientation: AlignOrientation, direction: Vector3)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude > 0.05 then
		orientation.CFrame = CFrame.lookAt(Vector3.zero, flat)
		orientation.Enabled = true
	end
end

local function planarDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

function NpcMovement.CreateNavigator(
	model: Model, humanoid: Humanoid, root: BasePart, radius: number, height: number, canJump: boolean
)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.RespectCanCollide = true
	local route = PathfindingService:CreatePath({
		AgentRadius = radius, AgentHeight = height, AgentCanJump = canJump,
	})
	local waypoints: { PathWaypoint } = {}
	local index = 1
	local blocked = false
	local computing = false
	local closed = false
	local revision = 0
	local nextCompute = 0
	local previousGoal: Vector3? = nil
	local lastCommand: Vector3? = nil
	local lastCommandTime = 0
	local lastProgressPosition = root.Position
	local blockedConnection = route.Blocked:Connect(function(blockedIndex)
		if blockedIndex >= index then
			blocked = true
		end
	end)

	local function move(destination: Vector3)
		local now = os.clock()
		if lastCommand and (lastCommand - destination).Magnitude < 1.5 and now - lastCommandTime < 2 then
			return
		end
		lastCommand = destination
		lastCommandTime = now
		humanoid:MoveTo(destination)
	end

	local function reset()
		if previousGoal then
			revision += 1
			previousGoal = nil
			table.clear(waypoints)
		end
	end

	return {
		Stop = function()
			reset()
			if lastCommand then
				humanoid:MoveTo(root.Position)
				lastCommand = nil
			end
		end,
		Go = function(destination: Vector3, target: Model?)
			if closed then
				return
			end
			local excluded: { Instance } = { model }
			if model.Parent and model.Parent.Name == "ActiveEnemies" then
				table.insert(excluded, model.Parent)
			end
			if target then
				table.insert(excluded, target)
			end
			rayParams.FilterDescendantsInstances = excluded
			local flatDelta = Vector3.new(destination.X - root.Position.X, 0, destination.Z - root.Position.Z)
			local open = math.abs(destination.Y - root.Position.Y) < math.max(4, height * 0.5)
				and not workspace:Raycast(root.Position - Vector3.yAxis * (height * 0.18), flatDelta, rayParams)
			if open then
				reset()
				move(destination)
				return
			end

			local waypoint = waypoints[index]
			if waypoint and planarDistance(root.Position, waypoint.Position) < math.max(1.5, radius * 0.55)
				and math.abs(root.Position.Y - waypoint.Position.Y) < height then
				index += 1
				waypoint = waypoints[index]
			end
			local now = os.clock()
			local stuck = planarDistance(root.Position, lastProgressPosition) < 1
			if not computing and now >= nextCompute
				and (not waypoint or blocked or stuck or not previousGoal or planarDistance(destination, previousGoal) >= Config.NavigationGoalDelta) then
				computing = true
				nextCompute = now + Config.NavigationInterval + math.random() * 0.2
				previousGoal = destination
				lastProgressPosition = root.Position
				local request = revision
				local start = root.Position
				task.spawn(function()
					local ok = pcall(function()
						route:ComputeAsync(start, destination)
					end)
					computing = false
					if closed then
						route:Destroy()
					elseif revision == request then
						waypoints = if ok and route.Status == Enum.PathStatus.Success then route:GetWaypoints() else {}
						index = 2
						blocked = false
					end
				end)
			end
			if waypoint and not blocked then
				if waypoint.Action == Enum.PathWaypointAction.Jump then
					humanoid.Jump = true
				end
				move(waypoint.Position)
			elseif not computing then
				move(destination)
			end
		end,
		Destroy = function()
			if closed then
				return
			end
			closed = true
			blockedConnection:Disconnect()
			if not computing then
				route:Destroy()
			end
		end,
	}
end

return NpcMovement
