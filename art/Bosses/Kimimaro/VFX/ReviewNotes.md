# Kimimaro · Danza del Sauce — Review Notes

## Texturas estilizadas 512×512 RGBA generadas
Ubicación: `art/Bosses/Kimimaro/VFX/Textures/` (generadas con `tools/generate_kimimaro_vfx_textures.py` en Blender 5.3 headless):
- `willow_slash_arc.png` — trazos anime paralelos (1 filo principal blanco-marfil + 3 estrías finas con cola afilada y borde gris-tinta).
- `willow_pierce_star.png` — destello estrellado de 10 puntas tipo aguja (5 largas + 5 intermedias con contorno tinta manga).
- `willow_radial_burst.png` — onda de choque radial dentada tipo manga (núcleo blanco quebrado + picos exteriores gris-tinta).
- `willow_bone_shard.png` — astilla/pétalo de hueso afilado luminoso para lluvia radial 360° y líneas de velocidad.

## Estado en `KimimaroConfig.luau`
- Mientras se trabaja en `SalvandoDimensiones_Offline.rbxlx`, `KimimaroConfig.WillowDanceTextures` usa texturas integradas de Roblox (`rbxasset://textures/particles/...`) como fallback garantizado.
- Al subir las 4 PNG en lote desde **Asset Manager** dentro del Place colaborativo (`placeId: 71010396569731`, `universeId: 10789141073`), basta reemplazar los 4 IDs en `src/shared/Configs/KimimaroConfig.luau` (`WillowDanceTextures`).
- Los SFX usan únicamente IDs secos verificados de **Roblox Creator Store** (ProSoundEffects + SFX anime), evitando errores de permisos en Team Create.

## Refinamiento opcional en Blender / Cascadeur
- Clip editable: `art/Bosses/Kimimaro/Motion/Kimimaro_WillowDance.blend`
- Export FBX compatible con Cascadeur: `art/Bosses/Kimimaro/Motion/Animaciones/Kimimaro_WillowDance.fbx`
- Si se refinan poses, re-empaquetar al R15 del juego ejecutando:
  ```bash
  python tools/pack_kimimaro_r15.py
  python build_rbxlx.py
  ```

## Ataque 2: Danza de la Camelia (`CamelliaDance` — *Tsubaki no Mai*)
- **Paleta visual fiel al video:** núcleo blanco (`255,255,255`), hueso marfil (`255,251,236`), halo lila (`214,192,255`), borde violeta (`122,92,188`) y respaldo tinta violeta oscuro (`54,40,84`) para contraste isométrico.
- **Mallas procedurales (`KimimaroVFXShapes.luau`):** reutiliza `Starburst10`, `BonePetal`, `JaggedBurst`, `FlatRing` y añade `CamelliaCrescent` (arco de 245°, radio 8.4 studs + 2 estrías paralelas).
- **Capas en `KimimaroVFX.luau` (`F0..F96` = 3.20 s a 30 FPS):**
  - `F0..F84`: aura ascendente blanco-lila (`ParticleEmitter` humo suave + chispas) y 2 cintas helicoidales `Trail` (`F0..F36`).
  - `F12..F84`: espada de hueso afilada extensible en `RightHand` con estela `Trail` (`F36..F82`) y destello de extracción en hombro izquierdo (`F12`).
  - `F30..F48`: telégrafo frontal en suelo (`GroundTelegraph` 10.5×4.6 studs) + anillo de suelo contrayéndose.
  - `F48` (`ThrustHit`): estallido estrellado 3 capas, 14 agujas, 22 chispas + humo violeta suave, `PointLight` con `spr` y `CameraImpulse`.
  - `F69..F72` (`CrescentHit`): barrido inclinado fiel al video + barrido horizontal isométrico de 245°, onda en suelo, 18 pétalos, 28 chispas y `CameraImpulse`.
  - `F84`: retracción de espada, apagado de aura y anillo de ventana vulnerable.
- **Audio:** IDs secos verificados de Roblox Creator Store en `KimimaroConfig.Sounds.Camellia`.
- **Clip editable / re-empaquetado:** `art/Bosses/Kimimaro/Motion/Kimimaro_CamelliaDance.blend` y `Animaciones/Kimimaro_CamelliaDance.fbx` (mismos comandos `python tools/pack_kimimaro_r15.py` y `python build_rbxlx.py`).

