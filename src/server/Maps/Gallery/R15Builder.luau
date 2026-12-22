--!strict
-- Los pivotes del atlas se expresan en studs desde el suelo del pedestal.
local HttpService = game:GetService("HttpService")
local R15Builder = {}
type Joint = {name: string, parent: string, motor: string, pivot: {number}}

function R15Builder.Attach(model: Model, parts: {BasePart}, origin: CFrame, metadata: string)
	local joints: {Joint} = HttpService:JSONDecode(metadata)
	assert(#parts == 15 and #parts == #joints, "Se esperaban las 15 piezas R15")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Parent = model
	model.PrimaryPart = root
	local byName: {[string]: BasePart} = {HumanoidRootPart = root}
	for i, joint in joints do
		local part = parts[i]
		part.Name = joint.name
		byName[joint.name] = part
		if joint.parent == root.Name then
			root.CFrame = origin * CFrame.new(joint.pivot[1], joint.pivot[2], joint.pivot[3])
		end
	end
	for i, joint in joints do
		local parent, child = byName[joint.parent], parts[i]
		local p = joint.pivot
		local pivot = origin * CFrame.new(p[1], p[2], p[3])
		local motor = Instance.new("Motor6D")
		motor.Name = joint.motor
		motor.Part0 = parent
		motor.Part1 = child
		motor.C0 = parent.CFrame:ToObjectSpace(pivot)
		motor.C1 = child.CFrame:ToObjectSpace(pivot)
		child.PivotOffset = motor.C1
		motor.Parent = child
		child.Anchored = false
	end
	local controller = Instance.new("AnimationController")
	controller.Parent = model
	Instance.new("Animator").Parent = controller
end

return R15Builder
