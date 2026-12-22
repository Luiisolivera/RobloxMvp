--!strict
-- Solo el cliente anterior necesita conectar la vista de inspección por separado.
if not script:GetAttribute("LegacyLobby") then return end
local config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
if not config.Gallery.Enabled then return end
local inspection = require(script.Parent:WaitForChild("GalleryInspection"))
inspection.Start()
local run = game:GetService("RunService")
-- Se registra al abrir el visor, después de la cámara cenital del lobby.
local update: RBXScriptConnection? = nil
run.Heartbeat:Connect(function()
	if inspection.IsActive() and not update then
		update = run.PreRender:Connect(function()
			inspection.Update()
		end)
	elseif not inspection.IsActive() and update then
		update:Disconnect()
		update = nil
	end
end)
