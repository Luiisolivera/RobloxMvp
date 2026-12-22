--!strict
-- Avisos y daño del dominio de Sukuna bajo autoridad del servidor.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("SukunaConfig"))

local SukunaService = {}

function SukunaService.Start(model: Model, isInRun: (Player) -> boolean)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then return end
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("AbilityEffect") :: RemoteEvent
	task.spawn(function()
		task.wait(4)
		while model.Parent and humanoid.Health > 0 do
			local stunnedUntil = (model:GetAttribute("StunnedUntil") :: number?) or 0
			if os.clock() < stunnedUntil then
				task.wait(0.2)
				continue
			end
			local radius = if humanoid.Health < humanoid.MaxHealth * 0.5 then Config.EnragedRadius else Config.DomainRadius
			local center = root.Position
			remote:FireAllClients("SukunaDomainTell", { Position = center, Radius = radius, Duration = Config.DomainTell })
			task.wait(Config.DomainTell)
			if not model.Parent or humanoid.Health <= 0 then break end
			if os.clock() >= ((model:GetAttribute("StunnedUntil") :: number?) or 0) then
				for _, player in Players:GetPlayers() do
					local character = player.Character
					local target = character and character:FindFirstChild("HumanoidRootPart")
					local health = character and character:FindFirstChildOfClass("Humanoid")
					if isInRun(player) and target and target:IsA("BasePart") and health and health.Health > 0 then
						local delta = target.Position - center
						if Vector2.new(delta.X, delta.Z).Magnitude <= radius and math.abs(delta.Y) < 12 then
							health:TakeDamage(Config.DomainDamage)
						end
					end
				end
				remote:FireAllClients("SukunaDomainBurst", { Position = center, Radius = radius })
			end
			task.wait(Config.DomainCooldown)
		end
	end)
end

return SukunaService
