# Guía de Trabajo Colaborativo y Roles (Equipo de 4 Personas) — SalvandoDimensiones

Esta guía define **quién hace qué** entre los 4 integrantes del equipo y **cómo trabajar al mismo tiempo** usando **GitHub + Roblox Studio (Team Create) + Rojo + Antigravity (MCP)** sin borrar el trabajo de los demás.

---

## 1. División Recomendada para 4 Personas

El proyecto está dividido en **4 dominios independientes** que coinciden con las carpetas de `src/`. Así cada persona puede pedirle tareas a **Antigravity** en su propia rama de Git casi sin chocar con archivos ajenos.

### Rol 1 — Arquitecto de Core, Salas (4 Jugadores) y Meta-Progresión
- **Misión:** Que las partidas multijugador, el progreso de rondas y los datos guardados funcionen sin fallos.
- **Responsabilidades:**
  1. Orquestar el bucle de **10 rondas** (pisos normales, rondas 4 y 7 de minijefe, ronda 10 de jefe final, fase de tienda).
  2. Sistema de **Salas Públicas y Privadas** (con código) y **Matchmaking para hasta 4 jugadores** (`PartyService.luau`).
  3. Persistencia con `DataStoreService` o `ProfileStore`: guardado de **Fragmentos**, personajes desbloqueados, récords, **Gacha, Skins, Mascotas y Cosméticos** (`ProgressionService.luau`).
  4. Mantener actualizados los contratos de datos en `src/shared/Types.luau`.
- **Carpetas / Archivos propios:**
  - `src/server/GameServer.server.luau`
  - `src/server/Services/PartyService.luau`
  - `src/server/Services/ProgressionService.luau`
  - `src/shared/Types.luau`

---

### Rol 2 — Diseñador de Combate, Héroes (10+) e Ítems Anime
- **Misión:** Que cada personaje se sienta único, fiel a su anime y divertido de controlar estilo *Hades / Soul Knight*.
- **Responsabilidades:**
  1. Implementar los **mínimo 10 personajes del MVP** (>= 3 de *Jujutsu Kaisen*, >= 3 de *Dragon Ball*, >= 3 de *Black Clover*).
  2. Programar el kit completo de cada héroe: **1 Pasiva + 2 Habilidades Normales (`Skill1`, `Skill2`) + 1 Definitiva (`Ultimate`)**.
  3. Ajustar el escalado de estadísticas cuando el personaje **sube de nivel al avanzar de piso**.
  4. Implementar los **ítems comunes de anime** de la Tienda Entre Salas (ej. *Equipo de Maniobras 3D de SNK* con Dash, *Semilla del Ermitaño*, *Dedo Sellado*, etc.).
- **Carpetas / Archivos propios:**
  - `src/server/Services/CombatService.luau`
  - `src/shared/Definitions/Characters.luau`
  - `src/shared/Definitions/Items.luau`
  - `src/client/Controllers/InputController.luau`

---

### Rol 3 — Ingeniero de Mundos Procedurales, IA de Enemigos y Jefes
- **Misión:** Que cada grieta lleve a un universo vivo, con salas variadas, misiones y jefes memorables.
- **Responsabilidades:**
  1. **Generación procedural en código** de las salas/mazmorras adaptadas visual y estructuralmente a cada universo (`JJK`, `DragonBall`, `BlackClover`).
  2. Sistema de **Misiones Secundarias** dentro de los pisos (`MissionService.luau`).
  3. IA y variantes de **Enemigos Comunes** temáticos del universo y **Enemigos de Élite**.
  4. Mecánicas y patrones de ataque de los **2 Minijefes** y del **Jefe Final** de cada universo.
  5. Generar, importar o riggear modelos 3D R15 de enemigos y jefes en `ReplicatedStorage.Assets.Enemies` y `Bosses`.
- **Carpetas / Archivos propios:**
  - `src/server/MapBuilder.luau`
  - `src/server/EnemyService.luau`
  - `src/server/Services/MissionService.luau`
  - `src/shared/Definitions/Universes.luau`
  - `src/shared/Definitions/Enemies.luau`
  - `src/shared/AssetRegistry.luau`

---

