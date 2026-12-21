# Arquitectura Técnica — SalvandoDimensiones

## 1. Principios Arquitectónicos
1. **Separación Estricta de Datos y Lógica:**
   - Todos los balances, estadísticas de personajes, ítems anime, universos y enemigos viven como tablas declarativas puras en `src/shared/Definitions/` tipadas mediante `src/shared/Types.luau`.
   - Agregar un personaje #11 o un ítem nuevo a la tienda nunca debe requerir reescribir `GameServer.server.luau`.
2. **Autoridad Total en Servidor:**
   - El servidor (`ServerScriptService.Server`) es dueño del estado de las salas (`PartyService`), vida, daño, enfriamientos (`CombatService`), spawns e IA (`EnemyService`), generación de escenarios (`MapBuilder`) y guardado de datos (`ProgressionService`).
3. **Cliente Reactivo y Ligero:**
   - El cliente (`StarterPlayerScripts.Client`) gestiona únicamente cámara isométrica (`CameraController`), lectura de inputs (`InputController`), renderizado de interfaz en español (`UIController`) y efectos visuales/sonoros (`VFXController`).

---

## 2. Flujo de Red (`ReplicatedStorage.Remotes`)

- `CastAbility (Client -> Server)`: Envía `(slot: "BasicAttack" | "Skill1" | "Skill2" | "Ultimate" | "ItemDash", aimPoint: Vector3)`. El servidor valida estado de vida, pertenencia a run, rango desbloqueado (`rank > 0`), enfriamiento y coste de maná con reducción de Innata (ej. *Seis Ojos*).
- `LevelUpAbility (Client -> Server)`: Envía `(slot: "Passive" | "Skill1" | "Skill2" | "Ultimate")`. El servidor valida puntos disponibles (`SkillPoints > 0`), rango máximo y nivel mínimo requerido estilo Dota (`{1, 3, 5, 7}` para básicas/pasiva y `{4, 8, 12}` para definitiva).
- `AbilityEffect (Server -> Client / AllClients)`: Notifica `"Cast"`, `"Impact"`, `"Charge"`, `"Hit"`, `"Dash"`, `"Cooldown"` y `"Rejected"` para que `VFXController` y `UIController` rendericen proyectiles, esferas, números de daño y enfriamientos sin crear piezas físicas en el servidor.
- `BuyShopItem (Client -> Server)`: Envía `itemId: string` (soporta **Aumentos exclusivos del héroe** de `Definitions/Augments.luau`, **Ítems Anime universales** de `Definitions/Items.luau` y mejoras rápidas de `Config.ShopItems`).
- `SelectCharacter (Client -> Server)`: Envía `characterId: string` mientras el jugador está en el Lobby para equipar cualquiera de los héroes con `KitModule` activo (`JJK_Limitless`, `NAR_FoxNinja`, etc.).
- `NextRound (Client -> Server)`: Solicita avanzar a la siguiente sala tras limpiar una Antesala / Tienda.
- `GameStateUpdate (Server -> Client)`: Sincroniza monedas, estado de la sala (`Round` 1..5, `TotalRounds = 5`, `IsFinalBoss`) y `HeroSnapshot` (`Level` 1..15, `Xp`, `XpToNext`, `SkillPoints`, `AbilityRanks`, `MaxMana`, `Augments`).
- **Atributos Replicados:**
  - `Player`: `Mana`, `MaxMana` (actualizados 5 veces/s por `HeroRuntime` para evitar tráfico excesivo de Remotes).
  - `Character`: `PassiveAuraId`, `PassiveAuraRadius` (para renderizar anillos de aura como *Infinito* en cliente).
  - `Enemy Model`: `SpeedMult`, `AttackSpeedMult`, `DisplacedUntil` (escritos por `StatusEffects` y respetados por la IA de `EnemyService`).
- *(Expansión Rol 1)* `PartyAction` y `LobbyStoreAction`: Remotes dedicados a crear/unirse a salas de 4 jugadores y realizar tiradas de Gacha o equipar Skins/Mascotas en el Lobby.

---

## 3. Gestión de Assets Predefinidos en Roblox Studio

- El registro canónico vive en `src/shared/AssetRegistry.luau`.
- Al arrancar el servidor, `AssetRegistry.EnsureAssetFolders()` garantiza que `ReplicatedStorage.Assets` contenga las subcarpetas:
  - `Enemies/` (modelos R15 riggeados para enemigos comunes y élites; fallback automático a `ReplicatedStorage.Assets.CommonEnemy`).
  - `Bosses/` (modelos R15 o rigs especiales para minijefes y jefes finales).
  - `Characters/` (modelos/accesorios específicos de cada héroe anime y sus skins).
  - `Items/` (modelos visuales como el *Equipo de Maniobras 3D*).
  - `VFX/`, `Animations/`, `Audio/`.
