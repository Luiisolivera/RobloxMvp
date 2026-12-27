--!strict
-- Servicio de progresión: maneja la subida de nivel por piso en la run, Fragmentos permanentes,
-- sistema de Gacha, Skins, Mascotas, Cosméticos y persistencia con DataStoreService.
-- Propietario: Rol 1 (Arquitecto de Core, Red, Matchmaking y Progresión).

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Characters = require(Shared:WaitForChild("Definitions"):WaitForChild("Characters"))
local Skins = require(Shared:WaitForChild("Definitions"):WaitForChild("Skins"))
local Pets = require(Shared:WaitForChild("Definitions"):WaitForChild("Pets"))

local ProgressionService = {}

local PROFILE_STORE_NAME = "SalvandoDimensiones_Profiles_v1"
local GACHA_PULL_COST_FRAGMENTS = 100
ProgressionService.GACHA_COST = GACHA_PULL_COST_FRAGMENTS

local DEFAULT_UNLOCKED_HEROES: { [string]: boolean } = {
	JJK_Limitless = true,
	NAR_FoxNinja = true,
	BC_AntiMagic = true,
	JJK_Vessel = true,
	BC_WindSpirit = true,
}

local profiles: { [number]: Types.PermanentPlayerProfile } = {}

local function createDefaultProfile(): Types.PermanentPlayerProfile
	return {
		Fragments = 0,
		BestRound = 0,
		UnlockedCharacters = table.clone(DEFAULT_UNLOCKED_HEROES),
		EquippedCharacterId = "JJK_Limitless",
		UnlockedSkins = {},
		EquippedSkins = {},
		UnlockedPets = {},
		EquippedPetId = nil,
		UnlockedCosmetics = {},
	}
end

local function sanitizeProfile(raw: any): Types.PermanentPlayerProfile
	local defaultProfile = createDefaultProfile()
	if type(raw) ~= "table" then
		return defaultProfile
	end
	for key, val in pairs(defaultProfile :: any) do
		if raw[key] == nil then
			raw[key] = val
		end
	end
	if type(raw.UnlockedCharacters) ~= "table" then
		raw.UnlockedCharacters = table.clone(DEFAULT_UNLOCKED_HEROES)
	else
		for heroId in pairs(DEFAULT_UNLOCKED_HEROES) do
			raw.UnlockedCharacters[heroId] = true
		end
	end
	if type(raw.UnlockedSkins) ~= "table" then
		raw.UnlockedSkins = {}
	end
	if type(raw.EquippedSkins) ~= "table" then
		raw.EquippedSkins = {}
	end
	if type(raw.UnlockedPets) ~= "table" then
		raw.UnlockedPets = {}
	end
	if type(raw.UnlockedCosmetics) ~= "table" then
		raw.UnlockedCosmetics = {}
	end
	return raw :: Types.PermanentPlayerProfile
end

-- Carga el perfil permanente del jugador (si Studio no tiene API Services habilitado cae limpiamente a memoria)
function ProgressionService.LoadProfile(player: Player): Types.PermanentPlayerProfile
	local ok, result = pcall(function()
		local store = DataStoreService:GetDataStore(PROFILE_STORE_NAME)
		return store:GetAsync("Player_" .. tostring(player.UserId))
	end)

	local profile: Types.PermanentPlayerProfile
	if ok and type(result) == "table" then
		profile = sanitizeProfile(result)
	else
		profile = createDefaultProfile()
	end

	profiles[player.UserId] = profile
	return profile
end

-- Guarda el perfil permanente en DataStoreService al salir o tras compras importantes
function ProgressionService.SaveProfile(player: Player)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end

	pcall(function()
		local store = DataStoreService:GetDataStore(PROFILE_STORE_NAME)
		store:SetAsync("Player_" .. tostring(player.UserId), profile)
	end)
end

function ProgressionService.SaveAllProfiles()
	for userId, profile in pairs(profiles) do
		pcall(function()
			local store = DataStoreService:GetDataStore(PROFILE_STORE_NAME)
			store:SetAsync("Player_" .. tostring(userId), profile)
		end)
	end
end

function ProgressionService.GetProfile(player: Player): Types.PermanentPlayerProfile
	local existing = profiles[player.UserId]
	if existing then
		return existing
	end
	return ProgressionService.LoadProfile(player)
end

function ProgressionService.AddFragments(player: Player, amount: number): number
	local profile = ProgressionService.GetProfile(player)
	if amount ~= 0 then
		profile.Fragments = math.max(0, math.floor(profile.Fragments + amount + 0.5))
	end
	return profile.Fragments
end

function ProgressionService.UpdateBestRound(player: Player, roundNum: number)
	local profile = ProgressionService.GetProfile(player)
	if roundNum > profile.BestRound then
		profile.BestRound = roundNum
	end
end

function ProgressionService.SetEquippedCharacter(player: Player, characterId: string)
	local profile = ProgressionService.GetProfile(player)
	if Characters[characterId] then
		profile.EquippedCharacterId = characterId
	end
end

