---
description: Contexto Maestro oficial de SalvandoDimensiones para guiar a Antigravity en diseño, arquitectura Luau, roles del equipo de 4 personas y sincronización segura con Roblox Studio.
---

# Contexto Maestro — SalvandoDimensiones

Este documento es la **fuente de verdad obligatoria** para cualquier agente de IA (**Antigravity**) que asista a cualquiera de los 4 integrantes del equipo. Léelo y respétalo antes de proponer diseño, crear scripts o usar herramientas MCP de `Roblox_Studio`.

---

## 1. Visión e Identidad del Juego

- **Título:** **SalvandoDimensiones**
- **Género y Referencias:** Roguelike cooperativo de acción en vista isométrica 2.5D inspirado en **Hades** (combate ágil por salas/pisos, cámara cenital fija, mejoras de run, Lobby central) y **Soul Knight** (co-op hasta 4 jugadores, héroes con kits únicos, ítems universales divertidos en tienda, mazmorras temáticas y jefes intensos).
- **Premisa / Lore:** Colapsos multiversales están fracturando distintas dimensiones del anime. Equipos de **1 a 4 jugadores** eligen a su héroe en el Lobby, forman sala (pública o privada) y cruzan una **Grieta Dimensional** que los transporta a un universo anime en peligro para superar pisos llenos de enemigos y derrotar al villano principal.

---

## 2. Alcance Oficial del MVP

1. **Estructura de una Run (10 Rondas / Pisos):**
   - Cada incursión consta de **10 rondas**.
   - Incluye **hasta 2 Minijefes** intermedios (por defecto en rondas `4` y `7`) y **1 Jefe Final** en la ronda `10`.
   - Entre pisos/jefes se habilita la **Tienda Entre Salas** y el portal al siguiente piso.
2. **3 Universos Elegibles / Aleatorios al Cruzar la Grieta:**
   - `JJK` — *Jujutsu Kaisen* (Dominio Maldito).
   - `DragonBall` — *Dragon Ball* (Planeta Devastado).
   - `BlackClover` — *Black Clover* (Mazmorra de Maná).
   - *(En fases posteriores se sumarán más universos como Naruto, Shingeki no Kyojin, etc.).*
3. **Plantel Mínimo de 10 Personajes Jugables (>= 3 por Universo):**
   - Cada personaje tiene un **kit único** compuesto por:
     - `Passive`: **1 Habilidad Pasiva** inherente.
     - `Skill1` y `Skill2`: **2 Habilidades Normales** activas.
     - `Ultimate`: **1 Habilidad Definitiva** de alto impacto.
   - **Progresión en Run:** El personaje **sube de nivel conforme avanza por los pisos**, escalando vida y poder de ataque.
4. **Ítems Comunes de Temática Anime (Tienda Entre Salas):**
   - Comprables con `Oro` durante la run por **cualquier personaje** sin importar su universo.
   - Otorgan mejoras o mecánicas activas transversales (ejemplo canónico: *Equipo de Maniobras 3D de SNK*, que habilita un pequeño **Dash** con `LeftShift`).
5. **Multijugador Cooperativo (Hasta 4 Jugadores):**
   - **Salas Públicas y Privadas** (con código de invitación) en el Lobby.
   - **Matchmaking rápido** para completar equipos de hasta 4 personas antes de iniciar la run.
6. **Doble Economía y Meta-Progresión:**
   - **Oro (Temporal de la Run):** Se obtiene matando enemigos/completando pisos, se gasta en la Tienda Entre Salas y **se pierde al morir o finalizar la run**.
   - **Fragmentos Dimensionales (Permanentes — `DataStoreService`):** Se conservan siempre y se gastan en el Lobby en **Gacha de personajes, Skins, Mascotas (Pets) y Cosméticos**.
7. **Salas Procedurales, Enemigos Adaptativos y Misiones Secundarias:**
   - Las salas/escenarios se **generan proceduralmente en código Luau**, adaptando paleta, iluminación, obstáculos y enemigos al universo activo (`JJK`, `DragonBall`, `BlackClover`).
   - Los pisos incluyen **Enemigos Comunes** temáticos, **Enemigos de Élite**, **Misiones Secundarias** opcionales (contrarreloj, caza de élites, sellos) y **Jefes** con mecánicas propias de su personaje.
