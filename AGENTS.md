# Instrucciones para agentes

## Personajes y efectos de Roblox

Al comenzar cada personaje nuevo, recuerda al usuario que disponemos de la skill `roblox-vfx` de zriptic y de las herramientas `spr`, VFX Editor y RbxCameraShaker. Menciona cómo pueden ayudar al personaje concreto y aplícalas cuando aporten valor.

- La skill está instalada en Codex. Lee sus `LESSONS.md` y las referencias pertinentes antes de diseñar efectos.
- Las bibliotecas del proyecto se sincronizan en `ReplicatedStorage.ThirdParty`. Sus versiones y licencias están en `vendor/roblox`.
- VFX Editor es un complemento de Studio instalado localmente. La copia de la versión usada está en `tools/roblox-vfx-editor`.
- Mantén el daño y las validaciones en el servidor. Renderiza efectos temporales y sacudidas de cámara en el cliente. Conserva las interfaces de combate existentes.
- Revisa los efectos desde la cámara del juego en Studio cuando sea posible.

## Estructura de carpetas y verificación

- Antes de crear archivos nuevos (héroes, enemigos/jefes, mapas, ítems o VFX), consulta y respeta las secciones **3** y **3.1** de `GEMINI.md` para ubicar cada módulo en su carpeta correspondiente (`shared/Configs/`, `server/Enemies/<Nombre>/`, `client/Enemies/<Nombre>/`, `client/Controllers/VFX/Heroes|Enemies/`).
- Antes de crear o optimizar mapas (minijefes/jefes), revisa `docs/OPTIMIZACION_MAPAS.md` (streaming/pantalla de carga, `SafetyFloor`, presupuesto de piezas/luces, prevención de z-fighting y limpieza de efectos/loops).
- No montes scripts de `tools/` dentro de `default.project.json` ni de `build_rbxlx.py`.
- Antes de cerrar cambios en `src/`, ejecuta `python build_rbxlx.py` y verifica que termine sin errores.
