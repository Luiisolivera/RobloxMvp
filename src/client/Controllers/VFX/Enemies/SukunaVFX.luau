--!strict
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local SukunaVFX = {}
local violet = Color3.fromRGB(172, 48, 255)

-- Aura baja de combate. Las tres capas se eliminan con el torso local.
function SukunaVFX.AttachAura(torso: BasePart, center: Vector3)
	for _, side in {-1, 1} do
		local anchor = Instance.new("Attachment")
		anchor.Name = "SukunaAuraLocal"
		anchor.Position = Vector3.new(side * 2.75, 0.45, 0.35) - center
		anchor.Parent = torso

		local flame = Instance.new("ParticleEmitter")
		flame.Name = "LlamaVioleta"
		flame.Texture = "rbxasset://textures/particles/fire_main.dds"
		flame.LockedToPart = true
		flame.LightInfluence = 0
		flame.LightEmission = 0.54
		flame.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(242, 188, 255)),
			ColorSequenceKeypoint.new(0.38, violet),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(67, 14, 139)),
		})
		flame.Rate = 10
		flame.Lifetime = NumberRange.new(0.55, 0.95)
		flame.Speed = NumberRange.new(1.6, 3.2)
		flame.SpreadAngle = Vector2.new(26, 20)
		flame.Acceleration = Vector3.new(side * 1.8, 1.4, 0)
		flame.Rotation = NumberRange.new(-14, 14)
		flame.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.45),
			NumberSequenceKeypoint.new(0.3, 2.6),
			NumberSequenceKeypoint.new(1, 0.15),
		})
		flame.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.18, 0.12),
			NumberSequenceKeypoint.new(1, 1),
		})
		flame.Parent = anchor

		local shadow = flame:Clone()
		shadow.Name = "Tinta"
		shadow.Color = ColorSequence.new(Color3.fromRGB(17, 4, 32))
		shadow.LightEmission = 0
		shadow.ZOffset = -0.3
		shadow.Speed = NumberRange.new(1, 2)
		shadow.Rate = 6
		shadow.Parent = anchor

		local sparks = flame:Clone()
		sparks.Name = "Ascuas"
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Speed = NumberRange.new(3, 5)
		sparks.Size = NumberSequence.new(0.36, 0)
		sparks.LightEmission = 0.86
		sparks.Rate = 5
		sparks.Parent = anchor
	end
end

function SukunaVFX.Play(position: Vector3, radius: number, burst: boolean)
	local folder = Instance.new("Folder")
	folder.Name = "SukunaDomainLocal"
	folder.Parent = workspace
	local hit = workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -30, 0))
	local center = if hit then hit.Position + Vector3.new(0, 0.15, 0) else position - Vector3.new(0, 3, 0)
	local duration = if burst then 0.45 else 1.2
	for i = 0, 47 do
		local a = i * math.pi * 2 / 48
		local b = (i + 0.86) * math.pi * 2 / 48
		local p = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		local q = center + Vector3.new(math.cos(b) * radius, 0, math.sin(b) * radius)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = violet
		part.Size = Vector3.new(0.14, 0.09, (q - p).Magnitude)
		part.CFrame = CFrame.lookAt((p + q) / 2, q)
		part.Parent = folder
		TweenService:Create(part, TweenInfo.new(duration), {
			Transparency = if burst then 1 else 0.35,
			Color = Color3.fromRGB(235, 176, 255),
		}):Play()
	end
	Debris:AddItem(folder, duration + 0.1)
end

return SukunaVFX
