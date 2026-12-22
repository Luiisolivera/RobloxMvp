# Biblioteca Compartida de Movimientos Base (17 clips)

Índice único para que **Antigravity** y **Codex** encuentren, entiendan y apliquen de inmediato los movimientos reutilizables a cualquier personaje riggeado (17 huesos tipo `Fana`/`Madara` o 22 huesos tipo `Vetto`).

## Dónde vive cada pieza

| Recurso | Ruta | Para qué sirve |
| :--- | :--- | :--- |
| **Catálogo JSON (legible por IA)** | `tools/motion_library_catalog.json` | Fuente indexada con los **17 clips**, presets, perfiles, convenciones de ejes/huesos, rutas de referencia, comandos listos y **keyframes periódicos completos** de los 4 clips nuevos. |
| **Motor paramétrico (fuente viva)** | `tools/miniboss_base_motion.py` | Implementación Python/Blender de los 17 clips, perfiles y `map_pose_to_rig()` (adapta automáticamente 17h ↔ 22h y altura). |
| **Aplicador universal** | `tools/apply_motion_to_character.py` | Aplica cualquier preset o clip a un `.blend` nuevo **sin modificar el original** (verifica SHA256), genera `MotionManifest.json` y exporta `.fbx` para Roblox. |
| **Generador del catálogo JSON** | `tools/export_motion_catalog.py` | Regenera `tools/motion_library_catalog.json` cuando se agreguen o ajusten clips en `miniboss_base_motion.py`. |
| **Catálogo Luau (runtime)** | `src/shared/Configs/MinibossBaseMotionConfig.luau` | Registro `--!strict` de `BaseLibrary`, `Profiles` y `Characters` (`Vetto`, `Fana`, `Madara`). |
| **Video showcase (local)** | `art/Gallery/MotionReferences/Showcase_NuevosMovimientos.mp4` | Comparativa Lateral + 3/4 de `Walk_Female`, `Run_Female`, `Walk_Agile` y `Run_Ninja` (`1280×720`, `30 FPS`, `14.4 s`). |

## Presets disponibles (`--preset`)

| Preset | Perfil por defecto | Clips incluidos | Referencia visual |
| :--- | :--- | :--- | :--- |
| `female` | `female_graceful` | `Walk_Female`, `Run_Female` | **Fana** (`art/Bosses/Fana/MovimientosFemeninos/`) |
| `agile_male` (alias `ninja`) | `shinobi_agile` | `Walk_Agile`, `Run_Ninja` | **Madara** (`art/Bosses/Madara/MovimientosAgiles/`) |
| `heavy_13` | `beast_brawler` | 13 clips base (`Idle_Combat`, `Walk_Stalk`, `Run_Predator`, `Strafe_*`, `Dash_Burst`, `Backstep_Evade`, `Turn_*`, `Hit_PoiseFlinch`, `Stagger_Knee`, `Roar_Enrage`, `Death_Collapse`) | **Vetto** (`art/Bosses/Vetto/MovimientosBase/`) |
| `all_17` | `shinobi_agile` | Los 17 clips juntos | — |

## Los 4 nuevos clips aprobados (30 FPS)

| Clip | Preset / Perfil | Frames | Duración | Loop | Markers | Descripción |
| :--- | :--- | :---: | :---: | :---: | :--- | :--- |
| `Walk_Female` | `female` / `female_graceful` | `41` | `1.3333 s` | Sí | `1: StepL`, `21: StepR` | Caminata femenina erguida y fluida con balanceo natural de cadera, braceo suave e inercia de cabello y túnica. |
| `Run_Female` | `female` / `female_graceful` | `25` | `0.80 s` | Sí | `1: StepL`, `13: StepR` | Carrera femenina ágil con inclinación atlética, compresión elástica y zancada aérea estilizada. |
| `Walk_Agile` | `agile_male` / `shinobi_agile` | `41` | `1.3333 s` | Sí | `1: StepL`, `21: StepR` | Caminata masculina erguida, serena y ligera (sin encorvamiento pesado tipo Vetto). |
| `Run_Ninja` | `agile_male` / `shinobi_agile` | `25` | `0.80 s` | Sí | `1: StepL`, `13: StepR` | Carrera ninja estilo Naruto: torso inclinado `42°–45°`, cabeza al frente, ambos brazos proyectados rectos hacia atrás y zancada aérea. |

## Cómo aplicarlos de inmediato a cualquier personaje

```powershell
# 1) Locomoción femenina (Walk_Female + Run_Female)
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python-exit-code 1 `
  --python tools/apply_motion_to_character.py -- `
  --blend art/Bosses/<Nombre>/<Nombre>.blend `
  --out-dir art/Bosses/<Nombre>/MovimientosFemeninos `
  --preset female --export-fbx

# 2) Locomoción masculina ágil + carrera ninja Naruto (Walk_Agile + Run_Ninja)
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python-exit-code 1 `
  --python tools/apply_motion_to_character.py -- `
  --blend art/Bosses/<Nombre>/<Nombre>.blend `
  --out-dir art/Bosses/<Nombre>/MovimientosAgiles `
  --preset agile_male --smooth-secondary --export-fbx

# 3) Un solo clip específico (ejemplo: Run_Ninja)
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python-exit-code 1 `
  --python tools/apply_motion_to_character.py -- `
  --blend art/Bosses/<Nombre>/<Nombre>.blend `
  --out-dir art/Bosses/<Nombre>/Movimientos `
  --clips Run_Ninja --profile shinobi_agile --export-fbx
```

### Notas de compatibilidad y publicación en Roblox Studio
- **Originales protegidos:** `apply_motion_to_character.py` calcula SHA256 antes y después y **nunca** sobrescribe el `.blend` de entrada.
- **Rigs soportados:**
  - `17 huesos` (`Root`, `Spine`, `Head`, `Mane`, `Mantle`, brazos y piernas `.L/.R`): mapea automáticamente `Pelvis -> Root`, `Torso -> Spine`, `Tabard -> Mantle` y escala desplazamientos por `altura / 10.0`.
  - `22 huesos` (`Root`, `Pelvis`, `Torso`, `Head`, `Mane/.L/.R`, `Tabard`, `Drape.L/.R`, brazos y piernas `.L/.R`): mapeo directo `1:1`.
- **Flags útiles FBX:** para rigs en metros como Fana usar `--fbx-forward=-Z --fbx-scale FBX_SCALE_ALL` (default; importante usar `=` antes de `-Z` para `argparse`); para rigs en escala `10.0` como Madara/Vetto usar `--fbx-forward=Z --fbx-scale FBX_SCALE_UNITS`.
- **Al subir a Roblox Studio:** publicar los `.fbx` de `Animaciones/` bajo el **Grupo / Universo compartido** (`universeId: 10789141073`), recrear los `KeyframeMarker` (`StepL`/`StepR`) y pegar los `rbxassetid://...` en `src/shared/Configs/MinibossBaseMotionConfig.luau`.

## Archivos locales exportados actualmente (ignorados en Git: `.blend`/`.fbx`/`.mp4`)

- **Fana:** `art/Bosses/Fana/MovimientosFemeninos/Animaciones/{Walk_Female,Run_Female}.fbx` + `MotionManifest.json` (versionado en Git).
- **Madara:** `art/Bosses/Madara/MovimientosAgiles/Animaciones/{Walk_Agile,Run_Ninja}.fbx` + `MotionManifest.json` (versionado en Git).
- **Vetto:** `art/Bosses/Vetto/MovimientosBase/Animaciones/*.fbx` + `MotionManifest.json` (versionado en Git; ver `docs/Vetto_MovimientosBase.md`).
