--!strict
-- Sustituye la apariencia durante Inmersión Espiritual manteniendo el rig R15 y el estado de combate.
local Builder = require(script.Parent.CharacterModelBuilder)
local Appearance = {}

type State = {
	folder: Folder,
	hidden: { [Instance]: number },
	connections: { RBXScriptConnection },
}

local active: { [Model]: State } = {}

function Appearance.Clear(character: Model)
	local state = active[character]
	if not state then
		return
	end
	active[character] = nil
	for _, connection in state.connections do
		connection:Disconnect()
	end
	for object, transparency in state.hidden do
		if object:IsA("BasePart") or object:IsA("Decal") or object:IsA("Texture") then
			object.Transparency = transparency
		end
	end
	state.folder:Destroy()
	character:SetAttribute("WindSpiritDiveModel", nil)
end

function Appearance.Apply(character: Model)
	if active[character] then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:GetAttribute("ActiveBuffId") ~= "SpiritDive" then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "WindSpiritDiveAppearance"
	local state: State = { folder = folder, hidden = {}, connections = {} }
	active[character] = state

	table.insert(state.connections, character:GetAttributeChangedSignal("ActiveBuffId"):Connect(function()
		if character:GetAttribute("ActiveBuffId") ~= "SpiritDive" then
			Appearance.Clear(character)
		end
	end))
	table.insert(state.connections, humanoid.Died:Connect(function()
		Appearance.Clear(character)
	end))
	table.insert(state.connections, character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(workspace) then
			Appearance.Clear(character)
		end
	end))

	local template = Builder.EnsureWindSpiritDiveTemplate()
	-- La construcción de mallas cede el hilo; una expiración o muerte invalida esta solicitud.
	if active[character] ~= state then
		return
	end
	if not template then
		Appearance.Clear(character)
		return
	end

	local targets: { [string]: BasePart } = {}
	local motors: { [string]: Motor6D } = {}
	for _, object in character:GetDescendants() do
		if object:IsA("Motor6D") and object.Part1 then
			motors[object.Part1.Name] = object
		end
	end

	local count = 0
	for _, source in template:GetChildren() do
		if source:IsA("MeshPart") then
			local target = character:FindFirstChild(source.Name)
			if not target or not target:IsA("BasePart") or not motors[source.Name] then
				Appearance.Clear(character)
				warn("[Inmersión Espiritual] El personaje no tiene las partes R15 necesarias")
				return
			end
			targets[source.Name] = target
			count += 1
		end
	end
	if count ~= 15 then
		Appearance.Clear(character)
		return
	end

	local scale = character:GetScale() / template:GetScale()
	for _, source in template:GetChildren() do
		if not source:IsA("MeshPart") then
			continue
		end
		local target = targets[source.Name]
		local sourceMotor = source:FindFirstChildWhichIsA("Motor6D")
		assert(sourceMotor)
		local mesh = source:Clone()
		mesh:ClearAllChildren()
		mesh.Name = "SpiritDive" .. source.Name
		mesh.Size *= scale
		mesh.Anchored = false
		mesh.Massless = true
		mesh.CanCollide = false
		mesh.CanTouch = false
		mesh.CanQuery = false
		local relative = sourceMotor.C1:Inverse()
		relative = CFrame.new(relative.Position * scale) * relative.Rotation
		mesh.CFrame = target.CFrame * motors[source.Name].C1 * relative
		mesh.Parent = folder
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = target
		weld.Part1 = mesh
		weld.Parent = mesh
	end

	for _, object in character:GetDescendants() do
		if
			(object:IsA("BasePart") and object.Name ~= "HumanoidRootPart")
			or object:IsA("Decal")
			or object:IsA("Texture")
		then
			state.hidden[object] = object.Transparency
			object.Transparency = 1
		end
	end

	folder.Parent = character
	character:SetAttribute("WindSpiritDiveModel", "Bc_WindSpirit_AlternateForm")
end

-- Prepara la textura y las mallas antes de la primera activación.
task.spawn(Builder.EnsureWindSpiritDiveTemplate)

return Appearance
