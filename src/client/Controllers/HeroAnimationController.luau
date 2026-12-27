--!strict
-- Controlador modular de animaciones de héroes en cliente:
-- detecta automáticamente el héroe equipado por cada jugador, monta su animador propio
-- (arma articulada por Motor6D + poses sobre PreSimulation) y enruta eventos de habilidades.
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type HeroAnimatorRig = {
	Step: (self: HeroAnimatorRig, dt: number) -> (),
	OnEffect: (self: HeroAnimatorRig, kind: string, data: { [string]: any }) -> (),
	Destroy: (self: HeroAnimatorRig) -> (),
}

export type HeroAnimatorModule = {
	Mount: (character: Model, player: Player) -> HeroAnimatorRig?,
}

local HeroAnimationController = {}

local HeroesFolder = script.Parent:WaitForChild("Animations"):WaitForChild("Heroes")
local FoxMotion = require(HeroesFolder:WaitForChild("NAR_FoxNinja"))
local HERO_ANIMATORS: { [string]: HeroAnimatorModule } = {
	BC_AntiMagic = require(HeroesFolder:WaitForChild("BC_AntiMagic")) :: HeroAnimatorModule,
	BC_WindSpirit = require(HeroesFolder:WaitForChild("BC_WindSpirit")) :: HeroAnimatorModule,
}

type TrackedPlayer = {
	Player: Player,
	Character: Model?,
	HeroId: string?,
	Rig: HeroAnimatorRig?,
	PlayerConns: { RBXScriptConnection },
	CharConns: { RBXScriptConnection },
}

local trackedPlayers: { [Player]: TrackedPlayer } = {}
local started = false

local function extractHeroId(character: Model): string?
	local explicit = character:GetAttribute("HeroId")
	if typeof(explicit) == "string" and explicit ~= "" then
		return explicit
	end

	local customKey = character:GetAttribute("CustomCharacterId")
	if typeof(customKey) == "string" and customKey ~= "" then
		return (string.split(customKey, ":")[1])
	end

	local appliedKey = character:GetAttribute("AppliedAppearanceId")
	if typeof(appliedKey) == "string" and appliedKey ~= "" then
		return (string.split(appliedKey, ":")[1])
	end

	return nil
end

local function destroyRig(entry: TrackedPlayer)
	if entry.Rig then
		entry.Rig:Destroy()
		entry.Rig = nil
	end
	if entry.Character and entry.Character.Parent then
		entry.Character:SetAttribute("CustomHeroAnimator", nil)
	end
	entry.HeroId = nil
end

local function unmountCharacter(entry: TrackedPlayer)
	for _, conn in ipairs(entry.CharConns) do
		conn:Disconnect()
	end
	table.clear(entry.CharConns)
	destroyRig(entry)
end

local function refreshCharacterAnimator(entry: TrackedPlayer, character: Model)
	if entry.Character ~= character or not character.Parent then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if humanoid.Health <= 0 then
		destroyRig(entry)
		return
	end

	local heroId = extractHeroId(character)
	if heroId == entry.HeroId and entry.Rig ~= nil then
		return
	end

	if entry.Rig then
		entry.Rig:Destroy()
		entry.Rig = nil
	end
	character:SetAttribute("CustomHeroAnimator", nil)
	entry.HeroId = heroId

	if not heroId then
		return
	end

	local animatorModule = HERO_ANIMATORS[heroId]
	if not animatorModule then
		return
	end

	local rig = animatorModule.Mount(character, entry.Player)
	if rig then
		entry.Rig = rig
		character:SetAttribute("CustomHeroAnimator", true)
	end
end

