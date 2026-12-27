--!strict
-- Tipos estrictos compartidos entre Servidor y Cliente para SalvandoDimensiones.
-- Punto único de verdad para contratos de datos entre los 4 roles del equipo.

-- [Cambio documentado — Rol 2, Héroe Naruto] Se habilita el universo "Naruto" para el Shinobi del Zorro.
export type UniverseId = "JJK" | "DragonBall" | "BlackClover" | "Naruto"

-- [Cambio documentado — Rol 2, Héroe Gojo] Se agrega el slot "Innate" (habilidad innata que escala con el nivel
-- del héroe sin gastar puntos). Ver docs/ARCHITECTURE.md §4 "Sistema de Héroes".
export type AbilitySlot = "Innate" | "Passive" | "Skill1" | "Skill2" | "Ultimate"

-- Tipo de daño utilizado para escalar ataque y defensa (Físico vs. Especial)
export type DamageType = "Physical" | "Special"

-- Valores base opcionales de los atributos derivados (antes de sumar Fuerza/Agilidad/Inteligencia)
export type CharacterBaseStats = {
	Health: number?,
	Mana: number?,
	PhysicalAttack: number?,
	SpecialAttack: number?,
	Defense: number?,
	SpecialDefense: number?,
	MoveSpeed: number?,
	AttackSpeed: number?,
}

-- Atributos primarios de un personaje (nivel 1 + ganancia por nivel)
export type CharacterAttributesDef = {
	Strength: number,
	Agility: number,
	Intelligence: number,
	StrengthPerLevel: number,
	AgilityPerLevel: number,
	IntelligencePerLevel: number,
	BaseStats: CharacterBaseStats?,
}

-- Atributos primarios y derivados ya calculados para un nivel concreto
export type DerivedAttributes = {
	Strength: number,
	Agility: number,
	Intelligence: number,
	MaxHealth: number,
	MaxMana: number,
	PhysicalAttack: number,
	SpecialAttack: number,
	Defense: number,
	SpecialDefense: number,
	MoveSpeedBonusPercent: number,
	AttackSpeedBonusPercent: number,
}

-- Slots que se suben con puntos de habilidad (estilo Dota: 1 punto por nivel de héroe)
export type UpgradableSlot = "Passive" | "Skill1" | "Skill2" | "Ultimate"

-- Acciones que el cliente puede solicitar lanzar (intención; el servidor valida todo)
export type CastSlot = "BasicAttack" | "Passive" | "Skill1" | "Skill2" | "Ultimate"

