# Vetto — Paso 2: 3 Ataques Firma (Magia de Bestias, Maldición y Bestia Mítica)

Este paquete construye la **Capa 2 (3 ataques firma)** de Vetto reutilizando exactamente el rig de **22 huesos**, las **5 anclas VFX**, `30 FPS`, altura de `10 studs` y la guardia `Idle_Combat` del Paso 1 (`Vetto_MovimientosBase`). **No modifica `Vetto.blend` ni los 13 movimientos base.**

## Archivos generados

- `tools/vetto_attacks_motion.py` — Definición de los 3 ataques reutilizando `tools/miniboss_base_motion.py`.
- `tools/vetto_step2_attacks.py` — Generador que hornea y exporta los 3 FBX y `AttacksManifest.json`.
- `tools/verify_vetto_attacks.py` — QA de reimportación limpia + hoja visual `Poses_Ataques.png`.
- `tools/render_vetto_attacks_video.py` — Render MP4 (Workbench) de los 3 ataques encadenados.
- `art/Personajes/Vetto/Ataques/Vetto_Ataques.blend` — Archivo editable (268 piezas + 3 acciones).
- `art/Personajes/Vetto/Ataques/Vetto_Ataques.fbx` — Malla unida `VettoBody` en pose base.
- `art/Personajes/Vetto/Ataques/Animaciones/*.fbx` — Los 3 clips independientes.
- `art/Personajes/Vetto/Ataques/AttacksManifest.json` — Metadatos, markers y anclas VFX.
- `art/Personajes/Vetto/Ataques/Verificacion.json` — Reporte QA de reimportación.
- `art/Personajes/Vetto/Ataques/Poses_Ataques.png` — Hoja visual de las 3 poses clave.
- `art/Personajes/Vetto/Ataques/Vetto_Ataques.mp4` — Video de vista previa.

## Los 3 ataques firma (30 FPS, sin loop)

| Clip | Nombre | Prioridad | Frames | Duración | Markers | Anclas VFX |
| :--- | :--- | :--- | ---: | ---: | :--- | :--- |
| `Attack_BeastMagic` | Garra de Oso | `Action2` | 57 | 1.87 s | `9: CargaAura`, `19: Telegraph`, `32: Golpe`, `46: Disipacion` | `FX_Fist.R`, `FX_Fist.L`, `FX_Torso`, `FX_Foot.L` |
| `Attack_CurseGrip` | Maldición al Contacto | `Action3` | 53 | 1.73 s | `10: CurseCharge`, `19: LungeGrab`, `23: CrushImpact`, `35: CurseSeal`, `43: Release` | `FX_Fist.L`, `FX_Fist.R`, `FX_Torso` |
| `Attack_MythicalBeast` | Magia de Bestia Mítica | `Action4` | 71 | 2.33 s | `10: ThirdEyeOpen`, `22: RuneCircles`, `34: ChargePeak`, `38: BeamUnleash`, `46: BlastPulse`, `56: Settle` | `FX_Fist.L`, `FX_Fist.R`, `FX_Torso` |

## Verificación QA (Blender 5.3)

- `Vetto.blend` original preservado intacto (SHA256 `615401f7320e20862f45111a51c4aacc103437c785234366cb6690f937f7c86f`).
- Reimportación FBX limpia: 22 huesos, `minZ` positivo en todos los clips (`0.034` a `0.049`), sin hundimiento bajo `Z = 0`.
- Entrada y salida de los 3 clips exactamente en `Idle_Combat` para enlazar sin saltos con los 13 movimientos base.

## Texturas VFX subidas a Roblox (`art/Personajes/Vetto/Ataques/VFXTextures/`)

| Archivo | Asset ID | Uso |
| :--- | :--- | :--- |
| `vetto_beast_aura.png` | `rbxassetid://96504200872505` | Lenguas de aura bestial/maldita/mítica |
| `vetto_claw_slash.png` | `rbxassetid://79766965150954` | Zarpazo diagonal triple (`Attack_BeastMagic`) |
| `vetto_curse_sigil.png` | `rbxassetid://78827286091086` | Sello oscuro espinoso (`Attack_CurseGrip`) |
| `vetto_rune_circle.png` | `rbxassetid://96187775004084` | 2 círculos de runas demoníacas (`Attack_MythicalBeast`) |
| `vetto_soft_smoke.png` | `rbxassetid://93641063031325` | Humo/polvo sombreado (`LightInfluence = 1`) |
| `vetto_energy_spark.png` | `rbxassetid://97321187358747` | Chispas y destello de tercer ojo |
| `VettoBearFlame.flipbook.png` | `rbxassetid://139284497915162` | Flipbook 4×4 de llama marrón bestial (Garra de Oso) |
| `VettoBearClaw3.flipbook.png` | `rbxassetid://73949426204603` | Flipbook 4×4 de tres marcas de garra paralelas curvas (Garra de Oso) |

## Estado en Roblox Studio

- Las 3 `KeyframeSequence` ya están construidas en `ServerStorage.VettoAttackKeyframes` con sus `KeyframeMarker` exactos y ejes calibrados contra `Idle_Combat` (`error < 1e-6`).
- En Studio (`RunService:IsStudio()`), `GaleriaVetto` registra y reproduce las 3 animaciones directamente junto con los VFX de `ReplicatedStorage.VFX.Vetto` (sin esperar publicación manual).
- **Para publicar los IDs permanentes (`rbxassetid://...`) en servidores en vivo:**
  - Opción A: activa **Publish & manage assets (`asset:write`)** en Studio (**Start Page → Background agents → Permissions**) para que las publique automáticamente.
  - Opción B: haz clic derecho en cada `KeyframeSequence` dentro de `ServerStorage.VettoAttackKeyframes` → **Save to Roblox**, y pega los 3 IDs en `src/shared/Configs/MinibossBaseMotionConfig.luau -> Characters.Vetto.SignatureAttacks`.
