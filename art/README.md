# Organización de Modelos 3D (`art/`)

Esta carpeta concentra todos los modelos **`.rbxmx`** del proyecto en Git, ordenados en inglés por categoría y personaje. Tanto **Rojo** (`default.project.json`) como el compilador offline (`python build_rbxlx.py`) son la **fuente de verdad híbrida** junto con `src/`.

```text
art/
├── Characters/                 # -> ReplicatedStorage.Assets.Characters (automático)
│   ├── BC_AntiMagic/
│   ├── JJK_Vessel/
│   └── <HeroId>/
│       └── <HeroId>.rbxmx
├── Skins/                      # -> ReplicatedStorage.Assets.Skins (automático)
│   └── <HeroId>/
│       └── <SkinModelTemplateName>.rbxmx
├── Enemies/                    # -> ReplicatedStorage.Assets.Enemies (automático)
│   └── <EnemyName>/
│       └── <EnemyName>.rbxmx
├── Bosses/                     # Excluidos de Assets.Bosses para evitar duplicados
│   ├── BossReloj/              # Nativo -> ServerStorage.BossRelojAsset (+ animaciones en ReplicatedStorage)
│   ├── DemonioBlanco/          # DemonioBlancoMeshData.rbxmx -> ReplicatedStorage.GalleryModels (+ .glb local)
│   ├── Fana/                   # FanaMeshData.rbxmx -> ReplicatedStorage.GalleryModels (+ .glb local)
│   ├── Jogo/                   # Nativo -> ServerStorage.JogoAsset
│   ├── Madara/                 # MadaraMeshData.rbxmx -> ReplicatedStorage.GalleryModels (+ .glb local)
│   ├── Pain/                   # Nativo -> ServerStorage.PainAsset
│   ├── Sukuna/                 # SukunaMeshData.rbxmx -> ReplicatedStorage.GalleryModels (+ .glb local)
│   └── Vetto/                  # Nativo -> ServerStorage.VettoRig (+ MovimientosBase/*.json y *.png ligeros)
└── Gallery/                    # Documentación de la galería (modelos agrupados desde art/Bosses/)
    └── README.md
```

## Modelos `*MeshData.rbxmx` vs modelos nativos

- `DemonioBlanco`, `Sukuna`, `Madara` y `Fana` se reconstruyen en tiempo de ejecución desde `ReplicatedStorage.GalleryModels` mediante `EditableImage`/`EditableMesh`. Requieren activar **Experience Settings → Security → Allow Mesh / Image APIs** en Roblox Studio.
- Para migrar cualquiera de los cuatro a modelo nativo sin depender de esa API:
  1. Ejecuta `python tools/extract_gallery_meshes.py` para generar `art/Bosses/<Nombre>/<Nombre>.glb` (ignorado en Git) con textura PNG embebida.
  2. Impórtalo en Roblox Studio con **Import 3D** y guárdalo como `art/Bosses/<Nombre>/<Nombre>Asset.rbxmx`.
  3. Decláralo en `ServerStorage` dentro de `default.project.json`, `build_rbxlx.py` y `AssetRegistry.ServerBossAssets` (`Gallery.luau` lo priorizará automáticamente).

## Política de binarios en Git

- **Sí se versiona:** `.rbxmx`, documentación (`README.md`), manifiestos ligeros (`.json`) e imágenes de referencia (`.png`, `.jpg`).
- **NO se versiona (solo local, ignorado en `.gitignore`):** `.blend`, `.fbx`, `.glb`, `.gltf`, `.mp4`, `.rbxm` duplicados y `.rbxl`/`.rbxlx` de estudio o prueba.
- Los scripts Python de `tools/` regeneran los archivos locales de estudio cuando se necesitan, y **nunca** se montan dentro de `default.project.json` ni `build_rbxlx.py`.

## Cómo agregar un personaje, enemigo o jefe desde Blender / `.glb`

1. Guarda localmente los archivos fuente (`.blend`/`.fbx`/`.glb`/`.gltf`) dentro de la carpeta del personaje correspondiente; `.gitignore` evitará que ensucien Git.
2. En un Place vacío de Roblox Studio, importa el modelo (**Import 3D**), riggéalo si necesita animaciones y verifica que tenga `Humanoid` (o `AnimationController`) + `HumanoidRootPart` (asignado como `PrimaryPart`).
3. Clic derecho en el `Model` → **Save to File...** en formato **`.rbxmx`**:
   - **Héroe:** `art/Characters/<HeroId>/<HeroId>.rbxmx` (auto-montado).
   - **Skin:** `art/Skins/<HeroId>/<SkinModelTemplateName>.rbxmx` (auto-montado).
   - **Enemigo común/élite:** `art/Enemies/<EnemyName>/<EnemyName>.rbxmx` (auto-montado).
   - **Jefe:** `art/Bosses/<BossName>/<BossAssetName>.rbxmx`:
     1. Decláralo explícitamente en `ServerStorage` dentro de `default.project.json` y en `AssetRegistry.ServerBossAssets`.
     2. Añade su carga con `render_rbxmx_item(...)` en `build_rbxlx.py` **y agrega `<BossName>` al conjunto de exclusión** de `render_asset_directory(ROOT / "art" / "Bosses", ...)` para no duplicar el XML en `ReplicatedStorage.Assets.Bosses`.
4. **Animaciones:** publica siempre los clips bajo el **Grupo / Universo compartido** (o concede acceso al `universeId: 10789141073`) antes de registrar los `rbxassetid://...` en `src/shared/Configs/`.
5. Ejecuta `python build_rbxlx.py` y confirma que termina con código `0` y sin errores antes de hacer `git commit`.
