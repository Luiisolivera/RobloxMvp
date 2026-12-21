# Instrucciones para agentes

## Personajes y efectos de Roblox

### Flujo de personajes de Tripo a Roblox

1. Al terminar en Tripo, continuar en Blender con el modelo generado. Revisar geometría, materiales, texturas, escala y orientación.
2. Preparar el rig y las animaciones solicitadas. Conservar el original y exportar una versión nueva para Roblox.
3. Incorporar el personaje a la galería del juego junto a los demás, usando `GaleriaConfig` y el sistema de modelos existente. Verificar el build y la vista de inspección.
4. Si el usuario autorizó la subida al proyecto, avisar antes de subir y sincronizar los recursos y cambios necesarios en el lugar indicado de SalvandoDimensiones. Evitar reemplazar el lugar completo con el archivo offline.
5. Comprobar en Studio que el personaje aparece en la galería al entrar al juego y confirmar el guardado del lugar cuando corresponda. Si la sincronización o publicación falla, indicar exactamente qué queda pendiente.

Al comenzar cada personaje nuevo, recuerda al usuario que disponemos de la skill `roblox-vfx` de zriptic y de las herramientas `spr`, VFX Editor y RbxCameraShaker. Menciona cómo pueden ayudar al personaje concreto y aplícalas cuando aporten valor.

- La skill está instalada en Codex. Lee sus `LESSONS.md` y las referencias pertinentes antes de diseñar efectos.
- Las bibliotecas del proyecto se sincronizan en `ReplicatedStorage.ThirdParty`. Sus versiones y licencias están en `vendor/roblox`.
- VFX Editor es un complemento de Studio instalado localmente. La copia de la versión usada está en `tools/roblox-vfx-editor`.
- Mantén el daño y las validaciones en el servidor. Renderiza efectos temporales y sacudidas de cámara en el cliente. Conserva las interfaces de combate existentes.
- Revisa los efectos desde la cámara del juego en Studio cuando sea posible.

## Estructura de carpetas y verificación

- Antes de crear archivos nuevos (héroes, enemigos/jefes, mapas, ítems o VFX), consulta y respeta las secciones **3** y **3.1** de `GEMINI.md` para ubicar cada módulo en su carpeta correspondiente (`shared/Configs/`, `server/Enemies/<Nombre>/`, `client/Enemies/<Nombre>/`, `client/Controllers/VFX/Heroes|Enemies/`).
- No montes scripts de `tools/` dentro de `default.project.json` ni de `build_rbxlx.py`.
- Antes de cerrar cambios en `src/`, ejecuta `python build_rbxlx.py` y verifica que termine sin errores.


## Guía compartida para Codex y Antigravity

Leer `docs/agent-guides/README.md` y las guías de habilidades que correspondan antes de trabajar con personajes, VFX o Tripo. Estas rutas están disponibles dentro del repositorio.
