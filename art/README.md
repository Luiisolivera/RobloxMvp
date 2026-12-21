# Organización de Modelos 3D (`art/`)

Esta carpeta concentra todos los modelos `.rbxmx` del proyecto en Git, ordenados por categoría y personaje. **No hace falta arrastrarlos manualmente al Place**: tanto **Rojo** (`default.project.json`) como el compilador offline (`python build_rbxlx.py`) montan y precargan estas carpetas automáticamente en `ReplicatedStorage > Assets`.

```text
art/
├── Characters/                 # -> ReplicatedStorage.Assets.Characters (automático)
│   ├── BC_AntiMagic/
│   │   └── BC_AntiMagic.rbxmx
│   ├── JJK_Vessel/
│   │   └── JJK_Vessel.rbxmx
│   └── <HeroId>/
│       └── <HeroId>.rbxmx
├── Skins/                      # -> ReplicatedStorage.Assets.Skins (automático)
│   └── <HeroId>/
│       └── <SkinModelTemplateName>.rbxmx
├── Enemies/                    # -> ReplicatedStorage.Assets.Enemies (automático)
│   └── <NombreEnemigo>/
│       └── <NombreEnemigo>.rbxmx
└── Bosses/                     # Archivos de jefes
    └── BossReloj/              # Montado explícitamente (ServerStorage.BossRelojAsset + animaciones)
```

## Cómo agregar un personaje nuevo desde `.glb`

1. Los archivos fuente `.glb`/`.gltf`/`.fbx`/`.blend` están ignorados en `.gitignore` (puedes guardarlos localmente mientras trabajas sin ensuciar Git).
2. En un Place vacío de Roblox Studio, importa el `.glb` (**Import 3D**), riggéalo si necesita animaciones R15 (**Avatar Setup**) y verifica que el `Model` tenga:
   - Nombre igual a `ModelTemplateName` (por ejemplo `JJK_Vessel`).
   - `Humanoid` + `HumanoidRootPart` (asignado como `PrimaryPart`).
3. Clic derecho en el `Model` → **Save to File...** en formato **`.rbxmx`** dentro de `art/Characters/<HeroId>/<HeroId>.rbxmx`.
4. Ejecuta `python build_rbxlx.py` (o sincroniza con Rojo). El modelo se compila/monta solo en `ReplicatedStorage.Assets.Characters.<HeroId>` y `AssetRegistry.luau` lo detecta automáticamente.
