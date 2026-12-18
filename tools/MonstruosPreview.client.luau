--!strict
-- Efectos del arquero en la escena de prueba.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VFX = require(ReplicatedStorage:WaitForChild("DemonVFX"))
local effects = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("AbilityEffect") :: RemoteEvent
effects.OnClientEvent:Connect(function(kind, data)
	if kind == "DemonArrow" then
		VFX.SpawnArrow(data)
	elseif kind == "DemonArrowStop" then
		VFX.StopArrow(data.ProjectileId)
	end
end)
