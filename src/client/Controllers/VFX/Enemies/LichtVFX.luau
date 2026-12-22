--!strict
-- Aura orgánica de fuego dorado en movimiento para Licht (Jefe Final).
-- Misma arquitectura de sprites EditableImage + BillboardGui + ParticleEmitter que MadaraVFX.
-- Solo visual y opcional; no aplica daño ni modifica la malla base del personaje.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local TweenService = game:GetService("TweenService")

local LichtVFX = {}

local function mask(source: Instance, id: string): EditableImage?
	local countObj = source:FindFirstChild(id .. "Count")
	if not (countObj and countObj:IsA("IntValue")) then
		return nil
	end
	local parts: { string } = {}
	for i = 0, countObj.Value - 1 do
		local chunk = source:FindFirstChild(id .. "_" .. tostring(i))
		if not (chunk and chunk:IsA("StringValue")) then
			return nil
		end
		table.insert(parts, chunk.Value)
	end
	local data = EncodingService:Base64Decode(buffer.fromstring(table.concat(parts)))
	local pixels = EncodingService:DecompressBuffer(data, Enum.CompressionAlgorithm.Zstd)
	local size = Vector2.new(192, 192)
	local image = assert(AssetService:CreateEditableImage({ Size = size }))
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	return image
end

local function addCurvedBeam(
	anchor: BasePart,
	p0: Vector3,
	p1: Vector3,
	curve0: number,
	curve1: number,
	width: number,
	speed: number,
	resources: { Instance }
)
	local a0 = Instance.new("Attachment")
	a0.Position = p0
	a0.Parent = anchor
	table.insert(resources, a0)

	local a1 = Instance.new("Attachment")
	a1.Position = p1
	a1.Parent = anchor
	table.insert(resources, a1)

	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.CurveSize0 = curve0
	beam.CurveSize1 = curve1
	beam.Segments = 26
	beam.FaceCamera = true
	beam.LightEmission = 1.0
	beam.LightInfluence = 0.0
	beam.Texture = "rbxasset://textures/particles/fire_main.dds"
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 2.6
	beam.TextureSpeed = speed
	beam.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(224, 114, 10)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 206, 48)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 246, 186)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(224, 114, 10)),
	})
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.18, 0.24),
		NumberSequenceKeypoint.new(0.5, 0.08),
		NumberSequenceKeypoint.new(0.82, 0.24),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	beam.Width0 = width * 0.30
	beam.Width1 = width * 0.14
	beam.Parent = anchor
	table.insert(resources, beam)
end

