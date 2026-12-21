# Galería del Lobby (`art/Gallery/`)

El antiguo paquete monolítico `GalleryModels.rbxmx` fue separado y normalizado en cuatro archivos individuales dentro de `art/Bosses/`:

- `art/Bosses/DemonioBlanco/DemonioBlancoMeshData.rbxmx`
- `art/Bosses/Sukuna/SukunaMeshData.rbxmx`
- `art/Bosses/Madara/MadaraMeshData.rbxmx`
- `art/Bosses/Fana/FanaMeshData.rbxmx`

Tanto **Rojo** (`default.project.json`) como `python build_rbxlx.py` los agrupan automáticamente bajo `ReplicatedStorage.GalleryModels` (sin duplicarlos en `ReplicatedStorage.Assets.Bosses`).

> **Nota:** Mientras estos cuatro modelos estén en formato `*MeshData.rbxmx`, requieren **Experience Settings → Security → Allow Mesh / Image APIs** en Roblox Studio. Para convertirlos en modelos nativos (`<Nombre>Asset.rbxmx` en `ServerStorage`), extrae sus `.glb` locales con `python tools/extract_gallery_meshes.py` e impórtalos con **Import 3D** en Studio.
