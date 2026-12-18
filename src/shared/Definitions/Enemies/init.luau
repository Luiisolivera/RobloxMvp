--!strict
-- Cargador automático de arquetipos de enemigos, minijefes, jefes y NPCs.
-- Escanea recursivamente todas las subcarpetas (Common, MiniBosses, Bosses, etc.)
-- e ignora archivos o carpetas cuyo nombre comience con "_".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Enemies: { [string]: Types.EnemyArchetypeDef } = {}

local function scanContainer(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if string.sub(child.Name, 1, 1) == "_" then
			continue
		end

		if child:IsA("ModuleScript") then
			local def = (require :: any)(child) :: Types.EnemyArchetypeDef
			if typeof(def) == "table" and typeof(def.Id) == "string" and def.Id ~= "" then
				Enemies[def.Id] = def
			else
				warn("[Enemies] Módulo inválido o sin Id: " .. child:GetFullName())
			end
		elseif child:IsA("Folder") then
			scanContainer(child)
		end
	end
end

scanContainer(script)

return Enemies