-- Valores de una habilidad en un rango concreto (rango 1..MaxRank)
export type AbilityRankDef = {
	-- Recipiente Maldito. Las proporciones usan 1 = 100 % y el retraso se mide en segundos.
	AttackRatio: number?, -- Multiplicador por impacto sobre el ataque efectivo, sin volver a escalar por nivel.
	EchoDelay: number?,
	EchoMultiplier: number?, -- Sólo modifica el segundo golpe de Puño divergente.
	ProcChance: number?,
	DefenseBoost: number?, -- Defensa aditiva, no reducción directa de daño.
	ManaRegenBoost: number?,
	MaxHealthScale: number?,
	Damage: number?, -- Daño directo (o DPS si la habilidad es de daño por segundo)
	Cooldown: number?,
	ManaCost: number?,
	Radius: number?,
	Range: number?,
	Duration: number?,
	TickInterval: number?,
	SlowPercent: number?, -- Lentitud de movimiento (0..1)
	AttackSlowPercent: number?, -- Lentitud de ataque (0..1)
	PullSpeed: number?, -- Studs por segundo de atracción
	KnockbackDistance: number?, -- Studs de empuje
	ProjectileSpeed: number?,
	ChargeTime: number?,
	-- Campos adicionales para kits de invocación, evasión y transformación (ej. Shinobi del Zorro)
	CloneCount: number?,
	CloneDamageRatio: number?, -- Proporción del ataque de su dueño (0.20 = 20%)
	CloneHealthRatio: number?, -- Proporción de la vida máxima de su dueño (0.10 = 10%)
	DodgeChance: number?, -- Probabilidad de esquivar ataques enemigos (0..1)
	PowerBoost: number?, -- Bono porcentual de daño durante transformación (0.35 = +35%)
	AttackSpeedBoost: number?, -- Reducción porcentual de CD del ataque básico (0.25 = +25% cadencia)
	WalkSpeedBonus: number?,
	-- Campos adicionales para kits de cambio de arma e incapacitación (ej. Anulador de Magia)
	BurstCount: number?, -- Cantidad de ráfagas proyectiles en modo a distancia
	BurstDamage: number?, -- Daño base de cada proyectil de ráfaga
	StunDuration: number?, -- Duración de incapacitación en enemigos Comunes/Élite
	-- Campos adicionales para kits de viento, vuelo y recarga acelerada (ej. Elegido del Viento)
	HitsRequired: number?, -- Impactos requeridos para disparar efecto periódico (ej. Bendición de Sylph)
	CooldownSpeedMult: number?, -- Velocidad de recarga de habilidades activas (2.0 = doble de rápido)
	FlightHeight: number?, -- Altura de levitación/vuelo sobre el suelo (studs)
	FinalArrowDamage: number?, -- Daño base de la flecha final al terminar la transformación
	FinalArrowRange: number?, -- Alcance de la flecha final perforante
	FinalArrowRadius: number?, -- Radio de impacto de la flecha final perforante
	FinalArrowSpeed: number?, -- Velocidad de la flecha final perforante
}

export type AbilityDef = {
	Id: string,
	Slot: AbilitySlot,
	Name: string,
	Description: string,
	DamageType: DamageType?, -- Tipo de daño ("Physical" | "Special") para escalado y mitigación
	IsActive: boolean?, -- Si es true en el slot Passive, permite activarla con F / botón táctil
	-- Sistema de rangos (nuevo). Si se omiten, AbilityMath genera rangos heredados desde Cooldown/BaseDamage.
	MaxRank: number?,
	RequiredLevels: { number }?, -- Nivel de héroe requerido para cada rango
	Ranks: { AbilityRankDef }?,
	-- Campos heredados (personajes aún no rediseñados)
	Cooldown: number?,
	BaseDamage: number?,
	Range: number?,
	Radius: number?,
}

-- Habilidad innata: escala automáticamente con el nivel del héroe (no usa puntos)
export type InnateDef = {
	-- Recipiente Maldito. Las cargas dependen de aciertos y la forma alternativa comparte puntos y rangos.
	BonusPerStack: number?,
	MaxStacks: number?,
	PossessedKit: {
		BasicAttack: BasicAttackDef,
		Passive: AbilityDef,
		Skill1: AbilityDef,
		Skill2: AbilityDef,
	}?,
	Id: string,
	Name: string,
	Description: string,
	ManaCostReductionBase: number?, -- Reducción de coste de maná en nivel 1 (0..1)
	ManaCostReductionPerLevel: number?, -- Reducción adicional por cada nivel por encima de 1
	ManaCostReductionMax: number?, -- Tope de reducción
	HealthRegenBase: number?, -- Regeneración de vida por segundo en nivel 1
	HealthRegenPerLevel: number?, -- Regeneración de vida adicional por cada nivel por encima de 1
	NoMana: boolean?, -- Si es true, el héroe no posee ni gasta maná (ej. Antimagia)
	MaxHealthBonusBase: number?, -- Bono porcentual base a la vida máxima (0.10 = +10%)
	MaxHealthBonusPerLevel: number?, -- Bono porcentual adicional por nivel de héroe (0.002 = +0.2%)
	ManaRegenBonusBase: number?, -- Bono porcentual base de regeneración de maná en nivel 1 (0.25 = +25%)
	ManaRegenBonusPerLevel: number?, -- Bono porcentual adicional de regeneración de maná por nivel
	AirborneManaRegenBonus: number?, -- Bono extra al estar en el aire o volando (0.35 = +35%)
	OpenZoneManaRegenBonus: number?, -- Bono extra en zonas abiertas sin techo ni muros cercanos (0.20 = +20%)
}

