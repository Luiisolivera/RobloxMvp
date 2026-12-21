--!strict
-- Representación local del jefe. El servidor conserva la vida, el movimiento y el daño.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local effects = require(script.Parent.Parent.Parent:WaitForChild("Controllers"):WaitForChild("VFX"):WaitForChild("Enemies"):WaitForChild("SukunaVFX"))

local function decode(source: Instance, name: string): buffer
	local count = (source:WaitForChild(name .. "Count") :: IntValue).Value
	local chunks = {}
	for i = 0, count - 1 do
		local value = source:WaitForChild(name .. "_" .. tostring(i)) :: StringValue
		table.insert(chunks, value.Value)
	end
	local compressed = EncodingService:Base64Decode(buffer.fromstring(table.concat(chunks)))
	return EncodingService:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)
end

local names = { "LeftLeg", "RightLeg", "LeftArm", "RightArm", "Head", "Torso" }
local parts: { [string]: MeshPart } = {}
local centers: { [string]: Vector3 } = {}
local resources: { Instance } = {}
local scale = 1.75
local ready = false
local loading = false

local function prepare()
	local source = ReplicatedStorage:WaitForChild("SukunaPreview")
	local gallery = ReplicatedStorage:WaitForChild("GaleriaModelos"):WaitForChild("Sukuna")
	local pixels = decode(gallery, "Atlas")
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(1024, 1024) })
	assert(image, "Memoria insuficiente para la textura de Sukuna")
	table.insert(resources, image)
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(1024, 1024), pixels)
	for _, name in names do
		local data = decode(source, name)
		local vertexCount = buffer.readu16(data, 0)
		local indexCount = buffer.readu16(data, 2)
		local mesh = AssetService:CreateEditableMesh()
		assert(mesh, "Memoria insuficiente para la malla de Sukuna")
		table.insert(resources, mesh)
		local vertices = {}
		local uvs = {}
		local low = Vector3.new(math.huge, math.huge, math.huge)
		local high = -low
		for i = 0, vertexCount - 1 do
			local offset = 4 + i * 10
			local p = Vector3.new(buffer.readi16(data, offset), buffer.readi16(data, offset + 2), buffer.readi16(data, offset + 4)) / 1000
			low = low:Min(p)
			high = high:Max(p)
			vertices[i + 1] = p
			uvs[i + 1] = mesh:AddUV(Vector2.new(buffer.readu16(data, offset + 6) / 32768, buffer.readu16(data, offset + 8) / 32768))
		end
		local center = (low + high) / 2
		centers[name] = center
		for i, p in vertices do
			vertices[i] = mesh:AddVertex(p - center)
		end
		local start = 4 + vertexCount * 10
		for i = 0, indexCount - 1, 3 do
			local a = buffer.readu16(data, start + i * 2) + 1
			local b = buffer.readu16(data, start + (i + 1) * 2) + 1
			local c = buffer.readu16(data, start + (i + 2) * 2) + 1
			local face = mesh:AddFace(vertices[a], vertices[b], vertices[c])
			mesh:SetFaceUVs(face, { uvs[a], uvs[b], uvs[c] })
			local normal = mesh:AddNormal()
			mesh:SetFaceNormals(face, { normal, normal, normal })
			if i % 1200 == 0 then task.wait() end
		end
		local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
		part.TextureContent = Content.fromObject(image)
		part.Size = (high - low):Max(Vector3.new(0.01, 0.01, 0.01)) * scale
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		parts[name] = part
	end
	ready = true
end

local function ensureReady(): boolean
	if loading then
		repeat task.wait() until not loading
		return ready
	end
	if ready then return true end
	loading = true
	local ok, err = pcall(prepare)
	if not ok then
		warn("[Sukuna] Se conserva el modelo del servidor. " .. tostring(err))
		for _, part in parts do part:Destroy() end
		for _, resource in resources do resource:Destroy() end
		table.clear(parts)
		table.clear(resources)
	end
	loading = false
	return ready
end

local active: { [Model]: { Folder: Folder, Root: BasePart, Parts: { [string]: MeshPart } } } = {}
local function attach(model: Model)
	if active[model] or model:GetAttribute("ArchetypeId") ~= "Sukuna" then return end
	if not ensureReady() or not model.Parent then return end
	local root = model:WaitForChild("HumanoidRootPart", 5)
	if not root or not root:IsA("BasePart") or not model.Parent then return end
	local folder = Instance.new("Folder")
	folder.Name = "SukunaVisualLocal"
	local copies: { [string]: MeshPart } = {}
	for name, template in parts do
		local part = template:Clone()
		part.Parent = folder
		copies[name] = part
	end
	effects.AttachAura(copies.Torso, centers.Torso * scale)
	for _, obj in model:GetDescendants() do
		if obj:IsA("BasePart") then obj.LocalTransparencyModifier = 1 end
	end
	folder.Parent = workspace
	active[model] = { Folder = folder, Root = root, Parts = copies }
end

task.spawn(function()
	local enemies = workspace:WaitForChild("ActiveEnemies")
	for _, model in enemies:GetChildren() do
		if model:IsA("Model") then task.spawn(attach, model) end
	end
	enemies.ChildAdded:Connect(function(model)
		if model:IsA("Model") then task.spawn(attach, model) end
	end)
end)

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for model, entry in active do
		if not model.Parent or not entry.Root.Parent then
			entry.Folder:Destroy()
			active[model] = nil
			continue
		end
		local origin = entry.Root.CFrame * CFrame.new(0, -3.2 * scale, 0)
		for name, part in entry.Parts do
			local center = centers[name]
			local motion = CFrame.identity
			local pivot = Vector3.zero
			if name == "Head" then
				motion = CFrame.new(0, math.sin(t * 2) * 0.035, 0)
			elseif name == "LeftArm" or name == "RightArm" then
				local side = if name == "LeftArm" then -1 else 1
				pivot = Vector3.new(side * 62, 258, 0) * (scale / 64)
				motion = CFrame.Angles(0, 0, -side * (0.91 + math.sin(t * 2) * 0.025))
			elseif name == "LeftLeg" or name == "RightLeg" then
				local side = if name == "LeftLeg" then -1 else 1
				pivot = Vector3.new(side * 32, 171, 0) * (scale / 64)
				local speed = entry.Root.AssemblyLinearVelocity.Magnitude
				motion = CFrame.Angles(math.sin(t * 8) * side * math.min(speed / 15, 1) * 0.34, 0, 0)
			end
			part.CFrame = origin * CFrame.new(pivot) * motion * CFrame.new(-pivot) * CFrame.new(center * scale)
		end
	end
end)