- `default.project.json` protege `Workspace` y `ReplicatedStorage.Assets` con `"$ignoreUnknownInstances": true`.
- Los modelos de jefes (`BossRelojAsset`, `VettoRig`, `PainAsset`, `JogoAsset`) se montan explícitamente en `ServerStorage` desde `art/Bosses/<Nombre>/` y se excluyen del auto-montaje de `ReplicatedStorage.Assets.Bosses` en `build_rbxlx.py`.
- La exhibición e inspección local de la Galería del Lobby (`ReplicatedStorage.GalleryModels`, `src/server/Maps/Gallery/`, `src/client/Controllers/GalleryInspection.luau`) se activa/desactiva mediante `Config.Gallery.Enabled` en `src/shared/Config.luau`.

---

## 4. Sistema Modular de Héroes y Registro de Cambios Entre Roles

### Módulos del Sistema de Héroes (Propietario: Rol 2)
- `src/shared/AbilityMath.luau`: Fórmulas compartidas entre servidor y tooltips (daño por nivel, coste de maná con Innata, enfriamientos, XP por nivel, validación `CanRankUp` y fallback automático para personajes con datos heredados).
- `src/shared/Definitions/Augments.luau`: Aumentos exclusivos por personaje comprables en la Tienda Entre Salas.
- `src/server/Services/Combat/HeroRuntime.luau`: Estado en memoria por jugador durante la run (Nivel 1..15, XP, puntos, rangos, maná, regeneración, enfriamientos y aumentos).
- `src/server/Services/Combat/StatusEffects.luau`: Control de masas autoritativo (lentitud donde gana el mayor efecto, atracción `Pull` y empuje `Knockback` contenidos dentro de la arena, con resistencias `Common` / `Elite` / `Boss`).
- `src/server/Services/Combat/CombatUtil.luau` y `KitTypes.luau`: Simulación de proyectiles en servidor (solo hitbox) y contratos estrictos `--!strict` para kits.
- `src/server/Services/Combat/Kits/JJK_Limitless.luau`: Primer kit completo (*Hechicero del Infinito*).

### Enganches Mínimos Documentados en Archivos de Otros Roles
1. **Rol 1 (`src/shared/Types.luau`, `src/server/GameServer.server.luau`):**
   - Se agregaron tipos retrocompatibles (`InnateDef`, `BasicAttackDef`, `AbilityRankDef`, `AugmentDef`, `HeroSnapshot`, `UpgradableSlot`, `CastSlot`).
   - `GameServer` delega `CastAbility` y `LevelUpAbility` a `CombatService`, otorga XP por muerte/sala a `HeroRuntime`, soporta compra de Aumentos e Ítems Anime, y estructura la run en **4 Antesalas + Sala 5 Jefe Final** garantizando Nivel 15 al entrar al Jefe Final.
2. **Rol 3 (`src/server/EnemyService.luau`, `src/shared/Definitions/Universes.luau`):**
   - En `EnemyService`, se fijó `root:SetNetworkOwner(nil)` al crear enemigos y el bucle de IA lee `SpeedMult`, `AttackSpeedMult` y `DisplacedUntil`.
   - En `Universes`, `TotalRounds = 5`, `MiniBossRounds = { 2, 4 }`, `FinalBossRound = 5`.
3. **Rol 4 (`src/client/ClientController.client.luau`, `Controllers/UIController.luau`, `Controllers/VFXController.luau`, `Controllers/VFX/JJK_Limitless.luau`):**
   - HUD en español estilo Dota 2 (5 tarjetas, barra de maná, barra de XP, insignia de Innata, botones `+` y tooltips), Tienda con sección de Aumentos + Ítems Anime, y VFX 100% en cliente para Azul, Rojo, Púrpura e Infinito.

### Guía Rápida: Cómo Crear un Nuevo Héroe
1. **Datos (`src/shared/Definitions/Characters/<HeroId>.luau`):** Define `BaseMana`, `ManaPerLevel`, `BaseManaRegen`, `ManaRegenPerLevel`, `PowerPerLevel`, `Innate`, `BasicAttack`, `Ranks` en sus 4 habilidades y `KitModule = "<HeroId>"` (se auto-registra en `Characters/init.luau`).
2. **Skins (`src/shared/Definitions/Skins/<HeroId>/`):** Crea `Default.luau` y las skins adicionales.
3. **Aumentos (`src/shared/Definitions/Augments.luau`):** Añade 2–3 entradas con `CharacterId = "<HeroId>"`.
4. **Lógica de Servidor (`src/server/Services/Combat/Kits/<HeroId>.luau`):** Copia `JJK_Limitless.luau` e implementa `Skill1`, `Skill2`, `Ultimate` y opcionalmente `PassiveTick` usando `CombatUtil` y `StatusEffects`.
5. **VFX en Cliente (`src/client/Controllers/VFX/Heroes/<HeroId>.luau`):** Crea sus efectos cosméticos y enrútalos por `AbilityId` en `VFXController.HandleEffect`. No hace falta tocar `GameServer`, `HeroRuntime` ni `UIController`.
