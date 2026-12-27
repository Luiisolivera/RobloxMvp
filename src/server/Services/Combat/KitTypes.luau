--!strict
-- Contratos (solo servidor) que debe cumplir cada módulo de kit de personaje en Combat/Kits/.
-- Para crear un héroe nuevo: copia Kits/JJK_Limitless.luau, implementa Skill1/Skill2/Ultimate/PassiveTick
-- y pon `KitModule = "<NombreDelModulo>"` en su definición de Characters.luau.
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

export type BaseContext = {
	Player: Player,
	Character: Model,
	Root: BasePart,
	Humanoid: Humanoid,
	CharDef: Types.CharacterDef,
	Level: number,
	Rank: number,
	RankDef: Types.AbilityRankDef,
	GetEnemies: () -> { Model },
	FireEffect: (kind: string, data: { [string]: any }) -> (),
	HasAugment: (augmentId: string) -> boolean,
}

export type CastContext = BaseContext & {
	AbilityId: string,
	CastId: number,
	AimPoint: Vector3, -- Punto del cursor en el suelo (ya validado como Vector3 finito)
	AimDirection: Vector3, -- Dirección unitaria en el plano horizontal
	ManaSpent: number,
	ComputeDamage: (baseDamage: number, damageType: Types.DamageType?) -> number, -- Aplica atributos + ítems + buff de transformación activo
	GetBasicAttackDamage: () -> number, -- Daño actual de 1 ataque básico (escala con nivel, ítems y Modo Kurama)
	ApplyPowerBuff: (duration: number, powerBoost: number, attackSpeedBoost: number, healthRegenMult: number) -> (),
	ApplyCooldownAcceleration: (rateMult: number, duration: number) -> (),
	EndCooldownAcceleration: () -> (),
	GetLatestAimDirection: () -> Vector3,
	DealDamage: (enemy: Model, amount: number) -> boolean,
	RestoreMana: (amount: number) -> (),
	IsActive: () -> boolean, -- El lanzador sigue vivo y en la run
	GetAbilityRank: (slot: Types.UpgradableSlot) -> number,
	GetWeaponStance: () -> string,
	SetWeaponStance: (stance: string) -> (),
}

export type PassiveContext = BaseContext

export type CharacterKit = {
	-- El fin de sala conserva las cargas de la partida. El fin de partida también las elimina.
	Reset: ((player: Player, endRun: boolean) -> ())?,
	TryRecastUltimate: ((player: Player, character: Model, aimPoint: Vector3, aimDirection: Vector3) -> boolean)?,
	BasicAttack: ((ctx: CastContext) -> ())?,
	Passive: ((ctx: CastContext) -> ())?,
	Skill1: ((ctx: CastContext) -> ())?,
	Skill2: ((ctx: CastContext) -> ())?,
	Ultimate: ((ctx: CastContext) -> ())?,
	PassiveTick: ((ctx: PassiveContext) -> ())?,
	PassiveTickInterval: number?,
}

return {}
