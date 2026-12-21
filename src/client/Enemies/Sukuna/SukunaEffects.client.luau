--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local client = script.Parent.Parent.Parent
local effects = require(client:WaitForChild("Controllers"):WaitForChild("VFX"):WaitForChild("Enemies"):WaitForChild("SukunaVFX"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("AbilityEffect") :: RemoteEvent
remote.OnClientEvent:Connect(function(name: string, data: any)
	if name ~= "SukunaDomainTell" and name ~= "SukunaDomainBurst" then return end
	if typeof(data) ~= "table" or typeof(data.Position) ~= "Vector3" or typeof(data.Radius) ~= "number" then return end
	effects.Play(data.Position, data.Radius, name == "SukunaDomainBurst")
end)
