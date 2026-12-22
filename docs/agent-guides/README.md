# Flujo compartido de asistentes

Esta guía aplica a Codex y Antigravity en SalvandoDimensiones.

## Contexto y habilidades
- Leer AGENTS.md y GEMINI.md, especialmente 3, 3.1, 5 y 6, antes de editar.
- Para VFX leer docs/agent-guides/roblox-vfx/SKILL.md, LESSONS.md y las referencias pertinentes.
- Para Tripo leer docs/agent-guides/tripo-studio-mcp/SKILL.md y sus referencias según la tarea.
- Para interfaces leer .agents/skills/roblox-ui/SKILL.md.
- Para reutilizar animaciones base (13 pesados, `Walk_Female`/`Run_Female` y `Walk_Agile`/`Run_Ninja` estilo Naruto) consultar `docs/Biblioteca_Movimientos_Base.md` y `tools/motion_library_catalog.json`, y aplicarlas con `tools/apply_motion_to_character.py`.
- Las rutas de las guías son relativas al repositorio. Las herramientas MCP dependen de la sesión. Comprobar sus esquemas antes de usarlas.

## Personajes y efectos
- Conservar originales de Tripo. Revisar geometría, materiales, texturas, escala y orientación en Blender. Preparar rig y animaciones solicitadas y exportar una versión nueva.
- Integrar modelos con GaleriaConfig y el sistema existente. Revisar la inspección en Studio.
- Diseñar efectos por capas. Usar spr y CameraShaker desde ReplicatedStorage.ThirdParty cuando corresponda. VFX Editor está en tools/roblox-vfx-editor.
- Validar daño en servidor y representar efectos temporales y cámara en cliente. Mantener interfaces existentes.
- Ejecutar python build_rbxlx.py después de cambios en src y comprobar el resultado.
- Avisar antes de sincronizar recursos autorizados con el lugar indicado. Evitar reemplazar el lugar completo con el archivo offline. Verificar galería y guardado en Studio cuando corresponda.

## Conexiones y continuidad
- Verificar Roblox Studio, Blender y Tripo con consultas de lectura antes de operaciones que dependan de ellos. Si falta una conexión, indicar cuál y continuar el trabajo independiente.
- No guardar claves, tokens ni credenciales en el repositorio.
- Revisar git status antes de editar. Preservar cambios ajenos. No publicar ni hacer push sin autorización.
- No montar tools en default.project.json ni en build_rbxlx.py.
- Registrar resultados, verificaciones y pendientes en docs cuando haya trabajo que otro asistente deba continuar.
