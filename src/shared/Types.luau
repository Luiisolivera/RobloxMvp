--!strict
-- Tipos estrictos compartidos entre Servidor y Cliente para SalvandoDimensiones.
-- Punto único de verdad para contratos de datos entre los 4 roles del equipo.

export type UniverseId = "JJK" | "DragonBall" | "BlackClover"

export type AbilitySlot = "Passive" | "Skill1" | "Skill2" | "Ultimate"

export type AbilityDef = {
	Id: string,
	Slot: AbilitySlot,
	Name: string,
	Description: string,
	Cooldown: number,
	BaseDamage: number,
	Range: number?,
	Radius: number?,
}

export type CharacterDef = {
	Id: string,
	Name: string,
	Universe: UniverseId,
	Rarity: "Rare" | "Epic" | "Legendary" | "Mythic",
	BaseHealth: number,
	HealthPerLevel: number,
	BaseWalkSpeed: number,
	AttackPerLevel: number,
	ModelTemplateName: string?,
	Passive: AbilityDef,
	Skill1: AbilityDef,
	Skill2: AbilityDef,
	Ultimate: AbilityDef,
}

export type ItemCategory = "Mobility" | "Offense" | "Defense" | "Utility"

export type AnimeItemDef = {
	Id: string,
	Name: string,
	AnimeInspiration: string,
	Category: ItemCategory,
	Description: string,
	ShopCostGold: number,
	Cooldown: number?,
	StatModifiers: {
		DamageMult: number?,
		CooldownReduction: number?,
		MaxHPBonus: number?,
		WalkSpeedBonus: number?,
		GrantsDash: boolean?,
		DashDistance: number?,
	}?,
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
	WalkSpeed: number,
	AttackRange: number,
	AttackCooldown: number,
	GoldReward: number,
	FragmentReward: number,
	PrimaryColor: Color3,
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
}

export type PartyVisibility = "Public" | "Private"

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
