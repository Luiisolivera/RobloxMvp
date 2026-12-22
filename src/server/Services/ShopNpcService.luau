--!strict
-- Servicio del NPC Mercader Dimensional: genera el modelo 3D interactivo por fase (ProximityPrompt [E])
-- y gestiona el stock aleatorio por jugador (4 ítems anime ponderados por rareza + 1 aumento aleatorio + vidas extra).
-- Propietario: Rol 1 / Rol 2 / Rol 3.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local RoguelikeConfig = require(Shared:WaitForChild("Configs"):WaitForChild("RoguelikeConfig"))
local Items = require(Shared:WaitForChild("Definitions"):WaitForChild("Items"))
local Augments = require(Shared:WaitForChild("Definitions"):WaitForChild("Augments"))

local ShopNpcService = {}

ShopNpcService.ITEMS_PER_PHASE = 4
ShopNpcService.EXTRA_LIFE_ITEM_ID = "ExtraLife"
ShopNpcService.BLOOD_PACT_ITEM_ID = "BloodPactLife"
ShopNpcService.COOP_RESCUE_ITEM_ID = "CoopRescue"
ShopNpcService.EXTRA_LIFE_BASE_COST = 220
ShopNpcService.EXTRA_LIFE_COST_STEP = 90
ShopNpcService.MAX_EXTRA_LIVES = 3

local RARITY_WEIGHTS: { [string]: number } = {
	Common = 5.0,
	Rare = 3.5,
	Epic = 2.0,
}

local activeMerchantModel: Model? = nil
local activeRound = 0
local activeShopTier = 1
local offersByPlayer: { [Player]: Types.ShopOfferState } = {}
local rerollsUsedByPlayer: { [Player]: number } = {}

