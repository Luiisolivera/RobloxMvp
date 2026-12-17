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

- `CastAbility (Client -> Server)`: Envía `{ Slot: AbilitySlot | "ItemDash", AimDirection: Vector3 }`. El servidor valida estado de vida, pertenencia a run y cooldown antes de aplicar daño o movimiento.
- `AbilityEffect (Server -> AllClients)`: Notifica origen, dirección, tipo de habilidad/VFX y eventos de impacto (`Hit`) para que `VFXController` dibuje proyectiles, estelas y números de daño sin crear piezas físicas en el servidor.
- `BuyShopItem (Client -> Server)`: Envía `itemId: string`. El servidor verifica fase `"Shop"`, descuenta `RunGold` y añade el ítem al inventario temporal del jugador.
- `NextRound (Client -> Server)`: Solicita avanzar al siguiente piso tras limpiar sala/tienda.
- `GameStateUpdate (Server -> Client)`: Sincroniza estado del jugador (`RunGold`, `Fragments`, `Level`, `EquippedItems`) y estado del piso (`Universe`, `Round`, `Phase`, progreso de enemigos/jefe y misión secundaria activa).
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