## Ataque 3: Diez Dedos Perforantes (`TenFingerBullets` — *Teshi Sendan*)
- **Paleta visual actual:** marfil (`246,238,216`), sombra hueso/flanco (`210,194,166`), surcos intervertebrales oscuros (`72,62,76`), contorno tinta (`36,31,43`), **aura blanca natural (`255,255,255`) combinada con flama azul (`175,226,255` → `58,148,255` → `20,62,145`)** en silueta, puntas de manos, fogonazo, espiral y estelas.
- **Alcance extendido:** `TenFingerRange = 60.0` studs, `TenFingerRangedTriggerMax = 54.0`, `TenFingerBulletSpeed = 82.0`, `TenFingerMaxTrackDistance = 62.0`.
- **Mallas procedurales (`KimimaroVFXShapes.luau`):** reutiliza `Starburst10`, `BonePetal` y `FlatRing`; `BoneBullet` esculpida de 4.5 studs (cóndilo doble trasero, 5 costillas salientes, punta perforante, winding exterior verificado y textura procedural `EditableImage` 128×256 RGBA con fallback `Limestone`), `BoneBulletOutline` (contorno tinta anime *inverted hull* inflado 0.085 studs con normales suavizadas), `BoneFlameShell` (manto orgánico de flama 3D en `-Z` con crestas helicoidales que envuelve toda la bala desde `+2.75` a `-2.35`) y `BoneSpiral` (2 cintas helicoidales opuestas de 1.6 vueltas adaptadas al cuerpo de 4.5 studs).
- **Envoltura de 5 capas por cada bala (`spawnTenFingerVolleyFX`):**
  1. `BoneBullet`: hueso texturizado (`SmoothPlastic`, `WHITE` sin teñir).
  2. `BoneBulletOutline`: contorno tinta anime (`INK`, *inverted hull*).
  3. `FlameInner`: `BoneFlameShell` blanco (`WHITE` Neon, `Transparency = 0.36`, giro `+26 rad/s` con pulso).
  4. `FlameOuter`: `BoneFlameShell` azul (`FLAME_BLUE` Neon, escala `1.30×1.30×1.14`, desplazamiento trasero `0.55`, `Transparency = 0.54`, contragiro `-22 rad/s` con pulso).
  5. `BoneSpiral` (`ICE_BLUE` Neon, `-34 rad/s`, `Transparency = 0.32`) + estela ancha `TenFingerSpeedTrail` (`0.68 -> 0`, `WHITE -> ICE_BLUE -> FLAME_BLUE`) + doble emisor (`TenFingerBulletWhiteAura` y `TenFingerBulletBlueFlame`) + `PointLight` en la bala central (`i == 3`) + estallido azul-blanco al terminar el recorrido.
- **Cadencia y capas en `KimimaroVFX.luau` (`F0..F108` = 3.60 s a 30 FPS):**
  - `F0..F14`: postura firme elevando ambos brazos paralelos al frente.
  - `F14..F86`: aura violeta ascendente (`ParticleEmitter` humo + chispas) y orbes blancos brillantes en las puntas exactas de ambas manos (`spr`).
  - `F14`, `F40`, `F56`: telégrafos en suelo en abanico (3 carriles `GroundTelegraph`) alineados 1:1 con los ángulos autoritativos del servidor.
  - `F32` (`Volley1Fire`): ráfaga 1 de 5 balas en `{-14, -7, 0, 7, 14}°` con starburst, 5 capas de aura blanca + flama azul por proyectil, separación lateral `0.68` y retroceso seco.
  - `F48` (`Volley2Fire`): ráfaga 2 de 5 balas en `{-11, -5.5, 0, 5.5, 11}°`.
  - `F68` (`Volley3Fire`): ráfaga 3 remate de 5 balas más grandes en `{-17, -8.5, 0, 8.5, 17}°` con audio más pesado y mayor impulso de cámara.
  - `F86..F108`: apagado de aura/orbes, bajada de brazos y anillo de ventana vulnerable.