-- Ataque básico (click izquierdo), sin coste de maná
export type BasicAttackDef = {
	Id: string,
	Name: string,
	Damage: number,
	DamageType: DamageType?, -- Tipo de daño ("Physical" | "Special")
	Cooldown: number,
	Range: number,
	ProjectileSpeed: number,
	HitRadius: number,
	Color: Color3,
}

-- Configuración opcional de pelo puntiagudo construido con partes cosméticas
export type HairConfig = {
	Enabled: boolean?,
	BaseColor: Color3?,
	TipColor: Color3?,
	SpikeCount: number?,
	SideSpikeBaseLength: number?,
	SideSpikeLengthStep: number?,
	SideSpikeLift: number?,
	TopSpikeCount: number?,
	TopSpikeBaseLength: number?,
	SpikeThickness: number?,
}

-- Configuración opcional de venda o visor sobre los ojos
export type BlindfoldConfig = {
	Enabled: boolean?,
	Color: Color3?,
	HeightScale: number?,
}

-- Configuración opcional de cuello alto del uniforme
export type CollarConfig = {
	Enabled: boolean?,
	Color: Color3?,
	TrimColor: Color3?,
	Height: number?,
	WidthScale: number?,
}

-- Apariencia opcional basada en HumanoidDescription y accesorios procedurales (respaldo MVP si no existe modelo 3D)
export type AppearanceDef = {
	Shirt: number?,
	Pants: number?,
	GraphicTShirt: number?,
	Face: number?,
	SkinColor: Color3?,
	HeadColor: Color3?,
	TorsoColor: Color3?,
	LeftArmColor: Color3?,
	RightArmColor: Color3?,
	LeftLegColor: Color3?,
	RightLegColor: Color3?,
	HairAccessory: string?,
	HatAccessory: string?,
	FaceAccessory: string?,
	NeckAccessory: string?,
	ShouldersAccessory: string?,
	FrontAccessory: string?,
	BackAccessory: string?,
	WaistAccessory: string?,
	HeightScale: number?,
	WidthScale: number?,
	DepthScale: number?,
	HeadScale: number?,
	Hair: HairConfig?,
	Blindfold: BlindfoldConfig?,
	Collar: CollarConfig?,
}

export type CharacterDef = {
	Id: string,
	Name: string,
	Universe: UniverseId,
	Rarity: "Rare" | "Epic" | "Legendary" | "Mythic",
	SelectorOrder: number?, -- Orden en el selector de héroes del Lobby
	BaseHealth: number,
	HealthPerLevel: number,
	BaseWalkSpeed: number,
	AttackPerLevel: number,
	Attributes: CharacterAttributesDef?, -- Atributos primarios opcionales; si se omiten se leen de CharacterAttributesConfig
	ModelTemplateName: string?,
	Appearance: AppearanceDef?, -- Skin por IDs/colores si no hay modelo 3D en Studio
	-- [Cambio documentado — Rol 2] Maná, poder por nivel, innata y ataque básico.
	-- Son opcionales para no romper personajes aún no rediseñados (se usan valores por defecto de Config.Hero).
	BaseMana: number?,
	ManaPerLevel: number?,
	BaseManaRegen: number?,
	ManaRegenPerLevel: number?,
	PowerPerLevel: number?, -- Multiplicador de daño por nivel (0.06 = +6% por nivel)
	KitModule: string?, -- Nombre del módulo en ServerScriptService.Server.Services.Combat.Kits
	Innate: InnateDef?,
	BasicAttack: BasicAttackDef?,
	Passive: AbilityDef,
	Skill1: AbilityDef,
	Skill2: AbilityDef,
	Ultimate: AbilityDef,
}

