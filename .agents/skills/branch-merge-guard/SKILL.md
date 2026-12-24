---
name: branch-merge-guard
description: >-
  Audita el proyecto SalvandoDimensiones en busca de errores, bugs de código Luau,
  rutas rotas de Rojo/assets, binarios prohibidos y conflictos previstos antes de hacer
  git merge entre ramas (Alejandro, Aguero, Acevedo, Jhuver, main). Úsala siempre que el
  usuario pida integrar o fusionar ramas, sincronizar con main, revisar si una rama está
  lista para merge o verificar bugs antes de fusionar. Soluciona automáticamente fallos
  mecánicos seguros y detiene el merge para avisar al usuario ante conflictos semánticos
  o riesgosos.
---

# Branch Merge Guard — Merges Seguros y Verificación Pre-Merge

Ejecuta este procedimiento completo cada vez que debas fusionar una rama (`<origen>`) hacia otra (`<destino>`, por ejemplo entre `Alejandro`, `Aguero`, `Acevedo`, `Jhuver` y `main`) o verificar si el proyecto está sano antes de un merge.

---

## Regla de Decisión: ¿Cuándo Solucionar vs. Cuándo Avisar?

Antes de tocar ramas o confirmar un merge, clasifica cada hallazgo en una de dos vías:

### 1. Solucionar Automáticamente (`AUTO_FIX`)
Corrige sin bloquear al usuario **únicamente** cuando la intención es 100% determinista y no altera diseño de juego ni borra trabajo ajeno:
- Falta `--!strict` en la primera línea de archivos `.luau` en `src/`.
- Conflictos puramente **aditivos** en registros/listas donde ambas ramas agregaron entradas distintas (por ejemplo: nuevos héroes/enemigos en `VFXController.luau`, `EnemyService.luau`, `GalleryConfig.luau`, entradas en `default.project.json` y su espejo en `build_rbxlx.py`).
- Desajuste de paridad simple entre `default.project.json` y `build_rbxlx.py` cuando el `.rbxmx` existe en `art/` y su ubicación sigue `GEMINI.md` §3.1.
- Patrones faltantes en `.gitignore` para archivos temporales locales (`.preview/`, `.gif`, `.rbxlx` de prueba), **sin eliminar** los archivos locales del disco del usuario.

### 2. Pausar y Avisar al Usuario (`BLOCKER`)
**Detén el merge inmediatamente** y explica el problema + opciones concretas de solución cuando ocurra cualquiera de estos casos:
- Árbol de trabajo sucio (`git status` con cambios sin commit o archivos nuevos sin clasificar) y el usuario no indicó si hacer commit o `git stash`.
- Ejecutables o binarios prohibidos (`.exe`, `.blend`, `.fbx`, `.glb`, `.mp4`, `.rbxm`, `.rbxlx` > 25 MB) dentro de `art/` o `src/`. Pregunta si moverlos fuera del repo o ignorarlos.
- Conflictos **semánticos o de diseño** donde dos ramas modifican las mismas fórmulas, contratos en `src/shared/Types.luau`, flujo de rondas en `GameServer.server.luau` o el mismo archivo `.rbxmx` binario/XML de un personaje o jefe.
- `require(...)` o `:WaitForChild("...")` que apuntan a un módulo `.luau` o asset `.rbxmx` inexistente en ambas ramas.
- IDs duplicados (`Id = "..."`) entre dos definiciones de héroes o enemigos distintas.
- Cruce invasivo de propiedad entre los 4 roles (`GEMINI.md` §4) donde una rama sobrescribe lógica nuclear de otro integrante.

Para casos específicos de resolución en archivos calientes del repositorio, consulta [conflict-playbooks.md](./references/conflict-playbooks.md).

---

## Flujo Paso a Paso

### Fase 1 — Sincronización de Referencias y Auditoría Pre-Merge (Sin Tocar Ramas)

1. Actualiza referencias remotas (si hay red disponible; en sandbox si falla la red continúa con las referencias locales y avísalo):
   ```powershell
   git fetch origin --prune
   ```
2. Ejecuta el script de auditoría simulando el merge entre `<origen>` y `<destino>` ([pre_merge_audit.py](./scripts/pre_merge_audit.py)):
   ```powershell
   python .agents/skills/branch-merge-guard/scripts/pre_merge_audit.py --source <origen> --target <destino> --require-clean
   ```
   - Este script usa `git merge-tree --write-tree` para predecir todos los conflictos reales **sin modificar el working tree**, valida sintaxis y balance de bloques Luau, `--!strict`, `require`/`WaitForChild`, `default.project.json`, `.rbxmx` y ejecuta `python build_rbxlx.py`.