- **Servidor autoritativo (`KimimaroAttack.luau`) e IA (`EnemyService.luau`):** 3 ráfagas simuladas en un único `task.spawn` Heartbeat por ráfaga (`TenFingerBulletSpeed = 52`, `TenFingerRange = 36`, `TenFingerCooldown = 2.8`, `TenFingerRangedTriggerMin = 0.0`, `muzzle = 1.4` studs para cobertura a quemarropa, máximo 1 impacto por jugador y por ráfaga, `DamageType = "Physical"`). Rotación en bolsa barajada de 3 ataques (`Sauce`, `Camelia`, `Diez Dedos`) sin repetir el mismo ataque seguido.
- **Audio:** IDs secos verificados de Roblox Creator Store en `KimimaroConfig.Sounds.TenFinger`.
- **Regeneración / re-empaquetado:**
  ```bash
  & 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe' -b --factory-startup --python-exit-code 1 -P tools/generate_kimimaro_ten_finger_bullets.py
  python tools/pack_kimimaro_r15.py
  python build_rbxlx.py
  ```

## Ataque 4: Danza del Helecho (`BrackenDance` — *Sawarabi no Mai*)
- **Fidelidad al video y prompt:** **sin aura en el cuerpo ni `HighlightPulse`**; únicamente fuego blanco etéreo en el extremo del brazo derecho (`RightHand`).
- **Mallas procedurales (`KimimaroVFXShapes.luau`):** `BoneSpire` (púa curva de 12 studs con textura vertical `EditableImage` 128×256 y `BoneSpireOutline` *inverted hull* tinta `0.09`), `BoneStalk` (tallo de 5.64 studs con doble cóndilo/nudillo superior y `BoneStalkOutline` tinta `0.075`) y `GroundCracks` (10 grietas quebradas bifurcadas + anillo interior, radio 25 studs).
- **Cadencia y capas (`F0..F150` = 5.00 s a 30 FPS):**
  - `F06` (`FlameIgnite`): enciende fuego blanco solo en mano derecha.
  - `F24..F36` (`PalmSlam`): se arrodilla (izquierda arriba, derecha apoyada) y clava la palma derecha al suelo -> onda blanca + grietas luminosas expandiéndose como telégrafo isométrico.
  - `F54`, `F66`, `F78` (`Wave1Erupt` / `Wave2Erupt` / `Wave3Erupt`): brote elástico en 3 oleadas concéntricas (`0..12.5`, `11.0..19.5`, `18.0..26.0` studs) con polvo, fragmentos y sacudida de cámara escalada.
  - `F84..F105` (`StandUpStart`): apaga el fuego de la mano derecha y se levanta sereno en el centro del bosque con cenizas blancas flotando.
  - `F114` (`VulnerableStart`): ventana vulnerable serena.
  - `F120` (`ForestShatter`): todo el bosque se rompe en trozos giratorios con gravedad y rebote suave.
- **Servidor autoritativo (`KimimaroAttack.luau`) e IA (`EnemyService.luau`):** 3 oleadas compartiendo `hitTargets` (máximo 1 impacto `"Physical"` por jugador en todo el casteo, `BrackenDanceCooldown = 12.0`). Ciclo melee `1..4` sin repetir y uso a media distancia (`<= 21` studs) estilo Zabuza.
- **Regeneración / re-empaquetado:**
  ```bash
  & 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe' -b --factory-startup --python-exit-code 1 -P tools/generate_kimimaro_bracken_dance.py
  python tools/pack_kimimaro_r15.py
  python build_rbxlx.py
  ```

