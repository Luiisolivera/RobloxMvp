# Instrucciones para agentes

## Personajes y efectos de Roblox

Al comenzar cada personaje nuevo, recuerda al usuario que disponemos de la skill `roblox-vfx` de zriptic y de las herramientas `spr`, VFX Editor y RbxCameraShaker. Menciona cómo pueden ayudar al personaje concreto y aplícalas cuando aporten valor.

- La skill está instalada en Codex. Lee sus `LESSONS.md` y las referencias pertinentes antes de diseñar efectos.
- Las bibliotecas del proyecto se sincronizan en `ReplicatedStorage.ThirdParty`. Sus versiones y licencias están en `vendor/roblox`.
- VFX Editor es un complemento de Studio instalado localmente. La copia de la versión usada está en `tools/roblox-vfx-editor`.
- Mantén el daño y las validaciones en el servidor. Renderiza efectos temporales y sacudidas de cámara en el cliente. Conserva las interfaces de combate existentes.
- Revisa los efectos desde la cámara del juego en Studio cuando sea posible.

## Estructura de carpetas, assets y verificación

- Antes de crear archivos nuevos (héroes, enemigos/jefes, mapas, ítems o VFX), consulta y respeta las secciones **3** y **3.1** de `GEMINI.md` para ubicar cada módulo en su carpeta correspondiente (`shared/Configs/`, `server/Enemies/<Nombre>/`, `client/Enemies/<Nombre>/`, `client/Controllers/VFX/Heroes|Enemies/`, `server/Maps/Gallery|Naruto/`).
- **Idioma:** nombres de archivos, carpetas e identificadores en inglés; comentarios de código y textos visibles al jugador (UI) en español. La Galería del Lobby se controla mediante `Config.Gallery.Enabled`.
- **Assets 3D (`art/`):** estructura unificada en `art/{Characters,Skins,Enemies,Bosses,Gallery}` (`DemonioBlanco`, `Sukuna`, `Madara` y `Fana` viven normalizados en `art/Bosses/<Nombre>/` como `*MeshData.rbxmx`; sus `.glb` locales se extraen con `python tools/extract_gallery_meshes.py`). En Git solo se versionan archivos `.rbxmx` y metadatos/imágenes ligeros (`.json`, `.png`, `.jpg`, `.md`); **no** rastrear `.blend`, `.fbx`, `.glb`, `.gltf`, `.mp4`, `.rbxm` duplicados ni `.rbxl`/`.rbxlx` de prueba (ignorar en `.gitignore` y conservar copias locales).
- **Animaciones:** publicar bajo el **Grupo / Universo compartido** (o conceder acceso al `universeId: 10789141073`).
- No montes scripts de `tools/` dentro de `default.project.json` ni de `build_rbxlx.py`.
- Flujo híbrido oficial: `src/` + `.rbxmx` en `art/` en Git (sincronizados por Rojo y `python build_rbxlx.py`), ramas por integrante (`Alejandro`, `Aguero`, `Acevedo`, `Jhuver`) integrándose a `main`.
- Antes de cerrar cambios en `src/` o `art/`, ejecuta `python build_rbxlx.py` y verifica que termine sin errores.