function LichtVFX.Attach(anchor: BasePart, center: Vector3, source: Instance): () -> ()
	local resources: { Instance } = {}
	local model = anchor.Parent
	local scale = if model then (model:GetAttribute("GalleryVisualScale") :: number?) or 1 else 1
	local sourceCenter = if model then (model:GetAttribute("GallerySourceCenter") :: Vector3?) else nil
	local targetCenter = if model then (model:GetAttribute("GalleryTargetCenter") :: Vector3?) else nil
	local closed = false

	local function cleanup()
		if closed then
			return
		end
		closed = true
		for i = #resources, 1, -1 do
			if resources[i].Parent then
				resources[i]:Destroy()
			end
		end
		table.clear(resources)
	end

	local ok, reason = pcall(function()
		local images: { [string]: EditableImage } = {}
		for _, id in { "Aura", "Arcos", "Cristales", "Particulas", "Aparicion" } do
			local img = mask(source, id)
			if img then
				images[id] = img
				table.insert(resources, img)
			end
		end

		local function toLocal(pos: Vector3): Vector3
			local position = center + pos
			if sourceCenter and targetCenter then
				position = targetCenter + (position - sourceCenter) * scale
			end
			return anchor.CFrame:PointToObjectSpace(position)
		end

		local function layer(
			id: string,
			pos: Vector3,
			size: number,
			rate: number,
			life: number,
			speed: number,
			color: Color3,
			glow: number,
			heightMult: number?,
			flipX: boolean?
		): ParticleEmitter
			local scaled = size * scale
			local at = Instance.new("Attachment")
			table.insert(resources, at)
			at.Name = "Licht_" .. id
			at.Position = toLocal(pos)
			at.Parent = anchor

			local p = Instance.new("ParticleEmitter")
			p.Name = id
			p.Parent = at
			p.Enabled = false
			p.Texture = if (id == "Aura" or id == "Arcos")
				then "rbxasset://textures/particles/fire_main.dds"
				else "rbxasset://textures/particles/sparkles_main.dds"
			p.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, color),
				ColorSequenceKeypoint.new(0.65, Color3.fromRGB(255, 224, 92)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(218, 110, 10)),
			})
			p.LightEmission = glow
			p.LightInfluence = 0
			p.Rate = rate
			p.Speed = NumberRange.new(speed * 0.78, speed * 1.12)
			p.Lifetime = NumberRange.new(life)
			p.SpreadAngle = Vector2.new(14, 12)
			p.Acceleration = Vector3.new(0, 2.2 * scale, 0)
			p.Size = NumberSequence.new(scaled * 0.65, scaled)
			p.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.20, 0.14),
				NumberSequenceKeypoint.new(0.68, 0.22),
				NumberSequenceKeypoint.new(1, 1),
			})
			p.Enabled = rate > 0 and id ~= "Cristales"

			if images[id] then
				local panel = Instance.new("BillboardGui")
				panel.Name = id
				panel.LightInfluence = 0
				panel.MaxDistance = 95
				panel.Size = UDim2.fromScale(scaled, scaled * (heightMult or 1))
				panel.Parent = at

				local sprite = Instance.new("ImageLabel")
				sprite.BackgroundTransparency = 1
				sprite.Size = UDim2.fromScale(1, 1)
				sprite.ImageContent = Content.fromObject(images[id])
				sprite.ImageColor3 = color
				if flipX then
					sprite.ImageRectOffset = Vector2.new(192, 0)
					sprite.ImageRectSize = Vector2.new(-192, 192)
				end
				sprite.Parent = panel

				if id == "Aparicion" then
					TweenService:Create(panel, TweenInfo.new(0.52), { Size = UDim2.fromScale(18 * scale, 18 * scale) }):Play()
					TweenService:Create(sprite, TweenInfo.new(0.52), { ImageTransparency = 1 }):Play()
				else
					local cycle = TweenInfo.new(life * 0.58, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
					local amount = if id == "Aura" then 2.1 * scale elseif id == "Arcos" then 0.65 * scale else 0.62 * scale
					sprite.ImageTransparency = if id == "Aura" then 0.28 elseif id == "Arcos" then 0.12 else 0
					sprite.Rotation = if id == "Arcos" then -4 else -8
					TweenService:Create(sprite, cycle, { Rotation = if id == "Arcos" then 5 else 11 }):Play()
					TweenService:Create(panel, cycle, { StudsOffsetWorldSpace = Vector3.new(0, amount, 0) }):Play()
				end
			end
			return p
		end

		-- Paleta dorada de Licht (ámbar exterior -> oro intenso -> núcleo luminoso)
		local deepAmber = Color3.fromRGB(224, 112, 8)
		local richGold = Color3.fromRGB(255, 206, 48)
		local brightGold = Color3.fromRGB(255, 238, 146)

		-- Luz dorada cálida detrás del torso para no quemar el rostro
		local lightAt = Instance.new("Attachment")
		lightAt.Name = "Licht_GoldLight"
		lightAt.Position = toLocal(Vector3.new(0, 6.2, -2.4))
		lightAt.Parent = anchor
		table.insert(resources, lightAt)

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 208, 88)
		light.Brightness = 2.8
		light.Range = 30 * scale
		light.Shadows = false
		light.Parent = lightAt

		-- Anillo divino de aparición (detrás de Licht en -Z)
		local flash = layer("Aparicion", Vector3.new(0, 6.2, -2.5), 1.2, 0, 0.48, 0, brightGold, 0.9, 1.0, false)
		flash.Size = NumberSequence.new(scale, 16 * scale)
		flash:SetAttribute("EmitCount", 1)
		flash:Emit(1)

		-- Llamas orgánicas, arcos de energía curvos, cristales flotantes y chispas
		for _, s in { -1, 1 } do
			local flip = s > 0
			-- Llama exterior ámbar ondulante (detrás de los hombros/capa)
			layer("Aura", Vector3.new(3.8 * s, 3.8, -2.35), 5.4, 3, 1.45, 2.5, deepAmber, 0.25, 1.65, flip)
			-- Llama interior dorada brillante subiendo más rápido
			local flame = layer("Aura", Vector3.new(3.2 * s, 4.3, -2.05), 4.6, 5, 1.15, 3.2, richGold, 0.85, 1.62, not flip)
			flame.Rotation = NumberRange.new(-10, 10)

			-- Arco curvo flamígero dorado (sprite orgánico estilo Licht)
			layer("Arcos", Vector3.new(4.2 * s, 6.4, -2.25), 7.2, 0, 1.75, 0, richGold, 0.90, 1.45, flip)

			-- Arco curvo de energía viva (Beam con textura de fuego fluyendo hacia arriba)
			addCurvedBeam(
				anchor,
				toLocal(Vector3.new(s * 2.8, 0.8, -1.8)),
				toLocal(Vector3.new(s * 1.4, 12.6, -2.2)),
				s * 6.4 * scale,
				s * 5.2 * scale,
				2.4 * scale,
				1.45,
				resources
			)

			-- Chispas doradas ascendentes
			local embers = layer("Particulas", Vector3.new(s * 3.6, 1.2, -0.5), 0.52, 10, 1.75, 5.8, brightGold, 0.95, 1.15, false)
			embers.SpreadAngle = Vector2.new(21, 18)
			embers:SetAttribute("EmitCount", 8)
			embers:Emit(8)

			-- Cristales dorados romboidales flotando a ambos costados
			for j = 1, 3 do
				local shard = layer(
					"Cristales",
					Vector3.new(s * (5.0 + (j % 2) * 0.8), j * 3.2 - 0.6, -0.9),
					1.55,
					0,
					2.8 + j * 0.25,
					0,
					Color3.new(1, 1, 1),
					0.15,
					1.42,
					false
				)
				shard.Rotation = NumberRange.new(-14, 14)
			end
		end
	end)

	if not ok then
		cleanup()
		warn("[Licht] Efectos opcionales no disponibles", reason)
	end
	return cleanup
end

return LichtVFX
