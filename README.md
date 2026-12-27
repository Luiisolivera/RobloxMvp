# SalvandoDimensiones

Roguelike cooperativo de acción isométrico 2.5D para hasta **4 jugadores** en Roblox. Inspirado en *Hades* y *Soul Knight*, reúne héroes de universos como *Jujutsu Kaisen*, *Dragon Ball* y *Black Clover* que atraviesan grietas dimensionales de 10 rondas para detener colapsos multiversales.

## Documentación Principal
- **[GEMINI.md](./GEMINI.md)** — **Contexto Maestro para Antigravity** (se carga automáticamente en cada sesión de IA).
- **[docs/GDD.md](./docs/GDD.md)** — Diseño de juego: 10 rondas, 3 universos, 10 personajes iniciales, ítems anime, economía y Gacha.
- **[docs/TEAM_WORKFLOW.md](./docs/TEAM_WORKFLOW.md)** — **División de roles para las 4 personas**, flujo con GitHub, Rojo, Team Create y MCP de Roblox Studio.
- **[docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md)** — Arquitectura Cliente/Servidor/Shared, red y protección de assets 3D (`ReplicatedStorage.Assets`).
- **[docs/OPTIMIZACION_MAPAS.md](./docs/OPTIMIZACION_MAPAS.md)** — Guía y checklist de optimización, streaming, trampas y calidad visual para mapas de minijefes y jefes.

## Flujo híbrido del equipo

Git conserva el código de `src/` y los modelos exportados como `.rbxmx` en `art/`, junto con sus metadatos y referencias. **Rojo** sincroniza ambos con Roblox Studio mediante `default.project.json`. **`python build_rbxlx.py`** compila el mismo proyecto en `SalvandoDimensiones_Offline.rbxlx` para validar y probar localmente. Cada integrante trabaja en su rama (`Alejandro`, `Aguero`, `Acevedo` o `Jhuver`) e integra sus cambios en `main`. El lugar colaborativo usa **Team Create** en `placeId: 71010396569731`, dentro del universo `10789141073`. Rojo usa `$ignoreUnknownInstances: true` en los puntos declarados para conservar las instancias administradas desde Studio.

Escribe nombres de archivos, carpetas e identificadores en inglés. Usa español para comentarios y textos visibles al jugador. Empieza cada `.luau` bajo `src/` con `--!strict`. El servidor decide daño, recompensas y validaciones. El cliente controla cámara, UI y efectos temporales.

## Mapa del repositorio

### `src/shared/` → `ReplicatedStorage.Shared`

| Ruta | Qué contiene y cuándo se edita |
| --- | --- |
| `Config.luau` | Ajustes globales de arena, cámara, balance y funciones como `Config.Gallery.Enabled`. |
| `MovementConfig.luau` | Parámetros de locomoción y velocidades compartidos. |
| `AbilityMath.luau` | Fórmulas compartidas de habilidades y escalado por nivel. |
| `Types.luau` | Contratos Luau de configuraciones, catálogos y datos entre servidor y cliente. |
| `AssetRegistry.luau` | IDs publicados, nombres de instancias y resolución de modelos en Roblox. |
| `Configs/` | Módulos `*Config.luau` por enemigo o sistema. Aquí se ajustan el catálogo de galería (`GalleryConfig`), las salas (`RoguelikeConfig`) y los clips de minijefes (`MinibossBaseMotionConfig`). |
| `Definitions/Characters/` | Ficha por héroe y registro en `init.luau`. El kit ejecutable vive en `server/Services/Combat/Kits/`. |
| `Definitions/Enemies/` | Catálogos `Common/`, `MiniBosses/` y `Bosses/`, con su registro. Describe arquetipos, estadísticas y recompensas. |
| `Definitions/Skins/` | Apariencias y variantes por ID de héroe, incluida `Default.luau`. Sus modelos se guardan en `art/Skins/`. |
| `Definitions/Items.luau`, `Augments.luau`, `Universes.luau` | Catálogos de ítems de tienda, aumentos de partida y universos con sus temas, arcos y jefes. |

### `src/server/` → `ServerScriptService.Server`