8. **Cámara y Plataformas:**
   - **Cámara cenital isométrica 2.5D fija** (`Offset = (42, 58, 42)`, `FOV = 32`) con apuntado al plano horizontal del cursor.
   - **MVP enfocado 100% en PC** (Teclado + Mouse), manteniendo el input desacoplado en `InputController.luau` para agregar soporte **Móvil y Consola** en fases posteriores sin reescribir habilidades.

---

## 3. Arquitectura del Repositorio (`src/`)

Todo el código fuente vive en `src/` y se sincroniza hacia Roblox Studio:

```text
src/
├── shared/                          # -> ReplicatedStorage.Shared
│   ├── Config.luau                  # Constantes globales de balance y cámara/arena base
│   ├── Types.luau                   # Contratos de tipos estrictos compartidos (CharacterDef, AnimeItemDef, etc.)
│   ├── AssetRegistry.luau           # PlaceId (71010396569731), AssetIds y rutas de ReplicatedStorage.Assets
│   └── Definitions/                 # Datos declarativos puros (evita acoplar datos con lógica)
│       ├── Universes.luau           # Paletas, pisos de minijefes y jefe final por universo
│       ├── Characters.luau          # Los 10+ personajes con Pasiva, Skill1, Skill2 y Ultimate
│       ├── Items.luau               # Ítems anime universales de la tienda (ej. ODM_Gear_SNK)
│       └── Enemies.luau             # Arquetipos Comunes, Élites, Minijefes y Jefes por universo
├── server/                          # -> ServerScriptService.Server
│   ├── GameServer.server.luau       # Punto de entrada del servidor y orquestación del loop
│   ├── MapBuilder.luau              # Generación procedural en código de Lobby y Salas por universo
│   ├── EnemyService.luau            # Spawn, plantillas 3D e IA de enemigos/jefes
│   └── Services/                    # Servicios modulares por dominio
│       ├── PartyService.luau        # Salas públicas/privadas y matchmaking de 4 jugadores
│       ├── CombatService.luau       # Ejecución autoritativa de kits de personajes e ítems activos (Dash)
│       ├── ProgressionService.luau  # Nivel por piso, Fragmentos, DataStore, Gacha, Skins y Mascotas
│       └── MissionService.luau      # Misiones secundarias dentro de las salas procedurales
└── client/                          # -> StarterPlayer.StarterPlayerScripts.Client
    ├── ClientController.client.luau # Punto de entrada del cliente
    └── Controllers/                 # Controladores modulares de cliente
        ├── CameraController.luau    # Cámara isométrica 2.5D y screen shake
        ├── InputController.luau     # Mapeo desacoplado de acciones (PC hoy -> Móvil/Consola post-MVP)
        ├── UIController.luau        # Pantallas en español: Salas, Selección, HUD, Tienda, Gacha
        └── VFXController.luau       # Efectos visuales en cliente, estelas y números de daño
```

---

## 4. División del Equipo (4 Roles) y Propiedad de Archivos

Para evitar conflictos de `git merge` entre los 4 desarrolladores, cada rol es propietario principal de sus módulos. **Si un agente trabaja en la tarea de un rol, debe evitar modificar archivos de otro rol salvo que sea estrictamente necesario para integrar contratos en `Types.luau`.**

| Rol | Nombre del Rol | Responsabilidades Clave | Archivos Propietarios |
| :--- | :--- | :--- | :--- |
| **Rol 1** | **Core, Red, Salas y Meta-Progresión** | Flujo de 10 rondas, Salas Públicas/Privadas + Matchmaking (4 jugadores), DataStore de Fragmentos, Gacha, Skins y Mascotas. | `GameServer.server.luau`, `Services/PartyService.luau`, `Services/ProgressionService.luau`, `shared/Types.luau` |
| **Rol 2** | **Combate, Héroes (10+) e Ítems Anime** | Programar Pasiva + 2 Skills + Ultimate de los 10+ personajes, subida de nivel en run e ítems comunes de tienda (ej. Dash SNK). | `Services/CombatService.luau`, `Definitions/Characters.luau`, `Definitions/Items.luau`, `Controllers/InputController.luau` |
| **Rol 3** | **Mundos Procedurales, IA y Jefes** | Generación procedural de salas por universo en código, misiones secundarias, enemigos comunes/élites, 2 minijefes y jefe final, rigging 3D. | `MapBuilder.luau`, `EnemyService.luau`, `Services/MissionService.luau`, `Definitions/Universes.luau`, `Definitions/Enemies.luau`, `AssetRegistry.luau` |
| **Rol 4** | **UI, Cámara, VFX, Animación y Audio** | Interfaces en español (Salas, Selección de héroe, HUD de 4 skills, Tienda, Gacha/Cosméticos), VFX en cliente, animaciones R15 y SFX. | `ClientController.client.luau`, `Controllers/UIController.luau`, `Controllers/VFXController.luau`, `Controllers/CameraController.luau`, `ReplicatedStorage.Assets.VFX/Animations` |

