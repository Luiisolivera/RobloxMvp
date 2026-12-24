# Playbook de Resolución de Conflictos — SalvandoDimensiones

Referencia rápida para resolver conflictos frecuentes al integrar las ramas del equipo (`Alejandro`, `Aguero`, `Acevedo`, `Jhuver` y `main`).

---

## 1. Matriz de Propiedad por Rol (`GEMINI.md` §4)

Usa esta tabla cuando dos ramas modifiquen el mismo módulo para identificar qué rol tiene autoridad primaria sobre el contrato:

| Rol | Dominio | Archivos Propietarios | Criterio en Conflicto |
| :--- | :--- | :--- | :--- |
| **Rol 1** | Core, Red, Salas y Meta-Progresión | `GameServer.server.luau`, `PartyService.luau`, `ProgressionService.luau`, `shared/Types.luau` | Si hay choque en estructuras de sesión o `Types.luau`, prevalece el contrato de Rol 1; adapta llamadas externas o consulta al usuario. |
| **Rol 2** | Combate, Héroes e Ítems Anime | `CombatService.luau`, `Services/Combat/**`, `Definitions/Characters/**`, `Items.luau`, `Augments.luau`, `InputController.luau` | Conservar nuevos kits/definiciones de héroes de ambas ramas; si chocan fórmulas base en `CombatService.luau`, avisar al usuario. |
| **Rol 3** | Mundos, IA y Jefes | `MapBuilder.luau`, `Maps/**`, `EnemyService.luau`, `Enemies/**`, `MissionService.luau`, `Configs/**`, `Universes.luau`, `Definitions/Enemies/**`, `AssetRegistry.luau` | Conservar nuevos enemigos/mapas/configs; si chocan spawns o fases del mismo jefe, avisar al usuario. |
| **Rol 4** | UI, Cámara, VFX, Animación y Audio | `ClientController.client.luau`, `UIController.luau`, `VFXController.luau`, `VFX/**`, `Animations/**`, `HeroAnimationController.luau`, `GalleryInspection.luau`, `CameraController.luau` | Combinar rutas de despacho de VFX/animaciones; si chocan layouts de la misma pantalla en `UIController.luau`, avisar al usuario. |

---

## 2. Hotspots Aditivos (Seguros de Auto-Resolver)

### A. `default.project.json` + `build_rbxlx.py`
Ambos archivos deben mantenerse sincronizados siempre:
1. Combina las entradas nuevas de ambas ramas en `default.project.json` verificando que el JSON sea válido (cuidado con las comas finales al unir bloques) y que cada `$path` exista en disco.
2. Si se agregó un jefe en `ServerStorage` o un modelo `*MeshData.rbxmx` en `ReplicatedStorage.GalleryModels`:
   - Añade su `render_rbxmx_item(...)` equivalente en `build_rbxlx.py`.
   - **Obligatorio:** Verifica que el nombre de su carpeta en `art/Bosses/<Nombre>` esté incluido en el conjunto `exclude_names` de `render_asset_directory(ROOT / "art" / "Bosses", ...)` dentro de `build_rbxlx.py` para no duplicarlo en `ReplicatedStorage.Assets.Bosses`.
3. Confirma que ninguna entrada monte rutas de `tools/`.

### B. `src/client/Controllers/VFXController.luau` y `HeroAnimationController.luau`
Cuando dos ramas registran VFX o animaciones de héroes/enemigos distintos:
1. Conserva los `local <Nombre>VFX = require(...)` de ambas ramas en la cabecera.
2. Conserva las ramas `elseif` o entradas de tabla de despacho de ambos personajes/enemigos.
3. Verifica que cada módulo requerido exista físicamente en `src/client/Controllers/VFX/Heroes/` o `Enemies/`.

### C. `src/server/EnemyService.luau` y `src/shared/Configs/GalleryConfig.luau`
1. Cuando cada rama agrega un enemigo, minijefe o estatua de galería diferente, conserva los `require` de sus `*Config` / `*Controller` y ambos bloques de registro/spawn.
2. Comprueba que no se repitan claves ni `Id` en tablas de catálogo o posiciones idénticas de pedestal en `GalleryConfig.luau` (si dos estatuas ocupan exactamente el mismo slot/índice o coordenada en la galería, avisa al usuario o ajusta según la secuencia numerada de la tabla).

---

## 3. Conflictos que SIEMPRE Requieren Avisar al Usuario

1. **Archivos `.rbxmx` modificados en ambas ramas (`CONFLICT (content)` o `(add/add)` en `art/**/*.rbxmx`):**
   - Los `.rbxmx` contienen miles de líneas XML con `referent="RBX..."` y hashes `SharedString`. **Nunca mezcles manualmente bloques XML de dos `.rbxmx` distintos**, porque corromperás referencias `Ref` o `SharedString`.
   - Informa al usuario qué ramas editaron el modelo, las fechas/mensajes de commit de cada lado y pregunta cuál versión conservar (`git checkout --ours <ruta>` vs `git checkout --theirs <ruta>`).
2. **Cambios incompatibles en `src/shared/Types.luau`:**
   - Si ambas ramas agregan campos opcionales distintos a `CharacterDef` o `EnemyArchetypeDef`, únelos manteniendo `--!strict`.
   - Si cambian el tipo de un mismo campo existente (ej. `number` vs `{ Min: number, Max: number }`), detén el merge y pregunta al usuario.
3. **Eliminación vs. Edición (`CONFLICT (modify/delete)`):**
   - Si una rama movió/eliminó un asset o módulo (ej. reubicación de `art/Skins/...` a `art/Characters/...`) y la otra rama lo editó, muestra ambas acciones al usuario antes de decidir si descartar o migrar la edición a la nueva ruta.