### Rol 4 — Especialista de UI, Cámara, VFX, Animaciones y Audio
- **Misión:** Que el juego luzca espectacular, claro y fluido en todo momento.
- **Responsabilidades:**
  1. **Interfaces en español (`UIController.luau`):** Lobby, navegador de Salas Públicas/Privadas (4 jugadores), selector de los 10+ personajes, HUD de combate (vida, nivel, pasiva, Q/E/R, ítem activo/Dash), Tienda Entre Salas y menús de Gacha/Skins/Mascotas.
  2. Efectos visuales en cliente (`VFXController.luau`) para habilidades de cada anime, estelas de Dash, impactos y telegrafía de áreas de peligro de jefes.
  3. Pulido de la **cámara isométrica 2.5D** (`CameraController.luau`: zoom suave, screen shake en definitivas).
  4. Crear/conectar animaciones R15 y sonidos en `ReplicatedStorage.Assets.Animations` y `Audio`.
- **Carpetas / Archivos propios:**
  - `src/client/ClientController.client.luau`
  - `src/client/Controllers/UIController.luau`
  - `src/client/Controllers/VFXController.luau`
  - `src/client/Controllers/CameraController.luau`
  - `ReplicatedStorage.Assets.VFX`, `Animations` y `Audio` en Studio.

---

## 2. Cómo se Combinan Roblox Studio (Assets 3D) y GitHub (Código)

| Tipo de Contenido | Dónde se Guarda | Cómo se Comparte |
| :--- | :--- | :--- |
| **Código Luau (`src/`) y Contexto IA (`GEMINI.md`, `docs/`)** | Repositorio **GitHub** | `git pull`, ramas por feature y Pull Requests. |
| **Modelos 3D, Rigs R15 (`CommonEnemy`), Animaciones, VFX y Audio** | **Roblox Cloud Place** (`placeId: 71010396569731`) en `ReplicatedStorage.Assets` | **Team Create** en Roblox Studio (todos con permiso *Edit*). |

> **¿Por qué no se borran los modelos 3D al sincronizar código?**
> Porque `default.project.json` tiene activado `"$ignoreUnknownInstances": true` y declara `ReplicatedStorage.Assets` como carpeta protegida. Rojo solo actualiza los scripts de `Shared`, `Server` y `Client` y deja intactos todos los modelos 3D de Studio.

---

## 3. Configuración Inicial para Cada uno de los 4 Miembros

1. **Clonar el repositorio de GitHub:**
   ```powershell
   git clone <URL_DEL_REPO_PRIVADO>
   cd SalvandoDimensiones
   ```
2. **Permisos en Roblox Studio:**
   - El dueño del Place (`placeId: 71010396569731`) agrega a los otros 3 amigos en **Collaborate → Edit** con **Team Create** activo (o publica el juego bajo un Grupo de Roblox del equipo).
3. **Conectar Antigravity con Roblox Studio (MCP):**
   - Cada integrante abre Antigravity, va a **Additional Options (`...`) → MCP Servers** (archivo `~/.gemini/config/mcp_config.json`) y agrega:
   ```json
   {
     "mcpServers": {
       "Roblox_Studio": {
         "command": "cmd.exe",
         "args": [
           "/c",
           "cd /d %LOCALAPPDATA%\\Roblox && .\\mcp.bat"
         ]
       }
     }
   }
   ```
   - Al abrir la carpeta del repositorio en Antigravity, **Antigravity carga automáticamente `GEMINI.md`**, por lo que las 4 IAs seguirán exactamente las mismas reglas e idioma.

---

## 4. Flujo Diario de Trabajo sin Pisar Código

1. **Antes de empezar a programar:**
   ```powershell
   git checkout main
   git pull origin main
   git checkout -b feat/rol2-personajes-jjk
   ```
2. **Trabajar con Antigravity + Studio:**
   - Si usan **Rojo** (`rojo serve` + plugin de Rojo en Studio), cada edición que Antigravity haga en `src/` aparece al instante en Studio.
   - Si Antigravity edita directamente en Studio mediante el **MCP `Roblox_Studio`**, `GEMINI.md` obliga a Antigravity a guardar el mismo cambio en `src/` para poder subirlo a GitHub.
   - **Nota importante en Team Create:** Si los 4 están probando código muy distinto a la vez, cada uno puede guardar una copia local temporal del Place (`File -> Save to File As...`) para testear su rama con `rojo serve`, y usar el Place principal en Team Create para integrar `main` y subir nuevos assets 3D a `ReplicatedStorage.Assets`.
3. **Subir cambios al terminar una tarea:**
   ```powershell
   git status
   git add .
   git commit -m "feat(combat): implementar kit de Hechicero del Infinito y Dash SNK"
   git push -u origin feat/rol2-personajes-jjk
   ```
   Luego abren un **Pull Request** en GitHub hacia `main`.