*(Ver guía operativa completa en `docs/TEAM_WORKFLOW.md`).*

---

## 5. Reglas Estrictas de Código para Antigravity

1. **Tipado Estricto Obligatorio:** Todo archivo `.luau` DEBE iniciar con `--!strict` en la primera línea y respetar los tipos exportados en `src/shared/Types.luau`.
2. **Convención Bilingüe para Trazabilidad:**
   - **Comentarios en código y textos visibles al jugador (UI / mensajes):** **Siempre en ESPAÑOL** claro para que los 4 miembros del equipo mantengan trazabilidad inmediata.
   - **Identificadores de código (variables, funciones, tipos, propiedades, nombres de archivos):** **En INGLÉS** (`PascalCase` para módulos/tipos/funciones públicas, `camelCase` para variables y funciones privadas, `UPPER_SNAKE_CASE` para constantes).
3. **Servidor Autoritativo (Anti-Exploit):**
   - El cliente solo envía **intenciones** (ej. dirección de apuntado `Vector3`, slot de habilidad `"Skill1"`, ID de ítem a comprar).
   - El servidor valida siempre: enfriamientos (`Cooldown`), rango/colisión, vida, nivel actual, `Oro` y `Fragmentos`. Jamás aceptar cantidades de daño o monedas desde el cliente.
4. **Rendimiento y Efectos Visuales:**
   - La lógica de hitbox/daño ocurre en el servidor, pero **todos los tweens, partículas temporales, proyectiles cosméticos y números de daño deben renderizarse en el cliente** (`VFXController`) vía `RemoteEvent` para no saturar la replicación de red en partidas de 4 jugadores.
5. **Librerías Permitidas:** Se permite integrar cualquier librería estándar del ecosistema Roblox/Luau (`ProfileStore`/`ProfileService`, `Signal`, `Trove`, `Promise`, etc.) siempre que se documente y mantenga compatibilidad con `--!strict`.

---

## 6. Sincronización con Roblox Studio, MCP y Assets Predefinidos

- **Place Colaborativo Maestro en la Nube:** `placeId: 71010396569731` (`universeId: 10789141073`) con **Team Create**.
- **Protección de Assets 3D:** `default.project.json` tiene `"$ignoreUnknownInstances": true` y declara `ReplicatedStorage.Assets` como contenedor protegido. Ahí residen los modelos 3D riggeados (como `CommonEnemy` / `rbxassetid://100577561713051`), animaciones, VFX y sonidos creados en Studio. Ningún asset es inmutable: pueden iterarse y mejorarse en Studio, registrando sus nombres/IDs en `src/shared/AssetRegistry.luau`.
- **Regla de Oro al usar el MCP `Roblox_Studio`:**
  1. **`src/` en Git es la fuente de verdad del código:** Si editas o creas un script dentro de Roblox Studio usando herramientas MCP (`multi_edit` o `execute_luau`), **DEBES realizar exactamente el mismo cambio en el archivo `.luau` local dentro de `src/`** en el mismo turno para que no se pierda al hacer `git commit` o sincronizar Rojo.
  2. **No sobrescribir el Place en la nube con `.rbxlx` offline:** `build_rbxlx.py` genera `SalvandoDimensiones_Offline.rbxlx` únicamente para pruebas aisladas sin conexión y nunca debe usarse para pisar el Place en la nube donde viven los modelos 3D.

---

## 7. Documentación Extendida del Proyecto

Cuando necesites profundizar en diseño, mecánicas o flujo de trabajo del equipo, consulta:
- `docs/GDD.md` — Diseño detallado de mecánicas, universos, los 10 personajes base, ítems anime, economía y jefes.
- `docs/TEAM_WORKFLOW.md` — Guía colaborativa para los 4 integrantes (GitHub, ramas, Rojo, Team Create y uso de Antigravity + MCP).
- `docs/ARCHITECTURE.md` — Flujo de red Cliente-Servidor, contratos de `RemoteEvents`, ciclo de vida de una Run y persistencia.
