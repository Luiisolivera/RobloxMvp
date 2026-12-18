--!strict
-- Cargador automático del catálogo de personajes jugables.
-- Cualquier ModuleScript dentro de esta carpeta (o subcarpetas) que no empiece con "_"
-- se registra automáticamente en la tabla Characters por su campo Id.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Characters: { [string]: Types.CharacterDef } = {}

local function scanContainer(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if string.sub(child.Name, 1, 1) == "_" then
			continue
		end

		if child:IsA("ModuleScript") then
			local def = (require :: any)(child) :: Types.CharacterDef
			if typeof(def) == "table" and typeof(def.Id) == "string" and def.Id ~= "" then
				Characters[def.Id] = def
			else
				warn("[Characters] Módulo inválido o sin Id: " .. child:GetFullName())
			end
		elseif child:IsA("Folder") then
			scanContainer(child)
		end
	end
end

scanContainer(script)

return Characters