-- Verifica si una skin está disponible para equipar (default, costo 0 o desbloqueada con Fragmentos)
function ProgressionService.IsSkinUnlocked(player: Player, skinId: string): boolean
	if skinId == "" then
		return true
	end
	local skinDef = Skins.GetById(skinId)
	if not skinDef then
		return false
	end
	if skinDef.IsDefault == true or (skinDef.FragmentCost or 0) <= 0 then
		return true
	end
	local profile = ProgressionService.GetProfile(player)
	return profile.UnlockedSkins[skinId] == true
end

function ProgressionService.BuySkin(player: Player, skinId: string): (boolean, string)
	local skinDef = Skins.GetById(skinId)
	if not skinDef then
		return false, "La skin seleccionada no existe."
	end
	local profile = ProgressionService.GetProfile(player)
	if ProgressionService.IsSkinUnlocked(player, skinId) then
		profile.EquippedSkins[skinDef.CharacterId] = skinDef.Id
		return true, "Ya posees esta skin. Equipada."
	end
	local cost = skinDef.FragmentCost or 0
	if profile.Fragments < cost then
		return false, string.format("Necesitas %d Fragmentos para comprar %s.", cost, skinDef.Name)
	end
	profile.Fragments -= cost
	profile.UnlockedSkins[skinDef.Id] = true
	profile.EquippedSkins[skinDef.CharacterId] = skinDef.Id
	ProgressionService.SaveProfile(player)
	return true, string.format("Skin comprada y equipada: %s.", skinDef.Name)
end

function ProgressionService.EquipSkin(player: Player, characterId: string, skinId: string): (boolean, string)
	local profile = ProgressionService.GetProfile(player)
	if skinId == "" then
		profile.EquippedSkins[characterId] = nil
		return true, "Skin restaurada al aspecto base."
	end
	local skinDef = Skins.GetById(skinId)
	if not skinDef or skinDef.CharacterId ~= characterId then
		return false, "Skin inválida para este personaje."
	end
	if not ProgressionService.IsSkinUnlocked(player, skinId) then
		return false, "Primero desbloquea esta skin en la Tienda del Lobby."
	end
	profile.EquippedSkins[characterId] = skinDef.Id
	return true, "Skin equipada: " .. skinDef.Name
end

function ProgressionService.BuyPet(player: Player, petId: string): (boolean, string)
	local petDef = Pets.GetById(petId)
	if not petDef then
		return false, "La mascota seleccionada no existe."
	end
	local profile = ProgressionService.GetProfile(player)
	if profile.UnlockedPets[petId] == true then
		profile.EquippedPetId = petId
		return true, "Mascota equipada: " .. petDef.Name
	end
	if profile.Fragments < petDef.FragmentCost then
		return false, string.format("Necesitas %d Fragmentos para %s.", petDef.FragmentCost, petDef.Name)
	end
	profile.Fragments -= petDef.FragmentCost
	profile.UnlockedPets[petId] = true
	profile.EquippedPetId = petId
	ProgressionService.SaveProfile(player)
	return true, string.format("¡Mascota adquirida y equipada: %s!", petDef.Name)
end

function ProgressionService.EquipPet(player: Player, petId: string?): (boolean, string)
	local profile = ProgressionService.GetProfile(player)
	if not petId or petId == "" then
		profile.EquippedPetId = nil
		return true, "Mascota desequipada."
	end
	local petDef = Pets.GetById(petId)
	if not petDef then
		return false, "Mascota no encontrada."
	end
	if profile.UnlockedPets[petId] ~= true then
		return false, "Primero compra esta mascota con Fragmentos."
	end
	profile.EquippedPetId = petId
	return true, "Mascota equipada: " .. petDef.Name
end

function ProgressionService.GetPublicSnapshot(player: Player): Types.PublicProfileSnapshot
	local profile = ProgressionService.GetProfile(player)
	return {
		Fragments = profile.Fragments,
		BestRound = profile.BestRound,
		GachaCost = GACHA_PULL_COST_FRAGMENTS,
		UnlockedCharacters = table.clone(profile.UnlockedCharacters),
		UnlockedSkins = table.clone(profile.UnlockedSkins),
		EquippedSkins = table.clone(profile.EquippedSkins),
		UnlockedPets = table.clone(profile.UnlockedPets),
		EquippedPetId = profile.EquippedPetId,
	}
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
		local refund = math.floor(GACHA_PULL_COST_FRAGMENTS * 0.35)
		profile.Fragments += refund
		ProgressionService.SaveProfile(player)
		local cDef = Characters[rolledId]
		return true, string.format("Duplicado: %s (+%d Frag. reembolsados).", if cDef then cDef.Name else rolledId, refund), rolledId
	end

	ProgressionService.SaveProfile(player)
	local cDef = Characters[rolledId]
	return true, string.format("¡Nuevo personaje desbloqueado: %s!", if cDef then cDef.Name else rolledId), rolledId
end

function ProgressionService.UnloadProfile(player: Player)
	ProgressionService.SaveProfile(player)
	profiles[player.UserId] = nil
end

return ProgressionService
