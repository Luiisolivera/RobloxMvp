# Galería del Lobby (`art/Gallery/`)

El antiguo paquete monolítico `GalleryModels.rbxmx` fue separado y normalizado en cuatro archivos individuales dentro de `art/Bosses/`:

- `art/Bosses/DemonioBlanco/DemonioBlancoMeshData.rbxmx`
- `art/Bosses/Sukuna/SukunaMeshData.rbxmx`
- `art/Bosses/Madara/MadaraMeshData.rbxmx`
- `art/Bosses/Fana/FanaMeshData.rbxmx`

Tanto **Rojo** (`default.project.json`) como `python build_rbxlx.py` los agrupan automáticamente bajo `ReplicatedStorage.GalleryModels` (sin duplicarlos en `ReplicatedStorage.Assets.Bosses`).

> **Nota:** Mientras estos cuatro modelos estén en formato `*MeshData.rbxmx`, requieren **Experience Settings → Security → Allow Mesh / Image APIs** en Roblox Studio. Para convertirlos en modelos nativos (`<Nombre>Asset.rbxmx` en `ServerStorage`), extrae sus `.glb` locales con `python tools/extract_gallery_meshes.py` e impórtalos con **Import 3D** en Studio.

## Controles en el Lobby

Acércate a **Galería de personajes** y pulsa **Entrar**. Usa **Anterior** o **Siguiente** para cambiar la exhibición del servidor y **Lobby** para volver.

Pulsa **Inspeccionar** cerca de la figura. Arrastra para girar la cámara y usa la rueda o **+** y **−** para ajustar el zoom. **Frente** centra la vista. Pulsa **Q** o **Cerrar** para volver al juego. Vetto también tiene controles para avanzar o retroceder entre sus movimientos.

El catálogo está en [GalleryConfig.luau](../../src/shared/Configs/GalleryConfig.luau). La exhibición se activa en `Config.Gallery.Enabled` dentro de [Config.luau](../../src/shared/Config.luau).

## Actualizar Sukuna o Vetto

Para Sukuna, exporta el GLB de combate y regenera sus datos de exhibición y movimiento a partir de la misma textura.

```powershell
blender -b --factory-startup --python-exit-code 1 -P tools/build_sukuna_v2.py
python tools/pack_sukuna_v2.py
python build_rbxlx.py
```

Vetto usa el modelo nativo `ServerStorage.VettoRig`. Para actualizarlo, exporta el rig, conserva los nombres y la jerarquía de huesos, y sustituye `art/Bosses/Vetto/VettoRig.rbxmx`. Consulta la [guía de clips](../../docs/Vetto_MovimientosBase.md) para validar las animaciones.

Los empaquetadores antiguos que apuntan a `GaleriaModelos.rbxmx` reproducen el flujo del lugar de ensayo previo a la migración. Para la galería actual usa los archivos individuales de cada jefe.
