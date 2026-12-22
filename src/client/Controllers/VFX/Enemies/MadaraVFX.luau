--!strict
-- Texturas locales de la galería. El efecto es visual y no aplica daño.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local TweenService = game:GetService("TweenService")
local MadaraVFX = {}

local function mask(source: Instance, id: string): EditableImage
	local count = (source:FindFirstChild(id .. "Count") :: IntValue).Value
	local parts: {string} = {}
	for i = 0, count - 1 do
		table.insert(parts, (source:FindFirstChild(id .. "_" .. i) :: StringValue).Value)
	end
	local data = EncodingService:Base64Decode(buffer.fromstring(table.concat(parts)))
	local pixels = EncodingService:DecompressBuffer(data, Enum.CompressionAlgorithm.Zstd)
	local size = Vector2.new(192, 192)
	local image = assert(AssetService:CreateEditableImage({Size = size}))
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	return image
end

function MadaraVFX.Attach(anchor: BasePart, center: Vector3, source: Instance): () -> ()
	local resources: {Instance} = {}
	local model = anchor.Parent
	local scale = if model then (model:GetAttribute("GalleryVisualScale") :: number?) or 1 else 1
	local sourceCenter = if model then (model:GetAttribute("GallerySourceCenter") :: Vector3?) else nil
	local targetCenter = if model then (model:GetAttribute("GalleryTargetCenter") :: Vector3?) else nil
	local closed = false
	local function cleanup()
		if closed then return end
		closed = true
		for i = #resources, 1, -1 do resources[i]:Destroy() end
		table.clear(resources)
	end
	local ok, reason = pcall(function()
		local images: {[string]: EditableImage} = {}
		for _, id in {"Aura", "Cristales", "Aparicion"} do
			local image = mask(source, id)
			images[id] = image
			table.insert(resources, image)
		end
		local function layer(id: string, pos: Vector3, size: number, rate: number, life: number, speed: number, color: Color3, glow: number): ParticleEmitter
			local position = center + pos
			if sourceCenter and targetCenter then
				position = targetCenter + (position - sourceCenter) * scale
			end
			size *= scale
			local at = Instance.new("Attachment")
			table.insert(resources, at)
			at.Name = "Madara_" .. id
			at.Position = anchor.CFrame:PointToObjectSpace(position)
			at.Parent = anchor
			local p = Instance.new("ParticleEmitter")
			p.Name = id
			p.Parent = at
			p.Enabled = false
			p.Texture = if id == "Aura" then "rbxasset://textures/particles/fire_main.dds" else "rbxasset://textures/particles/sparkles_main.dds"
			p.Color = ColorSequence.new(color)
			p.LightEmission = glow
			p.LightInfluence = 0
			p.Rate = rate
			p.Speed = NumberRange.new(speed * 0.8, speed)
			p.Lifetime = NumberRange.new(life)
			p.Size = NumberSequence.new(size * 0.75, size)
			p.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0.12),
				NumberSequenceKeypoint.new(0.68, 0.16), NumberSequenceKeypoint.new(1, 1),
			})
			p.Enabled = rate > 0 and id ~= "Cristales"
			if images[id] then
				local panel = Instance.new("BillboardGui")
				panel.Name = id
				panel.LightInfluence = 0
				panel.MaxDistance = 80
				panel.Size = UDim2.fromScale(size, if id == "Aura" then size*1.65 else size)
				panel.Parent = at
				local sprite = Instance.new("ImageLabel")
				sprite.BackgroundTransparency = 1
				sprite.Size = UDim2.fromScale(1,1)
				sprite.ImageContent = Content.fromObject(images[id])
				sprite.ImageColor3 = color
				sprite.Parent = panel
				if id == "Aparicion" then
					TweenService:Create(panel,TweenInfo.new(0.48),{Size = UDim2.fromScale(16*scale,16*scale)}):Play()
					TweenService:Create(sprite,TweenInfo.new(0.48),{ImageTransparency = 1}):Play()
				else
					local cycle = TweenInfo.new(life*0.55,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true)
					local amount = if id == "Aura" then 2.1 else 0.58
					sprite.ImageTransparency = if id == "Aura" then 0.32 else 0
					sprite.Rotation = -9
					TweenService:Create(sprite,cycle,{Rotation = 12}):Play()
					TweenService:Create(panel,cycle,{StudsOffsetWorldSpace = Vector3.new(0,amount,0)}):Play()
				end
			end
			return p
		end
		local red = Color3.fromRGB(255, 12, 44)
		local flash = layer("Aparicion", Vector3.new(0, 5.8, -2.2), 1, 0, 0.42, 0, red, 0.8)
		flash.Size = NumberSequence.new(scale, 15*scale)
		flash:SetAttribute("EmitCount", 1)
		flash:Emit(1)
		for _, s in {-1, 1} do
			local edge = Vector3.new(3.55*s, 3.6, -2.15)
			layer("Aura", edge, 5.1, 2, 1.4, 2.4, Color3.fromRGB(67, 0, 22), 0)
			local flame = layer("Aura", edge + Vector3.new(0, 0.4, 0.25), 4.4, 3, 1.2, 2.8, red, 0.65)
			flame.Rotation = NumberRange.new(-10, 10)
			local embers = layer("Particulas", Vector3.new(s*3, 1.1, 0), 0.47, 8, 1.75, 5.9, Color3.fromRGB(255, 55, 61), 0.92)
			embers.SpreadAngle = Vector2.new(21, 19)
			embers:SetAttribute("EmitCount", 8)
			embers:Emit(8)
			for j = 1, 3 do
				local shard = layer("Cristales", Vector3.new(s*(4.5 + (j%2)*0.6), j*2.9-1, -0.6), 1.5, 0.55, 2.9, 0.48, Color3.new(1,1,1), 0)
				shard.Rotation = NumberRange.new(-15, 15)
				shard.RotSpeed = NumberRange.new(-9, 9)
			end
		end
	end)
	if not ok then
		cleanup()
		warn("[Madara] Efectos opcionales no disponibles", reason)
	end
	return cleanup
end

return MadaraVFX