## Auditoría integral (4 ataques + 2 fases)
- **Bug de tipo en servidor corregido:** `KimimaroAttack.ResolveHit` ahora envía `"Physical"` en lugar de `"Melee"` (válido bajo `Types.DamageType`).
- **Inercia y sincronización 1:1:** se anula velocidad XZ al iniciar `TenFingerBullets` y `BrackenDance`; los aim-locks de `TenFingerBullets` (`F20`, `F40`, `F56`) se comparten desde `KimimaroConfig` entre servidor y VFX; `spawnBrackenForest` nace exactamente desde la posición de la palma en `F36` y verifica cancelaciones por oleada.
- **Ultimate "Danza del Helecho" de arena completa:** al apoyar la palma (`BrackenDanceSpeed = 1.50`, `F36` en `0.80 s`), desata grietas gigantes (`1.85x`), un anillo central (`14.5` studs) y **3 oleadas dirigidas bajo cada héroe en todo el mapa** (`BrackenTargetRadius = 11.0`, telégrafo `0.52 s` con anillos de aviso + grietas bajo los pies que **obligan a usar Dash**, 7 púas gigantes `14–19` studs + 3 tallos de nudillo por héroe, `BrackenMaxHitsPerPlayer = 2`). Kimimaro se libera en `F96` y persigue de inmediato mientras las últimas erupciones obligan a esquivar.
- **Ritmo y velocidades:** `WalkSpeed = 26.5`, `ChaseSprintMult = 1.38`, `AttackCooldown = 0.18`, `TenFingerBulletSpeed = 74.0`, salidas tempranas (`*ReleaseTime`) y mezcla rápida de piernas hacia `Run_Ninja` al terminar cada ataque.
- **IA de 2 fases (`EnemyService.luau` + `GameServer.server.luau`):** Fase 2 al `50%` HP (`Phase2WalkSpeedMult = 1.16`, `Phase2CooldownMult = 0.78`, `Phase2AttackSpeedMult = 1.12`) con apertura dramática inmediata de **Danza del Helecho** y banner en pantalla. Zona distancia (`TenFinger` anti-spam una vez → sprint / `Camellia` cierre de brecha → `Bracken` alcance global `60` studs); zona melee (alterna `Sauce ↔ Camelia`, tejiendo `Helecho` tras presión).
- **Presupuesto VFX y Galería:** `BrackenDance` añade `JaggedBurst` plano en `F36`, corre en `Folder` independiente (`KimimaroBrackenForest`) y en Galería muestra además 2 zonas dirigidas escalonadas; eliminadas líneas `kimimaroPreviewBusy = false` intrusas dentro del preview de Zabuza en `Gallery.luau`.

## Rediseño de audio (4 ataques + 9 WAV masterizados de los videos)
- **Script DSP:** `tools/extract_kimimaro_audio.py` (ejecutado con Blender 5.3 headless `aud` + `numpy`).
- **Archivos `.wav` (48 kHz, stereo, 16-bit PCM, normalizados a `-1.0 dBTP`) en `art/Bosses/Kimimaro/Audio/`:**
  - **Ataque 4 (`BrackenDance`):**
    - `Kimimaro_Bracken_FlameIgnite.wav` (`1.040 s`, `-15.98 dB` RMS) — encendido fuego blanco mano derecha.
    - `Kimimaro_Bracken_PalmSlam.wav` (`1.440 s`, `-17.34 dB` RMS) — golpe sísmico de palma + grietas.
    - `Kimimaro_Bracken_WaveErupt.wav` (`2.060 s`, `-14.30 dB` RMS) — erupción del bosque central.
    - `Kimimaro_Bracken_ZoneErupt.wav` (`1.130 s`, `-12.66 dB` RMS) — brote compacto de alta pegada para `BrackenTargetZone`.
    - `Kimimaro_Bracken_Shatter.wav` (`0.872 s`, `-23.08 dB` RMS) — estallido y caída de fragmentos de hueso.
  - **Ataque 3 (`TenFingerBullets`):**
    - `Kimimaro_TenFinger_Charge.wav` (`0.860 s`, `-15.19 dB` RMS) — carga de aura en dedos.
    - `Kimimaro_TenFinger_Volley1.wav` (`0.640 s`, `-13.19 dB` RMS) — ráfaga 1 supersónica.
    - `Kimimaro_TenFinger_Volley2.wav` (`0.820 s`, `-13.01 dB` RMS) — ráfaga 2 supersónica.
    - `Kimimaro_TenFinger_Volley3.wav` (`1.470 s`, `-14.35 dB` RMS) — ráfaga 3 remate pesado.
- **Masterización aplicada:** corte de DC y silencio inicial (`< -42 dB`), EQ fase-cero por FFT por perfil (`impact`, `volley`, `erupt`, `shatter`, `fire_charge`), realce sutil de transiente inicial (`28 ms`), saturación armónica `tanh` arriba de `0.78`, normalización exacta a `-1.0 dBTP` y micro-fades de entrada/salida.
- **Prioridad `Custom*` en `KimimaroConfig.luau` + `KimimaroVFX.luau`:**
  - En cuanto se suban los 9 `.wav` en **Asset Manager** (`universeId: 10789141073`) y se peguen sus `rbxassetid://` en `TenFinger.Custom*` y `Bracken.Custom*`, `KimimaroVFX.luau` les da prioridad automática sobre los fallbacks sin emitir warnings.
