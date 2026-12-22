--!strict
-- El lobby anterior conserva JJKMap entre sesiones. DemoMap ya crea su galería en MapBuilder.
local config = require(game:GetService("ReplicatedStorage").Shared.Config)
if not config.Gallery.Enabled or not script:GetAttribute("LegacyLobby") then return end

local gallery = require(script.Parent.Gallery)
local function mount(map: Instance)
	if map.Name ~= "JJKMap" or not map:IsA("Folder") then return end
	local lobby = map:WaitForChild("Lobby", 20)
	if lobby and map.Parent == workspace and not map:FindFirstChild("Gallery") then
		gallery.Build(lobby, Vector3.zero, map)
	end
end
workspace.ChildAdded:Connect(mount)
local existing = workspace:FindFirstChild("JJKMap")
if existing then mount(existing) end
