--!strict
-- Controlador modular de interfaz de usuario responsiva (PC + Celulares + Consola, textos en español).
-- Construido siguiendo las directrices de la skill `roblox-ui`:
--   - ScreenGui con `ScreenInsets = CoreUISafeInsets`, `ZIndexBehavior = Sibling`, `ResetOnSpawn = false` y parent al final.
--   - Diseño adaptativo en tiempo real (`UserInputService.PreferredInput` + `Camera.ViewportSize`):
--       * En PC: Dock inferior compacto estilo Dota 2 con `UIListLayout` flex, tooltips al pasar el cursor y más visión central.
--       * En Celular (Touch / pantallas pequeñas): Esquina inferior izquierda 100% libre para el joystick táctil,
--         estado compacto arriba a la izquierda y botonera táctil ergonómica (>= 48x48 px) abajo a la derecha con auto-ataque,
--         botón de Dash, subida de rango '+' grande e inspector '?' de habilidades.
--   - Minimapa táctico 2.5D integrado arriba a la derecha + botón rápido de modo de Visión/Zoom.
--   - Tienda Entre Salas y Modal de Victoria/Derrota con `Scale` + `UISizeConstraint` + `ScrollingFrame` horizontal.
--   - `StyleSheet` con tokens de diseño (`StyleRule`, `StyleDerive`, `StyleLink`) y `GuiButton.Activated`.
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio) en coordinación con Rol 2.

local ContentProvider = game:GetService("ContentProvider")
local localPlayer = game:GetService("Players").LocalPlayer
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Config = require(Shared:WaitForChild("Config"))
local AbilityMath = require(Shared:WaitForChild("AbilityMath"))
local Characters = require(Shared:WaitForChild("Definitions"):WaitForChild("Characters"))
local Skins = require(Shared:WaitForChild("Definitions"):WaitForChild("Skins"))
local Items = require(Shared:WaitForChild("Definitions"):WaitForChild("Items"))
local Augments = require(Shared:WaitForChild("Definitions"):WaitForChild("Augments"))
local Universes = require(Shared:WaitForChild("Definitions"):WaitForChild("Universes"))
local RoguelikeConfig = require(Shared:WaitForChild("Configs"):WaitForChild("RoguelikeConfig"))

local MinimapController = require(script.Parent:WaitForChild("MinimapController"))
local UIFolder = script.Parent:WaitForChild("UI")
local PartyModal = require(UIFolder:WaitForChild("PartyModal"))
local LobbyStoreModal = require(UIFolder:WaitForChild("LobbyStoreModal"))

local UIController = {}

UIController.Theme = {
	PanelBackground = Color3.fromRGB(18, 18, 30),
	CardBackground = Color3.fromRGB(32, 32, 52),
	CardHover = Color3.fromRGB(44, 44, 72),
	CardLocked = Color3.fromRGB(22, 22, 34),
	AccentPrimary = Color3.fromRGB(130, 75, 255),
	AccentBlue = Color3.fromRGB(55, 165, 255),
	AccentRed = Color3.fromRGB(235, 60, 85),
	AccentPurple = Color3.fromRGB(175, 70, 255),
	AccentCyan = Color3.fromRGB(65, 215, 235),
	UpgradeGold = Color3.fromRGB(255, 200, 55),
	GoldText = Color3.fromRGB(255, 215, 75),
	FragmentText = Color3.fromRGB(115, 225, 255),
	HealthFill = Color3.fromRGB(70, 220, 120),
	ManaFill = Color3.fromRGB(55, 155, 255),
	XpFill = Color3.fromRGB(245, 195, 70),
	DangerFill = Color3.fromRGB(235, 55, 75),
}

export type CastIntentSlot = Types.CastSlot | "ItemDash"

export type UICallbacks = {
	OnCastClicked: (slot: CastIntentSlot) -> (),
	OnRankUpClicked: (slot: Types.UpgradableSlot) -> (),
	OnBuyItem: (itemId: string) -> (),
	OnRerollShop: (() -> ())?,
	OnNextRound: () -> (),
	OnLeavePreview: () -> (),
	OnSelectCharacter: (characterId: string) -> (),
	OnSelectSkin: ((skinId: string) -> ())?,
	OnSelectUniverse: ((universeId: string) -> ())?,
	OnConfirmRiftEntry: ((universeId: string, characterId: string, skinId: string, arcId: string?, difficultyId: string?) -> ())?,
	OnSwitchArcStage: ((stageId: string, goToBoss: boolean) -> ())?,
	OnCycleVision: (() -> string)?,
	OnToggleSprint: () -> boolean,
	OnPartyAction: ((action: string, arg1: string?) -> ())?,
	OnLobbyStoreAction: ((action: string, arg1: string?, arg2: string?) -> ())?,
	OnToggleAudio: (() -> boolean)?,
}

type SkillWidgetRefs = {
	SlotKey: string,
	UpgradeSlot: Types.UpgradableSlot?,
	CastSlot: CastIntentSlot?,
	Card: Frame,
	MainBtn: TextButton,
	KeyLabel: TextLabel,
	NameLabel: TextLabel,
	CostLabel: TextLabel,
	CdOverlay: Frame,
	CdText: TextLabel,
	Pips: { Frame },
	UpgradeBtn: TextButton?,
	BaseColor: Color3,
	ScaleObj: UIScale,
}

export type HUDHandle = {
	IsModalOpen: () -> boolean,
	IsHoldingMobileAttack: () -> boolean,
	OpenRiftSelector: (payload: { [string]: any }?) -> (),
	OpenMerchantShop: (offer: Types.ShopOfferState?) -> (),
	CloseMerchantShop: () -> (),
	ToggleMinimapExpanded: () -> (),
	SetVisionButtonText: (label: string) -> (),
	SetSprinting: (enabled: boolean) -> (),
	ShowBanner: (msg: string) -> (),
	StartCooldown: (slot: string, duration: number) -> (),
	ApplyServerState: (state: { [string]: any }) -> (),
	UpdateFrame: (hp: number, maxHp: number, mana: number, maxMana: number, localRoot: BasePart?) -> (),
}

local EXTRA_LIFE_ITEM_ID = "ExtraLife"

local RARITY_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(130, 200, 235),
	Rare = Color3.fromRGB(105, 160, 255),
	Epic = Color3.fromRGB(220, 115, 255),
}

local RARITY_LABELS: { [string]: string } = {
	Common = "COMÚN",
	Rare = "RARO",
	Epic = "ÉPICO",
}

-- Construye dinámicamente la lista de héroes jugables desde Definitions/Characters (cualquier héroe con KitModule)
local function buildPlayableHeroOrder(): { string }
	local list: { string } = {}
	for heroId, def in pairs(Characters) do
		if def.KitModule ~= nil then
			table.insert(list, heroId)
		end
	end
	table.sort(list, function(a: string, b: string): boolean
		local defA = Characters[a]
		local defB = Characters[b]
		local orderA = defA.SelectorOrder or 999
		local orderB = defB.SelectorOrder or 999
		if orderA ~= orderB then
			return orderA < orderB
		end
		return defA.Name < defB.Name
	end)
	return list
end

local PLAYABLE_HERO_ORDER = buildPlayableHeroOrder()
local PLAYABLE_UNIVERSE_ORDER: { Types.UniverseId } = { "BlackClover", "JJK", "Naruto" }

local function addCorner(inst: GuiObject, radius: number, scale: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0, radius)
	c.Parent = inst
	return c
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function addSizeConstraint(inst: GuiObject, minW: number, minH: number, maxW: number, maxH: number): UISizeConstraint
	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(minW, minH)
	sc.MaxSize = Vector2.new(maxW, maxH)
	sc.Parent = inst
	return sc
end

local function addPadding(inst: GuiObject, top: number, bottom: number, left: number, right: number): UIPadding
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, top)
	p.PaddingBottom = UDim.new(0, bottom)
	p.PaddingLeft = UDim.new(0, left)
	p.PaddingRight = UDim.new(0, right)
	p.Parent = inst
	return p
end

local function pulseScale(scaleObj: UIScale)
	scaleObj.Scale = 0.93
	TweenService:Create(
		scaleObj,
		TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Scale = 1.0 }
	):Play()
end

-- Registra tokens y reglas de estado con el motor StyleSheet de Roblox (`roblox-ui`)
local function attachDesignStyleSheet(screenGui: ScreenGui)
	pcall(function()
		local T = UIController.Theme
		local tokens = Instance.new("StyleSheet")
		tokens.Name = "HudTokens"
		tokens:SetAttribute("CardHover", T.CardHover)
		tokens:SetAttribute("PrimaryHover", Color3.fromRGB(155, 105, 255))
		tokens:SetAttribute("ActionGreenHover", Color3.fromRGB(75, 225, 150))

		local sheet = Instance.new("StyleSheet")
		sheet.Name = "SalvandoDimensionesStyle"

		local derive = Instance.new("StyleDerive")
		derive.StyleSheet = tokens
		derive.Parent = sheet

		local hoverCard = Instance.new("StyleRule")
		hoverCard.Selector = ".HudInteractive:Hover"
		hoverCard:SetProperty("BackgroundColor3", "$CardHover")
		hoverCard.Parent = sheet

		local hoverPrimary = Instance.new("StyleRule")
		hoverPrimary.Selector = ".PrimaryBtn:Hover"
		hoverPrimary:SetProperty("BackgroundColor3", "$PrimaryHover")
		hoverPrimary.Parent = sheet

		local hoverNext = Instance.new("StyleRule")
		hoverNext.Selector = ".NextRoundBtn:Hover"
		hoverNext:SetProperty("BackgroundColor3", "$ActionGreenHover")
		hoverNext.Parent = sheet

		local link = Instance.new("StyleLink")
		link.StyleSheet = sheet
		link.Parent = screenGui

		tokens.Parent = screenGui
		sheet.Parent = screenGui
	end)
end

local function getDisplayRank(ability: Types.AbilityDef, rank: number, hero: Types.HeroSnapshot?): Types.AbilityRankDef
	return AbilityMath.GetEffectiveRank(ability, rank, function(id: string): boolean
		return hero ~= nil and table.find(hero.Augments, id) ~= nil
	end)
end

local function formatTooltip(
	charDef: Types.CharacterDef,
	level: number,
	damageMult: number,
	cooldownMult: number,
	slotKey: string,
	rank: number,
	isTouch: boolean,
	hasDashItem: boolean,
	hero: Types.HeroSnapshot?
): (string, string)
	local stance = if hero then hero.WeaponStance else nil
	if slotKey == "ItemDash" then
		return if isTouch then "Impulso 3D [Botón DASH]" else "Impulso 3D [LeftShift]",
			if hasDashItem
				then "Equipo de Maniobras 3D activo: desplazamiento rápido en la dirección de apuntado o movimiento."
				else "Compra el Equipo de Maniobras 3D en la Tienda Entre Salas para desbloquear el Dash."
	end

	if slotKey == "BasicAttack" then
		local basic = AbilityMath.GetBasicAttack(charDef, stance)
		local dmgType = AbilityMath.GetBasicAttackDamageType(basic)
		local dmgTypeLabel = if dmgType == "Physical" then "Físico" else "Especial"
		local dmg = AbilityMath.ComputeDamage(charDef, level, basic.Damage, damageMult, dmgType)
		if charDef.Id == "JJK_Vessel" then
			local bonus = (localPlayer:GetAttribute("VesselPowerBonus") :: number?) or 0
			local passiveRank = if hero then hero.AbilityRanks.Passive or 0 else 0
			local ratio = 1
			if stance == "Possessed" and passiveRank > 0 then
				local passive = AbilityMath.GetAbility(charDef, "Passive", stance)
				ratio = AbilityMath.GetRankDef(passive, passiveRank).AttackRatio or 1
			end
			dmg = math.floor(dmg * (1 + bonus) * ratio + 0.5)
		end
		local cd = AbilityMath.ComputeBasicAttackCooldown(charDef, level, basic.Cooldown, 1, cooldownMult)
		local inputHint = if isTouch then "[Mantener ATQ]" else "[Click Izquierdo]"
		if charDef.Id == "BC_AntiMagic" then
			return string.format("%s %s [%s]", basic.Name, inputHint, dmgTypeLabel),
				string.format(
					"Cuerpo a cuerpo por defecto (tajo amplio de espada). Usa Cambio de Arma para alternar a ráfagas a distancia de menor daño.\nDaño CaC: %d  |  Enfriamiento: %.2fs  |  Alcance CaC: %d",
					dmg,
					cd,
					basic.Range
				)
		end
		return string.format("%s %s [%s]", basic.Name, inputHint, dmgTypeLabel),
			string.format(
				"Ataque básico sin coste de maná.\nDaño: %d  |  Enfriamiento: %.2fs  |  Alcance: %d",
				dmg,
				cd,
				basic.Range
			)
	end

	local upSlot = slotKey :: Types.UpgradableSlot
	local ability = AbilityMath.GetAbility(charDef, upSlot, stance)
	local maxRank = AbilityMath.GetMaxRank(ability)
	local previewRank = math.max(1, rank)
	local rd = getDisplayRank(ability, previewRank, hero)

	local header = string.format(
		"%s  (Rango %d / %d)%s",
		ability.Name,
		rank,
		maxRank,
		if rank == 0 then " — BLOQUEADA (vista previa Rango 1)" else ""
	)

	local stats: { string } = {}
	local abilityDmgType = AbilityMath.GetAbilityDamageType(ability)
	local abilityDmgTypeLabel = if abilityDmgType == "Physical" then "Físico" else "Especial"
	if rd.Damage or rd.BurstDamage or rd.AttackRatio then
		table.insert(stats, string.format("Tipo: %s", abilityDmgTypeLabel))
	end
	if rd.AttackRatio then
		local label = if rd.EchoDelay then "Por impacto" else "Daño"
		table.insert(stats, string.format("%s %.2f%% del ataque", label, rd.AttackRatio * 100))
	end
	if rd.EchoMultiplier then
		table.insert(stats, string.format("Segundo golpe +%.0f%%", (rd.EchoMultiplier - 1) * 100))
	end
	if rd.ProcChance then
		table.insert(stats, string.format("Probabilidad %.1f%%", rd.ProcChance * 100))
	end
	if rd.DefenseBoost then
		table.insert(stats, string.format("Defensa +%.1f%%", rd.DefenseBoost * 100))
	end
	if rd.ManaRegenBoost then
		table.insert(stats, string.format("Regeneración de maná +%.0f%%", rd.ManaRegenBoost * 100))
	end
	if rd.Damage then
		local scaled = AbilityMath.ComputeDamage(charDef, level, rd.Damage, damageMult, abilityDmgType)
		local label = if rd.Duration and rd.TickInterval then "DPS" else "Daño"
		table.insert(stats, string.format("%s: %d", label, scaled))
	end
	if rd.Duration then
		table.insert(stats, string.format("Duración: %.1fs", rd.Duration))
	end
	if rd.SlowPercent then
		table.insert(stats, string.format("Lentitud mov.: %d%%", math.floor(rd.SlowPercent * 100 + 0.5)))
	end
	if rd.AttackSlowPercent then
		table.insert(stats, string.format("Lentitud atq.: %d%%", math.floor(rd.AttackSlowPercent * 100 + 0.5)))
	end
	if rd.DodgeChance then
		table.insert(stats, string.format("Esquiva: %d%%", math.floor(rd.DodgeChance * 100 + 0.5)))
	end
	if rd.CloneCount then
		local basic = AbilityMath.GetBasicAttack(charDef)
		local cloneHit = math.max(
			1,
			math.floor(
				AbilityMath.ComputeDamage(
					charDef,
					level,
					basic.Damage,
					damageMult,
					AbilityMath.GetBasicAttackDamageType(basic)
				) * (rd.CloneDamageRatio or 0.2) + 0.5
			)
		)
		local cloneHp = math.max(
			10,
			math.floor(AbilityMath.GetMaxHealth(charDef, level, 0) * (rd.CloneHealthRatio or 0.1) + 0.5)
		)
		table.insert(stats, string.format("Clones: %d (%d daño/golpe, %d HP)", rd.CloneCount, cloneHit, cloneHp))
	end
	if rd.PowerBoost then
		table.insert(stats, string.format("Potencia: +%d%%", math.floor(rd.PowerBoost * 100 + 0.5)))
	end
	if rd.AttackSpeedBoost then
		table.insert(stats, string.format("Cadencia básica: +%d%%", math.floor(rd.AttackSpeedBoost * 100 + 0.5)))
	end
	if rd.WalkSpeedBonus then
		table.insert(stats, string.format("Velocidad: +%d", rd.WalkSpeedBonus))
	end
	if rd.StunDuration then
		table.insert(stats, string.format("Incapacitación: %.1fs (Común/Élite)", rd.StunDuration))
	end
	if rd.BurstCount and rd.BurstDamage then
		local burstScaled = AbilityMath.ComputeDamage(charDef, level, rd.BurstDamage, damageMult, abilityDmgType)
		table.insert(stats, string.format("Ráfaga a distancia: %dx%d daño", rd.BurstCount, burstScaled))
	end
	if rd.PullSpeed then
		table.insert(stats, string.format("Atracción: %d/s", rd.PullSpeed))
	end
	if rd.KnockbackDistance then
		table.insert(stats, string.format("Empuje: %d studs", rd.KnockbackDistance))
	end
	if rd.Radius then
		table.insert(stats, string.format("Radio: %.1f", rd.Radius))
	end
	if rd.Range then
		table.insert(stats, string.format("Alcance: %d", rd.Range))
	end
	if not AbilityMath.UsesMana(charDef) then
		table.insert(stats, "Sin coste de maná")
	elseif rd.ManaCost then
		local effMana = AbilityMath.ComputeManaCost(charDef, level, rd.ManaCost)
		table.insert(stats, string.format("Maná: %d (base %d)", effMana, rd.ManaCost))
	end
	if rd.Cooldown then
		local effCd = AbilityMath.ComputeCooldown(rd.Cooldown, cooldownMult)
		table.insert(stats, string.format("CD: %.1fs", effCd))
	end

	local nextHint = ""
	if rank < maxRank then
		local req = AbilityMath.GetRequiredLevel(ability, rank + 1)
		nextHint = string.format("\nSiguiente rango requiere Nivel %d.", req)
	end

	return header, ability.Description .. "\n" .. table.concat(stats, "  |  ") .. nextHint
end