| Ruta | Qué contiene y cuándo se edita |
| --- | --- |
| `GameServer.server.luau` | Entrada del servidor. Conecta remotos y coordina jugadores, salas, oleadas, transiciones y recompensas. |
| `MapBuilder.luau` | Construcción del lobby y la arena, portales, iluminación y conexión de los mapas modulares. |
| `EnemyService.luau` | Punto común de aparición, registro y limpieza de enemigos y jefes. |
| `Maps/Gallery/` | `Gallery.luau` monta la exhibición, `GalleryMeshes.luau` carga los datos de malla y `GalleryVetto.luau` controla las demostraciones de Vetto. Entradas en `shared/Configs/GalleryConfig.luau`. |
| `Maps/Naruto/`, `Maps/BlackClover/` | Constructores de escenarios. Naruto separa layout, utilería y zonas. Black Clover define su arena de combate. |
| `Enemies/<Nombre>/` | IA, estado, construcción de modelos y ataques autoritativos de cada enemigo o jefe. |
| `Services/Combat/`, `CombatService.luau` | Validación, estados de combate, progresión del héroe y kits en `Kits/<HeroId>.luau`. |
| `Services/Npc/` | Utilidades reutilizables de animación y movimiento de NPC. |
| `Services/` | Servicios transversales de salas, progresión, misiones, mercader y apariencia. `ShopNpcService.luau` administra la tienda entre salas. |

### `src/client/` → `StarterPlayer.StarterPlayerScripts.Client`

| Ruta | Qué contiene y cuándo se edita |
| --- | --- |
| `ClientController.client.luau` | Arranque del cliente. Conecta estado de partida, entrada, interfaz, cámara y efectos. |
| `Enemies/<Nombre>/` | Scripts de locomoción, animación y representación local por enemigo o jefe. |
| `Controllers/` | UI y HUD en español, cámara, entrada, minimapa, locomoción y coordinación de animaciones. `GalleryInspection.luau` presenta la inspección de la galería. |
| `Controllers/Animations/` | Clips y poses de héroes bajo `Heroes/`, coordinados por `HeroAnimationController.luau`. |
| `Controllers/VFX/Heroes/`, `Controllers/VFX/Enemies/` | Efectos por personaje. `VFXController.luau` enruta los eventos de combate a esos módulos. |

### `art/` → recursos de Roblox

| Ruta | Archivos y destino |
| --- | --- |
| `Characters/<HeroId>/` | Modelos base `.rbxmx` y referencias de héroes. Montaje automático en `ReplicatedStorage.Assets.Characters`. |
| `Skins/<HeroId>/` | Plantillas `.rbxmx` y referencias de skins. Montaje automático en `ReplicatedStorage.Assets.Skins`. |
| `Enemies/<Nombre>/` | Modelos `.rbxmx` de enemigos comunes y élites. Montaje automático en `ReplicatedStorage.Assets.Enemies`. |
| `Bosses/<Nombre>/` | Modelos, manifiestos, poses y texturas por jefe. BossReloj, Jogo, Pain y Vetto tienen modelos nativos montados explícitamente en `ServerStorage`. Las animaciones de BossReloj se montan en `ReplicatedStorage`. DemonioBlanco, Sukuna, Madara y Fana usan `*MeshData.rbxmx` en `ReplicatedStorage.GalleryModels`. El export de movimiento de Sukuna usa el recurso `ServerStorage.SukunaPreview`. Los jefes con montajes explícitos se excluyen de `render_asset_directory` en `build_rbxlx.py` para evitar duplicados en `Assets.Bosses`. |
| `Gallery/` | Documentación y referencias de movimiento en `MotionReferences/`. Los modelos de la exhibición se toman de `Bosses/`. |

Git admite `.rbxmx`, `.json`, `.png`, `.jpg` y `.md` en `art/`. Conserva en disco las fuentes `.blend`, `.fbx`, `.glb`, `.gltf`, los vídeos `.mp4`, los duplicados `.rbxm` y los lugares de prueba `.rbxl` y `.rbxlx`. Las rutas de Vetto empiezan en `art/Bosses/Vetto/`, con clips fuente bajo `MovimientosBase/Animaciones/` y materiales de estudio en `Fase3/`. [Guía de assets](./art/README.md)

### Herramientas y dependencias

| Ruta | Qué contiene y cómo se usa |
| --- | --- |
| `tools/` | Scripts Python para Blender, conversión, extracción de GLB, preparación de animaciones y verificación. También contiene proyectos Rojo y scripts Luau para previews aislados, como `boss_reloj_preview/`, y la copia local de VFX Editor. Ejecuta estas herramientas según la guía de cada recurso. Nunca montes `tools/` desde `default.project.json` ni `build_rbxlx.py`. |
| `vendor/roblox/` | Fuentes y licencias de `spr` y RbxCameraShaker, con sus versiones en `versions.json`. Los dos montajes las exponen en `ReplicatedStorage.ThirdParty` como `spr` y `CameraShaker`. |

### `docs/`

