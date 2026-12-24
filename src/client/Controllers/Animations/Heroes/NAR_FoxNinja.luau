--!strict
-- Adaptación del clip de Blender al tiempo real de la embestida.
local RunService = game:GetService("RunService")
local poses: {[number]: {[string]: CFrame}} = require(script.Parent:WaitForChild("FoxPulseDrive"))
local keys: {number} = {}
for key in pairs(poses) do
	table.insert(keys, key)
end
table.sort(keys)

local active: {[Player]: {id: number, finish: (boolean) -> ()}} = {}
local FoxMotion = {}

function FoxMotion.HandleEffect(player: Player, kind: string, data: {[string]: any})
	local previous = active[player]
	if kind ~= "Cast" then
		if previous and previous.id == data.CastId and (kind == "Impact" or kind == "Cancel") then
			previous.finish(kind == "Impact")
		end
		return
	end
	if previous then previous.finish(false) end
	local character = player.Character
	if not character then return end
	local root = character:FindFirstChild("HumanoidRootPart")
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hum then return end

	local motors: {[string]: Motor6D} = {}
	for _, joint in character:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part1 and joint.Part1.Parent == character then
			local name = joint.Part1.Name
			if poses[120][name] or name == "LeftHand" then
				motors[name] = joint
			end
		end
	end

	local windup: number = data.Windup
	local duration: number = data.Duration
	local start: number = data.StartedAt
	local facing = CFrame.lookAt(Vector3.zero, data.Direction)
	local impact: number? = nil
	local connection: RBXScriptConnection
	local function stop()
		connection:Disconnect()
		for _, motor in motors do
			if motor.Parent then motor.Transform = CFrame.identity end
		end
		active[player] = nil
	end
	active[player] = {id = data.CastId, finish = function(hit: boolean)
		if hit then
			impact = workspace:GetServerTimeNow()
		else
			stop()
		end
	end}

	connection = RunService.PreSimulation:Connect(function()
		local now = workspace:GetServerTimeNow()
		local t = math.max(0, now - start)
		local after = now - (impact or (start + windup + duration))
		if player.Character ~= character or not root.Parent or hum.Health <= 0 or after >= 0.24 then
			stop()
			return
		end
		local frame = if after >= 0 then 99 + 21 * after / 0.24
			elseif t < windup then 30 * t / windup
			else 30 + 69 * math.clamp((t - windup) / duration, 0, 1)
		local index = 2
		while index < #keys and keys[index] < frame do index += 1 end
		local a, b = keys[index - 1], keys[index]
		local alpha = (frame - a) / (b - a)
		local weight = math.clamp(math.min(t / 0.06, (0.24 - after) / 0.11), 0, 1)
		for name, motor in motors do
			local pose = (poses[a][name] or CFrame.identity):Lerp(poses[b][name] or CFrame.identity, alpha)
			if name == "LowerTorso" then
				pose = root.CFrame.Rotation:Inverse() * facing * pose
			end
			motor.Transform = CFrame.identity:Lerp(pose, weight)
		end
	end)
end

return FoxMotion