function UIController.Mount(playerGui: PlayerGui, callbacks: UICallbacks): HUDHandle
	local T = UIController.Theme

	-- ScreenGui configurado con safe areas modernas (`roblox-ui`: CoreUISafeInsets + Sibling + parent al final)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "SalvandoDimensionesHUD"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	attachDesignStyleSheet(screenGui)

	-- Pantalla de carga temática de Naruto (ScreenGui aparte para cubrir toda la pantalla incl. topbar)
	local loadingGui = Instance.new("ScreenGui")
	loadingGui.Name = "NarutoLoadingOverlay"
	loadingGui.ResetOnSpawn = false
	loadingGui.IgnoreGuiInset = true
	loadingGui.DisplayOrder = 100
	loadingGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	loadingGui.Enabled = false

	local loadingRoot = Instance.new("Frame")
	loadingRoot.Name = "Backdrop"
	loadingRoot.Size = UDim2.fromScale(1, 1)
	loadingRoot.BackgroundColor3 = Color3.fromRGB(14, 10, 22)
	loadingRoot.BackgroundTransparency = 1
	loadingRoot.BorderSizePixel = 0
	loadingRoot.Active = true
	loadingRoot.Parent = loadingGui

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 90
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 14, 34)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(14, 10, 22)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(36, 16, 14)),
	})
	bgGrad.Parent = loadingRoot

	local topBand = Instance.new("Frame")
	topBand.Name = "TopChakraBand"
	topBand.Size = UDim2.new(1, 0, 0, 4)
	topBand.BackgroundColor3 = Color3.fromRGB(255, 140, 42)
	topBand.BackgroundTransparency = 1
	topBand.BorderSizePixel = 0
	topBand.Parent = loadingRoot

	local bottomBand = Instance.new("Frame")
	bottomBand.Name = "BottomChakraBand"
	bottomBand.AnchorPoint = Vector2.new(0, 1)
	bottomBand.Position = UDim2.fromScale(0, 1)
	bottomBand.Size = UDim2.new(1, 0, 0, 4)
	bottomBand.BackgroundColor3 = Color3.fromRGB(255, 140, 42)
	bottomBand.BackgroundTransparency = 1
	bottomBand.BorderSizePixel = 0
	bottomBand.Parent = loadingRoot

	local loadingCard = Instance.new("Frame")
	loadingCard.Name = "CenterPanel"
	loadingCard.AnchorPoint = Vector2.new(0.5, 0.5)
	loadingCard.Position = UDim2.fromScale(0.5, 0.5)
	loadingCard.Size = UDim2.new(0.84, 0, 0, 270)
	loadingCard.BackgroundColor3 = Color3.fromRGB(20, 15, 28)
	loadingCard.BackgroundTransparency = 1
	loadingCard.BorderSizePixel = 0
	loadingCard.Parent = loadingRoot
	addCorner(loadingCard, 18)
	addSizeConstraint(loadingCard, 280, 240, 620, 290)
	local loadingCardStroke = addStroke(loadingCard, Color3.fromRGB(255, 154, 54), 2, 1)

	-- Emblema giratorio estilo chakra / shuriken construido con UI nativa
	local emblemWrap = Instance.new("Frame")
	emblemWrap.Name = "ChakraEmblem"
	emblemWrap.AnchorPoint = Vector2.new(0.5, 0)
	emblemWrap.Position = UDim2.new(0.5, 0, 0, 22)
	emblemWrap.Size = UDim2.fromOffset(64, 64)
	emblemWrap.BackgroundTransparency = 1
	emblemWrap.Parent = loadingCard

	local emblemRing = Instance.new("Frame")
	emblemRing.Name = "OuterRing"
	emblemRing.AnchorPoint = Vector2.new(0.5, 0.5)
	emblemRing.Position = UDim2.fromScale(0.5, 0.5)
	emblemRing.Size = UDim2.fromOffset(58, 58)
	emblemRing.BackgroundColor3 = Color3.fromRGB(255, 138, 42)
	emblemRing.BackgroundTransparency = 1
	emblemRing.Parent = emblemWrap
	addCorner(emblemRing, 0, 0.5)
	local emblemRingStroke = addStroke(emblemRing, Color3.fromRGB(255, 168, 66), 3, 1)

	local bladeA = Instance.new("Frame")
	bladeA.AnchorPoint = Vector2.new(0.5, 0.5)
	bladeA.Position = UDim2.fromScale(0.5, 0.5)
	bladeA.Size = UDim2.fromOffset(42, 10)
	bladeA.BackgroundColor3 = Color3.fromRGB(255, 198, 86)
	bladeA.BackgroundTransparency = 1
	bladeA.BorderSizePixel = 0
	bladeA.Parent = emblemWrap
	addCorner(bladeA, 4)

	local bladeB = Instance.new("Frame")
	bladeB.AnchorPoint = Vector2.new(0.5, 0.5)
	bladeB.Position = UDim2.fromScale(0.5, 0.5)
	bladeB.Size = UDim2.fromOffset(10, 42)
	bladeB.BackgroundColor3 = Color3.fromRGB(255, 198, 86)
	bladeB.BackgroundTransparency = 1
	bladeB.BorderSizePixel = 0
	bladeB.Parent = emblemWrap
	addCorner(bladeB, 4)

	local emblemCore = Instance.new("Frame")
	emblemCore.AnchorPoint = Vector2.new(0.5, 0.5)
	emblemCore.Position = UDim2.fromScale(0.5, 0.5)
	emblemCore.Size = UDim2.fromOffset(14, 14)
	emblemCore.BackgroundColor3 = Color3.fromRGB(24, 18, 34)
	emblemCore.BackgroundTransparency = 1
	emblemCore.BorderSizePixel = 0
	emblemCore.Parent = emblemWrap
	addCorner(emblemCore, 0, 0.5)
	local emblemCoreStroke = addStroke(emblemCore, Color3.fromRGB(255, 226, 132), 2, 1)

	local loadingBadge = Instance.new("TextLabel")
	loadingBadge.Name = "ArcBadge"
	loadingBadge.AnchorPoint = Vector2.new(0.5, 0)
	loadingBadge.Position = UDim2.new(0.5, 0, 0, 96)
	loadingBadge.Size = UDim2.new(0.9, 0, 0, 20)
	loadingBadge.BackgroundTransparency = 1
	loadingBadge.Font = Enum.Font.GothamBold
	loadingBadge.TextSize = 13
	loadingBadge.TextColor3 = Color3.fromRGB(255, 178, 76)
	loadingBadge.TextTransparency = 1
	loadingBadge.Text = "ARCO NINJA  ·  SALVANDO DIMENSIONES"
	loadingBadge.Parent = loadingCard

	local loadingTitle = Instance.new("TextLabel")
	loadingTitle.Name = "DestinationTitle"
	loadingTitle.AnchorPoint = Vector2.new(0.5, 0)
	loadingTitle.Position = UDim2.new(0.5, 0, 0, 118)
	loadingTitle.Size = UDim2.new(0.92, 0, 0, 38)
	loadingTitle.BackgroundTransparency = 1
	loadingTitle.Font = Enum.Font.GothamBlack
	loadingTitle.TextSize = 24
	loadingTitle.TextScaled = true
	loadingTitle.TextColor3 = Color3.fromRGB(255, 246, 232)
	loadingTitle.TextTransparency = 1
	loadingTitle.Text = "Invocando escenario..."
	loadingTitle.Parent = loadingCard
	local loadingTitleConstraint = Instance.new("UITextSizeConstraint")
	loadingTitleConstraint.MaxTextSize = 26
	loadingTitleConstraint.MinTextSize = 16
	loadingTitleConstraint.Parent = loadingTitle

	local loadingSubtitle = Instance.new("TextLabel")
	loadingSubtitle.Name = "Subtitle"
	loadingSubtitle.AnchorPoint = Vector2.new(0.5, 0)
	loadingSubtitle.Position = UDim2.new(0.5, 0, 0, 160)
	loadingSubtitle.Size = UDim2.new(0.88, 0, 0, 22)
	loadingSubtitle.BackgroundTransparency = 1
	loadingSubtitle.Font = Enum.Font.GothamMedium
	loadingSubtitle.TextSize = 14
	loadingSubtitle.TextColor3 = Color3.fromRGB(205, 198, 224)
	loadingSubtitle.TextTransparency = 1
	loadingSubtitle.Text = "Concentrando chakra y cargando terreno..."
	loadingSubtitle.Parent = loadingCard

	local barTrack = Instance.new("Frame")
	barTrack.Name = "ChakraBarTrack"
	barTrack.AnchorPoint = Vector2.new(0.5, 0)
	barTrack.Position = UDim2.new(0.5, 0, 0, 194)
	barTrack.Size = UDim2.new(0.76, 0, 0, 10)
	barTrack.BackgroundColor3 = Color3.fromRGB(40, 32, 54)
	barTrack.BackgroundTransparency = 1
	barTrack.BorderSizePixel = 0
	barTrack.ClipsDescendants = true
	barTrack.Parent = loadingCard
	addCorner(barTrack, 5)

	local barSweep = Instance.new("Frame")
	barSweep.Name = "ChakraBarSweep"
	barSweep.Size = UDim2.new(0.38, 0, 1, 0)
	barSweep.Position = UDim2.fromScale(-0.38, 0)
	barSweep.BackgroundColor3 = Color3.fromRGB(255, 148, 46)
	barSweep.BackgroundTransparency = 1
	barSweep.BorderSizePixel = 0
	barSweep.Parent = barTrack
	addCorner(barSweep, 5)
	local barGrad = Instance.new("UIGradient")
	barGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(232, 68, 42)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 196, 68)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 128, 38)),
	})
	barGrad.Parent = barSweep

	local NARUTO_TIPS = {
		"Consejo ninja: Los portales permanecen sellados hasta derrotar al guardián.",
		"Sellos de invocación alineados — esperando terreno y colisiones del mapa.",
		"Consejo ninja: Alterna tus habilidades y el dash para mantener el ritmo del combate.",
		"Concentrando chakra... invocando escenario y sellos dimensionales.",
	}

	local loadingTip = Instance.new("TextLabel")
	loadingTip.Name = "Tip"
	loadingTip.AnchorPoint = Vector2.new(0.5, 0)
	loadingTip.Position = UDim2.new(0.5, 0, 0, 218)
	loadingTip.Size = UDim2.new(0.88, 0, 0, 34)
	loadingTip.BackgroundTransparency = 1
	loadingTip.Font = Enum.Font.Gotham
	loadingTip.TextSize = 12
	loadingTip.TextWrapped = true
	loadingTip.TextColor3 = Color3.fromRGB(182, 174, 198)
	loadingTip.TextTransparency = 1
	loadingTip.Text = NARUTO_TIPS[1]
	loadingTip.Parent = loadingCard

	local loadingActive = false
	local loadingToken = 0
	local loadingTipIdx = 1

	local function setLoadingOverlayState(active: boolean, title: string?, subtitle: string?)
		loadingToken += 1
		local myToken = loadingToken
		loadingActive = active

		local info = TweenInfo.new(if active then 0.18 else 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		if active then
			loadingTitle.Text = if title and title ~= "" then title else "Invocando escenario..."
			loadingSubtitle.Text = if subtitle and subtitle ~= "" then subtitle else "Concentrando chakra y cargando terreno..."
			loadingTipIdx = (loadingTipIdx % #NARUTO_TIPS) + 1
			loadingTip.Text = NARUTO_TIPS[loadingTipIdx]
			loadingGui.Enabled = true
		end

		local tBg = if active then 0 else 1
		local tCard = if active then 0.14 else 1
		local tSolid = if active then 0 else 1

		if not active then
			task.spawn(function()
				-- Esperar a que terminen de descargarse texturas, skybox e iluminación antes de desvanecer
				local deadline = os.clock() + 2.5
				while ContentProvider.RequestQueueSize > 0 and os.clock() < deadline do
					if loadingToken ~= myToken or loadingActive then
						return
					end
					task.wait(0.08)
				end
				task.wait(0.35)
				if loadingToken ~= myToken or loadingActive then
					return
				end
				local fadeOut = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				TweenService:Create(loadingRoot, fadeOut, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(topBand, fadeOut, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(bottomBand, fadeOut, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(loadingCard, fadeOut, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(loadingCardStroke, fadeOut, { Transparency = 1 }):Play()
				TweenService:Create(emblemRing, fadeOut, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(emblemRingStroke, fadeOut, { Transparency = 1 }):Play()
				TweenService:Create(bladeA, fadeOut, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(bladeB, fadeOut, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(emblemCore, fadeOut, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(emblemCoreStroke, fadeOut, { Transparency = 1 }):Play()
				TweenService:Create(loadingBadge, fadeOut, { TextTransparency = 1 }):Play()
				TweenService:Create(loadingTitle, fadeOut, { TextTransparency = 1 }):Play()
				TweenService:Create(loadingSubtitle, fadeOut, { TextTransparency = 1 }):Play()
				TweenService:Create(barTrack, fadeOut, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(barSweep, fadeOut, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(loadingTip, fadeOut, { TextTransparency = 1 }):Play()
				task.delay(0.48, function()
					if loadingToken == myToken and not loadingActive then
						loadingGui.Enabled = false
					end
				end)
			end)
			return
		end

		TweenService:Create(loadingRoot, info, { BackgroundTransparency = tBg }):Play()
		TweenService:Create(topBand, info, { BackgroundTransparency = tSolid }):Play()
		TweenService:Create(bottomBand, info, { BackgroundTransparency = tSolid }):Play()
		TweenService:Create(loadingCard, info, { BackgroundTransparency = tCard }):Play()
		TweenService:Create(loadingCardStroke, info, { Transparency = if active then 0.25 else 1 }):Play()
		TweenService:Create(emblemRing, info, { BackgroundTransparency = if active then 0.85 else 1 }):Play()
		TweenService:Create(emblemRingStroke, info, { Transparency = tSolid }):Play()
		TweenService:Create(bladeA, info, { BackgroundTransparency = tSolid }):Play()
		TweenService:Create(bladeB, info, { BackgroundTransparency = tSolid }):Play()
		TweenService:Create(emblemCore, info, { BackgroundTransparency = tSolid }):Play()
		TweenService:Create(emblemCoreStroke, info, { Transparency = tSolid }):Play()
		TweenService:Create(loadingBadge, info, { TextTransparency = tSolid }):Play()
		TweenService:Create(loadingTitle, info, { TextTransparency = tSolid }):Play()
		TweenService:Create(loadingSubtitle, info, { TextTransparency = tSolid }):Play()
		TweenService:Create(barTrack, info, { BackgroundTransparency = if active then 0.2 else 1 }):Play()
		TweenService:Create(barSweep, info, { BackgroundTransparency = tSolid }):Play()
		TweenService:Create(loadingTip, info, { TextTransparency = tSolid }):Play()
	end

	-- Contenedor interior con margen uniforme para que nada toque los bordes seguros
	local safeRoot = Instance.new("Frame")
	safeRoot.Name = "SafeViewportRoot"
	safeRoot.Size = UDim2.fromScale(1, 1)
	safeRoot.BackgroundTransparency = 1
	safeRoot.Parent = screenGui
	addPadding(safeRoot, 6, 6, 8, 8)

	local leavePreviewBtn = Instance.new("TextButton")
	leavePreviewBtn.Name = "LeaveDungeonPreview"
	leavePreviewBtn.AnchorPoint = Vector2.new(0.5, 0)
	leavePreviewBtn.Position = UDim2.fromScale(0.5, 0.24)
	leavePreviewBtn.Size = UDim2.new(0.72, 0, 0, 46)
	leavePreviewBtn.BackgroundColor3 = T.CardBackground
	leavePreviewBtn.TextColor3 = Color3.new(1, 1, 1)
	leavePreviewBtn.Font = Enum.Font.GothamBold
	leavePreviewBtn.TextSize = 16
	leavePreviewBtn.Text = "Volver al lobby"
	leavePreviewBtn.Visible = false
	leavePreviewBtn.Selectable = true
	leavePreviewBtn.ZIndex = 25
	leavePreviewBtn.Parent = safeRoot
	addCorner(leavePreviewBtn, 9)
	local leaveSize = Instance.new("UISizeConstraint")
	leaveSize.MinSize = Vector2.new(150, 46)
	leaveSize.MaxSize = Vector2.new(280, 46)
	leaveSize.Parent = leavePreviewBtn
	leavePreviewBtn.Activated:Connect(function() callbacks.OnLeavePreview() end)

	-- Estado reactivo del cliente
	local currentCharId = Config.Hero.DefaultCharacterId
	local currentSkinId = ""
	local currentUniverseId: Types.UniverseId = "JJK"
	local currentHero: Types.HeroSnapshot? = nil
	local currentDamageMult = 1.0
	local currentCooldownMult = 1.0
	local currentInRun = false
	local currentPhase = "Lobby"
	local currentGold = 0
	local currentFragments = 0
	local currentExtraLives = 0
	local currentShopOffer: Types.ShopOfferState? = nil
	local merchantOpen = false
	local currentEquippedItems: { string } = {}
	local cooldowns: { [string]: { EndsAt: number, Duration: number } } = {}

	local isCompactMobile = false
	local mobileInspectMode = false
	local holdingMobileBasicAttack = false
	local hoveredSlot: string? = nil

	-- Cache de enteros para no reasignar Text cada fotograma si HP/Maná no cambiaron (`roblox-ui` Performance)
	local lastDispHp = -1
	local lastDispMaxHp = -1
	local lastDispShield = -1
	local lastDispMana = -1
	local lastDispMaxMana = -1

	local function hasDashEquipped(): boolean
		for _, itemId in ipairs(currentEquippedItems) do
			local itemDef = Items[itemId]
			if itemDef and itemDef.StatModifiers and itemDef.StatModifiers.GrantsDash == true then
				return true
			end
		end
		return false
	end

	--------------------------------------------------------------------
	-- 1. BARRA SUPERIOR CENTRAL (Sala / Progreso / Jefe) — Scale + Constraint
	--------------------------------------------------------------------
	local topFrame = Instance.new("Frame")
	topFrame.Name = "TopBar"
	topFrame.AnchorPoint = Vector2.new(0.5, 0)
	topFrame.Position = UDim2.fromScale(0.5, 0)
	topFrame.Size = UDim2.fromScale(0.36, 0.085)
	topFrame.BackgroundColor3 = T.PanelBackground
	topFrame.BackgroundTransparency = 0.16
	topFrame.BorderSizePixel = 0
	topFrame.Parent = safeRoot
	addCorner(topFrame, 10)
	addStroke(topFrame, Color3.fromRGB(75, 70, 120), 1, 0.45)
	local topBarConstraint = addSizeConstraint(topFrame, 220, 48, 460, 64)

	local phaseLabel = Instance.new("TextLabel")
	phaseLabel.Name = "PhaseLabel"
	phaseLabel.Size = UDim2.new(1, -16, 0.52, 0)
	phaseLabel.Position = UDim2.fromOffset(8, 3)
	phaseLabel.BackgroundTransparency = 1
	phaseLabel.Text = "LOBBY — Acércate a la Grieta para comenzar"
	phaseLabel.TextColor3 = Color3.fromRGB(242, 238, 255)
	phaseLabel.Font = Enum.Font.GothamBold
	phaseLabel.TextSize = 14
	phaseLabel.TextTruncate = Enum.TextTruncate.AtEnd
	phaseLabel.Parent = topFrame

	local progressBg = Instance.new("Frame")
	progressBg.AnchorPoint = Vector2.new(0.5, 1)
	progressBg.Position = UDim2.new(0.5, 0, 1, -6)
	progressBg.Size = UDim2.new(1, -20, 0.32, 0)
	progressBg.BackgroundColor3 = Color3.fromRGB(35, 35, 52)
	progressBg.BorderSizePixel = 0
	progressBg.Parent = topFrame
	addCorner(progressBg, 6)

	local progressFill = Instance.new("Frame")
	progressFill.Size = UDim2.fromScale(0, 1)
	progressFill.BackgroundColor3 = T.AccentPrimary
	progressFill.BorderSizePixel = 0
	progressFill.Parent = progressBg
	addCorner(progressFill, 6)

	local progressText = Instance.new("TextLabel")
	progressText.Size = UDim2.fromScale(1, 1)
	progressText.BackgroundTransparency = 1
	progressText.Text = ""
	progressText.TextColor3 = Color3.fromRGB(255, 255, 255)
	progressText.Font = Enum.Font.GothamBold
	progressText.TextSize = 11
	progressText.Parent = progressBg

	-- Banner temporal de avisos debajo de TopBar
	local bannerLabel = Instance.new("TextLabel")
	bannerLabel.Name = "BannerToast"
	bannerLabel.AnchorPoint = Vector2.new(0.5, 0)
	bannerLabel.Position = UDim2.new(0.5, 0, 0, 68)
	bannerLabel.Size = UDim2.fromScale(0.46, 0.05)
	bannerLabel.BackgroundColor3 = Color3.fromRGB(25, 18, 45)
	bannerLabel.BackgroundTransparency = 1
	bannerLabel.TextTransparency = 1
	bannerLabel.Text = ""
	bannerLabel.TextColor3 = Color3.fromRGB(255, 235, 130)
	bannerLabel.TextStrokeTransparency = 0.3
	bannerLabel.Font = Enum.Font.GothamBold
	bannerLabel.TextSize = 14
	bannerLabel.TextWrapped = true
	bannerLabel.ZIndex = 15
	bannerLabel.Parent = safeRoot
	addCorner(bannerLabel, 8)
	addSizeConstraint(bannerLabel, 220, 30, 560, 40)

	--------------------------------------------------------------------
	-- 2. COLUMNA SUPERIOR DERECHA: MINIMAPA TÁCTICO 2.5D + MONEDAS + VISIÓN
	--------------------------------------------------------------------
	local rightCluster = Instance.new("Frame")
	rightCluster.Name = "TopRightCluster"
	rightCluster.AnchorPoint = Vector2.new(1, 0)
	rightCluster.Position = UDim2.fromScale(1, 0)
	rightCluster.Size = UDim2.fromOffset(186, 290)
	rightCluster.AutomaticSize = Enum.AutomaticSize.Y
	rightCluster.BackgroundTransparency = 1
	rightCluster.Parent = safeRoot

	local rightList = Instance.new("UIListLayout")
	rightList.FillDirection = Enum.FillDirection.Vertical
	rightList.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rightList.SortOrder = Enum.SortOrder.LayoutOrder
	rightList.Padding = UDim.new(0, 6)
	rightList.Parent = rightCluster

	local minimap = MinimapController.Mount(rightCluster)
	minimap.Container.LayoutOrder = 1

	-- Tarjeta compacta de Oro / Fragmentos / Vidas Extra debajo del minimapa
	local currencyFrame = Instance.new("Frame")
	currencyFrame.Name = "CurrencyCard"
	currencyFrame.LayoutOrder = 2
	currencyFrame.Size = UDim2.fromOffset(178, 62)
	currencyFrame.BackgroundColor3 = T.PanelBackground
	currencyFrame.BackgroundTransparency = 0.16
	currencyFrame.BorderSizePixel = 0
	currencyFrame.Parent = rightCluster
	addCorner(currencyFrame, 9)
	addStroke(currencyFrame, Color3.fromRGB(70, 65, 110), 1, 0.5)

	local goldLabel = Instance.new("TextLabel")
	goldLabel.Size = UDim2.new(1, -12, 0.34, 0)
	goldLabel.Position = UDim2.fromOffset(8, 2)
	goldLabel.BackgroundTransparency = 1
	goldLabel.TextXAlignment = Enum.TextXAlignment.Left
	goldLabel.Text = "Oro: 0"
	goldLabel.TextColor3 = T.GoldText
	goldLabel.Font = Enum.Font.GothamBold
	goldLabel.TextSize = 12
	goldLabel.Parent = currencyFrame

	local fragLabel = Instance.new("TextLabel")
	fragLabel.Size = UDim2.new(1, -12, 0.33, 0)
	fragLabel.Position = UDim2.new(0, 8, 0.33, 0)
	fragLabel.BackgroundTransparency = 1
	fragLabel.TextXAlignment = Enum.TextXAlignment.Left
	fragLabel.Text = "Fragmentos: 0"
	fragLabel.TextColor3 = T.FragmentText
	fragLabel.Font = Enum.Font.GothamBold
	fragLabel.TextSize = 12
	fragLabel.Parent = currencyFrame

	local livesLabel = Instance.new("TextLabel")
	livesLabel.Name = "ExtraLivesLabel"
	livesLabel.Size = UDim2.new(1, -12, 0.33, 0)
	livesLabel.Position = UDim2.new(0, 8, 0.66, -1)
	livesLabel.BackgroundTransparency = 1
	livesLabel.TextXAlignment = Enum.TextXAlignment.Left
	livesLabel.Text = "Vidas Extra: 0"
	livesLabel.TextColor3 = Color3.fromRGB(255, 125, 155)
	livesLabel.Font = Enum.Font.GothamBold
	livesLabel.TextSize = 12
	livesLabel.Visible = false
	livesLabel.Parent = currencyFrame

	-- Botón multiplataforma de Visión / Zoom de cámara (útil tanto en Celular como en PC)
	local visionBtn = Instance.new("TextButton")
	visionBtn.Name = "VisionModeBtn"
	visionBtn.LayoutOrder = 3
	visionBtn.Size = UDim2.fromOffset(178, 34)
	visionBtn.BackgroundColor3 = T.CardBackground
	visionBtn.BackgroundTransparency = 0.12
	visionBtn.BorderSizePixel = 0
	visionBtn.Text = "👁 Visión: Estándar"
	visionBtn.TextColor3 = Color3.fromRGB(225, 230, 255)
	visionBtn.Font = Enum.Font.GothamBold
	visionBtn.TextSize = 12
	visionBtn.Selectable = true
	visionBtn.Parent = rightCluster
	visionBtn:AddTag("HudInteractive")
	addCorner(visionBtn, 8)
	addStroke(visionBtn, T.AccentBlue, 1, 0.5)
	local visionBtnScale = Instance.new("UIScale")
	visionBtnScale.Parent = visionBtn

	local sprintBtn = Instance.new("TextButton")
	sprintBtn.Name = "SprintToggle"
	sprintBtn.LayoutOrder = 4
	sprintBtn.Size = UDim2.fromOffset(106, 44)
	sprintBtn.BackgroundColor3 = T.CardBackground
	sprintBtn.TextColor3 = Color3.fromRGB(245, 245, 255)
	sprintBtn.Text = "Correr"
	sprintBtn.Font = Enum.Font.GothamBold
	sprintBtn.TextSize = 14
	sprintBtn.Visible = false
	sprintBtn.Parent = rightCluster
	sprintBtn:AddTag("HudInteractive")
	addCorner(sprintBtn, 8)
	addStroke(sprintBtn, T.AccentBlue, 1, 0.5)

	local audioToggleBtn = Instance.new("TextButton")
	audioToggleBtn.Name = "AudioToggleBtn"
	audioToggleBtn.LayoutOrder = 5
	audioToggleBtn.Size = UDim2.fromOffset(178, 30)
	audioToggleBtn.BackgroundColor3 = T.CardBackground
	audioToggleBtn.BackgroundTransparency = 0.12
	audioToggleBtn.BorderSizePixel = 0
	audioToggleBtn.Text = "🔊 Audio: ON"
	audioToggleBtn.TextColor3 = Color3.fromRGB(220, 238, 255)
	audioToggleBtn.Font = Enum.Font.GothamBold
	audioToggleBtn.TextSize = 11
	audioToggleBtn.Selectable = true
	audioToggleBtn.Parent = rightCluster
	audioToggleBtn:AddTag("HudInteractive")
	addCorner(audioToggleBtn, 8)
	addStroke(audioToggleBtn, T.AccentCyan, 1, 0.55)
	audioToggleBtn.Activated:Connect(function()
		if callbacks.OnToggleAudio then
			local muted = callbacks.OnToggleAudio()
			audioToggleBtn.Text = if muted then "🔇 Audio: OFF" else "🔊 Audio: ON"
		end
	end)

	local function setSprinting(enabled: boolean)
		sprintBtn.Text = if enabled then "Caminar" else "Correr"
		sprintBtn.BackgroundColor3 = if enabled then Color3.fromRGB(39, 90, 117) else T.CardBackground
	end

	-- [Provisional] Botón y panel desplegable para cambiar entre mapas de minijefes/jefes (Config.Debug.EnableStageSwitcher)
	local mapSwitchBtn = Instance.new("TextButton")
	mapSwitchBtn.Name = "ProvisionalMapSwitchBtn"
	mapSwitchBtn.LayoutOrder = 5
	mapSwitchBtn.Size = UDim2.fromOffset(178, 32)
	mapSwitchBtn.BackgroundColor3 = Color3.fromRGB(48, 38, 66)
	mapSwitchBtn.BackgroundTransparency = 0.12
	mapSwitchBtn.BorderSizePixel = 0
	mapSwitchBtn.Text = "Mapas (Temp)"
	mapSwitchBtn.TextColor3 = Color3.fromRGB(255, 224, 148)
	mapSwitchBtn.Font = Enum.Font.GothamBold
	mapSwitchBtn.TextSize = 12
	mapSwitchBtn.Visible = Config.Debug.EnableStageSwitcher == true
	mapSwitchBtn.Selectable = true
	mapSwitchBtn.Parent = rightCluster
	mapSwitchBtn:AddTag("HudInteractive")
	addCorner(mapSwitchBtn, 8)
	addStroke(mapSwitchBtn, T.UpgradeGold, 1, 0.45)
	local mapSwitchBtnScale = Instance.new("UIScale")
	mapSwitchBtnScale.Parent = mapSwitchBtn

	local stageSwitchFrame = Instance.new("Frame")
	stageSwitchFrame.Name = "ProvisionalStageSwitchModal"
	stageSwitchFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	stageSwitchFrame.Position = UDim2.fromScale(0.5, 0.5)
	stageSwitchFrame.Size = UDim2.new(0.86, 0, 0.72, 0)
	stageSwitchFrame.BackgroundColor3 = T.PanelBackground
	stageSwitchFrame.BackgroundTransparency = 0.04
	stageSwitchFrame.BorderSizePixel = 0
	stageSwitchFrame.Visible = false
	stageSwitchFrame.ZIndex = 30
	stageSwitchFrame.Parent = safeRoot
	addCorner(stageSwitchFrame, 12)
	addStroke(stageSwitchFrame, T.UpgradeGold, 2, 0.25)
	addSizeConstraint(stageSwitchFrame, 260, 260, 420, 480)

	local switchHeader = Instance.new("TextLabel")
	switchHeader.Size = UDim2.new(1, -56, 0, 32)
	switchHeader.Position = UDim2.fromOffset(14, 10)
	switchHeader.BackgroundTransparency = 1
	switchHeader.Text = "Selector provisional · Minijefes / Jefes"
	switchHeader.TextColor3 = T.UpgradeGold
	switchHeader.Font = Enum.Font.GothamBold
	switchHeader.TextSize = 14
	switchHeader.TextXAlignment = Enum.TextXAlignment.Left
	switchHeader.TextTruncate = Enum.TextTruncate.AtEnd
	switchHeader.ZIndex = 31
	switchHeader.Parent = stageSwitchFrame

	local closeSwitchBtn = Instance.new("TextButton")
	closeSwitchBtn.Name = "CloseMapSwitchBtn"
	closeSwitchBtn.AnchorPoint = Vector2.new(1, 0)
	closeSwitchBtn.Position = UDim2.new(1, -10, 0, 10)
	closeSwitchBtn.Size = UDim2.fromOffset(30, 30)
	closeSwitchBtn.BackgroundColor3 = T.CardBackground
	closeSwitchBtn.BorderSizePixel = 0
	closeSwitchBtn.Text = "✕"
	closeSwitchBtn.TextColor3 = Color3.new(1, 1, 1)
	closeSwitchBtn.Font = Enum.Font.GothamBold
	closeSwitchBtn.TextSize = 14
	closeSwitchBtn.ZIndex = 32
	closeSwitchBtn.Parent = stageSwitchFrame
	addCorner(closeSwitchBtn, 7)

	local switchGoToBoss = false
	local switchModeBtn = Instance.new("TextButton")
	switchModeBtn.Name = "MapSwitchModeToggle"
	switchModeBtn.Position = UDim2.fromOffset(14, 48)
	switchModeBtn.Size = UDim2.new(1, -28, 0, 32)
	switchModeBtn.BackgroundColor3 = Color3.fromRGB(46, 66, 92)
	switchModeBtn.BorderSizePixel = 0
	switchModeBtn.Text = "Destino: Inicio (Cámara 1)  ·  pulsa para Sala Jefe"
	switchModeBtn.TextColor3 = Color3.fromRGB(235, 244, 255)
	switchModeBtn.Font = Enum.Font.GothamBold
	switchModeBtn.TextSize = 11
	switchModeBtn.ZIndex = 31
	switchModeBtn.Parent = stageSwitchFrame
	addCorner(switchModeBtn, 7)
	addStroke(switchModeBtn, T.AccentBlue, 1, 0.4)

	local switchListScroll = Instance.new("ScrollingFrame")
	switchListScroll.Name = "StageList"
	switchListScroll.Position = UDim2.fromOffset(14, 88)
	switchListScroll.Size = UDim2.new(1, -28, 1, -102)
	switchListScroll.BackgroundTransparency = 1
	switchListScroll.BorderSizePixel = 0
	switchListScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	switchListScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	switchListScroll.ScrollBarThickness = 5
	switchListScroll.ZIndex = 31
	switchListScroll.Parent = stageSwitchFrame

	local switchListLayout = Instance.new("UIListLayout")
	switchListLayout.Padding = UDim.new(0, 6)
	switchListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	switchListLayout.Parent = switchListScroll

	local currentArcStageId = ""
	local builtArcStageKey = ""
	local arcStageBtns: { [string]: TextButton } = {}

	local function refreshSwitchModeLabel()
		if switchGoToBoss then
			switchModeBtn.Text = "Destino: Sala Jefe / Minijefe  ·  pulsa para Inicio"
			switchModeBtn.BackgroundColor3 = Color3.fromRGB(116, 62, 46)
		else
			switchModeBtn.Text = "Destino: Inicio (Cámara 1)  ·  pulsa para Sala Jefe"
			switchModeBtn.BackgroundColor3 = Color3.fromRGB(46, 66, 92)
		end
	end

	switchModeBtn.Activated:Connect(function()
		switchGoToBoss = not switchGoToBoss
		refreshSwitchModeLabel()
	end)

	mapSwitchBtn.Activated:Connect(function()
		pulseScale(mapSwitchBtnScale)
		stageSwitchFrame.Visible = not stageSwitchFrame.Visible
	end)

	closeSwitchBtn.Activated:Connect(function()
		stageSwitchFrame.Visible = false
	end)

	local function rebuildArcStageButtons(stages: { { Id: string, Order: number, DisplayName: string, BossLabel: string, BossKind: string } })
		for _, child in ipairs(switchListScroll:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		arcStageBtns = {}

		for idx, stDef in ipairs(stages) do
			local kindTag = if stDef.BossKind == "Boss" then "Jefe" else "Minijefe"
			local btn = Instance.new("TextButton")
			btn.Name = "SwitchStage_" .. stDef.Id
			btn.LayoutOrder = idx
			btn.Size = UDim2.new(1, -6, 0, 38)
			btn.BackgroundColor3 = T.CardBackground
			btn.BorderSizePixel = 0
			btn.Text = string.format("%d. %s (%s)", stDef.Order, stDef.DisplayName, kindTag)
			btn.TextColor3 = Color3.fromRGB(244, 246, 255)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 12
			btn.TextXAlignment = Enum.TextXAlignment.Left
			btn.TextTruncate = Enum.TextTruncate.AtEnd
			btn.ZIndex = 32
			btn.Parent = switchListScroll
			addCorner(btn, 8)
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 10)
			pad.PaddingRight = UDim.new(0, 8)
			pad.Parent = btn

			btn.Activated:Connect(function()
				stageSwitchFrame.Visible = false
				if callbacks.OnSwitchArcStage then
					callbacks.OnSwitchArcStage(stDef.Id, switchGoToBoss)
				end
			end)
			arcStageBtns[stDef.Id] = btn
		end
	end

	--------------------------------------------------------------------
	-- 3. COLUMNA SUPERIOR IZQUIERDA: ESTADO MÓVIL
	--------------------------------------------------------------------
	local leftCluster = Instance.new("Frame")
	leftCluster.Name = "TopLeftCluster"
	leftCluster.Position = UDim2.fromScale(0, 0)
	leftCluster.Size = UDim2.fromOffset(224, 180)
	leftCluster.AutomaticSize = Enum.AutomaticSize.Y
	leftCluster.BackgroundTransparency = 1
	leftCluster.Parent = safeRoot

	local leftList = Instance.new("UIListLayout")
	leftList.FillDirection = Enum.FillDirection.Vertical
	leftList.HorizontalAlignment = Enum.HorizontalAlignment.Left
	leftList.SortOrder = Enum.SortOrder.LayoutOrder
	leftList.Padding = UDim.new(0, 6)
	leftList.Parent = leftCluster

	-- Botones rápidos de Lobby (Salas co-op y Tienda Permanente Gacha/Skins/Mascotas)
	local lobbyActionsFrame = Instance.new("Frame")
	lobbyActionsFrame.Name = "LobbyActionsBar"
	lobbyActionsFrame.LayoutOrder = 0
	lobbyActionsFrame.Size = UDim2.fromOffset(210, 74)
	lobbyActionsFrame.BackgroundTransparency = 1
	lobbyActionsFrame.Parent = leftCluster

	local lobbyActionsLayout = Instance.new("UIListLayout")
	lobbyActionsLayout.FillDirection = Enum.FillDirection.Vertical
	lobbyActionsLayout.Padding = UDim.new(0, 6)
	lobbyActionsLayout.Parent = lobbyActionsFrame

	local partyOpenBtn = Instance.new("TextButton")
	partyOpenBtn.Name = "OpenPartyBtn"
	partyOpenBtn.Size = UDim2.new(1, 0, 0, 34)
	partyOpenBtn.BackgroundColor3 = Color3.fromRGB(40, 72, 118)
	partyOpenBtn.BackgroundTransparency = 0.08
	partyOpenBtn.BorderSizePixel = 0
	partyOpenBtn.Text = "👥 Salas Co-op (Party)"
	partyOpenBtn.TextColor3 = Color3.fromRGB(240, 248, 255)
	partyOpenBtn.Font = Enum.Font.GothamBold
	partyOpenBtn.TextSize = 12
	partyOpenBtn.Selectable = true
	partyOpenBtn.Parent = lobbyActionsFrame
	partyOpenBtn:AddTag("HudInteractive")
	addCorner(partyOpenBtn, 8)
	addStroke(partyOpenBtn, T.AccentCyan, 1.2, 0.35)

	local storeOpenBtn = Instance.new("TextButton")
	storeOpenBtn.Name = "OpenLobbyStoreBtn"
	storeOpenBtn.Size = UDim2.new(1, 0, 0, 34)
	storeOpenBtn.BackgroundColor3 = Color3.fromRGB(82, 44, 128)
	storeOpenBtn.BackgroundTransparency = 0.08
	storeOpenBtn.BorderSizePixel = 0
	storeOpenBtn.Text = "✦ Gacha / Skins / Pets"
	storeOpenBtn.TextColor3 = Color3.fromRGB(248, 236, 255)
	storeOpenBtn.Font = Enum.Font.GothamBold
	storeOpenBtn.TextSize = 12
	storeOpenBtn.Selectable = true
	storeOpenBtn.Parent = lobbyActionsFrame
	storeOpenBtn:AddTag("HudInteractive")
	addCorner(storeOpenBtn, 8)
	addStroke(storeOpenBtn, T.AccentPurple, 1.2, 0.35)

	-- Tarjeta de estado del Héroe exclusiva para Celular (libera el centro/abajo y no estorba al joystick izquierdo)
	local mobileStatusCard = Instance.new("Frame")
	mobileStatusCard.Name = "MobileHeroStatus"
	mobileStatusCard.LayoutOrder = 1
	mobileStatusCard.Size = UDim2.fromOffset(204, 80)
	mobileStatusCard.BackgroundColor3 = T.PanelBackground
	mobileStatusCard.BackgroundTransparency = 0.14
	mobileStatusCard.BorderSizePixel = 0
	mobileStatusCard.Visible = false
	mobileStatusCard.Parent = leftCluster
	addCorner(mobileStatusCard, 10)
	addStroke(mobileStatusCard, Color3.fromRGB(80, 75, 130), 1, 0.4)

	local mobHeroLabel = Instance.new("TextLabel")
	mobHeroLabel.Size = UDim2.new(1, -66, 0, 18)
	mobHeroLabel.Position = UDim2.fromOffset(8, 4)
	mobHeroLabel.BackgroundTransparency = 1
	mobHeroLabel.TextXAlignment = Enum.TextXAlignment.Left
	mobHeroLabel.Text = "Héroe · Nv. 1"
	mobHeroLabel.TextColor3 = Color3.fromRGB(245, 242, 255)
	mobHeroLabel.Font = Enum.Font.GothamBold
	mobHeroLabel.TextSize = 12
	mobHeroLabel.TextTruncate = Enum.TextTruncate.AtEnd
	mobHeroLabel.Parent = mobileStatusCard

	local mobPointsBadge = Instance.new("TextLabel")
	mobPointsBadge.AnchorPoint = Vector2.new(1, 0)
	mobPointsBadge.Position = UDim2.new(1, -6, 0, 4)
	mobPointsBadge.Size = UDim2.fromOffset(54, 18)
	mobPointsBadge.BackgroundColor3 = Color3.fromRGB(68, 54, 18)
	mobPointsBadge.BorderSizePixel = 0
	mobPointsBadge.Text = "Pts: 0"
	mobPointsBadge.TextColor3 = T.UpgradeGold
	mobPointsBadge.Font = Enum.Font.GothamBold
	mobPointsBadge.TextSize = 11
	mobPointsBadge.Parent = mobileStatusCard
	addCorner(mobPointsBadge, 5)

	local mobHpBg = Instance.new("Frame")
	mobHpBg.Position = UDim2.fromOffset(8, 25)
	mobHpBg.Size = UDim2.new(1, -16, 0, 16)
	mobHpBg.BackgroundColor3 = Color3.fromRGB(45, 25, 30)
	mobHpBg.BorderSizePixel = 0
	mobHpBg.Parent = mobileStatusCard
	addCorner(mobHpBg, 5)

	local mobHpFill = Instance.new("Frame")
	mobHpFill.Size = UDim2.fromScale(1, 1)
	mobHpFill.BackgroundColor3 = T.HealthFill
	mobHpFill.BorderSizePixel = 0
	mobHpFill.Parent = mobHpBg
	addCorner(mobHpFill, 5)

	local mobHpText = Instance.new("TextLabel")
	mobHpText.Size = UDim2.fromScale(1, 1)
	mobHpText.BackgroundTransparency = 1
	mobHpText.Text = "HP: 115 / 115"
	mobHpText.TextColor3 = Color3.fromRGB(255, 255, 255)
	mobHpText.Font = Enum.Font.GothamBold
	mobHpText.TextSize = 11
	mobHpText.Parent = mobHpBg

	local mobManaBg = Instance.new("Frame")
	mobManaBg.Position = UDim2.fromOffset(8, 44)
	mobManaBg.Size = UDim2.new(1, -16, 0, 15)
	mobManaBg.BackgroundColor3 = Color3.fromRGB(22, 34, 58)
	mobManaBg.BorderSizePixel = 0
	mobManaBg.Parent = mobileStatusCard
	addCorner(mobManaBg, 5)

	local mobManaFill = Instance.new("Frame")
	mobManaFill.Size = UDim2.fromScale(1, 1)
	mobManaFill.BackgroundColor3 = T.ManaFill
	mobManaFill.BorderSizePixel = 0
	mobManaFill.Parent = mobManaBg
	addCorner(mobManaFill, 5)

	local mobManaText = Instance.new("TextLabel")
	mobManaText.Size = UDim2.fromScale(1, 1)
	mobManaText.BackgroundTransparency = 1
	mobManaText.Text = "Maná: 300 / 300"
	mobManaText.TextColor3 = Color3.fromRGB(255, 255, 255)
	mobManaText.Font = Enum.Font.GothamBold
	mobManaText.TextSize = 10
	mobManaText.Parent = mobManaBg

	local mobXpBg = Instance.new("Frame")
	mobXpBg.Position = UDim2.fromOffset(8, 64)
	mobXpBg.Size = UDim2.new(1, -16, 0, 6)
	mobXpBg.BackgroundColor3 = Color3.fromRGB(40, 38, 56)
	mobXpBg.BorderSizePixel = 0
	mobXpBg.Parent = mobileStatusCard
	addCorner(mobXpBg, 3)

	local mobXpFill = Instance.new("Frame")
	mobXpFill.Size = UDim2.fromScale(0, 1)
	mobXpFill.BackgroundColor3 = T.XpFill
	mobXpFill.BorderSizePixel = 0
	mobXpFill.Parent = mobXpBg
	addCorner(mobXpFill, 3)

	--------------------------------------------------------------------
	-- 4. TOOLTIP FLOTANTE COMPARTIDO (PC Hover + Móvil modo Inspector '?')
	--------------------------------------------------------------------
	local tooltipFrame = Instance.new("Frame")
	tooltipFrame.Name = "AbilityTooltip"
	tooltipFrame.AnchorPoint = Vector2.new(0.5, 1)
	tooltipFrame.Position = UDim2.new(0.5, 0, 1, -172)
	tooltipFrame.Size = UDim2.fromScale(0.46, 0)
	tooltipFrame.AutomaticSize = Enum.AutomaticSize.Y
	tooltipFrame.BackgroundColor3 = Color3.fromRGB(14, 14, 24)
	tooltipFrame.BackgroundTransparency = 0.05
	tooltipFrame.BorderSizePixel = 0
	tooltipFrame.Visible = false
	tooltipFrame.ZIndex = 18
	tooltipFrame.Parent = safeRoot
	addCorner(tooltipFrame, 10)
	addStroke(tooltipFrame, T.AccentPrimary, 1, 0.25)
	addSizeConstraint(tooltipFrame, 250, 64, 560, 150)
	addPadding(tooltipFrame, 8, 8, 10, 10)

	local tooltipList = Instance.new("UIListLayout")
	tooltipList.FillDirection = Enum.FillDirection.Vertical
	tooltipList.SortOrder = Enum.SortOrder.LayoutOrder
	tooltipList.Padding = UDim.new(0, 4)
	tooltipList.Parent = tooltipFrame

	local tooltipTitle = Instance.new("TextLabel")
	tooltipTitle.LayoutOrder = 1
	tooltipTitle.Size = UDim2.new(1, 0, 0, 0)
	tooltipTitle.AutomaticSize = Enum.AutomaticSize.Y
	tooltipTitle.BackgroundTransparency = 1
	tooltipTitle.TextXAlignment = Enum.TextXAlignment.Left
	tooltipTitle.TextWrapped = true
	tooltipTitle.TextColor3 = Color3.fromRGB(255, 235, 140)
	tooltipTitle.Font = Enum.Font.GothamBold
	tooltipTitle.TextSize = 14
	tooltipTitle.ZIndex = 19
	tooltipTitle.Parent = tooltipFrame

	local tooltipBody = Instance.new("TextLabel")
	tooltipBody.LayoutOrder = 2
	tooltipBody.Size = UDim2.new(1, 0, 0, 0)
	tooltipBody.AutomaticSize = Enum.AutomaticSize.Y
	tooltipBody.BackgroundTransparency = 1
	tooltipBody.TextXAlignment = Enum.TextXAlignment.Left
	tooltipBody.TextYAlignment = Enum.TextYAlignment.Top
	tooltipBody.TextWrapped = true
	tooltipBody.TextColor3 = Color3.fromRGB(220, 225, 245)
	tooltipBody.Font = Enum.Font.Gotham
	tooltipBody.TextSize = 12
	tooltipBody.ZIndex = 19
	tooltipBody.Parent = tooltipFrame

	local function refreshTooltip()
		if not hoveredSlot then
			tooltipFrame.Visible = false
			return
		end
		local charDef = Characters[currentCharId]
		if not charDef then
			tooltipFrame.Visible = false
			return
		end
		local level = if currentHero then currentHero.Level else 1
		local rank = if currentHero and currentHero.AbilityRanks[hoveredSlot]
			then currentHero.AbilityRanks[hoveredSlot]
			else 0
		local title, body = formatTooltip(
			charDef,
			level,
			currentDamageMult,
			currentCooldownMult,
			hoveredSlot,
			rank,
			isCompactMobile,
			hasDashEquipped(),
			currentHero
		)
		tooltipTitle.Text = title
		tooltipBody.Text = body
		tooltipFrame.Visible = true
	end

	--------------------------------------------------------------------
	-- 5. HUD DE ESCRITORIO (PC): DOCK INFERIOR FLEX DE PERFIL BAJO
	--------------------------------------------------------------------
	local pcDock = Instance.new("Frame")
	pcDock.Name = "DesktopHeroDock"
	pcDock.AnchorPoint = Vector2.new(0.5, 1)
	pcDock.Position = UDim2.fromScale(0.5, 1)
	pcDock.Size = UDim2.fromScale(0.54, 0.19)
	pcDock.BackgroundColor3 = T.PanelBackground
	pcDock.BackgroundTransparency = 0.14
	pcDock.BorderSizePixel = 0
	pcDock.Parent = safeRoot
	addCorner(pcDock, 13)
	addStroke(pcDock, Color3.fromRGB(70, 65, 110), 1, 0.35)
	addSizeConstraint(pcDock, 520, 146, 730, 162)
	addPadding(pcDock, 7, 7, 10, 10)

	-- Fila cabecera del dock PC
	local pcHeaderRow = Instance.new("Frame")
	pcHeaderRow.Name = "HeaderRow"
	pcHeaderRow.Size = UDim2.new(1, 0, 0, 20)
	pcHeaderRow.BackgroundTransparency = 1
	pcHeaderRow.Parent = pcDock

	local heroNameLabel = Instance.new("TextLabel")
	heroNameLabel.Size = UDim2.new(0.36, -6, 1, 0)
	heroNameLabel.BackgroundTransparency = 1
	heroNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	heroNameLabel.Text = "Hechicero del Infinito — Nv. 1"
	heroNameLabel.TextColor3 = Color3.fromRGB(245, 240, 255)
	heroNameLabel.Font = Enum.Font.GothamBold
	heroNameLabel.TextSize = 13
	heroNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	heroNameLabel.Parent = pcHeaderRow

	local xpBg = Instance.new("Frame")
	xpBg.AnchorPoint = Vector2.new(0, 0.5)
	xpBg.Position = UDim2.fromScale(0.36, 0.5)
	xpBg.Size = UDim2.new(0.20, -8, 0, 8)
	xpBg.BackgroundColor3 = Color3.fromRGB(40, 38, 56)
	xpBg.BorderSizePixel = 0
	xpBg.Parent = pcHeaderRow
	addCorner(xpBg, 4)

	local xpFill = Instance.new("Frame")
	xpFill.Size = UDim2.fromScale(0, 1)
	xpFill.BackgroundColor3 = T.XpFill
	xpFill.BorderSizePixel = 0
	xpFill.Parent = xpBg
	addCorner(xpFill, 4)

	local innateBadge = Instance.new("TextLabel")
	innateBadge.Position = UDim2.fromScale(0.57, 0)
	innateBadge.Size = UDim2.new(0.27, -6, 1, 0)
	innateBadge.BackgroundColor3 = Color3.fromRGB(28, 46, 78)
	innateBadge.BorderSizePixel = 0
	innateBadge.Text = "Seis Ojos: -10.0% Maná"
	innateBadge.TextColor3 = Color3.fromRGB(145, 220, 255)
	innateBadge.Font = Enum.Font.GothamBold
	innateBadge.TextSize = 11
	innateBadge.TextTruncate = Enum.TextTruncate.AtEnd
	innateBadge.Parent = pcHeaderRow
	addCorner(innateBadge, 6)

	local pointsBadge = Instance.new("TextLabel")
	pointsBadge.AnchorPoint = Vector2.new(1, 0)
	pointsBadge.Position = UDim2.fromScale(1, 0)
	pointsBadge.Size = UDim2.new(0.16, 0, 1, 0)
	pointsBadge.BackgroundColor3 = Color3.fromRGB(68, 54, 18)
	pointsBadge.BorderSizePixel = 0
	pointsBadge.Text = "Puntos: 0"
	pointsBadge.TextColor3 = T.UpgradeGold
	pointsBadge.Font = Enum.Font.GothamBold
	pointsBadge.TextSize = 12
	pointsBadge.Parent = pcHeaderRow
	addCorner(pointsBadge, 6)

	-- Fila de barras HP y Maná en Scale (50% / 50% con UIListLayout HorizontalFlex = Fill)
	local pcBarsRow = Instance.new("Frame")
	pcBarsRow.Name = "BarsRow"
	pcBarsRow.Position = UDim2.fromOffset(0, 24)
	pcBarsRow.Size = UDim2.new(1, 0, 0, 17)
	pcBarsRow.BackgroundTransparency = 1
	pcBarsRow.Parent = pcDock

	local barsLayout = Instance.new("UIListLayout")
	barsLayout.FillDirection = Enum.FillDirection.Horizontal
	barsLayout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	barsLayout.Padding = UDim.new(0, 8)
	barsLayout.Parent = pcBarsRow

	local hpBarBg = Instance.new("Frame")
	hpBarBg.Size = UDim2.fromScale(0.5, 1)
	hpBarBg.BackgroundColor3 = Color3.fromRGB(45, 25, 30)
	hpBarBg.BorderSizePixel = 0
	hpBarBg.Parent = pcBarsRow
	addCorner(hpBarBg, 6)

	local hpBarFill = Instance.new("Frame")
	hpBarFill.Size = UDim2.fromScale(1, 1)
	hpBarFill.BackgroundColor3 = T.HealthFill
	hpBarFill.BorderSizePixel = 0
	hpBarFill.Parent = hpBarBg
	addCorner(hpBarFill, 6)

	local hpText = Instance.new("TextLabel")
	hpText.Size = UDim2.fromScale(1, 1)
	hpText.BackgroundTransparency = 1
	hpText.Text = "HP: 115 / 115"
	hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpText.Font = Enum.Font.GothamBold
	hpText.TextSize = 11
	hpText.Parent = hpBarBg

	local manaBarBg = Instance.new("Frame")
	manaBarBg.Size = UDim2.fromScale(0.5, 1)
	manaBarBg.BackgroundColor3 = Color3.fromRGB(22, 34, 58)
	manaBarBg.BorderSizePixel = 0
	manaBarBg.Parent = pcBarsRow
	addCorner(manaBarBg, 6)

	local manaBarFill = Instance.new("Frame")
	manaBarFill.Size = UDim2.fromScale(1, 1)
	manaBarFill.BackgroundColor3 = T.ManaFill
	manaBarFill.BorderSizePixel = 0
	manaBarFill.Parent = manaBarBg
	addCorner(manaBarFill, 6)

	local manaText = Instance.new("TextLabel")
	manaText.Size = UDim2.fromScale(1, 1)
	manaText.BackgroundTransparency = 1
	manaText.Text = "Maná: 300 / 300"
	manaText.TextColor3 = Color3.fromRGB(255, 255, 255)
	manaText.Font = Enum.Font.GothamBold
	manaText.TextSize = 11
	manaText.Parent = manaBarBg

	-- Fila flex de tarjetas de habilidades en PC (`UIListLayout` con `HorizontalFlex = Fill`)
	local pcCardsRow = Instance.new("Frame")
	pcCardsRow.Name = "CardsRow"
	pcCardsRow.Position = UDim2.fromOffset(0, 46)
	pcCardsRow.Size = UDim2.new(1, 0, 1, -46)
	pcCardsRow.BackgroundTransparency = 1
	pcCardsRow.Parent = pcDock

	local pcCardsLayout = Instance.new("UIListLayout")
	pcCardsLayout.FillDirection = Enum.FillDirection.Horizontal
	pcCardsLayout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	pcCardsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pcCardsLayout.Padding = UDim.new(0, 7)
	pcCardsLayout.Parent = pcCardsRow

	type SlotSpec = {
		Key: string,
		PCKeyHint: string,
		MobileShortKey: string,
		UpgradeSlot: Types.UpgradableSlot?,
		CastSlot: CastIntentSlot?,
		PipCount: number,
		Color: Color3,
	}

	local SLOT_SPECS: { SlotSpec } = {
		{
			Key = "BasicAttack",
			PCKeyHint = "Click",
			MobileShortKey = "ATQ",
			UpgradeSlot = nil,
			CastSlot = "BasicAttack",
			PipCount = 0,
			Color = Color3.fromRGB(48, 72, 108),
		},
		{
			Key = "Passive",
			PCKeyHint = "Pasiva · Ctrl+F",
			MobileShortKey = "PAS",
			UpgradeSlot = "Passive",
			CastSlot = nil,
			PipCount = 4,
			Color = Color3.fromRGB(52, 86, 118),
		},
		{
			Key = "Skill1",
			PCKeyHint = "Q · Ctrl+Q",
			MobileShortKey = "Q",
			UpgradeSlot = "Skill1",
			CastSlot = "Skill1",
			PipCount = 4,
			Color = T.AccentBlue,
		},
		{
			Key = "Skill2",
			PCKeyHint = "E · Ctrl+E",
			MobileShortKey = "E",
			UpgradeSlot = "Skill2",
			CastSlot = "Skill2",
			PipCount = 4,
			Color = T.AccentRed,
		},
		{
			Key = "Ultimate",
			PCKeyHint = "R · Ctrl+R",
			MobileShortKey = "R",
			UpgradeSlot = "Ultimate",
			CastSlot = "Ultimate",
			PipCount = 3,
			Color = T.AccentPurple,
		},
		{
			Key = "ItemDash",
			PCKeyHint = "Shift",
			MobileShortKey = "DASH",
			UpgradeSlot = nil,
			CastSlot = "ItemDash",
			PipCount = 0,
			Color = T.AccentCyan,
		},
	}

	local pcCards: { [string]: SkillWidgetRefs } = {}

	for idx, spec in ipairs(SLOT_SPECS) do
		local card = Instance.new("Frame")
		card.Name = "Card_" .. spec.Key
		card.LayoutOrder = idx
		card.Size = UDim2.fromScale(0, 1)
		card.BackgroundColor3 = T.CardBackground
		card.BorderSizePixel = 0
		card.Visible = (spec.Key ~= "ItemDash") -- ItemDash aparece al equipar el Equipo de Maniobras 3D
		card.Parent = pcCardsRow
		addCorner(card, 9)
		addStroke(card, spec.Color, 1.5, 0.35)

		local scaleObj = Instance.new("UIScale")
		scaleObj.Parent = card

		local mainBtn = Instance.new("TextButton")
		mainBtn.Size = UDim2.fromScale(1, 1)
		mainBtn.BackgroundTransparency = 1
		mainBtn.Text = ""
		mainBtn.Selectable = true
		mainBtn.Parent = card

		local keyLbl = Instance.new("TextLabel")
		keyLbl.Size = UDim2.new(1, -30, 0, 15)
		keyLbl.Position = UDim2.fromOffset(7, 4)
		keyLbl.BackgroundTransparency = 1
		keyLbl.TextXAlignment = Enum.TextXAlignment.Left
		keyLbl.Text = spec.PCKeyHint
		keyLbl.TextColor3 = Color3.fromRGB(185, 195, 220)
		keyLbl.Font = Enum.Font.GothamBold
		keyLbl.TextSize = 10
		keyLbl.Parent = card

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -10, 0, 32)
		nameLbl.Position = UDim2.fromOffset(5, 21)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = spec.Key
		nameLbl.TextWrapped = true
		nameLbl.TextColor3 = Color3.fromRGB(250, 250, 255)
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 13
		nameLbl.Parent = card

		local costLbl = Instance.new("TextLabel")
		costLbl.Size = UDim2.new(1, -10, 0, 15)
		costLbl.Position = UDim2.fromOffset(5, 55)
		costLbl.BackgroundTransparency = 1
		costLbl.Text = ""
		costLbl.TextColor3 = Color3.fromRGB(130, 210, 255)
		costLbl.Font = Enum.Font.GothamBold
		costLbl.TextSize = 11
		costLbl.Parent = card

		local pips: { Frame } = {}
		if spec.PipCount > 0 then
			local pipsRow = Instance.new("Frame")
			pipsRow.AnchorPoint = Vector2.new(0.5, 1)
			pipsRow.Position = UDim2.new(0.5, 0, 1, -6)
			pipsRow.Size = UDim2.new(1, -12, 0, 6)
			pipsRow.BackgroundTransparency = 1
			pipsRow.Parent = card

			local pipList = Instance.new("UIListLayout")
			pipList.FillDirection = Enum.FillDirection.Horizontal
			pipList.HorizontalAlignment = Enum.HorizontalAlignment.Center
			pipList.Padding = UDim.new(0, 4)
			pipList.Parent = pipsRow

			for _ = 1, spec.PipCount do
				local pip = Instance.new("Frame")
				pip.Size = UDim2.fromOffset(14, 5)
				pip.BackgroundColor3 = Color3.fromRGB(55, 55, 78)
				pip.BorderSizePixel = 0
				pip.Parent = pipsRow
				addCorner(pip, 3)
				table.insert(pips, pip)
			end
		end

		local cdOverlay = Instance.new("Frame")
		cdOverlay.Size = UDim2.fromScale(0, 1)
		cdOverlay.BackgroundColor3 = Color3.fromRGB(10, 10, 18)
		cdOverlay.BackgroundTransparency = 0.3
		cdOverlay.BorderSizePixel = 0
		cdOverlay.ZIndex = 3
		cdOverlay.Parent = card
		addCorner(cdOverlay, 9)

		local cdText = Instance.new("TextLabel")
		cdText.Size = UDim2.fromScale(1, 1)
		cdText.BackgroundTransparency = 1
		cdText.Text = ""
		cdText.TextColor3 = Color3.fromRGB(255, 240, 180)
		cdText.Font = Enum.Font.GothamBlack
		cdText.TextSize = 17
		cdText.ZIndex = 4
		cdText.Parent = card

		local upgradeBtn: TextButton? = nil
		if spec.UpgradeSlot then
			local upSlot = spec.UpgradeSlot
			local btn = Instance.new("TextButton")
			btn.Name = "RankUpBtn"
			btn.AnchorPoint = Vector2.new(1, 0)
			btn.Position = UDim2.new(1, -4, 0, 4)
			btn.Size = UDim2.fromOffset(24, 22)
			btn.BackgroundColor3 = T.UpgradeGold
			btn.BorderSizePixel = 0
			btn.Text = "+"
			btn.TextColor3 = Color3.fromRGB(20, 18, 10)
			btn.Font = Enum.Font.GothamBlack
			btn.TextSize = 15
			btn.Visible = false
			btn.ZIndex = 5
			btn.Selectable = true
			btn.Parent = card
			addCorner(btn, 6)

			btn.Activated:Connect(function()
				pulseScale(scaleObj)
				callbacks.OnRankUpClicked(upSlot)
			end)
			upgradeBtn = btn
		end

		if spec.CastSlot then
			local castSlot = spec.CastSlot
			mainBtn.Activated:Connect(function()
				pulseScale(scaleObj)
				callbacks.OnCastClicked(castSlot)
			end)
		elseif spec.Key == "Passive" then
			mainBtn.Activated:Connect(function()
				local charDef = Characters[currentCharId]
				if charDef and charDef.Passive.IsActive == true then
					pulseScale(scaleObj)
					callbacks.OnCastClicked("Passive")
				end
			end)
		end

		mainBtn.MouseEnter:Connect(function()
			if not isCompactMobile then
				hoveredSlot = spec.Key
				refreshTooltip()
			end
		end)
		mainBtn.MouseLeave:Connect(function()
			if not isCompactMobile and hoveredSlot == spec.Key then
				hoveredSlot = nil
				tooltipFrame.Visible = false
			end
		end)

		pcCards[spec.Key] = {
			SlotKey = spec.Key,
			UpgradeSlot = spec.UpgradeSlot,
			CastSlot = spec.CastSlot,
			Card = card,
			MainBtn = mainBtn,
			KeyLabel = keyLbl,
			NameLabel = nameLbl,
			CostLabel = costLbl,
			CdOverlay = cdOverlay,
			CdText = cdText,
			Pips = pips,
			UpgradeBtn = upgradeBtn,
			BaseColor = spec.Color,
			ScaleObj = scaleObj,
		}
	end

	--------------------------------------------------------------------
	-- 6. HUD TÁCTIL PARA CELULARES: CLUSTER ERGONÓMICO ABAJO A LA DERECHA
	-- (Deja libre la mitad inferior izquierda para el joystick de movimiento de Roblox)
	--------------------------------------------------------------------
	local mobileActionCluster = Instance.new("Frame")
	mobileActionCluster.Name = "MobileTouchActionCluster"
	mobileActionCluster.AnchorPoint = Vector2.new(1, 1)
	mobileActionCluster.Position = UDim2.fromScale(1, 1)
	mobileActionCluster.Size = UDim2.fromOffset(294, 146)
	mobileActionCluster.BackgroundTransparency = 1
	mobileActionCluster.Visible = false
	mobileActionCluster.Parent = safeRoot

	-- Fila superior auxiliar del cluster móvil: Botón Inspector '?', Pasiva y DASH (targets >= 44px)
	local mobileTopUtilRow = Instance.new("Frame")
	mobileTopUtilRow.Name = "UtilityRow"
	mobileTopUtilRow.AnchorPoint = Vector2.new(1, 0)
	mobileTopUtilRow.Position = UDim2.fromScale(1, 0)
	mobileTopUtilRow.Size = UDim2.new(1, 0, 0, 44)
	mobileTopUtilRow.BackgroundTransparency = 1
	mobileTopUtilRow.Parent = mobileActionCluster

	local utilLayout = Instance.new("UIListLayout")
	utilLayout.FillDirection = Enum.FillDirection.Horizontal
	utilLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	utilLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	utilLayout.SortOrder = Enum.SortOrder.LayoutOrder
	utilLayout.Padding = UDim.new(0, 8)
	utilLayout.Parent = mobileTopUtilRow

	local inspectToggleBtn = Instance.new("TextButton")
	inspectToggleBtn.Name = "InspectTooltipToggle"
	inspectToggleBtn.LayoutOrder = 1
	inspectToggleBtn.Size = UDim2.fromOffset(54, 44)
	inspectToggleBtn.BackgroundColor3 = T.CardBackground
	inspectToggleBtn.BackgroundTransparency = 0.1
	inspectToggleBtn.BorderSizePixel = 0
	inspectToggleBtn.Text = "? Info"
	inspectToggleBtn.TextColor3 = Color3.fromRGB(220, 225, 250)
	inspectToggleBtn.Font = Enum.Font.GothamBold
	inspectToggleBtn.TextSize = 13
	inspectToggleBtn.Parent = mobileTopUtilRow
	addCorner(inspectToggleBtn, 10)
	local inspectStroke = addStroke(inspectToggleBtn, Color3.fromRGB(95, 100, 150), 1.5, 0.35)

	inspectToggleBtn.Activated:Connect(function()
		mobileInspectMode = not mobileInspectMode
		inspectToggleBtn.BackgroundColor3 = if mobileInspectMode
			then Color3.fromRGB(78, 56, 138)
			else T.CardBackground
		inspectStroke.Color = if mobileInspectMode then T.UpgradeGold else Color3.fromRGB(95, 100, 150)
		if not mobileInspectMode then
			hoveredSlot = nil
			tooltipFrame.Visible = false
		end
	end)

	-- Fila principal inferior del cluster móvil: Q, E, R y botón grande ATQ (>= 56x56 / 68x68 px)
	local mobileMainRow = Instance.new("Frame")
	mobileMainRow.Name = "PrimarySkillsRow"
	mobileMainRow.AnchorPoint = Vector2.new(1, 1)
	mobileMainRow.Position = UDim2.fromScale(1, 1)
	mobileMainRow.Size = UDim2.new(1, 0, 0, 92)
	mobileMainRow.BackgroundTransparency = 1
	mobileMainRow.Parent = mobileActionCluster

	local mobileMainLayout = Instance.new("UIListLayout")
	mobileMainLayout.FillDirection = Enum.FillDirection.Horizontal
	mobileMainLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	mobileMainLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	mobileMainLayout.SortOrder = Enum.SortOrder.LayoutOrder
	mobileMainLayout.Padding = UDim.new(0, 8)
	mobileMainLayout.Parent = mobileMainRow

	local mobileCards: { [string]: SkillWidgetRefs } = {}

	local function createMobileTouchButton(
		spec: SlotSpec,
		parentContainer: GuiObject,
		layoutOrder: number,
		widthPx: number,
		heightPx: number
	): SkillWidgetRefs
		local holder = Instance.new("Frame")
		holder.Name = "Mob_" .. spec.Key
		holder.LayoutOrder = layoutOrder
		holder.Size = UDim2.fromOffset(widthPx, heightPx)
		holder.BackgroundColor3 = T.CardBackground
		holder.BackgroundTransparency = 0.08
		holder.BorderSizePixel = 0
		holder.Parent = parentContainer
		addCorner(holder, if widthPx >= 66 then 16 else 12)
		addStroke(holder, spec.Color, 2, 0.2)

		local scaleObj = Instance.new("UIScale")
		scaleObj.Parent = holder

		local mainBtn = Instance.new("TextButton")
		mainBtn.Size = UDim2.fromScale(1, 1)
		mainBtn.BackgroundTransparency = 1
		mainBtn.Text = ""
		mainBtn.Parent = holder

		local keyLbl = Instance.new("TextLabel")
		keyLbl.Size = UDim2.new(1, -8, 0, 14)
		keyLbl.Position = UDim2.fromOffset(4, 3)
		keyLbl.BackgroundTransparency = 1
		keyLbl.Text = spec.MobileShortKey
		keyLbl.TextColor3 = Color3.fromRGB(255, 240, 175)
		keyLbl.Font = Enum.Font.GothamBlack
		keyLbl.TextSize = if widthPx >= 66 then 14 else 11
		keyLbl.Parent = holder

		local nameLbl = Instance.new("TextLabel")
		nameLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		nameLbl.Position = UDim2.fromScale(0.5, 0.52)
		nameLbl.Size = UDim2.new(1, -6, 0, 26)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = spec.MobileShortKey
		nameLbl.TextWrapped = true
		nameLbl.TextColor3 = Color3.fromRGB(250, 250, 255)
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 11
		nameLbl.Parent = holder

		local costLbl = Instance.new("TextLabel")
		costLbl.AnchorPoint = Vector2.new(0.5, 1)
		costLbl.Position = UDim2.new(0.5, 0, 1, -9)
		costLbl.Size = UDim2.new(1, -4, 0, 12)
		costLbl.BackgroundTransparency = 1
		costLbl.Text = ""
		costLbl.TextColor3 = Color3.fromRGB(135, 215, 255)
		costLbl.Font = Enum.Font.GothamBold
		costLbl.TextSize = 10
		costLbl.Parent = holder

		local pips: { Frame } = {}
		if spec.PipCount > 0 then
			local pipsRow = Instance.new("Frame")
			pipsRow.AnchorPoint = Vector2.new(0.5, 1)
			pipsRow.Position = UDim2.new(0.5, 0, 1, -2)
			pipsRow.Size = UDim2.new(1, -8, 0, 4)
			pipsRow.BackgroundTransparency = 1
			pipsRow.Parent = holder

			local pipList = Instance.new("UIListLayout")
			pipList.FillDirection = Enum.FillDirection.Horizontal
			pipList.HorizontalAlignment = Enum.HorizontalAlignment.Center
			pipList.Padding = UDim.new(0, 2)
			pipList.Parent = pipsRow

			for _ = 1, spec.PipCount do
				local pip = Instance.new("Frame")
				pip.Size = UDim2.fromOffset(9, 4)
				pip.BackgroundColor3 = Color3.fromRGB(55, 55, 78)
				pip.BorderSizePixel = 0
				pip.Parent = pipsRow
				addCorner(pip, 2)
				table.insert(pips, pip)
			end
		end

		local cdOverlay = Instance.new("Frame")
		cdOverlay.Size = UDim2.fromScale(0, 1)
		cdOverlay.BackgroundColor3 = Color3.fromRGB(10, 10, 18)
		cdOverlay.BackgroundTransparency = 0.25
		cdOverlay.BorderSizePixel = 0
		cdOverlay.ZIndex = 3
		cdOverlay.Parent = holder
		addCorner(cdOverlay, if widthPx >= 66 then 16 else 12)

		local cdText = Instance.new("TextLabel")
		cdText.Size = UDim2.fromScale(1, 1)
		cdText.BackgroundTransparency = 1
		cdText.Text = ""
		cdText.TextColor3 = Color3.fromRGB(255, 240, 180)
		cdText.Font = Enum.Font.GothamBlack
		cdText.TextSize = 15
		cdText.ZIndex = 4
		cdText.Parent = holder

		-- Botón '+' táctil grande (44x32 px flotante arriba de la habilidad) cuando hay puntos disponibles
		local upgradeBtn: TextButton? = nil
		if spec.UpgradeSlot then
			local upSlot = spec.UpgradeSlot
			local btn = Instance.new("TextButton")
			btn.Name = "TouchRankUpBtn"
			btn.AnchorPoint = Vector2.new(0.5, 1)
			btn.Position = UDim2.new(0.5, 0, 0, -4)
			btn.Size = UDim2.fromOffset(44, 28)
			btn.BackgroundColor3 = T.UpgradeGold
			btn.BorderSizePixel = 0
			btn.Text = "+NV"
			btn.TextColor3 = Color3.fromRGB(20, 18, 10)
			btn.Font = Enum.Font.GothamBlack
			btn.TextSize = 12
			btn.Visible = false
			btn.ZIndex = 7
			btn.Parent = holder
			addCorner(btn, 7)
			addStroke(btn, Color3.fromRGB(255, 250, 210), 1, 0.2)

			btn.Activated:Connect(function()
				pulseScale(scaleObj)
				callbacks.OnRankUpClicked(upSlot)
			end)
			upgradeBtn = btn
		end

		mainBtn.Activated:Connect(function()
			pulseScale(scaleObj)
			local charDef = Characters[currentCharId]
			local isActivePassive = (spec.Key == "Passive" and charDef ~= nil and charDef.Passive.IsActive == true)
			if mobileInspectMode or (not spec.CastSlot and not isActivePassive) then
				if hoveredSlot == spec.Key and tooltipFrame.Visible then
					hoveredSlot = nil
					tooltipFrame.Visible = false
				else
					hoveredSlot = spec.Key
					refreshTooltip()
				end
				return
			end
			local targetSlot: CastIntentSlot = if spec.CastSlot then spec.CastSlot else "Passive"
			callbacks.OnCastClicked(targetSlot)
		end)

		-- Mantener presionado el botón táctil ATQ dispara ataques básicos continuos en celular
		if spec.Key == "BasicAttack" then
			mainBtn.InputBegan:Connect(function(inp: InputObject)
				if
					inp.UserInputType == Enum.UserInputType.Touch
					or inp.UserInputType == Enum.UserInputType.MouseButton1
				then
					if not mobileInspectMode then
						holdingMobileBasicAttack = true
					end
				end
			end)
			mainBtn.InputEnded:Connect(function(inp: InputObject)
				if
					inp.UserInputType == Enum.UserInputType.Touch
					or inp.UserInputType == Enum.UserInputType.MouseButton1
				then
					holdingMobileBasicAttack = false
				end
			end)
		end

		return {
			SlotKey = spec.Key,
			UpgradeSlot = spec.UpgradeSlot,
			CastSlot = spec.CastSlot,
			Card = holder,
			MainBtn = mainBtn,
			KeyLabel = keyLbl,
			NameLabel = nameLbl,
			CostLabel = costLbl,
			CdOverlay = cdOverlay,
			CdText = cdText,
			Pips = pips,
			UpgradeBtn = upgradeBtn,
			BaseColor = spec.Color,
			ScaleObj = scaleObj,
		}
	end

	-- Distribución ergonómica para el pulgar derecho:
	-- Fila superior: [? Info] [Pasiva 66x44] [DASH 68x44]
	-- Fila inferior: [Q 58x58] [E 58x58] [R 58x58] [ATQ 72x72]
	for _, spec in ipairs(SLOT_SPECS) do
		if spec.Key == "Passive" then
			mobileCards[spec.Key] = createMobileTouchButton(spec, mobileTopUtilRow, 2, 72, 44)
		elseif spec.Key == "ItemDash" then
			local dashRefs = createMobileTouchButton(spec, mobileTopUtilRow, 3, 72, 44)
			dashRefs.Card.Visible = false
			mobileCards[spec.Key] = dashRefs
		elseif spec.Key == "Skill1" then
			mobileCards[spec.Key] = createMobileTouchButton(spec, mobileMainRow, 1, 58, 58)
		elseif spec.Key == "Skill2" then
			mobileCards[spec.Key] = createMobileTouchButton(spec, mobileMainRow, 2, 58, 58)
		elseif spec.Key == "Ultimate" then
			mobileCards[spec.Key] = createMobileTouchButton(spec, mobileMainRow, 3, 58, 58)
		elseif spec.Key == "BasicAttack" then
			mobileCards[spec.Key] = createMobileTouchButton(spec, mobileMainRow, 4, 72, 72)
		end
	end

	--------------------------------------------------------------------
	-- 7. TIENDA DEL MERCADER DIMENSIONAL (Opción B — se abre con [E])
	--------------------------------------------------------------------
	local shopFrame = Instance.new("Frame")
	shopFrame.Name = "ShopPanel"
	shopFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	shopFrame.Position = UDim2.fromScale(0.5, 0.5)
	shopFrame.Size = UDim2.fromScale(0.90, 0.86)
	shopFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 32)
	shopFrame.BackgroundTransparency = 0.03
	shopFrame.BorderSizePixel = 0
	shopFrame.Visible = false
	shopFrame.ZIndex = 20
	shopFrame.Parent = safeRoot
	addCorner(shopFrame, 14)
	addStroke(shopFrame, T.UpgradeGold, 1.5, 0.35)
	addSizeConstraint(shopFrame, 300, 260, 760, 450)
	addPadding(shopFrame, 10, 10, 14, 14)

	local shopHeader = Instance.new("Frame")
	shopHeader.Name = "ShopHeader"
	shopHeader.Size = UDim2.new(1, 0, 0, 28)
	shopHeader.BackgroundTransparency = 1
	shopHeader.ZIndex = 21
	shopHeader.Parent = shopFrame

	local shopTitle = Instance.new("TextLabel")
	shopTitle.Size = UDim2.new(1, -150, 1, 0)
	shopTitle.BackgroundTransparency = 1
	shopTitle.TextXAlignment = Enum.TextXAlignment.Left
	shopTitle.Text = "MERCADER DIMENSIONAL — Stock Aleatorio"
	shopTitle.TextColor3 = Color3.fromRGB(255, 220, 100)
	shopTitle.Font = Enum.Font.GothamBold
	shopTitle.TextSize = 15
	shopTitle.TextTruncate = Enum.TextTruncate.AtEnd
	shopTitle.ZIndex = 21
	shopTitle.Parent = shopHeader

	local shopGoldLbl = Instance.new("TextLabel")
	shopGoldLbl.Name = "ShopGoldLabel"
	shopGoldLbl.AnchorPoint = Vector2.new(1, 0.5)
	shopGoldLbl.Position = UDim2.new(1, -38, 0.5, 0)
	shopGoldLbl.Size = UDim2.fromOffset(105, 24)
	shopGoldLbl.BackgroundTransparency = 1
	shopGoldLbl.TextXAlignment = Enum.TextXAlignment.Right
	shopGoldLbl.Text = "Oro: 0"
	shopGoldLbl.TextColor3 = T.GoldText
	shopGoldLbl.Font = Enum.Font.GothamBold
	shopGoldLbl.TextSize = 13
	shopGoldLbl.ZIndex = 21
	shopGoldLbl.Parent = shopHeader

	local closeShopTopBtn = Instance.new("TextButton")
	closeShopTopBtn.Name = "CloseShopBtn"
	closeShopTopBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeShopTopBtn.Position = UDim2.new(1, 0, 0.5, 0)
	closeShopTopBtn.Size = UDim2.fromOffset(30, 26)
	closeShopTopBtn.BackgroundColor3 = Color3.fromRGB(58, 36, 48)
	closeShopTopBtn.BorderSizePixel = 0
	closeShopTopBtn.Text = "✕"
	closeShopTopBtn.TextColor3 = Color3.fromRGB(255, 220, 225)
	closeShopTopBtn.Font = Enum.Font.GothamBold
	closeShopTopBtn.TextSize = 13
	closeShopTopBtn.ZIndex = 22
	closeShopTopBtn.Selectable = true
	closeShopTopBtn.Parent = shopHeader
	addCorner(closeShopTopBtn, 7)

	-- Cuerpo central desplazable verticalmente para pantallas pequeñas
	local shopBodyScroll = Instance.new("ScrollingFrame")
	shopBodyScroll.Name = "ShopBodyScroll"
	shopBodyScroll.Position = UDim2.fromOffset(0, 34)
	shopBodyScroll.Size = UDim2.new(1, 0, 1, -86)
	shopBodyScroll.BackgroundTransparency = 1
	shopBodyScroll.BorderSizePixel = 0
	shopBodyScroll.ScrollBarThickness = 5
	shopBodyScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	shopBodyScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	shopBodyScroll.CanvasSize = UDim2.new()
	shopBodyScroll.ZIndex = 21
	shopBodyScroll.Parent = shopFrame

	local shopBodyList = Instance.new("UIListLayout")
	shopBodyList.FillDirection = Enum.FillDirection.Vertical
	shopBodyList.SortOrder = Enum.SortOrder.LayoutOrder
	shopBodyList.Padding = UDim.new(0, 7)
	shopBodyList.Parent = shopBodyScroll

	local augSectionLbl = Instance.new("TextLabel")
	augSectionLbl.LayoutOrder = 1
	augSectionLbl.Size = UDim2.new(1, 0, 0, 18)
	augSectionLbl.BackgroundTransparency = 1
	augSectionLbl.TextXAlignment = Enum.TextXAlignment.Left
	augSectionLbl.Text = "ESPECIALES DE LA FASE — Aumento Aleatorio y Vida Extra"
	augSectionLbl.TextColor3 = Color3.fromRGB(195, 155, 255)
	augSectionLbl.Font = Enum.Font.GothamBold
	augSectionLbl.TextSize = 12
	augSectionLbl.ZIndex = 21
	augSectionLbl.Parent = shopBodyScroll

	local augmentsContainer = Instance.new("Frame")
	augmentsContainer.Name = "SpecialsRow"
	augmentsContainer.LayoutOrder = 2
	augmentsContainer.Size = UDim2.new(1, 0, 0, 118)
	augmentsContainer.BackgroundTransparency = 1
	augmentsContainer.ZIndex = 21
	augmentsContainer.Parent = shopBodyScroll

	local itemsSectionLbl = Instance.new("TextLabel")
	itemsSectionLbl.LayoutOrder = 3
	itemsSectionLbl.Size = UDim2.new(1, 0, 0, 18)
	itemsSectionLbl.BackgroundTransparency = 1
	itemsSectionLbl.TextXAlignment = Enum.TextXAlignment.Left
	itemsSectionLbl.Text = "OBJETOS ALEATORIOS DE LA FASE (4 disponibles)"
	itemsSectionLbl.TextColor3 = Color3.fromRGB(130, 220, 255)
	itemsSectionLbl.Font = Enum.Font.GothamBold
	itemsSectionLbl.TextSize = 12
	itemsSectionLbl.TextTruncate = Enum.TextTruncate.AtEnd
	itemsSectionLbl.ZIndex = 21
	itemsSectionLbl.Parent = shopBodyScroll

	local itemsContainer = Instance.new("ScrollingFrame")
	itemsContainer.Name = "RandomItemsScroll"
	itemsContainer.LayoutOrder = 4
	itemsContainer.Size = UDim2.new(1, 0, 0, 148)
	itemsContainer.BackgroundTransparency = 1
	itemsContainer.BorderSizePixel = 0
	itemsContainer.ScrollBarThickness = 4
	itemsContainer.ScrollingDirection = Enum.ScrollingDirection.X
	itemsContainer.AutomaticCanvasSize = Enum.AutomaticSize.X
	itemsContainer.CanvasSize = UDim2.new()
	itemsContainer.ZIndex = 21
	itemsContainer.Parent = shopBodyScroll

	local shopFooter = Instance.new("Frame")
	shopFooter.Name = "ShopFooter"
	shopFooter.AnchorPoint = Vector2.new(0.5, 1)
	shopFooter.Position = UDim2.fromScale(0.5, 1)
	shopFooter.Size = UDim2.new(1, 0, 0, 42)
	shopFooter.BackgroundTransparency = 1
	shopFooter.ZIndex = 22
	shopFooter.Parent = shopFrame

	local shopFooterLayout = Instance.new("UIListLayout")
	shopFooterLayout.FillDirection = Enum.FillDirection.Horizontal
	shopFooterLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	shopFooterLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	shopFooterLayout.Padding = UDim.new(0, 10)
	shopFooterLayout.Parent = shopFooter

	local closeShopBtn = Instance.new("TextButton")
	closeShopBtn.Name = "CloseMerchantBtn"
	closeShopBtn.Size = UDim2.new(0.22, 0, 0, 40)
	closeShopBtn.BackgroundColor3 = Color3.fromRGB(54, 48, 72)
	closeShopBtn.BorderSizePixel = 0
	closeShopBtn.Text = "Cerrar"
	closeShopBtn.TextColor3 = Color3.fromRGB(235, 232, 250)
	closeShopBtn.Font = Enum.Font.GothamBold
	closeShopBtn.TextSize = 13
	closeShopBtn.ZIndex = 22
	closeShopBtn.Selectable = true
	closeShopBtn.Parent = shopFooter
	addCorner(closeShopBtn, 9)
	addSizeConstraint(closeShopBtn, 76, 38, 120, 42)

	local rerollShopBtn = Instance.new("TextButton")
	rerollShopBtn.Name = "RerollShopBtn"
	rerollShopBtn.Size = UDim2.new(0.30, 0, 0, 40)
	rerollShopBtn.BackgroundColor3 = Color3.fromRGB(78, 56, 128)
	rerollShopBtn.BorderSizePixel = 0
	rerollShopBtn.Text = "Reroll (35 Oro)"
	rerollShopBtn.TextColor3 = Color3.fromRGB(245, 235, 255)
	rerollShopBtn.Font = Enum.Font.GothamBold
	rerollShopBtn.TextSize = 12
	rerollShopBtn.ZIndex = 22
	rerollShopBtn.Selectable = true
	rerollShopBtn.Visible = false
	rerollShopBtn.Parent = shopFooter
	rerollShopBtn:AddTag("HudInteractive")
	addCorner(rerollShopBtn, 9)
	addSizeConstraint(rerollShopBtn, 110, 38, 185, 42)

	local nextRoundBtn = Instance.new("TextButton")
	nextRoundBtn.Name = "NextRoundBtn"
	nextRoundBtn.Size = UDim2.new(0.42, 0, 0, 40)
	nextRoundBtn.BackgroundColor3 = Color3.fromRGB(55, 200, 130)
	nextRoundBtn.BorderSizePixel = 0
	nextRoundBtn.Text = "Siguiente Sala  →"
	nextRoundBtn.TextColor3 = Color3.fromRGB(15, 25, 20)
	nextRoundBtn.Font = Enum.Font.GothamBold
	nextRoundBtn.TextSize = 14
	nextRoundBtn.ZIndex = 22
	nextRoundBtn.Selectable = true
	nextRoundBtn.Parent = shopFooter
	nextRoundBtn:AddTag("NextRoundBtn")
	addCorner(nextRoundBtn, 9)
	addSizeConstraint(nextRoundBtn, 145, 38, 280, 42)

	local function closeMerchantPanel()
		merchantOpen = false
		shopFrame.Visible = false
	end

	closeShopTopBtn.Activated:Connect(closeMerchantPanel)
	closeShopBtn.Activated:Connect(closeMerchantPanel)

	rerollShopBtn.Activated:Connect(function()
		if callbacks.OnRerollShop then
			callbacks.OnRerollShop()
		end
	end)

	nextRoundBtn.Activated:Connect(function()
		closeMerchantPanel()
		callbacks.OnNextRound()
	end)

	local function rebuildShopCards()
		augmentsContainer:ClearAllChildren()
		itemsContainer:ClearAllChildren()
		shopGoldLbl.Text = "Oro: " .. tostring(currentGold)
		if currentShopOffer and currentShopOffer.RerollCost ~= nil then
			local left = currentShopOffer.RerollsRemaining or 0
			local cost = currentShopOffer.RerollCost
			rerollShopBtn.Visible = true
			rerollShopBtn.Text = if left > 0
				then string.format("Reroll (%d Oro) [%d]", cost, left)
				else "Sin Rerolls"
			local canReroll = left > 0 and currentGold >= cost
			rerollShopBtn.Active = canReroll
			rerollShopBtn.BackgroundColor3 = if canReroll
				then Color3.fromRGB(88, 58, 148)
				else Color3.fromRGB(48, 42, 62)
		else
			rerollShopBtn.Visible = false
		end

		local specialsLayout = Instance.new("UIListLayout")
		specialsLayout.FillDirection = Enum.FillDirection.Horizontal
		specialsLayout.HorizontalFlex = Enum.UIFlexAlignment.Fill
		specialsLayout.SortOrder = Enum.SortOrder.LayoutOrder
		specialsLayout.Padding = UDim.new(0, 10)
		specialsLayout.Parent = augmentsContainer

		local itemLayout = Instance.new("UIListLayout")
		itemLayout.FillDirection = Enum.FillDirection.Horizontal
		itemLayout.SortOrder = Enum.SortOrder.LayoutOrder
		itemLayout.Padding = UDim.new(0, 10)
		itemLayout.Parent = itemsContainer

		local offer = currentShopOffer
		local purchasedKeys: { [string]: boolean } = if offer and offer.PurchasedKeys then offer.PurchasedKeys else {}

		-- Tarjeta 1: 1 Aumento aleatorio del héroe
		local augId = if offer then offer.AugmentId else nil
		local augDef = if typeof(augId) == "string" then Augments.ById[augId] else nil
		local augCard = Instance.new("TextButton")
		augCard.LayoutOrder = 1
		augCard.Size = UDim2.new(0, 0, 1, 0)
		augCard.BorderSizePixel = 0
		augCard.Text = ""
		augCard.ZIndex = 22
		augCard.Parent = augmentsContainer
		addCorner(augCard, 10)

		if augDef then
			local bought = purchasedKeys[augDef.Id] == true
			local canAfford = currentGold >= augDef.ShopCostGold and not bought
			augCard.BackgroundColor3 = if bought
				then Color3.fromRGB(34, 56, 44)
				elseif canAfford then Color3.fromRGB(48, 34, 76)
				else Color3.fromRGB(30, 26, 44)
			augCard.AutoButtonColor = canAfford
			augCard.Selectable = true
			addStroke(augCard, T.AccentPurple, 1.4, if bought then 0.15 else 0.3)

			local badge = Instance.new("TextLabel")
			badge.Size = UDim2.new(1, -16, 0, 16)
			badge.Position = UDim2.fromOffset(8, 6)
			badge.BackgroundTransparency = 1
			badge.TextXAlignment = Enum.TextXAlignment.Left
			badge.Text = "AUMENTO DE HÉROE"
			badge.TextColor3 = Color3.fromRGB(206, 162, 255)
			badge.Font = Enum.Font.GothamBold
			badge.TextSize = 10
			badge.ZIndex = 23
			badge.Parent = augCard

			local t = Instance.new("TextLabel")
			t.Size = UDim2.new(1, -16, 0, 20)
			t.Position = UDim2.fromOffset(8, 22)
			t.BackgroundTransparency = 1
			t.TextXAlignment = Enum.TextXAlignment.Left
			t.Text = augDef.Name
			t.TextColor3 = Color3.fromRGB(245, 238, 255)
			t.Font = Enum.Font.GothamBold
			t.TextSize = 13
			t.TextTruncate = Enum.TextTruncate.AtEnd
			t.ZIndex = 23
			t.Parent = augCard

			local d = Instance.new("TextLabel")
			d.Size = UDim2.new(1, -16, 1, -68)
			d.Position = UDim2.fromOffset(8, 44)
			d.BackgroundTransparency = 1
			d.TextXAlignment = Enum.TextXAlignment.Left
			d.TextYAlignment = Enum.TextYAlignment.Top
			d.Text = augDef.Description
			d.TextWrapped = true
			d.TextColor3 = Color3.fromRGB(208, 205, 232)
			d.Font = Enum.Font.Gotham
			d.TextSize = 11
			d.ZIndex = 23
			d.Parent = augCard

			local p = Instance.new("TextLabel")
			p.AnchorPoint = Vector2.new(0.5, 1)
			p.Position = UDim2.new(0.5, 0, 1, -6)
			p.Size = UDim2.new(1, -16, 0, 20)
			p.BackgroundTransparency = 1
			p.TextXAlignment = Enum.TextXAlignment.Right
			p.Text = if bought then "COMPRADO" else tostring(augDef.ShopCostGold) .. " Oro"
			p.TextColor3 = if bought then T.HealthFill elseif canAfford then T.GoldText else Color3.fromRGB(165, 150, 125)
			p.Font = Enum.Font.GothamBold
			p.TextSize = 13
			p.ZIndex = 23
			p.Parent = augCard

			if not bought then
				augCard.Activated:Connect(function()
					callbacks.OnBuyItem(augDef.Id)
				end)
			end
		else
			augCard.BackgroundColor3 = Color3.fromRGB(28, 34, 38)
			augCard.AutoButtonColor = false
			augCard.Selectable = false
			addStroke(augCard, Color3.fromRGB(80, 95, 105), 1, 0.5)

			local emptyLbl = Instance.new("TextLabel")
			emptyLbl.Size = UDim2.new(1, -16, 1, -12)
			emptyLbl.Position = UDim2.fromOffset(8, 6)
			emptyLbl.BackgroundTransparency = 1
			emptyLbl.Text = "Todos los aumentos adquiridos"
			emptyLbl.TextWrapped = true
			emptyLbl.TextColor3 = Color3.fromRGB(165, 210, 185)
			emptyLbl.Font = Enum.Font.GothamBold
			emptyLbl.TextSize = 12
			emptyLbl.ZIndex = 23
			emptyLbl.Parent = augCard
		end

		-- Tarjeta 2: Vida Extra (Corazón Dimensional)
		local extraCost = if offer then offer.ExtraLifeCost else 220
		local curLives = if offer then offer.ExtraLives else currentExtraLives
		local maxLives = if offer then offer.MaxExtraLives else 3
		local atMaxLives = curLives >= maxLives
		local lifeBoughtThisPhase = offer ~= nil and offer.PurchasedKeys ~= nil and offer.PurchasedKeys[EXTRA_LIFE_ITEM_ID] == true
		local lifeUnavailable = atMaxLives or lifeBoughtThisPhase
		local canBuyLife = currentGold >= extraCost and not lifeUnavailable

		local lifeCard = Instance.new("TextButton")
		lifeCard.LayoutOrder = 2
		lifeCard.Size = UDim2.new(0, 0, 1, 0)
		lifeCard.BackgroundColor3 = if lifeUnavailable
			then Color3.fromRGB(34, 52, 46)
			elseif canBuyLife then Color3.fromRGB(64, 28, 44)
			else Color3.fromRGB(34, 24, 32)
		lifeCard.BorderSizePixel = 0
		lifeCard.Text = ""
		lifeCard.AutoButtonColor = canBuyLife
		lifeCard.ZIndex = 22
		lifeCard.Selectable = not lifeUnavailable
		lifeCard.Parent = augmentsContainer
		addCorner(lifeCard, 10)
		addStroke(lifeCard, Color3.fromRGB(255, 105, 145), 1.4, if lifeUnavailable then 0.25 else 0.3)

		local lifeBadge = Instance.new("TextLabel")
		lifeBadge.Size = UDim2.new(1, -16, 0, 16)
		lifeBadge.Position = UDim2.fromOffset(8, 6)
		lifeBadge.BackgroundTransparency = 1
		lifeBadge.TextXAlignment = Enum.TextXAlignment.Left
		lifeBadge.Text = string.format("RESURRECCIÓN  ·  %d / %d", curLives, maxLives)
		lifeBadge.TextColor3 = Color3.fromRGB(255, 155, 185)
		lifeBadge.Font = Enum.Font.GothamBold
		lifeBadge.TextSize = 10
		lifeBadge.ZIndex = 23
		lifeBadge.Parent = lifeCard

		local lifeTitle = Instance.new("TextLabel")
		lifeTitle.Size = UDim2.new(1, -16, 0, 20)
		lifeTitle.Position = UDim2.fromOffset(8, 22)
		lifeTitle.BackgroundTransparency = 1
		lifeTitle.TextXAlignment = Enum.TextXAlignment.Left
		lifeTitle.Text = "Vida Extra (Corazón Dimensional)"
		lifeTitle.TextColor3 = Color3.fromRGB(255, 238, 244)
		lifeTitle.Font = Enum.Font.GothamBold
		lifeTitle.TextSize = 13
		lifeTitle.TextTruncate = Enum.TextTruncate.AtEnd
		lifeTitle.ZIndex = 23
		lifeTitle.Parent = lifeCard

		local lifeDesc = Instance.new("TextLabel")
		lifeDesc.Size = UDim2.new(1, -16, 1, -68)
		lifeDesc.Position = UDim2.fromOffset(8, 44)
		lifeDesc.BackgroundTransparency = 1
		lifeDesc.TextXAlignment = Enum.TextXAlignment.Left
		lifeDesc.TextYAlignment = Enum.TextYAlignment.Top
		lifeDesc.Text = "Si caes a 0 HP, revives automáticamente con 50% de vida y 2.5 s de invulnerabilidad."
		lifeDesc.TextWrapped = true
		lifeDesc.TextColor3 = Color3.fromRGB(230, 208, 218)
		lifeDesc.Font = Enum.Font.Gotham
		lifeDesc.TextSize = 11
		lifeDesc.ZIndex = 23
		lifeDesc.Parent = lifeCard

		local lifePrice = Instance.new("TextLabel")
		lifePrice.AnchorPoint = Vector2.new(0.5, 1)
		lifePrice.Position = UDim2.new(0.5, 0, 1, -6)
		lifePrice.Size = UDim2.new(1, -16, 0, 20)
		lifePrice.BackgroundTransparency = 1
		lifePrice.TextXAlignment = Enum.TextXAlignment.Right
		lifePrice.Text = if atMaxLives
			then "MÁXIMO"
			elseif lifeBoughtThisPhase then "AGOTADA (1/TIENDA)"
			else tostring(extraCost) .. " Oro"
		lifePrice.TextColor3 = if lifeUnavailable then T.HealthFill elseif canBuyLife then T.GoldText else Color3.fromRGB(165, 150, 125)
		lifePrice.Font = Enum.Font.GothamBold
		lifePrice.TextSize = 13
		lifePrice.ZIndex = 23
		lifePrice.Parent = lifeCard

		if not lifeUnavailable then
			lifeCard.Activated:Connect(function()
				callbacks.OnBuyItem(EXTRA_LIFE_ITEM_ID)
			end)
		end

		-- Tarjeta 3: Pacto de Sangre (+1 Vida más barata con maldición)
		if offer and offer.BloodPactCost ~= nil then
			local pactCost = offer.BloodPactCost
			local pactBought = offer.BloodPactPurchased == true
			local pactUnavailable = pactBought or atMaxLives
			local canBuyPact = currentGold >= pactCost and not pactUnavailable

			local pactCard = Instance.new("TextButton")
			pactCard.LayoutOrder = 3
			pactCard.Size = UDim2.new(0, 0, 1, 0)
			pactCard.BackgroundColor3 = if pactUnavailable
				then Color3.fromRGB(36, 30, 36)
				elseif canBuyPact then Color3.fromRGB(78, 22, 34)
				else Color3.fromRGB(38, 22, 28)
			pactCard.BorderSizePixel = 0
			pactCard.Text = ""
			pactCard.AutoButtonColor = canBuyPact
			pactCard.ZIndex = 22
			pactCard.Selectable = not pactUnavailable
			pactCard.Parent = augmentsContainer
			addCorner(pactCard, 10)
			addStroke(pactCard, Color3.fromRGB(255, 65, 95), 1.4, if pactUnavailable then 0.5 else 0.25)

			local pBadge = Instance.new("TextLabel")
			pBadge.Size = UDim2.new(1, -16, 0, 16)
			pBadge.Position = UDim2.fromOffset(8, 6)
			pBadge.BackgroundTransparency = 1
			pBadge.TextXAlignment = Enum.TextXAlignment.Left
			pBadge.Text = "PACTO CORRUPTO"
			pBadge.TextColor3 = Color3.fromRGB(255, 110, 130)
			pBadge.Font = Enum.Font.GothamBold
			pBadge.TextSize = 10
			pBadge.ZIndex = 23
			pBadge.Parent = pactCard

			local pTitle = Instance.new("TextLabel")
			pTitle.Size = UDim2.new(1, -16, 0, 20)
			pTitle.Position = UDim2.fromOffset(8, 22)
			pTitle.BackgroundTransparency = 1
			pTitle.TextXAlignment = Enum.TextXAlignment.Left
			pTitle.Text = "Pacto de Sangre (+1 Vida)"
			pTitle.TextColor3 = Color3.fromRGB(255, 232, 236)
			pTitle.Font = Enum.Font.GothamBold
			pTitle.TextSize = 12
			pTitle.TextTruncate = Enum.TextTruncate.AtEnd
			pTitle.ZIndex = 23
			pTitle.Parent = pactCard

			local pDesc = Instance.new("TextLabel")
			pDesc.Size = UDim2.new(1, -16, 1, -68)
			pDesc.Position = UDim2.fromOffset(8, 44)
			pDesc.BackgroundTransparency = 1
			pDesc.TextXAlignment = Enum.TextXAlignment.Left
			pDesc.TextYAlignment = Enum.TextYAlignment.Top
			pDesc.Text = "+1 Vida Extra a cambio de una maldición (-HP máx. o -Daño) por el resto de la run."
			pDesc.TextWrapped = true
			pDesc.TextColor3 = Color3.fromRGB(235, 200, 210)
			pDesc.Font = Enum.Font.Gotham
			pDesc.TextSize = 10
			pDesc.ZIndex = 23
			pDesc.Parent = pactCard

			local pPrice = Instance.new("TextLabel")
			pPrice.AnchorPoint = Vector2.new(0.5, 1)
			pPrice.Position = UDim2.new(0.5, 0, 1, -6)
			pPrice.Size = UDim2.new(1, -16, 0, 20)
			pPrice.BackgroundTransparency = 1
			pPrice.TextXAlignment = Enum.TextXAlignment.Right
			pPrice.Text = if atMaxLives
				then "MÁXIMO"
				elseif pactBought then "SELLADO"
				else tostring(pactCost) .. " Oro"
			pPrice.TextColor3 = if pactUnavailable then Color3.fromRGB(160, 130, 140) elseif canBuyPact then T.GoldText else Color3.fromRGB(165, 150, 125)
			pPrice.Font = Enum.Font.GothamBold
			pPrice.TextSize = 13
			pPrice.ZIndex = 23
			pPrice.Parent = pactCard

			if not pactUnavailable then
				pactCard.Activated:Connect(function()
					callbacks.OnBuyItem("BloodPactLife")
				end)
			end
		end

		-- Tarjeta 4 (Co-op): Sello de Rescate cuando hay aliados en modo espectador
		if offer and (offer.DownedAlliesCount or 0) > 0 and offer.CoopRescueCost ~= nil then
			local rescueCost = offer.CoopRescueCost
			local canRescue = currentGold >= rescueCost
			local rescueCard = Instance.new("TextButton")
			rescueCard.LayoutOrder = 4
			rescueCard.Size = UDim2.new(0, 0, 1, 0)
			rescueCard.BackgroundColor3 = if canRescue then Color3.fromRGB(32, 74, 72) else Color3.fromRGB(28, 40, 42)
			rescueCard.BorderSizePixel = 0
			rescueCard.Text = ""
			rescueCard.AutoButtonColor = canRescue
			rescueCard.ZIndex = 22
			rescueCard.Selectable = true
			rescueCard.Parent = augmentsContainer
			addCorner(rescueCard, 10)
			addStroke(rescueCard, Color3.fromRGB(95, 235, 210), 1.4, 0.25)

			local rBadge = Instance.new("TextLabel")
			rBadge.Size = UDim2.new(1, -16, 0, 16)
			rBadge.Position = UDim2.fromOffset(8, 6)
			rBadge.BackgroundTransparency = 1
			rBadge.TextXAlignment = Enum.TextXAlignment.Left
			rBadge.Text = string.format("CO-OP · %d CAÍDO(S)", offer.DownedAlliesCount or 1)
			rBadge.TextColor3 = Color3.fromRGB(130, 245, 225)
			rBadge.Font = Enum.Font.GothamBold
			rBadge.TextSize = 10
			rBadge.ZIndex = 23
			rBadge.Parent = rescueCard

			local rTitle = Instance.new("TextLabel")
			rTitle.Size = UDim2.new(1, -16, 0, 20)
			rTitle.Position = UDim2.fromOffset(8, 22)
			rTitle.BackgroundTransparency = 1
			rTitle.TextXAlignment = Enum.TextXAlignment.Left
			rTitle.Text = "Sello de Rescate"
			rTitle.TextColor3 = Color3.fromRGB(235, 255, 250)
			rTitle.Font = Enum.Font.GothamBold
			rTitle.TextSize = 13
			rTitle.ZIndex = 23
			rTitle.Parent = rescueCard

			local rDesc = Instance.new("TextLabel")
			rDesc.Size = UDim2.new(1, -16, 1, -68)
			rDesc.Position = UDim2.fromOffset(8, 44)
			rDesc.BackgroundTransparency = 1
			rDesc.TextXAlignment = Enum.TextXAlignment.Left
			rDesc.TextYAlignment = Enum.TextYAlignment.Top
			rDesc.Text = "Revive con 1 vida y 85% HP a un aliado caído."
			rDesc.TextWrapped = true
			rDesc.TextColor3 = Color3.fromRGB(205, 236, 230)
			rDesc.Font = Enum.Font.Gotham
			rDesc.TextSize = 10
			rDesc.ZIndex = 23
			rDesc.Parent = rescueCard

			local rPrice = Instance.new("TextLabel")
			rPrice.AnchorPoint = Vector2.new(0.5, 1)
			rPrice.Position = UDim2.new(0.5, 0, 1, -6)
			rPrice.Size = UDim2.new(1, -16, 0, 20)
			rPrice.BackgroundTransparency = 1
			rPrice.TextXAlignment = Enum.TextXAlignment.Right
			rPrice.Text = tostring(rescueCost) .. " Oro"
			rPrice.TextColor3 = if canRescue then T.GoldText else Color3.fromRGB(165, 150, 125)
			rPrice.Font = Enum.Font.GothamBold
			rPrice.TextSize = 13
			rPrice.ZIndex = 23
			rPrice.Parent = rescueCard

			rescueCard.Activated:Connect(function()
				callbacks.OnBuyItem("CoopRescue")
			end)
		end

		-- Fila de 4 ítems aleatorios sorteados para esta fase
		local offerItemIds = if offer then offer.ItemIds else {}
		for idx, itemId in ipairs(offerItemIds) do
			local item = Items[itemId]
			if item then
				local bought = purchasedKeys[itemId] == true
				local canAfford = currentGold >= item.ShopCostGold and not bought
				local rarity = item.Rarity or "Common"
				local rarityColor = RARITY_COLORS[rarity] or T.AccentBlue
				local rarityLabel = RARITY_LABELS[rarity] or "COMÚN"

				local card = Instance.new("TextButton")
				card.LayoutOrder = idx
				card.Size = UDim2.new(0, 172, 1, -6)
				card.BackgroundColor3 = if bought
					then Color3.fromRGB(34, 56, 44)
					elseif canAfford then Color3.fromRGB(32, 38, 60)
					else Color3.fromRGB(24, 26, 38)
				card.BorderSizePixel = 0
				card.Text = ""
				card.AutoButtonColor = canAfford
				card.ZIndex = 22
				card.Selectable = true
				card.Parent = itemsContainer
				addCorner(card, 10)
				addStroke(card, rarityColor, 1.3, if bought then 0.2 else 0.32)

				local rLbl = Instance.new("TextLabel")
				rLbl.Size = UDim2.new(1, -12, 0, 14)
				rLbl.Position = UDim2.fromOffset(6, 5)
				rLbl.BackgroundTransparency = 1
				rLbl.TextXAlignment = Enum.TextXAlignment.Left
				rLbl.Text = rarityLabel
				rLbl.TextColor3 = rarityColor
				rLbl.Font = Enum.Font.GothamBold
				rLbl.TextSize = 10
				rLbl.ZIndex = 23
				rLbl.Parent = card

				local t = Instance.new("TextLabel")
				t.Size = UDim2.new(1, -12, 0, 28)
				t.Position = UDim2.fromOffset(6, 19)
				t.BackgroundTransparency = 1
				t.TextXAlignment = Enum.TextXAlignment.Left
				t.TextYAlignment = Enum.TextYAlignment.Top
				t.Text = item.Name
				t.TextWrapped = true
				t.TextColor3 = Color3.fromRGB(242, 246, 255)
				t.Font = Enum.Font.GothamBold
				t.TextSize = 12
				t.ZIndex = 23
				t.Parent = card

				local src = Instance.new("TextLabel")
				src.Size = UDim2.new(1, -12, 0, 14)
				src.Position = UDim2.fromOffset(6, 47)
				src.BackgroundTransparency = 1
				src.TextXAlignment = Enum.TextXAlignment.Left
				src.Text = item.AnimeInspiration
				src.TextColor3 = Color3.fromRGB(152, 166, 198)
				src.Font = Enum.Font.Gotham
				src.TextSize = 10
				src.TextTruncate = Enum.TextTruncate.AtEnd
				src.ZIndex = 23
				src.Parent = card

				local d = Instance.new("TextLabel")
				d.Size = UDim2.new(1, -12, 1, -86)
				d.Position = UDim2.fromOffset(6, 62)
				d.BackgroundTransparency = 1
				d.TextXAlignment = Enum.TextXAlignment.Left
				d.TextYAlignment = Enum.TextYAlignment.Top
				d.Text = item.Description
				d.TextWrapped = true
				d.TextColor3 = Color3.fromRGB(198, 208, 232)
				d.Font = Enum.Font.Gotham
				d.TextSize = 10
				d.ZIndex = 23
				d.Parent = card

				local p = Instance.new("TextLabel")
				p.AnchorPoint = Vector2.new(0.5, 1)
				p.Position = UDim2.new(0.5, 0, 1, -5)
				p.Size = UDim2.new(1, -12, 0, 18)
				p.BackgroundTransparency = 1
				p.TextXAlignment = Enum.TextXAlignment.Right
				p.Text = if bought then "COMPRADO" else tostring(item.ShopCostGold) .. " Oro"
				p.TextColor3 = if bought then T.HealthFill elseif canAfford then T.GoldText else Color3.fromRGB(165, 150, 125)
				p.Font = Enum.Font.GothamBold
				p.TextSize = 13
				p.ZIndex = 23
				p.Parent = card

				if not bought then
					card.Activated:Connect(function()
						callbacks.OnBuyItem(item.Id)
					end)
				end
			end
		end
	end

	--------------------------------------------------------------------
	-- 8. MODAL DE VICTORIA / DERROTA RESPONSIVO
	--------------------------------------------------------------------
	local noticeFrame = Instance.new("Frame")
	noticeFrame.Name = "OutcomeModal"
	noticeFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	noticeFrame.Position = UDim2.fromScale(0.5, 0.5)
	noticeFrame.Size = UDim2.fromScale(0.75, 0.5)
	noticeFrame.BackgroundColor3 = Color3.fromRGB(28, 18, 30)
	noticeFrame.BorderSizePixel = 0
	noticeFrame.Visible = false
	noticeFrame.ZIndex = 25
	noticeFrame.Parent = safeRoot
	addCorner(noticeFrame, 14)
	addStroke(noticeFrame, T.AccentPrimary, 1.5, 0.3)
	addSizeConstraint(noticeFrame, 280, 180, 430, 215)
	addPadding(noticeFrame, 14, 14, 16, 16)

	local noticeText = Instance.new("TextLabel")
	noticeText.Size = UDim2.new(1, 0, 1, -54)
	noticeText.BackgroundTransparency = 1
	noticeText.TextColor3 = Color3.fromRGB(255, 235, 235)
	noticeText.Font = Enum.Font.GothamBold
	noticeText.TextSize = 15
	noticeText.TextWrapped = true
	noticeText.ZIndex = 26
	noticeText.Parent = noticeFrame

	local closeNoticeBtn = Instance.new("TextButton")
	closeNoticeBtn.AnchorPoint = Vector2.new(0.5, 1)
	closeNoticeBtn.Position = UDim2.fromScale(0.5, 1)
	closeNoticeBtn.Size = UDim2.fromOffset(190, 42)
	closeNoticeBtn.BackgroundColor3 = T.AccentPrimary
	closeNoticeBtn.BorderSizePixel = 0
	closeNoticeBtn.Text = "Continuar en Lobby"
	closeNoticeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeNoticeBtn.Font = Enum.Font.GothamBold
	closeNoticeBtn.TextSize = 15
	closeNoticeBtn.ZIndex = 26
	closeNoticeBtn.Selectable = true
	closeNoticeBtn.Parent = noticeFrame
	closeNoticeBtn:AddTag("PrimaryBtn")
	addCorner(closeNoticeBtn, 9)

	closeNoticeBtn.Activated:Connect(function()
		noticeFrame.Visible = false
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = nil
		end
	end)

	--------------------------------------------------------------------
	-- 8B. MODAL DE LA GRIETA EN 2 PASOS (MAPA -> HÉROE + SKIN)
	--------------------------------------------------------------------
	local RARITY_LABELS: { [string]: string } = {
		Rare = "Raro",
		Epic = "Épico",
		Legendary = "Legendario",
		Mythic = "Mítico",
	}

	local riftBackdrop = Instance.new("Frame")
	riftBackdrop.Name = "RiftSelectorBackdrop"
	riftBackdrop.Size = UDim2.fromScale(1, 1)
	riftBackdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	riftBackdrop.BackgroundTransparency = 0.45
	riftBackdrop.BorderSizePixel = 0
	riftBackdrop.Active = true
	riftBackdrop.Visible = false
	riftBackdrop.ZIndex = 22
	riftBackdrop.Parent = screenGui

	local riftModal = Instance.new("Frame")
	riftModal.Name = "RiftSelectorModal"
	riftModal.AnchorPoint = Vector2.new(0.5, 0.5)
	riftModal.Position = UDim2.fromScale(0.5, 0.5)
	riftModal.Size = UDim2.fromScale(0.86, 0.84)
	riftModal.BackgroundColor3 = Color3.fromRGB(18, 18, 32)
	riftModal.BackgroundTransparency = 0.04
	riftModal.BorderSizePixel = 0
	riftModal.Visible = false
	riftModal.ZIndex = 24
	riftModal.Parent = riftBackdrop
	addCorner(riftModal, 14)
	addStroke(riftModal, T.AccentPrimary, 1.5, 0.25)
	addSizeConstraint(riftModal, 300, 260, 680, 470)
	addPadding(riftModal, 12, 12, 14, 14)

	local riftStep: "Map" | "Hero" = "Map"
	local riftRunActive = false
	local pendingUniverseId: Types.UniverseId = currentUniverseId
	local pendingArcId: string = "BC_Arc1_Elves"
	local pendingDifficultyId: RoguelikeConfig.DifficultyId = "Normal"
	local pendingCharId: string = currentCharId
	local pendingSkinId: string = currentSkinId

	-- Cabecera del modal de la Grieta
	local riftHeader = Instance.new("Frame")
	riftHeader.Name = "RiftHeader"
	riftHeader.Size = UDim2.new(1, 0, 0, 46)
	riftHeader.BackgroundTransparency = 1
	riftHeader.ZIndex = 25
	riftHeader.Parent = riftModal

	local riftTitleLbl = Instance.new("TextLabel")
	riftTitleLbl.Size = UDim2.new(1, -46, 0, 24)
	riftTitleLbl.BackgroundTransparency = 1
	riftTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	riftTitleLbl.Text = "GRIETA DIMENSIONAL — Paso 1/2: Elige el Mapa"
	riftTitleLbl.TextColor3 = Color3.fromRGB(240, 232, 255)
	riftTitleLbl.Font = Enum.Font.GothamBold
	riftTitleLbl.TextSize = 15
	riftTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	riftTitleLbl.ZIndex = 25
	riftTitleLbl.Parent = riftHeader

	local riftSubtitleLbl = Instance.new("TextLabel")
	riftSubtitleLbl.Position = UDim2.fromOffset(0, 24)
	riftSubtitleLbl.Size = UDim2.new(1, -46, 0, 20)
	riftSubtitleLbl.BackgroundTransparency = 1
	riftSubtitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	riftSubtitleLbl.Text = "Selecciona la dimensión a la que deseas entrar."
	riftSubtitleLbl.TextColor3 = Color3.fromRGB(175, 185, 220)
	riftSubtitleLbl.Font = Enum.Font.Gotham
	riftSubtitleLbl.TextSize = 12
	riftSubtitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	riftSubtitleLbl.ZIndex = 25
	riftSubtitleLbl.Parent = riftHeader

	local riftCloseBtn = Instance.new("TextButton")
	riftCloseBtn.Name = "RiftCloseBtn"
	riftCloseBtn.AnchorPoint = Vector2.new(1, 0)
	riftCloseBtn.Position = UDim2.fromScale(1, 0)
	riftCloseBtn.Size = UDim2.fromOffset(40, 36)
	riftCloseBtn.BackgroundColor3 = T.CardBackground
	riftCloseBtn.BorderSizePixel = 0
	riftCloseBtn.Text = "✕"
	riftCloseBtn.TextColor3 = Color3.fromRGB(235, 235, 250)
	riftCloseBtn.Font = Enum.Font.GothamBold
	riftCloseBtn.TextSize = 15
	riftCloseBtn.Selectable = true
	riftCloseBtn.ZIndex = 26
	riftCloseBtn.Parent = riftHeader
	riftCloseBtn:AddTag("HudInteractive")
	addCorner(riftCloseBtn, 8)
	addStroke(riftCloseBtn, Color3.fromRGB(95, 90, 145), 1, 0.4)

	-- Paso 1: Contenedor de selección de mapa (universo)
	local mapStepContainer = Instance.new("Frame")
	mapStepContainer.Name = "MapStepContainer"
	mapStepContainer.Position = UDim2.fromOffset(0, 52)
	mapStepContainer.Size = UDim2.new(1, 0, 1, -52)
	mapStepContainer.BackgroundTransparency = 1
	mapStepContainer.Visible = true
	mapStepContainer.ZIndex = 25
	mapStepContainer.Parent = riftModal

	local mapListScroll = Instance.new("ScrollingFrame")
	mapListScroll.Name = "MapListScroll"
	mapListScroll.Size = UDim2.new(1, 0, 1, -52)
	mapListScroll.BackgroundTransparency = 1
	mapListScroll.BorderSizePixel = 0
	mapListScroll.ScrollBarThickness = 5
	mapListScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	mapListScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	mapListScroll.CanvasSize = UDim2.new()
	mapListScroll.ZIndex = 25
	mapListScroll.Parent = mapStepContainer

	local mapListLayout = Instance.new("UIListLayout")
	mapListLayout.FillDirection = Enum.FillDirection.Vertical
	mapListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	mapListLayout.Padding = UDim.new(0, 8)
	mapListLayout.Parent = mapListScroll

	-- Selector compacto de Arco (cuando el universo tiene arcos) y Dificultad en el Paso 1
	local arcSection = Instance.new("Frame")
	arcSection.Name = "ArcSelectorSection"
	arcSection.LayoutOrder = 100
	arcSection.Size = UDim2.new(1, 0, 0, 62)
	arcSection.BackgroundTransparency = 1
	arcSection.Visible = false
	arcSection.ZIndex = 25
	arcSection.Parent = mapListScroll

	local arcTitleLbl = Instance.new("TextLabel")
	arcTitleLbl.Size = UDim2.new(1, 0, 0, 18)
	arcTitleLbl.BackgroundTransparency = 1
	arcTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	arcTitleLbl.Text = "ARCO DE LA HISTORIA (Black Clover)"
	arcTitleLbl.TextColor3 = Color3.fromRGB(235, 195, 120)
	arcTitleLbl.Font = Enum.Font.GothamBold
	arcTitleLbl.TextSize = 11
	arcTitleLbl.ZIndex = 26
	arcTitleLbl.Parent = arcSection

	local arcRow = Instance.new("Frame")
	arcRow.Position = UDim2.fromOffset(0, 22)
	arcRow.Size = UDim2.new(1, 0, 0, 36)
	arcRow.BackgroundTransparency = 1
	arcRow.ZIndex = 25
	arcRow.Parent = arcSection

	local arcRowLayout = Instance.new("UIListLayout")
	arcRowLayout.FillDirection = Enum.FillDirection.Horizontal
	arcRowLayout.Padding = UDim.new(0, 6)
	arcRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	arcRowLayout.Parent = arcRow

	local diffSection = Instance.new("Frame")
	diffSection.Name = "DifficultySelectorSection"
	diffSection.LayoutOrder = 101
	diffSection.Size = UDim2.new(1, 0, 0, 58)
	diffSection.BackgroundTransparency = 1
	diffSection.ZIndex = 25
	diffSection.Parent = mapListScroll

	local diffTitleLbl = Instance.new("TextLabel")
	diffTitleLbl.Size = UDim2.new(1, 0, 0, 18)
	diffTitleLbl.BackgroundTransparency = 1
	diffTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	diffTitleLbl.Text = "DIFICULTAD DE LA RUN"
	diffTitleLbl.TextColor3 = Color3.fromRGB(165, 220, 255)
	diffTitleLbl.Font = Enum.Font.GothamBold
	diffTitleLbl.TextSize = 11
	diffTitleLbl.ZIndex = 26
	diffTitleLbl.Parent = diffSection

	local diffRow = Instance.new("Frame")
	diffRow.Position = UDim2.fromOffset(0, 22)
	diffRow.Size = UDim2.new(1, 0, 0, 32)
	diffRow.BackgroundTransparency = 1
	diffRow.ZIndex = 25
	diffRow.Parent = diffSection

	local diffRowLayout = Instance.new("UIListLayout")
	diffRowLayout.FillDirection = Enum.FillDirection.Horizontal
	diffRowLayout.Padding = UDim.new(0, 6)
	diffRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	diffRowLayout.Parent = diffRow

	local arcBtns: { [string]: { Button: TextButton, Stroke: UIStroke, Label: string } } = {}
	local diffBtns: { [string]: { Button: TextButton, Stroke: UIStroke, Label: string } } = {}

	local function refreshDiffHighlights()
		for diffId, ref in pairs(diffBtns) do
			local selected = (diffId == pendingDifficultyId)
			ref.Button.BackgroundColor3 = if selected then Color3.fromRGB(48, 86, 118) else T.CardBackground
			ref.Stroke.Transparency = if selected then 0.05 else 0.55
			ref.Button.Text = if selected then ("✓ " .. ref.Label) else ref.Label
		end
	end

	local function refreshArcHighlights()
		for arcId, ref in pairs(arcBtns) do
			local selected = (arcId == pendingArcId)
			ref.Button.BackgroundColor3 = if selected then Color3.fromRGB(98, 52, 72) else T.CardBackground
			ref.Stroke.Transparency = if selected then 0.05 else 0.55
			ref.Button.Text = if selected then ("✓ " .. ref.Label) else ref.Label
		end
	end

	local function rebuildArcButtons(universeId: Types.UniverseId)
		for _, ref in pairs(arcBtns) do
			ref.Button:Destroy()
		end
		table.clear(arcBtns)
		local uDef = Universes[universeId]
		if not uDef or not uDef.Arcs or #uDef.Arcs == 0 then
			arcSection.Visible = false
			pendingArcId = ""
			return
		end
		arcSection.Visible = true
		arcTitleLbl.Text = string.format("ARCO DE LA HISTORIA (%s)", uDef.DisplayName)
		local validPending = false
		for _, arc in ipairs(uDef.Arcs) do
			if arc.Id == pendingArcId then
				validPending = true
				break
			end
		end
		if not validPending then
			pendingArcId = uDef.Arcs[1].Id
		end
		local count = #uDef.Arcs
		for idx, arc in ipairs(uDef.Arcs) do
			local btn = Instance.new("TextButton")
			btn.Name = "Arc_" .. arc.Id
			btn.LayoutOrder = idx
			btn.Size = UDim2.new(1 / count, -4, 1, 0)
			btn.BackgroundColor3 = T.CardBackground
			btn.BorderSizePixel = 0
			btn.Text = arc.DisplayName
			btn.TextColor3 = Color3.fromRGB(248, 240, 232)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 11
			btn.TextWrapped = true
			btn.Selectable = true
			btn.ZIndex = 26
			btn.Parent = arcRow
			btn:AddTag("HudInteractive")
			addCorner(btn, 7)
			local stroke = addStroke(btn, uDef.AccentNeonColor, 1.4, 0.55)
			local arcId = arc.Id
			btn.Activated:Connect(function()
				pendingArcId = arcId
				refreshArcHighlights()
			end)
			arcBtns[arcId] = { Button = btn, Stroke = stroke, Label = arc.DisplayName }
		end
		refreshArcHighlights()
	end

	local DIFF_ORDER: { RoguelikeConfig.DifficultyId } = { "Normal", "Hard", "Chaos", "BrokenDimension" }
	for idx, diffId in ipairs(DIFF_ORDER) do
		local dDef = RoguelikeConfig.GetDifficulty(diffId)
		local btn = Instance.new("TextButton")
		btn.Name = "Diff_" .. diffId
		btn.LayoutOrder = idx
		btn.Size = UDim2.new(0.25, -5, 1, 0)
		btn.BackgroundColor3 = T.CardBackground
		btn.BorderSizePixel = 0
		btn.Text = dDef.DisplayName
		btn.TextColor3 = Color3.fromRGB(235, 244, 255)
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.TextWrapped = true
		btn.Selectable = true
		btn.ZIndex = 26
		btn.Parent = diffRow
		btn:AddTag("HudInteractive")
		addCorner(btn, 7)
		local stroke = addStroke(btn, T.AccentCyan, 1.3, 0.55)
		btn.Activated:Connect(function()
			pendingDifficultyId = diffId
			refreshDiffHighlights()
		end)
		diffBtns[diffId] = { Button = btn, Stroke = stroke, Label = dDef.DisplayName }
	end
	refreshDiffHighlights()
	rebuildArcButtons(pendingUniverseId)

	local mapFooter = Instance.new("Frame")
	mapFooter.AnchorPoint = Vector2.new(0, 1)
	mapFooter.Position = UDim2.fromScale(0, 1)
	mapFooter.Size = UDim2.new(1, 0, 0, 44)
	mapFooter.BackgroundTransparency = 1
	mapFooter.ZIndex = 25
	mapFooter.Parent = mapStepContainer

	local riftCancelBtn = Instance.new("TextButton")
	riftCancelBtn.Name = "RiftCancelBtn"
	riftCancelBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	riftCancelBtn.Position = UDim2.fromScale(0.5, 0.5)
	riftCancelBtn.Size = UDim2.new(0.45, 0, 0, 42)
	riftCancelBtn.BackgroundColor3 = T.CardBackground
	riftCancelBtn.BorderSizePixel = 0
	riftCancelBtn.Text = "Cancelar"
	riftCancelBtn.TextColor3 = Color3.fromRGB(235, 235, 250)
	riftCancelBtn.Font = Enum.Font.GothamBold
	riftCancelBtn.TextSize = 14
	riftCancelBtn.Selectable = true
	riftCancelBtn.ZIndex = 26
	riftCancelBtn.Parent = mapFooter
	riftCancelBtn:AddTag("HudInteractive")
	addCorner(riftCancelBtn, 9)
	addSizeConstraint(riftCancelBtn, 140, 40, 240, 44)

	-- Paso 2: Contenedor de selección de héroe y skin
	local heroStepContainer = Instance.new("Frame")
	heroStepContainer.Name = "HeroStepContainer"
	heroStepContainer.Position = UDim2.fromOffset(0, 52)
	heroStepContainer.Size = UDim2.new(1, 0, 1, -52)
	heroStepContainer.BackgroundTransparency = 1
	heroStepContainer.Visible = false
	heroStepContainer.ZIndex = 25
	heroStepContainer.Parent = riftModal

	local heroStepScroll = Instance.new("ScrollingFrame")
	heroStepScroll.Name = "HeroStepScroll"
	heroStepScroll.Size = UDim2.new(1, 0, 1, -52)
	heroStepScroll.BackgroundTransparency = 1
	heroStepScroll.BorderSizePixel = 0
	heroStepScroll.ScrollBarThickness = 5
	heroStepScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	heroStepScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	heroStepScroll.CanvasSize = UDim2.new()
	heroStepScroll.ZIndex = 25
	heroStepScroll.Parent = heroStepContainer

	local heroStepLayout = Instance.new("UIListLayout")
	heroStepLayout.FillDirection = Enum.FillDirection.Vertical
	heroStepLayout.SortOrder = Enum.SortOrder.LayoutOrder
	heroStepLayout.Padding = UDim.new(0, 10)
	heroStepLayout.Parent = heroStepScroll

	local riftHeroGridHolder = Instance.new("Frame")
	riftHeroGridHolder.Name = "HeroGridHolder"
	riftHeroGridHolder.LayoutOrder = 1
	riftHeroGridHolder.Size = UDim2.new(1, 0, 0, 0)
	riftHeroGridHolder.AutomaticSize = Enum.AutomaticSize.Y
	riftHeroGridHolder.BackgroundTransparency = 1
	riftHeroGridHolder.ZIndex = 25
	riftHeroGridHolder.Parent = heroStepScroll

	local riftHeroGridLayout = Instance.new("UIGridLayout")
	riftHeroGridLayout.FillDirection = Enum.FillDirection.Horizontal
	riftHeroGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	riftHeroGridLayout.CellPadding = UDim2.fromOffset(8, 8)
	riftHeroGridLayout.CellSize = UDim2.new(0.5, -4, 0, 68)
	riftHeroGridLayout.Parent = riftHeroGridHolder

	local riftSkinSection = Instance.new("Frame")
	riftSkinSection.Name = "RiftSkinSection"
	riftSkinSection.LayoutOrder = 2
	riftSkinSection.Size = UDim2.new(1, 0, 0, 0)
	riftSkinSection.AutomaticSize = Enum.AutomaticSize.Y
	riftSkinSection.BackgroundColor3 = Color3.fromRGB(24, 24, 42)
	riftSkinSection.BackgroundTransparency = 0.25
	riftSkinSection.BorderSizePixel = 0
	riftSkinSection.Visible = false
	riftSkinSection.ZIndex = 25
	riftSkinSection.Parent = heroStepScroll
	addCorner(riftSkinSection, 10)
	addStroke(riftSkinSection, T.AccentCyan, 1, 0.45)
	addPadding(riftSkinSection, 8, 10, 10, 10)

	local riftSkinSectionLayout = Instance.new("UIListLayout")
	riftSkinSectionLayout.FillDirection = Enum.FillDirection.Vertical
	riftSkinSectionLayout.SortOrder = Enum.SortOrder.LayoutOrder
	riftSkinSectionLayout.Padding = UDim.new(0, 6)
	riftSkinSectionLayout.Parent = riftSkinSection

	local riftSkinTitle = Instance.new("TextLabel")
	riftSkinTitle.LayoutOrder = 1
	riftSkinTitle.Size = UDim2.new(1, 0, 0, 18)
	riftSkinTitle.BackgroundTransparency = 1
	riftSkinTitle.TextXAlignment = Enum.TextXAlignment.Left
	riftSkinTitle.Text = "SKIN DEL HÉROE"
	riftSkinTitle.TextColor3 = Color3.fromRGB(185, 240, 255)
	riftSkinTitle.Font = Enum.Font.GothamBold
	riftSkinTitle.TextSize = 12
	riftSkinTitle.ZIndex = 26
	riftSkinTitle.Parent = riftSkinSection

	local riftSkinListHolder = Instance.new("Frame")
	riftSkinListHolder.LayoutOrder = 2
	riftSkinListHolder.Size = UDim2.new(1, 0, 0, 0)
	riftSkinListHolder.AutomaticSize = Enum.AutomaticSize.Y
	riftSkinListHolder.BackgroundTransparency = 1
	riftSkinListHolder.ZIndex = 26
	riftSkinListHolder.Parent = riftSkinSection

	local riftSkinFlow = Instance.new("UIListLayout")
	riftSkinFlow.FillDirection = Enum.FillDirection.Horizontal
	riftSkinFlow.Wraps = true
	riftSkinFlow.SortOrder = Enum.SortOrder.LayoutOrder
	riftSkinFlow.Padding = UDim.new(0, 6)
	riftSkinFlow.Parent = riftSkinListHolder

	local heroFooter = Instance.new("Frame")
	heroFooter.AnchorPoint = Vector2.new(0, 1)
	heroFooter.Position = UDim2.fromScale(0, 1)
	heroFooter.Size = UDim2.new(1, 0, 0, 44)
	heroFooter.BackgroundTransparency = 1
	heroFooter.ZIndex = 25
	heroFooter.Parent = heroStepContainer

	local riftBackBtn = Instance.new("TextButton")
	riftBackBtn.Name = "RiftBackBtn"
	riftBackBtn.AnchorPoint = Vector2.new(0, 0.5)
	riftBackBtn.Position = UDim2.fromScale(0, 0.5)
	riftBackBtn.Size = UDim2.new(0.42, 0, 0, 42)
	riftBackBtn.BackgroundColor3 = T.CardBackground
	riftBackBtn.BorderSizePixel = 0
	riftBackBtn.Text = "← Cambiar Mapa"
	riftBackBtn.TextColor3 = Color3.fromRGB(235, 235, 250)
	riftBackBtn.Font = Enum.Font.GothamBold
	riftBackBtn.TextSize = 13
	riftBackBtn.Selectable = true
	riftBackBtn.ZIndex = 26
	riftBackBtn.Parent = heroFooter
	riftBackBtn:AddTag("HudInteractive")
	addCorner(riftBackBtn, 9)

	local riftConfirmBtn = Instance.new("TextButton")
	riftConfirmBtn.Name = "RiftConfirmBtn"
	riftConfirmBtn.AnchorPoint = Vector2.new(1, 0.5)
	riftConfirmBtn.Position = UDim2.fromScale(1, 0.5)
	riftConfirmBtn.Size = UDim2.new(0.54, 0, 0, 42)
	riftConfirmBtn.BackgroundColor3 = Color3.fromRGB(55, 200, 130)
	riftConfirmBtn.BorderSizePixel = 0
	riftConfirmBtn.Text = "Entrar a la Grieta  →"
	riftConfirmBtn.TextColor3 = Color3.fromRGB(15, 25, 20)
	riftConfirmBtn.Font = Enum.Font.GothamBold
	riftConfirmBtn.TextSize = 14
	riftConfirmBtn.Selectable = true
	riftConfirmBtn.ZIndex = 26
	riftConfirmBtn.Parent = heroFooter
	riftConfirmBtn:AddTag("NextRoundBtn")
	addCorner(riftConfirmBtn, 9)

	type RiftHeroCardRef = {
		Button: TextButton,
		TitleLbl: TextLabel,
		Stroke: UIStroke,
		BaseName: string,
	}
	type RiftSkinBtnRef = {
		Button: TextButton,
		Stroke: UIStroke,
		Label: string,
	}

	local riftMapBtns: { [string]: TextButton } = {}
	local riftHeroCards: { [string]: RiftHeroCardRef } = {}
	local riftSkinBtns: { [string]: RiftSkinBtnRef } = {}
	local builtRiftSkinsForHeroId = ""

	local function closeRiftModal()
		riftModal.Visible = false
		riftBackdrop.Visible = false
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = nil
		end
	end

	local function refreshRiftSkinHighlight()
		for skinId, entry in pairs(riftSkinBtns) do
			local selected = (skinId == pendingSkinId)
			entry.Button.BackgroundColor3 = if selected then Color3.fromRGB(40, 92, 118) else T.CardBackground
			entry.Stroke.Transparency = if selected then 0.05 else 0.55
			entry.Button.Text = if selected then ("✓ " .. entry.Label) else entry.Label
		end
	end

	local function rebuildRiftSkins(heroId: string)
		builtRiftSkinsForHeroId = heroId
		for _, entry in pairs(riftSkinBtns) do
			entry.Button:Destroy()
		end
		table.clear(riftSkinBtns)

		local heroSkins = Skins.GetForCharacter(heroId)
		riftSkinSection.Visible = (#heroSkins > 0)
		if #heroSkins == 0 then
			return
		end

		local options: { { Id: string, Label: string } } = {
			{ Id = "", Label = "Aspecto Base" },
		}
		for _, sDef in ipairs(heroSkins) do
			table.insert(options, { Id = sDef.Id, Label = sDef.Name })
		end

		for idx, opt in ipairs(options) do
			local btn = Instance.new("TextButton")
			btn.Name = "RiftSkin_" .. (if opt.Id == "" then "Base" else opt.Id)
			btn.LayoutOrder = idx
			btn.Size = UDim2.fromOffset(0, 36)
			btn.AutomaticSize = Enum.AutomaticSize.X
			btn.BackgroundColor3 = T.CardBackground
			btn.BorderSizePixel = 0
			btn.Text = opt.Label
			btn.TextColor3 = Color3.fromRGB(245, 245, 255)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 12
			btn.Selectable = true
			btn.ZIndex = 27
			btn.Parent = riftSkinListHolder
			btn:AddTag("HudInteractive")
			addCorner(btn, 8)
			addPadding(btn, 0, 0, 12, 12)
			local stroke = addStroke(btn, T.AccentCyan, 1.5, 0.55)

			local bScale = Instance.new("UIScale")
			bScale.Parent = btn

			btn.Activated:Connect(function()
				pulseScale(bScale)
				pendingSkinId = opt.Id
				refreshRiftSkinHighlight()
				if callbacks.OnSelectSkin then
					callbacks.OnSelectSkin(opt.Id)
				end
			end)

			riftSkinBtns[opt.Id] = {
				Button = btn,
				Stroke = stroke,
				Label = opt.Label,
			}
		end

		refreshRiftSkinHighlight()
	end

	local function refreshRiftHeroSelection()
		for heroId, cardRef in pairs(riftHeroCards) do
			local selected = (heroId == pendingCharId)
			cardRef.Button.BackgroundColor3 = if selected then Color3.fromRGB(48, 86, 68) else T.CardBackground
			cardRef.Stroke.Color = if selected then T.HealthFill else T.AccentPrimary
			cardRef.Stroke.Transparency = if selected then 0.1 else 0.55
			cardRef.TitleLbl.Text = if selected then ("✓ " .. cardRef.BaseName) else cardRef.BaseName
		end

		if builtRiftSkinsForHeroId ~= pendingCharId then
			rebuildRiftSkins(pendingCharId)
		else
			refreshRiftSkinHighlight()
		end
	end

	local function showRiftStep(step: "Map" | "Hero")
		riftStep = step
		local isMapStep = (step == "Map")
		mapStepContainer.Visible = isMapStep
		heroStepContainer.Visible = not isMapStep

		local uDef = Universes[pendingUniverseId]
		local mapName = if uDef then uDef.DisplayName else tostring(pendingUniverseId)

		if isMapStep then
			riftTitleLbl.Text = "GRIETA DIMENSIONAL — Paso 1/2: Mapa, Arco y Dificultad"
			riftSubtitleLbl.Text = "Elige dimensión, arco (si aplica) y dificultad. Pulsa una tarjeta para continuar."
			rebuildArcButtons(pendingUniverseId)
			refreshDiffHighlights()
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = riftMapBtns[pendingUniverseId]
			end
		else
			local arcObj: Types.ArcDef? = nil
			if uDef and uDef.Arcs then
				for _, a in ipairs(uDef.Arcs) do
					if a.Id == pendingArcId then
						arcObj = a
						break
					end
				end
			end
			local diffDef = RoguelikeConfig.GetDifficulty(pendingDifficultyId)
			local extraSub = if arcObj
				then string.format(" · %s [%s]", arcObj.DisplayName, diffDef.DisplayName)
				else string.format(" [%s]", diffDef.DisplayName)
			if riftRunActive then
				riftTitleLbl.Text = "UNIRSE A LA RUN — Elige tu Héroe"
				riftSubtitleLbl.Text = "Mapa en curso: " .. mapName
				riftBackBtn.Visible = false
				riftConfirmBtn.AnchorPoint = Vector2.new(0.5, 0.5)
				riftConfirmBtn.Position = UDim2.fromScale(0.5, 0.5)
				riftConfirmBtn.Size = UDim2.new(0.7, 0, 0, 42)
			else
				riftTitleLbl.Text = "GRIETA DIMENSIONAL — Paso 2/2: Elige tu Héroe"
				riftSubtitleLbl.Text = "Mapa: " .. mapName .. extraSub
				riftBackBtn.Visible = true
				riftConfirmBtn.AnchorPoint = Vector2.new(1, 0.5)
				riftConfirmBtn.Position = UDim2.fromScale(1, 0.5)
				riftConfirmBtn.Size = UDim2.new(0.54, 0, 0, 42)
			end
			refreshRiftHeroSelection()
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = riftConfirmBtn
			end
		end
	end

	-- Construir tarjetas de Mapas (Paso 1)
	for idx, universeId in ipairs(PLAYABLE_UNIVERSE_ORDER) do
		local uDef = Universes[universeId]
		if uDef then
			local card = Instance.new("TextButton")
			card.Name = "RiftMap_" .. universeId
			card.LayoutOrder = idx
			card.Size = UDim2.new(1, 0, 0, 78)
			card.BackgroundColor3 = T.CardBackground
			card.BorderSizePixel = 0
			card.Text = ""
			card.Selectable = true
			card.ZIndex = 26
			card.Parent = mapListScroll
			card:AddTag("HudInteractive")
			addCorner(card, 10)
			addStroke(card, uDef.AccentNeonColor, 1.5, 0.35)

			local bScale = Instance.new("UIScale")
			bScale.Parent = card

			local accentBar = Instance.new("Frame")
			accentBar.Size = UDim2.new(0, 5, 1, -16)
			accentBar.Position = UDim2.fromOffset(8, 8)
			accentBar.BackgroundColor3 = uDef.AccentNeonColor
			accentBar.BorderSizePixel = 0
			accentBar.ZIndex = 27
			accentBar.Parent = card
			addCorner(accentBar, 3)

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Position = UDim2.fromOffset(22, 8)
			titleLbl.Size = UDim2.new(1, -110, 0, 24)
			titleLbl.BackgroundTransparency = 1
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.Text = uDef.DisplayName
			titleLbl.TextColor3 = Color3.fromRGB(248, 246, 255)
			titleLbl.Font = Enum.Font.GothamBold
			titleLbl.TextSize = 14
			titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
			titleLbl.ZIndex = 27
			titleLbl.Parent = card

			local descLbl = Instance.new("TextLabel")
			descLbl.Position = UDim2.fromOffset(22, 32)
			descLbl.Size = UDim2.new(1, -110, 1, -38)
			descLbl.BackgroundTransparency = 1
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextYAlignment = Enum.TextYAlignment.Top
			descLbl.TextWrapped = true
			descLbl.Text = uDef.Description
			descLbl.TextColor3 = Color3.fromRGB(190, 198, 225)
			descLbl.Font = Enum.Font.Gotham
			descLbl.TextSize = 11
			descLbl.ZIndex = 27
			descLbl.Parent = card

			local chooseLbl = Instance.new("TextLabel")
			chooseLbl.AnchorPoint = Vector2.new(1, 0.5)
			chooseLbl.Position = UDim2.new(1, -12, 0.5, 0)
			chooseLbl.Size = UDim2.fromOffset(78, 28)
			chooseLbl.BackgroundColor3 = Color3.fromRGB(46, 46, 78)
			chooseLbl.BorderSizePixel = 0
			chooseLbl.Text = "Elegir →"
			chooseLbl.TextColor3 = Color3.fromRGB(245, 245, 255)
			chooseLbl.Font = Enum.Font.GothamBold
			chooseLbl.TextSize = 12
			chooseLbl.ZIndex = 27
			chooseLbl.Parent = card
			addCorner(chooseLbl, 7)

			card.Activated:Connect(function()
				pulseScale(bScale)
				local switchedMap = (pendingUniverseId ~= universeId)
				pendingUniverseId = universeId
				local nextUDef = Universes[universeId]
				if nextUDef and nextUDef.Arcs and #nextUDef.Arcs > 0 and switchedMap then
					rebuildArcButtons(universeId)
					riftSubtitleLbl.Text = "Elige el Arco y Dificultad para " .. nextUDef.DisplayName .. ", luego pulsa de nuevo."
					return
				end
				showRiftStep("Hero")
			end)

			riftMapBtns[universeId] = card
		end
	end

	-- Construir tarjetas de Héroes (Paso 2)
	for idx, heroId in ipairs(PLAYABLE_HERO_ORDER) do
		local hDef = Characters[heroId]
		if hDef then
			local card = Instance.new("TextButton")
			card.Name = "RiftHero_" .. heroId
			card.LayoutOrder = idx
			card.Size = UDim2.fromScale(1, 1)
			card.BackgroundColor3 = T.CardBackground
			card.BorderSizePixel = 0
			card.Text = ""
			card.Selectable = true
			card.ZIndex = 26
			card.Parent = riftHeroGridHolder
			card:AddTag("HudInteractive")
			addCorner(card, 10)
			local stroke = addStroke(card, T.AccentPrimary, 1.5, 0.55)

			local bScale = Instance.new("UIScale")
			bScale.Parent = card

			local titleLbl = Instance.new("TextLabel")
			titleLbl.Position = UDim2.fromOffset(10, 8)
			titleLbl.Size = UDim2.new(1, -20, 0, 22)
			titleLbl.BackgroundTransparency = 1
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.Text = hDef.Name
			titleLbl.TextColor3 = Color3.fromRGB(248, 246, 255)
			titleLbl.Font = Enum.Font.GothamBold
			titleLbl.TextSize = 13
			titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
			titleLbl.ZIndex = 27
			titleLbl.Parent = card

			local uDef = Universes[hDef.Universe]
			local universeName = if uDef then uDef.DisplayName else tostring(hDef.Universe)
			local rarityText = RARITY_LABELS[hDef.Rarity] or hDef.Rarity

			local subLbl = Instance.new("TextLabel")
			subLbl.Position = UDim2.fromOffset(10, 32)
			subLbl.Size = UDim2.new(1, -20, 0, 28)
			subLbl.BackgroundTransparency = 1
			subLbl.TextXAlignment = Enum.TextXAlignment.Left
			subLbl.TextYAlignment = Enum.TextYAlignment.Top
			subLbl.TextWrapped = true
			subLbl.Text = string.format("%s · %s", rarityText, universeName)
			subLbl.TextColor3 = Color3.fromRGB(185, 195, 225)
			subLbl.Font = Enum.Font.Gotham
			subLbl.TextSize = 11
			subLbl.ZIndex = 27
			subLbl.Parent = card

			card.Activated:Connect(function()
				pulseScale(bScale)
				pendingCharId = heroId
				pendingSkinId = ""
				refreshRiftHeroSelection()
				callbacks.OnSelectCharacter(heroId)
			end)

			riftHeroCards[heroId] = {
				Button = card,
				TitleLbl = titleLbl,
				Stroke = stroke,
				BaseName = hDef.Name,
			}
		end
	end

	riftCloseBtn.Activated:Connect(closeRiftModal)
	riftCancelBtn.Activated:Connect(closeRiftModal)
	riftBackBtn.Activated:Connect(function()
		if not riftRunActive then
			showRiftStep("Map")
		end
	end)
	riftConfirmBtn.Activated:Connect(function()
		closeRiftModal()
		if callbacks.OnConfirmRiftEntry then
			callbacks.OnConfirmRiftEntry(pendingUniverseId, pendingCharId, pendingSkinId, pendingArcId, pendingDifficultyId)
		end
	end)

	local partyModal = PartyModal.Mount(screenGui, function(action: string, arg1: string?)
		if callbacks.OnPartyAction then
			callbacks.OnPartyAction(action, arg1)
		end
	end)

	local lobbyStoreModal = LobbyStoreModal.Mount(screenGui, function(action: string, arg1: string?, arg2: string?)
		if callbacks.OnLobbyStoreAction then
			callbacks.OnLobbyStoreAction(action, arg1, arg2)
		end
	end)

	partyOpenBtn.Activated:Connect(function()
		lobbyStoreModal.Close()
		closeRiftModal()
		partyModal.Open()
	end)

	storeOpenBtn.Activated:Connect(function()
		partyModal.Close()
		closeRiftModal()
		lobbyStoreModal.Open()
	end)

	-- Soporte de botón B en mando para cerrar el modal o volver atrás (`roblox-ui` Cross-platform input)
	UserInputService.InputBegan:Connect(function(inp: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if inp.KeyCode == Enum.KeyCode.ButtonB then
			if partyModal.IsOpen() then
				partyModal.Close()
			elseif lobbyStoreModal.IsOpen() then
				lobbyStoreModal.Close()
			elseif riftModal.Visible then
				if riftStep == "Hero" and not riftRunActive then
					showRiftStep("Map")
				else
					closeRiftModal()
				end
			elseif noticeFrame.Visible then
				noticeFrame.Visible = false
				GuiService.SelectedObject = nil
			end
		end
	end)

	--------------------------------------------------------------------
	-- 9. SINCRONIZACIÓN DE TARJETAS Y CAMBIO EN VIVO MÓVIL <-> PC
	--------------------------------------------------------------------
	local bannerToken = 0
	local function showBanner(msg: string)
		bannerToken += 1
		local myToken = bannerToken
		bannerLabel.Text = msg
		bannerLabel.TextTransparency = 0
		bannerLabel.BackgroundTransparency = 0.2

		task.delay(3.0, function()
			if bannerToken ~= myToken then
				return
			end
			TweenService:Create(
				bannerLabel,
				TweenInfo.new(0.5),
				{ TextTransparency = 1, BackgroundTransparency = 1 }
			):Play()
		end)
	end

	visionBtn.Activated:Connect(function()
		pulseScale(visionBtnScale)
		if callbacks.OnCycleVision then
			local newLabel = callbacks.OnCycleVision()
			visionBtn.Text = "👁 " .. newLabel
		end
	end)
	sprintBtn.Activated:Connect(function()
		if not shopFrame.Visible and not noticeFrame.Visible and not riftModal.Visible then
			setSprinting(callbacks.OnToggleSprint())
		end
	end)

	local function syncSkillWidgetSet(widgetMap: { [string]: SkillWidgetRefs }, isMobileSet: boolean)
		local charDef = Characters[currentCharId]
		if not charDef then
			return
		end

		local level = if currentHero then currentHero.Level else 1
		local points = if currentHero then currentHero.SkillPoints else 0
		local ranks: { [string]: number } = if currentHero then currentHero.AbilityRanks else {}
		local dashReady = hasDashEquipped()
		local usesMana = AbilityMath.UsesMana(charDef)
		local stance = if currentHero and currentHero.WeaponStance then currentHero.WeaponStance else "Melee"

		-- Ataque Básico
		local basic = AbilityMath.GetBasicAttack(charDef, stance)
		local basicWidget = widgetMap.BasicAttack
		if basicWidget then
			if charDef.Id == "JJK_Vessel" then
				basicWidget.NameLabel.Text = if isMobileSet then "ATQ" else basic.Name
				basicWidget.CostLabel.Text = if stance == "Possessed" then "A distancia" else "Cuerpo a cuerpo"
				if isMobileSet then
					basicWidget.CostLabel.Text = if stance == "Possessed" then "Filo" else "Puño"
				end
			elseif charDef.Id == "BC_AntiMagic" then
				local isRanged = (stance == "Ranged")
				basicWidget.NameLabel.Text = if isMobileSet
					then "ATQ"
					elseif isRanged then "Ráfaga Antimagia"
					else basic.Name
				basicWidget.CostLabel.Text = if isMobileSet
					then (if isRanged then "Rango" else "CaC")
					else (if isRanged then "A distancia" else "Cuerpo a cuerpo")
			else
				basicWidget.NameLabel.Text = if isMobileSet then "ATQ" else basic.Name
				basicWidget.CostLabel.Text = if isMobileSet then "Básico" else "0 Maná"
			end
			basicWidget.Card.BackgroundColor3 = if currentInRun then T.CardBackground else T.CardLocked
		end

		-- Ítem activo Dash (Equipo de Maniobras 3D de SNK)
		local dashWidget = widgetMap.ItemDash
		if dashWidget then
			dashWidget.Card.Visible = dashReady
			dashWidget.NameLabel.Text = if isMobileSet then "3D" else "Impulso 3D"
			dashWidget.CostLabel.Text = if isMobileSet then "Listo" else "0 Maná"
			dashWidget.Card.BackgroundColor3 = if currentInRun then T.CardBackground else T.CardLocked
		end

		-- Habilidades mejorables (Passive, Skill1, Skill2, Ultimate)
		for _, upSlot in ipairs(AbilityMath.UPGRADABLE_SLOTS) do
			local w = widgetMap[upSlot]
			if w then
				local ability = AbilityMath.GetAbility(charDef, upSlot, stance)
				local rank = ranks[upSlot] or 0
				local charModel = localPlayer.Character
				if upSlot == "Ultimate" and charDef.Id == "BC_WindSpirit" and charModel and charModel:GetAttribute("ActiveBuffId") == "SpiritDive" then
					w.NameLabel.Text = "Disparar Flecha"
				else
					w.NameLabel.Text = ability.Name
				end

				if upSlot == "Passive" then
					if ability.IsActive == true then
						w.KeyLabel.Text = if isMobileSet then "F" else "F · Ctrl+F"
					else
						w.KeyLabel.Text = if isMobileSet then "PAS" else "Pasiva · Ctrl+F"
					end
				end

				if rank > 0 then
					w.Card.BackgroundColor3 = T.CardBackground
					w.NameLabel.TextColor3 = Color3.fromRGB(250, 250, 255)
					local rd = getDisplayRank(ability, rank, currentHero)
					if upSlot == "Passive" and charDef.Id == "JJK_Vessel" then
						if rd.AttackRatio then
							w.CostLabel.Text = string.format("%.0f%% ATQ", rd.AttackRatio * 100)
						else
							w.CostLabel.Text = string.format("%.1f%%", (rd.ProcChance or 0) * 100)
						end
					elseif upSlot == "Passive" and ability.Id == "WeaponSwap" then
						local isRanged = (stance == "Ranged")
						w.CostLabel.Text = if isMobileSet
							then (if isRanged then "Rango" else "CaC")
							elseif isRanged then "A distancia"
							else "Cuerpo a cuerpo"
					elseif upSlot == "Passive" and ability.Id == "SylphBlessing" then
						local stacks = (localPlayer:GetAttribute("SylphStacks") :: number?) or 0
						w.CostLabel.Text = string.format("%d/%d cargas", stacks, rd.HitsRequired or 3)
					elseif not usesMana then
						w.CostLabel.Text = if isMobileSet then "0 MP" else "Sin Maná"
					elseif rd.ManaCost and rd.ManaCost > 0 then
						local effCost = AbilityMath.ComputeManaCost(charDef, level, rd.ManaCost)
						w.CostLabel.Text = if isMobileSet
							then string.format("%d MP", effCost)
							else string.format("%d Maná", effCost)
					else
						w.CostLabel.Text = if isMobileSet then "Aura" else "Aura activa"
					end
				else
					w.Card.BackgroundColor3 = T.CardLocked
					w.NameLabel.TextColor3 = Color3.fromRGB(145, 145, 170)
					local req = AbilityMath.GetRequiredLevel(ability, 1)
					w.CostLabel.Text = string.format("Nv.%d", req)
				end

				for idx, pip in ipairs(w.Pips) do
					pip.BackgroundColor3 = if idx <= rank then w.BaseColor else Color3.fromRGB(52, 52, 74)
				end

				if w.UpgradeBtn then
					local canUp = currentInRun and AbilityMath.CanRankUp(charDef, ranks, upSlot, level, points)
					w.UpgradeBtn.Visible = canUp
				end
			end
		end
	end

	-- El servidor replica los plazos absolutos. Sólo se actualizan los segundos visibles.
	local function refreshVesselStatus()
		if currentCharId ~= "JJK_Vessel" then
			return
		end
		local now = workspace:GetServerTimeNow()
		local function remaining(attribute: string): number
			return math.max(0, math.ceil(((localPlayer:GetAttribute(attribute) :: number?) or 0) - now))
		end
		local stacks = (localPlayer:GetAttribute("VesselStacks") :: number?) or 0
		local form = remaining("VesselPossessionEnd")
		local first = if form > 0 then form else remaining("VesselFlashEnd")
		local second = if form > 0 then remaining("VesselShrineEnd") else remaining("VesselGuardEnd")
		local timers = if first > 0 then string.format("  %s%ds", if form > 0 then "R" else "F", first) else ""
		if second > 0 then
			timers ..= string.format(" E%ds", second)
		end
		local level = if currentHero then currentHero.Level else 1
		local name = if form > 0 then "Posesión" else "Recipiente"
		local title = string.format("%s · Nv.%d%s", name, level, timers)
		if timers ~= "" and heroNameLabel.AbsoluteSize.X < 205 then
			title = string.format("Nv.%d ·%s", level, timers)
		end
		local innate = Characters[currentCharId].Innate
		if not innate then return end
		local maximum = innate.MaxStacks or 0
		local bonus = math.round(stacks * (innate.BonusPerStack or 0) * 100)
		local compact = if timers == "" then string.format("%s %d · %d/%d", name, level, stacks, maximum)
			else string.format("Nv.%d · %d/%d%s", level, stacks, maximum, timers)
		local badge = if innateBadge.AbsoluteSize.X < 161 then "Cargas" else innate.Name
		local label = string.format("%s %d/%d · +%d%%", badge, stacks, maximum, bonus)
		if heroNameLabel.Text ~= title then heroNameLabel.Text = title end
		if mobHeroLabel.Text ~= compact then mobHeroLabel.Text = compact end
		if innateBadge.Text ~= label then innateBadge.Text = label end
	end

	local function refreshHeroWidgets()
		local charDef = Characters[currentCharId]
		if not charDef then
			return
		end

		local level = if currentHero then currentHero.Level else 1
		local xp = if currentHero then currentHero.Xp else 0
		local xpNext = if currentHero then currentHero.XpToNext else AbilityMath.GetXpToNext(1)
		local points = if currentHero then currentHero.SkillPoints else 0

		local xpRatio = if level >= Config.Hero.MaxLevel or xpNext <= 0
			then 1
			else math.clamp(xp / xpNext, 0, 1)

		-- Actualizar textos de PC y Celular
		heroNameLabel.Text = string.format("%s — Nv. %d / %d", charDef.Name, level, Config.Hero.MaxLevel)
		mobHeroLabel.Text = string.format("%s · Nv.%d", charDef.Name, level)
		xpFill.Size = UDim2.fromScale(xpRatio, 1)
		mobXpFill.Size = UDim2.fromScale(xpRatio, 1)

		local reductionPct = AbilityMath.GetManaCostReduction(charDef, level) * 100
		local hpRegen = AbilityMath.GetHealthRegen(charDef, level, 1)
		local hpBonusPct = AbilityMath.GetMaxHealthBonusPercent(charDef, level) * 100
		local isAirborne = localPlayer:GetAttribute("InnateAirborne") == true
		local isOpenZone = localPlayer:GetAttribute("InnateOpenZone") == true
		local manaRegenBonusPct = AbilityMath.GetInnateManaRegenBonus(charDef, level, isAirborne, isOpenZone) * 100
		if charDef.Innate then
			if hpBonusPct > 0 then
				innateBadge.Text = string.format("%s: +%.1f%% HP · Sin Maná", charDef.Innate.Name, hpBonusPct)
			elseif manaRegenBonusPct > 0 then
				innateBadge.Text = string.format("%s: +%.0f%% Maná/s", charDef.Innate.Name, manaRegenBonusPct)
			elseif reductionPct > 0 then
				innateBadge.Text = string.format("%s: -%.1f%% Maná", charDef.Innate.Name, reductionPct)
			elseif hpRegen > 0 then
				innateBadge.Text = string.format("%s: +%.1f HP/s", charDef.Innate.Name, hpRegen)
			else
				innateBadge.Text = charDef.Innate.Name
			end
		else
			innateBadge.Text = "Sin habilidad innata"
		end

		pointsBadge.Text = string.format("Puntos: %d", points)
		pointsBadge.BackgroundColor3 = if points > 0
			then Color3.fromRGB(105, 82, 16)
			else Color3.fromRGB(36, 36, 50)

		mobPointsBadge.Text = string.format("Pts: %d", points)
		mobPointsBadge.BackgroundColor3 = if points > 0
			then Color3.fromRGB(115, 88, 16)
			else Color3.fromRGB(36, 36, 50)

		refreshVesselStatus()
		syncSkillWidgetSet(pcCards, false)
		syncSkillWidgetSet(mobileCards, true)
		refreshTooltip()
	end

	-- Cambia dinámicamente entre vista de Celular y vista de Computadora (`PreferredInput` + `ViewportSize`)
	local function applyResponsiveMode()
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local preferred = UserInputService.PreferredInput

		local shouldUseMobile = (preferred == Enum.PreferredInput.Touch) or (vp.Y < 540) or (vp.X < 880)
		isCompactMobile = shouldUseMobile

		pcDock.Visible = not shouldUseMobile
		mobileStatusCard.Visible = shouldUseMobile
		mobileActionCluster.Visible = shouldUseMobile
		sprintBtn.Visible = preferred == Enum.PreferredInput.Touch
		minimap.SetMobileMode(shouldUseMobile)

		if shouldUseMobile then
			holdingMobileBasicAttack = false
			topFrame.Size = UDim2.fromScale(0.35, 0.12)
			topBarConstraint.MinSize = Vector2.new(170, 42)
			topBarConstraint.MaxSize = Vector2.new(330, 52)
			phaseLabel.TextSize = 12

			currencyFrame.Size = UDim2.fromOffset(122, 54)
			goldLabel.TextSize = 11
			fragLabel.TextSize = 11
			livesLabel.TextSize = 11
			visionBtn.Size = UDim2.fromOffset(122, 32)
			visionBtn.TextSize = 11
			mapSwitchBtn.Size = UDim2.fromOffset(122, 30)
			mapSwitchBtn.TextSize = 11

			riftHeroGridLayout.CellSize = UDim2.new(1, 0, 0, 58)
			tooltipFrame.AnchorPoint = Vector2.new(0.5, 0.5)
			tooltipFrame.Position = UDim2.fromScale(0.46, 0.52)
		else
			mobileInspectMode = false
			topFrame.Size = UDim2.fromScale(0.36, 0.085)
			topBarConstraint.MinSize = Vector2.new(280, 52)
			topBarConstraint.MaxSize = Vector2.new(470, 64)
			phaseLabel.TextSize = 14

			currencyFrame.Size = UDim2.fromOffset(178, 62)
			goldLabel.TextSize = 12
			fragLabel.TextSize = 12
			livesLabel.TextSize = 12
			visionBtn.Size = UDim2.fromOffset(178, 34)
			visionBtn.TextSize = 12
			mapSwitchBtn.Size = UDim2.fromOffset(178, 32)
			mapSwitchBtn.TextSize = 12

			riftHeroGridLayout.CellSize = UDim2.new(0.5, -4, 0, 68)
			tooltipFrame.AnchorPoint = Vector2.new(0.5, 1)
			tooltipFrame.Position = UDim2.new(0.5, 0, 1, -170)
		end

		goldLabel.Text = if shouldUseMobile
			then ("Oro: " .. tostring(currentGold))
			else ("Oro (Run): " .. tostring(currentGold))
		fragLabel.Text = if shouldUseMobile
			then ("Frag.: " .. tostring(currentFragments))
			else ("Fragmentos: " .. tostring(currentFragments))

		refreshTooltip()
	end

	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyResponsiveMode)

	local camConn: RBXScriptConnection? = nil
	local function bindCameraViewport()
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
		local cam = workspace.CurrentCamera
		if cam then
			camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(applyResponsiveMode)
		end
		applyResponsiveMode()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)
	bindCameraViewport()

	local nextStatusUpdate = 0
	localPlayer:GetAttributeChangedSignal("VesselPowerBonus"):Connect(function()
		if currentCharId == "JJK_Vessel" then
			refreshVesselStatus()
			refreshTooltip()
		end
	end)
	local handle: HUDHandle = {
		IsModalOpen = function(): boolean
			return shopFrame.Visible
				or noticeFrame.Visible
				or riftModal.Visible
				or partyModal.IsOpen()
				or lobbyStoreModal.IsOpen()
				or stageSwitchFrame.Visible
		end,

		IsHoldingMobileAttack = function(): boolean
			return isCompactMobile and holdingMobileBasicAttack
		end,

		OpenRiftSelector = function(payload: { [string]: any }?)
			if currentInRun then
				return
			end
			riftRunActive = payload ~= nil and payload.RunActive == true
			local rawUid = if payload then payload.ActiveUniverseId else nil
			if typeof(rawUid) == "string" and Universes[rawUid :: Types.UniverseId] then
				pendingUniverseId = rawUid :: Types.UniverseId
			else
				pendingUniverseId = currentUniverseId
			end
			pendingCharId = currentCharId
			pendingSkinId = currentSkinId
			builtRiftSkinsForHeroId = ""

			riftBackdrop.Visible = true
			riftModal.Visible = true
			showRiftStep(if riftRunActive then "Hero" else "Map")
		end,

		OpenMerchantShop = function(offer: Types.ShopOfferState?)
			if not currentInRun or currentPhase ~= "Shop" then
				return
			end
			if offer then
				currentShopOffer = offer
			end
			merchantOpen = true
			shopFrame.Visible = true
			rebuildShopCards()
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = nextRoundBtn
			end
		end,

		CloseMerchantShop = function()
			closeMerchantPanel()
			partyModal.Close()
			lobbyStoreModal.Close()
		end,

		ToggleMinimapExpanded = function()
			minimap.ToggleExpanded()
		end,

		SetVisionButtonText = function(label: string)
			visionBtn.Text = "👁 " .. label
		end,
		SetSprinting = setSprinting,

		ShowBanner = showBanner,

		StartCooldown = function(slot: string, duration: number)
			cooldowns[slot] = {
				EndsAt = os.clock() + duration,
				Duration = math.max(0.05, duration),
			}
		end,

		ApplyServerState = function(state: { [string]: any })
			if not state.InRun or currentCharId ~= state.CharacterId then
				table.clear(cooldowns)
			end
			currentInRun = state.InRun == true
			currentCharId = (state.CharacterId :: string?) or Config.Hero.DefaultCharacterId
			currentSkinId = (state.SkinId :: string?) or ""
			if typeof(state.UniverseId) == "string" and Universes[state.UniverseId :: Types.UniverseId] then
				currentUniverseId = state.UniverseId :: Types.UniverseId
			end
			currentGold = (state.RunGold :: number?) or 0
			currentFragments = (state.Fragments :: number?) or 0
			currentExtraLives = (state.ExtraLives :: number?) or 0
			if state.ShopOffer then
				currentShopOffer = state.ShopOffer :: Types.ShopOfferState
			elseif tostring(state.Phase or "Lobby") ~= "Shop" then
				currentShopOffer = nil
			end
			currentDamageMult = (state.DamageMult :: number?) or 1.0
			currentCooldownMult = (state.CooldownMult :: number?) or 1.0
			currentEquippedItems = (state.EquippedItems :: { string }?) or {}
			currentHero = state.Hero :: Types.HeroSnapshot?
			lobbyActionsFrame.Visible = not currentInRun

			partyModal.Update(
				state.Party :: Types.PartySnapshot?,
				state.PublicParties :: { Types.PartySnapshot }?
			)
			lobbyStoreModal.Update(
				state.Profile :: Types.PublicProfileSnapshot?,
				state.LobbyStoreNotice :: { [string]: any }?
			)

			if currentInRun and partyModal.IsOpen() then
				partyModal.Close()
			end
			if currentInRun and lobbyStoreModal.IsOpen() then
				lobbyStoreModal.Close()
			end

			goldLabel.Text = if isCompactMobile
				then ("Oro: " .. tostring(currentGold))
				else ("Oro (Run): " .. tostring(currentGold))
			fragLabel.Text = if isCompactMobile
				then ("Frag.: " .. tostring(currentFragments))
				else ("Fragmentos: " .. tostring(currentFragments))
			livesLabel.Visible = currentInRun
			livesLabel.Text = if isCompactMobile
				then ("Vidas: " .. tostring(currentExtraLives))
				else ("Vidas Extra: " .. tostring(currentExtraLives))

			if state.BannerMessage then
				showBanner(state.BannerMessage)
			end

			if typeof(state.Loading) == "table" then
				local ld = state.Loading :: { Active: boolean?, Title: string?, Subtitle: string? }
				setLoadingOverlayState(ld.Active == true, ld.Title, ld.Subtitle)
			end

			if Config.Debug.EnableStageSwitcher and typeof(state.ArcStages) == "table" then
				local stages = state.ArcStages :: { { Id: string, Order: number, DisplayName: string, BossLabel: string, BossKind: string } }
				local key = tostring(#stages) .. ":" .. tostring(stages[1] and stages[1].Id or "")
				if builtArcStageKey ~= key then
					builtArcStageKey = key
					rebuildArcStageButtons(stages)
				end
				currentArcStageId = tostring(state.ArcStageId or "")
				for sId, btn in pairs(arcStageBtns) do
					local isCurrent = (currentArcStageId ~= "" and sId == currentArcStageId)
					btn.BackgroundColor3 = if isCurrent then Color3.fromRGB(54, 96, 68) else T.CardBackground
				end
			end

			if state.DefeatNotice then
				local d = state.DefeatNotice
				local arcLine = if typeof(d.ArcDisplayName) == "string" and d.ArcDisplayName ~= ""
					then (d.ArcDisplayName .. " · ")
					else ""
				local diffLine = if typeof(d.DifficultyDisplayName) == "string" and d.DifficultyDisplayName ~= ""
					then tostring(d.DifficultyDisplayName)
					else "Normal"
				local totalR = tonumber(d.TotalRounds) or 10
				local earnedF = tonumber(d.FragmentsEarned) or 0
				local bestR = tonumber(d.BestRound) or (tonumber(d.ReachedRound) or 1)
				if d.Victory then
					noticeFrame.BackgroundColor3 = Color3.fromRGB(20, 38, 34)
					noticeText.Text = string.format(
						"¡VICTORIA DIMENSIONAL!\n\n%s[%s] · Sala %d / %d\n+%d Frag. ganados (Total: %d)\nMejor Sala: %d",
						arcLine,
						diffLine,
						d.ReachedRound or totalR,
						totalR,
						earnedF,
						d.FragmentsKept or 0,
						bestR
					)
				else
					noticeFrame.BackgroundColor3 = Color3.fromRGB(32, 16, 24)
					noticeText.Text = string.format(
						"¡HAS CAÍDO EN LA SALA %d / %d!\n\n%s[%s] · Oro perdido: %d\n+%d Frag. ganados (Total: %d) · Mejor: %d",
						d.ReachedRound or 1,
						totalR,
						arcLine,
						diffLine,
						d.LostGold or 0,
						earnedF,
						d.FragmentsKept or 0,
						bestR
					)
				end
				noticeFrame.Visible = true
				if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
					GuiService.SelectedObject = closeNoticeBtn
				end
			end

			local phase = tostring(state.Phase or "Lobby")
			currentPhase = phase
			leavePreviewBtn.Visible = state.InRun == true and (phase == "AwaitingMiniBoss" or phase == "PreviewCleared")
			local round = tonumber(state.Round) or 1
			local totalRounds = tonumber(state.TotalRounds) or RoguelikeConfig.TotalRooms
			local roomName = if typeof(state.RoomName) == "string" and state.RoomName ~= ""
				then (state.RoomName :: string)
				else ""
			local arcName = if typeof(state.ArcDisplayName) == "string" and state.ArcDisplayName ~= ""
				then (state.ArcDisplayName :: string)
				else ""
			local diffName = if typeof(state.DifficultyDisplayName) == "string" and state.DifficultyDisplayName ~= ""
				then (state.DifficultyDisplayName :: string)
				else ""
			local timeRem = tonumber(state.RoomTimeRemaining) or 0
			local timeLimit = tonumber(state.RoomTimeLimit) or 0
			local timedOut = state.TimedOut == true
			local timerText = ""
			if timeLimit > 0 and (phase == "Combat" or phase == "Boss") then
				local mins = math.floor(math.max(0, timeRem) / 60)
				local secs = math.floor(math.max(0, timeRem) % 60)
				timerText = if timedOut then " · 00:00 !" else string.format(" · %02d:%02d", mins, secs)
			end
			local missionObj = state.ActiveMission :: { [string]: any }?
			local missionText = ""
			if missionObj and typeof(missionObj.Title) == "string" then
				local doneTag = if missionObj.Completed == true then " ✓" else ""
				missionText = string.format(" | %s (%d/%d)%s", missionObj.Title, tonumber(missionObj.Progress) or 0, tonumber(missionObj.Target) or 0, doneTag)
			end

			minimap.SetZoneState(currentInRun, phase, round, totalRounds, state.ActiveZone :: Types.ActiveZoneInfo?)

			if currentInRun and riftModal.Visible then
				closeRiftModal()
			elseif riftModal.Visible and currentCharId == pendingCharId and pendingSkinId ~= currentSkinId then
				pendingSkinId = currentSkinId
				refreshRiftSkinHighlight()
			end

			-- Opción B: la tienda ya NO se abre sola al terminar la fase; solo al hablar con el Mercader [E]
			if not currentInRun or phase ~= "Shop" then
				merchantOpen = false
				shopFrame.Visible = false
			else
				nextRoundBtn.Text = if round >= totalRounds
					then "Entrar a la Sala Final  →"
					else string.format("Avanzar a Sala %d / %d  →", round + 1, totalRounds)
				shopFrame.Visible = merchantOpen
				if merchantOpen then
					rebuildShopCards()
				end
			end

			if state.Downed == true and currentInRun then
				phaseLabel.Text = "ESPECTADOR — Esperando rescate"
				progressFill.BackgroundColor3 = Color3.fromRGB(95, 110, 145)
				progressFill.Size = UDim2.fromScale(1, 1)
				progressText.Text = "Un aliado puede rescatarte en la Tienda o al vencer un Minijefe"
			elseif not currentInRun or phase == "Lobby" then
				phaseLabel.Text = if isCompactMobile
					then "LOBBY — Cruza la Grieta"
					else "LOBBY — Acércate a la Grieta para comenzar"
				progressFill.Size = UDim2.fromScale(0, 1)
				progressText.Text = ""
			elseif phase == "Combat" then
				local uDef = Universes[currentUniverseId]
				local fallbackZone = if uDef then uDef.DisplayName else "Dominio Maldito"
				local headerCore = if roomName ~= "" then roomName else fallbackZone
				local arcTag = if arcName ~= "" and not isCompactMobile then (" · " .. arcName) else ""
				local diffTag = if diffName ~= "" then (" [" .. diffName .. "]") else ""
				phaseLabel.Text = string.format("SALA %d/%d — %s%s%s", round, totalRounds, headerCore, arcTag, diffTag)
				local total = math.max(1, state.EnemiesToKill or 1)
				local killed = state.EnemiesKilled or 0
				progressFill.BackgroundColor3 = if timedOut or (timeLimit > 0 and timeRem <= 15) then T.DangerFill else T.AccentPrimary
				progressFill.Size = UDim2.fromScale(math.clamp(killed / total, 0, 1), 1)
				progressText.Text = string.format("Enemigos: %d / %d%s%s", killed, total, timerText, missionText)
			elseif phase == "RoomCleared" then
				local mastery = state.LastMastery :: { [string]: any }?
				local rankStr = if mastery and typeof(mastery.Rank) == "string" then mastery.Rank else "C"
				phaseLabel.Text = string.format("SALA %d / %d SUPERADA · Rango %s", round, totalRounds, rankStr)
				progressFill.BackgroundColor3 = T.HealthFill
				progressFill.Size = UDim2.fromScale(1, 1)
				progressText.Text = string.format("Cruza el portal hacia la Sala %d / %d", math.min(totalRounds, round + 1), totalRounds)
			elseif phase == "Boss" then
				local diffTag = if diffName ~= "" then (" [" .. diffName .. "]") else ""
				phaseLabel.Text = string.format("SALA %d/%d · %s%s", round, totalRounds, tostring(state.BossName or "JEFE"), diffTag)
				local maxHp = math.max(1, state.BossMaxHealth or 1)
				local hp = state.BossHealth or 0
				progressFill.BackgroundColor3 = T.DangerFill
				progressFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
				progressText.Text = string.format("HP Jefe: %d / %d%s", hp, maxHp, timerText)
			elseif phase == "Shop" then
				phaseLabel.Text = string.format("SALA %d/%d · %s", round, totalRounds, if roomName ~= "" then roomName else "MERCADER DIMENSIONAL")
				progressFill.BackgroundColor3 = T.HealthFill
				progressFill.Size = UDim2.fromScale(1, 1)
				progressText.Text = string.format("Habla con el Mercader [E] o cruza el portal → Sala %d", math.min(totalRounds, round + 1))
			end

			refreshHeroWidgets()
		end,

		UpdateFrame = function(hp: number, maxHp: number, mana: number, maxMana: number, localRoot: BasePart?)
			if maxHp > 0 then
				local ratio = math.clamp(hp / maxHp, 0, 1)
				hpBarFill.Size = UDim2.fromScale(ratio, 1)
				mobHpFill.Size = UDim2.fromScale(ratio, 1)

				local rHp = math.ceil(hp)
				local rMaxHp = math.ceil(maxHp)
				local char = localPlayer and localPlayer.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local rShield = if hum then math.ceil((hum:GetAttribute("ShieldHP") :: number?) or 0) else 0
				if rHp ~= lastDispHp or rMaxHp ~= lastDispMaxHp or rShield ~= lastDispShield then
					lastDispHp = rHp
					lastDispMaxHp = rMaxHp
					lastDispShield = rShield
					local str = if rShield > 0
						then string.format("HP: %d / %d (+%d Esc.)", rHp, rMaxHp, rShield)
						else string.format("HP: %d / %d", rHp, rMaxHp)
					hpText.Text = str
					mobHpText.Text = str
				end
			end

			if maxMana > 0 then
				local mRatio = math.clamp(mana / maxMana, 0, 1)
				manaBarFill.BackgroundColor3 = T.ManaFill
				mobManaFill.BackgroundColor3 = T.ManaFill
				manaBarFill.Size = UDim2.fromScale(mRatio, 1)
				mobManaFill.Size = UDim2.fromScale(mRatio, 1)

				local rMana = math.floor(mana)
				local rMaxMana = math.floor(maxMana)
				if rMana ~= lastDispMana or rMaxMana ~= lastDispMaxMana then
					lastDispMana = rMana
					lastDispMaxMana = rMaxMana
					local str = string.format("Maná: %d / %d", rMana, rMaxMana)
					manaText.Text = str
					mobManaText.Text = str
				end
			else
				manaBarFill.BackgroundColor3 = Color3.fromRGB(115, 22, 38)
				mobManaFill.BackgroundColor3 = Color3.fromRGB(115, 22, 38)
				manaBarFill.Size = UDim2.fromScale(1, 1)
				mobManaFill.Size = UDim2.fromScale(1, 1)
				if lastDispMaxMana ~= 0 or lastDispMana ~= 0 then
					lastDispMana = 0
					lastDispMaxMana = 0
					manaText.Text = "Antimagia (Sin Maná)"
					mobManaText.Text = "Sin Maná"
				end
			end

			local now = os.clock()
			if currentCharId == "JJK_Vessel" and currentInRun and now >= nextStatusUpdate then
				nextStatusUpdate = now + 0.12
				refreshVesselStatus()
			elseif currentCharId == "BC_WindSpirit" and currentInRun and now >= nextStatusUpdate then
				nextStatusUpdate = now + 0.18
				local charDefWind = Characters[currentCharId]
				if charDefWind then
					local lvl = if currentHero then currentHero.Level else 1
					local air = localPlayer:GetAttribute("InnateAirborne") == true
					local open = localPlayer:GetAttribute("InnateOpenZone") == true
					local pct = AbilityMath.GetInnateManaRegenBonus(charDefWind, lvl, air, open) * 100
					local tag = if air and open then " · Aire/Abierto" elseif air then " · Aire" elseif open then " · Abierto" else ""
					local nextText = string.format("%s: +%.0f%% Maná/s%s", (charDefWind.Innate and charDefWind.Innate.Name) or "Innata", pct, tag)
					if innateBadge.Text ~= nextText then
						innateBadge.Text = nextText
					end
				end
				local charWind = localPlayer.Character
				local isDiving = charWind ~= nil and charWind:GetAttribute("ActiveBuffId") == "SpiritDive"
				local ultLabel = if isDiving then "Disparar Flecha" else (if charDefWind then charDefWind.Ultimate.Name else "Inmersión Espiritual")
				if pcCards.Ultimate and pcCards.Ultimate.NameLabel.Text ~= ultLabel then
					pcCards.Ultimate.NameLabel.Text = ultLabel
				end
				if mobileCards.Ultimate and mobileCards.Ultimate.NameLabel.Text ~= ultLabel then
					mobileCards.Ultimate.NameLabel.Text = ultLabel
				end
				local stacks = (localPlayer:GetAttribute("SylphStacks") :: number?) or 0
				local rankPassive = if currentHero then (currentHero.AbilityRanks.Passive or 0) else 0
				if rankPassive > 0 then
					local stackText = string.format("%d/3 cargas", stacks)
					if pcCards.Passive and pcCards.Passive.CostLabel.Text ~= stackText then
						pcCards.Passive.CostLabel.Text = stackText
					end
					if mobileCards.Passive and mobileCards.Passive.CostLabel.Text ~= stackText then
						mobileCards.Passive.CostLabel.Text = stackText
					end
				end
			end
			local stance = if currentHero then currentHero.WeaponStance else nil
			local function tickCooldownMap(widgetMap: { [string]: SkillWidgetRefs })
				for slotKey, widget in pairs(widgetMap) do
					local cd = cooldowns[AbilityMath.GetCooldownKey(slotKey, stance)]
					if cd then
						local rem = cd.EndsAt - now
						if rem > 0 then
							widget.CdOverlay.Size = UDim2.fromScale(math.clamp(rem / cd.Duration, 0, 1), 1)
							widget.CdText.Text = if rem >= 1
								then string.format("%.1f", rem)
								else string.format("%.2f", rem)
						else
							widget.CdOverlay.Size = UDim2.fromScale(0, 1)
							widget.CdText.Text = ""
						end
					elseif widget.CdText.Text ~= "" then
						widget.CdOverlay.Size = UDim2.fromScale(0, 1)
						widget.CdText.Text = ""
					end
				end
			end

			tickCooldownMap(pcCards)
			tickCooldownMap(mobileCards)
			for slotKey, cd in pairs(cooldowns) do
				if cd.EndsAt <= now then
					cooldowns[slotKey] = nil
				end
			end

			if loadingActive then
				local t = os.clock()
				emblemWrap.Rotation = (t * 220) % 360
				local sweep = (t * 0.95) % 1.38
				barSweep.Position = UDim2.fromScale(sweep - 0.38, 0)
			end

			minimap.Update(localRoot)
		end,
	}

	refreshHeroWidgets()
	-- Parent al final (`roblox-ui`: un único pase de layout, sin parpadeo inicial)
	screenGui.Parent = playerGui
	loadingGui.Parent = playerGui
	return handle
end

return UIController
