--!strict
-- Cargador automático de skins por personaje.
-- Cualquier ModuleScript dentro de esta carpeta o sus subcarpetas (que no inicie con "_")
-- se registra por su Id y se agrupa automáticamente por CharacterId.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Skins = {}
Skins.ById = {} :: { [string]: Types.SkinDef }
Skins.ByCharacter = {} :: { [string]: { Types.SkinDef } }
Skins.DefaultByCharacter = {} :: { [string]: Types.SkinDef }

local function scanContainer(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if string.sub(child.Name, 1, 1) == "_" then
			continue
		end

		if child:IsA("ModuleScript") then
			local def = (require :: any)(child) :: Types.SkinDef
			if
				typeof(def) == "table"
				and typeof(def.Id) == "string"
				and def.Id ~= ""
				and typeof(def.CharacterId) == "string"
				and def.CharacterId ~= ""
			then
				Skins.ById[def.Id] = def
				if def.IsDefault == true then
					Skins.DefaultByCharacter[def.CharacterId] = def
				else
					local list = Skins.ByCharacter[def.CharacterId]
					if not list then
						list = {}
						Skins.ByCharacter[def.CharacterId] = list
					end
					table.insert(list, def)
				end
			else
				warn("[Skins] Módulo inválido o sin Id/CharacterId: " .. child:GetFullName())
			end
		elseif child:IsA("Folder") then
			scanContainer(child)
		end
	end
end

scanContainer(script)

for _, list in pairs(Skins.ByCharacter) do
	table.sort(list, function(a: Types.SkinDef, b: Types.SkinDef): boolean
		return a.Name < b.Name
	end)
end

-- Obtiene una skin por su Id (devuelve nil si es vacío o no existe)
function Skins.GetById(skinId: string?): Types.SkinDef?
	if not skinId or skinId == "" then
		return nil
	end
	return Skins.ById[skinId]
end

-- Devuelve todas las skins alternativas registradas para un personaje concreto (excluye Default)
function Skins.GetForCharacter(characterId: string): { Types.SkinDef }
	return Skins.ByCharacter[characterId] or {}
end

-- Devuelve la apariencia predeterminada del personaje (Default.luau) si existe
function Skins.GetDefaultForCharacter(characterId: string): Types.SkinDef?
	return Skins.DefaultByCharacter[characterId]
end

return Skins
