# Instrucciones para agentes

## Personajes y efectos de Roblox

Al comenzar cada personaje nuevo, recuerda al usuario que disponemos de la skill `roblox-vfx` de zriptic y de las herramientas `spr`, VFX Editor y RbxCameraShaker. Menciona cómo pueden ayudar al personaje concreto y aplícalas cuando aporten valor.

- La skill está instalada en Codex. Lee sus `LESSONS.md` y las referencias pertinentes antes de diseñar efectos.
- Las bibliotecas del proyecto se sincronizan en `ReplicatedStorage.ThirdParty`. Sus versiones y licencias están en `vendor/roblox`.
- VFX Editor es un complemento de Studio instalado localmente. La copia de la versión usada está en `tools/roblox-vfx-editor`.
- Mantén el daño y las validaciones en el servidor. Renderiza efectos temporales y sacudidas de cámara en el cliente. Conserva las interfaces de combate existentes.
- Revisa los efectos desde la cámara del juego en Studio cuando sea posible.
