--!strict
-- Los clientes necesitan los datos visuales para representar al jefe.
local storage = game:GetService("ServerStorage")
local source = storage:FindFirstChild("SukunaPreviewAuto") or storage:FindFirstChild("SukunaPreview")
if source then
	local copy = source:Clone()
	copy:SetAttribute("AutoStart", source.Name == "SukunaPreviewAuto")
	copy.Name = "SukunaPreview"
	copy.Parent = game:GetService("ReplicatedStorage")
end
