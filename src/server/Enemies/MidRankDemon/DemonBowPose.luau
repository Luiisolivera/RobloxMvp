--!strict
-- Transiciones del arquero R6 entre marcha, tensado y suelta.
local TweenService = game:GetService("TweenService")

local BowPose = {}

function BowPose.Attach(model: Model)
	local torso = model:FindFirstChild("Torso")
	local equipment = model:FindFirstChild("EquipoDeArqueria")
	local arm = model:FindFirstChild("Left Arm")
	if not torso or not equipment or not arm then
		return nil
	end
	local left = torso:FindFirstChild("Left Shoulder")
	local right = torso:FindFirstChild("Right Shoulder")
	local release = arm:FindFirstChild("BowReleaseAttachment")
	local localAim = model:GetAttribute("BowLocalDirection")
	if not left or not left:IsA("Motor6D") or not right or not right:IsA("Motor6D")
		or not release or not release:IsA("Attachment") or typeof(localAim) ~= "Vector3" then
		return nil
	end

	local leftAim, rightAim = left.C0, right.C0
	local leftRest = left:GetAttribute("RestC0")
	local rightRest = right:GetAttribute("RestC0")
	if typeof(leftRest) ~= "CFrame" or typeof(rightRest) ~= "CFrame" then
		return nil
	end
	local yawOffset = math.atan2(-localAim.X, -localAim.Z)
	local counterRotation = CFrame.Angles(0, -yawOffset, 0)

	local loadedArrow = equipment:FindFirstChild("FlechaPreparada")
	local arrowParts: { BasePart } = {}
	for _, descendant in ipairs(if loadedArrow then loadedArrow:GetDescendants() else {}) do
		if descendant:IsA("BasePart") then
			table.insert(arrowParts, descendant)
		end
	end
	local bow = equipment:FindFirstChild("ArcoDeHueso")
	local strings: { Beam } = {}
	for _, child in ipairs(if bow then bow:GetChildren() else {}) do
		if child:IsA("Beam") then
			table.insert(strings, child)
		end
	end

	local pose = "Idle"
	local tweens: { Tween } = {}
	local function setPose(nextPose: string, duration: number)
		if pose == nextPose then
			return
		end
		pose = nextPose
		for _, tween in ipairs(tweens) do
			tween:Cancel()
			tween:Destroy()
		end
		table.clear(tweens)
		for _, part in ipairs(arrowParts) do
			part.Transparency = if pose == "Draw" then 0 else 1
		end
		for _, string in ipairs(strings) do
			string.Enabled = (string.Name == "CuerdaTensa") == (pose == "Draw")
		end
		local leftGoal = if pose == "Rest" then leftRest else leftAim
		local rightGoal = if pose == "Rest" then rightRest
			elseif pose == "Release" then CFrame.new(0.22, 0, 0.06) * rightAim else rightAim
		local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		table.insert(tweens, TweenService:Create(left, info, { C0 = leftGoal }))
		table.insert(tweens, TweenService:Create(right, info, { C0 = rightGoal }))
		for _, tween in ipairs(tweens) do
			tween:Play()
		end
	end
	setPose("Rest", 0.1)
	return {
		Draw = function() setPose("Draw", 0.19) end,
		Release = function() setPose("Release", 0.10) end,
		Rest = function() setPose("Rest", 0.22) end,
		Origin = function(): Vector3 return release.WorldPosition end,
		BodyDirection = function(direction: Vector3): Vector3 return counterRotation:VectorToWorldSpace(direction) end,
		Destroy = function()
			for _, tween in ipairs(tweens) do
				tween:Cancel()
				tween:Destroy()
			end
		end,
	}
end

return BowPose
