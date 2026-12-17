--!strict
-- Configuración compartida entre Servidor y Cliente para la Demo

local Config = {}

Config.Game = {
	LobbyPosition = Vector3.new(0, 6, 0),
	ArenaCenter = Vector3.new(0, 6, 160),
	ArenaRadius = 62,
	BasePlayerHealth = 120,
	BaseWalkSpeed = 20,
}

-- Personaje simple con 1 sola habilidad principal
Config.Ability = {
	Name = "Corte Dimensional",
	KeyHint = "E / Click",
	BaseDamage = 28,
	BaseCooldown = 1.25,
	ProjectileSpeed = 95,
	ProjectileRange = 85,
	HitRadius = 7.5,
	Knockback = 24,
}

-- Configuración de Rondas y Enemigos
Config.Rounds = {
	EnemiesPerRoundBase = 6,
	EnemiesPerRoundIncrement = 2,
	MaxSimultaneousEnemies = 5,
	SpawnInterval = 1.8,

	CommonEnemy = {
		Name = "Sombra de la Grieta",
		BaseHealth = 55,
		HealthScalePerRound = 1.35,
		BaseDamage = 10,
		DamageScalePerRound = 1.2,
		WalkSpeed = 13,
		AttackRange = 5.5,
		AttackCooldown = 1.1,
		GoldReward = 15,
		Color = Color3.fromRGB(165, 55, 255),
	},

	BossEnemy = {
		Name = "Guardián del Torneo",
		BaseHealth = 260,
		HealthScalePerRound = 1.45,
		BaseDamage = 20,
		DamageScalePerRound = 1.25,
		WalkSpeed = 14.5,
		AttackRange = 8.0,
		AttackCooldown = 1.35,
		GoldReward = 80,
		FragmentReward = 25,
		Color = Color3.fromRGB(255, 55, 75),
	},
}

-- Tienda temporal entre salas (se reinicia al morir)
Config.ShopItems = {
	{
		Id = "DamageBoost",
		Name = "Filo Astral",
		Description = "+30% Daño de habilidad (esta run)",
		Cost = 50,
		Type = "DamageMult",
		Value = 0.30,
	},
	{
		Id = "CooldownBoost",
		Name = "Reloj Roto",
		Description = "-18% Cooldown de habilidad (esta run)",
		Cost = 60,
		Type = "CooldownMult",
		Value = 0.18,
	},
	{
		Id = "FullHeal",
		Name = "Elixir Dimensional",
		Description = "Restaura 100% de vida y +25 Vida Máx",
		Cost = 40,
		Type = "HealAndMaxHP",
		Value = 25,
	},
}

return Config
