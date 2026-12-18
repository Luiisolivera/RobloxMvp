# Herramientas de movimiento y VFX

- **spr** y **CameraShaker** están disponibles mediante Rojo en `ReplicatedStorage.ThirdParty`.
- **VFX Editor** v1.0.9 está instalado como complemento local de Studio. Reinicia Studio para cargarlo si ya estaba abierto.
- **roblox-vfx** de zriptic está instalada en las skills de Codex.

Para animar una propiedad con `spr`, usa `spr.target(instancia, amortiguación, frecuencia, { Propiedad = destino })` desde un script apropiado. Para la cámara, aplica el desplazamiento de CameraShaker después de actualizar la cámara del juego.

Los repositorios, revisiones y hashes se registran en `vendor/roblox/versions.json`. Las licencias se conservan junto a las bibliotecas y al complemento.