### Fase 2 — Saneamiento Previo al Merge

1. Si el script reporta hallazgos `AUTO_FIX` en la rama actual (por ejemplo `--!strict` faltante o paridad de `build_rbxlx.py`):
   - Aplícalos (puedes usar `--fix-strict` para cabeceras `--!strict` y editar los módulos necesarios).
   - Vuelve a correr `pre_merge_audit.py` para confirmar que quedaron limpios.
2. Si existen hallazgos `BLOCKER` previos al merge (árbol sucio, binarios `.exe`/`.glb` sueltos en `art/`, módulos faltantes o errores de sintaxis en la rama actual):
   - Si el error de código en la rama actual es un bug claro (por ejemplo un `end` faltante, un typo evidente en un `WaitForChild` cuyo archivo sí existe con otro nombre exacto, o una ruta `$path` mal escrita en `default.project.json`), **repáralo e infórmalo**.
   - Si requiere decidir qué conservar, qué commitear o borrar binarios del usuario, **avisa con un resumen claro y espera confirmación antes de cambiar de rama o fusionar**.

### Fase 3 — Ejecución Controlada del Merge (`--no-commit`)

Cuando la Fase 1 y 2 estén despejadas (o solo queden conflictos `AUTO_FIX` previstos entre ramas):

1. Ubícate en la rama `<destino>` asegurándote de que esté actualizada:
   ```powershell
   git checkout <destino>
   git pull --ff-only origin <destino>
   ```
   *(Si `git pull` requiere red fuera del sandbox o no aplica en trabajo local, verifica con `git status -sb` si `<destino>` está detrás de `origin/<destino>`).*
2. Inicia la fusión **sin crear aún el commit final** para poder inspeccionar y validar el árbol resultante:
   ```powershell
   git merge --no-commit --no-ff <origen>
   ```
3. Si Git reporta conflictos:
   - Inspecciónalos con `git diff --name-only --diff-filter=U`.
   - Resuelve los conflictos aditivos siguiendo [conflict-playbooks.md](./references/conflict-playbooks.md).
   - Si al abrir un conflicto encuentras lógica contradictoria o cambios incompatibles en un `.rbxmx`, **no adivines**: explica ambas versiones al usuario (o ejecuta `git merge --abort` si el usuario prefiere posponerlo) y espera su decisión.

### Fase 4 — Verificación Post-Merge Antes de Confirmar el Commit

Con los cambios del merge ya integrados en el árbol de trabajo (pero antes del `git commit`):

1. Ejecuta nuevamente la auditoría completa sobre el estado fusionado (sin `--require-clean`, ya que el merge está en staging):
   ```powershell
   python .agents/skills/branch-merge-guard/scripts/pre_merge_audit.py
   ```
2. Revisa los archivos combinados con `git diff --cached --stat` para confirmar que:
   - No quedó ningún marcador `<<<<<<<`, `=======`, `>>>>>>>`.
   - Todos los `.luau` tienen `--!strict` y balance sintáctico válido.
   - Ningún jefe de `ServerStorage` o `GalleryModels` quedó duplicado en `ReplicatedStorage.Assets.Bosses`.
   - `python build_rbxlx.py` terminó con código `0`.
3. Si aparece un bug introducido por la combinación de ambas ramas (por ejemplo, una rama cambió la firma de una función en `Types.luau` / `CombatUtil.luau` y la otra rama añadió una llamada con la firma vieja):
   - Si la adaptación de tipos/argumentos es inequívoca, corrígela en el árbol fusionado y re-ejecuta `pre_merge_audit.py`.
   - Si cambia balance o comportamiento jugable, **deja el merge pausado o repórtalo al usuario antes de hacer commit**.
4. Solo cuando `pre_merge_audit.py` pase sin bloqueantes ni errores de build, cierra el merge:
   ```powershell
   git commit -m "merge(<origen>-><destino>): integrar avances verificados"
   ```
5. **No ejecutes `git push`** automáticamente hacia `main` ni hacia ramas remotas a menos que el usuario lo haya pedido de forma explícita; infórmale el resumen de commits integrados, bugs corregidos y el comando listo para hacer push.
