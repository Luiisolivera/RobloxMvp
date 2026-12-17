--!strict
-- Servicio de progresión: maneja la subida de nivel por piso en la run, Fragmentos permanentes,
-- sistema de Gacha, Skins, Mascotas, Cosméticos y persistencia con DataStoreService.
-- Propietario sugerido: Rol 1 (Arquitecto de Core, Red, Matchmaking y Progresión).

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Characters = require(Shared:WaitForChild("Definitions"):WaitForChild("Characters"))

local ProgressionService = {}

local PROFILE_STORE_NAME = "SalvandoDimensiones_Profiles_v1"
local GACHA_PULL_COST_FRAGMENTS = 100

local profiles: { [number]: Types.PermanentPlayerProfile } = {}

local function createDefaultProfile(): Types.PermanentPlayerProfile
	return {
		Fragments = 0,
		BestRound = 0,
		UnlockedCharacters = {
			JJK_Vessel = true,
			DB_SaiyanWarrior = true,
			BC_AntiMagic = true,
		},
		EquippedCharacterId = "JJK_Vessel",
		UnlockedSkins = {},
		EquippedSkins = {},
		UnlockedPets = {},
		EquippedPetId = nil,
		UnlockedCosmetics = {},
	}
end

-- Carga el perfil permanente del jugador (usa memoria en Studio si API Services está desactivado)
function ProgressionService.LoadProfile(player: Player): Types.PermanentPlayerProfile
	local defaultProfile = createDefaultProfile()
	if RunService:IsStudio() then
		profiles[player.UserId] = defaultProfile
		return defaultProfile
	end

	local ok, result = pcall(function()
		local store = DataStoreService:GetDataStore(PROFILE_STORE_NAME)
		return store:GetAsync("Player_" .. tostring(player.UserId))
	end)

	if ok and type(result) == "table" then
		for key, val in pairs(defaultProfile :: any) do
			if result[key] == nil then
				result[key] = val
			end
		end
		profiles[player.UserId] = result :: Types.PermanentPlayerProfile
	else
		profiles[player.UserId] = defaultProfile
	end

	return profiles[player.UserId]
end

-- Guarda el perfil permanente en DataStoreService al salir o tras compras importantes
function ProgressionService.SaveProfile(player: Player)
	local profile = profiles[player.UserId]
	if not profile or RunService:IsStudio() then
		return
	end

	pcall(function()
		local store = DataStoreService:GetDataStore(PROFILE_STORE_NAME)
		store:SetAsync("Player_" .. tostring(player.UserId), profile)
	end)
end

function ProgressionService.GetProfile(player: Player): Types.PermanentPlayerProfile
	local existing = profiles[player.UserId]
	if existing then
		return existing
	end
	return ProgressionService.LoadProfile(player)
end

-- Calcula el nivel del personaje en la run según el piso/ronda alcanzado (1 a 10)
function ProgressionService.GetCharacterLevelForRound(roundNum: number): number
	return math.clamp(roundNum, 1, 10)
end

-- Realiza una tirada de Gacha con Fragmentos permanentes para desbloquear personajes
function ProgressionService.RollCharacterGacha(player: Player): (boolean, string, string?)
	local profile = ProgressionService.GetProfile(player)
	if profile.Fragments < GACHA_PULL_COST_FRAGMENTS then
		return false, "Fragmentos insuficientes para el Gacha.", nil
	end

	profile.Fragments -= GACHA_PULL_COST_FRAGMENTS

	local pool: { string } = {}
	for charId in pairs(Characters) do
		table.insert(pool, charId)
	end

	local rolledId = pool[math.random(1, #pool)]
	local alreadyOwned = profile.UnlockedCharacters[rolledId] == true
	profile.UnlockedCharacters[rolledId] = true

	if alreadyOwned then
		-- Reembolso parcial por duplicado para suavizar la economía
		profile.Fragments += math.floor(GACHA_PULL_COST_FRAGMENTS * 0.35)
		return true, "Personaje duplicado (reembolso parcial de Fragmentos).", rolledId
	end

	return true, "¡Nuevo personaje desbloqueado!", rolledId
end

function ProgressionService.UnloadProfile(player: Player)
	ProgressionService.SaveProfile(player)
	profiles[player.UserId] = nil
end

return ProgressionService
