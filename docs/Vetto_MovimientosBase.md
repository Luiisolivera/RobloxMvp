# Vetto — Paso 1: Movimientos Base Reutilizables (Minibosses)

Este paquete construye la **Capa 1 (locomoción, movilidad y estados)** de Vetto usando una biblioteca paramétrica reutilizable para futuros minibosses (`tools/miniboss_base_motion.py`). **No incluye ataques**: los ataques fieles al anime quedan reservados para el **Paso 2**.

## Verificación del modelo y rig existente

- **Proyecto:** `C:\Users\Usuario 1\Documents\ChatGPT\SALANDO ME`
- **Original preservado intacto (local, ignorado en Git):** `art/Bosses/Vetto/Vetto.blend` (SHA256 `615401f7320e20862f45111a51c4aacc103437c785234366cb6690f937f7c86f`)
- **Carpeta previa preservada (si existe localmente):** `art/Bosses/Vetto/Fase3/`
- **Geometría:** 268 mallas editables en `.blend` / `VettoBody` unida en FBX — **15 750 triángulos**, **8 411 vértices**, altura **10.0 studs**, frente hacia `−Y` en Blender.
- **Rig personalizado confirmado (22 huesos):** `Root`, `Pelvis`, `Torso`, `Head`, `Mane`, `Mane.L`, `Mane.R`, `UpperArm.L/R`, `Forearm.L/R`, `Hand.L/R`, `Tabard`, `Drape.L/R`, `Thigh.L/R`, `Shin.L/R`, `Foot.L/R`.
- **Anclas VFX (empties, sin huesos extra):** `FX_Fist.L`, `FX_Fist.R`, `FX_Foot.L`, `FX_Foot.R`, `FX_Torso`.
- **Estado de Roblox Studio MCP:** desconectado en esta sesión; los archivos quedaron exportados y verificados localmente en Blender 5.3 y el catálogo Luau registrado en `src/shared/Configs/MinibossBaseMotionConfig.luau`.

## Archivos generados

- `tools/miniboss_base_motion.py` — Biblioteca paramétrica reutilizable (perfiles: `beast_brawler`, `heavy_juggernaut`, `agile_stalker`).
- `tools/vetto_base_motion.py` — Generador que prepara el rig, hornea los 13 clips a 30 FPS y exporta FBX + `MotionManifest.json`.
- `tools/verify_vetto_base_motion.py` — Reimportación QA en limpio + render de hoja de poses.
- `art/Bosses/Vetto/MovimientosBase/Vetto_MovimientosBase.blend` — *(solo local, ignorado en Git)* Versión editable con 268 piezas y las 13 acciones.
- `art/Bosses/Vetto/MovimientosBase/Vetto_MovimientosBase.fbx` — *(solo local, ignorado en Git)* Malla unida `VettoBody` en pose base.
- `art/Bosses/Vetto/MovimientosBase/Animaciones/*.fbx` — *(solo local, ignorado en Git)* Los 13 clips independientes.
- `art/Bosses/Vetto/MovimientosBase/Texturas/Vetto_*.png` — Paleta PBR (`Albedo`, `Metalness`, `Roughness`).
- `art/Bosses/Vetto/MovimientosBase/MotionManifest.json` — Metadatos completos de clips y eventos.
- `art/Bosses/Vetto/MovimientosBase/Verificacion.json` — Reporte QA de reimportación.
- `art/Bosses/Vetto/MovimientosBase/Poses_MovimientosBase.png` — Hoja visual de las 13 poses clave.
- `art/Bosses/Vetto/VettoRig.rbxmx` — Rig exportado y versionado en Git (montado en `ServerStorage.VettoRig`).
- `src/shared/Configs/MinibossBaseMotionConfig.luau` — Catálogo estricto (`--!strict`) con `BaseLibrary` y `Characters.Vetto` (`SignatureAttacks = {}`).

## Los 13 clips base (30 FPS, 0 ataques)

