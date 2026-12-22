--!strict
-- Servicio de Salas Públicas/Privadas y Matchmaking para equipos de hasta 4 jugadores.
-- Propietario sugerido: Rol 1 (Arquitecto de Core, Red, Matchmaking y Progresión).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local PartyService = {}

local MAX_PARTY_SIZE = 4
local activeParties: { [string]: Types.PartyInfo } = {}
local playerToPartyId: { [number]: string } = {}

local function generateInviteCode(): string
	local chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	local code = ""
	for _ = 1, 5 do
		local idx = math.random(1, #chars)
		code ..= string.sub(chars, idx, idx)
	end
	return code
end

-- Crea una nueva sala (pública o privada con código) para hasta 4 jugadores
function PartyService.CreateParty(leader: Player, visibility: Types.PartyVisibility, universe: Types.UniverseId?): Types.PartyInfo
	PartyService.LeaveParty(leader)

	local partyId = HttpService:GenerateGUID(false)
	local party: Types.PartyInfo = {
		PartyId = partyId,
		LeaderUserId = leader.UserId,
		Visibility = visibility,
		InviteCode = if visibility == "Private" then generateInviteCode() else nil,
		MaxPlayers = MAX_PARTY_SIZE,
		MemberUserIds = { leader.UserId },
		SelectedUniverse = universe,
		InRun = false,
	}

	activeParties[partyId] = party
	playerToPartyId[leader.UserId] = partyId
	return party
end

-- Empareja automáticamente a un jugador en una sala pública disponible o crea una nueva
function PartyService.QuickMatchmake(player: Player, preferredUniverse: Types.UniverseId?): Types.PartyInfo
	local currentParty = PartyService.GetPlayerParty(player)
	if currentParty and not currentParty.InRun and currentParty.Visibility == "Public" then
		return currentParty
	end

	for _, party in pairs(activeParties) do
		if not party.InRun and party.Visibility == "Public" and #party.MemberUserIds < party.MaxPlayers then
			if not preferredUniverse or not party.SelectedUniverse or party.SelectedUniverse == preferredUniverse then
				PartyService.LeaveParty(player)
				table.insert(party.MemberUserIds, player.UserId)
				playerToPartyId[player.UserId] = party.PartyId
				return party
			end
		end
	end

	return PartyService.CreateParty(player, "Public", preferredUniverse)
end

-- Une a un jugador a una sala pública por su PartyId
function PartyService.JoinPartyById(player: Player, partyId: string): (boolean, string)
	local party = activeParties[partyId]
	if not party then
		return false, "La sala ya no existe."
	end
	if party.Visibility ~= "Public" then
		return false, "Esta sala es privada; usa su código de invitación."
	end
	if party.InRun then
		return false, "La sala ya inició su incursión."
	end
	if table.find(party.MemberUserIds, player.UserId) ~= nil then
		return true, "Ya estás en esta sala."
	end
	if #party.MemberUserIds >= party.MaxPlayers then
		return false, "La sala ya tiene 4 jugadores."
	end
	PartyService.LeaveParty(player)
	table.insert(party.MemberUserIds, player.UserId)
	playerToPartyId[player.UserId] = party.PartyId
	return true, "Te uniste a la sala pública."
end

-- Une a un jugador a una sala privada mediante código de invitación
function PartyService.JoinByCode(player: Player, inviteCode: string): (boolean, string)
	local normalized = string.upper(inviteCode)
	for _, party in pairs(activeParties) do
		if party.InviteCode == normalized then
			if party.InRun then
				return false, "La sala ya inició su incursión."
			end
			if #party.MemberUserIds >= party.MaxPlayers then
				return false, "La sala ya tiene 4 jugadores."
			end
			PartyService.LeaveParty(player)
			table.insert(party.MemberUserIds, player.UserId)
			playerToPartyId[player.UserId] = party.PartyId
			return true, "Te uniste a la sala."
		end
	end
	return false, "Código de sala inválido."
end

-- Retira a un jugador de su sala actual y limpia la sala si queda vacía
function PartyService.LeaveParty(player: Player)
	local partyId = playerToPartyId[player.UserId]
	if not partyId then
		return
	end
	playerToPartyId[player.UserId] = nil

	local party = activeParties[partyId]
	if not party then
		return
	end

	local idx = table.find(party.MemberUserIds, player.UserId)
	if idx then
		table.remove(party.MemberUserIds, idx)
	end

	if #party.MemberUserIds == 0 then
		activeParties[partyId] = nil
	elseif party.LeaderUserId == player.UserId then
		party.LeaderUserId = party.MemberUserIds[1]
	end
end

function PartyService.GetPlayerParty(player: Player): Types.PartyInfo?
	local partyId = playerToPartyId[player.UserId]
	return if partyId then activeParties[partyId] else nil
end

function PartyService.GetPublicParties(): { Types.PartyInfo }
	local list: { Types.PartyInfo } = {}
	for _, party in pairs(activeParties) do
		if party.Visibility == "Public" and not party.InRun then
			table.insert(list, party)
		end
	end
	return list
end

function PartyService.SetPartyInRun(partyId: string, inRun: boolean)
	local party = activeParties[partyId]
	if party then
		party.InRun = inRun
	end
end

function PartyService.GetPartyMembers(partyId: string): { Player }
	local party = activeParties[partyId]
	if not party then
		return {}
	end
	local members: { Player } = {}
	for _, userId in ipairs(party.MemberUserIds) do
		local p = Players:GetPlayerByUserId(userId)
		if p then
			table.insert(members, p)
		end
	end
	return members
end

function PartyService.SerializeParty(party: Types.PartyInfo): Types.PartySnapshot
	local members: { Types.PartyMemberInfo } = {}
	for _, userId in ipairs(party.MemberUserIds) do
		local p = Players:GetPlayerByUserId(userId)
		table.insert(members, {
			UserId = userId,
			Name = if p then p.DisplayName else ("Jugador " .. tostring(userId)),
			IsLeader = userId == party.LeaderUserId,
		})
	end
	return {
		PartyId = party.PartyId,
		LeaderUserId = party.LeaderUserId,
		Visibility = party.Visibility,
		InviteCode = party.InviteCode,
		MaxPlayers = party.MaxPlayers,
		SelectedUniverse = party.SelectedUniverse,
		InRun = party.InRun,
		Members = members,
	}
end

function PartyService.GetPublicPartySnapshots(): { Types.PartySnapshot }
	local snapshots: { Types.PartySnapshot } = {}
	for _, party in ipairs(PartyService.GetPublicParties()) do
		table.insert(snapshots, PartyService.SerializeParty(party))
	end
	return snapshots
end

return PartyService
