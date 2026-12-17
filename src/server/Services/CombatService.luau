--!strict
-- Servicio autoritativo de combate: gestiona el kit por personaje (Pasiva, Skill1, Skill2, Ultimate)
-- y mecánicas activas de ítems anime (como el Dash del Equipo de Maniobras 3D de SNK).
-- Propietario sugerido: Rol 2 (Diseñador de Combate, Personajes e Ítems Anime).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Characters = require(Shared:WaitForChild("Definitions"):WaitForChild("Characters"))
local Items = require(Shared:WaitForChild("Definitions"):WaitForChild("Items"))

local CombatService = {}

-- Tabla de enfriamientos por jugador y por ID de habilidad o ítem
local cooldownsByUser: { [number]: { [string]: number } } = {}

local function canTriggerCooldown(userId: number, actionId: string, cooldownSeconds: number): boolean
	local userTable = cooldownsByUser[userId]
	if not userTable then
		userTable = {}
		cooldownsByUser[userId] = userTable
	end

	local now = os.clock()
	local lastTime = userTable[actionId] or 0
	if now - lastTime < cooldownSeconds * 0.92 then
		return false
	end

	userTable[actionId] = now
	return true
end

-- Calcula el daño escalado según el nivel actual del personaje en el piso y sus multiplicadores de ítems
function CombatService.ComputeAbilityDamage(
	characterId: string,
	slot: Types.AbilitySlot,
	level: number,
	damageMult: number
): number
	local charDef = Characters[characterId]
	if not charDef then
		return 25
	end

	local ability: Types.AbilityDef = if slot == "Skill1"
		then charDef.Skill1
		elseif slot == "Skill2" then charDef.Skill2
		elseif slot == "Ultimate" then charDef.Ultimate
		else charDef.Passive

	local levelBonus = math.max(0, level - 1) * charDef.AttackPerLevel
	return math.floor((ability.BaseDamage + levelBonus) * damageMult)
end

-- Ejecuta el Dash del Equipo de Maniobras 3D (u otro ítem con GrantsDash) validado en servidor
function CombatService.TryExecuteItemDash(player: Player, equippedItems: { string }, flatDirection: Vector3): boolean
	if flatDirection.Magnitude < 0.01 then
		return false
	end

	local dashItem: Types.AnimeItemDef? = nil
	for _, itemId in ipairs(equippedItems) do
		local def = Items[itemId]
		if def and def.StatModifiers and def.StatModifiers.GrantsDash then
			dashItem = def
			break
		end
	end

	if not dashItem then
		return false
	end

	local cd = dashItem.Cooldown or 3.0
	if not canTriggerCooldown(player.UserId, "ItemDash_" .. dashItem.Id, cd) then
		return false
	end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end

	local distance = (dashItem.StatModifiers and dashItem.StatModifiers.DashDistance) or 20
	local unitDir = Vector3.new(flatDirection.X, 0, flatDirection.Z).Unit
	root.AssemblyLinearVelocity = unitDir * (distance * 3.2) + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
	return true
end

function CombatService.CleanupPlayer(userId: number)
	cooldownsByUser[userId] = nil
end

return CombatService
