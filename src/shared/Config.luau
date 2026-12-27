--!strict
-- Configuración compartida entre Servidor y Cliente para la Demo

local Config = {}

-- [Provisional] Selector rápido para cambiar entre mapas de minijefes/jefes del arco Naruto.
-- Cambia EnableStageSwitcher a false antes de publicar la versión final.
Config.Debug = {
	EnableStageSwitcher = true,
}

-- Tramo de mazmorra prototipo desactivado: el core loop oficial corre 10 salas (RoguelikeConfig).
Config.DungeonPrototype = {
	Enabled = false,
	MinibossRound = 4,
	Waves = {
		[1] = { "Melee", "Melee", "Melee", "Melee" },
		[2] = { "Melee", "Archer", "Melee", "Archer", "Melee", "Melee" },
	},
}

-- Galería de exhibición e inspección de modelos/animaciones en el Lobby (desactivar en producción si se requiere)
Config.Gallery = {
	Enabled = true,
}

Config.Game = {
	LobbyPosition = Vector3.new(0, 6, 0),
	ArenaCenter = Vector3.new(0, 6, 160),
	ArenaRadius = 62,
	BasePlayerHealth = 120,
	BaseWalkSpeed = 20,
}

-- [Cambio documentado — Rol 2, Héroe Gojo] La antigua habilidad única de demo ("Corte Dimensional")
-- se reemplaza por el sistema de héroes: ataque básico + Pasiva + Skill1 + Skill2 + Ultimate + Innata.

-- Ataque básico por defecto para personajes que aún no definen BasicAttack propio
Config.DefaultBasicAttack = {
	Id = "DimensionalStrike",
	Name = "Corte Dimensional",
	Damage = 16,
	Cooldown = 0.5,
	Range = 55,
	ProjectileSpeed = 110,
	HitRadius = 5,
	Color = Color3.fromRGB(90, 210, 255),
}

-- Progresión del héroe dentro de la run (nivel 1 -> 15, 1 punto de habilidad por nivel)
Config.Hero = {
	DefaultCharacterId = "JJK_Limitless", -- Temporal hasta que Rol 1 conecte la selección de héroe
	MaxLevel = 15,
	-- Valores por defecto si el personaje no define maná propio
	DefaultBaseMana = 250,
	DefaultManaPerLevel = 20,
	DefaultManaRegen = 5,
	DefaultManaRegenPerLevel = 0.4,
	DefaultPowerPerLevel = 0.05,
	-- Requisitos de nivel por rango (regla de Dota adaptada a 15 niveles)
	BasicRequiredLevels = { 1, 3, 5, 7 },
	UltimateRequiredLevels = { 4, 8, 12 },
	-- Experiencia: XP necesaria para pasar del nivel L al L+1 = Base + PerLevel * (L - 1)
	XpToNextBase = 100,
	XpToNextPerLevel = 15,
	XpPerCommonKill = 22,
	XpPerBossKill = 130,
	XpPerRoomClear = 65,
	XpRoomScale = 0.15, -- +15% de XP por cada antesala superada
	-- Nivel mínimo garantizado al limpiar cada sala de combate/minijefe (la 8ª deja a todos en nivel 15 para el Jefe Final)
	MinLevelAfterRoom = {
		[1] = 3,
		[2] = 5,
		[4] = 8,
		[5] = 10,
		[7] = 12,
		[8] = 15,
	} :: { [number]: number },
	-- Resistencia a control de masas por tipo de enemigo (1 = efecto completo)
	CrowdControl = {
		Common = { Slow = 1.0, Pull = 1.0, Knockback = 1.0 },
		Elite = { Slow = 0.75, Pull = 0.5, Knockback = 0.6 },
		Boss = { Slow = 0.5, Pull = 0.0, Knockback = 0.25 },
	},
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
		AttackRange = 6.0,
		AttackCooldown = 1.1,
		GoldReward = 6,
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
		GoldReward = 65,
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
