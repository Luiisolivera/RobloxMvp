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

local MinimapController = require(script.Parent:WaitForChild("MinimapController"))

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
	OnNextRound: () -> (),
	OnLeavePreview: () -> (),
	OnSelectCharacter: (characterId: string) -> (),
	OnSelectSkin: ((skinId: string) -> ())?,
	OnSelectUniverse: ((universeId: string) -> ())?,
	OnSwitchArcStage: ((stageId: string, goToBoss: boolean) -> ())?,
	OnCycleVision: (() -> string)?,
	OnToggleSprint: () -> boolean,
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
	ToggleMinimapExpanded: () -> (),
	SetVisionButtonText: (label: string) -> (),
	SetSprinting: (enabled: boolean) -> (),
	ShowBanner: (msg: string) -> (),
	StartCooldown: (slot: string, duration: number) -> (),
	ApplyServerState: (state: { [string]: any }) -> (),
	UpdateFrame: (hp: number, maxHp: number, mana: number, maxMana: number, localRoot: BasePart?) -> (),
}

local ANIME_SHOP_ORDER = {
	"ODM_Gear_SNK",
	"SenzuBean_DB",
	"CursedFinger_JJK",
	"FourLeafBookmark_BC",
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

local function formatTooltip(
	charDef: Types.CharacterDef,
	level: number,
	damageMult: number,
	cooldownMult: number,
	slotKey: string,
	rank: number,
	isTouch: boolean,
	hasDashItem: boolean
): (string, string)
	if slotKey == "ItemDash" then
		return if isTouch then "Impulso 3D [Botón DASH]" else "Impulso 3D [LeftShift]",
			if hasDashItem
				then "Equipo de Maniobras 3D activo: desplazamiento rápido en la dirección de apuntado o movimiento."
				else "Compra el Equipo de Maniobras 3D en la Tienda Entre Salas para desbloquear el Dash."
	end

	if slotKey == "BasicAttack" then
		local basic = AbilityMath.GetBasicAttack(charDef)
		local dmg = AbilityMath.ComputeDamage(charDef, level, basic.Damage, damageMult)
		local cd = AbilityMath.ComputeCooldown(basic.Cooldown, cooldownMult)
		local inputHint = if isTouch then "[Mantener ATQ]" else "[Click Izquierdo]"
		if charDef.Id == "BC_AntiMagic" then
			return string.format("%s %s", basic.Name, inputHint),
				string.format(
					"Cuerpo a cuerpo por defecto (tajo amplio de espada). Usa Cambio de Arma para alternar a ráfagas a distancia de menor daño.\nDaño CaC: %d  |  Enfriamiento: %.2fs  |  Alcance CaC: %d",
					dmg,
					cd,
					basic.Range
				)
		end
		return string.format("%s %s", basic.Name, inputHint),
			string.format(
				"Ataque básico sin coste de maná.\nDaño: %d  |  Enfriamiento: %.2fs  |  Alcance: %d",
				dmg,
				cd,
				basic.Range
			)
	end

	local upSlot = slotKey :: Types.UpgradableSlot
	local ability = AbilityMath.GetAbility(charDef, upSlot)
	local maxRank = AbilityMath.GetMaxRank(ability)
	local previewRank = math.max(1, rank)
	local rd = AbilityMath.GetRankDef(ability, previewRank)

	local header = string.format(
		"%s  (Rango %d / %d)%s",
		ability.Name,
		rank,
		maxRank,
		if rank == 0 then " — BLOQUEADA (vista previa Rango 1)" else ""
	)

	local stats: { string } = {}
	if rd.Damage then
		local scaled = AbilityMath.ComputeDamage(charDef, level, rd.Damage, damageMult)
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
				AbilityMath.ComputeDamage(charDef, level, basic.Damage, damageMult) * (rd.CloneDamageRatio or 0.2) + 0.5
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
		local burstScaled = AbilityMath.ComputeDamage(charDef, level, rd.BurstDamage, damageMult)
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
	leavePreviewBtn.Activated:Connect(callbacks.OnLeavePreview)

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
	local currentEquippedItems: { string } = {}
	local cooldowns: { [string]: { EndsAt: number, Duration: number } } = {}

	local isCompactMobile = false
	local mobileInspectMode = false
	local holdingMobileBasicAttack = false
	local hoveredSlot: string? = nil

	-- Cache de enteros para no reasignar Text cada fotograma si HP/Maná no cambiaron (`roblox-ui` Performance)
	local lastDispHp = -1
	local lastDispMaxHp = -1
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

	-- Tarjeta compacta de Oro / Fragmentos debajo del minimapa
	local currencyFrame = Instance.new("Frame")
	currencyFrame.Name = "CurrencyCard"
	currencyFrame.LayoutOrder = 2
	currencyFrame.Size = UDim2.fromOffset(178, 46)
	currencyFrame.BackgroundColor3 = T.PanelBackground
	currencyFrame.BackgroundTransparency = 0.16
	currencyFrame.BorderSizePixel = 0
	currencyFrame.Parent = rightCluster
	addCorner(currencyFrame, 9)
	addStroke(currencyFrame, Color3.fromRGB(70, 65, 110), 1, 0.5)

	local goldLabel = Instance.new("TextLabel")
	goldLabel.Size = UDim2.new(1, -12, 0.5, 0)
	goldLabel.Position = UDim2.fromOffset(8, 2)
	goldLabel.BackgroundTransparency = 1
	goldLabel.TextXAlignment = Enum.TextXAlignment.Left
	goldLabel.Text = "Oro: 0"
	goldLabel.TextColor3 = T.GoldText
	goldLabel.Font = Enum.Font.GothamBold
	goldLabel.TextSize = 12
	goldLabel.Parent = currencyFrame

	local fragLabel = Instance.new("TextLabel")
	fragLabel.Size = UDim2.new(1, -12, 0.5, 0)
	fragLabel.Position = UDim2.new(0, 8, 0.5, -1)
	fragLabel.BackgroundTransparency = 1
	fragLabel.TextXAlignment = Enum.TextXAlignment.Left
	fragLabel.Text = "Fragmentos: 0"
	fragLabel.TextColor3 = T.FragmentText
	fragLabel.Font = Enum.Font.GothamBold
	fragLabel.TextSize = 12
	fragLabel.Parent = currencyFrame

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
	-- 3. COLUMNA SUPERIOR IZQUIERDA: ESTADO MÓVIL + SELECTOR DE HÉROE EN LOBBY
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

	-- Selector de Héroe en el Lobby (usa UIListLayout + AutomaticSize + botones >= 40-44px)
	local selectorFrame = Instance.new("Frame")
	selectorFrame.Name = "LobbyHeroSelector"
	selectorFrame.LayoutOrder = 2
	selectorFrame.Size = UDim2.fromOffset(214, 0)
	selectorFrame.AutomaticSize = Enum.AutomaticSize.Y
	selectorFrame.BackgroundColor3 = T.PanelBackground
	selectorFrame.BackgroundTransparency = 0.15
	selectorFrame.BorderSizePixel = 0
	selectorFrame.Parent = leftCluster
	addCorner(selectorFrame, 10)
	addStroke(selectorFrame, T.AccentPrimary, 1, 0.45)
	addPadding(selectorFrame, 7, 8, 8, 8)

	local selectorList = Instance.new("UIListLayout")
	selectorList.FillDirection = Enum.FillDirection.Vertical
	selectorList.SortOrder = Enum.SortOrder.LayoutOrder
	selectorList.Padding = UDim.new(0, 5)
	selectorList.Parent = selectorFrame

	local selectorTitle = Instance.new("TextLabel")
	selectorTitle.LayoutOrder = 1
	selectorTitle.Size = UDim2.new(1, 0, 0, 18)
	selectorTitle.BackgroundTransparency = 1
	selectorTitle.TextXAlignment = Enum.TextXAlignment.Left
	selectorTitle.Text = "ELEGIR HÉROE (Lobby)"
	selectorTitle.TextColor3 = Color3.fromRGB(220, 210, 255)
	selectorTitle.Font = Enum.Font.GothamBold
	selectorTitle.TextSize = 12
	selectorTitle.Parent = selectorFrame

	local heroSelectBtns: { [string]: TextButton } = {}
	for idx, heroId in ipairs(PLAYABLE_HERO_ORDER) do
		local hDef = Characters[heroId]
		if hDef then
			local btn = Instance.new("TextButton")
			btn.Name = "Select_" .. heroId
			btn.LayoutOrder = idx + 1
			btn.Size = UDim2.new(1, 0, 0, 40)
			btn.BackgroundColor3 = T.CardBackground
			btn.BorderSizePixel = 0
			btn.Text = hDef.Name
			btn.TextColor3 = Color3.fromRGB(245, 245, 255)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 13
			btn.Selectable = true
			btn.Parent = selectorFrame
			btn:AddTag("HudInteractive")
			addCorner(btn, 8)

			local bScale = Instance.new("UIScale")
			bScale.Parent = btn

			btn.Activated:Connect(function()
				pulseScale(bScale)
				callbacks.OnSelectCharacter(heroId)
			end)
			heroSelectBtns[heroId] = btn
		end
	end

	-- Selector de Skin en el Lobby (se actualiza según el héroe seleccionado)
	local skinSelectorFrame = Instance.new("Frame")
	skinSelectorFrame.Name = "LobbySkinSelector"
	skinSelectorFrame.LayoutOrder = 3
	skinSelectorFrame.Size = UDim2.fromOffset(214, 0)
	skinSelectorFrame.AutomaticSize = Enum.AutomaticSize.Y
	skinSelectorFrame.BackgroundColor3 = T.PanelBackground
	skinSelectorFrame.BackgroundTransparency = 0.15
	skinSelectorFrame.BorderSizePixel = 0
	skinSelectorFrame.Parent = leftCluster
	addCorner(skinSelectorFrame, 10)
	addStroke(skinSelectorFrame, T.AccentCyan, 1, 0.45)
	addPadding(skinSelectorFrame, 7, 8, 8, 8)

	local skinSelectorList = Instance.new("UIListLayout")
	skinSelectorList.FillDirection = Enum.FillDirection.Vertical
	skinSelectorList.SortOrder = Enum.SortOrder.LayoutOrder
	skinSelectorList.Padding = UDim.new(0, 5)
	skinSelectorList.Parent = skinSelectorFrame

	local skinSelectorTitle = Instance.new("TextLabel")
	skinSelectorTitle.LayoutOrder = 1
	skinSelectorTitle.Size = UDim2.new(1, 0, 0, 18)
	skinSelectorTitle.BackgroundTransparency = 1
	skinSelectorTitle.TextXAlignment = Enum.TextXAlignment.Left
	skinSelectorTitle.Text = "SKIN DEL HÉROE"
	skinSelectorTitle.TextColor3 = Color3.fromRGB(185, 240, 255)
	skinSelectorTitle.Font = Enum.Font.GothamBold
	skinSelectorTitle.TextSize = 12
	skinSelectorTitle.Parent = skinSelectorFrame

	local skinSelectBtns: { [string]: { Button: TextButton, Label: string } } = {}
	local builtSkinsForHeroId = ""

	local function rebuildSkinSelector(heroId: string)
		builtSkinsForHeroId = heroId
		for _, entry in pairs(skinSelectBtns) do
			entry.Button:Destroy()
		end
		table.clear(skinSelectBtns)

		local heroSkins = Skins.GetForCharacter(heroId)
		local options: { { Id: string, Label: string } } = {
			{ Id = "", Label = "Aspecto Base" },
		}
		for _, sDef in ipairs(heroSkins) do
			table.insert(options, { Id = sDef.Id, Label = sDef.Name })
		end

		for idx, opt in ipairs(options) do
			local btn = Instance.new("TextButton")
			btn.Name = "SelectSkin_" .. (if opt.Id == "" then "Base" else opt.Id)
			btn.LayoutOrder = idx + 1
			btn.Size = UDim2.new(1, 0, 0, 34)
			btn.BackgroundColor3 = T.CardBackground
			btn.BorderSizePixel = 0
			btn.Text = opt.Label
			btn.TextColor3 = Color3.fromRGB(245, 245, 255)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 12
			btn.Selectable = true
			btn.Parent = skinSelectorFrame
			btn:AddTag("HudInteractive")
			addCorner(btn, 8)

			local bScale = Instance.new("UIScale")
			bScale.Parent = btn

			btn.Activated:Connect(function()
				pulseScale(bScale)
				if callbacks.OnSelectSkin then
					callbacks.OnSelectSkin(opt.Id)
				end
			end)
			skinSelectBtns[opt.Id] = { Button = btn, Label = opt.Label }
		end
	end

	rebuildSkinSelector(currentCharId)

	-- Selector de Universo en el Lobby (elige mapa/dimensión antes de cruzar la Grieta)
	local universeSelectorFrame = Instance.new("Frame")
	universeSelectorFrame.Name = "LobbyUniverseSelector"
	universeSelectorFrame.LayoutOrder = 4
	universeSelectorFrame.Size = UDim2.fromOffset(214, 0)
	universeSelectorFrame.AutomaticSize = Enum.AutomaticSize.Y
	universeSelectorFrame.BackgroundColor3 = T.PanelBackground
	universeSelectorFrame.BackgroundTransparency = 0.15
	universeSelectorFrame.BorderSizePixel = 0
	universeSelectorFrame.Parent = leftCluster
	addCorner(universeSelectorFrame, 10)
	addStroke(universeSelectorFrame, T.AccentBlue, 1, 0.45)
	addPadding(universeSelectorFrame, 7, 8, 8, 8)

	local universeSelectorList = Instance.new("UIListLayout")
	universeSelectorList.FillDirection = Enum.FillDirection.Vertical
	universeSelectorList.SortOrder = Enum.SortOrder.LayoutOrder
	universeSelectorList.Padding = UDim.new(0, 5)
	universeSelectorList.Parent = universeSelectorFrame

	local universeSelectorTitle = Instance.new("TextLabel")
	universeSelectorTitle.LayoutOrder = 1
	universeSelectorTitle.Size = UDim2.new(1, 0, 0, 18)
	universeSelectorTitle.BackgroundTransparency = 1
	universeSelectorTitle.TextXAlignment = Enum.TextXAlignment.Left
	universeSelectorTitle.Text = "ELEGIR UNIVERSO (Lobby)"
	universeSelectorTitle.TextColor3 = Color3.fromRGB(185, 225, 255)
	universeSelectorTitle.Font = Enum.Font.GothamBold
	universeSelectorTitle.TextSize = 12
	universeSelectorTitle.Parent = universeSelectorFrame

	local universeSelectBtns: { [string]: TextButton } = {}
	for idx, universeId in ipairs(PLAYABLE_UNIVERSE_ORDER) do
		local uDef = Universes[universeId]
		if uDef then
			local btn = Instance.new("TextButton")
			btn.Name = "SelectUniverse_" .. universeId
			btn.LayoutOrder = idx + 1
			btn.Size = UDim2.new(1, 0, 0, 36)
			btn.BackgroundColor3 = T.CardBackground
			btn.BorderSizePixel = 0
			btn.Text = uDef.DisplayName
			btn.TextColor3 = Color3.fromRGB(245, 245, 255)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 12
			btn.TextTruncate = Enum.TextTruncate.AtEnd
			btn.Selectable = true
			btn.Parent = universeSelectorFrame
			btn:AddTag("HudInteractive")
			addCorner(btn, 8)

			local bScale = Instance.new("UIScale")
			bScale.Parent = btn

			btn.Activated:Connect(function()
				pulseScale(bScale)
				if callbacks.OnSelectUniverse then
					callbacks.OnSelectUniverse(universeId)
				end
			end)
			universeSelectBtns[universeId] = btn
		end
	end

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
			hasDashEquipped()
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
	-- 7. SELECCIÓN DE PODERES (SOLO AL ABRIR LA PUERTA, MEDIANTE BOTÓN)
	--    Los ítems solo se comprarán con el evento del Mercader (pendiente).
	--------------------------------------------------------------------
	local powersOpen = false
	local currentPowerPicked = false

	local openPowersBtn = Instance.new("TextButton")
	openPowersBtn.Name = "OpenPowersBtn"
	openPowersBtn.AnchorPoint = Vector2.new(0.5, 1)
	openPowersBtn.Position = UDim2.new(0.5, 0, 1, -112)
	openPowersBtn.Size = UDim2.fromOffset(220, 44)
	openPowersBtn.BackgroundColor3 = Color3.fromRGB(72, 46, 118)
	openPowersBtn.BorderSizePixel = 0
	openPowersBtn.Text = "⚡ Elegir Poder"
	openPowersBtn.TextColor3 = Color3.fromRGB(255, 232, 140)
	openPowersBtn.Font = Enum.Font.GothamBold
	openPowersBtn.TextSize = 15
	openPowersBtn.Visible = false
	openPowersBtn.ZIndex = 18
	openPowersBtn.Selectable = true
	openPowersBtn.Parent = safeRoot
	addCorner(openPowersBtn, 10)
	addStroke(openPowersBtn, T.UpgradeGold, 1.5, 0.25)

	local shopFrame = Instance.new("Frame")
	shopFrame.Name = "PowersPanel"
	shopFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	shopFrame.Position = UDim2.fromScale(0.5, 0.5)
	shopFrame.Size = UDim2.fromScale(0.84, 0.62)
	shopFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 32)
	shopFrame.BackgroundTransparency = 0.04
	shopFrame.BorderSizePixel = 0
	shopFrame.Visible = false
	shopFrame.ZIndex = 20
	shopFrame.Parent = safeRoot
	addCorner(shopFrame, 14)
	addStroke(shopFrame, T.UpgradeGold, 1.5, 0.35)
	addSizeConstraint(shopFrame, 300, 220, 700, 310)
	addPadding(shopFrame, 10, 10, 14, 14)

	local shopTitle = Instance.new("TextLabel")
	shopTitle.Size = UDim2.new(1, -38, 0, 26)
	shopTitle.BackgroundTransparency = 1
	shopTitle.TextXAlignment = Enum.TextXAlignment.Left
	shopTitle.Text = "PODERES DEL HÉROE — Elige un aumento"
	shopTitle.TextColor3 = Color3.fromRGB(255, 220, 100)
	shopTitle.Font = Enum.Font.GothamBold
	shopTitle.TextSize = 15
	shopTitle.TextTruncate = Enum.TextTruncate.AtEnd
	shopTitle.ZIndex = 21
	shopTitle.Parent = shopFrame

	local closePowersBtn = Instance.new("TextButton")
	closePowersBtn.Name = "ClosePowersBtn"
	closePowersBtn.AnchorPoint = Vector2.new(1, 0)
	closePowersBtn.Position = UDim2.new(1, 0, 0, -2)
	closePowersBtn.Size = UDim2.fromOffset(30, 30)
	closePowersBtn.BackgroundColor3 = T.CardBackground
	closePowersBtn.BorderSizePixel = 0
	closePowersBtn.Text = "✕"
	closePowersBtn.TextColor3 = Color3.fromRGB(235, 230, 255)
	closePowersBtn.Font = Enum.Font.GothamBold
	closePowersBtn.TextSize = 14
	closePowersBtn.ZIndex = 22
	closePowersBtn.Selectable = true
	closePowersBtn.Parent = shopFrame
	addCorner(closePowersBtn, 8)

	local augSectionLbl = Instance.new("TextLabel")
	augSectionLbl.Position = UDim2.fromOffset(0, 32)
	augSectionLbl.Size = UDim2.new(1, 0, 0, 18)
	augSectionLbl.BackgroundTransparency = 1
	augSectionLbl.TextXAlignment = Enum.TextXAlignment.Left
	augSectionLbl.Text = "AUMENTOS DISPONIBLES (Los ítems solo se compran en el evento del Mercader)"
	augSectionLbl.TextColor3 = Color3.fromRGB(195, 155, 255)
	augSectionLbl.Font = Enum.Font.GothamBold
	augSectionLbl.TextSize = 12
	augSectionLbl.TextTruncate = Enum.TextTruncate.AtEnd
	augSectionLbl.ZIndex = 21
	augSectionLbl.Parent = shopFrame

	local augmentsContainer = Instance.new("ScrollingFrame")
	augmentsContainer.Position = UDim2.fromOffset(0, 56)
	augmentsContainer.Size = UDim2.new(1, 0, 1, -108)
	augmentsContainer.BackgroundTransparency = 1
	augmentsContainer.BorderSizePixel = 0
	augmentsContainer.ScrollBarThickness = 4
	augmentsContainer.ScrollingDirection = Enum.ScrollingDirection.X
	augmentsContainer.AutomaticCanvasSize = Enum.AutomaticSize.X
	augmentsContainer.CanvasSize = UDim2.new()
	augmentsContainer.ZIndex = 21
	augmentsContainer.Parent = shopFrame

	local nextRoundBtn = Instance.new("TextButton")
	nextRoundBtn.Name = "NextRoundBtn"
	nextRoundBtn.AnchorPoint = Vector2.new(0.5, 1)
	nextRoundBtn.Position = UDim2.fromScale(0.5, 1)
	nextRoundBtn.Size = UDim2.new(0.65, 0, 0, 42)
	nextRoundBtn.BackgroundColor3 = Color3.fromRGB(55, 200, 130)
	nextRoundBtn.BorderSizePixel = 0
	nextRoundBtn.Text = "Cruzar a la Siguiente Cámara  →"
	nextRoundBtn.TextColor3 = Color3.fromRGB(15, 25, 20)
	nextRoundBtn.Font = Enum.Font.GothamBold
	nextRoundBtn.TextSize = 14
	nextRoundBtn.ZIndex = 22
	nextRoundBtn.Selectable = true
	nextRoundBtn.Parent = shopFrame
	nextRoundBtn:AddTag("NextRoundBtn")
	addCorner(nextRoundBtn, 9)
	addSizeConstraint(nextRoundBtn, 220, 40, 340, 44)

	local function rebuildShopCards()
		augmentsContainer:ClearAllChildren()

		local augLayout = Instance.new("UIListLayout")
		augLayout.FillDirection = Enum.FillDirection.Horizontal
		augLayout.SortOrder = Enum.SortOrder.LayoutOrder
		augLayout.Padding = UDim.new(0, 10)
		augLayout.Parent = augmentsContainer

		local ownedAugments: { [string]: boolean } = {}
		if currentHero then
			for _, id in ipairs(currentHero.Augments) do
				ownedAugments[id] = true
			end
		end

		local augList = Augments.GetForCharacter(currentCharId)
		for idx, aug in ipairs(augList) do
			local owned = ownedAugments[aug.Id] == true
			local canPick = (not owned) and (not currentPowerPicked)
			local card = Instance.new("TextButton")
			card.LayoutOrder = idx
			card.Size = UDim2.new(0, 212, 1, -8)
			card.BackgroundColor3 = if owned
				then Color3.fromRGB(34, 56, 44)
				elseif canPick then Color3.fromRGB(44, 34, 68)
				else Color3.fromRGB(28, 26, 40)
			card.BorderSizePixel = 0
			card.Text = ""
			card.AutoButtonColor = canPick
			card.ZIndex = 22
			card.Selectable = canPick
			card.Parent = augmentsContainer
			addCorner(card, 10)
			addStroke(card, T.AccentPurple, 1, if owned then 0.15 else 0.5)

			local t = Instance.new("TextLabel")
			t.Size = UDim2.new(1, -14, 0, 22)
			t.Position = UDim2.fromOffset(7, 5)
			t.BackgroundTransparency = 1
			t.Text = aug.Name
			t.TextColor3 = Color3.fromRGB(245, 235, 255)
			t.Font = Enum.Font.GothamBold
			t.TextSize = 13
			t.TextTruncate = Enum.TextTruncate.AtEnd
			t.ZIndex = 23
			t.Parent = card

			local d = Instance.new("TextLabel")
			d.Size = UDim2.new(1, -16, 1, -54)
			d.Position = UDim2.fromOffset(8, 28)
			d.BackgroundTransparency = 1
			d.Text = aug.Description
			d.TextWrapped = true
			d.TextColor3 = Color3.fromRGB(205, 205, 230)
			d.Font = Enum.Font.Gotham
			d.TextSize = 11
			d.ZIndex = 23
			d.Parent = card

			local p = Instance.new("TextLabel")
			p.AnchorPoint = Vector2.new(0.5, 1)
			p.Position = UDim2.new(0.5, 0, 1, -5)
			p.Size = UDim2.new(1, -14, 0, 20)
			p.BackgroundTransparency = 1
			p.Text = if owned then "ADQUIRIDO" elseif currentPowerPicked then "YA ELEGISTE" else "GRATIS · ELEGIR"
			p.TextColor3 = if owned then T.HealthFill elseif currentPowerPicked then Color3.fromRGB(165, 165, 185) else T.UpgradeGold
			p.Font = Enum.Font.GothamBold
			p.TextSize = 13
			p.ZIndex = 23
			p.Parent = card

			if canPick then
				card.Activated:Connect(function()
					callbacks.OnBuyItem(aug.Id)
				end)
			end
		end
	end

	openPowersBtn.Activated:Connect(function()
		powersOpen = not powersOpen
		shopFrame.Visible = powersOpen
		if powersOpen then
			rebuildShopCards()
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = nextRoundBtn
			end
		end
	end)

	closePowersBtn.Activated:Connect(function()
		powersOpen = false
		shopFrame.Visible = false
	end)

	nextRoundBtn.Activated:Connect(function()
		powersOpen = false
		shopFrame.Visible = false
		callbacks.OnNextRound()
	end)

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

	-- Soporte de botón B en mando para cerrar el modal (`roblox-ui` Cross-platform input)
	UserInputService.InputBegan:Connect(function(inp: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if inp.KeyCode == Enum.KeyCode.ButtonB and noticeFrame.Visible then
			noticeFrame.Visible = false
			GuiService.SelectedObject = nil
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
		if not shopFrame.Visible and not noticeFrame.Visible then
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
		local ranks = if currentHero then currentHero.AbilityRanks else {}
		local dashReady = hasDashEquipped()
		local usesMana = AbilityMath.UsesMana(charDef)
		local stance = if currentHero and currentHero.WeaponStance then currentHero.WeaponStance else "Melee"

		-- Ataque Básico
		local basic = AbilityMath.GetBasicAttack(charDef)
		local basicWidget = widgetMap.BasicAttack
		if basicWidget then
			if charDef.Id == "BC_AntiMagic" then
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
				local ability = AbilityMath.GetAbility(charDef, upSlot)
				local rank = ranks[upSlot] or 0
				w.NameLabel.Text = ability.Name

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
					local rd = AbilityMath.GetRankDef(ability, rank)
					if upSlot == "Passive" and ability.Id == "WeaponSwap" then
						local isRanged = (stance == "Ranged")
						w.CostLabel.Text = if isMobileSet
							then (if isRanged then "Rango" else "CaC")
							elseif isRanged then "A distancia"
							else "Cuerpo a cuerpo"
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
		if charDef.Innate then
			if hpBonusPct > 0 then
				innateBadge.Text = string.format("%s: +%.1f%% HP · Sin Maná", charDef.Innate.Name, hpBonusPct)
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

			currencyFrame.Size = UDim2.fromOffset(122, 40)
			goldLabel.TextSize = 11
			fragLabel.TextSize = 11
			visionBtn.Size = UDim2.fromOffset(122, 32)
			visionBtn.TextSize = 11
			mapSwitchBtn.Size = UDim2.fromOffset(122, 30)
			mapSwitchBtn.TextSize = 11

			selectorFrame.Size = UDim2.fromOffset(186, 0)
			skinSelectorFrame.Size = UDim2.fromOffset(186, 0)
			universeSelectorFrame.Size = UDim2.fromOffset(186, 0)
			tooltipFrame.AnchorPoint = Vector2.new(0.5, 0.5)
			tooltipFrame.Position = UDim2.fromScale(0.46, 0.52)
		else
			mobileInspectMode = false
			topFrame.Size = UDim2.fromScale(0.36, 0.085)
			topBarConstraint.MinSize = Vector2.new(280, 52)
			topBarConstraint.MaxSize = Vector2.new(470, 64)
			phaseLabel.TextSize = 14

			currencyFrame.Size = UDim2.fromOffset(178, 46)
			goldLabel.TextSize = 12
			fragLabel.TextSize = 12
			visionBtn.Size = UDim2.fromOffset(178, 34)
			visionBtn.TextSize = 12
			mapSwitchBtn.Size = UDim2.fromOffset(178, 32)
			mapSwitchBtn.TextSize = 12

			selectorFrame.Size = UDim2.fromOffset(214, 0)
			skinSelectorFrame.Size = UDim2.fromOffset(214, 0)
			universeSelectorFrame.Size = UDim2.fromOffset(214, 0)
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

	local handle: HUDHandle = {
		IsModalOpen = function(): boolean
			return shopFrame.Visible or noticeFrame.Visible or stageSwitchFrame.Visible
		end,

		IsHoldingMobileAttack = function(): boolean
			return isCompactMobile and holdingMobileBasicAttack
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
			currentInRun = state.InRun == true
			currentCharId = (state.CharacterId :: string?) or Config.Hero.DefaultCharacterId
			currentSkinId = (state.SkinId :: string?) or ""
			if typeof(state.UniverseId) == "string" and Universes[state.UniverseId :: Types.UniverseId] then
				currentUniverseId = state.UniverseId :: Types.UniverseId
			end
			currentGold = (state.RunGold :: number?) or 0
			currentFragments = (state.Fragments :: number?) or 0
			currentDamageMult = (state.DamageMult :: number?) or 1.0
			currentCooldownMult = (state.CooldownMult :: number?) or 1.0
			currentEquippedItems = (state.EquippedItems :: { string }?) or {}
			currentHero = state.Hero :: Types.HeroSnapshot?

			goldLabel.Text = if isCompactMobile
				then ("Oro: " .. tostring(currentGold))
				else ("Oro (Run): " .. tostring(currentGold))
			fragLabel.Text = if isCompactMobile
				then ("Frag.: " .. tostring(currentFragments))
				else ("Fragmentos: " .. tostring(currentFragments))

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
				if d.Victory then
					noticeFrame.BackgroundColor3 = Color3.fromRGB(20, 38, 34)
					noticeText.Text = string.format(
						"¡VICTORIA DIMENSIONAL!\n\nDerrotaste al Jefe Final con tu héroe al máximo.\nFragmentos Permanentes totales: %d.",
						d.FragmentsKept or 0
					)
				else
					noticeFrame.BackgroundColor3 = Color3.fromRGB(32, 16, 24)
					noticeText.Text = string.format(
						"¡HAS CAÍDO EN LA SALA %d!\n\nPerdiste %d de Oro y el progreso temporal de esta run.\nConservas %d Fragmentos Permanentes.",
						d.ReachedRound or 1,
						d.LostGold or 0,
						d.FragmentsKept or 0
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
			local totalRounds = tonumber(state.TotalRounds) or 5
			local antechambers = math.max(1, totalRounds - 1)

			minimap.SetZoneState(currentInRun, phase, round, totalRounds, state.ActiveZone :: Types.ActiveZoneInfo?)

			selectorFrame.Visible = (not currentInRun or phase == "Lobby")
			for heroId, btn in pairs(heroSelectBtns) do
				local hDef = Characters[heroId]
				local selected = (heroId == currentCharId)
				btn.BackgroundColor3 = if selected then Color3.fromRGB(54, 92, 68) else T.CardBackground
				if hDef then
					btn.Text = if selected then ("✓ " .. hDef.Name) else hDef.Name
				end
			end

			if builtSkinsForHeroId ~= currentCharId then
				rebuildSkinSelector(currentCharId)
			end
			local hasSkinsForHero = #Skins.GetForCharacter(currentCharId) > 0
			skinSelectorFrame.Visible = (not currentInRun or phase == "Lobby") and hasSkinsForHero
			for skinId, entry in pairs(skinSelectBtns) do
				local selected = (skinId == currentSkinId)
				entry.Button.BackgroundColor3 = if selected then Color3.fromRGB(40, 92, 118) else T.CardBackground
				entry.Button.Text = if selected then ("✓ " .. entry.Label) else entry.Label
			end

			universeSelectorFrame.Visible = (not currentInRun or phase == "Lobby")
			for uId, btn in pairs(universeSelectBtns) do
				local uDef = Universes[uId :: Types.UniverseId]
				local selected = (uId == currentUniverseId)
				if selected then
					btn.BackgroundColor3 = if uId == "Naruto"
						then Color3.fromRGB(130, 74, 34)
						else Color3.fromRGB(62, 56, 118)
				else
					btn.BackgroundColor3 = T.CardBackground
				end
				if uDef then
					btn.Text = if selected then ("✓ " .. uDef.DisplayName) else uDef.DisplayName
				end
			end

			local canChoosePowers = (currentInRun and phase == "Shop")
			local powerPicked = (state.PowerPicked == true)
			currentPowerPicked = powerPicked
			openPowersBtn.Visible = canChoosePowers and not powerPicked
			openPowersBtn.Text = "Mejora de poder"
			topFrame.Visible = (phase == "Boss")
			if not canChoosePowers then
				powersOpen = false
				shopFrame.Visible = false
			else
				nextRoundBtn.Active = powerPicked
				nextRoundBtn.AutoButtonColor = powerPicked
				nextRoundBtn.BackgroundColor3 = if powerPicked
					then Color3.fromRGB(55, 200, 130)
					else Color3.fromRGB(64, 62, 82)
				nextRoundBtn.TextColor3 = if powerPicked
					then Color3.fromRGB(15, 25, 20)
					else Color3.fromRGB(190, 190, 210)
				nextRoundBtn.Text = if not powerPicked
					then "🔒 Elige un poder para continuar"
					elseif state.DungeonPrototype and currentUniverseId ~= "Naruto" and round == 2
					then "Ir a la sala del minijefe  →"
					elseif round >= antechambers
					then (if currentUniverseId == "Naruto"
						then "Entrar a la Sala del Jefe  →"
						else "Entrar a la Sala del JEFE FINAL  →")
					elseif currentUniverseId == "Naruto"
					then string.format("Cruzar puerta → Cámara %d  →", round + 1)
					else string.format("Ir a la Antesala %d / %d  →", round + 1, antechambers)
				if powersOpen then
					shopFrame.Visible = true
					rebuildShopCards()
				else
					shopFrame.Visible = false
				end
			end

			if not currentInRun or phase == "Lobby" then
				phaseLabel.Text = if isCompactMobile
					then "LOBBY — Cruza la Grieta"
					else "LOBBY — Acércate a la Grieta para comenzar"
				progressFill.Size = UDim2.fromScale(0, 1)
				progressText.Text = ""
			elseif phase == "Combat" then
				local uDef = Universes[currentUniverseId]
				local fallbackZone = if uDef then uDef.DisplayName else "Dominio Maldito"
				local zoneTitle = if typeof(state.ZoneName) == "string" and state.ZoneName ~= ""
					then (state.ZoneName :: string)
					else fallbackZone
				phaseLabel.Text = if currentUniverseId == "Naruto"
					then (if isCompactMobile
						then string.format("CÁMARA %d · %s", round, zoneTitle)
						else string.format("CÁMARA %d — %s", round, zoneTitle))
					elseif isCompactMobile
					then string.format("SALA %d/%d · %s", round, antechambers, zoneTitle)
					else string.format("ANTESALA %d / %d — %s", round, antechambers, zoneTitle)
				local total = math.max(1, state.EnemiesToKill or 1)
				local killed = state.EnemiesKilled or 0
				progressFill.BackgroundColor3 = T.AccentPrimary
				progressFill.Size = UDim2.fromScale(math.clamp(killed / total, 0, 1), 1)
				progressText.Text = string.format("Enemigos: %d / %d", killed, total)
			elseif phase == "PreviewCleared" then
				phaseLabel.Text = "RONDA 3 — Megicula derrotada"
				progressFill.Size = UDim2.fromScale(1, 1)
				progressText.Text = "Recompensa recibida"
			elseif phase == "AwaitingMiniBoss" then
				local zoneTitle = if typeof(state.ZoneName) == "string" and state.ZoneName ~= ""
					then (state.ZoneName :: string)
					else string.format("RONDA %d — Sala del minijefe", round)
				phaseLabel.Text = if currentUniverseId == "Naruto"
					then zoneTitle
					else "RONDA 3 — Sala del minijefe"
				progressFill.BackgroundColor3 = T.AccentPrimary
				progressFill.Size = UDim2.fromScale(0, 1)
				progressText.Text = if currentUniverseId == "Naruto"
					then "Sala vacía — Portal sellado hasta derrotar al jefe/minijefe"
					else "Encuentro pendiente de diseño"
			elseif phase == "Boss" then
				phaseLabel.Text = tostring(state.BossName or "JEFE")
				local maxHp = math.max(1, state.BossMaxHealth or 1)
				local hp = state.BossHealth or 0
				progressFill.BackgroundColor3 = T.DangerFill
				progressFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
				progressText.Text = string.format("HP Jefe: %d / %d", hp, maxHp)
			elseif phase == "Event" then
				local zoneTitle = if typeof(state.ZoneName) == "string" and state.ZoneName ~= ""
					then (state.ZoneName :: string)
					else string.format("Cámara %d (Evento)", round)
				phaseLabel.Text = zoneTitle
				progressFill.BackgroundColor3 = T.HealthFill
				progressFill.Size = UDim2.fromScale(1, 1)
				progressText.Text = "Puerta abierta — Sin combate"
			elseif phase == "Shop" then
				phaseLabel.Text = ""
				progressText.Text = ""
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
				if rHp ~= lastDispHp or rMaxHp ~= lastDispMaxHp then
					lastDispHp = rHp
					lastDispMaxHp = rMaxHp
					local str = string.format("HP: %d / %d", rHp, rMaxHp)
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
			local function tickCooldownMap(widgetMap: { [string]: SkillWidgetRefs })
				for slotKey, widget in pairs(widgetMap) do
					local cd = cooldowns[slotKey]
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