local function createPart(props: { [string]: any }, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(part :: any)[k] = v
	end
	part.Parent = parent
	return part
end

-- Calcula la altura real del suelo mediante raycast para que el mercader no flote ni se hunda
local function findGroundY(position: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if enemiesFolder then
		table.insert(exclude, enemiesFolder)
	end
	if activeMerchantModel then
		table.insert(exclude, activeMerchantModel)
	end
	params.FilterDescendantsInstances = exclude

	local origin = Vector3.new(position.X, position.Y + 18, position.Z)
	local hit = workspace:Raycast(origin, Vector3.new(0, -45, 0), params)
	if hit then
		return hit.Position.Y
	end
	return position.Y
end

function ShopNpcService.ComputeExtraLifeCost(extraLivesBoughtRun: number): number
	local shopDef = RoguelikeConfig.GetShop(activeShopTier)
	local basePrice = if shopDef and shopDef.LifePrice > 0
		then shopDef.LifePrice
		else ShopNpcService.EXTRA_LIFE_BASE_COST
	return basePrice + ShopNpcService.EXTRA_LIFE_COST_STEP * math.max(0, extraLivesBoughtRun)
end

-- Elimina el modelo físico del mercader si existe
function ShopNpcService.Despawn()
	if activeMerchantModel then
		activeMerchantModel:Destroy()
		activeMerchantModel = nil
	end
	local stale = workspace:FindFirstChild("PhaseMerchantNPC")
	if stale then
		stale:Destroy()
	end
end

-- Limpia las ofertas previas y prepara el stock aleatorio de la nueva fase
function ShopNpcService.BeginPhase(roundNum: number, shopTier: number?)
	activeRound = roundNum
	activeShopTier = shopTier or 1
	table.clear(offersByPlayer)
	table.clear(rerollsUsedByPlayer)
end

function ShopNpcService.ClearPlayer(player: Player)
	offersByPlayer[player] = nil
	rerollsUsedByPlayer[player] = nil
end

-- Construye e instancia el NPC Mercader Dimensional en la sala activa
function ShopNpcService.Spawn(position: Vector3, lookAtPos: Vector3, onInteract: (Player) -> ())
	ShopNpcService.Despawn()

	local groundY = findGroundY(position)
	local flatLook = Vector3.new(lookAtPos.X, groundY, lookAtPos.Z)
	local basePos = Vector3.new(position.X, groundY, position.Z)
	if (flatLook - basePos).Magnitude < 0.1 then
		flatLook = basePos + Vector3.new(0, 0, 1)
	end
	local baseCF = CFrame.lookAt(basePos, flatLook)

	local model = Instance.new("Model")
	model.Name = "PhaseMerchantNPC"
	model.Parent = workspace
	activeMerchantModel = model

	-- Alfombra mística circular bajo el mercader
	createPart({
		Name = "MerchantCarpet",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 8.8, 8.8),
		CFrame = baseCF * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(58, 28, 86),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	}, model)

	createPart({
		Name = "MerchantCarpetRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.16, 9.4, 9.4),
		CFrame = baseCF * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 206, 78),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
	}, model)

	-- Base y túnica principal
	local robeLower = createPart({
		Name = "RobeLower",
		Size = Vector3.new(2.5, 2.8, 1.9),
		CFrame = baseCF * CFrame.new(0, 1.4, 0),
		Color = Color3.fromRGB(48, 26, 76),
		Material = Enum.Material.SmoothPlastic,
	}, model)

	local torso = createPart({
		Name = "HumanoidRootPart",
		Size = Vector3.new(2.4, 2.2, 1.5),
		CFrame = baseCF * CFrame.new(0, 3.7, 0),
		Color = Color3.fromRGB(64, 34, 98),
		Material = Enum.Material.SmoothPlastic,
	}, model)
	model.PrimaryPart = torso

	-- Estola / ribete dorado frontal
	createPart({
		Name = "GoldTrim",
		Size = Vector3.new(0.45, 4.4, 1.68),
		CFrame = baseCF * CFrame.new(0, 2.6, 0),
		Color = Color3.fromRGB(245, 195, 72),
		Material = Enum.Material.Metal,
		CanCollide = false,
	}, model)

	-- Hombreras / capa
	createPart({
		Name = "Mantle",
		Size = Vector3.new(3.2, 0.7, 1.9),
		CFrame = baseCF * CFrame.new(0, 4.65, 0.05),
		Color = Color3.fromRGB(82, 40, 122),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	}, model)

	-- Mochila de reliquias dimensionales
	createPart({
		Name = "Pack",
		Size = Vector3.new(2.2, 2.3, 1.25),
		CFrame = baseCF * CFrame.new(0, 3.6, 1.2),
		Color = Color3.fromRGB(108, 72, 44),
		Material = Enum.Material.Leather,
		CanCollide = false,
	}, model)

	createPart({
		Name = "PackOrb",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.75, 0.75, 0.75),
		CFrame = baseCF * CFrame.new(0, 5.05, 1.25),
		Color = Color3.fromRGB(115, 225, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, model)

	-- Cabeza en sombras con ojos luminosos dorados
	local head = createPart({
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.5, 1.5, 1.5),
		CFrame = baseCF * CFrame.new(0, 5.65, 0),
		Color = Color3.fromRGB(24, 18, 36),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	}, model)

	for _, eyeX in ipairs({ -0.28, 0.28 }) do
		createPart({
			Name = "GlowingEye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.24, 0.24, 0.24),
			CFrame = baseCF * CFrame.new(eyeX, 5.72, -0.66),
			Color = Color3.fromRGB(255, 222, 95),
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, model)
	end

	-- Sombrero / capucha de viajero dimensional
	createPart({
		Name = "HatBrim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.22, 3.4, 3.4),
		CFrame = baseCF * CFrame.new(0, 6.28, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(46, 24, 72),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	}, model)

	createPart({
		Name = "HatCrown",
		Size = Vector3.new(1.55, 1.25, 1.55),
		CFrame = baseCF * CFrame.new(0, 6.95, 0.08) * CFrame.Angles(math.rad(-12), 0, 0),
		Color = Color3.fromRGB(58, 28, 88),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	}, model)

	createPart({
		Name = "HatBand",
		Size = Vector3.new(1.62, 0.22, 1.62),
		CFrame = baseCF * CFrame.new(0, 6.48, 0.02),
		Color = Color3.fromRGB(250, 198, 72),
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, model)

	-- Báculo del mercader con orbe neón flotante
	createPart({
		Name = "Staff",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(6.8, 0.28, 0.28),
		CFrame = baseCF * CFrame.new(2.05, 3.4, -0.5) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(110, 74, 42),
		Material = Enum.Material.Wood,
		CanCollide = false,
	}, model)

	local staffOrb = createPart({
		Name = "StaffOrb",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.15, 1.15, 1.15),
		CFrame = baseCF * CFrame.new(2.05, 7.25, -0.5),
		Color = Color3.fromRGB(255, 212, 84),
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, model)

	-- Luz cálida y partículas doradas suaves
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 215, 110)
	light.Brightness = 2.6
	light.Range = 22
	light.Parent = staffOrb

	local particles = Instance.new("ParticleEmitter")
	particles.Color = ColorSequence.new(Color3.fromRGB(255, 224, 115), Color3.fromRGB(185, 115, 255))
	particles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(1, 0),
	})
	particles.Lifetime = NumberRange.new(1.0, 1.8)
	particles.Rate = 10
	particles.Speed = NumberRange.new(0.8, 2.2)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Parent = staffOrb

	-- Letrero flotante sobre el mercader
	local gui = Instance.new("BillboardGui")
	gui.Name = "MerchantLabel"
	gui.Size = UDim2.new(0, 260, 0, 56)
	gui.StudsOffset = Vector3.new(0, 3.3, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 85
	gui.Parent = head

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "MERCADER DIMENSIONAL\n[Pulsa E para comerciar]"
	label.TextColor3 = Color3.fromRGB(255, 228, 128)
	label.TextStrokeTransparency = 0.15
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = gui

	-- ProximityPrompt para abrir la tienda (Opción B)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MerchantPrompt"
	prompt.ActionText = "Abrir Tienda"
	prompt.ObjectText = "Mercader Dimensional"
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso

	prompt.Triggered:Connect(function(player: Player)
		onInteract(player)
	end)

	-- Mantener referencia de la base para evitar warnings de variable sin uso
	robeLower.CanCollide = true
end

-- Selecciona 1 ítem ponderado por rareza desde una lista de candidatos y lo extrae
local function popWeightedItem(pool: { Types.AnimeItemDef }): Types.AnimeItemDef?
	if #pool == 0 then
		return nil
	end
	local totalWeight = 0
	for _, item in ipairs(pool) do
		local w = RARITY_WEIGHTS[item.Rarity or "Common"] or 3.0
		totalWeight += w
	end
	local roll = math.random() * totalWeight
	local acc = 0
	for idx, item in ipairs(pool) do
		acc += RARITY_WEIGHTS[item.Rarity or "Common"] or 3.0
		if roll <= acc then
			table.remove(pool, idx)
			return item
		end
	end
	return table.remove(pool, #pool)
end

local function rollItemIds(equippedItems: { string }, excludeIds: { string }?): { string }
	local pool: { Types.AnimeItemDef } = {}
	for _, itemDef in pairs(Items) do
		local skipUnique = itemDef.UniquePerRun == true and table.find(equippedItems, itemDef.Id) ~= nil
		local skipExcluded = excludeIds ~= nil and table.find(excludeIds, itemDef.Id) ~= nil
		if not skipUnique and not skipExcluded then
			table.insert(pool, itemDef)
		end
	end
	-- Si la exclusión dejó muy pocos ítems, permitir repetir del pool elegible
	if #pool < ShopNpcService.ITEMS_PER_PHASE and excludeIds ~= nil then
		table.clear(pool)
		for _, itemDef in pairs(Items) do
			local skipUnique = itemDef.UniquePerRun == true and table.find(equippedItems, itemDef.Id) ~= nil
			if not skipUnique then
				table.insert(pool, itemDef)
			end
		end
	end

	local chosenItemIds: { string } = {}
	local targetCount = math.min(ShopNpcService.ITEMS_PER_PHASE, #pool)
	for _ = 1, targetCount do
		local picked = popWeightedItem(pool)
		if picked then
			table.insert(chosenItemIds, picked.Id)
		end
	end
	return chosenItemIds
end

local function syncRerollFields(player: Player, offer: Types.ShopOfferState, downedAlliesCount: number?)
	local shopDef = RoguelikeConfig.GetShop(activeShopTier)
	local maxRerolls = if shopDef then shopDef.MaxRerolls else 2
	local rerollCost = if shopDef then shopDef.RerollPrice else 35
	local used = rerollsUsedByPlayer[player] or 0
	offer.ShopTier = activeShopTier
	offer.RerollsRemaining = math.max(0, maxRerolls - used)
	offer.RerollCost = rerollCost
	offer.BloodPactCost = if shopDef then shopDef.BloodPactLifePrice else 75
	offer.BloodPactPurchased = offer.PurchasedKeys[ShopNpcService.BLOOD_PACT_ITEM_ID] == true
	offer.CoopRescueCost = if shopDef then shopDef.CoopRescuePrice else 140
	if downedAlliesCount ~= nil then
		offer.DownedAlliesCount = downedAlliesCount
	elseif offer.DownedAlliesCount == nil then
		offer.DownedAlliesCount = 0
	end
end

-- Devuelve la oferta aleatoria del jugador para la fase actual (creándola si aún no existe)
function ShopNpcService.GetOrCreateOffer(
	player: Player,
	characterId: string,
	equippedItems: { string },
	ownedAugments: { [string]: boolean },
	extraLives: number,
	extraLivesBoughtRun: number,
	downedAlliesCount: number?
): Types.ShopOfferState
	local existing = offersByPlayer[player]
	if existing and existing.Round == activeRound then
		existing.ExtraLifeCost = ShopNpcService.ComputeExtraLifeCost(extraLivesBoughtRun)
		existing.ExtraLives = extraLives
		syncRerollFields(player, existing, downedAlliesCount)
		return existing
	end

	local chosenItemIds = rollItemIds(equippedItems, nil)

	-- Elegir 1 aumento aleatorio que el jugador todavía no tenga
	local availableAugments: { Types.AugmentDef } = {}
	for _, aug in ipairs(Augments.GetForCharacter(characterId)) do
		if not ownedAugments[aug.Id] then
			table.insert(availableAugments, aug)
		end
	end
	local chosenAugmentId: string? = nil
	if #availableAugments > 0 then
		chosenAugmentId = availableAugments[math.random(1, #availableAugments)].Id
	end

	local offer: Types.ShopOfferState = {
		Round = activeRound,
		ShopTier = activeShopTier,
		AugmentId = chosenAugmentId,
		ItemIds = chosenItemIds,
		PurchasedKeys = {},
		ExtraLifeCost = ShopNpcService.ComputeExtraLifeCost(extraLivesBoughtRun),
		ExtraLives = extraLives,
		MaxExtraLives = ShopNpcService.MAX_EXTRA_LIVES,
	}
	syncRerollFields(player, offer, downedAlliesCount)
	offersByPlayer[player] = offer
	return offer
end

-- Renueva los 4 ítems aleatorios del mercader si al jugador le quedan rerolls en esta tienda
function ShopNpcService.RerollOffer(
	player: Player,
	characterId: string,
	equippedItems: { string },
	ownedAugments: { [string]: boolean },
	extraLives: number,
	extraLivesBoughtRun: number,
	downedAlliesCount: number?
): (boolean, Types.ShopOfferState?, string?)
	local offer = ShopNpcService.GetOrCreateOffer(
		player,
		characterId,
		equippedItems,
		ownedAugments,
		extraLives,
		extraLivesBoughtRun,
		downedAlliesCount
	)
	local shopDef = RoguelikeConfig.GetShop(activeShopTier)
	local maxRerolls = if shopDef then shopDef.MaxRerolls else 2
	local used = rerollsUsedByPlayer[player] or 0
	if used >= maxRerolls then
		return false, offer, "No te quedan rerolls en esta tienda."
	end

	rerollsUsedByPlayer[player] = used + 1

	-- Conservar compra del aumento, Vida Extra y Pacto de Sangre, y limpiar solo los ítems rotados
	local oldItemIds = offer.ItemIds
	local nextPurchased: { [string]: boolean } = {}
	if offer.AugmentId and offer.PurchasedKeys[offer.AugmentId] then
		nextPurchased[offer.AugmentId] = true
	end
	if offer.PurchasedKeys[ShopNpcService.EXTRA_LIFE_ITEM_ID] then
		nextPurchased[ShopNpcService.EXTRA_LIFE_ITEM_ID] = true
	end
	if offer.PurchasedKeys[ShopNpcService.BLOOD_PACT_ITEM_ID] then
		nextPurchased[ShopNpcService.BLOOD_PACT_ITEM_ID] = true
	end
	offer.PurchasedKeys = nextPurchased
	offer.ItemIds = rollItemIds(equippedItems, oldItemIds)
	offer.ExtraLives = extraLives
	offer.ExtraLifeCost = ShopNpcService.ComputeExtraLifeCost(extraLivesBoughtRun)
	syncRerollFields(player, offer, downedAlliesCount)
	return true, offer, nil
end

-- Valida si el jugador puede comprar un artículo específico en la oferta actual
function ShopNpcService.CanBuy(
	player: Player,
	itemId: string,
	extraLives: number,
	downedAlliesCount: number?
): (boolean, string?)
	local offer = offersByPlayer[player]
	if not offer or offer.Round ~= activeRound then
		return false, "No hay oferta activa del mercader."
	end

	if itemId == ShopNpcService.EXTRA_LIFE_ITEM_ID then
		if offer.PurchasedKeys[ShopNpcService.EXTRA_LIFE_ITEM_ID] then
			return false, "Solo puedes comprar 1 Vida Extra por tienda."
		end
		if extraLives >= ShopNpcService.MAX_EXTRA_LIVES then
			return false, "Ya llevas el máximo de Vidas Extra."
		end
		return true, nil
	end

	if itemId == ShopNpcService.BLOOD_PACT_ITEM_ID then
		if offer.PurchasedKeys[ShopNpcService.BLOOD_PACT_ITEM_ID] then
			return false, "Ya aceptaste un Pacto de Sangre en esta tienda."
		end
		if extraLives >= ShopNpcService.MAX_EXTRA_LIVES then
			return false, "Ya llevas el máximo de Vidas Extra."
		end
		return true, nil
	end

	if itemId == ShopNpcService.COOP_RESCUE_ITEM_ID then
		if (downedAlliesCount or 0) <= 0 then
			return false, "No hay aliados caídos para rescatar."
		end
		return true, nil
	end

	if offer.PurchasedKeys[itemId] then
		return false, "Ya compraste este objeto en esta fase."
	end

	if offer.AugmentId == itemId then
		return true, nil
	end

	if table.find(offer.ItemIds, itemId) ~= nil then
		return true, nil
	end

	return false, "Ese objeto no está en la oferta de esta fase."
end

-- Marca un artículo como comprado y actualiza los datos de Vidas Extra en la oferta
function ShopNpcService.MarkPurchased(
	player: Player,
	itemId: string,
	newExtraLives: number,
	newExtraLivesBoughtRun: number
)
	local offer = offersByPlayer[player]
	if not offer then
		return
	end
	if itemId ~= ShopNpcService.COOP_RESCUE_ITEM_ID then
		offer.PurchasedKeys[itemId] = true
	end
	if itemId == ShopNpcService.BLOOD_PACT_ITEM_ID then
		offer.BloodPactPurchased = true
	end
	offer.ExtraLives = newExtraLives
	offer.ExtraLifeCost = ShopNpcService.ComputeExtraLifeCost(newExtraLivesBoughtRun)
end

return ShopNpcService