- **Fallback inmediato (los 4 ataques):** todos los IDs de Creator Store en `KimimaroConfig.Sounds` fueron verificados en vivo en Studio (`PreloadAsync = Success`, `IsLoaded = true`) y mezclados para la cámara isométrica (`Offset 42, 58, 42`, `MinDistance = 56..80`, `MaxDistance = 220..270`, voces `MaxSounds = 16..22`).
- **Bus de audio desacoplado (`KimimaroAudioFX`) y precarga (`PreloadAsync`):** `KimimaroVFX.luau` precarga todos los `rbxassetid://` de `config.Sounds` al cargar el módulo y reproduce cada efecto mediante `playAttackSound` dentro de `workspace.KimimaroAudioFX` (nunca destruido por `clearKimimaroEffect` al encadenar ataques cada `0.18 s`). Solo los clips largos (`> 2.5 s`) usan `MaxDuration` (esperando a `sound.IsLoaded` antes de contar), con `MaxConcurrent = 4..6` y limpieza automática en `Ended` + `Debris(12 s)`.

## Soundtrack dinámico y mezcla "punto medio" (`KimimaroMusic.client.luau`)
- **Tracks verificados en Studio (`PreloadAsync = Success`, `IsLoaded = true`, en `KimimaroConfig.Music`):**
  - **Fase 1:** `rbxassetid://81047137733428` (*Japanese Shamisen Battle Samurai Rising Blade*, `DistrokidOfficial`, `177.31 s`, `Volume = 0.24`).
  - **Fase 2 (< 50% HP):** `rbxassetid://130049042594635` (*Last Stand of the Shogun*, `DistrokidOfficial`, `193.48 s`, `Volume = 0.29`, crossfade `1.6 s`).
  - **Intro Sting:** `rbxassetid://9045743266` (*A Blink of the Eye sting b*, `APMOfficial`, `8.83 s`, fade-out suave `2.5..3.3 s`, `Volume = 0.30`).
  - **Victory Sting:** `rbxassetid://94590027038118` (*Victorious Journey Sting*, `APMOfficial`, `7.26 s`, `Volume = 0.30`).
- **Equilibrio para que nada se opaque:**
  - Sub-bus `Master -> Music -> KimimaroMusic` aislado de `ZabuzaMusic` con `EqualizerSoundEffect` (`CombatClarityPocket`: `Low -1.5 dB`, `Mid -2.8 dB`, `High -1.5 dB`).
  - Sub-bus `Master -> SFX_Boss -> KimimaroSFX` (`Volume = 0.85`) con `CompressorSoundEffect` (`CombatGlueCompressor`: `Threshold -9`, `Ratio 2.6`, `Attack 0.012`, `Release 0.14`, `GainMakeup 0`).
  - Ducking dinámico independiente (`KimimaroMusicDuckUntil`, `0.68×` ≈ `-3.3 dB`) en `FullSpin`, `CrescentHit`, `Volley3`, `PalmSlam`, `BrackenTargetZone`, estallido del bosque y muerte.
  - Ignora `GalleryMode == true` para no sonar en Lobby/Galería.

## Verificación Frente 2 (Antigravity — `Kimimaro_Z5`)
- **Worktree limpio:** `SALANDO ME_KimimaroF2` (`kimimaro-frente2` sobre `origin/Aguero` `635018c`), preservando WIP de `SALANDO ME` y `Zabuza`.
- **Hooks y límites en `KimimaroVFX.luau`:**
  - `WillowDanceTextures` (`SlashArc`, `PierceStar`, `RadialBurst`, `BoneShard`) cableados mediante `emitWillowTextureAccent` (solo emite cuando existe ID, sin warnings mientras estén vacíos).
  - `clampCracksScaleToBounds` en `spawnBrackenGroundCracks` evita que las grietas desborden bordes `Circle` / `Rect`.
  - `resolveVisualFloorY(pos, fallbackY)` (solo visual, sin tocar hitboxes del servidor) asienta `TenFingerLock`, `BrackenDance` y `BrackenTargetZone` sobre `MoundGrassTop` (`Y = 6.20`) y `Terrain` (`Y = 2.00`).
