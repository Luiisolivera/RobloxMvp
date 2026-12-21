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
  - `src/server/Services/Combat/` (incluyendo `Kits/<HeroId>.luau`)
  - `src/shared/Definitions/Characters/` (`<HeroId>.luau` + `init.luau`)
  - `src/shared/Definitions/Items.luau`
  - `src/shared/Definitions/Augments.luau`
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
  - `src/server/Maps/` (`Gallery/`, `Naruto/`, etc.)
  - `src/server/EnemyService.luau`
  - `src/server/Enemies/` (una carpeta por enemigo/jefe)
  - `src/server/Services/MissionService.luau`
  - `src/server/Services/ShopNpcService.luau`
  - `src/shared/Configs/` (`*Config.luau`)
  - `src/shared/Definitions/Universes.luau`
  - `src/shared/Definitions/Enemies/` (`Common/`, `MiniBosses/`, `Bosses/` + `init.luau`)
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
  - `src/client/Controllers/VFX/Heroes/` y `src/client/Controllers/VFX/Enemies/`
  - `src/client/Controllers/Animations/` y `src/client/Controllers/HeroAnimationController.luau`
  - `src/client/Controllers/GalleryInspection.luau`
  - `src/client/Controllers/CameraController.luau`
  - `ReplicatedStorage.Assets.VFX`, `Animations` y `Audio` en Studio.

---

## 2. Flujo Híbrido Oficial (GitHub + Rojo + Roblox Studio)

| Tipo de Contenido | Dónde se Guarda | Cómo se Comparte |
| :--- | :--- | :--- |
| **Código Luau (`src/`) y Contexto IA (`GEMINI.md`, `AGENTS.md`, `docs/`)** | Repositorio **GitHub** | Ramas por integrante, `git pull`, merges hacia `main`. |
| **Modelos 3D exportados (`.rbxmx`) y metadatos ligeros (`.json`, `.png`, `.jpg`)** | Repositorio **GitHub** en `art/{Characters,Skins,Enemies,Bosses,Gallery}` | Sincronizados con **Rojo** (`default.project.json`) y compilados con `python build_rbxlx.py`. |
| **Fuentes crudas y pruebas (`.blend`, `.fbx`, `.glb`, `.mp4`, `.rbxm`, `.rbxl`/`.rbxlx`)** | **Solo local** (ignorados en `.gitignore`) | No se suben a Git; cada quien conserva sus archivos de Blender o los regenera desde `tools/`. |
| **Animaciones publicadas (`rbxassetid://...`) y Audio** | **Grupo / Universo compartido** (`universeId: 10789141073`) | Publicar bajo el Grupo/Universo compartido para que cualquier integrante y servidor las reproduzca. |
| **Place colaborativo y assets creados directo en Studio** | **Roblox Cloud Place** (`placeId: 71010396569731`) | **Team Create** en Roblox Studio (todos con permiso *Edit*). |

> **Montaje de `art/`:** `Characters/`, `Skins/` y `Enemies/` se auto-montan en `ReplicatedStorage.Assets.*`. Los jefes nativos en `Bosses/` se montan explícitamente en `ServerStorage`, y `DemonioBlanco`, `Sukuna`, `Madara` y `Fana` (`*MeshData.rbxmx`) se agrupan en `ReplicatedStorage.GalleryModels` (todos excluidos de `render_asset_directory` en `build_rbxlx.py`). La exhibición del Lobby se controla con `Config.Gallery.Enabled`.
>
> **¿Por qué no se borran los modelos 3D creados en Studio al sincronizar código?**
> Porque `default.project.json` tiene activado `"$ignoreUnknownInstances": true` y declara `ReplicatedStorage.Assets` como carpeta protegida.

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

## 4. Flujo Diario de Trabajo (Ramas por Integrante) y Merges

El equipo trabaja con **ramas fijas por integrante**: `Alejandro`, `Aguero`, `Acevedo` y `Jhuver`, integrando los avances hacia `main` (o entre dos ramas cuando haga falta coordinar cambios).

1. **Antes de empezar a programar:**
   ```powershell
   git checkout <TuRama>
   git pull origin <TuRama>
   git fetch origin
   ```
   *(Si `main` tiene cambios nuevos, intégralos primero en tu rama con `git merge origin/main`.)*
2. **Trabajar con Antigravity + Studio:**
   - Si usan **Rojo** (`rojo serve` + plugin de Rojo en Studio), cada edición en `src/` o `art/*.rbxmx` aparece al instante en Studio.
   - Si Antigravity edita directamente en Studio mediante el **MCP `Roblox_Studio`**, `GEMINI.md` obliga a guardar exactamente el mismo cambio en `src/` en el mismo turno.
   - **Nota importante en Team Create:** Para probar cambios grandes sin pisar a los demás, usa `python build_rbxlx.py` (genera `SalvandoDimensiones_Offline.rbxlx`) o una copia local temporal del Place con `rojo serve`, y usa el Place principal en Team Create para integrar `main`.
3. **Subir cambios al terminar una tarea:**
   ```powershell
   python build_rbxlx.py
   git status
   git add -A
   git commit -m "feat(area): descripcion clara en espanol"
   git push origin <TuRama>
   ```
4. **Checklist obligatorio antes de hacer merge a `main` o entre ramas:**
   - [ ] Respaldar primero la rama destino con `git commit` + `git push`, y ejecutar `git fetch origin --prune` + `git pull`.
   - [ ] Nombres de archivos, carpetas e identificadores en **inglés**; comentarios y textos de UI en **español**.
   - [ ] Todos los archivos `.luau` nuevos comienzan con `--!strict`.
   - [ ] `art/` solo rastrea `.rbxmx`, `.json`, `.png`, `.jpg` y `.md` (cero `.blend`, `.fbx`, `.glb`, `.mp4`, `.rbxm` duplicados o `.rbxl`/`.rbxlx` de prueba).
   - [ ] `default.project.json` es JSON válido, todas sus rutas `$path` existen y ningún jefe de `ServerStorage`/`GalleryModels` se duplica en `ReplicatedStorage.Assets.Bosses`.
   - [ ] Si se usan modelos `*MeshData.rbxmx` en la Galería, tener activo **Experience Settings → Security → Allow Mesh / Image APIs** (o migrarlos desde los `.glb` de `python tools/extract_gallery_meshes.py`).
   - [ ] Animaciones nuevas publicadas bajo el **Grupo / Universo compartido** (`universeId: 10789141073`).
   - [ ] `python build_rbxlx.py` finaliza con código `0` y sin errores ni advertencias críticas.