local function attachCharacter(entry: TrackedPlayer, character: Model)
	unmountCharacter(entry)
	entry.Character = character

	local function onAttrChanged()
		refreshCharacterAnimator(entry, character)
	end

	table.insert(entry.CharConns, character:GetAttributeChangedSignal("HeroId"):Connect(onAttrChanged))
	table.insert(entry.CharConns, character:GetAttributeChangedSignal("CustomCharacterId"):Connect(onAttrChanged))
	table.insert(entry.CharConns, character:GetAttributeChangedSignal("AppliedAppearanceId"):Connect(onAttrChanged))
	table.insert(entry.CharConns, character.AncestryChanged:Connect(function()
		if entry.Character == character and character.Parent then
			refreshCharacterAnimator(entry, character)
		end
	end))
	table.insert(entry.CharConns, character.Destroying:Connect(function()
		if entry.Character == character then
			unmountCharacter(entry)
			entry.Character = nil
		end
	end))

	local function bindHumanoid(hum: Humanoid)
		table.insert(entry.CharConns, hum.Died:Connect(function()
			if entry.Character == character then
				unmountCharacter(entry)
			end
		end))
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		bindHumanoid(humanoid)
	end

	table.insert(entry.CharConns, character.ChildAdded:Connect(function(child: Instance)
		if entry.Character ~= character then
			return
		end
		if child:IsA("Humanoid") then
			bindHumanoid(child)
			refreshCharacterAnimator(entry, character)
		elseif entry.Rig == nil and (child.Name == "HumanoidRootPart" or child.Name == "RightHand" or child.Name == "Right Arm") then
			refreshCharacterAnimator(entry, character)
		end
	end))

	refreshCharacterAnimator(entry, character)
	task.defer(function()
		if entry.Character == character then
			refreshCharacterAnimator(entry, character)
		end
	end)
end

local function trackPlayer(player: Player)
	if trackedPlayers[player] then
		return
	end

	local entry: TrackedPlayer = {
		Player = player,
		Character = nil,
		HeroId = nil,
		Rig = nil,
		PlayerConns = {},
		CharConns = {},
	}
	trackedPlayers[player] = entry

	table.insert(entry.PlayerConns, player.CharacterAdded:Connect(function(character: Model)
		attachCharacter(entry, character)
	end))
	table.insert(entry.PlayerConns, player.CharacterRemoving:Connect(function(character: Model)
		if entry.Character == character then
			unmountCharacter(entry)
			entry.Character = nil
		end
	end))

	if player.Character then
		attachCharacter(entry, player.Character)
	end
end

local function untrackPlayer(player: Player)
	local entry = trackedPlayers[player]
	if not entry then
		return
	end
	unmountCharacter(entry)
	entry.Character = nil
	for _, conn in ipairs(entry.PlayerConns) do
		conn:Disconnect()
	end
	table.clear(entry.PlayerConns)
	trackedPlayers[player] = nil
end

function HeroAnimationController.Start()
	if started then
		return
	end
	started = true

	for _, player in ipairs(Players:GetPlayers()) do
		trackPlayer(player)
	end
	Players.PlayerAdded:Connect(trackPlayer)
	Players.PlayerRemoving:Connect(untrackPlayer)

	-- PreSimulation corre justo después de evaluar el Animator de Roblox y antes de la física
	RunService.PreSimulation:Connect(function(dt: number)
		for _, entry in pairs(trackedPlayers) do
			if entry.Rig then
				entry.Rig:Step(dt)
			end
		end
	end)
end

-- Enruta eventos de habilidades replicados por el servidor hacia el animador del héroe correspondiente
function HeroAnimationController.HandleEffect(kind: string, data: { [string]: any })
	local userId = data.CasterUserId
	if typeof(userId) ~= "number" then
		return
	end
	local caster = Players:GetPlayerByUserId(userId)
	if not caster then
		return
	end
	local entry = trackedPlayers[caster]
	-- Solo se sustituyen las poses durante la habilidad. Se conserva el ataque básico.
	if data.AbilityId == "Rasengan" then
		FoxMotion.HandleEffect(caster, kind, data)
		return
	end
	if entry and entry.Rig then
		entry.Rig:OnEffect(kind, data)
	end
end

return HeroAnimationController