| Documento | Cuándo consultarlo |
| --- | --- |
| [GDD](./docs/GDD.md) | Diseño de las 10 rondas, universos, héroes iniciales, ítems, economía y gacha. |
| [Arquitectura](./docs/ARCHITECTURE.md) | Responsabilidades cliente/servidor/shared, red y protección de modelos. |
| [Trabajo en equipo](./docs/TEAM_WORKFLOW.md) | Reparto de los cuatro roles, GitHub, Rojo, Team Create y MCP de Studio. |
| [Herramientas VFX](./docs/Roblox_VFX_Herramientas.md) y [guías para agentes](./docs/agent-guides/README.md) | Uso de `spr`, VFX Editor, sacudidas de cámara y guías operativas de VFX y Tripo. |
| [Boss final](./docs/BossFinal_Sol.md) y [ficha visual](./docs/BossFinal_Sol.html) | Diseño y referencia de entrega del jefe final. |
| [BossReloj en mazmorra](./docs/BossReloj_Mazmorra.md), [moveset](./docs/BossReloj_Moveset_Sol.md), [meteoros](./docs/BossReloj_Meteoros_Sol.html) y [Tajo del Vacío](./docs/BossReloj_TajoVacio_Sol.html) | Montaje de combate, animaciones y revisión visual de los ataques. |
| [Megicula](./docs/Megicula.md) | Implementación del jefe y sus patrones. |
| [Chico de la Profecía](./docs/ChicoDeLaProfecia_Sol.md) y [ficha visual](./docs/ChicoDeLaProfecia_Sol.html) | Modelo R15 y referencia de revisión en Studio. |
| [Pain](./docs/Pain_Sol.md) y [ficha visual](./docs/Pain_Sol.html) | Modelo y entrega visual de Pain. |
| [Vetto · movimientos base](./docs/Vetto_MovimientosBase.md) y [ataques](./docs/Vetto_Ataques.md) | Rig, clips, marcadores, pruebas, integración en galería y ataques de firma. |

### Archivos raíz

| Archivo | Responsabilidad |
| --- | --- |
| `default.project.json` | Árbol de Rojo y mapeos `$path` del código, modelos y dependencias. |
| `build_rbxlx.py` | Ensambla y valida el lugar offline. Debe reflejar los montajes explícitos y exclusiones de Rojo. |
| `.gitignore` | Excluye fuentes pesadas, archivos de prueba y salidas locales. |
| [GEMINI.md](./GEMINI.md) | Contexto maestro que carga Antigravity. Las secciones 3 y 3.1 indican dónde va cada módulo. Las secciones 5 y 6 definen código y sincronización. |
| [AGENTS.md](./AGENTS.md) | Instrucciones para los agentes, flujo de personajes y comprobaciones antes de entregar. |

## Uso diario

En tu rama y con el trabajo local guardado, actualiza las referencias e integra el último `main`. Sustituye `Aguero` por tu rama cuando corresponda.

```powershell
git status --short --branch
git switch Aguero
git fetch origin --prune
git merge --ff-only origin/Aguero
git merge --no-commit origin/main
python build_rbxlx.py
```

Si hay trabajo local pendiente antes de sincronizar, ejecuta el build, revisa y guarda los cambios en un commit y sube el respaldo a tu rama. Conserva una copia externa de las fuentes locales antes de integrar cambios que muevan recursos. Antes de cada commit, comprueba que el build sale con código `0`, que las rutas `$path` de Rojo existen y que `git ls-files art/` solo muestra las extensiones permitidas. Revisa los cambios preparados con `git diff --cached` antes de hacer commit y subir la rama para su integración en `main`.

Ejecuta `rojo serve` y conecta el plugin de Rojo desde Studio para probar código y modelos. Para una prueba aislada, abre `SalvandoDimensiones_Offline.rbxlx`. Integra los cambios revisados en el lugar colaborativo de Team Create.

Para habilitar la galería, pon `Enabled = true` en `Config.Gallery` de `src/shared/Config.luau`. En Studio, entra al lobby y abre la inspección de una figura. Los modelos `*MeshData.rbxmx` requieren **Experience Settings → Security → Allow Mesh / Image APIs** para reconstruir mallas y texturas.

Para migrar uno de esos modelos a un recurso nativo:

1. Ejecuta `python tools/extract_gallery_meshes.py`. El comando genera `art/Bosses/<Nombre>/<Nombre>.glb` con textura embebida en disco local.
2. Usa **Import 3D** en Studio, revisa escala, orientación y materiales, y exporta el modelo como `art/Bosses/<Nombre>/<Nombre>Asset.rbxmx`.
3. Monta el recurso en `ServerStorage` en Rojo y en el build offline. Regístralo en `AssetRegistry.ServerBossAssets` y confirma el nombre en `GalleryConfig.luau`. Conserva la exclusión de `Assets.Bosses` y verifica que la galería elija el modelo nativo.

Publica las animaciones bajo el **Grupo / Universo compartido** o concede permiso de uso al universo `10789141073`. **Pendiente de Vetto:** republicar los 13 clips de `Aguerope06` o concederles ese permiso y verificar su reproducción en el lugar colaborativo.