- **Fix de mapa (`KimimaroProps.luau:635`, coordinar con Acevedo):** `ForestTree` pasó de `collidable = true` a `false` porque `ScaleMult = 8.5` inflaba ~70 árboles perimetrales (`21_stylized_tree`) a 300–406 studs, empujando a Kimimaro y Zabuza +275 studs en X al aparecer (los límites reales ya viven en `Bounds`).
- **Pruebas locales:** `audit_character.py --character Kimimaro` (`0 errores, 13 pendientes`), `unittest` (`9/9 OK`, 0.502 s), `build_rbxlx.py` (código `0`, 49,968,760 bytes).
- **Studio MCP (`Kimimaro_Z5`, cámara `Offset 42,58,42`, `FOV 32`):**
  - Spawn estable en `MoundGrassTop`: `(6000.0, 9.57, -726.0)`, `BadCollidingTrees = 0`, `PortalBefore = false`, `NextStage = Gaara`.
  - Contratos en vivo: `CircleBorder err=0.0000`, `RectCorner clamped=true`, `CoopTenFinger hits=(3,3,3)`, `LateCancelBracken dmg=(0,0,0)`, `CoopBracken zones=12 hits=(2,2,2)`, `Phase2=true -> defeated=true -> portalEnabledAfter=true`.
  - Capturas isométricas verificadas: `BrackenDance` peak + 2 zonas (suelo y montículo), `TenFingerLock` bajando la pendiente del montículo, `WillowDance` y `CamelliaDance`.
  - Rendimiento y limpieza: pico `HeartbeatTimeMs = 0.32`, `InstanceCount = 75092`, `DataReceiveKbps = 0.43`; post-TTL `AttackVFXFolders = 0`, `ClientVFX = 0`, `KimimaroAudioFX = 0`.
- **Fallback de presupuesto `EditableMesh` (`KimimaroVFXShapes.luau` + `KimimaroVFX.luau`):** se añadieron `makeFallbackMeshPart`, `tryCreateEditableMesh`, `finalizeEditableMesh` y respeto de `FallbackInvisible` en `styleLayer` para evitar caídas si `EditableMesh`/`EditableImage` alcanza el límite del `DataModel`. Re-verificado en Studio MCP tras recompilar (`49,969,592` bytes): `ALL_4_ATTACKS_OK | FallbackShapes=0 ()`, `0` errores/warnings de Kimimaro en consola, `unittest` `9/9 OK`.
- **13 assets subidos, autorizados y verificados (`Aguerope06`, `userId: 5689388175`, Place `71010396569731`, `universeId: 10789141073`):**
  - Permisos de universo concedidos vía Open Cloud (`PATCH /asset-permissions-api/v1/assets/permissions`, `subjectType: "Universe"`, `subjectId: "10789141073"`, `action: "Use"`): `200 OK`, `errors: []`, `9/9` audios autorizados.
  - `PreloadAsync` en Playtest cliente (`GameId=10789141073`, `PlaceId=71010396569731`): **13/13 `Enum.AssetFetchStatus.Success`**, **9/9 audios `IsLoaded = true`**, `0` errores de permiso en consola:
    - `WillowDanceTextures`: `SlashArc = rbxassetid://122342975082245`, `PierceStar = rbxassetid://93678381423661`, `RadialBurst = rbxassetid://87452603318516`, `BoneShard = rbxassetid://73147608124783`.
    - `Sounds.TenFinger`: `CustomCharge = rbxassetid://121902085521658` (`0.860 s`), `CustomVolley1 = rbxassetid://81454605376887` (`0.640 s`), `CustomVolley2 = rbxassetid://80121254608457` (`0.820 s`), `CustomVolley3 = rbxassetid://85606172967703` (`1.470 s`).
    - `Sounds.Bracken`: `CustomFlameIgnite = rbxassetid://116485136842664` (`1.040 s`), `CustomPalmSlam = rbxassetid://112766191577431` (`1.440 s`), `CustomWaveErupt = rbxassetid://83406250957556` (`2.060 s`), `CustomZoneErupt = rbxassetid://94924132174681` (`1.130 s`), `CustomShatter = rbxassetid://94527010220510` (`0.872 s`).
  - Vinculados en `src/shared/Configs/KimimaroConfig.luau` sin sobrescribir el Place colaborativo.
- **Verificación local final (rama `kimimaro-frente2`):** `audit_character.py --character Kimimaro --skip-build` (`0 errores, 0 pendientes`), `unittest` (`9/9 OK`, `0.934 s`), `build_rbxlx.py` (código `0`, `49,969,760` bytes). Frente 2 cerrado en local; coordinar `KimimaroProps.luau:635` con Acevedo al mergear.