| Clip | Categoría | Prioridad | Frames | Loop | Markers |
| :--- | :--- | :--- | ---: | :---: | :--- |
| `Idle_Combat` | Locomotion | `Idle` | 97 | Sí | — |
| `Walk_Stalk` | Locomotion | `Movement` | 41 | Sí | `1: StepL`, `21: StepR` |
| `Run_Predator` | Locomotion | `Movement` | 25 | Sí | `1: StepL`, `13: StepR` |
| `Strafe_Left` | Locomotion | `Movement` | 31 | Sí | `1: StepL`, `16: StepR` |
| `Strafe_Right` | Locomotion | `Movement` | 31 | Sí | `1: StepR`, `16: StepL` |
| `Dash_Burst` | Mobility | `Action` | 31 | No | `3: Anticipate`, `7: Burst`, `19: Brake` |
| `Backstep_Evade` | Mobility | `Action` | 27 | No | `5: Leap`, `17: Land` |
| `Turn_Left` | Mobility | `Movement` | 19 | No | `6: Pivot`, `13: Plant` |
| `Turn_Right` | Mobility | `Movement` | 19 | No | `6: Pivot`, `13: Plant` |
| `Hit_PoiseFlinch` | State | `Action2` | 23 | No | `4: Impact`, `14: Recover` |
| `Stagger_Knee` | State | `Action3` | 69 | No | `16: KneeDrop`, `20: Vulnerable`, `50: RecoverStart` |
| `Roar_Enrage` | State | `Action3` | 55 | No | `8: Inhale`, `18: RoarPeak`, `42: Settle` |
| `Death_Collapse` | State | `Action4` | 73 | No | `22: Kneel`, `46: GroundImpact`, `60: Rest` |

## Verificación QA (Blender 5.3)

- Error máximo de vértices tras reimportación FBX: `3.39e-06` a `7.15e-06` (umbral `< 0.002`).
- Cierre de loop en los 5 clips cíclicos: `0.0` (exacto).
- Contacto con suelo (`Z = 0`): `−3.11e-06` en el punto más bajo, con elevación positiva únicamente en fases aéreas de `Run_Predator` (`0.22`), `Dash_Burst` (`0.36`), `Backstep_Evade` (`0.44`) y `Turn_Left/Right` (`0.06`).
- Inspección visual completada en `Poses_MovimientosBase.png` (se refinaron `Roar_Enrage`, `Strafe_Left/Right` y los ángulos de cámara de `Turn_Left/Right`).

## Pendiente en Roblox Studio (cuando se conecte)

1. Importar `Vetto_MovimientosBase.fbx` en Roblox Studio como rig personalizado (comprobar altura final de `10 studs`).
2. En el Animation Editor, importar cada `.fbx` local de `art/Bosses/Vetto/MovimientosBase/Animaciones/`, recrear los `KeyframeMarker` según la tabla de arriba, publicar bajo el **Grupo / Universo compartido** y pegar los `rbxassetid://...` en `MinibossBaseMotionConfig.luau -> Characters.Vetto.AnimationIds`.
3. **VFX y cámara (herramientas del proyecto):** para la integración en cliente aprovechar la skill `roblox-vfx` junto con `spr`, **VFX Editor** (`tools/roblox-vfx-editor`) y **`RbxCameraShaker`** (`ReplicatedStorage.ThirdParty`) para:
   - Polvo/estela en `FX_Foot.L/R` en los markers `StepL/R`, `Burst`, `Brake` y `Land`.
   - Onda expansiva y micro-sacudida de cámara en `RoarPeak` (`Roar_Enrage`) y `GroundImpact` (`Death_Collapse`).
   - Preparar el aura y los efectos de Magia de Bestias cuando pasemos al **Paso 2 (ataques fieles al anime)**.

## Integración en la galería

`GalleryVetto.luau` reproduce los tres ataques de firma cuando hay animaciones disponibles y los 13 clips base sobre `VettoRig` (cuando `Config.Gallery.Enabled = true`). Al seleccionar Vetto aparecen controles para avanzar o retroceder el movimiento. Los IDs publicados se guardan en `MinibossBaseMotionConfig.luau`.

Los clips actuales se publicaron inicialmente bajo una cuenta personal (`Aguerope06`). Queda pendiente republicarlos bajo el **Grupo / Universo compartido** (o conceder acceso al universo `10789141073` de *Salvando Dimensiones*) y sincronizar y verificar la galería en el lugar `71010396569731`. El proyecto local se genera con `python build_rbxlx.py`.