-- Sobreescritura cosmética de una habilidad para skins (colores, VFX propio, nombre, audio, animación)
export type AbilityVisualOverride = {
	PrimaryColor: Color3?,
	SecondaryColor: Color3?,
	VFXModule: string?,
	CustomName: string?,
	AnimationId: string?,
	SoundId: string?,
}

-- Definición declarativa de una skin de personaje (solo define lo que cambia respecto al héroe base)
export type SkinDef = {
	Id: string,
	CharacterId: string,
	Name: string,
	Rarity: "Rare" | "Epic" | "Legendary" | "Mythic",
	IsDefault: boolean?, -- Si es true, representa la apariencia predeterminada del personaje
	FragmentCost: number?,
	ModelTemplateName: string?, -- Prioridad 1: modelo 3D en ReplicatedStorage.Assets.Skins
	Appearance: AppearanceDef?, -- Prioridad 2: sobreescribe campos puntuales de HumanoidDescription
	AbilityVisuals: { [string]: AbilityVisualOverride }?, -- Claves: "BasicAttack", "Passive", "Skill1", "Skill2", "Ultimate"
}

export type ItemCategory = "Mobility" | "Offense" | "Defense" | "Utility"

export type ItemRarity = "Common" | "Rare" | "Epic"

export type AnimeItemDef = {
	Id: string,
	Name: string,
	AnimeInspiration: string,
	Category: ItemCategory,
	Rarity: ItemRarity?,
	Description: string,
	ShopCostGold: number,
	Cooldown: number?,
	UniquePerRun: boolean?,
	IsConsumable: boolean?,
	StatModifiers: {
		DamageMult: number?,
		CooldownReduction: number?,
		MaxHPBonus: number?,
		WalkSpeedBonus: number?,
		GrantsDash: boolean?,
		DashDistance: number?,
		PhysicalDamageMult: number?,
		SpecialDamageMult: number?,
		AttackSpeedBonus: number?,
		MaxManaBonus: number?,
		ManaRegenBonus: number?,
		NoManaCooldownFallback: number?,
		PhysicalDefenseBonus: number?,
		SpecialDefenseBonus: number?,
		RoomShieldPercent: number?,
		DodgeChanceBonus: number?,
		HealthRegenFlat: number?,
		CritChance: number?,
		CritDamageBonus: number?,
		LifestealPercent: number?,
		ExplosiveProcChance: number?,
		ExplosiveRadius: number?,
		ExplosiveDamageRatio: number?,
		OnHitSlowPercent: number?,
		OnHitSlowDuration: number?,
		DashDistanceBonusMult: number?,
		GoldRewardMult: number?,
		XpRewardMult: number?,
		ExtraLives: number?,
		InstantHealPercent: number?,
		InstantManaPercent: number?,
		NextRoomDamageBonus: number?,
		NextRoomAttackSpeedBonus: number?,
	}?,
}

-- Estado de la oferta aleatoria del Mercader Dimensional en una fase
export type ShopOfferState = {
	Round: number,
	ShopTier: number?,
	RerollsRemaining: number?,
	RerollCost: number?,
	AugmentId: string?,
	ItemIds: { string },
	PurchasedKeys: { [string]: boolean },
	ExtraLifeCost: number,
	ExtraLives: number,
	MaxExtraLives: number,
	BloodPactCost: number?,
	BloodPactPurchased: boolean?,
	CoopRescueCost: number?,
	DownedAlliesCount: number?,
}

-- Aumentos estilo Dota 2: mejoras específicas de un héroe compradas en la Tienda Entre Salas con Oro
export type AugmentDef = {
	Id: string,
	CharacterId: string,
	Name: string,
	Description: string,
	ShopCostGold: number,
	ManaRegenBonus: number?, -- +X% de regeneración de maná (0.25 = +25%)
}

