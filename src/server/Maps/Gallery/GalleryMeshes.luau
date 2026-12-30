--!strict
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local config = require(ReplicatedStorage.Shared.Configs.GalleryConfig)
local R15Builder = require(script.Parent.R15Builder)
local GalleryMeshes = {}
local cache: { [string]: Model } = {}
local loading: { [string]: boolean } = {}
local lastErrors: { [string]: string } = {}

local function decode(folder: Instance, name: string): buffer
	local count = (folder:WaitForChild(name .. "Count") :: IntValue).Value
	local chunks: { string } = {}
	for i = 0, count - 1 do
		table.insert(chunks, (folder:WaitForChild(name .. "_" .. tostring(i)) :: StringValue).Value)
	end
	return EncodingService:DecompressBuffer(
		EncodingService:Base64Decode(buffer.fromstring(table.concat(chunks))),
		Enum.CompressionAlgorithm.Zstd
	)
end

local function bake(object: EditableMesh | EditableImage): Content
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(object))
	assert(result == Enum.CreateContentResult.Success, "No se pudo convertir el recurso de la galería")
	return content
end

local function build(id: string): Model
	local folder: Instance
	if id == "JJK_Vessel" then
		folder = ReplicatedStorage.Assets.Characters.JJK_Vessel.JJK_VesselMeshData
	elseif id == "BC_AntiMagic" then
		folder = ReplicatedStorage.Assets.Characters.BC_AntiMagic.BC_AntiMagicMeshData
	elseif id == "BC_AntiMagic_AlterForm" then
		folder = ReplicatedStorage.Assets.Skins.BC_AntiMagic_AlterForm.BC_AntiMagic_AlterFormMeshData
	elseif id == "BC_DarkCaptain" then
		folder = ReplicatedStorage.Assets.Characters.BC_DarkCaptain.BC_DarkCaptainMeshData
	elseif id == "OP_StrawHat" then
		folder = ReplicatedStorage.Assets.Characters.OP_StrawHat.OP_StrawHatMeshData
	elseif id == "BC_WindSpirit" then
		folder = ReplicatedStorage.Assets.Characters.BC_WindSpirit.BC_WindSpiritMeshData
	elseif id == "Bc_WindSpirit_AlternateForm" then
		local skins = ReplicatedStorage.Assets.Skins
		local skinFolder = skins:FindFirstChild("Bc_WindSpirit_AlternateForm")
		if not skinFolder then
			for _, child in ipairs(skins:GetChildren()) do
				if string.lower(child.Name) == "bc_windspirit_alternateform" then
					skinFolder = child
					break
				end
			end
		end
		assert(skinFolder, "Falta la carpeta Bc_WindSpirit_AlternateForm en Assets.Skins")
		local meshData = skinFolder:FindFirstChild("Bc_WindSpirit_AlternateFormMeshData")
		if not meshData then
			for _, child in ipairs(skinFolder:GetChildren()) do
				if child:IsA("Folder") and string.sub(child.Name, -8) == "MeshData" then
					meshData = child
					break
				end
			end
		end
		assert(meshData, "Falta Bc_WindSpirit_AlternateFormMeshData en Assets.Skins")
		folder = meshData
	elseif id == "NAR_FoxNinja" then
		folder = ReplicatedStorage.Assets.Characters.NAR_FoxNinja.NAR_FoxyNinjaMeshData
	else
		folder = ReplicatedStorage:WaitForChild("GalleryModels"):WaitForChild(id)
	end
	local model = Instance.new("Model")
	model.Name = id
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(1024, 1024) })
	assert(image, "No se pudo crear la textura")
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(1024, 1024), decode(folder, "Atlas"))
	local texture = bake(image)
	image:Destroy()
	local count = (folder:WaitForChild("MeshCount") :: IntValue).Value
	local parts: {BasePart} = {}
	local origin = CFrame.new(config.Center + Vector3.new(0, 2.12, -5))
	for batch = 0, count - 1 do
		local data = decode(folder, "Mesh" .. tostring(batch))
		local nv, ni = buffer.readu32(data, 0), buffer.readu32(data, 4)
		local points: { Vector3 } = {}
		local low = Vector3.new(math.huge, math.huge, math.huge)
		local high = -low
		for i = 0, nv - 1 do
			local offset = 8 + i * 20
			local p = Vector3.new(buffer.readf32(data, offset), buffer.readf32(data, offset+4), buffer.readf32(data, offset+8))
			points[i+1] = p
			low = low:Min(p)
			high = high:Max(p)
		end
		local center = (low + high) / 2
		local mesh = AssetService:CreateEditableMesh()
		assert(mesh, "No se pudo crear la malla")
		local verts, uvs = {}, {}
		for i, p in points do
			verts[i] = mesh:AddVertex(p - center)
			local offset = 8 + (i-1)*20
			uvs[i] = mesh:AddUV(Vector2.new(buffer.readf32(data, offset+12), buffer.readf32(data, offset+16)))
		end
		local start = 8 + nv*20
		for i = 0, ni - 1, 3 do
			local a = buffer.readu32(data, start+i*4)+1
			local b = buffer.readu32(data, start+(i+1)*4)+1
			local c = buffer.readu32(data, start+(i+2)*4)+1
			local face = mesh:AddFace(verts[a], verts[b], verts[c])
			mesh:SetFaceUVs(face, {uvs[a], uvs[b], uvs[c]})
			if i % 1200 == 0 then task.wait() end
		end
		local content = bake(mesh)
		mesh:Destroy()
		local part = AssetService:CreateMeshPartAsync(content)
		part.TextureContent = texture
		part.Name = "Malla" .. tostring(batch)
		part.Size = (high-low):Max(Vector3.new(.01,.01,.01))
		part.CFrame = origin * CFrame.new(center)
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Parent = model
		table.insert(parts, part)
	end
	local rig = folder:FindFirstChild("Rig")
	if rig and rig:IsA("StringValue") then
		R15Builder.Attach(model, parts, origin, rig.Value)
		local clips = folder:FindFirstChild("GalleryClips")
		if clips then
			clips:Clone().Parent = model
			model:SetAttribute("GalleryTPose", true)
			model:SetAttribute("GalleryR15", true)
		end
		model:PivotTo(origin * CFrame.Angles(0, math.pi, 0) * origin:ToObjectSpace(model:GetPivot()))
	elseif R15Builder.Supports(id) then
		model:Destroy()
		local result = R15Builder.Create(id)
		assert(result, "No se pudo crear el rig R15 de " .. id)
		return result
	end
	return model
end

function GalleryMeshes.GetLastError(id: string): string?
	return lastErrors[id]
end

function GalleryMeshes.Get(id: string): Model?
	while loading[id] do task.wait() end
	if cache[id] then return cache[id] end
	loading[id] = true
	local ok, result = pcall(build, id)
	loading[id] = nil
	if not ok then
		local message = tostring(result)
		lastErrors[id] = message
		if string.find(message, "EditableImage") or string.find(message, "EditableMesh") then
			warn(
				"[Galería] Error al generar "
					.. id
					.. ": activa Experience Settings > Security > Allow Mesh / Image APIs. Detalle: "
					.. message
			)
		else
			warn("[Galería] Error al generar " .. id .. ": " .. message)
		end
		return nil
	end
	lastErrors[id] = nil
	cache[id] = result :: Model
	return cache[id]
end

return GalleryMeshes