-- Estado del héroe durante una run (servidor autoritativo; el cliente recibe una copia)
export type HeroSnapshot = {
	CharacterId: string,
	Level: number,
	Xp: number,
	XpToNext: number,
	SkillPoints: number,
	AbilityRanks: { [string]: number },
	MaxMana: number,
	Augments: { string },
	WeaponStance: string?, -- Postura activa de arma para kits duales ("Melee" | "Ranged")
}

export type EnemyTier = "Common" | "Elite" | "MiniBoss" | "FinalBoss"

export type EnemyArchetypeDef = {
	Id: string,
	Name: string,
	Universe: UniverseId,
	Tier: EnemyTier,
	TemplateName: string,
	BaseHealth: number,
	BaseDamage: number,
	DamageType: DamageType?, -- Tipo de daño que inflige el enemigo ("Physical" | "Special")
	WalkSpeed: number,
	AttackRange: number,
	AttackCooldown: number,
	GoldReward: number,
	FragmentReward: number,
	PrimaryColor: Color3,
	Appearance: AppearanceDef?,
}

-- Definición declarativa de un arco narrativo dentro de un universo (3 arcos por mundo)
export type ArcDef = {
	Id: string,
	Order: number,
	DisplayName: string,
	Description: string,
	BossPool: { string }?,
}

export type UniverseThemeDef = {
	Id: UniverseId,
	DisplayName: string,
	Description: string,
	FloorColor: Color3,
	AccentNeonColor: Color3,
	PillarColor: Color3,
	FogColor: Color3,
	TotalRounds: number,
	MiniBossRounds: { number },
	FinalBossRound: number,
	Arcs: { ArcDef }?,
}

-- Información de la zona de combate activa (enviada al cliente para Minimapa y HUD)
export type ActiveZoneInfo = {
	Id: string,
	Name: string,
	Shape: "Circle" | "Rect",
	Center: Vector3,
	Radius: number?,
	HalfSizeX: number?,
	HalfSizeZ: number?,
	ExitPos: Vector3?,
}

export type PetDef = {
	Id: string,
	Name: string,
	Rarity: "Rare" | "Epic" | "Legendary" | "Mythic",
	FragmentCost: number,
	Description: string,
	PrimaryColor: Color3,
	AccentColor: Color3,
}

export type PartyVisibility = "Public" | "Private"

export type PartyMemberInfo = {
	UserId: number,
	Name: string,
	IsLeader: boolean,
}

export type PartySnapshot = {
	PartyId: string,
	LeaderUserId: number,
	Visibility: PartyVisibility,
	InviteCode: string?,
	MaxPlayers: number,
	SelectedUniverse: UniverseId?,
	InRun: boolean,
	Members: { PartyMemberInfo },
}

export type PublicProfileSnapshot = {
	Fragments: number,
	BestRound: number,
	GachaCost: number,
	UnlockedCharacters: { [string]: boolean },
	UnlockedSkins: { [string]: boolean },
	EquippedSkins: { [string]: string },
	UnlockedPets: { [string]: boolean },
	EquippedPetId: string?,
}

export type PartyInfo = {
	PartyId: string,
	LeaderUserId: number,
	Visibility: PartyVisibility,
	InviteCode: string?,
	MaxPlayers: number,
	MemberUserIds: { number },
	SelectedUniverse: UniverseId?,
	InRun: boolean,
}

export type PermanentPlayerProfile = {
	Fragments: number,
	BestRound: number,
	UnlockedCharacters: { [string]: boolean },
	EquippedCharacterId: string,
	UnlockedSkins: { [string]: boolean },
	EquippedSkins: { [string]: string },
	UnlockedPets: { [string]: boolean },
	EquippedPetId: string?,
	UnlockedCosmetics: { [string]: boolean },
}

export type RunPlayerState = {
	InRun: boolean,
	CharacterId: string,
	Level: number,
	RunGold: number,
	EquippedItems: { string },
	DamageMult: number,
	CooldownMult: number,
	MaxHPBonus: number,
}

return {}
